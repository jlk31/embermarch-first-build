---
tags: [system, npc]
aliases: [Roster, Enemies list]
---
# Enemy roster

## What it is
The enemies kept for emb. Most share the same sword brain ([[NPC AI]]) with different stats, weapons and looks; a few have their own role.

> [!warning] Superseded (2026-11-23)
> Was: Champion and Warden are "Boss (fog gate)". Now: bosses have no fog gate or fog walls. See [[Decisions log]].

> [!warning] Superseded (in code by 2026-12-07)
> Was: Raider is "Basic soldier" and is named Raider; GorranSergeant is named GorranSergeant. Now: the same nine kinds, with display names Vennar Soldier (Raider) and Vennar Serjeant (GorranSergeant), set in `src/ReplicatedStorage/Demo/DemoConfig.luau`. See [[Decisions log]]. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

| Enemy | Shown as | HP / posture | Role (current) |
|---|---|---|---|
| Training dummy | Dummy | not applicable | Target: "Striking" only takes hits; "Parry" telegraphs a 0.6 s swing and builds its posture until it breaks |
| Skeleton | Risen Bones | 70 / 50 | Lies dormant as a bone pile until approached, then rises. Staggers when hit |
| Raider | Vennar Soldier | 80 / 70 | Hunter; leaps |
| GorranSergeant | Vennar Serjeant | 200 / 140 | Leader: gives orders; thrust attack |
| MercyBlade | A Quiet Mercy | 130 / 100 | Fights only the player it has focus on; throws knives every 3.2 s at 9 to 34 studs |
| GreyKnight | Grey Knight | 110 / 90 | Armoured fighter with a helm, on the dead side. The Warden's summon, and an open pad |
| TownGuard | Town Watch | 100 / 80 | Guard; sheathes at rest; leaps |
| Champion | The Varrish Champion | 900 / 220 | Boss: unblockable thrust, feint heavy, phase two at half health |
| Warden | Ser Aldren Grey | 1300 / 280 | Boss: shielded; guard-breaking kick, unblockable sweep; summons Grey Knights at half health |

Ranged throws come from the Missiles system (`src/ServerScriptService/Demo/Missiles.luau`): the Mercy's knives, and the [[Glossary#Slingpell]], a training pell that lobs a volley when you stand in its lane. See [[Combat and parry]].

A Mercy winds up for 0.45 s before a knife leaves the hand. Kill, down or stagger it in that time, or break its guard, and the knife drops instead (`still` in `Missiles.throw`); with a broken guard or in a stagger it starts no throw. A knife already in the air still lands. Before 2026-12-30 the throw never asked, so a dead or broken Mercy's knife still flew and hit.

> [!warning] Superseded (in code by 2026-12-07)
> Was: MercyBlade is "Rondel fighter, focuses one target", and the Slingpell "throws ten stones for parry practice". Now: the Quiet Mercy throws knives, and the Slingpell lobs a volley when you stand in its lane. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

## Controls
| Key | Action |
|---|---|
| E at a pad | Spawn that pad's enemy, dummy or ally, or clear what the pads made. See [[Testing grounds]] |

Dev panel: the FOES tab spawns the roster or allies, see [[Dev panel]].

## How it works (high level)
See [[NPC AI]]. Each enemy is a definition (stats, weapon, look, temper, attack plans) in `src/ReplicatedStorage/Demo/DemoConfig.luau`, run by the shared brain.

The testing roster is fixed by `ROSTER` in `src/ServerScriptService/Demo/TestingGrounds.server.luau`. Pads spawn only these nine kinds. Other kinds that are still defined in `DemoConfig.ENEMIES` (for example Slaver, Hask and Pell) are not on the roster.

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Chosen by the owner: the Bring list of 2026-11-23 names these nine kinds (`docs/Working notes/decisions.md`).

> [!warning] Superseded (in code by 2026-12-07)
> Was: "The old game had 33 kinds; the rest are dropped." Now: the rest are not on the testing roster, but their definitions still sit in `DemoConfig.ENEMIES`. See [[Decisions log]]. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

## Open questions
> [!warning] Superseded (in code by 2026-12-07)
> Was: which of these throw missiles? Now: only A Quiet Mercy throws, with knives (`knives` in `DemoConfig.luau`). Source: code on `main`, exported 2026-12-07; no owner decision recorded.

- Do the bosses need their own space in the grounds? Bosses rise on a pad and hold for 3 s. The code has no separate boss space.

See also: [[NPC AI]], [[Testing grounds]], [[Ally squads]], [[Combat and parry]].
