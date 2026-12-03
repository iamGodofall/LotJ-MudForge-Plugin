-- lotj-graphics.lua
-- Graphics through established libraries, loaded from the jsDelivr CDN as ES
-- modules (a widget's iframe may import them; checked live in the web client
-- 2.0.6923, 2026-12-02):
--   three.js 0.170 (+ OrbitControls, CSS2DRenderer): the 3D holo map. Rooms
--     are closed, lit boxes; the library sorts depth, so no wall shows through.
--   simplex-noise 4, inside a CSS Paint API worklet ("lotj-wear"): every
--     panel and key paints its own wear at its own size: corrosion eating in
--     from the corners and edges, chipped paint, rust drips, grime. The
--     browser repaints it whenever the element changes size, so each screen
--     size gets its own drawing. The console theme sets how worn (--wear-*).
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

  // ---- Wear: each element paints its own corrosion (CSS Paint API). --------
  // wearPainter(createNoise2D) -> the worklet's painter class. It runs inside
  // the worklet (its source is sent there with toString), so it uses nothing
  // from this page.
  function wearPainter(createNoise2D) {
    var state = 7;
    var noise = createNoise2D(function () { state = (state * 1664525 + 1013904223) % 4294967296; return state / 4294967296; });
    function num(props, name, fallback) { var v = parseFloat(String(props.get(name) || "")); return isNaN(v) ? fallback : v; }
    function colour(props, name, fallback) { return String(props.get(name) || "").trim() || fallback; }
    function unit(x, y) { return noise(x, y) * 0.5 + 0.5; }
    // blob: an irregular closed shape round bite q (x, y, r, seed, stretch x, stretch y), scaled, filled.
    function blob(ctx, q, scale, s) {
      var x = q[0], y = q[1], r = q[2] * scale, n = Math.max(16, Math.min(120, Math.round(r * 5)));
      ctx.beginPath();
      for (var i = 0; i < n; i++) {
        var a = i / n * Math.PI * 2, c = Math.cos(a), si = Math.sin(a);
        var k = r * (0.45 + 0.42 * unit(c * 1.2 + s, si * 1.2 - s) + 0.12 * unit(c * 4 + s, si * 4 + s) + 0.06 * unit(c * 12 - s, si * 12 + s));
        ctx[i ? "lineTo" : "moveTo"](x + c * k * q[4], y + si * k * q[5]);
      }
      ctx.closePath();
      ctx.fill();
    }
    // along(t, w, h): the point t pixels round the element's edge, clockwise from the top left.
    function along(t, w, h) {
      if (t < w) return [t, 0];
      if (t < w + h) return [w, t - w];
      if (t < w * 2 + h) return [w * 2 + h - t, h];
      return [0, w * 2 + h * 2 - t];
    }
    return class {
      static get inputProperties() {
        return ["--wear-amount", "--wear-edge", "--wear-rust", "--wear-pit", "--wear-chip", "--wear-drip", "--wear-grime", "--wear-seed"];
      }
      paint(ctx, size, props) {
        var w = size.width, h = size.height, amount = num(props, "--wear-amount", 0);
        if (amount <= 0 || w < 4 || h < 4) return;
        var s = num(props, "--wear-seed", 0) * 0.37, i, p;
        var reach = Math.max(2, Math.min(num(props, "--wear-edge", 14) * (0.5 + amount), Math.min(w, h) * 0.3));
        var rust = colour(props, "--wear-rust", "#6E3A1C"), pit = colour(props, "--wear-pit", "#1E1410");
        var chip = colour(props, "--wear-chip", "#C8C2B4"), drip = num(props, "--wear-drip", 0), grime = num(props, "--wear-grime", 0);
        var clear = /^#[0-9a-f]{6}$/i.test(rust) ? rust + "00" : "rgba(0,0,0,0)";
        // Grime gathers at the bottom.
        if (grime > 0) {
          var shade = ctx.createLinearGradient(0, h * 0.45, 0, h);
          shade.addColorStop(0, "rgba(0,0,0,0)");
          shade.addColorStop(1, "rgba(0,0,0," + grime + ")");
          ctx.fillStyle = shade;
          ctx.fillRect(0, 0, w, h);
        }
        // Where the corrosion bites: every corner, then spots along the edges
        // (more of them on a longer edge, and on a more worn console).
        var patches = [[0, 0], [w, 0], [w, h], [0, h]].map(function (c, k) {
          return [c[0], c[1], reach * (1 + 0.7 * unit(s + k * 1.7, 0.4)), s + k * 3.1, 1, 1];
        });
        var round = (w + h) * 2, count = Math.floor(round / (reach * 9) * amount);
        for (i = 0; i < count; i++) {
          p = along(((i + 0.5 + 0.45 * noise(s, i * 2.3)) / count * round + round) % round, w, h);
          var flat = p[1] === 0 || p[1] === h ? 1.4 : 0.7;
          if (unit(i * 1.9 + s, 7.7) > 0.25) patches.push([p[0], p[1], reach * (0.35 + 0.55 * unit(i * 0.7, s)), s + 20 + i * 2.9, flat, 2.1 - flat]);
        }
        // A rust stain soaks out round each bite.
        ctx.globalAlpha = 0.4;
        patches.forEach(function (q) {
          var stain = ctx.createRadialGradient(q[0], q[1], q[2] * 0.4, q[0], q[1], q[2] * 2.2);
          stain.addColorStop(0, rust);
          stain.addColorStop(1, clear);
          ctx.fillStyle = stain;
          ctx.fillRect(q[0] - q[2] * 2.2, q[1] - q[2] * 2.2, q[2] * 4.4, q[2] * 4.4);
        });
        // Rust runs down from the bites along the top edge.
        if (drip > 0) {
          ctx.globalAlpha = 0.6;
          patches.forEach(function (q) {
            if (q[1] > 0) return;
            for (var k = 0; k < 1 + Math.round(2 * drip); k++) {
              var x = q[0] + noise(q[3], k * 1.3) * q[2] * 0.9, len = h * drip * (0.2 + 0.55 * unit(q[3] + k, 4.4)), half = Math.max(0.6, q[2] * 0.14 * (0.5 + unit(k, q[3])));
              var run = ctx.createLinearGradient(0, q[2] * 0.5, 0, len);
              run.addColorStop(0, rust);
              run.addColorStop(1, clear);
              ctx.fillStyle = run;
              ctx.beginPath();
              ctx.moveTo(x - half, 0);
              ctx.lineTo(x + half, 0);
              ctx.quadraticCurveTo(x + half * 0.6, len * 0.7, x, len);
              ctx.quadraticCurveTo(x - half * 0.6, len * 0.7, x - half, 0);
              ctx.fill();
            }
          });
        }
        // Each bite: bare metal where the paint flaked off, rust, then dark pits.
        ctx.globalAlpha = 0.5;
        ctx.fillStyle = chip;
        patches.forEach(function (q) { blob(ctx, q, 1.12, q[3]); });
        ctx.globalAlpha = 1;
        patches.forEach(function (q) {
          var body = ctx.createRadialGradient(q[0], q[1], 0, q[0], q[1], q[2]);
          body.addColorStop(0, pit);
          body.addColorStop(0.55, rust);
          body.addColorStop(1, rust);
          ctx.fillStyle = body;
          blob(ctx, q, 1, q[3] + 0.6);
        });
        ctx.globalAlpha = 0.85;
        ctx.fillStyle = pit;
        patches.forEach(function (q) { blob(ctx, q, 0.42, q[3] + 1.7); });
        // Pitting inside each bite, and flecks of rust just past it.
        patches.forEach(function (q) {
          for (var k = 0; k < Math.round(q[2] * 1.5); k++) {
            var a = unit(q[3], k * 3.7) * Math.PI * 2, out = k % 3 === 0, d = q[2] * (out ? 1.15 + 0.8 * unit(k * 1.1, q[3]) : 0.9 * unit(k * 1.1, q[3]));
            ctx.fillStyle = out ? rust : pit;
            ctx.globalAlpha = out ? 0.9 : 0.5;
            ctx.beginPath();
            ctx.arc(q[0] + Math.cos(a) * d * q[4], q[1] + Math.sin(a) * d * q[5], 0.4 + (out ? 1.1 : 0.8) * unit(k, q[3] * 2), 0, Math.PI * 2);
            ctx.fill();
          }
        });
        // Paint worn thin along the edges, in broken lines.
        ctx.fillStyle = chip;
        for (i = 0; i < round; i += 1) {
          var worn = unit(i / 37 + s, 2.2) * 0.7 + unit(i / 5, s) * 0.3 - (0.78 - amount * 0.3);
          if (worn <= 0) continue;
          p = along(i, w, h);
          ctx.globalAlpha = Math.min(0.5, worn * 2.5);
          ctx.fillRect(Math.min(p[0], w - 1.5), Math.min(p[1], h - 1.5), 1.5, 1.5);
        }
        // Scratches across the face.
        ctx.globalAlpha = 0.18;
        ctx.strokeStyle = chip;
        ctx.lineWidth = 0.7;
        for (i = 0; i < Math.round(w * h / 7000 * amount); i++) {
          var sx = unit(i * 2.1, s) * w, sy = unit(s, i * 2.1) * h, ang = noise(i, s + 9) * Math.PI, sl = 6 + 26 * unit(i, 5.5);
          ctx.beginPath();
          ctx.moveTo(sx, sy);
          ctx.lineTo(sx + Math.cos(ang) * sl, sy + Math.sin(ang) * sl);
          ctx.stroke();
        }
        ctx.globalAlpha = 1;
      }
    };
  }
  // The worklet module: simplex-noise, the painter, registerPaint.
  function wearModule() {
    return 'import { createNoise2D } from "' + URLS.noise + '";\n' +
      "var wearPainter = " + wearPainter.toString() + ";\n" +
      'registerPaint("lotj-wear", wearPainter(createNoise2D));\n';
  }
  var worklet = null;
  // wear(root): loads the worklet once and gives each panel and key a seed of
  // its own (from its id, or a key's words), so no two wear alike.
  function wear(root) {
    if (!worklet) {
      var paint = window.CSS && window.CSS.paintWorklet;
      worklet = paint ? paint.addModule(URL.createObjectURL(new Blob([wearModule()], { type: "text/javascript" })))
        .then(function () { return true; }, function () { return false; }) : Promise.resolve(false);
    }
    var n = 0;
    Array.prototype.forEach.call(root.querySelectorAll(".panel, .casing, .dk"), function (el) {
      n++;
      if (el.getAttribute("data-wear")) return;
      var text = el.id || (el.classList.contains("dk") ? el.textContent : el.className + ":" + n), hash = 0;
      for (var i = 0; i < text.length; i++) hash = (hash * 31 + text.charCodeAt(i)) % 9973;
      el.setAttribute("data-wear", String(hash));
      el.style.setProperty("--wear-seed", String(hash));
    });
    return worklet;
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

  window.LotjGfx = { lib: lib, wearPainter: wearPainter, wearModule: wearModule, wear: wear, fit: fit, holo: holo };
})();
</script>]==]

local CSS = [==[
/* lotj-graphics: the map's canvas and its label layer fill the stage. */
.holo-gl,.holo-hit{position:absolute;inset:0;width:100%;height:100%}
.holo-hit{cursor:grab;touch-action:none}
.holo-tag{font:9px var(--mono);color:var(--holo-dim,#6FA8C8);pointer-events:none;white-space:nowrap}
.holo-tag.far{opacity:.6}.holo-tag.stair{color:var(--holo-trail,#9fe6ff);font-size:11px}
/* Wear: every panel and key paints its own corrosion at its own size
   (the lotj-wear worklet). The console sets how worn, and in what colours. */
:where(.panel,.casing){position:relative;isolation:isolate}
.panel::before,.casing::before{content:"";position:absolute;inset:0;z-index:-1;pointer-events:none;border-radius:inherit;
  background-image:paint(lotj-wear)}
.dk::after{background-image:paint(lotj-wear)}
.dk{--wear-edge:5}
[data-hw="freighter"]{--wear-amount:.45;--wear-edge:12;--wear-rust:#5A4A30;--wear-pit:#17130D;--wear-chip:#B8B09A;--wear-grime:.25}
[data-hw="senate"]{--wear-amount:.12;--wear-edge:8;--wear-rust:#8C939C;--wear-pit:#5C636C;--wear-chip:#FFFFFF}
[data-hw="temple"]{--wear-amount:.4;--wear-edge:14;--wear-rust:#5E4A32;--wear-pit:#2A2118;--wear-chip:#D9BE8C;--wear-grime:.15}
[data-hw="droid"]{--wear-amount:.4;--wear-edge:12;--wear-rust:#7A5220;--wear-pit:#1C130A;--wear-chip:#D69A3A;--wear-grime:.3}
[data-hw="bridge"]{--wear-amount:.12;--wear-edge:8;--wear-rust:#2A2E33;--wear-pit:#101215;--wear-chip:#9AA2AC}
[data-hw="rebel"]{--wear-amount:.55;--wear-edge:12;--wear-rust:#3A3530;--wear-pit:#141210;--wear-chip:#C9C4BA;--wear-grime:.3}
[data-hw="beskar"]{--wear-amount:.3;--wear-edge:10;--wear-rust:#2A2C30;--wear-pit:#0C0D0F;--wear-chip:#E2E6EA}
[data-hw="palace"]{--wear-amount:.35;--wear-edge:12;--wear-rust:#3E3214;--wear-pit:#16110A;--wear-chip:#F0CF7A;--wear-grime:.2}
[data-hw="sith"]{--wear-amount:.4;--wear-edge:12;--wear-rust:#5A0E12;--wear-pit:#050203;--wear-chip:#C0242C}
[data-hw="syndicate"]{--wear-amount:.15;--wear-edge:8;--wear-rust:#1A1A1E;--wear-pit:#050506;--wear-chip:#D4AF37}
[data-hw="royal"]{--wear-amount:.1;--wear-edge:8;--wear-rust:#8A8F96;--wear-pit:#4A4F56;--wear-chip:#FFFFFF}
[data-hw="reef"]{--wear-amount:.45;--wear-edge:14;--wear-rust:#2E6E6A;--wear-pit:#0C2A30;--wear-chip:#9FE8DC;--wear-grime:.2}
[data-hw="order"]{--wear-amount:.08;--wear-edge:8;--wear-rust:#202024;--wear-pit:#000;--wear-chip:#C8C8CC}
[data-hw="scrap"]{--wear-amount:.8;--wear-edge:14;--wear-rust:#7A3A16;--wear-pit:#1E120B;--wear-chip:#B89A86;--wear-drip:.5;--wear-grime:.35}
[data-hw="plasteel"]{--wear-amount:.15;--wear-edge:10;--wear-rust:#7C848D;--wear-pit:#4A5058;--wear-chip:#FFFFFF;--wear-grime:.12}
[data-hw="armory"]{--wear-amount:.5;--wear-edge:10;--wear-rust:#2E302A;--wear-pit:#121310;--wear-chip:#A8AC98;--wear-grime:.25}
[data-hw="mining"]{--wear-amount:.75;--wear-edge:14;--wear-rust:#8A4A1C;--wear-pit:#22160C;--wear-chip:#C89A5A;--wear-drip:.3;--wear-grime:.45}
[data-hw="salvage"]{--wear-amount:.9;--wear-edge:16;--wear-rust:#7A3A16;--wear-pit:#1A100A;--wear-chip:#AEB6B0;--wear-drip:.7;--wear-grime:.4}
]==]

return { script = SCRIPT, css = CSS }
