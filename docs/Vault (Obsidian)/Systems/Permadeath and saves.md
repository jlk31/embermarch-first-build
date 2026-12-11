---
tags: [system, progression, saves]
aliases: [Permadeath, Stained, Save wipe, Saves]
---
# Permadeath and saves

## What it is
Permadeath is a server-wide rule, on by default. The first counted death stains your life; a second counted death wipes your save back to zero. Each player has one versioned save record, which the server locks so that two servers cannot write it at once. The bloodline and the look of the current life survive a wipe.

## Controls
| Key | Action |
|---|---|
| M, then Reset character | Wipes your character and loadout and sends you to the Hall. Press once, then confirm with Yes, reset. Refused in the Hall, while downed, while hurt, and more than once a minute. Settings are kept. Progress, the stain and the bloodline are kept (code differs from the docs; see [[Customisation hall]]). |
| Dev panel ([[Dev panel]]), SELF tab: Permadeath | Turns the rule on or off for the whole server. Studio or the owner only. |
| Dev panel, SELF tab: Give Stained Banner or Clear Stained Banner | Sets or clears the stain on yourself. Studio or the owner only. |

## How it works (high level)
- **What counts.** A death is a body that is killed, finished, or bleeds out while downed. Downed and revived is not a death ([[Downed and backstab]]). Deaths inside a Wall trial, a Wall visit or tour (`Walls.inside`), or the Hall do not count. Each body counts once. Nothing counts during shutdown. (`src/ServerScriptService/Demo/DemoServer.server.luau`, `onDeath`.)
- **Combat logging.** Leaving while downed, or within `PLAYER.combatLog` (20 s) of a blow, counts as a death. A blow sets the `BlowAt` attribute when a foe's, a missile's or a player's blow lands. (`src/ServerScriptService/Demo/Combat.luau`, `src/ReplicatedStorage/Demo/DemoConfig.luau`.) In Studio a leave counts only when `ReplicatedStorage.Demo` has `CombatLogTest` set, because stopping a Studio test fires the leave before shutdown and would wipe the tester's save. Live servers always count. (`src/ServerScriptService/Demo/DemoServer.server.luau`, PlayerRemoving.)
- **Stained.** The first counted death sets the stain. It is shown only on the dying player's own health banner, and the server does not send it to anyone else. Scars sleep while you are Stained ([[Progression and Walls]]).
- **Second death.** A counted death while Stained ends the life. `Profile.wipe` runs, then you respawn in the Hall after `PLAYER.respawnDelay` (4 s) plus 3 s. (`src/ServerScriptService/Demo/DemoServer.server.luau`, `src/ServerScriptService/Demo/Profile.luau`.)
- **Clearing the stain.** The first pass of a Wall not yet passed this life clears it. (`src/ServerScriptService/Demo/Progress.luau`, `cleanse`.)
- **What a wipe keeps.** `Profile.SURVIVES` keeps `line` (what this life wears) and `bl` (the account-bound bloodline: Seeds, pity, Shards and the Seedbed, see [[Races and rolls]]). Settings are kept too. Progress, arts, slots, `made` (so you go back to the Hall) and the death state reset. Grafts are cleared. The generation goes up by one. Rebirth Seeds are granted at most once every 7 days, and only for a life that chose a path ([[Paths]]). (`src/ServerScriptService/Demo/Profile.luau`.)
- **Save format.** One versioned DataStore record per player, `Profile.VERSION = 5`. On load the save is sanitised: unknown keys are dropped, numbers are capped, and illegal trait sets are refunded as Shards. A failed load kicks the player with a message and never writes. In Studio it runs memory-only.
- **Newer saves.** A save written by a newer version loads memory-only, so it is never downgraded.
- **Session lock.** A second server takes over a lock only after 600 s (`STALE`) with no refresh. While another server holds the lock, a write stops and the save stays memory-only. [[Server Authority]] covers the wider rule.
- **Writes.** A changed save is written at most once per 6 s (`THROTTLE`), at least every 120 s (`BEAT`), and always on leave. Path choice, spins, purchases, entering the Hall and Reset are written at once. (`src/ServerScriptService/Demo/Profile.luau`.)

## Why
- The owner wants a permadeath roguelike: "Pvp always on, as this is a perma death rogue like game." And: "perma death means starting from zero after dying twice." (2026-12-02, [[decisions]]; see [[PvP]].)
- The first-death state is named Stained. The owner: "Being Stained is your last life." (2026-12-02, [[decisions]].)
- The owner decided that you clear the stain by breaking through your next Wall. This replaced the earlier default that the Stained Banner never clears by itself. (2026-12-02, [[decisions]].)
- The owner decided the stain is UI only: "only the player who died sees it" and "The server must not send the stain to other players". The physical world banner and the nameplate mark were removed. (2026-12-02, [[decisions]].)
- Scars sleep while Stained. The owner left this default to the lead, and it was kept. (2026-12-02, [[decisions]].)
- Rolls survive the wipe, as the race and roll plan requires ([[Races and rolls]]).
- Trade-off: about 70 h per life, with a wipe on the second death, may be too harsh. The owner left this to test in P7 ([[Open items]]).

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Built. Permadeath was saved as v120, and the Stained clear and Wall fixes as v175 (2026-12-02/03). Not published.
- Where the docs disagree with the code: `README.md` gives a 4 s respawn, but the code adds 3 s after a wipe. The README "Saves" section does not say that settings survive the wipe.

## Open questions
- Is about 70 h per life too harsh, with a wipe on the second death? (Raised in `docs/Working notes/UNFINISHED.md`, Open owner calls.)
- The death texts say "You begin from nothing.", but spins stay. Which is right? (`docs/Working notes/UNFINISHED.md`, PS2.)
- Do Eye and Wall Seeds repeat every life? `docs/Working notes/decisions.md` lists this as a gap, with the default "pay once per account". The README says they are given once per account. Not checked in code. (`docs/Working notes/decisions.md`, 2026-12-02.)

See also: [[Progression and Walls]], [[Paths]], [[Races and rolls]], [[Customisation hall]], [[Downed and backstab]], [[PvP]], [[Dev panel]], [[NPC AI]], [[Server Authority]], [[Decisions log]], [[Glossary]], [[Open items]].
