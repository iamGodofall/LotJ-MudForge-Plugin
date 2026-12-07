"""QA-10: the local CI runs the PR workflows' steps (GitHub Actions is over budget)."""

from pathlib import Path
import shutil
import sys
import tempfile
import textwrap
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts" / "ci"))
import local_ci  # noqa: E402

WORKFLOW = textwrap.dedent("""\
    name: Specs
    on:
      workflow_dispatch:
    jobs:
      smoke:
        name: Lua specs (Lua ${{ matrix.lua }})
        runs-on: ubuntu-latest
        strategy:
          matrix:
            lua: ['5.1.5', '5.4.8']
        steps:
          - uses: actions/checkout@v4
          - name: Set up Lua
            uses: leafo/gh-actions-lua@v10
          - name: Run the specs on ${{ matrix.lua }}
            run: lua tests/run.lua
          - name: Install Pillow
            run: python3 -m pip install "pillow==12.3.0"
          - run: |
              node a.js
              node b.js
    """)

RELEASE = textwrap.dedent("""\
    name: Release
    on:
      push:
        tags: ['v*']
    jobs:
      release:
        runs-on: ubuntu-latest
        steps:
          - run: python3 scripts/release.py check
    """)


class LocalCiTests(unittest.TestCase):
    def folder(self, files):
        root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, root)
        for name, text in files.items():
            (root / name).write_text(text, encoding="utf-8")
        return root

    def test_jobs_come_from_the_workflows_with_their_matrix(self):
        jobs = local_ci.load_jobs(self.folder({"specs.yml": WORKFLOW, "release.yml": RELEASE}))
        self.assertEqual([j.name for j in jobs], ["Specs / Lua specs (Lua 5.1.5)", "Specs / Lua specs (Lua 5.4.8)"],
                         "a tag workflow (a release) is not a PR check")
        self.assertEqual(jobs[1].lua, "5.4.8")
        self.assertEqual([s.name for s in jobs[1].steps],
                         ["Run the specs on 5.4.8", "Install Pillow", "node a.js"],
                         "uses: steps are the runner's; an unnamed step is named by its first line")
        self.assertTrue(jobs[1].steps[1].skip, "the pinned packages come from the local venv")
        self.assertFalse(jobs[1].steps[0].skip)
        self.assertEqual(jobs[1].steps[2].run, "node a.js\nnode b.js\n")

    def test_a_matrix_it_cannot_reproduce_is_an_error(self):
        flow = WORKFLOW.replace("lua: ['5.1.5', '5.4.8']", "os: [ubuntu, windows]")
        with self.assertRaises(local_ci.CiError):
            local_ci.load_jobs(self.folder({"specs.yml": flow}))

    def test_the_repo_workflows_load(self):
        jobs = local_ci.load_jobs(ROOT / ".github" / "workflows")
        names = [j.name for j in jobs]
        self.assertIn("UI Scaffold Smoke Test / Lua specs and widget smoke (Lua 5.4.8)", names)
        self.assertFalse(any(n.startswith("Release") for n in names))
        self.assertTrue(any(s.run.strip() == "python3 tests/test_local_ci.py -v" for j in jobs for s in j.steps),
                        "the local CI tests itself")

    def test_the_pillow_pin_matches_the_workflow(self):
        pins = (ROOT / "scripts" / "ci" / "requirements.txt").read_text(encoding="utf-8")
        flows = (ROOT / ".github" / "workflows" / "combat-regex-tests.yml").read_text(encoding="utf-8")
        self.assertIn('"pillow==12.3.0"', flows)
        self.assertIn("pillow==12.3.0", pins.splitlines())

    def test_workflows_wait_to_be_called_while_actions_is_over_budget(self):
        for path in (ROOT / ".github" / "workflows").glob("*.yml"):
            flow = local_ci.read_yaml(path)
            if path.name == "release.yml":
                continue
            self.assertEqual(list(local_ci.triggers(flow)), ["workflow_dispatch"], path.name)

    def test_report_escapes_output_and_counts(self):
        job = local_ci.Job("Specs / smoke", None, [local_ci.Step("a", "x"), local_ci.Step("b", "y"),
                                                   local_ci.Step("pip", "z", skip=True)])
        results = [local_ci.JobResult(job, [
            local_ci.StepResult(job.steps[0], "pass", 1.5, "<ok> & done"),
            local_ci.StepResult(job.steps[1], "fail", 0.2, "boom"),
            local_ci.StepResult(job.steps[2], "skip", 0.0, ""),
        ])]
        html = local_ci.render_report("abc1234def", "claude/x", results, 12.0)
        self.assertIn("&lt;ok&gt; &amp; done", html)
        self.assertNotIn("<ok>", html)
        self.assertIn("abc1234", html)
        self.assertIn("FAIL", html)
        self.assertEqual(local_ci.summary(results), ("failure", "1 of 2 steps failed (1 skipped)"))
        ok = [local_ci.JobResult(job, [local_ci.StepResult(job.steps[0], "pass", 1.0, "")])]
        self.assertEqual(local_ci.summary(ok), ("success", "1 steps passed"))

    def test_shims_point_lua_and_python3_at_the_right_programs(self):
        shims = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, shims)
        local_ci.write_shims(shims, {"lua": "C:/lua/lua54.exe", "python3": "C:/venv/python.exe"})
        text = (shims / "lua").read_text(encoding="utf-8")
        self.assertTrue(text.startswith("#!/bin/sh\n"))
        self.assertIn('exec "C:/lua/lua54.exe" "$@"', text)
        self.assertIn('exec "C:/venv/python.exe" "$@"', (shims / "python3").read_text(encoding="utf-8"))

    def test_line_endings_do_not_rebuild_the_venv(self):
        self.assertEqual(local_ci.requirements_hash(b"a==1
b==2
"), local_ci.requirements_hash(b"a==1
b==2
"))
        self.assertNotEqual(local_ci.requirements_hash(b"a==1
"), local_ci.requirements_hash(b"a==2
"))

    def test_the_hook_runs_the_local_ci_on_pushed_branches(self):
        hook = (ROOT / ".githooks" / "pre-push").read_text(encoding="utf-8")
        self.assertTrue(hook.startswith("#!/bin/sh\n"))
        self.assertIn("scripts/ci/local_ci.py", hook)
        self.assertIn("refs/heads/*", hook, "a tag or a deleted branch is not tested")


if __name__ == "__main__":
    unittest.main()
