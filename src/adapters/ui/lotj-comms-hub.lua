-- lotj-comms-hub.lua
-- Tabbed chat panel with CombatStats and AutoPilot slots

-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local registerWidgetEvent = host.registerWidgetEvent or registerWidgetEvent
local sendWidgetMessage = host.sendWidgetMessage or sendWidgetMessage
local setWidgetProperty = host.setWidgetProperty or setWidgetProperty
local showWidget = host.showWidget or showWidget
local hideWidget = host.hideWidget or hideWidget

local commsHub = nil
local ready = false
local pending = {}
local HISTORY_LIMIT = 250
local comlinkRows = nil -- COMMS-02: last list for this character, sent once the page is ready
local history = {}      -- the last HISTORY_LIMIT chat messages, replayed when the page (re)loads
local page, pageSkin    -- the hub's HTML and its skin (reskin redraws it)
local pageLocalize      -- the UI kit's localize(html): strings and LotjI18n (I18N-02)

-- withScroll(html, scroll): the kit's own scrollbars (lotj-ui-kit.lua scroll:
-- { css, script }) in the hub's page, which the kit does not build.
local function withScroll(html, scroll)
  if not scroll then return html end
  local style = html:find("</style>", 1, true)
  html = html:sub(1, style - 1) .. scroll.css .. html:sub(style)
  local body = html:find("</body>", 1, true)
  return html:sub(1, body - 1) .. scroll.script .. html:sub(body)
end

-- render(): the page in its skin, then with the strings (after the skin, so
-- its grip is labelled too).
local function render()
  local html = pageSkin and pageSkin.apply(page, "launcher.comms.title") or page
  return pageLocalize and pageLocalize(html) or html
end


-- FND-03: module functions are locals; other modules reach them only
-- through the table this file returns (no cross-module globals).
local initCommsHub, handleChatMessage, handleCombatStats, handleAutopilotRoute, selectCommsTab, handleUnreadBadge

-- widgets (UI-16): MudForge's widget calls, or the pad host's for a hub inside the deck.
function initCommsHub(id, skin, scroll, localize, widgets)
  if widgets then
    registerWidgetEvent, sendWidgetMessage = widgets.registerWidgetEvent, widgets.sendWidgetMessage
    setWidgetProperty, showWidget, hideWidget = widgets.setWidgetProperty, widgets.showWidget, widgets.hideWidget
  end
  commsHub = id
  ready, pending, history, pageSkin = false, {}, {}, skin
  if not id or id == "" then return end

  registerWidgetEvent(id, "luamsg", function(m)
    if commsHub ~= id then return end
    -- Every ready is a fresh page (a reload, or the deck page that holds the pad): replay.
    if m.event == "ready" then
      ready = true
      for _, msg in ipairs(history) do
        sendWidgetMessage(id, { event = "chatMessage", msg = msg })
      end
      pending = {}
      if comlinkRows then sendWidgetMessage(id, { event = "comlinks", rows = comlinkRows }) end
    elseif m.event == "close" then
      hideWidget(id) -- the strip's ✕ (QA-05); CM opens it again
    elseif m.event == "tabClick" then
      focusPrompt()
    end
  end)

  -- Set initial HTML content with tabbed layout
  local html = [[
<!DOCTYPE html>
<html><head><meta charset="UTF-8"><style>
  :root {
    --lotj-bg: #0B0F14; --lotj-card: #1E293B; --lotj-border: #334155;
    --lotj-text: #F1F5F9; --lotj-muted: #94A3B8; --lotj-accent: #22D3EE;
    --lotj-active-tab: #1F5E66; --lotj-warn: #F59E0B;
  }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body { font-family: "JetBrains Mono", ui-monospace, monospace; font-size: 11px;
         background: var(--lotj-bg); color: var(--lotj-text); padding: 2px 6px;
         height: 100%; display: flex; flex-direction: column; }
  .tabs { display: flex; gap: 2px; border-bottom: 2px solid var(--lotj-border); padding-bottom: 2px; flex-wrap: wrap; }
  .tab { padding: 3px 6px; border-radius: 3px 3px 0 0; cursor: pointer;
         font-size: 0.75em; background: var(--lotj-card); color: var(--lotj-muted);
         border: 1px solid transparent; border-bottom: none; min-height: 24px;
         display: flex; align-items: center; gap: 3px; user-select: none; }
  .tab:hover { color: var(--lotj-text); }
  .tab.active { background: var(--lotj-active-tab); color: var(--lotj-text); border-color: var(--lotj-border); border-bottom-color: var(--lotj-active-tab); }
  .unread-badge { background: var(--lotj-warn); color: #000; font-size: 0.7em;
                  padding: 0 3px; border-radius: 8px; font-weight: bold; min-width: 14px; text-align: center; }
  .unread-badge.pulse-a { animation: lotj-pulse-a .9s ease-out 2; }
  .unread-badge.pulse-b { animation: lotj-pulse-b .9s ease-out 2; }
  @keyframes lotj-pulse-a { 50% { box-shadow: 0 0 0 4px rgba(245,158,11,.45); } }
  @keyframes lotj-pulse-b { 50% { box-shadow: 0 0 0 4px rgba(245,158,11,.45); } }
  @media (prefers-reduced-motion: reduce) { .unread-badge.pulse-a, .unread-badge.pulse-b { animation: none; } }
  .tab-content { flex: 1; overflow-y: auto; display: none; }
  .tab-content.active { display: block; }
  .msg { padding: 1px 3px; border-bottom: 1px solid rgba(51,65,85,0.3); font-size: 0.85em; line-height: 1.4; }
  .msg .ch { font-weight: bold; margin-right: 3px; }
  .msg .sender { color: var(--lotj-accent); margin-right: 3px; }
  .stats-row { display: flex; justify-content: space-between; padding: 1px 3px; font-size: 0.8em; border-bottom: 1px solid rgba(51,65,85,0.2); }
  .stats-row .label { color: var(--lotj-muted); }
  .stats-row .value { color: var(--lotj-text); font-weight: bold; }
  .route { padding: 3px; background: var(--lotj-card); border-radius: 3px; margin-bottom: 3px; }
  .route-name { color: var(--lotj-accent); font-weight: bold; }
  .route-detail { color: var(--lotj-muted); font-size: 0.9em; }
  .comlink .name { color: var(--lotj-accent); margin-right: 6px; }
  .comlink .code { color: var(--lotj-muted); margin-right: 6px; }
  .comlink .note { color: var(--lotj-warn); }
  .mods-slot { margin-top: 3px; padding-top: 3px; border-top: 1px solid var(--lotj-border); }
  @media (prefers-reduced-motion: reduce) { .tab-content { transition: none; } }
  @media (pointer: coarse) { .tab { min-height: 44px; min-width: 44px; } }
  /* Our scrollbars (lotj-ui-kit.lua scroll) in the hub's colours. */
  .os-scrollbar { --lotj-sb: var(--lotj-border); --lotj-sb-hi: var(--lotj-accent); }
</style></head><body>
<div class="tabs" id="tabs">
  <div class="tab active" data-tab="all" data-t="hub.tab.all"></div>
  <div class="tab" data-tab="local"><span data-t="hub.tab.local"></span> <span class="unread-badge" id="lotj-local-badge" style="display:none">0</span></div>
  <div class="tab" data-tab="commnet"><span data-t="hub.tab.commnet"></span> <span class="unread-badge" id="lotj-commnet-badge" style="display:none">0</span></div>
  <div class="tab" data-tab="clan"><span data-t="hub.tab.clan"></span> <span class="unread-badge" id="lotj-clan-badge" style="display:none">0</span></div>
  <div class="tab" data-tab="broadcast"><span data-t="hub.tab.broadcast"></span> <span class="unread-badge" id="lotj-broadcast-badge" style="display:none">0</span></div>
  <div class="tab" data-tab="ooc"><span data-t="hub.tab.ooc"></span> <span class="unread-badge" id="lotj-ooc-badge" style="display:none">0</span></div>
  <div class="tab" data-tab="tell"><span data-t="hub.tab.tell"></span> <span class="unread-badge" id="lotj-tell-badge" style="display:none">0</span></div>
  <div class="tab" data-tab="imm"><span data-t="hub.tab.imm"></span> <span class="unread-badge" id="lotj-imm-badge" style="display:none">0</span></div>
  <div class="tab" data-tab="stats" data-t="hub.tab.stats"></div>
  <div class="tab" data-tab="autopilot" data-t="hub.tab.autopilot"></div>
  <div class="tab" data-tab="comlinks" data-t="hub.tab.comlinks"></div>
</div>
<div class="tab-content active" data-scroll id="tab-all"></div>
<div class="tab-content" data-scroll id="tab-local"></div>
<div class="tab-content" data-scroll id="tab-commnet"></div>
<div class="tab-content" data-scroll id="tab-clan"></div>
<div class="tab-content" data-scroll id="tab-broadcast"></div>
<div class="tab-content" data-scroll id="tab-ooc"></div>
<div class="tab-content" data-scroll id="tab-tell"></div>
<div class="tab-content" data-scroll id="tab-imm"></div>
<div class="tab-content" data-scroll id="tab-stats">
  <div class="stats-row"><span class="label" data-t="hub.stat.damageDealt"></span><span class="value" id="stat-damage-dealt">0</span></div>
  <div class="stats-row"><span class="label" data-t="hub.stat.attacks"></span><span class="value" id="stat-attacks">0</span></div>
  <div class="stats-row"><span class="label" data-t="hub.stat.hitsGiven"></span><span class="value" id="stat-hits-given">0</span></div>
  <div class="stats-row"><span class="label" data-t="hub.stat.misses"></span><span class="value" id="stat-misses">0</span></div>
  <div class="stats-row"><span class="label" data-t="hub.stat.hitsTaken"></span><span class="value" id="stat-hits-taken">0</span></div>
  <div class="stats-row"><span class="label" data-t="hub.stat.dodges"></span><span class="value" id="stat-dodges">0</span></div>
  <div class="stats-row"><span class="label" data-t="hub.stat.damageTaken"></span><span class="value" id="stat-damage-taken">0</span></div>
  <div class="stats-row"><span class="label" data-t="hub.stat.avgDamage"></span><span class="value" id="stat-avg-damage">0</span></div>
  <div class="stats-row"><span class="label" data-t="hub.stat.accuracy"></span><span class="value" id="stat-accuracy">0</span></div>
  <div class="stats-row"><span class="label" data-t="hub.stat.dodgeRate"></span><span class="value" id="stat-dodge-rate">0</span></div>
  <div class="stats-row"><span class="label" data-t="hub.stat.avgTaken"></span><span class="value" id="stat-avg-taken">0</span></div>
</div>
<div class="tab-content" data-scroll id="tab-autopilot">
  <div id="autopilot-content"><p style="color:var(--lotj-muted);font-size:0.85em" data-t="hub.route.none"></p></div>
</div>
<div class="tab-content" data-scroll id="tab-comlinks"></div>
<div class="mods-slot" id="mods-slot"></div>
<script>
// Lua tables reach the page as JSON objects: a list may arrive as {} (empty)
// or as {"1":..,"2":..}. LotjNorm turns those back into arrays, recursively;
// LotjOnMessage hands every message to the page already normalised (the
// client does not let a page replace mudforge.onMessage itself).
function LotjNorm(value) {
  // A hole in a Lua list arrives as null: lists keep only real entries.
  if (Array.isArray(value)) return value.filter(function (item) { return item !== null; }).map(LotjNorm);
  if (!value || typeof value !== "object") return value;
  var keys = Object.keys(value);
  if (!keys.length) return [];
  var list = keys.every(function (key, i) { return /^[1-9][0-9]*$/.test(key); });
  if (list) {
    var numbers = keys.map(Number).sort(function (a, b) { return a - b; });
    list = numbers.every(function (n, i) { return n === i + 1; });
    if (list) return numbers.map(function (n) { return value[String(n)]; }).filter(function (item) { return item !== null; }).map(LotjNorm);
  }
  var out = {};
  keys.forEach(function (key) { out[key] = LotjNorm(value[key]); });
  return out;
}
function LotjOnMessage(fn) {
  mudforge.onMessage(function (message) { return fn(LotjNorm(message)); });
}
  var channels = ["all", "local", "commnet", "clan", "broadcast", "ooc", "tell", "imm"];
  var activeChannel = "all";
  var unread = {}, pulses = {};
  var historyLimit = 250;
  document.getElementById("tabs").addEventListener("click", function(e) {
    var tab = e.target.closest(".tab");
    if (tab) selectTab(tab);
  });
  // COMMS-03: Alt+1..0 (Lua macros) pick a tab by its position.
  function selectTab(tab) {
    var tabName = tab.getAttribute("data-tab");
    document.querySelectorAll(".tab").forEach(function(t) { t.classList.remove("active"); });
    document.querySelectorAll(".tab-content").forEach(function(c) { c.classList.remove("active"); });
    tab.classList.add("active");
    var content = document.getElementById("tab-" + tabName);
    if (content) content.classList.add("active");
    activeChannel = tabName;
    updateBadge(tabName, 0);
    // Return focus to MUD prompt after tab switch
    mudforge.send("tabClick", { tab: tabName });
  }
  LotjOnMessage(function(data) {
    if (data.event === "chatMessage" && data.msg) appendChat(data.msg);
    if (data.event === "chatReset") resetHistory();
    if (data.event === "combatStats" && data.stats) updateStats(data.stats);
    if (data.event === "autopilotRoute" && data.route) updateAutopilot(data.route);
    if (data.event === "comlinks") showComlinks(data.rows || []);
    // I18N-02: a new language relabels the page and redraws what it was told.
    if (data.event === "i18n") {
      LotjI18n.set(data.lang, data.strings);
      if (lastComlinks) showComlinks(lastComlinks);
      updateAutopilot(lastRoute);
    }
    if (data.event === "unreadBadge" && data.channel) updateBadge(data.channel, data.count);
    if (data.event === "selectTab") {
      var tab = document.querySelectorAll(".tab")[data.index - 1];
      if (tab) selectTab(tab);
    }
  });
  function appendChat(msg) {
    var channel = channels.includes(msg.channel) ? msg.channel : "all";
    appendTo("all", channel, msg);
    if (channel === "all") return;
    appendTo(channel, channel, msg);
    if (activeChannel !== channel) {
      updateBadge(channel, Math.min(historyLimit, (unread[channel] || 0) + 1));
    }
  }
  function appendTo(tabName, channel, msg) {
    var tab = document.getElementById("tab-" + tabName);
    var row = document.createElement("div");
    row.className = "msg";
    addText(row, "ch", channel);
    addText(row, "sender", msg.sender);
    addText(row, "", msg.text);
    tab.appendChild(row);
    if (tab.childElementCount > historyLimit) tab.firstElementChild.remove();
    tab.scrollTop = tab.scrollHeight;
  }
  function addText(row, className, text) {
    if (!text) return;
    var span = document.createElement("span");
    span.className = className;
    span.textContent = text;
    row.appendChild(span);
  }
  function resetHistory() {
    channels.forEach(function(channel) {
      document.getElementById("tab-" + channel).replaceChildren();
      updateBadge(channel, 0);
    });
  }
  // COMMS-02: the character's comlinks, channel and encryption code (and note).
  var lastComlinks = null, lastRoute = null;
  function showComlinks(rows) {
    lastComlinks = rows;
    var tab = document.getElementById("tab-comlinks");
    tab.replaceChildren();
    if (rows.length === 0) {
      var empty = document.createElement("div");
      empty.className = "msg";
      addText(empty, "code", LotjI18n.t("hub.comlinks.none"));
      tab.appendChild(empty);
    }
    rows.forEach(function(item) {
      var row = document.createElement("div");
      row.className = "msg comlink";
      addText(row, "name", item.name);
      addText(row, "code", LotjI18n.t("hub.comlink", { channel: item.channel, encryption: item.encryption }));
      addText(row, "note", item.note);
      tab.appendChild(row);
    });
  }
  // HUD-03: one cell per combatstats value; a missing value keeps its cell.
  var statCells = { damageDealt: "damage-dealt", attacks: "attacks", hitsGiven: "hits-given", misses: "misses",
    hitsTaken: "hits-taken", dodges: "dodges", damageTaken: "damage-taken", avgDamage: "avg-damage",
    accuracy: "accuracy", dodgeRate: "dodge-rate", avgTaken: "avg-taken" };
  function updateStats(stats) {
    Object.keys(statCells).forEach(function(key) {
      if (stats[key] !== undefined) document.getElementById("stat-" + statCells[key]).textContent = stats[key];
    });
  }
  function updateAutopilot(route) {
    lastRoute = route;
    var el = document.getElementById("autopilot-content");
    if (!el) return;
    // i18n-ok: markup only, every text in it is escaped.
    if (route && route.name) { el.innerHTML = '<div class="route"><div class="route-name">' + mudforge.escapeHTML(route.name) + '</div><div class="route-detail">' + mudforge.escapeHTML(route.detail || "") + '</div></div>'; } // i18n-ok
    else { el.innerHTML = '<p style="color:var(--lotj-muted);font-size:0.85em">' + mudforge.escapeHTML(LotjI18n.t("hub.route.none")) + '</p>'; } // i18n-ok
  }
  function updateBadge(channel, count) {
    var badge = document.getElementById("lotj-" + channel + "-badge");
    if (badge) {
      // COMMS-03: each new unread line restarts the pulse (two class names alternate).
      if (count > (unread[channel] || 0)) {
        badge.classList.remove(pulses[channel] || "pulse-b");
        pulses[channel] = pulses[channel] === "pulse-a" ? "pulse-b" : "pulse-a";
        badge.classList.add(pulses[channel]);
      }
      unread[channel] = count;
      badge.textContent = count;
      badge.style.display = count > 0 ? "inline" : "none";
    }
  }
  mudforge.send("ready", { widget: "lotj-comms" });
</script>
</body></html>]]
  page = withScroll(html, scroll)
  pageLocalize = localize
  setWidgetProperty(commsHub, "content", render())
end

-- reskin(skin): redraw the hub in another skin (a deck theme); the page
-- reloads and gets the chat history again.
local function reskin(skin)
  if not commsHub or commsHub == "" or not page then return false end
  pageSkin, ready = skin, false
  setWidgetProperty(commsHub, "content", render())
  return true
end

function handleChatMessage(msg)
  if not commsHub or commsHub == "" then return end
  if #history == HISTORY_LIMIT then table.remove(history, 1) end
  history[#history + 1] = msg
  if not ready then
    if #pending == HISTORY_LIMIT then table.remove(pending, 1) end
    pending[#pending + 1] = msg
    return
  end
  sendWidgetMessage(commsHub, { event = "chatMessage", msg = msg })
end

local function resetHistory()
  pending, history = {}, {}
  if ready then sendWidgetMessage(commsHub, { event = "chatReset" }) end
end

function handleCombatStats(stats)
  if not commsHub then return end
  sendWidgetMessage(commsHub, { event = "combatStats", stats = stats })
end

function handleAutopilotRoute(route)
  if not commsHub then return end
  sendWidgetMessage(commsHub, { event = "autopilotRoute", route = route })
end

-- COMMS-02: the comlinks list (rows from src/domain/comlinks.lua list()).
local function handleComlinks(rows)
  comlinkRows = rows
  if commsHub and commsHub ~= "" and ready then sendWidgetMessage(commsHub, { event = "comlinks", rows = rows }) end
end

-- COMMS-03: show the hub and pick tab 1..10 (All, Local, ..., AutoPilot).
function selectCommsTab(index)
  if not commsHub or commsHub == "" then return false end
  showWidget(commsHub, true)
  sendWidgetMessage(commsHub, { event = "selectTab", index = index })
  return true
end

function handleUnreadBadge(channel, count)
  if not commsHub then return end
  sendWidgetMessage(commsHub, { event = "unreadBadge", channel = channel, count = count })
end

return {
  init = initCommsHub,
  reskin = reskin,
  handleChatMessage = handleChatMessage,
  resetHistory = resetHistory,
  handleCombatStats = handleCombatStats,
  handleAutopilotRoute = handleAutopilotRoute,
  handleUnreadBadge = handleUnreadBadge,
  selectTab = selectCommsTab,
  handleComlinks = handleComlinks,
}
