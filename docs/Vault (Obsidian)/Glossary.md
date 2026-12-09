---
tags: [record, glossary]
aliases: [Terms, Dictionary]
---
# Glossary

## emb
The reboot: a barebones testing ground for movement, powers, abilities and NPCs. See [[Home]]. The old working notes also used "emb" for an earlier place; that is not this one.

## oldwork
The old game's place, kept read-only as the reference. See [[The old game and the restart]].

## Embermarch
The game. Working title in the old notes: Thornmarch.

## Emberthorn
The thorn that grows from a jewel (or core) in the player's chest, and the source of the vine powers. See [[Thorn powers]].

## Ember
The cast resource, also called blood. Gained when you hit and when you are hit; spent by thorn casts. Not stamina.

## Star
A number from 0 to 8. In the old game you climbed the Stars through rites. In emb it is set from the [[Dev panel]] and only picks your form.

> [!warning] Superseded (2026-12-02)
> Was: in emb it is set from the Dev panel and only picks your form. Now: Stars are back as realm progression, where you fill a goal row and pass a Wall. The Dev panel can still set one for testing. See [[Progression and Walls]] and [[Decisions log]].

## Star forms
The nine shapes the vines take, one per Star: The Seed, Sprout, Briar, Bramble, Thicket, Grove, Canopy, Hallow, Rootfather's Crown. Each changes the look and strength of the same powers and adds traits. See [[Pillars#The thorn grows with you]].

Note: the realm names in [[Progression and Walls]] (Dormant Seed, Rooted, Barbed and so on) differ from these. Which set to use is an open owner call; see [[Open items]].

## Growth
An extra part a power gains at a certain Star (for example, Thornlash's last crack hooks). See [[Thorn powers]].

## Origins
Four starting backgrounds from the old game: Runaway, Fallen Noble, Blade-Seeker, Upstart (in code: runaway, noble, blade, upstart). In emb an origin only picks your signature powers, Origin Arts and some looks. It is set from the dev panel; the default is blade.
**Parked as a maybe (2026-12-02):** players no longer have or see an origin (`DemoConfig.ORIGINS_ON = false`); NPCs still dress by theirs.

> [!warning] Superseded (2026-12-02)
> Was: an origin only picks your signature powers, Origin Arts and some looks, and is set from the dev panel. Now: origins are parked and no player sees one. Sword style and thorn Nature are the player's choices. See [[Customisation hall]] and [[Decisions log]].

## Signature
Origins are parked, so a signature is no longer tied to an origin the player can see. See [[Thorn powers]].

> [!warning] Superseded (2026-12-02)
> Was: "A thorn power belonging to one origin, such as the noble's Rosewind Cut." Now: origins are parked, and signatures are not tied to a shown origin. See [[Thorn powers]] and [[Decisions log]].

## THORN / BLOOM banks
The two halves of the hotbar: THORN is offense, BLOOM is support. Tab swaps which bank is on Z X C V.

## Origin Arts
Key 1 uses your readied Art and key 2 uses your ancestor Echo. Origins are parked. See [[Thorn powers]].

> [!warning] Superseded (2026-12-02)
> Was: "Per-origin strikes on keys 1 and 2." Now: origins are parked. Key 1 is the readied Art, key 2 the ancestor Echo. See [[Thorn powers]] and [[Decisions log]].

## Thornsight
K toggles it, but only while you are crouched. It shows enemy sight cones and footstep ripples. See [[Thorn powers]].

> [!warning] Superseded (2026-11-23)
> Was: "Hold K to see enemy sight cones and footstep ripples." Now: K toggles Thornsight, and only while crouched. See [[Thorn powers]] and [[Decisions log]].

## Rood
The hotbar module.

## Posture
How close your guard is to breaking. Blocked blows fill it; it decays over time. Full posture breaks the guard. For players the server owns it. See [[Combat and parry]].

## Broken / guard break
The short state after posture fills. A broken foe can be riposted.

## Parry
A block raised just before a blow lands, which turns it.

## Parry counter
An automatic strike back out of a parry. Only the Sword and Rondel has one. See [[Swords]].

## Riposte
A light attack (LMB) next to a guard-broken foe, or a player with a snapped guard. See [[Combat and parry]].

> [!warning] Superseded (2026-11-24)
> Was: "A heavy finishing blow on a foe whose guard is broken." Now: a light attack (LMB) on a guard-broken foe. See [[Combat and parry]] and [[Decisions log]].

## Rally
Part of a wound held for a few seconds, won back by landing hits.

## Downed
A lethal blow leaves you on the ground bleeding out instead of dead. See [[Downed and backstab]].

## Hook Point
A gilt iron ring on a wall that the Vine Grapple can catch.

## Slingpell
A training pell that throws stones at you for parry practice.

## Attack tokens
How enemies take turns: only a few may swing at one target; the rest circle.

## SmartBone
The cloth simulation that swings capes and garment sections.

## Veil
The loading screen.

## Rootspring
The old thorn charge jump. Dropped.

## Shave a Dragon
A different game. Never touch it.

## Inner Hall
A name that means two places in the notes. In code and decisions, "Inner Hall" means the Wall area, the pockets where Walls are run ([[Progression and Walls]]). The [[Paths]] note reads the decisions as also calling the Crossing the "Inner Hall", so which one is meant is not settled. `InHall` and `workspace.Hall` always mean the customisation hall ([[Customisation hall]]), not the Wall area.

## Realm
A step on the power ladder. For a player, the realm is the same number as their Star (0 to 8). You climb by filling a goal row and passing that realm's Wall. See [[Progression and Walls]].

## Wall
The trial room you break to pass a realm. You run it alone, in a pocket (an off-map copy of the room), against a timer. Passing it raises your realm and opens an Eye. See [[Progression and Walls]].

## Eye
A mark on the Ember Core. One opens for each realm you pass a Wall in. Eye II is where you choose a path. See [[Progression and Walls]] and [[Paths]].

## Goal row
The counters you must fill before a realm's Wall can be tried. Realm I needs 120 landed hits and 30 banks. See [[Progression and Walls]].

## Stage (Low, High, Peak)
How full a goal row is. Low is below one third, High is from one third to two thirds, and Peak is above two thirds. A stage only goes up. See [[Progression and Walls]].

## Scar
A small permanent bonus from a failed Wall try that had real effort behind it. Up to three. Only Walls use it, and Scars sleep while you are Stained. See [[Progression and Walls]].

## Stained
The state after your first counted death in a life. Only you see it. Passing your next Wall clears it. A second counted death wipes the save. See [[Permadeath and saves]].

## Meditate brazier
A brazier you use to rest, which refills you if you are hurt or short of flasks. Otherwise it checks the Wall and enters you, or queues you. See [[Progression and Walls]].

## Crossing
The timed room at Eye II where you choose sword or magic. It has no foes and no Wall try. See [[Paths]].

## Path
The weapon line you commit to for one life: sword or magic, chosen at the Crossing. See [[Paths]].

## Grasp
The hold-to-confirm action. Hold it for 3 seconds on an altar at the Crossing to commit a path. See [[Paths]].

## Form Ledger
An editing page for your build, named in [[Paths]]. It can be changed only in the customisation hall or at a brazier, never mid-fight. The notes do not say what it holds.

## Weave
The magic path. You cast spells from a grimoire. See [[Magic and grimoire]].

## Grimoire
The book of spell cards the magic path carries. It must be out to cast. J takes it out or puts it away. See [[Magic and grimoire]].

## Root (magic)
One of the two magic roots, ember or sun. A hit leaves a root mark, and a different root landing on it sets off a reaction. See [[Magic and grimoire]].

## Seed (roll)
One spin of the bloodline roll. Free Seeds come from play, and bought Seeds come from the shop, which is off. Not the same as the Dormant Seed realm. See [[Races and rolls]].

## Shard
What every spin gives you, one per spin. Sixty Shards buy a result of your choice. Shards never buy a Seed. See [[Races and rolls]].

## Seedbed
Paid save slots for rolled results. Free players have none. A full Seedbed does not change the odds. See [[Races and rolls]].

## Pity
A counter that guarantees a higher tier after enough spins. For example, Race gets Thorn by spin 10. See [[Races and rolls]].

## Bloodmark
The fourth roll layer: the look of your mark, one of 16 with equal odds. See [[Races and rolls]].

## Lustrous
A 4 percent chance on any race result. It changes the look only. See [[Races and rolls]].

## Echo (Ancestor Echo)
The second roll layer: an ancestor's echo. Echoes come at the start, at Eye III and at Eye VI, and they stay silent inside a Wall. See [[Races and rolls]].

## Graft
A chosen add-on, never rolled. There are eight kinds. Slots open by realm: one at II, two at IV, three at VI and four at VIII. See [[Races and rolls]].

## Rootfather's Line
An owner-only kit, identified on the server. It keeps both paths and skips the Path Choice. It is never rolled or sold. See [[Paths]] and [[Races and rolls]].

## Hall (customisation)
The room where a new character is made: look, outfit, weapon, sword style, thorn Nature, Arts and thorn slots. See [[Customisation hall]]. The code name `InHall` is explained in the Inner Hall entry above.

## Dais
The raised platform in the hall where a character that is not made yet wakes. See [[Customisation hall]].

## Nature
The thorn's form, chosen in the hall: Briar, Blackthorn, Ironbriar or Gilded Thorn. Each has its own blood cost, charge time and cooldown. Natures sleep inside a Wall. See [[Customisation hall]].

## Style
The sword stance you pick in the hall: blade, noble, runaway or upstart, shown as Soldier's Guard, High Guard, Low Guard and Flourish. The default is blade. See [[Customisation hall]].

## Perception gap
The difference between the other fighter's realm and your Star. It sets how strongly a fighter is drawn on your screen: Clear, Blur, Flicker or Unseen. It changes what you see, not the fight. See [[Perception]].

## Server Authority
Roblox's mode in which the server runs fights and checks each move, instead of trusting the client. It is one switch for the whole place. See [[Server Authority]].

## Rewind
How the server judges a hit. The target is checked where it was a short time earlier: the ping plus one frame, capped at 0.2 s. See [[Server Authority]].
