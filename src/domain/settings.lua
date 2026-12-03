-- Plugin settings (FND-06): the switches players can turn on and off, with
-- their defaults. Pure: no host calls. Mirrors the toggles of the upstream
-- lotj-mudlet-ui settings (src/scripts/settings/settings.lua) the plugin implements.
-- name and tip are the English key and tooltip of the deck's AUTO panel.

local LIST = {
  { key = "auto_radar", default = true, label = "radar by itself after a launch or hyperjump", name = "AUTO RADAR", tip = "Scan the radar by itself after a launch or a hyperspace jump." },
  { key = "auto_tabs", default = true, label = "System tab on launch, Map tab on leaving the ship", name = "AUTO TABS", tip = "Show the ship systems when you launch and the map when you leave the ship." },
  { key = "gag_blanklines", default = false, label = "hide the game's blank lines", name = "HIDE BLANK LINES", tip = "Hide the empty lines the game sends." },
  { key = "numpad_movement", default = false, label = "walk with the numpad", name = "NUMPAD WALK", tip = "Walk with the numeric keypad (8 north, 2 south, 5 look...)." },
  { key = "numpad_scanning", default = false, label = "Ctrl+numpad scans that way", name = "NUMPAD SCAN", tip = "Ctrl + numeric keypad scans in that direction." },
  { key = "chat_tab_keys", default = false, label = "Alt+1..0 switches the Comms Hub tab", name = "CHAT TAB KEYS", tip = "Alt+1..0 switches the Comms Hub tab." },
  { key = "aurebesh", default = true, label = "key labels in Aurebesh", name = "AUREBESH", tip = "Key labels written in Aurebesh as well." },
  { key = "clickable_links", default = true, label = "clickable links for datanet, changes, mail and note", name = "CLICKABLE LINKS", tip = "Datanet, changes, mail and note references become links you click." },
  { key = "session_log", default = false, label = "daily session log (one file per day)", name = "SESSION LOG", tip = "Save a log of each day of play, one file per day." },
  { key = "room_panel_gag", default = true, label = "room description only on the room card (ROOM-01)", name = "ROOM CARD ONLY", tip = "The room description shows only on the room card, not in the RP LOG." },
  { key = "automap", default = true, label = "map new rooms from Room.Info (ROOM-03)", name = "AUTOMAP", tip = "Draw new rooms on the map as you walk." },
  { key = "map_click_walk", default = true, label = "click a room on the map to walk there (ROOM-03)", name = "CLICK TO WALK", tip = "Click a room on the map to walk there." },
  { key = "deck", default = true, label = "the fixed console screen (deck) in place of MudForge's widgets", name = "DECK", tip = "The full-screen console instead of MudForge's own windows (reload to apply)." },
  { key = "ui_responses", default = false, label = "show every key command's answer in the RP LOG (noisy)", name = "SHOW KEY ANSWERS", tip = "Noisy: under each command a key or button sends, the game's answer (also what the deck keeps off the RP LOG), and key commands no longer share one line. Turn it on when a click seems to do nothing." },
  { key = "deck_hide_known", default = true, label = "the RP LOG hides what the deck already shows (prompt, radar)", name = "HIDE KNOWN LINES", tip = "The RP LOG hides what the deck already shows (prompt, radar rows)." },
  { key = "clean_mode", default = false, label = "clean screen: no wear, rivets, glows or scanlines; the theme's colours stay (UI-14)", name = "CLEAN SCREEN", tip = "Take every decoration off the screen (wear, rivets, ornaments, scanlines, glows) and keep the theme's colours." },
  { key = "reading_aid", default = false, label = "reading aid for dyslexia and ADHD: legible font, wider spacing, no motion, softer text (UI-13)", name = "READING AID", tip = "Easier reading: Atkinson Hyperlegible, wider letter and line spacing, no italics, nothing moving or flickering, less clutter, softer text colours." },
  { key = "offline_translator", default = false, label = "offline translator for pt-BR where the browser has none: a ~73 MB download, once (I18N-04)", name = "OFFLINE TRANSLATOR", tip = "Translate in this browser when it has no translator of its own (MudForge's desktop app, Safari): Mozilla's Bergamot, a ~73 MB download, once, kept in the browser's cache. Off: nothing is downloaded." },
  { key = "data_reports", default = false, label = "note unknown items and ship models to report them yourself (DATA-02)", name = "DATA REPORTS", tip = "Note items and ship models the plugin does not know yet, to send them yourself as a GitHub issue (lotj-data)." },
}

local BY_KEY = {}
for index, item in ipairs(LIST) do BY_KEY[item.key] = index end

local WORDS = { on = true, yes = true, ["1"] = true, ["true"] = true,
  off = false, no = false, ["0"] = false, ["false"] = false }

-- merge(saved): every known key with a boolean value; unknown keys and
-- non-boolean values from old saves are dropped.
local function merge(saved)
  saved = type(saved) == "table" and saved or {}
  local values = {}
  for _, item in ipairs(LIST) do
    local value = saved[item.key]
    if type(value) ~= "boolean" then value = item.default end
    values[item.key] = value
  end
  return values
end

-- parse("on"/"off"/...): true, false or nil.
local function parse(word)
  return WORDS[tostring(word or ""):lower()]
end

local function known(key)
  return BY_KEY[key] ~= nil
end

return { list = LIST, merge = merge, parse = parse, known = known }
