---
tags: [system, progression, walls]
aliases: [Progression, Walls, Wall, Star, Realm ladder, Eyes]
---
# Progression and Walls

## What it is
Your power is one ladder with nine steps, shown as your **Star** (0 to 8). Each step is a **realm**. To climb, you fill the **goal row** for your next realm with **counters** from fights. Then you break the **Wall** for that realm in a solo trial room. Passing a Wall raises your realm and opens an **Eye** (one per realm, shown on the Ember Core). **Eye II** is where the Path Choice happens, at the Crossing (see [[Paths]]). A failed try leaves a **Scar**, a small permanent bonus that only Walls use. A first death sets a **Stain**, which the next Wall you pass clears. Permadeath rules are in [[Permadeath and saves]].

## Controls
| Key | Action |
|---|---|
| Meditate brazier (a ProximityPrompt tagged `Meditate`, `src/ServerScriptService/Demo/Walls.luau`, `Walls.meditate`) | Rests you if you are hurt or short of flasks. Otherwise it checks the Wall, then enters you or queues you. The prompt key is not set in code (unverified). |
| Wake prompt in a Wall room (`Walls.leave`) | Leaves the Wall. |
| Altar Grasp, held 3 s (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Walls.luau`, server `Walls.grasp`) | Makes the Path Choice at the Crossing. |
| M, Ember Core page (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Menu.luau`) | Opens the menu on the Ember Core page. |
| Normal combat keys | Work inside a Wall, but Arts, Echoes, grafts, race and traits are off there. |

## How it works (high level)
- **Realm names.** The Star names are Dormant Seed (0), Rooted, Barbed, Briar, Ember-Thorn, Binding Vine, Full Bloom, Hallowed Briar and Thorn Crown (8). Sword and magic paths have their own names at some steps: Kindling, Kindled Blade and Flare Edge for the sword; Lone Lantern and Noonglass for magic (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Realm.luau`).
- **Goal rows.** Realm I needs 120 landed hits and 30 banks. Realm II needs 360 landed and 90 banks. Sword III needs 60 parries, 25 ripostes and 40 heavies. Sword IV needs 90 parries, 40 ripostes and 40 chains. Magic III and IV have rows in the same table. A **landed** hit is a thorn hit that lands on a foe. A **bank** is a bloom (a support power) that you use well (`src/ServerScriptService/Demo/Progress.luau`, `GOALS`).
- **Stage.** Each row has a **stage** (Low, High or Peak). The stage is the average of how full each counter is, capped at full. Low is below one third, High is from one third to two thirds, and Peak is above two thirds. The stage only goes up, and the game announces each rise once (`Progress.luau`, `stageOf`, `restage`).
- **Rate caps.** Each counter has a cap per rolling 60 s. For example, landed is capped at 10 and banks at 4 (`Progress.luau`, `CAP`). This stops farming.
- **Variety rules.** One power can fill at most 4 of your last 10 counted hits. One bloom can fill at most 2 of your last 5 banks. One foe can give at most 6 landed hits. These are in `Progress.luau` as `SAME_POWER`, `SAME_BLOOM` and `PER_FOE`.
- **What counts.** Only foes that fight back count. The training dummy counts only at realm 0. Nothing counts inside a Wall trial or in the customisation hall ([[Customisation hall]]). A landed hit needs a thorn hit on a foe in the last 6 s (`Progress.luau`, `counts`, `FIGHT`).
- **PvP sword counts.** In a duel, the first 3 fights a day per opponent count, up to 6 per key a fight. A gap of 30 s starts a new fight (`Progress.luau`, `DUEL`). See [[PvP]].
- **Which Wall is next.** Realm I gives the Thicket Test (`thorn.t1`). Realm II with no path gives the Crossing (`choice`). With the sword path, realm II gives `sword.t3` and realm III gives `sword.t4`. Magic uses the same pattern. Otherwise there is no next Wall (`Progress.luau`, `nextWall`).
- **When you can try.** A Wall can be tried only when its row is full and its cooldown has passed (`Progress.luau`, `canTry`). There are 8 **pockets**, which are off-map copies of a Wall room. If all are busy, you queue (`src/ServerScriptService/Demo/Walls.luau`, `SLOTS`).
- **Entry cost and time limits.** Entry costs Ember, and some Walls also cost flasks. Time limits are: Thicket 120 s, Hold the Hedge 150 s, `sword.t3` 180 s, `sword.t4` 240 s, `magic.t3` 200 s and `magic.t4` 240 s (`Walls.luau`, `WALLS`).
- **Scars in a Wall.** The Thicket's Grey Knight loses health per Scar: its health is multiplied by (1 - 0.05 x Scars) (`Walls.luau`, the Thicket spawn).
- **Lamps in Sela's Lesson.** A foe snuffing a lamp shrinks its flame, and a lamp that is still lit gets its full flame back however the snuffing ends (`Walls.luau`, `unsnuff`). Changed 2026-12-28: a foe killed over a lamp, or cleared away by the Great Bell, left the flame at the size it had reached, so a safe lamp looked nearly out.
- **Pips on screen.** First Kindled Blade shows 2 guard pips, and each guard break turns one red. Sela's Lesson shows 4 lamp pips in the same place, which only the lamps change (client `Walls.luau`, `guardSnapped`, `on.lamps`). Changed 2026-12-28: a guard break in Sela's Lesson turned a lamp pip red and hollow, as if a lamp had gone out.
- **Cracked panes.** In both Wall IV rooms a pane cracks when the Reflection falls to 75%, 50% and 25% health, a different one each time (`Walls.luau`, `crackPane`, with a self-check). Changed 2026-12-28: with the 6 panes of The Reflection That Casts, the third crack fell on the pane of the first, so nothing new showed at 25%.
- **Failed tries.** A failed try with real effort gives one Scar, to a maximum of 3, and then a 60 s rest. A try without real effort gives no Scar and a 180 s rest. The rest is never shorter than the try itself. A run that is too fast is thrown out with no Scar (`Progress.luau`, `toll`, `fail`; `Walls.luau`, `close`).
- **Scars sleep while Stained.** While you are Stained, Scars count as zero (`Progress.luau`, `scars`).
- **Passing a Wall.** Your realm goes to the Wall's tier. Stage and counters reset. The first pass of a Wall clears the Stain, and the Eye for that realm opens (`Progress.luau`, `pass`, `cleanse`).
- **Dev tools.** Dev commands exist only in Studio, through the `DevProg` attribute (end of `Progress.luau`). See [[Dev panel]].

## Why
- The owner: "Walls are broken through by PURE skill, so they must not be easy." (2026-12-02, [[decisions]], "Stained, pure-skill Walls, Line default".)
- Walls are "tuned to be hard (a first-try clear is rare) but fair: telegraphed, no random one-shots, no stat checks." (2026-12-02, [[decisions]].)
- "Every Wall must be cooler than the one before it, and no two Walls are the same." (2026-12-02, [[decisions]], "Walls rule".)
- The owner: "you clear the stain by breaking through your next Wall." This replaced the earlier default that the Stain never clears by itself. Re-running an old Wall does not clear it. The code matches this (`Progress.pass`). (2026-12-02, [[decisions]].)
- "Scars sleep while Stained" was left to the lead and kept. (2026-12-02, [[decisions]].)
- Rate caps exist to stop farming (`Progress.luau`, comment on `CAP`).

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Built in code: the ladder, counters, stages, the Thicket Test (`thorn.t1`), Hold the Hedge (`thorn.t2`), the Crossing, `sword.t3`, `sword.t4`, and the `magic.t3` and `magic.t4` rows (`Walls.luau`).
- Closed: `PATHS_OPEN.magic` is `false`, so the magic altar is unlit (`src/ReplicatedStorage/Demo/DemoConfig.luau`).
- Not in code: sword and magic Walls V to VIII, and Line Walls III to VIII. Those rooms were built as Blender files, not imported, and have no `WALLS` rows (`docs/Working notes/UNFINISHED.md`).
- Last Studio save was v413. Last published version was v382, and later saves are not published (`docs/Working notes/UNFINISHED.md`).
- No human had cleared a Wall at the last check. "OWNER MUST TRY both Walls by hand" is still open (`docs/Working notes/UNFINISHED.md`).
- Docs disagree: the Wall area is called the "Inner Hall" in `Walls.luau` and in decisions, but README never uses that name. The customisation hall also goes by `InHall` and `workspace.Hall`, so the same word means two places.
- Docs disagree: decisions say the Path Choice is "in the Inner Hall". README and the code call it the Crossing. This note follows the code.
- Docs disagree: decisions say the Rootfather's Line "skips the Path Choice". The code keeps the Line at realm II with no Wall. See [[Paths]].
- Docs disagree: the Line's counters are described as counting landed hits and banks, in the `Progress.luau` header and `Realm.luau`. But `Progress.goals` returns nothing for the Line at realm II, so nothing counts.
- Docs disagree: README calls the Scar-gating state the "Stained Banner". Decisions say the stain is UI only and the physical banner is removed. `UNFINISHED.md` still lists a "Stained Banner clear visual" as open.

## Open questions
- Eye titles versus realm names (decisions, "Open owner calls"; `UNFINISHED.md`).
- Counter timing: a 0.25 s early allowance, a 0.12 s lock grace, and the shortsword windup (decisions; `UNFINISHED.md`).
- The owner must try both Walls by hand (`UNFINISHED.md`).
- Is about 70 h per life, with a wipe on the second death, too harsh? To test in P7 (`UNFINISHED.md`).
- Lead defaults waiting for the owner: a Stain taken at Eye VIII stays for that life. Eye and Wall Seeds pay once per account (decisions).
- The Stained Banner colour has not been picked by the owner (decisions).
- The Eye gold rings do not show in this export. `Progress.luau` writes `EyesEarly` from `prog.early`, and the client expects gold rings, but no server code adds to `prog.early`. Whether this is intended for P6 is unverified.

See also: [[Paths]], [[Magic and grimoire]], [[Permadeath and saves]], [[Thorn powers]], [[Server Authority]], [[PvP]], [[Dev panel]], [[Customisation hall]], [[Decisions log]], [[Open items]].
