---
tags: [record, decisions]
aliases: [Decisions, Decision log]
---
# Decisions log

Newest first. One entry per owner decision, summarised from the owner's raw record, [[decisions]], which keeps the full wording. If a vault note disagrees with this log, the log wins on intent and the code wins on behaviour: flag the disagreement in the note. If this log disagrees with [[decisions]], the raw record wins.


## 2026-12-07 — Balance by real 1v1; spell swaps; Star 8 cataclysm; critic pass
- Magic against sword balance is judged by a real-player 1v1 playtest, not the bot gate (bots swung 0.00 to 0.79 on the same numbers). Magic spells can be swapped in the Z, X, C and V slots anywhere, including from the open Grimoire, but never in combat (checked on the server).
- Star 8 magic impacts are a cataclysm: crater, glowing fissures, heaving floor slabs, dust column, wide shockwave, a brief sky dim and a big shake. Cosmetic only; tells, damage and hit radius do not change.
- Magic visuals get an anime and manhwa-fan critic pass after each build, and its suggestions are followed within the standing rules. (these owner lines sit under the 2026-12-06 heading) Source: [[decisions#Grimoire windup sound; SA lag gate (owner, 2026-12-06)]].

## 2026-12-06 — Magic balance before the 1v1
- The first 1v1 playtest was moved ahead of magic balance, then the original order came back the same day: magic balance first.
- Magic balance may use levers M1 to M3 from `magic_balance_plan.md` if the spec's number knobs fall short. M1: a Halo-held target cannot start a new parry, only hold guard. M2: a held guard no longer stops Halo's hold, but only together with M1. M3: spells get the opening bonus, still capped at 30. M4, M5, L1 and L2 still need the owner. Source: [[decisions#Grimoire windup sound; SA lag gate (owner, 2026-12-06)]].

## 2026-12-06 — Grimoire windup sound; SA lag gate
- One windup sound per root (fire, frost and so on), not per spell. The windup must not show which spell is coming; the release carries the spell's identity.
- The Server Authority lag gate is 100 ms one way (200 ms round trip); 200 ms one way is out of scope, and motes at 200 ms are accepted as unanswerable. Rays aim freezes 0.25 s before release (`AIM_COMMIT`), and the defender grace cap stays at 0.2 s (`REWIND_CAP`).
- Source: [[decisions#Grimoire windup sound; SA lag gate (owner, 2026-12-06)]].

## 2026-12-06 — Grimoire gates magic
- Magic abilities work only while the Grimoire is equipped. This is wired after the Grimoire is done and after Server Authority.
- Magic players keep the base sword moves but can never reach the sword path: no sword Walls, ledger, sword grafts or signature technique. Only the Rootfather's Line is a sword mage. The "Magic Swordsman" trait is an idea only and is not built or designed in.
- Every spell gets full-body casting movement, and animations and VFX are made in Blender. The release frame still equals the spell windup, so the tell stays readable. Source: [[decisions#Grimoire gates magic; spell movements; Magic Swordsman (owner, 2026-12-06)]].

## 2026-12-05 — Reflection That Casts recolour
- The owner found the room "too blue and ugly". The new palette is warm pearl and champagne gold, with an apricot-to-rose sky and a mint glowing pane, so it stays distinct from the other magic rooms.
- Amber and obsidian is kept as the runner-up option. Saved as v289. Source: [[decisions#Reflection That Casts recolor (owner, 2026-12-05)]].

## 2026-12-05 — Protocol v2 saved
- Protocol v2 fixes were saved as v285 after the lead's own exact PvP check and a compile of 129 scripts with no failures.
- Magic rooms V to VIII are built as files only; importing them waits for the P6 build after Server Authority. The owner still has to sign off the chain, as V and VI read calmer than IV at Entry. Source: [[decisions#Protocol v2 saved (2026-12-05)]].

## 2026-12-05 — Protocol v2: lean mode ends
- The owner said "initiated vfx overhaul protocol v2". Full tests and adversarial reviews are back for all work.
- The first full run covers VFX-A, VFX-B, DV2 and the Line path fixes that were built in lean mode. Source: [[decisions#Protocol v2: lean mode ends (owner, 2026-12-05)]].

## 2026-12-04 — Lean testing mode
- The owner's usage limit was tight, so the fewest tests run for now, while the art stays high quality.
- Skip adversarial reviewers and extra test rounds. Keep only the lead's own 2-player PvP check and compile check before each save. The full suite returns when the owner says "initiated vfx overhaul protocol v2". Source: [[decisions#Lean testing mode (owner, 2026-12-04)]].

## 2026-12-04 — Magic VFX and SFX overhaul
- The owner found magic visuals too plain. They should be flashier and feel like a legendary fight, getting cooler with the mage's level, with custom assets only (no free assets).
- Lead rules: every PvP tell stays at least as readable at every tier. A higher tier means a cooler look and sound only, never more information or less counterplay. Effects are never tied to paid spins, and each cast has a budget for mid-range PCs.
- Stage VFX-A (files, beside DV2) and stage VFX-B (Studio wiring after DV2 is saved, before SA). Source: [[decisions#Magic VFX + SFX overhaul (owner, 2026-12-04)]].

## 2026-12-04 — Owner call L: wait for Server Authority
- The owner chose option 3: rays keep the P5d design, and magic is re-gated after the Server Authority stage with real netcode.
- Options 1 (block-only rays with a longer tell) and 2 (a charge needs the target in the cone) are not used unless the SA bouts still fail. Source: [[decisions#Owner call L: wait for Server Authority (owner, 2026-12-04)]].

## 2026-12-04 — P5d saved: rays aim at release, magic still closed
- Owner call H1 is built: release aim within 35 degrees of the press aim, release fixed at press plus windup, and player hits land after the target's half ping (capped at 0.12 s). Shipped knob values were reverted.
- Balance gate 8.3 is still not met: lag swings magic from 0.18 at 0 ms to 1.00 at 200 ms, and the knobs cannot fix both ends. `PATHS_OPEN.magic` stays false. Source: [[decisions#P5d saved v272: rays aim at release, magic still closed (2026-12-04)]].

## 2026-12-04 — Dev panel grants
- Devs can give themselves spins from the dev panel. Everything else is set only through console hooks (DevProg verbs: path, realm, insight, root, Wall open and rest, counters, Ember and health, grafts, Echo, race, seeds and shards).
- Built as stage DV2, after P5d and before SA. The gate stays server-side: Studio, or a dev list of the owner's UserId plus a DEVS list. Dev spins are free and never touch the paid path or real Robux. Source: [[decisions#Dev panel grants (owner, 2026-12-04)]].

## 2026-12-04 — Blender restart allowed
- The owner allowed a restart of Blender, and reconnecting it to the MCP, if it closes. This replaces the old "never use the owner's open Blender" rule for restarts and reconnects.
- Room builds still default to a separate background Blender. Source: [[decisions#Blender restart allowed (owner, 2026-12-04)]].

## 2026-12-04 — Server Authority adopted
- The owner said "Yes use server authority". PvP netcode moves to Roblox Server Authority (live, opt-in), with BindToSimulation for swing, block, parry and dodge.
- Also: opponent prediction in duels, the game's own server hit history (no native rewind yet), GetCameraState for aimed spells, and Spherecast sweeps with ExcludeInstances filters.
- The gate is the plain PvP numbers, every Wall bot and the magic bouts holding after the switch, plus 0, 100 and 200 ms lag rows. The old path stays behind one switch until it passes. Source: [[decisions#Server Authority adopted (owner, 2026-12-04)]].

## 2026-12-04 — Rays aim at release
- Owner call H: a ray re-aims at release (the cursor or the locked target), not at the key press.
- Then the 8.2.4 bouts are rerun with bots that use the client spell lock, and 8.3 is closed (balance band, Wall III no-hit). Magic opens only if 8.3 holds. Source: [[decisions#Rays aim at release (owner, 2026-12-04)]].

## 2026-12-04 — P5c: magic stays closed
- Balance gate 8.3 is not met: magic IV sits at about 0.35 to 0.38 against sword IV in scripted bouts, and the spec's knobs did not reach 45 to 55%.
- The likely cause is that rays aim at the key press, so a sidestep dodges them. Magic is not stronger than sword, so the "not stronger" rule holds. Source: [[decisions#P5c: magic stays closed (2026-12-04)]].

## 2026-12-04 — P5 magic path saved, still closed
- Built to the P5 spec with all owner-call defaults. `PATHS_OPEN.magic` stays false until 8.3 holds (balance band 45 to 55%, lag test, Wall IV clears).
- A finding to hide the Study answer key from the client was rejected: the worst case is +25 Insight once per spell for a cheater. Source: [[decisions#P5 magic path saved as v265, still closed (2026-12-04, not published)]].

## 2026-12-04 — P4 saved
- PC only: technique cards with key chips and counter lines are on the Menu's Cards page, built from server tables so no numbers are copied.
- Touch and gamepad slots were skipped, as the owner said PC only. The Avatar Joint Upgrade does not touch the R6 rigs, so no setting was flipped. Source: [[decisions#P4 saved as v249 (2026-12-04, not published)]].

## 2026-12-04 — P3 saved: sword realms II to IV
- Sword realms II to IV are in: Tempered, Ember Breath (B), Kindled Blade, leans, Flare Edge, Form Ledger, grafts and counters. Walls III (First Kindled Blade) and IV (Ashen Reflection) have their Blender rooms.
- Applied in review: a failed try rests at least as long as it ran, so stalling no longer hides from PvP. Wall IV phase 3 needs two pane step-outs.
- Kept as spec, with owner calls left open: the PvP 1.12 clamp for everyone, the check as a PvE tool only, and Kindled x1.08 under the 0.7 strain cap. Source: [[decisions#P3 saved as v244 (2026-12-04, not published)]].

## 2026-12-03 — Blood Ledger built
- The new Blood Ledger draws the spin screen. The Bloodline main, result and Perks pages use it, and the other pages keep the old look under a dark wash.
- Rolls, odds, prices and remotes are unchanged. Skip-to-result depends on a repeat spin, never on payment, so it is not pay to win. A review finding for a minimum UI scale was rejected, as the game is PC only.
- 37 images were uploaded to the owner's account and all were approved. The only beta used is ParticleEmitter2D. Source: [[decisions#Blood Ledger built, saved as v233 (2026-12-03, not published)]].

## 2026-12-03 — Beta features allowed in Emb
- The owner said this is a developer world and to go ahead with beta features, as the game will not be beta by the time it is done.
- Emb builds may use Studio betas and the newest documented APIs. Each build report lists the betas it uses, for the review before the public game. Source: [[decisions#Beta features allowed in Emb (owner, 2026-12-03)]].

## 2026-12-03 — Blood Ledger approved
- The owner approved the Blood Ledger spin screen: "Yes build it", with tweaks the lead may choose.
- Lead's tweaks: click or Space skips to the result on repeat spins, every clickable item clears its hover, key hints are shown (Space spins, Esc closes), small labels get more contrast, and the drop light and ribbon tail are fixed.
- It is built in Studio after PC, replaces the spin screens' look, and closes the screen on damage. Source: [[decisions#Blood Ledger approved (owner, 2026-12-03)]].

## 2026-12-03 — P8a and P8b saved
- The finished Blender rooms are in: Thicket, Hedge, Meditate brazier and Hall. The Ember Core and sigil wait for a stud-scale re-upload.
- Light is "cold world, one warm thing": exposure 0.5, bloom 0.35 / 16 / 1.4, SunRays off, saturation -0.3, and effect lights capped at 1.5 (tells 4, unblockable 6).
- Wall bots are unchanged within noise, and PvP numbers are unchanged. Source: [[decisions#P8a and P8b saved as v213 (2026-12-03)]].

## 2026-12-03 — PS2 saved
- Health never comes back by itself. Resting at a brazier, out of a fight, fills health and flasks; the next use meditates.
- A new body at the title is held, protected and out of the way for up to 120 s. A key press, a combat act or a grip ends that early and leaves 5 s.
- Reset uses the same out-of-fight check as resting, since it had been a free exit from a PvP fight. A failed load kicks the player outside Studio and never saves. Source: [[decisions#PS2 saved as v199 (2026-12-03)]].

## 2026-12-03 — P8 The Look
- Finished Blender Wall models go into the game once the Walls are done; unfinished ones are skipped. Embermarch gets its own style, ambience and UI, and a whole-game UI restyle is a yes, with pictures first.
- The owner says the spin screens' look is "too ai, its too simple and vibrant". The look is redone; rules, odds and prices do not change. Two directions are shown as pictures for the owner to pick.
- The owner wants a video preview before the spin-screen build, and no game build before a yes. Source: [[decisions#P8 The Look (owner, 2026-12-03)]].

## 2026-12-03 — PS1 saved
- Skeleton, Vennar Soldier (Raider) and Grey Knight pads are open to everyone; the rest stay dev only. Foes from open pads keep to a 35-stud leash and go home.
- Every foe's blow needs a clear line; before, only Wall foes had this. LMB, F, RMB and 1 draw the blade first, then act.
- Invisible walls were added at the map edge, as a fall there had counted as a real death. Source: [[decisions#PS1 saved as v195 (2026-12-03)]].

## 2026-12-03 — WG saved
- In a Wall, one charged heavy takes at most half a foe's health and 30 strain, and a free foe facing you meets it on its guard. Ripostes are not capped.
- Wall II allows at most 3 foes alive (was 4). Its clock runs only while you block, parry or take blows, and 3 s outside the gap fails the try. The Wall I limit is 120 s.
- PvP blows, rites and ripostes refuse meditation for both players for 20 s. Striking, riposting or gripping ends spawn grace. Source: [[decisions#WG saved as v188 (2026-12-03)]].

## 2026-12-03 — ST saved
- Inside a Wall everyone has the same kit: rolls, race, Nature and Art sleep. Thornlash reaches 8, Ember 60, and flasks 1 (Wall I) or 0 (Wall II). Trial foes run 19 beyond 8 studs.
- The first pass of a new Wall clears the Stain. A Scar needs a real try (blows blocked or parried): 60 s rest with a Scar, 180 s without. No new Scar is taken while Stained.
- A death inside a Wall, or on the way home, is never a real death. The owner wants the dev panel to fill hits and blooms, win a Wall and finish a realm, for Studio or the owner only. Source: [[decisions#ST saved as v175 (2026-12-03)]].

## 2026-12-03 — Keep the P3 defaults; playable first; PC only
- The owner keeps all 11 defaults in `pc_p3_spec.md` section 11, parks the spinning section as built (v166, unreviewed), and sets the order to ST, PC, P3.
- Focus is on the playable loop first (fight, climb, Walls, death and saving), before art swaps and polish.
- The game is PC only: no touch buttons, phone layouts or phone tests, and no gamepad binds, focus or tests in new work. Existing gamepad code is left alone. Source: [[decisions#P3 (sword path) started (owner, 2026-12-02)]].

## 2026-12-02 — Spin system landed
- R0 to R4, R6 and R8 are in the place. The lead's two-player check passed: light 100 to 72.4, blocked lights 60.72 strain and chip, guard break, and no errors on the server or either client.
- Pay-to-win audit (simulated): a full Heartwood build wins 45 to 53% against Seed builds. Any one chosen race, Echo or live trait comes within two weeks of free play if all daily Seeds go to that layer. All 18 review findings were fixed.
- Monetisation is off on live servers and the product ids are placeholders. Open: every exchange costs a flat 60 Shards, and Ashgraft leads the simulated field at 57% at realm IV. Source: [[decisions#Spin system landed, saved as v153 (2026-12-02, not published)]].

## 2026-12-02 — P3 (sword path) started
- The owner said "Now start with p3". P3 needs the Path Choice (PC), which sits on the Stained and Wall fixes (ST).
- The lead's order: the P3 and PC specs and the Blender rooms first, with no Studio writes. Then, in Studio one at a time: the spin screens and private stain, ST, PC, then P3. Source: [[decisions#P3 (sword path) started (owner, 2026-12-02)]].

## 2026-12-02 — Spin screens approved; paid save slots
- The owner likes the simple spin screens and wants them built, with the spin as cool as possible and a breathing background. The animation never fakes a near miss: the result is picked by the server before the spin starts.
- No free saving. Saving needs save slots bought with Robux, at a fixed price and never random. Free players have 0 slots, which replaces the free Seedbed slots. Anything already in a free slot stays usable and is never deleted.
- Lead's defaults: USE IT replaces the old result, which turns into 2 points at every rarity, and the button says so. SAVE IT shows only to slot owners. "Choose later" stays. Slots sell storage, not power, so a saved item can only be swapped in at the hall or a brazier. Source: [[decisions#Spin screens approved; animation; saving needs paid slots (owner, 2026-12-02)]].

## 2026-12-02 — Stain is UI only; spin screen remade
- The physical banner in the world is removed. The Stain is UI only, shown on the health banner and seen only by the player who died. The server does not send it to other players.
- The rolling system UI is too complicated ("I don't understand anything") and is remade from scratch. The lead kept the default that Scars sleep while Stained.
- A running roll stage adds only the plain controls it needs to test. The lead rebuilds the whole screen after the roll build, and the policy parts (odds before purchase, gating) must still exist. Source: [[decisions#Stain is UI only; the spin screen gets remade simpler (owner, 2026-12-02)]].

## 2026-12-02 — Magic realm names and Stained docs
- The lead named the magic realms, as the owner delegated it: III Lone Lantern, IV Noonglass, V Illumined Page, VI Rose Window, VII Thousand Lanterns and VIII Skywoven.
- The Stained clear ships only with or after fixes 1 to 8 in `walls_difficulty_audit.md`; until then the Walls are cheesable. Live gaps to fix: `Walls.refuse` ignores `BlowAt`, Eye and Wall Seeds repeat every life, and every wipe gives Rebirth Seeds.
- Lead's defaults: a stain taken at Eye VIII stays for that life, Eye and Wall Seeds pay once per account, and Rebirth Seeds come at most once every 7 days. Source: [[decisions#Magic realm names and Stained docs landed (2026-12-02, docs only)]].

## 2026-12-02 — Stained, pure-skill Walls, Line default
- The first-death state is called Stained (the Stained Banner is its mark). Being Stained is your last life. You clear the stain by breaking through your next Wall that you have not passed yet; re-running an old Wall does not clear it.
- Walls are broken through by pure skill, so they must be hard but fair: telegraphed, with no random one-shots and no stat checks. Nothing rolled, bought or raced gives an edge inside a Wall; only your path and earned techniques count.
- The Rootfather's Line skips the Path Choice and keeps both paths (the lead's default). Source: [[decisions#Stained, pure-skill Walls, Line default (owner, 2026-12-02)]].

## 2026-12-02 — One path per life: sword or magic
- A player follows only one path per life, sword or magic, never both. Everyone starts on the thorn root (realms I and II, with the Thicket Test and Hold the Hedge Walls).
- At Eye II, a grand choice in the Inner Hall locks sword or magic for that life. A permadeath wipe frees the choice for the next life. The thorn path merges into the chosen path, and only the Rootfather's Line keeps the full thorn path.
- A race's lean for the path not chosen sleeps, and its card says so. Plan 4.4 "More than one path" and Remembered Walls across paths are dropped. Source: [[decisions#One path per life: sword OR magic (owner, 2026-12-02)]].

## 2026-12-02 — Rolls must not be pay-to-win
- Paid Seeds are free Seeds: the same pools, odds and pity. Paying only makes spins come sooner. There is no paid-only race, Echo, trait or graft; looks and Seedbed slots are the only paid-only things.
- Never sold: luck boosts, rate-ups, pity skips, a chosen result, raw stats, death protection or the Line. Shards from any spin buy any result directly, so every chase has a free end.
- A rarer tier is not stronger, and every race nets +4/-4. A Heartwood build must not beat an equal-skill Seed build in the PvP harness. Paid spins are capped at 20 a day, and a pay-to-win audit runs after the roll build and before any save. Source: [[decisions#Rolls must not be pay-to-win (owner, 2026-12-02): hard rules for every roll stage]].

## 2026-12-02 — Permadeath landed
- Built to the permadeath rules. Combat logging counts as a death: leaving while downed, or leaving within 20 s of a blow from a foe, a missile or a player.
- In Studio, a leave counts only when `ReplicatedStorage.Demo` has the attribute `CombatLogTest` set to true, so stopping a test cannot wipe the owner's test save. Live servers are unchanged. Dev wounds and the PvP heal are gated to Studio or the owner.
- Owner call left open: switch the DEVS list from usernames to UserIds, since a renamed name could be taken by someone else. Source: [[decisions#Permadeath landed, saved as v120 (2026-12-02, not published)]].

## 2026-12-02 — Race and roll design landed
- The winner is the fairness-first proposal, with lore and revenue ideas grafted in (`race_lineage_plan.md`). Four roll layers: Race (9), Ancestor Echo (12 students), Traits (28 passives, a hand of 3 then pick 1, max 10 points) and Bloodmark (looks only).
- The Rootfather's Line (Hollin Ardent) is owner-only by UserId and is never in any table or shop.
- The build uses the plan's recommended answers: the Line fights in public with caps, rolls survive the second death, Nature stays a free pick, the thorn curve for non-Line players is capped at x1.4, and there are 20 paid spins a day. Source: [[decisions#Race and roll design landed (2026-12-02): races/race_lineage_plan.md]].

## 2026-12-02 — Combat openings, P2 and hall cards
- Combat phases 0 and 1 are in: a feint glint on the real blow, matching server and client locks (latency 0.12 s), NPC rank and realm, a gold opening rim, and counter-hits (x1.1 damage, x1.5 posture, one flinch).
- P2 adds the Ember Core and sigils in the Wall reward moments and the Inner Hall, with realm vitals (Ember max x1.5 at I) and a PvP cap that lasts 20 s after the last PvP blow. The hall's Powers tab shows technique cards per slot.
- The review found 12 issues, all majors fixed, and two-player PvP passed. Owner calls left open: the counter early allowance (0.25 s), the fixed 0.12 s lock grace, the shortsword windup, the Eye title list against realm names, a confirm summary in the hall, a compact phone card (later dropped: the game is PC only, see the 2026-12-03 entry), and thorn traits uncapped in PvP. Source: [[decisions#Combat openings, P2 and hall cards landed, saved as v115 (2026-12-02, not published)]].

## 2026-12-02 — Thorns are the beginning of all
- The owner says thorns are the root of all power. The First Patriarch of the Thorns was a gold-level sword mage who gave everyone their magic and sword powers.
- Exactly one developer race keeps the full thorn kit (the First Patriarch's line), and only the owner holds it. Thorn is woven into magic and swords for everyone else, without overshadowing them.
- A rolling system for monetisable things (race, ancestor and passive abilities) lives in the customisation menu. Paid random rolls are a high risk the owner accepts, so the roll system is built once the design lands, with the policy gating kept (odds shown, PolicyService checks). Publishing still needs the owner's OK. Source: [[decisions#Thorns are the beginning of all; races and rolls (2026-12-02, design first)]].

## 2026-12-02 — Permadeath rules
- Owner: permadeath means starting from zero after dying twice. The first death gives a Stained Banner, a lasting mark. A second death while holding it is permanent, and the save goes back to zero. The dev panel gets an option to turn permadeath off.
- Lead's defaults until the owner decides otherwise: "zero" is a fresh profile (realms, Eyes, counters, Walls, Scars, loadout and the one-time customisation all reset, back to the hall). Being downed and revived is not a death, and going down inside a Wall fails the Wall but is not a death.
- The Stained Banner never clears by itself; this default was replaced later the same day. Every asset built from Roblox parts is to be remade in Blender once Blender is open again. Source: [[decisions#Permadeath rules (2026-12-02)]].

## 2026-12-02 — P6 art direction
- Every realm must be highly detailed, ethereal and grand: particles, floating debris, or a French Renaissance art style.
- New detailed objects for each realm are made in Blender. The direction is noted in `progression_plan.md` under the build roadmap. Source: [[decisions#P6 art direction (2026-12-02)]].

## 2026-12-02 — PvP always on
- Owner: "Pvp always on, as this is a perma death rogue like game." PvP stays on everywhere, the opt-in PvP flag is dropped, and the vitals PvP cap stays.
- At the time, permadeath was not built, and what a death takes (realms, Eyes, loadout, Scars) was an open owner call. Source: [[decisions#PvP always on; the game is a permadeath roguelike (2026-12-02)]].

## 2026-12-02 — Progression P1 landed
- P1 covers the thorn path from 0 to II: Profile v2 with progress, a session lock and a version guard; Progress counters (landed, banks, Low, High, Peak); and Walls (Thicket Test, Hold the Hedge in Inner Hall pockets, a 3-minute cooldown, Scars), with the client Realm and Walls. Spec and tests are in `progression/build/`.
- The technique card component, the Ember Core and the winged-eye sigil are not wired in yet. The perception gap has its first slice.
- Checked before save: NPCs attack through the real dev spawn, PvP blows, guard chip and guard break work for two players, PvP does not raise thorn counters, and there are no script errors. Source: [[decisions#Progression P1 and three side slices landed, saved as v109 (2026-12-02, not published)]].

## 2026-12-02 — Walls rule
- No two Walls are the same. Each has its own place, core mechanic and twist.
- Every Wall must be cooler than the one before it: bigger stakes, scene, effects, sound and reward moment. Source: [[decisions#Walls rule (2026-12-02)]].

## 2026-12-02 — Rules lifted for progression
- The owner said yes to lifting the "no new abilities or items" rule.
- The skill tree and Star climb come back as the realm progression. `progression_plan.md` is the build target: magic roots and spells, sword realms, thorn realms, walls as mental worlds, and the Ember Core. Source: [[decisions#Rules lifted for progression (2026-12-02)]].

## 2026-12-02 — Review fixes: saves and the hall
- The Profile key is fixed per player (the schema version is kept only in the data). A write waits for any write in flight instead of dropping it, and BindToClose waits for writes in flight. A save from a newer version loads memory-only, so it is never downgraded.
- Hall: InHall is set last in spawnBody, `Hall` is refused once made, capes are checked on the server, and combat events are ignored in the hall. A stale saved choice falls back to the clothes set's default.
- Reset is refused while hurt, so there is no free heal out of a fight. Thorn cast power and Rooted Drop read the chosen Nature. Owner to decide: whether each style's own stance shows in play, and whether Natures get their own colours. Source: [[decisions#Review fixes: saves and the hall (2026-12-02), not saved]].

## 2026-12-02 — Reset in the player menu
- The player menu (opened with the Menu button or M) has one entry, Reset character, which asks for confirmation first.
- Code differs: `Profile.reset` keeps progress (`prog`), the stain (`death`) and the bloodline (`line`, `bl`); see [[Customisation hall]].
- The server refuses a reset in the hall, while downed, mid-confirm or while hurt, and allows one at most once a minute. It wipes the save and keeps the settings, clears origin, arts and thorn slots, puts style and Nature back to their defaults, drops anything carried, then respawns the body (back to the hall if the character was not made). Source: [[decisions#Reset in the player menu (2026-12-02), not saved]].

## 2026-12-02 — The customisation hall
- A character that is not made yet spawns on a dais in an enclosed hall (`workspace.Hall`, streamed Persistent). A made character spawns at the Testing Grounds as before. The hall has tabs for Look, Outfit, Weapon and Stance, and Powers, and every change previews on the player's body.
- The server checks each piece: outfit validation, weapons from the allowed list, sword style and Nature through `pick`, Arts from the known list and different from each other, and slots through setThorn. The hall is rate-limited and only works while the player is in it. `HallDone` marks the character as made and respawns the player at the Testing Grounds.
- Clothes sets are the old origins under neutral names, and choosing one sets the internal Origin. Players may wear any cape except Varek's and the Tusk's. The armour kit is NPC-only and is not offered. Source: [[decisions#The customisation hall (2026-12-02), not saved]].

## 2026-12-02 — Origins parked as a maybe
- **Origins scrapped for players but parked** behind `DemoConfig.ORIGINS_ON = false` (flip to bring them back). Players see no origin; NPCs still dress by theirs.
- **Everything open:** all Arts and all thorn powers, including the eight former signatures.
- **Thorn Nature (colour) and sword style are the player's own saved choices** (default Briar and Soldier's Guard); the finishing rite follows the style. Details in emb_notes/decisions.md.
- Source: [[decisions#Origins parked, everything open, style and Nature as choices (2026-12-02), not saved]].

## 2026-11-24 — Combat review fixes
- The server refuses Drink inside GuardBroken, a parried stagger or a hurt flinch, so no flask window opens on a snapped guard.
- No blow starts while the target is GuardBroken, whoever snapped it. The foe holds, faces you and waits a random 0 to 0.25 s. The owner kept this trade of a slightly later blow for no unanswerable hit.
- Heavy and charged hits freeze for their full tier on contact so the weight survives ping, and guard-break blows telegraph amber. Still open: in co-op, the Warden in the GuardBroken hold is a free punish window for the second player. Source: [[decisions#Combat review fixes (2026-11-24), not saved]].

## 2026-11-24 — Vine kit integrated, and a 10% speed-up
- 16 vine and thorn models were uploaded and swapped in, with the old spike and bloom models kept as `*_old`. Vines use pooled segment chains with a 3 ms build budget per garden. Backups of the old sources are kept in `emb_notes/backups/`.
- Owner: attacks and the normal walk feel too slow. Player sword swings (windup, active and recover, every weapon) go about 10% faster, and the normal walk about 8 to 10% faster with the gait rate following, so the feet do not skate. Enemy timings stay unchanged unless they share tables. This overrides the older "no light faster than today" line.
- Not saved at the time. Source: [[decisions#Vine kit integrated (2026-11-24), not saved]].

## 2026-11-24 — Kinked vines bug
- The bug: `Vines.lua` placed segments with the wrong offset sign, so off-axis pieces were pushed the wrong way, and the random roll made stepped kinks.
- The fix is to negate the offset (`-s.off`). The thorn briar and spike offsets must be checked for the same sign error. Source: [[decisions#Bug to fix after the vine run (2026-11-24): kinked vines]].

## 2026-11-24 — Combat design plan approved
- Owner answers: feints are yes (a heavy into a block is a feint and costs posture); rolls get 2 charges, lag-fair i-frames and a perfect-dodge reward; the per-blow cap is 55% of max HP; Barkplate is trimmed from arts, and Breaker matches its tooltip.
- Build in roadmap order (quick wins, variety, defence one verb per release, big), following the gates in section 4 of `combat_design.md`, after the vine overhaul run finishes in Studio. Source: [[decisions#Combat design plan approved (2026-11-24): emb_notes/combat_design.md]].

## 2026-11-24 — Vine and thorn models queued in Blender
- Real Blender-made vine and thorn meshes (stems, briars, spikes, the grapple vine and the Thornguard wall) in one bark colour, with bark textures and growth, lash and retract motion.
- Upload in batches, swap into the vine, thorn and server builds, keep the frame-budgeted builds, then test and save. Source: [[decisions#Queued (2026-11-24): vine/thorn model overhaul in Blender]].

## 2026-11-23 — Round 3 fixes, saved as v36
- Fixes landed: the heavy windup exploit, the light-chain cancel, the GuardBroken lockout, line of sight for blades and thorns, spawn grace with an aggro reset, the enemy spam read, the Thornguard plane bug, ragdoll skating, the pad spawn cap, the slide and Space+Q dash caps, the grapple arc and reel, the camera pitch clamp, a single thorn colour, and the animation loop-restart stutter.
- Blender made 46 new animations and 10 textures, which passed the guideline check. They were not uploaded, because Open Cloud refused the folder as not approved; the owner was asked to approve it.
- Still open: the 30-stud ClimbWall, AI with no fallback when it cannot reach a target, cast and boss-spawn hitches, Swim flapping at the pool lip, a wrong-type warning on an unreferenced asset, and a real 2-player PvP test. Source: [[decisions#Round 3 done (2026-11-23), saved as v36 (not published)]].

## 2026-11-23 — Status checkpoint
- emb was saved as version 21 (not published). The Round 2 run was cut off when the owner closed the Claude app, with 12 of 13 agents finished and no unsaved changes. Round 2 then finished and was saved as v26, with 24 retest failures left.
- Round 3 was then started (fix loop, Blender animations and textures, upload, integrate, final test). The Blender connection had timed out and the owner was reconnecting it. The PC was to be shut down after the save if the owner was away. Source: [[decisions#Status checkpoint (2026-11-23)]].

## 2026-11-23 — Round 2, after the first playtest
- Fixes: swim, slide and dash spam, the vault, grapple yanking and the vine look. Thornsight is a toggle that works only while crouched; the sword never vanishes (it is slung on the back when sheathed); there are no fog walls around bosses; the grip shows one cue at most; and the Rood hotbar is replaced with something simpler, keeping the banner health bar.
- Vines are one colour everywhere, with higher-quality models and VFX. Player movement and sword attacks are remade in Blender, for weight and realism, and uploaded to the owner's account.
- The combat feel is weighty and deadly: slower committed swings, few clean hits kill, posture and parry decide fights, and enemies punish spam. Every test round includes a game-breaker agent and a fluidity agent. Source: [[decisions#Round 2 (2026-11-23, after first playtest)]].

## 2026-11-23 — The emb reboot scope
> [!warning] Superseded in part (2026-12-02)
> Was: "no new abilities or items"; skill tree, Star climb, persistence and character creation dropped. Now: the rule is lifted and the realm progression, saves and the customisation hall are back. See [[Decisions log#2026-12-02 — Rules lifted for progression]] and [[Progression and Walls]].

- **emb is a barebones testing ground** for PvP/PvE movement, powers, abilities and NPCs. Source is oldwork; both places belong to the same owner, so old animation and asset ids work.
- **Thorn powers kept** on Z X C V with the Tab bank. Everything unlocked; no skill tree, seeds or prologue gate. Star (0-8) and origin set from the [[Dev panel]]. → [[Thorn powers]]
- **Thorn movement kept:** Rootdash / Petalstep, Rooted Drop, Vine Grapple / Swing, Ledge Snatch.
- **Movement kept** in full (walk to lock-on camera). → [[Movement]]
- **Combat core kept.** → [[Combat and parry]]
- **PvP added** by extending the combat referee; posture checked on the server. → [[PvP]]
- **Origin Arts (1/2) and Thornsight (hold K) kept**, Thornsight's story bits cut.
- **Sword and Rondel** moves out of the martial kit and becomes a normal weapon. **Sheathed = no attacks** (no brawling). → [[Swords]]
- **Slingpell, Missiles, ally squads (N), flasks kept.**
- **NPC AI kept whole.** Roster chosen. → [[NPC AI]], [[Enemy roster]]
- **Downed, backstab and NPC finishing grip kept.** → [[Downed and backstab]]
- **Assets kept;** Gallery models only as static props; testing grounds without town/folk markers. → [[Assets and 3D clothing]], [[Testing grounds]]
- **Loading screen kept** without world/teleport parts. → [[Loading screen]]
- **UI cut to the minimum:** hotbar, cooldowns, feedback, health and posture. **Stamina removed for now.** → [[UI]]
- **Dev panel (F2) kept, trimmed.**
- **Dropped:** martial arts, Rootspring, Canopy Glide, Thornstride wall-run, Tower Arts, Thornveil, Thornspan / VineWays, Weave Bridge, old Emberthorn rites, maps / world, teleporting, story, quests, dialogue, character creation, journal, skill tree, Star climb, economy, chores, hunger, persistence. → [[Out of scope]]
- **Rules:** no new abilities or items; never touch Shave a Dragon files. → [[Rules]]
- **Port rules** (same day): oldwork is read-only; dropped modules moved, not deleted; remotes unchanged except two dev requests (set Star, set origin); player posture on the server; players spawn in the testing grounds.
- Source for the Bring, Drop and Rules sections: [[decisions#Bring]], [[decisions#Drop]], [[decisions#Rules]].

## Background: earlier decisions carried over from the old game
These come from the old working notes (2026-10-14 / 15). They still shape the vision.
- **The thorn transforms, it does not multiply.** The owner asked for the powers to change form as you rise, not for new abilities. → [[Pillars#The thorn grows with you]]
- **No petals** on any power.
- **Excluded:** manhwa crescent slash arcs and red blood-ink strokes.
- **Garments the Deepwoken way:** rigid shells plus one swinging section; no clipping, no flicker.
- **Every structure modelled in Blender first.**
- **Capes calmed.**

See also: [[Open items]].
