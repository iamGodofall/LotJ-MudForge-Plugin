-- I18N-02: every text a domain catalog keeps in English has its pt-BR entry
-- (the use case looks it up by key, with the English as default).
local PT = dofile("src/domain/locale-pt-BR.lua")
local Tutorial = dofile("src/domain/tutorial.lua")

local missing = {}
local function need(key) if type(PT[key]) ~= "string" or PT[key] == "" then missing[#missing + 1] = key end end

for _, step in ipairs(Tutorial.STEPS) do
  need("tutorial." .. step.id .. ".title")
  need("tutorial." .. step.id .. ".body")
  for index in ipairs(step.actions) do need("tutorial." .. step.id .. "." .. index) end
end
assert(#missing == 0, "pt-BR lacks: " .. table.concat(missing, ", "))
print("PASS: every tutorial step has its pt-BR text")
