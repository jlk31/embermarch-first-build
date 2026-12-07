---
tags: [system, foundation, movement]
aliases: [Traversal, Parkour]
---
# Movement

## What it is
How the body moves: plain movement, parkour, the camera, and the thorn movement moves. It should feel weighty and grounded, with momentum, lean and planted feet.

## Controls
| Key | Action |
|---|---|
| WASD | Walk (a relaxed pace when no foe is near, fighting pace when one is) |
| Hold Left Shift / double-tap W | Sprint |
| Left Ctrl | Crouch / sneak (toggle when slow) |
| Left Ctrl while running | Knee slide; Space during it = slide leap |
| Space | Jump; facing a low wall = vault; facing a ledge = climb / mantle |
| Space in the air | Grab a ledge and mantle |
| Sprint into a wall | Climb |
| W into a truss | Truss climb |
| Q | Dodge roll |
| Q in the air | Rootdash (or Petalstep, the noble's short blink) |
| Left Ctrl in the air (high up) | Rooted Drop (dive and slam) |
| RMB at a Hook Point | Vine Grapple; hold to swing, let go to fling |
| (automatic) | Ledge Snatch: catches ledges you fall past |
| T / middle mouse | Lock-on |

## How it works (high level)
- Movement is run on the player's own machine. The server only hears about sneaking (enemies read it), dodges (for invulnerability frames) and thorn moves (so other screens can draw them).
- Vault and ledge climb share one routine: it finds the wall, the top and the far side, then carries you over on a curve with an animation.
- Swim is automatic in water; you cannot attack while swimming.
- Landings are graded by airtime and speed (soft, run, hard, roll), with dust and a small camera shake.
- Body lean, foot IK on uneven ground and per-material footsteps give it weight.
- The camera is over the shoulder with shift-lock always on; lock-on drops beyond about 70 studs.
- **No stamina.** Sprint, jump, dodge and climb are free. Cooldowns and timing windows stay.
- A plain jump on a thorned character shows a small briar off the sole.

## Status
- Code is in emb, being trimmed.
- Removed: Rootspring (thorn charge jump), Canopy Glide, Thornstride wall-run, zipline, all martial aerial moves. See [[Out of scope]].
- Rooted Drop's slam damage was never finished in the old game.

## Open questions
- What exactly should Rooted Drop's slam do, now that it can hit players too?
- Ledge Snatch and the air ledge grab overlap; check they do not fight each other.
- Gamepad layout.

See also: [[Thorn powers]], [[Combat and parry]].
