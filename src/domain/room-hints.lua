-- Room hints (ROOM-07): the commands a room's text tells the player to type
-- ("typing HAIL by itself", "Use hail hotel", "type 'HAIL (LOCATION)'"),
-- offered as keys. Pure. Only verbs the game knows count
-- (src/domain/command-words.lua, from LotJ's help); directions are left to
-- the exit rows. A phrase with a placeholder ("(LOCATION)", "<ship>")
-- prefills the command bar instead of sending.
-- Three readings, kept in the order they appear in the text:
--   a quoted phrase: 'SCORE STAT', "hail library";
--   after type / use / try / enter: the verb and the words up to a stop word
--   or punctuation ("Use hail hotel to ..." -> hail hotel);
--   a word in capitals: SCORE, RESEARCH RESEARCH.
local MAX, MAX_ARGS, QUOTE_SPAN = 6, 3, 6
local unpack = unpack or table.unpack -- Lua 5.1 and 5.4

local TRIGGERS = { type = true, typing = true, use = true, using = true, try = true, trying = true,
  enter = true, entering = true }
local STOP = { to = true, ["and"] = true, ["or"] = true, by = true, ["for"] = true, ["in"] = true, at = true,
  ["then"] = true, with = true, from = true, on = true, of = true, the = true, a = true, an = true, it = true,
  this = true, that = true, your = true, you = true, again = true, here = true, now = true, itself = true }
local DIRECTIONS = { north = true, south = true, east = true, west = true, up = true, down = true,
  northeast = true, northwest = true, southeast = true, southwest = true,
  n = true, s = true, e = true, w = true, u = true, d = true, ne = true, nw = true, se = true, sw = true }

local function bare(token) return (token:gsub("^[%(%[<'\"]+", ""):gsub("[%.,;:!%?'\"%)%]>]+$", "")) end
local function ends(token) return token:match("[%.,;:!%?]['\"]?$") ~= nil end
local function placeholder(token) return token:match("^[%(<%[]") ~= nil end
local function caps(token) local word = bare(token); return #word >= 2 and word:match("^%u+$") ~= nil end

-- phrase(tokens, from, to, opts): a hint from tokens[from..to], or nil.
-- opts.stops: stop words end it (unquoted); opts.caps: only capitals continue it.
local function phrase(tokens, from, to, words, opts)
  local verb = bare(tokens[from] or ""):lower()
  if not words[verb] or DIRECTIONS[verb] then return nil end
  local args = {}
  local last = ends(tokens[from]) and from or to
  for i = from + 1, last do
    local token = tokens[i]
    if placeholder(token) then return { prefill = verb .. " ", label = verb:upper() .. " ▸" } end
    local word = bare(token)
    if word == "" or #args >= MAX_ARGS or (opts.stops and STOP[word:lower()]) or (opts.caps and not caps(token))
      or not word:match("^[%w'%-]+$") then break end
    args[#args + 1] = word:lower()
    if ends(token) then break end
  end
  local command = table.concat({ verb, unpack(args) }, " ")
  return { command = command, label = command:upper() }
end

-- find(lines, words) -> { { label, command | prefill } }, at most MAX.
local function find(lines, words)
  if type(lines) ~= "table" or type(words) ~= "table" then return {} end
  local text = {}
  for _, line in ipairs(lines) do if type(line) == "string" then text[#text + 1] = line end end
  text = table.concat(text, " "):gsub("[\226][\128][\152\153]", "'"):gsub("[\226][\128][\156\157]", '"'):gsub("`", "'")
  local tokens = {}
  for token in text:gmatch("%S+") do tokens[#tokens + 1] = token end

  local out, seen = {}, {}
  local function keep(hint)
    if hint and not seen[hint.label] and #out < MAX then seen[hint.label] = true; out[#out + 1] = hint end
  end
  local i = 1
  while i <= #tokens do
    local token, quote = tokens[i], tokens[i]:match("^['\"]")
    local closed
    if quote then
      for j = i, math.min(#tokens, i + QUOTE_SPAN) do
        local tail = tokens[j]:gsub("[%.,;:!%?]+$", "")
        if (j > i or #tail > 1) and tail:sub(-1) == quote then closed = j; break end
      end
    end
    if closed then
      keep(phrase(tokens, i, closed, words, {}))
      i = closed + 1
    elseif TRIGGERS[bare(token):lower()] and not ends(token) and tokens[i + 1] and not tokens[i + 1]:match("^['\"]") then
      keep(phrase(tokens, i + 1, #tokens, words, { stops = true }))
      i = i + 1
    elseif caps(token) and #bare(token) >= 3 then
      local hint = phrase(tokens, i, #tokens, words, { stops = true, caps = true })
      keep(hint)
      local _, count = (hint and hint.command or ""):gsub("%S+", "")
      i = i + math.max(1, count)
    else
      i = i + 1
    end
  end
  return out
end

return { find = find, MAX = MAX }
