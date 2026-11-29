-- Comlinks per character (src/application/comlinks.lua, COMMS-02).
local rules = dofile("src/domain/comlinks.lua")
local application = dofile("src/application/comlinks.lua")

local saved, published, saveResult = nil, {}, true
local function new(initial)
  return application.new({
    rules = rules,
    load = function() return initial end,
    save = function(all) saved = all; return saveResult end,
    publish = function(rows) published[#published + 1] = rows end,
  })
end

local app = new({ Kira = { ["a wrist comlink"] = { channel = 55, encryption = 9 } }, junk = "x" })
assert(app.readLine("You tune a wrist comlink to channel 7.") == false, "no character yet: nothing stored")
assert(app.command("list")[1] == "personagem ainda não conhecido (Char.Info)")
assert(app.observeInfo("bad") == false and app.observeInfo({}) == false and app.observeInfo({ name = "" }) == false)
assert(#published == 0)

assert(app.observeInfo({ name = "Kira" }) == true)
assert(#published == 1 and published[1][1].name == "a wrist comlink" and published[1][1].channel == 55, "loaded for Kira")
assert(app.observeInfo({ name = "Kira", level = 3 }) == false, "same character: no redraw")
assert(app.readLine("Hello") == false and app.readLine("a wrist comlink Frequency:55 Encryption:9") == false)
assert(saved == nil, "unchanged lines are not saved")

assert(app.readLine("You tune a wrist comlink to channel 7.") == true)
assert(saved.Kira["a wrist comlink"].channel == 7 and saved.Kira["a wrist comlink"].encryption == 9)
assert(saved.junk == nil, "junk from old saves is dropped")
assert(published[#published][1].channel == 7)

assert(app.observeInfo({ name = "Rex" }) == true)
assert(#published[#published] == 0, "another character has its own list")
assert(app.readLine("<held>  a cheap comlink (Channel: 3) (Code: 1)") == true)
assert(saved.Rex["a cheap comlink"].channel == 3 and saved.Kira["a wrist comlink"].channel == 7, "both kept")
assert(#app.rows() == 1)

local lines = app.command("note cheap \"Rex's squad\"")
assert(lines[1] == "nota em a cheap comlink: Rex's squad" and saved.Rex["a cheap comlink"].note == "Rex's squad")
assert(app.command("list")[1]:find("nota: Rex's squad", 1, true))
saveResult = false
lines = app.command("reset")
assert(lines[1] == "comlinks apagados" and lines[2] == "não salvo: os comlinks valem só nesta sessão")
assert(#app.rows() == 0)

-- A new start reads what was saved.
saveResult = true
app = new(saved)
app.observeInfo({ name = "Kira" })
assert(app.rows()[1].channel == 7)
app = new(nil)
app.observeInfo({ name = "Kira" })
assert(#app.rows() == 0)
print("PASS: comlinks are kept per character, saved per world and published to the hub")
