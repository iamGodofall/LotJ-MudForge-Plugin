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

### 1. Content clears the corner arc

A corner of radius `r` eats `r × (1 − 1/√2) ≈ 0.3r` of space at the
diagonal, and more along the edges near the corner. Content that sits
closer than that to a rounded corner is cut or touches the curve.

- Padding on a rounded box ≥ `0.3 × r + border + 4px`, on BOTH axes at
  every rounded corner. Example: `r = 22px`, border 2 px → padding ≥ 13 px,
  use 14 px.
- With different radii per corner (`60px 20px 60px 20px`), size the
  padding from the largest radius that touches that side.
- Do not use `overflow:hidden` to "keep children inside the curve". It
  hides the clipping, it does not fix it. Add padding instead.
- A header or pill that straddles the border (a "legend" style label) must
  sit on a straight stretch of the border, at least `r` away from the
  corner. Otherwise place it inside the padding.
- Nested rounded boxes: inner radius = outer radius − padding (never
  bigger), so the gap between the curves stays even.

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

### 5. Check every variant at its smallest size

A theme or variant system multiplies these bugs. A rule is done only when
it holds for every theme, on the smallest instance of each component
(the smallest key, the narrowest panel), at the widget's minimum size.

## Quick reference

| Symptom | Rule | Fix |
|---|---|---|
| Text or header cut by a rounded border | 1 | padding ≥ 0.3r + border + 4px; pill on a straight edge |
| Label unreadable on worn/rusty keys | 2 | label above the decoration; patch outside the text box; no patches under ~60px |
| Corner ornament not visible | 2 | ornament layer above the children, or more padding |
| Menu hides its button, hard to close | 3 | open below the trigger; toggle + Escape + outside click |
| Map icons or labels above menus/windows | 4 | `isolation:isolate` on the label layer |
| Fine in one theme, broken in another | 5 | test every theme at the smallest component |

## Common mistakes

- Using `overflow:hidden` to make content "fit" a rounded panel.
- Putting decoration on `::after` without lifting the label above it.
- Sizing decoration as a percentage of the element, so a 40×18 key gets
  the same patch as a 120×30 key.
- Testing the new theme on the big keys only.
- Fixing one stacking bug with a bigger z-index instead of isolating the
  subtree.

## Proving it

For each rule a change touches, add a spec. Assert the computed padding
against the radius, the label's z-index above the decoration, the menu's
top below the trigger's bottom, Escape/outside click closing it, and
`isolation:isolate` on library label layers. Then run the live check in
the real client (see `ui-live-check`).
