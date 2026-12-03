---
name: ui-live-check
description: Use when a UI change to the deck, a pad or a floating window is merged or ready and must be checked in the real MudForge web client, or when a session asks for a screen test.
metadata:
  provenance: self-improving-skills

---
# UI live check

## Overview

Specs prove the rules; only the real client shows what the user sees. A
live check is done when every changed surface was **seen** in every
variant it has, at its smallest size, with the things that can cover it
open. "It rendered once" is not a check.

Only one screen can run at a time. Parallel sessions do not drive the
screen: they send the main session the merge sha and the exact steps.

## Steps

1. **Install the exact sha.** In the web client (play.mudvault.org), build
   the ZIP from the raw files of that commit and import it with F12 →
   Import. Then confirm the plugin reloaded.
2. **Never type at the LotJ login prompt.** If the terminal shows
   `Name:`, stop and ask the user to log in. Anything typed there becomes
   a character name.
3. **Keep the screen live.** Screenshots freeze while the browser pane is
   hidden. Show the pane first, and take two screenshots in a row: if they
   are identical after an action, the capture is stale, not the UI.
   - When capture stays stale, read computed values from the widget
     iframes (`getComputedStyle`, element rects, input values) and say in
     the report that pixels were not seen.
4. **Walk the variant matrix.** For each changed component:
   - every theme or console (not just the one you changed);
   - its smallest instance (the 40 px filter keys, not only the big keys);
   - with every overlay that can open on top of it: the THEME menu, the
     HOLOMAP window, legends, the CHARACTER panel.
5. **Check against the rules** in `ui-shape-and-layer-rules`:
   - text clears rounded corners;
   - labels are readable over the wear;
   - the menu leaves its button clickable and closes by toggle, Escape and
     outside click;
   - nothing from a lower layer shows through a menu or window.
6. **Report evidence, not impressions.** For each step, give PASS, FAIL or
   PARTIAL, what was seen (screenshot or computed values), and for a FAIL
   the element, the theme, the size and the measured cause. Send it to the
   session that owns the change, which then fixes everything in one batch.

## Red flags: stop and redo the check

- You checked only the theme the change was about.
- You judged a frozen screenshot.
- A menu was never opened over the component.
- The report says "looks fine" with no theme, size or value attached.
- You typed into the client without seeing the prompt first.
