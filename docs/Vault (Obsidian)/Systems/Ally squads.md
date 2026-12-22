---
tags: [system, npc]
aliases: [Squads, Allies, Hand-signs]
---
# Ally squads

## What it is
NPC allies that fight on your side, given orders by hand-signs. Useful for testing group fights in PvE. They use the same [[NPC AI]] brain as enemies.

## Controls
| Key | Action |
|---|---|
| Hold N | Hand-sign wheel: give the squad an order. Release on one |

## How it works (high level)
> [!warning] Superseded (in code by 2026-12-07)
> Was: orders are follow, hold, go, attack, guard, stand. Now: six hand-signs, shown as Follow, Hold, Go there, Attack, On me (the `guard` order) and Stand down (the `stand` order), in `src/StarterPlayer/StarterPlayerScripts/DemoClient/Folk.luau`. See [[Decisions log]]. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

- Allies join you and follow in a trailing formation. Follow is the default order.
- You can lead up to three allies. The cap is `SQUAD_MAX` in `src/ReplicatedStorage/Demo/DemoConfig.luau`, and `AI.join` in `src/ServerScriptService/Demo/AI.luau` refuses more.
- The hand-signs: **Follow** (trail behind you), **Hold** (stay put), **Go there** (move to the point you looked at, within 160 studs, and hold), **Attack** (the enemy you looked at, or any nearby), **On me** (stay within 15 studs), **Stand down** (weapons away).
- **Every member has a post (2026-12-22).** Hold and Go there now set a spot for a kneeling member too, and an ally who joins under either order keeps the ground it joined on (`AI.order` and `AI.join`). Before, a member that was kneeling when you signed went back to the spot of an older order once it stood up, or had none. One that joined under Hold had none either, and drifted off after each foe instead of coming back.
- The server checks every sign and ignores orders within 0.5 s of the last one.
- Ally NPCs never hit their owner.
- Allies kneel for a few seconds below 20% health, then rise at 60%. They do not die.
- Allies can be spawned from the ally pads in the [[Testing grounds]]: a guard, or a captain who leads.

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Kept by the owner (Bring list, 2026-11-23, `docs/Working notes/decisions.md`).

> [!warning] Superseded (in code by 2026-12-07)
> Was: "In the old game the squad size and orders were gated by Star; that gating has to go." Now: nothing in the code reads Star for squads. The cap is fixed at three. The Star climb returns as realm progression (2026-12-02): see [[Progression and Walls]]. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

## Open questions
> [!warning] Superseded (in code by 2026-12-07)
> Was: squad size cap now that Star no longer gates it. Now: the cap is three (`SQUAD_MAX`). See [[Decisions log]]. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

- Do the hand-sign wheel's visuals count as allowed [[UI]]?

See also: [[NPC AI]], [[Testing grounds]], [[Enemy roster]].
