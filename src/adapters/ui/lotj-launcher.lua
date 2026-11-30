-- lotj-launcher.lua
-- Launcher strip: one lit Console Key per LotJ interface (navigation, map,
-- room, comms, console, datapad, Holocron, tutorial). Windows no longer open
-- by themselves; the player opens them here (or with their lotj-* command).
-- ports: kit, font, theme, aurebesh, position,
--        keys = { { id, label, color, title, open = function() } ... }

local function escape(text)
  return (tostring(text):gsub("[&<>\"]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" }))
end

local function body(keys)
  local parts = {}
  for _, key in ipairs(keys) do
    parts[#parts + 1] = '<button class="key ' .. escape(key.color or "green") .. '" type="button" data-open="'
      .. escape(key.id) .. '" title="' .. escape(key.title or key.label) .. '"><span class="lbl">'
      .. escape(key.label) .. '</span><span class="well"><span class="cap"></span></span></button>'
  end
  return '<div class="case launcher"><div class="head" data-grip><span>LOTJ</span><span class="grip-lines"></span></div>'
    .. '<div class="keys" role="toolbar" aria-label="Open a LOTJ window">' .. table.concat(parts) .. '</div></div>'
end

local CSS = [==[
.launcher{border-radius:14px;padding:6px 10px;gap:4px}
.launcher .keys{justify-content:flex-start;gap:8px;flex-wrap:nowrap}
.launcher .key{width:auto;min-width:46px}
]==]

local SCRIPT = [==[<script>
(function () {
  document.querySelectorAll("[data-open]").forEach(function (key) {
    key.addEventListener("click", function () { LotjUi.send("open", { id: key.getAttribute("data-open") }); });
  });
  mudforge.onMessage(function (message) { LotjUi.handle(message); });
  LotjUi.bindWindow();
  LotjUi.send("ready", {});
})();
</script>]==]

local function create(ports)
  local keys, byId = {}, {}
  for _, key in ipairs(ports.keys or {}) do
    if type(key.open) == "function" then
      keys[#keys + 1] = key
      byId[key.id] = key
    end
  end
  if #keys == 0 then return nil end
  local window = ports.kit.window({
    name = "lotj-launcher", title = "LOTJ Launcher", label = "LOTJ",
    position = ports.position or { x = 20, y = 20 }, size = { width = 24 + 58 * #keys, height = 84 },
    zIndex = 24, visible = true,
    font = ports.font, theme = ports.theme, css = CSS, body = body(keys), script = SCRIPT,
    aurebesh = ports.aurebesh,
    onMessage = function(event, data)
      local key = event == "open" and byId[data.id]
      if key then key.open() end
    end,
  })
  if not window then return nil end
  return { id = window.id, script = window.script, keys = keys }
end

return { create = create }
