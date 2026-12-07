---
tags: [system, foundation, thorn]
aliases: [Thorn, Vine powers, Emberthorn powers]
---
# Thorn powers

## What it is
The vine powers that grow out of the thorn in your chest. One set of powers, two banks: **THORN** (offense) and **BLOOM** (support). The same powers change form with your Star (0 to 8). See [[Pillars#The thorn grows with you]].

Also kept with it: the thorn movement moves (in [[Movement]]), the **Origin Arts** on 1 and 2, and **Thornsight**.

## Controls
| Key | Action |
|---|---|
| Z X C V | Cast the power in that slot of the bank in hand |
| Tab | Swap bank: THORN / BLOOM |
| 1 / 2 | Origin Arts |
| Hold K | Thornsight |

## How it works (high level)
- **The set.** Offense: Thornlash (a three-crack whip chain), Briar Volley (a spread of thorns), Spearroot (a root bursting up at the aim), plus an origin signature such as Rosewind Cut. Support: Mend, Bloom (a heal field), Thornguard (a wall that turns blows), plus a signature such as Heraldic Ward. Other origins swap in their own signatures (for example Bramble Snare, Rootward).
- **Slots.** The server fills four offense slots and four support slots from your origin's defaults on spawn.
- **Forms.** Your Star picks one of nine forms. A form scales damage, posture, reach and duration, changes the look, and adds traits (bleed, burn, bind, fire roses, haul-and-heal).
- **Growths.** Each power gains parts at certain Stars (for example, Thornlash's last crack hooks, then binds, then becomes a small storm).
- **Cost.** Casts spend [[Glossary#Ember|Ember]] (blood), which you gain by hitting and being hit. Each power has a cooldown.
- **Authority.** The client plays the cast at once; the server checks the slot, cooldown and cost, then resolves the hit and tells every screen to draw it.
- **Weight.** Each cast has a "might" that scales vines, thrown ground, cracks and shake. Debris is capped so it stays playable.
- **Everything is unlocked.** No skill tree, no seeds, no prologue gate. The Star (0-8) and origin are set from the [[Dev panel]].
- **Origin Arts** (1 / 2): per-origin strikes from the old game, kept as they were.
- **Origins parked as a maybe (2026-12-02):** every power and every Art is open to everyone; the thorn's Nature (colour) and the sword style are the player's own choices. See [[Decisions log]].
- **Thornsight** (hold K): shows enemy sight cones and footstep ripples. Its story bits are cut.
- Casts hit enemy players as well as NPCs. See [[PvP]].

## Status
- Code is in emb, being trimmed (gating removed, Rootspring removed).
- Old notes say these were verified in play: Thornlash, Bloom, Thornguard, Bramble Snare, Heraldic Ward, Spearroot, every form's look.
- Not yet watched in the old game: grown parts' damage on an enemy; how casts look on another player's screen.

## Open questions
- Should the powers that exist only as growths (Barbed Coil, Rootquake, Strangler Bind, Rose-Bloom Mine, Thorn Nova, Thornstorm, Lifegraft, Blood Tether, Greenmantle) be slottable directly, or stay growths only?
- Keep Ember as the cast cost, or test on cooldowns alone?
- The Hallow form reads too bright in daylight.
- A long chain of Hallow casts can fill the device's mesh budget (it falls back to plain beams).
- Gamepad keys for the slots.

See also: [[UI]] (hotbar), [[Glossary#Star forms]], [[Open items]].
