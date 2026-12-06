-- lotj-pad-host.lua
-- UI-16 · the pads float inside the deck like its CHARACTER panel. A MudForge
-- widget snaps into the client's tiled layout when dropped (unless Shift is
-- held; there is no "never dock" option, docs/mudforge-feedback.md 4.4) and a
-- drag through Lua moveWidget lags, so with the deck every pad (Datapad,
-- Systems console, Holocron, Holomap, Tutorial, Comms Hub, Navigation) is a
-- panel of the deck's own page instead: its page, unchanged, runs in a srcdoc
-- iframe, and the deck moves the panel with plain DOM left/top.
--
-- Lua side: the same calls as MudForge's widget API (api.widgets), so a pad
-- module keeps its code; ids that are not pads go on to MudForge. Messages to
-- a pad travel through the deck page ({ event = "pad", op = ... }); the pad's
-- messages come back as the deck's "pad" event (api.handle).
-- Page side (CSS, SCRIPT): LotjPads in the deck page builds the panels and
-- injects shim() into each pad page, a window.mudforge that talks to the
-- deck with postMessage (plain web API, not MudForge's).
-- ports: kit, target() -> the deck page's widget id (nil: no deck shown),
--        load() -> saved rects, save(rects), place(width, height) -> first spot

local host = LotjHost or {}
local native = {
  createWidget = host.createWidget or createWidget,
  setWidgetProperty = host.setWidgetProperty or setWidgetProperty,
  getWidgetProperty = host.getWidgetProperty or getWidgetProperty,
  sendWidgetMessage = host.sendWidgetMessage or sendWidgetMessage,
  showWidget = host.showWidget or showWidget,
  hideWidget = host.hideWidget or hideWidget,
  moveWidget = host.moveWidget or moveWidget,
  resizeWidget = host.resizeWidget or resizeWidget,
  registerWidgetEvent = host.registerWidgetEvent or registerWidgetEvent,
}
local mountPad = host.mountPad -- QA-07: specs see a pad as a widget of its name

-- Layers (ui-shape-and-layer-rules 4): floating windows are 30+; the deck's
-- CHARACTER panel is 30 and the pads start just above it.
-- The top 32 px stay clear: the deck's top bar and MudForge's settings gear
-- (right-56, top+4) are never under a pad's ✕.
local CSS = [==[
.lotj-pad{position:fixed;z-index:31;display:flex;min-width:220px;min-height:140px;box-shadow:0 12px 40px #000C}
.lotj-pad[hidden]{display:none}
.lotj-pad-frame{flex:1;display:block;width:100%;height:100%;border:0;background:transparent}
.lotj-pad-corner{position:absolute;right:0;bottom:0;width:18px;height:18px;z-index:1;cursor:nwse-resize;touch-action:none;
  background:linear-gradient(135deg,transparent 55%,#ffffff55 55% 62%,transparent 62% 72%,#ffffff55 72% 79%,transparent 79%)}
/* UI-17: a finger needs 44 px to grab the corner; it still draws 18 px. */
@media (hover:none),(pointer:coarse){
  .lotj-pad-corner{width:44px;height:44px;background-size:18px 18px;background-position:right bottom;background-repeat:no-repeat}
}
body.pad-resizing .lotj-pad-frame{pointer-events:none}
@media (width < @NARROW@px){.lotj-pad{left:0!important;width:100vw!important}}
]==]

local SCRIPT = [==[<script>
// LotjPads: the deck's floating pads (lotj-pad-host.lua). receive(message)
// takes the Lua side's ops; each pad's page talks back with postMessage.
var LotjPads = (function () {
  var pads = {}, top = 31, MIN_W = 220, MIN_H = 140, TOP = 32;

  // shim(win, doc, name): runs first inside a pad's page. window.mudforge as
  // MudForge gives it, over postMessage to the deck; a press on the page
  // raises the pad and a press on its grip ([data-grip], #lotj-grip) drags it.
  function shim(win, doc, name) {
    var receiver = null, last = null;
    function post(kind, data) { win.parent.postMessage({ lotjPad: name, kind: kind, data: data }, "*"); }
    win.mudforge = {
      // The deck moves the pad itself: the old Lua grip is not needed.
      send: function (event, data) {
        if (!event) return false;
        if (event !== "grip") post("send", { event: event, data: data || {} });
        return true;
      },
      onMessage: function (fn) { receiver = typeof fn === "function" ? fn : null; },
      onProperty: function () { return false; },
      escapeHTML: function (text) {
        return String(text === null || text === undefined ? "" : text).replace(/[&<>"']/g, function (c) {
          return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c];
        });
      },
      showMenu: function (items, event, y) {
        if (!Array.isArray(items)) return false;
        var x = event;
        if (event && typeof event === "object") { x = event.clientX; y = event.clientY; }
        post("menu", { items: JSON.parse(JSON.stringify(items)), x: Number(x) || 0, y: Number(y) || 0 });
        return true;
      },
      setAppearance: function () { return false; },
      setBorder: function () { return false; },
    };
    win.addEventListener("message", function (event) {
      var m = event.data;
      if (event.source !== win.parent || !m || m.lotjPad !== name || !receiver) return;
      receiver(m.message);
    });
    doc.addEventListener("pointerdown", function (event) {
      post("front", {});
      var t = event.target;
      if (!t || !t.closest || !t.closest("[data-grip],[id=\"lotj-grip\"]") || t.closest("button,input,select,textarea,a")) return;
      last = { x: event.screenX, y: event.screenY };
      if (t.setPointerCapture) t.setPointerCapture(event.pointerId);
      event.preventDefault();
    }, true);
    doc.addEventListener("pointermove", function (event) {
      if (!last) return;
      var dx = event.screenX - last.x, dy = event.screenY - last.y;
      last = { x: event.screenX, y: event.screenY };
      if (dx || dy) post("move", { dx: dx, dy: dy });
    }, true);
    function drop() {
      if (!last) return;
      last = null;
      post("drop", {});
    }
    doc.addEventListener("pointerup", drop, true);
    doc.addEventListener("pointercancel", drop, true);
  }

  // inject(html, name): the shim right after <head>, before any pad script.
  function inject(html, name) {
    var tag = "<script>(" + shim + ")(window,document," + JSON.stringify(name) + ");<\/script>";
    var at = html.search(/<head[^>]*>/i);
    if (at < 0) return tag + html;
    var end = html.indexOf(">", at) + 1;
    return html.slice(0, end) + tag + html.slice(end);
  }

  function clamp(value, low, high) { return Math.max(low, Math.min(value, high)); }
  // Inside the deck: never wider or taller than it, never off an edge, never over the top bar.
  function fitSize(p) {
    p.w = clamp(p.w, MIN_W, Math.max(MIN_W, window.innerWidth - p.x));
    p.h = clamp(p.h, MIN_H, Math.max(MIN_H, window.innerHeight - p.y));
  }
  function fitPlace(p) {
    p.w = clamp(p.w, MIN_W, Math.max(MIN_W, window.innerWidth));
    p.h = clamp(p.h, MIN_H, Math.max(MIN_H, window.innerHeight - TOP));
    p.x = clamp(p.x, 0, Math.max(0, window.innerWidth - p.w));
    p.y = clamp(p.y, TOP, Math.max(TOP, window.innerHeight - p.h));
  }
  function draw(p) {
    p.box.style.left = p.x + "px";
    p.box.style.top = p.y + "px";
    p.box.style.width = p.w + "px";
    p.box.style.height = p.h + "px";
    // A phone draws the pad full width (the narrow CSS): its real width keeps
    // it inside the deck too (live 2026-12-03: left 13px stuck out 13px).
    var real = p.box.offsetWidth || 0;
    if (real > p.w && p.x + real > window.innerWidth) {
      p.x = Math.max(0, window.innerWidth - real);
      p.box.style.left = p.x + "px";
    }
  }
  // raise(box): one stack for the pads and the deck's own floating panels.
  function raise(box) {
    top += 1;
    box.style.zIndex = String(top);
  }
  function save(p) { LotjUi.send("pad", { pad: p.name, kind: "rect", rect: { x: p.x, y: p.y, w: p.w, h: p.h } }); }

  function resizable(p, corner) {
    var grab = null;
    corner.addEventListener("pointerdown", function (event) {
      grab = { x: event.screenX, y: event.screenY, w: p.w, h: p.h };
      if (corner.setPointerCapture) corner.setPointerCapture(event.pointerId);
      document.body.classList.add("pad-resizing");
      event.preventDefault();
    });
    corner.addEventListener("pointermove", function (event) {
      if (!grab) return;
      p.w = grab.w + event.screenX - grab.x;
      p.h = grab.h + event.screenY - grab.y;
      fitSize(p);
      draw(p);
    });
    function end() {
      if (!grab) return;
      grab = null;
      p.want = { w: p.w, h: p.h };
      document.body.classList.remove("pad-resizing");
      save(p);
    }
    corner.addEventListener("pointerup", end);
    corner.addEventListener("pointercancel", end);
  }

  function make(name) {
    var box = document.createElement("div");
    box.className = "lotj-pad";
    box.setAttribute("data-pad", name);
    box.hidden = true;
    var frame = document.createElement("iframe");
    frame.className = "lotj-pad-frame";
    var corner = document.createElement("div");
    corner.className = "lotj-pad-corner";
    corner.setAttribute("aria-hidden", "true");
    box.appendChild(frame);
    box.appendChild(corner);
    document.body.appendChild(box);
    var p = { name: name, box: box, frame: frame, x: 0, y: TOP, w: MIN_W, h: MIN_H };
    box.addEventListener("pointerdown", function () { raise(box); });
    resizable(p, corner);
    return p;
  }

  function menu(p, data) {
    var items = (data.items || []).map(function (item) {
      var copy = {};
      for (var key in item) copy[key] = item[key];
      if (copy.id !== undefined) copy.id = "pad:" + p.name + ":" + copy.id;
      return copy;
    });
    mudforge.showMenu(items, p.x + (Number(data.x) || 0), p.y + (Number(data.y) || 0));
  }

  window.addEventListener("message", function (event) {
    var m = event.data;
    if (!m || typeof m.lotjPad !== "string") return;
    var p = pads[m.lotjPad];
    if (!p || event.source !== p.frame.contentWindow) return;
    var d = m.data || {};
    if (m.kind === "send") LotjUi.send("pad", { pad: p.name, kind: "send", event: d.event, data: d.data || {} });
    else if (m.kind === "front") raise(p.box);
    else if (m.kind === "move") {
      p.x += Number(d.dx) || 0;
      p.y += Number(d.dy) || 0;
      fitPlace(p);
      draw(p);
    } else if (m.kind === "drop") save(p);
    else if (m.kind === "menu") menu(p, d);
  });
  // A window that comes back (a phone turned upright again) gives each pad the
  // size the player chose (p.want), not the one a smaller window squashed it to.
  window.addEventListener("resize", function () {
    Object.keys(pads).forEach(function (name) {
      var p = pads[name];
      if (p.want) { p.w = p.want.w; p.h = p.want.h; }
      fitPlace(p);
      draw(p);
    });
  });

  function receive(m) {
    var p = pads[m.pad];
    if (m.op === "open") {
      p = p || (pads[m.pad] = make(m.pad));
      if (m.title) p.frame.setAttribute("title", m.title);
      if (typeof m.html === "string") p.frame.srcdoc = inject(m.html, m.pad);
      var r = m.rect || {};
      p.x = Number(r.x) || 0;
      p.y = Number(r.y) || 0;
      p.w = Number(r.w) || MIN_W;
      p.h = Number(r.h) || MIN_H;
      p.want = { w: p.w, h: p.h };
      fitPlace(p);
      draw(p);
      p.box.hidden = false;
      raise(p.box);
    } else if (!p) {
      return;
    } else if (m.op === "hide") {
      p.box.hidden = true;
    } else if (m.op === "post" && p.frame.contentWindow) {
      p.frame.contentWindow.postMessage({ lotjPad: m.pad, message: m.message }, "*");
    }
  }
  return { receive: receive, raise: raise, shim: shim, inject: inject };
})();
</script>]==]

local function rectOf(saved)
  if type(saved) ~= "table" then return nil end
  local x, y, w, h = tonumber(saved.x), tonumber(saved.y), tonumber(saved.w), tonumber(saved.h)
  if x and y and w and h then return { x = x, y = y, w = w, h = h } end
end

local function create(ports)
  local pads = {}
  local rects = (ports.load and ports.load()) or {}
  if type(rects) ~= "table" then rects = {} end
  local api = { CSS = CSS, SCRIPT = SCRIPT }

  local function send(message)
    local target = ports.target and ports.target()
    if not target then return false end
    native.sendWidgetMessage(target, message)
    return true
  end
  -- place(pad): where the player left it, else the first spot inside the deck.
  local function place(pad)
    local saved = rectOf(rects[pad.id])
    if saved then return saved end
    local spot = ports.place and ports.place(pad.size.width, pad.size.height)
    if spot then return { x = spot.x, y = spot.y, w = spot.width, h = spot.height } end
    return { x = pad.position.x, y = pad.position.y, w = pad.size.width, h = pad.size.height }
  end
  -- open(pad): its panel shows; the page goes too the first time in this deck page.
  local function open(pad)
    local message = { event = "pad", op = "open", pad = pad.id, title = pad.title, rect = place(pad) }
    if not pad.loaded then message.html = pad.properties.content end
    if send(message) and message.html then pad.loaded = true end
  end

  -- The widget calls, for pads: the same names and arguments as MudForge's.
  local widgets = {}
  function widgets.createWidget(config)
    local id = config.name
    local pad = {
      id = id, config = config, title = config.title or id, properties = {}, events = {},
      visible = config.visible == true, loaded = false,
      size = config.size or { width = 480, height = 400 }, position = config.position or { x = 40, y = 60 },
    }
    pads[id] = pad
    if mountPad then mountPad(pad) end
    return id
  end
  function widgets.setWidgetProperty(id, property, value)
    local pad = pads[id]
    if not pad then return native.setWidgetProperty(id, property, value) end
    pad.properties[property] = value
    if property == "content" then
      pad.loaded = false
      if pad.visible then open(pad) end
    end
  end
  function widgets.getWidgetProperty(id, property)
    local pad = pads[id]
    if not pad then return native.getWidgetProperty(id, property) end
    if property == "visible" then return pad.visible end
    return pad.properties[property]
  end
  function widgets.sendWidgetMessage(id, message)
    local pad = pads[id]
    if not pad then return native.sendWidgetMessage(id, message) end
    if pad.record then pad.record(message) end -- QA-07: the specs' recorder
    -- As a MudForge page that has not loaded: it asks again with its ready.
    if pad.loaded then send({ event = "pad", op = "post", pad = id, message = message }) end
  end
  function widgets.showWidget(id, ...)
    local pad = pads[id]
    if not pad then return native.showWidget(id, ...) end
    pad.visible = true
    open(pad)
  end
  function widgets.hideWidget(id)
    local pad = pads[id]
    if not pad then return native.hideWidget(id) end
    if not pad.visible then return end -- never shown: no panel to hide
    pad.visible = false
    send({ event = "pad", op = "hide", pad = id })
  end
  -- A pad's place is the deck's to keep: moves and resizes from Lua are dropped.
  function widgets.moveWidget(id, ...)
    if not pads[id] then return native.moveWidget(id, ...) end
  end
  function widgets.resizeWidget(id, ...)
    if not pads[id] then return native.resizeWidget(id, ...) end
  end
  function widgets.registerWidgetEvent(id, event, callback)
    local pad = pads[id]
    if not pad then return native.registerWidgetEvent(id, event, callback) end
    pad.events[event] = callback
  end
  api.widgets = widgets

  function api.has(id) return pads[id] ~= nil end

  -- handle(data): the deck's "pad" event. kind "send": the pad page's own
  -- message; kind "rect": where the player left it (saved per world).
  function api.handle(data)
    local pad = type(data) == "table" and pads[data.pad]
    if not pad then return false end
    if data.kind == "send" then
      -- The deck page drags the pad: a Lua grip (moveWidget) never runs for it.
      if data.event == "grip" then return true end
      local luamsg = pad.events.luamsg
      if luamsg then luamsg({ event = data.event, data = type(data.data) == "table" and data.data or {} }) end
    elseif data.kind == "rect" then
      local rect = rectOf(data.rect)
      if not rect then return false end
      rects[pad.id] = rect
      if ports.save then ports.save(rects) end
    end
    return true
  end
  -- menu(choice): a pad's mudforge.showMenu answers through the deck as "pad:<name>:<id>".
  function api.menu(choice)
    local name, id = tostring(type(choice) == "table" and choice.id or ""):match("^pad:([^:]+):(.*)$")
    local pad = name and pads[name]
    if not pad then return false end
    if pad.events.menuselect then pad.events.menuselect({ id = id, value = choice.value }) end
    return true
  end
  -- reload(): the deck page (re)loaded and has no panels: the open pads come back.
  function api.reload()
    for _, pad in pairs(pads) do
      pad.loaded = false
      if pad.visible then open(pad) end
    end
  end

  -- window(config): a kit window (lotj-ui-kit.lua window) as a pad, same handle.
  function api.window(config)
    local kit = ports.kit
    config.floating = true
    local id = widgets.createWidget({ name = config.name, title = config.title, position = config.position,
      size = config.size, visible = config.visible })
    widgets.registerWidgetEvent(id, "luamsg", function(message)
      if type(message) ~= "table" then return end
      local data = type(message.data) == "table" and message.data or {}
      if message.event == "locale" then
        kit.detected(data.lang)
      elseif message.event == "window" then
        -- [_] DOCK and ✕: the deck's dock key opens it again.
        if data.action == "dock" or data.action == "off" then widgets.hideWidget(id) end
      elseif config.onMessage then
        config.onMessage(message.event, data)
      end
    end)
    widgets.setWidgetProperty(id, "content", kit.page(config))
    kit.follow(function(message) widgets.sendWidgetMessage(id, message) end)
    return {
      id = id,
      post = function(message) widgets.sendWidgetMessage(id, message) end,
      show = function() widgets.showWidget(id, true) end,
      hide = function() widgets.hideWidget(id) end,
      visible = function() return pads[id].visible end,
      theme = function(name) widgets.sendWidgetMessage(id, { event = "theme", vars = kit.themeVars(name) }) end,
      position = function() return pads[id].position.x, pads[id].position.y end,
      script = function(on) widgets.sendWidgetMessage(id, { event = "script", on = on ~= false }) end,
    }
  end
  return api
end

-- native: MudForge's own widget calls (no deck: every pad is a widget).
return { create = create, CSS = CSS, SCRIPT = SCRIPT, native = native }
