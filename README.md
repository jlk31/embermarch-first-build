# Embermarch: first build

Embermarch is a Roblox action game of sword and thorn-magic fights, with PvP always on. Every body carries a living thorn fed by Ember (blood). You climb a ladder of realms (shown as your **Star**, 0 to 8) by fighting well, break solo trials called **Walls**, and at Eye II choose a path for the rest of that life: sword or magic. Fights are client-predicted and server-refereed. The game is built for PC with keyboard and mouse.

This repository is the exported game code (Rojo layout, `src/`). Every statement below comes from that code; file paths are relative to the repository root.

## Contents

1. [Controls](#controls)
2. [Loading and boot](#loading-and-boot)
3. [Combat and movement](#combat-and-movement)
4. [Thorn powers, Arts, Echoes and Grafts](#thorn-powers-arts-echoes-and-grafts)
5. [Progression and paths](#progression-and-paths)
6. [Bloodline rolls (spins)](#bloodline-rolls-spins)
7. [Saves](#saves)
8. [Perception gap](#perception-gap)
9. [Server-checked movement](#server-checked-movement)
10. [NPC AI and squads](#npc-ai-and-squads)
11. [Enemies and the TestingGrounds](#enemies-and-the-testinggrounds)
12. [Character customisation](#character-customisation)
13. [Menu, HUD and UI](#menu-hud-and-ui)
14. [Developer panel](#developer-panel)
15. [Performance](#performance)
16. [Performance and streaming](#performance-and-streaming)
17. [Edit-time developer tools](#edit-time-developer-tools)
18. [Code layout](#code-layout)
19. [Not included](#not-included)

## Controls

These are the **default** keys. Every rebindable key lives in `src/ReplicatedStorage/Demo/Keybinds.luau` (`Keybinds.DEFAULTS`); input is read in `DemoClient/Controller.luau` (`Controller.began` / `Controller.ended`, plus the `DemoDodge` / `DemoJump` actions) and the in-game list is the Controls page (`DemoClient/Menu.luau`, `DemoClient/KeysPage.luau`). Keys typed into a text box are ignored. See [Rebinding keys](#rebinding-keys).

| Input | Action |
|---|---|
| **LMB** | Light attack, a three-hit chain. Next to a guard-broken foe it is a **riposte**; while crouched behind an unaware enemy it is a **backstab**. |
| **F** (hold) | Heavy attack; hold to charge. |
| **RMB** (hold) | Guard. Raise it just before a blow lands to **parry**. On a Hook Point, RMB fires Vine Grapple; hold after latching to swing. |
| **Q** | Roll. With no movement key held it becomes a backstep. In the air: Rootdash, or Petalstep for a Briar Nature, if your kit knows it (`Thornwork.luau`, `claimQ`). |
| **Space** | Jump, vault low walls, climb ledges. In the air it grabs a ledge, in water it swims up, from a slide it leaps out at slide speed. |
| **Left Shift** (hold) or **W W** | Sprint |
| **Left Ctrl** | Crouch / sneak. From a sprint it starts a slide; tapping it in a slide ends in a crouch; on a climb it lets go; in the air it is Rooted Drop, if your kit knows it. |
| **1 2 3 4 5**, then **Z X C V** | The 9 ability slots: thorn powers on the sword path, or spells on the magic path (one path per life) |
| **Tab** | Swap the 9-slot bank: THORN / BLOOM before the choice and on the sword path; the magic path has only the Weave bank (the Rootfather's Line keeps all three) |
| **6** | Use your readied Art |
| **7** | Use your ancestor Echo |
| **R** | Drink a lantern draught (heal flask) |
| **H** | Sheathe or draw the blade. Sheathed: no attacks, 12% faster movement. Attacking while sheathed draws first, then strikes. |
| **T** or **Middle mouse** | Toggle lock-on |
| **A D / W** (hold on the third light) | Sword path, Eye II: step-cut (side) or shoulder check (forward) |
| **B** | Sword path, Eye II: Ember Breath, on the beat after a parry or roll |
| **G** (hold 0.7 s) | Grip (finish) a downed body within 8 studs |
| **E** | Use (pads, braziers). Hold E at a Slingpell to wind it. |
| **K** (while crouched) | Thornsight |
| **N** (hold) | Squad hand-sign wheel (while held, 1-6 pick hand signs and cast nothing) |
| **J** | Magic path: take out or put away the grimoire |
| **L** | Magic path: open the grimoire's 3D reading view |
| **Left Alt** (hold) | Show health and posture numbers |
| **M** | Menu |

### Rebinding keys

- **Where:** Menu (**M**) > **Controls**. Click an action's key plate, then press the new key. Click away or press **Backspace** to cancel. **Reset to defaults** puts every key back.
- **Can be rebound:** the 9 slots, Bank, Art, Echo, Heavy, Dodge, Ember Breath, Jump, Sprint, Crouch, Sheathe, Flask, Lock-on, Thornsight, Grimoire, Read (L), Finish, Sign wheel and Menu. Allowed keys: B C F G H J K L M N P Q R T U V X Y Z, 0-9, Tab, Left Shift, Left Ctrl, Space and `` ` - = [ ] ; ' , . \ ``.
- **Cannot be rebound** (shown as "(fixed)"): LMB, RMB, W A S D, E, I / O (zoom), Esc, Backspace, Slash, Return, the F-keys, Left Alt and Middle mouse. Picking a refused key shows "can't be bound".
- **Clashes swap:** choosing a key another action uses swaps the two, with a note. Moving Jump off Space also unbinds Roblox's own Space jump, so a slot on Space casts without a hop.
- **Binds save** with your profile (`data.settings.binds`, only the keys that differ from the defaults) and come back on rejoin. The server checks every save (`Keybinds.clean`: known actions, allowed keys, no two actions on one key, at most 40 entries, one save per 2 s); a save refused for timing retries once 2.5 s later. A bad stored table falls back to the defaults.

**Input buffer.** A light, heavy or roll pressed while you are still locked in another action fires on the first allowed frame, if that comes within `TIMING.buffer` (0.35 s). Taking a hit clears the buffer (`Controller.luau`, `begin`).

## Loading and boot

1. **Loading screen** (`src/ReplicatedFirst/LoadingScreen.client.luau`, `src/ReplicatedFirst/Veil.luau`). Removes Roblox's default loading screen and raises the "Veil", an animated title card for *Embermarch, The Testing Grounds*. A progress thread fills while status lines cycle ("Stretching the canvas", "Mixing the pigment", ...) next to control hints. When the game is loaded and the asset queue is nearly empty it shows "Press any key". It waits at least 4.5 s, and stops waiting for downloads after 30 s. A key press turns the veil black; it fades once the character is in. Progress is shared through the player attributes `LoadingState` (`loading` -> `ready` -> `begun` -> `done`), `LoadingBegun` and `SceneReady`.
2. **Server spawn** (`src/ServerScriptService/Demo/DemoServer.server.luau`). `CharacterAutoLoads` is off; the server spawns every body itself, always R6, cloned from `StarterPlayer.StarterCharacter` (or built from the player's avatar with modern clothing and accessories removed). The save loads first, then the body spawns at the TestingGrounds `SpawnLocation`, placed on the ground. While the title screen is up the body is anchored, in the `Title` collision group and untargetable. It is released when the client sends `Begun`, or after 120 s at most.
3. **New characters go to the Hall.** A player with no saved character, or one who chose Reset, wakes on a dais in `workspace.Hall`. The server checks each choice (look and outfit via `Outfit.validate`, a permitted cape, a weapon from `WEAPON_IDS`, sword style, thorn Nature, Arts, thorn slots). On `HallDone` the character is saved and sent to the TestingGrounds.
4. **Client boot** (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Boot.client.luau`). Loads every client module and preloads every animation id in batches of 10, plus capes, boss armour and VFX, so a first use does not stall a frame. It also hides the Roblox backpack, health bar, player list and emote menu; lights world fires tagged `EmberCandle` / `EmberFire`; sets camera zoom to 7-16 studs; turns proximity prompts off while your hands are busy or a screen is open; says `Hello` to the server; and on every new character binds controls, resets the camera and clears death or downed screens.

## Combat and movement

Your own screen plays every swing, guard, roll and draught the instant you press it. The server then checks each claim (timing, reach, facing, line of sight, cooldowns) before any damage counts, and alone owns health, posture, stuns and outcomes.

- Client: `DemoClient/Controller.luau`, `CameraRig.luau`, `Hud.luau`, `State.luau` (remotes, settings, screen state), `Kit.luau`, `SwordFx.luau`, `Footfall.luau`, `Duel.luau`
- Server: `src/ServerScriptService/Demo/Combat.luau` (the referee), `Downed.luau`, `HitHistory.luau`, `Missiles.luau`, `Wreck.luau`, and the combat wiring in `DemoServer.server.luau`
- Shared numbers: `src/ReplicatedStorage/Demo/DemoConfig.luau` (`PLAYER`, `TIMING`, `FX.hitstop`, `WEAPONS`, `GRIPS`, `OPENINGS`)

### Weapons and attack chains

Each base weapon has three lights, one heavy, a riposte and a guard (`DemoConfig.WEAPONS`). Times in seconds, reach in studs.

| Weapon | Lights (damage) | Heavy | Riposte | Guard reduce / parry window | Move speed |
|---|---|---|---|---|---|
| Longsword | 24, 24, 34 (third has knockback and a lunge) | 48, charge up to x1.5 | 110 | 60% / 0.18 | x1.00 |
| Sword and Shield | 20, 20, 30 | **Bash**: 14 damage, 55 posture, heavy knockback | 80 | 85% / 0.20 | x0.95 |
| Greatsword | 38, 38, 56 | 70, charge up to x1.7 | 150 | 50% / 0.15 | x0.90 |
| Sword and Rondel | 20, 22, 30 (third has a 300 degree arc) | Lunge 48, charge up to x1.5 | 95 | 75% / 0.20, plus an automatic **counter** after a parry | x1.04 |

The Hall's weapon picker offers `DemoConfig.WEAPON_IDS`: Marchwarden, Fenwater Shortsword, Redfield Greatsword, Longsword, Sword and Shield, Greatsword and Sword and Rondel. On a `Thorned` body, Marchwarden, Fenwater and Redfield become their thorn forms (Thornwright, Briar Fang, Rootbreaker; `DemoConfig.THORN_FORMS`). Unique weapons reuse a starter's moves with multipliers (`damageScale`, `postureScale`, `lifesteal`, `parryHeal`). Inside a Wall a unique blade strikes with its base weapon's numbers (`DemoConfig.weaponOf`).

- **Light chain.** Windup, active frames, recovery. You sit out the full recovery (never under `OPENINGS.minOpen`, 0.3 s). Pressing within 0.4 s of the lock ending moves to the next link; otherwise the chain restarts. The server enforces 1 -> 2 -> 3 and refuses swings that start too soon (`Combat.luau`, `onSwing`).
- **Heavy.** The press sends a "began charging" mark; the release must come at least `windup x 0.85` later, and the server caps the claimed charge to what the hold time could produce. A heavy commits you to its whole recovery.
- **Hitstop** (`DemoConfig.FX.hitstop`): light 0.07 s, chain finisher 0.10, heavy 0.12, charged heavy 0.16, parry 0.14, riposte 0.20. Big hits (heavy, charged heavy, chain finisher, Oathcut, Falling Star) scale it by blade weight, clamped to 0.067-0.16 s, and add a camera shake and punch; lights only get a light shake. Weight: Greatsword / Redfield / Rootbreaker 1.3, Sword and Rondel 0.85, Fenwater / Briar Fang 0.65, others 1 (`Controller.SWORD_WEIGHT`).

### Sword movesets

Every sword has its own animation set (`ReplicatedStorage/Demo/SwordSets.luau`, design in `emb_notes/progression/build/sword_moveset_bible.md`): Stance, Draw, three lights, a Kindled finisher (L3K), Heavy, Riposte, Parry, Block, Dodge-cut, Run, Oathcut and Falling Star. Each also has its own swing trail (`DemoClient/SwordFx.luau`). Sword marker effects (glint, eye glow, plant, flourish, trail flick on the hit) are mirrored to every client, so the person you hit sees them too.

| Sword | Style | Moves | Trail |
|---|---|---|---|
| Longsword | "Oath of Steel": textbook two-hander | High guard; diagonal wrath-cut, horizontal, lunge thrust | White steel |
| Marchwarden | "Warden's Wheel": each cut winds into the next | Mid guard; rising diagonal, wheel, 360 spin | Amber |
| Thornwright (thorn Marchwarden) | Overgrown wheel | Marchwarden set; own stance, draw, ground-dragging "Briar Wheel" L3 and its own L3K | Thorn, with vein sparks |
| Fenwater Shortsword | "Fen Hound": the fast sword, boxer footwork | Low crouch that breathes and bounces; jab-stab, hook, lunge | Thin teal flicks |
| Briar Fang (thorn Fenwater) | Fen Hound with fangs | Fenwater set; own stance, draw, rising "Fang Rise" L3 and its own L3K | Thorn, with vein sparks |
| Redfield Greatsword | "Forge-Chapel Zweihander": half-swording | Both hands on the grip; rotation cuts, ricasso thrust, ground-smash heavy | Heavy ember |
| Rootbreaker (thorn Redfield) | Grave-knight zweihander | Redfield set; point-down stance, own draw, "Root Rend" L3 and its own L3K | Heavy ember, thorn sparks |
| Greatsword | "Bonebreaker": all momentum | Blade on the shoulder; the swing pulls the body after it | Wide ash smear, dust on landing |
| Sword and Shield | "Bulwark": the shield leads | Sword resting on the shield rim (shield on the left arm); over-shield chop, around-shield cut, "Hook and Hew", shield Bash | Short bronze arcs |
| Sword and Rondel | "Twin Fang": reverse-grip rondel in the left hand | Swaying cross; diagonal, spin rake, "Twin Gale" 300 degree spin, counter after a parry | Twin thin red lines (sword and rondel) |

**Dodge-cut:** LMB in the last 40% of a roll or within 0.25 s after it; the sword's first light with a short lunge, same numbers. Not for magicians.

### Sword look and sound (polish, Studio v492)

All of this is cosmetic: no damage, hitbox, reach or timing value changed.

- **No blade through the body.** Every sword anim is checked numerically at 60 fps (blade capsule against the torso, head, arm and leg boxes; only the gripping hands may touch). Sword and Shield was re-animated so the shield sits clear of the torso (it used to sink 0.37-0.50 studs on every frame). The Sword and Rondel off-hand and the shield are now part of the check.
- **Trails** sit on the outer half of the real blade and are never wider than it. They are short (0.07-0.12 s) and dim enough not to bloom at night. Heavy, finisher and skill swings get a stronger core edge and a one-frame glint at the apex (`SwordFx.luau`).
- **Sounds.** Every sword has its own synthesised sound set (no samples), in four audio atlases (`emb_assets/models/progression/swords/uploaded_sfx.json`; `DemoClient/SwordSfx.luau`): draw, sheathe, light, heavy, finisher and charge whooshes weighted by blade (the Greatsword's are lower and slower than Fenwater's), impacts by material, block, parry, guard break, and a stinger per skill. A take never repeats twice in a row, with pitch and volume jitter. The old stone-door "grind" (the "tombstone" sound) is gone from sword actions and thorn powers, and guard break has its own steel crack. Another player's kit-sword hit rings once (the old extra slice sound is gone).
- **Crits and skills.** No flat ground circles and no cube rubble. Crits and ripostes draw a crescent slash arc in the swing plane that splits in two, with an impact frame for the attacker and the victim (a short high-contrast frame, no white flash), spark streaks and a scorch. Kindled spins a wheel of blade afterimages and flicks embers off. Cinder Court cracks race out from the blade with hot tips, then a short shockwave and a wall of rising embers marks its edge. Falling Star keeps its rise and star glint and lands with a scorch, racing cracks, sparks and a dust wall, all gone within 3 s.

### Swordsman Star tiers

Earned by Star only (spins and paid rolls never grant them) and checked on the server (`SwordPath.realm`).

| Tier | Stars | What changes | Look |
|---|---|---|---|
| T1 Tempered | 0-2 | Base set; at II the step-cut / shoulder check and Ember Breath (see [Sword path](#sword-path)) | The sword's own trail |
| T2 Kindled | 3-4 | The third light becomes the **Kindled finisher** (L3K), same timing with a bigger follow-through. Thorn forms use their own. IV: Flare Edge | Ember edge on the trail |
| T3 Sworn | 5-6 | **Oathcut**: LMB again after the third light adds a 4th link with a long tell; once per posture cycle it ignores block (a parry still answers it); then an 8 s rest | Trail in your Nature colour; eyes glow on lock-on |
| T4 Court / Starsworn | 7-8 | VII: **Cinder Court**: the blade driven into the ground raises a 10-stud ember ring for 6 s (60 s cooldown); inside it your parry window is doubled and a broken foe takes a sure riposte. VIII: **Falling Star**: a leap and meteor drop cut, unblockable (only a parry or a perfect roll answers it), once per fight. VIII: a perfect parry throws a gold star-glint crescent (6 damage, 4 on players, no posture) | Starlight trail |

Cinder Court and Falling Star take the first free offense slots and show on the hotbar with their cooldowns.

### Magician with a sword

A magic-path life holding a sword gets a self-defence set only, enforced on the server by the `Path` attribute:

- **Keeps:** that sword's basic three-light chain, Block and Parry, with the sword's own animations.
- **Loses:** heavy and charged heavy, riposte, Dodge-cut, Oathcut, Cinder Court, Falling Star, the parry flurry (the free re-raise after a parry), every Sword path technique, Star unlocks, sword progress and counters, sword-host grafts, the sword clauses of race and Echo rolls, and tier trails.
- **Longer parry rest:** x1.5 (see the table below). One well-timed parry still works, but a swordsman's sustained pressure wins the sword exchange.

### Guard, parry and posture

- **Guard.** A blocked blow deals `damage x (1 - reduce)`. The guard covers a 200 degree arc and needs a drawn blade. Unblockable blows go through.
- **Posture.** Each blocked blow adds `max(damage x 2.2, the blow's posture value)` strain toward 100. Recovery starts 1.4 s after the last strain at 16/s, faster at higher health, at 40% speed while guarding. Stored on the character as `Posture`, `PostureMax`, `GuardBroken` (`Combat.luau`, `strain` / `postureTick`).
- **Guard break.** At 100 the guard snaps: for 1.4 s (`TIMING.guardBroken`) no attacks, guard or casts; roll and guard return 0.15 s early (`TIMING.early`). Posture resets to 35%. Guard-breaking blows snap it regardless of posture.
- **Parry.** A guard raised within the weapon's parry window (plus a small latency allowance) before a blow turns it fully, removes 25 posture and plays a parry hitstop. After a parry, the next raise within 0.8 s gets a fresh window, so you can meet a flurry blow for blow. Otherwise a new window needs a rest of `2 x parryWindow` (plus latency) since the last raise, so guard-tapping does not give constant windows (server `Combat`, "Block").
- **Parry rest (cooldown) by weapon:**

  | Weapon class | Swordsman | Magician (x1.5, no flurry) |
  |---|---|---|
  | Longsword (Longsword, Marchwarden, Thornwright) | 0.48 s | 0.72 s |
  | Shortsword (Fenwater, Briar Fang) | 0.64 s | 0.96 s |
  | Greatsword (Greatsword, Redfield, Rootbreaker) | 0.42 s | 0.63 s |
  | Sword and Shield, Sword and Rondel | 0.52 s | 0.78 s |
- **Parried attacker (PvP).** A player parried by another player is staggered 0.9 s (`TIMING.parried`) and takes 30 posture.
- **Late guard.** A guard raised within 0.45 s before the hit shows red "failed parry" sparks (`Controller.blocked`).

### Riposte

Light attack next to a guard-broken target (a foe with `Broken`, or a player with `GuardBroken`), within 7.5 studs on the client and 9 on the server, with line of sight. The HUD shows a gold **Riposte** cue (`Hud.luau`). Once per second. On a player it uses up the broken guard, cannot be turned, and deals at most 45% of max health (`PLAYER.riposteCap`).

### Roll

15 studs in 0.42 s, **invulnerable for the first 0.22 s** (`PLAYER.iframes`, raised by some lineage modifiers). Rolls are at least `dodgeTime + 0.32` s apart; not in the air, during a heavy's committed recovery, or within 0.22 s of landing. The server only grants the dodge if the body actually moved (`Combat.strikePlayer`, `rolled` check). Rolling lowers the guard and resets the light chain.

### Taking hits

Every blow on a player, from an enemy, a missile or another player, goes through `Combat.strikePlayer`, in this order:

1. No effect if the target is downed, has spawn grace (5 s after spawning, ended early when you attack), or is behind a thorn ward.
2. **Damage cap:** no single blow takes more than 55% of max health (`PLAYER.blowCap`).
3. **Dodged** inside roll invulnerability.
4. **Parried** inside the parry window.
5. **Blocked** if the guard is up: reduced damage, strain, maybe a guard break.
6. **Hit** otherwise: 25+ damage reels for 0.9 s, less flinches for 0.42 s (`TIMING.hurtHeavy` / `hurtLight`). A wound cancels a swing in progress.

A blow that would bring health to zero (block chip included) **downs** the target instead.

- **Rally.** 25% of each fresh wound can be won back: hitting someone within 3 s heals you by 25% of the damage dealt, up to the stored amount (`PLAYER.rallyShare`, `rallyTime`, `rallyPerHit`). Training dummies give no rally, Ember or lifesteal.
- **Draughts (R).** 3 flasks. Drinking takes 1.4 s and heals 40 just past halfway. Not while stunned or guard-broken. Inside a Wall, being hit before the heal lands wastes the draught (`Combat.luau`, `onDrink`).

### Lock-on, camera and feel

- **Lock-on (T)** picks the best-facing target within 55 studs well inside your view, favouring closer ones, steers the camera and marks it with a diamond. It drops when the target dies or disappears (`Controller.luau`, `toggleLock`; `CameraRig.luau`).
- **Camera.** Over-the-shoulder third person with shift-lock always on. Opening a screen frees the mouse. Shoulder side is a setting; the camera slides in near walls. Camera shake on hits, guard breaks and charged heavies can be turned off.
- **Footsteps.** Walk, run and crouch animations carry footstep markers; each step plays a sound and kicks up ground matched to the surface (stone, grass, wood, iron, snow, ice, cloth). A looping walk sound follows your pace (`Footfall.luau`).
- **Sword effects** (glints, slash arcs, impact frames, embers, hit sparks, vines from thorn blades) come from events the client already receives, with no extra remotes (`SwordFx.luau`). Marker effects fire once per marker (`SwordMoves.onMark`), including the draw's grab of the blade.

### Movement

| Move | Details |
|---|---|
| Walk / sprint | 15.2 / 21 speed. Near a foe or when locked on, the walk becomes a fighting pace. |
| Sneak (Ctrl) | 6.5 speed. Enemies notice you less and backstabs become possible. Loud actions (sprint, swing, roll, jump, guard) stand you up. |
| Backstab | While sneaking, LMB or F on an enemy within 6.5 studs facing away (not bosses or champions). The server decides (`Enemies.backstab` via `DemoServer`). |
| Slide (Ctrl from a sprint) | Launches at 28+ speed and slows by ground grip: ice and mud run on, sand stops short, slopes speed up or slow down (`DemoConfig.SLIDE`). |
| Vault / climb / ledge grab | Space at low walls or ledges, or in the air. Ctrl lets go. |
| Swim | 11 speed. No blade work in water. |

### Downed, grip and death

- **Downed** (`Downed.luau`): a killing blow leaves a player at 1 HP as a ragdoll for 25 s (`PLAYER.bleedOut`) with a HUD countdown, then death.
- **Grip (hold G 0.7 s)**: anyone within 8 studs can finish a downed body. You are placed beside it, play your sword style's rite, and it dies at the strike moment. Rites: Gilded Mercy, Quick Mercy, Soldier's Mercy, Cutpurse's Farewell (`DemoConfig.GRIPS`). A gripper who is killed or downed lets go. Gripping counts as a PvP blow and ends spawn grace.
- Carrying downed bodies is removed; `Downed.drop` only sets down anyone still carried.
- **Revive** (`Downed.revive`, used by abilities) brings a body up at 35% health.
- Enemies can finish a downed player (`Combat.onDowned` -> `Enemies.finishOff`).
- **Permadeath** (when the server's `Permadeath` attribute is on): the first death stains your line, a second ends it. Deaths in a Wall or the Hall don't count (`DemoServer.server.luau`, `onDeath`).
- **Combat logging:** leaving while downed, or within 20 s of being hit (`PLAYER.combatLog`), counts as a death (`PlayerRemoving`).
- Respawn 4 s after death (`PLAYER.respawnDelay`).

### PvP rules

PvP is always on; another player's body is a target like any foe (`Combat.luau`, `targetRoot`).

- **No PvP** in a Wall, in the Hall, against yourself, or against anyone with spawn grace.
- **PvP mark:** any blow between two players marks both for 20 s (`markPvp`, `DemoServer.server.luau`). While marked, the realm Ember bonus is held to the PvP cap.
- **Hit rate:** one blade blow on the same player per 0.2 s.
- **Melee burst cap:** 110 melee damage per attacker per player per 4 s.
- **Spell caps:** 30 damage and 35 strain per blow, 55 damage per pair per 4 s (`Weave.N.pvp`).
- **Strain cap:** a player's blow strains a guard by at most 70% of max posture (`PLAYER.strainCap`); guard-breakers still snap it.
- **Thorn scaling:** thorn powers and bleeds are scaled down against players; a bleed can never down someone.

### Server authority and anti-cheat

- **Flood limits:** at most 60 combat actions per second per player; on the Server Authority path at most 8 queued intents per player per frame.
- **Locks:** attacks are refused while sheathed, drawing, staggered, guard-broken, winding a spell, downed, carrying or gripping. Drinks are refused during any stun.
- **Hit validation** (`onHit`): each claimed blow is checked against the swing's timing window, reach plus target radius plus slack, a height limit, the facing arc, and a line-of-sight raycast.
- **Server Authority mode** (`workspace.AuthorityMode` = Server, `DemoConfig.SA`): the client no longer reports hits. The server finds them in `Combat.saHits`, rewinding targets by the attacker's ping (capped at 0.2 s) using `HitHistory.luau` (one second of root positions). Rolls are moved by the server. Fight input arrives through an `InputContext`; the old remote's Swing/Hit/Block/Dodge calls are ignored. While two players are PvP-marked, each client predicts its two nearest marked opponents (`Duel.luau`).

### Other hazards

- **Missiles** (`Missiles.luau`): thrown stones and apples are decided by the server and resolved through `strikePlayer`, so they can be rolled, parried, blocked or taken. They are aimed where you stood. The **Slingpell** training post (hold E) throws 10 shots, then reports how many you turned aside.
- **Breakables** (`Wreck.luau`): parts tagged `Breakable` break when an enemy slam or wrecking attack lands near them; parts sharing a `BreakGroup` break together. Clients animate the debris; `Wreck.restore()` puts everything back.

## Thorn powers, Arts, Echoes and Grafts

Thorn powers sit on the 9 slots (**1-5**, then **Z X C V**) in two banks swapped with **Tab**: **THORN** (offense) and **BLOOM** (support). A slot past what your kit knows stays empty. Agility powers are never slotted and cost no Ember. On top of that a player has one readied **Art** (6), one ancestor **Echo** (7), and **Grafts** riding sword moves.

**Who has the THORN and BLOOM banks** (owner, 2026-12-08; `Thorn.banksOpen`):

| Player | Banks |
|---|---|
| Not chosen yet (realms I-II) | Yes |
| Sword path | Yes |
| Magic path | **No.** Tab shows only the Weave; the race's thorn power sleeps |
| Magic path, Rootfather's Line | Yes (the only sword-mage) |
| Inside a Wall | Only the Wall's one kit power, never saved |

The server enforces it: `ThornServer.cast` and `setThorn` (SetThorn, Hall draft) refuse a magician's thorn slots, and `readyThorn` empties `Thorn_O1..O4` / `Thorn_S1..S4`. `remember` then clears just those slot values in the save (on choosing magic, on every spawn, and on leaving a Wall or the Crossing); nothing else in the save changes. A permadeath that frees the path brings the banks back. What still merges into magic: the race's Art (6), the Echo (7), the free agility powers, race stat modifiers, and grafts on the Mote and Ray spell hosts.

- Data: `src/ReplicatedStorage/Demo/Thorn.luau` (powers), `DemoConfig.luau` (`ARTS`, `EMBER`, `THORNSIGHT`), `Rolls.luau` (`ECHOES`, `GRAFTS`, `RACES`)
- Server: `src/ServerScriptService/Demo/ThornServer.luau`, `Echoes.luau`, `Grafts.luau`, `Thornsight.luau`
- Client: `DemoClient/ThornFx`, `Vines`, `ArtFx`, `EchoFx`, `Thornwork`, `Thornsight`, `Card`

### How a cast works

`ThornServer.cast` accepts a cast only if the power is in one of your slot attributes (`Thorn_O1..O4`, `Thorn_S1..S4`), your kit knows it (`Thorn.known`), its cooldown has passed and you can pay. It clamps aimed powers to range and stops them at walls, waits the **windup**, then runs the power's **shape** handler (`SHAPES.lash`, `SHAPES.volley`, ...). Offense powers are refused while sheathed and break a Greenmantle / Nightshade Veil cloak. Every client draws the cast (`ThornFx.cast`). Blows hit NPCs and players alike.

- **Cost** (`Thorn.cost`): the power's `blood` x your Nature's cost x any cost mods x 0.7 under a Blood Tether.
- **Overdraw** (`Lineage.afford/spend`): missing Ember is paid from health at 1.5 health per Ember; a cast that would drop you below 10% health is refused. Heals (Mend, Bloom, Heraldic Ward) never overdraw.
- **Ember** (`DemoConfig.EMBER`): +6 for landing a hit, +5 for taking one. It regenerates alone only up to 25. Max Ember is `90 + 4 x Thorn stat`, x1.5 from Star 1 (capped at x1.2 in PvP; `Lineage.vitals`, `Lineage.emberScale`).
- **Thorn stat** scales thorn damage (+2% per point over 5), reach and Art cooldowns. Star 5+ adds +0.5 reach and doubles Ember regen.
- **Cast style** (`Thorn.VARIANTS`): `kick`, `palm`, `blade`, `whip`, `back` or `burst`. Visual only; the server checks it against the power's allowed list.

### Offense powers (THORN bank)

Numbers at Star 0.

| Id | Name | Cost / CD | Effect |
|---|---|---|---|
| `thornlash` | Thornlash | 5 / 0.32 s (1.6 s after a full chain) | Three chained whip cracks within 14 studs: 13 / 13 / 22 |
| `briarvolley` | Briar Volley | 16 / 6 s | Fan of 5 thorns over 36 degrees to 70 studs, 9 each |
| `spearroot` | Spearroot | 22 / 6 s | Root spears up at the aim point (range 42, radius 5): 26, launches small foes |
| `bramblesnare` | Bramble Snare | 28 / 12 s | 11-stud net holds all inside 2.6 s and bleeds 4 x 4 |
| `barbedcoil` | Barbed Coil | 16 / 7 s | Hooked vine bites the first foe in line (12), drags it in, stuns 0.7 s |
| `rootquake` | Rootquake | 30 / 10 s | 36 x 7 stud line of vines: 28 plus knockback |
| `stranglerbind` | Strangler Bind | 26 / 14 s | Wraps one foe within 30 studs: 5 x 7 damage, 60 posture, holds 3 s |
| `rosemine` | Rose-Bloom Mine | 20 / 8 s | Seed lasting 30 s; a foe within 6 studs sets off a 9-stud burst: 40 plus knockback |
| `thornnova` | Thorn Nova | 55 / 20 s | 13-stud ring around you: 46 plus knockback |
| `thornstorm` | Thornstorm | 80 / 40 s | Channelled tornado: 14 pulses of 10 in 14 studs, drags inward |
| `rosewindcut` | Rosewind Cut (Briar signature) | 14 / 6 s | 120 degree arc to 17 studs: 24, x1.5 on staggered or broken foes |
| `chainbreaker` | Chainbreaker (Blackthorn signature) | 15 / 6 s | Harder Barbed Coil: 14 damage, 26 posture, 0.9 s stun |
| `edgevine` | Edgevine (Ironbriar signature) | 16 / 6 s | 100 degree arc to 15 studs: 28, x1.35 on weakened foes |
| `gildedsnare` | Gilded Snare (Gilded Thorn signature) | 24 / 11 s | 10-stud net: holds 3 s and bleeds |

### Support powers (BLOOM bank)

| Id | Name | Cost / CD | Effect |
|---|---|---|---|
| `mend` | Mend | 24 / 6 s | Heals 30% over 2 s: the friend nearest your aim within 22 studs, else you |
| `bloom` | Bloom | 34 / 16 s | 11-stud field for 8 s; your side heals 3% every 0.5 s |
| `thornguard` | Thornguard | 20 / 10 s | 12 x 8 vine wall for 6 s; blows from the far side are blocked |
| `rootward` | Rootward | 18 / 15 s | You and allies within 15 studs rooted 8 s: no knockdown or drag, 20% less damage |
| `lifegraft` | Lifegraft | 40 / 30 s | Revives the nearest downed player within 10 studs (adds a `GraftScars` count) |
| `bloodtether` | Blood Tether | 10 / 20 s | Links you with the nearest player within 30 studs for 30 s; thorn costs x0.7 for both |
| `greenmantle` | Greenmantle | 30 / 25 s | Leaf cloak for 12 s; casting offense breaks it |
| `heraldicward` | Heraldic Ward (Briar signature) | 28 / 18 s | 10-stud sigil for 7 s: heals 2% per 0.5 s, 25% less damage inside |
| `nightveil` | Nightshade Veil (Blackthorn signature) | 22 / 22 s | Greenmantle with a 10 s cloak |
| `anvilroot` | Anvil Root (Ironbriar signature) | 16 / 14 s | Rootward with a 13-stud radius for 9 s |
| `borrowedblood` | Borrowed Blood (Gilded Thorn signature) | 8 / 18 s | Cheaper 30 s Blood Tether |

### Agility powers (free, never slotted)

Client-side in `DemoClient/Thornwork.luau`; Rooted Drop's landing damage is checked by the server (`ThornServer.slam`).

| Id | Name | Key | Effect |
|---|---|---|---|
| `grapple` | Vine Grapple | RMB on a Hook Point | Vine to the nearest tagged `HookPoint` (up to 72 studs), pulls you in |
| `swing` | Vine Swing | Hold RMB after latching | Pendulum swing; release to fly on at current speed |
| `ledgesnatch` | Ledge Snatch | automatic | A vine catches a ledge you fall past while moving toward it |
| `rootdash` | Rootdash | Q in the air | One air dash per jump; shares the roll cooldown |
| `petalstep` | Petalstep | Q in the air | Briar's blink of up to 16 studs, stops at walls |
| `rooteddrop` | Rooted Drop | Ctrl in the air | Dive and slam: 16 damage in 10 studs plus knockback and stun, 2.5 s rest; needs a real fall |

A sprinting jump by a `Thorned` body also kicks a briar off the ground (visual only, `Controller.hop`). Rootdash and Rooted Drop are not in race kits (`Thorn.known`). Petalstep is known by every race in this build (marked as a shortcut in `Thorn.luau`), but Q in the air uses it only with the Briar Nature.

### Natures

The `Nature` attribute tweaks every thorn power (`Thorn.NATURE`); it switches off inside a Wall (`Thorn.natureOf`).

| Key | Name | Cost | Cooldown | Power | Notes |
|---|---|---|---|---|---|
| `noble` | Briar | x0.9 | x1 | x1 | Cheapest; Petalstep instead of Rootdash |
| `runaway` | Blackthorn | x1 | x0.88 | x0.95 | Faster, lighter |
| `blade` | Ironbriar | x1.08 | x1 | x1.12 | Harder, costlier; heaviest Rooted Drop |
| `upstart` | Gilded Thorn | x0.95 | x0.95 | x1 | Slightly cheaper and faster |

### Forms: the thorn grows with your Star

Powers are not swapped as you climb; each Star changes the vine you already have (`Thorn.FORMS`, `Thorn.formed`): damage, posture and healing multiply, reach and radius grow, and extra strands are added. Race-kit players use a gentler curve: at Star 8 it reaches x1.4 power and x1.25 reach, with no extra strands (`Thorn.curved`), and their growths stop at Star IV (`Thorn.grown`).

| Star | Form | Trait added (`ThornServer` `traits`) |
|---|---|---|
| 0 | The Seed | - |
| 1 | Sprout | - |
| 2 | Briar | **barbs**: every thorn blow bleeds |
| 3 | Bramble | +1 strand |
| 4 | Thicket | **embers**: the bleed burns harder |
| 5 | Grove | +1 strand; **binds**: a cast's last blow holds the foe 1.4 s |
| 6 | Canopy | **blooms**: the last blow bursts a fire rose |
| 7 | Hallow | +1 strand; **hallow**: the last blow drags the foe in and heals you 3.5% |
| 8 | Rootfather's Crown | all of the above, 4 strands |

**Growths** (`Thorn.GROWTH`; signature powers grow like the power they build on, `growAs`):

| Power | Star -> effect |
|---|---|
| Thornlash | 3: last crack hooks the foe in; 5: binds; 7: wrings into a thorn storm |
| Briar Volley | 5: roots; 6: fire roses where thorns land; 7: a second volley |
| Spearroot | 2: adds a snare; 4: a quake line runs to it; 6: a nova where it rises |
| Rosewind Cut / Edgevine | 3: a second arc sweeps back; 5: burning, bleeding furrow; 7: full 360 degree cut |
| Bramble Snare | 4: a quake line |
| Chainbreaker | 3: a snare where it bites; 6: a nova |
| Gilded Snare | 4: a quake line; 6: a nova |
| Mend | 3: also revives a fallen friend; 5: heals everyone near the target |
| Bloom | 4: adds a Rootward; 6: adds a Blood Tether to everyone inside |
| Thornguard | 2: Rootward behind the wall; 6: adds Greenmantle |
| Heraldic Ward | 6: roots everyone inside |
| Rootward / Anvil Root | 4: reaches everyone who can see you |

### Arts (key 6)

One readied Art (`DemoConfig.ARTS`), run by the server from Combat, drawn by `DemoClient/ArtFx.luau`.

| Id | Name | CD | Effect |
|---|---|---|---|
| `gildedcrescent` | Rosewind Cut | 6 s | Thorn crescent runs 26 studs along the ground: 32 |
| `warcry` | Ember Ward | 16 s | Only right after you are hit or guard-broken; 40 Ember. Throws everyone within 14 studs back. If it moves no one or meets a guard, you are stunned 0.8 s. |
| `chainlash` | Shackle Snap | 10 s | Spinning chain in 10 studs: 14, heavy posture, knockback |
| `drowningroot` | Strangler Bind | 16 s | Seizes the nearest foe in a 110 degree arc within 13 studs, squeezes 3 times over 3 s |
| `oathbrand` | Forgebrand Edge | 20 s | Blade deals x1.4 for 8 s |
| `shadowslip` | Bark Ram | 8 s | 16-stud charge: 26 to whatever is in the way |
| `gildedlash` | Gilded Lash | 9 s | 70 degree whip to 12 studs: 18, marks what it hits |
| `bannerbloom` | Banner Bloom | 16 s | 14-stud burst of 40 posture, no health damage |
| `lanternflare` | Thorn Nova | 14 s | 11-stud burning ring: 20 |

### Races: which power and Art a kit gets

Race-kit players know only their race's thorn power and Art, plus the free agility powers Grapple, Swing, Ledge Snatch and Petalstep (`Thorn.known`, `DemoConfig.knownArts`, `Rolls.RACES`). No race attribute defaults to Ashgraft. NPCs know everything. In PvP a race kit's thorn power or Art deals 25% of its damage to players (`Lineage.PVP_THORN`). On the magic path the race's thorn power sleeps (it lives in a bank slot) and only the Art carries over; the Split Root trait (2 charges on that power) sleeps with it.

| Race | Thorn power | Art |
|---|---|---|
| Ashgraft | Thornguard | Bark Ram |
| Hedgekin | Bramble Snare | Shackle Snap |
| Sloeborn | Nightshade Veil | Gilded Lash |
| Ironbark | Anvil Root | Forgebrand Edge |
| Roseheir | Heraldic Ward | Rosewind Cut |
| Giltsap | Borrowed Blood | Ember Ward |
| Veinwarden | Blood Tether | Strangler Bind |
| Glasswood | Rootward | Banner Bloom |
| Thornsworn Scion | Edgevine | Thorn Nova |

Inside a Wall everyone has only Thornlash, cut to 8 studs, plus Grapple, Swing and Ledge Snatch (`Thorn.WALL_POWER`, `Thorn.rowOf`).

### Ancestor Echoes (key 7)

Active abilities that grow with your Eyes: **Stir** from the start, **Wake** at Eye III, **Speak** at Eye VI (`Rolls.ECHOES`, `ServerScriptService/Demo/Echoes.luau`). Silent inside a Wall. Each has a visible tell (`DemoClient/EchoFx.luau`). "Twin" Echoes have a sword clause and a magic clause; only your path's clause runs. Effects that name allies currently reach only you.

| Key | Name | CD | Stir / Wake / Speak |
|---|---|---|---|
| `wren` | Old Wren's Caltrops | 14 s | Drop 3 caltrops; foes on them are 10% slower for 0.6 s / they chip 2 posture / drop them mid-roll |
| `hask` | Hask's Count | 18 s | For 5 s, blocked hits give +3 Ember (+2 vs players) / parries +5 (+3) / after 3 counts, next light or cast 0.1 s sooner |
| `tobin` | Tobin's Lantern | 25 s | Lantern reveals hidden foes within 15 studs for 4 s / allies see them / press again to throw it 25 studs |
| `edda` | Edda's Stride | 12 s | Next dodge within 3 s leaves a 1 s ash decoy / it flinches when hit / two dodges, two decoys |
| `widow` | The Two-Handed Widow | 10 s | For 4 s, hold a charged heavy or spell 0.3 s longer and cancel free / cancel leaves a feint glint / two cancels |
| `vey` | Vey's Mirror | 20 s | 1 s glass ring bounces spells back at 50% (35% vs players); asleep until Wake or until you have a spell / thorn powers bounce too / window 1.2 s |
| `corvin` | Corvin Barbtongue | 12 s | For 3 s, next riposte or Bulwark block snags: 10% slower for 1.5 s / also stops a roll 0.2 s / two snags |
| `garrick` | Garrick's Barrow Root | 16 s | Stomp roots one foe ahead 0.4 s (0.25 s vs players) / cone instead of line / chips 4 posture |
| `maud` | Maud of the Nine Knots | 14 s | For 4 s, chain's last link (or next Mote or Bond hit) hooks the foe 1.5 studs in / heavies and Rays too / hooked foe loses 3 posture |
| `ione` | Ione's Bell | 30 s | Bell for 8 s: allies within 12 studs regain posture faster / rings when a foe swings at your back / press again to pause a downed ally's bleed-out 5 s. Breaks after 3 hits. |
| `maren` | Maren's Hedge | 24 s | 6-stud living wall for 3 s (2 s vs players) blocks projectiles and spells / bends round you / bursts into barbs when it ends (4 posture) |
| `lark` | Lark, the Second Cut | 14 s | Within 1.5 s of a perfect parry, an after-image repeats your next move at 25% (10% vs players) / it can parry once / it carries your graft |

### Grafts

A graft is a small thorn rider on one sword host move: light chain, finisher, heavy or riposte; on the magic path Mote opens at realm 3 and Ray at realm 4 (`Rolls.GRAFTS`, `Rolls.GRAFT_HOSTS`, `ServerScriptService/Demo/Grafts.luau`). Grafts are chosen, never rolled.

- Fires once per swing, on the first body hit, only if you can pay its Ember (no overdraw).
- A red barb flash warns 0.1 s before the blow.
- A guarded blow never triggers a graft, except Bloom.
- Slots open with your realm: 1 at II, 2 at IV, 3 at VI, 4 at VIII. Grafts sleep inside Walls.

| Key | Name | Cost | Effect |
|---|---|---|---|
| `barb` | Barb | 2 Ember | Sting of 4% of the host's damage over 2 s |
| `snag` | Snag | +0.03 s windup | Foe 10% slower for 0.8 s (0.5 s vs players) |
| `hook` | Hook | -0.5 reach | Pulls the foe 1 stud in (never through a guard) |
| `sap` | Sap | x0.97 damage | +2 Ember on hit (+1 vs players) |
| `bark` | Bark | 3 Ember | +5% guard for 0.5 s after |
| `bloom` | Bloom | +0.03 s windup | Heals you 2% on a posture break (1% vs players) |
| `splinter` | Splinter | 3 Ember | Posture-only shard at 20 degrees, up to 12 studs (charged heavy only) |
| `rootgrip` | Rootgrip | 4 Ember, +1 s CD | Roots 0.3 s on hit (0.15 s vs players) |

Rolled parry traits in `Grafts.parried`: **Sap Thief** (`parrySteal`, a perfect parry steals Ember), **Mirror Thorn** (`parryBarb`, a perfect parry stings the attacker), **Thorn Memory** (`graftTwice`, after a perfect parry your next graft fires twice). After a rolled root, roll-stop, hook or snag, that player is immune to another for 3 s (`Rolls.CONTROL_GUARD`).

### Thornsight (K while crouched)

`DemoClient/Thornsight.luau`, `ServerScriptService/Demo/Thornsight.luau`. The screen turns grey-green; every guard within 90 studs draws its sight cone on the ground (red where it sees you, amber at the edges, green in the blind spot) and footsteps show as ripples. Free while still, 1.2 Ember/s while moving. Closes when Ember runs out or you stand.

### Technique cards

Every power, Art, Echo, Graft and sword technique uses one card style (`DemoClient/Card.luau`). Card text comes from `ReplicatedStorage/Demo/CardText.luau`, which gives each card a "Counter" line on how to beat it (Rootquake: "Step off the line. It only runs ahead.").

## Progression and paths

Progression is one ladder of **realms**, shown as your **Star** (0 to 8). Fill a goal row of counters through play, then break a **Wall** (solo trial). Each Wall raises your realm and opens an **Eye**. At Eye II you choose sword or magic at an altar, for the rest of that life.

The server owns it all. `src/ServerScriptService/Demo/Progress.luau` writes the save's progress record first, then mirrors it onto read-only player attributes (`Star`, `Path`, `Eyes`, `Stage`, `Count_*`, `Goal_*`, `WallOpen`, `WallNext`, `Ledger`, `Weave`, `Roots`).

### Realms, stages and counters

Names from `DemoClient/Realm.luau`:

| Realm | Thorn name | Sword path name | Magic path name |
|---|---|---|---|
| 0 | Dormant Seed | | |
| 1 | Rooted | | |
| 2 | Barbed | Kindling | |
| 3 | Briar | Kindled Blade | Lone Lantern |
| 4 | Ember-Thorn | Flare Edge | Noonglass |
| 5-8 | Binding Vine, Full Bloom, Hallowed Briar, Thorn Crown | | |

Each realm has stages **Low, High, Peak**, set by how full the goal row is (thirds), and only going up. Goal rows (`Progress.luau`, `GOALS`):

| To reach | Path | Goal row |
|---|---|---|
| I | everyone | 120 thorn hits landed, 30 banks |
| II | everyone | 360 landed, 90 banks |
| III | sword | 60 parries, 25 ripostes, 40 heavies |
| IV | sword | 90 parries, 40 ripostes, 40 Ledger chains |
| III | magic | 150 strong hits, 40 reactions, 2 spells Grasped |
| IV | magic | 220 strong hits, 70 reactions, 3 Grasped, 30 blooms |

Anti-farm rules (`Progress.luau`):

- **Rate cap:** each counter counts only so many events per rolling 60 s (for example landed 10, banks 4, parries 6).
- **Variety:** one power fills at most 4 of the last 10 counted hits; one bloom at most 2 of the last 5 banks; one foe at most 6 landed hits.
- **Only foes that fight back** count; the training dummy counts only before realm I.
- **PvP:** sword counters from PvP count only in your first 3 fights a day with each opponent, up to 6 per key per fight.
- Nothing counts inside a Wall or the Hall. Refused events show a HUD note such as "Try another power." (`Realm.luau`).

### Walls (trials)

Use a **Meditate** brazier (ProximityPrompt). If you are hurt or short of flasks it rests you first. With your counters full, meditating clones the Wall's room into one of 8 off-map pockets and moves you in; if all are busy you queue. Inside, the trial is **pure skill**: race, traits, Echoes, grafts and Arts are off (`InTrial`) and everyone gets the same kit, Ember and flasks.

A failed try with real effort earns a **Scar** (max 3) and a 60 s rest; leaving or failing without effort gives 180 s. Each Scar takes 5% off the Thicket's Grey Knight's health and 2 s off the Hedge's hold time, but does nothing while you carry the Stained Banner (your death state). Source: `src/ServerScriptService/Demo/Walls.luau`, `Progress.luau`; client rooms, beats and reward moments in `DemoClient/Walls.luau`.

| Key | Name | Realm | How it plays |
|---|---|---|---|
| `thorn.t1` | The Thicket Test | I | Three Risen Bones, then a Grey Knight. A thorn sector of the ring lashes inward every 8 s; lure the knight into it. 1 flask, 120 s. |
| `thorn.t2` | Hold the Hedge | II | Hold the gap 60 s. The clock runs only while you trade blows (block, parry or take hits) or no foes are left. Skeleton and Raider waves; a second lane breaches at wave 3. Each perfect parry adds 1 s (max 10 per try). Fail by leaving the zone too long or having your guard snapped too often. No flasks. |
| `choice` | The Crossing | II | The Path Choice, not a Wall: no foes, tries or Scars. Hold a grasp at an altar for 3 s (server-timed). Your path is saved before anything shows it. |
| `sword.t3` | First Kindled Blade | III | Bellows pulse on the server clock. Seven perfect parries on Ash Raiders fold the blade. Ember Breath on a pulse heats the forge, which cools by itself. Phase shift at fold 4. |
| `sword.t4` | Ashen Reflection | IV | Duel an ash copy of you with your weapon class and Form Ledger chain. At half health it moves through 8 glass panes; a pane glows gold before it steps out. |
| `magic.t3` | Sela's Lesson | III | Strike a foe on each bell toll to keep four lamps lit while Ash Acolytes snuff them. After six tolls the Grey Lampbearer comes; only a Sear on it at the twelfth toll (the Great Bell) ends it. Kit: Ember Mote, Sun Mote, Dawnlance. Passing grants the second root. |
| `magic.t4` | The Reflection That Casts | IV | Your four slotted spells are cast back from glowing panes. A spell of yours hitting the glowing pane turns its cast back and opens the Reflection for 1.5 s. |

### Choosing a path

The Crossing has one altar per path. In this build the magic altar is unlit (`DemoConfig.PATHS_OPEN = { sword = true, magic = false }`); grasping it shows "Not lit yet. You may wait, or take the sword." The magic path is fully coded and described below.

### Sword path

`src/ReplicatedStorage/Demo/SwordPath.luau` (shared), `ServerScriptService/Demo/SwordPath.luau`, `DemoClient/SwordPath.luau`; card text in `CardText.TECH`.

| Technique | Realm | Input | Effect |
|---|---|---|---|
| Tempered | II | Hold a direction on the last light | Nothing: normal finisher. Side: **step-cut** (x0.85 damage and posture, 5 stud lunge). Forward: **shoulder check** (x0.4 damage, x1.35 posture, knockback). All lights recover 5% faster. |
| Ember Breath | II | **B** on the beat after a parry or roll | Beat window 0.28-0.57 s after. On the beat: guard strain eases by 12 (6 in PvP) and your next light within 1.5 s comes 0.08 s sooner (never below a 0.25 s windup in PvP); then a 3 s rest. Off the beat: 1 s rest. |
| Kindled Blade | III | Passive | Heavies strain a raised guard x1.15 (x1.08 PvP); ripostes deal x1.15. |
| Style lean | III | Passive, by sword style | Soldier's Guard: 4% less strain. High Guard: heavies strain 4% more. Low Guard: first light after a parry recovers sooner. Flourish: step-cut goes 6 studs. |
| Flare Edge | IV | Hold the heavy (**F**) | +1 stud reach. A heavy held to half charge (or 0.5 s past windup on a weapon with no charge) throws a crescent at 46 studs/s, 40 degrees wide: 25% of the heavy (15% PvP), or 12 damage / 10 posture flat (7 / 6 PvP). |
| Barbs | III / IV | Needs a graft, outside Walls | III: a heavy that meets a guard marks that foe 6 s; your graft flash comes 0.2 s earlier near them. IV: the crescent leaves a 6 x 1.5 line of barbs for 2 s, biting 3 (4 on players). |

PvP stacking of rolled, Kindled and lean bonuses is clamped at x1.12.

**Form Ledger (realm III+).** Write a 3-link chain from cut, finish, step, check, heavy and guard, each timed early (0-0.8 s after the previous link), held (0.8-1.6 s) or late (1.6-2.4 s). Legal chains (`SwordPath.legal`): exactly 3 links, at least 2 kinds, finish / step / check must follow a cut, guard cannot be last. Default: `cut.early, check.held, heavy.late`. Landing it in order on one foe within 8 s counts toward Chains (once per foe per 10 s); it deals no extra damage. Editable only in the Hall or at a brazier, never mid-fight.

**Kit swords** (`ReplicatedStorage/Demo/SwordKit.luau`; also adds Knight and Thorn pauldron outfit toggles):

| Sword | Class | Bonus |
|---|---|---|
| Fenwater Shortsword | short | Quick cuts and a lunge |
| Briar Fang | short | x1.1 damage, lifesteal 2, thorn burst on hit |
| Marchwarden | long | x1.05 damage, x1.1 posture |
| Thornwright | long | x1.15 damage, lifesteal 3, thorn burst |
| Redfield Greatsword | great | x1.3 posture |
| Rootbreaker | great | x1.2 damage, x1.3 posture, thorn burst |

### Magic path (the Weave)

`src/ReplicatedStorage/Demo/Weave.luau` (data), `ServerScriptService/Demo/Weave.luau` (casts and hit judging), `DemoClient/Weave.luau` and `WeaveFx.luau` (input and drawing).

- Cast from the 9 slots (**1-5**, then **Z X C V**). A magician has no THORN or BLOOM bank, so the bar is always the Weave (only the Rootfather's Line still turns between all three with Tab). Slots open with your realm (`Weave.slotCap`: 4 slots, plus one per realm past IV, at most 9); the server refuses to slot or cast past the cap, and locked slots show greyed.
- Spells need the grimoire out (**J**); otherwise the cast is refused with nothing paid.
- Each spell costs Ember and has a rest. Being hurt in the windup loses the spell; the Ember stays spent.
- Rays track your aim in the windup (up to 35 degrees off) and lock for the last 0.25 s.
- Motes fly; a target that moves more than 3 studs from the aim point before arrival dodges.

**Roots** are Ember and Sun. At the Crossing you pick one; its two base spells fill Z and X. Sela's Lesson adds the other root.

| Key | Spell | Root(s) | Form | Opens | Ember / windup / rest | Effect (PvP in brackets) |
|---|---|---|---|---|---|---|
| `ember_mote` | Ember Mote | Ember | mote | II | 6 / 0.30 / 0.9 s | Straight coal, 16 damage, 10 posture (12 / 8) |
| `sun_mote` | Sun Mote | Sun | mote | II | 6 / 0.25 / 0.9 s | Fast glint, 8 / 6 (6 / 4); dazzles 0.3 s if the target looks toward it |
| `cinder_slug` | Cinder Slug | Ember | mote (weight) | II | 12 / 0.45 / 4 s | Slow heavy coal, 22 / 26 (18 / 22) |
| `glintstep` | Glintstep | Sun | step | II | 10 / 0.10 / roll's rest | Blink up to 12 studs; no cast or guard for 0.25 s after |
| `dawnlance` | Dawnlance | Ember + Sun | ray (focus) | III | 20 / 0.50 / 8 s | Instant lance, 26 / 18 (20 / 12), always Sears |
| `kiln_needle` | Kiln Needle | Ember | ray (focus) | IV | 18 / 0.55 / 6 s | Long beam, 30 / 14 (22 / 10), 70 studs |
| `halo_shackle` | Halo Shackle | Sun | bond (bind) | IV | 16 / 0.40 / 12 s | Holds a foe 2.5 s (1.5 s on players, then 6 s immune); target can still swing and guard; a heavy wound or 40 posture on the caster cuts it |

Nine more rows have no `live` flag (for example Coal Bulwark and Noonburst); they cannot be cast or slotted. PvP spell caps are listed under [PvP rules](#pvp-rules).

**Insight and Study.**

- Each spell has **Insight** 0-100. Below 100 it is **Unsteady**: x1.25 Ember and a misfire chance (10%, falling with Insight; one misfire in three also staggers you). At 100 it is **Grasped**. Inside a Wall every spell is steady.
- **Strong uses** give +3 Insight: a Mote from 30+ studs, a Ray from 40+, a Cinder Slug on a posture-broken foe, a Glintstep that dodges a blow, a Shackle held full length.
- Reactions give +2, and a first-ever reaction (new Codex entry) +15. Capped gains are limited to 12 per spell per minute.
- **Study** (Grimoire page): once you have seen a spell land, name its roots, form and truths. Right: +25 Insight once. Wrong: Study on that spell locks for 5 minutes.
- Unsteady, unstudied spell cards hide their root and form (`CardText.SPELL_HIDDEN`).

**Reactions.** A spell hit leaves a 4 s root mark. The next root to hit that body sets off a reaction, recorded in an 8-row Codex. A reaction's bonus is capped at 40% of the triggering hit.

| Incoming \ marked | Ember | Thorn | Sun |
|---|---|---|---|
| Ember | Stoke (posture bonus) | Alight (burst to foes within 8 studs) | Flare (dazzles foes within 10 studs) |
| Thorn | Charcoal (burning patch, 3 s) | Tangle (slows and stops +1 s) | |
| Sun | Sear (damage bonus) | Wither (posture bonus) | Zenith (delayed strike, radius 5) |

#### Grimoire: reading view and codex

`ReplicatedStorage/Demo/Grimoire.luau`, `DemoClient/Grimoire.luau` (readDress: the body book), `DemoClient/BookView.luau`, `ReaderRig.luau`, `PageInk.luau`, `Codex.luau` and `Menu.luau`.

Magicians carry a grimoire. Press **J** to take it out and **L** to read it; open the **Menu (M) > Grimoire** for the codex. Slots are bound through the existing validated server remote (`SetWeave`), so nothing about the server changed: 9 slots, the slot cap is set by realm, and slots can't be set in a Wall or a fight.

- **J** takes the book out or away (magic path only, never mid-spell). It wakes on a cast or fight and sleeps after 10 s calm.
- Its look tier follows your public Star: 2 = T1, 3-4 = T2, 5-6 = T3, 7-8 = T4.
- Cosmetic only: no timing or hitbox reads it.

**Reading view (L)**

- **The shot:** a front three-quarter two-shot. Your character stays whole and fully opaque on the left of the frame. The book stands open on a small lectern in front of you, about 2.6 studs from your chest, and turns its pages toward you and the camera. The spread fills at least 45% of the screen width. At 1080p the titles are about 54 to 65 px and the body text at least 22 px.
- **Floor rune.** A lantern-gold rune about 4 studs wide sits on the ground at the foot of the lectern. It is dim, with gold lettering.
- **One layout per open.** The view never flips mid-read. A mirrored shot is only chosen when the book opens.
- **One spread per spell.** The spread you are on is your pick.
  - The left page (verso) shows a live flipbook miniature of the spell and its epigraph.
  - The right page (recto) shows the title with its drop cap, the form line (only once you know it), the effect, the tie line ("Tied to ribbon Z"), a red wax seal for each key it sits on, and a margin note for the server's replies.
  - The first spread is **Contents** (keys sit where page numbers go) and **Study**. Study is a sentence: "Take [Ember], shape it as a [Mote], and ask it for [Weight]." Words you can click are underlined in wax.
- **Ribbons and tabs.** Nine silk ribbons fall from the foot of the gutter to nine key tabs under the book. Each tab shows its key letter, the spell on it, or "Star N" or "sealed" when the slot isn't open yet.
  - A spell's own ribbon lies in the gutter, never over text.
  - When you swap a key, the old ribbon drops first. Then the new one rises and the seal stamps in with a gold ring burst.
- **Controls:**
  - A or D turns the page.
  - A slot key, a click on a tab, or a right-click on a tab ties or unties a spell.
  - The fore-edge tabs (Index, Ember, Sun, Woven) jump between chapters.
  - One hint line under the tabs says what the next click does.
- **Closing.** The book closes on L, **J** (the grimoire goes away on the spot), a hit (a hard 0.15 s cut), M, unequipping, Downed, a Wall trial, or death.
- **Fallbacks.** If a wall, or another player, blocks the shot when you open the book, the view mirrors. If the mirror is blocked too, it refuses with "Find open ground to read."
- **What other players see:** your reading pose, with the body book shrunk to 0.7 and held open in front of you. It shows parchment pages with ink: your first spell and the list of tied slots. They never see your view. Everything is restored when you close the book. (Animations: GrimRead 84091590544530 and GrimRead_M 134147855862762.)
- **Star 8:** clearly a higher tier. The lectern board is gilt in gold leaf, the rune is brighter and its ring turns, and a larger, slow gold halo with the spells' constellation shows behind the book.
- **Checks:** a layout check every 0.5 s keeps the reader, book, tabs, ribbons, stem, laid ribbons and hint from overlapping. The same maths is checked at load at 16:9, 16:10, 21:9, 4:3 and the 545×561 test window, both normal and mirrored. It asserts that no ink is hidden, the spread is at least 45% of the width at 16:9, and the body and book stay apart.

**Codex (Menu > Grimoire)**

- The same book, drawn flat on the oak cover over the world, which is blurred and dimmed behind it.
- Navigation is bare text: `Ember Core · Grimoire · Cards · Controls`.
- Contents and Study work the same way as in the reading view, using the same page ink module (`DemoClient.PageInk`).
- The key tabs and ribbons sit under the book.

**Style rules**

- Parchment, iron ink, faded ink, gold leaf only as rules and rings, and red wax for seals and refusals.
- No bright panels, boxed tabs or letterbox bars.
- A soft vellum wash sits under every block of text, so ink never fights the leaf pattern.

**Spell visuals** (`WeaveFx.luau`): a tell layer with the same shape, size and colour at every tier, so the warning always reads the same, and a flourish layer that scales with tier. A Star 8 caster adds a cosmetic ground-break after impact over the same hit area; `DemoClient/Debris.luau` throws anchored, pooled rubble that never pushes bodies or blocks paths.

## Bloodline rolls (spins)

`src/ReplicatedStorage/Demo/Rolls.luau` (data and maths), `ServerScriptService/Demo/RollServer.luau` (rolls), `Shop.luau` (sales); screens in `DemoClient/Ledger.luau`, `SpinStage.luau` and `Bloodline.luau`, opened from the Hall's Spins tab (`DemoClient/Hall.luau`) or the menu.

**Layers:**

- **Race:** 9 races, each with a thorn power, an Art, sword and magic leans and small stat modifiers. Any race result has a 4% chance of a cosmetic "Lustrous" look.
- **Ancestor Echo:** 12 Echoes.
- **Traits:** passives. A spin draws a hand of 3 and you keep 1. At most 10 points slotted, one trait per family. Slots open at Eye 0, III and VI.
- **Bloodmark:** 16 looks, no stats, equal odds.

**Tiers:** Seed, Bud, Thorn, Bloom, Heartwood, each with a glyph as well as a colour so it reads without colour vision. Stat modifiers from race and traits are clamped per key (for example Max Health 0.92-1.06).

**Fairness rules in the code:**

- **Server-side rolls** with one `Random`; the result is saved before the client is told, so a disconnect cannot reroll.
- **Free first:** free Seeds are spent first; a bought Seed is used only when the press asks for one.
- **Paid only adds spins:** bought Seeds use the same pools, odds and pity. Pity counts every spin, free or paid.
- **Pity:** Race Thorn+ by spin 10, Heartwood by 50. Echo Bloom by 20, Heartwood by 50. Traits Thorn by hand 8, Heartwood by hand 40. If the guaranteed tier is empty for you it moves down one tier. Counters never reset silently.
- **No dead results:** you never roll what you already wear or slot.
- **Odds shown:** current odds per result, plus each trait's exact chance to appear in a hand. A price button opens the exact chances; Buy is only on that page.
- **Shards:** +1 per spin, +4 per duplicate. 60 Shards buy any result of your choice, one price for every tier.
- **Free Seeds:** a first life gets 3 Race, 2 Echo, 2 Trait, 1 Mark (after a permadeath wipe, only if that life chose a path and at most once a week, `Profile.wipe`); each new Eye a Trait Seed (extra at Eyes III, V, VI); first clear of each Wall a Seed of your choice; daily one Seed of your choice after 15 minutes of play (up to 3 waiting); weekly a Race Seed. Wall and Eye Seeds are given once per account.
- **Daily cap:** at most 20 bought Seeds planted per day.
- **Store gating:** behind a `Monetise` flag (off on live servers unless set), and respecting Roblox's `ArePaidRandomItemsRestricted` policy per player: restricted players are offered no paid random items.
- **Receipts:** credited once per PurchaseId, after a successful save write.
- **No products yet:** Developer Product ids are unset in this build, so nothing can be bought.
- **Where:** only in the Hall or at a brazier; never in a fight, a Wall or while hurt.

## Saves

`src/ServerScriptService/Demo/Profile.luau` keeps one versioned DataStore record per player: look and settings; the progression record (path, realm, stage, counters, Eyes, Wall records, Weave slots and Insight, Form Ledger); death state; what this life wears (`line`); and the account-bound bloodline (`bl`: Seeds, pity, Shards, Seedbed).

- **Sanitised on load:** unknown keys dropped, numbers capped, illegal trait sets refunded as Shards.
- **No overwrite after a failed load:** the player is sent off with a message and nothing is written.
- **Session lock** stops two servers writing the same save.
- **Write timing:** normal changes on a short throttle and always on leave; important changes (path choice, spins, purchases) at once.
- **Permadeath wipe** resets progress and look but keeps the bloodline and what this life wears. Grafts do not survive it.

## Perception gap

`ReplicatedStorage/Demo/PerceptionConfig.luau`, drawn by `DemoClient/Perception.luau`; NPC realms stamped by `ServerScriptService/Demo/PerceptionTags.server.luau`. A much stronger fighter is drawn differently **on your screen only**. Gap = their realm minus your Star:

| Gap | Band | What you see |
|---|---|---|
| under 2 | Clear | Normal |
| 2-3 | Blur | Body plus smoke-grey afterimages where each action starts and ends |
| 4-5 | Flicker | Body hidden while it acts; hits and openings still show it |
| 6+ | Unseen | Hidden for the whole exchange; only afterimages, sparks and blood |

Anyone engaged with you is capped at Blur (within 14 studs for an NPC or 18 for a player, or targeting or trading blows with you in the last 3 s). Downed and dead bodies are never hidden. The server never reads any of this.

## Server-checked movement

| File | Role |
|---|---|
| `src/ReplicatedStorage/Demo/FightSim.luau` | Shared fight simulation step, used only under Server Authority (`DemoConfig.SA`). Actions: `Light`, `Heavy`, `Guard`, `Roll`, `Breath`. Rolls and pushes use one persistent mover per body; client prediction stays in step with the server. |
| `src/ServerScriptService/Demo/GoServer.luau` | Server half of player movement. Each requested move is checked (allowed in this state, off cooldown, not stunned or downed, thorn power known) and capped in speed, height and distance. A refused move never happens on the server and the client's prediction rolls back. |
| `DemoClient/AnimMirror.luau` | Server Authority only: client animation tracks do not replicate, so each client sends what its Animator plays (id, time, speed, weight, priority, timestamp) and plays other players' tracks locally. |

Move types with caps in `GoServer.RULES`: lunge, carry, dash, thorn dash, blink, slide, glide, haul (vault), climb, ladder, leap, swim, rope swing, drop, fling, and dev-only `fly` and `run`.

## NPC AI and squads

`src/ServerScriptService/Demo/AI.luau` drives every non-boss fighter; bodies, attacks and damage are in `Enemies.luau`.

- **Sides.** Every agent has a side (`gorran`, `town`, `dead`, `mercy`, `ally`, ...). Every side except `ally` fights players and allies; allies fight everyone else. Enemy sides ignore each other unless one holds a grudge (for example after being hit). Kinds with `focus` fight only you, and nobody else fights them.
- **Shared knowledge.** A side shares last-seen positions; nearby allies are alerted when one spots a target (`AI.alert`); blows and shouts draw idle fighters within earshot (`AI.noise`).
- **Sight.** Range `aggro` (60 studs default), view cone about 75 degrees each side, anything within 10 studs sensed with clear line of sight. A sneaking player is seen at half distance in a ~60 degree cone and sensed only within 3.5 studs. Freshly spawned or protected players cannot be targeted. Wall foes always know where you are, out to 200 studs.
- **Attack tokens.** At most 2 agents (3 for a player's squad member) press one target at once. A token lasts 4 s and renews while attacking; the rest circle, flank or guard.
- **Choosing an action.** Each beat the fighter scores actions against the situation and its temper (`aggression`, `caution`, `cunning`, random per agent or set by definition); the best wins, with a little randomness.

| Action | Tends to win when |
|---|---|
| press | holds a token and is off cooldown |
| circle | no free token; keeps distance |
| flank | allies are on the foe and it is not behind them |
| guard / evade | a blow is incoming; guards more vs players who swing a lot |
| kick | foe blocks at close range; sooner vs players who turtle |
| leap | foe 11-22 studs away, clear path (kinds with `leaps`) |
| taunt | foe 12-34 studs away, at most every 15 s |
| call | outnumbered or hurt, allies further away |
| retreat | below ~28% health, more if shaken |
| cover | an ally is hurt and threatened |
| regroup | no progress toward the foe for 2 s |

- **Reading the player.** Tracks how often you swing, roll into wind-ups, and hold guard. Against frequent rollers it holds a blow at the top as a feint.
- **Leaders** give orders every 5-8 s (send a hurt ally back, kick a guard, flank). When a leader dies nearby allies become **shaken** (retreat more, press less) and shout it.
- **Barks.** Short generic lines; each fighter at most every 4 s, each side a given line at most every 2.5 s.
- **Movement.** Straight when clear, otherwise PathfindingService with water costed high (prefers bridges); hops, sidesteps or repaths when stuck; keeps spacing from its own side; leashed to home; sleeps with no player within 260 studs.
- **At rest.** Routines with their own idles: stand at a post, patrol and look around, wander, sit, warm at a fire, sharpen a blade.

**Squads** (`AI.squad/join/leave/order`, `ServerScriptService/Demo/Folk.luau`, `DemoClient/Folk.luau`). Lead up to 3 allies (`SQUAD_MAX`). Hold **N** for a wheel of six hand-signs and release on one; what you looked at when raising your hand sets the target or spot.

| Sign | Effect |
|---|---|
| Follow | trail behind you |
| Hold | stay put |
| Go there | move to the point you looked at (within 160 studs) and hold |
| Attack | attack the enemy you looked at, or any nearby |
| On me | stay within 15 studs |
| Stand down | weapons away |

The server checks every sign and ignores orders within 0.5 s of the last. Allies never die: below 20% health they kneel a few seconds, then rise at 60% (`Enemies.luau`, `hurtFriend`).

## Enemies and the TestingGrounds

`src/ServerScriptService/Demo/Enemies.luau` builds bodies, runs attacks, posture and staggers, and has the simple brains for dummies and bosses. Stats are in `DemoConfig.ENEMIES`.

- **Skeletons** lie dormant as bone piles until a player comes close.
- **Training dummies:** "Striking" only takes hits; "Parry" telegraphs a 0.6 s swing at anyone in front within 9 studs, and parrying builds its posture until it breaks.
- **Bosses** duel one target, stay leashed near home and show a boss bar. At half health they enter phase two; a boss with a `summon` list calls two followers.
- A normal enemy left alone 6 s regains health; one that falls out of the world is removed cleanly.

Testing roster:

| Kind | Name | HP | Posture | Notes |
|---|---|---|---|---|
| Skeleton | Risen Bones | 70 | 50 | dormant until approached; staggers when hit |
| Raider | Vennar Soldier | 80 | 70 | hunter, leaps |
| GorranSergeant | Vennar Serjeant | 200 | 140 | leader; thrust attack |
| MercyBlade | A Quiet Mercy | 130 | 100 | fights only you; throws knives (every 3.2 s, 9-34 studs) |
| GreyKnight | Grey Knight | 110 | 90 | `dead` side |
| TownGuard | Town Watch | 100 | 80 | sheathes at rest, leaps |
| Champion | The Varrish Champion | 900 | 220 | boss; unblockable thrust, feint heavy, phase two at 50% |
| Warden | Ser Aldren Grey | 1300 | 280 | shielded boss; guard-breaking kick, unblockable sweep; summons Grey Knights at 50% |

**TestingGrounds pads** (`src/ServerScriptService/Demo/TestingGrounds.server.luau`). Press **E** at a pad in `workspace.TestingGrounds` to spawn its enemy, dummy or ally.

- **Open to everyone:** Skeleton, Raider, Grey Knight, leashed to their pad (35 studs) and not hunting.
- **Developers and Studio only:** all other pads; their prompts are hidden from others.
- **Limits:** one press per pad per second; per-pad limits (1 enemy or 3 allies by default); at most 6 pad enemies alive in total.
- Enemies never spawn within 16 studs of the caller. Bosses wait 3 s before attacking.
- **Ally pads** spawn a guard or a captain (a leader) who joins your squad. **Clear pad** removes everything the pads made.

## Character customisation

`src/ReplicatedStorage/Demo/Outfit.luau` dresses an R6 body on the server (real character) and client (previews); `Outfit.validate` cleans any client choice.

- **Look** (`DemoConfig.LOOKS`): 6 skin tones; part-built faces (8 eye styles with eye colours, noses, mouths); about 50 hair styles (fitted Accessory meshes) in 8 colours.
- **Clothes sets ("origins")**: `runaway`, `noble`, `blade`, `upstart`. Each has three palettes of painted shirt and trousers, one optional piece (broken shackle, heirloom chain, leather bracers, steel pauldron) and its allowed capes. The origin only picks clothes and is never shown to players.
- **Garment** (`DemoConfig.GARMENTS.player`): the house's cloth, the Ash Coat, a dark robe or a plain tunic, dyed in the palette's cloak colour except the dark ones.
- **Capes** (`src/ReplicatedStorage/Demo/CapeKit.luau`): ten rigged capes; players may wear none, Wayfarer's cloak, Field cape, Hooded cloak, Half-cape, Swallowtail, Royal cloak, Road cloak or Burlap cape (`DemoConfig.PLAYER_CAPES`). Old cape names resolve to the closest new one.

Runtime cloth, faces and animation:

| File | What it does |
|---|---|
| `DemoClient/Cloak.luau` | Welds the cape mesh to anyone with a `Cloak` attribute and simulates it with SmartBone; bone limits stop crossing, back-clipping and floor-sinking; leg colliders push it aside. Without SmartBone capes hang still. |
| `DemoClient/Garment.luau` | Hangs a garment's moving parts (skirt, apron, cord) on bodies with a `Garment` attribute, with leg colliders. |
| `DemoClient/FaceRig.luau` | Faces tagged `LivingFace` blink, pant when winded, and breathe mist in the cold (`Cold` attribute or `ColdZone` parts). Eyes stay shut when downed or dead. Blink layers sit on an overlay part so the body's rendering is not rebuilt. |
| `DemoClient/FolkLook.luau` | NPC heads within 36 studs turn toward you, someone close in front, or glance about, eased and neck-limited. |
| `StarterPlayer/StarterCharacter/Animate.client.luau` | Replaces the stock R6 Animate: idle, jump, fall, land (heavier after a longer fall), ladder, sit. Your head turns toward the camera's look. |
| `ReplicatedStorage/Demo/Anim.luau` | Loads and caches tracks by name. A published id wins; otherwise the local KeyframeSequence plays (Studio only). Each NPC gets its own tempo (0.92-1.08) and loop start so crowds never move in step. |
| `DemoClient/Wind.luau` | Drives `workspace.GlobalWind`: a 5 studs/s westerly with gusts up to +11, bending grass, clouds, smoke and particles. Overridable with the `SceneWind` workspace attribute. |

## Menu, HUD and UI

- **Menu** (`DemoClient/Menu.luau`): **M** or the Menu button (top left); hidden in the Hall. Tabs: **Spins** (`DemoClient/Bloodline.luau`: Race, Skill, Perks, Color, every number from the server), **Ember Core** (your path and goals; the eyed-heart visual with sword, magic and thorn eye colours is `ReplicatedStorage/Demo/EmberCoreFx.luau`), **Cards** (a technique card for everything you can do now), **Grimoire** (magic path only: the codex, see [Grimoire](#grimoire-reading-view-and-codex)), **Controls**, and **Reset character** (confirmation required; server-checked and rate-limited; wipes the character and returns you to the Hall).
- **Health and posture** (`DemoClient/Standard.luau`): health is a war banner (top right) that burns from the tails; posture is a rope across the bottom that frays under strain and snaps on a guard break. Hold **Alt** for numbers.
- **Hotbar** (`DemoClient/Rood.luau`): `[bank, Tab] [1-5 Z X C V] | [6 7] | [R flasks] [blood]` (keys follow your binds). Empty slots show dim with their key. Slots on cooldown darken with the seconds left; slots you cannot afford are tinted red.
- **Combat HUD** (`DemoClient/Hud.luau`): hotbar, hit-direction marks around the crosshair (red for a hit, guard colour for a block), floating damage numbers (gold for crits), low-health vignette, lock-on diamond, riposte cue, styled interaction prompts, downed countdown (replaced by who is finishing you when gripped), death screen.
- **UI kit**: `DemoClient/Cloth.luau` (dark panels, brass hairlines, bone-white serif text: panel, plate, rule, bar, button, note) and `DemoClient/Ui.luau` (palette, fonts, sounds, instance builder).

## Developer panel

`DemoClient/DevPanel.luau`, with server handlers in `DemoServer.server.luau`. Opened with **F2** or the DEV button, but only the **server** decides who may use it: accounts on the developer list in `DemoConfig`, and anyone testing in Studio. For regular players the module only hides developer-only pad prompts. It has a search line and a Target row (acting on another player is checked and logged by the server).

| Tab | Contents |
|---|---|
| PROGRESS | realm, counters, next Wall, tools to move them |
| GRANTS | free developer spins and currencies (never paid ones, the Shop or Robux), path, realm, Walls, grafts, Echo, mark, traits, Wall visits (tour / send / watch as ghost), last 20 dev actions, read-only save view |
| SELF | heal, invulnerable, wound, fly, noclip, speed, server-wide permadeath toggle, race |
| THORN | Star level (0-8, appearance and power only), perception test, sword style, thorn Nature, any power in any slot |
| SHOWCASE | plays an ability on a clean stage against held dummies |
| FOES | spawn the roster or allies 12 studs ahead, break a guard, clear |

The footer shows the server pulse, your FPS and the `Perf` report.

## Performance

`DemoClient/Perf.luau` times every frame and keeps a quality tier: 3 at 55+ fps, 1 below 32 fps. It drops a tier after 4 slow seconds and rises after 6 fast ones.

| Tier | Cloth bodies | Reach | Rate |
|---|---|---|---|
| 1 | 3 | 24 studs | 30 Hz |
| 2 | 6 | 34 studs | 40 Hz |
| 3 | 10 | 45 studs | 60 Hz |

- Only the nearest bodies' capes and garments are tagged for SmartBone; the rest hang still. In a crowd only the nearest 3-4 swing at full rate, the rest at half.
- At tier 1 the client turns off sun shadows (at most once per session, never in Studio).
- Per-frame work connects through `Perf.hook`, which records each hook's cost in ms (`Perf.cost`).
- Also: `Wind` updates 10 times a second; `FaceRig` animates on an overlay part; `Boot` preloads in chunks; `AI` sleeps agents with no player within 260 studs; enemy models stream atomically (`ModelStreamingMode.Atomic`).

## Performance and streaming

- **Animations stay off clients.** `ReplicatedStorage.Demo.Animations` held about 274k KeyframeSequence instances (about 1 GB on every client). `DemoServer` moves it off clients at server start: in Studio it goes to `ServerStorage.DemoAnimations` for the dev tools, and live servers delete it. Clips play from their published ids (all 389 are in `ANIM_IDS`).
- **StreamingEnabled** is on (min radius 128, target 384, opportunistic stream-out). Player bodies and Wall and Crossing rooms stream atomically; the Gallery and the Hall are persistent. The server calls `RequestStreamAroundAsync` before moves (spawn, Walls, GoServer) and re-checks the player and body after the wait.
- **Streaming fixes:** `AnimMirror` stops and destroys a mirrored body's tracks when it streams out (the engine reuses the same Animator); a sword court that streams in late draws only its remaining time; HUD prompts that stream out are cleaned up.
- **Result:** about 1.1 GB less private memory per client (about 29%) in a 2-player test. Join time is unchanged.

## Edit-time developer tools

`src/ServerStorage/DemoTools/` holds scripts run from the Studio command bar; they are not part of gameplay.

| Tool | Purpose |
|---|---|
| `AnimBuilder.luau` | Writes R6 animations as KeyframeSequences from torso-space poses |
| `Choreo.luau` | Animation baker: per-key easing and beziers, joint overlap, overshoot and settle, noise, stepped frames, layers, mirroring, foot planting |
| `ChoreoSet.luau`, `ChoreoFolk.luau` | Combat and casting sets; townsfolk idles and gestures |
| `AnimGallery.luau` | Lays out every animation on its own body, 20 at a time |
| `Heartland.luau`, `HeartlandScatter.luau` | Import terrain tiles and scatter trees, rocks and bridges from a local tile server |
| `BuildMerrowCog.luau`, `BuildPellHouse.luau` | Build two set pieces (a ship at a jetty, a hall house and yard) from mesh kits |
| `ModelKit.luau` | Empty |

## Code layout

Rojo-style file naming: `*.server.luau` is a Script, `*.client.luau` a LocalScript, and any other `*.luau` a ModuleScript. Folders map to the Roblox services of the same name.

| Folder | Contents |
|---|---|
| `src/ReplicatedFirst/` | Loading screen and Veil title card |
| `src/ReplicatedStorage/Demo/` | Shared config and data: `DemoConfig`, `Thorn`, `Lineage`, `Rolls`, `Weave`, `SwordPath`, `SwordKit`, `Grimoire`, `CardText`, `Outfit`, `CapeKit`, `Anim`, `FightSim`, `PerceptionConfig`, `EmberCoreFx` |
| `src/ServerScriptService/Demo/` | Server: `DemoServer.server.luau` (entry), `Combat`, `Downed`, `HitHistory`, `Missiles`, `Wreck`, `ThornServer`, `Echoes`, `Grafts`, `Thornsight`, `Line`, `Progress`, `Walls`, `SwordPath`, `Weave`, `RollServer`, `RollsTest`, `Shop`, `Profile`, `GoServer`, `AI`, `Enemies`, `Folk`, `TestingGrounds.server.luau`, `PerceptionTags.server.luau` |
| `src/ServerStorage/DemoTools/` | Edit-time Studio tools |
| `src/StarterPlayer/StarterCharacter/` | `Animate.client.luau` |
| `src/StarterPlayer/StarterPlayerScripts/DemoClient/` | Client: `Boot.client.luau` (entry), controller, camera, HUD, effects, menus, cloth, faces, Weave, Walls, dev panel |

## Not included

- **SmartBone**, the third-party cloth library, is expected as a ModuleScript at `ReplicatedStorage.SmartBone` (`DemoClient/Cloak.luau`). Without it capes hang but do not move.
- **3D models, animations, images and sounds** are referenced only by asset id or by name; the assets themselves are not in this repository.
- **The Studio place.** The code relies on the place's instances (for example `workspace.Hall`, `workspace.TestingGrounds`, the `SpawnLocation`, `StarterPlayer.StarterCharacter`, Wall rooms, tagged parts such as `HookPoint`, `Breakable` and `EmberFire`), so this export is not a standalone build.
