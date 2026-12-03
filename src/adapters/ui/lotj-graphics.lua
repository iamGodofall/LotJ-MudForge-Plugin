-- lotj-graphics.lua
-- Graphics through established libraries, loaded from the jsDelivr CDN as ES
-- modules (a widget's iframe may import them; checked live in the web client
-- 2.0.6923, 2026-12-02):
--   three.js 0.170 (+ OrbitControls, CSS2DRenderer): the 3D holo map. Rooms
--     are closed, lit boxes; the library sorts depth, so no wall shows through.
--   simplex-noise 4: one material sheet per console theme, painted at the
--     window's size, so nothing repeats as a tile.
--   fitty 2: a key's label shrinks to fit its key.
-- The page gets window.LotjGfx; a page whose libraries fail keeps working
-- without them (the map says it is offline, labels keep their size).

local SCRIPT = [==[<script>
(function () {
  var CDN = "https://cdn.jsdelivr.net/npm/";
  var URLS = {
    three: CDN + "three@0.170.0/+esm",
    orbit: CDN + "three@0.170.0/examples/jsm/controls/OrbitControls.js/+esm",
    labels: CDN + "three@0.170.0/examples/jsm/renderers/CSS2DRenderer.js/+esm",
    noise: CDN + "simplex-noise@4.0.3/+esm",
    fitty: CDN + "fitty@2.4.2/+esm",
  };
  var cache = {};
  // lib(name): the module, imported once (window.LotjImport stands in for tests).
  function lib(name) {
    if (!cache[name]) cache[name] = (window.LotjImport || function (url) { return import(url); })(URLS[name]);
    return cache[name];
  }
  function libs(names) { return Promise.all(names.map(lib)); }

  // ---- Materials: one painted sheet per console (data-hw). ----------------
  // A recipe is a list of layers, painted over each other; x, y are CSS pixels.
  function fbm(n, x, y, oct) {
    var v = 0, a = 0.5, f = 1, t = 0;
    for (var i = 0; i < oct; i++) { v += a * n(x * f, y * f); t += a; a *= 0.5; f *= 2; }
    return v / t;
  }
  function smooth(lo, hi, v) { var t = Math.max(0, Math.min(1, (v - lo) / (hi - lo))); return t * t * (3 - 2 * t); }
  function signed(v, amp) { return v < 0 ? [0, 0, 0, -v * amp] : [255, 255, 255, v * amp]; }
  var LAYERS = {
    // grain: speckle; fx/fy stretch it (fx small = brushed along x).
    grain: function (n, x, y, L) { return signed(n(x * L.fx, y * L.fy), L.amp); },
    // patch: soft blotches of one colour (paint wear, rust, dirt, tarnish).
    patch: function (n, x, y, L) { return L.color.concat(smooth(L.lo, L.hi, fbm(n, x * L.f, y * L.f, 4) * 0.5 + 0.5) * L.amp); },
    // streak: drips running down, broken up along their length.
    streak: function (n, x, y, L) {
      var v = n(x * L.fx, y * L.fy) * 0.5 + 0.5, m = n(x * 0.004 + 31, y * 0.006) * 0.5 + 0.5;
      return L.color.concat(Math.pow(v, 4) * m * L.amp);
    },
    // vein: thin bright lines (scratches, cracks, caustics, veins in stone).
    vein: function (n, x, y, L) { return L.color.concat(Math.pow(1 - Math.abs(fbm(n, x * L.fx, y * L.fy, 3)), L.sharp) * L.amp); },
    // bands: warped stripes (sandstone strata, polished chrome).
    bands: function (n, x, y, L) { return signed(Math.sin((y + fbm(n, x * L.w, y * L.w, 3) * L.warp) * L.f), L.amp); },
  };
  var RUST = [122, 58, 22], OIL = [20, 16, 12], DUST = [150, 118, 70];
  var RECIPES = {
    freighter: [{ k: "patch", color: [196, 186, 160], f: 0.006, lo: 0.55, hi: 0.75, amp: 0.22 }, { k: "vein", color: [230, 222, 200], fx: 0.002, fy: 0.03, sharp: 60, amp: 0.25 },
      { k: "patch", color: OIL, f: 0.012, lo: 0.6, hi: 0.85, amp: 0.3 }, { k: "grain", fx: 0.9, fy: 0.9, amp: 0.06 }],
    senate: [{ k: "patch", color: [120, 130, 145], f: 0.003, lo: 0.4, hi: 0.9, amp: 0.1 }, { k: "grain", fx: 1.2, fy: 1.2, amp: 0.02 }],
    temple: [{ k: "bands", f: 0.09, w: 0.01, warp: 40, amp: 0.12 }, { k: "patch", color: [214, 176, 120], f: 0.008, lo: 0.5, hi: 0.8, amp: 0.18 },
      { k: "grain", fx: 0.6, fy: 0.6, amp: 0.08 }],
    droid: [{ k: "patch", color: [170, 110, 40], f: 0.01, lo: 0.55, hi: 0.8, amp: 0.25 }, { k: "patch", color: OIL, f: 0.02, lo: 0.65, hi: 0.85, amp: 0.25 },
      { k: "grain", fx: 0.8, fy: 0.8, amp: 0.05 }],
    bridge: [{ k: "grain", fx: 0.004, fy: 0.9, amp: 0.07 }, { k: "patch", color: [200, 210, 220], f: 0.004, lo: 0.5, hi: 0.9, amp: 0.08 }],
    rebel: [{ k: "patch", color: [40, 36, 32], f: 0.015, lo: 0.62, hi: 0.8, amp: 0.4 }, { k: "vein", color: [210, 210, 205], fx: 0.03, fy: 0.01, sharp: 30, amp: 0.3 },
      { k: "patch", color: [230, 140, 40], f: 0.02, lo: 0.75, hi: 0.85, amp: 0.15 }, { k: "grain", fx: 0.9, fy: 0.9, amp: 0.06 }],
    beskar: [{ k: "grain", fx: 0.6, fy: 0.012, amp: 0.06 }, { k: "patch", color: [255, 255, 255], f: 0.03, lo: 0.6, hi: 0.95, amp: 0.12 },
      { k: "patch", color: [12, 14, 18], f: 0.03, lo: 0.65, hi: 0.95, amp: 0.2 }],
    palace: [{ k: "patch", color: [255, 214, 120], f: 0.01, lo: 0.5, hi: 0.9, amp: 0.2 }, { k: "patch", color: [60, 40, 10], f: 0.006, lo: 0.6, hi: 0.85, amp: 0.3 },
      { k: "grain", fx: 1.4, fy: 1.4, amp: 0.05 }],
    sith: [{ k: "vein", color: [200, 20, 30], fx: 0.006, fy: 0.006, sharp: 24, amp: 0.45 }, { k: "patch", color: [0, 0, 0], f: 0.004, lo: 0.4, hi: 0.8, amp: 0.4 }],
    syndicate: [{ k: "patch", color: [255, 255, 255], f: 0.0025, lo: 0.55, hi: 0.95, amp: 0.07 }, { k: "vein", color: [212, 175, 55], fx: 0.003, fy: 0.003, sharp: 90, amp: 0.12 }],
    royal: [{ k: "bands", f: 0.012, w: 0.002, warp: 120, amp: 0.16 }, { k: "grain", fx: 0.02, fy: 1.5, amp: 0.025 }],
    reef: [{ k: "vein", color: [120, 230, 220], fx: 0.012, fy: 0.012, sharp: 14, amp: 0.22 }, { k: "patch", color: [10, 40, 60], f: 0.005, lo: 0.4, hi: 0.8, amp: 0.3 }],
    order: [{ k: "grain", fx: 0.002, fy: 0.03, amp: 0.03 }, { k: "grain", fx: 1.5, fy: 1.5, amp: 0.015 }],
    scrap: [{ k: "patch", color: RUST, f: 0.008, lo: 0.45, hi: 0.7, amp: 0.65 }, { k: "patch", color: OIL, f: 0.02, lo: 0.6, hi: 0.8, amp: 0.4 },
      { k: "grain", fx: 0.7, fy: 0.7, amp: 0.1 }],
    plasteel: [{ k: "patch", color: [90, 96, 104], f: 0.006, lo: 0.55, hi: 0.9, amp: 0.12 }, { k: "grain", fx: 1.3, fy: 1.3, amp: 0.025 }],
    armory: [{ k: "patch", color: [52, 54, 46], f: 0.02, lo: 0.66, hi: 0.72, amp: 0.7 }, { k: "grain", fx: 0.8, fy: 0.8, amp: 0.07 }],
    mining: [{ k: "patch", color: DUST, f: 0.005, lo: 0.35, hi: 0.75, amp: 0.55 }, { k: "patch", color: RUST, f: 0.012, lo: 0.55, hi: 0.75, amp: 0.5 },
      { k: "grain", fx: 0.6, fy: 0.6, amp: 0.11 }],
    salvage: [{ k: "patch", color: RUST, f: 0.007, lo: 0.55, hi: 0.78, amp: 0.55 }, { k: "streak", color: [92, 44, 18], fx: 0.09, fy: 0.003, amp: 0.95 },
      { k: "vein", color: [200, 205, 200], fx: 0.004, fy: 0.03, sharp: 70, amp: 0.15 }, { k: "grain", fx: 0.9, fy: 0.9, amp: 0.07 }],
  };
  // paint(recipe, w, h, noise, scale): RGBA pixels; each layer gets its own
  // part of the noise field, so two layers never line up.
  function paint(recipe, w, h, noise, scale) {
    var px = new Uint8ClampedArray(w * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var r = 0, g = 0, b = 0, a = 0;
        for (var i = 0; i < recipe.length; i++) {
          var c = LAYERS[recipe[i].k](function (u, v) { return noise(u + i * 977, v - i * 613); }, x * scale, y * scale, recipe[i]);
          var na = c[3] + a * (1 - c[3]);
          if (na > 0) { r = (c[0] * c[3] + r * a * (1 - c[3])) / na; g = (c[1] * c[3] + g * a * (1 - c[3])) / na; b = (c[2] * c[3] + b * a * (1 - c[3])) / na; }
          a = na;
        }
        var o = (y * w + x) * 4;
        px[o] = r; px[o + 1] = g; px[o + 2] = b; px[o + 3] = a * 255;
      }
    }
    return px;
  }
  // seeded(seed): a small LCG for createNoise2D, so a theme's sheet is the same every time.
  function seeded(seed) { return function () { seed = (seed * 1664525 + 1013904223) % 4294967296; return seed / 4294967296; }; }
  var sheets = {};
  // material(hw): a data: URL of the theme's sheet, painted at half the window's size.
  function material(hw) {
    var recipe = RECIPES[hw] || RECIPES.freighter;
    var w = Math.ceil(Math.min(1600, window.innerWidth || 1200) / 2), h = Math.ceil(Math.min(1000, window.innerHeight || 800) / 2);
    var key = hw + "@" + w + "x" + h;
    if (!sheets[key]) {
      sheets[key] = lib("noise").then(function (m) {
        var canvas = document.createElement("canvas");
        canvas.width = w; canvas.height = h;
        var ctx = canvas.getContext("2d"), img = ctx.createImageData(w, h);
        img.data.set(paint(recipe, w, h, m.createNoise2D(seeded(hw.length * 7919 + hw.charCodeAt(0))), 2));
        ctx.putImageData(img, 0, 0);
        return canvas.toDataURL("image/png");
      });
    }
    return sheets[key];
  }
  // skin(root, hw): puts the sheet on the page as --tx (url) for the theme.
  function skin(root, hw) {
    return material(hw).then(function (url) {
      if (root.getAttribute("data-hw") === hw) root.style.setProperty("--tx", 'url("' + url + '")');
      return url;
    }, function () { return null; });
  }

  // ---- Key labels that fit their keys (fitty). -----------------------------
  var fitted = [];
  function fit(root) {
    return lib("fitty").then(function (m) {
      fitted = fitted.filter(function (f) { if (f.element.isConnected) return true; f.unsubscribe(); return false; });
      Array.prototype.forEach.call(root.querySelectorAll(".dk .lbl"), function (el) {
        // Only a label wider than its key: keys that grow with their words keep their size.
        var key = el.parentNode;
        if (el.getAttribute("data-fit") || !key || key.scrollWidth <= key.clientWidth) return;
        el.setAttribute("data-fit", "1");
        fitted.push(m.default(el, { minSize: 6, maxSize: 11, multiLine: false }));
      });
      m.default.fitAll();
      return fitted.length;
    }, function () { return 0; });
  }

  // ---- The 3D holo map (three.js). -----------------------------------------
  // holo(stage, opts) -> { draw(layout), home(point), zoom(factor), turn(angle) }
  // layout (from the deck): { gap, floors, rooms, corridors, lifts, trail }
  // with grid points { gx, gy, z }; opts.colors() -> the theme's holo colours,
  // opts.onWalk(vnum), opts.onFail().
  var U = 10, HALF = 3.1, TALL = 4.2;
  function holo(stage, opts) {
    var api = { ready: false, failed: false }, T, renderer, labels, scene, camera, controls, group = null, boxes = [];
    var want = { layout: null, home: null }, down = null, LabelObject;
    function spot(p, up, gap) { return new T.Vector3(p.gx * U, p.z * gap + (up || 0), p.gy * U); }
    function paintScene() { renderer.render(scene, camera); labels.render(scene, camera); }
    function resize() {
      var w = stage.clientWidth || 300, h = stage.clientHeight || 200;
      renderer.setSize(w, h); labels.setSize(w, h);
      camera.aspect = w / h; camera.updateProjectionMatrix();
      paintScene();
    }
    function tag(text, cls, at) {
      var div = document.createElement("div");
      div.className = cls; div.textContent = text;
      var o = new LabelObject(div);
      o.position.copy(at);
      return o;
    }
    function material(color, extra) {
      return new T.MeshStandardMaterial(Object.assign({ color: color, roughness: 0.55, metalness: 0.25 }, extra || {}));
    }
    function clear() {
      if (!group) return;
      scene.remove(group);
      group.traverse(function (o) {
        if (o.geometry) o.geometry.dispose();
        if (o.material) o.material.dispose();
        if (o.element) o.element.remove();
      });
    }
    api.draw = function (layout) {
      want.layout = layout;
      if (!api.ready) return;
      clear();
      var c = opts.colors(), gap = layout.gap;
      group = new T.Group(); boxes = [];
      layout.floors.forEach(function (f) {
        var w = (f.x2 - f.x1 + 1.24) * U, d = (f.y2 - f.y1 + 1.24) * U, geo = new T.BoxGeometry(w, 0.4, d);
        var plate = new T.Mesh(geo, material(c.plate, { transparent: true, opacity: f.far ? 0.06 : 0.14, depthWrite: false }));
        plate.position.set((f.x1 + f.x2) / 2 * U, f.z * gap - 0.2, (f.y1 + f.y2) / 2 * U);
        group.add(plate);
        var rim = new T.LineSegments(new T.EdgesGeometry(geo), new T.LineBasicMaterial({ color: c.edge, transparent: true, opacity: f.far ? 0.35 : 0.8 }));
        rim.position.copy(plate.position);
        group.add(rim);
        group.add(tag("DECK " + (f.z > 0 ? "+" + f.z : String(f.z)), "holo-tag" + (f.far ? " far" : ""),
          new T.Vector3((f.x1 - 0.62) * U, f.z * gap, (f.y1 - 0.62) * U)));
      });
      layout.corridors.forEach(function (l) {
        var a = spot(l.a, 0.4, gap), b = spot(l.b, 0.4, gap), len = a.distanceTo(b);
        var bar = new T.Mesh(new T.BoxGeometry(len, 0.5, 0.9), material(c.line, { emissive: c.line, emissiveIntensity: 0.4, transparent: l.far, opacity: l.far ? 0.35 : 1 }));
        bar.position.copy(a.clone().add(b).multiplyScalar(0.5));
        bar.rotation.y = -Math.atan2(b.z - a.z, b.x - a.x);
        group.add(bar);
      });
      layout.lifts.forEach(function (l) {
        var line = new T.Line(new T.BufferGeometry().setFromPoints([spot(l.a, TALL / 2, gap), spot(l.b, TALL / 2, gap)]),
          new T.LineDashedMaterial({ color: c.line, dashSize: 2, gapSize: 2, transparent: true, opacity: l.far ? 0.35 : 0.8 }));
        line.computeLineDistances();
        group.add(line);
      });
      layout.rooms.forEach(function (r) {
        var colour = r.here ? c.here : c.room, geo = new T.BoxGeometry(HALF * 2, TALL, HALF * 2);
        var box = new T.Mesh(geo, material(colour, { emissive: colour, emissiveIntensity: r.here ? 0.45 : 0.15 }));
        if (r.far) box.material.color.multiplyScalar(0.45);
        box.position.copy(spot(r, TALL / 2, gap));
        box.userData = { vnum: r.num, name: r.name };
        boxes.push(box);
        group.add(box);
        var edges = new T.LineSegments(new T.EdgesGeometry(geo), new T.LineBasicMaterial({ color: r.here ? c.hereEdge : c.edge }));
        edges.position.copy(box.position);
        group.add(edges);
        if (r.up) group.add(tag("▲", "holo-tag stair", spot(r, TALL + 1.5, gap)));
        if (r.down) group.add(tag("▼", "holo-tag stair", spot(r, TALL + 1.5, gap)));
      });
      layout.trail.forEach(function (t) {
        var line = new T.Line(new T.BufferGeometry().setFromPoints([spot(t.a, TALL + 0.6, gap), spot(t.b, TALL + 0.6, gap)]),
          new T.LineDashedMaterial({ color: c.trail, dashSize: 1.5, gapSize: 2.5, transparent: true, opacity: [0, 0.9, 0.55, 0.25][t.age] || 0.25 }));
        line.computeLineDistances();
        group.add(line);
      });
      scene.add(group);
      paintScene();
    };
    // home(point): the RECENTER view on a grid point: close in, turned 45°, tilted.
    api.home = function (point, gap) {
      want.home = { point: point, gap: gap };
      if (!api.ready) return;
      var target = spot(point, 0, gap);
      controls.target.copy(target);
      camera.position.copy(target).add(new T.Vector3(48, 62, 48));
      controls.update();
    };
    api.zoom = function (factor) {
      if (!api.ready) return;
      var offset = camera.position.clone().sub(controls.target).multiplyScalar(factor);
      camera.position.copy(controls.target).add(offset);
      controls.update();
    };
    api.turn = function (angle) {
      if (!api.ready) return;
      var offset = camera.position.clone().sub(controls.target).applyAxisAngle(new T.Vector3(0, 1, 0), angle);
      camera.position.copy(controls.target).add(offset);
      controls.update();
    };
    // A click (not a drag) on a room walks there.
    function pick(event) {
      var r = labels.domElement.getBoundingClientRect();
      var ray = new T.Raycaster();
      ray.setFromCamera(new T.Vector2((event.clientX - r.left) / r.width * 2 - 1, -(event.clientY - r.top) / r.height * 2 + 1), camera);
      var hit = ray.intersectObjects(boxes)[0];
      return hit ? hit.object.userData : null;
    }
    libs(["three", "orbit", "labels"]).then(function (m) {
      T = m[0]; LabelObject = m[2].CSS2DObject;
      renderer = new T.WebGLRenderer({ antialias: true, alpha: true });
      renderer.setPixelRatio(window.devicePixelRatio || 1);
      renderer.domElement.className = "holo-gl";
      stage.appendChild(renderer.domElement);
      labels = new m[2].CSS2DRenderer();
      labels.domElement.className = "holo-hit";
      stage.appendChild(labels.domElement);
      scene = new T.Scene();
      camera = new T.PerspectiveCamera(38, 1, 1, 8000);
      scene.add(new T.AmbientLight(0xffffff, 0.75));
      var sun = new T.DirectionalLight(0xffffff, 1.7);
      sun.position.set(-60, 140, -90);
      scene.add(sun);
      controls = new m[1].OrbitControls(camera, labels.domElement);
      controls.mouseButtons = { LEFT: T.MOUSE.PAN, MIDDLE: T.MOUSE.DOLLY, RIGHT: T.MOUSE.ROTATE };
      controls.touches = { ONE: T.TOUCH.PAN, TWO: T.TOUCH.DOLLY_ROTATE };
      controls.screenSpacePanning = false;
      controls.maxPolarAngle = 1.4;
      controls.minDistance = 12;
      controls.maxDistance = 3000;
      controls.addEventListener("change", paintScene);
      labels.domElement.addEventListener("pointerdown", function (e) { down = { x: e.clientX, y: e.clientY }; });
      labels.domElement.addEventListener("pointerup", function (e) {
        var moved = !down || Math.abs(e.clientX - down.x) + Math.abs(e.clientY - down.y) > 4, room = moved ? null : pick(e);
        down = null;
        if (room) opts.onWalk(room.vnum);
      });
      labels.domElement.addEventListener("pointermove", function (e) {
        var room = down ? null : pick(e);
        labels.domElement.title = room ? room.name + " · #" + room.vnum : "";
        labels.domElement.style.cursor = room ? "pointer" : "grab";
      });
      if (window.ResizeObserver) new window.ResizeObserver(resize).observe(stage);
      api.ready = true;
      resize();
      if (want.layout) api.draw(want.layout);
      if (want.home) api.home(want.home.point, want.home.gap);
    }, function () {
      api.failed = true;
      opts.onFail();
    });
    return api;
  }

  window.LotjGfx = { lib: lib, paint: paint, recipes: RECIPES, material: material, skin: skin, fit: fit, holo: holo };
})();
</script>]==]

local CSS = [==[
/* lotj-graphics: the map's canvas and its label layer fill the stage. */
.holo-gl,.holo-hit{position:absolute;inset:0;width:100%;height:100%}
.holo-hit{cursor:grab;touch-action:none}
.holo-tag{font:9px var(--mono);color:var(--holo-dim,#6FA8C8);pointer-events:none;white-space:nowrap}
.holo-tag.far{opacity:.6}.holo-tag.stair{color:var(--holo-trail,#9fe6ff);font-size:11px}
/* The theme's material sheet: one painting at the window's size, fixed to the
   window, so every panel shows its own part of it and nothing tiles. */
.panel,.casing{position:relative;isolation:isolate}
.panel::before,.casing::before{content:"";position:absolute;inset:0;z-index:-1;pointer-events:none;border-radius:inherit;
  background:var(--tx,none) fixed 0 0/100vw 100vh no-repeat;opacity:var(--tx-opacity,1);mix-blend-mode:var(--tx-blend,normal)}
]==]

return { script = SCRIPT, css = CSS }
