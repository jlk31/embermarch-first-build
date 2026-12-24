---
tags: [system, combat, pvp]
aliases: [Player versus player]
---
# PvP

## What it is
Players can hurt players. PvP is always on, as the owner decided on 2026-12-02 (see Why). The old game had no PvP: player blows only landed on NPCs. emb extends the existing combat referee (`src/ServerScriptService/Demo/Combat.luau`) rather than writing a new combat system.

## Controls
| Key | Action |
|---|---|
| None for players | The same as [[Combat and parry]] and [[Thorn powers]]. There is no separate PvP mode and no opt-in flag: the plan's `pvpFlag` was dropped (decisions 2026-12-02). |

## How it works (high level)
> [!warning] Superseded (2026-12-02)
> Was: "Thorn casts and Origin Arts hit enemy players too." Now: players no longer have an origin (`DemoConfig.ORIGINS_ON = false`), so Arts (key 1) and thorn casts hit players in the same way. See [[Decisions log]].

- **Who is a target.** Another player's character is a valid target (`targetRoot` in `Combat.luau`). Your own character is not, and neither are your ally squad NPCs, which never hit their owner ([[Ally squads]]).
- **Where it is off.** No PvP inside a Wall ([[Progression and Walls]]) or in the Hall, against yourself, or against anyone with spawn grace (5 s after spawning, ended early when you strike).
- **Free-for-all.** The code has no team assignment: no player is given a `Team`, so every other player is a target and there is no friendly fire. The only `Team` check is for thorn heals and wards, which help your own side (`src/ServerScriptService/Demo/ThornServer.luau`).
- **Hits.** The server checks a hit on a player exactly as it checks a hit on an NPC: reach, cone, timing, swing id and flood cap. Under [[Server Authority]] (opt-in) the server finds the hits itself (`Combat.saHits`).
- **Resolution.** The blow goes through the same path NPC blows use on players (`Combat.strikePlayer`): dodged, parried, blocked, hit, or downed ([[Downed and backstab]]).
- **Arts and thorn casts.** Arts on key 1 and thorn casts hit players too.
- **Posture is server-owned for players.** The server keeps each character's posture, maximum posture and whether the guard is broken. Blocked blows fill posture; full posture breaks the guard for the usual time; posture decays. The client only reads these values and may predict visuals.
- **Parried by a player.** The attacker is staggered 0.9 s and takes 30 posture (`TIMING.parried`).
- **PvP mark.** A blow between two players marks both for 20 s (`markPvp`, `src/ServerScriptService/Demo/DemoServer.server.luau`). While marked, the realm Ember bonus is held to the PvP cap (`Lineage.PVP_CAP`, 1.2).
- **Only who is hit is marked (2026-12-24).** Garrick's stomp and the Splinter graft take one body, and a flash dazzles only who looks at it. The check that a body may be struck (`hostile` in `src/ServerScriptService/Demo/Combat.luau`) also marks that player for PvP and stamps a blow on them, and these three asked it too early. A player further down the line, or one looking away, was then held in a fight for 20 s: no rest, and leaving counted as a death. Now the stomp and the shard ask nearest first and stop at the first yes, and the flash asks last. Who gets hit is unchanged. Checked by running the stomp and the shard offline against stubs; the flash was read only; not tried in Studio. Code: `nearest` in `src/ServerScriptService/Demo/Echoes.luau`, `EFFECT.splinter` in `Grafts.luau`, `dazzle` in `Weave.luau`.
- **Hit rate.** One blade blow on the same player per 0.2 s.
- **Melee burst cap.** 110 melee damage per attacker per player per 4 s (`Combat.MELEE_BURST`, `Weave.N.pvp.window`).
- **Spell caps.** 30 damage and 35 strain per blow, and 55 damage per attacker and victim pair per 4 s (`Weave.N.pvp` in `src/ReplicatedStorage/Demo/Weave.luau`).
- **Strain cap.** One blow strains a guard by at most 70% of max posture (`PLAYER.strainCap`). A guard-breaker still snaps it.
- **Thorn scaling.** Thorn powers and bleeds hit players at a quarter of their strength (`Lineage.PVP_THORN`, 0.25). A bleed on a player wounds and never downs them.
- **Combat logging.** Leaving while downed, or within 20 s of a blow, counts as a death ([[Permadeath and saves]]).

## Why
- "Pvp always on, as this is a perma death rogue like game." (owner, 2026-12-02, [[Decisions log]])

## Status
> [!warning] Superseded (2026-12-02)
> Was: "New work in emb. Not tested yet." Now: two-player PvP passed after the review fixes. See [[Decisions log]].

- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Built: the PvP referee path, the 20 s mark, the caps above and server-owned posture. Under [[Server Authority]] (2026-12-04) the server finds hits; the old path stays behind one switch.
- Two-player PvP passed after the review fixes on 2026-12-02 (decisions). The Server Authority gate (plain PvP numbers, every Wall bot and the magic bouts holding after the switch, and 0, 100 and 200 ms lag rows) is not recorded as passed in decisions.

## Open questions
- Should thorn traits be capped in PvP? The code still lets growths and traits come with the realm; the owner's call is open (decisions 2026-12-02, "thorn traits uncapped in PvP"). The code comment says to cap them if they decide fights.
- Does PvP hold under Server Authority at 0, 100 and 200 ms of lag? Gate set 2026-12-04, not recorded as passed.

See also: [[Combat and parry]], [[Downed and backstab]], [[Rules]], [[Server Authority]], [[Permadeath and saves]], [[Decisions log]].
