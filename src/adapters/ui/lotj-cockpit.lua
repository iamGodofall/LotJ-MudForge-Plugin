-- lotj-cockpit.lua
-- SHIP-02 · the cockpit: in the pilot seat the deck's centre opens with the
-- view out of the canopy (src/domain/cockpit.lua): the contacts of the last
-- RADAR along the ship's heading, the locked target ringed, edge marks for
-- what is off the view, speed streaks, and the heading with its source.
-- The canopy frame is the console's own ship (one per deck theme hardware,
-- `data-hw`): a Corellian freighter's ribbed bubble, a TIE's octagon, an
-- X-wing's struts, a Mandalorian T-visor, Hutt arches, Mon Cala portholes...
-- Struts are hull structure (docs/ui/README.md: the only non-functional art).
-- Rare flight commands are on the canopy's menu, not on keys: the deck opens
-- items() with UI-09 menuOn, and mudforge.showMenu answers
-- "cockpit:<id>[:<contact>]" as menuselect.
-- Like the own terminal, this is a component the deck embeds: { markup, css, script }.
-- Page API: LotjCockpit.render(view.cockpit | false), LotjCockpit.theme(hw).

local MARKUP = [==[<div class="cockpit" id="cockpit" data-space="true" hidden>
  <div class="cp-canopy" id="cp-canopy" tabindex="0" aria-haspopup="menu" data-t-tip="cockpit.menu.tip">
    <div class="cp-sky" id="cp-sky"></div>
    <div class="cp-art" aria-hidden="true"></div>
    <svg class="cp-frame" id="cp-frame" viewBox="0 0 400 200" preserveAspectRatio="none" aria-hidden="true"></svg>
    <div class="cp-reticle" aria-hidden="true"></div>
    <div class="cp-blips" id="cp-blips"></div>
    <div class="cp-hud"><span class="cp-hdg" id="cp-hdg"></span><span class="cp-count" id="cp-count"></span></div>
    <div class="cp-hangar" id="cp-hangar" data-t="cockpit.docked"></div>
  </div>
</div>]==]

-- z-index scale inside the canopy (an isolated stacking context):
-- sky 0, frame (painted art or SVG) 1, reticle 2, contacts 3, HUD text 4. The deck's menus (20+) stay above it.
local CSS = [==[
.cockpit{flex:0 0 clamp(150px,40%,340px);position:relative;min-height:0;border-bottom:1px solid var(--stroke);
  border-radius:var(--i-tl,0px) var(--i-tr,0px) 0 0;overflow:hidden}
.cockpit[hidden]{display:none}
.cp-canopy{position:absolute;inset:0;isolation:isolate;cursor:crosshair;--streak:0}
.cp-sky{position:absolute;inset:0;z-index:0;background:
  radial-gradient(circle at 12% 18%,var(--holo-ink,#E6F6FF) 0 1px,transparent 1.5px) 0 0/61px 47px,
  radial-gradient(circle at 70% 40%,var(--holo-dim,#6FA8C8) 0 .8px,transparent 1.4px) 13px 9px/37px 53px,
  radial-gradient(circle at 40% 80%,var(--holo-ink,#E6F6FF) 0 .6px,transparent 1.2px) 5px 21px/89px 71px,
  radial-gradient(ellipse at 50% 55%,var(--holo-bg1,#0D2238),var(--holo-bg2,#03070C) 78%)}
/* Speed streaks: lines from the nose, as strong as speed / max speed (Ship.Info). */
.cp-sky::after{content:"";position:absolute;inset:-10%;pointer-events:none;opacity:calc(var(--streak) * .55);
  background:repeating-conic-gradient(from 3deg at 50% 50%,transparent 0 9deg,var(--holo-trail,#D4F6FF) 9deg 9.35deg);
  -webkit-mask:radial-gradient(circle,transparent 18%,#000 75%);mask:radial-gradient(circle,transparent 18%,#000 75%);
  animation:cp-warp 1.4s linear infinite}
@keyframes cp-warp{from{transform:scale(1)}to{transform:scale(1.18)}}
@media (prefers-reduced-motion:reduce){.cp-sky::after{animation:none}}
/* ART-01: a painted frame (src/adapters/ui/lotj-canopy-art.lua) stretched like the SVG one. */
.cp-art{position:absolute;inset:0;z-index:1;pointer-events:none;background:no-repeat center/100% 100%}
.cp-frame{position:absolute;inset:0;width:100%;height:100%;z-index:1;pointer-events:none}
.cp-frame *{vector-effect:non-scaling-stroke}
.cp-frame .p{fill:var(--panel);fill-rule:evenodd;stroke:var(--stroke);stroke-width:1}
.cp-frame .e{fill:none;stroke:var(--edge);stroke-width:2}
.cp-frame .s{fill:none;stroke:var(--stroke-lo);stroke-width:7;stroke-linecap:round}
.cp-frame .sh{fill:none;stroke:var(--stroke);stroke-width:1.5}
.cp-frame .a{fill:var(--amber)}
.cp-frame .al{fill:none;stroke:var(--amber);stroke-width:2}
.cp-frame .r{fill:var(--stroke)}
.cp-frame .d{fill:none;stroke:var(--amber);stroke-width:1.5;stroke-dasharray:6 4}
.cp-frame .k{fill:none;stroke:var(--holo-trail,#D4F6FF);stroke-width:1;opacity:.7}
.cp-frame .tp{fill:#E8D24ACC}
.cp-reticle{position:absolute;left:50%;top:50%;width:34px;height:34px;margin:-17px 0 0 -17px;z-index:2;pointer-events:none;
  border:1px solid var(--holo-line,#4FB8E8);border-radius:50%;opacity:.7}
.cp-reticle::before,.cp-reticle::after{content:"";position:absolute;background:var(--holo-line,#4FB8E8)}
.cp-reticle::before{left:50%;top:-8px;bottom:-8px;width:1px}
.cp-reticle::after{top:50%;left:-8px;right:-8px;height:1px}
.cp-blips{position:absolute;inset:0;z-index:3;pointer-events:none}
.cp-blip{position:absolute;transform:translate(-9px,-50%);pointer-events:auto;border:0;background:none;cursor:pointer;padding:2px 4px;
  display:inline-flex;align-items:center;gap:4px;white-space:nowrap;color:var(--holo-hi,#6FD8FF);font:10px/12px var(--jet);
  text-shadow:0 0 3px #000,0 1px 0 #000}
.cp-blip i{display:inline-block;width:8px;height:8px;border:1px solid currentColor;transform:rotate(45deg);font-style:normal}
.cp-blip.planet,.cp-blip.station{color:var(--green)}.cp-blip.planet i,.cp-blip.station i{border-radius:50%;transform:none}
.cp-blip.star{color:var(--amber)}
.cp-blip.target{color:var(--red)}
.cp-blip.target i{width:14px;height:14px;border-width:2px;border-radius:50%;transform:none;box-shadow:0 0 8px var(--red)}
.cp-blip.edge{opacity:.85}
/* The mark sits on the point; on the right half the name runs to its left. */
.cp-blip.flip{flex-direction:row-reverse;transform:translate(calc(-100% + 9px),-50%)}
.cp-blip.edge i{border:0;width:auto;height:auto;transform:rotate(var(--a,0deg))}
.cp-blip:hover,.cp-blip:focus-visible{color:var(--cream)}
.cp-hud{position:absolute;z-index:4;left:0;right:0;top:0;display:flex;justify-content:space-between;gap:8px;pointer-events:none;
  padding:max(6px,calc(var(--curve-pad,0px) * .7)) max(10px,var(--curve-pad,0px));font:10px/13px var(--jet);color:var(--holo-ink,#E6F6FF);
  text-shadow:0 0 3px #000,0 1px 0 #000}
/* Text over the canopy sits on its own dark chip: readable on any plate (white plasteel, hazard stripes). */
.cp-hud span,.cp-blip span{background:#000000B8;padding:1px 6px;border-radius:min(var(--in-r,2px),6px)}
.cp-hud span:empty{display:none}
.cp-hdg{color:var(--amber)}
.cp-hangar{position:absolute;z-index:4;left:0;right:0;bottom:22%;text-align:center;color:var(--amber);font:11px/14px var(--jet);
  letter-spacing:1px;text-shadow:0 0 3px #000;pointer-events:none}
.cockpit[data-space="true"] .cp-hangar{display:none}
.cockpit[data-space="false"] .cp-sky{background:repeating-linear-gradient(90deg,#FFFFFF0A 0 2px,transparent 2px 40px),
  linear-gradient(180deg,var(--well),var(--case) 60%,var(--bar))}
.cockpit[data-space="false"] .cp-reticle{display:none}
/* A phone: edge marks keep only their arrow (the name is in their tip and on the RADAR pane). */
@container (max-width:460px){.cockpit{flex-basis:clamp(140px,34%,220px)}.cp-blip,.cp-hud{font-size:11px;line-height:14px}
  .cp-blip.edge span{display:none}.cp-blip.edge{padding:6px}}
]==]

local SCRIPT = [==[<script>
var LotjCockpit = (function () {
  // One canopy per console hardware (deck-themes.lua hw), drawn over a 400 x 200
  // box that stretches to the canopy: p = the plate with its windows cut out,
  // e = window edge, s = struts, sh = seams, a / al = the console's accent,
  // r = rivets, d = welded seam, k = crack, tp = tape.
  var FRAMES = {
    freighter: [["path",{"d":"M0 0H400V200H0Z M26 196 C26 60 110 18 200 16 C290 18 374 60 374 196 Z","class":"p"}],["path",{"d":"M92 196 C92 100 140 56 200 54 C260 56 308 100 308 196","class":"s"}],["path",{"d":"M200 16 V54 M92 38 L132 70 M308 38 L268 70 M30 122 L94 126 M370 122 L306 126","class":"s"}],["path",{"d":"M26 196 C26 60 110 18 200 16 C290 18 374 60 374 196","class":"e"}],["circle",{"cx":14,"cy":192,"r":2,"class":"r"}],["circle",{"cx":42,"cy":192,"r":2,"class":"r"}],["circle",{"cx":70,"cy":192,"r":2,"class":"r"}],["circle",{"cx":98,"cy":192,"r":2,"class":"r"}],["circle",{"cx":126,"cy":192,"r":2,"class":"r"}],["circle",{"cx":154,"cy":192,"r":2,"class":"r"}],["circle",{"cx":182,"cy":192,"r":2,"class":"r"}],["circle",{"cx":210,"cy":192,"r":2,"class":"r"}],["circle",{"cx":238,"cy":192,"r":2,"class":"r"}],["circle",{"cx":266,"cy":192,"r":2,"class":"r"}],["circle",{"cx":294,"cy":192,"r":2,"class":"r"}],["circle",{"cx":322,"cy":192,"r":2,"class":"r"}],["circle",{"cx":350,"cy":192,"r":2,"class":"r"}],["circle",{"cx":378,"cy":192,"r":2,"class":"r"}]],
    senate: [["path",{"d":"M0 0H400V200H0Z M30 22 H370 Q378 22 378 30 V170 Q378 178 370 178 H30 Q22 178 22 170 V30 Q22 22 30 22 Z","class":"p"}],["path",{"d":"M200 22 V178","class":"s"}],["path",{"d":"M0 6H400V12H0Z M30 186H96V191H30Z M304 186H370V191H304Z","class":"a"}],["path",{"d":"M30 22 H370 Q378 22 378 30 V170 Q378 178 370 178 H30 Q22 178 22 170 V30 Q22 22 30 22 Z","class":"e"}]],
    temple: [["path",{"d":"M0 0H400V200H0Z M72 188 L140 28 H260 L328 188 Z","class":"p"}],["path",{"d":"M200 28 V188","class":"s"}],["path",{"d":"M60 196 L132 20 H268 L340 196","class":"al"}],["path",{"d":"M72 188 L140 28 H260 L328 188 Z","class":"e"}],["circle",{"cx":200,"cy":10,"r":4,"class":"a"}]],
    droid: [["path",{"d":"M0 0H400V200H0Z M36 150 C36 62 132 20 232 26 C330 32 372 92 362 148 C352 186 84 192 36 150 Z","class":"p"}],["path",{"d":"M23 14 L18 22 L10 22 L5 14 L9 6 L18 6 Z M39 23 L34 31 L26 31 L21 23 L25 15 L34 15 Z M23 32 L18 40 L10 40 L5 32 L9 24 L18 24 Z M55 14 L50 22 L42 22 L37 14 L42 6 L50 6 Z M39 41 L34 49 L26 49 L21 41 L25 33 L34 33 Z M395 186 L390 194 L382 194 L377 186 L382 178 L390 178 Z M379 177 L374 185 L366 185 L361 177 L366 169 L374 169 Z M395 168 L390 176 L382 176 L377 168 L382 160 L390 160 Z M363 186 L358 194 L350 194 L345 186 L350 178 L358 178 Z M379 159 L374 167 L366 167 L361 159 L366 151 L374 151 Z","class":"sh"}],["path",{"d":"M36 150 C36 62 132 20 232 26 C330 32 372 92 362 148 C352 186 84 192 36 150 Z","class":"e"}],["path",{"d":"M232 26 C250 70 252 130 236 182","class":"s"}]],
    bridge: [["path",{"d":"M0 0H400V200H0Z M381 138 L275 192 L125 192 L19 138 L19 62 L125 8 L275 8 L381 62 Z","class":"p"}],["path",{"d":"M270 100 L396 100 M249 124 L339 169 M200 134 L200 198 M151 124 L61 169 M130 100 L4 100 M151 76 L61 31 M200 66 L200 2 M249 76 L339 31","class":"s"}],["path",{"d":"M270 114 L229 134 L171 134 L130 114 L130 86 L171 66 L229 66 L270 86 Z","class":"sh"}],["path",{"d":"M381 138 L275 192 L125 192 L19 138 L19 62 L125 8 L275 8 L381 62 Z","class":"e"}]],
    rebel: [["path",{"d":"M0 0H400V200H0Z M18 196 L64 40 H336 L382 196 Z","class":"p"}],["path",{"d":"M128 40 L104 196 M272 40 L296 196","class":"s"}],["path",{"d":"M40 8H100V14H40Z M300 8H360V14H300Z M0 22H14V30H0Z","class":"a"}],["path",{"d":"M18 196 L64 40 H336 L382 196 Z","class":"e"}]],
    beskar: [["path",{"d":"M0 0H400V200H0Z M28 26 H372 Q380 26 380 34 V84 Q380 92 372 92 H244 V178 Q244 186 236 186 H164 Q156 186 156 178 V92 H28 Q20 92 20 84 V34 Q20 26 28 26 Z","class":"p"}],["path",{"d":"M14 18 H386 M150 100 V192 M250 100 V192","class":"al"}],["path",{"d":"M28 26 H372 Q380 26 380 34 V84 Q380 92 372 92 H244 V178 Q244 186 236 186 H164 Q156 186 156 178 V92 H28 Q20 92 20 84 V34 Q20 26 28 26 Z","class":"e"}]],
    palace: [["path",{"d":"M0 0H400V200H0Z M30 186 V96 Q30 28 106 18 Q182 28 182 96 V186 Z M218 186 V96 Q218 28 294 18 Q370 28 370 96 V186 Z","class":"p"}],["path",{"d":"M22 192 V96 Q22 20 106 10 Q190 20 190 96 V192 M210 192 V96 Q210 20 294 10 Q378 20 378 96 V192","class":"al"}],["path",{"d":"M30 186 V96 Q30 28 106 18 Q182 28 182 96 V186 Z M218 186 V96 Q218 28 294 18 Q370 28 370 96 V186 Z","class":"e"}],["circle",{"cx":200,"cy":60,"r":9,"class":"a"}],["circle",{"cx":200,"cy":120,"r":5,"class":"a"}]],
    sith: [["path",{"d":"M0 0H400V200H0Z M40 170 L92 40 L200 20 L308 40 L360 170 L200 190 Z","class":"p"}],["path",{"d":"M200 20 L186 60 M360 170 L314 152 M40 170 L86 152","class":"s"}],["path",{"d":"M40 170 L92 40 L200 20 L308 40 L360 170 L200 190 Z","class":"al"}]],
    syndicate: [["path",{"d":"M0 0H400V200H0Z M48 100 L96 22 H304 L352 100 L304 178 H96 Z","class":"p"}],["path",{"d":"M48 100 L96 22 H304 L352 100 L304 178 H96 Z","class":"e"}],["circle",{"cx":22,"cy":22,"r":7,"class":"a"}],["path",{"d":"M32.0 22.0 L38.0 22.0 M29.1 29.1 L33.3 33.3 M22.0 32.0 L22.0 38.0 M14.9 29.1 L10.7 33.3 M12.0 22.0 L6.0 22.0 M14.9 14.9 L10.7 10.7 M22.0 12.0 L22.0 6.0 M29.1 14.9 L33.3 10.7","class":"al"}],["circle",{"cx":378,"cy":22,"r":7,"class":"a"}],["path",{"d":"M388.0 22.0 L394.0 22.0 M385.1 29.1 L389.3 33.3 M378.0 32.0 L378.0 38.0 M370.9 29.1 L366.7 33.3 M368.0 22.0 L362.0 22.0 M370.9 14.9 L366.7 10.7 M378.0 12.0 L378.0 6.0 M385.1 14.9 L389.3 10.7","class":"al"}],["circle",{"cx":22,"cy":178,"r":7,"class":"a"}],["path",{"d":"M32.0 178.0 L38.0 178.0 M29.1 185.1 L33.3 189.3 M22.0 188.0 L22.0 194.0 M14.9 185.1 L10.7 189.3 M12.0 178.0 L6.0 178.0 M14.9 170.9 L10.7 166.7 M22.0 168.0 L22.0 162.0 M29.1 170.9 L33.3 166.7","class":"al"}],["circle",{"cx":378,"cy":178,"r":7,"class":"a"}],["path",{"d":"M388.0 178.0 L394.0 178.0 M385.1 185.1 L389.3 189.3 M378.0 188.0 L378.0 194.0 M370.9 185.1 L366.7 189.3 M368.0 178.0 L362.0 178.0 M370.9 170.9 L366.7 166.7 M378.0 168.0 L378.0 162.0 M385.1 170.9 L389.3 166.7","class":"al"}]],
    royal: [["path",{"d":"M0 0H400V200H0Z M20 110 C20 40 110 14 200 14 C290 14 380 40 380 110 C380 168 300 190 200 190 C100 190 20 168 20 110 Z","class":"p"}],["path",{"d":"M20 110 C60 104 82 66 92 20 M380 110 C340 104 318 66 308 20","class":"s"}],["path",{"d":"M20 110 C20 40 110 14 200 14 C290 14 380 40 380 110 C380 168 300 190 200 190 C100 190 20 168 20 110 Z","class":"al"}],["path",{"d":"M150 192H250V198H150Z","class":"a"}]],
    reef: [["path",{"d":"M0 0H400V200H0Z M116 100 A84 84 0 1 0 284 100 A84 84 0 1 0 116 100 Z M18 110 A42 42 0 1 0 102 110 A42 42 0 1 0 18 110 Z M298 110 A42 42 0 1 0 382 110 A42 42 0 1 0 298 110 Z","class":"p"}],["path",{"d":"M116 100 A84 84 0 1 0 284 100 A84 84 0 1 0 116 100 Z M18 110 A42 42 0 1 0 102 110 A42 42 0 1 0 18 110 Z M298 110 A42 42 0 1 0 382 110 A42 42 0 1 0 298 110 Z","class":"al"}],["circle",{"cx":200,"cy":8,"r":3,"class":"r"}],["circle",{"cx":200,"cy":192,"r":3,"class":"r"}],["circle",{"cx":60,"cy":60,"r":3,"class":"r"}],["circle",{"cx":340,"cy":60,"r":3,"class":"r"}]],
    order: [["path",{"d":"M0 0H400V200H0Z M30 160 L70 30 H330 L370 160 L330 186 H70 Z","class":"p"}],["path",{"d":"M22 164 L64 22 H336 L378 164 L334 194 H66 Z M200 4 V22","class":"al"}],["path",{"d":"M30 160 L70 30 H330 L370 160 L330 186 H70 Z","class":"e"}]],
    scrap: [["path",{"d":"M0 0H400V200H0Z M24 180 L40 38 L170 26 L250 34 L372 44 L360 186 Z","class":"p"}],["path",{"d":"M170 26 L182 186 M40 110 L170 100","class":"s"}],["path",{"d":"M24 180 L40 38 L170 26 L250 34 L372 44 L360 186 Z","class":"d"}],["path",{"d":"M296 150 L368 140 L376 196 L292 196 Z","class":"p"}],["circle",{"cx":302,"cy":156,"r":2.5,"class":"r"}],["circle",{"cx":362,"cy":148,"r":2.5,"class":"r"}],["circle",{"cx":368,"cy":190,"r":2.5,"class":"r"}],["circle",{"cx":300,"cy":190,"r":2.5,"class":"r"}]],
    plasteel: [["path",{"d":"M0 0H400V200H0Z M20 24 H130 V176 H20 Z M140 24 H260 V176 H140 Z M270 24 H380 V176 H270 Z","class":"p"}],["path",{"d":"M0 186H400V191H0Z","class":"a"}],["path",{"d":"M0 12H400 M200 0V24 M0 196H400","class":"sh"}],["path",{"d":"M20 24 H130 V176 H20 Z M140 24 H260 V176 H140 Z M270 24 H380 V176 H270 Z","class":"e"}]],
    armory: [["path",{"d":"M0 0H400V200H0Z M24 44 H376 V94 H24 Z M24 106 H376 V156 H24 Z","class":"p"}],["path",{"d":"M0 18 L12 4 L24 4 L12 18 Z M0 196 L12 182 L24 182 L12 196 Z M24 18 L36 4 L48 4 L36 18 Z M24 196 L36 182 L48 182 L36 196 Z M48 18 L60 4 L72 4 L60 18 Z M48 196 L60 182 L72 182 L60 196 Z M72 18 L84 4 L96 4 L84 18 Z M72 196 L84 182 L96 182 L84 196 Z M96 18 L108 4 L120 4 L108 18 Z M96 196 L108 182 L120 182 L108 196 Z M120 18 L132 4 L144 4 L132 18 Z M120 196 L132 182 L144 182 L132 196 Z M144 18 L156 4 L168 4 L156 18 Z M144 196 L156 182 L168 182 L156 196 Z M168 18 L180 4 L192 4 L180 18 Z M168 196 L180 182 L192 182 L180 196 Z M192 18 L204 4 L216 4 L204 18 Z M192 196 L204 182 L216 182 L204 196 Z M216 18 L228 4 L240 4 L228 18 Z M216 196 L228 182 L240 182 L228 196 Z M240 18 L252 4 L264 4 L252 18 Z M240 196 L252 182 L264 182 L252 196 Z M264 18 L276 4 L288 4 L276 18 Z M264 196 L276 182 L288 182 L276 196 Z M288 18 L300 4 L312 4 L300 18 Z M288 196 L300 182 L312 182 L300 196 Z M312 18 L324 4 L336 4 L324 18 Z M312 196 L324 182 L336 182 L324 196 Z M336 18 L348 4 L360 4 L348 18 Z M336 196 L348 182 L360 182 L348 196 Z M360 18 L372 4 L384 4 L372 18 Z M360 196 L372 182 L384 182 L372 196 Z M384 18 L396 4 L408 4 L396 18 Z M384 196 L396 182 L408 182 L396 196 Z","class":"a"}],["path",{"d":"M24 44 H376 V94 H24 Z M24 106 H376 V156 H24 Z","class":"e"}]],
    mining: [["path",{"d":"M0 0H400V200H0Z M24 22 H376 V178 H24 Z","class":"p"}],["path",{"d":"M112 22V178 M200 22V178 M288 22V178 M24 100H376","class":"s"}],["path",{"d":"M24 22 H376 V178 H24 Z","class":"e"}],["circle",{"cx":112,"cy":100,"r":4,"class":"r"}],["circle",{"cx":200,"cy":100,"r":4,"class":"r"}],["circle",{"cx":288,"cy":100,"r":4,"class":"r"}],["circle",{"cx":10,"cy":10,"r":3,"class":"r"}],["circle",{"cx":390,"cy":10,"r":3,"class":"r"}],["circle",{"cx":10,"cy":190,"r":3,"class":"r"}],["circle",{"cx":390,"cy":190,"r":3,"class":"r"}]],
    salvage: [["path",{"d":"M0 0H400V200H0Z M34 20 H366 Q374 20 374 28 V172 Q374 180 366 180 H34 Q26 180 26 172 V28 Q26 20 34 20 Z","class":"p"}],["path",{"d":"M250 20 L262 60 L248 88 L270 126 L258 180","class":"k"}],["path",{"d":"M238 60 L286 52 L288 64 L240 72 Z M240 120 L292 128 L290 140 L238 132 Z","class":"tp"}],["path",{"d":"M0 192H400V196H0Z","class":"a"}],["path",{"d":"M34 20 H366 Q374 20 374 28 V172 Q374 180 366 180 H34 Q26 180 26 172 V28 Q26 20 34 20 Z","class":"e"}]]
  };  var NS = "http://www.w3.org/2000/svg", drawn = null, last = null;
  var t = function (key, args) { return LotjI18n.t(key, args); };
  function $(id) { return document.getElementById(id); }
  function el(tag, cls, text) {
    var node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text !== undefined) node.textContent = text;
    return node;
  }
  // theme(hw): the console's canopy (the freighter's for an unknown one).
  function theme(hw) {
    var name = FRAMES[hw] ? hw : "freighter", svg = $("cp-frame");
    if (!svg || drawn === name) return;
    drawn = name;
    svg.textContent = "";
    FRAMES[name].forEach(function (shape) {
      var node = document.createElementNS(NS, shape[0]);
      Object.keys(shape[1]).forEach(function (key) { node.setAttribute(key, shape[1][key]); });
      svg.appendChild(node);
    });
  }
  // The canopy's height over its width: u, v share one angular scale.
  function ratio() {
    var c = $("cp-canopy"), w = c.clientWidth, h = c.clientHeight;
    return w && h ? h / w : 0.45;
  }
  function pad3(n) { return ("00" + n).slice(-3); }
  function signed(n) { return (n < 0 ? "−" : "+") + ("0" + Math.abs(n)).slice(-2); }
  // place(b, r): { x, y } in % of the canopy and whether it is an edge mark.
  // Edge marks keep 20% clear at the top and bottom: the HUD line sits there.
  function place(b, r) {
    if (b.inView && Math.abs(b.v) <= r) return { x: 50 + b.u * 50, y: 50 - b.v / r * 50, edge: false };
    var a = b.inView ? Math.atan2(b.v, b.u) : b.angle * Math.PI / 180;
    var c = Math.cos(a), s = Math.sin(a), k = Math.min(Math.abs(c) > 1e-6 ? 44 / Math.abs(c) : 99, Math.abs(s) > 1e-6 ? 30 / Math.abs(s) : 99);
    return { x: 50 + c * k, y: 50 - s * k, edge: true, angle: Math.round(a * 180 / Math.PI) };
  }
  function blip(b, index, r) {
    var at = place(b, r), cls = "cp-blip " + (b.category || "ship") + (b.target ? " target" : "") + (at.edge ? " edge" : "") + (at.x > 60 ? " flip" : "");
    var node = el("button", cls), mark = el("i", "", at.edge ? "➤" : "");
    node.type = "button";
    node.setAttribute("data-i", String(index + 1));
    node.style.left = at.x.toFixed(1) + "%";
    node.style.top = at.y.toFixed(1) + "%";
    if (at.edge) mark.style.setProperty("--a", -at.angle + "deg");
    node.appendChild(mark);
    node.appendChild(el("span", "", b.name + " " + (b.dist !== undefined ? b.dist : "")));
    node.setAttribute("data-tip", t(at.edge ? "cockpit.blip.edge" : "cockpit.blip.tip", { name: b.name }));
    node.addEventListener("click", function () { LotjUi.send("lock", { name: b.name }); });
    return node;
  }
  // render(c): the cockpit view (src/domain/cockpit.lua view), or false off the seat.
  function render(c) {
    var root = $("cockpit");
    last = c || null;
    root.hidden = !c;
    if (!c) return;
    root.setAttribute("data-space", c.space ? "true" : "false");
    $("cp-canopy").style.setProperty("--streak", String(c.streak || 0));
    var hdg = $("cp-hdg"), count = $("cp-count"), list = $("cp-blips"), r = ratio(), seen = 0;
    hdg.textContent = !c.space ? t("cockpit.docked.hdg")
      : (c.hdg ? t("cockpit.hdg", { yaw: pad3(c.hdg.yaw), pitch: signed(c.hdg.pitch) }) : t("cockpit.hdg.none"));
    hdg.setAttribute("data-tip", t("cockpit.source." + (c.source || "none")));
    list.textContent = "";
    c.blips.forEach(function (b, i) {
      if (b.inView) seen += 1;
      list.appendChild(blip(b, i, r));
    });
    count.textContent = c.hdg ? t("cockpit.contacts", { count: seen, total: c.blips.length }) : "";
  }
  // The canopy's menu (UI-09: the deck opens it with menuOn: right click, long
  // press, ContextMenu key): rare flight commands; on a contact, the commands
  // that name it ("cockpit:<id>:<n>", src/application/deck.lua cockpitMenu).
  // at: the event or long-press point (its target picks the contact), or null.
  function items(at) {
    if (!last) return [];
    var node = at && at.target, hit = node && node.closest ? node.closest(".cp-blip") : null;
    var index = hit ? hit.getAttribute("data-i") : null, b = index ? last.blips[Number(index) - 1] : null;
    var list = b ? last.contactMenu : last.menu, suffix = b ? ":" + index : "";
    if (!list.length) return [];
    var title = b ? b.name : t("cockpit.menu");
    return [{ type: "label", text: title }, { type: "separator" }].concat(list.map(function (item) {
      return { type: "item", id: "cockpit:" + item.id + suffix, text: item.label };
    }));
  }
  theme(document.documentElement.getAttribute("data-hw"));
  return { render: render, theme: theme, items: items, FRAMES: FRAMES };
})();
</script>]==]

return { markup = MARKUP, css = CSS, script = SCRIPT }
