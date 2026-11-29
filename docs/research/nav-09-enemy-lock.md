# NAV-09: can we tell that an enemy has us targeted?

Status: **Blocked** (2026-11-29). No source shows that the game tells us
when another ship targets or locks onto ours. No UI was built.

## Where we looked

| Source | Search | Result |
| --- | --- | --- |
| `docs/reference/lotj-commands.json` (1000 help topics, metadata) | `lock`, `target`, `radar`, `missile`, `torpedo` in topics, keywords and syntax | Only our own actions: `TARGET`, `FIRE`, `JAM`, `CHAFF`, `PROXIMITY`, `RADAR`. No command lists who targets us. |
| Local help index (`.cache/referencia/indice.sqlite3`, 1112 docs: LotJ help, LotJ guides, MudForge manual) | full-text `"lock onto"`, `"locked onto"`, `"targeted by"`, `"target you"`, `"missile lock"` | One hit: HELP TARGET, which describes our own lock and warns that targeting can make the other ship fire back. No message text for being targeted. |
| Upstream `LotJ/lotj-mudlet-ui` (triggers and GMCP use) | `lock`, `target`, `missile`, `incoming` | GMCP used: `Char.Enemy` (ground combat), `Ship.Info`, `Ship.System`. None carries an attacker or lock field. Only `[Incoming Transmission from` (comms), unrelated. |
| Upstream `LotJCommunity/LOTJ-Mudlet-Scripts` | same terms | No lock or targeted trigger. |
| Repo fixtures and tests | `missile`, `projectile`, `incoming` | No captured line about being targeted. |

## Closest real data

- HELP PROXIMITY: `proximity projectiles` lists the projectiles aimed at our
  ship. That shows incoming fire, not a lock. The console catalog already
  offers it (`src/domain/console-catalog.lua`, PROXIMITY). We have no sample
  of its output, so we cannot parse it yet.
- HELP ACONFIG says an unmanned ship can use chaff "when a missile is
  detected", so the game detects incoming missiles. The message a pilot sees
  is not documented.

## What would unblock it

A real log from a cockpit session that captures, without private data:

1. the line(s) shown when another ship runs `target` on us, if any;
2. the line(s) shown when a missile or torpedo is launched at us;
3. one full `proximity projectiles` reply with and without projectiles.

With those lines as fixtures, a domain classifier and an HUD alert can be
built test-first. Until then, NAV-09 stays blocked and the UI shows nothing.
