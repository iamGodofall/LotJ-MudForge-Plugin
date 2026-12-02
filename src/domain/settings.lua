-- Plugin settings (FND-06): the switches players can turn on and off, with
-- their defaults. Pure: no host calls. Mirrors the toggles of the upstream
-- lotj-mudlet-ui settings (src/scripts/settings/settings.lua) the plugin implements.

local LIST = {
  { key = "auto_radar", default = true, label = "radar automático após launch e hyperjump" },
  { key = "auto_tabs", default = true, label = "aba System ao lançar e Map ao sair da nave" },
  { key = "gag_blanklines", default = false, label = "esconder linhas vazias do jogo" },
  { key = "numpad_movement", default = false, label = "andar pelo numpad" },
  { key = "numpad_scanning", default = false, label = "Ctrl+numpad faz scan na direção" },
  { key = "chat_tab_keys", default = false, label = "Alt+1..0 troca a aba do Comms Hub" },
  { key = "aurebesh", default = true, label = "rótulos das teclas em Aurebesh" },
  { key = "clickable_links", default = true, label = "links clicáveis para datanet, changes, mail e note" },
  { key = "session_log", default = false, label = "log diário da sessão (um arquivo por dia)" },
  { key = "room_panel_gag", default = true, label = "descrição da sala só no painel de sala (ROOM-01)" },
  { key = "automap", default = true, label = "mapear salas novas pelo Room.Info (ROOM-03)" },
  { key = "map_click_walk", default = true, label = "clicar numa sala do mapa anda até ela (ROOM-03)" },
  { key = "deck", default = true, label = "tela fixa do console (deck) no lugar dos widgets do MudForge" },
  { key = "deck_hide_known", default = true, label = "o RP LOG esconde o que o deck já mostra (prompt, radar)" },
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
