---
tags: [system, foundation, movement]
aliases: [Traversal, Parkour]
---
# Movement

## What it is
How the body moves: plain movement, parkour, the camera, and the thorn movement moves. It should feel weighty and grounded, with momentum, lean and planted feet. Your own screen plays each move at once; the server then checks it (see [[Server Authority]]).

## Controls
> [!warning] Superseded (2026-12-02)
> Was: "Q in the air: Rootdash (or Petalstep, the noble's short blink)". Now: Petalstep goes to the Briar Nature, and Rootdash to every other Nature. See [[Decisions log]].

| Key | Action |
|---|---|
| WASD | Walk, at 15.2 studs a second (a relaxed pace when no foe is near, fighting pace when one is) |
| Hold Left Shift / double-tap W | Sprint, at 21 studs a second |
| Left Ctrl | Crouch / sneak, at 6.5 studs a second (toggle when slow) |
| Left Ctrl while running | Slide from a sprint; Space during it = slide leap |
| Space | Jump; facing a low wall = vault; facing a ledge = climb / mantle |
| Space in the air | Grab a ledge and mantle |
| Sprint into a wall | Climb (or vault, if the wall is low) |
| W into a truss | Truss climb (W up, S down, Space or Ctrl lets go) |
| Q | Dodge roll (with no movement key held, a backstep) |
| Q in the air | Rootdash, or Petalstep for a Briar Nature |
| Left Ctrl in the air | Rooted Drop (dive and slam), if your kit knows it and you fall far enough |
| RMB at a Hook Point | Vine Grapple; hold to swing, let go to fling |
| (automatic) | Ledge Snatch: catches ledges you fall past |
| T / middle mouse | Lock-on (picks within 55 studs; lets go beyond 70) |

## How it works (high level)
> [!warning] Superseded (in code by 2026-12-07)
> Was: "Movement is run on the player's own machine. The server only hears about sneaking (enemies read it), dodges (for invulnerability frames) and thorn moves (so other screens can draw them)." Now: the client still runs the move, but each requested move is checked on the server (`src/ServerScriptService/Demo/GoServer.luau`). The server checks its state, cooldown, stun and downed status, and caps speed, height and distance. A refused move never happens on the server, and the client's prediction rolls back. See [[Decisions log]]. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

- Vault and ledge climb share one routine: it finds the wall, the top and the far side, then carries you over on a curve with an animation.
- Swim is automatic in water, at 11 studs a second. You cannot attack while swimming.
- Landings are graded by airtime and speed (soft, run, hard, roll), with dust and a small camera shake.
- Body lean, foot IK on uneven ground and per-material footsteps give it weight.
- Sheathed, you move 12% faster (`unarmedSpeed` 1.12 in `src/ReplicatedStorage/Demo/DemoConfig.luau`). Swords are in [[Swords]].
- The camera is over the shoulder with shift-lock always on. Lock-on drops beyond about 70 studs (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Controller.luau`).
- The `glide` move kind in `GoServer.RULES` is not Canopy Glide. It is the crouch carrying on a slide's speed for up to 3.5 s (`Controller.luau`, `SLIDE.glide`). Canopy Glide is still removed.
- **No stamina.** Sprint, jump, dodge and climb are free. Cooldowns and timing windows stay.
- A plain jump on a thorned character shows a small briar off the sole.

## Why
- Owner (2026-11-24): "attacks and the normal walk feel too slow", and "speed it up just a little bit". The walk went from 14 to 15.2 studs a second, about 8-10%. See [[Decisions log]].

## Status
> [!warning] Superseded (in code by 2026-12-07)
> Was: "Rooted Drop's slam damage was never finished in the old game." Now: the slam is 16 damage in 10 studs, with knockback and stun, and the server checks that the drop was a real fall (`ThornServer.slam`, `src/ServerScriptService/Demo/ThornServer.luau`). See [[Decisions log]]. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Earlier note (2026-12-02): code is in emb, being trimmed.
- Removed: Rootspring (thorn charge jump), Canopy Glide, Thornstride wall-run, zipline, all martial aerial moves. See [[Out of scope]].

## Open questions
- What exactly should Rooted Drop's slam do, now that it can hit players too? The numbers are in code (see Status); the design question is not settled.
- Ledge Snatch and the air ledge grab overlap; check they do not fight each other.
- Dropped (2026-12-03): the game is PC only, no gamepad work. See [[Decisions log]].

See also: [[Thorn powers]], [[Combat and parry]], [[Server Authority]], [[Out of scope]], [[Swords]].
