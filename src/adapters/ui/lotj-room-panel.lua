-- lotj-room-panel.lua
-- Room panel (ROOM-01): a fixed console window with the room name, its
-- description and one button per exit. Name and exits come from Room.Info;
-- the description is read from the game lines after the room name, and while
-- this window is open it leaves the terminal (setting room_panel_gag).
-- ROOM-04: status chips (ship, follow, taxi, dark room) and a red jolt when
-- the game refuses a move. Nothing is printed to the terminal.
-- ROOM-02: the lines under the exits line, each with a right-click menu
-- (mudforge.showMenu → menuselect) that prefills a command from the help.

-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local registerCommand = host.registerCommand or registerCommand
local registerWidgetEvent = host.registerWidgetEvent or registerWidgetEvent

local BODY = [==[
<div class="case">
  <div class="head" data-grip><span data-t="room.head"></span><span class="grip-lines"></span>
    <span id="room-meta" class="dim-ink">-</span></div>
  <div class="bezel"><div class="crt"><div id="room-screen" class="screen" data-scroll>
    <div id="room-status" class="room-status"></div>
    <div id="room-name" class="room-name" data-t="room.empty"></div>
    <div id="room-desc" class="room-desc" data-scroll aria-live="polite"></div>
    <div class="dim" data-t="room.exits"></div>
    <div id="room-exits" class="room-exits"></div>
    <div class="dim" data-t="room.here"></div>
    <div id="room-entities" class="room-entities" data-scroll></div>
  </div></div></div>
  <div class="keys">
    <span class="gap"></span>
    <button class="key white" type="button" data-window="dock" data-t-tip="kit.dock.tip"><span class="lbl" data-t="kit.dock"></span><span class="well"><span class="cap"></span></span></button>
    <button class="key red" type="button" data-window="off" data-t-tip="kit.off.tip"><span class="lbl" data-t="kit.off"></span><span class="well"><span class="cap"></span></span></button>
  </div>
</div>
]==]

local CSS = [==[
.dim-ink{color:var(--hull-ink);font-size:10px}
.screen{display:flex;flex-direction:column;gap:5px}
.room-name{color:var(--ph-hi);font-weight:bold;text-transform:uppercase}
.room-desc{flex:1;overflow:auto;min-height:40px}
.room-desc p{margin:0 0 3px 0}
.room-exits{display:flex;flex-wrap:wrap;gap:4px}
.gap{flex:1}
.room-entities{display:flex;flex-direction:column;gap:2px;max-height:90px;overflow:auto}
.entity{cursor:context-menu;padding:0 3px;border-left:2px solid var(--ph-edge)}
.entity:hover{color:var(--ph-hi);border-left-color:var(--ph-hi)}
.room-status{display:flex;flex-wrap:wrap;gap:4px;min-height:14px}
.chip{border:1px solid var(--ph-edge);padding:0 4px;font-size:10px;color:var(--ph-hi)}
.chip.warn{color:#ffb13b;border-color:#ffb13b}
.screen.dark .room-desc,.screen.dark .room-name{opacity:.35}
@keyframes lotj-bump{0%{transform:translateX(0);box-shadow:inset 0 0 0 2px #ff4d3b}
25%{transform:translateX(-3px)}50%{transform:translateX(3px)}100%{transform:translateX(0);box-shadow:none}}
.screen.bump-a{animation:lotj-bump .35s ease-out}
.screen.bump-b{animation:lotj-bump .35s ease-out}
]==]

local SCRIPT = [==[<script>
(function () {
  var nameEl = document.getElementById("room-name");
  var metaEl = document.getElementById("room-meta");
  var descEl = document.getElementById("room-desc");
  var exitsEl = document.getElementById("room-exits");
  var screenEl = document.getElementById("room-screen");
  var statusEl = document.getElementById("room-status");
  var entitiesEl = document.getElementById("room-entities");
  var lastEffect = 0;

  function menuFor(text, index, actions) {
    var items = [{ type: "label", text: text }, { type: "separator" }];
    actions.forEach(function (action) {
      items.push({ type: "item", id: action.id + ":" + index, text: action.command + " …  (" + action.syntax + ")" });
    });
    return items;
  }
  function renderEntities(list, actions) {
    entitiesEl.textContent = "";
    list.forEach(function (text, i) {
      var row = document.createElement("div");
      row.className = "entity";
      row.textContent = text;
      function open(event) {
        event.preventDefault();
        mudforge.showMenu(menuFor(text, i + 1, actions), event);
      }
      row.addEventListener("contextmenu", open);
      row.addEventListener("click", open);
      entitiesEl.appendChild(row);
    });
  }

  function chip(text, warn) {
    var el = document.createElement("span");
    el.className = warn ? "chip warn" : "chip";
    el.textContent = text;
    statusEl.appendChild(el);
  }
  function renderStatus(status, effect) {
    statusEl.textContent = "";
    if (status.ship) chip(LotjI18n.t("room.ship", { name: status.ship }));
    else if (status.aboard) chip(LotjI18n.t("room.aboard"));
    if (status.following) chip(LotjI18n.t("room.follow", { name: status.following }));
    if (status.taxi) chip(LotjI18n.t("room.taxi"));
    if (status.dark) chip(LotjI18n.t("room.dark"), true);
    if (status.dark) screenEl.classList.add("dark"); else screenEl.classList.remove("dark");
    if (effect && effect.seq !== lastEffect) {
      lastEffect = effect.seq;
      var next = screenEl.classList.contains("bump-a") ? "bump-b" : "bump-a";
      screenEl.classList.remove("bump-a"); screenEl.classList.remove("bump-b");
      screenEl.classList.add(next);
      screenEl.setAttribute("title", effect.reason || "");
    }
  }

  function render(room) {
    nameEl.textContent = room.name || LotjI18n.t("room.empty");
    var meta = [];
    if (room.planet) meta.push(String(room.planet).toUpperCase());
    if (room.vnum !== undefined && room.vnum !== null) meta.push("#" + room.vnum);
    metaEl.textContent = meta.length ? meta.join(" · ") : "-";
    descEl.textContent = "";
    (room.description || []).forEach(function (line) {
      var p = document.createElement("p");
      p.textContent = line;
      descEl.appendChild(p);
    });
    renderStatus(room.status || {}, room.effect);
    renderEntities(room.entities || [], room.actions || []);
    exitsEl.textContent = "";
    (room.exits || []).forEach(function (exit) {
      var button = document.createElement("button");
      button.className = "soft";
      button.setAttribute("type", "button");
      button.setAttribute("data-dir", exit.dir);
      button.setAttribute("title", exit.dir + (exit.name ? " · " + exit.name : ""));
      // LotJ names a destination "Room | Area": the key shows the room, the tooltip all of it. i18n-ok
      var place = exit.name ? String(exit.name).split("|")[0].trim() : "";
      button.textContent = String(exit.short).toUpperCase() + (place ? " · " + place : "");
      button.addEventListener("click", function () { LotjUi.send("move", { dir: exit.dir }); });
      exitsEl.appendChild(button);
    });
  }

  LotjOnMessage(function (message) {
    if (LotjUi.handle(message) || !message) return;
    if (message.event === "room") render(message.room || {});
  });
  // A new language: Lua sends the room again.
  LotjI18n.onChange(function () { LotjUi.send("ready", {}); });
  LotjUi.bindWindow();
  LotjUi.send("ready", {});
})();
</script>]==]

-- ports: kit, font, theme, dock, aurebesh, position, newApp(publish, shown)
-- → room-panel use case, where shown() says whether this window is on screen.
local function create(ports)
  local window, app, last
  local function shown()
    return window ~= nil and getWidgetProperty(window.id, "visible") == true
  end
  app = ports.newApp(function(snapshot)
    last = snapshot
    if window then window.post({ event = "room", room = snapshot }) end
  end, shown)
  window = ports.kit.window({
    name = "lotj-room-panel", title = ports.kit.t("room.window"), label = ports.kit.t("room.label"),
    position = ports.position or { x = 20, y = 60 }, size = { width = 360, height = 300 },
    zIndex = 16, visible = true,
    font = ports.font, theme = ports.theme, css = CSS, body = BODY, script = SCRIPT, dock = ports.dock,
    aurebesh = ports.aurebesh,
    onMessage = function(event, data)
      if event == "ready" then
        window.post({ event = "room", room = last or app.snapshot() })
      elseif event == "move" then
        app.move(data.dir)
      end
    end,
  })
  if not window then return nil end
  registerWidgetEvent(window.id, "menuselect", function(data)
    app.menu(type(data) == "table" and data.id or nil)
  end)

  local function open()
    if ports.dock then ports.dock.remove(window.id) end
    window.show()
  end
  registerCommand("lotj-room", open, ports.kit.t("room.command"))
  return { id = window.id, app = app, script = window.script, show = open,
    observeRoom = app.observeRoom, readLine = app.readLine }
end

return { create = create }
