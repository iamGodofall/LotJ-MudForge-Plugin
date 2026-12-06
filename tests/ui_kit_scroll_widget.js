// LotjScroll (UI kit): every [data-scroll] box gets our own scrollbar from
// OverlayScrollbars instead of the browser's. The box stays the scroller (its
// id, children and scrollTop) inside a host that takes its classes. Track
// clicks glide (the library's ClickScrollPlugin) and the wheel glides (Lenis,
// UI-08).
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const KIT = "src/adapters/ui/lotj-ui-kit.lua";
const BASE = "https://cdn.jsdelivr.net/npm/overlayscrollbars@2.17.1/";
const GLIDE = "https://cdn.jsdelivr.net/npm/lenis@1.3.30/+esm";
const CLICK = { name: "ClickScrollPlugin" };

function page(markup) {
  const env = sandbox(markup);
  env.imports = [];
  env.made = [];
  env.observed = [];
  env.events = {};
  env.display = new Map();
  env.position = new Map();
  env.getComputedStyle = el => ({ display: env.display.get(el) || "block", position: env.position.get(el) || "static" });
  env.addEventListener = (type, fn) => { env.events[type] = fn; };
  env.MutationObserver = class {
    constructor(fn) { env.mutated = fn; }
    observe(target, options) { env.observed.push([target, options]); }
  };
  return env;
}
// library(env): fake imports; the returned load("bars" | "wheel" | nothing)
// answers one or both. Lenis instances record their options and scrollTo calls.
function library(env) {
  const waiting = {};
  env.plugins = [];
  env.glides = [];
  env.LotjImport = url => { env.imports.push(url); return new Promise(r => { waiting[url] = r; }); };
  const OverlayScrollbars = (target, options) => { env.made.push([target, options]); return {}; };
  OverlayScrollbars.plugin = plugin => { env.plugins.push(plugin); };
  class Lenis {
    constructor(options) { this.options = options; this.to = []; env.glides.push(this); }
    scrollTo(top) { this.to.push(top); }
  }
  return which => {
    if (which !== "wheel") waiting[BASE + "+esm"]({ OverlayScrollbars, ClickScrollPlugin: CLICK });
    if (which !== "bars") waiting[GLIDE]({ default: Lenis });
  };
}
const flush = () => new Promise(r => setImmediate(r));

(async () => {
  // A page with scrolling boxes loads the library and its stylesheet.
  const env = page('<div class="screen box" id="a" data-scroll><p id="p"></p></div>'
    + '<div class="list" id="b" data-scroll="xy" hidden></div>');
  const loaded = library(env);
  widgetScript.run(KIT, env);
  const { document } = env;
  const a = document.getElementById("a"), b = document.getElementById("b");
  const link = document.head.children[0];
  assert.equal(link.rel, "stylesheet");
  assert.equal(link.href, BASE + "styles/overlayscrollbars.min.css");
  assert.deepEqual(env.imports, [BASE + "+esm", GLIDE]);
  a.scrollTop = 40;
  // Nothing changes until both the module and the stylesheet are in.
  loaded("bars");
  await flush();
  assert.equal(a.parentNode, document.body, "the module alone does not wrap");
  link.onload();
  const hostA = a.parentNode, hostB = b.parentNode;
  assert.notEqual(hostA, document.body);
  assert.equal(hostA.parentNode, document.body, "the host takes the box's place");
  assert.equal(hostA.className, "screen box lotj-scroll", "the host takes the box's classes");
  assert.ok(a.classList.contains("lotj-scroll-vp"));
  assert.equal(a.id, "a", "the box keeps its id");
  assert.equal(a.children[0].id, "p", "and its children");
  assert.equal(a.scrollTop, 40, "and its scroll position");
  assert.equal(hostA.hidden, false);
  assert.equal(hostB.hidden, true, "a hidden box hides its host");
  assert.equal(env.made.length, 2);
  assert.equal(env.made[0][0].target, hostA);
  assert.equal(env.made[0][0].elements.viewport, a);
  assert.deepEqual(JSON.parse(JSON.stringify(env.made[0][1])), {
    overflow: { x: "hidden", y: "scroll" },
    scrollbars: { theme: "os-theme-lotj", autoHide: "leave", autoHideDelay: 700, clickScroll: true },
  });
  assert.deepEqual(JSON.parse(JSON.stringify(env.made[1][1].overflow)), { x: "scroll", y: "scroll" }, 'data-scroll="xy" scrolls both ways');
  assert.deepEqual(env.plugins, [CLICK], "track clicks glide: the library's own ClickScrollPlugin is on");
  console.log("PASS: a [data-scroll] box becomes the viewport of a host with its classes");

  // The wheel glides (Lenis) in every box that scrolls up and down; the box
  // stays the scroller, so a log that writes scrollTop still sticks to the bottom.
  assert.equal(env.glides.length, 0, "no wheel glide before Lenis is in");
  loaded("wheel");
  await flush();
  assert.equal(env.glides.length, 2);
  const glide = env.glides[0].options;
  assert.equal(glide.wrapper, a);
  assert.equal(glide.content, a);
  assert.equal(glide.eventsTarget, a);
  assert.equal(glide.autoRaf, true, "Lenis runs its own frames and idles when still");
  assert.equal(glide.naiveDimensions, true, "the bottom is read live, so new log lines are reachable");
  assert.ok(glide.lerp > 0 && glide.lerp < 1);
  assert.equal(env.glides[1].options.wrapper, b);
  // Lenis marks the scroller with lenis-* classes; the host does not take them.
  a.className = "screen box lotj-scroll-vp lenis lenis-smooth lenis-scrolling";
  env.mutated();
  assert.equal(hostA.className, "screen box lotj-scroll");
  a.className = "screen box lotj-scroll-vp";
  // LotjScroll.to: a smooth programmatic jump.
  env.LotjScroll.to(a, 120);
  assert.deepEqual(env.glides[0].to, [120]);
  const plainBox = env.document.createElement("div");
  plainBox.scrollTo = options => { plainBox.went = options; };
  env.LotjScroll.to(plainBox, 30);
  assert.deepEqual(JSON.parse(JSON.stringify(plainBox.went)), { top: 30, behavior: "smooth" }, "a box without Lenis scrolls smoothly too");
  const bareBox = env.document.createElement("div");
  env.LotjScroll.to(bareBox, 7);
  assert.equal(bareBox.scrollTop, 7, "and an old engine just jumps");
  console.log("PASS: the wheel and programmatic jumps glide; the host ignores Lenis's classes");

  // The host follows the box's classes, hidden flag and display.
  const [target, options] = env.observed[0];
  assert.equal(target, document.body);
  assert.deepEqual(JSON.parse(JSON.stringify(options)), { attributes: true, subtree: true });
  a.classList.add("dark");
  b.hidden = false;
  env.mutated();
  assert.equal(hostA.className, "screen box dark lotj-scroll");
  assert.equal(hostB.hidden, false);
  let writes = 0;
  const plain = Object.getOwnPropertyDescriptor(Object.getPrototypeOf(hostA), "className");
  Object.defineProperty(hostA, "className", { get: () => plain.get.call(hostA), set: v => { writes++; plain.set.call(hostA, v); } });
  env.mutated();
  assert.equal(writes, 0, "an unchanged class is not written again (no mutation loop)");
  env.display.set(a, "none");
  env.events.resize();
  assert.equal(hostA.hidden, true, "a box its own CSS hides (display:none) hides the host");
  env.LotjScroll.bind();
  assert.equal(env.made.length, 2, "a box is wrapped once");
  console.log("PASS: the host follows the box's class, hidden and display");

  // A floating box (a dropdown menu) keeps floating: the library's own
  // [data-overlayscrollbars]{position:relative} loads after the page's CSS and
  // would put the host back in the flow (live: the theme menu stretched the top bar).
  const menuPage = page('<div class="theme-menu" id="m" data-scroll hidden></div><div id="f" data-scroll></div>'
    + '<div id="x" data-scroll="x"></div>');
  const menuLoaded = library(menuPage);
  widgetScript.run(KIT, menuPage);
  menuPage.position.set(menuPage.document.getElementById("m"), "absolute");
  menuLoaded("wheel");
  await flush();
  assert.equal(menuPage.glides.length, 0, "Lenis waits for the boxes");
  menuLoaded("bars");
  await flush();
  menuPage.document.head.children[0].onload();
  const menuHost = menuPage.document.getElementById("m").parentNode;
  assert.equal(menuHost.className, "theme-menu lotj-scroll");
  assert.deepEqual(menuHost.style.props, { position: "absolute" }, "the host keeps the box's position");
  assert.equal(menuHost.style.priority, "important");
  assert.deepEqual(menuPage.document.getElementById("f").parentNode.style.props, {}, "a box in the flow sets nothing");
  assert.deepEqual(menuPage.glides.map(g => g.options.wrapper.id), ["m", "f"], "a box that only scrolls sideways keeps the native wheel");
  console.log("PASS: a floating box's host keeps its position over the library's relative");

  // UI-17 (live 2026-12-06): a box that only scrolls sideways (the skills row)
  // turns an up/down wheel into a sideways scroll; a sideways wheel (a trackpad)
  // and a finger stay native; a box with nothing hidden lets the page scroll.
  const row = menuPage.document.getElementById("x");
  assert.deepEqual(JSON.parse(JSON.stringify(menuPage.made[2][1].overflow)), { x: "scroll", y: "hidden" });
  row.scrollWidth = 900; row.clientWidth = 300; row.scrollLeft = 0;
  const down = row.dispatch("wheel", { deltaY: 80, deltaX: 0 });
  assert.equal(row.scrollLeft, 80, "the wheel scrolls the row sideways");
  assert.equal(down.prevented, true, "and the page does not scroll under it");
  const side = row.dispatch("wheel", { deltaY: 2, deltaX: 40 });
  assert.equal(row.scrollLeft, 80, "a sideways wheel is the browser's own");
  assert.notEqual(side.prevented, true);
  row.scrollLeft = 600;
  const end = row.dispatch("wheel", { deltaY: 80, deltaX: 0 });
  assert.equal(row.scrollLeft, 600, "at the end of the row");
  assert.notEqual(end.prevented, true, "the page scrolls on");
  row.scrollWidth = 300;
  row.scrollLeft = 0;
  assert.notEqual(row.dispatch("wheel", { deltaY: 80, deltaX: 0 }).prevented, true, "nothing hidden: the page scrolls");
  console.log("PASS: a sideways-only box takes the up/down wheel");

  // A page without scrolling boxes loads nothing.
  const bare = page('<div id="c"></div>');
  library(bare);
  widgetScript.run(KIT, bare);
  assert.deepEqual(bare.imports, []);
  assert.equal(bare.document.head.children.length, 0);
  bare.LotjScroll.bind();
  console.log("PASS: a page without [data-scroll] loads no library");

  // Offline: the import fails and the boxes keep the browser's bar.
  const offline = page('<div id="d" data-scroll></div>');
  widgetScript.run(KIT, offline);
  offline.document.head.children[0].onload();
  await flush();
  assert.equal(offline.document.getElementById("d").parentNode, offline.document.body);
  console.log("PASS: without the library the box stays as it is");
})().catch(error => { console.error(error); process.exitCode = 1; });
