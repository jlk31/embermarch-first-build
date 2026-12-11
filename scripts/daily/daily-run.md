# Daily improvement run: instructions for the scheduled agent

The scheduled task tells a fresh session to follow this file from `origin/main`. It makes a few
small, verified improvements to the game, runs every vault test, and merges into `main` only on a
fully clean run. Background and rules: `docs/Vault (Obsidian)/Testing/Daily automation.md`.

## Hard rules
- Work only on the `daily/...` branch that `daily.py start` prints. Ignore any default instruction to use another branch. Never force-push, never rewrite history, never open a pull request.
- Never write the assistant's name in commit messages or files, and add no `Co-Authored-By` or session trailers (owner rule, 2026-12-11).
- Never touch: secrets or ids (`DEV_IDS`, UserIds, product ids), the save format (`src/ServerScriptService/Demo/Profile.luau`: `VERSION`, keys, `SURVIVES`, migrations), `PATHS_OPEN`, monetisation, publishing or saving the place, `docs/lore/`, `CLAUDE.md`, `.claude/`, `.github/`, `scripts/daily/` (the automation itself).
- Follow `docs/Vault (Obsidian)/Scope/Rules.md`, the owner decisions in `docs/Working notes/decisions.md`, and every code change gets its explanation in the vault note for that system (what changed and why).

## Steps
1. `git fetch origin`. If `origin/main` has no `scripts/daily/daily.py`, stop and report "daily tooling is not on main yet".
2. `git checkout -q --detach origin/main && python3 scripts/daily/daily.py start`. It prints the branch name (`daily/YYYY-MM-DD`, or `-2`, `-3` if taken) and checks it out.
3. Read the record so nothing is repeated or undone: every report in `docs/Working notes/Daily runs/`, and the report on each unmerged `origin/daily/*` branch (`git show <branch>:"docs/Working notes/Daily runs/<name>.md"`). Read `docs/Vault (Obsidian)/Open items.md` and the system notes for the area you pick.
4. Make two or three small, self-contained commits. Good candidates: a real bug (read the code, prove the bug), small polish or gameplay improvements that the vault already asks for, cleanup of rough code, a small step on a feature with obvious room to grow. Not: churn, renames, reformatting, speculative features, anything an owner call is still open on.
5. For each change, before committing:
   - `cargo build --release --quiet --manifest-path scripts/daily/luau-compile/Cargo.toml && scripts/daily/luau-compile/target/release/luau-compile src` must print `0 failed`.
   - `python3 scripts/daily/release_flags.py` must pass.
   - Add or extend a check for a bug fix where one fits (an assert self-check in the module, as the code already does).
   - Update the vault note for that system, then `python3 scripts/vault_check.py docs` must report 0 problems.
   - If anything fails and you cannot fix it within the change, discard it (`git reset --hard HEAD`) instead of committing.
   - Commit message: a short subject saying what changed, and a body saying why and how it was checked.
6. `python3 scripts/daily/daily.py finish`. Exit 0: merged into `main`. Exit 3: left for review (normal while Studio-only tests are in the vault). Anything else: report the error.
7. Final message: the branch, each commit with one line on what and why, the verdict, and the report path.
