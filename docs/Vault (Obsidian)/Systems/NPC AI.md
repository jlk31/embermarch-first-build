---
tags: [system, foundation, npc]
aliases: [AI, Enemy AI, Enemies]
---
# NPC AI

## What it is
The brain and body of every enemy. This is the owner's top priority: enemies should fight like people, as a group. The whole brain comes over.

## Controls
None. Enemies are spawned from the [[Dev panel]] or the spawn pads in the [[Testing grounds]].

## How it works (high level)
- **Two layers.** One part owns the bodies (building, dressing, posture, guard break, flinch, death, the attack swing). The other is the mind.
- **The mind** scores its options every tenth of a second: press, circle, flank, guard, evade, kick, leap, taunt, call for help, retreat, cover a wounded friend. Each enemy has a random temper (aggression, caution, cunning) that tilts the scores. It is not a behaviour tree.
- **Taking turns.** At most two (sometimes three) enemies swing at one target; the rest circle at spaced points. One flanks.
- **Leaders** give orders. When a leader dies, nearby enemies on its side are shaken.
- **Readable attacks.** Swings have a telegraphed windup that tracks you, then commit. Some feint. Some are unblockable. A kick breaks a block; a leap slam punishes distance.
- **Posture.** Enemies have posture too. Full posture breaks their guard for about 2.4 s, open to a riposte. A parry hurts their posture.
- **Perception.** A sight cone with a line-of-sight check, a short all-round "feel" radius, noise when they press, and knowledge shared on a side. Sneaking halves how far they see.
- **Movement.** Straight line when clear, pathfinding otherwise, vault and climb with the player's own animations, and recovery when stuck.
- **Idle routines** (post, patrol, wander, sit) and **dormant skeletons** that rise from a bone pile.
- **Bosses** wait behind a fog gate, then fight with their own attack plans and a second phase at half health.

## Status
- Code is in emb. Ties to the old world (story barks, story bosses, martial hooks) are being cut.
- See [[Enemy roster]] for which enemies come over.

## Open questions
- Stealth watch zones (suspicion, warning, alarm, search) were not listed as kept or dropped.
- Barks: should enemies still shout, and with what lines? The old lines belong to story factions.
- The boss bar and fog gate: is the boss bar allowed under the minimal [[UI]]?

See also: [[Enemy roster]], [[Ally squads]], [[Downed and backstab]].
