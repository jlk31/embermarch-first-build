#!/usr/bin/env python3
"""The source-level part of the vault's cleanup gate (Working notes/pvp_test_harness.md, CLEANUP
GATE): flags that must hold before any save. The runtime part (MPRESULT, AgentQuick, TEMPTEST and
the test attributes on the place) lives in the Studio place, not the repo, so only Studio checks it.
Exit 0 when every check holds.
"""
import re, sys

CONFIG = "src/ReplicatedStorage/Demo/DemoConfig.luau"


def checks(text):
    paths = re.search(r"^DemoConfig\.PATHS_OPEN\s*=\s*\{([^}]*)\}", text, re.M)
    devs = re.search(r"^DemoConfig\.DEV_IDS\s*=\s*\{([^}]*)\}", text, re.M)
    gate = re.search(r"function DemoConfig\.agentQuick\(.*?\n(.*?)\nend", text, re.S)
    return [
        ("PATHS_OPEN keeps the magic altar shut (magic = false)",
         bool(paths and re.search(r"\bmagic\s*=\s*false\b", paths.group(1)))),
        ("DEV_IDS holds only the owner (exactly one id)",
         bool(devs and len([x for x in devs.group(1).split(",") if x.strip()]) == 1)),
        ("AgentQuick only works in Studio for test players (IsStudio and UserId < 0)",
         bool(gate and "IsStudio()" in gate.group(1) and re.search(r"UserId\s*<\s*0", gate.group(1)))),
    ]


def main(path=CONFIG):
    with open(path, encoding="utf-8") as f:
        results = checks(f.read())
    for name, ok in results:
        print(("ok   " if ok else "FAIL ") + name)
    return 0 if all(ok for _, ok in results) else 1


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
