---
tags: [system, foundation, combat]
aliases: [Combat, Parry, Combat core, Melee]
---
# Combat and parry

## What it is
The sword combat core: a light string, a charged heavy, block, parry, parry counter, riposte on a broken guard, dodge invulnerability, rally and Ember on hit. Plus flasks, and thrown missiles to parry or dodge.

## Controls
| Key | Action |
|---|---|
| LMB | Light string (M1); near a broken foe, riposte |
| Heavy key (hold) | Charged heavy |
| Hold block | Block |
| Tap block, timed | Parry |
| Q | Dodge roll (invulnerable for a short window) |
| Drink key | Flask |
| H | Sheathe / draw. Sheathed = no attacks |

The exact block and heavy keys (F / RMB in the old notes) should be confirmed in emb.

## How it works (high level)
- **Client-predicted, server-refereed.** Your swing plays at once and your machine detects hits. The server checks every claim: swing order and pacing, timing window, reach, facing cone, and a flood cap.
- **Light string.** Each sword class has a three-swing chain.
- **Charged heavy.** The longer you hold, the harder it hits, up to a per-weapon multiplier. The sword-and-shield heavy is a bash.
- **Block** cuts damage from the front and fills your [[Glossary#Posture|posture]].
- **Parry.** A block raised just before a blow lands turns it. After a good parry you can parry the next blow of a flurry too.
- **Parry counter.** Some weapons strike back by themselves out of a parry; the server accepts the counter for 0.6 s after the parry. Only the Sword and Rondel has one (see [[Swords]]).
- **Posture and guard break.** Posture fills from blocked blows and decays over time. Full posture breaks the guard for a short time. For players this is now decided by the server (see [[PvP]]).
- **Riposte.** A foe whose guard is broken can be riposted from close range for heavy damage.
- **Rally.** Part of a wound is held for a few seconds; landing hits wins some of it back.
- **Ember.** Gained on hit and when hurt; spent by [[Thorn powers]].
- **Flasks.** A few heals per life.
- **Missiles.** Thrown stones from ranged NPCs and the Slingpell trainer go through the same dodge / parry / block / hit path as a sword blow.
- **No stamina.** Removed for now.
- **Sheathed means no attacks.** The old bare-hand fighting went with martial arts.

## Status
- Code is in emb. Most of the old combat script was martial arts or dead code; it is being cut down to the core.
- Moving player posture to the server is new work for [[PvP]].

## Open questions
- Exact keys for block and heavy.
- How many flasks in a test life, and do they refill on respawn?

See also: [[Downed and backstab]], [[NPC AI]], [[UI]].
