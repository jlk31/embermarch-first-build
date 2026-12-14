---
tags: [system, combat, assets]
aliases: [Weapons, Sword and Rondel, VineBlade]
---
# Swords

## What it is
The weapons in emb: four base weapons (Longsword, Sword and Shield, Greatsword, Sword and Rondel), the six kit swords with steel or thorn effects, and the four sword styles that set how a blade is held. The sword path (the Eye II techniques) is in [[Paths]].

## Controls
| Key | Action |
|---|---|
| LMB | Light attack: a three-hit chain. Next to a guard-broken foe, a riposte. Crouched behind an unaware foe, a backstab. |
| F (hold) | Heavy attack; hold to charge. |
| RMB (hold) | Guard. Raise it just before a blow lands to parry. |
| H | Sheathe or draw the blade. Sheathed, you cannot attack. An attack pressed while sheathed draws the blade first, then strikes. |
| A D / W (hold on the third light) | Sword path, Eye II: step-cut (side) or shoulder check (forward). See [[Paths]]. |
| B | Sword path, Eye II: Ember Breath, on the beat after a parry or roll. |
| G (hold 0.7 s) | Grip (finish) a downed body within 8 studs. |

See [[Combat and parry]] for the timing rules.

## How it works (high level)
- **Classes.** Shortsword (Fenwater, Briar Fang), longsword (Marchwarden, Thornwright), greatsword (Redfield, Rootbreaker), plus the base Longsword, Sword and Shield, Greatsword and Sword and Rondel. Each has its own lights, heavy, riposte and guard numbers (`src/ReplicatedStorage/Demo/DemoConfig.luau`, `DemoConfig.WEAPONS`; the table is in the README under "Weapons and attack chains").
- **Kit swords.** Six swords across three classes (`src/ReplicatedStorage/Demo/SwordKit.luau`). Briar Fang, Thornwright and Rootbreaker are the thorn ones: each bursts vines at the victim on hit, and Briar Fang and Thornwright also have lifesteal. The steel ones spark on swing and hit. The effects come from `src/StarterPlayer/StarterPlayerScripts/DemoClient/SwordFx.luau`.
- **Thorn blade forms.** On a `Thorned` body, Marchwarden, Fenwater and Redfield become Thornwright, Briar Fang and Rootbreaker (`DemoConfig.THORN_FORMS`).
- **Sword and Rondel.** The sword in the right hand, a rondel dagger held backwards in the left. A three-cut chain, a lunge, and a catch: the rondel blocks at a 0.2 s parry window and cuts 75% of the blow. After a parry the sword answers on its own (`counter`, `TwinParry`). It is the only base weapon with a `counter` entry. It is in the normal weapon list (`DemoConfig.WEAPON_IDS`).
- **Sword styles.** How a blade is carried is a player choice, saved as `Style` (`DemoConfig.STYLE_IDS`): Soldier's Guard (`blade`), High Guard (`noble`), Low Guard (`runaway`) and Flourish (`upstart`). Each has its own draw time, spark and edge colour, and finishing rite (`DemoConfig.STYLES`, `DemoConfig.STYLE_TEXT`). Today the stance and run are shared: one-handed blades use the Bruiser stance because `PLAYER.gait` is "bruiser". So a style changes the spark, the edge and the rite, not the stance or run (decisions log, 2026-12-02).
- **Grafts.** A sword move can host a graft, a small thorn rider. See [[Thorn powers]].
- **Default weapon.** A new character starts with the Marchwarden (a longsword). `Outfit.default` sets `weapon = "marchwarden"` in `src/ReplicatedStorage/Demo/Outfit.luau`. The Hall's `begin` in `src/StarterPlayer/StarterPlayerScripts/DemoClient/Hall.luau` uses that default for a fresh character. Only if the saved weapon is missing from `DemoConfig.WEAPON_IDS` does it fall back to `DemoConfig.WEAPON_IDS[1]`, which is also `marchwarden`.
- **In the hand and sheathed.** Swords carry their own grip, offset and sheath attributes (`src/ReplicatedStorage/Demo/Outfit.luau`).

> [!warning] Superseded (2026-11-23)
> Was: "put away, they ride at the hip or back." Now: when sheathed, the blade is slung on the back and drawn over the shoulder. That is the Soldier's Guard blade, and greatswords are always drawn from the back (`DemoConfig.STYLES`). High Guard, Low Guard and Flourish wear it at the hip, as set per style in `Outfit.luau`. The draw is animated and played backwards to sheathe. See [[Decisions log]].

## Status
> [!warning] Superseded (in code by 2026-12-07)
> Was: "Sword and Rondel is being moved out of the martial kit." Now: it is a normal weapon in `DemoConfig.WEAPON_IDS` and `DemoConfig.WEAPONS.swordrondel`, with its counter intact. See [[Decisions log]]. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Kept by the owner.
- Cleanup (daily run 2026-12-14): the unused local `bladeOf` in `src/StarterPlayer/StarterPlayerScripts/DemoClient/SwordFx.luau` was removed. Nothing in that file called it. Why: dead helpers make the effect code harder to follow. Checked: offline compile, release flags and vault check pass.

## Open questions
- Can devs switch the weapon in the [[Dev panel]]? No weapon control was found in `src/StarterPlayer/StarterPlayerScripts/DemoClient/DevPanel.luau`, only the sword style.
- `VineBlade` is named in this note's aliases and in a comment in `src/ServerStorage/DemoTools/AnimBuilder.luau`. No module of that name was found in `src/`. Is it still in the game?

See also: [[Assets and 3D clothing]], [[Combat and parry]], [[Paths]], [[Movement]], [[Thorn powers]], [[Customisation hall]].
