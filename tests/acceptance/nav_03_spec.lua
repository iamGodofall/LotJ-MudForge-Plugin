-- QA-08 acceptance placeholder for NAV-03. Generated from the roadmap card;
-- when work on the card starts, replace the pending() call with real
-- assertions that fail first (TDD). This file is never regenerated.
local pending = dofile("tests/support/pending.lua")
pending("NAV-03", "Complete radar parity with real readings", {
  "replay flight fixtures into the plugin, test the controls, and only build Proximity once there is a checkable sample. Flight actions are planned separately.",
})
