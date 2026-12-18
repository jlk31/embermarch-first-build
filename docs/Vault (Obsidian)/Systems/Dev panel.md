---
tags: [system, tools]
aliases: [F2, Dev tools, Debug panel]
---
# Dev panel

## What it is
> [!warning] Superseded (2026-12-02)
> Was: "It replaces progression: anything a player would have earned is set here." Now: progression is real (realms, Walls and paths). The panel moves it for testing (PROGRESS and GRANTS) and grants only free developer items. See [[Progression and Walls]] and [[Decisions log]].

The developer panel for testing. It sets progress, grants free developer items, and runs test tools against the server. The paid path is never touched: dev spins are free and never use the Shop, Robux or paid spins. Code: `src/StarterPlayer/StarterPlayerScripts/DemoClient/DevPanel.luau`, with handlers in `src/ServerScriptService/Demo/DemoServer.server.luau`.

## Controls
| Key | Action |
|---|---|
| F2 | Open / close |
| DEV button (top right) | Open / close |
| Typing in the search line | Finds a tool on any page as you type |

## How it works (high level)
> [!warning] Superseded (2026-12-04)
> Was: four sections (Foes, Self, Thorn, Showcase), trimmed, with no progression tools. Now: six tabs, PROGRESS, GRANTS, SELF, THORN, SHOWCASE and FOES, listed below. See [[Decisions log]].

> [!warning] Superseded (2026-12-02)
> Was: "The two new requests allowed in emb are setting the Star and setting the origin." Now: setting the Star is on THORN. The origin section is gone, and the sword style and thorn Nature take its place. See [[Decisions log]].

- **PROGRESS.** Your realm, counters, the next Wall, and the tools to move them: fill hits and blooms, win a Wall, break the next Wall, start over. Studio or the owner only (decisions 2026-12-03).
- **GRANTS.** Free developer spins and currencies, path, realm, Walls, grafts, Echo, traits, Wall visits, and a read-only save view. Spins are free and never the paid ones. A chosen spin result is Studio only.
- **SELF.** Heal, invulnerable, wound, fly, noclip, speed, race, and the server-wide permadeath toggle ([[Permadeath and saves]]).

> [!note] Fixed (daily run 2026-12-18)
> Was: Fly read `DemoConfig.SA` before `DemoConfig` was declared (it was a local of the THORN page, built later), so it read a nil global. Pressing Fly threw after the zero-speed `LinearVelocity` was already on the body. The player hung in place, and a second press could not clear it, until respawn. Now `DemoConfig` is required once at the top of `DevPanel.luau`. Found with a parser check for undefined globals across `src`. It found no other undefined globals.

- **THORN.** The Star (0 to 8, appearance and power only), the sword style, the thorn's Nature, and any power in any slot.
- **SHOWCASE.** Plays an ability on a clean stage against held dummies.
- **FOES.** Spawns the testing roster, or allies 12 studs ahead, breaks a guard, and clears them.
- **Target row.** GRANTS, SELF, THORN and the Wall tools act on a chosen player. The server checks the dev and the target, and logs both.
- **Access.** The server decides who may open the panel: the developer list in `DemoConfig` (`DEV_IDS`, UserIds, which holds the owner's account), and anyone testing in Studio (`isDev` in `DemoServer.server.luau`). For regular players the client only hides developer-only pad prompts.

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Kept and grown. Teleports and world tools are removed (decisions 2026-11-23, Drop list).
- The footer shows the server pulse, your FPS and the `Perf` report.

## Open questions
None open. Who may open the panel is answered in How it works.

See also: [[Testing grounds]], [[Thorn powers]], [[Permadeath and saves]], [[Progression and Walls]], [[Races and rolls]], [[Decisions log]].
