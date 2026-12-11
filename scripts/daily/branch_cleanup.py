#!/usr/bin/env python3
"""Daily branch cleanup (Job 1). Renames every remote branch to a claude-free, normalised name
and rewrites the assistant's name out of the commits each branch adds over the default branch.

Safety: works in a throwaway mirror clone; tags every changed branch as backup/<date>/<old name>
first; pushes with --force-with-lease only; never rewrites the default branch, protected
branches or branches with an open pull request (those are logged as skipped). Idempotent: a
second run finds nothing left to change.

Usage: branch_cleanup.py [--remote URL_OR_PATH] [--github-repo owner/name] [--log FILE] [--dry-run]
Needs git-filter-repo (pip install git-filter-repo). GH_TOKEN enables the PR/protection checks.
"""
import argparse, datetime, json, os, re, subprocess, sys, tempfile, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True  # a run must leave the working tree clean
sys.path.insert(0, HERE)
import scrub  # noqa: E402

PROTECTED = re.compile(r"^(main|master|develop|release/.*|production|staging)$")


def git(*args, cwd, check=True):
    r = subprocess.run(["git", *args], cwd=cwd, text=True, capture_output=True)
    if check and r.returncode:
        raise RuntimeError(f"git {' '.join(args)}: {r.stderr.strip()}")
    return r


def github(path, repo):
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if not (token and repo):
        return None
    req = urllib.request.Request(f"https://api.github.com/repos/{repo}/{path}",
                                 headers={"Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def scan(repo, base, sha):
    """True when a commit message in base..sha, or a rewritable .md file it touches, names the assistant."""
    msgs = git("log", "--format=%B%x00", f"{base}..{sha}", cwd=repo).stdout
    if any(scrub.clean_message(m.strip("\n") + "\n") != m.strip("\n") + "\n" for m in msgs.split("\x00") if m.strip()):
        return True
    files = git("log", "--format=", "--name-only", f"{base}..{sha}", cwd=repo).stdout.split()
    for f in sorted(set(files)):
        if scrub.rewritable(f):
            r = git("show", f"{sha}:{f}", cwd=repo, check=False)
            if r.returncode == 0 and scrub.leftover(r.stdout):
                return True
    return False


FILTER_MSG = "import scrub, json, os\nm = json.loads(os.environ['SCRUB_MAP'])\nreturn scrub.clean_message(message.decode('utf-8', 'replace'), m).encode()"
FILTER_FILE = """import scrub, json, os
m = json.loads(os.environ['SCRUB_MAP'])
path = filename.decode('utf-8', 'replace')
if scrub.rewritable(path):
    raw = value.get_contents_by_identifier(blob_id)
    try:
        text = raw.decode('utf-8')
    except UnicodeDecodeError:
        return (filename, mode, blob_id)
    new = scrub.clean_text(text, m)
    if new != text:
        blob_id = value.insert_file_with_contents(new.encode('utf-8'))
return (filename, mode, blob_id)"""


def rewrite(repo, base, sha, branch_map, tmpref):
    git("update-ref", tmpref, sha, cwd=repo)
    env = dict(os.environ, PYTHONPATH=HERE, SCRUB_MAP=json.dumps(branch_map))
    r = subprocess.run(["git", "filter-repo", "--force", "--quiet", "--refs", f"{base}..{tmpref}",
                        "--message-callback", FILTER_MSG, "--file-info-callback", FILTER_FILE],
                       cwd=repo, env=env, text=True, capture_output=True)
    if r.returncode:
        raise RuntimeError("filter-repo: " + r.stderr.strip()[-500:])
    return git("rev-parse", tmpref, cwd=repo).stdout.strip()


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--remote", default=None, help="remote URL or path (default: origin of the current repo)")
    ap.add_argument("--github-repo", default=os.environ.get("GITHUB_REPOSITORY"))
    ap.add_argument("--log", default=None)
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--date", default=datetime.date.today().isoformat())
    a = ap.parse_args(argv)
    remote = a.remote or git("remote", "get-url", "origin", cwd=".").stdout.strip()
    log = [f"# Branch cleanup {a.date}", ""]
    renamed, rewritten, skipped, flagged = [], [], [], []

    with tempfile.TemporaryDirectory() as tmp:
        repo = os.path.join(tmp, "mirror.git")
        git("clone", "--mirror", "--quiet", remote, repo, cwd=tmp)
        heads = dict(l.split()[::-1] for l in git("for-each-ref", "--format=%(objectname) %(refname:strip=2)", "refs/heads", cwd=repo).stdout.splitlines())
        default = git("symbolic-ref", "--short", "HEAD", cwd=repo).stdout.strip()

        keep, why = {default}, {default: "default branch: never rewritten automatically"}
        for b in heads:
            if PROTECTED.match(b):
                keep.add(b); why.setdefault(b, "protected name pattern")
        try:
            for p in github("branches?protected=true&per_page=100", a.github_repo) or []:
                keep.add(p["name"]); why[p["name"]] = "protected on GitHub"
            prs = github("pulls?state=open&per_page=100", a.github_repo)
            for p in prs or []:
                if p["head"]["repo"] and p["head"]["repo"]["full_name"] == a.github_repo:
                    keep.add(p["head"]["ref"]); why[p["head"]["ref"]] = f"open PR #{p['number']} uses it"
            if prs is None:
                log.append("- Note: no GitHub token, so open PRs and branch protection were not checked.")
        except Exception as e:  # never guess: without the check, touch nothing that could be shared
            log.append(f"- GitHub check failed ({e}); stopping without changes.")
            return finish(log, a.log, 1)

        n = git("rev-list", "--count", "-i", "--grep=claude", default, cwd=repo).stdout.strip()
        if n != "0":
            flagged.append(f"`{default}` has {n} commit message(s) naming the assistant; not rewritten (default branch, needs the owner).")

        plan = scrub.plan_names([b for b in heads if b not in keep], keep)
        branch_map = {b: new for b, new in plan.items() if new != b}
        for i, old in enumerate(sorted(plan)):
            sha, new = heads[old], plan[old]
            new_sha = rewrite(repo, default, sha, branch_map, f"refs/scrub/{i}") if scan(repo, default, sha) else sha
            if new == old and new_sha == sha:
                continue
            tag = f"backup/{a.date}/{old}"
            existing = git("rev-parse", "-q", "--verify", f"refs/tags/{tag}", cwd=repo, check=False).stdout.strip()
            if existing and existing != sha:
                tag += f"-{sha[:7]}"
            if not a.dry_run:
                git("tag", "-f", tag, sha, cwd=repo)
                git("push", "--quiet", remote, f"refs/tags/{tag}", cwd=repo)
                lease = f"--force-with-lease=refs/heads/{new}:" + ("" if new != old else sha)
                git("push", "--quiet", lease, remote, f"+{new_sha}:refs/heads/{new}", cwd=repo)
                if new != old:
                    git("push", "--quiet", f"--force-with-lease=refs/heads/{old}:{sha}", remote, f":refs/heads/{old}", cwd=repo)
            if new != old:
                renamed.append(f"`{old}` → `{new}` ({sha[:7]} → {new_sha[:7]}), backup tag `{tag}`")
            if new_sha != sha:
                rewritten.append(f"`{new}`: {git('rev-list', '--count', f'{default}..{sha}', cwd=repo).stdout.strip()} commit(s) over `{default}` rewritten ({sha[:7]} → {new_sha[:7]}), backup tag `{tag}`")
        skipped += [f"`{b}`: {why[b]}" for b in sorted(keep) if b in heads]

    for title, items in (("Renamed", renamed), ("Rewritten", rewritten), ("Skipped", skipped), ("Flagged for the owner", flagged)):
        log += [f"## {title}", *(f"- {x}" for x in items or ["none"]), ""]
    if renamed:
        log += ["Local clones: `git fetch --prune`, then for each rename `git branch -m OLD NEW && git branch -u origin/NEW NEW`.", ""]
    if a.dry_run:
        log.insert(1, "(dry run: nothing pushed)")
    return finish(log, a.log, 0)


def finish(log, path, code):
    text = "\n".join(log) + "\n"
    print(text)
    if path:
        with open(path, "a", encoding="utf-8") as f:
            f.write(text)
    return code


if __name__ == "__main__":
    sys.exit(main())
