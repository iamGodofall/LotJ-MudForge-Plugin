---
name: ui-shape-and-layer-rules
description: Use when writing UI CSS/JS with rounded or decorated panels, wear overlays, small labelled keys, dropdowns, popovers or CSS2D labels, or when text is clipped by a curve, a menu hides its button, or icons draw above menus.
metadata:
  provenance: self-improving-skills

---
# UI shape and layer rules

## Overview

Every element has three jobs that fight each other: its **shape** (radius,
border, decoration), its **content** (text, icons), and its **place in the
stack** (what can cover it, what it can cover). Bugs appear where one job
wins over another. A rounded border cuts the text, a rust layer hides the
label, map badges float over a menu, a menu covers the button that closes it.

**Core principle:** content is always readable and reachable. Shape and
decoration adapt to the content, never the other way round.

## The rules (each one is a check you can measure)

### 1. Inner boxes take the outer shape (concentric corners), then clear the arc

A rectangle sitting inside a rounded shell looks wrong even when its text
clears the curve (user, 2026-12-03): the inner box must follow the shape of
the box around it.

**Main fix: concentric radius.**

- A child box that sits in a corner of a rounded parent rounds that same
  corner by `parent radius − gap` (the gap between the two edges, usually
  the parent's padding plus border), with a minimum of about 2 px. Example:
  a 22 px corner with a 9 px gap gives a 13 px inner corner.
- Per-corner radii follow too: a `60/20/60/20` parent with a 9 px gap gives
  a `51/11/51/11` child.
- Full-width children (a row, a command bar, a log body) take both corners
  on their side. Grid cells (key rows) round only the outer corner of the
  first or last cell of the row or column. Inner corners keep the normal
  key radius.
- Derive it from variables, never per-theme hand values. Each corner of the
  shell is a variable (`--r-tl/--r-tr/--r-br/--r-bl`, from the theme's
  `box-radius`). The shell declares its inner corners
  `--i-tl: max(min(2px, var(--r-tl)), calc(var(--r-tl) - var(--gap)))`,
  and its children use `var(--i-tl)`. Never redeclare a custom property
  from itself (`--r: calc(var(--r) - …)` is a cycle). Use a new name for
  each level.
- A box in no corner rounds by a small inner radius (the shell's smallest
  corner less the gap, capped near 8 px), so it echoes the shell without
  mimicking it.

**Secondary fix: content clears the arc.**

A corner of radius `r` eats `r × (1 − 1/√2) ≈ 0.3r` of space at the
diagonal, and more along the edges near the corner. Content that sits
closer than that to a rounded corner is cut or touches the curve.

- Padding on a rounded box ≥ `0.3 × r + border + 4px`, on BOTH axes at
  every rounded corner. Example: `r = 22px`, border 2 px → padding ≥ 13 px,
  use 14 px. With concentric corners, size each box's padding from its
  own (inner) radius.
- With different radii per corner (`60px 20px 60px 20px`), size the
  padding from the largest radius that touches that side.
- Do not use `overflow:hidden` to "keep children inside the curve" of a box
  whose children are still rectangles. Clipping is right only when the
  clipping box itself has the concentric shape (a scrolling log body or a
  map canvas rounded by `--i-*`).
- A header or pill that straddles the border (a "legend" style label) must
  sit on a straight stretch of the border, at least `r` away from the
  corner. Otherwise place it inside the padding.

### 2. Decoration never covers labels

Wear, rust, grime, scratches, suns, rivets and patches are decoration.

- Stack order: background, then decoration, then content. Put the
  decoration on `::before` with `z-index:0`, and the label on a positioned
  child with `z-index:1`. If decoration must go on `::after`, the label
  still gets `position:relative; z-index:1`.
- Keep decoration out of the label box. Patches, bites and stains go in
  the corners, outside the text's bounding box. Measure it: the label's
  `Range.getBoundingClientRect()` against the patch rect.
- Scale decoration to the element. Below about 60 × 24 px (small keys,
  chips, filter tabs), drop patches and keep only edge wear, or cap the
  wear amount.
- Label contrast stays ≥ 4.5:1 against the key colour UNDER the
  decoration, not against the clean colour.
- Decoration always has `pointer-events:none`.
- Corner ornaments (suns, rivets) go on a layer above the children, or
  inside a padding big enough that children never cover them. An ornament
  hidden by content is a bug too.

### 3. Overlays never cover their own trigger

A menu, popover or tooltip opened by a button:

- opens next to the trigger, never over it. For a top-bar button, set
  `top: calc(<button bottom> + 4px)`, or `top:100%` of a wrapper that
  holds only the button;
- stays a toggle: a second click on the trigger closes it, so the trigger
  must stay visible and clickable;
- closes on Escape, on a click outside, and after a choice is made;
- fits the widget: `max-height` plus scrolling, and a horizontal
  clamp/flip so it never runs past the widget's edge.

### 4. Every positioned subtree with its own z-indexes is isolated

Libraries that set z-index on their own nodes (three.js `CSS2DRenderer`
sorts its labels by z-index, and so do map/marker libraries) leak above
your menus unless the layer that holds them is a stacking context.

- Give such a container `isolation:isolate` (or `position` plus
  `z-index:0`).
- Keep one z-index scale per widget, with named levels: content 0–9,
  sticky bars 10–19, menus/popovers 20–29, modal/floating windows 30+.
  Document the scale next to the CSS. No magic `9999`.

### 5. Hit areas stay off siblings and off the host's chrome

A small key often gets an invisible hit area (`::before` with a negative
inset) to reach 44 px for touch. That area clicks like the key itself.

- The hit area never covers another control of the same window, nor the
  next row. Keep it inside its own row, and drop a close key from a window
  that is a single key (live 2026-12-03: the ✕ on the ◈ DECK window took
  the DECK key's click).
- MudForge draws its own settings gear over every plugin widget: about
  24x24 at (right-56, top+4), invisible until hovered, and it takes clicks
  (docs/mudforge-feedback.md 4.10). No control or hit area of ours may
  overlap that box. Put corner keys left of right-59, or below top+32.
- Prove it with numbers: compute each hit box from its CSS and assert it
  clears the gear and the neighbouring controls
  (`tests/acceptance/ground_retest_2026_12_03_spec.lua`).

### 6. Check every variant at its smallest size

A theme or variant system multiplies these bugs. A rule is done only when
it holds for every theme, on the smallest instance of each component
(the smallest key, the narrowest panel), at the widget's minimum size.

## Quick reference

| Symptom | Rule | Fix |
|---|---|---|
| Rectangle inside a rounded shell | 1 | concentric radius: corner box rounds by parent radius − gap (`--i-*` from `--r-*`) |
| Text or header cut by a rounded border | 1 | padding ≥ 0.3r + border + 4px; pill on a straight edge |
| Label unreadable on worn/rusty keys | 2 | label above the decoration; patch outside the text box; no patches under ~60px |
| Corner ornament not visible | 2 | ornament layer above the children, or more padding |
| Menu hides its button, hard to close | 3 | open below the trigger; toggle + Escape + outside click |
| Map icons or labels above menus/windows | 4 | `isolation:isolate` on the label layer |
| A click opens MudForge's settings or the wrong key | 5 | hit area clear of the gear (right-56, top+4, 24x24) and of sibling keys |
| Fine in one theme, broken in another | 6 | test every theme at the smallest component |

## Common mistakes

- Using `overflow:hidden` to make rectangular content "fit" a rounded panel.
- Fixing a curve with padding alone and leaving a rectangle inside a rounded shell.
- Putting decoration on `::after` without lifting the label above it.
- Sizing decoration as a percentage of the element, so a 40×18 key gets
  the same patch as a 120×30 key.
- Testing the new theme on the big keys only.
- Fixing one stacking bug with a bigger z-index instead of isolating the
  subtree.

## Proving it

For each rule a change touches, add a spec. Assert the inner radius = parent radius − gap
(±1 px) for each box in a rounded corner, the computed padding
against the radius, the label's z-index above the decoration, the menu's
top below the trigger's bottom, Escape/outside click closing it, and
`isolation:isolate` on library label layers. Then run the live check in
the real client (see `ui-live-check`).
