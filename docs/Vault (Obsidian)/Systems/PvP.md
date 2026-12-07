---
tags: [system, combat, pvp]
aliases: [Player versus player]
---
# PvP

## What it is
Players can hurt players. The old game had no PvP: player blows only landed on NPCs. emb adds it by extending the existing combat referee, not by writing a new combat system.

## Controls
The same as [[Combat and parry]] and [[Thorn powers]]. There is no separate PvP mode.

## How it works (high level)
- Another player's character is a valid target. Your own character and your own ally NPCs are not.
- The server checks a hit on a player exactly as it checks a hit on an NPC: reach, cone, timing, swing id, flood cap.
- The blow is then resolved through the same path NPC blows use on players: dodged, parried, blocked, hit, or downed.
- Thorn casts and Origin Arts hit enemy players too.
- **Posture is server-authoritative for players.** The server keeps each character's posture, maximum posture, and whether the guard is broken. Blocked blows fill posture; full posture breaks the guard for the usual time; posture decays. The client only reads these values (it may predict visuals).
- Ally squad NPCs never hit their owner.

## Status
New work in emb. Not tested yet.

## Open questions
- Can players hit each other anywhere in the testing grounds, or only in the arena?
- Teams or free-for-all? Friendly fire?
- How a player finishes a downed player (see [[Downed and backstab]]).

See also: [[Combat and parry]], [[Rules]].
