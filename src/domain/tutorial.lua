-- Guided tutorial (ONB-01) for players who have never played a MUD. Pure: the
-- steps are data and every transition returns a new progress table.
-- Flow from upstream lotj-mudlet-ui src/scripts/setup/tutorial.lua: a welcome
-- step, Previous/Next, End Tutorial at any step, a farewell, a saved "ran"
-- flag and a command to run it again. The text here is our own; every command
-- a step sends or prefills is a syntax line of the game's help
-- (docs/reference/lotj-commands.json; tests/acceptance/onb_01_spec.lua checks it).
--
-- Action kinds:
--   send    = sends `command` (a help syntax line with no placeholder)
--   prefill = puts `command` in the command line for the player to finish
--   holocron = opens the Holocron on `topic`
--   open    = opens a plugin window (`target`: console, datapad, holocron)

local STEPS = {
  { id = "welcome", title = "BEM-VINDO A LEGENDS OF THE JEDI",
    body = "Um MUD é um jogo de texto: o jogo descreve o lugar e você responde digitando comandos. "
      .. "Este guia mostra o básico em poucos passos. Pule quando quiser; ele volta com lotj-tutorial.",
    actions = {} },
  { id = "look", title = "OLHE EM VOLTA",
    body = "Tudo acontece na linha de comando, embaixo da janela principal. "
      .. "LOOK descreve a sala; EXITS lista as saídas.",
    actions = {
      { kind = "send", label = "LOOK", command = "look", topic = "LOOK", syntax = "look" },
      { kind = "send", label = "EXITS", command = "exits", topic = "EXITS", syntax = "exits" },
    } },
  { id = "move", title = "ANDE PELO MUNDO",
    body = "Para andar, digite a direção: north, south, east, west, up, down, ou só a letra (n, s, e, w). "
      .. "Use uma saída que LOOK ou EXITS mostrou.",
    actions = {
      { kind = "prefill", label = "DIREÇÃO", command = "north", topic = "NORTH", syntax = "north or n" },
      { kind = "holocron", label = "AJUDA: MOVIMENTO", topic = "NORTH" },
    } },
  { id = "self", title = "CONHEÇA SEU PERSONAGEM",
    body = "SCORE mostra sua ficha; INVENTORY o que você carrega; EQUIPMENT o que está vestindo. "
      .. "Vida, movimento e Força também aparecem na barra de status.",
    actions = {
      { kind = "send", label = "SCORE", command = "score", topic = "SCORE", syntax = "score" },
      { kind = "send", label = "INVENTORY", command = "inventory", topic = "INVENTORY", syntax = "inventory" },
      { kind = "send", label = "EQUIPMENT", command = "equipment", topic = "EQUIPMENT", syntax = "equipment" },
    } },
  { id = "talk", title = "FALE COM AS PESSOAS",
    body = "SAY fala com quem está na sala. Dúvidas de iniciante vão no canal NEWBIECHAT: "
      .. "jogadores experientes costumam responder. O Comms Hub junta os canais numa janela.",
    actions = {
      { kind = "prefill", label = "SAY", command = "say ", topic = "SAY", syntax = "say <message>" },
      { kind = "prefill", label = "NEWBIECHAT", command = "newbiechat ", topic = "NEWBIECHAT", syntax = "newbiechat <message>" },
    } },
  { id = "help", title = "PEÇA AJUDA",
    body = "HELP <assunto> abre a ajuda do jogo. O Holocron organiza todos os tópicos por categoria "
      .. "e leva à página oficial.",
    actions = {
      { kind = "prefill", label = "HELP", command = "help ", topic = "HELP", syntax = "help <topic>" },
      { kind = "holocron", label = "HOLOCRON: NOVATOS", topic = "NEWBIE" },
    } },
  { id = "plugin", title = "AS JANELAS DO PLUGIN",
    body = "O console de estações tem uma tecla para cada comando do help, com formulário guiado. "
      .. "O Datapad guarda e envia arquivos. Use [_] para encaixar uma janela e OFF para fechá-la.",
    actions = {
      { kind = "open", label = "CONSOLE", target = "console" },
      { kind = "open", label = "DATAPAD", target = "datapad" },
      { kind = "open", label = "HOLOCRON", target = "holocron" },
    } },
  { id = "farewell", title = "PRONTO PARA A GALÁXIA",
    body = "Leia as regras antes de se aventurar. Se se perder, pergunte no NEWBIECHAT. "
      .. "Para rever este guia, digite lotj-tutorial.",
    actions = {
      { kind = "holocron", label = "REGRAS", topic = "RULES" },
    } },
}

local TOTAL = #STEPS

local function clamp(step)
  step = math.floor(tonumber(step) or 1)
  if step < 1 then return 1 end
  if step > TOTAL then return TOTAL end
  return step
end

-- Saved progress (any table, maybe from an older version) -> clean progress.
local function normalize(saved)
  saved = type(saved) == "table" and saved or {}
  local tried = {}
  if type(saved.tried) == "table" then
    for key, value in pairs(saved.tried) do
      if type(key) == "string" and value == true then tried[key] = true end
    end
  end
  local status = saved.status
  if status ~= "active" and status ~= "skipped" and status ~= "done" then status = "new" end
  return { step = clamp(saved.step), status = status, tried = tried }
end

local function with(progress, changes)
  local copy = { step = progress.step, status = progress.status, tried = {} }
  for key, value in pairs(progress.tried) do copy.tried[key] = value end
  for key, value in pairs(changes) do copy[key] = value end
  return copy
end

local function go(progress, step)
  return with(progress, { step = clamp(step), status = "active" })
end

local function move(progress, delta)
  return go(progress, progress.step + delta)
end

local function skip(progress)
  return with(progress, { status = "skipped" })
end

local function finish(progress)
  return with(progress, { status = "done", step = TOTAL })
end

-- Restart from the welcome step; what was tried stays ticked.
local function restart(progress)
  return with(progress, { step = 1, status = "active" })
end

local function action(progress, index)
  local step = STEPS[progress.step]
  return step.actions[tonumber(index) or 0]
end

-- Tick an action as tried: "look:1".
local function mark(progress, index)
  local picked = action(progress, index)
  if not picked then return progress end
  local copy = with(progress, {})
  copy.tried[STEPS[progress.step].id .. ":" .. index] = true
  return copy
end

-- Plain table for the view.
local function view(progress)
  local step = STEPS[progress.step]
  local actions = {}
  for index, item in ipairs(step.actions) do
    actions[index] = { label = item.label, kind = item.kind, tried = progress.tried[step.id .. ":" .. index] == true }
  end
  return {
    index = progress.step, total = TOTAL, id = step.id, title = step.title, body = step.body,
    first = progress.step == 1, last = progress.step == TOTAL, status = progress.status, actions = actions,
  }
end

-- First load in a world: show it. Closed mid-way: show it again where it was.
local function autoOpen(progress)
  return progress.status == "new" or progress.status == "active"
end

return {
  STEPS = STEPS, normalize = normalize, go = go, move = move, skip = skip, finish = finish,
  restart = restart, action = action, mark = mark, view = view, autoOpen = autoOpen,
}
