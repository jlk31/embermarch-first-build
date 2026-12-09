---
tags: [vision, history]
aliases: [Oldwork, The old game, Why we restarted]
---
# The old game and the restart

## What the old game was
The old project (called **oldwork** in the reboot notes, and Embermarch / Thornmarch in its own notes) grew into a large action RPG:
- A story: the heir of the fallen House Caldrell, the town of Midroa on the river Wend, rival houses, a cult, five peoples and four origins, quests and dialogue.
- A world: a heartland map, towns built at scale, terrain, teleporting between places.
- Progression: climbing nine Stars by breaking a "Wall" rite at each, a skill tree, rolled traits, hunger, chores, coins.
- A martial-arts system (bare-handed stances, aerial chains, a zipline, a dropkick).
- A character-creation hub (the Gallery of Unfinished Things).
- Underneath it: thorn powers, movement, sword combat, NPC AI and hand-made assets.

## Why we restarted
The foundation (how it moves, how it fights, how the enemies think) was buried under story, world and progression. The reboot pulls the foundation out into **emb**, a bare testing ground, so it can be tested and tuned on its own, including PvP, which the old game never had.

## How the restart works
- oldwork stays as a read-only reference. Nothing is edited there.
- Its code was copied into emb at the same paths, then trimmed. Dropped modules were moved aside, not deleted.
- Only existing abilities and items are reused, trimmed or modified. See [[Rules]].

> [!warning] Superseded (2026-12-02)
> Was: only existing abilities and items are reused. Now: the owner lifted the "no new abilities or items" rule, and the skill tree and Star climb come back as realm progression. See [[Decisions log]].

- What came over and what did not: [[In scope]], [[Out of scope]], [[Decisions log]].

## The lore, for reference only
The setting is not in emb, but it explains the names you will see in code: House Caldrell, Midroa, the Wend, the Emberthorn (the jewel or core in your chest), the nine Stars, the four origins. A full story bible exists outside this vault and is not part of the reboot. Do not build from it. See [[Glossary]].

> [!warning] Superseded (2026-12-07)
> Was: a full story bible exists outside this vault, and it is not part of the reboot. Now: the bible is in `docs/lore/` (imported 2026-12-07), and the owner paused it as canon the same day. It is still not a build source. Source: the repo's CLAUDE.md (lore canon paused by the owner, 2026-12-07); not recorded in [[decisions]].

