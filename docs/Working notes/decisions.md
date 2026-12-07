# emb reboot: owner decisions (2026-11-23)

emb = barebones testing grounds (Studio place 103521070540552, universe 10778574496) for PvP/PvE movement, power, abilities and NPCs.
Source = oldwork place 78616304940947 (universe 10770667334). Both owned by user 398326308, so the old animation and asset ids work.

## Bring
- Thorn powers on Z X C V with the Tab bank swap. Everything unlocked, with no SkillTree/Seeds/prologue gating. The Star form (0-8) and origin are set from the dev panel.
- Thorn movement: Rootdash/Petalstep, Rooted Drop, Vine Grapple/Swing, Ledge Snatch.
- Movement: walk, sprint, crouch/sneak, knee slide plus slide leap, jump, vault, ledge climb/mantle, truss climb, dodge roll, swim, landings, lean, foot IK, footsteps, CameraRig with lock-on.
- Combat core: M1 string, charged heavy, block, parry, parry counter, riposte on Broken, dodge i-frames, rally, ember on hit.
- PvP: extend the Combat referee so swings and casts hit players; posture is checked on the server.
- Origin Arts (keys 1/2), Thornsight (hold K, cut its story bits).
- Sword & Rondel (only weapon with a parry counter; move it out of MartialKit). Sheathed = no attacks (no Brawling).
- Slingpell plus Missiles (ranged NPC throws), ally squads (hand-signs on N), flasks.
- NPC AI: AI + Enemies whole brain. Roster: training dummy, Skeleton, Raider, GorranSergeant, MercyBlade, GreyKnight, TownGuard, Champion boss, Warden boss.
- Downed + backstab + NPC finishing grip.
- Assets: armour/garments/capes (SmartBone), hair, swords plus SwordFx, VineBlade, Gallery hub models as static props, TestingGrounds arena plus spawn pads (town/folk markers stripped).
- Loading screen (Veil) with the Worlds/teleport parts removed.
- UI: hotbar (Rood, trimmed) + cooldowns + ability-used feedback + health & posture bars. NO stamina (stamina system removed for now).
- Dev panel F2, trimmed (foes, self, thorn, showcase without martial).

## Drop
- Martial arts (Martial, MartialKit Rootfist, aerial chains, Momentum cord, zipline/dropkick).
- Rootspring (the thorn charge jump): data, input, VFX, anims, controls card.
- Canopy Glide and Thornstride wall-run (ledge-climb and wall-climb win their inputs).
- Tower Arts, Thornveil, Thornspan/VineWays, Weave Bridge, old Emberthorn rites.
- Maps/cities/world builds, Worlds/Realm teleporting, /showcase teleport, story, quests, dialogue, Gallery character-creation flow, journal, skill tree, Star climb, economy, chores, hunger, persistence (memory-only profile).

## Rules
- ~~No new abilities or items~~ Lifted 2026-12-02: new abilities, spells and items are allowed (see the last entry).
- Never touch Shave a Dragon files.

## Round 2 (2026-11-23, after first playtest)
Bugs to fix: swim broken; Ctrl slide spam propels forever; Space+Q spam dashes weirdly; vault overshadowed by the vine jump; grapple yanks you unrealistically and the vine looks wrong.
- Thornsight (K): TOGGLE, works only while crouched/sneaking; ends when you stand.
- Sword: never vanishes. Sheathed = slung on the BACK, drawn over the shoulder (animated draw/sheathe).
- Boss spawn: NO fog walls/ring around bosses.
- Grip: no overlapping UI pieces while gripped (one clean cue at most).
- Hotbar: replace Rood with something simpler. KEEP the banner health bar (Standard).
- Vines: one single colour everywhere; higher-quality vine/thorn models and VFX (incl. parry-window shine). Advanced debris system.
- Animations: remake player movement (walk/run/crouch/slide/vault/swim) and sword attacks in Blender: realistic, weighty, breathing. Upload via Open Cloud to the owner's account, ids into DemoConfig.ANIM_IDS.
- Combat feel: WEIGHTY AND DEADLY. Slower committed swings, few clean hits kill, posture and parry decide fights, enemies punish spam and read habits. Rebalance PvE and PvP to this.
- Testing: every test round includes a game-breaker agent (abuse abilities, spam inputs, find exploits/glitches) and a fluidity agent (microstutters, hitches, jerky transitions).

## Status checkpoint (2026-11-23)
- emb saved to Roblox as version 21 (not published). Round 2 workflow run wf_ea03baaf-4cc (script emb-round2) was mid-run at save time.
- Pending after "continue": finish/resume round 2 (resumeFromRunId wf_ea03baaf-4cc), then Blender round (movement + sword anims, vine/thorn models, sword-on-back, upload via Open Cloud), save place, then shut the PC down if the owner is away.
- Blender MCP timed out (add-on listens on IPv4 9876; tool likely tried ::1). Owner is reconnecting it.
- Claude app closed by owner mid round 2: 12 of 13 started agents had finished (diagnose x5, plan, fixers; integrate/test pending). Place had no unsaved changes (Team Create; v21 is current). To continue: Workflow({scriptPath: emb-round2-wf_ea03baaf-4cc.js, resumeFromRunId: "wf_ea03baaf-4cc"}) replays finished agents from cache if the session is the same; otherwise rerun integrate + test stages fresh.
- Round 2 done (retest: 24 failures left, see tasks/t2.txt). Saved v26. Round 3 workflow wf_62cd2441-022 (script emb-round3) running: fix loop + Blender anims/textures -> guideline check -> Open Cloud upload -> integrate -> final test/fix. After it: save, then shut the PC down (owner asked).

## Round 3 done (2026-11-23), saved as v36 (not published)
- Fixes are in: the heavy windup exploit, the light-chain cancel, GuardBroken lockout, LoS for blades and thorns, spawn grace with an aggro reset, the spam read on enemies, the Thornguard plane bug, ragdoll skating, the pad spawn cap, the slide spam cap, the Space+Q dash cap, the grapple arc and reel, the camera pitch clamp, a single thorn colour, and the Anim.play loop restart (stutter).
- Blender: 46 new anims (emb_assets/anims/*.rbxmx plus preview PNGs) and 10 textures (emb_assets/textures). All passed the guideline check. NOT uploaded, because Open Cloud refused it: emb_assets is not an approved upload directory. Owner: add C:\Users\roman\Pictures\Embermarch\emb_assets to Studio Assistant Settings -> MCP Permissions, then run the upload and integrate step (ANIM_IDS, re-measure the Bruiser stride rates, apply the bark/VFX textures).
- Still open: climbing the 30-stud ClimbWall, AI with no fallback when it can't reach a target, cast/boss-spawn hitches, Swim flapping at the pool lip, the 203785492 wrong-type warning (not referenced by any script), and a real 2-player PvP test.

## Queued (2026-11-24): vine/thorn model overhaul in Blender
After the animation remaster (wf_c4ec3b67-788) finishes: real Blender-made vine and thorn meshes (stems, briars, spikes, the grapple vine, Thornguard wall) in the one bark colour with the bark textures, plus their growth/lash/retract motion. Upload in batches, swap into Vines/ThornFx/ThornServer builds, keep the frame-budgeted builds, test, save.

## Combat design plan approved (2026-11-24): emb_notes/combat_design.md
Owner answers: feints YES (heavy into block = feint, costs posture); rolls = 2 charges, lag-fair i-frames, perfect-dodge reward YES; per-blow cap 55% of max HP YES; trim Barkplate from arts and make Breaker match its tooltip YES. Build it in roadmap order (quick wins, variety, defence one verb per release, big), with the gates in section 4. Starts after the vine overhaul run finishes with Studio.

## Bug to fix after the vine run (2026-11-24): kinked vines
Vines.lua drawSolid places each VineSeg with CFrame.new(s.off * k), where OFFSET = the template's PivotOffset (origin - bbox centre). It must be -s.off (the centre sits at origin - pivot), so off-axis segments (C, D, Root, Tip) are pushed the wrong way, and the per-segment random roll turns that into stepped kinks (owner screenshot). Check the ThornFx BRIAR_OFF / spike offsets for the same sign issue.

## Vine kit integrated (2026-11-24), not saved
- 16 FBX uploaded as Model assets (ids in emb_assets/models/vines/uploaded_ids.json), MeshParts in ReplicatedStorage.Demo.Assets.Thorn under their own names, each with a VineBark SurfaceAppearance clone. Old ThornSpike/RootSpike/RoseBloom/RoseBud kept as *_old.
- Vines: EditableMesh stems replaced by pooled VineSeg chains (growth/retract/wither/lash/sway per motion_spec), one BulkMoveTo per garden, 3 ms build budget, 60 MeshParts per garden (o.maxSegs to share it). Twin strands are beams-only now.
- ThornFx: Thornguard = wall sections + end Briars; wrap/conduit = ThornCoil per limb; volley = Spike_Dart; rootBurst = Spike_Root (full height now); rose/bud per spec. ThornServer unchanged (it builds no visible geometry).
- Backups of the old sources: emb_notes/backups/.
Owner (2026-11-24): attacks and the normal walk feel too slow; "speed it up just a little bit". Do about 10% faster on player sword swings (windup/active/recover of every weapon, enemies' timings unchanged unless they share tables) and about 8-10% faster normal walk (WalkSpeed, with the gait rate following so the feet don't skate). This overrides combat_design.md's "no light faster than today".

## Combat review fixes (2026-11-24), not saved
- Server refuses Drink inside GuardBroken, a parried stagger or a hurt flinch (Combat.handle). No flask window on a snapped guard.
- Enemies.runPlan: no blow, fresh or chained, starts while the target is GuardBroken (whoever snapped it). The foe holds, faces you, then waits a random 0-0.25 s. Fresh plans used to land at about 1.2 s into the 1.4 s break with no answer. This trades that unanswerable hit for a slightly later blow. Owner kept it (2026-11-24).
- Guard-break blows (the Warden's kick) telegraph AMBER (Fx), as D2 specced.
- Heavy and charged hits freeze for their full tier on contact, so the weight survives ping (E1). Lights still use the 0.04 s pre-stop and upgrade only if the server's word comes in time.
- S3 left as is: 0-damage non-breaker arts (Banner Bloom) no longer flinch a PvP victim. This is PvP only and accepted.
- Open: in co-op, the Warden standing in the GuardBroken hold is a free punish window for the second player. He faces the broken player but does not switch targets.

## Origins parked, everything open, style and Nature as choices (2026-12-02), not saved
- `DemoConfig.ORIGINS_ON = false` (owner's maybe: flip to bring origins back). With it off: `DemoConfig.knownArts` gives every Art, `Thorn.known` every power (the 8 former signatures too), Thornsight's heir perk is everyone's, and `DevSetOrigin` is refused. Origin code and data are left in place.
- A player's Origin attribute is internal only: it picks the clothes (Outfit.validate/dress, the weapon's make) and the default thorn set. It is never shown. NPC dressing is unchanged.
- **Sword style**: `Style` attribute on the player and the body, saved as `data.style` (default `blade`). `DemoConfig.styleOf(body)` reads Style, then Origin (NPCs), then blade. Stance/run (Controller), spark and edge colour, the grip rite (Downed, Fx Grip/GripStrike) follow it. Neutral names in `DemoConfig.STYLE_IDS` / `STYLE_TEXT` (Soldier's Guard, High Guard, Low Guard, Flourish). GRIPS.runaway renamed "Quick Mercy".
- **Thorn Nature (colour)**: `Nature` attribute, saved as `data.thorn` (default `noble`, Briar). `Thorn.natureKey(character, player)` reads Nature, then Origin (NPCs), then noble; ThornFx, ThornServer and Thorn.cost use it. Petalstep (the Briar's blink) goes to a Briar Nature, Rootdash to the rest.
- DemoServer: `pick(player, "Style"|"Nature", value)` checks the value and sets player, body and save (Profile.save). The dev panel's THORN page has Sword style and Thorn's Nature sections (`DevSetStyle`, `DevSetNature`, dev only). Its Origin section is gone.
- Note: with `PLAYER.gait = "bruiser"` every one-handed style shares BruiserStance, and the draw is always the blade style's (Controller toggleSheathe). So today a style changes the spark, the edge and the finishing rite. Stance and run follow the style only with gait "new" (checked live).

## The customisation hall (2026-12-02), not saved
- `workspace.Hall` (far off at -700, 300, 700; streamed Persistent): an enclosed stone hall with a dais, four braziers (EmberFire tags) and a soft key light. A character not made yet (`data.made` false: no save, or a reset) spawns anchored on `Hall.Dais` with the player's `InHall` attribute set. A made character spawns at the TestingGrounds as before. With no Hall in the place, everyone spawns at the TestingGrounds.
- `DemoClient.Hall` has the screen: tabs Look (skin, face drawn or made of parts, eyes, eye colour, nose, mouth, hair, hair colour), Outfit (clothes set, colours, the set's pieces, garment, hood, cape), Weapon & Stance (the starter weapons, the four sword styles with the draw and stance played on your body), Powers (thorn colour/Nature, Art 1 and 2, all eight thorn slots, each with its name and description). Every change previews on your own body. The camera circles you when you drag or swipe. Confirm needs two presses.
- Server: `Hall` checks each piece and puts it on (Outfit.validate, weapon must be in `WEAPON_IDS`, `pick` for Style/Nature, Arts from knownArts and different from each other, slots through setThorn). It is rate-limited to 0.1 s and only works while InHall. `HallDone` sets made, calls `Profile.flush` and respawns you at the TestingGrounds. The Reset button only has to call `Profile.reset` then `spawnBody`.
- Clothes sets are the old origins under neutral names (Soldier's kit, Fine clothes, Patched clothes, Sellsword's gear). Choosing one sets the internal Origin. Players can wear any cape except Varek's and the Tusk's. `LOOKS.hairColors` gains seven colours after House blue, the default (only players read it).
- Not offered: the armour kit (Outfit.armour). It is NPC-only, and a player Choice cannot hold it.

## Reset in the player menu (2026-12-02), not saved
- `DemoClient.Menu` (new) is the player's menu. Open it with the Menu button at the top left (touch and gamepad) or with M (a keyboard player's mouse is locked in the fight). It is hidden in the hall. The menu has one entry, Reset character. You press it, it asks "Are you sure?", and you confirm with "Yes, reset" or back out with Cancel.
- Server `Reset` (DemoServer.resetCharacter): refused while in the hall, while down, or mid-confirm, and allowed once a minute. It calls `Profile.reset` (wipes the save and keeps settings; memory-only mode writes nothing), clears Origin, Art1/2 and Thorn_*, sets Style/Nature back to their defaults, sets down anything you carry, then `spawnBody`. With made false that lands you in the hall.

## Review fixes: saves and the hall (2026-12-02), not saved
- Profile: the key is fixed at `p1_<UserId>` (schema version only in data.version). A write waits for one in flight instead of dropping (Confirm and Reset always land). BindToClose waits for writes in flight. A save from a newer version loads memory-only, so it is never downgraded.
- Hall: InHall is set last in spawnBody, so the screen opens on the real arts and slots. `Hall` is refused once made. Capes come from `DemoConfig.PLAYER_CAPES`, checked on the server. Combat events are ignored while InHall. A stale saved choice falls back to the clothes set's default.
- Reset is refused while hurt (no free heal out of a fight). The dead `Continue` request is gone.
- Thorn: cast power and Rooted Drop read the chosen Nature (was the clothes set). The hall's row reads "Thorn's Nature" and the Briar says it brings Petalstep. Chainlash, War Cry and Heraldic Ward texts no longer name an origin.
- The hall plays the draw and stance the fight really uses (the blade draw; BruiserStance for one-handed blades under gait "bruiser"). Owner to decide: let each style's own stance/run/draw show in play (switch gait, or let the style override the bruiser stance), and whether Natures get their own colours (Round 2 kept one vine colour) and keep their stat differences.

## Rules lifted for progression (2026-12-02)
- The owner said yes to lifting the "no new abilities or items" rule.
- The skill tree and Star climb come back as the realm progression.
- progression/progression_plan.md is now the build target: magic roots and spells, sword realms, thorn realms, walls as mental worlds, and the Ember Core.

## Walls rule (2026-12-02)
- No two Walls are the same. Each has its own place, core mechanic and twist.
- Every Wall must be cooler than the one before it: bigger stakes, scene, effects, sound and reward moment.

## Progression P1 and three side slices landed, saved as v109 (2026-12-02, not published)
- P1 thorn path 0 -> II: Profile v2 with prog, session lock and version guard; Progress (landed/banks counters, Low/High/Peak); Walls (Thicket Test, Hold the Hedge in Inner Hall pockets, 3 min cooldown, Scars); client Realm and Walls. Spec and tests: progression/build/.
- Technique card component (DemoClient.Card, Demo.CardText, F7 preview), not wired in yet.
- Ember Core and winged-eye sigil (Demo.ProgressionAssets, Demo.EmberCoreFx), not wired in yet.
- Perception gap first slice (DemoClient.Perception, PerceptionTags, PerceptionConfig ON = true).
- Checked before save: NPCs attack through the real dev spawn; a realm-5 foe attacking a Star-0 player stays visible; two-player PvP hits, guard chip and guard break work; PvP does not raise thorn counters; no script errors.
- Test note: requiring server modules from execute_luau makes a second, unwired copy. Its NPCs throw "Enemies:470 ... inFront". Spawn test foes with Request("Dev", {to="foe", kind=...}) instead.

## PvP always on; the game is a permadeath roguelike (2026-12-02)
- Owner: "Pvp always on, as this is a perma death rogue like game."
- PvP stays on everywhere. The plan's opt-in PvP flag (7.1 pvpFlag, 6.4) is dropped. The vitals PvP cap stays.
- Permadeath is not built yet: nothing in the place or the plan wipes anything on death today. What a death takes (realms, Eyes, loadout, Scars) is an open owner call.

## P6 art direction (2026-12-02)
- Every realm must be highly detailed, ethereal and grand: particles, floating debris, or a French Renaissance art style.
- New detailed objects for each realm are made in Blender.
- Noted in progression_plan.md under the build roadmap.

## Permadeath rules (2026-12-02)
- Owner: perma death means starting from zero after dying twice.
- First death: the player gets a Stained Banner (a lasting mark).
- Second death (while holding the Stained Banner): permanent death, the save goes back to zero.
- The dev panel gets an option to turn permadeath off.
- Lead's defaults until the owner says otherwise:
  - "Zero" means a fresh profile: realms, Eyes, counters, Walls, Scars, loadout and the one-time customisation all reset (back to the hall).
  - A death means the body dies or is finished while downed. Being downed and revived is not a death.
  - Going down inside a Wall (the Inner Hall is a mental world) fails the Wall but is not a death.
  - The Stained Banner never clears by itself.
- Owner: every asset built from Roblox parts gets remade in Blender once Blender is open again.

## Thorns are the beginning of all; races and rolls (2026-12-02, design first)
- Owner: thorns are the root of all power. The First Patriarch of the Thorns was a genius gold-level sword mage. He gave everyone their magic and sword powers.
- Exactly one developer race keeps the current full thorn kit: the First Patriarch's line. It is the strongest, and nothing else comes close. Only the owner holds it.
- Thorn is woven into magic and swords for everyone else, but must not overshadow the sword and magic abilities.
- New: a rolling (spin) system for things that can be monetised: race abilities, patriarch/ancestor abilities, and passives (owner: "not just race abilities but passives etc"). It lives in the customisation menu, very cool and detailed. Goal: every player's fighting style is unique.
- This revives the parked "origins" idea as races. Monetised random rolls are high risk (Roblox paid random item rules), so a design doc comes first and the owner approves it before any build.
- Owner (2026-12-02): paid random rolls being high risk is accepted. Emb is a developer world; everything is reviewed and tested before it goes into the published full game. So build the roll system once the design lands, using the plan's recommended answers by default. Keep the policy gating (odds shown, PolicyService checks) in the build so it is ready for that review. Publishing still needs the owner's explicit OK.

## Combat openings, P2 and hall cards landed, saved as v115 (2026-12-02, not published)
- Combat phases 0-1: feint glint on the real blow, server/client locks match (LATENCY 0.12), NPC Rank and Realm, gold Opening rim + tick, counter-hits (x1.1 damage, x1.5 posture, one flinch). Report: combat_depth/phase01_report.md.
- P2: Ember Core and sigils in the Wall reward moments and the Inner Hall, Ember Core page in the menu, realm vitals (EmberMax x1.5 at I) with a PvP cap that lasts 20 s after the last PvP blow. Report: progression/build/p2_report.md.
- Hall Powers tab shows technique cards per slot. Report: progression/build/cards_hall_report.md.
- Review: 12 findings, all majors fixed. Two-player PvP passed after the fixes.
- Owner calls left open: counter early allowance 0.25 s; fixed 0.12 s lock grace; shortsword windup; Eye title list vs realm names; a confirm summary in the hall; a compact phone card; thorn traits uncapped in PvP.

## Race and roll design landed (2026-12-02): races/race_lineage_plan.md
- Winner: the fairness-first proposal, with lore and revenue ideas grafted in. Four roll layers: Race (9), Ancestor Echo (12 students), Traits (28 passives, a hand of 3 then pick 1, max 10 points), Bloodmark (looks only). The Rootfather's Line (Hollin Ardent) is owner-only by UserId, never in any table or shop.
- Build uses the plan's recommended answers: the Line fights in public with caps; rolls survive the second death; Nature stays a free pick; the thorn curve for non-Line players is capped at x1.4; names kept; 20 paid spins a day.
- Order: R0 tables now (new module only). R1-R4 and R6 after the permadeath build lands, because they share Profile and DemoServer. R7 permadeath is being built separately and gets merged with the plan's "rolls survive" rule. R8 paid behind a monetisation flag (on in Studio for testing only). R5 Basin art comes from Blender.

## Permadeath landed, saved as v120 (2026-12-02, not published)
- Built to the rules above. Report: progression/build/permadeath_report.md.
- Combat logging counts as a death: leaving while downed, or within combatLog (20 s) of a blow, from a foe, a missile or a player.
- Lead fix after the run: in Studio, Stop fires PlayerRemoving before BindToClose, so stopping a test could count as a death and wipe the owner's test save. In Studio a leave now counts only when ReplicatedStorage.Demo has the attribute CombatLogTest = true. Live servers are unchanged.
- Dev 'wound' on another player and DevGod/heal in PvP are gated to Studio or the owner.
- Owner calls left: switch the DEVS list from usernames to UserIds (a renamed name could be taken by someone else).

## Rolls must not be pay-to-win (owner, 2026-12-02): hard rules for every roll stage
- Paid Seeds = free Seeds: same pools, same odds, same pity. Paying only makes spins come sooner. No paid-only race, Echo, trait or graft. Looks and Seedbed slots are the only paid-only things.
- Never sold: luck boosts, rate-ups, pity skips, a chosen result, raw stats, death protection, the Line. Shards (from any spin) buy any result directly, so every chase has a free end.
- Power parity: a rarer tier must not be stronger. Every race nets +4/-4, every trait sits inside the 10-point budget, and the key caps hold for every build. A Heartwood build must not beat a Seed build of equal skill in the PvP harness.
- A free player must be able to reach any build they want without paying. Target: a chosen race within about 2 weeks of steady play via Seeds plus the Shard exchange. Show the numbers in the final report.
- Paid spins are capped at 20 a day. No buy prompt after a reveal, a low pity count, a death or a wipe.
- A dedicated pay-to-win audit runs after the roll build, before any save.

## One path per life: sword OR magic (owner, 2026-12-02)
- A player may follow only one path: sword or magic. Never both.
- Everyone starts on the thorn root: realms I-II with the Thicket Test and Hold the Hedge Walls ("thorns are the beginning of all").
- At Eye II, a grand choice in the Inner Hall locks sword or magic for that life. A permadeath wipe frees the choice for the next life.
- The thorn path (Nine Blooms) merges into the chosen path. Each player has one realm ladder, and thorn grows with it as grafts and blooms, never as its own climb. Only the Rootfather's Line keeps the full thorn path.
- Consequences for the roll build: a race's lean for the path you did not choose sleeps, and the card says so. Plan 4.4 "More than one path" and Remembered Walls across paths are dropped. The Thornsworn Scion's spell-in-chain needs a rethink, because a sword mage spans both paths. Only the Rootfather was a sword mage.

## Stained, pure-skill Walls, Line default (owner, 2026-12-02)
- Owner: the first-death state is called **Stained** (the Stained Banner is its mark). Being Stained is your last life.
- Owner: you clear the stain by breaking through your next Wall. This replaces "the Stained Banner never clears by itself".
  - Lead's default: the next Wall you have not passed yet. Re-running an old Wall does not clear it.
- Owner: Walls are broken through by PURE skill, so they must not be easy.
  - Lead's default: nothing rolled, bought or raced gives an edge inside a Wall. Inside the Inner Hall everyone fights with the same base kit for that Wall (race, Echo, trait and graft bonuses sleep there). Only your path and the techniques you have earned count.
  - Walls are tuned to be hard (a first-try clear is rare) but fair: telegraphed, no random one-shots, no stat checks.
- Owner: the Rootfather's Line skips the Path Choice (keeps both paths), the lead's default.
- Owner: the lead names the magic realms.

## Magic realm names and Stained docs landed (2026-12-02, docs only)
- Magic realms (lead's pick, the owner delegated it): III Lone Lantern, IV Noonglass, V Illumined Page, VI Rose Window, VII Thousand Lanterns, VIII Skywoven.
- Build order: the Stained clear ships only with or after fixes 1-8 in progression/build/walls_difficulty_audit.md. Until then the Walls are cheesable and the clear would be nearly free.
- Live code gaps to fix in that build: `Walls.refuse` ignores `BlowAt`; Eye and Wall Seeds repeat every life; every wipe gives Rebirth Seeds.
- Lead's defaults until the owner says otherwise: a stain taken at Eye VIII stays for that life; Scars sleep while Stained; a nameplate mark shows who is Stained; Eye and Wall Seeds pay once per account; Rebirth Seeds at most once every 7 days.

## Stain is UI only; the spin screen gets remade simpler (owner, 2026-12-02)
- Owner: remove the physical banner that appears in the world. For now the stain is UI only, shown on the health banner, and only the player who died sees it. Replaces the world banner visual and the "nameplate mark shows who is Stained" default. The server must not send the stain to other players (no replicated attribute others can read).
- Owner: the rolling system UI is too complicated ("I don't understand anything"). It gets remade from scratch.
- Owner left the third default (Scars sleep while Stained) to the lead: kept.
- FOR ANY RUNNING ROLL STAGE: do not polish or grow the current Bloodline screen. Add only the plain controls needed to test your stage and keep the server actions clean; the lead rebuilds the whole screen after the roll build. Policy parts (odds before purchase, gating) must still exist.

## Spin screens approved; animation; saving needs paid slots (owner, 2026-12-02)
- Owner likes the simple spin screens (races/ui_simple). Build them.
- Owner: animate it really cool, the spinning as cool as possible, and the background breathes.
- Owner: no saving things. Saving a result needs save slots bought with Robux. Free players have 0 save slots (replaces the free Seedbed slots).
- Lead's defaults for that:
  - USE IT replaces what you have. The old one turns into points, the same amount as throwing it away, and the button says so before you press it. It asks once more when the old one is Epic or Legendary.
  - SAVE IT shows only to players who own a slot, or as a small "Get a save slot" that opens the Get page. No pressure pop-ups.
  - A slot is a plain purchase at a fixed price: never random, never a spin. Slots and what is in them survive death, as bought things must.
  - Anything already in a free slot in an existing save stays usable (take it out or throw it away), never deleted. No new saves go in without a bought slot.
  - "Choose later" stays: one waiting result is not a save and blocks the next spin until chosen.
  - Slots sell storage, not power: a saved thing can only be swapped in at the hall or a brazier, never in a fight or a Wall. The pay-to-win audit must check it.
- The animation never fakes a near miss: the server has picked the result before the spin starts, and the motion shows no rarer result "almost" landing.
- Stain colour: the owner did not pick, so red blood as drawn.
- STAGE R8: free slots are 0, bought slots are the only storage.
- Owner (2026-12-02): a replaced or thrown-away result gives 2 points at every rarity. Keep it at 2.

## P3 (sword path) started (owner, 2026-12-02)
- Owner: "Now start with p3". P3 needs the Path Choice (PC), and PC sits on the Stained and Wall fixes (ST).
- Lead's order: P3 and PC spec plus the Blender rooms now (no Studio writes), then in Studio one at a time: spin screens and private stain, ST, PC, P3.

- Owner (2026-12-03): keep all 11 defaults in progression/build/pc_p3_spec.md section 11.

- Owner (2026-12-03): ignore the spinning section for now. Parked as built (v166, unreviewed). Order is now ST, PC, P3.

- Owner (2026-12-03): "focus on making the playable the important things first". Lead's reading: the playable loop (fight, climb, Walls, death, saving) before art swaps and polish.

- Owner (2026-12-03): "forget about phones, this is just on pc". No touch buttons, phone layouts, phone captures or phone frame tests in any build or review, P4 included. Replaces every older phone or touch line in the specs.
- Owner (2026-12-03): "forget about controller too". Keyboard and mouse only: no gamepad binds, focus or tests in new work. Existing gamepad code is left alone.

## Spin system landed, saved as v153 (2026-12-02, not published)
- R0-R4, R6, R8 are in the place. Lead's own two-player check before the save: light 100 to 72.4, blocked lights 60.72 strain and chip, guard break; zero errors on server and both clients.
- Pay-to-win audit (simulated): full Heartwood wins 45 to 53% against Seed builds. Any one chosen race, Echo or live trait comes within two weeks of free play every time, if all daily Seeds go to that layer. All 18 review findings were fixed.
- Monetise is off in live servers; product ids are placeholders (0).
- Open: every exchange costs a flat 60 Shards; Ashgraft leads the simulated field at 57% at realm IV; 22 of 28 traits are live; Giltsap and long-cooldown races climb Wall counters slower.

## ST saved as v175 (2026-12-03)
- Inside a Wall everyone has the same kit: rolls, race, Nature and Art sleep; Thornlash reaches 8; Ember 60; flasks 1 (Wall I) and 0 (Wall II). Trial foes run 19 beyond 8 studs.
- The first pass of a new Wall clears the Stain. A Scar needs a real try (blows blocked or parried): 60 s rest with a Scar, 180 s without. No new Scar while Stained.
- A death inside a Wall or on the way home is never a real death.
- Dev panel (owner, 2026-12-03): must be able to fill the hits and blooms, win a Wall and finish a realm. Studio or owner only.

## WG saved as v188 (2026-12-03)
- In a Wall one charged heavy takes at most half a foe's health and 30 strain, and a free foe facing you meets it on its guard. Ripostes are not capped.
- Wall II: at most 3 foes alive (was 4). Its clock runs only while you block, parry or take blows; 3 s outside the gap in all fails. Wall I limit 120 s.
- PvP blows, rites and ripostes refuse meditation for both for 20 s. Striking, riposting or gripping ends spawn grace.

## PS1 saved as v195 (2026-12-03)
- Skeleton, Vennar Soldier (Raider) and Grey Knight pads are open to everyone; the rest stay dev only. Foes from open pads keep to a 35-stud leash and go home.
- Every foe's blow needs a clear line (was Wall foes only).
- LMB, F, RMB and 1 draw the blade first, then act. Invisible walls at the map edge: a fall there was a real death.

## P8 The Look (owner, 2026-12-03)
- Finished Blender Wall models go into the game once the Walls are done; unfinished ones are skipped. The lighting is too much (bloom skill, customisation hall, brazier fire): Embermarch gets its own style, ambience and UI. Deepwoken is an example of having a style, not something to copy.
- This also answers the open question on a whole-game UI restyle: yes, pictures first. Spec: progression/build/p8_look_spec.md.
- Owner (2026-12-03): P8c also redoes the spin screens' look: "too ai, its too simple and vibrant", missing the It factor. The earlier layout approval no longer binds the look. Rules, odds and prices do not change. Two directions as pictures, the owner picks.
- Owner (2026-12-03): spin screens = the Blood Ledger. "before u fully make it i wanna see a video preview". No game build before a yes.

## PS2 saved as v199 (2026-12-03)
- Health never comes back by itself: rest at the brazier, out of a fight, fills health and flasks; the next use meditates.
- A new body at the title is held, protected and out of the way for up to 120 s; a key, any combat act or a grip ends it once and leaves 5 s.
- Reset uses the same out-of-fight check as resting (it was a free exit from a PvP fight). A failed load kicks outside Studio and never writes.

## P8a and P8b saved as v213 (2026-12-03)
- Finished Blender rooms are in: Thicket, Hedge, Meditate brazier, Hall. Ember Core and sigil wait for a stud-scale re-upload.
- Light: "cold world, one warm thing". Exposure 0.5, bloom 0.35/16/1.4, SunRays off, saturation -0.3; effect lights capped at 1.5 (tells 4, unblockable 6).
- Wall bots unchanged within noise (Wall I every-tell 5/5, Wall II 3/5). PvP numbers unchanged.

## Blood Ledger approved (owner, 2026-12-03)
- Owner: "Yes build it, make a few tweaks ... to make it more intuitive ... you decide ... if u cant find any just build it cuz i love it".
- Lead's tweaks: skip to result by click/Space on repeat spins, clear hover on every clickable thing, key hints (Space spin, Esc close), small labels raised to contrast 7, softer drop light, ribbon tail fix. Look and flow otherwise as in blood_ledger_preview.mp4.
- Build in Studio after PC (one Studio job at a time). It replaces the spin screens' look and finishes that build's open reviews, including closing the screen on damage.

## Beta features allowed in Emb (owner, 2026-12-03)
- "This is a developer world ... go ahead and use those beta features ... by the time the game is done it won't be beta anymore". Use Studio betas and the newest documented APIs in Emb builds; each build report lists the betas it uses, for the review before the public game.

## Blood Ledger built, saved as v233 (2026-12-03, not published)
- New DemoClient.Ledger draws the spin screen; Bloodline main/result/Perks pages use it. Other pages keep the old look under a dark wash.
- RollServer only logs the replaced key and a 'lost' list per tab; rolls, odds, prices and remotes unchanged. Skip depends on a repeat spin, never on paid (not pay to win).
- 37 images uploaded under user 398326308, all Approved (ids in races/blood_ledger/uploaded_ids.json). Only beta: ParticleEmitter2D.
- Rejected review finding: no minimum UI scale (PC only; 1280x720 gives about 21 px text).

## P3 saved as v244 (2026-12-04, not published)
- Sword realms II-IV: Tempered, Ember Breath (B), Kindled Blade, leans, Flare Edge, Form Ledger, grafts, counters; Walls III First Kindled Blade and IV Ashen Reflection with their Blender rooms.
- Applied in review: a failed try rests at least as long as it ran (all Walls, stops stalling to hide from PvP); Wall IV phase 3 needs 2 pane step-outs.
- Kept as spec, owner calls: PvP 1.12 clamp for everyone, check is a PvE tool, Kindled x1.08 under the 0.7 strain cap.

## P4 saved as v249 (2026-12-04, not published)
- PC only: technique cards with key chips and counter lines on the Menu's Cards page, built from server tables (no second copy of numbers). Touch and gamepad slots skipped (owner: PC only).
- Avatar Joint Upgrade: every rig is R6, which the upgrade does not touch; no setting flipped.

## P5 magic path saved as v265, still closed (2026-12-04, not published)
- Built per p5_spec.md with all owner-call defaults. PATHS_OPEN.magic stays false until 8.3 holds (balance band 45-55%, lag test, Wall IV clears).
- Rejected finding: hiding the Study answer key from the client (worst case +25 Insight once per spell for a cheater).

## P5c: magic stays closed (2026-12-04)
- Balance gate 8.3 not met: magic IV about 0.35-0.38 against sword IV in scripted bouts; the spec's tuning knobs did not reach 45-55%. Likely cause: rays aim at the key press, so a sidestep dodges them (owner call H). Magic is not stronger than sword, so the "not stronger" rule holds.

## Rays aim at release (owner, 2026-12-04)
- Owner call H (p5c_report): a ray re-aims at release (the cursor or the locked target), not at the key press. Then rerun the 8.2.4 bouts with bots that use the client spell lock, and close 8.3 (balance band, Wall III no-hit). Magic opens only if 8.3 holds.

## Server Authority adopted (owner, 2026-12-04)
- Owner: "Yes use server authority". Emb moves PvP netcode to Roblox Server Authority (live, opt-in) with BindToSimulation for swing/block/parry/dodge, opponent prediction in duels, our own server hit history (no native rewind yet), GetCameraState for aimed spells, Spherecast sweeps and ExcludeInstances filters (research part 2, items 1-3).
- Gate: plain PvP numbers (72.4 / 60.72 / guard break), every Wall bot and the magic bouts must hold after the switch, plus 0/100/200 ms lag rows. Keep the old path behind one switch until it passes.

## Blender restart allowed (owner, 2026-12-04)
- Owner: Blender is open; I may restart it and reconnect it to the MCP if it closes. Replaces "never use the owner's open Blender" for restarts and reconnects. Room builds still default to a separate background Blender.

## Dev panel grants (owner, 2026-12-04)
- Owner: the dev panel must let devs give themselves spins, and everything else devs now only get through console hooks (DevProg verbs: path, realm, insight, root, Wall open/rest, counters, Ember/health, grafts, Echo, race, seeds/shards). Lead builds it as stage DV2 after P5d, before SA. Gate stays server-side: Studio or a dev allowlist (owner UserId plus a DEVS list the owner fills). Dev spins are free and never touch the paid path or real Robux.

## P5d saved v272: rays aim at release, magic still closed (2026-12-04)
- Built owner call H1: release aim within 35 degrees of the press aim, release fixed at press + windup, player hits land after the target's half-ping (cap 0.12 s). Knob values reverted to shipped numbers.
- 8.3 not met: lag swings magic from 0.18 (0 ms) to 1.00 (200 ms); the knobs cannot fix both ends. PATHS_OPEN.magic stays false.
- Owner call L (rays under lag): lead default is option 3, re-gate magic after the SA stage with real netcode. Options 1 (rays block-only, longer tell) and 2 (charge needs target in cone) remain for the owner.

## Owner call L: wait for Server Authority (owner, 2026-12-04)
- Owner chose option 3: rays keep the P5d design; magic is re-gated after the SA stage with real netcode. Options 1 and 2 are not used unless SA bouts still fail.

## Magic VFX + SFX overhaul (owner, 2026-12-04)
- Owner: magic VFX is too plain; wants flashier, amazing, custom-made (no free assets) visuals and sounds that feel like a legendary fight, getting cooler with the mage's level.
- Lead rules: all assets custom (Python/Blender/procedural audio); every PvP tell stays at least as readable at every tier; higher tier = cooler look/sound only, never more info or less counterplay; never tied to paid spins; per-cast budgets for mid PCs.
- Stage VFX-A (files, beside DV2): survey, spec vfx_spec.md, assets, uploads, review. Stage VFX-B (Studio wiring) after DV2 is saved, before SA.

## Lean testing mode (owner, 2026-12-04)
- Owner's weekly limit is at 91%: do the fewest tests for now, but keep the art amazing. Skip adversarial reviewers and extra test rounds; keep only the lead's own 2-player PvP check + compile check before each save.
- When the owner says "initiated vfx overhaul protocol v2": run the full test suite covering all bases on the VFX overhaul and everything built in lean mode (DV2 included).
- DV2 and VFX-A runs are cut off before their review phases.

## Protocol v2: lean mode ends (owner, 2026-12-05)
- Owner said "initiated vfx overhaul protocol v2". Full tests and adversarial reviews are back for everything; first run covers VFX-A, VFX-B, DV2 and the Line path fixes built in lean mode.

## Protocol v2 saved (2026-12-05)
Protocol v2 fixes saved as v285 after my own exact PvP check and a 0-fail compile of 129 scripts. P6C magic rooms V-VIII are built as files only; importing them waits on the P6 build after Server Authority, and the owner still has to sign off the cooler chain (V and VI read calmer than IV at Entry).

## Reflection That Casts recolor (owner, 2026-12-05)
Owner: "too blue and ugly", everything else cool. New palette is warm pearl and champagne gold with an apricot-to-rose sky of its own and a mint glowing pane, so the room no longer reads blue and stays unlike III (blue dusk), V (teal), VII (black and gold) and VIII (violet). Saved v289. Amber-and-obsidian was the close runner-up and is kept as an option.

## Grimoire gates magic; spell movements; Magic Swordsman (owner, 2026-12-06)
- Owner: magic abilities can be used only while the Grimoire is equipped (wired after the Grimoire is done and after Server Authority).
- Magic players may use basic swordsmanship (the base sword moves) but can never reach the sword path ("true swordsman" ladder). Lead reading: base sword kit only; no sword Walls, ledger, grafts-by-sword-path or signature technique.
- Spell movements: every spell gets full-body casting movement (hand gestures, the free hand and the book hand, torso, footwork) for battle flair. Made in Blender. Release frame still equals the spell windup; the tell stays readable, flair is cosmetic.
- Animations and VFX are made in Blender (owner, 2026-12-06).
- IDEA ONLY (owner, 2026-12-06): legendary trait "Magic Swordsman" (magic + sword, extremely rare, heavy work gate). Do NOT build or design it in. The old rule stands: only the Rootfather's Line is a sword mage.

## Grimoire windup sound; SA lag gate (owner, 2026-12-06)
- S1: one windup sound per root (fire, frost, etc.), not per spell. The windup must not tell the foe which spell is coming; the release take carries the spell's identity.
- SA-J: (c) + (b). The SA lag gate is 100 ms one way (200 ms round trip); 200 ms one way is out of scope. AIM_COMMIT = 0.25 for rays (aim freezes 0.25 s before release). Defender grace cap stays REWIND_CAP 0.2. Motes at 200 ms are accepted as unanswerable.
- Owner (2026-12-06): first 1v1 playtest runs before magic balance (fast path). REVERSED same day: magic balance comes before the 1v1 (original plan).
- Owner (2026-12-06): magic balance may use M1-M3 from magic_balance_plan.md if the spec-allowed number knobs fall short (M1 Halo-held target cannot start a new parry, only hold guard; M2 a held guard no longer stops Halo's hold, only with M1; M3 spells get the opening bonus, still capped at 30). M4, M5, L1, L2 still need the owner.

- Owner (2026-12-07): magic vs sword balance is judged by a real-player 1v1 playtest, not the bot gate (bots swung 0.00-0.79 on the same numbers).
- Owner (2026-12-07): magic spells (Z/X/C/V slots) can be swapped anywhere, including from the open Grimoire book in the field, but never while in combat (server-checked).
- Owner (2026-12-07): max-level (Star 8, magic) impacts are a CATACLYSM: crater, glowing fissures, heaving floor slabs, dust column, wide shockwave, brief local sky dim, big shake near (to ~70 studs). Cosmetic only; tells, damage and hit radius unchanged.
- Owner (2026-12-07): magic visuals get an anime/manhwa-fan critic pass after each build; its suggestions are followed (within the standing rules).
