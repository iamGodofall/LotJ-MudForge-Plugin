-- Comlink lines and the `comlinks` command (src/domain/comlinks.lua, COMMS-02).
-- Line shapes from upstream lotj-mudlet-ui src/triggers/comlink-info/triggers.json.
local comlinks = dofile("src/domain/comlinks.lua")

local seen = comlinks.read("You tune a sleek comlink (Humming) to channel 1234.")
assert(seen.name == "a sleek comlink" and seen.channel == 1234 and seen.encryption == nil, "tune")
seen = comlinks.read("You set 'a sleek comlink' to encryption code 77.")
assert(seen.name == "a sleek comlink" and seen.encryption == 77 and seen.channel == nil, "encryption, quotes removed")
seen = comlinks.read('Current comlink now: "a wrist comlink" (2) Frequency: 55 Encryption: 9')
assert(seen.name == "a wrist comlink" and seen.channel == 55 and seen.encryption == 9, "comlink status")
seen = comlinks.read("a wrist comlink Frequency:12 Encryption:0")
assert(seen.name == "a wrist comlink" and seen.channel == 12 and seen.encryption == 0)
seen = comlinks.read("<worn on wrist>      a wrist comlink (Channel: 300) (Code: 42)")
assert(seen.name == "a wrist comlink" and seen.channel == 300 and seen.encryption == 42, "equipment")
seen = comlinks.read("<held>  a cheap comlink (Channel: 7)")
assert(seen.name == "a cheap comlink" and seen.channel == 7 and seen.encryption == nil, "equipment, no code")
seen = comlinks.read("You tune a cheap comlink to channel abc.")
assert(seen.channel == 0, "a channel that is not a number is 0, as upstream")
for _, line in ipairs({ "You tune  to channel 5.", "Hello there", "", 42 }) do
  assert(comlinks.read(line) == nil, tostring(line))
end
assert(comlinks.read(nil) == nil)

-- register keeps what it does not get, and returns a new table.
local store = comlinks.register({}, { name = "a wrist comlink", channel = 55 })
assert(store["a wrist comlink"].channel == 55 and store["a wrist comlink"].encryption == 0)
local more = comlinks.register(store, { name = "a wrist comlink", encryption = 9 })
assert(more["a wrist comlink"].channel == 55 and more["a wrist comlink"].encryption == 9)
assert(store["a wrist comlink"].encryption == 0, "the old store is not changed")
assert(comlinks.register(more, { name = "a wrist comlink", channel = 55 }) == nil, "nothing new: nil")
more = comlinks.register(more, { name = "Holo", channel = 1 })

-- list is sorted by name and shaped for the Comms Hub.
local rows = comlinks.list(more)
assert(#rows == 2 and rows[1].name == "a wrist comlink" and rows[2].name == "Holo", "sorted, ignoring case")
assert(rows[1].channel == 55 and rows[1].encryption == 9 and rows[1].note == nil)

-- load drops junk from old saves.
local loaded = comlinks.load({ ok = { channel = 3, encryption = "4", note = "base" }, bad = "x", [5] = { channel = 1 },
  partial = { channel = "x" } })
assert(loaded.ok.channel == 3 and loaded.ok.encryption == 4 and loaded.ok.note == "base")
assert(loaded.bad == nil and loaded[5] == nil and loaded.partial.channel == 0 and loaded.partial.encryption == 0)
assert(next(comlinks.load(nil)) == nil)

-- The `comlinks` command.
local unchanged, lines = comlinks.command(more, "")
assert(unchanged == nil and lines[1] == "a wrist comlink · canal 55 · código 9" and lines[2] == "Holo · canal 1 · código 0")
unchanged, lines = comlinks.command({}, "list")
assert(unchanged == nil and lines[1] == "nenhum comlink guardado")
local changed
changed, lines = comlinks.command(more, 'note wrist "Segredo do clã"')
assert(changed["a wrist comlink"].note == "Segredo do clã" and lines[1] == "nota em a wrist comlink: Segredo do clã")
unchanged, lines = comlinks.command(changed, "list")
assert(lines[1] == "a wrist comlink · canal 55 · código 9 · nota: Segredo do clã")
unchanged, lines = comlinks.command(changed, "notes")
assert(#lines == 1 and lines[1] == "a wrist comlink · canal 55 · código 9 · nota: Segredo do clã")
unchanged, lines = comlinks.command(more, "notes")
assert(lines[1] == "nenhum comlink com nota")
changed, lines = comlinks.command(changed, "note segredo")
assert(changed["a wrist comlink"].note == nil and lines[1] == "nota removida de a wrist comlink", "matches the note too")
unchanged, lines = comlinks.command(changed, "note nothing here")
assert(unchanged == nil and lines[1] == "comlink não encontrado: nothing")
changed, lines = comlinks.command(changed, "delete HOLO")
assert(changed.Holo == nil and changed["a wrist comlink"] and lines[1] == "comlink removido: Holo")
unchanged, lines = comlinks.command(changed, "delete zzz")
assert(unchanged == nil and lines[1] == "comlink não encontrado: zzz")
changed, lines = comlinks.command(more, "reset")
assert(next(changed) == nil and lines[1] == "comlinks apagados")
for _, bad in ipairs({ "delete", "note", "bogus" }) do
  unchanged, lines = comlinks.command(more, bad)
  assert(unchanged == nil and lines == comlinks.USAGE, bad)
end
unchanged, lines = comlinks.command(more, nil)
assert(unchanged == nil and lines[1]:find("canal 55"))
print("PASS: comlink lines, register, list, load and the comlinks command")
