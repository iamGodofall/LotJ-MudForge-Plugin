# LotJ-MudForge-Plugin roadmap

The [GitHub Project LOTJ Plugin Mudforge](https://github.com/users/maxjonata/projects/1/views/1) is the source of truth for
planning, priorities, dependencies, owners and progress. Use the
**Monthly roadmap** for the timeline and the **Backlog** for the statuses.
The queue, the active work and the blockers live on the cards, which are
issues in this repository.

Statuses: **Todo**, **In progress**, **Test in client** (code merged,
waiting for a check in the MudForge client) and **Done**.

Before starting code, update the card with its owner, branch or PR, scope,
files and acceptance criteria. After the check, record the commit or PR, the
tests run and any blockers that remain. Coordinate concurrent changes through
the cards, and follow [CONTRIBUTING](../CONTRIBUTING.md) and the
[architecture](architecture.md).

**Goal:** bring the flow of LotJ's community UI for Mudlet to MudForge, with
its own look, explicit navigation controls and an isometric 3D radar, joining
the Map, System and Galaxy to the terminal, the vitals and the comms.

**Historical baseline:** the record below documents the state of `main` at
`beafae8`, on 27 November 2026. The current state is on the board.

## Delivered on `main`

| ID | Delivery | Evidence |
| --- | --- | --- |
| BASE-01 | Local history recovered, Lua structure, status bar, Comms Hub, Ground Map and the preview modules. Ship HUD and Datapad came in as sketches. | [PR #1](https://github.com/maxjonata/LotJ-MudForge-Plugin/pull/1), `67bc2ab` |
| BASE-02 | Branch and PR flow, import guide, Onion architecture and migration in slices. | [PR #2](https://github.com/maxjonata/LotJ-MudForge-Plugin/pull/2), [#3](https://github.com/maxjonata/LotJ-MudForge-Plugin/pull/3), [#5](https://github.com/maxjonata/LotJ-MudForge-Plugin/pull/5) |
| QA-01 | Native ZIP with content tests, Lua syntax, UI modules, combat regexes and the GMCP validator. Fixed the path format in the tests on Windows. | [PR #4](https://github.com/maxjonata/LotJ-MudForge-Plugin/pull/4), [#7](https://github.com/maxjonata/LotJ-MudForge-Plugin/pull/7) |
| MAP-01 | Tracking through the native map, numeric ids for explicit selection, and the cursor kept on text/GMCP updates. | [PR #6](https://github.com/maxjonata/LotJ-MudForge-Plugin/pull/6), `b7f2fa0` |
| MAP-02 | Numeric arguments on resize, and late callbacks of replaced widgets dropped. | [PR #9](https://github.com/maxjonata/LotJ-MudForge-Plugin/pull/9), `beafae8` |
| NAV-01 | Pilot cockpit, coordinates when `Ship.Info` arrives, explicit opening, Radar and Proximity commands by click, and disconnect handling. | [PR #8](https://github.com/maxjonata/LotJ-MudForge-Plugin/pull/8), `d9987cc` |
| QA-02 | Preview imported and turned on in MudForge 2.0.6762. HP and movement got LotJ data. Both pilot buttons reached the server, which asked for a cockpit or turret before answering with data. | Test of `beafae8`, throwaway session **LotJ Plugin Test** |
| DOC-01 | Local, offline index of the documentation: 1,112 documents, including LotJ's 1,000 topics and the MudForge manual. | `.cache/referencia/index.html` in this host's main copy. Other machines use the reference links below. |

## Mudlet parity epics

On 27 November 2026 the board got the epics below. Each card has its parity,
layer, source and acceptance criteria, and the board is the source of truth.
Legend: **H** have, **P** partial, **N** don't have, **U** new UX.
A card with no source becomes Research or Blocked. Never invent a command or an API.

| Epic | Cards | Focus |
| --- | --- | --- |
| FND · Foundation | FND-01..06 | Lua 5.1 in CI and the spec runner, Onion layers with one root, event bus, `Core.Supports.Set`, line classifier, per-world settings. Blocks the others. |
| NAV · Piloting | NAV-03..11 | Real radar, auto-radar, hyperspace ready, tab switching, chaff, **target cockpit (NAV-08)**, enemy lock (research), flight panel, autoflight. |
| GAL · Galaxy | GAL-01..03 | Map from `Galaxy.Systems`, `calculate`/`showplanet` menu, markers. |
| ROOM · Room | ROOM-01..05 | Fixed room panel, people and things with a right-click menu, ground mapper, movement states, numpad. |
| COMMS | COMMS-02..03 | Comlinks per character, badges and tab shortcuts. |
| HUD | HUD-01..04 | Consolidated vitals, a spam-free event feed, combatstats, opponent. |
| ONB · Newcomers | ONB-01..04 | Tutorial, command palette, Holocron with metadata, clickable links. |
| UTIL | UTIL-01..09 | Community automations. Rule checked in HELP BOTTING and the *Legal Botting* guide: with the player away, only the listed skills, under the `bot` command; anything else only with the player watching. UTIL-07..09 are not automation. |

LotJ's command metadata (name, syntax, category, context and help link) goes in
`docs/reference/lotj-commands.json`. The full help text stays only in the local
reference. GAME-01 was replaced by these epics.

## References

- [MudForge authoring and API manual](https://mudforge.org/docs/ai-plugin-guide.md)
  and the [client documentation](https://mudforge.org/#/docs).
- [LotJ community package for Mudlet](https://github.com/LotJ/lotj-mudlet-ui)
  and the [public LotJ galaxy map](https://www.legendsofthejedi.com/galaxy-map).
- [The plugin's PRs](https://github.com/maxjonata/LotJ-MudForge-Plugin/pulls) and
  [the repository's CI](https://github.com/maxjonata/LotJ-MudForge-Plugin/actions).
