# MudForge feedback from the LOTJ Companion plugin

A growing list of things in the MudForge app, plugin API and libraries that
blocked us or forced a workaround while we built and tested LOTJ Companion.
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

### 1.3 A page cannot wrap `mudforge.onMessage` (2026-11-30)
- **What happens:** assigning a new function to `mudforge.onMessage` inside the widget page is silently ignored.
- **Impact:** a shared normaliser that patched the bridge once did nothing on the real client.
- **Workaround:** each page registers its handler through our `LotjOnMessage(fn)` helper.
- **Request:** either allow it, or document that `window.mudforge` is frozen.

### 1.4 Widget JavaScript errors carry no stack or line (2026-11-30)
- **What happens:** the PLUGIN WARNING says only `the widget's onMessage handler threw: TypeError: …`, and *copy details* adds nothing more.
- **Impact:** finding which widget and which line failed took guesswork.
- **Request:** include the widget id or name and the error's stack (file and line inside the page) in the warning and in *copy details*.

### 1.5 No native drag from widget content (2026-11-30)
- **What happens:** a frameless widget (no title bar) can only be moved by the plugin calling `moveWidget` on pointer deltas the page sends to Lua.
- **Impact:** the window visibly lags behind the mouse.
- **Workaround:** we keep the native title bar, painted as part of our console.
- **Request:** a drag handle the page can declare, e.g. a `data-mud-drag` attribute or `mudforge.startDrag(event)`, that hands the drag to the client.

### 1.6 The native title bar takes height from the widget's `size` (2026-11-30)
- **What happens:** `size.height` includes the title bar. With `showTitleBar = true` our content was clipped by about 30 px, which cut off the launcher keys, the exit buttons and the tutorial buttons.
- **Workaround:** we add a fixed 30 px to `size.height`.
- **Request:** document the title bar height, or let `createWidget` take a content size (e.g. `contentSize`).

---

## 2. Theming and layout

### 2.1 Built-in widget ids are not discoverable (2026-11-30)
- **What happens:** the guide names only `"terminal"` and `"chat"`. We found `"status"`, `"map"` and `"group"` (the Party panel) by trial with `setWidgetAppearance`.
- **Request:** a `getWidgetList()` that returns `{ id, title, type, builtIn, visible }` for every widget in the world, plus a documented list of built-in ids.

### 2.2 `setWidgetAppearance` gives no usable result (2026-11-30)
- **What happens:** for an unknown id it prints a warning but returns nothing, the same as on success.
- **Request:** return `true`/`false`, so a plugin can tell which widgets it actually styled.

### 2.3 Themes can recolour the client but not reshape it (2026-11-30)
- **What happens:** `registerTheme` with `skin = "forge"` and `setWidgetAppearance` change colours, borders and the title strip. Nothing lets a plugin give the client's own widgets (Party, Status, Chat, the bars) a different structure.
- **Impact:** the player asked for the whole client to look like one in-world console. We can frame the built-in widgets, but not restyle what is inside them.
- **Request:** theme-level CSS hooks (a scoped stylesheet a theme can ship), or more skins beside `forge`.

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

### 2.5 Dropping a floating widget can dock it by accident (2026-11-30)
- **What happens:** dragging a plugin widget near another widget's edge docks it into the tiled layout. A small launcher bar then became a full-height column.
- **Workaround (2026-12-01):** item and place windows (the holomap first) are created with `appearance = { showTitleBar = false, movable = false, resizable = true }`, so the native drag that docks is off. The page's own head grip posts drag deltas and Lua moves the window with `moveWidget`. The cost: our drag runs through Lua and lags behind the mouse, which is why the other kit windows still use the native title bar.
- **Request:** a `createWidget` option such as `dockable = false`, for bars, overlays and floating windows.

---

## 3. Mapper

### 3.1 Plugins cannot import a Mudlet map (2026-11-30)
- **What happens:** the Map menu imports Mudlet `.dat` maps, also from a web address, but plugins only have `importMapJson`.
- **Impact:** the upstream LotJ Mudlet UI loads its `starter-map.dat` into an empty map. We can't do the same, so the player must import it by hand. We imported it from `https://raw.githubusercontent.com/LotJ/lotj-mudlet-ui/main/src/resources/starter-map.dat`.
- **Request:** an `importMap(urlOrText, callback, { merge = true })` that accepts the same formats the Map menu does.
- **Update (2026-12-01):** we now ship the starter map as Lua data (generated from MudForge's own JSON export of `starter-map.dat`) and merge it with `importMapJson`. See 3.2.

### 3.2 `importMapJson` with `merge` ignores the rooms' coordinates (2026-12-01)
- **What happens:** the guide says rooms added by a merge are placed next to the existing rooms they connect to, and their own `x`/`y`/`z` are ignored. A merge is the only safe import for a plugin (without it, the import replaces the player's whole map).
- **Impact:** the starter map keeps its hand-made Mudlet layout only if MudForge's automatic layout happens to match it. Rooms the player already mapped in the area may push the starter rooms out of shape. Not yet seen in the client.
- **Request:** a merge option that keeps the JSON's coordinates for new rooms (for example `{ merge = true, keepPositions = true }`), at least when the area is new or empty.

### 3.3 `walkTo` needs MudForge's map widget to be open (2026-12-01)
- **What happens:** the guide says `walkTo` fails with "Map widget is not open" when no map widget is mounted. Our holomap is an HTML widget that draws the map itself, so a click on it walks only while MudForge's map widget exists.
- **Workaround:** the plugin keeps its hidden ground map widget created. We don't know yet whether a hidden widget counts as mounted.
- **Request:** let `walkTo` and `findPath`-based walking run without a map widget, as the data functions already do.

### 3.4 No call reads a whole area's rooms at once (2026-12-01)
- **What happens:** to draw our own map we read every room of the area with `getMapRoom` after each move and each `onMapUpdate` ("rooms-saved" fires for every automapped room).
- **Impact:** about 170 reads per redraw in the Ring of Kafrene. Fine today; it grows with big areas.
- **Request:** `getAreaRoomsDetailed(area, z?)` returning the room tables of one area (and floor) in one call.

---

## 4. Commands and terminal output

### 4.1 Silent commands print an empty plugin tag (2026-11-30)
- **What happens:** a `registerCommand` handler that prints nothing (e.g. one that only opens a window) leaves a bare `[LOTJ Companion]` line in the terminal.
- **Request:** don't print the tag when the command printed nothing.

---

## 5. Distribution

### 5.1 No documented repository format for multi-file plugins (2026-11-29)
- **What happens:** `plugins.json` repositories document a single `.lua` file. The JSON plugin record with a `files` table is mentioned, but its schema isn't documented.
- **Workaround:** we publish the native ZIP on GitHub Releases, and players import it by hand.
- **Request:** document the multi-file record, or let a repository listing point to a plugin ZIP.

---

## 6. Testing and tooling

### 6.1 No way to run plugin tests inside the client (2026-11-28)
- **What happens:** only a person at the client can check behaviour in MudForge.
- **Workaround:** a separate DEV plugin that replays scenarios on load, plus screen automation driving the client.
- **Request:** a headless or CLI mode that loads a plugin, feeds it lines and GMCP, and reports widget messages. Failing that, a documented test hook (inject a line or GMCP packet, read widget messages).
