#!/usr/bin/env python3
"""Daily improvement run (Jobs 2 and 3): branch handling, vault tests and the merge rule.

  daily.py start   -> fetch, claim daily/YYYY-MM-DD (or -2, -3 ... if taken) from the remote's
                      default branch, push it at once so an overlapping run picks another name.
  (the agent makes its small, verified commits on that branch)
  daily.py finish  -> run every vault test, write docs/Working notes/Daily runs/<name>.md with the
                      results and the run's commits, commit + push it, then merge into the default
                      branch ONLY if every test passed and the merge is clean. Otherwise the branch
                      stays for review and the report says why. Never forces anything.

Options: --remote origin --base <default> --date YYYY-MM-DD --vault docs
"""
import argparse, datetime, os, re, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True  # a run must leave the working tree clean
sys.path.insert(0, HERE)
import vault_tests  # noqa: E402

REPORT_DIR = os.path.join("docs", "Working notes", "Daily runs")
IDENT = ["-c", "user.name=Embermarch daily run", "-c", "user.email=daily-run@users.noreply.github.com"]


def git(*args, check=True, cwd=None):
    r = subprocess.run(["git", *args], text=True, capture_output=True, cwd=cwd)
    if check and r.returncode:
        raise SystemExit(f"git {' '.join(args)} failed: {r.stderr.strip()}")
    return r


def default_branch(remote):
    r = git("symbolic-ref", "--short", f"refs/remotes/{remote}/HEAD", check=False)
    if r.returncode == 0:
        return r.stdout.strip().split("/", 1)[1]
    line = [l for l in git("remote", "show", remote).stdout.splitlines() if "HEAD branch" in l]
    return line[0].split(":")[1].strip()


def start(a):
    git("fetch", "--prune", "--quiet", a.remote)
    base = a.base or default_branch(a.remote)
    if git("status", "--porcelain").stdout.strip():
        raise SystemExit("working tree not clean; refusing to start")
    for n in range(1, 50):
        name = f"daily/{a.date}" + ("" if n == 1 else f"-{n}")
        if git("rev-parse", "-q", "--verify", f"refs/remotes/{a.remote}/{name}", check=False).returncode == 0:
            continue
        # Lease on absence: if another run claimed the name since our fetch, this push fails.
        r = git("push", "--quiet", f"--force-with-lease=refs/heads/{name}:", a.remote, f"{a.remote}/{base}:refs/heads/{name}", check=False)
        if r.returncode:
            continue
        git("fetch", "--quiet", a.remote, name)
        git("checkout", "-q", "-B", name, "--track", f"{a.remote}/{name}")
        print(name)
        return 0
    raise SystemExit("could not claim a daily branch name")


def finish(a):
    branch = git("rev-parse", "--abbrev-ref", "HEAD").stdout.strip()
    if not branch.startswith("daily/"):
        raise SystemExit(f"not on a daily/ branch ({branch})")
    if git("status", "--porcelain").stdout.strip():
        raise SystemExit("uncommitted changes: commit or discard them before finish")
    git("fetch", "--quiet", a.remote)
    base = a.base or default_branch(a.remote)
    commits = git("log", "--format=- %h %s", f"{a.remote}/{base}..HEAD").stdout.strip() or "- (no improvement commits this run)"

    report = vault_tests.run(a.vault, ".")
    ok = report["ok"]
    if ok:
        tree = git("merge-tree", "--write-tree", "--name-only", f"{a.remote}/{base}", "HEAD", check=False)
        if tree.returncode:
            files = ", ".join(tree.stdout.split()[1:]) or "unknown files"
            outcome = f"Not merged: tests passed, but merging into `{base}` conflicts ({files}). Left for review."
            ok = False
        else:
            outcome = f"Merged into `{base}`: every test passed and the merge was clean."
    else:
        outcome = f"Not merged: {report['reason']}. Left for review on `{branch}`."

    os.makedirs(REPORT_DIR, exist_ok=True)
    path = os.path.join(REPORT_DIR, branch.replace("/", "-") + ".md")
    with open(path, "w", encoding="utf-8") as f:
        f.write(f"# {branch}\n\nBase: `{base}` at {git('rev-parse', '--short', f'{a.remote}/{base}').stdout.strip()}.\n\n"
                f"## Outcome\n{outcome}\n\n## Commits\n{commits}\n\n## Tests\n{vault_tests.markdown(report)}")
    failed = [r["name"] for r in report["results"] if r["status"] != "pass"]
    subject = f"Daily run {branch}: " + (f"all {len(report['results'])} tests passed" if report["ok"]
                                         else f"not merged, {report['reason']}")
    body = "\n".join(f"- {n}" for n in failed)
    git("add", path)
    git(*IDENT, "commit", "-q", "-m", subject + ("\n\nDid not pass:\n" + body if body else ""))
    r = git("push", "--quiet", a.remote, f"HEAD:refs/heads/{branch}", check=False)
    if r.returncode:
        raise SystemExit(f"push of {branch} failed (not forced): {r.stderr.strip()}")

    if ok:
        with tempfile.TemporaryDirectory() as wt:
            git("worktree", "add", "-q", "--detach", wt, f"{a.remote}/{base}")
            try:
                m = git(*IDENT, "merge", "-q", "--no-ff", "-m", f"Merge {branch}: daily run, all vault tests passed", branch, cwd=wt, check=False)
                p = m.returncode == 0 and git("push", "--quiet", a.remote, f"HEAD:refs/heads/{base}", cwd=wt, check=False)
                if not p or p.returncode:
                    detail = m.stderr.strip() if m.returncode else p.stderr.strip()
                    git("merge", "--abort", cwd=wt, check=False)
                    note = f"Not merged after all: {detail or 'merge failed'} (`{base}` likely moved). Left for review."
                    with open(path, "a", encoding="utf-8") as f:
                        f.write(f"\n## Merge attempt\n{note}\n")
                    git("add", path)
                    git(*IDENT, "commit", "-q", "-m", f"Daily run {branch}: merge into {base} failed, left for review")
                    git("push", "--quiet", a.remote, f"HEAD:refs/heads/{branch}", check=False)
                    outcome, ok = note, False
            finally:
                git("worktree", "remove", "--force", wt, check=False)
    print(outcome)
    print(f"Report: {path}")
    return 0 if ok else 3  # 3 = left for review (not an error)


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("step", choices=["start", "finish"])
    ap.add_argument("--remote", default="origin")
    ap.add_argument("--base")
    ap.add_argument("--date", default=datetime.date.today().isoformat())
    ap.add_argument("--vault", default="docs")
    a = ap.parse_args(argv)
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", a.date):
        raise SystemExit("--date must be YYYY-MM-DD")
    return start(a) if a.step == "start" else finish(a)


if __name__ == "__main__":
    sys.exit(main())
