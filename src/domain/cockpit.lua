-- Cockpit view rules (SHIP-02). Pure.
-- In the pilot seat the deck shows the view out of the canopy: the contacts of
-- the last RADAR seen along the ship's heading. Ship.Info sends no heading, so
-- it is estimated from two positions (the ship moved) or set by a FACE; with
-- neither, nothing is projected (no invented direction).
-- Rare flight commands live on the canopy's right-click menu instead of keys;
-- each is a LotJ help syntax (docs/reference/lotj-commands.json). Risky ones
-- are put in the command bar, never sent at once.
local atan2 = math.atan2 or math.atan -- MudForge and 5.1: atan2; 5.4: atan(y, x)

local FOV = 70     -- horizontal field of view of the canopy, degrees
local MIN_MOVE = 1 -- a smaller move is Ship.Info rounding, not a heading

local function number(v) return type(v) == "number" and v or nil end

local function unit(x, y, z)
  x, y, z = number(x), number(y), number(z)
  if not (x and y and z) then return nil end
  local length = math.sqrt(x * x + y * y + z * z)
  if length == 0 then return nil end
  return { x = x / length, y = y / length, z = z / length }, length
end

-- heading(from, to): the unit vector of the move from one position to the next.
local function heading(from, to)
  if type(from) ~= "table" or type(to) ~= "table" then return nil end
  local dx, dy, dz = number(to.x), number(to.y), number(to.z)
  local fx, fy, fz = number(from.x), number(from.y), number(from.z)
  if not (dx and dy and dz and fx and fy and fz) then return nil end
  local h, length = unit(dx - fx, dy - fy, dz - fz)
  if not h or length < MIN_MOVE then return nil end
  return h
end

-- toward(dx, dy, dz): the unit vector to a contact (the ship FACEs it).
local function toward(dx, dy, dz)
  return (unit(dx, dy, dz))
end

local function round(n) return math.floor(n + 0.5) end

-- bearing(h): { yaw, pitch } in whole degrees, as the target panel shows them.
local function bearing(h)
  local flat = math.sqrt(h.x * h.x + h.y * h.y)
  return { yaw = round(math.deg(atan2(h.y, h.x))) % 360, pitch = round(math.deg(atan2(h.z, flat))) }
end

local function cross(a, b)
  return { x = a.y * b.z - a.z * b.y, y = a.z * b.x - a.x * b.z, z = a.x * b.y - a.y * b.x }
end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end

-- project(h, blips): each radar contact (src/domain/deck.lua radar: dx, dy, dz)
-- seen along h: { name, category, dist, target, ahead, inView, u, v, angle }.
-- u, v: -1..1 across the field of view, right and up (inView only); angle:
-- degrees from the right edge counter-clockwise, for an edge mark (off the view).
local function project(h, blips)
  local out = {}
  if type(h) ~= "table" or type(blips) ~= "table" then return out end
  local up = math.abs(h.z) > 0.99 and { x = 0, y = 1, z = 0 } or { x = 0, y = 0, z = 1 }
  local right = unit(cross(h, up).x, cross(h, up).y, cross(h, up).z)
  local top = cross(right, h)
  local t = math.tan(math.rad(FOV / 2))
  for _, blip in ipairs(blips) do
    local d = { x = number(blip.dx), y = number(blip.dy), z = number(blip.dz) }
    if d.x and d.y and d.z then
      local x, y, z = dot(d, right), dot(d, top), dot(d, h)
      local seen = { name = blip.name, category = blip.category, dist = blip.dist, target = blip.target == true, ahead = z > 0 }
      if z > 0 and math.abs(x / (z * t)) <= 1 and math.abs(y / (z * t)) <= 1 then
        seen.inView, seen.u, seen.v = true, x / (z * t), y / (z * t)
      else
        seen.inView = false
        seen.angle = (x == 0 and y == 0) and 270 or round(math.deg(atan2(y, x))) % 360
      end
      out[#out + 1] = seen
    end
  end
  return out
end

-- The canopy menu. space = only in space; send = sent at once; prefill = put
-- in the command bar for the player to finish (arguments, or a risky act).
local MENU = {
  { id = "autotrack", label = "AUTOTRACK", send = "autotrack", space = true },
  { id = "lockinfo", label = "LOCKINFO", send = "lockinfo", space = true },
  { id = "cloak", label = "CLOAK", send = "cloak", space = true },
  { id = "headlights", label = "HEADLIGHTS", send = "headlights" },
  { id = "navstatus", label = "NAVSTATUS", send = "navstatus" },
  { id = "transponder", label = "TRANSPONDER", send = "transponder" },
  { id = "starsystems", label = "STARSYSTEMS", send = "starsystems" },
  { id = "autolaunch", label = "AUTOLAUNCH ▸", prefill = "autolaunch" },
  { id = "escape", label = "ESCAPE NOW ▸", prefill = "escape now", space = true },
  { id = "eject", label = "EJECT ▸", prefill = "eject" },
}
-- A contact's menu: the command names that contact.
local CONTACT_MENU = {
  { id = "matchvector", label = "MATCHVECTOR", send = "matchvector", space = true },
  { id = "dock", label = "DOCK ▸", prefill = "dock", space = true },
  { id = "board", label = "BOARD ▸", prefill = "board", space = true },
  { id = "tractorbeam", label = "TRACTORBEAM ▸", prefill = "tractorbeam", space = true },
  { id = "jam", label = "JAM ▸", prefill = "jam", space = true },
}
local BY_ID = {}
for _, list in ipairs({ MENU, CONTACT_MENU }) do
  for _, item in ipairs(list) do BY_ID[item.id] = { item = item, contact = list == CONTACT_MENU } end
end

local function listFor(list, now)
  local out = {}
  for _, item in ipairs(list) do
    if not item.space or (now and now.space) then out[#out + 1] = { id = item.id, label = item.label } end
  end
  return out
end
local function menu(now) return listFor(MENU, now) end
local function contactMenu(now) return listFor(CONTACT_MENU, now) end

-- choose(id, name): what a menu choice does; name is the contact for a contact command.
local function choose(id, name)
  local found = BY_ID[id]
  if not found then return nil end
  local item, words = found.item, nil
  if found.contact then
    if type(name) ~= "string" or not name:match("^[%w][%w '%-]*$") then return nil end
    words = (item.send or item.prefill) .. " " .. name
  else
    words = item.send or item.prefill
  end
  if item.send then return { send = words } end
  return { prefill = words .. " " }
end

-- view(state): the cockpit, or false off the pilot seat.
-- state: { piloting, space, heading, source = "move" | "face", blips, speed = { value, max } | false }
local function view(state)
  if type(state) ~= "table" or not state.piloting then return false end
  local space = state.space == true
  local h = space and state.heading or nil
  local speed = state.speed
  local streak = 0
  if type(speed) == "table" and number(speed.value) and number(speed.max) and speed.max > 0 then
    streak = math.max(0, math.min(1, speed.value / speed.max))
  end
  return {
    space = space, hdg = h and bearing(h) or false, source = h and state.source or false,
    blips = h and project(h, state.blips) or {}, streak = space and streak or 0,
    menu = menu({ space = space }), contactMenu = contactMenu({ space = space }),
  }
end

return {
  FOV = FOV, MIN_MOVE = MIN_MOVE, MENU = MENU, CONTACT_MENU = CONTACT_MENU,
  heading = heading, toward = toward, bearing = bearing, project = project,
  menu = menu, contactMenu = contactMenu, choose = choose, view = view,
}
