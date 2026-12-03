-- I18N-02: the plugin's other terminal answers (lotj-set, lotj-feed, comlinks,
-- gmap, combatstats, lotj-log, gradient, lotj-paste) in pt-BR with t, and every
-- key their code uses has its pt-BR entry (the English stays in the module).
local i18n = dofile("src/domain/i18n.lua")
local PT = dofile("src/domain/locale-pt-BR.lua")
local tr = i18n.new({ locales = { en = dofile("src/domain/locale-en.lua"), ["pt-BR"] = PT },
  interpolate = dofile("src/domain/i18n-interpolate.lua") })
tr.setLocale("pt-BR")

do -- every key the code names is in pt-BR
  local missing = {}
  local prefixes = { "set", "feed%.terminal", "comlinks", "gmap", "combat", "log", "tools" }
  for _, path in ipairs({ "src/application/settings.lua", "src/application/event-feed.lua", "src/application/comlinks.lua",
    "src/domain/comlinks.lua", "src/application/galaxy-map.lua", "src/domain/galaxy-markers.lua",
    "src/application/combat-stats.lua", "src/domain/combat-stats.lua", "src/application/session-log.lua",
    "src/application/terminal-tools.lua" }) do
    local source = assert(io.open(path)):read("*a")
    for key in source:gmatch('"(%l+[%.%w]+)"') do
      for _, prefix in ipairs(prefixes) do
        if key:find("^" .. prefix .. "%.") and not key:find("%.$") and not PT[key] then missing[#missing + 1] = path .. ": " .. key end
      end
    end
  end
  for _, item in ipairs(dofile("src/domain/settings.lua").list) do
    if not PT["setting." .. item.key .. ".label"] then missing[#missing + 1] = "setting." .. item.key .. ".label" end
  end
  for i = 1, 4 do
    if not PT["gmap.help." .. i] or not PT["combat.help." .. i] then missing[#missing + 1] = "help " .. i end
  end
  for _, key in ipairs({ "damageDealt", "attacks", "hitsGiven", "misses", "damageTaken", "hitsTaken", "dodges",
    "avgDamage", "accuracy", "dodgeRate", "avgTaken" }) do
    if not PT["combat.line." .. key] then missing[#missing + 1] = "combat.line." .. key end
  end
  assert(#missing == 0, "pt-BR lacks: " .. table.concat(missing, ", "))
  print("PASS: every terminal answer key has its pt-BR text")
end

do -- the answers in pt-BR
  local settings = dofile("src/application/settings.lua").new({ rules = dofile("src/domain/settings.lua"), t = tr.t,
    load = function() return nil end, save = function() return true end })
  assert(settings.command("automap maybe")[1] == "valor inválido: maybe (use on ou off)")
  assert(settings.command("")[1]:find("· radar sozinho", 1, true), settings.command("")[1])
  local markers = dofile("src/domain/galaxy-markers.lua")
  local _, lines = markers.command({}, 'add "Base" 1 2', tr.t)
  assert(lines[1] == "marcador adicionado: Base (1, 2)", lines[1])
  _, lines = markers.command({}, "help", tr.t)
  assert(lines[2]:find("lista seus marcadores", 1, true))
  local comlinks = dofile("src/domain/comlinks.lua")
  _, lines = comlinks.command({}, "", tr.t)
  assert(lines[1] == "nenhum comlink guardado")
  _, lines = comlinks.command({}, "bogus", tr.t)
  assert(lines[1]:find("^uso: comlinks"))
  local combat = dofile("src/domain/combat-stats.lua")
  lines = combat.lines(combat.view(combat.empty()), tr.t)
  assert(lines[1] == "Dados brutos:" and lines[2] == "Dano          = 0", lines[2])
  local stats = dofile("src/application/combat-stats.lua").new({ rules = combat, t = tr.t,
    classify = function() end, publish = function() end })
  assert(stats.command("help")[4] == "combatstats help - mostra esta ajuda.")
  assert(stats.command("nope")[1] == "opção desconhecida: nope (veja combatstats help)")
  local log = dofile("src/application/session-log.lua").new({ rules = dofile("src/domain/session-log.lua"), t = tr.t,
    setting = function() return true end, date = function() return "2026-12-03" end, append = function() return true end })
  assert(log.status()[1]:find("^log ligado · hoje: .+ %(0 linhas%)$"), log.status()[1])
  local tools = dofile("src/application/terminal-tools.lua").new({ gradient = dofile("src/domain/gradient.lua"), t = tr.t,
    send = function() return false end })
  assert(tools.gradient("")[1]:find("^degradê inválido"), tools.gradient("")[1])
  assert(tools.paste("")[1]:find("^uso: lotj%-paste"))
  print("PASS: the terminal answers speak pt-BR")
end
