---
tags: [scope, rules]
aliases: [Ground rules, Constraints]
---
# Rules

## From the owner
1. **No new abilities or items.** Only reuse, trim or modify existing ones. Anything new needs the owner's say-so.

> [!warning] Superseded (2026-12-02)
> Was: no new abilities or items; only reuse. Now: the owner lifted this rule. The skill tree and Star climb come back as realm progression. See [[Progression and Walls]] and [[Decisions log]].

2. **Never touch Shave a Dragon files.** It is a different game.

## How the port is done
3. **oldwork is read-only.** It is the reference. Never edit it.
4. **Never publish or save the place** as part of porting work.
5. **Trim, do not rewrite.** These are the owner's modules. Keep their style. Rewrite only when a module is mostly dropped content.
6. **Move, do not delete.** Dropped modules were moved aside. Kept code must not require them. Pull one back only if a kept feature truly needs it, and say so.
7. **Keep the remotes and action names as they are.** The only new requests allowed are setting the Star and setting the origin from the dev panel.
8. **No stamina anywhere:** no cost, regen, bar or gate. Keep cooldowns and timing windows.
9. **Player posture lives on the server.** The client reads it and may only predict visuals.
10. **No world, no teleport, no menu.** Players spawn in the [[Testing grounds]].

> [!warning] Superseded (2026-12-02)
> Was: no world, no teleport, no menu. Now: a customisation hall and an in-game Menu (M) exist. New characters start in the hall; made characters spawn in the Testing grounds. See [[Customisation hall]] and [[Decisions log]].

11. **Cloth must survive without SmartBone.** It has not been added yet; code that needs it must wait with a timeout or fail quietly.
12. **Comment only the non-obvious why.**

## For this vault
- Do not invent lore. If something is unclear, write it as an open question in [[Open items]].
- Keep personal details out.

See also: [[In scope]], [[Out of scope]], [[Decisions log]].
