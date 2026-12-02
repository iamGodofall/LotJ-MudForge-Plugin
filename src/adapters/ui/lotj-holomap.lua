-- lotj-holomap.lua
-- Holomap (HOLOMAP): our own map window, a blue isometric hologram drawn in
-- SVG inside a kit console window. It reads the current area and floor
-- through the Mapper API (getAreaRooms, getMapRoom, getRoomSymbol), merges the
-- upstream starter map into MudForge's map on the map's first load
-- (importMapJson with merge), and walks on click through the ground mapper.
-- It adds no Room.Info listener: the ground map's listener feeds roomInfo.
-- A floating window (kit `floating`): no native title bar or drag, so it
-- never docks into MudForge's tiled layout; the casing head drags it.

-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local registerCommand = host.registerCommand or registerCommand
local onMapReady = host.onMapReady or onMapReady
local onMapUpdate = host.onMapUpdate or onMapUpdate
local roomExists = host.roomExists or roomExists
local getMapRoom = host.getMapRoom or getMapRoom
local getAreaRooms = host.getAreaRooms or getAreaRooms
local getRoomSymbol = host.getRoomSymbol or getRoomSymbol
local getPlayerRoom = host.getPlayerRoom or getPlayerRoom
local importMapJson = host.importMapJson or importMapJson

local BODY = [==[
<div class="case">
  <div id="holo-head" class="head" data-grip><span>HOLOMAP</span><span class="grip-lines"></span>
    <span id="holo-meta" class="dim-ink">-</span></div>
  <div class="bezel"><div class="crt holo"><div class="holo-stage">
    <svg id="holo-svg" class="holo-svg" viewBox="0 0 48 48" preserveAspectRatio="xMidYMid meet" role="img" aria-label="Area map">
      <defs><filter id="holo-glow"><feGaussianBlur stdDeviation="1.2" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs>
      <g id="holo-links" class="links"></g>
      <g id="holo-trail"></g>
      <g id="holo-rooms" filter="url(#holo-glow)"></g>
    </svg>
    <div id="holo-empty" class="holo-empty" hidden>NO MAP DATA · WALK TO MAP THIS AREA</div>
    <div id="holo-floors" class="holo-floors" role="group" aria-label="Floor"></div>
    <div class="legend-wrap"><button id="holo-legend-btn" class="legend-btn" type="button">LEGEND</button>
      <div id="holo-legend" class="legend" role="list"></div></div>
    <div id="holo-tip" class="holo-tip" role="tooltip" hidden></div>
  </div></div></div>
  <div class="keys">
    <span class="gap"></span>
    <button class="key white" type="button" data-window="dock"><span class="lbl">DOCK</span><span class="well"><span class="cap"></span></span></button>
    <button class="key red" type="button" data-window="off"><span class="lbl">OFF</span><span class="well"><span class="cap"></span></span></button>
  </div>
</div>
]==]

-- The hologram keeps its own blue whatever the console theme: a projection,
-- not a phosphor screen.
local CSS = [==[
.dim-ink{color:var(--hull-ink);font-size:10px;text-transform:uppercase}
#holo-head{cursor:grab;touch-action:none}
.gap{flex:1}
.holo{--ph:#6fd8ff;--ph-hi:#d4f6ff;--ph-dim:#3f8fb8;--ph-edge:#1d5378;--ph-glow:rgba(95,212,255,.55);
  --scr-1:#072640;--scr-2:#03121f;--scr-3:#01060c}
.holo-stage{position:relative;flex:1;min-height:0;overflow:hidden;
  background:
    repeating-linear-gradient(30deg,rgba(111,216,255,.07) 0 1px,transparent 1px 18px),
    repeating-linear-gradient(150deg,rgba(111,216,255,.07) 0 1px,transparent 1px 18px),
    radial-gradient(ellipse at 50% 60%,rgba(111,216,255,.18),transparent 70%);
  animation:holo-flicker 6s infinite}
.holo-svg{position:absolute;inset:6px 34px 22px 6px;width:calc(100% - 40px);height:calc(100% - 28px)}
.links line{stroke:#4fb8e8;stroke-width:1.1;opacity:.75}
.trail{stroke:#d4f6ff;stroke-width:1.4;stroke-dasharray:1.5 2.5;stroke-linecap:round;fill:none}
.trail.age-1{opacity:.85}.trail.age-2{opacity:.5}.trail.age-3{opacity:.22}
.room{cursor:pointer}
.room polygon{fill:rgba(111,216,255,.22);stroke:#6fd8ff;stroke-width:.9}
.room:hover polygon{fill:rgba(212,246,255,.5);stroke:#fff}
.room.here polygon{fill:#d4f6ff;stroke:#fff}
.room.far polygon{opacity:.35}.links line.far{opacity:.22}.links line.v{stroke-dasharray:2 2}
.room text{font:7px "Share Tech Mono",Consolas,monospace;text-anchor:middle;pointer-events:none}
.room .stair{fill:#9fe6ff;font-size:5px}
.pulse{fill:none;stroke:#fff;stroke-width:.8;animation:holo-pulse 1.6s ease-out infinite;transform-box:fill-box;
  transform-origin:center}
.holo-empty{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;color:var(--ph-dim);
  letter-spacing:1px}
.holo-floors{position:absolute;top:6px;right:6px;display:flex;flex-direction:column;gap:3px}
.holo-floors button{min-width:24px;border:1px solid var(--ph-edge);background:rgba(3,18,31,.7);color:var(--ph-dim);
  padding:1px 3px;cursor:pointer;font-size:10px}
.holo-floors button[aria-pressed="true"]{color:#01060c;background:var(--ph);box-shadow:0 0 8px var(--ph-glow);
  text-shadow:none}
.legend-wrap{position:absolute;left:6px;bottom:4px}
.legend-btn{border:1px solid rgba(111,216,255,.35);background:rgba(111,216,255,.08);color:var(--ph);opacity:.55;
  padding:1px 6px;font-size:9px;letter-spacing:1px;cursor:help}
.legend-wrap:hover .legend-btn,.legend-btn:focus-visible{opacity:1}
.legend{display:none;position:absolute;left:0;bottom:18px;min-width:170px;padding:5px 7px;
  background:rgba(3,18,31,.88);border:1px solid var(--ph-edge);box-shadow:0 0 10px var(--ph-glow)}
.legend-wrap:hover .legend,.legend-wrap:focus-within .legend{display:block}
.legend-row{display:flex;gap:6px;font-size:10px;line-height:14px}
.legend-row b{width:10px;text-align:center}
.holo-tip{position:fixed;z-index:3;padding:1px 6px;pointer-events:none;white-space:nowrap;color:var(--ph-hi);
  background:rgba(3,18,31,.9);border:1px solid var(--ph-edge);box-shadow:0 0 8px var(--ph-glow)}
@keyframes holo-pulse{0%{transform:scale(.6);opacity:1}100%{transform:scale(1.8);opacity:0}}
@keyframes holo-flicker{0%,96%,100%{opacity:1}97%{opacity:.85}98%{opacity:1}99%{opacity:.9}}
@media (prefers-reduced-motion:reduce){.holo-stage,.pulse{animation:none}}
]==]

local SCRIPT = [==[<script>
(function () {
  var SVG = "http://www.w3.org/2000/svg";
  var BASE = "#6fd8ff";
  var svgEl = document.getElementById("holo-svg");
  var metaEl = document.getElementById("holo-meta");
  var linksEl = document.getElementById("holo-links");
  var trailEl = document.getElementById("holo-trail");
  var roomsEl = document.getElementById("holo-rooms");
  var emptyEl = document.getElementById("holo-empty");
  var floorsEl = document.getElementById("holo-floors");
  var legendEl = document.getElementById("holo-legend");
  var tipEl = document.getElementById("holo-tip");

  function el(tag, attrs) {
    var node = document.createElementNS(SVG, tag);
    for (var key in attrs) node.setAttribute(key, attrs[key]);
    return node;
  }
  function glyph(x, y, text, cls, fill) {
    var node = el("text", { x: x, y: y, "class": cls, fill: fill });
    node.textContent = text;
    return node;
  }
  function tip(text, event) {
    tipEl.textContent = text;
    tipEl.style.left = (event.clientX + 12) + "px";
    tipEl.style.top = (event.clientY + 12) + "px";
    tipEl.hidden = false;
  }
  function room(node, current) {
    var x = node.sx, y = node.sy;
    var g = el("g", { "class": "room" + (node.num === current ? " here" : "") + (node.far ? " far" : ""), "data-vnum": node.num });
    g.appendChild(el("polygon", { points: (x - 7) + "," + y + " " + x + "," + (y - 4) + " " + (x + 7) + "," + y + " " + x + "," + (y + 4) }));
    if (node.num === current) g.appendChild(el("ellipse", { "class": "pulse", cx: x, cy: y, rx: 9, ry: 5 }));
    if (node.symbol) g.appendChild(glyph(x, y - 6, node.symbol, "sym", node.color || BASE));
    if (node.up) g.appendChild(glyph(x + 8, y - 2, "▲", "stair", BASE));
    if (node.down) g.appendChild(glyph(x + 8, y + 5, "▼", "stair", BASE));
    var label = node.name + " · #" + node.num;
    g.addEventListener("pointerenter", function (event) { tip(label, event); });
    g.addEventListener("pointermove", function (event) { tip(label, event); });
    g.addEventListener("pointerleave", function () { tipEl.hidden = true; });
    g.addEventListener("click", function () { LotjUi.send("walk", { vnum: node.num }); });
    return g;
  }

  function render(view) {
    var meta = [];
    if (view.area) meta.push(String(view.area).toUpperCase());
    if (view.current !== undefined && view.current !== null) meta.push("#" + view.current);
    metaEl.textContent = meta.length ? meta.join(" · ") : "-";
    svgEl.setAttribute("viewBox", "0 0 " + (view.width || 48) + " " + (view.height || 48));
    linksEl.textContent = ""; trailEl.textContent = ""; roomsEl.textContent = ""; floorsEl.textContent = "";
    tipEl.hidden = true;
    (view.links || []).forEach(function (link) {
      linksEl.appendChild(el("line", { "class": (link.far ? "far" : "") + (link.vertical ? " v" : ""), x1: link.x1, y1: link.y1, x2: link.x2, y2: link.y2 }));
    });
    (view.trail || []).forEach(function (step) {
      trailEl.appendChild(el("line", { "class": "trail age-" + step.age, x1: step.x1, y1: step.y1, x2: step.x2, y2: step.y2 }));
    });
    var nodes = view.nodes || [];
    nodes.forEach(function (node) { roomsEl.appendChild(room(node, view.current)); });
    emptyEl.hidden = nodes.length > 0;
    (view.floors || []).forEach(function (z) {
      var button = document.createElement("button");
      button.setAttribute("type", "button");
      button.setAttribute("aria-pressed", z === view.floor ? "true" : "false");
      button.setAttribute("title", "Floor " + z);
      button.textContent = z > 0 ? "+" + z : String(z);
      button.addEventListener("click", function () { LotjUi.send("floor", { z: z }); });
      floorsEl.appendChild(button);
    });
  }

  function renderLegend(list) {
    legendEl.textContent = "";
    list.forEach(function (entry) {
      var row = document.createElement("div");
      row.className = "legend-row";
      row.setAttribute("role", "listitem");
      var symbol = document.createElement("b");
      symbol.textContent = entry.symbol;
      symbol.style.color = entry.color;
      var label = document.createElement("span");
      label.textContent = entry.label;
      row.appendChild(symbol);
      row.appendChild(label);
      legendEl.appendChild(row);
    });
  }

  LotjOnMessage(function (message) {
    if (LotjUi.handle(message) || !message) return;
    if (message.event === "view") render(message.view || {});
    else if (message.event === "legend") renderLegend(message.legend || []);
  });
  LotjUi.grip(document.getElementById("holo-head"));
  LotjUi.bindWindow();
  LotjUi.send("ready", {});
})();
</script>]==]

-- The holomap's map port (src/application/holomap.lua) on the Mapper API.
-- Reads wait for onMapReady (guide §11.5 rule 1); lists are 0-indexed, so
-- they are read with ipairs (rule 2).
local ready = false
local port = {
  exists = function(vnum) return ready and roomExists(vnum) == true end,
  room = function(vnum)
    if not ready then return nil end
    return getMapRoom(vnum)
  end,
  areaRooms = function(area)
    local list = {}
    for _, vnum in ipairs(ready and getAreaRooms(area) or {}) do list[#list + 1] = vnum end
    return list
  end,
  symbol = function(vnum)
    local found = ready and getRoomSymbol(vnum)
    return type(found) == "table" and found.symbol or nil
  end,
  player = function() return getPlayerRoom() end,
  import = function(data, done) importMapJson(json.encode(data), done, { merge = true }) end,
}

-- ports: kit, font, theme, dock, aurebesh, position, legend (domain LEGEND),
-- native() opens MudForge's own map widget, newApp(map, publish) → holomap use case.
local function create(ports)
  local window, last
  local app = ports.newApp(port, function(view)
    last = view
    if window then window.post({ event = "view", view = view }) end
  end)
  window = ports.kit.window({
    name = "lotj-holomap", title = "LOTJ Holomap", label = "MAP",
    position = ports.position or { x = 20, y = 60 }, size = { width = 440, height = 360 },
    zIndex = 17, visible = false, floating = true,
    font = ports.font, theme = ports.theme, css = CSS, body = BODY, script = SCRIPT, dock = ports.dock,
    aurebesh = ports.aurebesh,
    onMessage = function(event, data)
      if event == "ready" then
        window.post({ event = "legend", legend = ports.legend })
        window.post({ event = "view", view = last or app.snapshot() })
      elseif event == "floor" then
        app.floor(data.z)
      elseif event == "walk" then
        app.click(data.vnum)
      end
    end,
  })
  if not window then return nil end

  onMapReady(function()
    ready = true
    app.mapReady()
  end)
  onMapUpdate(function() app.mapUpdated() end)

  local function open()
    if ports.dock then ports.dock.remove(window.id) end
    window.show()
  end
  registerCommand("lotj-map", function(args)
    if type(args) == "string" and args:match("^%s*native%s*$") then
      if ports.native then ports.native() end
    else
      open()
    end
  end, "Open the LOTJ holomap (lotj-map) or MudForge's own map (lotj-map native)")
  return { id = window.id, app = app, script = window.script, open = open, show = open, roomInfo = app.roomInfo }
end

return { create = create, port = port }
