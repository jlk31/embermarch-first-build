#!/usr/bin/env python3
"""Run every test the vault declares. A test is a fenced block in any note under the vault root:

    ```vault-test
    name: Vault links and format
    kind: command            # command (run here) or studio (needs Roblox Studio + Studio MCP)
    run: python3 scripts/vault_check.py docs
    timeout: 300             # seconds, optional (default 600)
    how: [[pvp_test_harness]]   # studio tests: where the steps live
    ```

The vault is read fresh on every run, so adding a block is all it takes to add a test.
Only a fully clean run passes: a failure, error, timeout, a test that cannot run here
(every studio test, in automation), an unparsable block, or finding no tests at all is a fail.

Usage: vault_tests.py [--vault docs] [--repo .] [--json out.json] [--markdown out.md]
Exit 0 only when every test passed and at least one ran.
"""
import argparse, glob, json, os, re, signal, subprocess, sys, time

BLOCK = re.compile(r"^```vault-test[ \t]*\n(.*?)^```[ \t]*$", re.M | re.S)
KINDS = {"command", "studio"}


def discover(vault):
    tests = []
    for path in sorted(glob.glob(os.path.join(vault, "**", "*.md"), recursive=True)):
        with open(path, encoding="utf-8", errors="replace") as f:
            text = f.read()
        for m in BLOCK.finditer(text):
            spec = {"file": os.path.relpath(path, vault), "line": text[: m.start()].count("\n") + 1}
            for line in m.group(1).splitlines():
                key, sep, value = line.partition(":")
                if sep and key.strip() and not key.strip().startswith("#"):
                    spec[key.strip().lower()] = re.sub(r"\s+#.*$", "", value).strip()
            tests.append(spec)
    return tests


def run_one(spec, repo):
    name = spec.get("name") or f"{spec['file']}:{spec['line']}"
    base = {"name": name, "where": f"{spec['file']}:{spec['line']}", "kind": spec.get("kind", "")}
    if spec.get("kind") not in KINDS or not spec.get("name") or (spec.get("kind") == "command" and not spec.get("run")):
        return {**base, "status": "error", "detail": "bad test block: needs name, kind (command|studio) and, for command, run"}
    if spec["kind"] == "studio":
        return {**base, "status": "cannot-run",
                "detail": f"needs Roblox Studio with Studio MCP on the owner's computer; not reachable from automation. Steps: {spec.get('how', 'not given')}"}
    try:
        timeout = float(spec.get("timeout", 600))
    except ValueError:
        return {**base, "status": "error", "detail": f"bad timeout {spec.get('timeout')!r}"}
    start = time.monotonic()
    proc = subprocess.Popen(spec["run"], shell=True, cwd=repo, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, start_new_session=True)
    try:
        out, _ = proc.communicate(timeout=timeout)
        status = "pass" if proc.returncode == 0 else "fail"
        detail = f"exit {proc.returncode}"
    except subprocess.TimeoutExpired:
        os.killpg(proc.pid, signal.SIGKILL)  # the whole group: a hung child must not outlive the run
        out, _ = proc.communicate()
        status, detail = "timeout", f"killed after {timeout:g} s"
    return {**base, "status": status, "detail": detail, "seconds": round(time.monotonic() - start, 1),
            "command": spec["run"], "output": "\n".join((out or "").splitlines()[-40:])}


def run(vault, repo):
    if not os.path.isdir(vault):
        return {"ok": False, "reason": f"vault not found at {vault}", "results": []}
    tests = discover(vault)
    if not tests:
        return {"ok": False, "reason": f"no vault-test blocks found under {vault}", "results": []}
    results = [run_one(t, repo) for t in tests]
    bad = [r for r in results if r["status"] != "pass"]
    return {"ok": not bad, "reason": "all tests passed" if not bad else f"{len(bad)} of {len(results)} tests did not pass",
            "results": results}


def markdown(report):
    lines = [f"**Verdict:** {'PASS' if report['ok'] else 'FAIL'} ({report['reason']})", ""]
    if report["results"]:
        lines += ["| Test | Kind | Result | Detail |", "|---|---|---|---|"]
        lines += [f"| {r['name']} | {r['kind']} | {r['status']} | {r['detail'].replace('|', '/')} |" for r in report["results"]]
    for r in report["results"]:
        if r["status"] in ("fail", "timeout", "error") and r.get("output"):
            lines += ["", f"### {r['name']} ({r['status']})", f"Defined at `{r['where']}`. Command: `{r.get('command', '')}`", "", "```", r["output"], "```"]
    return "\n".join(lines) + "\n"


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--vault", default="docs")
    ap.add_argument("--repo", default=".")
    ap.add_argument("--json")
    ap.add_argument("--markdown")
    a = ap.parse_args(argv)
    report = run(a.vault, a.repo)
    md = markdown(report)
    if a.json:
        with open(a.json, "w") as f:
            json.dump(report, f, indent=1)
    if a.markdown:
        with open(a.markdown, "w") as f:
            f.write(md)
    print(md)
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
