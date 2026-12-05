-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local createWidget = host.createWidget or createWidget
local getSession = host.getSession or getSession
local sendWidgetMessage = host.sendWidgetMessage or sendWidgetMessage
local registerWidgetEvent = host.registerWidgetEvent or registerWidgetEvent

local HTML = [=[
<!doctype html>
<html lang="en">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<style>
  :root { color-scheme: dark; --ink:#e6f3f9; --muted:#93adb9; --edge:#233c48; --mint:#68ead3;
    --amber:#f1ce8c; --blue:#9eb9fb; font:14px system-ui,sans-serif; }
  * { box-sizing:border-box; }
  body { margin:0; min-height:100vh; color:var(--ink); background:#081219; }
  button { font:inherit; color:inherit; cursor:pointer; }
  button:focus-visible { outline:2px solid var(--amber); outline-offset:2px; }
  button:disabled { opacity:.45; cursor:default; }
  [hidden] { display:none !important; }
  header { display:flex; align-items:center; justify-content:space-between; gap:9px; flex-wrap:wrap;
    border-bottom:1px solid var(--edge); padding:10px 12px; background:#0b1b24; }
  .tabs, .actions { display:flex; gap:6px; align-items:center; flex-wrap:wrap; }
  .tab, .tool { padding:7px 10px; min-height:36px; border-radius:6px; border:1px solid var(--edge); background:#11252e; }
  .tab[aria-selected="true"], .tool.primary { background:#143d41; border-color:#3fae9e; color:#b0ffef; }
  .tool:not(:disabled):hover, .tab:hover { border-color:var(--mint); }
  .panel { padding:10px 12px 12px; }
  .bar { display:flex; align-items:center; justify-content:space-between; flex-wrap:wrap; gap:7px; margin-bottom:9px; }
  .readout, .range { font:12px ui-monospace,monospace; color:var(--muted); }
  .range { min-width:58px; text-align:center; }
  .radar { position:relative; overflow:hidden; border:1px solid var(--edge); border-radius:8px;
    background:radial-gradient(ellipse at 50% 67%,#13333c 0%,#0c202a 39%,#07131e 83%); }
  canvas { display:block; width:100%; height:auto; cursor:crosshair; }
  #notice { margin:8px 0; min-height:1.3em; color:var(--amber); font-size:12px; }
  .legend { display:flex; gap:12px; color:var(--muted); font-size:11px; flex-wrap:wrap; margin:6px 0 10px; }
  .legend b { margin-right:4px; }
  .ship { color:var(--mint); }.planet { color:var(--blue); }.star { color:var(--amber); }
  .contacts { display:flex; flex-wrap:wrap; gap:5px; max-height:106px; overflow:auto; padding:2px; }
  .contact { border:1px solid var(--edge); background:#10252f; border-radius:6px; padding:5px 7px;
    min-height:31px; text-align:left; overflow-wrap:anywhere; }
  .contact[aria-pressed="true"], .sector[aria-pressed="true"] { border-color:var(--mint); background:#1a4449; }
  .detail { min-height:1.3em; font:12px ui-monospace,monospace; color:var(--muted); margin:8px 0 0; }
  .target { margin-top:10px; border:1px solid var(--edge); border-radius:8px; padding:9px 10px; background:#0d1f29; }
  .target h3 { margin:0 0 6px; font-size:14px; display:flex; gap:8px; align-items:center; justify-content:space-between; }
  .badge { font-size:11px; padding:2px 7px; border-radius:10px; border:1px solid var(--edge); color:var(--muted); }
  .target[data-status="selected"] .badge { color:var(--mint); border-color:var(--mint); }
  .target[data-status="sent"] { border-color:var(--amber); animation:pulse 1.6s ease-in-out infinite; }
  .target[data-status="sent"] .badge { color:var(--amber); border-color:var(--amber); }
  .target[data-status="lost"] { border-style:dashed; opacity:.75; }
  #target-warning { color:var(--amber); font-size:12px; margin:6px 0 0; }
  .tool.ready { border-color:var(--amber); color:var(--amber); animation:pulse 1.2s ease-in-out infinite; }
  .badge.chaff { color:var(--amber); border-color:var(--amber); animation:pulse 1s ease-in-out infinite; }
  @media (prefers-reduced-motion: reduce) { .tool.ready, .badge.chaff { animation:none; } }
  @keyframes pulse { 50% { box-shadow:0 0 0 3px rgba(241,206,140,.35) inset; } }
  @media (prefers-reduced-motion: reduce) { .target[data-status="sent"] { animation:none; } }
  .sky { position:relative; width:100%; aspect-ratio:1.55; min-height:255px; isolation:isolate; border:1px solid var(--edge); border-radius:8px;
    overflow:hidden; background:
      radial-gradient(circle at 15% 13%,#88b1bf 0 1px,transparent 2px) 0 0/47px 41px,
      radial-gradient(circle at 73% 37%,#697aa2 0 .5px,transparent 1.5px) 9px 8px/31px 59px,
      radial-gradient(ellipse at 60% 45%,#263954,#0b1827 54%,#07121e 88%);
    }
  .sky::before { position:absolute; inset:0; z-index:-1; content:""; opacity:.45;
    background:linear-gradient(90deg,#436172 1px,transparent 1px) 0 0/10% 100%,
      linear-gradient(#436172 1px,transparent 1px) 0 0/100% 10%; }
  .sector { position:absolute; transform:translate(-50%,-50%); min-width:25px; min-height:25px; padding:2px 5px;
    border:1px solid #7596bb; background:#182c41; border-radius:11px; color:#e5edff; font-size:10px; }
  .sector::before { content:""; display:inline-block; width:6px; height:6px; margin-right:3px; border-radius:50%;
    background:#bad5ff; box-shadow:0 0 8px #95bdff; }
  .sector[data-current="true"] { color:#b0ffef; border-color:var(--mint); }
  .sector[data-manual="true"] { border-style:dashed; }
  .sector[data-current="true"]::before { background:var(--mint); }
  .map-info { padding:14px; border:1px solid var(--edge); border-radius:8px; background:#10242d; }
  .map-info p { margin:0 0 12px; color:var(--muted); }
  @media (max-width:430px) { .sector { font-size:0; width:29px; height:29px; } .sector::before { margin:0; width:8px; height:8px; }
    .panel,header { padding-inline:8px; } }
</style>
</head>
<body>
<header>
  <div class="tabs" role="tablist" data-t-aria="nav.tabs">
    <button id="tab-map" data-t-tip="nav.tab.map.tip" class="tab" type="button" role="tab" aria-selected="false" aria-controls="map" tabindex="-1" data-t="nav.tab.map"></button>
    <button id="tab-system" data-t-tip="nav.tab.system.tip" class="tab" type="button" role="tab" aria-selected="true" aria-controls="system" data-t="nav.tab.system"></button>
    <button id="tab-galaxy" data-t-tip="nav.tab.galaxy.tip" class="tab" type="button" role="tab" aria-selected="false" aria-controls="galaxy" tabindex="-1" data-t="nav.tab.galaxy"></button>
  </div>
  <div class="actions">
    <button id="open-comms" data-t-tip="nav.comms.tip" class="tool" type="button" data-t="nav.comms"></button>
    <button id="fit-panel" class="tool" type="button" data-t-aria="nav.fit.tip" data-t-title="nav.fit.tip" data-t="nav.fit"></button>
  </div>
</header>
<section id="map" class="panel" role="tabpanel" aria-labelledby="tab-map" hidden>
  <div class="map-info"><p id="room" data-t="nav.room.waiting"></p>
    <button id="open-map" data-t-tip="nav.openMap.tip" class="tool primary" type="button" data-t="nav.openMap"></button></div>
</section>
<section id="system" class="panel" role="tabpanel" aria-labelledby="tab-system">
  <div class="bar">
    <div class="actions">
      <button id="radar" data-t-tip="nav.radar.tip" class="tool primary" type="button" data-t="nav.radar"></button>
      <button id="proximity" data-t-tip="nav.proximity.tip" class="tool" type="button" data-t="nav.proximity"></button>
      <button id="hyper" class="tool" type="button" disabled data-t-title="nav.hyper.tip" data-t="nav.hyper"></button>
      <span id="chaff" class="badge chaff" role="status" hidden data-t="nav.chaff"></span>
    </div>
    <div class="actions">
      <button id="zoom-out" data-t-tip="nav.range.up.tip" class="tool" type="button" data-t-aria="nav.range.up">−</button>
      <output id="range" class="range" aria-live="polite"></output>
      <button id="zoom-in" data-t-tip="nav.range.down.tip" class="tool" type="button" data-t-aria="nav.range.down">+</button>
    </div>
  </div>
  <div id="position" class="readout" data-t="nav.position.waiting"></div>
  <div class="radar">
    <canvas id="plot" width="720" height="448" role="img" data-t-aria="nav.plot"></canvas>
  </div>
  <div class="legend" data-t-aria="nav.legend"><span><b class="ship">◆</b><span data-t="nav.legend.ship"></span></span>
    <span><b class="planet">●</b><span data-t="nav.legend.planet"></span></span><span><b class="star">✦</b><span data-t="nav.legend.star"></span></span><span data-t="nav.legend.stems"></span></div>
  <p id="notice" role="status"></p>
  <div id="contacts" class="contacts" data-t-aria="nav.contacts"></div>
  <p id="contact-detail" class="detail" aria-live="polite"></p>
  <section id="target" class="target" data-t-aria="nav.target" data-status="none" hidden>
    <h3><span id="target-name"></span><span id="target-status" class="badge"></span></h3>
    <div id="target-geo" class="readout" aria-live="polite"></div>
    <div class="actions" style="margin-top:8px">
      <button id="target-aim" data-t-tip="nav.aim.tip" class="tool primary" type="button" data-t="nav.aim"></button>
      <button id="target-face" data-t-tip="nav.face.tip" class="tool" type="button" data-t="nav.face"></button>
      <select id="target-weapon" data-t-tip="nav.weapon.tip" class="tool" data-t-aria="nav.weapon"><option value="" data-t="nav.weapon.best"></option><option value="turbolaser" data-t="nav.weapon.turbolaser"></option><option value="laser" data-t="nav.weapon.laser"></option><option value="ion" data-t="nav.weapon.ion"></option><option value="autoblaster" data-t="nav.weapon.autoblaster"></option><option value="missile" data-t="nav.weapon.missile"></option><option value="torpedo" data-t="nav.weapon.torpedo"></option><option value="rocket" data-t="nav.weapon.rocket"></option><option value="burst" data-t="nav.weapon.burst"></option></select>
      <button id="target-fire" data-t-tip="nav.fire.tip" class="tool" type="button" data-t="nav.fire"></button>
      <button id="target-clear" data-t-tip="nav.clear.tip" class="tool" type="button" data-t="nav.clear"></button>
    </div>
    <p id="target-warning" role="alert" hidden data-t="nav.aim.warning"></p>
  </section>
</section>
<section id="galaxy" class="panel" role="tabpanel" aria-labelledby="tab-galaxy" hidden>
  <div class="bar"><span class="readout" data-t="nav.galaxy.head"></span>
    <a href="https://www.legendsofthejedi.com/galaxy-map" data-t-tip="nav.galaxy.source.tip" target="_blank" rel="noopener noreferrer" style="color:var(--mint)" data-t="nav.galaxy.source"></a></div>
  <div id="galaxy-chart" class="sky" data-t-aria="nav.galaxy.aria"></div>
  <p id="sector-detail" class="detail" aria-live="polite" data-t="nav.galaxy.pick"></p>
</section>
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
  const $ = id => document.getElementById(id);
  const list = value => value && typeof value === "object" ? Object.values(value) : [];
  const tabs = ["map", "system", "galaxy"];
  const ranges = [250, 500, 1000, 2500, 5000, 10000, 25000, 50000];
  const colors = { ship: "#68ead3", planet: "#9eb9fb", star: "#f1ce8c" };
  const glyphs = { ship: "◆", planet: "●", star: "✦" };
  const canvas = $("plot"), ctx = canvas.getContext("2d");
  let position, contacts = [], selected, plotted = [], rangeIndex = 2, scanState = "idle";
  let target = { status: "none" }, armedFor;
  const tr = (key, vars) => LotjI18n.t(key, vars);
  const targetLabels = { selected: "nav.target.selected", sent: "nav.target.sent", lost: "nav.target.lost" };
  const NOTICES = ["scanning", "timeout", "rejected", "failed", "truncated", "proximity", "awaiting-origin"];
  const last = {};
  let systems = [], galaxyLocation, galaxyPlanet, sector;
  const worlds = s => typeof s.planets === "string" ? s.planets.split(", ") : list(s.planets);

  function switchTab(name, focus) {
    for (const id of tabs) {
      const active = id === name, tab = $("tab-" + id);
      tab.setAttribute("aria-selected", String(active));
      tab.tabIndex = active ? 0 : -1;
      $(id).hidden = !active;
    }
    if (focus) $("tab-" + name).focus();
    if (name === "map") mudforge.send("read-room", {});
    if (name === "galaxy" && !systems.length) mudforge.send("read-galaxy", {});
  }
  for (const [index, id] of tabs.entries()) {
    const tab = $("tab-" + id);
    tab.addEventListener("click", () => switchTab(id, false));
    tab.addEventListener("keydown", event => {
      if (event.key === "ArrowRight" || event.key === "ArrowLeft") {
        event.preventDefault();
        const offset = event.key === "ArrowRight" ? 1 : -1;
        switchTab(tabs[(index + offset + tabs.length) % tabs.length], true);
      }
    });
  }
  for (const event of ["radar", "proximity", "hyper", "open-map", "open-comms", "fit-panel"]) {
    $(event).addEventListener("click", () => mudforge.send(event, {}));
  }
  $("target-aim").addEventListener("click", () => {
    if (armedFor !== target.name) { armedFor = target.name; $("target-warning").hidden = false; return; }
    $("target-warning").hidden = true;
    mudforge.send("aim", {});
  });
  $("target-face").addEventListener("click", () => mudforge.send("face", {}));
  $("target-fire").addEventListener("click", () => mudforge.send("fire", { weapon: $("target-weapon").value || null }));
  $("target-clear").addEventListener("click", () => mudforge.send("clear-target", {}));
  function renderTarget() {
    const panel = $("target"), status = target.status;
    panel.hidden = status === "none";
    panel.dataset.status = status;
    if (armedFor !== undefined && armedFor !== target.name) armedFor = undefined;
    if (armedFor === undefined) $("target-warning").hidden = true;
    if (status === "none") return;
    $("target-name").textContent = target.name;
    $("target-status").textContent = targetLabels[status] ? tr(targetLabels[status]) : status;
    $("target-geo").textContent = tr("nav.target.geo", { distance: Math.round(target.distance), bearing: Math.round(target.bearing),
      elevation: Math.round(target.elevation), dx: target.dx, dy: target.dy, dz: target.dz });
    const visible = status === "selected" || status === "sent";
    $("target-aim").disabled = !visible;
    $("target-face").disabled = !visible;
    $("target-fire").disabled = status !== "sent";
    $("target-weapon").disabled = status !== "sent";
  }
  $("zoom-in").addEventListener("click", () => {
    if (rangeIndex > 0) { rangeIndex--; drawRadar(); }
  });
  $("zoom-out").addEventListener("click", () => {
    if (rangeIndex < ranges.length - 1) { rangeIndex++; drawRadar(); }
  });

  // Orthographic isometry: the projected X, Y and Z unit axes have equal length.
  function project(x, y, z, scale) {
    return [360 + (x - y) * 0.8660254038 * scale, 246 + ((x + y) * 0.5 - z) * scale];
  }
  function line(a, b, color) {
    ctx.beginPath(); ctx.strokeStyle = color; ctx.moveTo(...a); ctx.lineTo(...b); ctx.stroke();
  }
  function circle(radius, scale) {
    ctx.beginPath(); ctx.strokeStyle = "#365560";
    for (let i = 0; i <= 64; i++) {
      const t = i * Math.PI / 32;
      const point = project(radius * Math.cos(t), radius * Math.sin(t), 0, scale);
      if (i === 0) ctx.moveTo(...point); else ctx.lineTo(...point);
    }
    ctx.stroke();
  }
  function drawRadar() {
    const range = ranges[rangeIndex], scale = 154 / range;
    $("range").textContent = range.toLocaleString("en-US");
    $("zoom-in").disabled = rangeIndex === 0;
    $("zoom-out").disabled = rangeIndex === ranges.length - 1;
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    ctx.font = "14px monospace";
    for (const fraction of [1, 2/3, 1/3]) circle(range * fraction, scale);
    for (const [x,y,z,label] of [[range,0,0,"X"],[0,range,0,"Y"],[0,0,range,"Z"]]) {
      line(project(-x,-y,-z,scale), project(x,y,z,scale), z ? "#59648c" : "#3d6370");
      const [px,py] = project(x,y,z,scale);
      ctx.fillStyle = z ? "#b1bee5" : "#a0becb"; ctx.fillText(label, px+7, py);
    }
    ctx.fillStyle = position ? "#c6fff1" : "#79919a";
    ctx.beginPath(); ctx.arc(360,246,5,0,Math.PI*2); ctx.fill();
    ctx.fillText(tr("nav.you"), 369, 239);

    plotted = position ? contacts.map((c, id) => {
      const x = c.x - position.x, y = c.y - position.y, z = c.z - position.z;
      return { ...c, id, x, y, z, distance: Math.hypot(x,y,z) };
    }).filter(c => c.distance <= range) : [];
    const fragment = document.createDocumentFragment();
    for (const c of plotted) {
      const point = project(c.x,c.y,c.z,scale);
      c.point = point;
      const foot = project(c.x,c.y,0,scale), color = colors[c.category] || colors.ship;
      line(foot, point, c.id === selected ? color : "#6a8590");
      ctx.fillStyle = "#8da4ac"; ctx.fillRect(foot[0]-1,foot[1]-1,2,2);
      ctx.fillStyle = color;
      ctx.font = c.id === selected ? "bold 24px monospace" : "18px monospace";
      ctx.fillText(glyphs[c.category] || "◆", point[0]-5,point[1]+5);
      const button = document.createElement("button");
      button.type = "button"; button.className = "contact " + c.category;
      button.setAttribute("aria-pressed", String(c.id === selected));
      button.setAttribute("data-tip", tr("nav.contact.tip"));
      button.textContent = c.name + " · " + Math.round(c.distance);
      button.addEventListener("click", () => selectContact(c.id, true));
      fragment.appendChild(button);
    }
    $("contacts").replaceChildren(fragment);
    const locked = target.status === "none" ? undefined : plotted.filter(c => c.category === "ship" && c.name === target.name)
      .sort((a, b) => a.distance - b.distance)[0];
    if (locked) {
      const [rx, ry] = locked.point, color = target.status === "sent" ? "#f1ce8c" : "#68ead3";
      ctx.strokeStyle = color; ctx.lineWidth = 2;
      ctx.beginPath(); ctx.arc(rx, ry, 13, 0, Math.PI * 2); ctx.stroke();
      line([rx - 19, ry], [rx - 8, ry], color); line([rx + 8, ry], [rx + 19, ry], color);
      line([rx, ry - 19], [rx, ry - 8], color); line([rx, ry + 8], [rx, ry + 19], color);
      ctx.lineWidth = 1;
    }
    const c = plotted.find(item => item.id === selected);
    $("contact-detail").textContent = c ? c.name + " · ΔX " + c.x + " · ΔY " + c.y + " · ΔZ " + c.z
      : (["complete", "truncated"].includes(scanState) ? plotted.length + " of " + contacts.length + " contacts in range" : "");
  }
  function selectContact(id, focus) {
    selected = id;
    const chosen = plotted.find(item => item.id === id);
    if (chosen && chosen.category === "ship") mudforge.send("select-target", { name: chosen.name });
    drawRadar();
    if (focus) $("contacts").querySelector('[aria-pressed="true"]')?.focus();
  }
  canvas.addEventListener("click", event => {
    const bounds = canvas.getBoundingClientRect();
    const x = (event.clientX - bounds.left) * canvas.width / bounds.width;
    const y = (event.clientY - bounds.top) * canvas.height / bounds.height;
    let nearest, distance = 16;
    for (const c of plotted) {
      const d = Math.hypot(c.point[0]-x,c.point[1]-y);
      if (d < distance) { nearest = c; distance = d; }
    }
    if (nearest) selectContact(nearest.id, false);
  });

  function drawGalaxy() {
    if (!systems.length) return;
    const fragment = document.createDocumentFragment();
    const xs = systems.map(s => s.x), ys = systems.map(s => s.y);
    const left = Math.min(...xs), top = Math.max(...ys);
    const spanX = Math.max(1,Math.max(...xs)-left), spanY = Math.max(1,top-Math.min(...ys));
    for (const s of systems) {
      const button = document.createElement("button");
      button.type = "button"; button.className = "sector";
      button.style.left = (9 + 82 * (s.x-left) / spanX) + "%";
      button.style.top = (11 + 78 * (top-s.y) / spanY) + "%";
      button.textContent = s.label;
      button.title = s.name;
      button.setAttribute("aria-label", s.name);
      button.setAttribute("aria-pressed", String(sector === s.name));
      if (s.color) button.style.borderColor = s.color;
      button.dataset.manual = String(s.manual === true);
      const here = (!!galaxyLocation && galaxyLocation.x === s.x && galaxyLocation.y === s.y)
        || (!!galaxyPlanet && worlds(s).includes(galaxyPlanet));
      button.dataset.current = String(here);
      if (here) button.setAttribute("aria-current", "location");
      button.addEventListener("click", () => {
        sector = s.name;
        const names = worlds(s);
        $("sector-detail").textContent = s.name + " · X " + s.x + " · Y " + s.y
          + " · " + (s.manual ? tr("nav.galaxy.local") : names.length ? names.join(", ") : tr("nav.galaxy.none"))
          + (s.government ? " · " + s.government : "");
        drawGalaxy();
        $("galaxy-chart").querySelector('[aria-pressed="true"]')?.focus();
      });
      // GAL-03: calculate and showplanet; Lua sends the command for the chosen id.
      // UI-17: the kit's LotjMenu (UI-09): right click, long press, ContextMenu key, Shift+F10.
      LotjMenu.on(button, () => {
        const items = list(s.menu).map(item => ({ type: "item", id: item.id, text: item.text }));
        return items.length ? [{ type: "label", text: s.name }, ...items] : [];
      });
      fragment.appendChild(button);
    }
    $("galaxy-chart").replaceChildren(fragment);
  }

  function handle(message) {
    if (message.event === "position" || message.event === "disconnected") last.notice = message;
    if (message.event === "room") last.room = message;
    if (message.event === "i18n") {
      // I18N-02: a new language relabels the page and draws what it was told again.
      LotjI18n.set(message.lang, message.strings);
      if (last.notice) handle(last.notice);
      if (last.room) handle(last.room);
      renderTarget();
      drawRadar();
    } else if (message.event === "position") {
      position = message.position;
      const next = list(message.contacts);
      const updated = JSON.stringify(next) !== JSON.stringify(contacts);
      if (updated) { contacts = next; selected = undefined; }
      scanState = message.scanState || "idle";
      $("position").textContent = position ? "X " + position.x + " · Y " + position.y + " · Z " + position.z
        : tr("nav.position.waiting");
      $("radar").disabled = message.radarBusy === true;
      const notice = scanState === "timeout" && message.radarBusy ? "timeout.busy" : scanState;
      $("notice").textContent = NOTICES.includes(scanState) ? tr("nav.scan." + notice) : "";
      drawRadar();
    } else if (message.event === "target") {
      target = message.target && message.target.status ? message.target : { status: "none" };
      renderTarget();
      drawRadar();
    } else if (message.event === "disconnected") {
      $("notice").textContent = tr("nav.disconnected");
    } else if (message.event === "galaxy") {
      if (message.systems) systems = list(message.systems);
      galaxyLocation = message.location;
      galaxyPlanet = message.planet;
      drawGalaxy();
    } else if (message.event === "flight") {
      $("hyper").disabled = !message.hyperReady;
      if (message.hyperReady) $("hyper").classList.add("ready"); else $("hyper").classList.remove("ready");
      $("chaff").hidden = !message.chaff;
    } else if (message.event === "tab") {
      if (tabs.includes(message.name)) switchTab(message.name, false);
    } else if (message.event === "room") {
      $("room").textContent = message.name ? message.name + (message.zone ? " · " + message.zone : "")
        : tr("nav.room.waiting");
    }
  }
  LotjOnMessage(handle);
  drawRadar();
  mudforge.send("ready", {});
</script>
</body>
</html>
]=]

-- ports: skin, publicGalaxy, openMap, openComms, place; t(key, vars, default)
-- and localize(html) (src/adapters/ui/lotj-ui-kit.lua; I18N-02, optional).
-- ports.widgets (UI-16): MudForge's widget calls, or the pad host's inside the deck.
local function create(ports)
  local w = ports.widgets or {}
  local createWidget, sendWidgetMessage = w.createWidget or createWidget, w.sendWidgetMessage or sendWidgetMessage
  local registerWidgetEvent, setWidgetProperty = w.registerWidgetEvent or registerWidgetEvent, w.setWidgetProperty or setWidgetProperty
  local showWidget, hideWidget, resizeWidget = w.showWidget or showWidget, w.hideWidget or hideWidget, w.resizeWidget or resizeWidget
  local function t(key) return ports.t and ports.t(key) or key end
  -- render(): the page in its skin, then with the strings (so the grip is labelled too).
  local function render()
    local html = ports.skin and ports.skin.apply(HTML, "nav.window") or HTML
    return ports.localize and ports.localize(html) or html
  end
  local window = getWindowSize()
  local width = math.min(650, math.max(290, math.floor(window.width * 0.54)))
  local height = math.min(635, math.max(360, window.height - 140))
  local showNavigation
  local id = createWidget({
    type = "html",
    name = "lotj-navigation", -- was "lotj-scrapper-cockpit": a fresh name floats again (see lotj.lua, Comms Hub)
    title = t("nav.window"),
    position = { x = math.max(12, window.width - width - 16), y = 68 },
    size = { width = width, height = height },
    visible = false,
    appearance = ports.skin and ports.skin.appearance or nil,
  })
  if not id then return nil end

  local ready, location, planet = false, nil, nil
  local catalogue = ports.publicGalaxy

  local function publish(position, contacts, scanState, radarBusy)
    if not ready then return end
    local session = getSession()
    sendWidgetMessage(id, {
      event = "position", position = position, contacts = contacts,
      scanState = scanState, radarBusy = radarBusy,
      connected = session ~= nil and session.connected == true,
    })
  end

  local function publishTarget(snapshot)
    if not ready then return end
    sendWidgetMessage(id, { event = "target", target = snapshot })
  end

  local function publishGalaxy(includeCatalogue)
    if not ready then return end
    sendWidgetMessage(id, {
      event = "galaxy",
      systems = includeCatalogue and catalogue or nil,
      location = location, planet = planet,
    })
  end

  -- GAL-02: Galaxy.Systems replaces the public catalogue; Room.Info.planet marks the planet.
  local function publishSystems(list)
    catalogue = list
    publishGalaxy(true)
  end

  local function publishPlanet(name)
    planet = name
    publishGalaxy(false)
  end

  local function publishSystem(position)
    local hadLocation = location ~= nil
    location = position
    if hadLocation or location then publishGalaxy(false) end
  end

  local function publishRoom(room)
    if not ready then return end
    sendWidgetMessage(id, {
      event = "room", name = room and room.name, zone = room and (room.zone or room.area),
    })
  end

  -- NAV-05/07: HYPER key and chaff badge; NAV-06: switch the visible tab.
  local function publishFlight(state)
    if not ready then return end
    sendWidgetMessage(id, { event = "flight", hyperReady = state.hyperReady, chaff = state.chaff })
  end

  local function publishTab(name)
    if not ready then return end
    sendWidgetMessage(id, { event = "tab", name = name })
  end

  local function bind(cockpit, target, flight, galaxy)
    -- GAL-03: a choice from the system's right-click menu (mudforge.showMenu).
    if galaxy then
      registerWidgetEvent(id, "menuselect", function(choice)
        if type(choice) == "table" and not galaxy.choose(choice.id) and not (getSession() or {}).connected then
          sendWidgetMessage(id, { event = "disconnected" })
        end
      end)
    end
    registerWidgetEvent(id, "luamsg", function(message)
      if not message then return end
      if message.event == "ready" then
        ready = true
        publishGalaxy(true)
        cockpit.refresh()
        if target then target.refresh() end
        if flight then flight.refresh() end
      elseif flight and message.event == "hyper" then
        if not flight.hyper() then sendWidgetMessage(id, { event = "disconnected" }) end
      elseif message.event == "radar" or message.event == "proximity" then
        if not cockpit.requestScan(message.event) then
          sendWidgetMessage(id, { event = "disconnected" })
        end
      elseif target and message.event == "select-target" then
        local data = message.data
        target.select(type(data) == "table" and data.name or nil)
      elseif target and message.event == "clear-target" then
        target.clear()
      elseif target and (message.event == "aim" or message.event == "face" or message.event == "fire") then
        local data = message.data
        local weapon = message.event == "fire" and type(data) == "table" and data.weapon or nil
        if not target[message.event](weapon) and not (getSession() or {}).connected then
          sendWidgetMessage(id, { event = "disconnected" })
        end
      elseif message.event == "read-galaxy" then
        ready = true
        publishGalaxy(true)
      elseif message.event == "read-room" then
        publishRoom(getCurrentRoom())
      elseif message.event == "open-map" then
        ports.openMap()
      elseif message.event == "open-comms" then
        ports.openComms()
      elseif message.event == "fit-panel" then
        resizeWidget(id, width, height)
      elseif message.event == "close" then
        hideWidget(id) -- the strip's ✕ (QA-05); NAV opens it again
      end
    end)
    setWidgetProperty(id, "content", render())

    -- ports.place(id, width, height): the first show puts it inside the window
    -- (and gives the drag strip its real starting place).
    local placed = false
    showNavigation = function()
      if ports.place and not placed then placed = ports.place(id, width, height) ~= nil end
      showWidget(id, true)
    end
    registerCommand("lotj-nav", showNavigation, t("nav.command"))
    registerCommand("lotj-cockpit", showNavigation, t("nav.command"))
  end

  return {
    id = id,
    place = { x = math.max(12, window.width - width - 16), y = 68 },
    show = function() if showNavigation then showNavigation() end end,
    -- reskin(skin): redraw in another skin (a deck theme); the page reloads and asks for its data again.
    reskin = function(skin)
      ports.skin, ready = skin, false
      setWidgetProperty(id, "content", render())
    end,
    bind = bind, publish = publish, publishSystem = publishSystem, publishRoom = publishRoom,
    publishSystems = publishSystems, publishPlanet = publishPlanet,
    publishTarget = publishTarget, publishFlight = publishFlight, publishTab = publishTab,
  }
end

return { create = create }
