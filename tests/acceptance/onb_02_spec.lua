-- ONB-02 acceptance (delivered by UI-03): the command palette searches the
-- catalog by name and by category (station), fills a key's form, or sends a
-- direct key.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
host.post("lotj-station-console", "search", { query = "radar" })
local hits = host.last("lotj-station-console", "results").list
assert(hits[1].kind == "key" and hits[1].label == "RADAR", "busca por nome")
host.post("lotj-station-console", "search", { query = "course" })
local course = host.last("lotj-station-console", "results").list[1]
assert(course.station == "pilot" and course.title == "PILOT", "category: the command's station")
host.post("lotj-station-console", "press", { id = "nav", index = hits[1].index })
assert(host.sends[1] == "radar", "executar")
host.post("lotj-station-console", "press", { id = "pilot", index = course.index, variant = 1, values = { "1", "2", "3" } })
assert(host.sends[2] == "course 1 2 3", "preencher")
print("PASS: ONB-02 palette by name and station, fill or run")
