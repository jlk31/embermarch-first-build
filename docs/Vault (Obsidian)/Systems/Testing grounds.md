---
tags: [system, place]
aliases: [TestingGrounds, Arena, Spawn pads]
---
# Testing grounds

## What it is
The arena in emb: spawn pads, the meditation brazier, and the Gallery models standing as props. Made characters spawn and respawn here.

> [!warning] Superseded (2026-12-02)
> Was: "The only place in emb." and "Everyone spawns here and respawns here." Now: a character not made yet wakes first in the [[Customisation hall]]. Once it is made, it spawns and respawns on these grounds. See [[Decisions log]].

## Controls
| Key | Action |
|---|---|
| E at a spawn pad | Spawn that enemy kind, dummy or ally role, or clear what the pads made. Open pads are for everyone; the rest are for developers and Studio |
| M | Menu. It has one entry, Reset character, which sends you back to the hall |

## How it works (high level)
> [!warning] Superseded (2026-12-02)
> Was: "There is no menu, no world and no teleport anywhere." Now: there is a menu (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Menu.luau`) with Reset character. There is still no world or teleport. See [[Decisions log]].

- **Spawning.** A made character spawns at the testing-grounds `SpawnLocation`. A character not made yet (a fresh save, or after a Reset or a permadeath wipe) wakes on the dais in the [[Customisation hall]] (`workspace.Hall`, `InHall` attribute). Both are chosen in `spawnBody` in `src/ServerScriptService/Demo/DemoServer.server.luau`. A death respawns after 4 s (`DemoConfig.PLAYER.respawnDelay`), plus 3 s on a final (permanent) death (`src/ServerScriptService/Demo/DemoServer.server.luau`).
- **Open pads.** The Skeleton, the Raider (shown as Vennar Soldier) and the Grey Knight are open to everyone. The other pads are for developers and Studio only (`OPEN` in `src/ServerScriptService/Demo/TestingGrounds.server.luau`, decisions of 2026-12-03). Foes from open pads keep to a 35-stud leash and go home.
- **Limits.** One press per pad per second. One enemy per pad, or three allies. At most six pad foes alive at once. No foe spawns within 16 studs of the caller. Boss pads hold for 3 s before a fight.
- **Brazier.** A `Meditate` prompt. Hurt or short of flasks, you rest there, and that fills health and flasks. The next use meditates. Walls and the sword path read it (`src/ServerScriptService/Demo/Walls.luau`, `src/ServerScriptService/Demo/SwordPath.luau`).
- **Map edge.** Invisible walls sit at the map edge. The Studio place holds them, not this export.
- **Slingpell.** A training pell in the place. It lobs a volley when you stand in its lane (`src/ServerScriptService/Demo/Missiles.luau`).
- **Grapple.** Hook Points are tagged `HookPoint` and read by `src/ServerScriptService/Demo/GoServer.luau`. The climb wall is a place part.
- Town and folk markers from the old grounds are stripped.

## Why
- Map edge: "a fall there was a real death" (owner, PS1, 2026-12-03).
- Brazier: "Health never comes back by itself" (owner, PS2, 2026-12-03).

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Kept, with town and folk markers stripped.
- Cleanup (daily run 2026-12-18): the unused `Players` service local in `src/ServerScriptService/Demo/TestingGrounds.server.luau` was removed. Why: unused locals suggest a dependency the file does not have. Checked: a parser scan of the file shows the name is never read; offline compile, release flags and vault check pass.

## Open questions
> [!warning] Superseded (2026-12-02)
> Was: is there a separate space for PvP and for bosses? Now: PvP is on everywhere, so there is no separate PvP space. See [[Decisions log]].

- Is there a separate space for bosses? See [[Enemy roster]].

See also: [[Dev panel]], [[Enemy roster]], [[Ally squads]], [[Customisation hall]], [[PvP]].
