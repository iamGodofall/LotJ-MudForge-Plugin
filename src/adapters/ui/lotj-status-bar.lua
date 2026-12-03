-- lotj-status-bar.lua
-- Two-row live status bar: ship row (conditional) + vitals row with wimpy tick overlay

-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local sendWidgetMessage = host.sendWidgetMessage or sendWidgetMessage

local statusBar = nil
local rules, shipState, vitalsState = nil, nil, nil

-- hudRules = { vitals = src/domain/vitals-hud.lua, ship = src/domain/ship-hud.lua }

-- FND-03: module functions are locals; other modules reach them only
-- through the table this file returns (no cross-module globals).
local initStatusBar, onGMCPUpdateCharVitals, onGMCPUpdateShipInfo, resetStatusBarShip, onGMCPUpdateCharEnemy, onGMCPUpdateCharChat

-- skin (optional): src/adapters/ui/lotj-console-skin.lua, the console look.
-- localize (optional): the UI kit's localize (I18N-02), the strings and LotjI18n.
function initStatusBar(id, hudRules, skin, localize)
  statusBar = id
  rules = hudRules
  shipState, vitalsState = nil, nil

  -- Set initial HTML content
  local html = [[
<!DOCTYPE html>
<html><head><meta charset="UTF-8"><style>
  :root {
    --lotj-bg: #0B0F14; --lotj-card: #1E293B; --lotj-border: #334155;
    --lotj-text: #F1F5F9; --lotj-muted: #94A3B8; --lotj-accent: #22D3EE;
    --lotj-warn: #F59E0B; --lotj-danger: #EF4444; --lotj-hp: #009E73;
    --lotj-mv: #E69F00; --lotj-force: #56B4E9; --lotj-mana: #A78BFA;
  }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body { font-family: "JetBrains Mono", ui-monospace, monospace; font-size: 11px;
         background: var(--lotj-bg); color: var(--lotj-text); padding: 2px 6px; height: 100%; }
  .ship-row { display: none; flex-wrap: wrap; gap: 4px; align-items: center; padding: 1px 0; border-bottom: 1px solid var(--lotj-border); }
  .ship-row.visible { display: flex; }
  .ship-bar { flex: 1 1 40px; min-width: 30px; }
  .ship-label { color: var(--lotj-muted); font-size: 0.7em; }
  .ship-value { font-size: 0.7em; white-space: nowrap; }
  .gauge-fill.shield { background: var(--lotj-force); }
  .gauge-fill.hull { background: var(--lotj-hp); }
  .gauge-fill.energy { background: var(--lotj-mv); }
  .pilot { font-size: 0.65em; padding: 0 3px; border: 1px solid var(--lotj-muted); border-radius: 2px;
           color: var(--lotj-muted); background: #073f3f; }
  .pilot.on { color: var(--lotj-bg); background: #29efef; border-color: #eeeeee; }
  .vitals-row { display: flex; flex-wrap: wrap; gap: 2px; align-items: center; }
  .gauge { flex: 1 1 45%; min-width: 60px; display: flex; flex-direction: column; gap: 1px; }
  .gauge-label { font-size: 0.7em; color: var(--lotj-muted); display: flex; justify-content: space-between; }
  .gauge-bar { height: 6px; background: #0F172A; border-radius: 2px; overflow: hidden; position: relative; }
  .gauge-fill { height: 100%; border-radius: 2px; transition: width 0.3s ease; }
  .gauge-fill.hp { background: var(--lotj-hp); }
  .gauge-fill.mv { background: var(--lotj-mv); }
  .gauge-fill.force { background: var(--lotj-force); }
  .gauge-fill.mana { background: var(--lotj-mana); }
  .wimpy-tick { position: absolute; top: 0; bottom: 0;
                pointer-events: none; width: 2px; background: var(--lotj-warn); opacity: 0; }
  .wimpy-tick.active { opacity: 1; }
  .opponent-bar { display: none; align-items: center; gap: 4px; padding: 1px 0;
                  border-top: 1px solid var(--lotj-border); font-size: 0.75em; }
  .opponent-bar.visible { display: flex; }
  .comlink { font-size: 0.7em; padding: 1px 3px; border-radius: 2px; background: var(--lotj-card); }
  @media (prefers-reduced-motion: reduce) { .gauge-fill { transition: none; } }
  @media (pointer: coarse) { .gauge { min-height: 44px; } }
</style></head><body>
<div id="ship-row" class="ship-row">
  <span class="ship-label" data-t="status.shield"></span>
  <div class="gauge-bar ship-bar"><div class="gauge-fill shield" id="shield-fill" style="width:0%"></div></div>
  <span class="ship-value" id="shield-text">N/A</span>
  <span class="ship-label" data-t="status.hull"></span>
  <div class="gauge-bar ship-bar"><div class="gauge-fill hull" id="hull-fill" style="width:0%"></div></div>
  <span class="ship-value" id="hull-text">N/A</span>
  <span class="ship-label" data-t="status.energy"></span>
  <div class="gauge-bar ship-bar"><div class="gauge-fill energy" id="energy-fill" style="width:0%"></div></div>
  <span class="ship-value" id="energy-text">N/A</span>
  <span class="pilot" id="pilot-light" role="status" data-t-aria="status.pilot.aria" data-t="status.pilot"></span>
  <span class="ship-value" id="speed-text"></span>
  <span class="comlink" id="comlink-indicator">🔇</span>
</div>
<div class="vitals-row">
  <div class="gauge" id="gauge-hp">
    <div class="gauge-label"><span>❤️ <span data-t="status.hp"></span></span><span id="hp-text">0/0</span></div>
    <div class="gauge-bar" style="position:relative"><div class="gauge-fill hp" id="hp-fill" style="width:0%"></div><div class="wimpy-tick" id="wimpy-tick"></div></div>
  </div>
  <div class="gauge" id="gauge-mv">
    <div class="gauge-label"><span>🏃 <span data-t="status.mv"></span></span><span id="mv-text">0/0</span></div>
    <div class="gauge-bar"><div class="gauge-fill mv" id="mv-fill" style="width:0%"></div></div>
  </div>
  <div class="gauge" id="gauge-force" style="display:none">
    <div class="gauge-label"><span>✨ <span data-t="status.force"></span></span><span id="force-text">0/0</span></div>
    <div class="gauge-bar"><div class="gauge-fill force" id="force-fill" style="width:0%"></div></div>
  </div>
</div>
<div class="opponent-bar" id="opponent-bar">
  <span id="target-name" style="color:var(--lotj-muted)"></span>
  <div class="gauge-bar" style="flex:1"><div class="gauge-fill" id="target-fill" style="width:0%;background:var(--lotj-danger)"></div></div>
  <span id="target-pct" style="font-size:0.8em"></span>
</div>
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
  mudforge.send("ready", { widget: "lotj-status-bar" });
  LotjOnMessage(function(data) {
    if (data.event === "vitals" && data.view) updateVitals(data.view);
    if (data.event === "shipVisible") {
      if (data.visible === false) {
        var row = document.getElementById("ship-row");
        if (row) row.classList.remove("visible");
      } else {
        updateShipRow(data.hud);
      }
    }
    if (data.event === "enemyInfo") updateOpponent(data.visible, data.enemy);
    if (data.event === "comlink" && data.channel) updateComlink(data.channel);
    if (data.event === "i18n") {
      LotjI18n.set(data.lang, data.strings);
      speed(lastSpeed);
      if (lastChannel) updateComlink(lastChannel);
    }
  });
  var lastSpeed = "N/A", lastChannel = null;
  function speed(value) {
    lastSpeed = value;
    document.getElementById("speed-text").textContent = LotjI18n.t("status.speed", { value: value });
  }
  speed(lastSpeed);
  function setGauge(name, g) {
    document.getElementById(name + "-fill").style.width = (g ? g.pct : 0) + "%";
    document.getElementById(name + "-text").textContent = g ? g.text : "";
  }
  function updateVitals(v) {
    setGauge("hp", v.hp);
    setGauge("mv", v.move);
    var fg = document.getElementById("gauge-force");
    fg.style.display = v.force ? "flex" : "none";
    if (v.force) setGauge("force", v.force);
    var tick = document.getElementById("wimpy-tick");
    if (v.wimpyPct === undefined || v.wimpyPct === null) { tick.style.opacity = "0"; }
    else { tick.style.left = v.wimpyPct + "%"; tick.style.opacity = "1"; }
  }
  function updateShipRow(hud) {
    document.getElementById("ship-row").classList.add("visible");
    if (!hud) return;
    (hud.gauges || []).forEach(function(g) {
      var fill = document.getElementById(g.id + "-fill"), text = document.getElementById(g.id + "-text");
      if (!fill || !text) return;
      fill.style.width = (g.pct === undefined || g.pct === null ? 0 : g.pct) + "%";
      text.textContent = g.text;
    });
    if (hud.speedValue) speed(hud.speedValue);
    document.getElementById("pilot-light").className = hud.piloting ? "pilot on" : "pilot";
  }
  function updateOpponent(visible, enemy) {
    var bar = document.getElementById("opponent-bar");
    if (!visible || !enemy) { bar.classList.remove("visible"); return; }
    bar.classList.add("visible");
    document.getElementById("target-name").textContent = enemy.name;
    document.getElementById("target-fill").style.width = enemy.pct + "%";
    document.getElementById("target-pct").textContent = enemy.pct + "%";
  }
  function updateComlink(channel) {
    var el = document.getElementById("comlink-indicator");
    lastChannel = channel;
    if (channel.active) { el.textContent = "📡 " + (channel.name || ""); el.className = "comlink"; }
    else { el.textContent = "🔇 " + LotjI18n.t("status.muted"); el.className = "comlink"; }
  }
</script>
</body></html>]]
  if localize then html = localize(html) end
  setWidgetProperty(statusBar, "content", skin and skin.apply(html) or html)

  -- Register luamsg handler for bound value updates
  -- NOTE: Do NOT call setWidgetProperty("content", ...) in the "ready" handler.
  -- That would reload the iframe, firing "ready" again endlessly.
  -- Push state via sendWidgetMessage instead (see onGMCPUpdate handlers below).
end

-- GMCP handlers (HUD-01): each packet is merged and turned into a view by the
-- HUD rules (src/domain/vitals-hud.lua, src/domain/ship-hud.lua); the page only draws.
function onGMCPUpdateCharVitals(data)
  if not statusBar then return end
  if type(data) == "table" then
    data = { hp = data.hp, maxHp = data.maxHp, move = data.move, maxMove = data.maxMove,
      mana = data.mana, maxMana = data.maxMana, wimpy = data.wimpy }
  end
  vitalsState = rules.vitals.merge(vitalsState, data)
  if vitalsState then sendWidgetMessage(statusBar, { event = "vitals", view = rules.vitals.view(vitalsState) }) end
end

-- SHIP-01: Ship.Info packets are merged by the ship HUD rules
-- (src/domain/ship-hud.lua); an empty packet hides the ship row.
function onGMCPUpdateShipInfo(data)
  if not statusBar then return end
  if type(data) == "table" and next(data) ~= nil then
    data = { shield = data.shield, maxShield = data.maxShield, hull = data.hull, maxHull = data.maxHull,
      energy = data.energy, maxEnergy = data.maxEnergy, piloting = data.piloting,
      speed = data.speed, maxSpeed = data.maxSpeed, posX = data.posX, posY = data.posY, posZ = data.posZ }
  end
  shipState = rules.ship.merge(shipState, data)
  if not shipState then
    sendWidgetMessage(statusBar, { event = "shipVisible", visible = false })
    return
  end
  sendWidgetMessage(statusBar, { event = "shipVisible", visible = true, ship = shipState, hud = rules.ship.view(shipState) })
end

-- Connect/disconnect: forget vitals, opponent and ship until the next packets.
function resetStatusBarShip()
  shipState, vitalsState = nil, nil
  if not statusBar then return end
  sendWidgetMessage(statusBar, { event = "shipVisible", visible = false })
  sendWidgetMessage(statusBar, { event = "enemyInfo", visible = false })
end

function onGMCPUpdateCharEnemy(data)
  if not statusBar then return end
  local enemy = rules.vitals.enemy(data)
  sendWidgetMessage(statusBar, { event = "enemyInfo", visible = enemy ~= nil, enemy = enemy })
end

function onGMCPUpdateCharChat(data)
  if not statusBar then return end
  sendWidgetMessage(statusBar, { event = "comlink", channel = {
    name = data.commChannel or "",
    active = data.commEncrypt or false,
  }})
end

return {
  init = initStatusBar,
  onGMCPUpdateCharVitals = onGMCPUpdateCharVitals,
  onGMCPUpdateShipInfo = onGMCPUpdateShipInfo,
  reset = resetStatusBarShip,
  onGMCPUpdateCharEnemy = onGMCPUpdateCharEnemy,
  onGMCPUpdateCharChat = onGMCPUpdateCharChat,
}