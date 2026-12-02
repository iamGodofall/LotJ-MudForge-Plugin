-- QA-08 acceptance placeholder for QA-03. Generated from the roadmap card;
-- when work on the card starts, replace the pending() call with real
-- assertions that fail first (TDD). This file is never regenerated.
local pending = dofile("tests/support/pending.lua")
pending("QA-03", "Check Radar, Proximity and Ship.Info in flight", {
  "capture a full Radar and Proximity answer and a `Ship.Info` packet with no private data. Confirm position, altitude, types, selection, system change and that the terminal is kept. If the format differs, add a fixture and fix the parser on its own branch.",
})
