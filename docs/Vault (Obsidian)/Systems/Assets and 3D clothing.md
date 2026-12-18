---
tags: [system, art, assets]
aliases: [Assets, 3D clothing, Garments, Capes]
---
# Assets and 3D clothing

## What it is
The art that comes over: armour, garments and capes, hair, the thorn effect kit, and the Gallery models as static props.

## Controls
> [!warning] Superseded (2026-12-02)
> Was: "None for players. Looks are set by the game and the [[Dev panel]]." Now: players dress their own body in the [[Customisation hall]] (look, clothes, colours, cape and weapon). See [[Decisions log]].

| Key | Action |
|---|---|
| None for players | None. |

## How it works (high level)
> [!warning] Superseded (2026-12-03)
> Was: "Garments, the Deepwoken way." Now: Deepwoken is an example of having a style, not something to copy (P8, 2026-12-03). The garment method is ours, as set out below. See [[Decisions log]].

- **Everything is welded by attributes.** Each asset carries where it goes (limb, offset, grip), so one routine can put clothes, armour, hair and weapons on any R6 body.
- **Garments.** Rigid pieces welded to the limbs, plus ONE skinned section (a skirt, apron or cord) that swings with cloth simulation (SmartBone). In `src/ReplicatedStorage/Demo/DemoConfig.luau` (`GARMENTS`), players can wear the house's cloth, the Ash Coat, a dark robe or a plain tunic. Folk also wear a kirtle.
- **No clipping.** Shells are shaped so the R6 limb corners stay inside; every garment is fit-tested in Blender before upload.
- **No flicker.** No two layers share a surface.
- **Capes** (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Cloak.luau`) are calmed. The wind eases off as the wearer speeds up, and running is left to gravity, damping and inertia. Only the nearest bodies' cloth swings: the tier caps are 3, 6 and 10 bodies (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Perf.luau`).
- **Hair**: a library of styles, sized to the head and tinted.
- **Armour**: named pieces welded in layers. It is NPC-only; a player cannot choose it (2026-12-02).
- **Thorn kit**: the Blender pieces the vines are drawn with (spikes, roses, buds, leaves) and the Hook Point ring for grappling, plus a debris kit (rocks, clods, shards) for weight.
- **Gallery models**: kept only as static props. The old character-creation flow is gone.
- **Wind.** `src/StarterPlayer/StarterPlayerScripts/DemoClient/Wind.luau` drives `workspace.GlobalWind` (5 studs a second, with gusts). It bends grass, clouds, smoke and particles.
- **Blender pipeline.** 1 Blender unit = 1 stud; front is Blender -Y; an object's name prefix is its Roblox material (Stone_, Wood_, Iron_, Cloth_...).
- **Owner rule.** Every asset built from Roblox parts is remade in Blender once Blender is open again (2026-12-02).

## Why
- Lighting (P8, 2026-12-03): "The lighting is too much (bloom skill, customisation hall, brazier fire): Embermarch gets its own style, ambience and UI." The look is "cold world, one warm thing" (P8a and P8b, 2026-12-03). Source: `docs/Working notes/decisions.md`.

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- In emb, except the SmartBone cloth module, which is not in the repo. Without it capes and skirts hang still, but they do not move. The code copes: `src/StarterPlayer/StarterPlayerScripts/DemoClient/Cloak.luau` warns and carries on.
- The old notes say the garments were verified on two bodies: every piece on its limb, nothing poking through, skirts swinging and settling.
- Cleanup (daily run 2026-12-18): the unused `RunService` local in `src/StarterPlayer/StarterPlayerScripts/DemoClient/Cloth.luau` and the unused `ReplicatedStorage` local in `src/ReplicatedStorage/Demo/Anim.luau` were removed. Why: unused locals suggest a dependency the file does not have. Checked: a parser scan of the file shows the name is never read; offline compile, release flags and vault check pass.

## Open questions
> [!warning] Superseded (in code by 2026-12-07)
> Was: does the wind system that moves capes and garments come over? Without it the cloth may hang dead. Now: the wind comes over (`Wind.luau`). Cloth swings only with SmartBone, which is missing, so it hangs still. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

> [!warning] Superseded (2026-12-02)
> Was: should the four origins stay as cosmetic presets (sheath positions, weapon variants, capes)? Now: origins survive only as clothes sets, and the sword style took the stance and grip role. See [[Decisions log]].

- Story-character capes and weapons: keep as plain art or drop? Varek's and the Tusk's capes exist in the code but players cannot wear them.

See also: [[Swords]], [[Pillars#Hand-made medieval craft]], [[Tone and look]], [[Customisation hall]].
