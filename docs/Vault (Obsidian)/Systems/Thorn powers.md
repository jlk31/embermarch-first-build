---
tags: [system, foundation, thorn]
aliases: [Thorn, Vine powers, Emberthorn powers]
---
# Thorn powers

## What it is
The vine powers that grow out of the thorn in your chest. Two banks, swapped with **Tab**: **THORN** (offense) and **BLOOM** (support). On the magic path the Tab bank is the **Weave** instead (see [[Magic and grimoire]]). The same powers change form with your Star (0 to 8). See [[Pillars#The thorn grows with you]].

Also kept with it: the thorn movement moves (in [[Movement]]), your readied **Art** on 1, your ancestor **Echo** on 2, the **Grafts** that ride sword moves, and **Thornsight**.

## Controls
> [!warning] Superseded (2026-12-02)
> Was: "1 / 2: Origin Arts". Now: **1** uses your readied Art and **2** uses your ancestor Echo. See [[Decisions log]].

> [!warning] Superseded (2026-11-23)
> Was: "Hold K: Thornsight". Now: K toggles Thornsight, and only while crouched. See [[Decisions log]].

| Key | Action |
|---|---|
| Z X C V | Cast the power in that slot of the bank in hand (spells on the magic path) |
| Tab | Swap bank: THORN / BLOOM (the Weave bank on the magic path) |
| 1 | Use your readied Art |
| 2 | Use your ancestor Echo |
| K (while crouched) | Toggle Thornsight; standing up ends it |
| J | Magic path: take out or put away the grimoire |

Agility powers (Vine Grapple, Vine Swing, Ledge Snatch, Rootdash, Petalstep, Rooted Drop) have no key on Z X C V. They sit on the movement keys (see [[Movement]]).

## How it works (high level)
> [!warning] Superseded (2026-12-02)
> Was: "The server fills four offense slots and four support slots from your origin's defaults on spawn." Now: a race-kit player gets their race's one power, in the first slot of its bank, and the other slots start empty. The Rootfather's Line, which has no race kit, gets the origin's set. The Hall's Powers tab and the Dev panel set the rest (`readyThorn`, `src/ServerScriptService/Demo/DemoServer.server.luau`). See [[Decisions log]].

> [!warning] Superseded (2026-12-02)
> Was: "Origin Arts (1 / 2): per-origin strikes from the old game" and origin signatures that "swap in" for each origin. Now: origins are parked (`DemoConfig.ORIGINS_ON = false`). Every power and every Art is open to everyone, and a race kit gives one power and one Art (`Rolls.RACES`, `DemoConfig.knownArts`). See [[Decisions log]].

> [!warning] Superseded (2026-12-02)
> Was: "Everything is unlocked. No skill tree, no seeds, no prologue gate. The Star (0-8) and origin are set from the Dev panel." Now: the Star is climbed through realms and Walls ([[Progression and Walls]]). The skill tree and Star climb "come back as the realm progression" (decisions log, "Rules lifted for progression"). The Dev panel can still set the Star for developers. See [[Decisions log]].

- **The set.** Offense: Thornlash (a three-crack whip chain), Briar Volley (a spread of thorns), Spearroot (a root bursting up at the aim). Support: Mend, Bloom (a heal field), Thornguard (a wall that turns blows). The full lists are in `src/ReplicatedStorage/Demo/Thorn.luau` (`Thorn.ORDER`). Each power has a Star, an Ember cost, a cooldown and a shape.
- **Slots.** Four offense slots (`Thorn_O1..O4`) and four support slots (`Thorn_S1..S4`). The Dev panel's THORN tab can put any power in any slot.
- **Races.** A race sets the default power and Art. Race-kit players know only that power and that Art, plus the free agility moves. In PvP a race kit's thorn power or Art deals 25% of its damage to players (`Lineage.PVP_THORN`). See [[Races and rolls]].
- **Natures.** The thorn's colour and tuning is a player choice: Briar (the default), Blackthorn, Ironbriar or Gilded Thorn. Each changes cost, cooldown and power (`Thorn.NATURE`). Briar gives Petalstep instead of Rootdash on Q in the air.
- **Forms.** Your Star picks one of nine forms. A form scales damage, posture, reach and duration, changes the look, and adds traits (bleed, burn, bind, fire roses, haul-and-heal). Race-kit players use a gentler curve: at Star 8 it reaches x1.4 power and x1.25 reach, and their growths stop at Star IV.
- **Growths.** Each power gains parts at certain Stars (for example, Thornlash's last crack hooks, then binds, then becomes a small storm). Powers that exist only as growths in the design, such as Barbed Coil, Rootquake and Thornstorm, are full powers in code with their own cost and cooldown, and they can be slotted (`Thorn.ORDER`).
- **Cost.** Casts spend [[Glossary#Ember|Ember]], which you gain by hitting (+6) and being hit (+5). The cost is the power's base `blood` figure times your Nature's cost (`Thorn.cost`). The field keeps its old name. Missing Ember is paid from health at 1.5 health per Ember, and a cast that would take you below 10% health is refused. Each power has a cooldown.
- **Authority.** The client plays the cast at once. The server checks the slot, cooldown and cost, then resolves the hit and tells every screen to draw it (`ThornServer.cast`). See [[Server Authority]].
- **Weight.** Each cast has a "might" that scales vines, thrown ground, cracks and shake. Debris is capped so it stays playable.
- **Grafts.** A graft is a small thorn rider on one sword move (a light, the finisher, the heavy or the riposte). Grafts are chosen, not rolled, and their slots open with your realm (`src/ServerScriptService/Demo/Grafts.luau`). See [[Swords]].
- **Origins parked as a maybe (2026-12-02):** every power and every Art is open to everyone; the thorn's Nature (colour) and the sword style are the player's own choices. See [[Decisions log]].
- **Thornsight** (K while crouched): draws every guard's sight cone within 90 studs and shows footsteps as ripples. Free while you stand still, and 1.2 Ember a second while you move. Its story bits are cut (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Thornsight.luau`, `src/ServerScriptService/Demo/Thornsight.luau`).
- Casts hit enemy players as well as NPCs. See [[PvP]].

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Fix (daily run 2026-12-16): the client's cast gate now refuses a heal power (Mend, Bloom, Heraldic Ward, any power with `heal`) when Ember is short, as the server does (`Thornwork.cast` in `src/StarterPlayer/StarterPlayerScripts/DemoClient/Thornwork.luau` passes `noOverdraw` to `Lineage.afford`). Before, the client let the shortfall be paid from health, started the cooldown, played the cast and sent it, and `ThornServer.cast` then refused it without a word: no heal, no cost, and the power locked for its full cooldown. Now the click is refused with the Ember-short cue instead. Why: heals are never paid in blood on the server (`Lineage.afford(player, cost, def.heal ~= nil)`). Checked: offline compile, release flags and vault check pass; not watched in Studio.
- Fix (daily run 2026-12-16): the client's thorn cooldowns now include the Nature's `cool` (Blackthorn x0.88, Gilded Thorn x0.95, `Thorn.NATURE`), as `ThornServer.cast` and the ability card already did. This covers the cast gate, the lash chain's long rest and the hotbar timer (`Hud.thorn`), all in `src/StarterPlayer/StarterPlayerScripts/DemoClient/Thornwork.luau`. Before, a Blackthorn or Gilded Thorn player's clicks were refused for up to 12% after the server was ready, and the hotbar timer ran longer than the card's cooldown. Briar and Ironbriar (`cool` 1) are unchanged. Checked: offline compile, release flags and vault check pass; not watched in Studio.
- Earlier note (2026-12-02): code is in emb, being trimmed (gating removed, Rootspring removed). Rootspring's id is still in `Thorn.known`, but it is excluded.
- Old notes say these were verified in play: Thornlash, Bloom, Thornguard, Bramble Snare, Heraldic Ward, Spearroot, every form's look.
- Not yet watched in the old game: grown parts' damage on an enemy; how casts look on another player's screen.

## Open questions
- The Hallow form reads too bright in daylight.
- A long chain of Hallow casts can fill the device's mesh budget (it falls back to plain beams).
- Dropped (2026-12-03): the game is PC only, no gamepad work. See [[Decisions log]].

See also: [[UI]] (hotbar), [[Glossary#Star forms]], [[Magic and grimoire]], [[Races and rolls]], [[Progression and Walls]], [[Server Authority]], [[Open items]].
