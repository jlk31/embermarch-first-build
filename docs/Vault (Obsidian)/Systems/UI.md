---
tags: [system, ui]
aliases: [HUD, Hotbar, Rood, Cooldowns, Health bar, Posture bar]
---
# UI

## What it is
The minimum needed to play and test. Nothing else.

## Controls
| Key | Action |
|---|---|
| Z X C V | Thorn slots |
| Tab | Swap THORN / BLOOM bank |
| 1 / 2 | Origin Arts |
| Flask key | Flask |
| F2 | [[Dev panel]] |

## What is on screen
- **Hotbar (Rood, trimmed):** Z X C V slots, the Tab bank, the origin Arts on 1/2, the flask. Each slot darkens with the time left and glints when ready.
- **Cooldowns** on every slot.
- **Ability-used feedback:** short toasts, hit flashes, damage numbers.
- **Health and posture bars.** Posture is read from the server (see [[PvP]]).
- **Lock-on marker** and the **riposte cue**.
- **Downed / death screen**, with a fixed respawn.
- The F2 [[Dev panel]] (a dev tool, not player UI).

**No stamina bar** (stamina is removed for now).

## How it works (high level)
The hotbar reads the slots the server sets on spawn. Feedback comes from the shared HUD calls the rest of the game already uses. The old banner, belt, quest panel and character-creation screens are dropped.

## Status
Kept as listed. The old health standard showed health, rally, ember, stamina, posture and a level crest; it is cut down to health and posture.

## Open questions
- Is the boss bar allowed? (See [[NPC AI]].)
- Backstab highlight, enemy posture pennants, hand-sign wheel: in or out?
- Should Ember (the cast resource) be shown?

See also: [[Tone and look]], [[Rules]].
