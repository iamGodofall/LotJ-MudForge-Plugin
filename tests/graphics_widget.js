// lotj-graphics.lua: the libraries (three.js, simplex-noise, fitty) are loaded
// through window.LotjImport here, with recording fakes; the real ones come
// from jsDelivr in the client.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const locale = require("./support/locale.js");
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
  // project(camera): where the point lands on screen (-1..1); a spec sets camera.screen.
  project(camera) { const p = camera.screen ? camera.screen(this) : { x: 0, y: 0 }; return this.set(p.x, p.y, 0); }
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
    BoxGeometry: Disposable, EdgesGeometry: Disposable, CircleGeometry: Disposable, RingGeometry: Disposable, ConeGeometry: Disposable, SphereGeometry: Disposable,
    MeshBasicMaterial: Material, DoubleSide: 2,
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

// Lucide: each icon is a node; createElement makes its <svg>.
const ICON_NAMES = ["BedDouble", "HeartPulse", "Landmark", "Radio", "BookOpen", "Archive", "ChevronsUpDown", "ArrowUpDown", "Wrench", "Package", "MapPin"];
function fakeLucide(env) {
  const m = { createElement(node) { const svg = env.document.createElement("svg"); svg.setAttribute("data-icon", node.icon); return svg; } };
  ICON_NAMES.forEach(name => { m[name] = { icon: name }; });
  return m;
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
    if (/lucide/.test(url)) return Promise.resolve(fakeLucide(env));
    if (/simplex-noise/.test(url)) return Promise.resolve({ createNoise2D: random => { env.seed = random(); return (x, y) => Math.sin(x * 12.9898 + y * 78.233); } });
    return Promise.resolve({ default: Object.assign((el, options) => {
      const f = { element: el, options, unsubscribed: false, unsubscribe() { this.unsubscribed = true; } };
      env.fits = (env.fits || []).concat(f);
      return f;
    }, { fitAll() { env.fitAll = (env.fitAll || 0) + 1; } }) });
  };
  env.LotjI18n = env.LotjI18n || locale.i18n();
  widgetScript.run(FILE, env);
  return env.LotjGfx;
}
const tick = () => new Promise(resolve => setTimeout(resolve, 0));

(async () => {
  // ---- Wear: the worklet paints each element at its own size. ---------------
  const env = sandbox('<div id="deck"><div id="stage"></div></div>');
  const gfx = load(env);
  // The painter, with a recording 2D context: every fill and stroke, with its path.
  const ctx = () => {
    const c = { ops: [], path: [], globalAlpha: 1, grads: [], fillStyle: "#000", strokeStyle: "#000", lineWidth: 1 };
    const grad = (kind, args) => { const g = { kind, args, stops: [], addColorStop(o, col) { this.stops.push([o, col]); } }; c.grads.push(g); return g; };
    c.createLinearGradient = (...args) => grad("linear", args);
    c.createRadialGradient = (...args) => grad("radial", args);
    c.beginPath = () => { c.path = []; c.curved = false; };
    c.moveTo = c.lineTo = (x, y) => { c.path.push([x, y]); };
    c.quadraticCurveTo = (cx, cy, x, y) => { c.curved = true; c.path.push([x, y]); };
    c.arc = (x, y, r) => { c.path.push([x, y, r]); };
    c.closePath = () => {};
    c.fill = () => c.ops.push({ op: "fill", style: c.fillStyle, alpha: c.globalAlpha, path: c.path.slice(), curved: c.curved });
    c.stroke = () => c.ops.push({ op: "stroke", style: c.strokeStyle, alpha: c.globalAlpha, path: c.path.slice(), width: c.lineWidth, curved: c.curved });
    c.fillRect = (x, y, w, h) => c.ops.push({ op: "rect", style: c.fillStyle, alpha: c.globalAlpha, path: [[x, y], [x + w, y + h]] });
    return c;
  };
  const props = values => ({ get: name => values[name] });
  const noise2 = random => { env.seeded = random(); return (x, y) => Math.sin(x * 1.7 + y * 2.3) * Math.cos(x * 0.31 - y * 0.47); };
  const Painter = gfx.wearPainter(noise2);
  assert.ok(env.seeded > 0 && env.seeded < 1, "a seeded noise");
  assert.ok(Painter.inputProperties.includes("--wear-amount") && Painter.inputProperties.includes("--wear-seed"));
  const worn = { "--wear-amount": " .9 ", "--wear-edge": "16", "--wear-rust": "#7A3A16", "--wear-pit": "#1A100A", "--wear-chip": "#AEB6B0",
    "--wear-drip": ".7", "--wear-grime": ".4", "--wear-seed": "12" };
  const W = 300, H = 220, big = ctx();
  new Painter().paint(big, { width: W, height: H }, props(worn));
  const styles = new Set(big.ops.map(o => String(o.style)));
  assert.ok(styles.has("#1A100A") && styles.has("#AEB6B0") && styles.has("#7A3A16"), "pits, bare metal and rust flecks");
  assert.equal(big.globalAlpha, 1, "the context is left opaque");
  const stops = g => g.stops.map(s => s[1]).join(" ");
  assert.equal(big.grads.filter(g => stops(g) === "rgba(0,0,0,0) rgba(0,0,0,0.4)").length, 1, "grime gathers at the bottom");
  assert.ok(big.grads.some(g => g.kind === "radial" && stops(g) === "#7A3A16 #7A3A1600"), "a rust stain soaks out round each bite");
  // The bites: rust shapes filled from a dark core out to rust.
  const bites = big.ops.filter(o => o.op === "fill" && typeof o.style === "object" && stops(o.style) === "#1A100A #7A3A16 #7A3A16");
  const box = o => { const xs = o.path.map(p => p[0]), ys = o.path.map(p => p[1]); return [Math.min(...xs), Math.min(...ys), Math.max(...xs), Math.max(...ys)]; };
  const atCorner = b => (b[0] <= 0 || b[2] >= W) && (b[1] <= 0 || b[3] >= H) && (b[0] <= 0 ? b[2] < W / 2 : b[0] > W / 2) && (b[1] <= 0 ? b[3] < H / 2 : b[1] > H / 2);
  assert.ok(bites.length > 4 && bites.filter(o => atCorner(box(o))).length === 4, "a bite at every corner, more along the edges");
  const area = o => { const b = box(o); return (b[2] - b[0]) * (b[3] - b[1]); };
  const biggest = bites.slice().sort((a, b) => area(b) - area(a)).slice(0, 4);
  assert.ok(biggest.every(o => atCorner(box(o))), "deepest at the corners");
  const pits = big.ops.filter(o => o.op === "fill" && o.style === "#1A100A");
  assert.ok(pits.length > 4 && pits.every(o => o.path.every(([x, y]) => Math.min(x, W - x, y, H - y) < 45)), "corrosion eats in from the edges, never the middle");
  assert.ok(bites.every(o => o.path.length >= 16), "drawn as rough shapes");
  const drips = big.ops.filter(o => o.curved);
  assert.ok(drips.length > 0 && drips.every(o => o.path[0][1] === 0 && Math.max(...o.path.map(p => p[1])) > 30), "rust drips run down from the top");
  assert.ok(drips.every(o => stops(o.style) === "#7A3A16 #7A3A1600"), "drips fade out");
  const worn_edge = big.ops.filter(o => o.op === "rect" && o.style === "#AEB6B0");
  assert.ok(worn_edge.length > 10 && worn_edge.every(o => { const [x, y] = o.path[0]; return Math.min(x, W - 1.5 - x, y, H - 1.5 - y) < 0.01; }), "paint worn thin along the edges");
  const scratches = big.ops.filter(o => o.op === "stroke");
  assert.ok(scratches.length > 0 && scratches.every(o => o.style === "#AEB6B0" && o.path.length === 2 && o.alpha < 0.5), "faint scratches across the face");
  // Another size or seed, another drawing.
  const sig = c => JSON.stringify(c.ops.slice(0, 60).map(o => o.path));
  const small = ctx();
  new Painter().paint(small, { width: 60, height: 24 }, props(worn));
  assert.notEqual(sig(small), sig(big), "another size, another drawing");
  assert.ok(small.ops.filter(o => o.op === "fill" && o.style === "#1A100A").every(o => o.path.every(([x, y]) => Math.min(x, 60 - x, y, 24 - y) < 12)), "a small key's bites stay small");
  const reseeded = ctx();
  new Painter().paint(reseeded, { width: 60, height: 24 }, props(Object.assign({}, worn, { "--wear-seed": "500" })));
  assert.notEqual(sig(reseeded), sig(small), "another seed, another drawing");
  const clean = ctx();
  new Painter().paint(clean, { width: 300, height: 220 }, props({}));
  new Painter().paint(clean, { width: 3, height: 220 }, props(worn));
  assert.equal(clean.ops.length + clean.grads.length, 0, "no wear set, or too small: nothing painted");
  const light = ctx();
  new Painter().paint(light, { width: 120, height: 40 }, props({ "--wear-amount": "0.3", "--wear-edge": "x" }));
  assert.ok(light.ops.length > 0 && !light.ops.some(o => o.curved) && light.ops.some(o => o.style === "#6E3A1C"), "defaults: rust, no drips");
  assert.ok(!light.grads.some(g => g.kind === "linear"), "defaults: no grime");
  const named = ctx();
  new Painter().paint(named, { width: 120, height: 40 }, props({ "--wear-amount": "0.5", "--wear-rust": "rgb(120,60,20)" }));
  assert.ok(named.grads.some(g => stops(g) === "rgb(120,60,20) rgba(0,0,0,0)"), "a rust colour that is not #rrggbb fades to clear");
  // ---- Grain: beskar's Damascus waves (MANDALORIAN). -----------------------
  // Large, smooth bands of light and dark steel under a soft sheen: no speckle
  // at the deck's real size (user, 2026-12-03: "pixelado demais").
  const Grain = gfx.grainPainter(noise2);
  assert.ok(["--grain-amount", "--grain-dark", "--grain-light", "--grain-bands", "--wear-seed"].every(n => Grain.inputProperties.includes(n)));
  const forged = { "--grain-amount": ".6", "--grain-dark": "#101214", "--grain-light": "#DDE4EA", "--grain-bands": "2", "--wear-seed": "12" };
  const steel = ctx();
  new Grain().paint(steel, { width: 200, height: 120 }, props(forged));
  const sheen = steel.ops[0];
  assert.ok(sheen.op === "rect" && typeof sheen.style === "object" && sheen.style.kind === "linear", "a soft sheen across the plate first");
  const cells = steel.ops.slice(1);
  assert.ok(cells.length > 50 && cells.every(o => o.op === "rect" && typeof o.style === "string"), "then the waves, cell by cell");
  assert.ok(cells.some(o => o.style === "#101214") && cells.some(o => o.style === "#DDE4EA"), "dark and bright steel");
  assert.ok(cells.every(o => o.alpha > 0 && o.alpha <= 0.6), "no cell is stronger than the grain amount");
  assert.ok(cells.every(o => o.path[1][0] - o.path[0][0] === 2), "fine cells on a small plate");
  assert.equal(steel.globalAlpha, 1, "the context is left opaque");
  // Smooth: each cell differs from its neighbour by a little, never a jump (no speckle).
  const field = c => { const m = new Map(); c.ops.slice(1).forEach(o => m.set(o.path[0].join(","), (o.style === "#101214" ? -1 : 1) * o.alpha)); return m; };
  const f1 = field(steel), at = (x, y) => f1.get(x + "," + y) || 0;
  let jump = 0, turns = 0;
  for (let y = 0; y < 120; y += 2) for (let x = 2; x < 200; x += 2) jump = Math.max(jump, Math.abs(at(x, y) - at(x - 2, y)), Math.abs(at(x, y) - at(x, y - 2 < 0 ? y : y - 2)));
  for (let x = 2; x < 200; x += 2) if (Math.sign(at(x, 60)) * Math.sign(at(x - 2, 60)) < 0) turns++;
  assert.ok(jump < 0.6 * 0.2, "the waves shade smoothly: a cell differs from the next by under a fifth of the grain (" + jump.toFixed(3) + ")");
  assert.ok(turns >= 1 && turns <= 6, "a few broad bands across a 200 px plate, not fine lines (" + turns + ")");
  const rows = x => cells.filter(o => o.style === "#DDE4EA" && o.path[0][0] === x).map(o => o.path[0][1]).join(",");
  assert.notEqual(rows(0), rows(100), "the bands wave across the face: not straight rules");
  assert.ok(Math.max(...cells.map(o => o.path[1][0])) >= 198 && Math.max(...cells.map(o => o.path[1][1])) >= 118, "edge to edge");
  const gsig = c => JSON.stringify(c.ops.slice(1, 80).map(o => [o.style, o.path, o.alpha]));
  const other = ctx();
  new Grain().paint(other, { width: 200, height: 120 }, props(Object.assign({}, forged, { "--wear-seed": "500" })));
  assert.notEqual(gsig(other), gsig(steel), "another seed, another forging");
  const step = size => { const c = ctx(); new Grain().paint(c, size, props(forged)); return c.ops[1].path[1][0] - c.ops[1].path[0][0]; };
  assert.equal(step({ width: 400, height: 300 }), 3, "a bigger plate, bigger cells");
  assert.equal(step({ width: 1600, height: 900 }), 4, "the whole frame stays quick to repaint");
  const ungrained = ctx();
  new Grain().paint(ungrained, { width: 200, height: 120 }, props({}));
  new Grain().paint(ungrained, { width: 3, height: 120 }, props(forged));
  assert.equal(ungrained.ops.length, 0, "no grain set, or too small: nothing painted");
  const dflt = ctx();
  new Grain().paint(dflt, { width: 300, height: 120 }, props({ "--grain-amount": "0.5", "--grain-bands": "x" }));
  assert.ok(dflt.ops.some(o => o.style === "#0E1012") && dflt.ops.some(o => o.style === "#C9D2D8"), "defaults: gunmetal and steel");
  console.log("PASS: beskar paints its own Damascus grain, waving, at its own size");
  // ---- Materials: each culture wears its own way (user, 2026-12-03: "every
  // theme looks a bit corroded; textures should match their culture"). Only
  // rust (pirates, mining, salvage) bites and drips; the others never rust.
  assert.ok(Painter.inputProperties.includes("--wear-style") && Painter.inputProperties.includes("--wear-seams"));
  const material = (style, extra, w = 260, h = 120) => {
    const c = ctx();
    new Painter().paint(c, { width: w, height: h }, props(Object.assign({}, worn, { "--wear-amount": ".5", "--wear-style": style }, extra)));
    return c;
  };
  const rusty = c => c.ops.some(o => typeof o.style === "object" && stops(o.style) === "#1A100A #7A3A16 #7A3A16") || c.ops.some(o => o.curved && o.op === "fill");
  const STYLES = ["scuff", "polish", "stone", "hammer", "crack", "glass", "gilt", "nacre", "foundry"];
  for (const style of STYLES) {
    const c = material(style);
    assert.ok(c.ops.length > 0, style + " paints something");
    assert.ok(!rusty(c), style + " never rusts (no bites, no drips)");
    assert.equal(c.globalAlpha, 1, style + " leaves the context opaque");
    const key = material(style, {}, 60, 24);
    assert.ok(key.ops.length < 400, style + ": a small key stays light (" + key.ops.length + " ops)");
    const again = material(style, { "--wear-seed": "500" });
    // A polished plate is uniform: its seed only moves the sheen.
    const sig = x => JSON.stringify(style === "polish" ? x.grads.map(g => g.stops) : x.ops.slice(0, 40).map(o => o.path));
    assert.notEqual(sig(again), sig(c), style + ": another seed, another drawing");
  }
  assert.ok(rusty(material("rust")) && rusty(material("unknown")), "rust is the default, and an unknown style falls back to it");
  const blobs = c => c.ops.filter(o => o.op === "fill" && o.path.length >= 16);
  // Used hulls: chipped paint and carbon scoring, never rust colour.
  const scuff = material("scuff");
  assert.ok(!scuff.ops.some(o => o.style === "#7A3A16") && !scuff.grads.some(g => stops(g).includes("#7A3A16")), "scuff: no rust colour");
  assert.ok(scuff.grads.some(g => g.kind === "radial" && stops(g).startsWith("#1A100A")), "scuff: carbon scoring");
  assert.ok(blobs(scuff).some(o => o.style === "#AEB6B0"), "scuff: chipped paint");
  // Kept and polished: a sheen and clean edges, no damage at all.
  const polish = material("polish");
  assert.equal(blobs(polish).length, 0, "polish: no chips or bites");
  assert.ok(polish.grads.some(g => g.kind === "linear"), "polish: a sheen");
  assert.equal(material("polish").ops.filter(o => o.op === "stroke").length, 0, "polish: no seams unless asked");
  const seams = material("polish", { "--wear-seams": "3" }).ops.filter(o => o.op === "stroke" && o.path.length === 2 && o.path[0][0] === o.path[1][0]);
  assert.ok(seams.length >= 3, "polish: plating seams when the theme asks (shipyard)");
  // Sandstone: fine grain of dots and soft strata.
  const stone = material("stone");
  assert.ok(stone.ops.filter(o => o.op === "fill" && o.path.length === 1 && o.path[0].length === 3).length > 50, "stone: a sandy grain");
  // Hammered beskar: dents lit on one side and shaded on the other.
  const dents = material("hammer").grads.filter(g => g.kind === "radial");
  assert.ok(dents.some(g => stops(g).startsWith("#AEB6B0")) && dents.some(g => stops(g).startsWith("#1A100A")), "hammer: lit and shaded dents");
  // Obsidian: glowing cracks running in from the edge.
  const cracks = material("crack").ops.filter(o => o.op === "stroke" && o.style === "#AEB6B0" && o.path.length >= 4);
  assert.ok(cracks.length >= 2 && cracks.some(o => o.width >= 2.5) && cracks.some(o => o.width < 1.2), "crack: a glow and a bright core");
  // Black glass: reflections and a neon edge, nothing scratched.
  const glass = material("glass");
  assert.equal(glass.ops.filter(o => o.op === "stroke").length + blobs(glass).length, 0, "glass: no scratches or chips");
  assert.ok(glass.ops.some(o => o.op === "rect" && o.style === "#AEB6B0" && o.path[0][1] === 0), "glass: a neon top edge");
  // Hutt gold: filigree curling in the corners, swamp grime below.
  const gilt = material("gilt");
  assert.ok(gilt.ops.filter(o => o.op === "stroke" && o.curved && o.style === "#AEB6B0").length >= 4, "gilt: filigree in every corner");
  assert.ok(blobs(gilt).some(o => o.style === "#7A3A16" && o.path.every(([, y]) => y > 60)), "gilt: swamp stains along the bottom");
  // Mon Calamari shell: soft iridescent bands.
  assert.ok(material("nacre").ops.filter(o => o.op === "rect").length > 100, "nacre: iridescent bands");
  // Droid foundry: hexagonal cells and oil stains.
  const foundry = material("foundry");
  assert.ok(foundry.ops.filter(o => o.op === "stroke" && o.path.length === 7).length > 5, "foundry: hexagonal cells");
  assert.ok(blobs(foundry).some(o => o.style === "#1A100A"), "foundry: oil stains");
  console.log("PASS: each culture wears its own material; only rust bites and drips");
  // The worklet module carries the painters and simplex-noise from jsDelivr.
  const source = gfx.wearModule();
  assert.ok(source.includes("var grainPainter = function grainPainter(createNoise2D)") && source.includes('registerPaint("lotj-grain", grainPainter(createNoise2D));'));
  assert.ok(source.startsWith('import { createNoise2D } from "https://cdn.jsdelivr.net/npm/simplex-noise@4.0.3/+esm";'));
  assert.ok(source.includes("var wearPainter = function wearPainter(createNoise2D)") && source.includes('registerPaint("lotj-wear", wearPainter(createNoise2D));'));
  // wear(root): loads the worklet once; a seed per element, stable across views.
  const added = [];
  env.CSS = { paintWorklet: { addModule: url => { added.push(url); return Promise.resolve(); } } };
  env.Blob = class { constructor(parts, opts) { this.text = parts.join(""); this.type = opts.type; } };
  env.URL = { createObjectURL: blob => "blob:" + blob.type + ":" + blob.text.length };
  const el = (cls, id, text) => {
    const e = { id, textContent: text || "", className: cls, attrs: {}, props: {},
      classList: { contains: c => cls.split(" ").includes(c) },
      getAttribute(n) { return this.attrs[n]; }, setAttribute(n, v) { this.attrs[n] = v; },
      style: { setProperty(n, v) { e.props[n] = v; } } };
    return e;
  };
  const panel = el("panel", "room-box"), casing = el("casing", undefined), keyA = el("dk amber", undefined, "SEARCH"), keyB = el("dk amber", undefined, "SEARCH");
  const deck = { querySelectorAll: sel => (sel === ".panel, .casing, .dk" ? [panel, casing, keyA, keyB] : []) };
  assert.equal(await gfx.wear(deck), true, "the worklet is added");
  assert.equal(added.length, 1);
  assert.ok(added[0].startsWith("blob:text/javascript:"));
  assert.equal(keyA.props["--wear-seed"], keyB.props["--wear-seed"], "a key's seed comes from its words, so a redrawn key wears the same");
  assert.notEqual(panel.props["--wear-seed"], casing.props["--wear-seed"]);
  assert.equal(casing.attrs["data-wear"], casing.props["--wear-seed"]);
  const seedBefore = panel.props["--wear-seed"];
  panel.id = "other";
  await gfx.wear(deck);
  assert.equal(panel.props["--wear-seed"], seedBefore, "seeded once");
  assert.equal(added.length, 1, "the worklet loads once");
  console.log("PASS: every panel and key paints its own corrosion, from its corners and edges, at its own size");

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
      { gx: 0, gy: 0, z: 1, num: 4, name: "Loft", here: false, far: true, up: false, down: true, symbol: "B", color: "#CC79A7" },
      { gx: 1, gy: 0, z: 0, num: 6, name: "Locker room", here: false, far: false, up: false, down: false, symbol: "L", color: null }],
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
  assert.deepEqual(boxes.map(o => o.userData.vnum), [1, 4, 6], "one box per room");
  assert.ok(boxes[0].geometry instanceof Disposable && boxes[0].material.o.emissiveIntensity === 0.45, "your room glows");
  assert.equal(boxes[0].material.o.color, "#FFB22E");
  assert.equal(boxes[0].material.o.transparent, undefined, "rooms are opaque: no wall shows through");
  assert.equal(boxes[1].material.color.k, 0.45, "a room on another floor is darker, still solid");
  assert.deepEqual([boxes[1].position.x, boxes[1].position.y, boxes[1].position.z], [0, 30 + 2.1, 0], "a floor stands gap units up");
  const tags = items.filter(o => o.element).map(o => o.element.textContent);
  assert.deepEqual(tags, ["DECK 0", "DECK +1", "▲", "▼", "", ""], "deck labels, stairs, and icons for the room symbols");
  const symbols = items.filter(o => o.element && o.element.className.includes("sym"));
  assert.deepEqual(symbols.map(o => [o.element.className, o.element.style.color, o.element.title, o.element.children.map(c => c.getAttribute("data-icon"))]),
    [["holo-tag sym far", "#CC79A7", "Bacta tank", ["HeartPulse"]], ["holo-tag sym", undefined, "Locker", ["Archive"]]],
    "a place icon in its legend colour; the room's name picks which place a letter means");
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

  // MAP-03 (live 2026-12-03): after a move the camera follows your room only once it leaves the centre.
  holo.home({ gx: 0, gy: 0, z: 0 }, 30);
  const cam = controls.camera;
  cam.screen = () => ({ x: 0.3, y: -0.2 });
  assert.equal(holo.follow({ gx: 1, gy: 0, z: 0 }, 30), false, "still near the centre: the camera stays");
  assert.deepEqual([controls.target.x, cam.position.x], [0, 48]);
  cam.screen = () => ({ x: -0.92, y: 0 });
  assert.equal(holo.follow({ gx: -1, gy: 2, z: 0 }, 30), true, "at the edge: it follows");
  assert.deepEqual([controls.target.x, controls.target.y, controls.target.z], [-10, 0, 20], "onto your room");
  assert.deepEqual([cam.position.x, cam.position.y, cam.position.z], [38, 62, 68], "same zoom and turn: the camera slides with it");
  holo.home({ gx: 0, gy: 0, z: 0 }, 30);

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

  // Place icons: the letter becomes a Lucide icon; the legend lists every place.
  const iconOf = el => el.children.map(c => c.getAttribute("data-icon"));
  const mark = map.document.createElement("b");
  assert.equal(await g.icon(mark, "B", "Kafrene Bank"), true);
  assert.deepEqual([iconOf(mark), mark.title, mark.textContent], [["Landmark"], "Bank", ""], "a bank");
  await g.icon(mark, "B");
  assert.deepEqual([iconOf(mark), mark.title], [["HeartPulse", "Landmark", "Radio"], "Bacta tank / Bank / Broadcast"], "without a room: every place the letter means");
  await g.icon(mark, "?", "Odd room");
  assert.deepEqual([iconOf(mark), mark.title], [["MapPin"], "Place ?"], "an unknown letter: a pin");
  await g.icon(mark, "H", "Inn");
  assert.deepEqual(iconOf(mark), ["BedDouble"], "a one-place letter whatever the name");
  const list = map.document.createElement("span");
  list.appendChild(map.document.createElement("i"));
  g.placeLegend(list);
  await tick();
  assert.equal(list.children.length, 10, "one legend row per place");
  assert.deepEqual([list.children[0].className, iconOf(list.children[0].children[0]), list.children[0].children[1].textContent], ["place-row", ["BedDouble"], "Hotel"]);
  assert.deepEqual(list.children.map(r => iconOf(r.children[0])[0]),
    ["BedDouble", "HeartPulse", "Landmark", "Radio", "BookOpen", "Archive", "ChevronsUpDown", "ArrowUpDown", "Wrench", "Package"]);
  console.log("PASS: room symbols become place icons, and the legend lists them");

  // layout(view): the holomap view as the map draws it.
  const plain = v => JSON.parse(JSON.stringify(v));
  const laid = plain(g.layout({ floor: 0, current: 1,
    nodes: [{ num: 1, name: "Bay", gx: 0, gy: 0, z: 0, up: true }, { num: 2, name: "Hall", gx: 3, gy: 1, z: null, symbol: "$", color: "#FFD700" },
      { num: 3, name: "Loft", gx: 0, gy: 0, z: 1, down: true, symbol: "B" }],
    links: [{ from: 1, to: 2 }, { from: 1, to: 3, vertical: true }, { from: 3, to: 9 }, { from: 2, to: 1, far: true }],
    trail: [{ from: 2, to: 1, age: 1 }, { from: 1, to: 9, age: 2 }] }));
  assert.equal(laid.gap, 24, "floors stand at least 24 apart");
  assert.deepEqual(laid.floors, [{ z: 0, far: false, x1: 0, x2: 3, y1: 0, y2: 1 }, { z: 1, far: true, x1: 0, x2: 0, y1: 0, y2: 0 }]);
  assert.deepEqual(laid.corridors.map(c => c.far), [false, true], "a link to a missing room is skipped");
  assert.deepEqual(laid.lifts, [{ a: { gx: 0, gy: 0, z: 0 }, b: { gx: 0, gy: 0, z: 1 }, far: false }]);
  assert.deepEqual(laid.rooms.map(r => [r.num, r.z, r.here, r.far, r.up, r.down, r.symbol, r.color]),
    [[1, 0, true, false, true, false, undefined, undefined], [2, 0, false, false, false, false, "$", "#FFD700"], [3, 1, false, true, false, true, "B", null]]);
  assert.deepEqual(laid.trail, [{ a: { gx: 3, gy: 1, z: 0 }, b: { gx: 0, gy: 0, z: 0 }, age: 1 }]);
  assert.equal(g.layout({ nodes: [{ num: 1, gx: 0, gy: 0 }, { num: 2, gx: 90, gy: 0 }] }).gap, 300, "a wide floor pushes the next one up");
  assert.deepEqual(plain(g.layout(null)), { gap: 24, floors: [], corridors: [], lifts: [], rooms: [], trail: [] }, "no map: nothing");
  console.log("PASS: the map layout stacks floors, links rooms and keeps their symbols");

  // The radar: a range disc, our ship, contacts on height stems; click locks.
  const sky = sandbox('<div id="stage"></div>');
  const rg = load(sky);
  const radarStage = sky.document.getElementById("stage");
  const locked = [];
  const radarColours = () => ({ ring: "#F0B13A", us: "#F2E6C9", ship: "#F0B13A", world: "#3FB950", target: "#E5484D" });
  const menus = [];
  const scope = rg.radar(radarStage, { colors: radarColours, onLock: n => locked.push(n), onMenu: (n, at) => menus.push([n, at.clientX]),
    onFail() { throw new Error("must not fail"); } });
  const contacts = [
    { name: "Junker 24", label: "JUNKER 24 +120", dx: 300, dy: 120, dz: 120, target: true, world: false },
    { name: "Kuat Station", label: "KUAT STATION −40", dx: 600, dy: 0, dz: -40, target: false, world: true },
    { name: "Raider", label: "RAIDER +9000", dx: -100, dy: 0, dz: 9000, target: false, world: false },
  ];
  scope.draw(contacts, 1000);
  scope.zoom(0.5);
  assert.equal(scope.ready, false, "until three.js arrives, the radar waits");
  await tick(); await tick();
  assert.equal(scope.ready, true);
  const radarControls = log.controls;
  assert.deepEqual([radarControls.camera.position.x, radarControls.camera.position.y, radarControls.camera.position.z], [0, 74, 120], "seen from behind and above, the whole disc in view");
  const sweep = log.scene.children[log.scene.children.length - 1].children;
  const blips = sweep.filter(o => o.userData.name);
  assert.deepEqual(blips.map(o => o.userData.name), ["Junker 24", "Kuat Station", "Raider"], "one blip per contact");
  assert.deepEqual([blips[0].position.x, blips[0].position.y, blips[0].position.z].map(n => Math.round(n * 100) / 100), [18, 7.2, -7.2], "placed by dx, dy and dz in range");
  assert.equal(blips[2].position.y, 36, "a stem never runs off the screen");
  assert.ok(blips[0].geometry instanceof Disposable && blips[0].material.o.color === "#E5484D", "the target is red");
  assert.equal(blips[1].material.o.color, "#3FB950", "a station is green");
  assert.equal(blips[2].material.o.color, "#F0B13A", "a ship is amber");
  const radarTags = sweep.filter(o => o.element).map(o => [o.element.textContent, o.element.className]);
  assert.deepEqual(radarTags, [["1000", "holo-tag rng"], ["JUNKER 24 +120", "holo-tag blip target"], ["KUAT STATION −40", "holo-tag blip world"], ["RAIDER +9000", "holo-tag blip"]]);
  const stems = sweep.filter(o => o.geometry && o.geometry.points);
  assert.equal(stems.length, 3, "a stem per contact");
  assert.deepEqual([stems[1].geometry.points[0].y, stems[1].geometry.points[1].y], [0, -2.4], "from the disc down to a lower contact");
  const radarHit = radarStage.children[1];
  radarHit.getBoundingClientRect = () => ({ left: 0, top: 0, width: 300, height: 200 });
  radarHit.dispatch("pointermove", { clientX: 150, clientY: 100 });
  assert.equal(radarHit.title, "Junker 24", "hover names the contact");
  radarHit.dispatch("pointerdown", { clientX: 150, clientY: 100 });
  radarHit.dispatch("pointerup", { clientX: 150, clientY: 100 });
  assert.deepEqual(locked, ["Junker 24"], "a click locks it");
  // Live 2026-12-08: a radar point had no menu, so no way to set a course to it.
  // A right click (no drag) or a long press opens the contact's menu; a right drag still turns.
  radarHit.dispatch("pointerdown", { clientX: 150, clientY: 100, button: 2 });
  radarHit.dispatch("pointerup", { clientX: 150, clientY: 100, button: 2 });
  assert.deepEqual(menus, [["Junker 24", 150]], "a right click opens the contact's menu");
  assert.deepEqual(locked, ["Junker 24"], "and does not lock it");
  radarHit.dispatch("pointerdown", { clientX: 150, clientY: 100, button: 2 });
  radarHit.dispatch("pointerup", { clientX: 190, clientY: 100, button: 2 });
  assert.equal(menus.length, 1, "a right drag turns the radar, no menu");
  const timers = [];
  sky.setTimeout = fn => timers.push(fn);
  sky.clearTimeout = id => { if (id) timers[id - 1] = null; };
  radarHit.dispatch("pointerdown", { clientX: 150, clientY: 100, button: 0, pointerType: "touch" });
  radarHit.dispatch("pointermove", { clientX: 151, clientY: 100, pointerType: "touch" });
  timers.forEach(fn => fn && fn());
  assert.deepEqual(menus[1], ["Junker 24", 150], "a long press opens it on a touch screen");
  radarHit.dispatch("pointerup", { clientX: 150, clientY: 100, button: 0, pointerType: "touch" });
  assert.deepEqual(locked, ["Junker 24"], "the finger lifting after a long press does not lock");
  timers.length = 0;
  radarHit.dispatch("pointerdown", { clientX: 150, clientY: 100, button: 0, pointerType: "touch" });
  radarHit.dispatch("pointermove", { clientX: 170, clientY: 100, pointerType: "touch" });
  timers.forEach(fn => fn && fn());
  radarHit.dispatch("pointerup", { clientX: 170, clientY: 100, button: 0, pointerType: "touch" });
  assert.equal(menus.length, 2, "a finger that pans opens no menu");
  // Live 2026-12-08: three contacts on one bearing, all at the stem's cap, wrote their
  // names over each other ("RINGKAF…"). Labels that would meet stack upwards.
  scope.draw([
    { name: "Ring of Kafrene", label: "RING OF KAFRENE +55000", dx: 55000, dy: -45000, dz: 55000, world: true },
    { name: "Legends", label: "LEGENDS +55500", dx: 55500, dy: -44500, dz: 55500 },
    { name: "Training Day", label: "TRAINING DAY +57000", dx: 57000, dy: -43000, dz: 57000 },
  ], 91362);
  const crowd = log.scene.children[log.scene.children.length - 1].children.filter(o => o.element && /blip/.test(o.element.className));
  const heights = crowd.map(o => o.position.y).sort((a, b) => a - b);
  assert.equal(crowd.length, 3);
  assert.ok(heights[1] - heights[0] >= 5 && heights[2] - heights[1] >= 5, "each name on its own line: " + heights.join(", "));
  scope.draw([], 1000);
  assert.ok(blips[0].geometry.disposed, "a new sweep frees the old one");
  console.log("PASS: the radar draws contacts in 3D on height stems and locks on a click");

  // No network: the map says so; the page carries on.
  const off = sandbox('<div id="stage"></div>');
  const og = load(off, /three@|lucide/);
  let failed = 0;
  const offHolo = og.holo(off.document.getElementById("stage"), { colors: colours, onWalk() {}, onFail() { failed++; } });
  offHolo.draw(layout); offHolo.home({ gx: 0, gy: 0, z: 0 }, 24); offHolo.zoom(2); offHolo.turn(1);
  assert.equal(offHolo.follow({ gx: 0, gy: 0, z: 0 }, 24), false, "no map yet: nothing to follow");
  const offRadar = og.radar(off.document.getElementById("stage"), { colors: radarColours, onLock() {}, onFail() { failed++; } });
  offRadar.draw(contacts, 1000);
  await tick(); await tick();
  assert.equal(failed, 2, "map and radar both say they are offline");
  assert.equal(offHolo.failed, true);
  assert.equal(await og.fit({ querySelectorAll: () => [] }), 0, "no fitty: labels keep their size");
  const letter = off.document.createElement("b");
  assert.equal(await og.icon(letter, "H", "Inn"), false);
  assert.equal(letter.textContent, "H", "no Lucide: the letter stays");
  assert.equal(await og.wear({ querySelectorAll: () => [] }), false, "no Paint API: the theme keeps its plain colours");
  const failing = sandbox('<div></div>');
  const fg = load(failing);
  failing.CSS = { paintWorklet: { addModule: () => Promise.reject(new Error("blocked")) } };
  failing.Blob = class { constructor() {} };
  failing.URL = { createObjectURL: () => "blob:x" };
  assert.equal(await fg.wear({ querySelectorAll: () => [] }), false, "a worklet that fails to load: plain colours");
  // Without the test importer the real import() is used (it fails in this sandbox).
  const bare = sandbox('<div id="stage"></div>');
  bare.window = bare;
  widgetScript.run(FILE, bare);
  assert.equal(await bare.LotjGfx.fit({ querySelectorAll: () => [] }), 0);
  console.log("PASS: offline, the map says so and the page carries on");
})().catch(error => { console.error(error); process.exit(1); });
