-- lotj-status-bar.lua
-- Two-row live status bar: ship row (conditional) + vitals row with wimpy tick overlay

-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local sendWidgetMessage = host.sendWidgetMessage or sendWidgetMessage

local statusBar = nil
local hudRules, shipState = nil, nil

function initStatusBar(id, rules)
  statusBar = id
  hudRules = rules
  shipState = nil

  -- Set initial HTML content
  setWidgetProperty(statusBar, "content", [[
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
  <span class="ship-label">SH</span>
  <div class="gauge-bar ship-bar"><div class="gauge-fill shield" id="shield-fill" style="width:0%"></div></div>
  <span class="ship-value" id="shield-text">N/A</span>
  <span class="ship-label">HL</span>
  <div class="gauge-bar ship-bar"><div class="gauge-fill hull" id="hull-fill" style="width:0%"></div></div>
  <span class="ship-value" id="hull-text">N/A</span>
  <span class="ship-label">EN</span>
  <div class="gauge-bar ship-bar"><div class="gauge-fill energy" id="energy-fill" style="width:0%"></div></div>
  <span class="ship-value" id="energy-text">N/A</span>
  <span class="pilot" id="pilot-light" role="status" aria-label="Pilot seat">PILOT</span>
  <span class="ship-value" id="speed-text">Sp: N/A</span>
  <span class="comlink" id="comlink-indicator">🔇</span>
</div>
<div class="vitals-row">
  <div class="gauge" id="gauge-hp">
    <div class="gauge-label"><span>❤️ HP</span><span id="hp-text">0/0</span></div>
    <div class="gauge-bar" style="position:relative"><div class="gauge-fill hp" id="hp-fill" style="width:0%"></div><div class="wimpy-tick" id="wimpy-tick"></div></div>
  </div>
  <div class="gauge" id="gauge-mv">
    <div class="gauge-label"><span>🏃 MV</span><span id="mv-text">0/0</span></div>
    <div class="gauge-bar"><div class="gauge-fill mv" id="mv-fill" style="width:0%"></div></div>
  </div>
  <div class="gauge" id="gauge-force" style="display:none">
    <div class="gauge-label"><span>✨ FORCE</span><span id="force-text">0/0</span></div>
    <div class="gauge-bar"><div class="gauge-fill force" id="force-fill" style="width:0%"></div></div>
  </div>
</div>
<div class="opponent-bar" id="opponent-bar">
  <span id="target-name" style="color:var(--lotj-muted)"></span>
  <div class="gauge-bar" style="flex:1"><div class="gauge-fill" id="target-fill" style="width:0%;background:var(--lotj-danger)"></div></div>
  <span id="target-pct" style="font-size:0.8em"></span>
</div>
<script>
  mudforge.send("ready", { widget: "lotj-status-bar" });
  mudforge.onMessage(function(data) {
    if (data.event === "vitals" && data.values) updateVitals(data.values);
    if (data.event === "shipVisible") {
      if (data.visible === false) {
        var row = document.getElementById("ship-row");
        if (row) row.classList.remove("visible");
      } else {
        updateShipRow(data.hud);
      }
    }
    if (data.event === "enemyInfo" && data.enemy) updateOpponent(data.enemy);
    if (data.event === "comlink" && data.channel) updateComlink(data.channel);
  });
  function updateVitals(v) {
    if (v.hp !== undefined && v.maxHp !== undefined) {
      var pct = Math.min(100, Math.max(0, (v.hp / v.maxHp) * 100));
      document.getElementById("hp-fill").style.width = pct + "%";
      document.getElementById("hp-text").textContent = v.hp + "/" + v.maxHp;
      if (v.wimpy && v.wimpy > 0 && v.wimpy < v.maxHp) {
        var wimpyPct = Math.min(100, (v.wimpy / v.maxHp) * 100);
        var tick = document.getElementById("wimpy-tick");
        if (tick) { tick.style.left = wimpyPct + "%"; tick.style.opacity = "1"; }
      } else {
        var tick = document.getElementById("wimpy-tick");
        if (tick) { tick.style.opacity = "0"; }
      }
    }
    if (v.move !== undefined && v.maxMove !== undefined) {
      var pct = Math.min(100, Math.max(0, (v.move / v.maxMove) * 100));
      document.getElementById("mv-fill").style.width = pct + "%";
      document.getElementById("mv-text").textContent = v.move + "/" + v.maxMove;
    }
    if (v.force !== undefined && v.maxForce !== undefined) {
      var fg = document.getElementById("gauge-force");
      if (v.maxForce > 0) { fg.style.display = "flex"; document.getElementById("force-fill").style.width = Math.min(100, (v.force / v.maxForce) * 100) + "%"; document.getElementById("force-text").textContent = v.force + "/" + v.maxForce; }
      else { fg.style.display = "none"; }
    }
    // Mana gauge removed - Force bar is driven by mana/maxMana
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
    if (hud.speed) document.getElementById("speed-text").textContent = hud.speed;
    document.getElementById("pilot-light").className = hud.piloting ? "pilot on" : "pilot";
  }
  function updateOpponent(enemy) {
    var bar = document.getElementById("opponent-bar");
    bar.classList.add("visible");
    document.getElementById("target-name").textContent = enemy.name || "Unknown";
    if (enemy.percent !== undefined) { document.getElementById("target-fill").style.width = enemy.percent + "%"; document.getElementById("target-pct").textContent = enemy.percent + "%"; }
  }
  function updateComlink(channel) {
    var el = document.getElementById("comlink-indicator");
    if (channel && channel.active) { el.textContent = "📡 " + (channel.name || ""); el.className = "comlink"; }
    else { el.textContent = "🔇 Muted"; el.className = "comlink"; }
  }
</script>
</body></html>]])

  -- Register luamsg handler for bound value updates
  -- NOTE: Do NOT call setWidgetProperty("content", ...) in the "ready" handler.
  -- That would reload the iframe, firing "ready" again endlessly.
  -- Push state via sendWidgetMessage instead (see onGMCPUpdate handlers below).
end

-- GMCP handlers
function onGMCPUpdateCharVitals(data)
  if not statusBar then return end
  local values = {
    hp = data.hp, maxHp = data.maxHp,
    move = data.move, maxMove = data.maxMove,
  }
  -- Force bar only shows when maxMana > 0 (per upstream info-panel.lua behavior)
  if data.mana ~= nil and data.maxMana ~= nil and data.maxMana > 0 then
    values.force = data.mana  -- Note: upstream uses mana for force when maxMana > 0
    values.maxForce = data.maxMana
  end
  if data.mana ~= nil and data.maxMana ~= nil then
    values.mana = data.mana
    values.maxMana = data.maxMana
  end
  if data.wimpy then values.wimpy = data.wimpy end
  sendWidgetMessage(statusBar, { event = "vitals", values = values })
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
  shipState = hudRules.merge(shipState, data)
  if not shipState then
    sendWidgetMessage(statusBar, { event = "shipVisible", visible = false })
    return
  end
  sendWidgetMessage(statusBar, { event = "shipVisible", visible = true, ship = shipState, hud = hudRules.view(shipState) })
end

-- Connect/disconnect: forget the ship and hide the row until the next Ship.Info.
function resetStatusBarShip()
  shipState = nil
  if statusBar then sendWidgetMessage(statusBar, { event = "shipVisible", visible = false }) end
end

function onGMCPUpdateCharEnemy(data)
  if not statusBar then return end
  -- Strip Mud color codes (&r, &n, etc.) from enemy name
  local name = data.name or ""
  name = name:gsub("&.", "")
  sendWidgetMessage(statusBar, { event = "enemyInfo", enemy = {
    name = name,
    percent = data.percent or 0,
  }})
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
  resetShip = resetStatusBarShip,
  onGMCPUpdateCharEnemy = onGMCPUpdateCharEnemy,
  onGMCPUpdateCharChat = onGMCPUpdateCharChat,
}