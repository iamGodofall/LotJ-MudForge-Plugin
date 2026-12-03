-- I18N-02: tests/support/locale.js (the widget tests' copy of the locale
-- tables) reads src/domain/locale-*.lua exactly as Lua does. Skipped where
-- node is missing.
local probe = io.popen("node --version 2>&1")
local version = probe:read("*a")
probe:close()
if not version:match("^v%d") then print("SKIP: no node"); return end

local function dump(t)
  local keys = {}
  for key in pairs(t) do keys[#keys + 1] = key end
  table.sort(keys)
  local lines = {}
  for _, key in ipairs(keys) do
    local value = t[key]
    if type(value) == "table" then value = value.one .. "|" .. value.other end
    lines[#lines + 1] = key .. "=" .. value
  end
  return table.concat(lines, "\n")
end

for _, lang in ipairs({ "en", "pt-BR" }) do
  local pipe = io.popen('node -e "const t=require(\'./tests/support/locale.js\').parse(require(\'fs\').readFileSync(\'src/domain/locale-'
    .. lang .. '.lua\',\'utf8\'));const k=Object.keys(t).sort();process.stdout.write(k.map(x=>x+\'=\'+(typeof t[x]===\'object\'?t[x].one+\'|\'+t[x].other:t[x])).join(String.fromCharCode(10)))"')
  local js = pipe:read("*a")
  pipe:close()
  assert(js == dump(dofile("src/domain/locale-" .. lang .. ".lua")), lang .. ": tests/support/locale.js reads the table differently")
end
print("PASS: the widget tests read the locale tables as Lua does")
