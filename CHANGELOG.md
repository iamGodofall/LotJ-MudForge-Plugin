# Changelog

All notable changes to LOTJ Companion. Versions follow [Semantic Versioning](https://semver.org/).
The plugin table version in `src/lotj.lua` and the newest release here must match:
`python3 scripts/release.py check X.Y.Z`.

## [Unreleased]

### Added
- Ship HUD row: shield, hull and energy with numbers, `Sp:` speed and the pilot light (SHIP-01).
- Vitals and opponent HUD rules in the domain: partial packets, Force only with a Force pool, opponent hidden out of combat (HUD-01).
- Galaxy map from `Galaxy.Systems`, right-click route and planet menus, local `gmap` markers (GAL-01..03).
- Radar reports "You fail to work the controls properly." (NAV-03).
- Release regressions and the compatibility matrix in `docs/compatibility.md` (QA-04).
- Release workflow: a `vX.Y.Z` tag publishes a reproducible plugin ZIP with its SHA-256 (REL-01).

## [0.2.0]

### Added
- Navigation cockpit with the isometric radar, public galaxy chart, ground mapper, live vitals, Comms Hub, station consoles, Datapad and settings.
