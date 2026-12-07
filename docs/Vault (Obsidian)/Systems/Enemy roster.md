---
tags: [system, npc]
aliases: [Roster, Enemies list]
---
# Enemy roster

## What it is
The enemies kept for emb. Most share the same sword brain with different stats, weapons and looks; a few have their own role.

| Enemy | Role (from the old code) |
|---|---|
| Training dummy | Target: a striking dummy that only wobbles, and a parry post that swings on a timer |
| Skeleton | Can lie dormant as a bone pile and rise |
| Raider | Basic soldier |
| GorranSergeant | Leader: gives orders |
| MercyBlade | Rondel fighter, focuses one target |
| GreyKnight | Armoured fighter |
| TownGuard | Guard |
| Champion | Boss (fog gate) |
| Warden | Boss (fog gate) |

Ranged throws come from the Missiles system. The **Slingpell** is a training pell that throws ten stones for parry practice (see [[Combat and parry]]).

## Controls
Spawn from the [[Dev panel]] or the spawn pads in the [[Testing grounds]].

## How it works (high level)
See [[NPC AI]]. Each enemy is a definition (stats, weapon, look, temper, attack plans) run by the shared brain.

## Status
Chosen by the owner. The old game had 33 kinds; the rest are dropped.

## Open questions
- Which of these throw missiles?
- Do the bosses need their own space in the grounds?

See also: [[NPC AI]].
