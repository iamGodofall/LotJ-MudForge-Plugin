-- lotj-holocast.lua
-- COMMS-04: a broadcast as a holo projection. It comes down from an emitter
-- at the top of the deck for SHOW_MS, then shrinks into a projector chip in
-- a tray at the top, where it waits until the player dismisses it (✕). A
-- click on a chip projects it again. Several chips stack, newest first.
-- Not a window: the deck (src/adapters/ui/lotj-deck.lua) puts `css`,
-- `markup` and `script` in its full page (and the top part), and forwards
-- page messages to LotjHolocast.receive(message):
--   { event = "holocast", cast = { id, from, text, private } }  a new broadcast
--   { event = "holocasts", casts }   every kept chip, newest first (page reload)
-- A dismiss posts "uncast" { id }; Lua forgets the chip
-- (src/application/deck.lua). The line stays in the RP LOG and the Comms Hub.
-- Layers (deck scale): the tray is a bar (z 15), the projection a popover
-- (z 25), under modal windows (30). The tray sits below top+32, clear of
-- MudForge's settings gear (ui-shape-and-layer-rules 5). Inside the layer the
-- projection (z 20) is over the tray, and the tray hides while one shows
-- (.casting): live 2026-12-07, six chips covered a broadcast's text. The tray's
-- data-more counts the chips behind the newest (a phone shows that one, +N).
-- The projection has its own ✕ too: a phone's chip is only the icon.

local MARKUP = [==[
<div class="holocast" id="holocast" aria-live="polite"><div class="hc-tray" id="hc-tray" role="list"></div></div>
]==]

local CSS = [==[
.holocast{--hc:#7FD6E6;--hc-hi:#E6FBFF;--hc-lo:#2E7C8C;--hc-glow:#7FD6E666;position:absolute;inset:0;pointer-events:none;
  isolation:isolate;z-index:25;font:11px/15px "Share Tech Mono",Consolas,monospace}
.hc-tray{position:absolute;top:36px;left:50%;transform:translateX(-50%);z-index:15;display:flex;gap:6px;
  max-width:calc(100% - 140px);flex-wrap:wrap;justify-content:center}
.hc-chip{pointer-events:auto;position:relative;display:flex;align-items:center;gap:4px;height:22px;padding:0 4px 0 6px;
  border:1px solid var(--hc-lo);border-radius:11px;background:linear-gradient(#10262BEE,#081417EE);
  box-shadow:0 0 6px var(--hc-glow),inset 0 1px 0 #FFFFFF1F;color:var(--hc);animation:hc-pop .3s ease-out}
.hc-chip .hc-emit{all:unset;cursor:pointer;display:flex;align-items:center;gap:5px;max-width:150px}
.hc-chip .hc-emit:focus-visible,.hc-chip .hc-x:focus-visible{outline:1px solid var(--hc-hi);outline-offset:2px}
/* The projector: a disc with a small light cone above it. */
.hc-icon{position:relative;width:14px;height:14px;flex:none}
.hc-icon::before{content:"";position:absolute;left:1px;right:1px;bottom:1px;height:4px;border-radius:50%;
  background:radial-gradient(var(--hc-hi),var(--hc) 45%,var(--hc-lo));box-shadow:0 0 4px var(--hc)}
.hc-icon::after{content:"";position:absolute;left:2px;right:2px;top:0;bottom:4px;opacity:.75;
  background:linear-gradient(to top,var(--hc),transparent);clip-path:polygon(40% 100%,60% 100%,100% 0,0 0);animation:hc-flicker 2.4s infinite}
/* A long source fades out; the chip's hover has it whole. */
.hc-chip .hc-from{white-space:nowrap;overflow:hidden;-webkit-mask-image:linear-gradient(to right,#000 85%,transparent);mask-image:linear-gradient(to right,#000 85%,transparent);text-transform:uppercase;font-size:10px;letter-spacing:.04em}
.hc-chip .hc-x{all:unset;cursor:pointer;width:16px;height:16px;border-radius:8px;text-align:center;line-height:16px;color:var(--hc-lo)}
.hc-chip .hc-x:hover{color:var(--hc-hi);background:#7FD6E61F}
.hc-chip.private{border-style:dashed}
/* The projection: a beam from the emitter at the top, then the figure. */
.casting .hc-tray{visibility:hidden}
.hc-cast{pointer-events:auto;position:absolute;z-index:20;top:0;left:50%;width:min(460px,86%);transform:translateX(-50%);
  display:flex;flex-direction:column;align-items:center;cursor:pointer;animation:hc-in .45s ease-out both}
.hc-cast .hc-beam{width:100%;height:46px;background:linear-gradient(to bottom,#7FD6E6AA,#7FD6E61A);
  clip-path:polygon(46% 0,54% 0,100% 100%,0 100%);filter:blur(.4px)}
.hc-cast .hc-body{position:relative;width:100%;box-sizing:border-box;padding:10px 14px 12px;border:1px solid #7FD6E688;
  border-radius:6px;color:var(--hc);text-shadow:0 0 6px var(--hc-glow);
  background:repeating-linear-gradient(to bottom,#7FD6E614 0 1px,transparent 1px 3px),linear-gradient(#0B242ACC,#061215DD);
  box-shadow:0 0 18px #7FD6E640,inset 0 0 22px #7FD6E626;animation:hc-flicker 3.2s infinite}
.hc-cast .hc-head{display:flex;justify-content:space-between;gap:8px;font-size:10px;letter-spacing:.08em;color:var(--hc-hi);
  text-transform:uppercase;border-bottom:1px solid #7FD6E644;padding-bottom:4px;margin-bottom:6px}
.hc-cast .hc-private{color:#E5674E;text-shadow:none}
.hc-cast .hc-x{all:unset;cursor:pointer;margin-left:auto;width:18px;height:18px;line-height:18px;text-align:center;border-radius:9px;color:var(--hc)}
.hc-cast .hc-x:hover,.hc-cast .hc-x:focus-visible{color:var(--hc-hi);background:#7FD6E61F}
.hc-cast .hc-text{white-space:pre-wrap;word-break:break-word;max-height:9em;overflow:hidden}
.hc-cast.out{animation:hc-out .4s ease-in both}
@keyframes hc-in{from{opacity:0;transform:translate(-50%,-30%) scaleY(.2)}to{opacity:1;transform:translate(-50%,0) scaleY(1)}}
@keyframes hc-out{to{opacity:0;transform:translate(-50%,-10%) scale(.08)}}
@keyframes hc-pop{from{opacity:0;transform:scale(.4)}to{opacity:1;transform:scale(1)}}
@keyframes hc-flicker{0%,100%{opacity:1}47%{opacity:.86}50%{opacity:.97}53%{opacity:.8}}
@media (prefers-reduced-motion:reduce){.hc-cast,.hc-cast .hc-body,.hc-chip,.hc-icon::after{animation:none}}
]==]

local SCRIPT = [==[<script>
var LotjHolocast = (function () {
  var SHOW_MS = 7000, OUT_MS = 400;
  var root = document.getElementById("holocast"), tray = document.getElementById("hc-tray");
  var t = function (key, vars) { return LotjI18n.t(key, vars); };
  var chips = {}, current = null;
  function el(tag, cls, text) {
    var node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text !== undefined) node.textContent = text;
    return node;
  }
  function later(fn, ms) { if (typeof setTimeout === "function") setTimeout(fn, ms); }
  function label(cast) { return cast.from || t("holo.cast.unknown"); }
  // The chip: the projector icon and the source; click to project again, ✕ to dismiss.
  function chip(cast) {
    if (chips[cast.id]) return chips[cast.id];
    var node = el("div", "hc-chip" + (cast.private ? " private" : ""));
    node.setAttribute("role", "listitem");
    node.setAttribute("data-cast", cast.id);
    var emit = el("button", "hc-emit");
    emit.type = "button";
    emit.setAttribute("title", label(cast) + ": " + cast.text);
    emit.setAttribute("aria-label", t("holo.cast.replay", { from: label(cast) }));
    emit.appendChild(el("span", "hc-icon"));
    emit.appendChild(el("span", "hc-from", label(cast)));
    emit.addEventListener("click", function () { project(cast); });
    var close = el("button", "hc-x", "✕");
    close.type = "button";
    close.setAttribute("title", t("holo.cast.dismiss"));
    close.setAttribute("aria-label", t("holo.cast.dismiss"));
    close.addEventListener("click", function () { dismiss(cast.id); });
    node.appendChild(emit);
    node.appendChild(close);
    chips[cast.id] = node;
    return node;
  }
  // data-hc on the page: how many chips wait (a phone's top bar makes room for the icon).
  function count() {
    tray.setAttribute("data-more", String(Math.max(0, tray.children.length - 1)));
    document.documentElement.setAttribute("data-hc", String(tray.children.length));
  }
  function casting(on) { root.classList[on ? "add" : "remove"]("casting"); }
  function dock(cast) {
    var node = chip(cast);
    if (!node.parentNode) tray.insertBefore(node, tray.children[0] || null);
    count();
  }
  function dismiss(id) {
    var node = chips[id];
    if (node) { node.remove(); delete chips[id]; }
    // done: the ✕'s click bubbles up to the projection, which must not dock it again.
    if (current && current.cast.id === id) { current.done = true; current.node.remove(); current = null; casting(false); }
    count();
    mudforge.send("uncast", { id: id });
  }
  // minimise(): the projection shrinks away and its chip joins the tray.
  function minimise(shown) {
    if (!shown || shown.done) return;
    shown.done = true;
    if (current === shown) { current = null; casting(false); }
    shown.node.classList.add("out");
    if (typeof setTimeout === "function") later(function () { shown.node.remove(); }, OUT_MS);
    else shown.node.remove();
    dock(shown.cast);
  }
  // project(cast): the figure comes down from the emitter; a newer one sends
  // the one on screen to the tray at once.
  function project(cast) {
    if (current) minimise(current);
    var node = el("div", "hc-cast");
    node.setAttribute("role", "status");
    var body = el("div", "hc-body"), head = el("div", "hc-head");
    head.appendChild(el("span", "hc-title", t("holo.cast.title", { from: label(cast) })));
    if (cast.private) head.appendChild(el("span", "hc-private", t("holo.cast.private")));
    var close = el("button", "hc-x", "✕");
    close.type = "button";
    close.setAttribute("title", t("holo.cast.dismiss"));
    close.setAttribute("aria-label", t("holo.cast.dismiss"));
    close.addEventListener("click", function () { dismiss(cast.id); });
    head.appendChild(close);
    body.appendChild(head);
    body.appendChild(el("div", "hc-text", cast.text));
    node.appendChild(el("div", "hc-beam"));
    node.appendChild(body);
    var shown = { cast: cast, node: node, done: false };
    node.addEventListener("click", function () { minimise(shown); });
    root.appendChild(node);
    current = shown;
    casting(true);
    later(function () { minimise(shown); }, SHOW_MS);
    return shown;
  }
  function list(value) {
    if (!value || typeof value !== "object") return [];
    var items = Array.isArray(value) ? value
      : Object.keys(value).map(Number).sort(function (a, b) { return a - b; }).map(function (key) { return value[key]; });
    return items.filter(function (item) { return item && typeof item === "object"; });
  }
  function receive(message) {
    if (!message) return false;
    if (message.event === "holocast") {
      if (message.cast && typeof message.cast === "object") project(message.cast);
    } else if (message.event === "holocasts") {
      // A reload: every kept chip again, newest first, no projection.
      tray.textContent = "";
      chips = {};
      list(message.casts).forEach(function (cast) { tray.appendChild(chip(cast)); });
      count();
    } else return false;
    return true;
  }
  return { receive: receive, SHOW_MS: SHOW_MS, chips: function () { return Object.keys(chips).map(Number); } };
})();
</script>]==]

return { css = CSS, markup = MARKUP, script = SCRIPT }
