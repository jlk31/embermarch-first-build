---
tags: [system, foundation, combat]
aliases: [Combat, Parry, Combat core, Melee]
---
# Combat and parry

## What it is
The sword combat core: a three-hit light chain, a charged heavy, guard, parry, the automatic parry counter on the Sword and Rondel, riposte on a broken guard, a roll with invulnerable frames, rally and Ember on hit. Plus lantern draughts (flasks), and thrown missiles that go through the same dodge, parry, block and hit path as a sword blow. The game is keyboard and mouse only (decisions 2026-12-03: "forget about controller too").

## Controls
> [!warning] Superseded (in code by 2026-12-07)
> Was: the block and heavy keys were unconfirmed ("F / RMB in the old notes"), and block was a hold plus a timed tap. Now: F (hold) is the heavy, RMB (hold) guards, and a guard raised just before a blow parries. R drinks a flask. See [[Decisions log]]. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

| Key | Action |
|---|---|
| LMB | Light attack, a three-hit chain. Next to a guard-broken foe (or player), a [[Glossary#Riposte\|riposte]]. Sneaking behind an unaware enemy, a backstab ([[Downed and backstab]]). |
| F (hold) | Heavy attack; hold to charge. |
| RMB (hold) | Guard. Raise it just before a blow lands to parry. |
| Q | Roll. With no movement key held it is a backstep. In the air, Rootdash (or Petalstep for a Briar Nature) if your kit knows it. |
| R | Drink a lantern draught (flask). |
| H | Sheathe or draw. Sheathed: no attacks. Attacking while sheathed draws first, then strikes. |
| Left Alt (hold) | Show health and posture numbers. |

A light, heavy or roll pressed while you are still locked in another action fires on the first allowed frame, if that comes within 0.35 s (`TIMING.buffer`). Taking a hit clears the buffer. Bindings: `src/StarterPlayer/StarterPlayerScripts/DemoClient/Controller.luau`.

## How it works (high level)
- **Client-predicted, server-refereed.** Your own screen plays each swing, guard, roll and draught the instant you press it. The server checks each claim (timing, reach, facing, line of sight, cooldowns) before damage counts, and alone owns health, posture, stuns and outcomes (`src/ServerScriptService/Demo/Combat.luau`).
- **Server Authority (opt-in).** With `workspace.AuthorityMode` set to Server, the client no longer reports hits. The server finds them (`Combat.saHits`) and rewinds targets by the attacker's ping, capped at 0.2 s, using `src/ServerScriptService/Demo/HitHistory.luau`. See [[Server Authority]].
- **Light chain.** Each sword class has a three-swing chain. Pressing within 0.4 s of the lock ending moves to the next link; otherwise the chain restarts. The server enforces 1, 2, 3.
- **Charged heavy.** The longer you hold F, the harder it hits, up to a per-weapon multiplier (x1.5 on the Longsword and Sword and Rondel, x1.7 on the Greatsword). The server caps the claimed charge to what the hold time could produce. A heavy commits you to its whole recovery. The sword-and-shield heavy is a bash.
- **Speed.** Player blows play 10% quicker than their tables were written (`DemoConfig.PLAYER_SWING` = 0.9). NPCs built from a weapon divide this back out, so their timings stay as they were.
- **Block.** A blocked blow deals `damage x (1 - reduce)`. The guard covers a 200 degree arc and needs a drawn blade. Each blocked blow fills your [[Glossary#Posture|posture]] by the larger of `damage x 2.2` and the blow's posture value. Posture recovers 1.4 s after the last strain, at 40% speed while guarding.
- **Guard break.** At 100 posture the guard snaps for 1.4 s: no attacks, guard or casts. Posture resets to 35%. Guard-breaking blows snap it regardless.
- **Parry.** A guard raised within the weapon's parry window before a blow turns it fully, removes 25 posture and plays a parry hitstop. After a parry, the next raise within 0.8 s gets a fresh window, so you can meet a flurry blow for blow. Otherwise a new window needs a rest of twice the parry window.
- **Parry counter.** The Sword and Rondel strikes back by itself out of a parry (see [[Swords]]). The server accepts the counter for 0.6 s after the parry, plus the 0.12 s latency allowance (`Combat.luau`, `onSwing`).
- **Openings and counter-hits.** Every committed blow leaves an opening (`DemoConfig.OPENINGS`), at least 0.3 s long, longer if the blow whiffs or meets a guard. A blade blow that lands inside a foe's opening is a counter-hit: x1.1 damage, x1.5 posture, and one flinch through hyper armour. A body standing open shows a dull gold rim (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Fx.luau`). Decisions 2026-12-02.
- **Riposte.** A light attack next to a guard-broken target (a foe, or a player with a snapped guard), within 7.5 studs on the client and 9 on the server, with line of sight. Once per second. On a player it uses up the broken guard and deals at most 45% of max health (`PLAYER.riposteCap`).
- **Roll.** 15 studs in 0.42 s, invulnerable for the first 0.22 s (`PLAYER.iframes`). Invulnerability is judged with the latency allowance, so a roll that was pressed in time still counts on a slow connection. Rolls are at least 0.74 s apart, and not in the air. The server only grants the dodge if the body moved. Rolling lowers the guard and resets the light chain.
- **Taking hits.** Every blow on a player goes through `Combat.strikePlayer`, in this order: no effect if the target is downed, in spawn grace (5 s after spawning, ended early by striking), or behind a thorn ward; the damage cap; dodged; parried; blocked; hit. A blow that would bring health to zero downs the target instead ([[Downed and backstab]]).
- **Damage cap.** No single blow takes more than 55% of max health (`PLAYER.blowCap`).
- **Rally.** 25% of each fresh wound can be won back: hitting someone within 3 s heals you by 25% of the damage dealt, up to the stored amount. See [[Glossary#Rally|rally]].
- **Ember.** Gained on hit and when hurt; spent by [[Thorn powers]].
- **Health does not come back by itself.** Rest at a brazier, out of a fight, to fill health and flasks. The next use meditates (decisions 2026-12-03, PS2). Code: `src/ServerScriptService/Demo/Walls.luau` (`rest`).
- **Lantern draughts (R).** Three flasks per life (`PLAYER.flasks`, plus any race or trait mods). Drinking takes 1.4 s and heals 40 just past halfway. Not while stunned or guard-broken. In a Wall, a hit before the heal lands wastes the draught. A new body starts with full flasks (`Combat.reset`); a brazier rest refills them.
- **Cooldowns start fresh with each body.** `Combat.reset` gives every new body a clean state, so Arts, thorn powers, spells and the ancestor Echo are all ready when you respawn. A Wall sets your own cooldowns aside on the way in and puts them back when you wake.
- **Missiles.** Thrown stones from ranged NPCs and the Slingpell trainer go through the same dodge, parry, block and hit path as a sword blow (`src/ServerScriptService/Demo/Missiles.luau`).
- **No stamina.** Removed for now (decisions 2026-11-23).
- **Sheathed means no attacks.** The old bare-hand fighting went with martial arts.

## Why
- "Combat feel: WEIGHTY AND DEADLY. Slower committed swings, few clean hits kill, posture and parry decide fights" (owner, 2026-11-23).
- "speed it up just a little bit" (owner, 2026-11-24): the reason for the 10% faster blows and walk.

## Status
> [!warning] Superseded (in code by 2026-12-07)
> Was: "Moving player posture to the server is new work for [[PvP]]." Now: the server owns player posture on both the old and the Server Authority path (`Combat.luau`, `strain` and `postureTick`). See [[PvP]]. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Code is in `src/ServerScriptService/Demo/Combat.luau` and `src/StarterPlayer/StarterPlayerScripts/DemoClient/Controller.luau`. Most of the old combat script was martial arts or dead code and has been cut down to the core (decisions 2026-11-23, Drop list).
- Built since the first build: the 55% per-blow cap (approved 2026-11-24), counter-hits and the gold Opening rim (2026-12-02), health only at a brazier (2026-12-03), and the Server Authority path (opt-in, 2026-12-04).
- Not built, though approved on 2026-11-24: the feint (a heavy into a block costs posture). The `feint = true` flag sits on two heavy definitions in `src/ReplicatedStorage/Demo/DemoConfig.luau`, but no referee code reads it.
- Not built, though approved on 2026-11-24: two roll charges and the perfect-dodge reward. A roll has one cooldown.
- Fix (daily run 2026-12-27): your screen kept the last life's cooldowns after a respawn, though the server had cleared them. A key could refuse for up to 26 s (the longest Echo) for no reason. `Combat.reset` now clears `EchoReady` and `EchoUntil`, `Combat.wake` puts them back after a Wall, and the client empties its Art, thorn and spell timers on a new body (`Controller.bind`, `Thornwork.luau`, `Weave.luau`). Not tried in Studio.

## Open questions
- Build the feint posture cost (approved 2026-11-24), or drop it? It is not in the referee.
- Build the two roll charges and the perfect-dodge reward (approved 2026-11-24), or drop them? Neither is in the code.

See also: [[Downed and backstab]], [[NPC AI]], [[UI]], [[Swords]], [[PvP]], [[Movement]], [[Server Authority]], [[Glossary]].
