---
tags: [system, character, hall, customisation]
aliases: [Hall, Customisation, Character creation, Dais, Reset]
---
# Customisation hall

## What it is
The hall is where a new character is made. A character that is not made yet (no save, or after a Reset) wakes on a dais in the hall. There the player picks the look, outfit, weapon, sword style, thorn Nature, two Arts and eight thorn slots. Confirm saves the character and sends the player to the TestingGrounds. The Menu's Reset wipes the character and returns the player to the hall.

## Controls
| Key | Action |
|---|---|
| Drag with the mouse | Turn the camera around your body (`src/StarterPlayer/StarterPlayerScripts/DemoClient/Hall.luau`). Each change previews on your body |
| Confirm and begin | Needs two presses. The first press asks "Sure?" (`Hall.luau`) |
| M, or the Menu button | Open the menu. The menu is hidden in the hall (`DemoClient/Menu.luau`) |
| Reset character, then Yes, reset | Wipe and return to the hall. Cancel backs out (`Menu.luau`) |

## How it works (high level)
- **The room.** The hall is an enclosed stone room with a dais, four braziers and a key light. Its place in the world is per [[decisions]], not in the repo. The place's own instance is not in the repo either.
- **Spawning.** A character that is not made yet spawns on the dais with the `InHall` attribute. A made character spawns at the TestingGrounds. (`src/ServerScriptService/Demo/DemoServer.server.luau`, `spawnBody`.)
- **Made flag.** `data.made` starts false. Confirm sets it, saves at once, then spawns the body (`src/ServerScriptService/Demo/Profile.luau`; `DemoServer.server.luau`, `hallDone`).
- **Tabs.** Look, Outfit, Weapon & Stance, Spins and Powers (`Hall.luau`, `TABS`). Spins opens the spin screen (see [[Races and rolls]]).
- **Server checks.** The server checks each choice before saving it: the outfit is validated, the cape is in the list, the weapon is in `WEAPON_IDS`, and the Style and Nature are picked from their lists. Arts come from the known arts and must differ from each other. Thorn slots are set one at a time. Calls are limited to one every 0.1 s, and they are refused once the character is made or when not in the hall (`DemoServer.server.luau`, `hallSet`; `src/ReplicatedStorage/Demo/Outfit.luau`, `validate`).
- **Look.** Six skin tones, eye styles and colours, noses, mouths, and about 50 hair styles in 8 colours (`src/ReplicatedStorage/Demo/DemoConfig.luau`, `LOOKS`).
- **Outfit.** Four clothes sets: runaway, noble, blade and upstart. Choosing one sets an internal Origin attribute that is never shown (`DemoConfig.luau`, `ORIGIN_IDS`).
- **Capes.** Nine choices: none, and eight others. Varek's cape and the Tusk's cape are not in the list (`DemoConfig.luau`, `PLAYER_CAPES`).
- **Weapons.** `WEAPON_IDS` lists seven weapons (Marchwarden, Fenwater, Redfield, Longsword, Sword and Shield, Greatsword, Sword and Rondel) (`DemoConfig.luau`).
- **Sword styles.** Four: blade, noble, runaway and upstart. Each has its own draw, stance, run, edge and spark. Shown as Soldier's Guard, High Guard, Low Guard and Flourish. The default is blade (`DemoConfig.luau`, `STYLES`, `STYLE_IDS`, `STYLE_TEXT`, `styleOf`).
- **Thorn Natures.** Briar, Blackthorn, Ironbriar and Gilded Thorn. Each has its own blood cost, charge time and cooldown. Natures sleep inside a Wall. The default is Briar (`src/ReplicatedStorage/Demo/Thorn.luau`, `NATURE`, `natureKey`, `natureOf`).
- **Arts.** Nine, in `ART_ORDER`. While origins are parked, every Art is open. With a race set, only that race's one Art is open (`DemoConfig.luau`, `ART_ORDER`, `knownArts`).
- **Reset.** Refused during a fight, while downed or hurt, or within 60 s of the last Reset. A successful Reset clears the loadout, Style and Nature defaults, and `Profile.reset`, then spawns the body in the hall (`DemoServer.server.luau`, `resetCharacter`, `RESET_EVERY`, `clearLoadout`; `src/ServerScriptService/Demo/Walls.luau`, `unrest`).
- **What Reset keeps.** `Profile.reset` keeps `prog`, `death`, `line` and `bl`. Settings are kept too (`src/ServerScriptService/Demo/Profile.luau`, `reset`). See [[Permadeath and saves]].

## Why
- Origins are parked. The owner's words: "everything is open to everyone, the sword style and the thorn's colour are the player's own choices, and no player sees an origin." (2026-12-02, [[decisions]].) The reason is not written down beyond "owner's maybe". The flag is `DemoConfig.ORIGINS_ON`, set to false.
- Reset is out of fight, because it is "a free exit from a PvP fight." (2026-12-03, [[decisions]].)
- Rejected: a Reset that builds a fresh profile. The decisions say a permadeath "Zero" resets progress (2026-12-02, [[decisions]]). The Reset in the code is a lighter wipe (see Status).

## Status
- Checked against the code on `main` (exported 2026-12-07). Newer builds on the `game-code/*` branches are not covered.
- Built: the hall, its screen, the server checks and Reset. The decisions list these as "not saved" (2026-12-02, [[decisions]]). No later save version names the hall.
- Open art: the hall's window, character brightness and key light still need a look in Studio (`docs/Working notes/UNFINISHED.md`, item 2).
- Origins are parked with `ORIGINS_ON` set to false. The flag is "owner's maybe" (`DemoConfig.luau`).
- Not offered in the hall: the armour kit, which is for NPCs only (2026-12-02, [[decisions]]).
- Docs disagree: on Reset, the decisions say it "wipes the save and keeps settings". The README says it "wipes the character and returns you to the Hall". The Menu copy says "Your character and loadout are gone for good." The code (`Profile.reset`) also keeps `prog` (path, realm, Eyes and Walls), `death` (Stained), `line` and `bl` (rolls and bloodline). So Reset is not a full wipe. The owner's intent is not recorded. See [[Permadeath and saves]].
- Docs disagree: the decisions (2026-12-02) list four hall tabs. The code has five, including Spins.
- Fixed 2026-12-11 (daily run): `DemoConfig.luau` used to define `WEAPON_IDS` twice; the dead three-weapon list was removed, so the seven-weapon list is the only one. Nothing read the old list, so the game behaves the same.
- Docs disagree: the README does not mention `ORIGINS_ON` or the parked origins. The decisions and `DemoConfig.luau` do.
- Docs disagree: the decisions (2026-12-02) say a refused Reset in the hall is refused. In code, `Walls.unrest` returns an empty string in the hall, so the refusal is silent. The Menu is hidden there anyway.
- Unverified: the decisions (2026-12-02) put `workspace.Hall` and the dais at -700, 300, 700. This is not in the repo.

## Open questions
- Should each sword style's own stance, run and draw show in play? Right now one-handed blades share the same stance. (2026-12-02, [[decisions]], "Owner to decide".)
- Do Natures get their own vine colours, and do they keep their stat differences? (2026-12-02, [[decisions]].)
- Should the hall have a confirm summary? The decisions list it as an owner call (2026-12-02, [[decisions]]; `UNFINISHED.md`).
- Should Reset keep progress and the bloodline? No decision is recorded. See the Reset conflict in Status.

See also: [[Races and rolls]], [[Permadeath and saves]], [[Paths]], [[Thorn powers]], [[Swords]], [[Dev panel]], [[Glossary]], [[Open items]], [[Decisions log]].
