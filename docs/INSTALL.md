# Install, update and recover LOTJ Companion (REL-01)

## Install from the repository URL

1. In MudForge, open **Plugin Manager → Repositories → Add Repository**.
2. Paste `https://github.com/maxjonata/LotJ-MudForge-Plugin`, press **Validate Repository**, then **Add Repository**.
3. Install **LOTJ Companion** from that repository and turn it on in your LotJ world.

MudForge reads [`plugins.json`](../plugins.json) on the default branch (it
rewrites a `github.com` URL to `raw.githubusercontent.com/.../HEAD/plugins.json`).
Its one listing points at `LOTJ-Companion-X.Y.Z.json` on the release: the same
plugin as the ZIP, as a MudForge plugin record (`script` plus `files`). The
listing carries that file's SHA-256, so it installs with **Verify plugin
integrity** on. A newer version in `plugins.json` shows in the **Updates** tab.

## Install from the release ZIP

1. Download `LOTJ-Companion-X.Y.Z.zip` from the [latest release](https://github.com/maxjonata/LotJ-MudForge-Plugin/releases/latest).
2. Optional: check the file against `LOTJ-Companion-X.Y.Z.zip.sha256`. Use `shasum -a 256 -c` on macOS or `Get-FileHash` on Windows.
3. In MudForge, open **Plugin Manager**, import the ZIP into your LotJ world, and turn the plugin on.

The ZIP uses MudForge's native multi-file plugin layout: `LOTJ Companion.lua`
plus the `LOTJ Companion/` module folder. It is not an `.mfp` server package.
Network and file-system access stay off, because the plugin needs neither.

## Update

Import the newer ZIP over the installed plugin: give it the same name, or use **Reinstall** on it.
MudForge keeps the plugin's settings and data, and replaces the main script and
every module.

Saved per-world tables (`lotj-settings`, `lotj-galaxy-markers` and the other
`lotj-*` tables) survive the update. If the new version cannot read an entry, it
ignores that entry and uses defaults; `tests/acceptance/qa_04_spec.lua` covers this.

## Recover after a bad update

Import the previous release ZIP over the installed plugin the same way. Your
saved tables are kept. If a panel still misbehaves, use `lotj-set` to show and
reset the plugin settings.

## Build it yourself

```sh
python3 scripts/release.py build dist
```

The build is reproducible: the same commit always produces the same bytes and
SHA-256. The release workflow checks this before publishing.
