---
tags: [system, magic, progression]
aliases: [Weave, Magic path, Grimoire, Spells]
---
# Magic and grimoire

## What it is
The magic path, called the Weave. A player takes it at the Path Choice instead of the sword ([[Paths]]). They carry a grimoire, a book with spell cards, and cast spells from a bar on Z X C V. Each cast costs Ember. The path is built but closed: the magic altar refuses anyone unless the root is allowed (`src/ServerScriptService/Demo/Walls.luau`), and only dev grants get through for now.

## Controls
| Key | Action |
|---|---|
| Z X C V | Cast the spell in that slot. In the reading view, place the chosen card in that slot |
| Tab | Turn the spell bar to the Weave bank |
| J | Take the grimoire out, or put it away. Magic path only, never mid-spell |
| L | Open the 3D reading view. Click a card, then a socket (or Z X C V). Right-click a socket to empty it |

## How it works (high level)
- **Roots.** `Weave.ROOTS_MVP` is `{ "ember", "sun" }` (`src/ReplicatedStorage/Demo/Weave.luau`).
- **Spells.** 16 rows in all, 7 live: Ember Mote, Sun Mote, Cinder Slug, Glintstep, Dawnlance, Kiln Needle, Halo Shackle.
- **Examples.** Ember Mote costs 6 Ember, has a 0.30 s windup and a 0.9 s rest, and deals 16 damage (12 in PvP). Halo Shackle costs 16 Ember, has a 0.40 s windup and a 12 s rest. It holds for 2.5 s (1.5 s in PvP), then the target is immune for 6 s.
- **Insight.** Each spell has its own Insight, 0 to 100. Below 100 the spell is Unsteady: its Ember cost is x1.25, and it can misfire. The misfire chance is 0.10 - 0.08 x Insight / 100. A third of misfires stagger the caster for 0.4 s.
- **Insight gains.** Strong use +3, reaction +2, a new Codex entry +15, a right Study answer +25. Gains are capped at 12 per spell per 60 s.
- **Study.** A quiz on one spell. A wrong answer locks that spell's Study for 300 s (`studyLock`, `src/ReplicatedStorage/Demo/Weave.luau`).
- **Reactions.** A hit leaves a root mark for 4 s. A different root landing on top sets off a reaction from the 8-row Codex (Ember, Thorn or Sun). The bonus is capped at 40% of the hit that set it off.
- **Aiming.** A ray re-aims at release, at most 35 degrees from the press aim. The aim freezes for the last 0.25 s of the windup (`AIM_COMMIT`, `src/ServerScriptService/Demo/Weave.luau`). A mote misses if its target is more than 3 studs from the aim point on arrival.
- **Server refusals.** The server refuses a cast with no book out. It also refuses swapping spells inside a Wall, or while in a fight.
- **Look tiers.** The grimoire look follows the public Star: 2 is T1, 3-4 is T2, 5-6 is T3, 7-8 is T4 (`src/ReplicatedStorage/Demo/Grimoire.luau`). Impacts scale with the tier.
- **Star 8 cataclysm.** At Star 8 the client adds a crater, glowing fissures, floor slabs, a dust column, a brief sky dim, and a shake out to about 70 studs. It is cosmetic only: damage, tells and hit radius do not change (`src/StarterPlayer/StarterPlayerScripts/DemoClient/WeaveFx.luau`, `src/StarterPlayer/StarterPlayerScripts/DemoClient/Debris.luau`).
- **Walls.** Magic Walls III "Sela's Lesson" and IV "Reflection That Casts" exist. Realm names (the lead's pick, delegated by the owner): III Lone Lantern, IV Noonglass, V Illumined Page, VI Rose Window, VII Thousand Lanterns, VIII Skywoven. Rooms V to VIII are built as Blender files but are not imported into the place. See [[Progression and Walls]].

## Why
- **Closed for balance.** On 2026-12-04 the balance gate was not met: magic IV won 0.35-0.38 of bouts against sword IV. So magic stayed closed.
- **Aim at release.** Owner call H: rays aim at release, not at the key press, because sidesteps were dodging press-aimed rays.
- **Lag broke the balance.** Under lag magic swung from 0.18 (0 ms) to 1.00 (200 ms). Owner call L chose to re-gate magic after [[Server Authority]]. The other options were block-only rays (option 1) and a cone-gated charge (option 2).
- **Only with the book.** 2026-12-06: "magic abilities can be used only while the Grimoire is equipped".
- **No sword path.** Mages keep the basic sword moves but "can never reach the sword path". "Magic Swordsman" is an idea only, and is not to be built.
- **One windup sound per root.** The windup must not tell the foe which spell is coming.
- **Casting movement.** Every spell gets full-body casting movement made in Blender. It is cosmetic only.
- **Judge by people.** 2026-12-07: balance is judged by a real-player 1v1, not bots, because "bots swung 0.00-0.79 on the same numbers".
- **Cataclysm is cosmetic.** Star 8 impacts are a cosmetic cataclysm, so the big effect never changes a fight.
- **Critic pass.** An anime and manhwa-fan critic pass follows each magic visual build.
- **Rejected: hiding the Study answer key from the client.** The worst case is a cheater gaining +25 Insight once per spell, which was judged acceptable.

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Built: the magic path in v265 (2026-12-04). The grimoire was wired in v339, so a book is required for casts. Impacts and the Star 8 cataclysm came in v404. The critic pass was v413.
- Closed: `DemoConfig.PATHS_OPEN.magic = false` (`src/ReplicatedStorage/Demo/DemoConfig.luau`). Not published; live was v382.
- Fix (daily run 2026-12-15): a spell impact's near-only camera shake no longer plays when the player has Reduced Motion on (`impact` in `src/StarterPlayer/StarterPlayerScripts/DemoClient/WeaveFx.luau`). Before, ReducedMotion skipped the Star 8 cataclysm, so a tier 4 hit fell through to the plain impact shake at its strongest (0.42 trauma up close). The cataclysm's slam and the spin screen's shake already skip Reduced Motion; the player's own shake setting still applies on top. Damage, tells and the rest of the impact are unchanged. Why: the v404 build left "ReducedMotion still gets the T4 shake" open. Checked: offline compile, release flags and vault check pass; not watched in Studio.
- Docs (daily run 2026-12-15): the README's spell-visuals paragraph called the Star 8 effect a "ground-break". It now describes the v404 cataclysm as `cataclysm` in `src/StarterPlayer/StarterPlayerScripts/DemoClient/WeaveFx.luau` draws it (bloom, cracks, slabs, dust column, gust, dim, shake to about 70 studs, once per viewer per 4.5 s), says it is cosmetic, and says Reduced Motion skips it. Why: this note listed the README wording as stale. Checked: vault check passes.

## Open questions
- Owner calls M4, M5, L1 and L2 for balance (M1 to M3 are allowed). Where raised: not recorded in the export; check [[decisions]].
- Does the magic path keep the full base-kit blade? Answered (2026-12-06): base sword moves only; see [[Decisions log]].
- Ember Mote has a 0.30 s windup. Does that fit the 0.40 s tell rule?
- Which Insight does the gate use? See `UNFINISHED.md`.
- Swapping: the decision says spells can be swapped "anywhere but never in combat". The server also refuses swaps inside a Wall. Which rule holds?
- Rooms V and VI read calmer than IV, against the cooler-chain rule.
- Star 8 slabs rise only 1.2-2.6 studs. The impact sound has not been tested by ear.
- Races name home roots "Vein" and "Mind" (`src/ReplicatedStorage/Demo/Rolls.luau`, `src/ReplicatedStorage/Demo/Grimoire.luau`). These are not in `ROOTS_MVP`. Unresolved.
- `UNFINISHED.md` still lists the 3D reading view as queued, but `src/StarterPlayer/StarterPlayerScripts/DemoClient/BookView.luau` exists on `main`.

See also: [[Paths]], [[Progression and Walls]], [[Thorn powers]], [[Combat and parry]], [[Server Authority]], [[Decisions log]], [[Glossary]], [[Open items]], [[decisions]].
