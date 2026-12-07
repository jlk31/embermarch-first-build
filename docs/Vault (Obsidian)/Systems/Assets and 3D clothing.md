---
tags: [system, art, assets]
aliases: [Assets, 3D clothing, Garments, Capes]
---
# Assets and 3D clothing

## What it is
The art that comes over: armour, garments and capes, hair, the thorn effect kit, and the Gallery models as static props.

## Controls
None for players. Looks are set by the game and the [[Dev panel]].

## How it works (high level)
- **Everything is welded by attributes.** Each asset carries where it goes (limb, offset, grip), so one routine can put clothes, armour, hair and weapons on any R6 body.
- **Garments, the Deepwoken way.** Rigid pieces welded to the limbs, plus ONE skinned section (a skirt, apron or cord) that swings with cloth simulation (SmartBone). Kept garments from the old notes: the Ash Coat, the DarkRobe, the Tunic and the Kirtle.
- **No clipping.** Shells are shaped so the R6 limb corners stay inside; every garment is fit-tested in Blender before upload.
- **No flicker.** No two layers share a surface.
- **Capes** are calmed (less wind, more damping and weight) and swing with SmartBone. A limit on how many bodies' cloth moves at once keeps it cheap.
- **Hair**: a library of styles, sized to the head and tinted.
- **Armour**: named pieces welded in layers.
- **Thorn kit**: the Blender pieces the vines are drawn with (spikes, roses, buds, leaves) and the Hook Point ring for grappling, plus a debris kit (rocks, clods, shards) for weight.
- **Gallery models**: kept only as static props. The old character-creation flow is gone.
- **Blender pipeline.** 1 Blender unit = 1 stud; front is Blender -Y; an object's name prefix is its Roblox material (Stone_, Wood_, Iron_, Cloth_...).

## Status
- In emb, except the SmartBone cloth module, which has not been added yet. Code must cope with it missing.
- The old notes say the garments were verified on two bodies: every piece on its limb, nothing poking through, skirts swinging and settling.

## Open questions
- Should the four origins stay as cosmetic presets (sheath positions, weapon variants, capes)?
- Does the wind system that moves capes and garments come over? Without it the cloth may hang dead.
- Story-character capes and weapons: keep as plain art or drop?

See also: [[Swords]], [[Pillars#Hand-made medieval craft]], [[Tone and look]].
