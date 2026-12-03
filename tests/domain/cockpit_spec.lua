-- Cockpit view rules (src/domain/cockpit.lua, SHIP-02): the heading from two
-- ship positions or a FACE, radar contacts seen through the canopy, and the
-- canopy's right-click menu of rare flight commands.
local cockpit = dofile("src/domain/cockpit.lua")

local function near(a, b) return math.abs(a - b) < 1e-6 end

-- heading(from, to): the unit vector of a move; nil for no move, a tiny one
-- (under MIN_MOVE: rounding in Ship.Info) or anything that is not a position.
local h = cockpit.heading({ x = 0, y = 0, z = 0 }, { x = 0, y = 10, z = 0 })
assert(near(h.x, 0) and near(h.y, 1) and near(h.z, 0))
h = cockpit.heading({ x = 1, y = 1, z = 1 }, { x = 4, y = 5, z = 1 })
assert(near(h.x, 0.6) and near(h.y, 0.8) and h.z == 0)
assert(cockpit.heading({ x = 0, y = 0, z = 0 }, { x = 0.5, y = 0, z = 0 }) == nil, "under MIN_MOVE")
assert(cockpit.heading({ x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 }) == nil)
assert(cockpit.heading(nil, { x = 1, y = 0, z = 0 }) == nil and cockpit.heading({ x = 1, y = 0, z = 0 }, "x") == nil)
assert(cockpit.heading({ x = "a", y = 0, z = 0 }, { x = 1, y = 0, z = 0 }) == nil)

-- toward(dx, dy, dz): the unit vector to a contact (FACE), nil at zero.
h = cockpit.toward(0, 0, -5)
assert(near(h.z, -1))
assert(cockpit.toward(0, 0, 0) == nil and cockpit.toward("a", 1, 1) == nil)

-- bearing(h): the target panel's convention: degrees round from +x toward +y, and elevation.
local b = cockpit.bearing({ x = 0, y = 1, z = 0 })
assert(b.yaw == 90 and b.pitch == 0)
b = cockpit.bearing({ x = -1, y = 0, z = 0 })
assert(b.yaw == 180)
b = cockpit.bearing({ x = 0, y = -0.7071, z = 0.7071 })
assert(b.yaw == 270 and b.pitch == 45)
assert(cockpit.bearing({ x = 0, y = 0, z = 1 }).pitch == 90)

-- project(heading, blips): where each contact shows through the canopy.
-- u/v: -1..1 across the horizontal field of view (FOV degrees), right and up.
local blips = {
  { name = "Ahead", category = "ship", dx = 0, dy = 100, dz = 0, dist = 100, target = false },
  { name = "Right", category = "ship", dx = 50, dy = 100, dz = 0, dist = 112, target = true },
  { name = "Up", category = "planet", dx = 0, dy = 100, dz = 50, dist = 112, target = false },
  { name = "Wide", category = "star", dx = 500, dy = 100, dz = 0, dist = 510, target = false },
  { name = "Behind", category = "ship", dx = 0, dy = -100, dz = 0, dist = 100, target = false },
  { name = "Back left", category = "ship", dx = -30, dy = -100, dz = 0, dist = 104, target = false },
}
local seen = cockpit.project({ x = 0, y = 1, z = 0 }, blips)
assert(#seen == 6)
local t = math.tan(math.rad(cockpit.FOV / 2))
assert(seen[1].name == "Ahead" and seen[1].ahead and seen[1].inView and near(seen[1].u, 0) and near(seen[1].v, 0))
assert(seen[1].category == "ship" and seen[1].dist == 100 and seen[1].target == false)
assert(seen[2].inView and near(seen[2].u, 0.5 / t) and near(seen[2].v, 0) and seen[2].target == true, "right of centre")
assert(seen[3].inView and near(seen[3].u, 0) and near(seen[3].v, 0.5 / t), "above centre")
assert(seen[4].ahead and not seen[4].inView and seen[4].angle == 0, "ahead, outside the field: an edge mark to the right")
assert(not seen[5].ahead and not seen[5].inView and seen[5].angle == 270, "straight behind: the bottom edge")
assert(not seen[6].ahead and seen[6].angle == 180, "behind and left: the left edge")
assert(seen[5].u == nil and seen[4].u == nil, "no canopy point off the field")

-- Looking straight up still has a right and an up (world Y stands in for Z).
seen = cockpit.project({ x = 0, y = 0, z = 1 }, { { name = "Over", category = "ship", dx = 0, dy = 10, dz = 100, dist = 100 } })
assert(seen[1].inView and near(seen[1].u, 0) and math.abs(seen[1].v) > 0)
assert(#cockpit.project(nil, blips) == 0 and #cockpit.project({ x = 0, y = 1, z = 0 }, nil) == 0)
seen = cockpit.project({ x = 0, y = 1, z = 0 }, { { name = "bad" }, { name = "Ahead", dx = 0, dy = 5, dz = 0 } })
assert(#seen == 1 and seen[1].name == "Ahead", "a blip without numbers is skipped")

-- view(state): what the cockpit draws; false off the pilot seat.
-- state: { piloting, space, heading, source, blips, speed = { value, max } | false, scan = { at } }
assert(cockpit.view({ piloting = false, blips = blips }) == false)
assert(cockpit.view(nil) == false)
local v = cockpit.view({ piloting = true, space = true, heading = { x = 0, y = 1, z = 0 }, source = "move",
  blips = blips, speed = { value = 125, max = 250 } })
assert(v.space == true and v.source == "move" and v.hdg.yaw == 90 and v.hdg.pitch == 0)
assert(#v.blips == 6 and v.streak == 0.5)
assert(#v.menu > 0 and #v.contactMenu > 0)
v = cockpit.view({ piloting = true, space = false, blips = blips, speed = false })
assert(v.space == false and v.hdg == false and v.source == false and #v.blips == 0 and v.streak == 0,
  "docked or no heading yet: no projection, nothing invented")
v = cockpit.view({ piloting = true, space = true, heading = { x = 1, y = 0, z = 0 }, source = "face", speed = { value = 999, max = 100 } })
assert(v.streak == 1 and #v.blips == 0 and v.source == "face")
assert(cockpit.view({ piloting = true, space = true, speed = { value = 5, max = 0 } }).streak == 0)

-- The canopy's right-click menu: rare flight commands, each a help syntax.
-- choose(id, name) -> { send = command } | { prefill = "command " } | nil.
local ids = {}
for _, item in ipairs(cockpit.MENU) do ids[item.id] = item end
for _, item in ipairs(cockpit.CONTACT_MENU) do ids[item.id] = item end
assert(cockpit.choose("autotrack").send == "autotrack")
assert(cockpit.choose("headlights").send == "headlights")
assert(cockpit.choose("eject").prefill == "eject ", "risky: put in the command bar, never sent at once")
assert(cockpit.choose("matchvector", "Junker 24").send == "matchvector Junker 24")
assert(cockpit.choose("dock", "Kuat Station").prefill == "dock Kuat Station ")
assert(cockpit.choose("matchvector") == nil, "a contact command needs a contact")
assert(cockpit.choose("matchvector", "bad;name") == nil, "no command stacking")
assert(cockpit.choose("nothing") == nil and cockpit.choose(nil) == nil)
for id, item in pairs(ids) do
  assert(type(item.label) == "string" and item.label ~= "", id)
  assert((item.send ~= nil) ~= (item.prefill ~= nil), id .. ": sends or prefills")
end
-- menu(now): only what can work now (space keys only in space).
local docked = cockpit.menu({ space = false })
for _, item in ipairs(docked) do assert(not ids[item.id].space, item.id .. " is a space command") end
assert(#cockpit.menu({ space = true }) > #docked)
assert(#cockpit.contactMenu({ space = false }) == 0 and #cockpit.contactMenu({ space = true }) > 0)
