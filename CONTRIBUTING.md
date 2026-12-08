# Contributing to LotJ-MudForge-Plugin

The canonical repository is [maxjonata/LotJ-MudForge-Plugin](https://github.com/maxjonata/LotJ-MudForge-Plugin). Use `origin` for that repository. Never put passwords, tokens, or private keys in remote URLs, commits, PRs, logs, or chat. Use approved authentication, such as an SSH agent or a Git credential manager, instead of embedding credentials in a URL.

The [GitHub Project roadmap](https://github.com/users/maxjonata/projects/1/views/1)
is the shared work queue. Record scope and acceptance criteria there before
implementation and update each item with evidence after verification. See the
[repository roadmap reference](docs/ROADMAP.md) for the historical baseline.

## Branches and parallel worktrees

- Use one scoped topic branch and one pull request (PR) per change. Start each routine change from a current `origin/main`, target `main` in the PR, and keep unrelated edits out of it. Never commit directly on `main` or push to it, with or without force.
- Use a separate Git worktree for each simultaneous change. Assign paths up front and avoid parallel edits to the same paths unless the contributors explicitly agree on the order. If two changes need the same file, agree which lands first, then update the second branch from the new `origin/main` before editing that file.
- For an authorized routine change, run the following from the canonical checkout. This creates the topic branch without switching or moving local `main`. Use a distinct branch name and directory for each change.

  ```sh
  git fetch origin
  git worktree add -b docs/contribution-guide ../lotj-contribution-guide origin/main
  cd ../lotj-contribution-guide
  ```

  Use `git worktree list` to see which branches are checked out where. Remove a worktree only after handing off or merging its work and confirming there are no uncommitted edits. Keep the branch if it is still needed for review or handoff.

## Tests first

Every roadmap card in Todo has a pending acceptance spec in `tests/acceptance/`,
generated from the card's **Aceite** criteria. `lua tests/run.lua` prints them
and reports how many cards are pending, without failing.

1. When you start a card, replace its `pending(...)` call with real assertions
   and confirm they fail before writing the code. Add focused specs for the
   domain, application and adapter layers as well.
2. Keep `lua tests/coverage.lua` passing on Lua 5.1 and 5.4. When coverage
   rises, run `lua tests/coverage.lua --update` on each version and commit the
   new floor. The JavaScript inside the widgets has its own gate:
   `node tests/js_coverage.js` runs every `tests/*_widget.js` with Node's
   built-in V8 coverage and checks `tests/coverage-floor-js.txt` (`--update`
   raises it). Load widget scripts with `tests/support/widget_script.js` so
   their lines map back to the `.lua` file.
3. After adding cards to the board, regenerate the missing placeholders. The
   generator never overwrites an existing spec:

   ```sh
   gh project item-list 1 --owner maxjonata --format json -L 500 > board.json
   python scripts/roadmap/pending_specs.py board.json tests/acceptance
   ```

## Feature tests inside MudForge (DEV plugin)

`dev/` holds **LotJ Plugin DEV**, a separate plugin that bundles the production
code with feature scenarios (`dev/scenarios/*.lua`, listed in
`dev/scenarios/index.lua`). It replaces `send`, `sendGMCP`, `getSession` and
the timers with recorders, so nothing reaches the MUD, and drives the real code
with simulated GMCP, MUD lines (`onLine` and the client's own trigger engine via
`feedTriggers`) and widget messages. It is never part of the release ZIP.

The same scenarios run offline in `tests/acceptance/qa_07_spec.lua`. To run
them in the desktop app, use a throwaway world with the release plugin off:

1. First time: `python scripts/dev/install_dev_plugin.py --zip lotj-dev.zip`,
   then import `lotj-dev.zip` in Plugin Manager.
2. After each change: `python scripts/dev/install_dev_plugin.py`. It copies the
   files into `~/MudForge/plugins`, the app hot-reloads the plugin, and the
   terminal prints one `LOTJDEV PASS|FAIL <scenario>` line each and
   `LOTJDEV SUMMARY passed=N failed=M`. Type `lotjdev [filter]` to rerun.

Add a scenario for every feature that crosses layers, and list it in the index.

Two client rules shape the DEV plugin (seen in MudForge 2.0.6762):

- A plugin cannot reassign MudForge API names such as `send`. Production
  modules therefore take `send`, `getSession`, the timers, `createWidget`,
  `sendWidgetMessage`, `registerWidgetEvent` and `onGMCPUpdate` from
  `LotjHost` when it is set. The release plugin never sets it.
- The hot reload matches a saved file to a plugin by its `plugin = { id }`
  table and did not refresh the imported `src/` modules. The installer serves
  the production modules from `release/` instead, and renames the entry
  point's table in that copy only.

## Live reload in the desktop app

The MudForge desktop app watches `~/MudForge/plugins/`. Saving `LOTJ Companion.lua`, or a module under `LOTJ Companion/`, restarts the plugin about half a second later (MudForge guide §19.6). Keep the app's copy in step with `src/`:

```
python scripts/dev/sync_plugin.py --watch
```

It copies only the changed files, modules first, then always re-saves the main file so the plugin reloads. A toast and the bell show "Reloaded LOTJ Companion", or the load error with its file and line.

MudForge only copies a module into its plugin list when it sees the file saved while the app is running. After a sync done with the app closed, run `--force` once with the app open. Stale files are reported, never deleted. The browser version cannot see these files, so use the desktop app. The ZIP is only for releases.

## Verification and review

1. Review the diff for scope and run `git diff --check` (use `git diff --cached --check` for staged changes). Run focused tests or lint checks for the affected paths. In the PR, state what ran, what passed, and what could not be run or did not apply.
2. When publication is authorized, push only the topic branch and open its PR against `main`. Where real CI checks are defined for the change, verify they passed for the exact current PR head SHA. If the head changes, rerun or recheck against the new head. A placeholder job or a run for a different SHA is not evidence that the change passed. If no real checks are defined, say so rather than reporting green CI.
3. Merge verified changes once applicable checks pass and repository rules are satisfied. Routine merges do not require separate owner approval. Ask before deleting branches, files, or other project data, and do not enable automatic branch deletion. These conventions do not override GitHub branch protections.

### Local CI (while the repo is private)

GitHub Actions is over budget while the repository is private, so the workflows in `.github/workflows` only run when called by hand (`workflow_dispatch`). A pre-push hook runs their steps on this machine instead:

```powershell
git config core.hooksPath .githooks
```

On every pushed branch commit, `scripts/ci/local_ci.py` exports a clean copy of the commit, runs each PR workflow job (Lua 5.1 and 5.4, through `lua51`/`lua54` and `luac51`/`luac54` or `lua5.1`-style names on `PATH`), with Python packages from a private venv in `.ci/venv` (`scripts/ci/requirements.txt`). A failure stops the push. The report is `.ci/reports/<sha>.html`. After a green push, the PR shows a `local-ci` commit status for that SHA (posted with `gh`). That status is the PR's CI. When the repository is public, put `push` and `pull_request` back in the workflows (Actions is free there) and publish the reports with GitHub Pages.

## Offline development checks

From the repository root in Bash, with Git, Lua 5.1 and/or 5.4 (`lua` and `luac`), Node.js, and Python 3. MudForge runs Lua 5.1, and CI runs every Lua check on both versions:

```sh
git ls-files -z -- 'src/*.lua' | xargs -0 -n 1 luac -p
lua tests/run.lua --coverage
lua tests/coverage.lua
node tests/comms_hub_widget.js
node tests/scrapper_cockpit_widget.js
node tests/target_cockpit_widget.js
python3 tests/ci/gmcp/test_validate.py -v
python3 scripts/ci/gmcp/validate.py src
python3 tests/test_combat_regex_fixtures.py -v
python3 tests/test_build_preview_zip.py -v
```

`tests/run.lua` runs every tracked `tests/**/*_spec.lua` in its own process and
exits non-zero if any fails; pass a substring to run a subset
(`lua tests/run.lua cockpit`). Specs load modules with a custom environment
through [`tests/support/load_env.lua`](tests/support/load_env.lua), which works
on Lua 5.1 and 5.4.

`--coverage` records which `src/` lines the specs run; `tests/coverage.lua`
prints per-file line coverage and fails if the total drops below this Lua
version's floor in [`tests/coverage-floor.txt`](tests/coverage-floor.txt).
Executable lines come from `luac -l -l` (set `LUAC` if the compiler has another
name). When a change raises coverage, run `lua tests/coverage.lua --update` on
each version and commit the new floor; the floor never goes down. Specs that
need the client use the recording host in
[`tests/support/fake_host.lua`](tests/support/fake_host.lua).

The [widget smoke](tests/ui_scaffold_smoke_spec.lua) stubs the host calls and does
not run `src/lotj.lua` or the embedded JavaScript. The
[ground-map regression](tests/ground_map_triggers_spec.lua) supplies fixture captures
and does not run the client, its regex engine, or a live mapper. Neither test
establishes that the plugin loads in MudForge. The regex suite exercises Python
`re`; the ZIP suite verifies packaging, not client import. See the
[architecture guide](docs/architecture.md) for module boundaries.

The [cockpit regression](tests/scrapper_cockpit_spec.lua) exercises module loading,
GMCP dispatch, grouped terminal readouts, the HTML message interface, and
manual scan requests against a stubbed host. The JavaScript test checks the
view controls and projection of different elevations.

## Releases

1. Bump `version` in the plugin table of `src/lotj.lua`.
2. Add a `## [X.Y.Z] - YYYY-MM-DD` section to `CHANGELOG.md` with the changes
   from `[Unreleased]`.
3. Run `python3 scripts/release.py index` to rewrite `plugins.json`, the
   MudForge plugin repository index. It lists version `X.Y.Z` and the SHA-256
   of `LOTJ-Companion-X.Y.Z.json`, the plugin record built from this tree.
4. Run `python3 scripts/release.py check X.Y.Z`; it fails unless the plugin
   version, the newest CHANGELOG release and `plugins.json` all say `X.Y.Z`
   and `plugins.json` hashes this tree's record. Between releases the CI only
   checks that `plugins.json` lists the plugin table's version, so don't run
   `index` for anything but a release.
5. Merge that change through a PR, then push the tag from `main` right away
   (until the tag is built, `plugins.json` on `main` names a record that does
   not exist yet): `git tag vX.Y.Z && git push origin vX.Y.Z`.
   `.github/workflows/release.yml` builds the ZIP, its `.sha256` and the
   record, checks the build is reproducible and matches `plugins.json`, and
   publishes all three on the GitHub release. Nothing may change the plugin
   files between the release PR and the tag, or the check fails.

## History-preserving imports

A source recovery or history-preserving import is not a routine topic change. Keep it on a dedicated integration branch, retain the original source commits and any archive refs involved, and document the source tip, conflict resolutions, and which files were checked against the source. Before review, verify that the imported source tip is an ancestor of the integration candidate (for example, `git merge-base --is-ancestor <source-tip> <candidate-tip>`). If the integration is approved, use a merge method that keeps those commits in the destination's ancestry; do not squash, rebase, or cherry-pick the import as a substitute for preserving history. Do not rewrite or force-push `main` to perform an import.
