# emb port contract (shared rules for every porting agent)

## Studios
- emb (EDIT THIS): studio_id 80a8d0f6-3485-4ecd-a10f-e8bda935ba3a, placeId 103521070540552
- oldwork (READ-ONLY reference, never edit): studio_id 4d059bfd-0ec7-4ffb-bb95-4c13e6c55c16
- If an id stops working, call list_roblox_studios and pick by name ("Emb" / "oldwork").
- Never publish, never save the place, never touch Shave a Dragon anything.

## State of emb right now
- The untrimmed oldwork code has been pasted into the same paths as in oldwork: ReplicatedFirst.LoadingScreen/Veil, ReplicatedStorage.Demo (shared modules plus Animations/Assets/Sounds), ServerScriptService.Demo, ServerStorage.DemoTools, StarterPlayer.StarterCharacter, StarterPlayerScripts.DemoClient (Boot is the LocalScript; the rest are ModuleScripts), SoundService groups, Lighting, Workspace.Gallery, Workspace.TestingGrounds.
- ReplicatedStorage.SmartBone is NOT there yet. The owner was asked to paste it. Code must require it only where cloth needs it and tolerate it missing (WaitForChild with timeout, or a pcall).
- ReplicatedStorage.Thornmarch and the ThornmarchClient are NOT in emb. Any require of them must be removed.
- Dropped modules were moved (not deleted) to ServerStorage.Dropped.{Server,Shared,Client}. Any require of a module now in Dropped must be cut from kept code. Only pull a module back from Dropped if it is genuinely needed by a kept feature, and say so.

## Owner decisions
See C:/Users/roman/Pictures/Embermarch/emb_notes/decisions.md (authoritative). Per-subsystem analysis of the old code: C:/Users/roman/Pictures/Embermarch/emb_notes/oldwork_map.json (array of {key, map, verify}; keys thorn, movement, combat, npc, assets, boot-ui, triage, lore). Use the verify corrections too: they found real couplings.

## Cross-module interface rules (everyone must follow these)
1. Remotes stay as they are: ReplicatedStorage.Demo.Remotes (built by DemoServer): Request (RemoteFunction), Combat (RemoteEvent), Fx (RemoteEvent). Keep existing action names. New Request actions are allowed only if listed here: "DevSetStar" (n 0-8), "DevSetOrigin" (origin id), and the existing "SetThorn" stays.
2. Stamina is removed everywhere: no stamina cost, regen, bar or gate. Sprint, jump, dodge, block and climb are free (keep cooldowns and timing windows).
3. Player posture is server-authoritative. The server writes character attributes Posture (number, 0 = empty), PostureMax (number) and GuardBroken (bool, true while broken). Block chip fills Posture; full Posture sets GuardBroken for the existing broken duration; Posture decays over time. The client reads these attributes and must not keep its own posture truth (it may still predict visuals).
4. PvP: player characters are valid targets. The client hit detection candidates are models tagged DemoEnemy/DemoFolk PLUS other players' Characters (never your own, and not ally NPCs on your side). The server Combat referee accepts a Character of another player as a hit target with the same checks it applies to NPCs (reach, cone, timing, swing id, flood cap), then resolves it through the same dodge/parry/block/hit/downed path that NPC blows use (Combat.strikePlayer or an equivalent player-vs-player resolver). Thorn casts and arts also hit enemy players. Ally squad NPCs never hit their owner.
5. Thorn: everything is unlocked. There is no SkillTree, Seeds or prologue gating. The server sets on spawn: player attributes Star (default 0), Origin (default "blade"), slots Thorn_O1..O4 / Thorn_S1..S4 (the origin's default four of each); character attribute Thorned = true. Thorn.known(id, origin) = the def exists AND kind ~= "world" AND id ~= "rootspring" AND (no def.origin or def.origin == origin). Every growth allowed by the Star is on.
6. Removed movement: Rootspring (thorn charge jump), Canopy Glide, Thornstride wall-run, zipline, all martial aerial moves. Space in the air = ledge grab/mantle; sprint into a wall = climb. Keep the plain-jump thorn hop VFX by moving it to the plain jump path.
7. Sheathed (H) = no attacks. Brawling and Rootfist are gone. Sword & Rondel becomes a normal weapon in DemoConfig weapons (moved out of MartialKit, parry counter intact).
8. Respawn/spawn: players spawn at the TestingGrounds spawn (a SpawnLocation inside or next to Workspace.TestingGrounds). There is no world/teleport/menu mode anywhere.
9. UI: only the hotbar (Rood: Z X C V + Tab bank + origin Arts 1/2 + flask), cooldowns, ability-used feedback (Cloth.note toast / hit flashes / damage numbers), and health + posture bars (Standard minus stamina). Plus the F2 dev panel (dev tool). Plus lock-on marker and riposte cue, death/downed screen (fixed respawn). Nothing else.
10. Keep code style: these are the owner's modules. Trim and adapt; don't rewrite from scratch unless the module is mostly dropped content. Comment only non-obvious whys. No new abilities or items.
