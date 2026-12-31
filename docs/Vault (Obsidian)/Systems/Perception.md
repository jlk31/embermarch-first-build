---
tags: [system, combat, pvp]
aliases: [Perception gap, Unseen, Blur and Flicker, Afterimages]
---
# Perception

## What it is
A display-only rule. A much stronger fighter is drawn differently on your screen only: a weaker eye cannot follow them, so their body blurs, flickers or disappears while they act. Only afterimages, sparks and blood show in the worst case. The server never reads it ([[Server Authority]]), so it changes what you see, not what the fight does.

## Controls
None for players. Dev panel rows:

| Key | Action |
|---|---|
| Dev panel ([[Dev panel]]), THORN tab: Perception test, Low / Mid / Max | Sets Star 0, 4 or 8 for everyone here, you included, in one press. Dev only. |

## How it works (high level)
- **Gap.** The other fighter's realm minus your Star ([[Progression and Walls]]). NPC realms are stamped at spawn from `PerceptionConfig.REALM`: Warden, Champion and Raid Champion 6; Grey Knight, Kael and Sable (duel) 5; Castellan 4; Raid Sergeant and Gorran Sergeant 3; every other NPC 1 (`DEFAULT_REALM`). A player's realm is their Star. (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Perception.luau`, `src/ServerScriptService/Demo/PerceptionTags.server.luau`, `src/ReplicatedStorage/Demo/PerceptionConfig.luau`.)
- **Bands.**
  - Gap under 2: Clear.
  - Gap 2 to 3: Blur. The body shows, with smoke-grey afterimages at the start and end of each action.
  - Gap 4 to 5: Flicker. The body is hidden while it acts. Hits and openings still show it.
  - Gap 6 or more: Unseen. The body is hidden for the whole exchange. Only afterimages, sparks and blood show.
- **Timings.** The body shows again 0.4 s after its last action (`TAIL`). In Unseen it stays hidden for 1.2 s after its last action or hit (`UNSEEN_TAIL`). One action hides the body for at most 2 s (`MAX_ACTION`). Each fighter gets at most one afterimage every 0.33 s (`GHOST_GAP`), so it never flashes more than about 3 times a second.
- **Engagement caps a fighter at Blur**, so an engaged body is never hidden. A fighter is engaged when:
  - an NPC is within 14 studs (`ENGAGE_RANGE`);
  - another player is within 18 studs (`PVP_ENGAGE_RANGE`);
  - a telegraph aimed at you, or a blow between you and them, holds it for 3 s (`ENGAGE_HOLD`);
  - the PvP Duel mark is on, which lasts as long as the 20 s PvP mark ([[PvP]]).
  Bosses are capped at Blur.
- **Never hidden.** Downed and dead bodies are never hidden. Below Unseen, Broken and GuardBroken bodies, bodies in an open window, and bodies just hurt are never hidden either.
- **What counts as just hurt** is read from the name of the animation that plays (`HURT` in `Perception.luau`). The common flinches, `Hit`, `HitB` and the bruiser's `BHit`, were missing from that list until 2026-12-31, so a light blow hid a Flicker body instead of showing it; only a stagger showed it. At gap 6 or more a hit still hides, as intended.
- **Switch.** `PerceptionConfig.ON` is true. When it is false, everyone is Clear on every screen. (`src/ReplicatedStorage/Demo/PerceptionConfig.luau`.)

## Why
- The code's own reasoning is that a weaker eye cannot follow a stronger fighter. The counterweight is that anyone fighting you always shows, so you can always answer a blow. (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Perception.luau`; the dev panel text says the same.)
- The owner asked on 2026-12-07 for the player range to drop from 30 to 18 studs, because watchers standing inside 30 studs stayed visible. (Recorded only in a code comment on `PVP_ENGAGE_RANGE` in `src/ReplicatedStorage/Demo/PerceptionConfig.luau` (owner ask, 2026-12-07); not in [[decisions]].)
- The first slice had the Blur and Flicker bands. The Unseen band (gap 6 or more) came in the finish, in v391. (`docs/Working notes/UNFINISHED.md`.)

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- First slice in v109 (2026-12-02). Finished in v391 (2026-12-07). In v394 the blade draw (H) no longer hides players. Not published.
- `README.md` omits the protections below Unseen. The code is the reference here.

## Open questions
- `PerceptionConfig.ON` is true, but `docs/Working notes/UNFINISHED.md` (Open owner calls) says it "was meant to be off". No answer is recorded.
- Should `DevSetStar` be guarded during PvP? (`docs/Working notes/UNFINISHED.md`, v391 entry.)
- How should ranged flight time show before the first blow? (`docs/Working notes/UNFINISHED.md`, v391 entry.)
- Should effects come back after the reveal? (`docs/Working notes/UNFINISHED.md`, v391 entry.)

See also: [[PvP]], [[NPC AI]], [[Combat and parry]], [[Progression and Walls]], [[Dev panel]], [[Server Authority]], [[Downed and backstab]], [[Decisions log]], [[Glossary]], [[Open items]].
