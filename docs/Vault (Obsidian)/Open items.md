---
tags: [record, open]
aliases: [Open questions, Questions for the owner, Todo]
---
# Open items

Things not yet decided or not yet finished. When one is settled, move it to the [[Decisions log]].

## Questions for the owner
### Powers
- [x] Should the powers that exist only as growths (Barbed Coil, Rootquake, Strangler Bind, Rose-Bloom Mine, Thorn Nova, Thornstorm, Lifegraft, Blood Tether, Greenmantle) be slottable directly? → [[Thorn powers]] Settled in code on `main` (see [[Thorn powers]]); no owner decision recorded.
- [ ] Keep Ember as the cast cost, or test on cooldowns alone?
- [x] Should Ember be shown on screen? → [[UI]] Settled in code on `main` (see [[UI]]); no owner decision recorded.

### Combat and PvP
- [x] Exact keys for block and heavy. → [[Combat and parry]] Settled in code on `main` (see [[Combat and parry]]); no owner decision recorded.
- [x] Flask count and refill rule. Settled in code on `main` (see [[Combat and parry]]); no owner decision recorded.
- [x] PvP everywhere, or only in an area? Teams or free-for-all? → [[PvP]] Answered (2026-12-02): PvP is on everywhere. Teams or free-for-all is split off below. See [[Decisions log]].
- [x] How a player finishes or revives a downed player. → [[Downed and backstab]] Settled in code on `main` (see [[Downed and backstab]]); no owner decision recorded.
- [x] Carrying a downed body: kept or dropped? Settled in code on `main` (see [[Downed and backstab]]); no owner decision recorded.

### NPCs
- [ ] Stealth watch zones (suspicion, alarm, search): keep or drop? → [[NPC AI]]
- [ ] Enemy barks: keep, and with what lines?
- [ ] Which roster enemies throw missiles? → [[Enemy roster]]
- [ ] Squad size cap now that Star does not gate it. → [[Ally squads]]

### UI
- [ ] Boss bar and fog gate: allowed?
- [ ] Backstab highlight, enemy posture pennants, hand-sign wheel: in or out?

### Assets
- [x] Origins as cosmetic presets (sheaths, weapon variants, capes)? → [[Assets and 3D clothing]] Answered (2026-12-02): origins are parked and hidden; sword style and thorn Nature are player choices instead. See [[Decisions log]].
- [x] Does the wind system come over for capes and garments? Settled in code on `main` (see [[Assets and 3D clothing]]); no owner decision recorded.
- [ ] Story-character capes and weapons as plain art, or drop?
- [ ] Spawn sword and switching. → [[Swords]]

### Place
- [ ] Separate spaces for PvP and bosses? → [[Testing grounds]] PvP half answered (2026-12-02): PvP is on everywhere. Boss space still open.
- [x] Who can open the dev panel? → [[Dev panel]] Answered (2026-12-04): Studio or a dev allowlist. See [[Decisions log]].

## Unfinished or not yet checked (from the old game)
- [x] Rooted Drop's slam damage was never finished. → [[Movement]] Settled in code on `main` (see [[Movement]]: 16 damage in 10 studs, `ThornServer.slam`); no owner decision recorded. What the slam should do against players is still open there.
- [ ] Grown parts' damage on a live enemy was never watched.
- [ ] How casts look on another player's screen was never watched.
- [ ] The Hallow form reads too bright in daylight.
- [ ] Long chains of Hallow casts can fill the mesh budget (falls back to beams).
- [x] Gamepad keys for the thorn slots. Answered (2026-12-03): the game is PC only, so gamepad work is dropped. See [[Decisions log]].

## Port blockers
- [ ] The SmartBone cloth module has not been added to emb yet.
- [x] Player posture on the server is new work. → [[PvP]] Settled in code on `main` (see [[Combat and parry]]); no owner decision recorded.

## Open owner calls (from the 2026-12 notes)
- [ ] Eye titles against realm names → [[Progression and Walls]]
- [ ] Counter timing: 0.25 s early allowance, 0.12 s lock grace, shortsword windup → [[Combat and parry]]
- [ ] The owner must try both Walls by hand → [[Progression and Walls]]
- [ ] Reset keeps progress, the stain and rolls in code, but the docs say it wipes everything: which is right? → [[Customisation hall]], [[Permadeath and saves]]
- [ ] Perception gap is ON in code (`PerceptionConfig.ON = true`); confirm that is intended → [[Perception]]
- [ ] Magic balance before the real 1v1; M4, M5, L1, L2 levers still need the owner → [[Magic and grimoire]]
- [ ] Spell swaps: decisions say anywhere but not in combat; code also refuses inside a Wall → [[Magic and grimoire]]
- [ ] Should each sword style's own stance, run and draw show in play? → [[Customisation hall]]
- [ ] Do thorn Natures get their own vine colours? → [[Customisation hall]]
- [ ] Ashgraft leads the simulated race field at a flat 60-Shard exchange; tuning → [[Races and rolls]]
- [ ] Lead defaults built without recorded owner sign-off (stain at Eye VIII stays for that life; Eye and Wall Seeds once per account; the Line fights in public; 20 bought Seeds a day) → [[Decisions log]]
- [ ] Teams or free-for-all PvP? (split off from the PvP item above) → [[PvP]] Code has no teams (free-for-all, see [[PvP]]); owner call still open.
- [ ] Is about 70 h per life, with a wipe on the second death, too harsh? → [[Permadeath and saves]]
- [ ] Which colour is the Stained banner? The owner has not picked one. → [[Progression and Walls]]
- [ ] Are the gold Eye rings meant for P6? The client expects them, but no server code adds to them. → [[Progression and Walls]]
- [x] Does the magic path keep the full base-kit blade? → [[Paths]] Answered (2026-12-06): magic players keep the base sword moves but never the sword path. See [[Decisions log]].
- [ ] The Thornsworn Scion's spell-in-chain needs a rethink, because a sword mage spans both paths. → [[Paths]]
- [ ] Does the Ember Mote's 0.30 s windup fit the 0.40 s tell rule? → [[Magic and grimoire]]
- [ ] Which Insight does the magic gate use? → [[Magic and grimoire]]
- [ ] The race home roots "Vein" and "Mind" are in code but not in the magic roots list. Which is right? → [[Magic and grimoire]]
- [ ] Should the spin screen stay open when the player is hit or killed in the open world? → [[Races and rolls]]
- [ ] Death text says "You begin from nothing.", but spins stay. Which is right? → [[Permadeath and saves]], [[Races and rolls]]
- [ ] Bloodmark names, Echo tells and builder-drafted race looks are not settled. → [[Races and rolls]]
- [ ] Should the customisation hall get a confirm summary? → [[Customisation hall]]
- [ ] Roll mispredictions from the client-only Dodge pose: a server roll pose, or a non-colliding Head? → [[Server Authority]]
- [ ] Which holds: "live, opt-in" (decisions) or place-wide Server Authority (the code switch)? → [[Server Authority]]
- [ ] Should `DevSetStar` be guarded during PvP? → [[Perception]]
- [ ] How should ranged flight time show before the first blow? → [[Perception]]
- [ ] Should effects come back after the reveal? → [[Perception]]
- [ ] Star form names in the old notes (The Seed, Sprout, ...) against `src/StarterPlayer/StarterPlayerScripts/DemoClient/Realm.luau`'s realm names (Dormant Seed, Rooted, ...): which set is canon? → [[Progression and Walls]], [[Glossary]]
