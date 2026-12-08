-- lotj-deck.lua
-- The fixed deck: the player's whole screen as the accepted design
-- "FIG-03 · Full screen 1440 (ground and helm)", neutral theme; the local
-- preview is this page (scripts/dev/build_preview.py). Ground: status bar, room / exits / actions / looking at,
-- RP LOG, holo map and places, command bar and window dock. Helm:
-- ship bar, station keys / calculate / ship systems / crew / autopilot
-- config, the same RP LOG, radar 3D and target, command bar.
-- One locked HTML widget over the window, re-laid out on windowResize;
-- MudForge's own terminal, chat, party, status and map widgets are hidden
-- while it is on. The RP LOG is the own terminal component
-- (src/adapters/ui/lotj-terminal.lua). Item windows (datapad, comlink,
-- navigation, systems, holomap) float above it and never dock.
-- The player cannot move it unless they run `lotj-layout unlock`.
-- ports: kit, font, aurebesh, newApp(publish) -> src/application/deck.lua,
--        size() -> { width, height }, terminal (own terminal component, optional),
--        narrow (the narrow deck's breakpoint in px, src/domain/deck.lua NARROW),
--        cockpit (src/adapters/ui/lotj-cockpit.lua, optional: the canopy in the pilot seat)

local host = LotjHost or {}
local createWidget = host.createWidget or createWidget
local registerWidgetEvent = host.registerWidgetEvent or registerWidgetEvent
local sendWidgetMessage = host.sendWidgetMessage or sendWidgetMessage
local setWidgetProperty = host.setWidgetProperty or setWidgetProperty
local moveWidget = host.moveWidget or moveWidget
local resizeWidget = host.resizeWidget or resizeWidget
local setWidgetAppearance = host.setWidgetAppearance or setWidgetAppearance
local showWidget = host.showWidget or showWidget
local hideWidget = host.hideWidget or hideWidget

local BODY = [==[
<div id="deck" class="deck" data-place="ground" data-pane="center">
<!--part:top--><header class="top">
    <i class="led"></i><span class="conn" id="conn" data-t="deck.conn"></span>
    <span class="helm-title" id="helm-title"></span>
    <span class="top-items" id="top-items"></span>
    <span class="grow"></span>
    <span class="top-clock" id="clock-est" data-t-title="deck.clock"></span>
    <span class="legend-wrap keys-legend"><button class="legend-btn" type="button" data-t-aria="deck.colours.aria" data-t-tip="deck.colours.tip"><i>?</i><span data-t="deck.colours"></span></button>
      <span class="legend-tip"><b data-t="deck.colours"></b>
        <span><i class="sw amber"></i><span data-t="deck.colours.amber"></span></span>
        <span><i class="sw blue"></i><span data-t="deck.colours.blue"></span></span>
        <span><i class="sw green"></i><span data-t="deck.colours.green"></span></span>
        <span><i class="sw red"></i><span data-t="deck.colours.red"></span></span>
        <span><i class="sw off"></i><span data-t="deck.colours.off"></span></span>
        <span class="dim" data-t="deck.colours.note"></span></span></span>
    <button class="theme" type="button" id="deck-off" data-t-title="deck.mudforge">◱ MUDFORGE</button><!-- i18n-ok: the client's name -->
    <button class="theme" type="button" id="theme-btn" data-t-tip="deck.theme.tip" aria-haspopup="true" aria-expanded="false" aria-controls="theme-menu"></button>
    <div class="theme-menu" id="theme-menu" tabindex="-1" data-scroll hidden></div>
  </header><!--/part-->
  <main class="main">
<!--part:left-->    <section class="left panel" data-scroll>
      <div class="col ground-only" id="room-col">
        <div class="screen room-card" data-scroll>
          <div class="room-name" id="room-name" data-t="deck.room.empty"></div>
          <div class="room-area" id="room-area"></div>
          <div class="room-desc" id="room-desc" data-scroll></div>
          <div class="keyrow room-hints" id="room-hints" hidden></div>
          <div class="sub amber" id="here-label" data-t="deck.here"></div>
          <div class="here" id="room-here"></div>
        </div>
        <div class="sub amber" data-t="deck.exits"></div>
        <div class="casing exits" id="exits"></div>
        <div class="sub amber" data-t="deck.actions"></div>
        <div class="keyrow" id="actions"></div>
        <div class="casing look grow-box" id="look-box" data-scroll hidden>
          <div class="box-head"><span class="amber" data-t="deck.look"></span><span class="meta" id="look-meta"></span></div>
          <div class="look-name" id="look-name"></div>
          <div class="look-cond" id="look-cond" hidden></div>
          <div class="look-desc" id="look-desc" data-t="deck.look.empty"></div>
          <button class="look-more" type="button" id="look-more" data-t-tip="deck.look.more.tip" hidden data-t="deck.look.more"></button>
          <div class="look-worn" id="look-worn"></div>
          <div class="keyrow" id="look-keys"></div>
        </div>
      </div>
      <div class="col ship-only">
        <div class="keyrow tabs" id="stations"></div>
        <div class="pilot" id="pilot"></div>
        <div class="inset calc">
          <button class="link amber" id="calc" type="button" data-t-tip="deck.calc.tip" data-t="deck.calc"></button>
          <div class="calc-state" id="calc-state" data-t="deck.calc.none"></div>
          <button class="dk amber hyper" id="hyper" type="button" data-t-tip="deck.hyperspace.tip"><span class="lbl" data-t="deck.hyperspace"></span></button>
        </div>
        <div class="inset systems">
          <div class="box-head"><span class="amber" data-t="deck.systems"></span><span class="meta" data-t="deck.systems.meta"></span></div>
          <div class="sys-scale"><span></span><span class="ticks"><b>0</b><b>25</b><b>50</b><b>75</b><b>100</b></span><span></span></div>
          <div id="systems"></div>
          <div class="sys-row throttle" id="throttle" hidden><span class="sys-l" data-t="deck.speed"></span>
            <input type="range" id="speed" min="0" max="100" step="1" value="0" data-t-aria="deck.speed.aria" data-t-tip="deck.speed.tip">
            <span class="sys-v" id="speed-v">0</span></div>
          <div class="sys-row"><span class="sys-l" data-t="deck.hyper"></span><span id="sys-hyper" class="dim" data-t="deck.hyper.waiting"></span><span></span></div>
        </div>
        <div class="inset crew">
          <div class="box-head"><span class="amber" data-t="deck.crew"></span><span class="meta" data-t="deck.crew.meta"></span></div>
          <div class="dim" data-t="deck.crew.none"></div>
        </div>
        <div class="inset aconf grow-box" data-scroll>
          <div class="box-head"><span class="amber" data-t="deck.aconfig"></span></div>
          <div class="dim" data-t="deck.aconfig.note"></div>
        </div>
      </div>
    </section><!--/part-->
<!--part:log-->    <section class="center screen rp">@COCKPIT@<!-- i18n-ok: the cockpit goes here -->
      <div class="rp-head"><span class="title" data-t="deck.rp"></span><span class="keyrow filters" id="filters"></span></div>
      <style id="rp-with"></style><!-- i18n-ok: DECK-21, the @NAME tab's own filter -->
      <div class="rp-body" id="rp" data-filter="all"><!-- i18n-ok: the terminal goes here -->@TERMINAL@</div>
    </section>
      <!-- UI-17: CHARACTER, AUTO and HAIL float beside the RP LOG's section, not in it: the
           narrow deck hides that section under ROOM and MAP (live 2026-12-06: they opened 0x0). -->
      <div class="char" id="char" hidden>
        <div class="char-head" id="char-head" data-t-title="deck.drag"><span class="title" data-t="deck.char"></span><span class="keyrow char-tabs" id="char-tabs"></span>
          <span class="grow"></span>
          <button class="dk blue char-btn" type="button" id="char-refresh" data-t-tip="deck.refresh.tip"><span class="lbl" data-t="deck.refresh"></span></button>
          <button class="dk red char-btn" type="button" id="char-close" data-t-tip="deck.close.tip"><span class="lbl" data-t="deck.close"></span></button></div>
        <div class="char-body" id="char-body" data-scroll></div>
      </div>
      <div class="char" id="auto" hidden>
        <div class="char-head" id="auto-head" data-t-title="deck.drag"><span class="title" data-t="deck.auto"></span><span class="auto-status" id="auto-status"></span>
          <span class="grow"></span>
          <button class="dk red char-btn" type="button" id="auto-close" data-t-tip="deck.close.tip"><span class="lbl" data-t="deck.close"></span></button></div>
        <div class="char-body" data-scroll>
          <div class="char-sub" data-t="deck.auto.loops"></div>
          <div class="keyrow auto-keys"><span class="keyrow auto-keys" id="auto-loops"></span>
            <button class="dk off char-btn" type="button" id="auto-continue" data-t-title="deck.auto.continue.tip"><span class="lbl" data-t="deck.auto.continue"></span></button>
            <button class="dk red char-btn" type="button" id="auto-stop" data-t-title="deck.auto.stop.tip"><span class="lbl" data-t="deck.auto.stop"></span></button></div>
          <div class="char-sub" data-t="deck.auto.setup"></div>
          <div class="keyrow auto-keys" id="auto-setup"></div>
          <div class="char-sub" data-t="deck.auto.switches"></div>
          <div class="auto-settings" id="auto-settings"></div>
        </div>
      </div>
      <div class="char" id="hail" hidden>
        <div class="char-head" id="hail-head" data-t-title="deck.drag"><span class="title" data-t="deck.hail"></span><span class="auto-status" id="hail-status"></span>
          <span class="grow"></span>
          <button class="dk blue char-btn" type="button" id="hail-refresh" data-t-tip="deck.hail.refresh.tip"><span class="lbl" data-t="deck.refresh"></span></button>
          <button class="dk red char-btn" type="button" id="hail-close" data-t-tip="deck.hail.close.tip"><span class="lbl" data-t="deck.close"></span></button></div>
        <div class="char-body" data-scroll>
          <div class="char-sub" id="hail-pick" data-t="deck.hail.pick"></div>
          <div class="hail-list" id="hail-places"></div>
          <div id="hail-notes"></div>
        </div>
      </div>
<!--/part-->
<!--part:right-->    <section class="right">
      <div class="col ground-only holo">
        <div class="holo-head"><div><div class="holo-title" id="map-title" data-t="deck.map.empty"></div>
          <div class="holo-sub" id="map-sub"></div></div>
          <span class="legend-wrap"><button class="legend-btn" type="button" data-t-tip="deck.legend.tip"><i>?</i><span data-t="deck.legend"></span></button>
            <span class="legend-tip"><b data-t="deck.map.legend"></b>
              <span data-t="deck.map.legend.here"></span><span data-t="deck.map.legend.room"></span>
              <span data-t="deck.map.legend.stairs"></span><span data-t="deck.map.legend.trail"></span>
              <span data-t="deck.map.legend.mouse"></span><span data-t="deck.map.legend.touch"></span>
              <span id="map-places" class="map-places"></span></span></span>
        </div>
        <div class="holo-stage">
          <div id="map-view" class="holo-view" role="img" data-t-aria="deck.map.aria"></div>
          <div id="map-empty" class="holo-empty" data-t="deck.map.walk"></div><div id="map-offline" class="holo-empty" hidden data-t="deck.map.offline"></div><div id="map-nodata" class="holo-note" hidden data-t="deck.map.nodata"></div>
          <div id="map-floors" class="holo-floors"></div>
          <div class="places" id="places-menu" data-scroll hidden>
            <div class="box-head"><span class="holo-hi" data-t="deck.places"></span><span class="meta holo-dim" data-t="deck.places.meta"></span></div>
            <div id="places"></div>
          </div>
        </div>
        <div class="keyrow"><button class="dk blue mapkey" type="button" id="map-deck" data-t-tip="deck.map.floor.key.tip"><span class="lbl" data-t="deck.map.floor.key"></span></button>
          <button class="dk blue mapkey" type="button" id="map-recenter" data-t-title="deck.map.recenter.tip"><span class="lbl" data-t="deck.map.recenter"></span></button>
          <button class="dk blue mapkey" type="button" id="map-places" data-t-title="deck.map.places.tip"><span class="lbl" data-t="deck.map.places"></span></button>
          <button class="dk blue mapkey zoom" type="button" id="map-turn-left" data-t-aria="deck.map.left" data-t-title="deck.map.turn.tip"><span class="lbl">⟲</span></button>
          <button class="dk blue mapkey zoom" type="button" id="map-turn-right" data-t-aria="deck.map.right" data-t-title="deck.map.turn"><span class="lbl">⟳</span></button>
          <button class="dk blue mapkey zoom" type="button" id="map-zoom-in" data-t-aria="deck.map.in" data-t-tip="deck.map.in"><span class="lbl">+</span></button>
          <button class="dk blue mapkey zoom" type="button" id="map-zoom-out" data-t-aria="deck.map.out" data-t-tip="deck.map.out"><span class="lbl">−</span></button></div>
      </div>
      <div class="col ship-only">
        <div class="screen radar">
          <div class="box-head"><span class="title" data-t="deck.radar"></span><span class="meta" id="radar-meta"></span>
            <span class="legend-wrap"><button class="legend-btn amber-btn" type="button" data-t-tip="deck.legend.tip"><i>?</i><span data-t="deck.legend"></span></button>
              <span class="legend-tip"><b data-t="deck.radar.legend"></b>
                <span data-t="deck.radar.legend.stem"></span><span data-t="deck.radar.legend.us"></span>
                <span data-t="deck.radar.legend.target"></span><span data-t="deck.radar.legend.world"></span>
                <span data-t="deck.radar.legend.click"></span></span></span></div>
          <div class="radar-stage"><div id="radar-view" class="holo-view" role="img" data-t-aria="deck.radar.aria"></div>
            <div id="radar-offline" class="holo-empty" hidden data-t="deck.radar.offline"></div></div>
          <div class="inset contacts">
            <div class="box-head"><span id="contacts-title" class="ink"></span><span class="meta" data-t="deck.contacts.meta"></span></div>
            <div id="contacts"></div>
          </div>
          <div class="radar-keys" id="radar-keys"></div>
        </div>
        <div class="inset tbox grow-box" id="target-box" data-scroll>
          <div class="target-status" id="target-status" data-t="deck.target"></div>
          <div class="target-name" id="target-name" data-t="deck.target.none"></div>
          <div class="target-info" id="target-info" data-t="deck.target.click"></div>
          <div class="keyrow">
            <button class="dk red" type="button" id="t-lock" data-t-tip="deck.key.target.tip"><span class="lbl" data-t="deck.key.target"></span></button>
            <button class="dk amber" type="button" id="t-face" data-t-tip="deck.key.face.tip"><span class="lbl" data-t="deck.key.face"></span></button>
            <button class="dk red" type="button" id="t-next" data-t-tip="deck.key.weapon.tip"><span class="lbl" data-t="deck.key.weapon"></span></button></div>
          <div class="sub dim" data-t="deck.weapon"></div>
          <div class="weapons" id="weapons"></div>
          <button class="dk red fire" type="button" id="t-fire" data-t-tip="deck.key.fire.tip"><span class="lbl" id="fire-label"></span></button>
        </div>
      </div>
    </section><!--/part-->
<!--part:command-->    <footer class="bottom panel">
      <form class="cmdbar" id="slot">
        <button class="mode" id="mode" type="button" data-t-tip="deck.mode.tip">CMD ▾</button><!-- i18n-ok: the mode is set by the script -->
        <input id="cmd" autocomplete="off" spellcheck="false" data-t-aria="deck.cmd.aria" data-t-tip="deck.cmd.tip">
        <span class="hint">TAB · ENTER</span><!-- i18n-ok: key names -->
        <button class="keys-btn" id="keys-btn" type="button" aria-expanded="false" aria-controls="dock skills" data-t-aria="deck.keys.aria" data-t-tip="deck.keys.tip">⋯</button><!-- i18n-ok: an icon -->
      </form>
      <div class="dock" id="dock"></div>
      <nav class="panes" id="panes" role="tablist" data-t-aria="deck.panes.aria"></nav>
      <div class="skills" id="skills" data-scroll="x" data-t-aria="deck.skills.aria" hidden></div>
    </footer><!--/part-->
  </main>
</div>
]==]

local CSS = [==[
@import url("https://fonts.googleapis.com/css2?family=Bruno+Ace+SC&family=JetBrains+Mono:wght@400;700&family=Share+Tech+Mono&family=Michroma&family=Cinzel:wght@500;700&family=Audiowide&family=Orbitron:wght@500;700&family=Saira+Stencil+One&family=Teko:wght@400;500&family=Marcellus+SC&family=Oxanium:wght@500&family=Poiret+One&family=Exo+2:wght@500&family=Rajdhani:wght@500;600&family=Russo+One&family=Staatliches&display=swap");
:root{--case:#26231F;--bar:#1A1815;--panel:#2F2C27;--stroke:#5C574E;--stroke-lo:#4A463F;--edge:#6B665C;
  --well:#14120F;--row:#2A2723;--ink:#D9D3C6;--muted:#8A8478;--note:#8A7A50;--paper:#E8D9B5;--cream:#FFE7B0;
  --amber:#F0B13A;--green:#7FD36B;--blue:#6FB2E6;--red:#E5674E;--cyan:#7FD6E6;--emote:#CFA45A;
  --inset:inset 0 3px 8px #000000D9,0 1px 0 #FFFFFF14;
  --casing:0 10px 20px #0000008C,0 2px 3px #00000080,inset 0 1px 0 #FFFFFF24,inset 0 -3px 6px #00000080;
  --mono:"Share Tech Mono",Consolas,"Courier New",monospace;--jet:"JetBrains Mono",Consolas,monospace;
  --title:"Bruno Ace SC","Share Tech Mono",sans-serif}
html,body{margin:0;height:100%;background:var(--hull,var(--case));overflow:hidden}
.deck{position:absolute;inset:0;display:flex;flex-direction:column;color:var(--ink);font:10px/13px var(--mono)}
.amber{color:var(--amber)}.dim{color:var(--muted)}.ink{color:var(--ink)}
/* Our scrollbars (lotj-ui-kit.lua LotjScroll) in the console theme's colours. */
.deck .os-scrollbar{--lotj-sb:var(--edge);--lotj-sb-hi:var(--amber);--lotj-sb-glow:transparent}
/* Theme picker: neutral or a clan console (top right). */
.top .theme{border:0;background:none;color:var(--muted);font:inherit;cursor:pointer;padding:0}
.top .theme:hover{color:var(--cream)}
.theme-menu{position:absolute;top:calc(100% + 4px);right:8px;z-index:20;display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:3px;
  width:min(520px,92vw);max-height:70vh;overflow:auto;
  background:var(--bar);border:1px solid var(--stroke);box-shadow:var(--casing);padding:4px}
.theme-menu button{border:1px solid transparent;background:none;color:var(--ink);font:10px var(--mono);text-align:left;padding:5px 8px;
  cursor:pointer;display:grid;grid-template-columns:22px minmax(0,1fr);gap:2px 8px;align-items:center;white-space:normal}
.theme-menu .sw{grid-row:span 2;display:flex;height:22px;border:1px solid #000}.theme-menu .sw i{flex:1}
.theme-menu .lore{font-size:8px;line-height:10px;color:var(--muted)}
.theme-menu .close{grid-column:1 / -1;text-align:center;color:var(--muted)}
.theme-menu .tip{grid-column:1 / -1;font-size:9px;color:var(--note);padding:2px 4px}
.theme-menu button.suggested{border-color:var(--amber)}
.theme-menu button:hover,.theme-menu button[aria-pressed="true"]{background:var(--row);color:var(--amber)}
/* MudForge lays a 20 px drag band over the widget's top edge and draws its ⚙ 32-56 px from the right:
   the band is bare hull, the keys sit under it and clear of the ⚙ (docs/mudforge-feedback.md 4.5). */
.top{flex:0 0 52px;display:flex;align-items:center;gap:14px;padding:20px 64px 0 12px;
  background:linear-gradient(180deg,var(--case) 0 20px,var(--bar) 20px);box-shadow:var(--inset);
  position:relative;z-index:12;
  font:10px/13px var(--jet);white-space:nowrap;overflow:visible}
.led{flex:0 0 8px;height:8px;background:var(--green);box-shadow:0 0 10px #33D9668C,inset 0 1px 0 #FFFFFF80;margin-right:-8px}
.conn{color:var(--green)}
.helm-title{color:var(--amber)}.helm-title:empty{display:none}
.top-items{display:flex;gap:10px;align-items:center;flex-wrap:nowrap;min-width:0;flex:0 1 auto;align-self:stretch;overflow:hidden}
.top-clock{color:var(--note);font:10px var(--mono);white-space:nowrap}
.keys-legend .legend-tip{width:330px;white-space:normal}
.sw{display:inline-block;width:10px;height:10px;margin-right:6px;border:1px solid #000;vertical-align:-1px}
.sw.amber{background:#FF9E1F}.sw.blue{background:#3399FF}.sw.green{background:#33D966}.sw.red{background:#EB2E24}.sw.off{background:#393D40}
.top-item{display:inline-flex;flex:none;gap:6px;align-items:center}
.top-item.more{color:var(--amber);cursor:help}
.top-item .bar{display:inline-block;width:44px;height:6px;background:var(--stroke-lo);position:relative}
.top-item .bar i{position:absolute;left:0;top:0;bottom:0;background:var(--c)}
.top-item.light{color:var(--amber)}
.grow{flex:1}.theme{color:var(--muted)}
.main{--col-l:clamp(260px,23.6vw,340px);--col-r:clamp(280px,25.3vw,364px);flex:1;min-height:0;display:grid;gap:4px;padding:4px;
  grid-template-columns:var(--col-l) minmax(0,1fr) var(--col-r);
  grid-template-rows:minmax(0,1fr) 56px;grid-template-areas:"left center right" "bottom bottom bottom"}
.panel{background:var(--panel);border:1px solid var(--stroke);box-shadow:var(--inset)}
.screen{background:radial-gradient(ellipse at 50% 45%,#1A1208 0%,#060403 90%);border:1px solid var(--edge);box-shadow:var(--inset)}
.casing{background:var(--well);border:1px solid var(--stroke);box-shadow:var(--casing)}
.inset{background:var(--well);border:1px solid var(--stroke);box-shadow:var(--inset);--pad-y:8px;--pad-x:8px}
.left{grid-area:left;--pad-y:6px;--pad-x:6px;overflow:hidden;display:flex;flex-direction:column}
.col{display:flex;flex-direction:column;gap:8px;min-height:0;flex:1}
[data-place="ground"] .ship-only,[data-place="ship"] .ground-only{display:none}
.grow-box{flex:1;min-height:0;overflow:auto}
/* A part on its own (lotj-layout parts): one section fills its widget. */
.deck.part .main{display:flex;flex-direction:column;padding:4px}
.deck.part .main>*{flex:1;min-height:0}
.deck.part .bottom{display:flex;gap:4px;padding:0 4px;align-items:center}
.deck.part .cmdbar{flex:1}.deck.part .dock{flex:0 0 auto}
.deck .dk.back-full{position:absolute;top:3px;right:6px;z-index:5;height:20px;width:auto;min-width:0;margin:0;padding:0 8px;
  align-items:center;opacity:.85}
.deck .dk.back-full:hover{opacity:1}
.sub{font-size:9px;line-height:10px;margin:2px 2px -4px;position:relative;z-index:1}
.box-head{display:flex;align-items:baseline;justify-content:space-between;gap:8px;margin-bottom:6px}
.meta{font-size:8px;color:var(--note)}
/* A long description scrolls inside the card; the HERE list under it stays in view (live 2026-12-03). */
.room-card{flex:0 0 38%;min-height:120px;--pad-y:8px;--pad-x:10px;overflow:auto;display:flex;flex-direction:column}
.room-name{font:12px/14px var(--title);color:var(--amber);text-transform:uppercase}
.room-area{font-size:9px;color:var(--note);margin-top:5px}
.room-desc{color:var(--paper);margin-top:12px;flex:0 1 auto;min-height:70px;overflow:auto}
.here{flex:0 0 auto}
.room-desc div{line-height:14px}
/* ROOM-07: the commands the room's text suggests, as keys under it. */
.room-hints{flex:0 0 auto;flex-wrap:wrap;gap:4px;margin-top:6px}
.room-hints .dk{height:22px;min-width:0;align-items:center;padding:0 8px}
#here-label{margin:14px 0 6px}
.here div{color:var(--cream);line-height:16px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;cursor:context-menu}
.here div:hover{color:var(--amber)}
.lotj-term-out .glink{cursor:pointer;text-decoration:underline dotted}
.lotj-term-out .glink:hover{text-decoration:underline}
/* ROOM-04: a refused move jolts the ROOM column, as on the room panel. */
@keyframes deck-bump{0%{transform:translateX(0);box-shadow:inset 0 0 0 2px #ff4d3b}
25%{transform:translateX(-3px)}50%{transform:translateX(3px)}100%{transform:translateX(0);box-shadow:none}}
#room-col.bump-a,#room-col.bump-b{animation:deck-bump .35s ease-out}
.exits{--pad-y:4px;--pad-x:4px;display:flex;flex-direction:column;gap:3px}
.exit{display:grid;grid-template-columns:22px minmax(0,1fr) auto 62px;gap:6px;align-items:center;height:24px;padding:0 6px;
  background:var(--row);box-shadow:var(--inset);cursor:pointer;border:0;color:var(--paper);font:inherit;text-align:left}
.exit:hover{outline:1px solid var(--amber)}
.exit .d{color:var(--amber)}.exit .n{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.exit .o{font-size:8px;color:var(--note);white-space:nowrap}
.exits .none{color:var(--muted);padding:4px}
.exit .dk{height:16px;width:62px;min-width:0;padding:0;align-items:center}
.keyrow{display:flex;gap:6px;flex-wrap:wrap}
.dk{position:relative;border:1px solid #000;border-radius:var(--key-radius,3px);padding:0 9px;height:28px;min-width:58px;cursor:pointer;
  color:#14120D;margin:0 0 3px;background:linear-gradient(180deg,var(--k1) 0%,var(--k2) 48%,var(--k3) 100%);
  box-shadow:inset 0 1px 0 #FFFFFF8C,inset 0 -3px 0 #00000059,0 0 0 2px #0D0C0A,0 3px 0 2px #0D0C0A,0 0 12px var(--k-glow);
  display:inline-flex;flex-direction:column;align-items:flex-start;justify-content:center;gap:2px;font:inherit;
  transition:transform .05s,box-shadow .05s,filter .1s}
.dk .lbl{font-size:9px;line-height:9px;white-space:nowrap;letter-spacing:.3px;text-shadow:0 1px 0 #FFFFFF59}
.dk .hint{font-size:8px;line-height:9px;color:#14120DB8;white-space:nowrap}
.dk:hover{filter:brightness(1.1)}
.dk:active{transform:translateY(2px);
  box-shadow:inset 0 1px 0 #FFFFFF59,inset 0 -1px 0 #00000059,0 0 0 2px #0D0C0A,0 1px 0 2px #0D0C0A,0 0 6px var(--k-glow)}
/* UI-12: the player's key colours (SETTINGS pad, src/domain/ui-colors.lua) come as --key-COLOUR-1/2/3/glow; these are the defaults. */
.dk.amber{--k1:var(--key-amber-1,#FFDB80);--k2:var(--key-amber-2,#FF9E1F);--k3:var(--key-amber-3,#B25905);--k-glow:var(--key-amber-glow,#FF9E1F73)}
.dk.blue{--k1:var(--key-blue-1,#A6E0FF);--k2:var(--key-blue-2,#3399FF);--k3:var(--key-blue-3,#0D4099);--k-glow:var(--key-blue-glow,#3399FF73)}
.dk.green{--k1:var(--key-green-1,#B2FFBF);--k2:var(--key-green-2,#33D966);--k3:var(--key-green-3,#0D732E);--k-glow:var(--key-green-glow,#33D96673)}
.dk.red{--k1:var(--key-red-1,#FF9980);--k2:var(--key-red-2,#EB2E24);--k3:var(--key-red-3,#800D0A);--k-glow:var(--key-red-glow,#EB2E2473)}
.dk.off{--k1:#4A4D50;--k2:#393D40;--k3:#1D1E20;--k-glow:transparent;color:#B8B2A6}
.dk.off .lbl{text-shadow:0 -1px 0 #000}.dk.off .hint{color:#8A8478}
.script .dk .lbl{font-family:"LotjAurebesh",var(--mono)}
/* The Basic translation (hover, focus, and the kit's .basic width pass) is
   drawn bigger and bolder so it matches the heavy Aurebesh glyphs; the line
   box stays the same, so the key never moves. */
.script .dk .lbl{line-height:11px}
.script .dk:hover .lbl,.script .dk:focus-visible .lbl,.script .dk.kbd-focus:focus .lbl,.script .dk .lbl.basic{font-family:var(--mono);font-size:11px;
  font-weight:700;-webkit-text-stroke:.4px currentColor;letter-spacing:.2px}
#actions .dk{flex:1 1 0;min-width:0;align-items:center}
#actions .dk.active{outline:1px solid var(--cream);outline-offset:1px}
.look{--pad-y:8px;--pad-x:10px}
.look-name{font:13px/15px var(--title);color:var(--cyan);margin-bottom:6px;text-transform:uppercase}.look-name:empty{display:none}
.look-cond{display:inline-block;font-size:9px;color:var(--amber);border:1px solid var(--stroke-lo);padding:1px 6px;margin-bottom:6px}
.look-desc{font-size:9px;color:var(--muted);margin-bottom:6px}
.look-desc.has{font-size:11px;line-height:14px;color:var(--paper)}
/* A long description shows its first lines; MORE opens the rest. */
.look-desc.clamp{display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:3;overflow:hidden}
.look-more{border:0;background:none;color:var(--amber);font:9px var(--mono);cursor:pointer;padding:0;margin-bottom:8px}
.look-worn{display:grid;grid-template-columns:auto minmax(0,1fr);gap:2px 8px;font-size:9px;margin-bottom:10px}
.look-worn .slot{color:var(--note)}.look-worn .item{color:var(--paper);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.look-worn .rest{grid-column:1 / -1;color:var(--muted)}
#look-keys .dk{height:26px;flex:1 1 0;min-width:0;align-items:center}
.tabs .dk{height:24px;flex:1 1 auto;min-width:0;align-items:center}
.pilot{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:8px}
.pilot .dk{height:34px;min-width:0;width:100%}
.pilot .dk.wide{grid-column:span 2}
.calc{display:flex;flex-direction:column;gap:6px;align-items:flex-start}
.link{border:0;background:none;padding:0;font:inherit;cursor:pointer}
.calc-state{color:var(--ink)}
.dk.hyper{height:30px;width:140px;align-items:center}
.dk[hidden],.link[hidden]{display:none}
.sys-row{display:grid;grid-template-columns:54px minmax(0,1fr) 40px;gap:8px;align-items:center;font-size:9px;line-height:22px}
.sys-row[hidden]{display:none}
.sys-l{color:var(--ink);letter-spacing:.5px}
.segs{display:grid;grid-template-columns:repeat(20,minmax(0,1fr));gap:2px;height:14px;padding:2px;background:#0A0908;
  border:1px solid #2A2723;box-shadow:inset 0 1px 3px #000}
.segs i{background:#1C1A16;box-shadow:inset 0 0 0 1px #00000080}
.segs i.on{background:var(--c);box-shadow:0 0 5px var(--c),inset 0 1px 0 #FFFFFF66}
.sys-row.low .segs i.on{--c:var(--red);animation:lotj-blink 1s steps(2) infinite}
.sys-v{font:11px/14px var(--jet);color:var(--c,var(--ink));text-align:right;padding:1px 4px;background:#0A0908;
  border:1px solid #2A2723;text-shadow:0 0 6px var(--c,transparent)}
.sys-scale{display:grid;grid-template-columns:54px minmax(0,1fr) 40px;gap:8px}
.sys-scale .ticks{display:flex;justify-content:space-between;padding:0 2px;font:8px/10px "LotjAurebesh",var(--mono);color:var(--note)}
.sys-scale b{font-weight:normal}
.throttle{--c:var(--blue)}
#speed{-webkit-appearance:none;appearance:none;width:100%;height:14px;margin:0;background:
  repeating-linear-gradient(90deg,#3B6F92 0 1px,transparent 1px 10%),linear-gradient(180deg,#0A0908,#1C1A16);
  border:1px solid #2A2723;box-shadow:inset 0 1px 3px #000;cursor:pointer}
#speed::-webkit-slider-thumb{-webkit-appearance:none;width:12px;height:22px;border:1px solid #000;border-radius:2px;
  background:linear-gradient(90deg,#8A8F94,#E8ECEF 45%,#5A5F64);box-shadow:0 2px 0 #0D0C0A,0 0 8px #3399FF73}
#speed::-moz-range-thumb{width:12px;height:22px;border:1px solid #000;border-radius:2px;
  background:linear-gradient(90deg,#8A8F94,#E8ECEF 45%,#5A5F64)}
#speed:disabled{cursor:default;opacity:.6}
#sys-hyper.on{color:var(--green)}
.center{grid-area:center;display:flex;flex-direction:column;min-width:0;min-height:0;position:relative}
/* CHARACTER: inventory, equipment, stats and who over the RP LOG, with keys for every action. */
/* CHARACTER and AUTOMATIONS float over the deck: drag the head, resize the corner. */
.char{position:fixed;left:24%;top:9%;width:min(560px,92vw);height:min(470px,82vh);min-width:280px;min-height:200px;
  z-index:30;display:flex;flex-direction:column;background:var(--panel);resize:both;overflow:hidden;
  border:1px solid var(--stroke);box-shadow:var(--casing),0 12px 40px #000C}
#auto{left:30%;top:14%}
/* UI-17: a finger drags the head; the page does not scroll or zoom under it. */
.char-head{touch-action:none}
/* HAIL (ROOM-06): the destinations of a bare hail; a click hails there. */
#hail{left:34%;top:18%;width:min(480px,92vw);height:min(380px,82vh)}
.hail-list{display:grid;grid-template-columns:repeat(auto-fill,minmax(170px,1fr));gap:4px;margin-bottom:8px}
.hail-list .dk{height:auto;min-height:34px;min-width:0;flex-direction:column;align-items:flex-start;justify-content:center;padding:5px 8px}
.hail-list .dk .hint{white-space:normal;text-align:left}
.char-head{display:flex;align-items:center;gap:8px;padding:8px 10px 6px;flex-wrap:wrap;cursor:move;
  background:var(--bar);border-bottom:1px solid var(--stroke-lo)}
.char-tabs .dk,.char-btn{height:20px;min-width:0;align-items:center;padding:0 8px}
.char-tabs .dk.active{outline:1px solid var(--cream);outline-offset:1px}
.char-body{flex:1;min-height:0;overflow:auto;padding:4px 10px 10px}
.char-row{display:grid;grid-template-columns:minmax(0,1fr) auto;gap:8px;align-items:center;padding:5px 6px;
  background:var(--row);box-shadow:var(--inset);margin-bottom:4px}
.char-row .what{color:var(--paper);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.char-row .slot{color:var(--note);font-size:9px;display:block}
.char-row .dk{height:18px;min-width:0;padding:0 7px;align-items:center}
/* UI-10: the kind icon leads the row; the row's left edge takes its colour group. */
.char-row.has-ico{grid-template-columns:auto minmax(0,1fr) auto;box-shadow:var(--inset),inset 2px 0 0 var(--kind-misc,#8A7A50)}
.char-row.kind-arms{box-shadow:var(--inset),inset 2px 0 0 var(--kind-arms,#FF5E4D)}
.char-row.kind-wear{box-shadow:var(--inset),inset 2px 0 0 var(--kind-wear,#7FB6E6)}
.char-row.kind-supply{box-shadow:var(--inset),inset 2px 0 0 var(--kind-supply,#7BE08F)}
.char-row.kind-tech{box-shadow:var(--inset),inset 2px 0 0 var(--kind-tech,#5FD6E6)}
.char-row.kind-value{box-shadow:var(--inset),inset 2px 0 0 var(--kind-value,#F7C948)}
.char-row>.ico{font-size:14px}
.char-cell b .ico{margin-right:4px;font-size:11px}
.char-keys{display:flex;gap:4px}
.char-empty{color:var(--muted);padding:10px 4px}
.char-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(130px,1fr));gap:4px;margin-bottom:8px}
.char-cell{background:var(--row);box-shadow:var(--inset);padding:5px 7px}
.char-cell b{display:block;color:var(--note);font:9px var(--mono)}
.char-cell span{color:var(--paper)}
.char-sub{color:var(--amber);margin:8px 0 4px}
/* AUTO: bot loops and the plugin switches, each key with a tooltip. */
.auto-status{color:var(--note);font:10px var(--mono)}
.auto-status.on{color:var(--amber)}
.auto-keys{display:flex;flex-wrap:wrap;gap:4px}
.auto-keys .dk{height:22px;min-width:0;align-items:center;padding:0 9px}
.auto-settings{display:grid;grid-template-columns:repeat(auto-fill,minmax(170px,1fr));gap:4px}
.auto-settings .dk{height:auto;min-width:0;justify-content:space-between;align-items:center;padding:5px 8px}
.rp-head{display:flex;align-items:center;gap:12px;padding:8px max(13px,calc(var(--curve-pad,0px) + 3px)) 6px}
.title{font:11px/13px var(--title);color:var(--amber);white-space:nowrap;text-transform:uppercase}
.filters .dk{height:18px;min-width:40px;align-items:center;padding:0 8px}
.filters .dk.active{outline:1px solid var(--cream);outline-offset:1px}
.rp-body{flex:1;min-height:0;display:flex;flex-direction:column;padding:0 var(--curve-pad,0px);border-radius:0 0 var(--i-br) var(--i-bl);overflow:hidden}
.rp-body .lotj-term{background:transparent}
/* COMMS-05: a game tip pops up over the RP LOG's top right and closes by itself (z 12: a bar level). */
.rp-body{position:relative}
.tip-stack{position:absolute;top:6px;right:max(10px,var(--curve-pad,0px));z-index:12;display:flex;flex-direction:column;gap:4px;
  width:min(300px,70%);pointer-events:none}
.tip-pop{pointer-events:auto;cursor:pointer;display:flex;gap:6px;align-items:baseline;padding:5px 8px;border:1px solid var(--amber);
  border-radius:4px;background:#1A1815F2;box-shadow:0 4px 10px #000000A6,inset 0 1px 0 #FFFFFF14;font:10px/14px var(--jet);
  color:var(--paper);animation:tip-in .25s ease-out}
.tip-pop .tp-tag{flex:none;color:var(--amber);font:9px/14px var(--title);letter-spacing:.06em}
.tip-pop .tp-text{word-break:break-word}
.tip-pop.out{animation:tip-out .3s ease-in forwards}
@keyframes tip-in{from{opacity:0;transform:translateY(-6px)}to{opacity:1;transform:none}}
@keyframes tip-out{to{opacity:0;transform:translateY(-6px)}}
@media (prefers-reduced-motion:reduce){.tip-pop,.tip-pop.out{animation:none}}
.rp-body .lotj-term-out{padding:0 4px 4px;font:11px/15px var(--jet)}
.rp-body .line{position:relative;padding:5px 0 6px 116px;min-height:15px;color:var(--emote);word-break:break-word}
/* A game table row (lotj-terminal.lua .pre): fit 80 columns beside the time gutter. */
.rp-body .line.pre{--pre-gutter:124px;--pre-max:11px;word-break:normal}
.rp-body .line::before{content:attr(data-time);position:absolute;left:6px;top:7px;font:9px/12px var(--jet);color:var(--edge)}
.rp-body .line::after{content:"·";position:absolute;left:90px;top:5px;color:var(--edge)}
.rp-body .line.cont{padding-top:0;margin-top:-6px}
.rp-body .line.cont::before,.rp-body .line.cont::after{content:none}
.rp-body .line.echo{color:var(--cream);--out:transparent}
.rp-body .line.note{color:var(--muted);font-style:italic}
.rp-body .line.note::after{content:"◆";color:var(--amber)}
.rp-body .line.echo::after{content:"";left:86px;top:3px;bottom:3px;width:7px;background:linear-gradient(90deg,var(--edge) 0 2px,transparent 2px 4px,var(--out) 4px 7px)}
/* DECK-29: a sent command keeps the command colour, so it still reads as a command; its
   outcome is a bar just after the stroke (2026-12-06, the player's call); the hover is the game's answer. */
.rp-body .line.echo.out-ok{--out:var(--green)}
.rp-body .line.echo.out-incomplete{--out:var(--amber)}
.rp-body .line.echo.out-fail{--out:var(--red)}
.rp-body .line.echo[data-answer]{cursor:help}
.rp-body .line.tag{display:grid;grid-template-columns:48px 8px 36px 106px minmax(0,1fr);align-items:baseline;padding:5px 0 6px}
.rp-body .line.tag::before{position:static;padding-left:6px}
.rp-body .line.tag::after{content:none}
.rp-body .line .bar{align-self:stretch;width:3px;background:var(--c)}
.rp-body .line .tg{font:9px/12px var(--jet);color:var(--c)}
.rp-body .line .who{color:var(--cyan);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;padding-right:8px}
.rp-body .line .txt{color:var(--paper)}
.rp-body .line.ch-local{--c:var(--amber)}.rp-body .line.ch-tell{--c:var(--blue);background:#6FB2E612;box-shadow:var(--inset)}
.rp-body .line.ch-clan{--c:var(--green);background:#7FD36B12;box-shadow:var(--inset)}
.rp-body .line.ch-commnet,.rp-body .line.ch-ooc{--c:var(--blue)}
.rp-body .line.ch-tell .who,.rp-body .line.ch-clan .who{color:#FFFFFF}
.rp-body .line.ch-tell .txt,.rp-body .line.ch-clan .txt{color:var(--ink)}
/* UI-12: a chat tab shows its own channels; #rp-with holds that rule, built from the tab. */
/* DECK-21: an @NAME tab shows the tells with that person (#rp-with names them). */
.rp-body[data-filter="with"] .line:not(.ch-tell){display:none}
.right{grid-area:right;display:flex;flex-direction:column;min-height:0;gap:4px}
.holo{flex:1;gap:8px;--pad-y:8px;--pad-x:6px;background:radial-gradient(ellipse at 50% 40%,var(--holo-bg1,#0D2238) 0%,var(--holo-bg2,#03070C) 80%);
  border:1px solid var(--holo-edge,#3B6F92);box-shadow:var(--inset)}
.holo-head{display:flex;justify-content:space-between;align-items:flex-start;padding:0 4px}
.holo-title{font:12px/14px var(--title);color:var(--holo-ink,#E6F6FF)}
.holo-sub{font-size:9px;color:var(--holo-dim,#6FA8C8);margin-top:5px}
.holo-hi{color:var(--holo-ink,#E6F6FF)}.holo-dim{color:var(--holo-dim,#6FA8C8)}
.legend-wrap{position:relative}
.legend-btn{display:inline-flex;align-items:center;gap:5px;height:21px;padding:0 8px;cursor:help;font:9px var(--mono);
  color:#BDF0FFCC;background:#BDF0FF14;border:1px solid #BDF0FF59;box-shadow:var(--inset)}
.legend-btn i{font:8px/9px var(--mono);font-style:normal;width:10px;height:10px;border:1px solid #BDF0FFB2;text-align:center}
.legend-btn.amber-btn{color:#F0B13ACC;background:#F0B13A14;border-color:#F0B13A59}
.legend-btn.amber-btn i{border-color:#F0B13AB2}
.legend-tip{display:none;position:absolute;right:0;top:26px;z-index:3;width:260px;padding:10px 12px;flex-direction:column;gap:6px;
  background:var(--well);border:1px solid var(--stroke);box-shadow:var(--casing);color:var(--ink);font-size:9px}
.legend-tip b{color:var(--amber);font-weight:normal;font-size:10px}
.legend-wrap:hover .legend-tip,.legend-wrap:focus-within .legend-tip,.legend-wrap.open .legend-tip{display:flex}
.holo-stage{position:relative;flex:1 1 auto;min-height:160px}
.holo-view{position:absolute;inset:0}
/* Console hardware per theme (data-hw on the page, src/domain/deck-themes.lua,
   docs/ui/faction-themes.md): the same layout, another culture's machine:
   its material, its section labels, its frames, its keys and its screens. */
:root{
}
.panel,.casing,.inset,.screen,.holo,.char{border-radius:var(--box-radius,0)}
.holo{position:relative}
.holo::after{content:"";position:absolute;inset:0;pointer-events:none;border-radius:inherit}
.title,.room-name,.holo-title,.look-name,.sub{letter-spacing:var(--title-track,0)}
.title,.sub,.holo-title{font-family:var(--title)}
.dk::after{content:"";position:absolute;inset:0;pointer-events:none;border-radius:inherit}
.dk .lbl,.dk .hint{position:relative;z-index:1}

/* NEUTRAL · Corellian freighter: worn warm metal, rivets, stamped label plates, chunky caps, amber CRT. */
[data-hw="freighter"] .panel,[data-hw="freighter"] .casing{background-image:radial-gradient(circle at 6px 6px,#8A846F 0 1.6px,transparent 2px),
  radial-gradient(circle at calc(100% - 6px) 6px,#8A846F 0 1.6px,transparent 2px)}
[data-hw="freighter"] .sub{display:inline-block;align-self:flex-start;padding:2px 7px;margin:2px 0 -2px;background:#1A1815;border:1px solid #5C574E;
  box-shadow:inset 0 1px 0 #FFFFFF14,0 1px 0 #000}
[data-hw="freighter"] .dk{border:2px solid #0D0C0A;box-shadow:inset 0 2px 0 #FFFFFF66,inset 0 -4px 0 #00000066,0 3px 0 1px #0D0C0A}
[data-hw="freighter"] .holo::after{background:repeating-linear-gradient(0deg,#00000038 0 1px,transparent 1px 3px),radial-gradient(ellipse,transparent 60%,#000000AA 100%)}

/* REPUBLIC · Clone Wars cruisers: white bezels, Republic-red tabs, white keys on a coloured band, blue holograms. */
[data-hw="senate"] .top{border-bottom:3px solid #E9ECEF;box-shadow:0 3px 0 #C8102E}
[data-hw="senate"] .casing,[data-hw="senate"] .screen{border:2px solid #DCE1E7;border-top:4px solid #C8102E;box-shadow:0 6px 14px #00000080}
[data-hw="senate"] .sub{display:inline-block;align-self:flex-start;padding:2px 10px;margin:4px 0 -6px;background:#C8102E;color:#FFFFFF;border-radius:8px 8px 0 0}
[data-hw="senate"] .dk{background:linear-gradient(180deg,#FFFFFF 0%,#DCE1E7 60%,#B8C0CA 100%);color:#1C1F26;
  border:1px solid #6E7782;border-bottom:5px solid var(--k2);box-shadow:0 2px 0 #00000080,0 0 10px var(--k-glow)}
[data-hw="senate"] .dk .lbl,[data-hw="senate"] .dk .hint{color:#1C1F26;text-shadow:none}
[data-hw="senate"] .holo::after{background:repeating-linear-gradient(0deg,#5FB4FF14 0 1px,transparent 1px 4px);box-shadow:inset 0 0 40px #5FB4FF33}

/* JEDI · Temple: sandstone, double bronze frames, engraved centred labels, round bronze stones, holocron glow. */
[data-hw="temple"] .panel{background-image:linear-gradient(180deg,#3A2E22,#2A2118)}
[data-hw="temple"] .casing,[data-hw="temple"] .screen{border:3px double var(--edge)}
[data-hw="temple"] .sub{text-align:center;color:var(--edge);text-shadow:0 1px 0 #000,0 -1px 0 #FFFFFF22;margin:4px 0 0}
[data-hw="temple"] .sub::before{content:"⟡  "}[data-hw="temple"] .sub::after{content:"  ⟡"}
[data-hw="temple"] .dk{background:radial-gradient(ellipse at 50% 30%,#F6DFAE 0%,#C99A58 55%,#7A5426 100%);color:#2A1C0E;
  border:1px solid #5A3E1E;border-bottom:3px solid var(--k2);box-shadow:inset 0 1px 0 #FFF5DD,0 2px 0 #2A1A0E,0 0 14px var(--k-glow)}
[data-hw="temple"] .dk .lbl,[data-hw="temple"] .dk .hint{color:#2A1C0E;text-shadow:none}
[data-hw="temple"] .holo::after{box-shadow:inset 0 0 50px #8ED3F040}
[data-hw="temple"] .title{text-transform:none}

/* SEPARATIST · droid foundries: Geonosian curves, honeycomb hull, hex chip labels, hexagonal ochre plates, amber sensors. */
[data-hw="droid"] .sub{display:inline-block;align-self:flex-start;padding:2px 14px;margin:2px 0 -2px;background:#C8902E;color:#1E1406;
  clip-path:polygon(7px 0,calc(100% - 7px) 0,100% 50%,calc(100% - 7px) 100%,7px 100%,0 50%)}
[data-hw="droid"] .dk{clip-path:polygon(9px 0,calc(100% - 9px) 0,100% 50%,calc(100% - 9px) 100%,9px 100%,0 50%);padding:0 14px;
  background:linear-gradient(180deg,#F2C77A 0%,#C8902E 50%,#7A5214 100%);color:#2A1A06;box-shadow:inset 0 -4px 0 var(--k2)}
[data-hw="droid"] .dk.off{background:linear-gradient(180deg,#5A5040,#3A3226);color:#E8D2A8}
[data-hw="droid"] .dk .lbl{color:inherit;text-shadow:none}
[data-hw="droid"] .box-head{border-bottom:2px dotted var(--amber);padding-bottom:3px}
[data-hw="droid"] .holo::after{background:radial-gradient(circle at 50% 50%,transparent 60%,#E07B2422 100%)}

/* EMPIRE · bridge: gunmetal with vent strips, red-ruled labels, white square LED keys, cut-corner vector screens. */
[data-hw="bridge"] .panel{background:repeating-linear-gradient(90deg,#0000004D 0 2px,transparent 2px 6px) top/100% 10px no-repeat,var(--panel)}
[data-hw="bridge"] .sub{border-left:3px solid #FF5A45;padding-left:6px;text-transform:uppercase}
[data-hw="bridge"] .sub::after{content:"  ▮▮▯";color:#5C6168}
[data-hw="bridge"] .dk{background:linear-gradient(180deg,#F4F5F7 0%,#D6D9DD 55%,#A9AEB4 100%);color:#1A1C1F;
  box-shadow:inset 0 1px 0 #FFF,inset 0 -2px 0 #0000004D,0 0 0 2px #0B0C0E,0 3px 0 2px #0B0C0E}
[data-hw="bridge"] .dk::before{content:"";position:absolute;left:5px;right:5px;top:3px;height:2px;background:var(--k2);box-shadow:0 0 5px var(--k2)}
[data-hw="bridge"] .dk.off::before{background:#3A3E44;box-shadow:none}
[data-hw="bridge"] .dk .lbl,[data-hw="bridge"] .dk .hint{color:#1A1C1F;text-shadow:none}
[data-hw="bridge"] .box-head,[data-hw="bridge"] .char-head{background:repeating-linear-gradient(90deg,#00000040 0 2px,transparent 2px 5px);padding:2px 4px}
[data-hw="bridge"] .holo{clip-path:polygon(18px 0,calc(100% - 18px) 0,100% 18px,100% calc(100% - 18px),calc(100% - 18px) 100%,18px 100%,0 calc(100% - 18px),0 18px)}
[data-hw="bridge"] .title,[data-hw="bridge"] .room-name{text-transform:uppercase}

/* REBELLION · fighters: battered grey, orange squadron stripes, stencil labels, toggle caps, green targeting CRT. */
[data-hw="rebel"] .casing,[data-hw="rebel"] .panel{border-left:5px solid #E8891C}
[data-hw="rebel"] .sub{color:#E8891C}
[data-hw="rebel"] .dk{background:linear-gradient(180deg,#8E9092 0%,#5E6062 100%);color:#F2F0EA;border:1px solid #1A1A1A;
  border-top:4px solid var(--k2);box-shadow:0 2px 0 #000,inset 0 1px 0 #FFFFFF33}
[data-hw="rebel"] .dk::before{content:"";position:absolute;left:-1px;top:-4px;bottom:-1px;width:4px;background:#E8891C}
[data-hw="rebel"] .dk .lbl{color:#F2F0EA;text-shadow:0 1px 0 #000}
[data-hw="rebel"] .holo::after{background:repeating-linear-gradient(0deg,#00000044 0 1px,transparent 1px 3px),radial-gradient(ellipse,transparent 55%,#000000AA 100%)}

/* MANDALORIAN · beskar for what must be tough: the frame, the top plate and the rims round
   the screens are Damascus beskar (the lotj-grain worklet: broad, smooth waves). Panels are
   matte charcoal with curved corners and a thin salmon-red pinstripe; keys are painted
   charcoal with a clan-red edge and a glow of their colour; a T-visor mark and amber lights
   by each label; a forge-sigil badge. */
[data-hw="beskar"] .deck{background-image:paint(lotj-grain);--grain-amount:.35}
[data-hw="beskar"] .main{gap:6px;padding:6px}
[data-hw="beskar"] .top{background-image:paint(lotj-grain),linear-gradient(180deg,var(--case) 0 20px,#3A3F44 20px,#26292C);--grain-amount:.4}
[data-hw="beskar"] .panel{border-color:#3A3E42;box-shadow:inset 0 0 0 2px #17191B,inset 0 0 0 3px #D9705F66,var(--inset)}
[data-hw="beskar"] .casing{border-color:#3A3E42;box-shadow:inset 0 0 0 2px #17191B,inset 0 0 0 3px #D9705F66,var(--casing)}
[data-hw="beskar"] :is(.screen,.holo){position:relative;isolation:isolate}
[data-hw="beskar"] :is(.screen,.holo)::before{content:"";position:absolute;inset:0;z-index:-1;pointer-events:none;border-radius:inherit;padding:4px;--grain-amount:.45;
  background-image:paint(lotj-grain),linear-gradient(135deg,#9AA3AB,#3A3E42 40%,#B8C2CA 65%,#4A5056);
  -webkit-mask:linear-gradient(#000 0 0) content-box,linear-gradient(#000 0 0);-webkit-mask-composite:xor;
  mask:linear-gradient(#000 0 0) content-box,linear-gradient(#000 0 0);mask-composite:exclude}
[data-hw="beskar"] .sub{text-transform:uppercase;font-size:12px;color:#E6EBEF}
[data-hw="beskar"] .sub::before{content:"";display:inline-block;width:9px;height:8px;margin-right:5px;vertical-align:0;border-radius:2px;
  background:linear-gradient(#B3202A,#B3202A) top/100% 3px no-repeat,linear-gradient(#B3202A,#B3202A) center top/3px 100% no-repeat}
[data-hw="beskar"] .sub::after{content:"";display:inline-block;width:22px;height:7px;margin-left:7px;vertical-align:1px;
  background:linear-gradient(#E8E0CC,#E8E0CC) right top/3px 3px no-repeat,linear-gradient(#E0303A,#E0303A) right bottom/3px 3px no-repeat,
  radial-gradient(circle,#F0B040 0 1.2px,transparent 1.7px) left top/4px 3.5px}
[data-hw="beskar"] .top::before{content:"";flex:0 0 22px;height:22px;
  background:url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'%3E%3Ccircle cx='32' cy='32' r='29' fill='%230B0B0C' stroke='%23B3202A' stroke-width='5'/%3E%3Ccircle cx='32' cy='32' r='22' fill='none' stroke='%23E0A030' stroke-width='2.5'/%3E%3Cpath d='M17 25Q32 49 47 25Q32 39 17 25Z' fill='%23E8E0CC'/%3E%3Cpath d='M32 13L36 29L32 42L28 29Z' fill='%23E8E0CC'/%3E%3Crect x='23' y='45' width='18' height='4' rx='2' fill='%23E8E0CC'/%3E%3C/svg%3E") center/contain no-repeat}
[data-hw="beskar"] .top::after{content:"";flex:0 0 28px;height:9px;border-radius:4px;opacity:.75;
  background:repeating-linear-gradient(90deg,#E0A030 0 2px,#3A2A10 2px 4px)}
[data-hw="beskar"] .dk{background:linear-gradient(180deg,#363A3E,#202326);
  color:#E6EBEF;border:1px solid #000;border-left:3px solid #B3202A;border-bottom:3px solid var(--k2);box-shadow:inset 0 -7px 9px -7px var(--k-glow),0 1px 0 #00000080;--wear-amount:.08}
[data-hw="beskar"] .dk .lbl{color:#E6EBEF;text-shadow:0 1px 0 #000}
[data-hw="beskar"] .dk .hint{color:#AEB6BD}
[data-hw="beskar"] .title,[data-hw="beskar"] .room-name{font-size:15px;text-transform:uppercase}

/* HUTT CARTEL · palace: gold arches, cartouche labels, ornate double gold, gem keys, swamp-green screens. */
[data-hw="palace"] .casing,[data-hw="palace"] .panel{border:2px solid var(--edge);box-shadow:0 0 0 3px #2E2614,0 0 0 4px #B08A3A,var(--casing)}
[data-hw="palace"] .sub{display:inline-block;align-self:flex-start;padding:1px 10px;border:1px solid #E0B44A;border-radius:12px;background:#2E2614;color:#FFE9A0}
[data-hw="palace"] .dk{background:radial-gradient(ellipse at 40% 30%,#FFF3C0 0%,#E0B44A 45%,#7A5A18 100%);color:#2E2006;border:1px solid #4A3608;
  box-shadow:inset 0 0 0 2px var(--k2),0 2px 0 #2E2006}
[data-hw="palace"] .dk.off{background:radial-gradient(ellipse at 40% 30%,#8A9A4A,#3A4618);color:#F2F0C0}
[data-hw="palace"] .dk .lbl{color:inherit;text-shadow:none}

/* SITH · obsidian: black glass shards, crimson edges and glow, rune-marked labels. */
[data-hw="sith"] .casing,[data-hw="sith"] .panel,[data-hw="sith"] .holo{clip-path:polygon(0 0,calc(100% - 22px) 0,100% 22px,100% 100%,22px 100%,0 calc(100% - 22px));
  border-color:#5A1A20;box-shadow:inset 0 0 24px #B0141E33}
[data-hw="sith"] .sub{text-transform:uppercase;color:#FF4A56;text-shadow:0 0 6px #E01E2A}
[data-hw="sith"] .sub::before{content:"⟁ "}
[data-hw="sith"] .dk{background:linear-gradient(180deg,#1E1416,#0A0607);color:#FFB8BE;border:1px solid var(--k2);
  box-shadow:0 0 10px var(--k-glow),inset 0 0 8px #00000080;clip-path:polygon(0 0,calc(100% - 8px) 0,100% 8px,100% 100%,8px 100%,0 calc(100% - 8px))}
[data-hw="sith"] .dk .lbl{color:#FFB8BE;text-shadow:0 0 6px #E01E2A}
[data-hw="sith"] .title,[data-hw="sith"] .room-name{text-transform:uppercase;text-shadow:0 0 8px #E01E2A88}

/* BLACK SUN · syndicate: black glass, a gold sun in each corner, neon outline keys and labels. */
[data-hw="syndicate"]{--curve-pad:9px}
[data-hw="syndicate"] .screen{position:relative;isolation:isolate}
[data-hw="syndicate"] .casing::after,[data-hw="syndicate"] .panel::after,[data-hw="syndicate"] .screen::after,[data-hw="syndicate"] .holo::after{content:"";position:absolute;inset:0;z-index:2;pointer-events:none;border-radius:inherit;
  background-image:radial-gradient(circle at 4px 4px,#D4AF37 0 1.5px,#D4AF3733 2.5px,transparent 4.5px),
  radial-gradient(circle at calc(100% - 4px) 4px,#D4AF37 0 1.5px,#D4AF3733 2.5px,transparent 4.5px),
  radial-gradient(circle at 4px calc(100% - 4px),#D4AF37 0 1.5px,#D4AF3733 2.5px,transparent 4.5px),
  radial-gradient(circle at calc(100% - 4px) calc(100% - 4px),#D4AF37 0 1.5px,#D4AF3733 2.5px,transparent 4.5px)}
[data-hw="syndicate"] .sub{color:#39FF88;text-shadow:0 0 5px #39FF88;border-bottom:1px solid #39FF8866}
[data-hw="syndicate"] .dk{background:#0B0E0C;color:var(--k2);border:1px solid var(--k2);box-shadow:0 0 8px var(--k-glow),inset 0 0 6px var(--k-glow)}
[data-hw="syndicate"] .dk .lbl{color:inherit;text-shadow:0 0 4px currentColor}

/* NABOO ROYAL: polished chrome, chrome badge labels, pill keys with a yellow band, art-deco curves. */
[data-hw="royal"] .casing,[data-hw="royal"] .panel{background-image:linear-gradient(180deg,#FFFFFF14 0%,transparent 30%,#FFFFFF08 100%);border:1px solid #B8C0CA}
[data-hw="royal"] .sub{display:inline-block;align-self:flex-start;padding:1px 12px;border-radius:999px;color:#1A1D22;
  background:linear-gradient(180deg,#FFFFFF,#B8C0CA);box-shadow:inset 0 -2px 0 #E8C547}
[data-hw="royal"] .dk{background:linear-gradient(180deg,#FFFFFF 0%,#C9D0D8 40%,#8A929C 60%,#E6EAEE 100%);color:#1A1D22;
  border:1px solid #6A727C;border-left:4px solid var(--k2);box-shadow:inset 0 -3px 0 #E8C547,0 2px 4px #00000080}
[data-hw="royal"] .dk .lbl{color:#1A1D22;text-shadow:none}
[data-hw="royal"] .title{text-transform:uppercase}

/* MON CALAMARI · reef: organic curves, caustic light, bubble labels, ocean-glass pebbles, porthole screens. */
[data-hw="reef"] .panel,[data-hw="reef"] .casing{background-image:radial-gradient(ellipse at 30% 20%,#5FE0D814 0%,transparent 45%),radial-gradient(ellipse at 80% 90%,#2A7A8A1A 0%,transparent 50%)}
[data-hw="reef"] .holo{border-radius:60px 20px 60px 20px}
[data-hw="reef"] .sub{display:inline-block;align-self:flex-start;padding:1px 10px;border-radius:999px;background:#1E4A52;color:#D8FFFA}
[data-hw="reef"] .dk{background:linear-gradient(160deg,#8EF0E8 0%,#2E9A9A 55%,#0E4A52 100%);color:#04232A;border:1px solid #062E36;
  box-shadow:inset 0 -4px 6px -2px var(--k2)}
[data-hw="reef"] .dk.off{background:linear-gradient(160deg,#3E6A72,#14363E);color:#CFF6F2}
[data-hw="reef"] .dk .lbl{color:inherit;text-shadow:none}

/* FIRST ORDER: glossy black, thin red rules under every label, white outline keys, red on hover. */
[data-hw="order"] .casing,[data-hw="order"] .panel{border:1px solid #3A3A40;box-shadow:none}
[data-hw="order"] .sub,[data-hw="order"] .box-head{border-bottom:1px solid #E3242B;padding-bottom:3px;text-transform:uppercase}
[data-hw="order"] .dk{background:transparent;color:#F4F4F6;border:1px solid #E0E0E4;border-left:3px solid var(--k2);box-shadow:none}
[data-hw="order"] .dk:hover{background:#E3242B;border-color:#E3242B}
[data-hw="order"] .dk .lbl{color:inherit;text-shadow:none}
[data-hw="order"] .title,[data-hw="order"] .room-name{text-transform:uppercase}

/* PIRATES · scrap: rusted patched plates, bolts, red painted tags, crooked keys. */
[data-hw="scrap"] .panel,[data-hw="scrap"] .casing{border-style:dashed;
  background-image:radial-gradient(circle at 5px 5px,#8A6A5A 0 1.5px,transparent 2px),radial-gradient(circle at calc(100% - 5px) 5px,#8A6A5A 0 1.5px,transparent 2px)}
[data-hw="scrap"] .sub{display:inline-block;align-self:flex-start;padding:1px 8px;background:#8A1E14;color:#F2D8C8;transform:rotate(-2deg)}
[data-hw="scrap"] .dk:nth-child(odd){transform:rotate(-.6deg)}
[data-hw="scrap"] .dk:nth-child(even){transform:rotate(.5deg)}
[data-hw="scrap"] .dk::before{content:"";position:absolute;right:-3px;top:-3px;width:9px;height:6px;background:#5A3A2ACC;border:1px dashed #B89A86;transform:rotate(4deg)}

/* SHIPYARD · big engineering: white plasteel with panel seams, dark screens in white bezels, orange safety marks. */
[data-hw="plasteel"] .top{color:#1C2126;border-bottom:2px solid #E5671A}
[data-hw="plasteel"] .top .legend-btn{color:#1C2126;background:#FFFFFF99;border-color:#7C848D;box-shadow:none}
[data-hw="plasteel"] .top .legend-btn i{border-color:#3E464E}
[data-hw="plasteel"] .top .conn{color:#1E7A3A}[data-hw="plasteel"] .top .theme,[data-hw="plasteel"] .top-clock{color:#3E464E}
[data-hw="plasteel"] .panel{background:repeating-linear-gradient(0deg,#00000012 0 1px,transparent 1px 64px),linear-gradient(180deg,#DCE0E5,#C3C9CF);border-color:#9AA2AA}
[data-hw="plasteel"] .casing,[data-hw="plasteel"] .screen,[data-hw="plasteel"] .holo{border:3px solid #E9EEF2;box-shadow:inset 0 0 0 1px #7C848D,0 2px 6px #00000055}
[data-hw="plasteel"] .sub{color:#2A2F35;border-left:4px solid #E5671A;padding-left:5px;text-transform:uppercase;font-weight:700}
[data-hw="plasteel"] .dk{background:linear-gradient(180deg,#FFFFFF,#D3D8DE);color:#1C2126;border:1px solid #7C848D;border-left:5px solid var(--k2);
  box-shadow:0 1px 0 #FFFFFF,0 2px 3px #00000055}
[data-hw="plasteel"] .dk .lbl,[data-hw="plasteel"] .dk .hint{color:#1C2126;text-shadow:none}

/* ARMS MAKER · armory: olive plate, hazard-striped heads, stencil labels, heavy keys. */
[data-hw="armory"] .box-head,[data-hw="armory"] .char-head{border-top:4px solid transparent;
  border-image:repeating-linear-gradient(45deg,#CBA44B 0 6px,#141B16 6px 12px) 4}
[data-hw="armory"] .sub{text-transform:uppercase;color:#CBA44B}
[data-hw="armory"] .title,[data-hw="armory"] .room-name{text-transform:uppercase;font-weight:400}
[data-hw="armory"] .dk{border-width:2px}

/* MINING · guild rigs: oxidized iron and ochre dirt, bolted plates, hazard-tab labels, chunky worn keys, dusty CRT. */
[data-hw="mining"] .screen{border:2px solid #5E3E26;box-shadow:inset 0 0 0 1px #000,inset 0 0 36px #000000CC}
[data-hw="mining"] .panel,[data-hw="mining"] .casing{
  background-image:radial-gradient(circle at 7px 7px,#B8783E 0 2.2px,#2A1E15 2.6px,transparent 3.2px),radial-gradient(circle at calc(100% - 7px) 7px,#B8783E 0 2.2px,#2A1E15 2.6px,transparent 3.2px),
  radial-gradient(circle at 7px calc(100% - 7px),#B8783E 0 2.2px,#2A1E15 2.6px,transparent 3.2px),radial-gradient(circle at calc(100% - 7px) calc(100% - 7px),#B8783E 0 2.2px,#2A1E15 2.6px,transparent 3.2px);border:2px solid #5E3E26}
[data-hw="mining"] .sub{display:inline-block;align-self:flex-start;padding:2px 8px 2px 6px;background:#16100B;color:#E8A53A;
  border-left:10px solid transparent;border-image:repeating-linear-gradient(45deg,#E8A53A 0 4px,#16100B 4px 8px) 0 0 0 10;text-transform:uppercase}
[data-hw="mining"] .dk{height:32px;background:linear-gradient(180deg,#5A4632,#3A2A1C);color:#F2DEC0;border:2px solid #120C08;
  box-shadow:inset 0 2px 0 #FFFFFF22,inset 0 -4px 0 #00000088,0 2px 0 #000;border-top:4px solid var(--k2)}
[data-hw="mining"] .dk .lbl{color:#F2DEC0;text-shadow:0 1px 0 #000}
[data-hw="mining"] .holo::after{box-shadow:inset 0 0 60px #000000CC}
[data-hw="mining"] .title,[data-hw="mining"] .room-name{text-transform:uppercase}

/* SALVAGE · shipbreakers (Bracca) and back-alley engineers: corroded steel, rain streaks, tape labels, yellow work lights. */
[data-hw="salvage"] .top{border-bottom:2px solid #E0B020;box-shadow:0 2px 14px #E0B02055}
[data-hw="salvage"] .screen{border:1px solid #121614;box-shadow:inset 0 0 0 1px #2A322E,inset 0 0 28px #000000B0,inset 0 -10px 24px #E0B0200F}
[data-hw="salvage"] .sub{display:inline-block;align-self:flex-start;padding:1px 9px;background:#E8D24A;color:#1E2321;transform:rotate(-1.5deg);
  box-shadow:1px 2px 0 #00000066;text-transform:uppercase}
[data-hw="salvage"] .dk{background:linear-gradient(180deg,#6E7A72,#3E4842);color:#EEF4EF;border:1px solid #121614;border-bottom:3px solid var(--k2)}
[data-hw="salvage"] .dk::before{content:"";position:absolute;left:-3px;top:2px;width:14px;height:6px;background:#E8D24ACC;transform:rotate(-20deg)}
[data-hw="salvage"] .dk .lbl{color:#EEF4EF;text-shadow:0 1px 0 #000}
[data-hw="salvage"] .holo::after{background:repeating-linear-gradient(0deg,#00000044 0 1px,transparent 1px 3px);opacity:.7}
/* UI-14 · clean mode (html[data-clean], the kit's LotjLook): the console's
   decorative layers go (material and wear plates, scanlines and vignettes,
   rivets and pinstripes, key stripes and patches, title ornaments); the
   kit's clean rule already zeroes wear, grain, glows and shadows. The
   theme's colours stay. */
html[data-read] .holo::after,html[data-read] .holo::before,html[data-read] .casing::before,html[data-read] .casing::after,
html[data-read] .panel::before,html[data-read] .panel::after,html[data-read] .screen::before,html[data-read] .screen::after,
html[data-read][data-hw] .dk::before,html[data-read] .dk::after,html[data-read][data-hw] .sub::before,html[data-read][data-hw] .sub::after,
html[data-clean] .holo::after,html[data-clean] .holo::before,
html[data-clean] .casing::before,html[data-clean] .casing::after,
html[data-clean] .panel::before,html[data-clean] .panel::after,
html[data-clean] .screen::before,html[data-clean] .screen::after,
html[data-clean][data-hw] .dk::before,html[data-clean] .dk::after,
html[data-clean][data-hw] .sub::before,html[data-clean][data-hw] .sub::after,
html[data-read][data-hw] .top::before,html[data-read][data-hw] .top::after,html[data-read] .cp-sky::after,
html[data-clean][data-hw] .top::before,html[data-clean][data-hw] .top::after,
html[data-clean] .cp-sky::after{content:none!important;background:none!important}
/* data-hw sits on the html element too: the theme rules use html[data-clean][data-hw], never a descendant.
   Beskar's Damascus grain is a paint() image of its own; the key's under-glow strip goes with the glows. */
html[data-read][data-hw="beskar"] .deck,html[data-clean][data-hw="beskar"] .deck{background-image:none!important}
html[data-read][data-hw="beskar"] .top,
html[data-clean][data-hw="beskar"] .top{background-image:linear-gradient(180deg,var(--case) 0 20px,#3A3F44 20px,#26292C)!important}
html[data-read] .dk,html[data-clean] .dk{box-shadow:none!important}

/* Rounded consoles (box radius >= 8 px): text keeps out of the corner arcs, padding >= radius x .3 + 4 px,
   and a section label starts clear of the curve of the box it straddles. Square consoles keep --pad-y/--pad-x. */
[data-hw="senate"]{--curve-pad:7px}[data-hw="temple"]{--curve-pad:9px}[data-hw="droid"]{--curve-pad:12px}[data-hw="beskar"]{--curve-pad:10px}
[data-hw="palace"]{--curve-pad:16px}[data-hw="royal"]{--curve-pad:11px}[data-hw="reef"]{--curve-pad:15px}
.left,.room-card,.look,.radar,.tbox,.holo{padding:max(var(--curve-pad,0px),var(--pad-y)) max(var(--curve-pad,0px),var(--pad-x))}
.exits,.contacts,.inset:not(.tbox){padding:var(--pad-y) var(--pad-x)}
/* Concentric corners: a box inside a rounded shell takes the shell's shape. Each shell names
   its inner corners (--i-*), its own corner (the theme's --r-*) less the gap to its children;
   a box in a corner rounds that corner by it, the rest by --in-r (the smallest, at most 8 px). */
.left,.holo,.radar,.tbox{--gap:max(var(--curve-pad,0px),var(--pad-x))}
.rp{--gap:1px}
.left,.holo,.radar,.tbox,.rp,.bottom{--i-tl:max(min(2px,var(--r-tl,0px)),calc(var(--r-tl,0px) - var(--gap)));--i-tr:max(min(2px,var(--r-tr,0px)),calc(var(--r-tr,0px) - var(--gap)));--i-br:max(min(2px,var(--r-br,0px)),calc(var(--r-br,0px) - var(--gap)));--i-bl:max(min(2px,var(--r-bl,0px)),calc(var(--r-bl,0px) - var(--gap)));--in-r:clamp(min(2px,var(--r-min,0px)),calc(var(--r-min,0px) - var(--gap)),8px)}
.left > .col > :is(.screen,.casing,.inset),.radar > .inset,.holo-stage,.radar-stage,.bottom .cmdbar{border-radius:var(--in-r)}
.holo-stage,.radar-stage{overflow:hidden}
.left > .col > :first-child{border-top-left-radius:var(--i-tl);border-top-right-radius:var(--i-tr)}
.left > .col > :last-child{border-bottom-left-radius:var(--i-bl);border-bottom-right-radius:var(--i-br)}
.left > .col > .keyrow:first-child > .dk:first-child{border-top-left-radius:var(--i-tl)}
.left > .col > .keyrow:first-child > .dk:last-child{border-top-right-radius:var(--i-tr)}
.holo > .keyrow:last-child > .dk:first-child,.radar > .radar-keys:last-child > .dk:first-child{border-bottom-left-radius:var(--i-bl)}
.holo > .keyrow:last-child > .dk:last-child,.radar > .radar-keys:last-child > .dk:last-child{border-bottom-right-radius:var(--i-br)}
.tbox > .dk.fire:last-child{border-bottom-left-radius:var(--i-bl);border-bottom-right-radius:var(--i-br)}
.dock > .dk:last-child{border-top-right-radius:var(--i-tr);border-bottom-right-radius:var(--i-br)}
/* A browser draws a corner at most half the box: the 56 px bottom panel's stop at 28 px. */
.bottom.panel{--i-tr:max(min(2px,var(--r-tr,0px)),calc(min(var(--r-tr,0px),28px) - var(--gap)));--i-br:max(min(2px,var(--r-br,0px)),calc(min(var(--r-br,0px),28px) - var(--gap)))}
/* The LEGEND keys sit in their shell's top-right corner (the map's head pads 4 px more). */
.holo > .holo-head .legend-btn{border-top-right-radius:max(min(2px,var(--i-tr)),calc(var(--i-tr) - 5px))}
.radar > .box-head .legend-btn{border-top-right-radius:max(min(2px,var(--i-tr)),calc(var(--i-tr) - 1px))}
.exits > .exit{border-radius:max(min(2px,var(--in-r)),calc(var(--in-r) - var(--pad-x)))}
:is([data-hw="senate"],[data-hw="temple"],[data-hw="droid"],[data-hw="beskar"],[data-hw="palace"],[data-hw="royal"],[data-hw="reef"]) .sub{margin-left:var(--curve-pad)}
.holo-note{position:absolute;top:6px;left:8px;right:8px;text-align:center;font-size:9px;color:var(--holo-dim,#6FA8C8);letter-spacing:1px;pointer-events:none}
.holo-empty{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;color:var(--holo-dim,#6FA8C8);letter-spacing:1px}
.holo-floors{position:absolute;top:0;right:4px;display:flex;flex-direction:column;gap:3px}
.holo-floors button{min-width:24px;border:1px solid var(--holo-edge,#3B6F92);background:var(--holo-glass,#061624D9);color:var(--holo-dim,#6FA8C8);cursor:pointer;font:9px var(--mono)}
.holo-floors button[aria-pressed="true"]{background:var(--holo-hi,#6FD8FF);color:var(--holo-bg2,#03070C)}
.holo .keyrow{padding:0 8px}
.dk.mapkey{flex:1 1 auto;min-width:max-content;height:26px;align-items:center;padding:0 8px}
.dk.mapkey.zoom{min-width:28px;flex:0 0 28px;padding:0}
.places{position:absolute;left:0;top:0;z-index:2;width:min(260px,80%);background:var(--holo-glass,#061624F2);border:1px solid var(--holo-edge,#3B6F92);
  box-shadow:var(--casing);padding:8px 10px;max-height:75%;overflow:auto}
.place{display:flex;justify-content:space-between;gap:8px;width:100%;border:0;background:none;padding:0;margin-bottom:8px;
  color:#CFE9F7;font:inherit;cursor:pointer;text-align:left}
.place:hover{color:#FFFFFF}.place .c{color:var(--holo-dim,#6FA8C8)}.place.here .c{color:#FFB22E}
.radar{flex:0 0 auto;--pad-y:8px;--pad-x:10px;display:flex;flex-direction:column;gap:6px}
.radar-stage{position:relative;height:210px}
.contacts{--pad-y:8px;--pad-x:10px}
.contact{display:grid;grid-template-columns:minmax(0,1fr) 70px;width:100%;border:0;background:none;padding:0;margin-bottom:7px;
  color:var(--ink);font:inherit;text-align:left;cursor:pointer}
.contact.target{color:var(--red)}
.radar-keys{display:flex;gap:14px}
.rk{display:inline-flex;align-items:center;gap:6px;border:0;background:none;padding:0;color:var(--ink);font:9px var(--mono);cursor:pointer}
.rk i{width:14px;height:14px;border-radius:50%;background:radial-gradient(circle at 50% 35%,#FFDB80,#FF9E1F 60%,#B25905);
  box-shadow:0 0 8px #FF9E1F8C,0 2px 1px #000000CC}
/* NAV-07: chaff is out: its lamp burns white-hot and pulses until the game says it cleared. */
.rk.active{color:var(--amber)}
.rk.active i{background:radial-gradient(circle at 50% 35%,#FFFFFF,#FFD27A 45%,#FF9E1F);
  box-shadow:0 0 14px 3px #FFB84D,0 2px 1px #000000CC;animation:rk-pulse 1s ease-in-out infinite alternate}
@keyframes rk-pulse{to{box-shadow:0 0 5px 1px #FFB84D80,0 2px 1px #000000CC}}
@media (prefers-reduced-motion:reduce){.rk.active i{animation:none}}
[data-place="ship"] .filters{gap:10px}
[data-place="ship"] .filters .dk{background:none;border:0;box-shadow:none;height:auto;min-width:0;padding:0;color:var(--muted)}
[data-place="ship"] .filters .dk.active{color:var(--amber);outline:0}
/* An 18 px filter tab keeps a thin foot on every console (REPUBLIC's 5 px foot pushed its words up). */
.rp-head .filters .dk{border-top-width:1px;border-bottom-width:2px}
.tbox{border-color:var(--red);display:flex;flex-direction:column;gap:6px;--pad-y:8px;--pad-x:10px}
.target-status{font-size:9px;color:var(--red)}
.target-name{font:13px/16px var(--title);color:var(--amber)}
.target-info{color:var(--ink)}
.tbox .keyrow .dk{flex:1 1 0;height:32px;align-items:center}
.weapons{display:flex;gap:8px}
.weapon{border:0;background:none;padding:0;color:var(--muted);font:inherit;cursor:pointer}
.weapon.on{color:var(--red)}.weapon.on::before{content:"▸ "}
.dk.fire{width:100%;height:38px;align-items:center}
/* The bottom row uses the same three columns as the panels above, so the
   command bar lines up exactly under the RP LOG and the dock under the
   right column. */
.bottom{grid-area:bottom;display:grid;grid-template-columns:var(--col-l) minmax(0,1fr) var(--col-r);gap:4px;
  align-items:center;padding:0 var(--curve-pad,0px);border:0;background:#1F1D1A;--gap:var(--curve-pad,0px)}
.cmdbar{grid-column:2;min-width:0;height:40px;display:flex;align-items:center;gap:20px;padding:0 12px;margin:0;
  background:#0B0805;border:1px solid var(--stroke);box-shadow:var(--inset)}
.mode{border:0;background:none;color:var(--amber);font:11px var(--mono);cursor:pointer;padding:0;min-width:42px;text-align:left}
#cmd{flex:1;min-width:0;background:transparent;border:0;outline:0;color:var(--cream);font:11px var(--mono);caret-color:var(--cream)}
.cmdbar .hint{font-size:9px;color:var(--muted);white-space:nowrap}
.keys-btn{display:none}
/* DECK-27: the skills bar sits under the left column, one row that scrolls sideways. */
.skills{grid-column:1;grid-row:1;min-width:0;height:40px;display:flex;align-items:center;gap:8px;overflow-x:auto;overflow-y:hidden}
.skill-group{display:flex;align-items:center;gap:3px;flex:0 0 auto}
.skill-group .cls{font:9px var(--mono);color:var(--muted);text-transform:uppercase;letter-spacing:.06em;margin-right:2px}
.skills .dk{width:auto;flex:0 0 auto;height:30px;min-width:0;padding:0 7px;align-items:center}
.dock{grid-column:3;display:flex;gap:6px;justify-content:center;container-type:inline-size}
.dock .dk{width:auto;flex:0 0 auto;height:40px;min-width:58px;align-items:center;padding:0 var(--key-pad,9px)}
/* A dock narrower than its hints at full size keeps them, smaller and closer (they help
   newcomers); only a very narrow dock drops them (each key keeps its tooltip). */
@container (max-width:360px){.dock .dk{flex:1 1 auto;min-width:0;padding:0 5px}.dock .dk .hint{font-size:7px;letter-spacing:-.3px}}
@container (max-width:240px){.dock .dk .hint{display:none}.dock .dk{flex:1 1 0}}
[data-hw="temple"]{--key-pad:11px}[data-hw="royal"]{--key-pad:11px}[data-hw="reef"]{--key-pad:10px}
/* Narrow windows: the side columns give way to the RP LOG. */
@media (max-width:1100px){.main,.bottom{--col-l:clamp(200px,24vw,340px);--col-r:clamp(210px,25vw,364px)}}
/* A narrow room column: two action keys a row, and the exit's name before its note. */
.left{container-type:inline-size}
@container (max-width:250px){
  #actions .dk{flex:1 1 calc(50% - 3px)}
  .pilot{grid-template-columns:repeat(2,minmax(0,1fr))}
  .exit{grid-template-columns:18px minmax(0,1fr) 48px;gap:4px}
  .exit .o{display:none}
  .exit .dk{width:48px}
}
/* A narrow RP LOG (a small window, or its own part): the time column
   shrinks and a chat line's text goes under the speaker. */
.center{container-type:inline-size}
@container (max-width:460px){
  .rp-head{flex-wrap:wrap;gap:4px 8px}
  .filters .dk{min-width:32px;padding:0 5px}
  .rp-body .line{padding-left:52px}
  .rp-body .line.pre{--pre-gutter:60px}
  .rp-body .line::after{left:42px}
  .rp-body .line.echo::after{left:40px}
  .rp-body .line.tag{grid-template-columns:44px 6px 30px minmax(0,1fr);padding-left:0}
  .rp-body .line .bar{grid-row:span 2}
  .rp-body .line .txt{grid-column:3/-1}
}
/* UI-01 · Keyboard focus: every key, row and control shows a ring while the keyboard is on it,
   in the console's --focus-ring (src/domain/deck-themes.lua: 3:1 on its panels, wells and bars).
   #deck outranks the lit-tab outlines, so a focused tab still shows where the keyboard is. */
#deck :is(button,[role="button"],[tabindex]:not([tabindex="-1"]),input[type="range"]):focus-visible,
#deck .kbd-focus:focus{outline:2px solid var(--focus-ring,#FFE7B0);outline-offset:2px}
.cmdbar:focus-within{border-color:var(--focus-ring,#FFE7B0)}
/* Hex and cut-corner keys clip whatever is drawn outside them: their ring goes inside. */
[data-hw="droid"] #deck .dk:is(:focus-visible,.kbd-focus:focus),
[data-hw="sith"] #deck .dk:is(:focus-visible,.kbd-focus:focus){outline-offset:-4px}
/* UI-01 · Narrow deck (a phone, a tablet in portrait, a split screen): under the breakpoint
   (src/domain/deck.lua NARROW) the three columns become one pane, picked on the tab bar at the
   bottom under the command bar and the dock (the phone screens, scripts/ui/cards/mobile_se.py):
   keys are 44 px touch targets and no text is under 11 px. Only the full deck is this
   container: the parts (lotj-layout parts) keep their own narrow rules. */
.panes{display:none}
.deck:not(.part){container:deck / inline-size}
@container deck (width < @NARROW@px){
  /* UI-18 (live 2026-12-06): the chat had 255 of 812 px on a phone. The top bar is one line
     (a phone widget has no drag band), MUDFORGE and THEME are icons, the readouts slide. */
  .top{flex:0 0 auto;flex-wrap:nowrap;gap:4px;padding:4px 6px 4px 10px;font-size:11px;line-height:14px}
  .top .conn,.top-clock{display:none}
  .top .led{flex:0 0 8px;margin-right:8px}
  /* The player: the bars in one column, closer (HP over MV; a ship's readouts two to a column). */
  .top-items{order:0;flex:1 1 auto;min-width:0;display:grid;grid-auto-flow:column;grid-template-rows:repeat(2,auto);gap:1px 14px;align-content:center;justify-content:start}
  .top-item{justify-content:space-between}
  .top-item .bar{width:40px;height:4px}
  /* Waiting broadcasts: their projector icon takes the spacer left of the three icons (holocast). */
  html[data-hc]:not([data-hc="0"]) .top .grow{flex:0 0 52px}
  #deck-off,#theme-btn{font-size:0}
  #deck-off::before{content:"◱";font-size:15px}
  #theme-btn::before{content:"⚙";font-size:15px}
  /* The player: the icons were out of place and too big: three 36 px icons, no frame. */
  #deck .top :is(.legend-btn,.theme){min-width:36px;min-height:36px;width:36px;height:36px;padding:0;border:0;background:none;box-shadow:none;display:inline-flex;align-items:center;justify-content:center}
  /* The player: fonts too thin (Share Tech Mono) or too bold (a fake bold): JetBrains Mono, with its own bold. */
  .top,.main{--mono:var(--jet);font-family:var(--jet)}
  /* A 1 px emboss under 12 px text blurs it on a phone screen. */
  .dk .lbl,.dk.off .lbl{text-shadow:none}
  .script .dk .lbl.basic,.script .dk:is(:hover,:focus-visible) .lbl{-webkit-text-stroke:0}
  .rp-head{flex-wrap:nowrap;padding:2px 4px}
  .rp-head > .title{display:none}
  .rp-head .filters{flex-wrap:nowrap;overflow-x:auto;scrollbar-width:none;min-width:0;width:100%}
  /* The dock and the skills are a drawer the ⋯ key on the command bar opens (the player's pick). */
  .deck:not(.keys-open) .bottom :is(.dock,.skills){display:none}
  .keys-btn{display:flex;align-items:center;justify-content:center;flex:0 0 32px;height:25px;margin-right:-8px;padding:0;
    border:0;background:none;color:var(--amber);font:18px var(--mono);cursor:pointer}
  .keys-open .keys-btn{color:var(--cream)}
  .keys-legend{position:static}
  .keys-legend .legend-btn{font-size:0;gap:0;padding:0 5px}
  .keys-legend .legend-btn i{font-size:11px;line-height:12px;width:14px;height:14px}
  .keys-legend .legend-tip{left:8px;right:8px;top:calc(100% + 4px);width:auto}
  .theme-menu{left:8px;right:8px;width:auto;grid-template-columns:minmax(0,1fr)}
  .theme-menu button{min-height:44px}
  .main{grid-template-columns:minmax(0,1fr);grid-template-rows:minmax(0,1fr) auto;grid-template-areas:"pane" "bottom";
    font-size:11px;line-height:14px}
  .left,.center,.right{grid-area:pane}
  .left{overflow:auto}
  .deck:not([data-pane="left"]) .left,.deck:not([data-pane="right"]) .right,
  .deck:is([data-pane="left"],[data-pane="right"]) .center{display:none}
  .sub,.meta,.room-area,.exit .o,.look-desc,.look-cond,.look-worn,.look-more,.holo-sub,.legend-btn,.legend-tip,.legend-tip b,
  .sys-row,.sys-scale .ticks,.target-status,.rk,.char-row .slot,.char-cell b,.holo-floors button,.theme-menu button,.theme-menu .lore,
  .theme-menu .tip,.rp-body .line .tg,.auto-status,.dk .lbl,.dk .hint,.script .dk .lbl{font-size:12px;line-height:15px}
  /* Live 2026-12-07, the player: the chat one size down, the room and the look one size up. */
  .rp-body .lotj-term-out{font-size:14px;line-height:20px}
  .room-desc,.room-desc div,.here div,.exit .n,.exit .o,.look-desc,.look-desc.has,.look-cond,.look-worn,.look-more{font-size:13px;line-height:18px}
  /* The time stays 11 px: wider, it ran into the outcome bar at 40 px. */
  .rp-body .line::before{font-size:11px;line-height:14px;top:6px}
  /* The player: "less padding and margin on a phone". A curved console keeps its --curve-pad. */
  .left,.room-card,.look,.radar,.tbox,.holo,.contacts{--pad-y:4px;--pad-x:6px}
  /* Live 2026-12-07, the player: the exits and the keys use more of their margins. */
  .col{gap:4px}
  .exits{--pad-y:2px;--pad-x:2px;gap:2px}
  .rp{padding:4px max(4px,var(--curve-pad,0px))}
  /* The room text took 38 % and left the pane's foot empty: it grows into the free room. */
  .room-card{flex:1 1 auto}
  .rp-body .line,.rp-body .line.tag{padding-top:3px;padding-bottom:4px}
  .rp-body .line::after{top:3px}
  /* A game table (WHO, PRACTICE) fitted to 80 columns is 6 px on a phone and cut off: it wraps, readable. */
  .rp-body .lotj-term-out .line.pre{white-space:pre-wrap;word-break:break-word;font-size:12px;line-height:16px}
  /* The MAP's floor keys were 18 px tall and its labels 9 px. */
  .holo-floors button{min-width:44px;min-height:44px}
  .holo-tag{font-size:11px}
  .dk{min-height:44px}
  /* A touch screen has no hover to translate Aurebesh: keys say it in Basic (FIG-07). */
  .script .dk .lbl{font-family:var(--mono);font-weight:700}
  /* The player, live 2026-12-07: an exit's and a key's margins, top and bottom together, are
     under 40 % of their text (they were as tall as it). */
  .exit{height:auto;min-height:0;padding:3px 8px}
  #actions{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:4px}
  #actions .dk,.panes .dk,.dock .dk,.skills .dk{min-height:0;height:25px;padding:0 4px}
  #actions .dk .lbl,.panes .dk .lbl,.dock .dk .lbl,.skills .dk .lbl{font-size:13px;line-height:18px}
  .bottom{grid-template-columns:minmax(0,1fr);grid-template-rows:25px auto auto;gap:4px;
    padding:4px max(4px,var(--curve-pad,0px));--gap:max(4px,var(--curve-pad,0px))}
  .bottom .cmdbar{grid-column:1;height:25px;gap:10px;border-top-left-radius:var(--i-tl);border-top-right-radius:var(--i-tr)}
  .cmdbar .hint{display:none}
  .mode,#cmd{font-size:13px}
  .bottom .mode{min-height:0;line-height:18px}
  .dock{grid-column:1;justify-content:stretch}
  .dock .dk{flex:1 1 0;min-width:0}
  .dock .dk .hint{display:none}
  .dock > .dk:last-child{border-radius:var(--key-radius,3px)}
  .panes{display:flex;gap:4px;grid-column:1}
  .skills{grid-row:auto;height:25px}
  .panes .dk{flex:1 1 0;min-width:0;align-items:center}
  .panes > .dk:first-child{border-bottom-left-radius:var(--i-bl)}
  .panes > .dk:last-child{border-bottom-right-radius:var(--i-br)}
  .char,#auto,#hail{left:4px;top:56px;width:calc(100% - 8px);height:calc(100% - 64px);min-width:0;resize:none}
  .places{width:calc(100% - 8px)}
}
/* UI-18 (live 2026-12-07) · Six broadcast chips wrapped over the RP LOG's filters on a phone: the
   newest one, as a projector icon and +N, in the top bar's spacer left of its three icons (the
   projection names the source and has the ✕; HP and MV keep their room). The projector layer sits outside the deck's container, so the
   page's own width (the deck fills it) picks this, at the same breakpoint. */
@media (width < @NARROW@px){
  .hc-tray{top:6px;right:128px;left:auto;transform:none;max-width:none;flex-wrap:nowrap;gap:2px}
  .hc-chip .hc-from{display:none}
  .hc-tray .hc-chip:not(:first-child){display:none}
  .hc-tray:not([data-more="0"])::after{content:"+" attr(data-more);align-self:center;pointer-events:none;padding:0 2px;
    color:#7FD6E6;font:12px/16px var(--jet);text-shadow:0 0 4px #000}
  .hc-chip{height:32px;border-radius:16px;padding:0 8px}
  .hc-chip .hc-x{display:none}
  .hc-cast .hc-x{width:32px;height:32px;line-height:32px;border-radius:16px;margin:-8px -8px -8px auto}
}
/* UI-17 · Touch screens at any width (a tablet in landscape keeps the three columns): no
   hover to read Aurebesh or to aim at a small cap, so the keys say it in Basic and are 44 px
   tall, as on the narrow deck. Tips and legends open by a tap or a long press (LotjTip). */
@media (hover:none),(pointer:coarse){
  .dk{min-height:44px}
  .holo-floors button{min-width:44px;min-height:44px}
  .script .dk .lbl{font-family:var(--mono);font-weight:700}
  /* Live 2026-12-06: the top bar's caps, the legends and CMD were 15-24 px tall. */
  .top .theme,.legend-btn,.mode{min-height:44px;min-width:44px}
  /* A long press opens a menu or a tip, never a text selection or the iOS callout. */
  .dk,.legend-btn,.theme,.mode,.char-head{-webkit-user-select:none;user-select:none;-webkit-touch-callout:none}
}
]==]

local SCRIPT = [==[<script>
(function () {
  // A part page holds one section: an element that is not on this page is a
  // detached stand-in, so every renderer can run on every page.
  var absent = {};
  var $ = function (id) {
    return document.getElementById(id) || absent[id] || (absent[id] = document.createElement("div"));
  };
  var term = typeof LotjTerminal === "object" ? LotjTerminal : null;
  var cockpit = typeof LotjCockpit === "object" ? LotjCockpit : null; // SHIP-02, on the RP LOG's page
  var t = LotjI18n.t;
  var view = null, modes = [{ id: "cmd", label: "CMD", prefix: "" }], mode = 0, channel = "all", pending = {}, dragging = false;
  // Without the terminal on this page (the command bar as its own part), the
  // command goes to Lua and the bar keeps its own history.
  var history = [], back = 0;

  function el(tag, cls, text) {
    var node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text !== undefined && text !== null) node.textContent = text;
    return node;
  }
  function key(item, onPress) {
    var b = el("button", "dk " + (item.color || "off") + (item.active ? " active" : "") + (item.wide ? " wide" : ""));
    b.type = "button";
    b.appendChild(el("span", "lbl", item.label));
    if (item.hint) b.appendChild(el("span", "hint", item.hint));
    if (item.tip) b.title = item.tip;
    b.addEventListener("click", onPress);
    return b;
  }
  // UI-09: menuOn(node, items) and showAt(node, items, at): the kit's LotjMenu
  // (lotj-ui-kit.lua; UI-17 shares it with the Navigation pad's sector menus).
  var menuOn = LotjMenu.on, showAt = LotjMenu.showAt;
  // SHIP-02: the cockpit canopy's flight menu (the canopy, or the contact pressed).
  if (cockpit && document.getElementById("cp-canopy")) menuOn(document.getElementById("cp-canopy"), cockpit.items);
  // A key with a menu (MORE ▾) opens it on a press as well.
  function deckKey(k) {
    if (!k.menu) return key(k, function () { LotjUi.send("key", { id: k.id }); });
    function items() {
      return k.menu.map(function (m) { return { type: "item", id: "key:" + m.id, text: m.label }; });
    }
    var b = key(k, function (event) { showAt(b, items, event); });
    b.setAttribute("aria-haspopup", "menu");
    menuOn(b, items);
    return b;
  }
  // byColour(items): keys of one colour side by side, in the legend's order; otherwise as given.
  var COLOUR_ORDER = { amber: 0, blue: 1, green: 2, red: 3, off: 4 };
  function byColour(items) {
    return (items || []).map(function (item, i) { return [item, i]; }).sort(function (a, b) {
      var ca = COLOUR_ORDER[a[0].color], cb = COLOUR_ORDER[b[0].color];
      return (ca === undefined ? 5 : ca) - (cb === undefined ? 5 : cb) || a[1] - b[1];
    }).map(function (pair) { return pair[0]; });
  }
  // fill(id, items, make, extra): the box's elements, one per item. PERF-01 (live
  // 2026-12-08): the game sends a view about every 2 s in flight; a box whose items
  // (and extra: what else its make reads) did not change keeps its elements, so no
  // key repaints its wear or is measured again. A new language or theme draws all.
  var fillEpoch = 0, rebuilt = false;
  function fill(id, items, make, extra) {
    var box = $(id), sig = null;
    try { sig = fillEpoch + "|" + JSON.stringify([items, extra === undefined ? null : extra]); } catch (e) { sig = null; }
    if (sig !== null && box.lotjFill === sig) return false;
    box.lotjFill = sig;
    box.textContent = "";
    items.forEach(function (item) { box.appendChild(make(item)); });
    rebuilt = true;
    return true;
  }
  function clock() {
    var now = new Date(), h = now.getHours(), m = now.getMinutes();
    return (h < 10 ? "0" : "") + h + ":" + (m < 10 ? "0" : "") + m;
  }
  // est(): Eastern time, the clock LotJ's community uses (HELP TIME).
  function est() {
    try {
      return "EST " + new Intl.DateTimeFormat( // i18n-ok: the time zone
        "en-US", { timeZone: "America/New_York", hour: "2-digit", minute: "2-digit", hourCycle: "h23" }).format(new Date());
    } catch (e) { return ""; }
  }
  function tickClock() { $("clock-est").textContent = est(); }
  function signed(n) { return (n > 0 ? "+" : n < 0 ? "−" : "") + Math.abs(n); }

  function renderTop(top) {
    $("helm-title").textContent = top.title || "";
    tickClock();
    fill("top-items", top.items, function (item) {
      var span = el("span", "top-item" + (item.light ? " light" : ""));
      if (item.tip) span.title = item.tip;
      span.appendChild(el("span", "", item.label));
      if (item.pct !== undefined && item.pct !== null) {
        var bar = el("span", "bar"), level = el("i");
        level.style.width = item.pct + "%";
        level.style.setProperty("--c", "var(--" + (item.color || "amber") + ")");
        bar.appendChild(level);
        span.appendChild(bar);
      }
      return span;
    }) && fitTop(top.items);
  }
  // A new window size fits the top bar again (it no longer redraws on every view).
  if (typeof window !== "undefined" && window.addEventListener) window.addEventListener("resize", function () {
    if (!view) return;
    $("top-items").lotjFill = null;
    renderTop(view.top);
  });
  // fitTop(): the bar is one row (live 2026-12-03, HUD-05 filled it past 1073 px):
  // the items past its right edge hide behind a "+N" chip; its tip lists them.
  var MORE_PX = 34;
  function fitTop(list) {
    var box = $("top-items"), items = [].slice.call(box.children);
    var right = box.getBoundingClientRect().right, last = items[items.length - 1];
    if (!right || !last || last.getBoundingClientRect().right <= right) return;
    var hidden = [];
    items.forEach(function (item, i) {
      if (!hidden.length && item.getBoundingClientRect().right <= right - MORE_PX) return;
      item.style.display = "none";
      hidden.push(list[i].label);
    });
    var more = el("span", "top-item more", "+" + hidden.length);
    more.title = hidden.join("\n");
    box.appendChild(more);
  }
  // prose(lines): the game wraps text at 80 columns; the panels rewrap it, so
  // lines join into paragraphs and a blank line starts a new one.
  function prose(lines) {
    var out = [], words = [];
    lines.forEach(function (line) {
      if (line.trim()) { words.push(line.trim()); return; }
      if (words.length) out.push(words.join(" "));
      words = [];
    });
    if (words.length) out.push(words.join(" "));
    return out;
  }
  function renderRoom(room) {
    $("room-name").textContent = room ? room.name : t("deck.room.empty");
    $("room-area").textContent = room ? room.area : "";
    $("map-nodata").hidden = !(room && room.mapless); // the game sent no map data for this room
    fill("room-desc", prose(room ? room.description : []), function (line) { return el("div", "", line); });
    var hints = room && room.hints || [];
    $("room-hints").hidden = !hints.length;
    fill("room-hints", hints.map(function (h, i) { return [h, i + 1]; }), function (pair) {
      return key({ label: pair[0].label, color: "amber", tip: t("deck.hints.tip") }, function () { LotjUi.send("hint", { index: pair[1] }); });
    });
    // ROOM-02: a HERE row opens the room panel's menu (click, right click or Enter).
    var actions = room && room.actions || [];
    fill("room-here", (room ? room.entities : []).map(function (line, i) { return [line, i + 1]; }), function (pair) {
      // ROOM-08: tinted only by the skin colour the game's text names.
      var row = el("div"), look = room.here && room.here[pair[1] - 1] || {};
      row.appendChild(document.createTextNode("☰ "));
      var who = row.appendChild(el("span", "", pair[0]));
      if (look.tint) who.style.color = look.tint;
      row.setAttribute("role", "button");
      row.setAttribute("tabindex", "0");
      function items() {
        return [{ type: "label", text: pair[0] }, { type: "separator" }].concat(actions.map(function (a) {
          return { type: "item", id: a.id + ":" + pair[1], text: a.command + " …  (" + a.syntax + ")" };
        }));
      }
      menuOn(row, items);
      row.addEventListener("click", function (event) { showAt(row, items, event); });
      return row;
    }, [room && room.here, actions]);
    bump(room && room.effect);
    $("here-label").hidden = !room || !room.entities.length;
    var exits = room ? room.exits : [];
    if (fill("exits", exits, function (exit) {
      var row = el("div", "exit");
      row.setAttribute("role", "button");
      row.setAttribute("tabindex", "0"); // Tab reaches it; Enter and Space press it (keyboard, below)
      row.setAttribute("data-tip", t("deck.dir.tip", { dir: exit.name || exit.label }));
      row.appendChild(el("span", "d", exit.label));
      row.appendChild(el("span", "n", exit.name || exit.dir));
      row.appendChild(el("span", "o", exit.note));
      if (peekable) {
        var peek = key({ label: "PEEK", color: "amber", tip: t("deck.exit.peek.tip") }, function () { LotjUi.send("exit", { dir: exit.dir, peek: true }); });
        peek.addEventListener("click", function (event) { event.stopPropagation(); });
        row.appendChild(peek);
      }
      row.addEventListener("click", function () { LotjUi.send("exit", { dir: exit.dir }); });
      return row;
    }, [peekable, !!room]) && !exits.length) $("exits").appendChild(el("div", "none", room ? t("deck.exits.none") : "—"));
  }
  // bump(effect): ROOM-04, once per refused move (the effect's seq).
  var bumped = 0;
  function bump(effect) {
    if (!effect || effect.seq === bumped) return;
    bumped = effect.seq;
    var col = $("room-col"), next = col.classList.contains("bump-a") ? "bump-b" : "bump-a";
    col.classList.remove("bump-a"); col.classList.remove("bump-b");
    col.classList.add(next);
    col.setAttribute("title", effect.reason || "");
  }
  // CHARACTER: the panel the dock's INV key opens (src/application/character.lua).
  function charKey(label, color, op, a, b) {
    return key({ label: label, color: color, tip: t("deck.char." + a + ".tip") }, function () { LotjUi.send("char", { op: op, a: a, b: b }); });
  }
  // charRow(text, slot, keys, kind, group): kind draws its icon first (UI-10).
  function charRow(text, slot, keys, kind, group) {
    var row = el("div", "char-row" + (kind ? " has-ico kind-" + (group || "misc") : "")), what = el("div", "what");
    if (kind) row.appendChild(LotjIcon(kind, group));
    if (slot) what.appendChild(el("span", "slot", slot));
    what.appendChild(document.createTextNode(text));
    row.appendChild(what);
    var box = el("div", "char-keys");
    keys.forEach(function (k) { box.appendChild(k); });
    row.appendChild(box);
    return row;
  }
  // cell(label, value, icon, group): icon draws before the label (UI-10).
  function cell(label, value, icon, group) {
    var c = el("div", "char-cell"), b = el("b", "", label);
    if (icon) b.insertBefore(LotjIcon(icon, group), b.firstChild);
    c.appendChild(b);
    c.appendChild(el("span", "", value === undefined || value === null ? "—" : String(value)));
    return c;
  }
  function tabTip(name) { return t("deck.char.tab.tip", { name: name }); }
  function renderCharacter(c) {
    $("char").hidden = !c || !c.open;
    if (!c || !c.open) return;
    fill("char-tabs", c.tabs, function (t) {
      return key({ label: t.label, color: "amber", active: t.id === c.tab, tip: tabTip(t.label) }, function () { LotjUi.send("char", { op: "tab", a: t.id }); });
    }, c.tab);
    var body = $("char-body"), data = c[c.tab];
    body.textContent = "";
    if (c.loading === c.tab || !data) { body.appendChild(el("div", "char-empty", c.loading === c.tab ? t("deck.char.reading") : t("deck.char.refresh"))); return; }
    if (c.tab === "inventory") {
      if (!data.length) body.appendChild(el("div", "char-empty", t("deck.char.carry.none")));
      data.forEach(function (item) {
        body.appendChild(charRow(item.name + (item.count > 1 ? " ×" + item.count : ""), null,
          [charKey(t("deck.char.look"), "blue", "act", "look", item.key), charKey(t("deck.char.wear"), "amber", "act", "wear", item.key), charKey(t("deck.char.drop"), "off", "act", "drop", item.key)],
          item.kind || "item", item.group));
      });
      if (c.equipment && c.equipment.length) {
        body.appendChild(el("div", "char-sub", t("deck.char.worn")));
        c.equipment.forEach(function (item) {
          body.appendChild(charRow(item.name + (item.condition ? " (" + item.condition + ")" : ""), item.slot,
            [charKey(t("deck.char.look"), "blue", "act", "look", item.key), charKey(t("deck.char.remove"), "amber", "act", "remove", item.key)],
            item.kind || "item", item.group));
        });
      }
    } else if (c.tab === "equipment") {
      if (!data.length) body.appendChild(el("div", "char-empty", t("deck.char.wear.none")));
      data.forEach(function (item) {
        body.appendChild(charRow(item.name + (item.condition ? " (" + item.condition + ")" : ""), item.slot,
          [charKey(t("deck.char.look"), "blue", "act", "look", item.key), charKey(t("deck.char.remove"), "amber", "act", "remove", item.key)],
          item.kind || "item", item.group));
      });
    } else if (c.tab === "stats") {
      var grid = el("div", "char-grid");
      [["name", data.name], ["race", data.race], ["align", data.align], ["hp", data.hp !== undefined ? data.hp + " / " + data.maxHp : null],
        ["mv", data.move !== undefined ? data.move + " / " + data.maxMove : null], ["credits", data.credits], ["bank", data.bank],
        ["weight", data.weight !== undefined ? data.weight + " / " + data.maxWeight : null], ["status", data.position], ["mind", data.mental],
        ["speaking", data.speaking]].forEach(function (pair) {
          var mark = (c.icons || {})[pair[0]] || [];
          grid.appendChild(cell(t("deck.char.field." + pair[0]), pair[1], mark[0], mark[1]));
        });
      body.appendChild(grid);
      body.appendChild(el("div", "char-sub", t("deck.char.attributes")));
      var stats = el("div", "char-grid");
      (data.stats || []).forEach(function (st) { stats.appendChild(cell(st.name, st.value, st.icon, st.group)); });
      body.appendChild(stats);
      body.appendChild(el("div", "char-sub", t("deck.char.classes")));
      var classes = el("div", "char-grid");
      (data.classes || []).forEach(function (cl) { classes.appendChild(cell(cl.name.toUpperCase(), t("deck.char.level", { level: cl.level, max: cl.max }))); });
      body.appendChild(classes);
    } else {
      (data.sections || []).forEach(function (section) {
        body.appendChild(el("div", "char-sub", section.title.toUpperCase()));
        section.people.forEach(function (p) {
          body.appendChild(charRow(p.text, null, p.name ? [charKey(t("deck.char.tell"), "amber", "act", "tell", p.name), charKey(t("deck.char.look"), "blue", "act", "look", p.name)] : [],
            "person", "misc"));
        });
      });
      (data.notes || []).forEach(function (text) { body.appendChild(el("div", "char-empty", text)); });
    }
  }
  // AUTO: the panel the dock's AUTO key opens (src/application/automation.lua).
  function renderAutomation(a) {
    $("auto").hidden = !a || !a.open;
    if (!a || !a.open) return;
    var status = $("auto-status");
    status.textContent = a.bot.status;
    status.className = "auto-status" + (a.bot.running ? " on" : "");
    fill("auto-loops", a.loops, function (l) {
      return key({ label: l.label, color: "amber", tip: l.tip }, function () { LotjUi.send("auto", { op: "loop", a: l.id }); });
    });
    fill("auto-setup", a.setup || [], function (k) {
      return key({ label: k.label, color: "blue", tip: k.tip }, function () { LotjUi.send("auto", { op: "setup", a: k.id }); });
    });
    fill("auto-settings", a.settings, function (s) {
      return key({ label: s.name, hint: s.on ? t("deck.on") : t("deck.off"), color: s.on ? "amber" : "off", active: s.on, tip: s.tip },
        function () { LotjUi.send("auto", { op: "toggle", a: s.key }); });
    });
  }
  // HAIL (ROOM-06): the destinations of a bare hail, each a key that hails there.
  // DECK-27: the skills bar: per class, its name then the learned live skills.
  function renderSkills(groups) {
    $("skills").hidden = !groups.length;
    fill("skills", groups, function (g) {
      var box = el("div", "skill-group");
      box.appendChild(el("span", "cls", g.label));
      g.keys.forEach(function (k) {
        box.appendChild(key({ label: k.label, color: "amber", tip: t("deck.skills.tip", { skill: k.id }) },
          function () { LotjUi.send("skill", { id: k.id }); }));
      });
      return box;
    });
  }
  function renderHail(h) {
    $("hail").hidden = !h || !h.open;
    if (!h || !h.open) return;
    $("hail-status").textContent = h.loading ? t("deck.char.reading") : (h.places.length ? "" : t("deck.hail.none"));
    $("hail-pick").hidden = !h.places.length; // no places: only the empty note
    fill("hail-places", h.places, function (p) {
      var index = h.places.indexOf(p) + 1;
      return key({ label: p.name, hint: p.note, color: "blue", tip: "hail " + p.go }, function () { LotjUi.send("hail", { op: "go", a: index }); });
    });
    fill("hail-notes", h.notes || [], function (text) { return el("div", "char-empty", text); });
  }
  // LOOKING AT: the answer to the last "look <name>" (it left the RP LOG).
  // coloured(raw, box): a game line as spans in its ANSI colours (plain text without the terminal).
  function coloured(raw, box) {
    var T = typeof LotjTerminal !== "undefined" ? LotjTerminal : null;
    if (!T || !T.parse) { box.appendChild(document.createTextNode(String(raw).replace(/\x1b\[[0-9;]*m/g, ""))); return; }
    T.parse(String(raw), T.initial()).segments.forEach(function (segment) {
      var span = el("span", "", segment.text);
      for (var k in segment.style) span.style[k] = segment.style[k];
      box.appendChild(span);
    });
  }
  // LOOKING AT, concise: name, health, the first lines of the description
  // (MORE for the rest, in the game's colours) and what they wear.
  var lookOpen = false, lookKey = null;
  function renderLook(look) {
    var desc = $("look-desc"), worn = $("look-worn"), more = $("look-more"), cond = $("look-cond");
    // Nothing looked at yet: no empty panel.
    $("look-box").hidden = !look;
    $("look-name").textContent = look ? look.name : "";
    $("look-meta").textContent = look ? "look " + look.name : "";
    desc.textContent = ""; worn.textContent = "";
    if (!look || !look.lines.length) {
      desc.className = "look-desc"; more.hidden = true; cond.hidden = true;
      desc.textContent = look ? "…" : t("deck.look.empty");
      return;
    }
    if (lookKey !== look.name) { lookOpen = false; lookKey = look.name; }
    var parts = look.parts || { desc: [], worn: [], rest: [] }, raws = look.raws || look.lines, size = 0;
    parts.desc.forEach(function (i, n) {
      if (n) desc.appendChild(document.createTextNode(" "));
      coloured(raws[i - 1], desc);
      size += look.lines[i - 1].length;
    });
    more.hidden = size <= 160;
    more.textContent = lookOpen ? t("deck.look.less") : t("deck.look.more");
    desc.className = "look-desc has" + (more.hidden || lookOpen ? "" : " clamp");
    cond.hidden = !parts.condition;
    cond.textContent = parts.condition ? look.lines[parts.condition - 1] : "";
    parts.worn.forEach(function (w) {
      worn.appendChild(el("span", "slot", w.slot));
      worn.appendChild(el("span", "item", w.item));
    });
    if (lookOpen) parts.rest.forEach(function (i) { worn.appendChild(el("span", "rest", look.lines[i - 1])); });
  }
  function renderPilot(v) {
    fill("stations", v.stations, function (s) {
      return key({ label: s.label, color: s.active ? "amber" : "off", tip: t("deck.station.tip", { name: s.label }) }, function () { LotjUi.send("station", { id: s.id }); });
    });
    fill("pilot", byColour(v.keys), deckKey);
    // CALCULATE and HYPERSPACE are there only when they can be used.
    $("calc").hidden = !v.helmKeys.length;
    var ready = v.systems.hyper;
    $("calc-state").textContent = ready ? t("deck.calc.done") : t("deck.calc.none");
    $("hyper").hidden = !ready;
    fill("systems", v.systems.rows, function (row) {
      var line = el("div", "sys-row" + (row.pct < 25 ? " low" : "")), segs = el("span", "segs");
      line.style.setProperty("--c", "var(--" + row.color + ")");
      for (var i = 0; i < 20; i++) segs.appendChild(el("i", i < Math.round(row.pct / 5) ? "on" : ""));
      line.appendChild(el("span", "sys-l", row.label));
      line.appendChild(segs);
      line.appendChild(el("span", "sys-v", row.text));
      return line;
    });
    var speed = v.systems.speed, slider = $("speed");
    $("throttle").hidden = !speed;
    if (speed && !dragging) {
      slider.max = String(speed.max);
      slider.value = String(speed.value);
      $("speed-v").textContent = String(speed.value);
    }
    slider.disabled = !v.throttle;
    $("sys-hyper").textContent = ready ? t("deck.hyper.ready") : t("deck.hyper.waiting");
    $("sys-hyper").className = ready ? "on" : "dim";
  }
  function renderMap(map, places) {
    var title = map && map.area ? String(map.area).split("|")[0].trim() : "";
    $("map-title").textContent = title ? title.toUpperCase() : t("deck.map.empty");
    $("map-sub").textContent = map && map.floor !== undefined && map.floor !== null ? t("deck.map.floor", { floor: map.floor }) : "";
    var nodes = map && map.nodes ? map.nodes : [];
    lastLayout = LotjGfx.layout(map);
    holoMap().draw(lastLayout);
    // A new area (or the first map) puts the camera on your room.
    var area = map ? map.area : null;
    // A move inside it: the camera follows once your room leaves the centre (MAP-03).
    if (area !== camArea) { home(map); camArea = area; }
    else if (map && map.current !== camRoom) follow(map);
    camRoom = map ? map.current : null;
    $("map-empty").hidden = nodes.length > 0;
    fill("map-floors", (map && map.floors) || [], function (z) {
      var b = el("button", "", z > 0 ? "+" + z : String(z));
      b.type = "button";
      b.setAttribute("aria-pressed", z === map.floor ? "true" : "false");
      b.setAttribute("data-tip", t("deck.map.floor.tip", { floor: z }));
      b.addEventListener("click", function () { LotjUi.send("floor", { z: z }); });
      return b;
    }, map && map.floor);
    fill("places", places, function (p) {
      var b = el("button", "place" + (p.here ? " here" : ""));
      b.type = "button";
      b.appendChild(el("span", "", (p.here ? "▸ " : "") + p.name));
      b.appendChild(el("span", "c", p.here ? t("deck.places.you") : t("deck.places.rooms", { count: p.rooms })));
      b.addEventListener("click", function () { $("places-menu").hidden = true; LotjUi.send("walk", { vnum: p.vnum }); });
      return b;
    });
  }
  // contactItems(c): a radar contact's menu (UI-09), named by its place in CONTACTS;
  // the CONTACTS rows and the radar's points open it.
  var radarContacts = [], radarMenu = [], radarDrawn = null;
  function contactItems(c) {
    var n = 0;
    radarContacts.forEach(function (k, i) { if (!n && k.name === c.name) n = i + 1; });
    if (!n) return [];
    return [{ type: "label", text: c.name }, { type: "separator" }].concat(radarMenu.map(function (m) {
      return { type: "item", id: "contact:" + m.id + ":" + n, text: m.label };
    }));
  }
  // contactRow(b, c): a CONTACTS row's words and look for the contact now.
  function contactRow(b, c) {
    var cls = "contact" + (c.target ? " target" : "");
    if (b.className !== cls) b.className = cls;
    var name = (c.target ? "▸ " : "") + c.name.toUpperCase() + (c.target ? " " + t("deck.contact.target") : "");
    var at = c.dist + " " + signed(c.dz);
    if (b.children[0].textContent !== name) b.children[0].textContent = name;
    if (b.children[1].textContent !== at) b.children[1].textContent = at;
  }
  // fillContacts(contacts): the CONTACTS rows; a click targets, the menu has its commands.
  function fillContacts(contacts) {
    fill("contacts", contacts, function (c) {
      var b = el("button");
      b.type = "button";
      b.lotjName = c.name;
      b.appendChild(el("span"));
      b.appendChild(el("span"));
      contactRow(b, c);
      b.addEventListener("click", function () { LotjUi.send("lock", { name: c.name }); });
      // UI-09: the contact's commands; a click still targets it.
      b.title = t("deck.contact.menu.tip");
      menuOn(b, function () { return contactItems(c); });
      return b;
    });
  }
  function renderRadar(v) {
    var contacts = v.contacts, range = 1000;
    radarContacts = contacts;
    radarMenu = v.contactMenu || [];
    contacts.forEach(function (c) { if (c.dist > range) range = c.dist; });
    $("radar-meta").textContent = contacts.length ? t("deck.radar.range", { range: range }) : t("deck.radar.none");
    $("contacts-title").textContent = t("deck.contacts", { count: contacts.length });
    lastRadar = { range: range, contacts: contacts.map(function (c) {
      return { name: c.name, label: c.name.toUpperCase() + " " + signed(c.dz), dx: c.dx, dy: c.dy, dz: c.dz, target: c.target === true,
        world: c.category === "planet" || c.category === "star" || /station/i.test(c.name) };
    }) };
    // PERF-01: the 3D radar is built again only when what it shows changed.
    var drawn = fillEpoch + "|" + JSON.stringify(lastRadar);
    if (drawn !== radarDrawn) { radarDrawn = drawn; radarView().draw(lastRadar.contacts, range); }
    // PERF-01: the same contacts in the same order keep their rows; only the words change.
    var rows = $("contacts").children, same = rows.length === contacts.length && $("contacts").lotjEpoch === fillEpoch;
    contacts.forEach(function (c, i) { same = same && rows[i].lotjName === c.name; });
    if (same) contacts.forEach(function (c, i) { contactRow(rows[i], c); });
    else {
      $("contacts").lotjEpoch = fillEpoch;
      $("contacts").lotjFill = null;
      fillContacts(contacts);
    }
    fill("radar-keys", byColour(v.radarKeys), function (k) {
      var b = el("button", "rk" + (k.active ? " active" : ""));
      b.type = "button";
      b.appendChild(el("i"));
      b.appendChild(el("span", "", k.label));
      b.addEventListener("click", function () { LotjUi.send("key", { id: k.id }); });
      return b;
    });
    var target = v.target, locked = null;
    contacts.forEach(function (c) { if (c.target) locked = c; });
    var named = target && target.name;
    $("target-status").textContent = t("deck.target") + (target && target.status && target.status !== "none" ? " · " + String(target.status).toUpperCase() : "");
    $("target-name").textContent = named ? String(target.name).toUpperCase() : t("deck.target.none");
    $("target-info").textContent = locked ? locked.dist + " u · Δz " + signed(locked.dz) : named ? t("deck.target.lost") : t("deck.target.click");
    fill("weapons", v.weapons, function (w) {
      var b = el("button", "weapon" + (w === v.weapon ? " on" : ""), w);
      b.type = "button";
      b.addEventListener("click", function () { LotjUi.send("weapon", { name: w }); });
      return b;
    }, v.weapon);
    $("fire-label").textContent = t("deck.fire", { weapon: String(v.weapon).toUpperCase() });
  }
  function renderBottom(v) {
    fill("filters", v.filters, function (f) { return key(f, function () { LotjUi.send("channel", { name: f.id }); }); });
    // DECK-21: "tell:<name>" is a person's tab: their tells only.
    channel = v.channel;
    var person = /^tell:(.+)$/.exec(v.channel), shown = null;
    // UI-12: a chat tab shows one or more channels: hide the lines of none of them.
    (v.filters || []).forEach(function (f) { if (f.id === v.channel && f.channels && f.channels.length) shown = f.channels; });
    $("rp").setAttribute("data-filter", person ? "with" : shown ? "tab" : "all");
    $("rp").setAttribute("data-with", person ? person[1] : "");
    $("rp-with").textContent = person ? '.rp-body[data-filter="with"] .line:not([data-with="' + person[1] + '"]){display:none}'
      : shown ? '.rp-body[data-filter="tab"] .line' + shown.map(function (c) { return ":not(.ch-" + c + ")"; }).join("") + "{display:none}" : "";
    fill("dock", byColour(v.dock), function (d) { return key(d, function () { LotjUi.send("dock", { id: d.id }); }); });
    // The chosen mode holds by id when the list changes (a whisper adds TELL <NAME>).
    var chosen = modes[mode] && modes[mode].id;
    modes = v.modes;
    mode = Math.max(0, modeIndex(chosen));
    $("mode").textContent = modes[mode].label + " ▾";
  }
  function modeIndex(id) {
    for (var i = 0; i < modes.length; i++) if (modes[i].id === id) return i;
    return -1;
  }
  // UI-01 · narrow deck: under the breakpoint (the deck's container query) one pane
  // shows at a time; the tab bar picks it at once and Lua keeps the choice.
  function renderPanes(v) {
    $("deck").setAttribute("data-pane", v.pane || "center");
    fill("panes", v.panes || [], function (p) {
      var b = key({ label: p.label, color: p.active ? "amber" : "off", tip: p.tip || t("deck.pane.tip", { name: p.label }) }, function () {
        $("deck").setAttribute("data-pane", p.id);
        LotjUi.send("pane", { id: p.id });
      });
      b.setAttribute("role", "tab");
      b.setAttribute("aria-selected", p.active ? "true" : "false");
      return b;
    });
  }
  var peekable = true; // the exits' PEEK keys (view.peek)
  var themeId = "neutral", lastTheme = null;
  // applyDeckTheme(message): the theme's tokens, its label and the menu.
  function applyDeckTheme(message) {
    fillEpoch++;
    var vars = message.vars || {}, root = document.documentElement;
    Object.keys(vars).forEach(function (key) { root.style.setProperty("--" + key, vars[key]); });
    root.setAttribute("data-hw", message.hw || "freighter");
    if (cockpit) cockpit.theme(message.hw);
    LotjGfx.wear($("deck"));
    if (holo && lastLayout) holo.draw(lastLayout);
    if (radar && lastRadar) radar.draw(lastRadar.contacts, lastRadar.range);
    themeId = message.id || themeId;
    lastTheme = message;
    $("theme-btn").textContent = t("deck.theme", { name: message.label || t("deck.theme.neutral") });
    fill("theme-menu", message.list || [], function (t) {
      var b = el("button", t.suggested ? "suggested" : ""), sw = el("span", "sw");
      (t.swatch || []).forEach(function (c) { var i = el("i"); i.style.background = c; sw.appendChild(i); });
      b.appendChild(sw);
      b.appendChild(el("span", "", (t.suggested ? "★ " : "") + t.label));
      b.appendChild(el("span", "lore", t.lore || ""));
      b.title = t.suggested ? LotjI18n.t("deck.theme.suggested") : (t.lore || t.label);
      b.type = "button";
      b.setAttribute("aria-pressed", t.id === themeId ? "true" : "false");
      b.addEventListener("click", function () { themeMenu(false, true); LotjUi.send("theme", { id: t.id }); });
      return b;
    }, themeId);
    var close = el("button", "close", "✕ " + t("deck.close"));
    close.type = "button";
    close.addEventListener("click", function () { themeMenu(false, true); });
    $("theme-menu").appendChild(close);
  }
  // The 3D map (three.js, through LotjGfx.holo): rooms are closed boxes on a
  // grid; floors stack on deck plates a third of the widest floor apart.
  var camArea, camRoom = null, lastLayout = null, holo = null;
  function here(map) {
    var found = null;
    ((map && map.nodes) || []).forEach(function (n) { if (n.num === map.current) found = n; });
    return found;
  }
  // The map's colours come from the theme (8-digit hex loses its alpha).
  function themeColours() {
    var cs = typeof getComputedStyle === "function" ? getComputedStyle($("deck")) : null;
    return function (name, fallback) {
      var x = cs ? String(cs.getPropertyValue(name) || "").trim() : "";
      return /^#[0-9a-f]{8}$/i.test(x) ? x.slice(0, 7) : x || fallback;
    };
  }
  function holoColours() {
    var v = themeColours();
    return { room: v("--map-top", "#0E4560"), edge: v("--map-edge", "#6FD8FF"), here: v("--map-here", "#FFB22E"), hereEdge: "#FFFFFF",
      line: v("--holo-line", "#4FB8E8"), plate: v("--holo-hi", "#6FD8FF"), trail: v("--holo-trail", "#D4F6FF") };
  }
  function holoMap() {
    if (!holo) holo = LotjGfx.holo($("map-view"), { colors: holoColours,
      onWalk: function (vnum) { LotjUi.send("walk", { vnum: vnum }); },
      onFail: function () { $("map-offline").hidden = false; } });
    return holo;
  }
  // The radar (three.js, through LotjGfx.radar), in the console's own colours.
  var radar = null, lastRadar = null;
  function radarView() {
    if (!radar) radar = LotjGfx.radar($("radar-view"), {
      colors: function () {
        var v = themeColours();
        return { ring: v("--amber", "#F0B13A"), us: v("--cream", "#F2E6C9"), ship: v("--amber", "#F0B13A"), world: v("--green", "#3FB950"), target: v("--red", "#E5484D") };
      },
      onLock: function (name) { LotjUi.send("lock", { name: name }); },
      // Live 2026-12-08: a point on the radar opens its contact's menu (COURSE to it, ...).
      onMenu: function (name, at) {
        var c = radarContacts.filter(function (k) { return k.name === name; })[0];
        if (c) showAt($("radar-view"), function () { return contactItems(c); }, at);
      },
      onFail: function () { $("radar-offline").hidden = false; } });
    return radar;
  }
  if ($("map-places")) LotjGfx.placeLegend($("map-places"));
  // home(map): the RECENTER view, on your room.
  function follow(map) {
    var h = here(map);
    if (h) holoMap().follow({ gx: h.gx, gy: h.gy, z: h.z !== undefined && h.z !== null ? h.z : map.floor || 0 }, lastLayout.gap);
  }
  function home(map) {
    var h = here(map);
    holoMap().home(h ? { gx: h.gx, gy: h.gy, z: h.z !== undefined && h.z !== null ? h.z : map.floor || 0 } : { gx: 0, gy: 0, z: map && map.floor || 0 },
      lastLayout.gap);
  }
  function render(v) {
    view = v;
    rebuilt = false;
    $("deck").setAttribute("data-place", v.place);
    if (v.combat) $("deck").classList.add("combat"); else $("deck").classList.remove("combat");
    renderTop(v.top);
    peekable = v.peek !== false;
    renderRoom(v.room);
    fill("actions", byColour(v.place === "ground" ? v.keys : []), deckKey);
    renderLook(v.look);
    renderCharacter(v.character);
    renderAutomation(v.automation);
    renderHail(v.hail);
    renderSkills(v.skills || []);
    if (cockpit) cockpit.render(v.cockpit || false);
    var lookName = v.look ? v.look.name : null;
    fill("look-keys", byColour(v.lookKeys), function (k) {
      return key(k, function () { LotjUi.send("key", lookName ? { id: k.id, arg: lookName } : { id: k.id }); });
    }, lookName);
    renderPilot(v);
    renderMap(v.map, v.places);
    renderRadar(v);
    renderBottom(v);
    renderPanes(v);
    // PERF-01: only keys drawn anew need their wear and their labels fitted.
    if (rebuilt) {
      LotjGfx.wear($("deck"));
      LotjGfx.fit($("deck"));
    }
  }

  // RP LOG rows: the own terminal's lines with the time; a chat line gets
  // its channel bar, tag and speaker (the tag may arrive before the line).
  function decorate(row, t) {
    row.className = "line tag ch-" + t.channel;
    if (t.with) row.setAttribute("data-with", t.with);
    row.textContent = "";
    row.appendChild(el("span", "bar"));
    row.appendChild(el("span", "tg", t.tag));
    row.appendChild(el("span", "who", t.sender || "·"));
    row.appendChild(el("span", "txt", t.text));
  }
  // ONB-04: a row the game-links reader tagged is a link: one command is
  // sent on a click, several open a menu (answered as menuselect "link:<id>:<n>").
  var linkCommands = {}, pendingLinks = {};
  function linkify(row, message) {
    var id = message.id, first = !row.getAttribute("data-link");
    linkCommands[id] = message.commands || [];
    row.setAttribute("data-link", "1");
    row.classList.add("glink");
    row.setAttribute("role", "link");
    row.setAttribute("title", linkCommands[id].join(" · "));
    if (!first) return;
    row.addEventListener("click", function (event) {
      var list = linkCommands[id];
      if (list.length < 2) { LotjUi.send("follow", { id: id, index: 1 }); return; }
      mudforge.showMenu([{ type: "label", text: "LINK" }, { type: "separator" }].concat(list.map(function (command, i) {
        return { type: "item", id: "link:" + id + ":" + (i + 1), text: command };
      })), event);
    });
  }
  function link(message) {
    var row = term && term.row(message.id);
    if (row) linkify(row, message);
    else pendingLinks[message.id] = message;
  }
  var WRAP = 60, longRow = null;  // a game line this long was probably wrapped; the last such row
  if (term) {
    term.onAppend = function (row, line, index) {
      // Live 2026-12-08: the game wraps long text at ~78 columns. In one batch, a plain line
      // after a long plain line goes on from it: one entry, one time stamp.
      var rows = row.parentNode ? row.parentNode.children : [], prev = rows.length > 1 ? rows[rows.length - 2] : null;
      if (index > 0 && !line.kind && prev && prev === longRow && prev.className === "line") row.classList.add("cont");
      else row.setAttribute("data-time", clock());
      longRow = !line.kind && String(line.text).replace(/\x1b\[[0-9;]*m/g, "").length >= WRAP ? row : null;
      if (pending[line.id]) { decorate(row, pending[line.id]); delete pending[line.id]; }
      if (pendingLinks[line.id]) { linkify(row, pendingLinks[line.id]); delete pendingLinks[line.id]; }
    };
    term.onSecret = function (on) { $("cmd").type = on ? "password" : "text"; };
    term.onOutcome = function (row) { hover(row); };
  }
  // DECK-29: the hover of a sent command: its outcome and the game's answer.
  function hover(row) {
    var answer = row.getAttribute("data-answer") || "";
    var outcome = ["ok", "incomplete", "fail"].filter(function (name) { return row.classList.contains("out-" + name); })[0];
    if (!outcome) return;
    // A shown tip moved the title to data-tip (LotjTip): a relabel writes there too.
    row.setAttribute(row.getAttribute("data-tip") ? "data-tip" : "title", [t("deck.echo." + outcome)].concat(answer ? [t("deck.echo.answer"), answer] : [t("deck.echo.none")]).join("\n"));
  }
  // COMMS-05: a tip pops up over the RP LOG for TIP_MS (a click closes it);
  // at most TIPS at once, the oldest goes first. The line stays in the log.
  var TIP_MS = 6000, TIPS = 3;
  function closeTip(pop) {
    if (!pop.parentNode) return;
    pop.classList.add("out");
    if (typeof setTimeout === "function") setTimeout(function () { pop.remove(); }, 300); else pop.remove();
  }
  function showTip(message) {
    var rp = document.getElementById("rp");
    if (!rp || typeof message.text !== "string" || message.text === "") return;
    var stack = tipStack || (tipStack = el("div", "tip-stack"));
    if (!stack.parentNode) rp.appendChild(stack);
    while (stack.children.length >= TIPS) stack.children[0].remove();
    var pop = el("div", "tip-pop");
    pop.setAttribute("role", "status");
    pop.appendChild(el("span", "tp-tag", t("deck.tip.tag")));
    pop.appendChild(el("span", "tp-text", message.text));
    pop.setAttribute("title", t("deck.tip.close"));
    pop.addEventListener("click", function () { closeTip(pop); });
    stack.appendChild(pop);
    if (typeof setTimeout === "function") setTimeout(function () { closeTip(pop); }, TIP_MS);
  }
  var tipStack = null;
  function tag(message) {
    var row = term && term.row(message.id);
    if (row) decorate(row, message);
    else pending[message.id] = message;
  }

  function cycle() {
    mode = (mode + 1) % modes.length;
    $("mode").textContent = modes[mode].label + " ▾";
    // DECK-21: on a person's tab the log follows the mode: another TELL opens
    // its tab, any other mode shows the whole log again (no hidden answers).
    if (!/^tell:/.test(channel)) return;
    var next = /^tell:/.test(modes[mode].id) ? modes[mode].id : "all";
    if (next !== channel) LotjUi.send("channel", { name: next });
  }
  $("slot").addEventListener("submit", function (event) {
    event.preventDefault();
    var input = $("cmd"), text = input.value, prefix = text.trim() ? modes[mode].prefix : "";
    // DECK-21: a blank line in a TELL <NAME> mode is never sent as a tell.
    if (!text.trim() && /^tell:/.test(modes[mode].id)) return;
    // Cleared first: MudForge runs the command inside the send, and a prefill
    // it makes (/lotj-paste) must stay in the line (live 2026-12-03).
    input.value = "";
    if (term) term.submit(prefix + text);
    else {
      if (text.trim()) history.push(prefix + text);
      back = 0;
      LotjUi.send("command", { text: prefix + text });
    }
  });
  $("cmd").addEventListener("keydown", function (event) {
    if (event.key === "Tab") { cycle(); event.preventDefault(); return; }
    if (event.key !== "ArrowUp" && event.key !== "ArrowDown") return;
    if (term) $("cmd").value = term.history(event.key === "ArrowUp" ? "up" : "down", $("cmd").value);
    else {
      back = event.key === "ArrowUp" ? Math.min(history.length, back + 1) : Math.max(0, back - 1);
      $("cmd").value = back ? history[history.length - back] : "";
    }
    event.preventDefault();
  });
  $("mode").addEventListener("click", cycle);
  $("calc").addEventListener("click", function () { LotjUi.send("key", { id: "calculate" }); });
  $("hyper").addEventListener("click", function () { LotjUi.send("hyperspace", {}); });
  // The throttle: the readout follows the lever; the command goes on release.
  $("speed").addEventListener("input", function () { dragging = true; $("speed-v").textContent = $("speed").value; });
  $("speed").addEventListener("change", function () {
    dragging = false;
    LotjUi.send("speed", { value: Number($("speed").value) });
  });
  $("t-lock").addEventListener("click", function () { LotjUi.send("lock", {}); });
  $("t-face").addEventListener("click", function () { LotjUi.send("face", {}); });
  $("t-next").addEventListener("click", function () {
    var list = view ? view.weapons : [], next = list[(list.indexOf(view && view.weapon) + 1) % list.length];
    if (next) LotjUi.send("weapon", { name: next });
  });
  $("t-fire").addEventListener("click", function () { LotjUi.send("fire", {}); });
  $("map-deck").addEventListener("click", function () {
    var floors = view && view.map ? view.map.floors || [] : [];
    if (floors.length > 1) LotjUi.send("floor", { z: floors[(floors.indexOf(view.map.floor) + 1) % floors.length] });
  });
  $("map-recenter").addEventListener("click", function () {
    if (view && view.map) home(view.map);
    LotjUi.send("recenter", {});
  });
  $("map-places").addEventListener("click", function () { $("places-menu").hidden = !$("places-menu").hidden; });
  // The map: drag pans, right-drag turns and tilts, the wheel zooms (OrbitControls);
  // + and − zoom, ⟲ ⟳ turn by 45°.
  $("map-zoom-in").addEventListener("click", function () { holoMap().zoom(0.8); });
  $("map-zoom-out").addEventListener("click", function () { holoMap().zoom(1.25); });
  $("map-turn-left").addEventListener("click", function () { holoMap().turn(-Math.PI / 4); });
  $("map-turn-right").addEventListener("click", function () { holoMap().turn(Math.PI / 4); });
  $("back-full").addEventListener("click", function () { LotjUi.send("layout", { mode: "full" }); });
  // kbdFocus(el): a plugin shortcut moves the keyboard. MudForge keeps it in its own
  // prompt (docs/mudforge-feedback.md 4.7), so the frame takes it first; a focus()
  // from script shows no :focus-visible ring, so focusVisible asks for one and
  // .kbd-focus draws it where that option is not known, until the focus leaves.
  var ringed = null;
  function kbdFocus(el) {
    if (typeof window !== "undefined" && window.focus) window.focus();
    if (ringed) ringed.classList.remove("kbd-focus");
    ringed = el;
    el.classList.add("kbd-focus");
    el.focus({ focusVisible: true });
  }
  document.addEventListener("focusout", function (event) {
    if (event.target !== ringed) return;
    ringed.classList.remove("kbd-focus");
    ringed = null;
  }, true);
  // themeMenu(open, back, kbd): show or hide the THEME menu. Open, the keyboard goes to
  // the current console (Escape then reaches the page); back puts it on THEME again;
  // kbd: from a plugin shortcut (kbdFocus).
  function themeMenu(open, back, kbd) {
    var menu = $("theme-menu"), to = null;
    menu.hidden = !open;
    $("theme-btn").setAttribute("aria-expanded", open ? "true" : "false");
    if (open) {
      var items = focusables(menu), current = null;
      items.forEach(function (b) { if (!current && b.getAttribute("aria-pressed") === "true") current = b; });
      to = current || items[0] || menu;
    } else if (back) to = $("theme-btn");
    if (to && kbd) kbdFocus(to);
    else if (to) to.focus();
  }
  $("theme-btn").addEventListener("click", function () { themeMenu($("theme-menu").hidden); });
  // The menu closes on Escape and on a press or click anywhere but the menu and
  // its own button. Capture phase: the deck's own handlers stop some clicks, and
  // MudForge pulls focus back to its prompt (docs/mudforge-feedback.md 4.6).
  document.addEventListener("keydown", function (event) {
    if (event.key !== "Escape" || $("theme-menu").hidden) return;
    var t = event.target;
    if (event.preventDefault) event.preventDefault();
    themeMenu(false, !!(t && t.closest && t.closest(".theme-menu")));
  }, true);
  function outside(event) {
    var t = event.target;
    if (!(t && t.closest && t.closest('.theme-menu,[id="theme-btn"]'))) themeMenu(false);
  }
  document.addEventListener("pointerdown", outside, true);
  document.addEventListener("click", outside, true);
  // UI-17: a legend opens by a tap too (no hover on a touch screen, and iOS does not
  // focus a tapped button): its key toggles it, one at a time; a press outside closes it.
  var legends = document.querySelectorAll(".legend-wrap");
  function legend(wrap, open) {
    if (open) wrap.classList.add("open"); else wrap.classList.remove("open");
    if (wrap.children[0]) wrap.children[0].setAttribute("aria-expanded", open ? "true" : "false");
  }
  legends.forEach(function (wrap) {
    legend(wrap, false);
    wrap.addEventListener("click", function (event) {
      var t = event.target;
      if (t && t.closest && t.closest(".legend-tip")) return;
      var open = !wrap.classList.contains("open");
      legends.forEach(function (other) { legend(other, false); });
      legend(wrap, open);
    });
  });
  document.addEventListener("pointerdown", function (event) {
    var t = event.target, inside = t && t.closest ? t.closest(".legend-wrap") : null;
    legends.forEach(function (wrap) { if (wrap !== inside) legend(wrap, false); });
  }, true);
  $("deck-off").addEventListener("click", function () { LotjUi.send("layout", { mode: "off" }); });
  // UI-18: the phone's keys drawer (the dock and the skills) is the page's own.
  $("keys-btn").addEventListener("click", function () {
    var open = !$("deck").classList.contains("keys-open");
    $("deck").classList[open ? "add" : "remove"]("keys-open");
    $("keys-btn").setAttribute("aria-expanded", open ? "true" : "false");
  });
  $("char-close").addEventListener("click", function () { LotjUi.send("char", { op: "close" }); });
  // floating(box, head): drag a panel by its head (not by its keys). UI-17: pointer
  // events, so a finger drags it too (the head has touch-action:none), and it stays
  // inside the window: clamped while it moves and again when the window resizes or
  // the tablet turns. A panel never moved keeps its stylesheet place.
  function within(value, size, room) {
    var high = typeof room === "number" ? Math.max(0, room - (size || 0)) : Infinity;
    return Math.max(0, Math.min(value, high));
  }
  function floating(box, head) {
    var grab = null;
    function place(left, top) {
      box.style.left = within(left, box.offsetWidth, typeof innerWidth === "number" ? innerWidth : null) + "px";
      box.style.top = within(top, box.offsetHeight, typeof innerHeight === "number" ? innerHeight : null) + "px";
    }
    // UI-16: one stack with the pads; a click brings the panel to the front.
    box.addEventListener("pointerdown", function () { if (typeof LotjPads === "object") LotjPads.raise(box); });
    head.addEventListener("pointerdown", function (event) {
      if (event.target && event.target.closest && event.target.closest("button")) return;
      grab = { x: event.clientX, y: event.clientY, left: box.offsetLeft || 0, top: box.offsetTop || 0 };
      if (head.setPointerCapture && event.pointerId !== undefined) head.setPointerCapture(event.pointerId);
      if (event.preventDefault) event.preventDefault();
    });
    document.body.addEventListener("pointermove", function (event) {
      if (grab) place(grab.left + event.clientX - grab.x, grab.top + event.clientY - grab.y);
    });
    function drop() { grab = null; }
    document.body.addEventListener("pointerup", drop);
    document.body.addEventListener("pointercancel", drop);
    function refit() { if (box.style.left) place(box.offsetLeft || 0, box.offsetTop || 0); }
    if (typeof window !== "undefined" && window.addEventListener) {
      window.addEventListener("resize", refit);
      window.addEventListener("orientationchange", refit);
    }
  }
  floating($("char"), $("char-head"));
  floating($("auto"), $("auto-head"));
  floating($("hail"), $("hail-head"));
  $("hail-close").addEventListener("click", function () { LotjUi.send("hail", { op: "close" }); });
  $("hail-refresh").addEventListener("click", function () { LotjUi.send("hail", { op: "open" }); });
  $("look-more").addEventListener("click", function () { lookOpen = !lookOpen; renderLook(view && view.look); });
  $("auto-close").addEventListener("click", function () { LotjUi.send("auto", { op: "close" }); });
  $("auto-stop").addEventListener("click", function () { LotjUi.send("auto", { op: "stop" }); });
  $("auto-continue").addEventListener("click", function () { LotjUi.send("auto", { op: "continue" }); });
  $("char-refresh").addEventListener("click", function () { LotjUi.send("char", { op: "refresh" }); });

  // UI-01 · keyboard. Every key is a button (or a row with role=button and
  // tabindex), so Tab reaches it and the theme's focus ring shows it; Enter and
  // Space press a row; the arrows move inside a key grid by where the keys are drawn.
  var GRIDS = ".keyrow,.pilot,.dock,.exits,.panes,.theme-menu,.weapons,.radar-keys,.holo-floors,.auto-settings,.char-keys,[id=\"contacts\"],[id=\"places\"]";
  function isKey(el) {
    return !!el && (el.tagName === "BUTTON" || (el.getAttribute && el.getAttribute("role") === "button"));
  }
  function shown(el) {
    for (var n = el; n && n !== document.body; n = n.parentNode || n.parent) if (n.hidden) return false;
    return !el.getClientRects || el.getClientRects().length > 0;
  }
  // focusables(root): the keys under root that the keyboard can reach now, in page order.
  function focusables(root) {
    var out = [];
    (function walk(node) {
      var kids = node.children || [];
      for (var i = 0; i < kids.length; i++) {
        var el = kids[i];
        if (el.hidden) continue;
        if ((isKey(el) || el.tagName === "INPUT") && !el.disabled && shown(el)) out.push(el);
        walk(el);
      }
    })(root);
    return out;
  }
  function box(el) {
    var r = el.getBoundingClientRect ? el.getBoundingClientRect() : null;
    return r && (r.width || r.height) ? { x: r.left + r.width / 2, y: r.top + r.height / 2, h: r.height } : null;
  }
  // step(items, from, key): the key an arrow moves to: the nearest one that way
  // (left/right on the same row, else the next in reading order), or none.
  function step(items, from, key) {
    var at = items.indexOf(from), back = key === "ArrowLeft" || key === "ArrowUp", here = box(from);
    var near = items[at + (back ? -1 : 1)] || null;
    if (!here) return near;
    var best = null, score = Infinity, across = key === "ArrowLeft" || key === "ArrowRight";
    items.forEach(function (el) {
      var o = el !== from && box(el);
      if (!o) return;
      var dx = o.x - here.x, dy = o.y - here.y, row = Math.abs(dy) < (here.h + o.h) / 4;
      var ahead = across ? row && (back ? dx < -1 : dx > 1) : (back ? dy < -1 : dy > 1) && !row;
      var s = across ? Math.abs(dx) : Math.abs(dy) * 10000 + Math.abs(dx);
      if (ahead && s < score) { best = el; score = s; }
    });
    return best || (across ? near : null);
  }
  var ARROWS = { ArrowLeft: 1, ArrowRight: 1, ArrowUp: 1, ArrowDown: 1 };
  // The deck's plugin shortcuts (src/domain/deck.lua SHORTCUTS, sent on ready): while the
  // keyboard is inside this page MudForge's macros never see a key, so the page sends them
  // to Lua, which runs the same action. By event.code: Alt on a Mac changes event.key.
  var shortcutKeys = {};
  function chord(event) {
    if (!event.altKey || !event.shiftKey || event.ctrlKey || event.metaKey) return null;
    var code = String(event.code || ""), letter = /^Key([A-Z])$/.exec(code);
    var name = letter ? letter[1] : ({ ArrowLeft: "Left", ArrowRight: "Right" })[code];
    return name ? "Alt+Shift+" + name : null;
  }
  document.addEventListener("keydown", function (event) {
    var key = chord(event);
    if (!key || !shortcutKeys[key]) return;
    if (event.preventDefault) event.preventDefault();
    LotjUi.send("shortcut", { key: key });
  }, true);
  document.addEventListener("keydown", function (event) {
    var t = event.target;
    if (!t || !t.closest || event.altKey) return;
    if ((event.key === "Enter" || event.key === " ") && t.tagName !== "BUTTON" && isKey(t)) {
      t.click();
      if (event.preventDefault) event.preventDefault();
      return;
    }
    var grid = ARROWS[event.key] && isKey(t) && t.closest(GRIDS);
    var next = grid && step(focusables(grid), t, event.key);
    if (next) { next.focus(); if (event.preventDefault) event.preventDefault(); }
  });
  // focusKeys(): a plugin shortcut (Alt+Shift+K) puts the keyboard on the deck's
  // keys (the first one shown), or on the THEME menu's console while it is open.
  function focusKeys() {
    if (!$("theme-menu").hidden) return themeMenu(true, false, true);
    var first = focusables(document.querySelectorAll(".main")[0] || $("deck"))
      .filter(function (el) { return el.tagName !== "INPUT"; })[0];
    if (first) kbdFocus(first);
  }

  // focusCmd(): MudForge gives its own prompt the focus after a widget
  // click, so the deck takes it back (its frame first, then the bar).
  function focusCmd() {
    if (typeof window !== "undefined" && window.focus) window.focus();
    var input = $("cmd"), end = input.value.length;
    input.focus();
    if (input.setSelectionRange) input.setSelectionRange(end, end);
  }
  LotjOnMessage(function (message) {
    if (LotjUi.handle(message) || !message) return;
    if (term && term.receive(message)) return;
    if (typeof LotjHolocast === "object" && LotjHolocast.receive(message)) return;
    // UI-16: the pads inside the deck (lotj-pad-host.lua LotjPads).
    if (message.event === "pad") { if (typeof LotjPads === "object") LotjPads.receive(message); return; }
    if (message.event === "view") render(message.view);
    else if (message.event === "deckTheme") applyDeckTheme(message);
    else if (message.event === "tag") tag(message);
    else if (message.event === "link") link(message);
    else if (message.event === "mode") {
      var at = modeIndex(message.id);
      // Focus again a moment later, as a prefill does: the click's own focus may land after ours.
      if (at >= 0) { mode = at; $("mode").textContent = modes[mode].label + " ▾"; focusCmd(); if (typeof setTimeout === "function") setTimeout(focusCmd, 80); }
    }
    else if (message.event === "tip") showTip(message);
    else if (message.event === "prefill") { $("cmd").value = message.text; focusCmd(); if (typeof setTimeout === "function") setTimeout(focusCmd, 80); }
    else if (message.event === "focus") $("cmd").focus();
    else if (message.event === "keys") focusKeys();
    else if (message.event === "shortcuts") shortcutKeys = message.keys || {};
    else if (message.event === "themeMenu") themeMenu($("theme-menu").hidden, !$("theme-menu").hidden, true);
  });
  // Keys keep one width whether the label shows Aurebesh or the bolder
  // translation on hover and press (the kit locks every .lbl, and relocks
  // when the page changes).
  // Text the view does not carry, and a new language: draw it all again.
  function relabel() {
    fillEpoch++;
    $("theme-btn").textContent = t("deck.theme", { name: lastTheme && lastTheme.label || t("deck.theme.neutral") });
    $("contacts-title").textContent = t("deck.contacts", { count: 0 });
    $("fire-label").textContent = t("deck.fire", { weapon: "LASER" });
    if (lastTheme) applyDeckTheme(lastTheme);
    if (view) render(view);
    if (term) Array.prototype.slice.call(document.getElementById("lotj-term-out").children).forEach(hover);
  }
  relabel();
  LotjI18n.onChange(relabel);
  LotjUi.bindWindow();
  LotjUi.send("ready", {});
})();
</script>]==]

-- Built-in MudForge widgets the deck replaces (ids confirmed in the client).
-- Not "terminal": hidden, MudForge stops sending the game lines to onLine
-- (2.0.6923, web and desktop). Not "map": walkTo (a click on a place)
-- needs a map widget mounted. Both stay shown under the deck.
local BUILT_IN = { "chat", "group", "status" }

-- The deck's parts (lotj-layout parts): each is one marked section of BODY
-- shown as its own MudForge widget the player moves, resizes and docks.
local PARTS = {
  { name = "top" },
  { name = "left" },
  { name = "log" },
  { name = "right" },
  { name = "command" },
}
-- MudForge's title bar takes TITLE_BAR px of a widget's size.
local TITLE_BAR = 30

-- placement(width, height): default places for the parts, as the full deck
-- lays them out (same columns), in the area above the bottom inset.
local function placement(width, height)
  local left = math.min(340, math.max(260, math.floor(width * 0.236)))
  local right = math.min(364, math.max(280, math.floor(width * 0.253)))
  local top, command = 32 + TITLE_BAR, 56 + TITLE_BAR
  local middle = math.max(160, height - top - command)
  return {
    top = { x = 0, y = 0, w = width, h = top },
    left = { x = 0, y = top, w = left, h = middle },
    log = { x = left, y = top, w = width - left - right, h = middle },
    right = { x = width - right, y = top, w = right, h = middle },
    command = { x = left, y = top + middle, w = width - left, h = command },
  }
end

-- partBody(name, terminal): one part's markup inside the deck's frame.
-- Every part carries a FULL DECK key, so the way back never depends on
-- which tiles MudForge shows.
local BACK = '<button class="dk off back-full" id="back-full" type="button" title="lotj-layout full"><span class="lbl" data-t="deck.full"></span></button>' -- i18n-ok: the title is the command
local function partBody(name, terminalMarkup)
  local section = BODY:match("<!%-%-part:" .. name .. "%-%->(.-)<!%-%-/part%-%->")
  section = section:gsub("@TERMINAL@", function() return terminalMarkup end)
  if name == "top" then return '<div id="deck" class="deck part" data-place="ground">' .. section .. BACK .. "</div>" end
  return '<div id="deck" class="deck part" data-place="ground"><main class="main">' .. section .. "</main>" .. BACK .. "</div>"
end

-- create(ports): the full deck and the parts, one set visible (ports.layout()).
local function create(ports)
  local size = ports.size()
  local terminal = ports.terminal
  -- ports.only = a part name: just that part, as its own widget (a Plugin
  -- Studio check runs one part at a time).
  local only = ports.only
  local saved = ports.layout and ports.layout()
  local layout = (only or saved == "parts") and "parts" or (saved == "off" and "off" or "full")
  local id = createWidget({
    type = "html", name = "lotj-deck", title = ports.kit.t("deck.window"),
    position = { x = 0, y = 0 }, size = { width = size.width, height = size.height },
    zIndex = 5, transparent = false, visible = layout == "full",
    appearance = { showTitleBar = false, autoHideSettingsCog = true, movable = false, resizable = false },
  })
  if not id then return nil end
  local parts = {}
  local places = placement(size.width, size.height - (ports.inset and ports.inset(size.width) or 0))
  local function makePart(part)
    local place = places[part.name]
    local partId = createWidget({
      type = "html", name = "lotj-part-" .. part.name, title = ports.kit.t("deck.part." .. part.name),
      position = { x = place.x, y = place.y }, size = { width = place.w, height = place.h },
      zIndex = 6, transparent = false, visible = layout == "parts",
    })
    if partId then parts[#parts + 1] = { name = part.name, id = partId } end
  end
  for _, part in ipairs(PARTS) do
    if not only or part.name == only then makePart(part) end
  end
  -- A new language (lotj-lang) relabels the deck and every part.
  ports.kit.follow(id)
  for _, part in ipairs(parts) do ports.kit.follow(part.id) end

  local function each(fn)
    if layout == "full" then return fn(id) end
    for _, part in ipairs(parts) do fn(part.id) end
  end
  local function post(message) each(function(target) sendWidgetMessage(target, message) end) end
  local theme = ports.theme and ports.theme() or "neutral" -- the deck theme id (deck-themes.lua)
  local function sendTheme(name)
    if not ports.themes then return false end
    theme = ports.themes.id(name) or "neutral"
    local chosen = ports.themes.get(theme)
    local message = { event = "deckTheme", id = theme, label = ports.kit.t("theme." .. theme, nil, chosen.label),
      hw = chosen.hw, vars = chosen.vars, list = ports.themes.list(ports.clan and ports.clan() or nil, ports.kit.t) }
    sendWidgetMessage(id, message)
    for _, part in ipairs(parts) do sendWidgetMessage(part.id, message) end
    return true
  end
  -- Game lines go to the RP LOG on screen: the deck, or the log part.
  local function logTarget()
    if layout == "full" then return id end
    for _, part in ipairs(parts) do if part.name == "log" then return part.id end end
  end
  local app = ports.newApp(post)
  -- The post answers whether an RP LOG page is there to take it (I18N-04).
  if terminal then terminal.attach(function(message)
    local target = logTarget()
    if target then sendWidgetMessage(target, message) end
    return target ~= nil
  end) end

  -- shortcut(action, arg): a plugin shortcut (src/domain/deck.lua SHORTCUTS), from
  -- MudForge's prompt (addMacro) or typed inside the page: "pane" n | id, "theme"
  -- (the THEME menu), "keys" (the keyboard to the deck's keys). Nothing while the deck is off.
  local shortcuts, shortcutKeys = {}, {}
  for _, each in ipairs(ports.shortcuts or {}) do
    shortcuts[each.key] = each
    shortcutKeys[each.key] = true
  end
  local function shortcut(action, arg)
    if layout == "off" then return false end
    if action == "pane" then
      if type(arg) == "number" then return app.stepPane(arg) end
      return app.pane(arg)
    end
    post({ event = action == "theme" and "themeMenu" or "keys" })
    return true
  end

  -- padTarget(): the page the pads float in (UI-16): the deck, the RP LOG part, or none.
  local function padTarget()
    if layout == "full" then return id end
    if layout == "parts" then
      for _, part in ipairs(parts) do if part.name == "log" then return part.id end end
    end
  end
  local pads = ports.pads
  local function onMessage(message, source)
    if type(message) ~= "table" then return end
    local data = type(message.data) == "table" and message.data or {}
    if terminal and terminal.handle(message.event, data) then return end
    local event = message.event
    if event == "ready" then
      -- The page (re)loaded: MudForge reloads a hidden widget's page when it is
      -- shown again, and what was posted before it loaded is lost (live
      -- 2026-12-03: MUDFORGE -> DECK left the RP LOG empty). Its ready is sent
      -- last, once every listener is set, so the scrollback goes again here.
      if terminal then terminal.handle("term.ready", {}) end
      -- A reloaded page has no pad panels: the open pads come back in it.
      if pads and source == padTarget() then pads.reload() end
      app.ready()
      app.relink()
      app.recast()
      sendTheme(theme)
      post({ event = "shortcuts", keys = shortcutKeys })
    elseif event == "shortcut" then
      local chosen = shortcuts[data.key]
      if chosen then shortcut(chosen.action, chosen.arg) end
    elseif event == "theme" then
      if ports.onTheme then ports.onTheme(data.id) end
    elseif event == "command" then
      if terminal then terminal.handle("term.command", { text = data.text }) end
    elseif event == "key" then app.key(data.id, data.arg)
    elseif event == "char" then app.characterOp(data.op, data.a, data.b)
    elseif event == "auto" then app.autoOp(data.op, data.a)
    elseif event == "hail" then app.hailOp(data.op, data.a)
    elseif event == "hint" then app.hint(data.index)
    elseif event == "skill" then app.skill(data.id)
    elseif event == "exit" then app.exit(data.dir, data.peek == true)
    elseif event == "follow" then app.follow(data.id, data.index)
    elseif event == "uncast" then app.uncast(data.id)
    elseif event == "channel" then app.selectChannel(data.name)
    elseif event == "pane" then app.pane(data.id)
    elseif event == "station" then app.station(data.id)
    elseif event == "dock" then app.dock(data.id)
    elseif event == "pad" then if pads then pads.handle(data) end
    elseif event == "lock" then app.lockTarget(data.name)
    elseif event == "face" then app.face()
    elseif event == "weapon" then app.weapon(data.name)
    elseif event == "fire" then app.fire()
    elseif event == "hyperspace" then app.hyperspace()
    elseif event == "speed" then app.speed(data.value)
    elseif event == "walk" then app.walk(data.vnum)
    elseif event == "floor" then app.floor(data.z)
    elseif event == "recenter" then app.recenter()
    elseif event == "layout" then if ports.onLayout then ports.onLayout(data.mode) end
    end
  end

  -- The narrow deck's breakpoint (src/domain/deck.lua NARROW) goes into its container query.
  -- One number: no fallback here, so a caller cannot drift from MudForge's phone switch.
  local narrow = assert(tonumber(ports.narrow), "ports.narrow: src/domain/deck.lua NARROW")
  local css = (CSS .. (pads and pads.CSS or "")):gsub("@NARROW@", tostring(narrow))
  -- COMMS-04: broadcasts project on the full deck and on the top part only.
  local holocast = ports.holocast
  -- SHIP-02: the cockpit's canopy goes with the RP LOG (the full deck and the log part).
  local cockpit = ports.cockpit
  local function page(body, withTerminal, withCast)
    local cast = withCast and holocast or nil
    return ports.kit.page({ font = ports.font, icons = true,
      css = ports.graphics.css .. (terminal and terminal.css or "") .. (cast and cast.css or "")
        .. (cockpit and cockpit.css or "") .. css,
      body = body .. (cast and cast.markup or ""),
      script = ports.graphics.script .. (withTerminal and terminal and terminal.script or "") .. (cast and cast.script or "")
        .. (withTerminal and cockpit and cockpit.script or "") .. (pads and pads.SCRIPT or "") .. SCRIPT,
      aurebesh = ports.aurebesh })
  end
  local markup = terminal and terminal.markup or ""
  local cockpitMarkup = cockpit and cockpit.markup or ""
  registerWidgetEvent(id, "luamsg", function(message) onMessage(message, id) end)
  -- ROOM-02: the HERE rows' menu (mudforge.showMenu) answers as menuselect.
  -- A link's menu (ONB-04) answers "link:<line id>:<n>"; a HERE row's "<action>:<n>".
  local function onMenu(data)
    local choice = type(data) == "table" and data.id or nil
    if pads and pads.menu(data) then return end
    local line, index = tostring(choice):match("^link:(%d+):(%d+)$")
    local canopy = tostring(choice):match("^cockpit:(.+)$")
    -- UI-09: the MORE ▾ key's "key:<id>"; a CONTACTS row's "contact:<id>:<n>".
    local more = tostring(choice):match("^key:(%w+)$")
    local act, n = tostring(choice):match("^contact:(%w+):(%d+)$")
    if line then app.follow(line, index)
    elseif canopy then app.cockpitMenu(canopy)
    elseif more then app.key(more)
    elseif act then app.contact(act, n)
    elseif not tostring(choice):match("^link:") then app.entity(choice) end
  end
  registerWidgetEvent(id, "menuselect", onMenu)
  local body = BODY:gsub("@TERMINAL@", function() return markup end):gsub("@COCKPIT@", function() return cockpitMarkup end)
  setWidgetProperty(id, "content", page(body, true, true))
  for _, part in ipairs(parts) do
    registerWidgetEvent(part.id, "luamsg", function(message) onMessage(message, part.id) end)
    registerWidgetEvent(part.id, "menuselect", onMenu)
    local partMarkup = partBody(part.name, markup):gsub("@COCKPIT@", function() return cockpitMarkup end)
    setWidgetProperty(part.id, "content", page(partMarkup, part.name == "log", part.name == "top"))
  end

  local api = { id = id, app = app, parts = parts, padTarget = padTarget }
  -- fit(width, height): the deck always covers the window (windowResize).
  function api.fit(width, height)
    if moveWidget then moveWidget(id, 0, 0) end
    if resizeWidget then resizeWidget(id, width, height) end
  end
  -- lock(on): the player can unlock the deck to move it, at their own risk.
  function api.lock(on)
    if setWidgetAppearance then setWidgetAppearance(id, { movable = not on, resizable = not on }) end
  end
  -- script(on): Aurebesh key labels on or off (setting aurebesh).
  -- theme(name): the deck's colours, its label and the picker list, on every page.
  api.theme = sendTheme
  function api.script(on)
    sendWidgetMessage(id, { event = "script", on = on ~= false })
    for _, part in ipairs(parts) do sendWidgetMessage(part.id, { event = "script", on = on ~= false }) end
  end
  -- layout() -> "full" | "parts"; use(mode): show that set, hide the other,
  -- and redraw it (the view, and the RP LOG's scrollback).
  function api.layout() return layout end
  function api.use(mode)
    if mode ~= "full" and mode ~= "parts" and mode ~= "off" then return false end
    layout = mode
    -- The player's own command: a forced show reopens a part they closed.
    local function set(target, on) if on then showWidget(target, true) else hideWidget(target) end end
    set(id, mode == "full")
    for _, part in ipairs(parts) do set(part.id, mode == "parts") end
    app.ready()
    if terminal then terminal.handle("term.ready", {}) end
    return true
  end
  api.shortcut = shortcut
  api.BUILT_IN = BUILT_IN
  return api
end

return { create = create, BUILT_IN = BUILT_IN, PARTS = PARTS }
