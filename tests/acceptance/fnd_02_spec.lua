-- FND-02 acceptance: onion layout. src/domain, src/application and
-- src/adapters/{gmcp,text,ui,host} exist; only src/lotj.lua loads modules
-- (one composition root); the domain refers to no outer layer and the
-- application to no adapter. The ZIP layout is checked by
-- tests/test_build_preview_zip.py and behaviour by the rest of the suite.

local function list(command)
  local pipe = assert(io.popen(command))
  local out = {}
  for line in pipe:lines() do out[#out + 1] = line end
  pipe:close()
  return out
end

local function read(path)
  local handle = assert(io.open(path, "rb"))
  local text = handle:read("*a")
  handle:close()
  return text
end

local files = list("git ls-files -- src")
local seen = {}
for _, path in ipairs(files) do
  local layer = path:match("^(src/[^/]+)/")
  local adapter = path:match("^(src/adapters/[^/]+)/")
  if layer then seen[layer] = true end
  if adapter then seen[adapter] = true end
end
for _, dir in ipairs({ "src/domain", "src/application", "src/adapters/gmcp", "src/adapters/text",
    "src/adapters/ui", "src/adapters/host" }) do
  assert(seen[dir], "missing layer directory " .. dir)
end
assert(not seen["src/widgets"], "widgets live in src/adapters/ui")

for _, path in ipairs(files) do
  if path:match("%.lua$") and path ~= "src/lotj.lua" then
    -- Code only: a comment may name the adapter a port is implemented by.
    local text = read(path):gsub("%-%-[^\n]*", "")
    assert(not text:find("loadModule%s*%("), path .. ": only src/lotj.lua loads modules")
    if path:match("^src/domain/") then
      assert(not text:find("src/application/", 1, true) and not text:find("src/adapters/", 1, true),
        path .. ": the domain refers to no outer layer")
    elseif path:match("^src/application/") then
      assert(not text:find("src/adapters/", 1, true), path .. ": the application refers to no adapter")
    end
  end
end

-- Every module the root loads is in one of the layers.
local loaded = 0
for module in read("src/lotj.lua"):gmatch('loadModule%("([^"]+)"%)') do
  loaded = loaded + 1
  assert(module:match("^src/domain/") or module:match("^src/application/") or module:match("^src/adapters/[a-z]+/"),
    "root loads a module outside the layers: " .. module)
end
assert(loaded > 0)
print("PASS: FND-02 layers, one composition root and inward dependencies")
