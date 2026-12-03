-- I18N-04: free text typed in Portuguese goes to the game in English, in order.
local Speech = dofile("src/application/speech-translation.lua")
local Pt = dofile("src/domain/pt-commands.lua")

local function setup(opts)
  opts = opts or {}
  local sent, notes, asked, timers = {}, {}, {}, {}
  local app = Speech.new({
    speech = Pt.speech,
    ask = function(id, text) asked[#asked + 1] = { id = id, text = text }; return opts.page ~= false end,
    send = function(line) sent[#sent + 1] = line end,
    note = function(text) notes[#notes + 1] = text end,
    schedule = opts.noTimer and nil or function(ms, fn) timers[#timers + 1] = { ms = ms, fn = fn } end,
    t = opts.t,
  })
  return app, sent, notes, asked, timers
end

do -- the text is asked for, the command and target stay; answers go out in typed order
  local app, sent, notes, asked, timers = setup()
  assert(app.take("dizer Oi, tudo bem?") == true)
  assert(app.take("msg Ana vamos decolar") == true)
  assert(asked[1].text == "Oi, tudo bem?" and asked[2].text == "vamos decolar")
  assert(timers[1].ms == Speech.TIMEOUT_MS)
  assert(app.answer({ id = asked[2].id, text = "let's take off" }) == true)
  assert(#sent == 0, "the second waits for the first")
  assert(app.waiting() == 2)
  assert(app.answer({ id = asked[1].id, text = "Hi, how are you?" }) == true)
  assert(sent[1] == "say Hi, how are you?" and sent[2] == "tell Ana let's take off")
  assert(notes[1] == "→ say Hi, how are you?" and notes[2] == "→ tell Ana let's take off")
  assert(app.waiting() == 0)
  timers[1].fn()
  assert(#notes == 2, "a timer after the answer does nothing")
  assert(app.answer({ id = asked[1].id, text = "again" }) == false and app.answer(nil) == false)
  print("PASS: free text goes out translated, in the order typed")
end

do -- a failed or late translation sends nothing and says why
  local app, sent, notes, asked, timers = setup()
  app.take("say Oi")
  app.take("ooc tchau")
  app.take("yell socorro")
  app.answer({ id = asked[1].id, error = "download" })
  timers[2].fn()
  app.answer({ id = asked[3].id, text = "   " })
  assert(#sent == 0)
  assert(notes[1]:find("\\say Oi", 1, true) and notes[2]:find("\\ooc tchau", 1, true)
    and notes[3]:find("\\yell socorro", 1, true))
  print("PASS: a failed translation sends nothing and tells how to send it as written")
end

do -- no translator on the device, or no RP LOG page: the text goes as written
  local app, sent, notes = setup({ page = false, noTimer = true })
  assert(app.take("emote acena") == true)
  assert(sent[1] == "emote acena" and notes[1]:find("emote acena", 1, true))
  local app2, sent2, _, asked2 = setup({ noTimer = true })
  app2.take("say Oi")
  app2.answer({ id = asked2[1].id, error = "unavailable" })
  assert(sent2[1] == "say Oi")
  print("PASS: with no translator the text is sent as written, with a notice")
end

do -- not free text, or "\": as typed
  local app, sent, _, asked = setup()
  assert(app.take("olhar") == false and app.take("say") == false and app.take(nil) == false)
  assert(app.take("\\say Oi") == true and sent[1] == "say Oi" and #asked == 0)
  print("PASS: other commands pass; a backslash sends the line as typed")
end

do -- the notes come from the locale tables when t is given
  local seen = {}
  local app, _, notes, asked = setup({ t = function(key, vars, default) seen[#seen + 1] = key; return key .. ":" .. vars.line end })
  app.take("say Oi")
  app.answer({ id = asked[1].id, text = "Hi" })
  assert(seen[1] == "tr.sent" and notes[1] == "tr.sent:say Hi")
  print("PASS: the notes are translated")
end

do -- dry(line): translated and noted, never sent; plain text is a say
  local app, sent, notes, asked = setup({ noTimer = true })
  assert(app.dry("dizer Oi") == true and app.dry("Oi, tudo bem?") == true and app.dry("\\say Oi") == true)
  assert(asked[2].text == "Oi, tudo bem?" and asked[3].text == "Oi", "a test never sends raw")
  app.answer({ id = asked[1].id, text = "Hi" })
  app.answer({ id = asked[2].id, error = "download" })
  app.answer({ id = asked[3].id, text = "Hi" })
  assert(#sent == 0)
  assert(notes[1] == "Test, not sent: → say Hi" and notes[2] == "Test, not sent: the translator answered download.")
  assert(app.dry("  ") == false and app.dry(nil) == false)
  print("PASS: a test translation is noted, never sent")
end
