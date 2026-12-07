---
tags: [system, ui]
aliases: [Veil, Loading]
---
# Loading screen

## What it is
The Veil: an animated loading screen that rises while the game loads and opens when you press a key.

## Controls
Any key, click or tap once loading is done.

## How it works (high level)
- The Veil rises, a progress thread fills as content loads (with a short minimum time), then it waits for a key and opens onto the scene.
- It talks to the rest of the game only through a few player attributes (loading state, scene ready, veil open).
- In the old game it also covered teleports between worlds. Those parts are removed; there is no world or teleporting in emb.

## Status
Kept, with the Worlds/teleport parts removed.

## Open questions
None recorded.

See also: [[UI]], [[Out of scope]].
