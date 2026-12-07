# Embermarch: first build

Source code for the Embermarch Roblox experience, exported from Roblox Studio (place "Emb").
Code only: no models, meshes, textures, sounds or design documents.

## Layout

`src/` mirrors the Studio services:

| Folder | What it holds |
|---|---|
| `ReplicatedFirst` | Loading screen and veil |
| `ReplicatedStorage/Demo` | Shared modules: config, combat tables, outfits, animation, spells |
| `ServerScriptService/Demo` | Server: boot, combat, AI, downed, perception, walls, weave |
| `ServerStorage/DemoTools` | Server-only dev and test tools |
| `StarterPlayer/StarterPlayerScripts` | Client: input, camera, VFX, UI, grimoire |
| `StarterPlayer/StarterCharacter` | Character script |

File names follow the Rojo convention: `*.server.luau` (Script), `*.client.luau` (LocalScript),
`*.luau` (ModuleScript), and `init.*` for a script that has child scripts.

## Not included

- **SmartBone** (third-party cloth physics, expected at `ReplicatedStorage.SmartBone`). The cape code tolerates it missing.
- All 3D assets, animations, images and sounds (referenced by `rbxassetid` only).

The code expects the Studio place's instances (assets, maps, remotes folder layout), so it is not a standalone build.
