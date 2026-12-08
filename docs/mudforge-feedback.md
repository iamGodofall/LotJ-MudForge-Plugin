# MudForge feedback from the LOTJ Companion plugin

Things in the MudForge app, plugin API and libraries that **behave wrongly or
raise errors**, found while building LOTJ Companion, a full-screen console
plugin for Legends of the Jedi. Things we could not find a way to do, with no
error, are in [mudforge-questions.md](mudforge-questions.md).

Each item gives:
- where it was seen, the steps and a minimal code sample to reproduce it;
- what we expected and what happened, with the evidence (log line, DOM probe
  or screenshot);
- what the plugin does today, with the file, and what would fix it.

New items go at the end of their section, with the date found.

**Clients used:**
- MudForge desktop **v2.0.6762** (Windows 11 and macOS);
- the web client at play.mudvault.org, **v2.0.6923**, in Chromium.

The plugin's source is at `maxjonata/LotJ-MudForge-Plugin` (private for now).
Paths below are relative to it.

---

## 1. HTML widgets and the Lua ↔ page bridge

### 1.1 Lua lists reach the page as objects, not arrays (2026-11-30)
**Seen on:** desktop 2.0.6762.

**Steps:**
1. Create an HTML widget with a page that logs what it receives.
2. Send it a Lua sequence and an empty table.

```lua
local id = createWidget({ type = "html", name = "probe", properties = { content = [[
<script>mudforge.onMessage(function (m) {
  console.log(JSON.stringify(m), Array.isArray(m.list), Array.isArray(m.empty));
  m.list.forEach(function (x) {});   // throws
});</script>]] } })
sendWidgetMessage(id, { list = { "a", "b", "c" }, empty = {} })
```

- **Expected:** `{"list":["a","b","c"],"empty":[]} true true`.
- **Actual:** `{"list":{"1":"a","2":"b","3":"c"},"empty":{}} false false`, then `TypeError: m.list.forEach is not a function`.
- **Impact:** every list the plugin sends broke on the real client: ship gauges, room description, exits. Offline tests had passed, because they used real arrays.
- **Workaround:** every page runs each message through `LotjNorm` (`src/adapters/ui/lotj-ui-kit.lua`). It turns objects keyed `1..n` back into arrays, `{}` into `[]`, and drops `null` holes.
- **Request:** convert Lua sequences to JS arrays in `sendWidgetMessage`, as `json.encode` does. Offer a way to mark an empty table as an array (for example `json.array()`).

### 1.2 `t[#t + 1] = nil` leaves a hole that reaches the page as `null` (2026-11-30)
**Seen on:** desktop 2.0.6762.

```lua
local out = {}
out[#out + 1] = "a"
out[#out + 1] = nil        -- standard Lua 5.1: no-op
out[#out + 1] = "b"
sendWidgetMessage(id, { list = out })
```

- **Expected:** `["a","b"]`.
- **Actual:** the page got a `null` between the two (`{"1":"a","2":null,"3":"b"}` before 1.1's fix).
- **Evidence:** the station console threw `TypeError: Cannot read properties of null (reading 'index')`.
- **Workaround:** the plugin never appends `nil`, and `LotjNorm` drops `null` entries.
- **Request:** match Lua 5.1, where assigning `nil` past the end is a no-op, or document the difference next to the other table notes in the guide.

### 1.4 Widget JavaScript errors carry no stack or line (2026-11-30)
**Seen on:** desktop 2.0.6762.

```lua
createWidget({ type = "html", name = "boom", properties = { content =
  [[<script>mudforge.onMessage(function () { null.x; });</script>]] } })
sendWidgetMessage("boom", {})
```

- **Actual:** the PLUGIN WARNING says only `the widget's onMessage handler threw: TypeError: Cannot read properties of null (reading 'x')`. *Copy details* adds nothing.
- **Impact:** with a dozen widgets, finding which widget and which line failed took guesswork.
- **Request:** include the widget id or name and the error's stack (file and line inside the page) in the warning and in *copy details*.

## 2. Theming and layout

### 2.2 `setWidgetAppearance` gives no usable result (2026-11-30)

```lua
print(setWidgetAppearance("no-such-widget", { showTitleBar = false }))   -- prints a warning, returns nil
print(setWidgetAppearance("terminal", { showTitleBar = false }))         -- returns nil too
```

- **Request:** return `true` or `false`, so a plugin can tell which widgets it actually styled.

### 2.4 The terminal cannot be replaced (2026-11-30, updated 2026-12-01)
**Seen on:** desktop 2.0.6762 and web 2.0.6923.

The plugin draws its own terminal (the deck's RP LOG) from `onLine`, to replace MudForge's.

- **Command input:** the input belongs to the terminal, and `hideWidget("terminal")` does nothing on phones.
- **Workaround (shipped):** `src/adapters/ui/lotj-terminal.lua` is fed from `onLine` and runs typed commands with `executeCommand`.
- **What a plugin terminal still cannot get:**
  - **Client and plugin output.** `print`, `echo`, `hyperlink`, `[INFO]` notices and the text a `registerCommand` handler returns go only to MudForge's terminal. `lotj-set` typed in our terminal answers in the hidden one. (We now mirror our own `print` into the RP LOG.)
  - **Blank lines.** `onLine` is not called for a blank line, so paragraph breaks in the game text are lost.
  - **Trigger gags.** `onLine` runs before triggers, so a line a trigger later hides (or replaces with a `hyperlink`) still reaches us.
  - **Password mode.** Telnet ECHO off is not exposed; we guess it from a `Password:` prompt.
  - **Focus.** `focusPrompt` targets MudForge's hidden input, not the deck's command slot.
- **Request:** a standalone command-input widget, or an API to show the terminal's output inside a plugin widget, so a plugin can provide the whole screen. Failing that: an output hook for client and plugin lines, blank lines in `onLine`, the telnet echo state, and a way to redirect `focusPrompt`.

### 2.5 Phones can't play in landscape (2026-12-06)
**Seen on:** web 2.0.6923, phone viewport (740 × 360, touch).

- **Steps:** open play.mudvault.org on a phone and turn it sideways.
- **Expected:** the session keeps running in a wide layout, as on a small laptop or a tablet.
- **Actual:** the client covers everything with "Rotate your device · MudForge works best in portrait on phones", and plugin widgets stay behind it until the phone is upright again.
- **Impact:** a plugin can't offer a landscape layout on a phone (wider map, a two-column deck, a game pad), even though it lays out fine at that size.
- **Workaround:** none. The deck lays out at any width, and its pads get their size back after the turn (`src/adapters/ui/lotj-pad-host.lua`).
- **Request:** a setting or a plugin flag that allows landscape on phones, or show the notice once and let the player dismiss it.

### 2.6 Phone panels (Party, Chat) have no close button (2026-12-06)
**Seen on:** web 2.0.6923, phone viewport (375 × 812, touch).

- **Steps:** on a phone, open ⌄ (sessions and tools) and tap Party, or Chat.
- **Expected:** the panel has a ✕ or a back control, as dialogs do.
- **Actual:** the panel fills the screen with no way out on it. A player has to find that tapping the same tool in the ⌄ menu again turns it off. With Party and Chat both on, turning one off shows the other, so neither the terminal nor a plugin widget comes back until both are off. (Found by the player: "when I open the party menu it has nowhere to close".)
- **Impact:** on a phone, a player who opens Party out of curiosity loses the game screen. With a plugin that draws the whole screen (the LOTJ deck), it looks as if the plugin broke.
- **Workaround:** none in the plugin: it cannot close or detect MudForge's built-in panels.
- **Request:** a ✕ (or a back arrow) on each phone panel, or a swipe down to close it. Separately, an event or `getWidgetProperty` for the built-in panels, so a plugin can tell the player how to get back.

### 2.7 The phone's quick actions and command row can't be sized or styled (2026-12-07)
**Seen on:** web, phone viewport (375 × 812, touch).

- **Steps:** on a phone, with a plugin that draws its own deck (keys 25 px tall, the player's choice), look at the bottom of the screen.
- **Expected:** a plugin, or the player, can make the Quick Actions row (Look, Inv, Who, Score) and the command row (Enter, ›, ˄, ˅, Send) shorter, or give them the plugin's look.
- **Actual:** both rows keep their own size (about 40 and 48 px, close to 100 px with their gaps) and MudForge's look. Settings → Automation → Quick Actions can only edit, disable or hide the buttons ("Show quick actions on phones"). There is no size setting and no plugin API for either row. (Found by the player: "the bottom buttons could also shrink and match the interface".)
- **Impact:** about one eighth of a 812 px screen goes to two rows that look different from the deck right above them. The deck already has its own command bar and keys.
- **Workaround:** the player can turn off "Show quick actions on phones". The command row stays.
- **Request:** a compact size for both rows (a setting), and a plugin call to hide or theme them, for example `setQuickActionsVisible(false)` or theme colours that reach them, so a full-screen plugin can use its own command bar.

## 4. Commands and terminal output

### 4.1 Silent commands print an empty plugin tag (2026-11-30)

```lua
registerCommand("lotj-quiet", function() showWidget("probe") end, "Opens a window")
-- typing lotj-quiet prints a bare "[LOTJ Companion]" line
```

- **Request:** don't print the tag when the command printed nothing.

### 4.2 A hidden terminal stops `onLine` (2026-12-01)
**Seen on:** desktop 2.0.6923 and web 2.0.6923.

**Steps:**
1. In `init()`, call `hideWidget("terminal")` and log each line that `onLine` receives.
2. Connect and log in.

```lua
function init() hideWidget("terminal") end
function onLine(sessionId, raw, clean) appendPluginFile("lines.log", clean .. "\n") end
```

- **Expected:** every game line reaches `onLine`.
- **Actual:** nothing arrives: no login screen, no room text. Commands still go out. `showWidget("terminal")` makes every queued line arrive at once.
- **Impact:** a plugin that draws its own terminal must keep MudForge's terminal on screen, behind its widgets.
- **Workaround:** the deck no longer hides `"terminal"` (`BUILT_IN` in `src/adapters/ui/lotj-deck.lua` is `{ "chat", "group", "status" }`); the full-screen deck covers it.
- **Request:** deliver the session's lines to `onLine` whether or not the terminal widget is shown, or document that a hidden terminal pauses line processing.

### 4.3 `walkTo` needs a visible map widget (2026-12-01)
**Seen on:** web 2.0.6923.

```lua
hideWidget("map")
walkTo(609, function(ok, err) print(ok, err) end)
-- false   Map widget is not open (no response to "walk-to" within 2000ms)
```

- **Impact:** a plugin with its own map UI must keep a MudForge map widget mounted just so the walker works. The guide documents it ("need the map widget to be open").
- **Workaround:** the deck no longer hides `"map"`; it stays under the deck.
- **Request:** let the walker run headless, as the mapper's data functions already do.

### 4.4 A docked widget can't be undocked or detected by a plugin (2026-12-02)
**Seen on:** web 2.0.6923.

**Steps:**
1. Create a widget with the native title bar; the player drags it onto another widget's edge, so it docks.
2. In a later version, create it with `appearance = { showTitleBar = false, movable = false }`.
3. Move it from Lua.

```lua
createWidget({ type = "html", name = "lotj-comms-hub", appearance = { showTitleBar = false, movable = false },
  position = { x = 675, y = 466 }, size = { width = 360, height = 420 } })
moveWidget("lotj-comms-hub", 470, 261)   -- ignored: the layout owns a docked widget
```

- **Actual:** the widget opens in its old tile (304 × 738 at 404, 48 instead of 360 × 420 at 675, 466). `moveWidget` is ignored, as the guide says for docked widgets. Without a title bar, the player has nothing to Shift + drop to float it again.
- **Evidence:** our page posted `grip {"dx":-40,"dy":60}` (logged by wrapping `mudforge.send`), and the iframe's rectangle stayed `{"x":404,"y":48,"width":304,"height":738}`.

![The old Comms Hub stuck in a full-height tile](feedback/img/mudforge-4-4-docked-tile.jpg)

- **Impact:** changing a widget's chrome can strand a widget the player docked long ago.
- **Workaround:** the bare pads now start under new names (`lotj-comms`, `lotj-navigation`), so they float (`src/lotj.lua`).
- **Request:** `isWidgetDocked(id)` and `floatWidget(id)` (or `moveWidget(id, x, y, { float = true })`), or a `createWidget` option that never docks.

### 4.5 The 20 px top-edge handle swallows the page's mouse events even with `movable = false` (2026-12-02)
**Seen on:** web 2.0.6923.

**Steps:**
1. Create a frameless widget that cannot move: `appearance = { showTitleBar = false, movable = false }`.
2. Its page has its own drag strip at the very top (`#lotj-grip`, 9 px tall, `position: fixed; top: 0`).
3. Press the mouse on the strip and drag.

- **Expected:** the page gets `pointerdown` and `pointermove`, as it does lower down.
- **Actual:** nothing reaches the page. A DOM probe from the client at the widget's top shows one of the client's own elements covering the first 20 px:

```js
// in the client page, for each y from 1 to 16 px below the widget's top edge:
document.elementFromPoint(left + 180, top + y)
// → DIV.jsx-1eb390156b1fe83d "absolute top-0 left-0 right-0 h-5 z-10"   (every y up to 20)
```

The band painted red from the console (2026-12-02, web 2.0.6923). It covers the top of the full-screen deck, which is created with `movable = false`:

![The client's 20 px handle, painted red, over the deck's top bar](feedback/img/mudforge-4-5-top-handle.png)

- **Impact:** a frameless widget can't use its own top edge for anything clickable. A drag strip there never works.
- **Workaround:** the strip sits just under that band (`top: 20px`), and the band is painted as hull (`src/adapters/ui/lotj-console-skin.lua`).
  The full-screen deck hit it too (2026-12-02): its top-bar keys (KEY COLOURS, ◱ MUDFORGE, THEME) answered only on their bottom 2 px. The bar now starts 20 px lower and keeps 64 px free on the right, where the band's ⚙ *Widget Settings* button sits (32–56 px from the edge) (`src/adapters/ui/lotj-deck.lua`).
- **Request:** don't lay the top-edge handle over the page when the widget is not movable, or document the 20 px band.

### 4.6 A widget page can't count on Escape, and a plugin can't bind it (2026-12-03)
**Seen on:** desktop client, full-screen deck widget (`lotj-deck`).

**Steps:**
1. Open the deck's THEME menu (a plain `<div>` the page shows and hides).
2. The page listens on `document` for `keydown` (Escape) and for clicks outside the menu.
3. Press Escape, or click elsewhere on the deck.

- **Expected:** the page gets the key and the click, as it does in a browser.
- **Actual:** the menu stays open. The client returns keyboard focus to its prompt, so the page's `keydown` never fires. A plugin macro can't stand in: `addMacro` refuses Escape on its own (without Ctrl, Alt or Cmd only F1–F24 and the numpad can be bound), and `registerWidgetEvent(id, "keydown")` fires only while the widget has focus.
- **Impact:** a popup inside a widget has no reliable keyboard dismissal.
- **Seen again** (2026-12-03, web client on play.mudvault.org, Chromium): the deck's iframe never has focus (`document.hasFocus()` is false). Escape opens and closes the client's own fixed overlay (the MUD BROWSER and "Support the client" screen, `z-index: 100`) above the deck. While that overlay is open it also takes the clicks meant for the deck. So Escape can't reach a plugin page at all while the client uses it for its overlay.
- **Workaround:** the menu takes focus when it opens, listens in the capture phase for `pointerdown`, `click` and `keydown`, and ends with its own ✕ CLOSE key (`src/adapters/ui/lotj-deck.lua`).
- **Request:** deliver Escape to the focused or topmost widget page before the prompt or the client's overlay takes it, or let `addMacro` bind Escape for a widget while it is shown (and skip the overlay toggle when a plugin handled it).

### 4.7 A plugin can't give a widget the keyboard focus (2026-12-03)
**Seen on:** the plugin API (guide sections on widgets, `focusPrompt` and macros); found while making the deck usable by keyboard alone (roadmap card UI-01).

**Steps:**
1. A player who uses only the keyboard wants to reach the deck's keys (an HTML widget over the whole window).
2. The page's keys are `<button>`s, so Tab, Enter, Space and the arrows work once the iframe has focus.
3. Look for a call that moves the keyboard into the widget.

- **Expected:** something like `focusWidget(id)`, the opposite of `focusPrompt()`.
- **Actual:** there is none. `focusPrompt()` only takes the focus back to the command line, the client returns focus to its prompt after a click in a widget (4.6), and `addMacro` can't bind Tab or the arrows on their own. So the page's own keyboard handling works only while the client lets the iframe keep the focus.
- **Impact:** a keyboard-only player can't get into a widget's keys without the mouse.
- **Workaround:** the deck adds plugin shortcuts with `addMacro` (Alt+Shift+Left/Right, R, L, M for its panels, Alt+Shift+T for the THEME menu, Alt+Shift+K to send the keyboard to its keys) and the same actions plus every console as command palette rows (`addPaletteCommand`, Ctrl+K). For Alt+Shift+K and Alt+Shift+T the page calls `window.focus()`, then `focus({ focusVisible: true })` on its first key or the THEME menu's current console, and adds a `kbd-focus` class that draws the ring (a focus moved from script is not `:focus-visible`) (`src/lotj.lua`, `src/adapters/ui/lotj-deck.lua`).
- **Checked live** (2026-12-03, web client, Chromium): after Alt+Shift+K the iframe keeps the focus, and Tab, Enter and the arrows work inside the deck. In the first build it failed when the focus started in MudForge's command textarea while the THEME menu was open (the keyboard stayed in the textarea, so Escape opened the client's overlay, 4.6), and Alt+Shift+T left the keyboard in MudForge. Both shortcuts now take the frame first, as above.
- **The other way round** (live, 2026-12-03): once the keyboard is inside the deck's iframe, `addMacro` shortcuts never fire, because the client doesn't see keys typed in a widget page. The page now listens for the same Alt+Shift keys itself (by `event.code`, since Alt changes `event.key` on a Mac) and posts them to Lua, which runs the same action. A plugin has to keep two copies of every shortcut, and the page's copy can't reach the client's own shortcuts. **Request:** let widget pages forward unhandled key chords to the client's macros.
- **Request:** `focusWidget(id)` (and a `"focus"` / `"blur"` widget event), or a way to keep keyboard focus in an HTML widget the player has clicked until they press a client key such as Escape.

### 4.8 A shown widget reloads its page, and messages posted before it loaded are lost (2026-12-03)
**Seen on:** web client (play.mudvault.org), MudForge 2.0.6923; found in the live test of the deck (layout MUDFORGE → DECK).

**Steps:**
1. A plugin hides an HTML widget with `hideWidget(id)` and later shows it with `showWidget(id, true)`.
2. Right after `showWidget`, it posts the page's content with `sendWidgetMessage(id, ...)` (here: the RP LOG's scrollback).

- **Expected:** the page keeps its state while hidden, or the messages wait until the reloaded page listens.
- **Actual:** the page loads again when shown, and what was posted before it finished loading never arrives: the deck came back with an empty RP LOG, and only lines sent later showed.
- **Impact:** every widget with its own state must rebuild it from a message the page sends once loaded; a plugin can't tell when that is from Lua.
- **Workaround:** the deck replays the scrollback when its page's last `ready` message arrives, and the page asks for it again if game lines reach it first (`src/adapters/ui/lotj-deck.lua`, `src/adapters/ui/lotj-terminal.lua`).
- **Request:** keep a hidden widget's page alive (or document that it reloads), and queue `sendWidgetMessage` until the page has loaded, or add a `"load"` widget event.

### 4.9 `focusPrompt(text)` from a typed plugin command is wiped when the prompt clears (2026-12-03)
**Seen on:** web client (play.mudvault.org), MudForge 2.0.6923; LotJ prompt `textarea[placeholder="Enter command..."]`.

**Steps:**
1. A plugin command calls `focusPrompt("x")` to put text in the command line (here `/lotj-paste plain x`).
2. The player types that command in MudForge's own prompt and presses Enter.

- **Expected:** the prompt holds `x` after the command ran, as the guide describes for `focusPrompt(text)`.
- **Actual:** the command runs inside the prompt's submit, and the prompt clears itself afterwards, so it is empty.
- **Impact:** a command that prepares the next line for the player (paste, templates) cannot prefill when it is typed; it works only from a widget button or a timer.
- **Workaround:** the plugin defers that prefill with `addTimer(60, …)`, after the clear (`deckLink.prefill` in `src/lotj.lua`). The deck's own command bar clears its line before it sends.
- **Request:** clear the prompt before running the command (or skip the clear when the command called `focusPrompt(text)`), or document the order.

### 4.10 The widget settings gear is invisible but takes clicks over the plugin's own controls (2026-12-03)
**Seen on:** web client (play.mudvault.org), MudForge 2.0.6923; plugin widgets created with `autoHideSettingsCog = true`.

**Steps:**
1. A plugin puts a close key near the top-right corner of its widget (here the Datapad's ✕, 26x20 at right-46, top+14).
2. The player clicks it.

- **Expected:** the plugin's key gets the click; the gear shows only where it does not cover the page, or the page can tell where it is.
- **Actual:** MudForge's settings button (about 24x24 at right-56, top+4) sits over the page at opacity 0 until hovered; the click opened "LOTJ Datapad Settings" instead of closing the pad. The dialog it opened while the page was hidden never finished closing and left the body with `pointer-events: none`.
- **Impact:** every plugin must keep its own controls out of a box it cannot see or measure from the page.
- **Workaround:** our ✕ keys and the ◈ DECK key keep their hit areas left of and below that box (`src/adapters/ui/lotj-ui-kit.lua`, `lotj-console-skin.lua`, the deck icon in `src/lotj.lua`).
- **Request:** document the gear's box (or expose it), keep it out of the page when `autoHideSettingsCog` hides it, or let a plugin place it (`settingsCog = "top-left" | "none"`).

### 4.11 A plugin can't replace a line in the main terminal after it is shown (2026-12-03)
**Seen on:** desktop 2.0.6762, building on-device translation (I18N-04).

- **Expected:** a plugin that translates game lines (here with Chrome's on-device Translator API, which answers asynchronously) can swap a shown line for its translation, as `replaceLine` does inside a trigger.
- **Actual:** `replaceLine` works only while a trigger runs; `onLine` must answer at once. The translation arrives later, so the main terminal keeps the English.
- **Impact:** a Portuguese player reads translated lines only in the plugin's own panes (the deck's RP LOG), not in MudForge's terminal.
- **Workaround:** the RP LOG shows the translation, with the original on hover or a click (`src/adapters/ui/lotj-terminal.lua`).
- **Request:** a way to change a shown line by id later (for example `updateLine(id, text)`), or an async `onLine` that may return a promise for the text.

### 4.12 `addTimer` needs a live connection, even for a timer that sends nothing (2026-12-04)
**Seen on:** web client (play.mudvault.org), MudForge 2.0.6923, world disconnected.

**Steps:**
1. Load a plugin while the world is disconnected (or disconnect it).
2. From `init` or a widget message, start a short UI-only timer, here a 40 ms batch that flushes lines into the plugin's own log widget:

```lua
local id = addTimer(40, function() sendWidgetMessage("log", { event = "lines" }) end)
-- id == "" while disconnected
```

- **Expected:** a timer that only updates the plugin's own widgets runs whether the world is connected or not; or, if it cannot, `addTimer` returns `""` quietly so the plugin can take another path.
- **Actual:** it returns `""` and shows **PLUGIN WARNING · LOTJ Companion · addTimer did nothing · not connected to the server, so the timer did not start. Timers need a live connection: start them from onConnect.** The guide (§8) documents the rule, but a UI timer has nothing to do with the connection, and nothing in `init` tells a plugin a timer will be refused except its own `getSession().connected` check.
- **Impact:** every plugin that uses timers for its UI (batching, debounce, a short delay before focusing) shows a warning to players who load it offline, or must wrap `addTimer` itself. `tempTimer` and `DoAfter` start offline, so the rule differs between timer APIs.
- **Workaround:** the plugin's `addTimer` checks `getSession().connected` first and returns `""` offline without calling MudForge's; every caller already falls back (the RP LOG flushes at once) (`src/lotj.lua`).
- **Request:** let `addTimer` start offline as `tempTimer` does (dropping only what it `send`s), or add an option such as `addTimer(ms, fn, { offline = true })`, or make the refusal quiet when the return value is checked.

### 4.13 A plugin can't ship images: art must go into Lua strings under 1 MB each (2026-12-08)
**Seen on:** web client (play.mudvault.org), MudForge 2.0.6967, importing the plugin ZIP.

- **Expected:** a plugin can carry its images (here 18 painted cockpit canopies, about 900 KB of WebP) as files in its ZIP and point its widgets at them.
- **Actual:** only `.lua` module files are imported, so the images become base64 CSS inside a Lua string. One such module was 1.2 MB and the import stopped with **"The plugin's module files cannot be imported: 'src/adapters/ui/lotj-canopy-art.lua' is 1.2 MB — a module file can be at most 1 MB"** (the guide's §16.4 limit).
- **Impact:** art costs a third more as base64, is parsed as Lua on every load, and must be split by hand into several module files, each loaded by a literal `loadModule` line.
- **Workaround:** `scripts/ui/embed_canopy_art.py` splits the CSS into `lotj-canopy-art-<n>.lua` parts under 900 KB, and the packaging test fails any file over 1 MB or a plugin over 8 MB.
- **Request:** asset files in a plugin (images, fonts) with a URL a widget can use, for example `pluginAssetUrl("art/freighter.webp")`; or count module limits per plugin only.

## 6. Testing and tooling

### 6.2 Hot reload doesn't pick up a module file that is new on disk (2026-12-01)
**Seen on:** desktop 2.0.6762.

**Steps:**
1. With the app closed, add a new module file to the watched plugin folder: `~/MudForge/plugins/LOTJ Companion/src/adapters/ui/lotj-console-skin.lua`.
2. Open the app, then save the main `.lua`, which `loadModule`s the new file.

- **Actual:** the reload fails with `loadModule/dofile: module 'src/adapters/ui/lotj-console-skin.lua' not found in this plugin's files`, though the file is on disk. Saving the module file again with the app open fixes it.
- **Impact:** a plugin updated by copying files (a sync script, git pull, unzip) breaks on the next reload until every new module is re-saved while the app runs.
- **Workaround:** `scripts/dev/sync_plugin.py --force` re-saves every file with the app open.
- **Request:** on a hot reload, read the module files from the plugin folder on disk (or rescan the folder) instead of only the plugin list's stored copy.

## 7. Plugin Studio

### 7.1 The live preview shows widgets created hidden (2026-12-01)

```lua
createWidget({ type = "html", name = "hidden-one", visible = false, properties = { content = "<b>hidden</b>" } })
createWidget({ type = "html", name = "shown-one", properties = { content = "<b>shown</b>" } })
```

- **Expected:** the preview shows only `shown-one`, as the desktop client does.
- **Actual:** the preview draws both, overlapping.
- **Impact:** what Studio shows differs from the client, so a Studio check can mislead.
- **Request:** honour `visible = false` (and `hideWidget`) in the preview.
