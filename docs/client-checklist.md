# Testing LOTJ Companion in MudForge, step by step

This walkthrough is for someone who has never seen the plugin. Follow the steps
in order. Each step says **what to do**, **what should happen** and **what to
send** (a screenshot or some text). If something doesn't happen as described,
send the screenshot anyway with one line saying what you saw.

Time: about 30 minutes. You need MudForge (desktop) and a character on Legends
of the Jedi (you can create one on the spot by typing `NEW`).

---

## Part A: Install

**A1. Download the plugin**
1. Open the [latest release](https://github.com/maxjonata/LotJ-MudForge-Plugin/releases/latest) page.
2. Under *Assets*, click `LOTJ-Companion-X.Y.Z.zip` to download it. **Don't unzip it.**

**A2. Import it into MudForge**
1. In MudForge, open the Legends of the Jedi world (you don't need to log in yet).
2. Open the **Plugin Manager** (the cube icon on the bottom bar).
3. Click **Import** and choose the ZIP you downloaded.
4. If a "LOTJ Companion" was already installed, accept the replacement.
5. Check that it shows as on, with the ZIP's version.

✅ Without opening anything, the screen shows: the **LOTJ bar** (a grey strip
with 8 coloured keys), the **ROOM panel** and MudForge's own windows.
❌ These must not open by themselves: the Newcomer Guide, the Datapad and the Holocron.

📸 **Send:** a screenshot of the whole screen and one of the Plugin Manager showing the version.

**A3. Warnings in the terminal**
Look at the terminal. If a **PLUGIN WARNING** box from "LOTJ Companion" shows up,
📸 **send** the whole box (the *copy details* button copies its text).

---

## Part B: Look

**B1. Console theme**
1. Type `lotj-theme` and press Enter.

✅ The terminal turns phosphor green, with a retro typeface.
✅ MudForge's windows (the terminal, Chat and any others the plugin finds) get a console frame: a grey title strip, a thick dark border and a dark green background.
✅ The terminal shows three `LOTJ theme · ...` lines. The second lists which windows got the frame.

📸 **Send:** a screenshot of the whole screen and the text of the three lines.

**B2. Windows left without a frame**
1. If one of MudForge's windows (for example **Party**, **Status** or **Map**) has no frame,
   hover it until its technical name shows (something like `HTML Widget ...`),
   or open its ⚙️ and look for its id.
2. Type `lotj-theme widget <id>`, replacing `<id>` with the name you found.

✅ That window gets the frame.
📸 **Send:** the names you found and whether the frame appeared.

**B3. Undo and redo**
1. Type `lotj-theme off`: everything goes back to MudForge's default look.
2. Type `lotj-theme` again: the console comes back.

📸 **Send:** only if something doesn't come back.

**B4. Keys**
1. Move the mouse slowly over the keys of the **LOTJ bar**.

✅ The label changes from the Aurebesh alphabet to English (NAV, MAP, ROOM...) in
**bold**, and the key **does not change size** or push its neighbours.
📸 **Send:** a screenshot with the mouse over a key.

**B5. Drag windows**
1. Drag the **LOTJ bar** and the **ROOM panel** by their top title strip.

✅ The window follows the mouse with no lag.
📸 **Send:** only if it sticks or lags, saying which window.

---

## Part C: LOTJ bar (open each window)

Click each key in order. After looking, close the window (with the red OFF key
or the X) before going on to the next.

| Key | What should open |
|---|---|
| **NAV** (orange) | Navigation: radar, system and galaxy |
| **MAP** (blue) | The blue holomap (MudForge's own map opens with `lotj-map native`) |
| **ROOM** (green) | The ROOM panel (if it was closed, it comes back) |
| **COMMS** (blue) | The Comms Hub, with its channel tabs |
| **STATION** (orange) | The station console, with the command keys |
| **PAD** (green) | The Datapad |
| **HOLO** (blue) | The Holocron, with the help topics |
| **GUIDE** (white) | The Newcomer Guide |

📸 **Send:** a screenshot of each open window (8 screenshots) and say if any didn't open.

---

## Part D: Log in and test the room

**D1. Log in**
1. Connect and log in with your character (or type `NEW` to create one).

✅ The LOTJ **status bar** shows HP and MV with numbers.

**D2. ROOM panel**
1. Type `look`.

✅ The ROOM panel shows:
- the room's name, the planet and the number (#...);
- the **description**;
- the **exit** buttons, with where they lead (e.g. `E · Enter The Game World`);
- under **HERE**, the people and things in the room.

✅ The description **leaves the terminal** and stays only in the panel.

2. Type `lotj-debug room`.

📸 **Send:** a screenshot of the ROOM panel and one of the terminal with the `look` and the 4
`LOTJ debug · ...` lines (copy the text if you can).

**D3. Walk from the panel**
1. Click an exit button on the ROOM panel.

✅ Your character walks that way and the panel switches to the new room.

**D4. Menu of the things in the room**
1. Right-click a line under **HERE**.

✅ A menu opens with look, glance, consider, follow, get and kill. Choosing one
writes the command on the command line without sending it.

📸 **Send:** a screenshot of the open menu.

**D5. Map**
1. Walk about 5 rooms.
2. Click the **MAP** key.

✅ The rooms show joined, in the right place. Clicking a visited room takes you there.
📸 **Send:** a screenshot of the map.

**D6. Holomap and starter map**
1. In a new world (empty map), load the plugin.

✅ The terminal shows MudForge's import notice and `LOTJ map · starter map: N rooms added`.

2. Type `lotj-map native` and choose the **Ring of Kafrene** area.

✅ The starter map's rooms show **in the same layout as in Mudlet** (not stacked or rearranged).

3. Go to the Ring of Kafrene (the newcomers' arrival port) and click the **MAP** key.

✅ The blue holomap opens, with the current floor's rooms joined by lines and your room pulsing.
✅ Walk 3 rooms: a dotted trail, fainter on the oldest steps, follows you.
✅ Hover a room: its name and number show.
✅ The floor keys (+1, 0, -1) change the floor shown.
✅ Hover the **LEGEND** button: the symbol legend shows; move away and it hides.
✅ Click a room: the character walks there, **with the holomap open and MudForge's map closed**.
✅ Drag the holomap by its top strip (HOLOMAP) and drop it near another window's edge: it **does not dock** into the layout. The border resizes the window.

📸 **Send:** a screenshot of the holomap and say whether the click walked (or the message that appeared).

---

## Part E: Newcomer Guide

1. Click the **GUIDE** key.
2. Go on with **NEXT →** to the end, also clicking each step's green buttons.
3. On the last step, click **FINISH AND CLOSE**.

✅ The window closes and does **not** open by itself when you connect again.
✅ Clicking **GUIDE** again reopens it where you stopped; `lotj-tutorial restart` starts over.

📸 **Send:** a screenshot of the last step, before finishing.

---

## Part F: Comms

1. Send a message on a channel (e.g. `ooc hi`) and use `say hi`.
2. Click the **COMMS** key.

✅ The messages show in the right tabs (OOC, Local...).
✅ A tab that gets a message while you're on another shows a number and pulses.
✅ Alt+1..0 switches tabs.

📸 **Send:** a screenshot of the Comms Hub.

---

## Part G: If you have a ship (optional)

1. Board, sit in the pilot's seat and launch (`launch`).

✅ The status bar gets the ship line: SH/HL/EN with numbers, `Sp:` and the
**PILOT** light in cyan. Navigation opens the radar by itself after the launch.

2. Get up from the pilot's seat.

✅ The PILOT light goes out.

3. Land and leave the ship.

✅ The ship line goes away.

📸 **Send:** a screenshot in flight, and say whether the PILOT light went out when you got up.

---

## Part H: Combat (optional)

1. Attack a weak target.

✅ The opponent's bar shows, with a name and a percentage.
✅ Damage shows as numbers and flashes over the terminal.
✅ When the fight ends, the opponent's bar goes away.

2. Type `combatstats print`.

📸 **Send:** a screenshot during the fight and the text of `combatstats print`.

---

## Part I: Automated tests (optional, for developers)

1. Download the **LotJ Plugin DEV** ZIP the developer sent.
2. **Turn off** LOTJ Companion in the Plugin Manager and import the DEV one.
3. The terminal shows `LOTJDEV SUMMARY passed=N failed=M`.
4. Turn the DEV one off and LOTJ Companion back on.

📸 **Send:** the `LOTJDEV SUMMARY` line and any `FAIL` line.

---

## When you finish

Also send:
- the MudForge version, shown at the top (e.g. `v2.0.6762`);
- your system (Mac or Windows);
- the window size (full screen or not).
