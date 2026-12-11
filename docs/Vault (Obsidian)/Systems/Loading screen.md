---
tags: [system, ui]
aliases: [Veil, Loading]
---
# Loading screen

## What it is
The Veil: an animated loading screen that rises while the game loads and opens when you press a key. It shows the title card *Embermarch, The Testing Grounds*.

## Controls
| Key | Action |
|---|---|
| Any key except Escape, or a left click or tap | Begin, once the game has loaded and "Press any key" shows. Touch and gamepad presses also count in the code |

## How it works (high level)
- **The Veil rises.** A progress thread fills while status lines cycle, next to control hints (`src/ReplicatedFirst/Veil.luau`). It waits at least 4.5 s. It stops waiting for downloads after 30 s, then shows "Press any key" (the waits are `MIN` and `PATIENCE` in `src/ReplicatedFirst/LoadingScreen.client.luau`).
- **A press** turns the veil black. It fades once the character is in.
- **Shared state.** The Veil talks to the rest of the game through three player attributes: `LoadingState` (`loading`, `ready`, `begun`, `done`), `LoadingBegun` and `SceneReady` (`src/ReplicatedFirst/LoadingScreen.client.luau`).

> [!warning] Superseded (in code by 2026-12-07)
> Was: the Veil talks to the rest of the game through attributes for loading state, scene ready and veil open. Now: the three attributes above. There is no "veil open" attribute in the code. Source: code on `main`, exported 2026-12-07; no owner decision recorded.

- **Studio test switch.** `AgentQuick` skips the veil and the press for an agent's Studio test player. It works only in Studio, for test players with negative user ids, and only while `AgentQuick` is set in Edit (`src/ReplicatedStorage/Demo/DemoConfig.luau`). It never runs live. Test steps are in `docs/Working notes/pvp_test_harness.md`.
- **Old teleports removed.** In the old game the Veil also covered teleports between worlds. Those parts are removed; there is no world or teleporting in emb.
- **Input scope.** The Veil still accepts touch and gamepad presses. The owner ruled out phones and controllers for new work (2026-12-03). Existing gamepad code is left alone.

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Kept, with the Worlds and teleport parts removed.

## Open questions
None recorded.

See also: [[UI]], [[Out of scope]], [[Testing grounds]].
