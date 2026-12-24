---
tags: [system, progression, rolls, shop]
aliases: [Rolls, Bloodline, Spins, Seeds, Bloodline spins]
---
# Races and rolls

## What it is
The bloodline spin system. A player plants **Seeds** (one spin each) to roll four layers: **Race**, **Ancestor Echo**, **Traits** and **Bloodmark**. The server rolls each result, saves it, and only then shows it. The player then keeps, stores or throws away the result. Bought Seeds, the Seedbed save slots and Shards are the only parts linked to Robux. They are meant to add spins, never better odds.

## Controls
| Key | Action |
|---|---|
| Space | Spin, on the spin page (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Bloodline.luau`). On a repeat spin, Space also skips the reveal (`DemoClient/Ledger.luau`) |
| Esc | Close, choose later or go back (`Bloodline.luau`, `DemoClient/Menu.luau`) |
| M, or the Menu button | Open the menu. It has a Spins button (`DemoClient/Menu.luau`) |
| 1 and 2 | Art and Echo keys, as the README says. Not checked in code |
| USE IT, SAVE IT, Throw away | Result actions on the reveal (`Bloodline.luau`). SAVE IT needs a bought slot |

Spins are refused outside the Hall or a brazier, in a fight, in a Wall, or while hurt or downed. The check is `refuse` in `src/ServerScriptService/Demo/RollServer.luau`.

## How it works (high level)
- **Four layers.** Race (9 rows), Echo (12), Trait (28, of which 22 are live) and Bloodmark (16 looks, equal odds). Rows are in `src/ReplicatedStorage/Demo/Rolls.luau`.
- **Tiers.** Seed, Bud, Thorn, Bloom and Heartwood, from common to rarest. Each has a glyph and a colour (`Rolls.luau`, `TIERS`).
- **Base odds.** Race: Seed 18% down to Heartwood 4%. Echo: Seed 12% down to Heartwood 4%. (`Rolls.luau`, `ODDS`)
- **Pity.** A counter that guarantees a higher tier after enough spins. Race gets Thorn by spin 10 and Heartwood by 50. Echo gets Bloom by 20 and Heartwood by 50. Trait gets Thorn by hand 8 and Heartwood by hand 40. If the guaranteed tier is missing for you, it drops one tier. Pity counts free and paid spins alike. (`Rolls.luau`, `PITY`)
- **Server rolls.** One server `Random` rolls each result. It is saved before the client sees it (`RollServer.luau`, header and `spin`).
- **Traits.** A hand of 3 traits; you keep 1. The trait cap is 10 points, with one trait per family. Slots open at Eye 0, III and VI (`Rolls.luau`, `HAND`, `TRAIT_CAP`, `TRAIT_SLOTS`).
- **Lustrous.** A 4% chance on any race result. It changes the look only (`Rolls.luau`, `LUSTROUS`).
- **Shards.** Every spin gives something. You get 1 per spin, 4 per duplicate, 2 for a let-go and 1 per unpicked trait card. 60 Shards buys a result of your choice. Shards never buy a Seed (`Rolls.luau`, `SHARDS`).
- **Free Seeds.** A new life gives 3 Race, 2 Echo, 2 Trait and 1 Mark. Each Eye gives 1 Trait. Eyes III and VI give Race, and Eye V gives Echo. The first clear of a Wall gives 1. The daily Seed comes after 15 minutes (store 3). The weekly gives 1 Race (`Rolls.luau`, `FREE_SEEDS`). Rebirth is limited to once every 7 days (`src/ServerScriptService/Demo/Profile.luau`, `REBIRTH`).
- **Spend order.** Free Seeds are spent before bought ones (`RollServer.luau`, `spin`).
- **Seedbed.** Save slots that are bought only. Free players have 0. The maximum is 6 race, 6 echo, 10 trait and 10 mark. A full Seedbed does not change odds (`Rolls.luau`, `SEEDBED`; `RollServer.luau`, which says storage buys no luck).
- **Shop.** Prices are drafts in Robux, for example 49 for one race Seed and 219 for five, 99 for a slot and 149 for a theme. No Developer Product id is set, so nothing can be bought yet (`src/ReplicatedStorage/Demo/Rolls.luau`, `PRICES`; `src/ServerScriptService/Demo/Shop.luau`, `noPlant`, `noBuy`).
- **Daily cap.** At most 20 paid Seeds a UTC day. The code counts planted and bought together (`Rolls.luau`, `PRICES.dayCap`).
- **Sales switch.** The `Monetise` flag is unset, which means on in Studio and off on live servers. Players restricted by `ArePaidRandomItemsRestricted` get no bought Seeds. A receipt credits once per purchase, after the save is written (`Shop.luau`, header and receipt).
- **Race kits.** Each of the 9 races has one thorn power, one Art, a sword lean, a magic lean and mods. All are clamped to plus or minus 4 points. Scion is the top tier (`Rolls.luau`, `RACES`, `KEY_CAPS`).
- **Echoes.** Stir at the start, Wake at Eye III and Speak at Eye VI. Echoes are silent inside a Wall (`src/ServerScriptService/Demo/Echoes.luau`).
- **Grafts.** Chosen, never rolled. There are 8 kinds. Slots open by realm: 1 at II, 2 at IV, 3 at VI and 4 at VIII (`src/ServerScriptService/Demo/Grafts.luau`, `Rolls.luau`, `GRAFT_SLOTS`).
- **Slows and roots on one body (2026-12-24).** A body carries one slow at a time. The deeper one now holds while it lasts, and whatever a longer, weaker one has left follows it. Before, the newest always won: Corvin's 10% slow landed 0.02 s after Rootgrip's root on the same riposte and ended the root at once, and a Snag or Wren's caltrops could free a body held by Halo Shackle. A second root on an enemy also no longer lets it walk when the first one ends. Checked by running the module offline against stubs; not tried in Studio. Code: `deeper` and `slow` in `src/ServerScriptService/Demo/Echoes.luau`.
- **Rootfather's Line.** An owner-only kit, granted server-side by UserId in `src/ServerScriptService/Demo/Line.luau` (the value is not repeated here). It is never a save key, a roll result, an odds row, a Seedbed entry or a shop item. It skips the Path Choice, has public PvP with no bleed-out, and its rolls are for testing only.
- **Permadeath.** A wipe keeps the bloodline (`bl`) and the Line (`line`), but not grafts (`src/ServerScriptService/Demo/Profile.luau`, `SURVIVES`). See [[Permadeath and saves]].

## Why
- The owner wants rolls to stay fair. "Paid Seeds = free Seeds: same pools, same odds, same pity." (2026-12-02, [[decisions]].) Never sold: luck boosts, rate-ups, pity skips, a chosen result, raw stats, death protection or the Line.
- Seedbed: "no free slots, bought ones are the only storage." (2026-12-02, [[decisions]].) Saving a result needs a bought slot.
- The old spin screen was "too complicated ('I don't understand anything')." (2026-12-02, [[decisions]].) The owner approved the Blood Ledger with "Yes build it." (2026-12-03, [[decisions]].)
- Rejected: free Seedbed slots (replaced), a world banner for Stained (replaced by UI only) and a flat 1-in-N chance for paid rolls.
- Trade-off: Shards cost one flat price, 60, "so free play reaches each one." A simulation says a full Heartwood build wins 45 to 53% against Seed builds, and Ashgraft leads at 57% at realm IV (2026-12-03, [[decisions]], simulated).

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Built: the roll build (R0 to R4, R6 and R8) was saved as v153 (2026-12-02, [[decisions]]). The Blood Ledger screen was saved as v233 (2026-12-03).
- Parked: the owner said "ignore spinning section for now" (2026-12-03). The look redo (P8c) is stopped and waits for the owner (`docs/Working notes/UNFINISHED.md`, 2026-12-05).
- Switched off: Monetise is off on live servers and no Developer Product ids are set. Publishing needs the owner's explicit OK (2026-12-02, [[decisions]]).
- Docs disagree: the README says the daily cap is "20 bought Seeds planted per day". The code (`Shop.luau`, `noPlant` and `noBuy`) caps bought and planted Seeds together, at 20 a UTC day. The decisions say "20 paid spins a day".
- Docs disagree: `RollServer.luau` `spin` says "Trait hands open in a later update" for layers other than PLANT. PLANT includes trait, so that text can never be reached. Trait spins are live.
- Docs disagree: a comment in `Rolls.luau` says the sword and magic leans "show Sleeping until" P3 and P5 land. The decisions say P3 (v244) and P5b (v265) are built. Not checked whether the leans still sleep.
- Docs disagree: the README does not mention the Rootfather's Line. The decisions and the code describe it in detail.

## Open questions
- Should the spin screen stay open when the player is hit or killed in the open world? (`docs/Working notes/UNFINISHED.md`)
- The death text says "You begin from nothing.", but spins stay. Which is right? The owner has not decided. (`UNFINISHED.md`)
- Every exchange costs a flat 60 Shards, and Ashgraft leads the simulated field. The tuning is open. (2026-12-03, [[decisions]])
- Bloodmark names, Echo tells and builder-drafted race looks are not settled. (`UNFINISHED.md`)
- The spin screen copy is too small: skill texts shrink to 20 px, and there is no 1920x1080 view yet. (`UNFINISHED.md`)
- The lead's defaults were built: the Line fights in public, rolls survive the second death, and 20 paid spins a day. The owner's sign-off on each is not recorded. (2026-12-02, [[decisions]])

See also: [[Permadeath and saves]], [[Customisation hall]], [[Thorn powers]], [[Progression and Walls]], [[Server Authority]], [[Glossary]], [[Open items]], [[Decisions log]].
