---
tags: [system, progression, paths]
aliases: [Path, Paths, Path Choice, Sword path, Crossing]
---
# Paths

## What it is
A **path** is the weapon line you commit to for the rest of one life. At **Eye II** you go to the **Crossing**, a small room with an altar for each path, and choose sword or magic. The choice is saved before anything shows it. The sword path adds sword techniques and two Walls, `sword.t3` and `sword.t4`. Your thorn powers merge into the chosen path. The magic path is covered in [[Magic and grimoire]]; only its choice mechanics are here. Progress and Walls are in [[Progression and Walls]].

## Controls
| Key | Action |
|---|---|
| Hold Grasp for 3 s on the path's altar (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Walls.luau`, server `Walls.grasp`) | Commits the path. Magic has two altar prompts, HoldEmber and HoldSun, per the client code comment. The sword altar's prompt name is not in the scripts (the place file holds it). |
| Hold A, D or W on the third light (sword, Eye II and later) | Step-cut or shoulder check. Per README.md, not re-verified in code. |
| B on the beat after a parry or roll (sword) | Ember Breath. Per README.md. |
| Hold F at realm IV (sword) | Flare Edge. Per README.md. |
| Form Ledger editing | Only in the customisation hall or at a brazier, never mid-fight. Per README.md. |

## How it works (high level)
- **Who can choose.** You are offered the choice at realm II, with no path yet, and not on the Rootfather's Line (`src/ServerScriptService/Demo/Progress.luau`, `nextWall`).
- **The Crossing.** This room, `ThornwardCrossing`, has no foes, no flasks, no try, no Scar and no Seeds. It is a timed room with a 600 s limit (`src/ServerScriptService/Demo/Walls.luau`, `WALLS.choice`).
- **Grasp is refused unless** you are alive, not downed, at realm II, have no path yet, are not on the Line, stand within 8 studs of the altar, and `PATHS_OPEN` allows that path. Grasp requests must be at least 0.5 s apart (`Walls.luau`, `Walls.grasp`, `ungrasp`).
- **Magic also needs a root.** The root must be `ember` or `sun` (`src/ReplicatedStorage/Demo/Weave.luau`, `ROOTS_MVP`).
- **Commit.** The path, counters and stage reset, and for magic the weave is created. The save must flush. If it does not, everything rolls back with a note (`Walls.luau`, `commit`).
- **Magic altar is closed.** `DemoConfig.PATHS_OPEN` is `{ sword = true, magic = false }`. The magic altar refuses with "Not lit yet. You may wait, or take the sword." (`src/ReplicatedStorage/Demo/DemoConfig.luau`; `Walls.luau`, the altar refusal).
- **After the choice.** The Crossing ends 12 s after you choose (`HOME`). If you leave without choosing, the room rests for 180 s (`CROSS_REST`, `close`).
- **Eye tags.** Eyes I and II are tagged `thorn`. Eyes III and up take the path's name (`src/ServerScriptService/Demo/Profile.luau`, the eyes list; `Progress.luau`, `pass`).
- **Sword numbers** (`src/ReplicatedStorage/Demo/SwordPath.luau`, `N`):
  - The Flare Edge crescent travels at 46 studs/s, is 40 degrees wide, and does 25% of a heavy's damage (15% in PvP), or 12 and 10 flat (7 and 6 in PvP).
  - Barbs, a thorn rider that marks or bites a foe on a sword move, mark for 6 s at realm III. At realm IV they bite for 3 damage (4 in PvP).
- **Form Ledger chains.** Each foe has its own running chain: three links on that one foe, in order, inside 8 s (`src/ServerScriptService/Demo/SwordPath.luau`, `Sword.landed`). A blow on another foe, or a parry of its blow, does not break it. A chain that counts ends every other running chain, so one swing never counts twice.
  - Fix (daily run 2026-12-27): there was one chain per player, so a swing that also clipped a second foe, or a parry of one, threw it away. With two foes in reach the 40 chains Wall IV asks for could not be earned by cleaving. Not tried in Studio.
- **Sword Wall `sword.t3`** (`src/ServerScriptService/Demo/Walls.luau`, `FOLDS`): seven folds (`FOLDS = 7`). Heat starts at 70 and can reach 100. The fight changes phase at fold 4 for 2 s. `sword.t4` is an Ashen copy with 8 panes.
- **Thorn merge.** Thorn is not its own climb. Its forms change with your Star. Eyes I and II are `thorn`. Grafts open with realm: one slot at II, two at IV, three at VI and four at VIII (README.md).
- **Rootfather's Line.** This is an owner-only kit, identified by UserId in `src/ServerScriptService/Demo/Line.luau` (the value is not repeated here). The Line keeps the full kit, and it skips the Path Choice. `Line.path` returns `line` (`Line.luau`; `Walls.luau`, the choice check). **Mortal Guise** is an owner test mode that lets the Line wear a test path (`Line.luau`, `Line.guise`).

## Why
- The owner: "A player may follow only one path: sword or magic. Never both." (2026-12-02, [[decisions]], "One path per life".)
- "At Eye II, a grand choice in the Inner Hall locks sword or magic for that life." (2026-12-02, [[decisions]]. The decision calls the Crossing the "Inner Hall". See Status.)
- "Everyone starts on the thorn root ... ('thorns are the beginning of all')." (2026-12-02, [[decisions]].)
- The owner: the Rootfather's Line "skips the Path Choice (keeps both paths)." (2026-12-02, [[decisions]], the lead's default.)
- Rejected: "Plan 4.4 'More than one path' and Remembered Walls across paths are dropped." (2026-12-02, [[decisions]].)
- Magic players may use basic swordsmanship but "can never reach the sword path". The "Magic Swordsman" idea is not built. "Only the Rootfather was a sword mage." (2026-12-02 and 2026-12-06, [[decisions]].)
- Magic stays closed until balance holds. The owner: "magic vs sword balance is judged by a real-player 1v1 playtest, not the bot gate." (2026-12-07, [[decisions]].)
- Trade-off recorded by the lead: "Magic is not stronger than sword, so the 'not stronger' rule holds." (2026-12-04, [[decisions]].)

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Sword path: saved as P3 (v244). The Walls `sword.t3` and `sword.t4` are in code (`docs/Working notes/UNFINISHED.md`).
- Magic path: built, but `PATHS_OPEN.magic` is `false`. Re-gating was delayed until after Server Authority, then left for a real 1v1 (`UNFINISHED.md`; [[decisions]], 2026-12-07).
- Rootfather's Line Walls III to VIII are rooms only, not imported (`UNFINISHED.md`).
- Last Studio save was v413, and last published was v382 (`UNFINISHED.md`).
- Docs disagree: README.md says every player chooses sword or magic at Eye II "for the rest of that life". Decisions and `Line.luau` make the Line an exception. README does not mention the Line in its path section.
- Docs disagree: decisions call the Path Choice "in the Inner Hall". README and the code call it the Crossing. This note follows the code.
- Docs disagree: `Progress.luau` and `Realm.luau` say the Line counts landed hits and banks. `Progress.goals` returns nothing for the Line at realm II, so nothing counts. See [[Progression and Walls]].

## Open questions
- Magic balance: magic wins about 5 to 10% in bot bouts. The owner wants balance before the 1v1 (`UNFINISHED.md`).
- Does the magic path keep the full base-kit blade? The Ember Mote windup is 0.30 s, against a 0.40 s tell rule (`UNFINISHED.md`). Answered (2026-12-06): base sword moves only; see [[Decisions log]].
- Eye titles versus realm names (decisions).
- The Thornsworn Scion's spell-in-chain needs a rethink, because a sword mage spans both paths (decisions).
- Magic V to VIII and Line III to VIII rooms are not imported (`UNFINISHED.md`).

See also: [[Magic and grimoire]], [[Progression and Walls]], [[Thorn powers]], [[Permadeath and saves]], [[Races and rolls]], [[Customisation hall]], [[Server Authority]], [[Decisions log]], [[Open items]].
