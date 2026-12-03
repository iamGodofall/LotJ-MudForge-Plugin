-- lotj-settings-pad.lua
-- SETTINGS pad (UI-12): the plugin switches as rows the player toggles, each
-- with its tip, and RESTORE DEFAULTS. Values are stored per world by the
-- settings use case and apply at once; the SETTINGS launcher key and
-- `lotj-settings` open it.

-- Host port (QA-07): the DEV harness supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local registerCommand = host.registerCommand or registerCommand

local BODY = [==[
<div class="case">
  <div class="head" data-grip><span data-t="settings.head"></span><span class="grip-lines"></span>
    <span class="dim-ink"><span data-t="settings.changed"></span> <b id="changed">0</b></span></div>
  <div class="bezel"><div class="crt"><div class="screen">
    <div id="tabs" class="tabs" role="tablist" data-t-aria="settings.tabs"></div>
    <div id="rows" class="rows" data-scroll></div>
    <div id="readout" class="readout" aria-live="polite"></div>
    <div class="nav">
      <button class="soft" type="button" id="add" hidden data-t-tip="settings.chat.add.tip" data-t="settings.chat.add"></button>
      <span class="grow"></span>
      <button class="soft danger" type="button" id="reset" data-t-tip="settings.reset.tip" data-t="settings.reset"></button>
    </div>
  </div></div></div>
  <div class="keys">
    <span class="grow"></span>
    <button class="key white" type="button" data-window="dock" data-t-tip="kit.dock.tip"><span class="lbl" data-t="kit.dock"></span><span class="well"><span class="cap"></span></span></button>
    <button class="key red" type="button" data-window="off" data-t-tip="kit.off.tip"><span class="lbl" data-t="kit.off"></span><span class="well"><span class="cap"></span></span></button>
  </div>
</div>
]==]

-- Dense rows. GENERAL: NAME | what it does | ON/OFF. A switch away from its default
-- carries a ◆ so RESTORE DEFAULTS shows what it would undo.
local CSS = [==[
.dim-ink{color:var(--hull-ink);font-size:10px}
.screen{display:flex;flex-direction:column;min-height:0}
.rows{flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:2px;padding:4px 2px}
.set{display:grid;grid-template-columns:118px minmax(0,1fr) 34px;gap:8px;align-items:center;width:100%;
  border:1px solid var(--ph-edge);border-radius:3px;background:rgba(0,0,0,.35);color:var(--ph-dim);
  padding:3px 6px;font:inherit;text-align:left;cursor:pointer}
.set:hover,.set:focus-visible{border-color:var(--ph);outline:none;box-shadow:0 0 6px var(--ph-glow)}
.set .nm{color:var(--ph);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.set .lb{font-size:11px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.set .st{text-align:center;font-size:10px;border:1px solid var(--ph-edge);border-radius:2px;padding:1px 0}
.set.on .st{background:var(--ph);color:var(--scr-3);text-shadow:none;box-shadow:0 0 6px var(--ph-glow)}
.set.moved .nm::before{content:"◆ ";color:var(--ph-hi)}
/* KEYS and TEXT: NAME | colour well | #HEX | DEFAULT. */
.pick{display:grid;grid-template-columns:118px 46px minmax(0,1fr) auto;gap:8px;align-items:center;
  border:1px solid var(--ph-edge);border-radius:3px;background:rgba(0,0,0,.35);padding:3px 6px}
.pick .nm{color:var(--ph);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.pick.moved .nm::before{content:"◆ ";color:var(--ph-hi)}
.pick input{width:46px;height:20px;padding:0;border:1px solid var(--ph-edge);background:none;cursor:pointer}
.pick .hex{font-size:11px;color:var(--ph-dim)}
.pick .soft{padding:1px 7px;font-size:10px}
.pick .soft:disabled{opacity:.35;cursor:default}
/* CHAT: NAME | a chip per channel | remove. */
.chat{display:grid;grid-template-columns:110px minmax(0,1fr) auto;gap:8px;align-items:center;
  border:1px solid var(--ph-edge);border-radius:3px;background:rgba(0,0,0,.35);padding:3px 6px}
.chat input{min-width:0;font:inherit;font-size:11px;color:var(--ph);background:rgba(0,0,0,.4);
  border:1px solid var(--ph-edge);border-radius:2px;padding:1px 4px}
.chat input::placeholder{color:var(--ph-dim)}
.chat .chips{display:flex;gap:3px;flex-wrap:wrap}
.chip{font:inherit;font-size:10px;padding:1px 5px;border:1px solid var(--ph-edge);border-radius:2px;
  background:none;color:var(--ph-dim);cursor:pointer}
.chip.on{background:var(--ph);color:var(--scr-3)}
.chat .soft{padding:1px 6px;font-size:10px}
.readout{border-top:1px solid var(--ph-edge);padding-top:4px;color:var(--ph-dim);font-size:11px;min-height:14px}
.nav{display:flex;gap:6px;align-items:center;margin-top:4px}
.grow{flex:1}
]==]

local SCRIPT = [==[<script>
(function () {
  var $ = function (id) { return document.getElementById(id); };
  var t = function (key) { return LotjI18n.t(key); };

  function el(tag, cls, text) {
    var node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text !== undefined) node.textContent = text;
    if (tag === "button") node.type = "button";
    return node;
  }

  function row(item) {
    var button = el("button", "set" + (item.on ? " on" : "") + (item.on !== item.default ? " moved" : ""));
    button.setAttribute("role", "switch");
    button.setAttribute("aria-checked", item.on ? "true" : "false");
    button.setAttribute("data-tip", item.tip);
    button.appendChild(el("span", "nm", item.name));
    button.appendChild(el("span", "lb", item.label));
    button.appendChild(el("span", "st", t(item.on ? "settings.on" : "settings.off")));
    button.addEventListener("click", function () { LotjUi.send("toggle", { key: item.key }); });
    return button;
  }

  // pick(group, item): a colour row (UI-12); the colour input takes lower case.
  function pick(group, item) {
    var box = el("div", "pick" + (item.changed ? " moved" : ""));
    box.appendChild(el("span", "nm", item.name));
    var input = el("input");
    input.setAttribute("type", "color");
    input.setAttribute("aria-label", item.name);
    input.value = item.value.toLowerCase();
    input.addEventListener("change", function () { LotjUi.send("color", { group: group, id: item.id, value: input.value }); });
    box.appendChild(input);
    box.appendChild(el("span", "hex", item.value));
    var back = el("button", "soft", t("settings.color.default"));
    back.setAttribute("data-tip", t("settings.color.default.tip"));
    back.disabled = !item.changed;
    back.addEventListener("click", function () { LotjUi.send("colorDefault", { group: group, id: item.id }); });
    box.appendChild(back);
    return box;
  }

  // chatRow(item): CHAT (UI-12), an RP LOG tab: its name, its channels, remove.
  function chatRow(item) {
    var box = el("div", "chat");
    var name = el("input");
    name.setAttribute("type", "text");
    name.setAttribute("maxlength", "12");
    name.setAttribute("aria-label", t("settings.chat.name"));
    name.setAttribute("data-tip", t("settings.chat.name.tip"));
    name.setAttribute("placeholder", item.label);
    name.value = item.name;
    name.addEventListener("change", function () { LotjUi.send("chatRename", { id: item.id, name: name.value }); });
    box.appendChild(name);
    var chips = el("span", "chips");
    item.channels.forEach(function (c) {
      var chip = el("button", "chip" + (c.on ? " on" : ""), c.label);
      chip.setAttribute("aria-pressed", c.on ? "true" : "false");
      chip.setAttribute("data-tip", t("settings.chat.channel.tip"));
      chip.addEventListener("click", function () { LotjUi.send("chatToggle", { id: item.id, channel: c.id }); });
      chips.appendChild(chip);
    });
    box.appendChild(chips);
    var drop = el("button", "soft danger", "✕");
    drop.setAttribute("aria-label", t("settings.chat.remove"));
    drop.setAttribute("data-tip", t("settings.chat.remove.tip"));
    drop.addEventListener("click", function () { LotjUi.send("chatRemove", { id: item.id }); });
    box.appendChild(drop);
    return box;
  }

  function render(view) {
    var tabs = $("tabs");
    tabs.textContent = "";
    view.tabs.forEach(function (tab) {
      var button = el("button", "tab" + (tab.id === view.tab ? " active" : ""), tab.label);
      button.setAttribute("role", "tab");
      button.setAttribute("aria-selected", tab.id === view.tab ? "true" : "false");
      button.addEventListener("click", function () { LotjUi.send("tab", { id: tab.id }); });
      tabs.appendChild(button);
    });
    var rows = $("rows");
    rows.textContent = "";
    if (view.tab === "general") view.general.forEach(function (item) { rows.appendChild(row(item)); });
    else if (view.tab === "chat") view.chat.forEach(function (item) { rows.appendChild(chatRow(item)); });
    else view[view.tab].forEach(function (item) { rows.appendChild(pick(view.tab, item)); });
    $("add").hidden = view.tab !== "chat";
    $("add").disabled = view.chatFull === true;
    $("changed").textContent = String(view.changed);
    $("reset").disabled = view.changed === 0;
    $("readout").textContent = view.note || "";
  }

  LotjOnMessage(function (message) {
    if (LotjUi.handle(message) || !message) return;
    if (message.event === "view") render(message);
  });
  $("reset").addEventListener("click", function () { LotjUi.send("reset", {}); });
  $("add").addEventListener("click", function () { LotjUi.send("chatAdd", {}); });
  // A new language: Lua sends the view again, in it.
  LotjI18n.onChange(function () { LotjUi.send("ready", {}); });
  LotjUi.bindWindow();
  LotjUi.send("ready", {});
})();
</script>]==]

-- ports: kit, font, theme, dock, position, aurebesh,
--        newApp({ publish, show }) -> settings pad use case
local function create(ports)
  local window
  local app = ports.newApp({
    publish = function(message) if window then window.post(message) end end,
    show = function()
      if not window then return end
      if ports.dock then ports.dock.remove(window.id) end
      window.show()
    end,
  })
  window = ports.kit.window({
    name = "lotj-settings", title = ports.kit.t("settings.window"), label = ports.kit.t("settings.label"),
    position = ports.position or { x = 140, y = 70 }, size = { width = 540, height = 420 },
    zIndex = 25, visible = false,
    font = ports.font, theme = ports.theme, css = CSS, body = BODY, script = SCRIPT, dock = ports.dock,
    aurebesh = ports.aurebesh,
    onMessage = function(event, data)
      if event == "ready" then
        app.ready()
      elseif event == "toggle" then
        app.toggle(data.key)
      elseif event == "reset" then
        app.reset()
      elseif event == "tab" then
        app.tab(data.id)
      elseif event == "color" then
        app.color(data.group, data.id, data.value)
      elseif event == "colorDefault" then
        app.colorDefault(data.group, data.id)
      elseif event == "chatAdd" then
        app.chatAdd()
      elseif event == "chatRename" then
        app.chatRename(data.id, data.name)
      elseif event == "chatToggle" then
        app.chatToggle(data.id, data.channel)
      elseif event == "chatRemove" then
        app.chatRemove(data.id)
      end
    end,
  })
  if not window then return nil end

  registerCommand("lotj-settings", app.open, ports.kit.t("settings.command"))
  return { id = window.id, open = app.open, script = window.script }
end

return { create = create }
