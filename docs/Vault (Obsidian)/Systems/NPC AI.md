---
tags: [system, foundation, npc]
aliases: [AI, Enemy AI, Enemies]
---
# NPC AI

## What it is
The brain and body of every enemy and every ally in emb. This is the owner's top priority (from the earlier vault notes; no source found in [[decisions]]): enemies should fight like people, as a group. The whole brain comes over.

## Controls
| Key | Action |
|---|---|
| None for players | None. |

## How it works (high level)
> [!warning] Superseded (2026-11-23)
> Was: bosses wait behind a fog gate. Now: no fog walls or ring around bosses. A boss rises on its pad and holds for 3 s before it fights (`src/ServerScriptService/Demo/TestingGrounds.server.luau`). See [[Decisions log]].

- **Two layers.** One part owns the bodies (building, dressing, posture, guard break, flinch, death, the attack swing): `src/ServerScriptService/Demo/Enemies.luau`. The other is the mind: `src/ServerScriptService/Demo/AI.luau`.
- **The mind** scores its options every tenth of a second (the Enemies loop calls `AI.think` on a 0.1 s wait): press, circle, flank, guard, evade, kick, leap, taunt, call for help, retreat, cover a wounded friend, regroup. Each enemy has a random temper (aggression, caution, cunning) that tilts the scores. It is not a behaviour tree.
- **Taking turns.** At most two foes press one target at once, three for a player's squad member. The rest circle at spaced points. One flanks. Each place is a [[Glossary#Attack tokens]] that lasts 4 s and renews while the foe attacks.
- **Leaders** give orders every 5 to 8 s. When a leader dies, nearby enemies on its side are shaken.
- **Readable attacks.** Swings have a telegraphed windup that tracks you, then commit. Some feint. Some are unblockable. A kick breaks a block; a leap slam punishes distance.
- **Posture.** Enemies have [[Glossary#Posture]] too. Full posture breaks their guard for about 2.4 s, open to a [[Glossary#Riposte]]. A parry hurts their posture.
- **Blows wait for a broken guard.** No blow starts while the target's guard is broken. The foe holds, faces you, then waits a random 0 to 0.25 s before its blow lands (`runPlan` in `src/ServerScriptService/Demo/Enemies.luau`).
- **A clear line.** Every foe's blow needs a clear line to you. `strikePlayer` in `src/ServerScriptService/Demo/Enemies.luau` checks it for all foes, not only Wall foes. No foe strikes through a hedge, a wall or a sign.
- **Perception.** A sight cone with a line-of-sight check, a short all-round "feel" radius, noise when they press, and knowledge shared on a side. Sneaking halves how far they see. A much stronger fighter is drawn differently on your screen only: see [[Perception]].
- **Rank and Realm.** Each NPC has a Rank from 1 to 5 (how well it thinks), set in `src/ReplicatedStorage/Demo/DemoConfig.luau` and written to the model by `Enemies.luau`. Its Realm is stamped by `src/ServerScriptService/Demo/PerceptionTags.server.luau`, and [[Perception]] compares it with the player's [[Glossary#Star]].
- **Movement.** Straight line when clear, PathfindingService otherwise, with water costed high (it prefers bridges). Hops, sidesteps or repaths when stuck. Keeps spacing from its own side, leashed to home, and sleeps with no player within 260 studs.
- **Barks.** Short generic lines with no side's own words (`LINES` in `src/ServerScriptService/Demo/AI.luau`). Each fighter speaks at most every 4 s, and each side repeats a given line at most every 2.5 s.
- **Idle routines** (post, patrol, wander, sit, warm at a fire, sharpen a blade). **Dormant skeletons** lie as bone piles until a player comes close, then rise.
- **Bosses** duel one target, stay leashed near home and show a boss bar. At half health (`phaseTwo = 0.5`) they enter phase two; a boss with a `summon` list calls followers then. A boss drops a player who goes past its `leash` (200 studs from where it rose for the Champion, 220 for the Warden) and takes another only from inside it. With nobody left there it goes home, healed, and waits. Before 2026-12-30 only the player it was already on was measured against the leash: the next pick ignored it and took the same player straight back, so a boss could be led anywhere (`combatTick` and `nearest` in `src/ServerScriptService/Demo/Enemies.luau`).

## Why
- Blows wait for a broken guard. "Fresh plans used to land at about 1.2 s into the 1.4 s break with no answer. This trades that unanswerable hit for a slightly later blow." Owner kept it (2026-11-24). Source: `docs/Working notes/decisions.md`.

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Code is in emb. Ties to the old world (story barks, story bosses, martial hooks) are being cut.
- The boss bar is in the code (`BossStart` in `src/StarterPlayer/StarterPlayerScripts/DemoClient/Fx.luau`).
- See [[Enemy roster]] for which enemies come over.

## Open questions
> [!warning] Superseded (in code by 2026-12-07)
> Was: barks: should enemies still shout, and with what lines? The old lines belong to story factions. Now: yes, they shout, with generic lines only (`LINES` in `src/ServerScriptService/Demo/AI.luau`). See [[Decisions log]]. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

- Stealth watch zones (suspicion, warning, alarm, search) are not in this build: `src/` has no such states. Sneaking only halves sight range and the sensed radius. Whether to bring them back is not recorded in [[Decisions log]].
- Is the boss bar allowed under the minimal [[UI]]? The fog gate question is closed (see How it works).

See also: [[Enemy roster]], [[Ally squads]], [[Downed and backstab]], [[Perception]], [[Testing grounds]].
