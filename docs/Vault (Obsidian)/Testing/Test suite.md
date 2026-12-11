---
tags: [testing, automation]
aliases: [Tests, Vault tests, Playtests]
---
# Test suite

Every test the project relies on, written so a machine can run it. The daily run ([[Daily automation]]) reads this vault fresh each time and runs every `vault-test` block it finds, in any note. To add a test, add a block; nothing else needs changing.

## How a test is written
A test is a fenced code block whose language is `vault-test`, with one `key: value` per line:

- `name`: what the test proves, in a few words.
- `kind`: `command` (runs on a Linux machine in the repo root) or `studio` (needs Roblox Studio driven through Studio MCP on the owner's computer).
- `run`: the shell command, for `command` tests. Exit code 0 means pass.
- `timeout`: seconds before the test is killed and counted as failed (default 600).
- `how`: for `studio` tests, where the steps are written down.

Example (shown as plain text so the runner does not pick it up):

```text
name: Game scripts compile
kind: command
run: <shell command>
timeout: 900
```

## How results count
Only a fully clean run counts as passing. A test that fails, errors, times out or cannot run here is a failure. A `studio` test can never run in automation: the cloud has no Roblox Studio, and reaching the owner's computer needs a person to approve it each time. So while any `studio` test is listed, a daily run never merges on its own; it waits for someone to run the Studio tests by hand and merge. Finding no tests at all, or no vault, also counts as a failure.

## Why it works this way
- **Tests live in the vault, not the code.** The vault is where the team already writes down how things are checked ([[pvp_test_harness]] is the main one). Keeping the machine-readable version next to the prose stops the two drifting apart.
- **Strict counting.** The owner asked that only a fully clean run merges into `main`. Treating "could not run" as a pass would let untested work through.
- **Offline compile check.** Studio's check is "every script compiles". The closest thing off Studio is compiling each file with the real Luau compiler (`scripts/daily/luau-compile`, built on the mlua crate, which vendors Luau). It catches syntax errors but does not run the game or check types. A formatter (StyLua) was tried first and rejected: it crashed on Luau's `//` operator.
- **Alternatives considered:** Roblox Open Cloud Luau Execution can run code in a real server, but it runs the published place, so testing a branch would mean publishing it, which the rules forbid. A GitHub runner has no Studio either.

## Tests that run in automation

```vault-test
name: Game scripts compile (offline Luau compiler)
kind: command
run: cargo build --release --quiet --manifest-path scripts/daily/luau-compile/Cargo.toml && scripts/daily/luau-compile/target/release/luau-compile src
timeout: 900
```

```vault-test
name: Release flags (source part of the cleanup gate)
kind: command
run: python3 scripts/daily/release_flags.py
timeout: 60
```

```vault-test
name: Vault checker unit tests
kind: command
run: python3 -m unittest scripts/test_vault_check.py
timeout: 120
```

```vault-test
name: Vault links and format
kind: command
run: python3 scripts/vault_check.py docs
timeout: 120
```

```vault-test
name: Daily automation unit tests
kind: command
run: python3 -m unittest discover -s scripts/daily -p "test_*.py"
timeout: 300
```

## Tests that need Roblox Studio
These are the project's real playtests. They are listed so the daily run reports them every time instead of quietly skipping them.

```vault-test
name: Two-player PvP playtest
kind: studio
how: [[pvp_test_harness]], StudioTestService two-player test. Expected exact numbers: hp 72.40, posture 60.72, hp 61.80, guard broken, posture 35.00, hp 51.20.
```

```vault-test
name: Cleanup gate in the place (runtime attributes)
kind: studio
how: [[pvp_test_harness]], CLEANUP GATE: MPRESULT nil, AgentQuick nil, TEMPTEST 0, CombatLogTest, Monetise and DevGateTest nil, only the Edit studio left.
```

```vault-test
name: Studio compile and self-checks (every script loads)
kind: studio
how: [[UNFINISHED]] lead checks ("N scripts, 0 fails"): load every script in Studio so module self-check asserts run.
```

## Status
- Written 2026-12-11 with the daily automation. The `command` tests pass on the code as of that date.
- The three `studio` tests have not been automated and cannot be from the cloud (see "How results count").

## Open questions
- Should `studio` tests stay in the merge gate? While they are, no daily run merges by itself. The alternative is a human-recorded result per commit, which does not exist yet.

See also: [[Daily automation]], [[Decisions log]], [[Open items]].
