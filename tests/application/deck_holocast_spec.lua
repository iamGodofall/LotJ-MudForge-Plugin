-- COMMS-04: broadcasts become holo projections that wait as projector chips
-- until the player dismisses them (src/application/deck.lua).
local rules = dofile("src/domain/deck.lua")
local app = dofile("src/application/deck.lua")
local chat = dofile("src/domain/chat-line.lua")

local published = {}
local deck = app.new({ rules = rules, publish = function(message) published[#published + 1] = message end,
  send = function() return true end, open = function() return true end })
local function last(event)
  for i = #published, 1, -1 do if published[i].event == event then return published[i] end end
end

deck.chat(chat.read("(Private Signal) [Broadcast from Nar Shaddaa] Cheap spice!"), 7)
local cast = last("holocast").cast
assert(cast.id == 1 and cast.from == "Nar Shaddaa" and cast.text == "Cheap spice!" and cast.private == true)
assert(last("tag").id == 7, "the line is still tagged in the RP LOG")
deck.chat(chat.read("(OOC) Pilot: hi"), 8)
assert(last("holocast").cast.id == 1, "other channels do not project")
deck.chat({ channel = "broadcast" })
cast = last("holocast").cast
assert(cast.id == 2 and cast.from == "" and cast.text == "" and cast.private == false, "a bare message still projects")
print("PASS: a broadcast projects with its source, text and private flag")

for i = 3, 9 do deck.chat(chat.read("Broadcasting Network [News]: bulletin " .. i)) end
deck.recast()
local casts = last("holocasts").casts
assert(#casts == 6 and casts[1].id == 9 and casts[6].id == 4, "the last six, newest first")
assert(deck.uncast(9) == true and deck.uncast("8") == true and deck.uncast(99) == false and deck.uncast(nil) == false)
deck.recast()
casts = last("holocasts").casts
assert(#casts == 4 and casts[1].id == 7, "dismissed chips stay gone after a reload")
print("PASS: projector chips are kept until dismissed and posted again on reload")
