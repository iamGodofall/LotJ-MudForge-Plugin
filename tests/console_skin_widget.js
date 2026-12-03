// Console skin drag strip (lotj-console-skin.lua GRIP): a drag on the strip
// posts "grip" deltas for Lua to move the bare Navigation / Comms Hub.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");

const listeners = {};
const grip = {
  addEventListener(type, fn) { listeners[type] = fn; },
  setPointerCapture(id) { this.captured = id; },
};
const closer = { listeners: {}, addEventListener(type, fn) { this.listeners[type] = fn; } };
const posted = [];
widgetScript.run("src/adapters/ui/lotj-console-skin.lua", {
  document: { getElementById: id => (id === "lotj-grip" ? grip : id === "lotj-close" ? closer : null) },
  mudforge: { send: (event, data) => posted.push(JSON.parse(JSON.stringify([event, data]))) },
});

listeners.pointermove({ screenX: 50, screenY: 50 });
assert.deepEqual(posted, [], "no drag: nothing sent");
let prevented = false;
listeners.pointerdown({ screenX: 10, screenY: 20, pointerId: 7, preventDefault() { prevented = true; } });
assert.equal(grip.captured, 7);
assert.ok(prevented);
listeners.pointermove({ screenX: 15, screenY: 18 });
listeners.pointermove({ screenX: 15, screenY: 18 });
assert.deepEqual(posted, [["grip", { dx: 5, dy: -2 }]], "one delta; no movement sends nothing");
listeners.pointerup({});
listeners.pointermove({ screenX: 40, screenY: 40 });
assert.equal(posted.length, 1, "released: no drag");
delete grip.setPointerCapture;
listeners.pointerdown({ screenX: 0, screenY: 0, pointerId: 1, preventDefault() {} });
listeners.pointermove({ screenX: 1, screenY: 0 });
assert.deepEqual(posted[1], ["grip", { dx: 1, dy: 0 }], "works without pointer capture");
console.log("PASS: the bare windows' drag strip posts grip deltas");

// The strip's ✕ closes the pad (QA-05, 2026-12-03: the Comms Hub had no close control).
let stopped = 0;
closer.listeners.pointerdown({ stopPropagation() { stopped++; } });
assert.equal(stopped, 1, "pressing ✕ never starts a drag");
closer.listeners.click({});
assert.deepEqual(posted[posted.length - 1], ["close", {}]);
console.log("PASS: the bare windows' strip has a close key");
