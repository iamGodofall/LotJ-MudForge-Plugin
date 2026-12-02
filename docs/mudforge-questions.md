# MudForge questions from the LOTJ Companion plugin

Things we could not find a way to do in the MudForge app, plugin API and
libraries. Nothing errored, but the guide does not say how, or says it can't
be done. Each item says what we tried, why it matters, what we do today, and
the question (or the API that would answer it). Wrong behaviour and errors
are in [mudforge-feedback.md](mudforge-feedback.md). Shared with the
MudForge owner from time to time. Item numbers are kept from the original
combined list.

Tested on MudForge desktop **v2.0.6762** (Windows and macOS).

---

## 1. HTML widgets and the Lua ↔ page bridge

### 1.3 A page cannot wrap `mudforge.onMessage` (2026-11-30)
- **What happens:** assigning a new function to `mudforge.onMessage` inside the widget page is silently ignored.
- **Impact:** a shared normaliser that patched the bridge once did nothing on the real client.
- **Workaround:** each page registers its handler through our `LotjOnMessage(fn)` helper.
- **Request:** either allow it, or document that `window.mudforge` is frozen.

### 1.5 No native drag from widget content (2026-11-30)
- **What happens:** a frameless widget (no title bar) can only be moved by the plugin calling `moveWidget` on pointer deltas the page sends to Lua.
- **Impact:** the window visibly lags behind the mouse.
- **Workaround:** we keep the native title bar, painted as part of our console.
- **Request:** a drag handle the page can declare, e.g. a `data-mud-drag` attribute or `mudforge.startDrag(event)`, that hands the drag to the client.

### 1.6 The native title bar takes height from the widget's `size` (2026-11-30)
- **What happens:** `size.height` includes the title bar. With `showTitleBar = true` our content was clipped by about 30 px, which cut off the launcher keys, the exit buttons and the tutorial buttons.
- **Workaround:** we add a fixed 30 px to `size.height`.
- **Request:** document the title bar height, or let `createWidget` take a content size (e.g. `contentSize`).

## 2. Theming and layout

### 2.1 Built-in widget ids are not discoverable (2026-11-30)
- **What happens:** the guide names only `"terminal"` and `"chat"`. We found `"status"`, `"map"` and `"group"` (the Party panel) by trial with `setWidgetAppearance`.
- **Request:** a `getWidgetList()` that returns `{ id, title, type, builtIn, visible }` for every widget in the world, plus a documented list of built-in ids.

### 2.3 Themes can recolour the client but not reshape it (2026-11-30)
- **What happens:** `registerTheme` with `skin = "forge"` and `setWidgetAppearance` change colours, borders and the title strip. Nothing lets a plugin give the client's own widgets (Party, Status, Chat, the bars) a different structure.
- **Impact:** the player asked for the whole client to look like one in-world console. We can frame the built-in widgets, but not restyle what is inside them.
- **Request:** theme-level CSS hooks (a scoped stylesheet a theme can ship), or more skins beside `forge`.

### 2.5 Dropping a floating widget can dock it by accident (2026-11-30)
- **What happens:** dragging a plugin widget near another widget's edge docks it into the tiled layout. A small launcher bar then became a full-height column.
- **Workaround (2026-12-01):** item and place windows (the holomap first) are created with `appearance = { showTitleBar = false, movable = false, resizable = true }`, so the native drag that docks is off. The page's own head grip posts drag deltas and Lua moves the window with `moveWidget`. The cost: our drag runs through Lua and lags behind the mouse, which is why the other kit windows still use the native title bar.
- **Request:** a `createWidget` option such as `dockable = false`, for bars, overlays and floating windows.

### 2.6 How big is the area left for widgets? (2026-12-01)
- **What happens:** `getWindowSize()` returns the whole client window, but MudForge's own top bar (world tabs) and bottom bar (quick commands, icons) cover part of it. A widget sized to `getWindowSize()` has its bottom row hidden under the bottom bar. Widget positions seem to start below the top bar.
- **Workaround:** the deck stops a fixed number of pixels above the bottom edge. The player can adjust it with `lotj-layout inset <px>`.
- **Question:** is there a call (or a `windowResize` field) for the workspace rect widgets live in, and a way to tell whether the bottom bar is shown? Alternatively, could a plugin ask for its widget to be maximised into the workspace?

### 2.7 Can a plugin choose where its widgets go in the tiled layout? (2026-12-01)
- **What happens:** with the dynamic widget layout, the five widgets of `lotj-layout parts` were placed in tiles by MudForge as soon as they were shown. The `position` and `size` we gave them were ignored, the status bar got a tile only as tall as its title, and the command bar's tile was not visible at all. MudForge's own Terminal and Map tiles joined the same row.
- **Impact:** a player who turns on the parts layout has to rebuild the arrangement by hand, and may not find the command bar to type `lotj-layout full` again.
- **Question:** is there a way for a plugin to offer a default tile arrangement, ask for a minimum tile height, or create a widget that floats instead of tiling? Is there an API to read and set the layout tree?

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

## 5. Distribution

### 5.1 No documented repository format for multi-file plugins (2026-11-29)
- **What happens:** `plugins.json` repositories document a single `.lua` file. The JSON plugin record with a `files` table is mentioned, but its schema isn't documented.
- **Workaround:** we publish the native ZIP on GitHub Releases, and players import it by hand.
- **Request:** document the multi-file record, or let a repository listing point to a plugin ZIP.

## 6. Testing and tooling

### 6.1 No way to run plugin tests inside the client (2026-11-28)
- **What happens:** only a person at the client can check behaviour in MudForge.
- **Workaround:** a separate DEV plugin that replays scenarios on load, plus screen automation driving the client.
- **Request:** a headless or CLI mode that loads a plugin, feeds it lines and GMCP, and reports widget messages. Failing that, a documented test hook (inject a line or GMCP packet, read widget messages).

## 7. Protocols

### 7.1 Is GMCP renegotiated after a server copyover? (2026-12-02)
- **What we saw:** on LotJ, after the server's copyover ("Copyover recovery complete.") the web client received no more GMCP until a reconnect; text kept flowing. A plugin's `sendGMCP("Core.Supports.Set", ...)` did not restore it.
- **Question:** does MudForge answer the server's telnet GMCP option again after a copyover, and can a plugin trigger that (or detect that GMCP stopped)?
