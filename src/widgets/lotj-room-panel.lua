-- lotj-room-panel.lua
-- Room panel (ROOM-01): a fixed console window with the room name, its
-- description and one button per exit. Name and exits come from Room.Info;
-- the description is read from the game lines after the room name, and while
-- this window is open it leaves the terminal (setting room_panel_gag).

-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local registerCommand = host.registerCommand or registerCommand

local BODY = [==[
<div class="case">
  <div class="head" data-grip><span>ROOM</span><span class="grip-lines"></span>
    <span id="room-meta" class="dim-ink">-</span></div>
  <div class="bezel"><div class="crt"><div class="screen">
    <div id="room-name" class="room-name">NO ROOM DATA</div>
    <div id="room-desc" class="room-desc" aria-live="polite"></div>
    <div class="dim">EXITS</div>
    <div id="room-exits" class="room-exits"></div>
  </div></div></div>
  <div class="keys">
    <span class="gap"></span>
    <button class="key white" type="button" data-window="dock"><span class="lbl">DOCK</span><span class="well"><span class="cap"></span></span></button>
    <button class="key red" type="button" data-window="off"><span class="lbl">OFF</span><span class="well"><span class="cap"></span></span></button>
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
]==]

local SCRIPT = [==[<script>
(function () {
  var nameEl = document.getElementById("room-name");
  var metaEl = document.getElementById("room-meta");
  var descEl = document.getElementById("room-desc");
  var exitsEl = document.getElementById("room-exits");

  function render(room) {
    nameEl.textContent = room.name || "NO ROOM DATA";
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
    exitsEl.textContent = "";
    (room.exits || []).forEach(function (exit) {
      var button = document.createElement("button");
      button.className = "soft";
      button.setAttribute("type", "button");
      button.setAttribute("data-dir", exit.dir);
      button.setAttribute("title", exit.dir);
      button.textContent = String(exit.short).toUpperCase();
      button.addEventListener("click", function () { LotjUi.send("move", { dir: exit.dir }); });
      exitsEl.appendChild(button);
    });
  }

  mudforge.onMessage(function (message) {
    if (LotjUi.handle(message) || !message) return;
    if (message.event === "room") render(message.room || {});
  });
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
    name = "lotj-room-panel", title = "LOTJ Room", label = "ROOM",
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

  registerCommand("lotj-room", function()
    if ports.dock then ports.dock.remove(window.id) end
    window.show()
  end, "Open the LOTJ room panel")
  return { id = window.id, app = app, script = window.script,
    observeRoom = app.observeRoom, readLine = app.readLine }
end

return { create = create }
