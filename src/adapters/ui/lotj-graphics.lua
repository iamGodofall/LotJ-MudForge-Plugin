-- lotj-graphics.lua
-- Graphics through established libraries, loaded from the jsDelivr CDN as ES
-- modules (a widget's iframe may import them; checked live in the web client
-- 2.0.6923, 2026-12-02):
--   three.js 0.170 (+ OrbitControls, CSS2DRenderer): the 3D holo map (in the
--     deck and in the HOLOMAP window) and the 3D radar. Rooms are closed, lit
--     boxes; the library sorts depth, so no wall shows through.
--   simplex-noise 4, inside a CSS Paint API worklet ("lotj-wear"): every
--     panel and key paints its own wear at its own size, in its culture's
--     material (--wear-style): rust for scrap, mining and salvage; scuffed
--     hulls; polished plate; temple sandstone; hammered beskar; Sith obsidian
--     cracks; Black Sun glass; Hutt gilt; Mon Calamari nacre; droid-foundry
--     hex cells. The browser repaints it whenever the element changes size,
--     so each screen size gets its own drawing. The theme sets how worn (--wear-*).
--     Beskar also paints "lotj-grain": Damascus contour waves (--grain-*).
--   fitty 2: a key's label shrinks to fit its key.
--   Lucide 0.468: icons for the map's places (a room's symbol letter).
-- The page gets window.LotjGfx; a page whose libraries fail keeps working
-- without them (map and radar say they are offline, labels keep their size).

local SCRIPT = [==[<script>
(function () {
  var CDN = "https://cdn.jsdelivr.net/npm/";
  var URLS = {
    three: CDN + "three@0.170.0/+esm",
    orbit: CDN + "three@0.170.0/examples/jsm/controls/OrbitControls.js/+esm",
    labels: CDN + "three@0.170.0/examples/jsm/renderers/CSS2DRenderer.js/+esm",
    noise: CDN + "simplex-noise@4.0.3/+esm",
    fitty: CDN + "fitty@2.4.2/+esm",
    icons: CDN + "lucide@0.468.0/+esm",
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
    function fade(c) { return /^#[0-9a-f]{6}$/i.test(c) ? c + "00" : "rgba(0,0,0,0)"; }
    // ---- Shared strokes for the materials. ----
    function grimeBelow(ctx, w, h, grime) {
      if (grime <= 0) return;
      var shade = ctx.createLinearGradient(0, h * 0.45, 0, h);
      shade.addColorStop(0, "rgba(0,0,0,0)");
      shade.addColorStop(1, "rgba(0,0,0," + grime + ")");
      ctx.fillStyle = shade;
      ctx.fillRect(0, 0, w, h);
    }
    function edgeWear(ctx, w, h, o, strength) {
      var round = (w + h) * 2;
      ctx.fillStyle = o.chip;
      for (var i = 0; i < round; i += 1) {
        var worn = unit(i / 37 + o.s, 2.2) * 0.7 + unit(i / 5, o.s) * 0.3 - (0.78 - o.amount * 0.3);
        if (worn <= 0) continue;
        var p = along(i, w, h);
        ctx.globalAlpha = Math.min(0.5, worn * 2.5) * strength;
        ctx.fillRect(Math.min(p[0], w - 1.5), Math.min(p[1], h - 1.5), 1.5, 1.5);
      }
    }
    function scratch(ctx, w, h, o, alpha, per) {
      ctx.globalAlpha = alpha;
      ctx.strokeStyle = o.chip;
      ctx.lineWidth = 0.7;
      for (var i = 0; i < Math.round(w * h / per * o.amount); i++) {
        var sx = unit(i * 2.1, o.s) * w, sy = unit(o.s, i * 2.1) * h, ang = noise(i, o.s + 9) * Math.PI, sl = 6 + 26 * unit(i, 5.5);
        ctx.beginPath();
        ctx.moveTo(sx, sy);
        ctx.lineTo(sx + Math.cos(ang) * sl, sy + Math.sin(ang) * sl);
        ctx.stroke();
      }
    }
    function sheen(ctx, w, h, light, alpha, s) {
      // The seed moves the band, so two plates side by side catch the light apart.
      var at = 0.25 + 0.3 * unit(s || 0, 1.9), g = ctx.createLinearGradient(0, 0, w, h);
      g.addColorStop(0, fade(light));
      g.addColorStop(at, light);
      g.addColorStop(Math.min(1, at + 0.22), fade(light));
      ctx.globalAlpha = alpha;
      ctx.fillStyle = g;
      ctx.fillRect(0, 0, w, h);
    }
    function spots(w, h, o, count, size) {
      // count points round the edge, irregular, each with its own radius.
      var round = (w + h) * 2, out = [];
      for (var i = 0; i < count; i++) {
        var p = along(((i + 0.5 + 0.45 * noise(o.s, i * 2.3)) / count * round + round) % round, w, h);
        out.push([p[0], p[1], size * (0.5 + 0.8 * unit(i * 0.7, o.s)), o.s + 20 + i * 2.9, 1, 1]);
      }
      return out;
    }
    // ---- Materials: how each culture's hardware ages (--wear-style). ----
    // rust (the default) is below in paint(): only scrap, mining and salvage use it.
    var MATERIALS = {
      // A used hull: chipped paint at the corners, carbon scoring, scratches. No rust.
      scuff: function (ctx, w, h, o) {
        grimeBelow(ctx, w, h, o.grime);
        spots(w, h, o, 2 + Math.round((w + h) / 140 * o.amount), o.reach * 1.6).forEach(function (q) {
          var soot = ctx.createRadialGradient(q[0], q[1], 0, q[0], q[1], q[2]);
          soot.addColorStop(0, o.pit);
          soot.addColorStop(1, fade(o.pit));
          ctx.globalAlpha = 0.35;
          ctx.fillStyle = soot;
          ctx.fillRect(q[0] - q[2], q[1] - q[2], q[2] * 2, q[2] * 2);
        });
        ctx.globalAlpha = 0.55;
        ctx.fillStyle = o.chip;
        [[0, 0], [w, 0], [w, h], [0, h]].forEach(function (c, k) { blob(ctx, [c[0], c[1], o.reach * 0.45, o.s + k * 3.1, 1, 1], 1, o.s + k); });
        edgeWear(ctx, w, h, o, 1);
        scratch(ctx, w, h, o, 0.22, 5000);
      },
      // Kept and polished (Republic, Naboo, Empire, First Order, shipyards): a sheen, a lit top edge, plating seams.
      polish: function (ctx, w, h, o) {
        sheen(ctx, w, h, o.chip, 0.1 + o.amount * 0.5, o.s);
        ctx.globalAlpha = 0.35;
        ctx.fillStyle = o.chip;
        ctx.fillRect(0, 0, w, 1);
        ctx.globalAlpha = 0.4;
        ctx.fillStyle = o.pit;
        ctx.fillRect(0, h - 1, w, 1);
        var seams = Math.round(o.seams);
        if (seams > 0 && w > 80) {
          ctx.lineWidth = 1;
          for (var i = 1; i <= seams; i++) {
            var x = Math.round(w * i / (seams + 1)) + 0.5;
            ctx.globalAlpha = 0.3;
            ctx.strokeStyle = o.pit;
            ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, h); ctx.stroke();
            ctx.globalAlpha = 0.25;
            ctx.strokeStyle = o.chip;
            ctx.beginPath(); ctx.moveTo(x + 1, 0); ctx.lineTo(x + 1, h); ctx.stroke();
          }
        }
      },
      // Temple sandstone: a fine grain, soft strata, edges worn round.
      stone: function (ctx, w, h, o) {
        var n = Math.min(1400, Math.round(w * h / 60 * (0.4 + o.amount)));
        for (var i = 0; i < n; i++) {
          var light = unit(i * 0.91, o.s) > 0.5;
          ctx.globalAlpha = 0.1 + 0.18 * unit(o.s, i * 1.37);
          ctx.fillStyle = light ? o.chip : o.pit;
          ctx.beginPath();
          ctx.arc(unit(i * 1.31, o.s + 2) * w, unit(o.s + 4, i * 1.13) * h, 0.4 + 0.7 * unit(i, o.s * 2), 0, Math.PI * 2);
          ctx.fill();
        }
        ctx.globalAlpha = 0.1;
        ctx.strokeStyle = o.pit;
        ctx.lineWidth = 1;
        for (var b = 1; b <= 2 && h > 30; b++) {
          var y = h * b / 3;
          ctx.beginPath();
          ctx.moveTo(0, y);
          for (var x = 8; x <= w; x += 8) ctx.lineTo(x, y + noise(x / 60, o.s + b) * 3);
          ctx.stroke();
        }
        edgeWear(ctx, w, h, o, 0.8);
      },
      // Hand-forged beskar: hammer dents, lit above and shaded below, and bright scratches.
      hammer: function (ctx, w, h, o) {
        var n = Math.min(30, 1 + Math.round(w * h / 9000 * (0.5 + o.amount * 3)));
        for (var i = 0; i < n; i++) {
          var x = unit(i * 1.7, o.s) * w, y = unit(o.s, i * 1.9) * h, r = Math.max(3, Math.min(w, h) * (0.08 + 0.12 * unit(i, o.s + 3)));
          [[o.chip, -0.35, 0.3], [o.pit, 0.35, 0.35]].forEach(function (side) {
            var g = ctx.createRadialGradient(x + r * side[1], y + r * side[1], 0, x + r * side[1], y + r * side[1], r);
            g.addColorStop(0, side[0]);
            g.addColorStop(1, fade(side[0]));
            ctx.globalAlpha = side[2];
            ctx.fillStyle = g;
            ctx.fillRect(x - r * 1.5, y - r * 1.5, r * 3, r * 3);
          });
        }
        edgeWear(ctx, w, h, o, 0.7);
        scratch(ctx, w, h, o, 0.28, 4000);
      },
      // Sith obsidian: a dark gloss and cracks glowing from the edges.
      crack: function (ctx, w, h, o) {
        sheen(ctx, w, h, "#FFFFFF", 0.05, o.s);
        var n = Math.max(1, Math.min(6, Math.round((w + h) / 160 * (1 + o.amount * 3))));
        for (var i = 0; i < n; i++) {
          var p = along(unit(i * 2.7, o.s) * (w + h) * 2, w, h), pts = [p], ang = Math.atan2(h / 2 - p[1], w / 2 - p[0]);
          var step = Math.max(3, Math.min(w, h) * 0.12);
          for (var k = 0; k < 5; k++) {
            ang += noise(i * 3.1 + k, o.s) * 0.9;
            var last = pts[pts.length - 1];
            pts.push([Math.max(0, Math.min(w, last[0] + Math.cos(ang) * step)), Math.max(0, Math.min(h, last[1] + Math.sin(ang) * step))]);
          }
          [[3, 0.18], [0.8, 0.85]].forEach(function (pass) {
            ctx.globalAlpha = pass[1];
            ctx.lineWidth = pass[0];
            ctx.strokeStyle = o.chip;
            ctx.beginPath();
            pts.forEach(function (q, j) { ctx[j ? "lineTo" : "moveTo"](q[0], q[1]); });
            ctx.stroke();
          });
        }
      },
      // Black Sun glass: reflections and a neon edge. Nothing scratched.
      glass: function (ctx, w, h, o) {
        [[0.12, 0.1], [0.3, 0.04]].forEach(function (band, k) {
          var x = w * (band[0] + 0.25 * unit(o.s, k)), g = ctx.createLinearGradient(x, 0, x + w * band[1] + h, h);
          g.addColorStop(0, "rgba(255,255,255,0)");
          g.addColorStop(0.5, "rgba(255,255,255,0.08)");
          g.addColorStop(1, "rgba(255,255,255,0)");
          ctx.globalAlpha = 1;
          ctx.fillStyle = g;
          ctx.beginPath();
          ctx.moveTo(x, 0); ctx.lineTo(x + w * band[1], 0); ctx.lineTo(x + w * band[1] - h * 0.6, h); ctx.lineTo(x - h * 0.6, h);
          ctx.closePath();
          ctx.fill();
        });
        ctx.fillStyle = o.chip;
        ctx.globalAlpha = 0.55;
        ctx.fillRect(0, 0, w, 1);
        ctx.globalAlpha = 0.12;
        ctx.fillRect(0, 0, w, 3);
      },
      // Hutt palace: gold filigree curling in the corners, swamp grime along the bottom.
      gilt: function (ctx, w, h, o) {
        grimeBelow(ctx, w, h, o.grime);
        ctx.globalAlpha = 0.3;
        ctx.fillStyle = o.rust;
        spots(w, h, o, 2 + Math.round(w / 90), o.reach).forEach(function (q, k) {
          blob(ctx, [unit(k * 1.3, o.s) * w, h, q[2], q[3], 1.6, 0.5], 1, q[3]);
        });
        var r = Math.max(4, Math.min(o.reach * 1.3, Math.min(w, h) * 0.4));
        ctx.globalAlpha = 0.55;
        ctx.strokeStyle = o.chip;
        ctx.lineWidth = 1;
        [[0, 0, 1, 1], [w, 0, -1, 1], [w, h, -1, -1], [0, h, 1, -1]].forEach(function (c) {
          ctx.beginPath();
          ctx.moveTo(c[0] + c[2] * 2, c[1] + c[3] * r);
          ctx.quadraticCurveTo(c[0] + c[2] * 2, c[1] + c[3] * 2, c[0] + c[2] * r, c[1] + c[3] * 2);
          ctx.stroke();
          ctx.beginPath();
          ctx.moveTo(c[0] + c[2] * r * 0.5, c[1] + c[3] * 5);
          ctx.quadraticCurveTo(c[0] + c[2] * r * 0.5, c[1] + c[3] * r * 0.5, c[0] + c[2] * 5, c[1] + c[3] * r * 0.5);
          ctx.stroke();
        });
        edgeWear(ctx, w, h, o, 0.5);
      },
      // Mon Calamari shell: soft iridescent nacre bands, smooth as coral.
      nacre: function (ctx, w, h, o) {
        var area = w * h, step = area <= 30000 ? 3 : area <= 200000 ? 5 : 7;
        for (var y = 0; y < h; y += step) {
          for (var x = 0; x < w; x += step) {
            var t = Math.sin((noise(x / 140 + o.s, y / 90) + 1) * 3 * Math.PI);
            if (Math.abs(t) < 0.3) continue;
            ctx.globalAlpha = Math.abs(t) * (0.05 + o.amount * 0.12);
            ctx.fillStyle = t > 0 ? o.chip : o.rust;
            ctx.fillRect(x, y, step, step);
          }
        }
        sheen(ctx, w, h, o.chip, 0.12, o.s);
      },
      // Separatist droid foundry: hexagonal cells pressed into the plate, oil stains.
      foundry: function (ctx, w, h, o) {
        grimeBelow(ctx, w, h, o.grime);
        if (w * h > 3000) {
          var r = Math.max(6, Math.min(14, Math.min(w, h) / 5)), dx = r * Math.sqrt(3);
          ctx.globalAlpha = 0.14;
          ctx.strokeStyle = o.pit;
          ctx.lineWidth = 1;
          // The seed shifts the grid, so neighbouring plates are not stamped alike.
          var ox = -unit(o.s, 3.3) * dx, oy = -unit(3.3, o.s) * r * 1.5;
          for (var row = 0, y = oy; y < h + r; row++, y += r * 1.5) {
            for (var x = ox + (row % 2 ? dx / 2 : 0); x < w + dx; x += dx) {
              ctx.beginPath();
              for (var k = 0; k <= 6; k++) {
                var a = Math.PI / 3 * k + Math.PI / 6;
                ctx[k ? "lineTo" : "moveTo"](x + Math.cos(a) * r, y + Math.sin(a) * r);
              }
              ctx.stroke();
            }
          }
        }
        ctx.globalAlpha = 0.35;
        ctx.fillStyle = o.pit;
        var stains = 1 + Math.round(o.amount * 3);
        for (var i = 0; i < stains; i++) {
          blob(ctx, [unit(i * 2.3, o.s) * w, h * (0.5 + 0.5 * unit(o.s, i)), Math.max(3, o.reach * 0.9), o.s + i * 4.1, 1.4, 0.8], 1, o.s + i);
        }
        edgeWear(ctx, w, h, o, 0.8);
      },
    };
    return class {
      static get inputProperties() {
        return ["--wear-amount", "--wear-edge", "--wear-rust", "--wear-pit", "--wear-chip", "--wear-drip", "--wear-grime", "--wear-seed", "--wear-style", "--wear-seams"];
      }
      paint(ctx, size, props) {
        var w = size.width, h = size.height, amount = num(props, "--wear-amount", 0);
        if (amount <= 0 || w < 4 || h < 4) return;
        var s = num(props, "--wear-seed", 0) * 0.37, i, p;
        var reach = Math.max(2, Math.min(num(props, "--wear-edge", 14) * (0.5 + amount), Math.min(w, h) * 0.3));
        var rust = colour(props, "--wear-rust", "#6E3A1C"), pit = colour(props, "--wear-pit", "#1E1410");
        var chip = colour(props, "--wear-chip", "#C8C2B4"), drip = num(props, "--wear-drip", 0), grime = num(props, "--wear-grime", 0);
        var material = MATERIALS[colour(props, "--wear-style", "rust")];
        if (material && Object.prototype.hasOwnProperty.call(MATERIALS, colour(props, "--wear-style", "rust"))) {
          material(ctx, w, h, { amount: amount, s: s, reach: reach, rust: rust, pit: pit, chip: chip, grime: grime, seams: num(props, "--wear-seams", 0) });
          ctx.globalAlpha = 1;
          return;
        }
        var clear = fade(rust);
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
  // ---- Grain: hand-forged beskar (MANDALORIAN). ----------------------------
  // grainPainter(createNoise2D) -> a painter for Damascus steel: a soft sheen,
  // then broad bands of light and dark steel that flow and fold across the
  // plate (a low-frequency noise field warped by itself, shaded by a sine, so
  // each cell differs from the next by a little: no speckle). Like
  // wearPainter it runs inside the worklet.
  function grainPainter(createNoise2D) {
    var state = 11;
    var noise = createNoise2D(function () { state = (state * 1664525 + 1013904223) % 4294967296; return state / 4294967296; });
    function num(props, name, fallback) { var v = parseFloat(String(props.get(name) || "")); return isNaN(v) ? fallback : v; }
    function colour(props, name, fallback) { return String(props.get(name) || "").trim() || fallback; }
    return class {
      static get inputProperties() { return ["--grain-amount", "--grain-dark", "--grain-light", "--grain-bands", "--wear-seed"]; }
      paint(ctx, size, props) {
        var w = size.width, h = size.height, amount = num(props, "--grain-amount", 0);
        if (amount <= 0 || w < 4 || h < 4) return;
        var s = num(props, "--wear-seed", 0) * 0.37, bands = num(props, "--grain-bands", 2);
        var dark = colour(props, "--grain-dark", "#0E1012"), light = colour(props, "--grain-light", "#C9D2D8");
        var area = w * h, step = area <= 30000 ? 2 : area <= 200000 ? 3 : 4; // a big plate gets bigger cells, so a repaint stays quick
        // A soft sheen across the plate.
        var sheen = ctx.createLinearGradient(0, 0, w, h);
        sheen.addColorStop(0, "rgba(0,0,0,0)");
        sheen.addColorStop(0.45, light);
        sheen.addColorStop(1, "rgba(0,0,0,0)");
        ctx.globalAlpha = amount * 0.35;
        ctx.fillStyle = sheen;
        ctx.fillRect(0, 0, w, h);
        for (var y = 0; y < h; y += step) {
          for (var x = 0; x < w; x += step) {
            var u = (x + s * 40) / 900, v = (y - s * 30) / 900, warp = noise(u * 0.8, v * 0.8) * 0.9;
            var t = Math.sin(((noise(u + warp * 0.5, v + warp * 0.6) + 1) * bands + u * 0.8) * Math.PI * 2);
            var a = Math.abs(t) * amount;
            if (a < 0.02) continue;
            ctx.fillStyle = t > 0 ? light : dark;
            ctx.globalAlpha = t > 0 ? a * 0.7 : a;
            ctx.fillRect(x, y, step, step);
          }
        }
        ctx.globalAlpha = 1;
      }
    };
  }
  // The worklet module: simplex-noise, the painters, registerPaint.
  function wearModule() {
    return 'import { createNoise2D } from "' + URLS.noise + '";\n' +
      "var wearPainter = " + wearPainter.toString() + ";\n" +
      'registerPaint("lotj-wear", wearPainter(createNoise2D));\n' +
      "var grainPainter = " + grainPainter.toString() + ";\n" +
      'registerPaint("lotj-grain", grainPainter(createNoise2D));\n';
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

  // ---- Place icons (Lucide). ------------------------------------------------
  // A room's map symbol is a letter (src/domain/holomap.lua LEGEND); it shows
  // as an icon. Where a letter means several places, the room's name picks one.
  // [match in the room name, Lucide icon, place key (I18N-02: place.<key>)].
  var PLACES = {
    H: [["", "BedDouble", "hotel"]],
    B: [["bacta", "HeartPulse", "bacta"], ["bank", "Landmark", "bank"], ["broadcast", "Radio", "broadcast"]],
    L: [["librar", "BookOpen", "library"], ["locker", "Archive", "locker"], ["lift", "ChevronsUpDown", "lift"]],
    T: [["", "ArrowUpDown", "turbolift"]],
    W: [["", "Wrench", "workshop"]],
    P: [["", "Package", "package"]],
  };
  // word(key, vars): the page's text (LotjI18n, from the UI kit); the key on a page without it.
  function word(key, vars) { return typeof LotjI18n === "object" ? LotjI18n.t(key, vars) : key; }
  // places(symbol, name): a room's place (its name picks among several);
  // without a name, every place the letter stands for (the legend).
  function places(symbol, name) {
    var list = PLACES[symbol] || [["", "MapPin", "other"]], low = String(name || "").toLowerCase();
    if (name === undefined) return list;
    var named = list.filter(function (p) { return p[0] && low.indexOf(p[0]) >= 0; });
    return (named.length ? named : list).slice(0, 1);
  }
  // icon(el, symbol, name): the place's icon in el (the letter until Lucide
  // arrives, and offline); its title names the place.
  function icon(el, symbol, name) {
    var list = places(symbol, name);
    el.textContent = symbol;
    el.title = list.map(function (p) { return word("place." + p[2], { symbol: symbol }); }).join(" / ");
    return lib("icons").then(function (m) {
      el.textContent = "";
      list.forEach(function (p) {
        var svg = m.createElement(m[p[1]]);
        svg.setAttribute("width", "1em");
        svg.setAttribute("height", "1em");
        svg.setAttribute("aria-hidden", "true");
        el.appendChild(svg);
      });
      return true;
    }, function () { return false; });
  }
  // placeLegend(el): one row per place: its icon and its name.
  function placeLegend(el) {
    el.textContent = "";
    Object.keys(PLACES).forEach(function (symbol) {
      PLACES[symbol].forEach(function (p) {
        var row = document.createElement("span"), mark = document.createElement("i"), label = document.createElement("span");
        row.className = "place-row";
        mark.className = "place-icon";
        icon(mark, symbol, p[0] || p[2]);
        row.appendChild(mark);
        label.textContent = word("place." + p[2]);
        row.appendChild(label);
        el.appendChild(row);
      });
    });
  }

  // ---- 3D views (three.js): the holo map and the radar. ---------------------
  // view3d(stage, opts): a WebGL canvas, a label layer on top (CSS2D) that takes
  // the pointer, a lit scene and an orbit camera (drag pans, right-drag turns,
  // wheel zooms). A click (not a drag) on one of v.picks calls
  // opts.onPick(userData); hover titles the stage with opts.name(userData).
  // opts.onMenu(userData, at), when given: a right click (not a drag) or a long
  // press of a finger on a pick opens its menu at the pointer instead.
  // opts.onReady() once three.js is in, opts.onFail() if it never comes.
  function view3d(stage, opts) {
    var v = { ready: false, failed: false, picks: [], group: null }, down = null, LabelObject;
    v.paint = function () { v.renderer.render(v.scene, v.camera); v.labels.render(v.scene, v.camera); };
    function resize() {
      var w = stage.clientWidth || 300, h = stage.clientHeight || 200;
      v.renderer.setSize(w, h); v.labels.setSize(w, h);
      v.camera.aspect = w / h; v.camera.updateProjectionMatrix();
      v.paint();
    }
    v.tag = function (text, cls, at) {
      var div = document.createElement("div");
      div.className = cls; div.textContent = text;
      var o = new LabelObject(div);
      o.position.copy(at);
      return o;
    };
    v.material = function (color, extra) {
      return new v.T.MeshStandardMaterial(Object.assign({ color: color, roughness: 0.55, metalness: 0.25 }, extra || {}));
    };
    // begin(): a fresh group (the old one and its labels freed); end(): show it.
    v.begin = function () {
      if (v.group) {
        v.scene.remove(v.group);
        v.group.traverse(function (o) {
          if (o.geometry) o.geometry.dispose();
          if (o.material) o.material.dispose();
          if (o.element) o.element.remove();
        });
      }
      v.picks = [];
      v.group = new v.T.Group();
      return v.group;
    };
    v.end = function () { v.scene.add(v.group); v.paint(); };
    v.zoom = function (factor) {
      if (!v.ready) return;
      var offset = v.camera.position.clone().sub(v.controls.target).multiplyScalar(factor);
      v.camera.position.copy(v.controls.target).add(offset);
      v.controls.update();
    };
    v.turn = function (angle) {
      if (!v.ready) return;
      var offset = v.camera.position.clone().sub(v.controls.target).applyAxisAngle(new v.T.Vector3(0, 1, 0), angle);
      v.camera.position.copy(v.controls.target).add(offset);
      v.controls.update();
    };
    function pick(event) {
      var r = v.labels.domElement.getBoundingClientRect();
      var ray = new v.T.Raycaster();
      ray.setFromCamera(new v.T.Vector2((event.clientX - r.left) / r.width * 2 - 1, -(event.clientY - r.top) / r.height * 2 + 1), v.camera);
      var hit = ray.intersectObjects(v.picks)[0];
      return hit ? hit.object.userData : null;
    }
    libs(["three", "orbit", "labels"]).then(function (m) {
      var T = v.T = m[0];
      LabelObject = m[2].CSS2DObject;
      v.renderer = new T.WebGLRenderer({ antialias: true, alpha: true });
      v.renderer.setPixelRatio(window.devicePixelRatio || 1);
      v.renderer.domElement.className = "holo-gl";
      stage.appendChild(v.renderer.domElement);
      v.labels = new m[2].CSS2DRenderer();
      v.labels.domElement.className = "holo-hit";
      stage.appendChild(v.labels.domElement);
      v.scene = new T.Scene();
      v.camera = new T.PerspectiveCamera(38, 1, 1, 8000);
      v.scene.add(new T.AmbientLight(0xffffff, 0.75));
      var sun = new T.DirectionalLight(0xffffff, 1.7);
      sun.position.set(-60, 140, -90);
      v.scene.add(sun);
      var controls = v.controls = new m[1].OrbitControls(v.camera, v.labels.domElement);
      controls.mouseButtons = { LEFT: T.MOUSE.PAN, MIDDLE: T.MOUSE.DOLLY, RIGHT: T.MOUSE.ROTATE };
      controls.touches = { ONE: T.TOUCH.PAN, TWO: T.TOUCH.DOLLY_ROTATE };
      controls.screenSpacePanning = false;
      controls.maxPolarAngle = 1.4;
      controls.minDistance = 12;
      controls.maxDistance = 3000;
      controls.addEventListener("change", v.paint);
      var hit = v.labels.domElement, press = null, held = false;
      function far(e) { return !down || Math.abs(e.clientX - down.x) + Math.abs(e.clientY - down.y) > 4; }
      function release() { if (press) clearTimeout(press); press = null; }
      hit.addEventListener("pointerdown", function (e) {
        down = { x: e.clientX, y: e.clientY };
        held = false;
        release();
        if (opts.onMenu && e.pointerType === "touch" && typeof setTimeout === "function") {
          press = setTimeout(function () {
            press = null;
            var found = down ? pick({ clientX: down.x, clientY: down.y }) : null;
            if (!found) return;
            held = true;
            opts.onMenu(found, { clientX: down.x, clientY: down.y });
          }, 500);
        }
      });
      hit.addEventListener("pointerup", function (e) {
        var found = far(e) ? null : pick(e), wasHeld = held;
        down = null;
        held = false;
        release();
        if (!found || wasHeld) return;
        if (e.button === 2) { if (opts.onMenu) opts.onMenu(found, e); }
        else opts.onPick(found);
      });
      hit.addEventListener("pointermove", function (e) {
        if (down && far(e)) release();
        var found = down ? null : pick(e);
        hit.title = found ? opts.name(found) : "";
        hit.style.cursor = found ? "pointer" : "grab";
      });
      if (window.ResizeObserver) new window.ResizeObserver(resize).observe(stage);
      v.ready = true;
      resize();
      opts.onReady();
    }, function () {
      v.failed = true;
      opts.onFail();
    });
    return v;
  }

  // layout(view): the holomap view (src/domain/holomap.lua: nodes with grid
  // points gx, gy, z; links; trail; floor; current) as the holo map draws it:
  // { gap, floors, corridors, lifts, rooms, trail }. Floors stand gap units
  // apart, enough that the widest one never hides the next.
  function layout(map) {
    var nodes = (map && map.nodes) || [], byNum = {}, floors = {}, z0 = map && map.floor || 0, gap = 24;
    var zOf = function (n) { return n.z !== undefined && n.z !== null ? n.z : z0; };
    var at = function (n) { return { gx: n.gx, gy: n.gy, z: zOf(n) }; };
    nodes.forEach(function (n) {
      byNum[n.num] = n;
      var z = zOf(n), f = floors[z] || (floors[z] = { z: z, far: z !== z0, x1: n.gx, x2: n.gx, y1: n.gy, y2: n.gy });
      f.x1 = Math.min(f.x1, n.gx); f.x2 = Math.max(f.x2, n.gx); f.y1 = Math.min(f.y1, n.gy); f.y2 = Math.max(f.y2, n.gy);
    });
    var list = Object.keys(floors).map(function (z) { return floors[z]; }).sort(function (a, b) { return a.z - b.z; });
    list.forEach(function (f) { gap = Math.max(gap, Math.max(f.x2 - f.x1, f.y2 - f.y1) * 10 / 3); });
    var corridors = [], lifts = [];
    ((map && map.links) || []).forEach(function (l) {
      var a = byNum[l.from], b = byNum[l.to];
      if (a && b) (l.vertical ? lifts : corridors).push({ a: at(a), b: at(b), far: l.far === true || zOf(a) !== z0 });
    });
    return { gap: gap, floors: list, corridors: corridors, lifts: lifts,
      rooms: nodes.map(function (n) {
        var r = at(n);
        r.num = n.num; r.name = n.name; r.here = n.num === map.current; r.far = r.z !== z0; r.up = n.up === true; r.down = n.down === true;
        if (n.symbol) { r.symbol = n.symbol; r.color = n.color || null; }
        return r;
      }),
      trail: ((map && map.trail) || []).filter(function (t) { return byNum[t.from] && byNum[t.to]; })
        .map(function (t) { return { a: at(byNum[t.from]), b: at(byNum[t.to]), age: t.age }; }) };
  }

  // holo(stage, opts) -> view3d + { draw(layout), home(point, gap) }: the 3D map.
  // Rooms are closed, lit boxes; floors are plates gap units apart. opts.colors()
  // -> { room, edge, here, hereEdge, line, plate, trail }; opts.onWalk(vnum), opts.onFail().
  var U = 10, HALF = 3.1, TALL = 4.2;
  function holo(stage, opts) {
    var want = { layout: null, home: null };
    var v = view3d(stage, { onFail: opts.onFail,
      onPick: function (room) { opts.onWalk(room.vnum); },
      name: function (room) { return room.name + " · #" + room.vnum; },
      onReady: function () {
        if (want.layout) v.draw(want.layout);
        if (want.home) v.home(want.home.point, want.home.gap);
      } });
    function spot(p, up, gap) { return new v.T.Vector3(p.gx * U, p.z * gap + (up || 0), p.gy * U); }
    v.draw = function (layout) {
      want.layout = layout;
      if (!v.ready) return;
      var T = v.T, c = opts.colors(), gap = layout.gap, group = v.begin();
      layout.floors.forEach(function (f) {
        var w = (f.x2 - f.x1 + 1.24) * U, d = (f.y2 - f.y1 + 1.24) * U, geo = new T.BoxGeometry(w, 0.4, d);
        var plate = new T.Mesh(geo, v.material(c.plate, { transparent: true, opacity: f.far ? 0.06 : 0.14, depthWrite: false }));
        plate.position.set((f.x1 + f.x2) / 2 * U, f.z * gap - 0.2, (f.y1 + f.y2) / 2 * U);
        group.add(plate);
        var rim = new T.LineSegments(new T.EdgesGeometry(geo), new T.LineBasicMaterial({ color: c.edge, transparent: true, opacity: f.far ? 0.35 : 0.8 }));
        rim.position.copy(plate.position);
        group.add(rim);
        group.add(v.tag(word("deck.map.floor", { floor: f.z > 0 ? "+" + f.z : String(f.z) }), "holo-tag" + (f.far ? " far" : ""),
          new T.Vector3((f.x1 - 0.62) * U, f.z * gap, (f.y1 - 0.62) * U)));
      });
      layout.corridors.forEach(function (l) {
        var a = spot(l.a, 0.4, gap), b = spot(l.b, 0.4, gap), len = a.distanceTo(b);
        var bar = new T.Mesh(new T.BoxGeometry(len, 0.5, 0.9), v.material(c.line, { emissive: c.line, emissiveIntensity: 0.4, transparent: l.far, opacity: l.far ? 0.35 : 1 }));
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
        var box = new T.Mesh(geo, v.material(colour, { emissive: colour, emissiveIntensity: r.here ? 0.45 : 0.15 }));
        if (r.far) box.material.color.multiplyScalar(0.45);
        box.position.copy(spot(r, TALL / 2, gap));
        box.userData = { vnum: r.num, name: r.name };
        v.picks.push(box);
        group.add(box);
        var edges = new T.LineSegments(new T.EdgesGeometry(geo), new T.LineBasicMaterial({ color: r.here ? c.hereEdge : c.edge }));
        edges.position.copy(box.position);
        group.add(edges);
        if (r.up) group.add(v.tag("▲", "holo-tag stair", spot(r, TALL + 1.5, gap)));
        if (r.down) group.add(v.tag("▼", "holo-tag stair", spot(r, TALL + 1.5, gap)));
        if (r.symbol) {
          var sym = v.tag("", "holo-tag sym" + (r.far ? " far" : ""), spot(r, TALL + 4, gap));
          if (r.color) sym.element.style.color = r.color;
          icon(sym.element, r.symbol, r.name);
          group.add(sym);
        }
      });
      layout.trail.forEach(function (t) {
        var line = new T.Line(new T.BufferGeometry().setFromPoints([spot(t.a, TALL + 0.6, gap), spot(t.b, TALL + 0.6, gap)]),
          new T.LineDashedMaterial({ color: c.trail, dashSize: 1.5, gapSize: 2.5, transparent: true, opacity: [0, 0.9, 0.55, 0.25][t.age] || 0.25 }));
        line.computeLineDistances();
        group.add(line);
      });
      v.end();
    };
    // home(point, gap): the RECENTER view on a grid point: close in, turned 45°, tilted.
    v.home = function (point, gap) {
      want.home = { point: point, gap: gap };
      if (!v.ready) return;
      var target = spot(point, 0, gap);
      v.controls.target.copy(target);
      v.camera.position.copy(target).add(new v.T.Vector3(48, 62, 48));
      v.controls.update();
    };
    // follow(point, gap) -> true when it moved: after a move, the camera slides
    // (same zoom and turn) onto your room, but only once the room has left the
    // central part of the view (MAP-03, live 2026-12-03). Before three.js
    // arrives, the map will start on that room.
    var CENTRE = 0.5;
    v.follow = function (point, gap) {
      if (!v.ready) { want.home = { point: point, gap: gap }; return false; }
      var target = spot(point, 0, gap), seen = target.clone().project(v.camera);
      if (Math.abs(seen.x) <= CENTRE && Math.abs(seen.y) <= CENTRE) return false;
      var shift = target.sub(v.controls.target);
      v.controls.target.add(shift);
      v.camera.position.add(shift);
      v.controls.update();
      return true;
    };
    return v;
  }

  // radar(stage, opts) -> view3d + { draw(contacts, range) }: the ship's radar
  // in 3D. Our ship (an arrow) sits in a range disc; each contact stands on a
  // stem from the disc to its height (Δz); the target is a cube in a ring,
  // planets and stations are green. contacts: { name, label, dx, dy, dz,
  // target, world }; opts.colors() -> { ring, us, ship, world, target };
  // opts.onLock(name) on a click, opts.onMenu(name, at) on a right click or a
  // long press, opts.onFail().
  var REACH = 60;
  function radar(stage, opts) {
    var want = null;
    var v = view3d(stage, { onFail: opts.onFail,
      onPick: function (blip) { opts.onLock(blip.name); },
      onMenu: function (blip, at) { if (opts.onMenu) opts.onMenu(blip.name, at); },
      name: function (blip) { return blip.name; },
      onReady: function () {
        v.camera.position.set(0, 74, 120);
        v.controls.update();
        if (want) v.draw(want.contacts, want.range);
      } });
    v.draw = function (contacts, range) {
      want = { contacts: contacts, range: range };
      if (!v.ready) return;
      var T = v.T, c = opts.colors(), group = v.begin();
      var disc = new T.Mesh(new T.CircleGeometry(REACH, 72), new T.MeshBasicMaterial({ color: c.ring, transparent: true, opacity: 0.06, side: T.DoubleSide, depthWrite: false }));
      disc.rotation.x = -Math.PI / 2;
      group.add(disc);
      [1, 0.62, 0.3].forEach(function (k, i) {
        var ring = new T.Mesh(new T.RingGeometry(REACH * k - 0.35, REACH * k, 96), new T.MeshBasicMaterial({ color: c.ring, transparent: true, opacity: i ? 0.35 : 0.8, side: T.DoubleSide }));
        ring.rotation.x = -Math.PI / 2;
        group.add(ring);
      });
      group.add(v.tag(String(range), "holo-tag rng", new T.Vector3(REACH + 3, 0, 0)));
      var us = new T.Mesh(new T.ConeGeometry(2.2, 6, 3), v.material(c.us, { emissive: c.us, emissiveIntensity: 0.4 }));
      us.rotation.x = -Math.PI / 2;
      group.add(us);
      // Live 2026-12-08: contacts on one bearing wrote their names over each other.
      // A label that would meet one already placed moves up a line.
      var placed = [], LINE = 5, NEAR = 14;
      function free(x, y, z) {
        for (var moved = true; moved;) {
          moved = false;
          for (var i = 0; i < placed.length; i++) {
            var p = placed[i];
            if (Math.abs(p.x - x) < NEAR && Math.abs(p.z - z) < NEAR && Math.abs(p.y - y) < LINE) { y = p.y + LINE; moved = true; }
          }
        }
        placed.push({ x: x, y: y, z: z });
        return y;
      }
      contacts.forEach(function (k) {
        var colour = k.target ? c.target : k.world ? c.world : c.ship;
        var x = k.dx / range * REACH, z = -k.dy / range * REACH, y = Math.max(-REACH * 0.6, Math.min(REACH * 0.6, k.dz / range * REACH));
        group.add(new T.Line(new T.BufferGeometry().setFromPoints([new T.Vector3(x, 0, z), new T.Vector3(x, y, z)]),
          new T.LineBasicMaterial({ color: colour, transparent: true, opacity: 0.7 })));
        var foot = new T.Mesh(new T.RingGeometry(0.6, 1.1, 16), new T.MeshBasicMaterial({ color: colour, side: T.DoubleSide }));
        foot.rotation.x = -Math.PI / 2;
        foot.position.set(x, 0, z);
        group.add(foot);
        var blip = new T.Mesh(k.target ? new T.BoxGeometry(3, 3, 3) : new T.SphereGeometry(k.world ? 2.4 : 1.6, 16, 12),
          v.material(colour, { emissive: colour, emissiveIntensity: 0.5 }));
        blip.position.set(x, y, z);
        blip.userData = { name: k.name };
        v.picks.push(blip);
        group.add(blip);
        if (k.target) {
          var lock = new T.Mesh(new T.RingGeometry(4, 4.6, 32), new T.MeshBasicMaterial({ color: colour, side: T.DoubleSide }));
          lock.rotation.x = -Math.PI / 2;
          lock.position.copy(blip.position);
          group.add(lock);
        }
        group.add(v.tag(k.label, "holo-tag blip" + (k.target ? " target" : k.world ? " world" : ""), new T.Vector3(x, free(x, y + 4, z), z)));
      });
      v.end();
    };
    return v;
  }

  window.LotjGfx = { lib: lib, wearPainter: wearPainter, grainPainter: grainPainter, wearModule: wearModule, wear: wear, fit: fit, icon: icon, placeLegend: placeLegend, layout: layout, holo: holo, radar: radar };
})();
</script>]==]

local CSS = [==[
/* lotj-graphics: the map's canvas and its label layer fill the stage. */
.holo-gl,.holo-hit{position:absolute;inset:0;width:100%;height:100%}
.holo-hit{cursor:grab;touch-action:none;isolation:isolate}
.holo-tag{font:9px var(--mono);color:var(--holo-dim,#6FA8C8);pointer-events:none;white-space:nowrap}
.holo-tag.far{opacity:.6}.holo-tag.stair{color:var(--holo-trail,#9fe6ff);font-size:11px}.holo-tag.sym{display:flex;align-items:center;justify-content:center;width:22px;height:22px;
  border-radius:50%;border:1.5px solid currentColor;background:rgba(2,8,14,.78);box-shadow:0 0 7px currentColor;
  font:bold 11px var(--mono);color:var(--holo-trail,#9fe6ff)}
.holo-tag.sym svg{width:14px;height:14px}
.place-row{display:flex;align-items:center;gap:6px}.place-icon{display:inline-flex;font-style:normal}
.place-icon svg{width:13px;height:13px}
.holo-tag.rng{color:var(--muted,#8a8a8a)}.holo-tag.blip{color:var(--amber,#F0B13A)}.holo-tag.blip.target{color:var(--red,#E5484D)}.holo-tag.blip.world{color:var(--green,#3FB950)}
/* Wear: every panel and key paints its own wear at its own size (the
   lotj-wear worklet). Each theme sets its material (--wear-style), how worn,
   and in what colours; only scrap, mining and salvage rust. */
:where(.panel,.casing){position:relative;isolation:isolate}
.panel::before,.casing::before{content:"";position:absolute;inset:0;z-index:-1;pointer-events:none;border-radius:inherit;
  background-image:paint(lotj-wear)}
.dk::after{background-image:paint(lotj-wear)}
.dk{--wear-edge:5}
[data-hw="freighter"]{--wear-amount:.45;--wear-edge:12;--wear-rust:#5A4A30;--wear-pit:#17130D;--wear-chip:#B8B09A;--wear-grime:.25;--wear-style:scuff}
[data-hw="senate"]{--wear-amount:.12;--wear-edge:8;--wear-rust:#8C939C;--wear-pit:#5C636C;--wear-chip:#FFFFFF;--wear-style:polish}
[data-hw="temple"]{--wear-amount:.12;--wear-edge:10;--wear-rust:#5E4A32;--wear-pit:#2A2118;--wear-chip:#D9BE8C;--wear-style:stone}
[data-hw="droid"]{--wear-amount:.4;--wear-edge:12;--wear-rust:#7A5220;--wear-pit:#1C130A;--wear-chip:#D69A3A;--wear-grime:.3;--wear-style:foundry}
[data-hw="bridge"]{--wear-amount:.12;--wear-edge:8;--wear-rust:#2A2E33;--wear-pit:#101215;--wear-chip:#9AA2AC;--wear-style:polish}
[data-hw="rebel"]{--wear-amount:.55;--wear-edge:12;--wear-rust:#3A3530;--wear-pit:#141210;--wear-chip:#C9C4BA;--wear-grime:.3;--wear-style:scuff}
[data-hw="beskar"]{--wear-amount:.1;--wear-edge:10;--wear-rust:#2A2C30;--wear-pit:#0C0D0F;--wear-chip:#E2E6EA;--wear-style:hammer}
[data-hw="beskar"]{--grain-amount:.3;--grain-dark:#08090A;--grain-light:#C9D2D8;--grain-bands:2}
/* Without the CSS Paint API (WebKit, Firefox) the paint() layers drop out. Beskar's frame,
   top plate and screen rims keep a smooth, unruled steel of plain gradients. */
@supports not (background-image:paint(lotj-wear)){
[data-hw="beskar"] :is(.deck){background-image:radial-gradient(ellipse 70% 45% at 25% 30%,#AEB8C01F,transparent 70%),
  radial-gradient(ellipse 60% 70% at 80% 65%,#0000004D,transparent 70%),radial-gradient(ellipse 50% 35% at 60% 10%,#AEB8C014,transparent 70%)}
[data-hw="beskar"] :is(.top){background-image:linear-gradient(100deg,#2A2E32 0%,#4A5056 30%,#2A2E32 55%,#3E4348 80%,#26292C 100%)}
[data-hw="beskar"] .screen::before,[data-hw="beskar"] .holo::before{background-image:linear-gradient(135deg,#9AA3AB,#3A3E42 40%,#B8C2CA 65%,#4A5056)}
}
[data-hw="palace"]{--wear-amount:.35;--wear-edge:12;--wear-rust:#3E3214;--wear-pit:#16110A;--wear-chip:#F0CF7A;--wear-grime:.2;--wear-style:gilt}
[data-hw="sith"]{--wear-amount:.4;--wear-edge:12;--wear-rust:#5A0E12;--wear-pit:#050203;--wear-chip:#C0242C;--wear-style:crack}
[data-hw="syndicate"]{--wear-amount:.15;--wear-edge:8;--wear-rust:#1A1A1E;--wear-pit:#050506;--wear-chip:#D4AF37;--wear-style:glass}
[data-hw="royal"]{--wear-amount:.1;--wear-edge:8;--wear-rust:#8A8F96;--wear-pit:#4A4F56;--wear-chip:#FFFFFF;--wear-style:polish}
[data-hw="reef"]{--wear-amount:.45;--wear-edge:14;--wear-rust:#2E6E6A;--wear-pit:#0C2A30;--wear-chip:#9FE8DC;--wear-grime:.2;--wear-style:nacre}
[data-hw="order"]{--wear-amount:.08;--wear-edge:8;--wear-rust:#202024;--wear-pit:#000;--wear-chip:#C8C8CC;--wear-style:polish}
[data-hw="scrap"]{--wear-amount:.8;--wear-edge:14;--wear-rust:#7A3A16;--wear-pit:#1E120B;--wear-chip:#B89A86;--wear-drip:.5;--wear-grime:.35;--wear-style:rust}
[data-hw="plasteel"]{--wear-amount:.15;--wear-edge:10;--wear-rust:#7C848D;--wear-pit:#4A5058;--wear-chip:#FFFFFF;--wear-grime:.12;--wear-style:polish;--wear-seams:3}
[data-hw="armory"]{--wear-amount:.5;--wear-edge:10;--wear-rust:#2E302A;--wear-pit:#121310;--wear-chip:#A8AC98;--wear-grime:.25;--wear-style:scuff}
[data-hw="mining"]{--wear-amount:.75;--wear-edge:14;--wear-rust:#8A4A1C;--wear-pit:#22160C;--wear-chip:#C89A5A;--wear-drip:.3;--wear-grime:.45;--wear-style:rust}
[data-hw="salvage"]{--wear-amount:.9;--wear-edge:16;--wear-rust:#7A3A16;--wear-pit:#1A100A;--wear-chip:#AEB6B0;--wear-drip:.7;--wear-grime:.4;--wear-style:rust}
]==]

return { script = SCRIPT, css = CSS }
