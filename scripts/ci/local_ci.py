"""QA-10 · Local CI: the PR workflows' steps, run on this machine.

GitHub Actions is over budget while the repo is private, so the pre-push hook
(.githooks/pre-push) runs this on every pushed commit instead. The workflows
in .github/workflows stay the one list of checks: every job (a release, which
runs on a tag, is not a PR check) runs on a clean `git archive` of the commit,
with its Lua matrix version, in a private venv (.ci/venv, scripts/ci/requirements.txt).
The result is an HTML report (.ci/reports) and a `local-ci` commit status on GitHub.

  python scripts/ci/local_ci.py [--sha SHA] [--status-after-push]
"""

from __future__ import annotations

import argparse
import concurrent.futures
import dataclasses
import hashlib
import html
import io
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CI_DIR = ROOT / ".ci"
VENV = CI_DIR / "venv"
REPORTS = CI_DIR / "reports"
REQUIREMENTS = ROOT / "scripts" / "ci" / "requirements.txt"
STEP_TIMEOUT = 20 * 60


class CiError(Exception):
    pass


@dataclasses.dataclass
class Step:
    name: str
    run: str
    skip: bool = False


@dataclasses.dataclass
class Job:
    name: str
    lua: str | None
    steps: list


@dataclasses.dataclass
class StepResult:
    step: Step
    status: str  # pass | fail | skip
    seconds: float
    output: str


@dataclasses.dataclass
class JobResult:
    job: Job
    steps: list


def read_yaml(path):
    import yaml  # the venv's (scripts/ci/requirements.txt)
    return yaml.safe_load(Path(path).read_text(encoding="utf-8"))


def triggers(flow):
    # YAML 1.1 reads the key `on` as True.
    on = flow.get("on", flow.get(True)) or {}
    return {on: None} if isinstance(on, str) else dict.fromkeys(on) if isinstance(on, list) else on


def is_pr_check(flow):
    push = triggers(flow).get("push") or {}
    return not (isinstance(push, dict) and push.get("tags"))


def load_jobs(folder):
    jobs = []
    for path in sorted(Path(folder).glob("*.yml")):
        flow = read_yaml(path)
        if not is_pr_check(flow):
            continue
        for key, job in (flow.get("jobs") or {}).items():
            matrix = ((job.get("strategy") or {}).get("matrix")) or {}
            extra = set(matrix) - {"lua"}
            if extra:
                raise CiError(f"{path.name}/{key}: cannot reproduce the matrix keys {sorted(extra)} locally")
            for lua in matrix.get("lua") or [None]:
                def sub(text, lua=lua):
                    return re.sub(r"\$\{\{\s*matrix\.lua\s*\}\}", str(lua), text)
                steps = []
                for raw in job.get("steps") or []:
                    if "run" not in raw:
                        continue
                    run = raw["run"]
                    name = sub(raw.get("name") or run.strip().splitlines()[0])
                    steps.append(Step(name, sub(run), skip=bool(re.search(r"-m pip install", run))))
                title = sub(job.get("name") or key)
                jobs.append(Job(f"{flow.get('name') or path.stem} / {title}", lua, steps))
    return jobs


# --- running ---------------------------------------------------------------

def find_bash():
    if os.environ.get("LOTJ_CI_BASH"):
        return os.environ["LOTJ_CI_BASH"]
    if os.name == "nt":
        core = subprocess.run(["git", "--exec-path"], capture_output=True, text=True, check=True).stdout.strip()
        bash = Path(core).parents[2] / "bin" / "bash.exe"  # <git>/mingw64/libexec/git-core -> <git>/bin
        if bash.exists():
            return str(bash)
        raise CiError(f"Git Bash not found at {bash}; set LOTJ_CI_BASH")
    return shutil.which("bash") or "/bin/bash"


def find_lua(version):
    major, minor = version.split(".")[:2]
    found = {}
    for tool in ("lua", "luac"):
        for name in (f"{tool}{major}.{minor}", f"{tool}{major}{minor}"):
            path = shutil.which(name)
            if path:
                found[tool] = path
                break
        else:
            raise CiError(f"{tool} {major}.{minor} is not on PATH (tried {tool}{major}.{minor}, {tool}{major}{minor})")
    return found


def write_shims(folder, programs):
    Path(folder).mkdir(parents=True, exist_ok=True)
    for name, target in programs.items():
        shim = Path(folder) / name
        shim.write_text(f'#!/bin/sh\nexec "{Path(target).as_posix()}" "$@"\n', encoding="utf-8", newline="\n")
        shim.chmod(0o755)


def requirements_hash(data):
    """The same pins with CRLF (a Windows checkout) or LF keep the venv."""
    return hashlib.sha256(data.replace(b"
", b"
")).hexdigest()


def venv_python():
    python = VENV / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
    stamp = VENV / "requirements.sha"
    want = requirements_hash(REQUIREMENTS.read_bytes())
    if not python.exists() or not stamp.exists() or stamp.read_text().strip() != want:
        print(f"local-ci: preparing {VENV} ({REQUIREMENTS.name})", flush=True)
        subprocess.run([sys.executable, "-m", "venv", str(VENV)], check=True)
        subprocess.run([str(python), "-m", "pip", "install", "-q", "--disable-pip-version-check", "-r", str(REQUIREMENTS)],
                       check=True)
        stamp.write_text(want)
    return str(python)


def export(sha, folder):
    """A tracked-files-only copy of the commit, for reading its workflows."""
    data = subprocess.run(["git", "archive", "--format=tar", sha], cwd=ROOT, capture_output=True, check=True).stdout
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:
        tar.extractall(folder, filter="data")


def checkout(sha, folder):
    """A detached worktree of the commit: a clean git checkout with LF endings, as actions/checkout gives a job on Linux."""
    subprocess.run(["git", "-c", "core.autocrlf=false", "-c", "core.eol=lf", "worktree", "add", "--detach", "--quiet", str(folder), sha], cwd=ROOT, check=True,
                   capture_output=True)


def drop(folder):
    subprocess.run(["git", "worktree", "remove", "--force", str(folder)], cwd=ROOT, capture_output=True)
    subprocess.run(["git", "worktree", "prune"], cwd=ROOT, capture_output=True)


def run_job(job, sha, bash, python):
    work = Path(tempfile.mkdtemp(prefix="lotj-ci-"))
    try:
        tree, shims = work / "repo", work / "bin"
        checkout(sha, tree)
        programs = {"python3": python, "python": python}
        if job.lua:
            programs.update(find_lua(job.lua))
        write_shims(shims, programs)
        env = dict(os.environ, PATH=str(shims) + os.pathsep + os.environ.get("PATH", ""), CI="true",
                   PYTHONIOENCODING="utf-8", PYTHONUTF8="1")
        results, failed = [], False
        for step in job.steps:
            if step.skip or failed:
                results.append(StepResult(step, "skip", 0.0, "" if step.skip else "skipped after a failure"))
                continue
            start = time.monotonic()
            try:
                done = subprocess.run([bash, "--noprofile", "--norc", "-eo", "pipefail", "-c", step.run], cwd=tree,
                                      env=env, capture_output=True, text=True, encoding="utf-8", errors="replace",
                                      timeout=STEP_TIMEOUT)
                status, output = ("pass" if done.returncode == 0 else "fail"), done.stdout + done.stderr
            except subprocess.TimeoutExpired as err:
                status, output = "fail", f"timed out after {STEP_TIMEOUT}s\n{err.stdout or ''}"
            failed = status == "fail"
            results.append(StepResult(step, status, time.monotonic() - start, output))
        return JobResult(job, results)
    finally:
        drop(work / "repo")
        shutil.rmtree(work, ignore_errors=True)


# --- reporting -------------------------------------------------------------

def summary(results):
    steps = [s for r in results for s in r.steps]
    ran = [s for s in steps if s.status != "skip"]
    failed = [s for s in ran if s.status == "fail"]
    skipped = len(steps) - len(ran)
    tail = f" ({skipped} skipped)" if skipped else ""
    if failed:
        return "failure", f"{len(failed)} of {len(ran)} steps failed{tail}"
    return "success", f"{len(ran)} steps passed{tail}"


def render_report(sha, branch, results, seconds):
    state, text = summary(results)
    rows = []
    for result in results:
        bad = any(s.status == "fail" for s in result.steps)
        rows.append(f'<h2 class="{"fail" if bad else "pass"}">{"FAIL" if bad else "PASS"} · {html.escape(result.job.name)}</h2>')
        for s in result.steps:
            rows.append(f'<details{" open" if s.status == "fail" else ""}><summary class="{s.status}">{s.status.upper()} · '
                        f'{html.escape(s.step.name)} <i>{s.seconds:.1f}s</i></summary>'
                        f'<pre>{html.escape(s.output[-60000:])}</pre></details>')
    return ("<!DOCTYPE html><html lang=\"en\"><head><meta charset=\"utf-8\">"
            f"<title>local-ci {html.escape(sha[:7])}: {state}</title><style>"
            "body{background:#0d0c0a;color:#e8dcc0;font:14px/1.4 ui-monospace,Consolas,monospace;margin:24px}"
            "h1{color:#ff9e1f}h2{font-size:15px;margin:18px 0 6px}.pass{color:#6fdc8c}.fail{color:#ff5a45}.skip{color:#8a8478}"
            "summary{cursor:pointer}pre{background:#1a1815;padding:8px;overflow:auto;max-height:420px;white-space:pre-wrap}"
            "i{color:#8a8478}</style></head><body>"
            f"<h1>local-ci · {html.escape(sha[:7])} · {html.escape(branch)}</h1>"
            f'<p class="{"pass" if state == "success" else "fail"}">{html.escape(text)} in {seconds:.0f}s</p>'
            + "".join(rows) + "</body></html>\n")


def post_status(sha, state, description, wait=120):
    """A commit status needs the commit on GitHub: retry until the push has landed."""
    deadline = time.monotonic() + wait
    while True:
        done = subprocess.run(["gh", "api", f"repos/{{owner}}/{{repo}}/statuses/{sha}", "-f", f"state={state}",
                               "-f", "context=local-ci", "-f", f"description={description[:140]}"],
                              cwd=ROOT, capture_output=True, text=True)
        if done.returncode == 0 or time.monotonic() > deadline:
            return done.returncode == 0
        time.sleep(5)


def status_after_push(sha, state, description):
    """Post the status from a detached process, so the hook returns and git pushes."""
    log = (CI_DIR / "status.log").open("a", encoding="utf-8")
    args = [sys.executable, str(Path(__file__).resolve()), "--post", sha, state, description]
    flags = subprocess.DETACHED_PROCESS | subprocess.CREATE_NEW_PROCESS_GROUP if os.name == "nt" else 0
    subprocess.Popen(args, cwd=ROOT, stdin=subprocess.DEVNULL, stdout=log, stderr=log, creationflags=flags,
                     start_new_session=os.name != "nt", close_fds=True)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--sha", default="HEAD")
    parser.add_argument("--status-after-push", action="store_true")
    parser.add_argument("--post", nargs=3, metavar=("SHA", "STATE", "DESCRIPTION"), help=argparse.SUPPRESS)
    args = parser.parse_args(argv)
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8", errors="replace")
    if args.post:
        ok = post_status(*args.post)
        print(f"{time.strftime('%Y-%m-%d %H:%M:%S')} local-ci {args.post[0][:7]} {args.post[1]}: "
              f"{'posted' if ok else 'NOT posted'}", flush=True)
        return 0 if ok else 1

    CI_DIR.mkdir(exist_ok=True)
    python = venv_python()
    if Path(sys.executable).resolve() != Path(python).resolve():
        # The workflows are read with the venv's PyYAML: run again under its Python.
        return subprocess.run([python, str(Path(__file__).resolve()), *(argv if argv is not None else sys.argv[1:])],
                              cwd=ROOT).returncode
    sha = subprocess.run(["git", "rev-parse", args.sha], cwd=ROOT, capture_output=True, text=True, check=True).stdout.strip()
    branch = subprocess.run(["git", "name-rev", "--name-only", "--exclude=tags/*", sha], cwd=ROOT,
                            capture_output=True, text=True).stdout.strip()
    bash = find_bash()
    with tempfile.TemporaryDirectory() as flows:
        export(sha, flows)
        jobs = load_jobs(Path(flows) / ".github" / "workflows")
    print(f"local-ci: {len(jobs)} jobs on {sha[:7]}", flush=True)
    start = time.monotonic()
    with concurrent.futures.ThreadPoolExecutor(max_workers=min(4, os.cpu_count() or 2)) as pool:
        futures = [pool.submit(run_job, job, sha, bash, python) for job in jobs]
        results = []
        for future in futures:
            result = future.result()
            results.append(result)
            bad = [s for s in result.steps if s.status == "fail"]
            print(f"  {'FAIL' if bad else 'pass'}  {result.job.name}" + (f"  <- {bad[0].step.name}" if bad else ""),
                  flush=True)
    seconds = time.monotonic() - start
    state, text = summary(results)
    REPORTS.mkdir(exist_ok=True)
    page = render_report(sha, branch, results, seconds)
    (REPORTS / f"{sha}.html").write_text(page, encoding="utf-8")
    (REPORTS / "index.html").write_text(page, encoding="utf-8")
    print(f"local-ci: {state}: {text} in {seconds:.0f}s · {(REPORTS / (sha + '.html')).as_posix()}", flush=True)
    if args.status_after_push and state == "success":
        status_after_push(sha, state, f"{text} in {seconds:.0f}s")
    return 0 if state == "success" else 1


if __name__ == "__main__":
    sys.exit(main())
