---
tags: [record, roadmap]
aliases: [Plan, Order of work]
---
# Roadmap

## Now: the foundation
Get the four foundation systems working cleanly in emb, trimmed of everything dropped:
1. [[Movement]]: plain movement and parkour, then the thorn movement moves. No stamina.
2. [[Combat and parry]]: the sword core, then [[PvP]] with server posture.
3. [[Thorn powers]]: unlocked, Star and origin from the [[Dev panel]], casts hitting players too.
   > [!warning] Superseded (2026-12-02)
   > Was: Star and origin set from the dev panel. Now: origins are parked (`DemoConfig.ORIGINS_ON = false`) and Star is earned through [[Progression and Walls]]; the dev panel only moves it for testing. See [[Decisions log]].
4. [[NPC AI]]: the whole brain running in an empty place, with the [[Enemy roster]].

Supporting work alongside: [[Testing grounds]] spawn, [[Dev panel]], minimal [[UI]], [[Loading screen]], [[Assets and 3D clothing]] and [[Swords]] on bodies.

## Next: the systems on top
Once the foundation holds: [[Downed and backstab]], [[Ally squads]], missiles and the Slingpell, bosses.

## Later: undecided
Nothing beyond the foundation has been decided. Whether any of the old game comes back (world, story, progression, stamina, anything in [[Out of scope]]) is **explicitly undecided**. Do not plan for it and do not build toward it.

> [!warning] Superseded (2026-12-02)
> Was: progression was explicitly undecided, and not to be built toward. Now: progression is back as realm progression (see [[Progression and Walls]]). The other items on this list are still undecided. See [[Decisions log]].


## Where the build actually is (2026-12-07)
Facts from the Systems notes. Checked against the code on `main` (exported 2026-12-07); newer builds on the `game-code/*` branches are not covered. Last Studio save was v413; the last published version was v382.
- Realm progression P1 to P4 is built: the thorn Walls, the Crossing and the sword path. See [[Progression and Walls]] and [[Paths]].
- The magic path is built but closed (`PATHS_OPEN.magic` is false). See [[Magic and grimoire]].
- Server Authority was adopted on 2026-12-04, and it has been on in the Studio place since v319. See [[Server Authority]].
- Permadeath and saves are built, and not published. See [[Permadeath and saves]].
- Rolls are built. The shop is off: Monetise is off on live servers and no Developer Product ids are set. See [[Races and rolls]].
- The customisation hall and the perception gap are built. See [[Customisation hall]] and [[Perception]].
- The P8 look redo is paused and waits for the owner. See [[Tone and look]].

See also: [[Open items]], [[Decisions log]].
