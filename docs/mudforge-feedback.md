# MudForge feedback from the LOTJ Companion plugin

A growing list of things in the MudForge app, plugin API and libraries that
**behave wrongly or raise errors** while we built and tested LOTJ Companion.
Things we could not find a way to do, with no error, are in
[mudforge-questions.md](mudforge-questions.md).
Each item says what happened, why it matters, what we do today, and what
would fix it. The list is meant to be shared with the MudForge owner from time
to time. New items go at the end of their section, with the date found.

Tested on MudForge desktop **v2.0.6762** (Windows and macOS).

---

## 1. HTML widgets and the Lua ↔ page bridge

### 1.1 Lua lists reach the page as objects, not arrays (2026-11-30)
- **What happens:** with `sendWidgetMessage`, a Lua sequence `{a, b, c}` arrives in the widget as `{"1": a, "2": b, "3": c}`. An empty table `{}` arrives as `{}`. Page code like `list.forEach(...)` then throws `forEach is not a function`.
- **Impact:** every list the plugin sends broke on the real client (ship gauges, room description, exits). Offline tests had passed, because they used real arrays.
- **Workaround:** every widget page runs each message through our own `LotjNorm`, which turns objects keyed `1..n` back into arrays, and `{}` into `[]`.
- **Request:** convert Lua sequences to JS arrays in `sendWidgetMessage`, as `json.encode` does, and offer a way to mark an empty table as an array (e.g. `json.array()` / `setmetatable({}, json.array_mt)`).

### 1.2 `t[#t + 1] = nil` leaves a hole that reaches the page as `null` (2026-11-30)
- **What happens:** in MudForge's Lua, appending `nil` with `out[#out + 1] = cond and x or nil` can keep a hole. That hole is then sent as `null` inside the list. Standard Lua 5.1 ignores the assignment.
- **Impact:** `TypeError: Cannot read properties of null (reading 'index')` in the station console.
- **Workaround:** we never append `nil`, and the pages drop `null` entries from lists.
- **Request:** match Lua 5.1, where assigning `nil` past the end of a sequence is a no-op, or document the difference next to the other table notes in the guide.

### 1.4 Widget JavaScript errors carry no stack or line (2026-11-30)
- **What happens:** the PLUGIN WARNING says only `the widget's onMessage handler threw: TypeError: …`, and *copy details* adds nothing more.
- **Impact:** finding which widget and which line failed took guesswork.
- **Request:** include the widget id or name and the error's stack (file and line inside the page) in the warning and in *copy details*.

## 2. Theming and layout

### 2.2 `setWidgetAppearance` gives no usable result (2026-11-30)
- **What happens:** for an unknown id it prints a warning but returns nothing, the same as on success.
- **Request:** return `true`/`false`, so a plugin can tell which widgets it actually styled.

### 2.4 The terminal cannot be replaced (2026-11-30, updated 2026-12-01)
- **What happens:** the command input belongs to the terminal, and `hideWidget("terminal")` does nothing on phones.
- **Workaround (unreleased):** our own terminal component, fed from `onLine`, inside the deck widget. The deck's own command slot runs `executeCommand`, and the deck hides MudForge's terminal on a computer.
- **What a plugin terminal still cannot get:**
  - **Client and plugin output.** `print`, `echo`, `hyperlink`, `[INFO]` notices and the text a `registerCommand` handler returns go only to MudForge's terminal. `lotj-set` typed in our terminal answers in the hidden one.
  - **Blank lines.** `onLine` is not called for a blank line, so paragraph breaks in the game text are lost.
  - **Trigger gags.** `onLine` runs before triggers, so a line a trigger later hides (or replaces with a `hyperlink`) still reaches us.
  - **Password mode.** Telnet ECHO off is not exposed; we guess it from a `Password:` prompt.
  - **Focus.** `focusPrompt` targets MudForge's hidden input, not the deck's command slot.
- **Request:** a standalone command-input widget, or an API to show the terminal's output inside a plugin widget, so a plugin can provide the whole screen. Failing that: an output hook for client/plugin lines, blank lines in `onLine`, the telnet echo state, and a way to redirect `focusPrompt`.

## 4. Commands and terminal output

### 4.1 Silent commands print an empty plugin tag (2026-11-30)
- **What happens:** a `registerCommand` handler that prints nothing (e.g. one that only opens a window) leaves a bare `[LOTJ Companion]` line in the terminal.
- **Request:** don't print the tag when the command printed nothing.

### 4.2 A hidden terminal stops `onLine` (2026-12-01)
- **What happens:** with `hideWidget("terminal")`, the game's lines no longer reach the plugin's `onLine`. Our full-screen deck hid the terminal it replaces, and its own RP LOG then stayed empty: no login screen, no room text. Commands still went out. With the terminal shown again (under the deck), every line arrived at once. Seen on desktop and web, 2.0.6923.
- **Impact:** a plugin that draws its own terminal must keep MudForge's terminal on screen, behind its widgets.
- **Workaround:** the deck no longer hides `"terminal"`; the deck covers it.
- **Request:** deliver the session's lines to `onLine` whether or not the terminal widget is shown, or document that a hidden terminal pauses line processing.

### 4.3 `walkTo` needs a visible map widget (2026-12-01)
- **What happens:** with MudForge's map hidden behind our full-screen deck, `walkTo` answers "Map widget is not open (no response to "walk-to" within 2000ms)". With the map shown under the deck, the same call walks. The guide documents it ("need the map widget to be open").
- **Impact:** a plugin with its own map UI must keep a MudForge map widget mounted just so the walker works.
- **Workaround:** the deck no longer hides `"map"`; it stays under the deck.
- **Request:** let the walker run headless, as the mapper's data functions already do.

### 4.4 A docked widget can't be undocked or detected by a plugin (2026-12-02)
- **What happens:** a widget the player once docked into the Dynamic widget layout keeps its tile under its name on every load. `moveWidget` leaves it alone (as the guide says), and a plugin can't tell that it is docked or float it again. Our Comms Hub became a bare pad (no title bar) whose drag strip sends `moveWidget`; it didn't move, because it had been docked weeks ago, and without a title bar the player has nothing to Shift + drop.
- **Impact:** a plugin that changes a widget's chrome can strand an old docked widget.
- **Workaround:** the bare pads start under new names (`lotj-comms`, `lotj-navigation`), so they float.
- **Request:** `isWidgetDocked(id)` and `floatWidget(id)` (or `moveWidget(id, x, y, { float = true })`), or a createWidget option that never docks.

## 6. Testing and tooling

### 6.2 Hot reload doesn't pick up a module file that is new on disk (2026-12-01)
- **What happens:** a new module file (`LOTJ Companion/src/adapters/ui/lotj-console-skin.lua`) was written into the watched plugins folder while the app was closed. When the main file was then saved, the reload failed with `loadModule/dofile: module '…' not found in this plugin's files`, even though the file was on disk. Saving the module file again with the app open fixed it.
- **Impact:** a plugin updated by copying files (a sync script, git pull, unzip) breaks on the next reload until every new module is re-saved while the app runs.
- **Workaround:** `scripts/dev/sync_plugin.py --force` re-saves every file with the app open.
- **Request:** on a hot reload, read the module files from the plugin folder on disk (or rescan the folder) instead of only the plugin list's stored copy.

## 7. Plugin Studio

### 7.1 The live preview shows widgets created hidden (2026-12-01)
- **What happens:** in Plugin Studio's live preview, a widget created with `visible = false` is drawn like a visible one. Our deck's part bundle creates the full deck hidden and one part visible, and the preview showed both, overlapping.
- **Impact:** what Studio shows differs from the desktop client, which keeps that widget hidden, so a Studio check can mislead.
- **Request:** honour `visible = false` (and `hideWidget`) in the preview, as the client does.
