-- Portuguese command words (I18N-03). Pure. A player who chose pt-BR types
-- the command word in Portuguese and the game gets the LotJ command in
-- English: "olhar" -> "look", "dizer Oi" -> "say Oi" (the rest of the line is
-- kept as typed; I18N-04 translates free text). Only whole words, no single
-- letters, accents optional, any case. tests/domain/pt_commands_spec.lua checks
-- the table against docs/reference/lotj-commands.json: every target is a LotJ
-- command, and no Portuguese word is a LotJ command or an abbreviation of one,
-- so an English line is never taken for Portuguese.

local WORDS = {
  -- Looking and talking
  olhar = "look", examinar = "examine", procurar = "search", quem = "who", ficha = "score",
  inventario = "inventory", equipamento = "equipment", ajuda = "help", salvar = "save",
  dizer = "say", falar = "say", gritar = "yell", sussurrar = "whisper", msg = "tell",
  -- Objects
  pegar = "get", largar = "drop", vestir = "wear", dar = "give", comer = "eat", beber = "drink",
  empunhar = "wield", consertar = "repair",
  -- Posture and fighting
  dormir = "sleep", acordar = "wake", descansar = "rest", levantar = "stand", sentar = "sit",
  seguir = "follow", fugir = "flee", matar = "kill", atacar = "kill",
  -- Moving
  norte = "north", sul = "south", leste = "east", oeste = "west", nordeste = "northeast",
  noroeste = "northwest", sudeste = "southeast", sudoeste = "southwest", subir = "up", descer = "down",
  abrir = "open", fechar = "close", destrancar = "unlock", trancar = "lock", entrar = "enter", sair = "leave",
  -- Trade
  comprar = "buy", vender = "sell", listar = "list", depositar = "deposit", sacar = "withdraw",
  -- Ships
  decolar = "launch", pousar = "land", embarcar = "board", desembarcar = "leaveship", pilotar = "pilot",
  calcular = "calculate", curso = "course", velocidade = "speed", hiperespaco = "hyperspace",
  mirar = "target", disparar = "fire", encarar = "face",
  -- Skills
  pesquisar = "research", praticar = "practice", estudar = "study", refletir = "ponder", meditar = "meditate",
}

-- The accented letters a player may type, folded to plain ones (UTF-8).
local FOLD = { ["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["é"] = "e", ["ê"] = "e", ["í"] = "i",
  ["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["ú"] = "u", ["ç"] = "c", ["Á"] = "a", ["É"] = "e", ["Í"] = "i",
  ["Ó"] = "o", ["Ú"] = "u", ["Ç"] = "c", ["Ã"] = "a", ["Õ"] = "o", ["Ê"] = "e", ["Â"] = "a", ["Ô"] = "o" }

local function fold(word)
  return (word:gsub("[\195][\128-\191]", function(letter) return FOLD[letter] or letter end):lower())
end

-- translate(line) -> the English line, or nil when the first word is not one of ours.
local function translate(line)
  if type(line) ~= "string" then return nil end
  local lead, word, rest = line:match("^(%s*)(%S+)(.*)$")
  local english = word and WORDS[fold(word)]
  if not english then return nil end
  return lead .. english .. rest
end

-- I18N-04: the commands whose words are free text a player writes (the text,
-- not the command, is machine-translated). target = how many words after the
-- command name who it goes to (never translated).
local SPEECH = { say = 0, yell = 0, ooc = 0, emote = 0, clantalk = 0, tell = 1, whisper = 1, sayto = 1, reply = 0 }

-- speech(line) -> { command, target, text } when the line is a free-text command
-- (its command word in English or Portuguese) with text after it, else nil.
local function speech(line)
  if type(line) ~= "string" then return nil end
  local word, rest = line:match("^%s*(%S+)%s*(.-)%s*$")
  if not word then return nil end
  local command = WORDS[fold(word)] or word:lower()
  local targets = SPEECH[command]
  if not targets then return nil end
  local target = ""
  if targets == 1 then
    target, rest = rest:match("^(%S*)%s*(.-)$")
  end
  if rest == "" then return nil end
  return { command = command, target = target, text = rest }
end

-- english(word) -> the LotJ command a Portuguese word stands for, or nil.
local function english(word) return type(word) == "string" and WORDS[fold(word)] or nil end

return { WORDS = WORDS, SPEECH = SPEECH, translate = translate, english = english, fold = fold, speech = speech }
