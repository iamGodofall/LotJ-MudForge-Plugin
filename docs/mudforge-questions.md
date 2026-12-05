# MudForge questions from the LOTJ Companion plugin

Things we could not find a way to do in the MudForge app, plugin API and
libraries. Nothing errored, but the guide does not say how, or says it can't
be done. Each item says what we tried (with code), why it matters, what the
plugin does today, and the question or the API that would answer it. Wrong
behaviour and errors are in [mudforge-feedback.md](mudforge-feedback.md).
Item numbers are kept from the original combined list.

**Clients used:**
- MudForge desktop **v2.0.6762** (Windows 11 and macOS);
- the web client at play.mudvault.org, **v2.0.6923**.

---

## 1. HTML widgets and the Lua ↔ page bridge

### 1.3 A page cannot wrap `mudforge.onMessage` (2026-11-30)

```js
// in a widget page: patch the bridge once so every handler gets normalised data
var original = mudforge.onMessage;
mudforge.onMessage = function (fn) { original(function (m) { fn(normalise(m)); }); };
// later handlers registered with mudforge.onMessage(...) bypass the patch
```

- **What happens:** the assignment is silently ignored, so the shared normaliser never ran on the real client.
- **Workaround:** each page registers its handler through our `LotjOnMessage(fn)` helper (`src/adapters/ui/lotj-ui-kit.lua`).
- **Question:** is `window.mudforge` frozen on purpose? If so, could the guide say so?

### 1.5 No native drag from widget content (2026-11-30, updated 2026-12-02)
- **What happens:** a frameless widget (no title bar) can only be moved by the plugin calling `moveWidget` on pointer deltas that the page sends to Lua:

```js
grip.addEventListener("pointermove", function (e) { mudforge.send("grip", { dx: e.movementX, dy: e.movementY }); });
```
```lua
registerWidgetEvent(id, "luamsg", function(m)
  if m.event == "grip" then x, y = x + m.data.dx, y + m.data.dy; moveWidget(id, x, y) end
end)
```

- **Impact:** the drag runs through Lua. On the desktop app it lagged behind the mouse; on the web client it follows well.
- **Request:** a drag handle the page can declare, such as a `data-mud-drag` attribute or `mudforge.startDrag(event)`, that hands the drag to the client.

### 1.6 The native title bar takes height from the widget's `size` (2026-11-30)
- **What happens:** `size.height` includes the title bar. With `showTitleBar = true`, our content was clipped by about 30 px, which cut off the launcher keys, the exit buttons and the tutorial buttons.
- **Workaround:** `TITLE_BAR = 30` is added to `size.height` (`src/adapters/ui/lotj-ui-kit.lua`).
- **Request:** document the title bar height, or let `createWidget` take a content size (for example `contentSize`).

## 2. Theming and layout

### 2.1 Built-in widget ids are not discoverable (2026-11-30)

```lua
for _, id in ipairs({ "terminal", "chat", "status", "map", "group", "party", "gauges" }) do
  print(id, setWidgetAppearance(id, {}))   -- the unknown ones print a warning
end
```

- **What happens:** the guide names only `"terminal"` and `"chat"`. We found `"status"`, `"map"` and `"group"` (the Party panel) this way.
- **Request:** a `getWidgetList()` that returns `{ id, title, type, builtIn, visible }` for every widget in the world, plus a documented list of built-in ids.

### 2.3 Themes can recolour the client but not reshape it (2026-11-30)
- **What happens:** `registerTheme` with `skin = "forge"` and `setWidgetAppearance` change colours, borders and the title strip. Nothing lets a plugin give the client's own widgets (Party, Status, Chat, the bars) a different structure.
- **Impact:** the player asked for the whole client to look like one in-world console. We can frame the built-in widgets, but not restyle what is inside them, so the plugin now covers them with its own full-screen deck.
- **Request:** theme-level CSS hooks (a scoped stylesheet a theme can ship), or more skins beside `forge`.

### 2.5 Dropping a floating widget can dock it by accident (2026-11-30)
- **What happens:** dragging a plugin widget near another widget's edge docks it into the tiled layout. A small launcher bar then became a full-height column. A docked widget stays docked on every later load, even after the plugin changes its chrome (see feedback 4.4).
- **Workaround:** item and place windows are created with `appearance = { showTitleBar = false, movable = false, resizable = true }`, so the native drag that docks is off. The page's own grip posts drag deltas and Lua moves the window (1.5).
- **Request:** a `createWidget` option such as `dockable = false`, for bars, overlays and floating windows.

### 2.6 How big is the area left for widgets? (2026-12-01)
- **What happens:** `getWindowSize()` returns the whole client window, but MudForge's own top bar (world tabs) and bottom bar (quick commands, icons) cover part of it. A widget sized to `getWindowSize()` has its bottom row hidden under the bottom bar. Widget positions seem to start below the top bar.

```lua
local s = getWindowSize()
createWidget({ type = "html", name = "full", position = { x = 0, y = 0 }, size = { width = s.width, height = s.height } })
-- the last ~90 px are under the bottom bar
```

- **Phones** (2026-12-03, web client, Chromium's 375 × 812 mobile preset and a 700 × 800 window): MudForge's phone layout shows widgets only from y = 58 down to 160 px above the bottom edge (58–710 at 812 tall, 640 px at 800 tall); its bottom bar and command input take the rest. The deck, sized with the desktop inset, ran 68 px past it, so its bottom tab bar (the only way to switch panels on a phone) was hidden. Nothing tells a plugin that the phone layout is on, or at which width it starts (it was on at 700 px wide).
- **Where the phone layout starts** (2026-12-04, web client **v2.0.6923**, desktop Chrome window resized, measured live): the phone layout (top session bar, bottom Look/Inv/Who/Score row and command input with Send) is on below `innerWidth` **768**; at exactly 768 it is the desktop layout. At 748 × 986 the deck, which still used a 720 px switch, ran from y 59 to 951 with its command line at y 912, and MudForge's bottom row started at y 887, so the deck's command line and dock were under MudForge's bars on portrait tablets and in any 720–767 px window. At 596 px (deck ends at 683, bar starts at 687) and at 1028 px the deck fit.
- **Workaround:** the deck stops `INSET = 92` px above the bottom edge, and `PHONE_INSET = 160` px under 768 px of width, the width where MudForge v2.0.6923 switches to its phone layout (`NARROW` in `src/domain/deck.lua`, used by `src/lotj.lua`; the deck's container query and the pads' full-width rule take the same number). The player can adjust either one with `lotj-layout inset <px>` (it sets the one for the current window's width).
- **Question:** is there a call (or a `windowResize` field) for the workspace rectangle widgets live in, and a way to tell whether the bottom bar is shown, or whether the phone layout is on? Or could a plugin ask for its widget to be maximised into the workspace?

### 2.7 Can a plugin choose where its widgets go in the tiled layout? (2026-12-01)
- **What happens:** with the dynamic widget layout, the five widgets of `lotj-layout parts` were placed in tiles by MudForge as soon as they were shown. The `position` and `size` we gave them were ignored. The status bar got a tile only as tall as its title, and the command bar's tile was not visible at all. MudForge's own Terminal and Map tiles joined the same row.
- **Impact:** a player who turns on the parts layout has to rebuild the arrangement by hand, and may not find the command bar to type `lotj-layout full` again.
- **Question:** is there a way for a plugin to offer a default tile arrangement, ask for a minimum tile height, or create a widget that floats instead of tiling? Is there an API to read and set the layout tree?

### 2.8 A plugin can't read where its widget is (2026-12-02)
- **What happens:** a position the player saved overrides `createWidget`'s `position`, and no call returns a widget's current position. A drag driven from Lua (1.5) adds deltas to the position it believes the widget has, so the first drag after a load jumped from the saved spot to the created one.
- **Evidence:** created at (675, 466), restored by the client at (475, 266); after a drag of (−108, −101) it landed at (568, 364), which is (675 − 108, 466 − 101).
- **Workaround:** the bare pads call `moveWidget` to their start position on load, so the plugin knows where they are (`skin.place` in `src/adapters/ui/lotj-console-skin.lua`). The player's saved spot is lost.
- **Request:** `getWidgetRect(id)` returning `{ x, y, width, height }`, or the position in the `"move"` event on load.

## 3. Mapper

### 3.1 Plugins cannot import a Mudlet map (2026-11-30)
- **What happens:** the Map menu imports Mudlet `.dat` maps, also from a web address, but plugins only have `importMapJson`.
- **Impact:** the upstream LotJ Mudlet UI loads its `starter-map.dat` into an empty map. We can't do the same, so the player had to import it by hand from `https://raw.githubusercontent.com/LotJ/lotj-mudlet-ui/main/src/resources/starter-map.dat`.
- **Request:** an `importMap(urlOrText, callback, { merge = true })` that accepts the same formats the Map menu does.
- **Update (2026-12-01):** we now ship the starter map as Lua data (generated from MudForge's own JSON export of `starter-map.dat`) and merge it with `importMapJson`. See 3.2.

### 3.2 `importMapJson` with `merge` ignores the rooms' coordinates (2026-12-01)

```lua
importMapJson(starterMapJson, function(ok, err) print(ok, err) end, { merge = true })
```

- **What happens:** the guide says rooms added by a merge are placed next to the existing rooms they connect to, and their own `x`/`y`/`z` are ignored. A merge is the only safe import for a plugin (without it, the import replaces the player's whole map).
- **Impact:** the starter map keeps its hand-made Mudlet layout only if MudForge's automatic layout happens to match it. Rooms the player already mapped in the area may push the starter rooms out of shape.
- **Request:** a merge option that keeps the JSON's coordinates for new rooms (for example `{ merge = true, keepPositions = true }`), at least when the area is new or empty.

### 3.3 `walkTo` needs MudForge's map widget to be open (2026-12-01)
- **What happens:** the guide says `walkTo` fails with "Map widget is not open" when no map widget is mounted. Our map is an HTML widget that draws the rooms itself, so a click on it walks only while MudForge's map widget exists. See feedback 4.3 for the error seen.
- **Workaround:** MudForge's map stays mounted under the deck.
- **Request:** let `walkTo` and `findPath`-based walking run without a map widget, as the data functions already do.

### 3.4 No call reads a whole area's rooms at once (2026-12-01)

```lua
for _, vnum in ipairs(getAreaRooms(area)) do local room = getMapRoom(vnum) ... end   -- ~170 calls per redraw
```

- **What happens:** to draw our own map we read every room of the area after each move and each `onMapUpdate` ("rooms-saved" fires for every automapped room).
- **Impact:** about 170 reads per redraw in the Ring of Kafrene. Fine today; it grows with big areas.
- **Request:** `getAreaRoomsDetailed(area, z?)` returning the room tables of one area (and floor) in one call.

### 3.5 A plugin or package can't bring its own ground tiles (2026-12-03)
- **What happens:** Graphical RPG mode draws the ground from three built-in tilesets (Emberfall, Greenwood, Gravemoor), served as `/map-art/<id>/pack.json` plus a 16 x 16 `tiles.png`. A package's `map-art/pack.json` can add creature and race figures, but the Client.Package spec says "Not yet: your own classes (colours and weapons), and your own ground tiles". The plugin API has no call for it either: a plugin can set a room's colour (`setRoomColor`, `setCustomEnvColor`) and a flag icon (`defineMapFlag`), not a terrain's tiles.
- **Impact:** we drew a Star Wars tileset in the built-in format (`assets/map-art/lotj/`: every terrain name the built-in tilesets know, plus spaceport, hangar, cantina, ship, cockpit, space and the Newbie Academy), but no player can use it. Legends of the Jedi is drawn as autumn woods and stone towns.
- **Workaround:** none for the ground. The place signs in the same sheet could become `defineMapFlag` icons for hotels, banks, bacta tanks and the like.
- **Request:** let a package (and, ideally, a plugin) ship a ground tileset in the built-in format: a `tiles` sheet and a `terrains` table keyed by terrain name, with `floor`, `top`, `front`, `liquid` and `light` as the built-in packs have them, shown in the RPG tab's tileset list. And: may a game's tileset follow the built-in `pack.json` as it is, or is that format private and likely to change?

## 5. Distribution

### 5.1 No documented repository format for multi-file plugins (2026-11-29)
- **What happens:** `plugins.json` repositories document a single `.lua` file. The JSON plugin record with a `files` table is mentioned, but its schema isn't documented.
- **Workaround:** we publish the native ZIP on GitHub Releases, and players import it by hand.
- **Request:** document the multi-file record, or let a repository listing point to a plugin ZIP.

## 6. Testing and tooling

### 6.1 No way to run plugin tests inside the client (2026-11-28)
- **What happens:** only a person at the client can check behaviour in MudForge.
- **Workaround:** a separate DEV plugin that replays scenarios on load (`dev/`), plus screen automation driving the client. On the web client we build the plugin ZIP inside the page and feed it to the Import button.
- **Request:** a headless or CLI mode that loads a plugin, feeds it lines and GMCP, and reports widget messages. Failing that, a documented test hook (inject a line or GMCP packet, read widget messages).

## 7. Protocols

### 7.1 Is GMCP renegotiated after a server copyover? (2026-12-02)
- **What we saw:** on LotJ, after the server's copyover ("Copyover recovery complete.") the web client received no more GMCP until a reconnect, while text kept flowing. Calling `sendGMCP("Core.Supports.Set", { "Char 1", "Room 1", "Ship 1" })` did not bring it back.
- **Evidence:** our `lotj-debug gmcp` counters stopped at the copyover. `Room.Info` and `Char.Vitals` stayed at their last values while the character walked.
- **Question:** does MudForge answer the server's telnet GMCP option again after a copyover, and can a plugin trigger that (or detect that GMCP stopped)?
