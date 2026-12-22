---
tags: [system, combat, pvp, netcode]
aliases: [SA, Netcode, AuthorityMode]
---
# Server Authority

## What it is
Roblox's Server Authority mode. The server runs fights and checks movement from what each client sends, instead of trusting what the client reports. It is one switch for the whole place. The old client-reported path stays behind that switch. Server Authority has been on in the Studio place since 2026-12-06 (v319).

## Controls
None for players. Studio setting:

| Key | Action |
|---|---|
| `Workspace.AuthorityMode` set to `Server` (Studio, place settings) | Turns Server Authority on for the whole place (read into `DemoConfig.SA`). |

## How it works (high level)
- **One switch.** `DemoConfig.SA = workspace.AuthorityMode == Enum.AuthorityMode.Server` (`src/ReplicatedStorage/Demo/DemoConfig.luau`). It is place-wide, not per player.
- **Intents.** Fight input arrives as intents, at most 8 per player per frame (`Combat.intend`, `src/ServerScriptService/Demo/Combat.luau`).
- **Shared fight step.** The fight step runs on `BindToSimulation` (`src/ReplicatedStorage/Demo/FightSim.luau`).
- **Server finds the hits.** `Combat.saHits` checks the swing window, reach plus radius, a 6-stud height, the facing arc and line of sight (`src/ServerScriptService/Demo/Combat.luau`).
- **Rewind.** A target is judged where it was `min(ping + 1/60, 0.2)` s ago. The cap is `REWIND_CAP = 0.2` (`src/ServerScriptService/Demo/Combat.luau`). The server keeps its own hit history: one second of root positions, interpolated (`src/ServerScriptService/Demo/HitHistory.luau`, `HitHistory.SPAN = 1`).
- **Duel prediction.** While two players are marked for PvP, each client predicts its 2 nearest marked foes (`Duel.PREDICT_MAX = 2`, `src/StarterPlayer/StarterPlayerScripts/DemoClient/Duel.luau`). The server judges those hits at now.
- **Aimed spells.** Aimed spells read `player:GetCameraState()`. Spell hits use a Spherecast with ExcludeInstances (`src/ServerScriptService/Demo/Weave.luau`). See [[Magic and grimoire]].
- **Flood cap.** 60 combat actions per second per player.
- **Movement.** Every client move is checked against `GoServer.RULES` for speed, height and distance. The moves are slide, vault, ledge, climb, jump, swim, roll, Rootdash, Petalstep, Rooted Drop, grapple and dev fly. A refused move rolls the client back (`src/ServerScriptService/Demo/GoServer.luau`). See [[Movement]].
- **Exits need a real move (2026-12-22).** A slide's leap, a swing's fling and the pushes out of a vault or a climb are only taken out of a move the server let run, once per move (`finish` and `mayExit` in `GoServer.luau`, with a self-check). Before, a refused move also counted as "just ended", so a changed client could fake a slide or swing in mid-air and take a leap or fling from it again and again, and could repeat the leap all through one real slide. A refused move also no longer restarts that move's rest. Normal play sends one exit per move, so nothing changes there.
- **Animations.** Under Server Authority a client's own animation tracks do not replicate to other players. `src/StarterPlayer/StarterPlayerScripts/DemoClient/AnimMirror.luau` sends each player's tracks through `Remotes.Anim`. The server checks them: at most 12 tracks per call and 60 calls a second. The tracks are cosmetic. Other clients play them.

## Why
- **The owner's call.** 2026-12-04: "Yes use server authority". Research found Server Authority with prediction was the top new Roblox feature for fair PvP.
- **Parts chosen.** `BindToSimulation` for swing, block, parry and dodge. Duel prediction. Our own hit history, because there was "no native rewind yet". `GetCameraState` for aimed spells. Spherecast sweeps.
- **The gate.** The plain PvP harness numbers (72.4 / 60.72 / guard break), every Wall bot and the magic bouts all had to hold. The old path stayed behind one switch until the gate passed.
- **Owner call SA-J (2026-12-06).** Gate at 100 ms one way (200 ms round trip). 200 ms one way is out of scope. `AIM_COMMIT` is 0.25 for rays. Option (a), a grace cap of about 0.4 s on spells, was not chosen. Motes at 200 ms are accepted as unanswerable. This is the fix for the lag problem in [[Magic and grimoire]].
- **Trade-offs.** Input feels one frame later than on the old path. Prediction can mispredict and snap.

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Built: Server Authority on in v319 (2026-12-06). The movement port was v334. The animation relay was v350. Movement feel was matched to the old path in v370 (2026-12-07). Later saves v391 to v413 kept it on.
- Not published; live was v382. The two-player harness is exact on Server Authority at 0 ms and 100 ms.

## Open questions
- Hit, stagger, parry, slide and ladder animations have not been checked by eye under Server Authority (`UNFINISHED.md`).
- Bandwidth has not been measured.
- Jump rise is -3.4% and swim stroke is -7%. This is a stale measure.
- 13 snaps against 3 in 60 s of play. 10 of the 13 come from sliding or rolling into props.
- About 6 roll mispredictions come from the client-only Dodge animation pushing the Head below the floor. Owner call needed: a server roll pose, or a non-colliding Head.
- `decisions.md` said "live, opt-in". The code switch is place-wide, not per player. Which one holds? See [[decisions]].

See also: [[PvP]], [[Movement]], [[Combat and parry]], [[Magic and grimoire]], [[Decisions log]], [[Open items]], [[decisions]].
