-- lotj-holomap.lua
-- Holomap (HOLOMAP): our own map window, a 3D hologram drawn by
-- three.js (LotjGfx.holo, src/adapters/ui/lotj-graphics.lua: the same map as
-- the deck's, in the deck theme's holo colours; blue without them) inside a
-- kit console window: closed room boxes on stacked
-- floors; drag pans, right-drag turns, the wheel zooms. It reads the current area and floor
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
  <div id="holo-head" class="head" data-grip><span data-t="holomap.head"></span><span class="grip-lines"></span>
    <span id="holo-meta" class="dim-ink">-</span></div>
  <div class="bezel"><div class="crt holo"><div class="holo-stage">
    <div id="holo-view" class="holo-view" role="img" data-t-aria="deck.map.aria"></div>
    <div id="holo-empty" class="holo-empty" hidden data-t="holomap.empty"></div>
    <div id="holo-offline" class="holo-empty" hidden data-t="deck.map.offline"></div>
    <div id="holo-floors" class="holo-floors" role="group" data-t-aria="holomap.floors"></div>
    <div class="legend-wrap"><button id="holo-legend-btn" data-t-tip="deck.legend.tip" class="legend-btn" type="button" data-t="deck.legend"></button>
      <div id="holo-legend" class="legend" role="list"></div></div>
  </div></div></div>
  <div class="keys">
    <span class="gap"></span>
    <button class="key white" type="button" data-window="dock" data-t-tip="kit.dock.tip"><span class="lbl" data-t="kit.dock"></span><span class="well"><span class="cap"></span></span></button>
    <button class="key red" type="button" data-window="off" data-t-tip="kit.off.tip"><span class="lbl" data-t="kit.off"></span><span class="well"><span class="cap"></span></span></button>
  </div>
</div>
]==]

-- The hologram is a projection, not a phosphor screen: it takes the deck
-- theme's holo screen (holo-* tokens, src/domain/deck-themes.lua), blue
-- without one.
local CSS = [==[
.dim-ink{color:var(--hull-ink);font-size:10px;text-transform:uppercase}
#holo-head{cursor:grab;touch-action:none}
.gap{flex:1}
.holo{--ph:var(--holo-hi,#6fd8ff);--ph-hi:var(--holo-ink,#d4f6ff);--ph-dim:var(--holo-dim,#3f8fb8);
  --ph-edge:var(--holo-edge,#1d5378);--ph-glow:rgba(95,212,255,.55);
  --scr-1:var(--holo-bg1,#072640);--scr-2:var(--holo-bg2,#03121f);--scr-3:#01060c}
.holo-stage{position:relative;flex:1;min-height:0;overflow:hidden;
  background:
    repeating-linear-gradient(30deg,rgba(111,216,255,.07) 0 1px,transparent 1px 18px),
    repeating-linear-gradient(150deg,rgba(111,216,255,.07) 0 1px,transparent 1px 18px),
    radial-gradient(ellipse at 50% 60%,rgba(111,216,255,.18),transparent 70%);
  animation:holo-flicker 6s infinite}
.holo-view{position:absolute;inset:0}
.holo .holo-tag{color:var(--ph-dim)}.holo .holo-tag.stair,.holo .holo-tag.sym{color:var(--ph-hi)}
.holo-empty{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;color:var(--ph-dim);
  letter-spacing:1px}
.holo-floors{position:absolute;top:6px;right:6px;display:flex;flex-direction:column;gap:3px}
.holo-floors button{min-width:24px;border:1px solid var(--ph-edge);background:rgba(3,18,31,.7);color:var(--ph-dim);
  padding:1px 3px;cursor:pointer;font-size:10px}
.holo-floors button[aria-pressed="true"]{color:var(--scr-3);background:var(--ph);box-shadow:0 0 8px var(--ph-glow);
  text-shadow:none}
.legend-wrap{position:absolute;left:6px;bottom:4px}
.legend-btn{border:1px solid rgba(111,216,255,.35);background:rgba(111,216,255,.08);color:var(--ph);opacity:.55;
  padding:1px 6px;font-size:9px;letter-spacing:1px;cursor:help}
.legend-wrap:hover .legend-btn,.legend-btn:focus-visible{opacity:1}
.legend{display:none;position:absolute;left:0;bottom:18px;min-width:170px;padding:5px 7px;
  background:rgba(3,18,31,.88);border:1px solid var(--ph-edge);box-shadow:0 0 10px var(--ph-glow)}
.legend-wrap:hover .legend,.legend-wrap:focus-within .legend{display:block}
.legend-row{display:flex;gap:6px;font-size:10px;line-height:14px}
.legend-row b{display:inline-flex;gap:2px;min-width:12px;align-items:center}.legend-row b svg{width:12px;height:12px}
@keyframes holo-flicker{0%,96%,100%{opacity:1}97%{opacity:.85}98%{opacity:1}99%{opacity:.9}}
@media (prefers-reduced-motion:reduce){.holo-stage{animation:none}}
]==]

local SCRIPT = [==[<script>
(function () {
  // The map's colours: the deck theme's holo tokens, read where the kit puts
  // the theme (8-digit hex loses its alpha); the hologram's own blues (the
  // room you are in glows white) without them.
  function colours() {
    var cs = typeof getComputedStyle === "function" ? getComputedStyle(document.documentElement) : null;
    function v(name, fallback) {
      var x = cs ? String(cs.getPropertyValue(name) || "").trim() : "";
      return /^#[0-9a-f]{8}$/i.test(x) ? x.slice(0, 7) : x || fallback;
    }
    return { room: v("--map-top", "#0E4560"), edge: v("--map-edge", "#6FD8FF"), here: v("--map-here", "#D4F6FF"), hereEdge: "#FFFFFF",
      line: v("--holo-line", "#4FB8E8"), plate: v("--holo-hi", "#6FD8FF"), trail: v("--holo-trail", "#D4F6FF") };
  }
  var metaEl = document.getElementById("holo-meta");
  var emptyEl = document.getElementById("holo-empty");
  var offlineEl = document.getElementById("holo-offline");
  var floorsEl = document.getElementById("holo-floors");
  var legendEl = document.getElementById("holo-legend");
  var shown = null, lastShape = null;
  var map = LotjGfx.holo(document.getElementById("holo-view"), {
    colors: colours,
    onWalk: function (vnum) { LotjUi.send("walk", { vnum: vnum }); },
    onFail: function () { offlineEl.hidden = false; },
  });

  // centre(view, shape): where the camera looks: your room on the floor
  // shown, else the middle of that floor.
  function centre(view, shape) {
    var z = view.floor || 0, point = { gx: 0, gy: 0, z: z };
    shape.floors.forEach(function (f) { if (f.z === z) point = { gx: (f.x1 + f.x2) / 2, gy: (f.y1 + f.y2) / 2, z: z }; });
    shape.rooms.forEach(function (r) { if (r.here && r.z === z) point = { gx: r.gx, gy: r.gy, z: z }; });
    return point;
  }

  function render(view) {
    var meta = [];
    if (view.area) meta.push(String(view.area).toUpperCase());
    if (view.current !== undefined && view.current !== null) meta.push("#" + view.current);
    metaEl.textContent = meta.length ? meta.join(" · ") : "-";
    var shape = lastShape = LotjGfx.layout(view);
    map.draw(shape);
    emptyEl.hidden = shape.rooms.length > 0;
    // Another area or floor: the camera goes there; otherwise it stays where you left it.
    var at = String(view.area) + ":" + (view.floor || 0);
    if (at !== shown) { shown = at; map.home(centre(view, shape), shape.gap); }
    floorsEl.textContent = "";
    (view.floors || []).forEach(function (z) {
      var button = document.createElement("button");
      button.setAttribute("type", "button");
      button.setAttribute("aria-pressed", z === view.floor ? "true" : "false");
      button.setAttribute("title", LotjI18n.t("holomap.floor", { floor: z }));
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
      symbol.style.color = entry.color;
      LotjGfx.icon(symbol, entry.symbol);
      var label = document.createElement("span");
      label.textContent = entry.label;
      row.appendChild(symbol);
      row.appendChild(label);
      legendEl.appendChild(row);
    });
  }

  LotjOnMessage(function (message) {
    if (message && message.event === "theme") {
      LotjUi.handle(message);
      if (lastShape) map.draw(lastShape); // the same view in the new colours
      return;
    }
    if (LotjUi.handle(message) || !message) return;
    if (message.event === "view") render(message.view || {});
    else if (message.event === "legend") renderLegend(message.legend || []);
  });
  LotjUi.grip(document.getElementById("holo-head"));
  // A new language: Lua sends the legend and the map again.
  LotjI18n.onChange(function () { LotjUi.send("ready", {}); });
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
-- graphics (src/adapters/ui/lotj-graphics.lua: { css, script }),
-- native() opens MudForge's own map widget, newApp(map, publish) → holomap use case.
local function create(ports)
  local window, last
  local app = ports.newApp(port, function(view)
    last = view
    if window then window.post({ event = "view", view = view }) end
  end)
  window = ports.kit.window({
    name = "lotj-holomap", title = ports.kit.t("holomap.window"), label = ports.kit.t("holomap.label"),
    position = ports.position or { x = 20, y = 60 }, size = { width = 440, height = 360 },
    zIndex = 17, visible = false, floating = true,
    font = ports.font, theme = ports.theme, dock = ports.dock,
    css = (ports.graphics and ports.graphics.css or "") .. CSS, body = BODY,
    script = (ports.graphics and ports.graphics.script or "") .. SCRIPT,
    aurebesh = ports.aurebesh,
    onMessage = function(event, data)
      if event == "ready" then
        local legend = {}
        for i, entry in ipairs(ports.legend or {}) do
          legend[i] = { symbol = entry.symbol, color = entry.color, label = ports.kit.t("map.legend." .. entry.symbol, nil, entry.label) }
        end
        window.post({ event = "legend", legend = legend })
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
  end, ports.kit.t("holomap.command"))
  return { id = window.id, app = app, script = window.script, open = open, show = open, roomInfo = app.roomInfo }
end

return { create = create, port = port }
