---
tags: [system, combat, npc]
aliases: [Downed, Backstab, Finishing grip]
---
# Downed and backstab

## What it is
Three linked pieces: a lethal blow downs you instead of killing you; you can backstab an unaware enemy from a crouch; and hostile NPCs walk over to finish a downed player with a grip.

## Controls
| Key | Action |
|---|---|
| LMB or F while crouched behind an unaware enemy | Backstab |
| (automatic) | Downed on a lethal blow |

## How it works (high level)
- **Downed.** A lethal blow leaves you at 1 health, ragdolled, bleeding out on a timer (about 25 s in the old code). A downed screen shows the clock; on death you respawn at the [[Testing grounds]].
- **Finishing grip.** Hostile NPCs go to a downed player and finish them with a grip animation that kills on its strike frame.
- **Backstab.** While crouched, the game looks for a nearby enemy whose back is turned and who has not noticed you. It highlights them; the strike downs the NPC.

## Status
Kept by the owner. Code is in emb.

## Open questions
- Can a player revive a downed player? (Lifegraft and Mend's revive growth depend on this.)
- How does a player finish a downed player in [[PvP]]?
- Does the backstab highlight and hint fit the minimal [[UI]]?
- The old code also had carrying a downed body; it is not listed as kept.

See also: [[Combat and parry]], [[NPC AI]].
