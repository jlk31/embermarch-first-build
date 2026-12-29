---
tags: [system, combat, npc]
aliases: [Downed, Backstab, Finishing grip]
---
# Downed and backstab

## What it is
Three linked pieces. A lethal blow downs you instead of killing you. A grip finishes a downed body: any fighter within 8 studs can do it, a player or an NPC. And you can backstab an unaware enemy from a sneak. A revive brings a downed body back at 35% health. A death counts toward [[Permadeath and saves]].

## Controls
| Key | Action |
|---|---|
| LMB or F while sneaking (Left Ctrl) behind an enemy | Backstab |
| G (hold 0.7 s) within 8 studs of a downed body | Grip: finish it |
| (automatic) | Downed on a lethal blow |

## How it works (high level)
> [!warning] Superseded (2026-12-02)
> Was: "on death you respawn at the [[Testing grounds]]." Now: a made save respawns at the Testing grounds; a save wiped to zero goes back to the Hall. See [[Permadeath and saves]] and [[Decisions log]].

> [!warning] Superseded (in code by 2026-12-07)
> Was: "Hostile NPCs go to a downed player and finish them with a grip animation that kills on its strike frame." Now: the same grip is open to players as well as NPCs, within 8 studs, and the rite follows the gripper's sword style. Enemies still finish downed players through `Enemies.finishOff`. See [[Decisions log]]. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

- **Downed.** A lethal blow leaves you at 1 health, ragdolled, bleeding out for 25 s (`PLAYER.bleedOut`) with a HUD countdown. Then you die. A downed body takes no further blows. Code: `src/ServerScriptService/Demo/Downed.luau`.
- **Respawn.** You respawn 4 s after death (7 s after a permadeath wipe, `PLAYER.respawnDelay`).
- **Grip (hold G 0.7 s).** Anyone within 8 studs can finish a downed body. The gripper is set beside it, performs their sword style's rite, and the body dies on the rite's strike frame. The rites are Gilded Mercy (noble), Quick Mercy (runaway), Soldier's Mercy (blade) and Cutpurse's Farewell (upstart), in `DemoConfig.GRIPS`. A gripper who is killed or downed lets go. Gripping counts as a PvP blow and ends spawn grace (`Downed.grip`).

- **Backstab.** Sneaking, LMB or F on an enemy. The client picks the nearest enemy within 6.5 studs whose back is to you, and marks it. The server accepts it up to 7.5 studs (scaled by a backstab mod from a race or trait), within 4 studs of height, and only if the enemy is behind you (`Enemies.backstab` in `src/ServerScriptService/Demo/Enemies.luau`). The enemy must be in its active state, not a boss, champion, duel or planned foe, have 400 health or less, and not already be on you. The strike downs the enemy. It lies downed, out of the fight, until it is gripped or, left too long, comes to.
- **Revive.** `Downed.revive` brings a body up at 35% health and clears its grip. Walls (`src/ServerScriptService/Demo/Walls.luau`) and Enemies call it. A thorn graft that finds a downed player in range also revives them, and leaves them a graft scar (`SHAPES.graft`, `src/ServerScriptService/Demo/ThornServer.luau`).
- **Carrying.** Carrying a downed body is removed. `Downed.drop` only sets down anyone still carried.
- **A grip let go, on screen (2026-12-29).** When a gripper is killed or downed mid-rite, the body still lies there. Its bleed-out countdown now comes back on its own screen, and the G prompt comes back on everyone else's. Before, the server let go but no screen heard of it: the downed player kept reading "(name) performs (rite)" with no clock, and nobody nearby was offered the grip again until they respawned. Checked by running the prompt and grip code offline against stubs; not tried in Studio. Code: `handlers.Grip` in `src/StarterPlayer/StarterPlayerScripts/DemoClient/Fx.luau`.
- **Permadeath.** A death outside a Wall and the Hall counts: the first stains your banner, the second wipes the save. Being downed and revived is not a death. Leaving while downed, or within 20 s of a blow, counts as a death ([[PvP]], [[Permadeath and saves]]).

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Kept by the owner (decisions 2026-11-23: "Downed + backstab + NPC finishing grip"). Code is in `Downed.luau` and `Enemies.luau`.
- The grip rite follows the sword style (decisions 2026-12-02, `DemoConfig.styleOf`).

## Open questions
- Does the backstab highlight and hint fit the minimal [[UI]]?

See also: [[Combat and parry]], [[NPC AI]], [[PvP]], [[Permadeath and saves]], [[Testing grounds]].
