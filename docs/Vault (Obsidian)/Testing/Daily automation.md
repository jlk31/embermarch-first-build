---
tags: [testing, automation]
aliases: [Daily run, Daily task, Branch cleanup]
---
# Daily automation

Two scheduled jobs keep the repository tidy and move the game forward a little every day.

## The jobs
| Job | Runs | Where it lives | What it does |
|---|---|---|---|
| Branch cleanup | 03:17 UTC daily | GitHub Actions: `.github/workflows/daily-branch-cleanup.yml`, script `scripts/daily/branch_cleanup.py` | Renames branches to a clean form and removes the assistant's name from the commits each branch adds. |
| Improvement run | 04:41 UTC daily | A scheduled Claude Code task (cloud), following `scripts/daily/daily-run.md` | Makes two or three small verified improvements on a dated branch, runs every [[Test suite]] test, merges into `main` only on a fully clean run. |

## Branch cleanup rules
- **New names.** The word is removed in any letter case, the rest is lowercased into kebab-case, separators are tidied, and a name without a prefix gets `misc/`. Example: a branch named `lore/story-bible-in-<the name>-md` becomes `lore/story-bible-in-md`.
- **Collisions.** If two branches would get the same name, later ones (in sorted order) get `-2`, `-3`. Pushes use a lease that requires the new name to be free, so nothing is overwritten.
- **History.** For each branch, only the commits it adds over `main` are rewritten: attribution trailers and session links are dropped, and the name in prose becomes "the assistant". File names and paths that Claude Code needs (`CLAUDE.md`, `.claude/`), model ids, URLs, game code, scripts and the story bible are never changed (owner choice "prose only", 2026-12-11). Authors are kept.
- **Safety.** Before a branch changes, a tag `backup/<date>/<old name>` points at its old commit. Pushes use `--force-with-lease`. `main`, protected branches and branches with an open pull request are skipped and logged. `main` itself still names the assistant in old commits; it is flagged in each log, not rewritten.
- **Idempotent.** A second run finds nothing to change.
- **Log.** Each run writes Renamed, Rewritten, Skipped and Flagged lists to the Actions run summary.

## Improvement run rules
- **Branch names.** `daily/YYYY-MM-DD`. If that name exists (an earlier run, or two runs overlapping), the run takes `-2`, `-3`. A name is claimed by pushing it at once, with a lease that fails if another run got there first.
- **Merge rule.** Every `vault-test` block in the vault runs (see [[Test suite]]). Only when all pass, and the branch merges into `main` without conflicts, is it merged (a merge commit, never forced). If `main` moved during the run and the push is refused, the branch is left for review.
- **When it does not merge.** The branch stays. Its last commit says which tests did not pass, and `docs/Working notes/Daily runs/<branch>.md` has the results table, each failure's output and the run's commits.
- **Record.** Those reports (on `main` once merged, on the branch otherwise) are the changelog. Each run reads them first so it does not repeat or undo earlier work.

## Why it is built this way
- **Why two systems.** Cloud sessions here may create branches but GitHub refuses them branch deletes and history rewrites (HTTP 403, seen 2026-12-10), so the cleanup runs in GitHub Actions with the repository's own token. The improvement work needs judgment, which only an agent session can give, so it runs as a scheduled Claude Code task. A plain cron job was ruled out: cloud containers are thrown away between sessions.
- **Why the improvement run rarely merges today.** The vault's real playtests need Roblox Studio on the owner's computer, which automation cannot reach. They count as failures by the owner's rule, so for now each daily branch waits for a person to playtest and merge.
- **Why stdlib Python.** Nothing to install except git-filter-repo (the cleanup) and a Rust toolchain (the compile check), both available in the cloud image and on GitHub runners.

## How to change or pause
- **Cleanup timing:** edit the `cron` line in the workflow (UTC). **Pause:** GitHub, Actions, "Daily branch cleanup", Disable workflow. **Run now:** "Run workflow", with dry run if wanted.
- **Improvement run timing or pause:** the scheduled task "Embermarch daily improvement run" in Claude Code (claude.ai/code, scheduled tasks): change its schedule, or turn it off. Its steps are `scripts/daily/daily-run.md`; edit that file to change what it does.

## Status
- Written 2026-12-11. Both jobs need `scripts/daily/` and the workflow on `main` before their schedules do anything; until then the improvement run stops at its first step.

## Open questions
- Should Studio playtests block the automatic merge? See [[Test suite]].

See also: [[Test suite]], [[Rules]], [[Decisions log]].
