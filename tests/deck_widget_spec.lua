-- The fixed deck through the fake host: one locked widget over the window,
-- MudForge's own widgets hidden, the own terminal mounted as its RP LOG, fed
-- by GMCP, chat, the room panel, radar and the holomap; its keys, exits,
-- target panel, stations and window dock wired.
local fake_host = dofile("tests/support/fake_host.lua")
local D = "lotj-deck"

local host = fake_host.new()
host.loadPlugin()
local deck = assert(host.widgets[D], "the deck exists")
local look = deck.config.appearance
assert(look.showTitleBar == false and look.movable == false and look.resizable == false, "locked, no title bar")
assert(deck.config.position.x == 0 and deck.config.size.width == host.window.width, "covers the window")
local hidden = {}
for _, call in ipairs(host.calls) do if call[1] == "hideWidget" then hidden[call[2]] = true end end
-- MudForge's terminal stays shown under the deck: hidden, it stops the game
-- lines reaching onLine (MudForge 2.0.6923, docs/mudforge-feedback.md).
assert(not hidden.terminal, "MudForge's terminal is never hidden")
assert(not hidden.map, "nor its map: walkTo needs a map widget mounted")
for _, id in ipairs({ "chat", "group", "status", "lotj-status-bar", "lotj-room-panel", "lotj-launcher" }) do
  assert(hidden[id], id .. " is hidden behind the deck")
end
-- UI-16: the pads float inside the deck's own page, closed until a key opens them.
for _, id in ipairs({ "lotj-datapad", "lotj-station-console", "lotj-holocron", "lotj-tutorial", "lotj-holomap",
  "lotj-comms", "lotj-navigation" }) do
  assert(host.widgets[id].hosted == true and host.widgets[id].visible == false and not hidden[id],
    id .. " is a closed pad inside the deck, not a MudForge widget")
end
local content = deck.properties.content
assert(type(content) == "string" and content:find('id="lotj-term-out"', 1, true), "the own terminal is the RP LOG")
assert(content:find("var LotjTerminal", 1, true) < content:find("RP LOG rows", 1, true), "terminal script first")
assert(content:find("@media (max-width:1100px)", 1, true) and select(2, content:gsub("@container", "")) == 6,
  "narrow windows: the side columns give way; the room column, the RP LOG, the cockpit and the dock rearrange; a phone gets one pane")
-- SHIP-02: the cockpit's canopy opens the RP LOG's screen, its script before the deck's.
assert(content:find('id="cockpit"', 1, true) < content:find('id="lotj-term-out"', 1, true), "the canopy above the RP LOG")
assert(content:find("var LotjCockpit", 1, true) < content:find("RP LOG rows", 1, true), "cockpit script before the deck's")
assert(not content:find("@COCKPIT@", 1, true))

do -- UI-01: the narrow deck (one pane, a tab bar, 44 px keys, 11 px text) and the keyboard focus ring
  local narrow = content:match("@container deck %(width < 768px%)(%b{})")
  assert(narrow, "the full deck's container query, at the domain's breakpoint")
  assert(content:find(".deck:not(.part){container:deck / inline-size}", 1, true), "only the full deck: the parts keep their widths")
  assert(content:find("\n.panes{display:none}", 1, true), "no tab bar on a wide deck")
  local function has(text, why) assert(narrow:find(text, 1, true), why or text) end
  has('grid-template-areas:"pane" "bottom"', "one column: the pane over the command bar, dock and tabs")
  has(".left,.center,.right{grid-area:pane}")
  has('.deck:not([data-pane="left"]) .left,.deck:not([data-pane="right"]) .right,', "only the chosen pane shows")
  has('.deck:is([data-pane="left"],[data-pane="right"]) .center{display:none}')
  has(".panes{display:flex;", "the tab bar shows")
  has(".dk{min-height:44px}", "keys are 44 px touch targets")
  has(".script .dk .lbl{font-family:var(--mono);font-weight:700}", "no hover on a touch screen: keys read in Basic")
  has(".left{overflow:auto}", "a long ROOM pane scrolls")
  has(".rp-body .lotj-term-out{font-size:14px;line-height:20px}", "the game log reads at 14 px (UI-18)")
  for size in narrow:gmatch("font%-size:(%d+)px") do assert(tonumber(size) >= 11, "no text under 11 px: " .. size) end
  -- Concentric corners: the command bar takes the bottom panel's top corners, the tab bar its bottom ones.
  has(".bottom .cmdbar{grid-column:1;height:25px;gap:10px;border-top-left-radius:var(--i-tl);border-top-right-radius:var(--i-tr)}")
  has(".panes > .dk:first-child{border-bottom-left-radius:var(--i-bl)}")
  has(".panes > .dk:last-child{border-bottom-right-radius:var(--i-br)}")
  has(".dock > .dk:last-child{border-radius:var(--key-radius,3px)}", "the dock is no longer in a corner")
  -- Overlays open under the whole top bar, never over their trigger, and fit the width.
  has(".keys-legend .legend-tip{left:8px;right:8px;top:calc(100% + 4px);width:auto}")
  has(".theme-menu{left:8px;right:8px;width:auto;grid-template-columns:minmax(0,1fr)}")
  -- The focus ring: every key, row and control, in the console's own contrast-checked colour.
  -- A focus from a plugin shortcut is not :focus-visible: .kbd-focus draws the same ring.
  assert(content:find('#deck :is(button,[role="button"],[tabindex]:not([tabindex="-1"]),input[type="range"]):focus-visible,\n#deck .kbd-focus:focus{outline:2px solid var(--focus-ring,#FFE7B0)', 1, true))
  assert(content:find('[data-hw="droid"] #deck .dk:is(:focus-visible,.kbd-focus:focus),\n[data-hw="sith"] #deck .dk:is(:focus-visible,.kbd-focus:focus){outline-offset:-4px}', 1, true),
    "clipped keys draw their ring inside")
  for hw, body in content:gmatch('%[data%-hw="(%w+)"%] %.dk{([^}]*)}') do
    if body:find("clip-path", 1, true) then
      assert(hw == "droid" or hw == "sith", hw .. " clips its keys: give its focus ring an inside offset")
    end
  end
  assert(content:find('id="panes" role="tablist"', 1, true) and content:find('aria-expanded="false" aria-controls="theme-menu"', 1, true))
  print("PASS: UI-01 narrow deck CSS (one pane, tabs, 44 px keys, 11 px text, concentric corners) and the focus ring")
end

do -- UI-18 (live 2026-12-06, the player: "mal da pra ler o chat"): on a phone the chat had
  -- 255 of 812 px. The top bar and the filters take one line each; the dock and the skills
  -- go into a drawer that the ... key on the command bar opens (the player's pick).
  local narrow = content:match("@container deck %(width < 768px%)(%b{})")
  local function has(text, why) assert(narrow:find(text, 1, true), why or text) end
  has(".top{flex:0 0 auto;flex-wrap:nowrap;gap:4px;padding:4px 6px 4px 10px;", "one line, no drag band (a phone widget has none)")
  has(".top .led{flex:0 0 8px;margin-right:8px}", "the LED glow clears the HP readout")
  -- The player (live): "the other bars in the same column, closer": HP over MV, two rows a column.
  has(".top-items{order:0;flex:1 1 auto;min-width:0;display:grid;grid-auto-flow:column;grid-template-rows:repeat(2,auto);gap:1px 14px;align-content:center;justify-content:start}",
    "the readouts stack two to a column")
  has(".top-item{justify-content:space-between}", "their bars line up")
  has(".top-item .bar{width:40px;height:4px}")
  -- "Icons out of place and taking too much room": three 36 px icons, no frame, side by side.
  has("#deck .top :is(.legend-btn,.theme){min-width:36px;min-height:36px;width:36px;height:36px;padding:0;border:0;background:none;box-shadow:none;display:inline-flex;align-items:center;justify-content:center}")
  -- "Fonts too small, too thin or too bold": one clear font with a real bold on a phone.
  has(".top,.main{--mono:var(--jet);font-family:var(--jet)}", "JetBrains Mono, not the thin Share Tech Mono (the keys inherit the font)")
  has(".dk .lbl,.dk.off .lbl{text-shadow:none}", "no blurring emboss on small labels")
  has(".script .dk .lbl.basic,.script .dk:is(:hover,:focus-visible) .lbl{-webkit-text-stroke:0}", "no stroke on top of a real bold")
  has("#deck-off,#theme-btn{font-size:0}", "MUDFORGE and THEME become icons")
  has('#deck-off::before{content:"◱";font-size:15px}')
  has('#theme-btn::before{content:"⚙";font-size:15px}')
  has(".rp-head{flex-wrap:nowrap;padding:2px 4px}")
  has(".rp-head > .title{display:none}", "the RP LOG tab already names the pane")
  has(".rp-head .filters{flex-wrap:nowrap;overflow-x:auto;scrollbar-width:none;min-width:0;width:100%}", "the filters slide on one line")
  has(".deck:not(.keys-open) .bottom :is(.dock,.skills){display:none}", "the drawer starts closed")
  has(".keys-btn{display:flex;", "the drawer key shows on a phone")
  -- Live again: a game table (WHO, PRACTICE) shrank to 6 px and was cut off on a phone. It wraps at 12 px.
  has(".rp-body .lotj-term-out .line.pre{white-space:pre-wrap;word-break:break-word;font-size:12px;line-height:16px}",
    "a game table on a phone is read, not fitted")
  -- The MAP's floor keys were 18 px tall and its labels 9 px on a phone.
  has(".holo-floors button{min-width:44px;min-height:44px}", "floor keys are touch targets")
  has(".holo-tag{font-size:11px}", "map labels read at 11 px")
  assert(content:find("\n.keys-btn{display:none}", 1, true), "and not on a wide deck")
  assert(content:find('<button class="keys-btn" id="keys-btn" type="button" aria-expanded="false" aria-controls="dock skills" data-t-aria="deck.keys.aria" data-t-tip="deck.keys.tip">', 1, true))
  -- The bold that the game's colours ask for is JetBrains Mono's own, not a smeared fake.
  assert(content:find("family=JetBrains+Mono:wght@400;700&", 1, true), "JetBrains Mono loads its bold")
  -- Labels and keys read at 12 px on a phone.
  has(".rp-body .line::before{font-size:11px;line-height:14px;top:6px}", "the time clears the outcome bar, on the first line")
  has(".theme-menu .tip,.rp-body .line .tg,.auto-status,.dk .lbl,.dk .hint,.script .dk .lbl{font-size:12px;line-height:15px}")
  print("PASS: UI-18 a phone reads the chat (one-line top bar and filters, keys in a drawer, 14 px log)")
end

do -- UI-18 (live 2026-12-07, the player): "less padding and margin on a phone", the ROOM pane
  -- (the look) one size up, the chat one size down, and a broadcast's chips not over its text.
  local narrow = content:match("@container deck %(width < 768px%)(%b{})")
  local function has(text, why) assert(narrow:find(text, 1, true), why or text) end
  has(".left,.room-card,.look,.radar,.tbox,.holo,.contacts{--pad-y:4px;--pad-x:6px}", "boxes pad 4 px (a curved console keeps its --curve-pad)")
  has(".rp{padding:4px max(4px,var(--curve-pad,0px))}")
  has('html[data-hc]:not([data-hc="0"]) .top .grow{flex:0 0 52px}', "the spacer holds the broadcast icon; HP and MV keep their room")
  has(".room-card{flex:1 1 auto}", "the room text fills the pane, not 38 % of it")
  has(".rp-head{flex-wrap:nowrap;padding:2px 4px}")
  has(".rp-body .line,.rp-body .line.tag{padding-top:3px;padding-bottom:4px}", "chat lines are closer")
  has(".bottom{grid-template-columns:minmax(0,1fr);grid-template-rows:25px auto auto;gap:4px;")
  has("padding:4px max(4px,var(--curve-pad,0px));--gap:max(4px,var(--curve-pad,0px))}")
  has(".panes{display:flex;gap:4px;grid-column:1}")
  has("#actions{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:4px}")
  has(".room-desc,.room-desc div,.here div,.exit .n,.exit .o,.look-desc,.look-desc.has,.look-cond,.look-worn,.look-more{font-size:13px;line-height:18px}",
    "the room and the look read at 13 px (11 and 12 before)")
  -- Six chips wrapped over the RP LOG's filters: a phone shows the newest chip and +N. The
  -- projector is outside the deck's container (live: the @container rules missed it): @media.
  assert(not narrow:find(".hc-tray", 1, true), "a container query does not reach the projector")
  narrow = content:match("@media %(width < 768px%)(%b{})")
  has(".hc-tray{top:6px;right:128px;left:auto;transform:none;max-width:none;flex-wrap:nowrap;gap:2px}", "in the top bar, left of its three 36 px icons")
  has(".hc-chip .hc-from{display:none}", "an icon: the projection names the source")
  has(".hc-tray .hc-chip:not(:first-child){display:none}")
  has('.hc-tray:not([data-more="0"])::after{content:"+" attr(data-more)')
  has(".hc-chip{height:32px;border-radius:16px;padding:0 8px}", "a chip a thumb can hit")
  has(".hc-chip .hc-x{display:none}", "the icon only: the projection has the ✕")
  has(".hc-cast .hc-x{width:32px;height:32px;line-height:32px;", "a ✕ a thumb can hit")
  print("PASS: UI-18 a tighter phone deck (4 px boxes, 13 px room, 14 px chat, one broadcast chip)")
end

do -- UI-18 (live 2026-12-07, the player): the exits and the keys use more of their margins
  local narrow = content:match("@container deck %(width < 768px%)(%b{})")
  local function has(text, why) assert(narrow:find(text, 1, true), why or text) end
  has(".col{gap:4px}", "the room column's boxes are 4 px apart, not 8")
  has(".exits{--pad-y:2px;--pad-x:2px;gap:2px}", "the exits fill their well")
  -- Then (same day): "margins under 40 % of the text, top and bottom together".
  has(".exit{height:auto;min-height:0;padding:3px 8px}", "an exit's 18 px line has 6 px of margin (33 %)")
  has("#actions .dk,.panes .dk,.dock .dk,.skills .dk{min-height:0;height:25px;padding:0 4px}", "a 25 px key around an 18 px label: 7 px of margin (39 %)")
  has("#actions .dk .lbl,.panes .dk .lbl,.dock .dk .lbl,.skills .dk .lbl{font-size:13px;line-height:18px}")
  -- And the keys at the bottom (the command bar, ⋯ and the drawer) the same size.
  has(".bottom .cmdbar{grid-column:1;height:25px;", "the command bar is a 25 px row")
  has(".bottom .mode{min-height:0;line-height:18px}", "CMD is not a 44 px touch box there")
  has(".skills{grid-row:auto;height:25px}")
  assert(not narrow:find(".dock .dk{flex:1 1 0;min-width:0;height:44px", 1, true), "the drawer's keys are not 44 px")
  assert(not narrow:find(".panes .dk{flex:1 1 0;min-width:0;height:44px", 1, true), "the tab bar's keys are not 44 px")
  assert(not narrow:find(".left,.room-card,.look,.radar,.tbox,.holo,.exits,", 1, true), "the exits keep their own, tighter well")
  print("PASS: UI-18 exits and action keys use their margins")
end

do -- UI-17: touch screens at any width (a tablet in landscape gets the wide deck)
  local deckAt = content:find("@container deck (width < 768px)", 1, true)
  local touch = content:match("@media %(hover:none%),%(pointer:coarse%)(%b{})", deckAt)
  assert(touch, "a touch media query after the narrow deck's, independent of the width")
  local function has(block, text, why) assert(block:find(text, 1, true), why or text) end
  has(touch, ".dk{min-height:44px}", "deck keys are 44 px touch targets on a touch screen")
  has(touch, ".script .dk .lbl{font-family:var(--mono);font-weight:700}", "no hover: deck keys read in Basic")
  -- The kit's pads (in the deck and as their own windows): 44 px keys, Basic labels, grips that drag by touch.
  local kitCss = content:sub((content:find("*{box-sizing:border-box}", 1, true)))
  local kitBlock = kitCss:match("@media %(hover:none%),%(pointer:coarse%)(%b{})")
  assert(kitBlock and content:find("*{box-sizing:border-box}", 1, true) < deckAt, "the kit has its own touch rules")
  has(kitBlock, ".key,.soft{min-height:44px}", "pad keys are 44 px touch targets")
  has(kitBlock, ".script .key .lbl,.script .soft{font-family:\"Share Tech Mono\"", "no hover: pad keys read in Basic")
  has(kitCss, "[data-grip]{touch-action:none}", "a pad's head drags by touch instead of scrolling the page")
  has(content, ".char-head{touch-action:none}", "CHARACTER/AUTO/HAIL heads drag by touch")
  local skin = dofile("src/adapters/ui/lotj-console-skin.lua").themed(nil).CSS
  has(skin, "#lotj-grip{position:fixed;top:20px;left:0;right:0;height:14px;z-index:100;cursor:move;touch-action:none;", "the console strip drags by touch")
  has(skin, "#lotj-grip-title{position:fixed;top:0;left:0;right:100px;height:20px;z-index:100;cursor:move;touch-action:none;")
  -- The pad's resize corner: 18 px drawn, a 44 px hit area on a touch screen.
  local padTouch = content:match("@media %(hover:none%),%(pointer:coarse%)%s*(%b{})", content:find(".lotj-pad-corner{", 1, true))
  assert(padTouch, "the pad host has a touch rule")
  has(padTouch, ".lotj-pad-corner{width:44px;height:44px;background-size:18px 18px;background-position:right bottom;background-repeat:no-repeat}")
  -- HAIL takes the whole narrow deck like CHARACTER and AUTO (its own #hail rule outranks .char).
  local narrow = content:match("@container deck %(width < 768px%)(%b{})")
  has(narrow, ".char,#auto,#hail{left:4px;top:56px;width:calc(100% - 8px);height:calc(100% - 64px);min-width:0;resize:none}")
  -- A legend opens by a tap (.open), not only by hover or keyboard focus.
  has(content, ".legend-wrap:hover .legend-tip,.legend-wrap:focus-within .legend-tip,.legend-wrap.open .legend-tip{display:flex}")
  assert(touch:find(".holo-floors button{min-width:44px;min-height:44px}", 1, true), "a tablet's floor keys too")
  print("PASS: UI-17 touch CSS (44 px keys, Basic labels, touch grips, 44 px pad corner, HAIL full screen, tap legends)")
end

do -- DECK-29 (2026-12-06): a sent command keeps the command colour; its outcome is a bar after the stroke
  local function has(text, why) assert(content:find(text, 1, true), why or text) end
  for _, out in ipairs({ "ok", "incomplete", "fail" }) do
    assert(not content:find(".line.echo.out-" .. out .. "{color", 1, true), out .. ": the command text keeps its colour")
    assert(not content:find(".echo.out-" .. out .. "{color", 1, true), out .. ": the terminal does not recolour it either")
  end
  has(".rp-body .line.echo{color:var(--cream);--out:transparent}", "a plain echo: command colour, no outcome bar")
  has(".rp-body .line.echo::after{content:\"\";left:86px;top:3px;bottom:3px;width:7px;"
    .. "background:linear-gradient(90deg,var(--edge) 0 2px,transparent 2px 4px,var(--out) 4px 7px)}",
    "the stroke stays; the outcome is a bar just after it")
  has(".rp-body .line.echo.out-ok{--out:var(--green)}")
  has(".rp-body .line.echo.out-incomplete{--out:var(--amber)}")
  has(".rp-body .line.echo.out-fail{--out:var(--red)}")
  print("PASS: DECK-29 a command keeps its colour; a bar after the stroke shows how it went")
end

do -- UI-17 fixes from the live pane check (2026-12-06, phone and tablet presets)
  local function has(block, text, why) assert(block:find(text, 1, true), why or text) end
  -- CHARACTER, AUTO and HAIL opened 0×0 from ROOM or MAP: they sat inside the
  -- RP LOG's section, which the narrow deck hides. They float beside it now,
  -- still inside the log part (lotj-layout parts).
  local rpOpen = content:find('<section class="center screen rp">', 1, true)
  local rpClose = content:find("</section>", rpOpen, true)
  for _, id in ipairs({ "char", "auto", "hail" }) do
    local at = content:find('id="' .. id .. '"', 1, true)
    assert(at and at > rpClose, id .. " floats outside the RP LOG's section, so a hidden RP LOG does not hide it")
  end
  local partEnd = content:find("<!--/part-->", rpOpen, true)
  assert(partEnd and content:find('id="hail"', 1, true) < partEnd, "the log part still carries the panels")
  -- The skills row hid four groups: it scrolls sideways (finger, trackpad, wheel).
  has(content, '<div class="skills" id="skills" data-scroll="x"', "the skills row scrolls sideways")
  -- Touch: the top bar's caps, the legends and the mode key are 44 px; a long press selects no text.
  local deckAt = content:find("@container deck (width < 768px)", 1, true)
  local touch = content:match("@media %(hover:none%),%(pointer:coarse%)(%b{})", deckAt)
  has(touch, ".top .theme,.legend-btn,.mode{min-height:44px;min-width:44px}", "small caps are 44 px on a touch screen")
  has(touch, ".dk,.legend-btn,.theme,.mode,.char-head{-webkit-user-select:none;user-select:none;-webkit-touch-callout:none}",
    "a long press opens a menu or a tip, never a text selection")
  -- The map legend says the touch gestures too.
  has(content, '<span data-t="deck.map.legend.touch"></span>', "the map legend lists the finger gestures")
  print("PASS: UI-17 fixes (panels from any pane, sideways skills, 44 px caps, no select, touch legend)")
end

do -- what the live check in the web client found (DECK-22)
  local function rule(selector)
    return content:match("\n" .. selector:gsub("[%p]", "%%%0") .. "{([^}]*)}")
  end
  -- MudForge lays a 20 px drag band over a widget's top edge and its ⚙ 32-56 px from the right.
  assert((rule(".top") or ""):find("padding:20px 64px 0 12px", 1, true),
    "the top bar's keys sit under MudForge's drag band and clear of its ⚙")
  assert(not (rule(".top") or ""):find("overflow:hidden", 1, true)
    and (rule(".top-items") or ""):find("overflow:hidden", 1, true),
    "the KEY COLOURS card drops out of the top bar; only the status items are clipped")
  -- Wear: every panel and key paints its own corrosion at its own size (lotj-graphics), never a tile.
  assert(not content:find("--tx", 1, true) and not content:find("feTurbulence", 1, true), "no texture images")
  assert(content:find(".panel::before,.casing::before{", 1, true) and content:find("paint(lotj-wear)", 1, true), "panels paint their wear")
  assert(content:find("window.LotjGfx", 1, true) < content:find("RP LOG rows", 1, true), "the graphics come before the deck script")
  -- three.js CSS2D labels set their own z-index; their layer keeps them under the deck's menus.
  assert((rule(".holo-hit") or ""):find("isolation:isolate", 1, true), "map icons stay under menus and windows")
  for hw in content:gmatch('%[data%-hw="(%w+)"%] %.dk{') do
    assert(content:find('[data-hw="' .. hw .. '"]{--wear-amount:', 1, true), hw .. " sets how worn it is")
  end
  for selector, body in content:gmatch("([^{}\n]+){([^}]*)}") do
    if selector:find(".screen", 1, true) then
      assert(not body:find("--tx", 1, true), selector .. ": screens stay clean glass")
    end
  end
  assert((rule(".dk.mapkey") or ""):find("min-width:max-content", 1, true), "map keys are as wide as their words")
  assert((rule(".dk.mapkey.zoom") or ""):find("flex:0 0 28px", 1, true), "the zoom keys stay small squares")
  assert(content:find('[data-hw="plasteel"] .top .legend-btn{', 1, true), "KEY COLOURS reads on white plasteel")
  local consoles = 0
  for hw in content:gmatch('%[data%-hw="(%w+)"%] %.dk{') do
    local key, all = "", ""
    for body in content:gmatch('%[data%-hw="' .. hw .. '"%] %.dk{([^}]*)}') do key = key .. body end
    for body in content:gmatch('%[data%-hw="' .. hw .. '"%] %.dk[^{\n]-{([^}]*)}') do all = all .. body end
    if key:find("background", 1, true) then
      consoles = consoles + 1
      assert(all:find("var(--k", 1, true), hw .. " keys repaint the key but still show its colour")
    end
  end
  assert(consoles >= 10, "the check saw the repainted keys")
end

do -- each console carries what docs/ui/faction-themes.md says it has (DECK-20)
  local function rule(selector)
    return content:match("\n" .. selector:gsub("[%p]", "%%%0") .. "{([^}]*)}") or ""
  end
  -- The suns sit on a layer over the panel's content, or the content at the top hides them (screen test).
  -- Every panel, casing, screen and the map (RP LOG, room card, radar, holo) wears them (re-test).
  local sun = rule('[data-hw="syndicate"] .casing::after,[data-hw="syndicate"] .panel::after,[data-hw="syndicate"] .screen::after,[data-hw="syndicate"] .holo::after')
  for _, corner in ipairs({ "circle at 4px 4px", "circle at calc(100% - 4px) 4px",
    "circle at 4px calc(100% - 4px)", "circle at calc(100% - 4px) calc(100% - 4px)" }) do
    assert(sun:find(corner, 1, true), "BLACK SUN: a gold sun in each corner (" .. corner .. ")")
  end
  assert(sun:find("pointer-events:none", 1, true) and sun:find("z-index:2", 1, true), "BLACK SUN: the suns lie over the content, unclickable")
  -- A 34 px EXITS casing put its left suns on the exit keys (re-test): the suns are small and
  -- tucked in the corner, and every box pads its text past them (offset 4 + fade 4.5 px).
  assert(sun:find("transparent 4.5px", 1, true), "BLACK SUN: small suns, ending 4.5 px from their centre")
  local synPad = tonumber(content:match('%[data%-hw="syndicate"%]{%-%-curve%-pad:(%d+)px}'))
  assert(synPad and synPad >= 4 + 4.5, "BLACK SUN: text keeps clear of the suns")
  assert(rule('[data-hw="syndicate"] .screen'):find("position:relative", 1, true), "BLACK SUN: each screen holds its own suns")
  -- The command bar's panel pads its dock off its rounded corners too (INV on NABOO, MANDALORIAN).
  assert(rule(".bottom"):find("padding:0 var(--curve-pad,0px)", 1, true), "the bottom panel pads by its curve")
  -- HUTT's 40 px RP LOG corner: the log's head and text keep off it.
  -- REPUBLIC's filter tabs cleared its 10 px corner by 1.5 px (re-test): 3 px more than the curve.
  assert(rule(".rp-head"):find("padding:8px max(13px,calc(var(--curve-pad,0px) + 3px)) 6px", 1, true), "the RP LOG head clears its curve")
  -- REPUBLIC's keys stand on a 5 px coloured foot: on an 18 px filter tab it left 12 px for the
  -- words, set 1.5 px from the top and 6.5 px from the bottom (re-test). Short tabs keep a 2 px
  -- foot on every console, so the words sit in the middle.
  local tab = rule(".rp-head .filters .dk")
  assert(tab:find("border-top-width:1px", 1, true) and tab:find("border-bottom-width:2px", 1, true), "filter tab words sit in the middle")
  assert(content:find(".rp-head .filters .dk{", 1, true) > content:find('[data-hw="senate"] .dk{', 1, true), "after the consoles' own keys")
  assert(rule(".rp-body"):find("padding:0 var(--curve-pad,0px)", 1, true), "the RP LOG text clears its curve")
  -- The dock's hints ("automations") touched a 12 px key corner (re-test): the key grows
  -- to its words and keeps 0.3 r + 5 px from each side (a 40 px key is at most 20 px round).
  local dock = rule(".dock .dk")
  assert(dock:find("width:auto", 1, true) and dock:find("min-width:58px", 1, true), "dock keys grow to their hint")
  -- ...and never shrink under it. A dock narrower than every hint at full size (a 1100 px deck)
  -- keeps the hints, smaller and closer, and shares its width; only a very narrow one drops them
  -- (each key keeps its tooltip). The hints help newcomers (re-test).
  assert(dock:find("flex:0 0 auto", 1, true), "dock keys never squeeze their words")
  assert(rule(".dock"):find("container-type:inline-size", 1, true), "the dock measures itself")
  assert(content:find("@container (max-width:360px){.dock .dk{flex:1 1 auto;min-width:0;padding:0 5px}.dock .dk .hint{font-size:7px;letter-spacing:-.3px}}", 1, true),
    "a dock under 360 px keeps its hints, smaller")
  assert(content:find("@container (max-width:240px){.dock .dk .hint{display:none}.dock .dk{flex:1 1 0}}", 1, true),
    "only a very narrow dock drops its hints")
  -- Five hints at 7 px (about 3.9 px a letter), 5 px a side, borders and gaps fit a 274 px dock.
  local letters = #("datapad" .. "comlink" .. "inventory" .. "holocron" .. "automations")
  assert(letters * 3.9 + 5 * (10 + 3) + 4 * 6 <= 274, "the hints fit the dock of a 1100 px deck")
  assert(dock:find("padding:0 var(--key-pad,9px)", 1, true), "dock keys pad by their console's curve")
  local keyThemes = dofile("src/domain/deck-themes.lua")
  for _, id in ipairs(keyThemes.ORDER) do
    local theme, r = keyThemes.get(id), 0
    for n in tostring(theme.vars["key-radius"]):gmatch("(%d+)px") do r = math.max(r, math.min(20, tonumber(n))) end
    local pad = tonumber(content:match('%[data%-hw="' .. theme.hw .. '"%]{%-%-key%-pad:(%d+)px}') or "9")
    assert(pad >= r * 0.3 + 5, id .. ": dock key words clear its " .. r .. "px corners")
  end
  -- Each culture ages its own way (user, 2026-12-03: "every theme looks a bit corroded").
  -- Only scrap, mining and salvage rust.
  local MATERIAL = { freighter = "scuff", rebel = "scuff", armory = "scuff", senate = "polish", royal = "polish",
    bridge = "polish", order = "polish", plasteel = "polish", temple = "stone", beskar = "hammer", sith = "crack",
    syndicate = "glass", palace = "gilt", reef = "nacre", droid = "foundry", scrap = "rust", mining = "rust", salvage = "rust" }
  for _, id in ipairs(keyThemes.ORDER) do
    local hw = keyThemes.get(id).hw
    local body = content:match('\n%[data%-hw="' .. hw .. '"%]{(%-%-wear%-amount:[^}]*)}') or ""
    assert(MATERIAL[hw], id .. ": has a material")
    assert(body:find("--wear-style:" .. MATERIAL[hw], 1, true), id .. " (" .. hw .. ") wears as " .. MATERIAL[hw])
    if MATERIAL[hw] ~= "rust" then assert(not body:find("--wear-drip", 1, true), id .. ": no rust drips") end
  end
  assert(content:match('%[data%-hw="plasteel"%]{%-%-wear%-amount:[^}]*%-%-wear%-seams:%d'), "SHIPYARD: plating seams")
  for _, hw in ipairs({ "senate", "temple", "royal", "order" }) do
    local amount = tonumber(content:match('%[data%-hw="' .. hw .. '"%]{%-%-wear%-amount:([%d.]+)'))
    assert(amount and amount <= 0.15, hw .. " is nearly clean")
  end
  assert(rule('[data-hw="rebel"] .dk::before'):find("#E8891C", 1, true), "REBELLION: grey keys with an orange tab")
  assert(rule('[data-hw="beskar"] .dk'):find("border-left:3px solid #B3202A", 1, true), "MANDALORIAN: beskar keys with a clan-red edge")
  -- MANDALORIAN is hand-forged, not the Empire's ruled order (user, 2026-12-03): no straight
  -- stripes or notches; curves; salmon pinstripes.
  for selector, body in content:gmatch('\n(%[data%-hw="beskar"%][^{\n]*){([^}]*)}') do
    assert(not body:find("clip-path", 1, true), "MANDALORIAN: no cut notches (" .. selector .. ")")
    if not selector:find("::after", 1, true) or selector:find(".dk", 1, true) then
      assert(not body:find("repeating-linear-gradient", 1, true), "MANDALORIAN: no ruled stripes (" .. selector .. ")")
    end
  end
  -- Beskar is for what must be tough (user, 2026-12-03): the frame, the top plate and the rims
  -- round the screens. Panels are matte charcoal and keys painted charcoal: no grain on either.
  for selector, body in content:gmatch('\n(%[data%-hw="beskar"%][^{\n]*){([^}]*)}') do
    if selector:find("%.panel") or selector:find("%.casing") or selector:find("%.dk") then
      assert(not body:find("lotj-grain", 1, true), "MANDALORIAN: no beskar grain on " .. selector)
    end
  end
  assert(rule('[data-hw="beskar"] .deck'):find("paint(lotj-grain)", 1, true), "MANDALORIAN: a beskar frame")
  local frame = rule('[data-hw="beskar"] .main')
  assert(frame:find("gap:6px", 1, true) and frame:find("padding:6px", 1, true), "MANDALORIAN: the frame shows between the panels")
  assert(rule('[data-hw="beskar"] .top'):find("paint(lotj-grain)", 1, true), "MANDALORIAN: a beskar top plate")
  local rim = rule('[data-hw="beskar"] :is(.screen,.holo)::before')
  assert(rim:find("paint(lotj-grain)", 1, true) and rim:find("padding:4px", 1, true) and rim:find("mask-composite:exclude", 1, true),
    "MANDALORIAN: beskar rims round the screens, never over their glass")
  -- Painted keys: their words read at 4.5:1 or better on both ends of the paint.
  local function lum(hex)
    local c = {}
    for i = 1, 3 do
      local v = tonumber(hex:sub(2 * i, 2 * i + 1), 16) / 255
      c[i] = v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * c[1] + 0.7152 * c[2] + 0.0722 * c[3]
  end
  local function ratio(a, b) local x, y = lum(a), lum(b); return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05) end
  local keyTop, keyBottom = rule('[data-hw="beskar"] .dk'):match("linear%-gradient%(180deg,(#%x%x%x%x%x%x),(#%x%x%x%x%x%x)%)")
  assert(keyTop, "MANDALORIAN: painted charcoal keys")
  for _, part in ipairs({ ".lbl", ".hint" }) do
    local ink = rule('[data-hw="beskar"] .dk ' .. part):match("color:(#%x%x%x%x%x%x)")
    assert(ink and ratio(ink, keyTop) >= 4.5 and ratio(ink, keyBottom) >= 4.5, "MANDALORIAN: key " .. part .. " reads at 4.5:1")
  end
  -- Without the CSS Paint API (WebKit, Firefox) the paint() layers drop out: the frame, the top
  -- plate and the rims fall back to smooth, unruled gradients.
  local fallback = content:match("@supports not %(background%-image:paint%(lotj%-wear%)%){(.-)\n}") or ""
  for _, selector in ipairs({ '[data-hw="beskar"] :is(.deck)', '[data-hw="beskar"] :is(.top)', '[data-hw="beskar"] .screen::before,[data-hw="beskar"] .holo::before' }) do
    local body = fallback:match(selector:gsub("[%p]", "%%%0") .. "{([^}]*)}") or ""
    assert(body:find("gradient", 1, true) and not body:find("repeating", 1, true), "MANDALORIAN: " .. selector .. " has a smooth fallback without paint()")
  end
  assert(content:find('%[data%-hw="beskar"%]{%-%-grain%-amount:[%d.]+;%-%-grain%-dark:#%x+;%-%-grain%-light:#%x+'), "MANDALORIAN: dark gunmetal, bright highlights")
  assert(rule('[data-hw="beskar"] .panel'):find("#D9705F", 1, true) and rule('[data-hw="beskar"] .casing'):find("#D9705F", 1, true),
    "MANDALORIAN: a thin salmon-red pinstripe on every plate")
  local visor = rule('[data-hw="beskar"] .sub::before')
  assert(visor:find("#B3202A", 1, true) and visor:find("3px 100%", 1, true), "MANDALORIAN: a T-visor mark before each section label")
  local lights = rule('[data-hw="beskar"] .sub::after')
  assert(lights:find("#F0B040", 1, true) and lights:find("#E8E0CC", 1, true) and lights:find("#E0303A", 1, true),
    "MANDALORIAN: a tight grid of amber lights with a white and a red square")
  assert(rule('[data-hw="beskar"] .top::after'):find("#E0A030", 1, true), "MANDALORIAN: an amber slat vent on the top bar")
  -- The clan badge: an original forge sigil (not a traced emblem), bone white on black in a red and a gold ring.
  local badge = rule('[data-hw="beskar"] .top::before')
  assert(badge:find("data:image/svg+xml", 1, true) and badge:find("flex:0 0 22px", 1, true), "MANDALORIAN: a badge leads the top bar, in its own space")
  for _, colour in ipairs({ "%23B3202A", "%23E0A030", "%23E8E0CC", "%230B0B0C" }) do
    assert(badge:find(colour, 1, true), "MANDALORIAN: the badge carries " .. colour)
  end
  local patch = rule('[data-hw="scrap"] .dk::before')
  assert(patch:find("dashed", 1, true), "PIRATES: patched caps")
  -- On a 40x18 key the label fills x 10..31: the patch sits on the corner, outside it (screen test).
  assert(patch:find("right:-3px", 1, true) and patch:find("top:-3px", 1, true), "PIRATES: the patch stays off the label")
  -- Paint, tape and patches never cover a key's words.
  assert(rule(".dk .lbl,.dk .hint"):find("position:relative;z-index:1", 1, true), "labels lie over the wear")
  -- Rounded consoles: text keeps out of the corner arcs (padding >= radius x .3 + 4 px), and a
  -- section label sits clear of the curve, drawn over the border it straddles (user screenshot, HUTT).
  local themes = dofile("src/domain/deck-themes.lua")
  local rounded = 0
  for _, id in ipairs(themes.ORDER) do
    local theme = themes.get(id)
    local radius = 0
    for n in tostring(theme.vars["box-radius"]):gmatch("(%d+)px") do radius = math.max(radius, tonumber(n)) end
    if radius >= 8 then
      rounded = rounded + 1
      local pad = tonumber(content:match('%[data%-hw="' .. theme.hw .. '"%]{%-%-curve%-pad:(%d+)px}'))
      assert(pad and pad >= radius * 0.3 + 4, id .. ": padding clears its " .. radius .. "px corners")
    end
  end
  assert(rounded >= 6, "the check saw the rounded consoles")
  assert(rule(".left,.room-card,.look,.radar,.tbox,.holo"):find("padding:max(var(--curve-pad,0px)", 1, true),
    "shells and the boxes in their corners pad by their curve")
  -- Concentric corners (user, 2026-12-03): a box inside a rounded shell takes the shell's shape.
  -- Each shell names its inner corners: its own corner (theme r-*) less the gap to its children.
  local inner = rule(".left,.holo,.radar,.tbox,.rp,.bottom")
  for _, c in ipairs({ "tl", "tr", "br", "bl" }) do
    assert(inner:find("--i-" .. c .. ":max(min(2px,var(--r-" .. c .. ",0px)),calc(var(--r-" .. c .. ",0px) - var(--gap)))", 1, true),
      "a shell's inner " .. c .. " corner is its own less the gap")
  end
  assert(inner:find("--in-r:clamp(min(2px,var(--r-min,0px)),calc(var(--r-min,0px) - var(--gap)),8px)", 1, true),
    "boxes in no corner follow the shell's smallest curve, at most 8 px")
  assert(rule(".left,.holo,.radar,.tbox"):find("--gap:max(var(--curve-pad,0px),var(--pad-x))", 1, true), "the gap is the shell's padding")
  assert(rule(".rp"):find("--gap:1px", 1, true) and rule(".bottom"):find("--gap:var(--curve-pad,0px)", 1, true))
  -- Boxes in a corner round that corner; the rest round by --in-r; rows in a casing follow it.
  local corners = {
    [".left > .col > :first-child"] = { "border-top-left-radius:var(--i-tl)", "border-top-right-radius:var(--i-tr)" },
    [".left > .col > :last-child"] = { "border-bottom-left-radius:var(--i-bl)", "border-bottom-right-radius:var(--i-br)" },
    [".left > .col > .keyrow:first-child > .dk:first-child"] = { "border-top-left-radius:var(--i-tl)" },
    [".left > .col > .keyrow:first-child > .dk:last-child"] = { "border-top-right-radius:var(--i-tr)" },
    [".holo > .keyrow:last-child > .dk:first-child,.radar > .radar-keys:last-child > .dk:first-child"] = { "border-bottom-left-radius:var(--i-bl)" },
    [".holo > .keyrow:last-child > .dk:last-child,.radar > .radar-keys:last-child > .dk:last-child"] = { "border-bottom-right-radius:var(--i-br)" },
    [".tbox > .dk.fire:last-child"] = { "border-bottom-left-radius:var(--i-bl)", "border-bottom-right-radius:var(--i-br)" },
    [".dock > .dk:last-child"] = { "border-top-right-radius:var(--i-tr)", "border-bottom-right-radius:var(--i-br)" },
    [".rp-body"] = { "border-radius:0 0 var(--i-br) var(--i-bl)", "overflow:hidden" },
    [".left > .col > :is(.screen,.casing,.inset),.radar > .inset,.holo-stage,.radar-stage,.bottom .cmdbar"] = { "border-radius:var(--in-r)" },
    [".exits > .exit"] = { "border-radius:max(min(2px,var(--in-r)),calc(var(--in-r) - var(--pad-x)))" },
  }
  for selector, wants in pairs(corners) do
    local body = rule(selector)
    for _, want in ipairs(wants) do assert(body:find(want, 1, true), selector .. " has " .. want) end
  end
  -- The map and radar LEGEND keys sit in their shell's top-right corner (re-test, HUTT, NABOO):
  -- the corner less the head's own 4 px padding and the border.
  assert(rule(".holo > .holo-head .legend-btn"):find("border-top-right-radius:max(min(2px,var(--i-tr)),calc(var(--i-tr) - 5px))", 1, true),
    "the map's LEGEND key follows its corner")
  assert(rule(".radar > .box-head .legend-btn"):find("border-top-right-radius:max(min(2px,var(--i-tr)),calc(var(--i-tr) - 1px))", 1, true),
    "the radar's LEGEND key follows its corner")
  -- A browser draws a corner at most half the box: the 56 px bottom panel's corners stop at 28 px,
  -- so its last dock key follows that (re-test: HUTT and MON CAL keys were pills).
  local bottom = rule(".bottom.panel")
  for _, c in ipairs({ "tr", "br" }) do
    assert(bottom:find("--i-" .. c .. ":max(min(2px,var(--r-" .. c .. ",0px)),calc(min(var(--r-" .. c .. ",0px),28px) - var(--gap)))", 1, true),
      "the bottom panel's " .. c .. " corner is capped at half its height")
  end
  assert(content:find(".left > .col > :is(.screen,.casing,.inset),.radar > .inset", 1, true)
    < content:find(".left > .col > :first-child{", 1, true), "corner rules come after the plain inner radius")
  -- In numbers, on every rounded console: the room card's top corners are the panel's less its
  -- gap, at least 2 px, and the card's own padding clears them.
  for _, id in ipairs(themes.ORDER) do
    local theme = themes.get(id)
    local tl = tonumber(theme.vars["r-tl"]:match("%d+"))
    local pad = tonumber(content:match('%[data%-hw="' .. theme.hw .. '"%]{%-%-curve%-pad:(%d+)px}') or "0")
    local gap = math.max(pad, 6)
    if tl >= 8 then
      local want = math.max(math.min(2, tl), tl - gap)
      assert(want >= 2 and want <= tl - gap + 1 and math.max(pad, 8) >= want * 0.3 + 4, id .. ": room card corner " .. want .. "px")
    end
  end
  assert(rule(".sub"):find("position:relative;z-index:1", 1, true)
    and rule(':is([data-hw="senate"],[data-hw="temple"],[data-hw="droid"],[data-hw="beskar"],[data-hw="palace"],[data-hw="royal"],[data-hw="reef"]) .sub')
      :find("margin-left:var(--curve-pad)", 1, true),
    "section labels sit clear of the curve, over the border")
  -- The THEME menu opens under its own button, which stays a toggle (user report).
  assert(rule(".theme-menu"):find("top:calc(100% + 4px)", 1, true), "the THEME menu opens below the top bar")
  assert(content:find('<header class="top"', 1, true) < content:find('id="theme-btn"', 1, true)
    and content:find('id="theme-menu"', 1, true) < content:find("</header>", 1, true), "the menu hangs from the top bar")
end

host.post(D, "ready", {})
assert(host.last(D, "view").view.place == "ground")
host.post(D, "term.ready", {})
assert(host.last(D, "term.reset"), "the terminal answers through the deck")

-- GMCP feeds (partial packets merge).
host.gmcp("Char.Vitals", { hp = 10, maxHp = 20, move = 5, maxMove = 9 })
host.gmcp("Char.Vitals", { hp = 12 })
assert(host.last(D, "view").view.top.items[1].label == "HP 12/20")
host.gmcp("Ship.Info", { hull = 5, maxHull = 10, posX = 1, posY = 2, posZ = 3, piloting = true })
local view = host.last(D, "view").view
assert(view.place == "ship" and view.top.title == "AT HELM" and view.systems.rows[1].label == "HULL", "aboard: the helm screen")
host.gmcp("Ship.Info", {})
assert(host.last(D, "view").view.place == "ground", "off the ship")
host.gmcp("Char.Enemy", { name = "&Ra droid", percent = 30 })
assert(host.last(D, "view").view.enemy.name == "a droid")

-- Chat lines are tagged in the RP LOG.
host.line("You say 'Ready.'")
assert(host.last(D, "tag").text == "Ready.")

-- The room card; the description leaves the terminal.
host.line("Docking Bay 94")
host.line("A wide hangar under a rusted dome.")
host.line("")
host.gmcp("Room.Info", { vnum = 94, name = "Docking Bay 94", exits = { north = 95 } })
assert(host.last(D, "view").view.room.name == "Docking Bay 94")

-- Keys, exits, channels, stations, dock, target panel, map.
host.post(D, "key", { id = "search" })
assert(host.executed[#host.executed] == "search", "a key runs its command as if typed")
host.fireTimers()
local echoed = host.last(D, "term.lines").lines; assert(echoed[#echoed].text == "search" and echoed[#echoed].kind == "echo", "and the RP LOG echoes it")
host.post(D, "key", { id = "sayto" })
assert(host.last(D, "prefill").text == "sayto ")
host.post(D, "exit", { dir = "north" })
assert(host.executed[#host.executed] == "north")
host.post(D, "exit", { dir = "north", peek = true })
assert(host.executed[#host.executed] == "scan north")
host.post(D, "channel", { name = "ooc" })
assert(host.last(D, "view").view.channel == "ooc")
host.post(D, "dock", { id = "datapad" })
assert(host.widgets["lotj-datapad"].visible == true, "DP opens the datapad window")
host.post(D, "dock", { id = "inventory" })
assert(host.executed[#host.executed] == "inventory")
host.line("Health: 100%  Movement: 100%")
assert(host.executed[#host.executed] == "equipment", "worn items are read after the inventory")
host.line("Health: 100%  Movement: 100%")
host.post(D, "dock", { id = "map" })
assert(host.widgets["lotj-holomap"].visible == true, "MAP opens the holomap window")
host.post(D, "dock", { id = "comms" })
host.post(D, "station", { id = "nav" })
host.post(D, "station", { id = "eng" })
host.post(D, "lock", { name = "Junker 24" })
assert(host.executed[#host.executed] == "target Junker 24")
host.post(D, "face", {})
host.post(D, "weapon", { name = "torpedo" })
host.post(D, "fire", {})
assert(host.executed[#host.executed] == "fire torpedo")
host.post(D, "hyperspace", {})
host.post(D, "speed", { value = 5 })
host.post(D, "walk", { vnum = 95 })
host.post(D, "floor", { z = 0 })
host.post(D, "recenter", {})
host.post(D, "unknown", {})
host.post(D, "ready", "junk")
host.events[D].luamsg("junk")

-- LOOKING AT through the host: a sent look's answer leaves the RP LOG.
host.env.onSend(host.session.id, "look Ruhn")
assert(host.line("A heavyset Rodian in a grease-stained jumpsuit.") == false, "the answer is kept off the log")
assert(host.last(D, "view").view.look.lines[1]:find("Rodian"))
host.line("<52hp 100mv>")
assert(host.line("Ruhn waves.") ~= false)

-- Game state: lotj-refresh probes the status commands; their answers stay off the RP LOG.
local before = #host.sends
host.commands["lotj-refresh"]()
assert(host.sends[before + 1] == "score", "the first status probe")
assert(host.line("Score for Testchar.") == false, "the probe's answer is hidden")
assert(host.line("You are resting.") == false)
host.line("")
host.fireTimers()
assert(host.line("Ruhn waves.") ~= false, "other lines still show")
host.gmcp("Room.Info", { vnum = 95, name = "Hall", exits = { south = 94 } })

-- Window resize, the layout lock and the Aurebesh setting.
host.handlers.windowResize({ width = 1600, height = 1000 })
host.commands["lotj-layout"]("unlock")
assert(host.appearance[D].movable == true)
host.commands["lotj-layout"]("lock")
assert(host.appearance[D].movable == false)
host.commands["lotj-layout"]()
host.commands["lotj-layout"]("inset 60")
assert(host.tables["lotj-layout"].inset == 60, "the inset is saved")
host.commands["lotj-layout"]("inset -5")
assert(host.tables["lotj-layout"].inset == 0)
host.commands["lotj-layout"]("inset x")
local saved = fake_host.new({ tables = { ["lotj-layout"] = { inset = 90 } } })
saved.loadPlugin()
-- UI-01 · phone fit: MudForge's phone layout (live: 375 x 812 and 700 x 800) shows widgets
-- from 58 px down to 160 px above the bottom edge, so a narrow deck stops there and its tab bar shows.
local function height(h)
  for i = #h.calls, 1, -1 do
    local call = h.calls[i]
    if call[1] == "resizeWidget" and call[2] == D then return call[4] end
  end
end
local phone = fake_host.new({ window = { width = 375, height = 812 } })
phone.loadPlugin()
assert(height(phone) == 652, "a phone: the deck ends where MudForge's bottom bar starts")
phone.handlers.windowResize({ width = 700, height = 800 })
assert(height(phone) == 640)
-- MudForge v2.0.6923 switches to its phone layout below innerWidth 768 (live 2026-12-04:
-- at 748 x 986 its bottom row started at y 887, over the deck's command line).
phone.handlers.windowResize({ width = 767, height = 986 })
assert(height(phone) == 986 - 160, "767 px: MudForge's phone layout, the phone inset")
phone.handlers.windowResize({ width = 768, height = 986 })
assert(height(phone) == 986 - 92, "768 px: MudForge's desktop layout, the desktop inset")
phone.handlers.windowResize({ width = 1440, height = 900 })
assert(height(phone) == 900 - 92, "a wide window keeps the desktop inset")
phone.handlers.windowResize({ width = 375, height = 812 })
-- Live 2026-12-06: a window that shrank to a phone left the ◈ DECK key at x 923, off the
-- screen, so a phone had no way back to the deck. A resize puts it back in the corner.
local iconMove
for i = #phone.moves, 1, -1 do if phone.moves[i].id == "lotj-deck-icon" then iconMove = phone.moves[i]; break end end
assert(iconMove and iconMove.x == 375 - 170 and iconMove.y == 56, "the ◈ DECK key follows the window")
phone.commands["lotj-layout"]("inset 150")
assert(phone.tables["lotj-layout"].phoneInset == 150, "on a phone, lotj-layout inset sets the phone inset")
assert(phone.tables["lotj-layout"].inset == nil, "and leaves the desktop one")
assert(height(phone) == 662)
phone.commands["lotj-layout"]()
print("PASS: the deck stops above MudForge's bottom bar (lotj-layout inset), on a phone too")
host.commands["lotj-set"]("aurebesh off")
assert(host.last(D, "script").on == false)
print("PASS: the deck covers the window, mounts the terminal and is fed by the game")

-- lotj-layout parts: every part is its own widget; the full deck hides.
local P = "lotj-part-"
for _, name in ipairs({ "top", "left", "log", "right", "command" }) do
  assert(host.widgets[P .. name] and host.widgets[P .. name].visible == false, name .. " part starts hidden")
end
host.commands["lotj-layout"]("parts")
assert(host.widgets[D].visible == false and host.widgets[P .. "log"].visible == true, "the parts replace the deck")
assert(host.widgets.terminal == nil or host.widgets.terminal.visible ~= false)
assert(host.tables["lotj-layout"].layout == "parts", "saved")
assert(host.widgets[P .. "log"].properties.content:find('id="lotj-term-out"', 1, true), "the log part holds the terminal")
assert(not host.widgets[P .. "command"].properties.content:find('id="lotj-term-out"', 1, true))
-- COMMS-04: broadcasts project on the full deck and the top part only.
assert(content:find('id="holocast"', 1, true) and content:find("var LotjHolocast", 1, true), "the full deck projects broadcasts")
assert(host.widgets[P .. "top"].properties.content:find("var LotjHolocast", 1, true), "the top part too")
for _, name in ipairs({ "left", "log", "right", "command" }) do
  assert(not host.widgets[P .. name].properties.content:find('id="holocast"', 1, true), name .. " part: no projector")
end
assert(host.last(P .. "left", "view").view.place, "every part gets the view")
host.line("Ruhn waves again.")
host.fireTimers()
assert(host.last(P .. "log", "term.lines"), "game lines go to the log part")
host.post(P .. "command", "command", { text = "look" })
assert(host.executed[#host.executed] == "look", "the command part runs the command as if typed")
host.post(P .. "command", "command", "junk")
host.commands["lotj-set"]("aurebesh on")
assert(host.last(P .. "top", "script").on == true)
assert(host.widgets[P .. "command"].properties.content:find('id="back-full"', 1, true), "every part has FULL DECK")
assert(not host.widgets[D].properties.content:find('id="back-full"', 1, true), "the full deck does not")
host.post(P .. "top", "layout", { mode = "sideways" })
assert(host.widgets[P .. "top"].visible == true, "an unknown layout changes nothing")
host.post(P .. "top", "layout", { mode = "full" })
assert(host.widgets[D].visible == true and host.widgets[P .. "log"].visible == false, "FULL DECK brings the deck back")
assert(host.tables["lotj-layout"].layout == "full")
host.commands["lotj-layout"]("parts")
host.commands["lotj-layout"]("full")
assert(host.widgets[D].visible == true and host.widgets[P .. "log"].visible == false)
-- ◱ MUDFORGE turns the deck off: MudForge's own layout comes back, and the floating ◈ DECK key turns it on again.
assert(host.widgets["lotj-deck-icon"].visible == false, "no ◈ DECK key while the deck is on")
host.post(D, "layout", { mode = "off" })
assert(host.widgets[D].visible == false and host.widgets[P .. "log"].visible == false, "the deck and its parts go away")
assert(host.widgets["chat"] == nil or host.widgets["chat"].visible ~= false, "MudForge's own widgets come back")
assert(host.widgets["lotj-deck-icon"].visible == true and host.tables["lotj-layout"].layout == "off")
host.post("lotj-deck-icon", "deck", {})
assert(host.widgets[D].visible == true and host.widgets["lotj-deck-icon"].visible == false, "◈ DECK turns it back on")
host.commands["lotj-layout"]("off")
assert(host.widgets[D].visible == false)
local offStart = fake_host.new({ tables = { ["lotj-layout"] = { layout = "off" } } })
offStart.loadPlugin()
assert(offStart.widgets[D].visible == false and offStart.widgets["lotj-deck-icon"].visible == true, "a saved off stays off")
host.commands["lotj-layout"]("full")
local partsStart = fake_host.new({ tables = { ["lotj-layout"] = { layout = "parts" } } })
partsStart.loadPlugin()
assert(partsStart.widgets[D].visible == false and partsStart.widgets[P .. "left"].visible == true, "starts as saved")
-- Default places: the full deck's columns above the bottom inset, title bars counted.
local win = partsStart.window
local cmd, top = partsStart.widgets[P .. "command"].config, partsStart.widgets[P .. "top"].config
assert(top.size.height == 62 and top.size.width == win.width, "the status bar plus its title bar")
assert(cmd.position.y + cmd.size.height == win.height - 92, "the command bar ends at the inset")
assert(partsStart.widgets[P .. "log"].config.position.x == partsStart.widgets[P .. "left"].config.size.width)
print("PASS: lotj-layout parts shows each part as its own widget, full brings the deck back")

-- Switched off: no deck, the old widgets stay.
local off = fake_host.new({ tables = { ["lotj-settings"] = { deck = false } } })
off.loadPlugin()
assert(off.widgets[D] == nil and off.commands["lotj-layout"] == nil)
print("PASS: lotj-set deck off keeps MudForge's widgets")

do -- loaded mid-session: the stored GMCP fills the deck at once
  local reloaded = fake_host.new({ gmcp = {
    ["Char.Vitals"] = { hp = 7, maxHp = 9, move = 3, maxMove = 4 },
    ["Char.Info"] = { name = "Testchar" },
    ["Room.Info"] = { vnum = 5, name = "The Cockpit", exits = { south = 4 } },
  } })
  reloaded.loadPlugin()
  reloaded.post(D, "ready", {})
  local view = reloaded.last(D, "view").view
  assert(view.top.items[1].label == "HP 7/9", "vitals from the stored packet")
  assert(view.room and view.room.name == "The Cockpit", "the room from the stored packet")
  print("PASS: a plugin loaded mid-session replays MudForge's stored GMCP")
end

do -- the plugin's own messages: MudForge's terminal is under the deck, so they reach the RP LOG
  local noted = fake_host.new()
  noted.loadPlugin()
  noted.post(D, "term.ready", {})
  noted.commands["lotj-refresh"]()
  noted.fireTimers()
  local found = false
  for _, message in ipairs(noted.messages[D] or {}) do
    for _, line in ipairs(message.event == "term.lines" and message.lines or {}) do
      found = found or (line.kind == "note" and line.text:find("^LOTJ") ~= nil)
    end
  end
  assert(found, "a print is also a note in the RP LOG")
  print("PASS: the plugin's messages show in the RP LOG")
end

do -- boarding, landing and leaving: LotJ sends no Ship.Info, its lines move the deck (live 2026-12-02)
  local walker = fake_host.new()
  walker.loadPlugin()
  walker.post(D, "ready", {})
  walker.gmcp("Room.Info", { vnum = 614, name = "Rental Garage | Ring of Kafrene ", planet = "Ring of Kafrene", exits = { north = 0 } })
  assert(walker.last(D, "view").view.place == "ground")
  walker.line("You enter Z-95 Academy Trainer 'ZF05'.")
  assert(walker.last(D, "view").view.place == "ship", "boarding: the helm")
  walker.gmcp("Room.Info", { vnum = 73713, name = "Z-95 Academy Trainer Cockpit", planet = "Ring of Kafrene", exits = {} })
  assert(walker.last(D, "view").view.place == "ship", "a ship room with a planet stays the helm")
  walker.gmcp("Ship.Info", { hull = 60, maxHull = 60, piloting = true, speed = 0, maxSpeed = 75, posX = 4988, posY = 5025, posZ = 4971 })
  local pad = walker.last(D, "view").view
  assert(pad.throttle == false and pad.cockpit and pad.cockpit.space == false, "on the pad (LotJ sends posX docked): the hangar, no stars")
  walker.line("The ship leaves the platform far behind as it completes its inaugural launch.")
  local up = walker.last(D, "view").view
  assert(up.throttle == true and up.cockpit.space == true, "in space: the throttle is live, the canopy shows the stars")
  walker.line("Landing sequence complete.")
  assert(walker.last(D, "view").view.throttle == false, "landed: no longer in space")
  walker.line("You exit the ship.")
  assert(walker.last(D, "view").view.place == "ground", "leaving: the ground screen")
  walker.line("Copyover recovery complete.")
  local warned = false
  for _, call in ipairs(walker.calls) do
    warned = warned or (call[1] == "print" and tostring(call[2]):find("copyover") ~= nil)
  end
  assert(warned, "a copyover tells the player to reconnect if updates stop")
  walker.gmcp("Char.Info", { name = "Testchar", botting = true })
  local items = walker.last(D, "view").view.top.items
  assert(items[#items].label == "BOTTING", "Char.Info.botting reaches the top bar")
  walker.gmcp("Char.Info", { name = "Testchar", botting = false })
  items = walker.last(D, "view").view.top.items
  assert(#items == 0 or items[#items].label ~= "BOTTING")
  walker.gmcp("Char.Info", { name = "Testchar" })
  print("PASS: leaving a ship returns the deck to the ground screen; a copyover warns; BOTTING shows")
end

do -- radar from a deck key or typed: the readout reaches the deck (recorded live 2026-12-02)
  local pilot = fake_host.new()
  pilot.loadPlugin()
  pilot.post(D, "ready", {})
  pilot.gmcp("Ship.Info", { hull = 60, maxHull = 60, piloting = true, posX = 4899, posY = 5214, posZ = 4756 })
  pilot.env.onSend(pilot.session.id, "radar")
  for _, line in ipairs({
    "Newbie Academy",
    "Ring of Kafrene                                           5000 5000 5000",
    "Light Carrack Cruiser 'Training Day'                      7000 7000 7000",
    "Regional Academy Shuttle 'Legends'                        5500 5500 5500",
    "Your Coordinates:                                         4899 5214 4756",
  }) do pilot.line(line) end
  pilot.fireTimers()
  local contacts = pilot.last(D, "view").view.contacts
  assert(#contacts == 3, "every contact of a radar the player sent: " .. #contacts)
  assert(pilot.line("Health: 100%  Movement: 100%") == false, "the prompt is in the top bar")
  pilot.env.onSend(pilot.session.id, "radar")
  assert(pilot.line("Ring of Kafrene                                           5000 5000 5000") == false, "a radar row is in CONTACTS")
  pilot.commands["lotj-set"]("deck_hide_known off")
  assert(pilot.line("Health: 100%  Movement: 100%") ~= false, "the setting keeps the prompt")
  print("PASS: a radar sent from the deck or typed fills the deck's contacts")
end

do -- the flight update line: the radar's position, kept off the RP LOG while the deck is on
  local flyer = fake_host.new()
  flyer.loadPlugin()
  flyer.post(D, "ready", {})
  flyer.gmcp("Ship.Info", { hull = 60, maxHull = 60, piloting = true })
  assert(flyer.line("Speed: 75  Fuel Level: 97%  Coords: 4337 6405 3400") == false, "hidden from the RP LOG")
  local found = false
  for _, message in ipairs(flyer.messages["lotj-navigation"] or {}) do
    found = found or (message.position ~= nil and message.position.x == 4337)
  end
  assert(flyer.line("Speed: fast") ~= false)
  print("PASS: the flight update line feeds the position and leaves the RP LOG")
end

do -- deck theme: neutral by default, a clan console from the picker or lotj-deck-theme, saved per world
  local themed = fake_host.new()
  themed.loadPlugin()
  themed.post(D, "ready", {})
  local message = themed.last(D, "deckTheme")
  assert(message.id == "neutral" and message.label == "NEUTRAL" and #message.list == 18 and message.hw == "freighter",
    "neutral on load, with the list")
  themed.post(D, "theme", { id = "jedi" })
  message = themed.last(D, "deckTheme")
  assert(message.id == "jedi" and message.vars.amber == "#D9A55A" and message.hw == "temple", "the picker applies the clan console")
  local padTheme = themed.last("lotj-datapad", "theme")
  assert(padTheme and padTheme.vars.ph == "#9ed8f0", "the pads follow the console")
  assert(themed.tables["lotj-layout"].theme == "jedi", "saved with the layout")
  themed.commands["lotj-deck-theme"]("Galactic Republic")
  themed.commands["lotj-deck-theme"]("The Galactic Republic")
  assert(themed.last(D, "deckTheme").id == "republic", "by clan name")
  themed.commands["lotj-deck-theme"]("tatooine")
  assert(themed.last(D, "deckTheme").id == "republic", "an unknown name changes nothing")
  themed.post(D, "theme", { id = "nope" })
  -- The clan from Char.Info marks its console in the menu.
  themed.gmcp("Char.Info", { name = "Testchar", clan = "The Jedi Order" })
  local suggested
  for _, entry in ipairs(themed.last(D, "deckTheme").list) do if entry.suggested then suggested = entry.id end end
  assert(suggested == "jedi", "the menu marks the clan's console")
  themed.gmcp("Char.Info", { name = "Testchar", clan = "The Jedi Order" })
  local again = fake_host.new({ tables = { ["lotj-layout"] = { theme = "cis" } } })
  again.loadPlugin()
  again.post(D, "ready", {})
  assert(again.last(D, "deckTheme").id == "cis", "the saved theme comes back")
  assert(again.widgets["lotj-datapad"].properties.content:find("--ph:#ffa64a", 1, true), "pads open in the saved console")
  -- A hidden pad's page loads (again) when shown, in the console it was made
  -- with, and misses the theme posts made meanwhile (DECK-19 client check):
  -- its ready gets the current console.
  again.commands["lotj-deck-theme"]("salvage")
  local function answer(id)
    local before = #(again.messages[id] or {})
    again.post(id, "ready", {})
    for index = before + 1, #(again.messages[id] or {}) do
      local message = again.messages[id][index]
      if message.event == "theme" then return message end
    end
  end
  local reopened = answer("lotj-holomap")
  assert(reopened and reopened.vars["holo-line"] == "#5FE08A" and reopened.vars.ph == "#6ff09a",
    "a pad that loads gets the current console, holo screen included")
  assert(answer("lotj-datapad").vars.ph == "#6ff09a", "every pad")
  print("PASS: the deck theme is chosen, saved and restored")
end

do -- CHARACTER: INV opens the panel; the answer fills it and leaves the RP LOG; tabs and item keys act
  local me = fake_host.new()
  me.loadPlugin()
  me.post(D, "ready", {})
  me.gmcp("Char.Vitals", { hp = 1, maxHp = 1 })
  me.post(D, "dock", { id = "inventory" })
  assert(me.executed[#me.executed] == "inventory", "INV reads the inventory")
  assert(me.last(D, "view").view.character.open and me.last(D, "view").view.character.tab == "inventory")
  assert(me.line("You are carrying:") == false and me.line("     A portable datapad") == false, "kept off the RP LOG")
  assert(me.line("Health: 100%  Movement: 100%") == false)
  assert(me.last(D, "view").view.character.inventory[1].key == "datapad")
  me.post(D, "char", { op = "act", a = "look", b = "datapad" })
  assert(me.executed[#me.executed] == "look datapad")
  me.post(D, "char", { op = "act", a = "drop", b = "datapad" })
  assert(me.last(D, "prefill").text == "drop datapad ")
  me.post(D, "char", { op = "tab", a = "stats" })
  assert(me.executed[#me.executed] == "score")
  me.post(D, "char", { op = "refresh" })
  me.post(D, "char", { op = "open", a = "who" })
  assert(me.executed[#me.executed] == "who")
  me.post(D, "char", { op = "close" })
  assert(me.last(D, "view").view.character.open == false)
  me.post(D, "char", { op = "dance" })
  print("PASS: the CHARACTER panel opens from INV, reads its tabs and acts without typing")
end

do -- HELP opens the Holocron; AUTO opens the automations panel: bot loops and switches as keys
  local me = fake_host.new()
  me.loadPlugin()
  me.post(D, "ready", {})
  me.widgets["lotj-holocron"].visible = false
  me.post(D, "dock", { id = "help" })
  assert(me.widgets["lotj-holocron"].visible == true, "HELP shows the Holocron")
  me.post(D, "dock", { id = "auto" })
  local auto = me.last(D, "view").view.automation
  assert(auto.open and auto.bot.status == "idle" and #auto.loops == 5 and #auto.settings > 10)
  me.post(D, "auto", { op = "toggle", a = "automap" })
  local automap
  for _, s in ipairs(me.last(D, "view").view.automation.settings) do if s.key == "automap" then automap = s end end
  assert(automap.on == false, "the switch flips the setting")
  me.post(D, "auto", { op = "loop", a = "ponder" })
  assert(me.executed[#me.executed - 1] == "bot start" and me.executed[#me.executed] == "ponder")
  assert(me.last(D, "view").view.automation.bot.status == "ponder: ponder")
  me.line("You ponder for some time, but fail to figure anything out.")
  assert(me.executed[#me.executed] == "ponder")
  me.post(D, "auto", { op = "loop", a = "study" })
  assert(me.last(D, "prefill").text == "lotj-bot study ")
  me.post(D, "auto", { op = "stop" })
  assert(me.last(D, "view").view.automation.bot.running == false)
  me.post(D, "auto", { op = "close" })
  assert(me.last(D, "view").view.automation.open == false)
  print("PASS: HELP opens the Holocron and AUTO runs bot loops and switches without typing")
end

do -- UI-01: the narrow deck's pane is saved per character; shortcuts reach the deck from MudForge's prompt
  local me = fake_host.new({ tables = { ["lotj-layout"] = { pane = "right" } } })
  me.loadPlugin()
  me.post(D, "ready", {})
  assert(me.last(D, "view").view.pane == "right", "the saved pane comes back on reload")
  me.post(D, "pane", { id = "left" })
  assert(me.last(D, "view").view.pane == "left" and me.tables["lotj-layout"].pane == "left", "a tab is saved")
  me.post(D, "pane", { id = "nowhere" })
  assert(me.tables["lotj-layout"].pane == "left", "no such pane: nothing saved")
  -- addMacro keys (MudForge's prompt keeps the keyboard, docs/mudforge-feedback.md 4.6).
  assert(me.press("Alt+Shift+Right") and me.last(D, "view").view.pane == "center")
  assert(me.press("Alt+Shift+Left") and me.last(D, "view").view.pane == "left")
  assert(me.press("Alt+Shift+M") and me.tables["lotj-layout"].pane == "right")
  assert(me.press("Alt+Shift+L") and me.press("Alt+Shift+R") and me.tables["lotj-layout"].pane == "left")
  assert(me.press("Alt+Shift+T") and me.last(D).event == "themeMenu", "the THEME menu opens on the deck")
  assert(me.press("Alt+Shift+K") and me.last(D).event == "keys", "the keyboard goes to the deck's keys")
  -- While the keyboard is inside the deck's page MudForge's macros never see a key: the page
  -- learns the shortcut keys on ready and sends them back, and they run the same actions.
  me.post(D, "ready", {})
  local keys = me.last(D, "shortcuts").keys
  assert(keys["Alt+Shift+T"] and keys["Alt+Shift+Left"] and not keys["Alt+Shift+D"], "the page learns the deck's keys")
  me.post(D, "shortcut", { key = "Alt+Shift+M" })
  assert(me.tables["lotj-layout"].pane == "right", "a shortcut typed in the page runs the same action")
  me.post(D, "shortcut", { key = "Alt+Shift+T" })
  assert(me.last(D).event == "themeMenu")
  local sent = #me.messages[D]
  me.post(D, "shortcut", { key = "Alt+Shift+D" })
  assert(#me.messages[D] == sent, "not a deck shortcut: nothing")
  local named = {}
  for _, macro in ipairs(me.macros) do if macro.key:match("^Alt%+Shift") then named[#named + 1] = macro.options and macro.options.name end end
  assert(#named == 7 and named[1]:find("^LOTJ deck"), "seven named deck shortcuts")
  -- The command palette (Ctrl+K): the same actions and every console, all by keyboard.
  assert(me.runPalette("LOTJ deck · RP LOG panel") and me.tables["lotj-layout"].pane == "center")
  assert(me.runPalette("LOTJ deck · THEME menu") and me.last(D).event == "themeMenu")
  assert(me.runPalette("LOTJ deck theme · JEDI ORDER") and me.tables["lotj-layout"].theme == "jedi", "a console from the palette")
  local consoles = 0
  for _, row in ipairs(me.palette) do if row.title:find("^LOTJ deck theme · ") then consoles = consoles + 1; assert(row.section == "LOTJ deck") end end
  assert(consoles == 18, "every console is a palette row")
  -- The deck off: the shortcuts do nothing to it.
  me.commands["lotj-layout"]("off")
  local before = #(me.messages[D] or {})
  me.press("Alt+Shift+T")
  assert(#(me.messages[D] or {}) == before, "no deck shown: no menu")
  print("PASS: UI-01 pane saved per character; Alt+Shift shortcuts and palette rows drive the deck")
end

do -- ROOM-06: HAIL opens its own screen with the destinations; a click hails there
  local me = fake_host.new()
  me.loadPlugin()
  me.post(D, "ready", {})
  me.post(D, "key", { id = "hail" })
  assert(me.executed[#me.executed] == "hail")
  me.env.onSend(me.session.id, "hail") -- the client tells every sent command
  local hail = me.last(D, "view").view.hail
  assert(hail.open and hail.loading, "the screen opens while the answer comes")
  me.line(" LIBRARY  - Takes you to a nearby library for RESEARCH.")
  me.line(" HOTEL    - Takes you to a nearby hotel, to quit in.")
  me.line("Health: 100%  Movement: 100%")
  hail = me.last(D, "view").view.hail
  assert(not hail.loading and #hail.places == 2 and hail.places[2].name == "Hotel")
  me.post(D, "hail", { op = "go", a = 1 })
  assert(me.executed[#me.executed] == "hail library" and me.last(D, "view").view.hail.open == false)
  me.post(D, "hail", { op = "open" })
  assert(me.executed[#me.executed] == "hail" and me.last(D, "view").view.hail.open and me.last(D, "view").view.hail.loading)
  me.post(D, "hail", { op = "close" })
  assert(me.last(D, "view").view.hail.open == false)
  me.post(D, "hail", { op = "dance" })
  print("PASS: HAIL lists its destinations in a window; a click sends hail <place>")
end

do -- ROOM-07: a command the room's text suggests is a key under the description
  local me = fake_host.new()
  me.loadPlugin()
  me.post(D, "ready", {})
  for _, line in ipairs({ "Entering The Newbie Academy", "Welcome! To travel quickly, type HAIL by itself, or",
    "type 'HAIL (LOCATION)' when you know where to go.", "Obvious exits:", "North - Academy Hall",
    "Health: 100%  Movement: 100%" }) do me.line(line) end
  me.gmcp("Room.Info", { vnum = 540, name = "Entering The Newbie Academy", exits = { "north" } })
  local hints = me.last(D, "view").view.room.hints
  assert(#hints == 2 and hints[1].label == "HAIL" and hints[2].label == "HAIL ▸", #hints)
  me.post(D, "hint", { index = 1 })
  assert(me.executed[#me.executed] == "hail")
  me.post(D, "hint", { index = 2 })
  assert(me.last(D, "prefill").text == "hail ")
  local before = #me.executed
  me.post(D, "hint", { index = 9 })
  assert(#me.executed == before, "no such hint: nothing sent")
  print("PASS: the room's suggested commands are keys: HAIL sends, HAIL ▸ prefills")
end
