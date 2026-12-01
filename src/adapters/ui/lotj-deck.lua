-- lotj-deck.lua
-- The fixed deck: the player's whole screen in the themed console of the Figma
-- section "05 · Consoles por tema" (neutral frame 15:687). One locked HTML
-- widget over the window, re-laid out on windowResize; MudForge's own
-- terminal, chat, party, status and map widgets are hidden while it is on.
-- Its layout is declarative (CSS grid), and the player cannot move it unless
-- they run `lotj-layout unlock`.
-- ports: kit, font, aurebesh, newApp(publish) -> src/application/deck.lua,
--        size() -> { width, height }

local host = LotjHost or {}
local createWidget = host.createWidget or createWidget
local registerWidgetEvent = host.registerWidgetEvent or registerWidgetEvent
local sendWidgetMessage = host.sendWidgetMessage or sendWidgetMessage
local setWidgetProperty = host.setWidgetProperty or setWidgetProperty
local moveWidget = host.moveWidget or moveWidget
local resizeWidget = host.resizeWidget or resizeWidget
local setWidgetAppearance = host.setWidgetAppearance or setWidgetAppearance

local BODY = [==[
<div id="deck" class="deck ground">
  <header class="top">
    <span class="pill"><i class="led on"></i><b id="conn">LOTJ</b></span>
    <span class="grow"></span>
    <span class="pill dim" id="theme">UI THEME: NEUTRAL · CLAN: none</span>
  </header>
  <section class="room dk-crt" id="room">
    <div class="title" id="room-name">NO ROOM DATA</div>
    <div id="room-desc" class="desc"></div>
    <div class="label">EXITS <span id="room-exits"></span></div>
    <div class="label">HERE</div>
    <div id="room-here" class="here"></div>
  </section>
  <section class="center">
    <div class="stations" id="stations">
      <div class="station" data-station="nav"><div class="st-head"><i class="led"></i><i class="led on"></i><span class="lbl">NAV</span>
        <button class="mini" data-full="nav" type="button">FULL</button></div><div class="st-screen" id="st-nav">—</div></div>
      <div class="station" data-station="comms"><div class="st-head"><i class="led"></i><i class="led on"></i><span class="lbl">COMMS</span>
        <button class="mini" data-full="comms" type="button">FULL</button></div><div class="st-screen" id="st-comms">—</div></div>
      <div class="station" data-station="datapad"><div class="st-head"><i class="led"></i><i class="led on"></i><span class="lbl">DATAPAD</span>
        <button class="mini" data-full="datapad" type="button">FULL</button></div><div class="st-screen" id="st-datapad">datamem</div></div>
      <div class="station" data-station="systems"><div class="st-head"><i class="led"></i><i class="led on"></i><span class="lbl">SYSTEMS</span>
        <button class="mini" data-full="systems" type="button">FULL</button></div><div class="st-screen" id="st-systems">—</div></div>
    </div>
    <div class="terminal dk-crt" id="term" role="log" aria-live="polite"></div>
  </section>
  <section class="right">
    <div class="instruments">
      <div class="dial"><span class="needle" id="dial-speed"></span><span class="label" id="dial-speed-text">SPEED —</span></div>
      <div class="dial"><span class="needle" id="dial-energy"></span><span class="label" id="dial-energy-text">ENERGY —</span></div>
      <div class="arcs dk-crt"><span class="bar" id="arc-shield"></span><span class="bar" id="arc-hull"></span>
        <span class="label">SHIELD · HULL</span></div>
    </div>
    <div class="target dk-crt" id="target">
      <div class="lock-title" id="target-name">NO TARGET</div>
      <div id="target-info" class="label"></div>
    </div>
  </section>
  <footer class="bottom">
    <div class="panel">
      <div class="keys" id="channels"></div>
      <div class="note">CHANNEL FILTER · AMBER DOT = UNREAD</div>
      <div class="log" id="log"></div>
    </div>
    <div class="panel">
      <div class="keys" id="quick"></div>
      <div class="note">ONE PRESS = ONE COMMAND · DARK = UNAVAILABLE HERE</div>
      <form class="slot dk-crt" id="slot"><span class="prompt">&gt;</span>
        <input id="cmd" autocomplete="off" spellcheck="false" aria-label="Command"></form>
    </div>
    <div class="panel">
      <div class="lights" id="lights"></div>
      <div class="note">STATUS LIGHTS · LIT ONLY FROM GMCP / CONFIRMED TEXT</div>
      <div class="vitals" id="vitals"></div>
    </div>
  </footer>
</div>
]==]

local CSS = [==[
:root{--hull:#2d2a25;--hull-hi:#3a362f;--hull-lo:#1f1d19;--edge:#6b665c;--crt:#0a0804;--amber:#f0b13a;
  --amber-dim:#9c7428;--ink:#d9d3c6;--muted:#8a8478;--red:#ff5a45;--green:#4dff7a;--blue:#3d8bff}
html,body{background:var(--hull)}
.deck{position:absolute;inset:0;display:grid;gap:6px;padding:6px;color:var(--ink);
  grid-template-columns:clamp(180px,17vw,260px) 1fr clamp(260px,27vw,420px);
  grid-template-rows:28px 1fr clamp(120px,19vh,180px);
  grid-template-areas:"top top top" "room center right" "bottom bottom bottom";
  background:repeating-linear-gradient(0deg,var(--hull) 0 5px,var(--hull-hi) 5px 6px)}
.deck.ground{grid-template-columns:clamp(180px,17vw,260px) 1fr 0}
.deck.ground .right{display:none}
.top{grid-area:top;display:flex;align-items:center;gap:8px}
.pill{display:inline-flex;align-items:center;gap:6px;padding:2px 12px;border:1px solid var(--edge);border-radius:14px;
  background:var(--hull-lo);color:var(--amber);font-size:9px;letter-spacing:1px}
.pill.dim{color:var(--ink)}
.grow{flex:1}
.led{display:inline-block;width:7px;height:7px;border-radius:50%;background:#3a3020;box-shadow:inset 0 1px 1px #000}
.led.on{background:var(--green);box-shadow:0 0 6px var(--green)}
.dk-crt{background:var(--crt);border:3px solid var(--edge);border-radius:12px;color:var(--amber);
  box-shadow:inset 0 0 18px rgba(240,177,58,.08);font-size:10px;line-height:13px}
.room{grid-area:room;padding:10px 12px;overflow:auto;display:flex;flex-direction:column;gap:6px}
.title{font-weight:bold;letter-spacing:.5px}
.desc{color:var(--amber)}
.label{color:var(--amber-dim);font-size:9px}
.here div,.log div{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.center{grid-area:center;display:flex;flex-direction:column;gap:6px;min-height:0}
.stations{display:grid;grid-template-columns:repeat(4,1fr);gap:6px}
.station{background:var(--hull-lo);border:2px solid var(--edge);border-radius:10px;padding:4px 6px;min-width:0}
.st-head{display:flex;align-items:center;gap:4px;font-size:9px;color:var(--ink)}
.st-head .lbl{flex:1}
.st-screen{margin-top:4px;padding:4px 6px;background:var(--crt);border-radius:6px;color:var(--amber);
  font-size:9px;line-height:11px;height:34px;overflow:hidden}
.mini{border:1px solid var(--edge);border-radius:8px;background:var(--hull);color:var(--amber);font-size:8px;padding:0 6px;cursor:pointer}
.terminal{flex:1;min-height:0;overflow:auto;padding:8px 10px;white-space:pre-wrap;word-break:break-word;font-size:11px;line-height:14px}
.terminal div{min-height:14px}
.right{grid-area:right;display:grid;grid-template-rows:auto 1fr;gap:6px;min-height:0}
.instruments{display:grid;grid-template-columns:1fr 1fr 2fr;gap:8px;padding:8px;background:var(--hull-lo);
  border:2px solid var(--edge);border-radius:10px;align-items:center}
.dial{display:flex;flex-direction:column;align-items:center;gap:4px}
.needle{width:40px;height:40px;border-radius:50%;border:2px solid var(--edge);background:var(--crt);position:relative}
.needle::after{content:"";position:absolute;left:50%;top:50%;width:16px;height:2px;background:var(--amber);
  transform-origin:0 50%;transform:rotate(var(--a,-135deg))}
.arcs{display:flex;flex-direction:column;gap:6px;padding:8px}
.bar{display:block;height:8px;background:var(--amber);width:0%}
.bar#arc-hull{background:var(--red)}
.target{padding:10px;display:flex;flex-direction:column;gap:6px}
.lock-title{font-size:13px;letter-spacing:1px}
.bottom{grid-area:bottom;display:grid;grid-template-columns:1fr 1.1fr 1.2fr;gap:12px;min-height:0}
.panel{border:2px solid var(--edge);border-radius:12px;padding:8px 10px;background:var(--hull-lo);
  display:flex;flex-direction:column;gap:4px;min-height:0;overflow:hidden}
.keys{display:flex;gap:10px;flex-wrap:wrap}
.key{border:0;background:none;padding:0;display:flex;flex-direction:column;align-items:center;gap:3px;cursor:pointer;color:var(--ink)}
.key .cap{display:block;width:16px;height:16px;border-radius:50%;
  background:linear-gradient(180deg,#fff 0%,#d9e0e5 45%,#80878f 100%);
  box-shadow:0 0 8px rgba(217,224,229,.55),0 3px 2px rgba(0,0,0,.8),inset 0 1px 0 #ffffff80}
.key.amber .cap{background:radial-gradient(circle at 50% 35%,#ffe2a8,#ff9e1f 60%,#b35f00);box-shadow:0 0 10px rgba(255,158,31,.55),0 3px 2px #000c}
.key.green .cap{background:radial-gradient(circle at 50% 35%,#c8ffd8,#4dff7a 60%,#1f9a3a);box-shadow:0 0 10px rgba(77,255,122,.5),0 3px 2px #000c}
.key.blue .cap{background:radial-gradient(circle at 50% 35%,#cfe1ff,#3d8bff 60%,#1a4fa8);box-shadow:0 0 10px rgba(61,139,255,.5),0 3px 2px #000c}
.key.dark{cursor:default}
.key.dark .cap{background:#3a362f;box-shadow:inset 0 1px 1px #000}
.key .lbl{font-size:8px;line-height:9px;color:var(--ink);letter-spacing:.3px}
.key .dot{display:block;width:6px;height:6px;border-radius:50%;background:var(--amber);margin-top:-12px;visibility:hidden}
.key.unread .dot{visibility:visible}
.key.active .lbl{color:var(--amber)}
.note{font-size:7px;color:var(--muted);letter-spacing:.5px;border-bottom:1px solid var(--edge);padding-bottom:3px}
.log,.vitals{font-size:9px;line-height:12px;overflow:auto;color:var(--ink)}
.log .ch{color:var(--amber-dim);margin-right:6px}
.vitals{color:var(--amber)}
.slot{flex:1;min-height:34px;display:flex;align-items:flex-end;gap:6px;padding:6px 10px;margin-top:2px}
.slot input{flex:1;background:transparent;border:0;outline:0;color:var(--amber);font:inherit;font-size:11px}
.prompt{color:var(--amber)}
.lights{display:flex;gap:14px;flex-wrap:wrap;font-size:8px}
.light{display:inline-flex;align-items:center;gap:5px;color:var(--ink)}
.light i{width:10px;height:10px;border-radius:50%;background:#3a362f;box-shadow:inset 0 1px 1px #000}
.light.on.green i{background:var(--green);box-shadow:0 0 8px var(--green)}
.light.on.amber i{background:var(--amber);box-shadow:0 0 8px var(--amber)}
.light.on.red i{background:var(--red);box-shadow:0 0 8px var(--red)}
]==]

local SCRIPT = [==[<script>
(function () {
  var $ = function (id) { return document.getElementById(id); };
  var LIMIT = 2000, history = [], back = 0;

  function el(tag, cls, text) {
    var node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text !== undefined && text !== null) node.textContent = text;
    return node;
  }
  function key(item, onPress) {
    var b = el("button", "key " + (item.color || "white") + (item.dark ? " dark" : ""));
    b.type = "button";
    b.appendChild(el("span", "cap"));
    b.appendChild(el("span", "dot"));
    b.appendChild(el("span", "lbl", item.label));
    b.addEventListener("click", function () { if (!item.dark) onPress(); });
    return b;
  }

  function renderRoom(room) {
    $("room-name").textContent = room ? room.name || "NO ROOM DATA" : "NO ROOM DATA";
    var desc = $("room-desc"), here = $("room-here");
    desc.textContent = ""; here.textContent = "";
    if (!room) { $("room-exits").textContent = ""; return; }
    (room.description || []).forEach(function (line) { desc.appendChild(el("div", "", line)); });
    $("room-exits").textContent = (room.exits || []).map(function (e) { return "(" + String(e.short).toUpperCase() + ")"; }).join(" ");
    (room.entities || []).forEach(function (line) { here.appendChild(el("div", "", "· " + line)); });
  }
  function renderStations(view) {
    $("st-nav").textContent = view.radar ? "CONTACTS " + view.radar.contacts : (view.place === "ship" ? "radar idle" : "—");
    var unread = 0;
    for (var name in view.unread) unread += view.unread[name];
    $("st-comms").textContent = unread ? unread + " NEW" : "quiet";
    $("st-systems").textContent = view.ship ? view.ship.gauges.map(function (g) { return g.label + " " + g.text; }).join(" · ") : "—";
  }
  function renderRight(view) {
    var ship = view.ship, hull = 0, shield = 0;
    if (ship) {
      ship.gauges.forEach(function (g) {
        if (g.id === "hull") hull = g.pct || 0;
        if (g.id === "shield") shield = g.pct || 0;
        if (g.id === "energy") { $("dial-energy").style.setProperty("--a", (-135 + 2.7 * (g.pct || 0)) + "deg"); $("dial-energy-text").textContent = "ENERGY " + g.text; }
      });
      $("dial-speed-text").textContent = ship.speed;
    }
    $("arc-shield").style.width = shield + "%";
    $("arc-hull").style.width = hull + "%";
    var target = view.target;
    $("target-name").textContent = target && target.name ? "TARGET LOCK " + target.name : "NO TARGET";
    $("target-info").textContent = target && target.status ? "STATUS " + String(target.status).toUpperCase() : "";
  }
  function renderBottom(view) {
    var channels = $("channels");
    channels.textContent = "";
    ["all", "local", "commnet", "clan", "ooc", "tell"].forEach(function (name) {
      var k = key({ label: name.toUpperCase(), color: "white" }, function () { LotjUi.send("channel", { name: name }); });
      if (view.unread[name]) k.classList.add("unread");
      if (view.channel === name) k.classList.add("active");
      channels.appendChild(k);
    });
    var log = $("log");
    log.textContent = "";
    view.log.forEach(function (m) {
      if (view.channel !== "all" && m.channel !== view.channel) return;
      var row = el("div");
      row.appendChild(el("span", "ch", m.channel.toUpperCase()));
      row.appendChild(document.createTextNode((m.sender ? m.sender + ": " : "") + m.text));
      log.appendChild(row);
    });
    var quick = $("quick");
    quick.textContent = "";
    view.keys.forEach(function (item) {
      quick.appendChild(key(item, function () { LotjUi.send("key", { id: item.id }); }));
    });
    var lights = $("lights");
    lights.textContent = "";
    view.lights.forEach(function (l) {
      var row = el("span", "light " + l.color + (l.on ? " on" : ""));
      row.appendChild(el("i"));
      row.appendChild(document.createTextNode(l.label));
      lights.appendChild(row);
    });
    $("vitals").textContent = "";
    view.vitals.forEach(function (line) { $("vitals").appendChild(el("div", "", line)); });
  }
  function render(view) {
    $("deck").className = "deck " + view.place + (view.combat ? " combat" : "");
    renderRoom(view.room);
    renderStations(view);
    renderRight(view);
    renderBottom(view);
  }

  function addLine(id, text) {
    var term = $("term"), stick = term.scrollTop + term.clientHeight >= term.scrollHeight - 4;
    var row = el("div", "", text);
    row.setAttribute("data-id", String(id));
    term.appendChild(row);
    while (term.children.length > LIMIT) term.removeChild(term.children[0]);
    if (stick) term.scrollTop = term.scrollHeight;
  }
  // Room text printed before Room.Info arrived: the room CRT shows it now.
  function retract(lines) {
    var want = {}, term = $("term"), rows = term.children;
    lines.forEach(function (line) { want[String(line).trim()] = true; });
    for (var i = rows.length - 1, seen = 0; i >= 0 && seen < 80; i--, seen++) {
      if (want[rows[i].textContent.trim()]) term.removeChild(rows[i]);
    }
  }

  $("slot").addEventListener("submit", function (event) {
    event.preventDefault();
    var input = $("cmd"), text = input.value;
    if (text.trim()) { history.push(text); if (history.length > 100) history.shift(); }
    back = 0;
    LotjUi.send("submit", { text: text });
    input.value = "";
  });
  $("cmd").addEventListener("keydown", function (event) {
    if (event.key !== "ArrowUp" && event.key !== "ArrowDown") return;
    if (!history.length) return;
    back = event.key === "ArrowUp" ? Math.min(history.length, back + 1) : Math.max(0, back - 1);
    $("cmd").value = back ? history[history.length - back] : "";
    event.preventDefault();
  });
  document.querySelectorAll("[data-full]").forEach(function (b) {
    b.addEventListener("click", function () { LotjUi.send("open", { station: b.getAttribute("data-full") }); });
  });

  LotjOnMessage(function (message) {
    if (LotjUi.handle(message) || !message) return;
    if (message.event === "view") render(message.view);
    else if (message.event === "line") addLine(message.id, message.text);
    else if (message.event === "retract") retract(message.lines);
    else if (message.event === "focus") $("cmd").focus();
  });
  LotjUi.send("ready", {});
})();
</script>]==]

-- Built-in MudForge widgets the deck replaces (ids confirmed in the client).
local BUILT_IN = { "terminal", "chat", "group", "status", "map" }

local function create(ports)
  local size = ports.size()
  local id = createWidget({
    type = "html", name = "lotj-deck", title = "LOTJ Deck",
    position = { x = 0, y = 0 }, size = { width = size.width, height = size.height },
    zIndex = 5, transparent = false,
    appearance = { showTitleBar = false, autoHideSettingsCog = true, movable = false, resizable = false },
  })
  if not id then return nil end
  local app = ports.newApp(function(message) sendWidgetMessage(id, message) end)
  registerWidgetEvent(id, "luamsg", function(message)
    if type(message) ~= "table" then return end
    local data = type(message.data) == "table" and message.data or {}
    if message.event == "ready" then app.ready()
    elseif message.event == "submit" then app.submit(data.text)
    elseif message.event == "key" then app.key(data.id)
    elseif message.event == "channel" then app.selectChannel(data.name)
    elseif message.event == "open" then app.open(data.station)
    end
  end)
  -- The deck's labels are plain text, as in the Figma console (Aurebesh stays on the item windows).
  setWidgetProperty(id, "content", ports.kit.page({ font = ports.font, css = CSS, body = BODY, script = SCRIPT,
    aurebesh = false }))

  local api = { id = id, app = app }
  -- fit(width, height): the deck always covers the window (windowResize).
  function api.fit(width, height)
    moveWidget(id, 0, 0)
    resizeWidget(id, width, height)
  end
  -- lock(on): the player can unlock the deck to move it, at their own risk.
  function api.lock(on)
    if setWidgetAppearance then setWidgetAppearance(id, { movable = not on, resizable = not on }) end
  end
  api.BUILT_IN = BUILT_IN
  return api
end

return { create = create, BUILT_IN = BUILT_IN }
