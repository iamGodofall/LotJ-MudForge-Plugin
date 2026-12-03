// lotj-graphics.lua: the libraries (three.js, simplex-noise, fitty) are loaded
// through window.LotjImport here, with recording fakes; the real ones come
// from jsDelivr in the client.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const FILE = "src/adapters/ui/lotj-graphics.lua";

// ---- A small three.js stand-in that records what the map builds. ----------
class Vector3 {
  constructor(x = 0, y = 0, z = 0) { this.x = x; this.y = y; this.z = z; }
  set(x, y, z) { this.x = x; this.y = y; this.z = z; return this; }
  copy(v) { return this.set(v.x, v.y, v.z); }
  clone() { return new Vector3(this.x, this.y, this.z); }
  add(v) { return this.set(this.x + v.x, this.y + v.y, this.z + v.z); }
  sub(v) { return this.set(this.x - v.x, this.y - v.y, this.z - v.z); }
  multiplyScalar(k) { return this.set(this.x * k, this.y * k, this.z * k); }
  distanceTo(v) { return Math.hypot(this.x - v.x, this.y - v.y, this.z - v.z); }
  applyAxisAngle(axis, a) {
    const c = Math.cos(a), s = Math.sin(a);
    return this.set(this.x * c + this.z * s, this.y, -this.x * s + this.z * c);
  }
}
class Disposable { constructor(o) { this.o = o; this.disposed = false; } dispose() { this.disposed = true; } }
class Material extends Disposable {
  constructor(o) { super(o); this.color = { k: 1, multiplyScalar(k) { this.k *= k; } }; }
}
class Object3D {
  constructor(geometry, material) { this.geometry = geometry; this.material = material; this.position = new Vector3(); this.rotation = {}; this.children = []; this.userData = {}; }
  add(o) { this.children.push(o); }
  remove(o) { this.children = this.children.filter(c => c !== o); }
  traverse(fn) { fn(this); this.children.forEach(c => c.traverse ? c.traverse(fn) : fn(c)); }
}
class Line extends Object3D { computeLineDistances() { this.dashed = true; } }
const log = { renders: 0, hits: [], controls: null };
function fakeThree(env) {
  const dom = () => env.document.createElement("div");
  return {
    Vector3, Vector2: class { constructor(x, y) { this.x = x; this.y = y; } },
    MOUSE: { PAN: "pan", DOLLY: "dolly", ROTATE: "rotate" }, TOUCH: { PAN: "pan", DOLLY_ROTATE: "dolly-rotate" },
    WebGLRenderer: class { constructor() { this.domElement = dom(); } setPixelRatio(r) { this.ratio = r; } setSize(w, h) { this.size = [w, h]; } render() { log.renders++; } },
    Scene: class extends Object3D { constructor() { super(); log.scene = this; } }, Group: Object3D, Mesh: Object3D, LineSegments: Object3D, Line,
    AmbientLight: Object3D, DirectionalLight: Object3D,
    PerspectiveCamera: class { constructor() { this.position = new Vector3(); } updateProjectionMatrix() { this.updated = true; } },
    BoxGeometry: Disposable, EdgesGeometry: Disposable,
    BufferGeometry: class extends Disposable { setFromPoints(p) { this.points = p; return this; } },
    MeshStandardMaterial: Material, LineBasicMaterial: Material, LineDashedMaterial: Material,
    Raycaster: class { setFromCamera(at) { this.at = at; } intersectObjects(list) { log.hits.push(this.at); return log.miss ? [] : [{ object: list[0] }]; } },
  };
}
function fakeOrbit() {
  return { OrbitControls: class {
    constructor(camera, el) { this.camera = camera; this.el = el; this.target = new Vector3(); this.listeners = {}; log.controls = this; }
    addEventListener(type, fn) { this.listeners[type] = fn; }
    update() { if (this.listeners.change) this.listeners.change(); }
  } };
}
function fakeLabels(env) {
  return {
    CSS2DRenderer: class { constructor() { this.domElement = env.document.createElement("div"); } setSize(w, h) { this.size = [w, h]; } render() {} },
    CSS2DObject: class extends Object3D { constructor(el) { super(); this.element = el; } },
  };
}

function load(env, failing) {
  env.window = env;
  env.Promise = Promise;
  env.LotjImport = url => {
    env.imported = (env.imported || []).concat(url);
    if (failing && failing.test(url)) return Promise.reject(new Error("offline"));
    if (/three@[\d.]+\/\+esm/.test(url)) return Promise.resolve(fakeThree(env));
    if (/OrbitControls/.test(url)) return Promise.resolve(fakeOrbit());
    if (/CSS2DRenderer/.test(url)) return Promise.resolve(fakeLabels(env));
    if (/simplex-noise/.test(url)) return Promise.resolve({ createNoise2D: random => { env.seed = random(); return (x, y) => Math.sin(x * 12.9898 + y * 78.233); } });
    return Promise.resolve({ default: Object.assign((el, options) => {
      const f = { element: el, options, unsubscribed: false, unsubscribe() { this.unsubscribed = true; } };
      env.fits = (env.fits || []).concat(f);
      return f;
    }, { fitAll() { env.fitAll = (env.fitAll || 0) + 1; } }) });
  };
  widgetScript.run(FILE, env);
  return env.LotjGfx;
}
const tick = () => new Promise(resolve => setTimeout(resolve, 0));

(async () => {
  // ---- Materials. -----------------------------------------------------------
  const env = sandbox('<div id="deck" data-hw="salvage"><div id="stage"></div></div>');
  const gfx = load(env);
  assert.ok(Object.keys(gfx.recipes).length >= 18, "a recipe for every console");
  for (const [hw, recipe] of Object.entries(gfx.recipes)) {
    const px = gfx.paint(recipe, 6, 4, (x, y) => Math.sin(x * 0.7 + y * 1.3), 2);
    assert.equal(px.length, 6 * 4 * 4, hw + ": RGBA pixels");
    assert.ok(px.some(v => v > 0), hw + ": paints something");
  }
  const sheet = (hw) => Array.from(gfx.paint(gfx.recipes[hw], 8, 8, (x, y) => Math.sin(x * 0.31 + y * 0.17) * Math.cos(y * 0.05 - x * 0.02), 2)).join();
  assert.notEqual(sheet("salvage"), sheet("senate"), "two consoles, two materials");
  assert.equal(Array.from(gfx.paint([], 2, 2, () => 0, 1)).join(), "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0", "no layers: clear");
  const canvas = { getContext: () => ({ createImageData: (w, h) => ({ data: new Uint8ClampedArray(w * h * 4) }), putImageData(img) { canvas.img = img; } }),
    toDataURL: type => "data:" + type + ";x" };
  env.document.createElement = tag => (tag === "canvas" ? canvas : { tagName: tag });
  env.innerWidth = 200; env.innerHeight = 100;
  const root = env.document.getElementById("deck");
  assert.equal(await gfx.skin(root, "salvage"), "data:image/png;x");
  assert.equal(root.style.props["--tx"], 'url("data:image/png;x")', "the sheet becomes --tx");
  assert.deepEqual([canvas.width, canvas.height], [100, 50], "painted at half the window's size");
  assert.ok(env.seed >= 0 && env.seed < 1, "a seeded noise");
  assert.equal(gfx.material("salvage"), gfx.material("salvage"), "one painting per console and size");
  root.setAttribute("data-hw", "senate");
  delete env.innerWidth; delete env.innerHeight;
  await gfx.skin(root, "nonsuch");
  assert.equal(root.style.props["--tx"], 'url("data:image/png;x")', "a late sheet for another console is not applied");
  console.log("PASS: every console paints its own material, sized to the window, never tiled");

  // ---- Labels that fit. -----------------------------------------------------
  const label = (connected, key) => ({ isConnected: connected, parentNode: key, attrs: {}, getAttribute(n) { return this.attrs[n]; }, setAttribute(n, v) { this.attrs[n] = v; } });
  const tight = { scrollWidth: 80, clientWidth: 60 }, roomy = { scrollWidth: 40, clientWidth: 60 };
  const a = label(true, tight), b = label(true, tight), c = label(true, roomy), d = label(true, null);
  const page = { querySelectorAll: sel => (sel === ".dk .lbl" ? [a, b, c, d] : []) };
  assert.equal(await gfx.fit(page), 2, "only labels wider than their keys are fitted");
  assert.equal(c.attrs["data-fit"], undefined, "a key that grows with its words keeps its label size");
  assert.deepEqual(JSON.parse(JSON.stringify(env.fits[0].options)), { minSize: 6, maxSize: 11, multiLine: false });
  b.isConnected = false;
  assert.equal(await gfx.fit(page), 1, "a label already fitted is not fitted twice; a removed one lets go");
  assert.ok(env.fits[1].unsubscribed && env.fitAll === 2);
  console.log("PASS: key labels shrink to fit their keys");

  // ---- The holo map. --------------------------------------------------------
  const map = sandbox('<div id="stage"></div>');
  const g = load(map);
  const stage = map.document.getElementById("stage");
  const walked = [];
  const colours = () => ({ room: "#0E4560", edge: "#6FD8FF", here: "#FFB22E", hereEdge: "#FFFFFF", line: "#4FB8E8", plate: "#6FD8FF", trail: "#D4F6FF" });
  map.devicePixelRatio = 2;
  map.ResizeObserver = class { constructor(fn) { map.resized = fn; } observe(el) { this.el = el; } };
  const holo = g.holo(stage, { colors: colours, onWalk: v => walked.push(v), onFail() { throw new Error("must not fail"); } });
  const layout = {
    gap: 30,
    floors: [{ z: 0, far: false, x1: 0, x2: 1, y1: 0, y2: 0 }, { z: 1, far: true, x1: 0, x2: 0, y1: 0, y2: 0 }],
    corridors: [{ a: { gx: 0, gy: 0, z: 0 }, b: { gx: 1, gy: 0, z: 0 }, far: false }, { a: { gx: 0, gy: 0, z: 1 }, b: { gx: 0, gy: 1, z: 1 }, far: true }],
    lifts: [{ a: { gx: 0, gy: 0, z: 0 }, b: { gx: 0, gy: 0, z: 1 }, far: false }, { a: { gx: 1, gy: 0, z: 0 }, b: { gx: 1, gy: 0, z: 1 }, far: true }],
    rooms: [{ gx: 0, gy: 0, z: 0, num: 1, name: "Bay", here: true, far: false, up: true, down: false },
      { gx: 0, gy: 0, z: 1, num: 4, name: "Loft", here: false, far: true, up: false, down: true }],
    trail: [{ a: { gx: 1, gy: 0, z: 0 }, b: { gx: 0, gy: 0, z: 0 }, age: 1 }, { a: { gx: 0, gy: 0, z: 0 }, b: { gx: 1, gy: 0, z: 0 }, age: 9 }],
  };
  holo.draw(layout);
  holo.home({ gx: 0, gy: 0, z: 0 }, 30);
  holo.zoom(0.5); holo.turn(1);
  assert.equal(holo.ready, false, "until three.js arrives, the map waits");
  await tick(); await tick();
  assert.equal(holo.ready, true);
  assert.equal(stage.children.length, 2, "a WebGL canvas and the label layer");
  assert.equal(stage.children[0].className, "holo-gl");
  const hit = stage.children[1];
  assert.equal(hit.className, "holo-hit");
  const controls = log.controls;
  assert.equal(controls.el, hit, "OrbitControls listen on the label layer");
  assert.deepEqual(JSON.parse(JSON.stringify(controls.mouseButtons)), { LEFT: "pan", MIDDLE: "dolly", RIGHT: "rotate" }, "drag pans, right-drag turns");
  assert.equal(controls.screenSpacePanning, false, "panning slides along the floors");
  assert.deepEqual([controls.target.x, controls.target.y, controls.target.z], [0, 0, 0], "home: the target is your room");
  assert.deepEqual([controls.camera.position.x, controls.camera.position.y, controls.camera.position.z], [48, 62, 48], "turned 45°, tilted, close in");
  const drawn = () => log.scene.children[log.scene.children.length - 1];
  const first = drawn();
  const items = first.children;
  const boxes = items.filter(o => o.userData.vnum);
  assert.deepEqual(boxes.map(o => o.userData.vnum), [1, 4], "one box per room");
  assert.ok(boxes[0].geometry instanceof Disposable && boxes[0].material.o.emissiveIntensity === 0.45, "your room glows");
  assert.equal(boxes[0].material.o.color, "#FFB22E");
  assert.equal(boxes[0].material.o.transparent, undefined, "rooms are opaque: no wall shows through");
  assert.equal(boxes[1].material.color.k, 0.45, "a room on another floor is darker, still solid");
  assert.deepEqual([boxes[1].position.x, boxes[1].position.y, boxes[1].position.z], [0, 30 + 2.1, 0], "a floor stands gap units up");
  const tags = items.filter(o => o.element).map(o => o.element.textContent);
  assert.deepEqual(tags, ["DECK 0", "DECK +1", "▲", "▼"], "deck labels and stairs");
  const dashed = items.filter(o => o.dashed);
  assert.equal(dashed.length, 4, "lifts and the trail are dashed lines");
  assert.deepEqual(dashed.slice(2).map(o => o.material.o.opacity), [0.9, 0.25], "the trail fades with age");
  const bars = items.filter(o => o.rotation.y !== undefined);
  assert.equal(bars.length, 2, "corridors are bars between rooms");
  assert.equal(bars[1].material.o.opacity, 0.35, "a corridor on another floor is faint");
  holo.draw(Object.assign({}, layout, { floors: [{ z: -1, far: false, x1: 0, x2: 0, y1: 0, y2: 0 }] }));
  assert.ok(!log.scene.children.includes(first), "a redraw replaces the old map");
  assert.ok(boxes[0].geometry.disposed && boxes[0].material.disposed, "and frees its geometry");
  assert.ok(items.filter(o => o.element).every(o => o.element.parent === null), "and its labels");
  assert.equal(drawn().children.find(o => o.element).element.textContent, "DECK -1");
  console.log("PASS: the holo map loads three.js, homes on your room and draws closed boxes");

  // Zoom and turn keep the target and move the camera.
  const before = controls.camera.position.clone();
  holo.zoom(0.5);
  assert.deepEqual([controls.camera.position.x, controls.camera.position.y], [before.x * 0.5, before.y * 0.5], "+ halves the distance");
  holo.turn(Math.PI / 2);
  assert.ok(Math.abs(controls.camera.position.x - before.z * 0.5) < 1e-9, "⟳ turns about the vertical axis");
  // Resizing the stage resizes the canvas and the camera.
  stage.clientWidth = 640; stage.clientHeight = 320;
  map.resized();
  assert.equal(controls.camera.aspect, 2);
  // Click vs drag; hover shows the room's name.
  hit.getBoundingClientRect = () => ({ left: 0, top: 0, width: 640, height: 320 });
  hit.dispatch("pointermove", { clientX: 320, clientY: 160 });
  assert.equal(hit.title, "Bay · #1", "hover names the room");
  assert.equal(hit.style.cursor, "pointer");
  hit.dispatch("pointerdown", { clientX: 320, clientY: 160 });
  hit.dispatch("pointermove", { clientX: 330, clientY: 160 });
  hit.dispatch("pointerup", { clientX: 330, clientY: 160 });
  assert.deepEqual(walked, [], "a drag never walks");
  hit.dispatch("pointerdown", { clientX: 320, clientY: 160 });
  hit.dispatch("pointerup", { clientX: 321, clientY: 161 });
  assert.deepEqual(walked, [1], "a click on a room walks there");
  assert.deepEqual([log.hits[log.hits.length - 1].x, log.hits[log.hits.length - 1].y].map(v => Math.round(v * 1000) / 1000), [0.003, -0.006]);
  log.miss = true;
  hit.dispatch("pointermove", { clientX: 1, clientY: 1 });
  assert.equal(hit.title, "");
  assert.equal(hit.style.cursor, "grab");
  hit.dispatch("pointerdown", { clientX: 1, clientY: 1 });
  hit.dispatch("pointerup", { clientX: 1, clientY: 1 });
  hit.dispatch("pointerup", { clientX: 1, clientY: 1 });
  assert.deepEqual(walked, [1], "a click on nothing, or a pointerup without a press, walks nowhere");
  log.miss = false;
  assert.ok(log.renders > 3, "each change repaints");
  console.log("PASS: the holo map zooms, turns, resizes, names rooms on hover and walks on a click");

  // No network: the map says so; the page carries on.
  const off = sandbox('<div id="stage"></div>');
  const og = load(off, /three@/);
  let failed = 0;
  const offHolo = og.holo(off.document.getElementById("stage"), { colors: colours, onWalk() {}, onFail() { failed++; } });
  offHolo.draw(layout); offHolo.home({ gx: 0, gy: 0, z: 0 }, 24); offHolo.zoom(2); offHolo.turn(1);
  await tick(); await tick();
  assert.equal(failed, 1);
  assert.equal(offHolo.failed, true);
  assert.equal(await og.fit({ querySelectorAll: () => [] }), 0, "no fitty: labels keep their size");
  assert.equal(await og.skin(off.document.getElementById("stage"), "salvage"), null, "no noise: the theme keeps its colours");
  // Without the test importer the real import() is used (it fails in this sandbox).
  const bare = sandbox('<div id="stage"></div>');
  bare.window = bare;
  widgetScript.run(FILE, bare);
  assert.equal(await bare.LotjGfx.fit({ querySelectorAll: () => [] }), 0);
  console.log("PASS: offline, the map says so and the page carries on");
})().catch(error => { console.error(error); process.exit(1); });
