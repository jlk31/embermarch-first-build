---
tags: [system, ui]
aliases: [HUD, Hotbar, Rood, Cooldowns, Health bar, Posture bar]
---
# UI

## What it is
The minimum needed to play and test. Nothing else: the Rood hotbar, a war banner for health, a rope for posture, and the **Menu** on M. See [[Thorn powers]] for what the hotbar slots hold.

## Controls
> [!warning] Superseded (2026-12-02)
> Was: "1 / 2: Origin Arts" and "Flask key: Flask". Now: **1** uses your readied Art, **2** uses your ancestor Echo, and **R** drinks a lantern draught. See [[Decisions log]].

| Key | Action |
|---|---|
| Z X C V | Thorn slots (spells on the magic path) |
| Tab | Swap THORN / BLOOM bank (the Weave bank on the magic path) |
| 1 | Use your readied Art |
| 2 | Use your ancestor Echo |
| R | Drink a lantern draught (flask) |
| Left Alt (hold) | Show health and posture numbers |
| M | Open the Menu: Spins, Ember Core, Cards, Controls, Reset character |
| F2 | [[Dev panel]] (developers only; the server decides who may open it) |

## How it works (high level)
The hotbar reads the slots the server sets on spawn. Feedback comes from the shared HUD calls the rest of the game already uses.

> [!warning] Superseded (2026-12-02)
> Was: "The old banner, belt, quest panel and character-creation screens are dropped." Now: the character screen is the Hall (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Hall.luau`), where a new or reset character is made. The war banner for health is kept (decisions log, Round 2, 2026-11-23). See [[Decisions log]].

### What is on screen
> [!warning] Superseded (2026-12-02)
> Was: "Hotbar (Rood, trimmed): ... the origin Arts on 1/2, the flask." Now: the bar reads `[bank, Tab] [Z X C V] | [1 2] | [R flasks] [blood]`, so the Art sits on 1, the Echo on 2, and your Ember (shown as "blood") at the end. See [[Decisions log]].

- **Hotbar (Rood, trimmed):** `[bank, Tab] [Z X C V] | [1 2] | [R flasks] [blood]`. Each slot darkens from the top with the seconds left. A slot you cannot afford is tinted dull red. The bank name (THORN, BLOOM or the Weave) shows beside Tab. Source: `src/StarterPlayer/StarterPlayerScripts/DemoClient/Rood.luau`.
- **Ember** is on screen: the `[blood]` slot at the end of the hotbar shows what you carry, and what a power costs.
- **Cooldowns** on every slot.
- **Ability-used feedback:** short toasts, hit-direction marks around the crosshair, damage numbers (gold for crits) and a low-health vignette (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Hud.luau`).
- **Health and posture** (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Standard.luau`). Health is a war banner, top right, that burns from the tails. Posture is a rope across the bottom that frays under strain and snaps on a guard break. Posture is read from the server (see [[PvP]]).
- **Stain.** A player who has died and is Stained sees the stain on their own health banner, and on no one else's screen. The server never sends it to other players (decisions log, "Stain is UI only").
- **Lock-on marker** (a diamond) and the **riposte cue**.
- **Downed / death screen.** A downed player has a 25 s bleed-out countdown. Death returns you after 4 s (7 s after a permadeath wipe).
- The F2 [[Dev panel]] (a dev tool, not player UI).
- The hand-sign wheel is in: hold N (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Controller.luau`).

**No stamina bar** (stamina is removed for now).

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Kept as listed. The old health standard showed health, rally, ember, stamina, posture and a level crest; it is cut down to health and posture. Ember is now shown on the hotbar.
- Cleanup (daily run 2026-12-14): two effect handlers that nothing fires were removed from `src/StarterPlayer/StarterPlayerScripts/DemoClient/Fx.luau`. `FirstFlame` was the old "once a life" survive banner ("The First Flame: it does not go out"); no server code sends it, and its name was easy to mix up with the live First Flame trait, which is a posture bonus on the first hit of a fight ([[Races and rolls]]). `SteelOut` was a blade-scrape sound for a foe drawing on you; no server code sends it. `Alarm` stays: it belongs to the stealth watch zones, an open owner call ([[Open items]]). Why: dead handlers suggest effects exist that never play. Checked: no script anywhere names either event; the offline compile, release flags and vault check pass.

## Open questions
- Is the boss bar allowed? (See [[NPC AI]].) The code has a boss bar concept (`src/ReplicatedStorage/Demo/DemoConfig.luau`, the boss entries) and a Champion's and Warden's banner in `Hud.luau`. Whether it ships is not settled.
- Backstab highlight and enemy posture pennants: in or out? `Hud.luau` draws enemies' tattered pennants, but no backstab highlight was found.
- The hotbar: decisions log, Round 2 (2026-11-23), asked to replace Rood "with something simpler". The code still uses Rood (`Rood.luau`). Keep as is, or replace?

See also: [[Tone and look]], [[Rules]], [[Thorn powers]], [[Movement]], [[Decisions log]].
