-- Plugin settings (FND-06): the switches players can turn on and off, with
-- their defaults. Pure: no host calls. Mirrors the toggles of the upstream
-- lotj-mudlet-ui settings (src/scripts/settings/settings.lua) the plugin implements.
-- name and tip are the English key and tooltip of the deck's AUTO panel.

local LIST = {
  { key = "auto_radar", default = true, label = "radar automático após launch e hyperjump", name = "AUTO RADAR", tip = "Scan the radar by itself after a launch or a hyperspace jump." },
  { key = "auto_tabs", default = true, label = "aba System ao lançar e Map ao sair da nave", name = "AUTO TABS", tip = "Show the ship systems when you launch and the map when you leave the ship." },
  { key = "gag_blanklines", default = false, label = "esconder linhas vazias do jogo", name = "HIDE BLANK LINES", tip = "Hide the empty lines the game sends." },
  { key = "numpad_movement", default = false, label = "andar pelo numpad", name = "NUMPAD WALK", tip = "Walk with the numeric keypad (8 north, 2 south, 5 look...)." },
  { key = "numpad_scanning", default = false, label = "Ctrl+numpad faz scan na direção", name = "NUMPAD SCAN", tip = "Ctrl + numeric keypad scans in that direction." },
  { key = "chat_tab_keys", default = false, label = "Alt+1..0 troca a aba do Comms Hub", name = "CHAT TAB KEYS", tip = "Alt+1..0 switches the Comms Hub tab." },
  { key = "aurebesh", default = true, label = "rótulos das teclas em Aurebesh", name = "AUREBESH", tip = "Key labels written in Aurebesh as well." },
  { key = "clickable_links", default = true, label = "links clicáveis para datanet, changes, mail e note", name = "CLICKABLE LINKS", tip = "Datanet, changes, mail and note references become links you click." },
  { key = "session_log", default = false, label = "log diário da sessão (um arquivo por dia)", name = "SESSION LOG", tip = "Save a log of each day of play, one file per day." },
  { key = "room_panel_gag", default = true, label = "descrição da sala só no painel de sala (ROOM-01)", name = "ROOM CARD ONLY", tip = "The room description shows only on the room card, not in the RP LOG." },
  { key = "automap", default = true, label = "mapear salas novas pelo Room.Info (ROOM-03)", name = "AUTOMAP", tip = "Draw new rooms on the map as you walk." },
  { key = "map_click_walk", default = true, label = "clicar numa sala do mapa anda até ela (ROOM-03)", name = "CLICK TO WALK", tip = "Click a room on the map to walk there." },
  { key = "deck", default = true, label = "tela fixa do console (deck) no lugar dos widgets do MudForge", name = "DECK", tip = "The full-screen console instead of MudForge's own windows (reload to apply)." },
  { key = "deck_hide_known", default = true, label = "o RP LOG esconde o que o deck já mostra (prompt, radar)", name = "HIDE KNOWN LINES", tip = "The RP LOG hides what the deck already shows (prompt, radar rows)." },
}

local BY_KEY = {}
for index, item in ipairs(LIST) do BY_KEY[item.key] = index end

local WORDS = { on = true, sim = true, ["1"] = true, ["true"] = true, ligado = true,
  off = false, ["não"] = false, nao = false, ["0"] = false, ["false"] = false, desligado = false }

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
