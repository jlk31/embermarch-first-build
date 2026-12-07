---
tags: [system, tools]
aliases: [F2, Dev tools, Debug panel]
---
# Dev panel

## What it is
The F2 panel for testing. It replaces progression: anything a player would have earned is set here.

## Controls
| Key | Action |
|---|---|
| F2 | Open / close |

## Sections (trimmed)
- **Foes:** spawn an enemy kind in front of you (optionally held still), break its guard, clear foes, reset enemies.
- **Self:** heal, god mode and similar.
- **Thorn:** set your Star (0-8) and your origin; thorn loadouts.
- **Showcase:** showcase dummies, without the martial parts.

## How it works (high level)
Each button sends a request to the server, which runs the tool. The two new requests allowed in emb are setting the Star and setting the origin.

## Status
Kept and trimmed. Teleports and world tools are removed.

## Open questions
- Should the dev panel be limited to certain testers?

See also: [[Testing grounds]], [[Thorn powers]].
