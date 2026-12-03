-- I18N-02: the bot and the automations report in pt-BR with t, and every
-- key their code uses has its pt-BR entry (the English stays in the module).
local i18n = dofile("src/domain/i18n.lua")
local PT = dofile("src/domain/locale-pt-BR.lua")
local tr = i18n.new({ locales = { en = dofile("src/domain/locale-en.lua"), ["pt-BR"] = PT },
  interpolate = dofile("src/domain/i18n-interpolate.lua") })
tr.setLocale("pt-BR")

do -- every say/report key in the four modules is in pt-BR
  local missing = {}
  for _, path in ipairs({ "src/application/bot.lua", "src/application/autorepair.lua", "src/application/autoflight.lua",
    "src/application/autocargo.lua", "src/domain/autocargo.lua" }) do
    local source = assert(io.open(path)):read("*a")
    for key in source:gmatch('"((%l+)%.[%w%.]+)"') do
      if (key:find("^bot%.") or key:find("^repair%.") or key:find("^fly%.") or key:find("^cargo%.") or key:find("^auto%."))
        and not PT[key] then missing[#missing + 1] = path .. ": " .. key end
    end
  end
  assert(#missing == 0, "pt-BR lacks: " .. table.concat(missing, ", "))
  print("PASS: every bot and automation key has its pt-BR text")
end

do -- the reports in pt-BR
  local reports = {}
  local function report(text) reports[#reports + 1] = text end
  local bot = dofile("src/application/bot.lua").new({ rules = dofile("src/domain/bot.lua"), t = tr.t, report = report,
    send = function() return true end })
  bot.stop()
  assert(reports[1] == "nenhum loop rodando", reports[1])
  bot.start("ponder")
  assert(reports[2] == "ponder: ponder (bot start enviado; lotj-bot stop termina)", reports[2])
  local repair = dofile("src/application/autorepair.lua").new({ rules = dofile("src/domain/autorepair.lua"), t = tr.t,
    report = report, send = function() return true end, present = function() return true end,
    load = function() return nil end, save = function() end })
  repair.command("add helmet")
  assert(reports[3] == "LOTJ conserto · helmet adicionado (1)", reports[3])
  local saved = {}
  local fly = dofile("src/application/autoflight.lua").new({ rules = dofile("src/domain/autoflight.lua"), t = tr.t,
    report = report, send = function() return true end, present = function() return true end,
    schedule = function() end, load = function() return nil end, save = function(c) saved = c end })
  fly.command("Corellia")
  assert(reports[4] == "LOTJ voo · sem nave: lotj-fly ship <nome>", reports[4])
  fly.command("status")
  assert(reports[5] == "LOTJ voo · sem nave · plataforma 1 · parado", reports[5])
  local cargo = dofile("src/application/autocargo.lua").new({ rules = dofile("src/domain/autocargo.lua"), t = tr.t,
    report = report, send = function() return true end, present = function() return true end,
    flight = { ship = function() return "Bantha" end, fly = function() end },
    load = function() return nil end, save = function() end })
  cargo.command("start")
  assert(reports[6] == "LOTJ carga · sem capacidade: lotj-cargo capacity <unidades>", reports[6])
  cargo.command("capacity 40")
  assert(reports[7] == "LOTJ carga · capacidade 40", reports[7])
  print("PASS: the bot and the automations report in pt-BR")
end
