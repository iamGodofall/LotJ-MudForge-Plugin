-- UI-19: MudForge's phone layout keeps its own Quick Actions row (Look/Inv/Who/Score)
-- under the deck, and no plugin call hides it (docs/mudforge-feedback.md 2.7). Picking
-- a deck theme on a phone tells the player once, per world, where to turn it off.
-- Ports:
--   narrow       the deck's phone breakpoint in px (src/domain/deck.lua NARROW)
--   width()      the window's width, or nil
--   seen()       true once the tip was shown in this world
--   markSeen()   remembers it
--   note(text)   a line in the RP LOG
--   showLog()    the phone deck turns to the RP LOG pane (the popup shows only over it)
--   popup(text)  the deck's TIP popup over the RP LOG
--   t(key)       the player's language
local M = {}

function M.new(ports)
  local tip = {}

  -- Returns true when the tip was shown.
  function tip.themeChosen()
    local width = ports.width()
    if type(width) ~= "number" or width >= ports.narrow then return false end
    if ports.seen() then return false end
    ports.markSeen()
    local text = ports.t("tip.quickActions")
    ports.note(text)
    ports.showLog()
    ports.popup(text)
    return true
  end

  return tip
end

return M
