// LotjScroll (UI kit): every [data-scroll] box gets our own scrollbar from
// OverlayScrollbars instead of the browser's. The box stays the scroller (its
// id, children and scrollTop) inside a host that takes its classes.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const KIT = "src/adapters/ui/lotj-ui-kit.lua";
const BASE = "https://cdn.jsdelivr.net/npm/overlayscrollbars@2.17.1/";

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
function library(env) {
  let resolve;
  env.LotjImport = url => { env.imports.push(url); return new Promise(r => { resolve = r; }); };
  return () => resolve({ OverlayScrollbars: (target, options) => { env.made.push([target, options]); return {}; } });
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
  assert.deepEqual(env.imports, [BASE + "+esm"]);
  a.scrollTop = 40;
  // Nothing changes until both the module and the stylesheet are in.
  loaded();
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
  console.log("PASS: a [data-scroll] box becomes the viewport of a host with its classes");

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
  const menuPage = page('<div class="theme-menu" id="m" data-scroll hidden></div><div id="f" data-scroll></div>');
  const menuLoaded = library(menuPage);
  widgetScript.run(KIT, menuPage);
  menuPage.position.set(menuPage.document.getElementById("m"), "absolute");
  menuLoaded();
  await flush();
  menuPage.document.head.children[0].onload();
  const menuHost = menuPage.document.getElementById("m").parentNode;
  assert.equal(menuHost.className, "theme-menu lotj-scroll");
  assert.deepEqual(menuHost.style.props, { position: "absolute" }, "the host keeps the box's position");
  assert.equal(menuHost.style.priority, "important");
  assert.deepEqual(menuPage.document.getElementById("f").parentNode.style.props, {}, "a box in the flow sets nothing");
  console.log("PASS: a floating box's host keeps its position over the library's relative");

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
