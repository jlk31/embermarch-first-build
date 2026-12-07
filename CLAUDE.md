# CLAUDE.md — Thornmarch / Embermarch

Roblox co-op game (1–4 players, medieval, blocky R6). **Game title: Thornmarch. World: Embermarch.**

## The lore is canon

- **Full source of truth:** `docs/lore/EMBERMARCH_Story_Bible_Thornmarch.md` (the "Story Bible", Parts 0–24).
  **If this digest and the full file ever disagree, the full file wins.** Fix the digest when you notice.
- The digest below is a summary for orientation only. Before writing anything that touches the world, read the relevant Part of the full file.

### Standing rules for every session

1. Keep names, items, enemies, abilities, dialogue, quest text, descriptions, UI copy and assets consistent with the lore. Use the exact spelling and capitalization in the Glossary below.
2. Before adding or changing anything world-facing, check it against the lore. **If a request or existing code contradicts the lore, flag it to the user. Don't quietly pick a side, and don't invent lore to fill a gap.** List gaps as open questions.
3. **When the game code first lands in this repo** (or a big batch of it arrives), audit it against the lore before other work. Report misspelled proper nouns, contradictory facts, wrong numbers (prices, Star/Circle tiers, odds, timings), and mechanics that break world rules (see "Hard rules").
4. The Open Questions at the end are unresolved. Don't resolve them yourself. Ask the user, and update this file once they decide.

---

## 1. Spine, tone and themes

- **One sentence:** The world's peace is wet paint, kept wet with the blood of people nobody wrote down, and four survivors of the family that built the lie must decide what the world is worth.
- **Theme line (test every scene against it):** *A name is the first thing taken and the last thing given back.*
- **Feelings to deliver:** Grief (quiet; cut music after a loss), cold Rage (from documents, names, ages, dates, never screaming), Dread (absence: faceless towns, one white handprint, scraped statues), Tenderness (one warm room after every dark scene; Wenna's soup is a *mechanic*), Awe (scale; the Hallowthorn).
- **Storytelling rules (Elden Ring–inspired):** tell lore through **item descriptions** and environment, not cutscenes. **No villain monologues**; cruelty lives in systems (ledgers, taxes, castes). The world is already broken. Kind NPCs die unless the player goes out of their way, and the game never says so. Beauty beside horror. **The gods never speak.**
- **Item descriptions:** short and dry; the game never underlines the horror. Examples from the source:
  - *Ash Bit:* "Iron, square-holed, stamped with a thorn. Cinderborn mint them and are paid in scrip. Nobody finds this strange."
  - *Lumen Lamp:* "A gift from the Ivory Spire to the poor of the Smolder. It never needs oil. It never needs anything."
  - *Varek's Gauntlet:* "Grey steel, well kept. Heavier than a hand should be."
  - *Spire Sugarcake:* "Sweet, and faintly warm."
  - Bondservant price tag at Saltgrave is shown and **never commented on**.
- **Visual style (Part 9):** painterly, grim and tender, "oil painting meets dark-fantasy diorama". Palette: ash grey, ember orange, thorn green, bone white, dried-blood red; **gold only on the lies** (Gilt, Vennar, guilds). Choir scenes use white-cold light and show absence; Wenna's inn is warm yellow. **Never show the Painter's face** except in the four-player ending. Show player characters from behind, in silhouette or as their own avatar, **never as one fixed face**.
- **Banner/menu UI style (Part 23):** oxblood cloth, gold thread, parchment, blackened iron, red wax, **no pure white**; Roblox serif fonts (Garamond body; Antique/Fantasy titles); no flat rectangles (frayed, torn or burnt 9-slice edges); everything sways; nothing pops in.

## 2. Cosmology and history

- **The Absent Seven** (gods): **Aurn the Lamp** (light, law), **Mother Hesk the Furrow** (earth, harvest), **Oulen the Drowned Brother** (sea, storms), **Kessa the Loom** (fate, time), **Varn the Anvil** (war, craft), **Thessaly the Hush** (sleep, death), and **the Seventh** (name erased). They weren't cruel, just *gone*: **the Long Argument**, then **the Burning** (the sky caught fire), then they stopped looking. Embermarch is named for what never stopped smouldering. Their indifference is the central wound. Temples stand, prayers go unanswered, and priests preach silence as a virtue.
- **Stigma:** a god's gaze leaves a glowing mark under the skin. Bearers become an **Apostle** (champion of a god's domain) or a **Saint / Saintess** (miracle-worker). **No new Stigma in 600 years**; old Apostles are statues and tombs.
- **The Painter / "the Unnamed Hand"** (faceless legend; children's rhyme, **the Rhyme of the Unnamed Hand**): gives Stigma to whoever survives a painting, through **Doorways** (cracked fresco, chalk drawing, portrait). *Truth (Act IV):* she is **the Seventh god**, the only one who looked back. She gave her face and name as pigment so the world wouldn't be erased. She is not a saviour: a tired woman with a brush who still believes in the world. Her face is a smooth oval of wet brushstrokes. Silent until Act IV, then short, patient lines.
- **Osric Caldrell, "the Rootfather":** a mortal soldier who survived **the Cinder Years**. The Seventh painted a tree on his back and it grew into **the Hallowthorn**, a mountain-tall living thorn-tree whose roots run under all of Embermarch, binding the ash and holding back the Burning. He is on every coin and temple wall. He swore the **Oath of Root** to **the Sworn Hundred** (the first hundred households who carried seed and stone back into the ash): his blood would hold the Thorn, the Thorn would never turn on them, and peace would return. That's why **House Caldrell rules Thornmarch** and why thorn power runs in their line. **He is not a villain. That is the horror.** In the Rootwell he is ancient, kind, exhausted and ashamed.
- **The Tithe (secret):** the Hallowthorn is a painting made real, and paint fades. To keep it alive, thorn-blooded people were **given to the Root**. The first was Osric's own wife; after her, people nobody would miss (bondfolk, Cinderborn, orphans of the poor). Each Caldrell heir swears the secret at **the Rooting** (19th-birthday feast). The **Tithed** are recorded only in a ledger.
- **The deeper secret (Act IV), the Spire's harvest:** the Tithe was real only for its **first two centuries**. Then the tree grew true roots and healed. **Severin Aldane** of the Ivory Spire found that thorn-blood refined into the red crystal **Lumen** lets a mage break the Fifth Circle. He forged the Rootwell's readings. For **400 years** the Tithed have gone down a **second tunnel** to the Spire's vats. On the Night of Thorns he tried to harvest all four thorn bloodlines for the **Tenth Circle**; four escaped, the rite failed, and it **cracked the Hallowthorn for real**. Now it is truly dying and *calls its own blood home*.
- **Why the four wield thorn:** they descend from four of the Sworn Hundred lines the Oath touched.

**Timeline as given:** Age of Gods → Long Argument → the Burning → Cinder Years → Osric and the Hallowthorn, the Oath, ~600 years of Rootmark peace (Tithe real for ~200 years, then ~400 years of Spire harvest) → the Night of Thorns (prologue) → **the Hollow Years** (5 years) → Acts I–V. *(See open questions on dates.)*

## 3. Hard rules of the world (don't break these in code)

- **Thorn cost: *What it grows, it takes.*** Every offense and support vine power drains the user's own **blood**. Heavy use means pale skin, shaking hands and a spreading rose-thorn scar. **Movement/agility never costs blood.** Masquerade drains blood slowly ("movement is free; masks are not"). Low blood: pale, slower regen, shaky aim. Refill at **Thorn Shrines** (Rootfather statues) or with **Bloom**.
- **Keep Health, Blood, Posture and Hunger as four separate values. Never merge Blood with Health.**
- **Bound** (party buff after the Lock-Eyes scene): when near each other, thorn powers cost less blood.
- **Two power ladders:** thorn-bearers climb **Stars** (rings round the **Thorn Core**); mages climb **Circles** (mana rings round the soul). **Saints and Apostles stand outside both.**
- **The Fifth Wall:** no mortal has passed the 5th Circle by talent in 300 years. **6th Circle only by Lumen or by a Painter's Doorway painted True.**
- **Lumen is made from Tithed blood.** Taking it (including eating **Spire Sugarcake**) counts as taking Lumen. It works, and the game **never labels** it as a moral choice. Bondfolk and Cinderborn who learn of it never forgive. Track `LumenTaken`.
- **Painter's Trial:** **Paint it True** (accurate, painful) gives a Stigma (protect/strike → Apostle; mercy/restore → Saint/Saintess). **Paint it Kind** (comforting lie) gives a **Gilt** and a gold flake in the eye that never fades. One Doorway per region.
- **Naming:** peasants, bondfolk and workers have **one name only** (a trade can be added in speech, never as a surname). Nobles have a **house name plus a nickname**. Fame earns a **nickname from the people** via the rumor system. **Player characters have no fixed name**: players name themselves at the Naming Easel. Echoes are named by the player when they first trust you. **Every typed name must pass Roblox's text filter**: filter once on submit, store and show the filtered result.
- **Origins are not people.** Never hard-code a name, face or gender for the four origins. Refer to them as "the Heir / the Runaway / the Sword-Seeker / the Pretender" with they/them.
- **Climbing:** stone and wood are climbable by default. **Choir-whitewashed walls are too slick, and Vennar marble is too smooth.** Thornstride unlocks in Act I after the first rooftop chase.
- **Disguise limits:** Thornveil works only for low-rank looks (bandits, rogues, bondfolk, cultists, thugs; never anyone important), lasts 45 s, then a 2 min cooldown, with a suspicion meter. Masquerade (Runaway only) can copy notables and objects; family, close friends and bodyguards see through it.
- **Paths (chosen at Star 2) seal the others:** Blade / Hand / Circle; the Second Oath at Star 4. Everyone keeps all vine agility, stealth, Infiltration and thorn Offense/Support. *The thorn is your blood; the Path is your training.* Knot ≤ Star.
- **Every repeated interaction is a 1–2 input minigame of 3–10 s, never a plain progress bar.** Reading happens in the Mind Realm (the Inner Grove).
- **Server authority:** validate movement, grapple targets, minigame timing, point spends and Path choices on the server.
- **Money:** store all money as **one whole number of Bits**; display it as Rootmarks / Thorns / Bits.
- **Paid random items:** if rerolls are ever sold for Robux, show odds before purchase. The Bible prefers rerolls earned in play only.

## 4. Geography (Part 1.7, Part 15)

Each place has a vibe, a main street and a **wound**.

| Place | What it is | Wound |
|---|---|---|
| **Rootspire / Caldrell Keep** | Prologue site; black-stone keep at the Hallowthorn's foot, thorns through the windows; later burned, roses from ash | The Tithe door |
| **Midroa** | Main bustling city: canals, wooden bridges, lantern festivals. Tiers: **Highmarket**, **Ledger Row**, **the Underbridge**. **Bellsquare**; **Wenna's inn** | Every new idea gets sold to the guilds |
| **Saltgrave** | Harbour city of white cranes and gallows; the **bond-market** | The Tithe's supply line |
| **Deepgate** | Deepholder mountain-city of forges and vaults | Its gold is tied to the slave ports |
| **Cinderreach (the Smolder)** | Cinderborn quarter and ash-plain mines, red-lit at night; **the Hollow Orchard** (Rootfist home) | Ash Cough plague, no clean water |
| **Goldenreach** | House Vennar's capital: white marble, gilded gates, hidden cells | Funds the Choir |
| **Veilmoor** | Eldkin forest-city in mist, rope bridges, archives in hollow trees | Their memory, and what they scratched out |
| **Lumenhold** | Tower City: white city on a black lake between Midroa and Veilmoor; six towers plus a broken seventh on an island; red Lumen lamps | The light itself |
| **The Rootwell** | Underground heart where the Hallowthorn drinks; the **Hall of Empty Beds** | The Tithe chamber and Osric |
| **The Gallery of Unfinished Things** | Painted limbo between worlds, the **lobby**; the Naming Easel | — |
| **The Stillwater** | Quiet Mercy hall: drowned crypts under the Underbridge | — |
| Others named | **the frontier**, **Cartbreak Hill**, ash plains with **Husk-trees** | — |

## 5. Peoples and castes (Part 1.6)

- **Emberfolk** (humans), three castes: **Lords** (houses, land, nicknames), **Freefolk** (one name plus a trade), **Bondfolk** (owned; one name; a **root-brand** on the collarbone).
- **Cinderborn:** ash-grey skin, ember eyes, warm to the touch; miners, gravediggers, furnace-tenders; called cursed, walled into the Smolder, paid in **scrip**.
- **Deepholders:** stout, braided beards, lens-glasses; bankers, forge-masters, tunnel-builders; hated for wealth, taxed double.
- **Eldkin:** tall, pale, long-lived, old-silver eyes; archivists, healers, scribes; feared for memory, kept as watched "advisors".
- **Wolfmarked:** broad, furred ears, scarred, keen senses; frontier soldiers; heroes in war, beggars after.

## 6. Factions

- **House Caldrell:** rules Thornmarch; the thorn line; keepers of the Tithe secret.
- **House Vennar:** Goldenreach; brought down Caldrell Keep with the Choir and a traitor inside.
- **The Pallid Choir:** founded by **Mother Vael, "the Whitewash Mother"** (Osric's court painter, whose child was Tithed). They whitewash the world so the gods must look back: scrape faces off statues, paint over murals, burn portraits, mark doors with **one white handprint**, and **unface** the living into **Blanks**. Ranks: **Chalk Saints** (priests), **Scrapers** (flat-bladed raiders), **Pale Brides** (unfacers), **Blanks** (victims). "They are not mad. They are grief with a plan." The Painter says *paint it true*; the Choir says *paint nothing*. Calling card: **Blanked coin**. Plans **the Great Whitewash** at Midsummer Lanternfall.
- **Merchant guilds:** **the Gilded Ledger** (Midroa/Deepgate banking; owns toll houses), **the Wayward Wheel** (honest, underfunded caravaneers), **Salt & Sail Company** (sea-traders, secretly hauling the Tithed), **the Black Tally** (raiders and smugglers; the nemesis/revenge faction).
- **The Magic Towers (Lumenhold), the Conclave of Six:**

| Tower | God | Magic | Master | Tower Arts |
|---|---|---|---|---|
| **Ivory Spire** | Aurn | Light, law, wards | Archmagus **Severin Aldane, "the Unfading"** (9th) | Lightlance, Ward of Law, Blinding Edict, Judgement Bell |
| **Furrow Tower** | Hesk | Earth, growth, healing | Magister **Odile Fenwick, "the Gardener"** (6th) | Rootsong, Stonegrip, Spore Cloud, Harvest |
| **Tidebell Tower** | Oulen | Water, weather | Magister **Corran Gale, "Stormwright"** (6th) | Rainwall, Undertow, Squall Step, Thunderhead |
| **Loom Tower** | Kessa | Time, divination | Seer **Vantha, "Who Saw Too Much"** (7th, blind Eldkin) | Rewind, Foresight, Slowfield, Thread Cut |
| **Anvil Tower** | Varn | Enchanting, artifice, golems | **Bram Copperwell, "the Tinker"** (6th, Deepholder) | Runeforge, Clockwork Sentry, Magnet Pull, Overdrive |
| **Hush Tower** | Thessaly | Death, spirits | **Orla Vane, "the Lantern of the Dead"** (7th) | Grave Whisper, Soul Lantern, Dread, Last Breath |
| **Blank Tower** (ruined) | the Seventh | — | none; can't be joined | Vael trained here; the deepest Doorway; respec site |

  Loom prophecy: ***Four seeds, one tree***. Circles: 1–2 Apprentice, 3 Journeyman, 4 Lesser Magister, 5 Magister, 6 Elder (needs Lumen), 7 Tower Master, 8 Archmagus, 9 Severin alone, 10 Myth (can make the gods look back).
- **The Quiet Mercy** (assassins' guild): founded by **Sister Ammeline, "the Grey Abbess"** (one of the Sworn Hundred). **The Old Writ:** (1) We kill only those the law will not reach. (2) Never the innocent. Never a child. (3) Never for coin alone. (4) The target, and no one else. Symbol: a white rose with one black thorn. Ranks: Thorn → Bud → Rose → White Rose → the Grey. Corrupted 20 years ago by **Sable, "the Ledgerless"**, who sold it to the Ivory Spire and Salt & Sail; it killed **Lady Ysabet Vennar** (the Pretender's mother) on Corvin's order. **Only the Pretender can take the Grey** (else their Echo, else **Old Hollis, "the Last Grey"**, or dissolve it). Remnant led by Old Hollis.
- **Rootfist / Furrow monks:** **Master Oswy, "the Bent Reed"** (Cinderborn, ~80). Creed: *A root does not strike the stone. It grows through it.* Dark mirror: **Brother Kael, "the Unbent"** (35), who teaches the Choir **the White Hand**. Lords sneer at it; Cinderborn and Wolfmarked respect it.

## 7. Characters (Part 8, 17, 18)

**The four origins** (the player names themselves; they/them):

| Origin | Who | Age (prologue → after) | Origin Mark / Vine Nature | Manner and arc |
|---|---|---|---|---|
| **The Heir** | Fallen noble, Caldrell | 19 → 24 | Thorn scar temple→cheekbone, glows crimson; **Briar**: white-and-crimson rose-thorn, petals | Precise, courteous, falls apart in private. Lived as a washer called **Rose** in the Hollow Years |
| **The Runaway** | Escaped slave; tonight's Tithe | 22 → 27 | Root-brand collarbone→jaw, glows rust-red; **Chain-Root**: black ivy braided with iron chain | Dry humour, counts exits. Can earn the nickname **"Brandless"** |
| **The Sword-Seeker** | Commoner, a smith's child | 20 → 25 | Forearm burn scars, glow ember-orange; **Ironbark**: charred oak with forge-glow seams | Earnest, talks to their sword |
| **The Pretender** | Would-be lord, Vennar ward held hostage at Caldrell | 20 → 25 | Gold thorn ring round right wrist, glows gold; **Gilt-Vine**: gold silk-thorn like banners | Charming, sarcastic, tells the truth only by accident |

**Debt chain (a circle):** the Runaway → the Heir → the Pretender → the Sword-Seeker → the Runaway (each saved the next). In solo, empty origins become **Echoes** (full NPCs who can be saved, lost, killed or turned bitter).

**Powers and villains:**
- **Osric Caldrell, "the Rootfather"**: see §2.
- **Captain Varek, "Ironhand"**: captain of the guard, 46; grey steel left gauntlet (the thorn took his hand when he reached for his sister **Liesl**, a bondservant Tithed at eleven). He is a hero in the prologue ("**Run. Live. That's an order.**"), a traitor in Act III ("*I told you to run. I never said where.*"), and the truth in Act V. He served Severin for 20 years to get one blow, carries a **Hollow Stigma** (Ninth-Circle mark that erases thorn), and hums **the Lullaby**. He opened the gate, but arranged all four survivals and wrote the Runaway's number in the ledger. He kills Severin's hunters with a thorn through the throat. In Act V he strikes with his own Root-turned hand, the only weapon of the Root itself, and **dies** in the Runaway's arms: "*You had her eyes. I'm sorry I wrote your number.*" Never forgiven by the game; players decide. Post-game: **"The Captain's Night"**.
- **Archmagus Severin Aldane, "the Unfading"**: the true villain. Looks thirty after 300 years; red Lumen rings, one per Tithed name he remembers; smells of lilies; never raises his voice; kind to children and means it. Believes the gods left because nothing was worth looking at. Boss phases: Ivory / Red / Tenth.
- **Mother Vael, "the Whitewash Mother"**: 60; chalk-white, tender, speaks like a bedtime story. Her Act IV confrontation is a conversation and painting duel, not a swordfight.
- **Lord Corvin Vennar, "the Patient Knife"**: the Pretender's father, 55; "sold a house for a crown".
- **Lord Aldwin Caldrell, "the Gentle Lord"** and **Lady Maren, "Maren of the Lanterns"**: the Heir's parents. Maren dies holding a door with vines; her ciphered diary.
- **The Faceless Painter, "the Unnamed Hand"**: the Seventh god (see §2).

**People of the roads:** **Pip** (Cinderborn boy, 9; steals bread; unfaced in Act I; face can be restored; **Pip's Stolen Bread** can't be eaten or sold) · **Old Wenna** (innkeeper, Midroa, 67; "If you're done breaking my cobbles, soup's on.") · **Ysolde Marrow, "Coinwidow"** (Gilded Ledger guildmaster, 58; never lies, always omits) · **Durnhild Ashcoin, "the Quiet Vault"** (Deepholder banker, 70; financed the bond ships) · **Ithren, "the Last Rememberer"** (Eldkin archivist; looks 40, is 700) · **Mab** (Cinderborn healer, 45) · **Sergeant Hrok, "Twice-Buried"** (Wolfmarked, 40s; Hrok's Twelve) · **Captain Gaunt Merrow, "the Tide-Reeve"** (Salt & Sail; Act II boss; kind to his parrot) · Contract targets **Toll-Lord Bertram Hask, "the Gatekeeper"**, **Reeve Odo Pell, "the Fat Ledger"** · bosses **the Scraper Prior** (Act I).

**Dark mirrors:** Heir ↔ Osric; Runaway ↔ Sable; Sword-Seeker ↔ Varek; Pretender ↔ Corvin and Severin.

## 8. Story structure

- **Intro** (90 s) ends: "*Nobody asks what the paint is made of.*"
- **Prologue, the Night of Thorns:** four versions of the same night at Caldrell Keep during the Rooting; the Hallowthorn cracks; thorns burst from survivors' hands; they wake in the Gallery; the Painter says "**Not yet.**"
- **Gallery → Hollow Years (5 years) → Lock-Eyes** in Bellsquare during the **Lanternfall Festival**: a QTE in three rounds (Clash / Mirror / Break); the only winning move is to stop. Then Wenna's soup and the **Bound** buff.
- **Act I, Ash and Ledger** (Midroa): Pip unfaced; Groove Road; boss the Scraper Prior.
- **Act II, The Tithed Roads** (Saltgrave, Deepgate): the **Tithe Ledger**; boss Gaunt Merrow.
- **Act III, The Cinder Court** (Cinderreach, Goldenreach): Varek alive and revealed; boss Varek.
- **Act IV, Veilmoor, the Remembering:** the Seventh's story; the tree healed; Lumen vats; Vael.
- **Act V, The Rootwell:** Osric; Severin's Tenth Circle rite; Varek dies; boss Severin. **Final Choice: Feed / Cut / Repaint.**
- **Endings:** Courageous endings only via **Repaint**: 1P **"The Lone Bloom"**, 2P **"The Two Seasons"**, 3P **"The Triune Compact"**, 4P **"The Four-Petal Bloom"** (six of seven lamps open). Dark endings: **The Feeding**, **The Cutting**. Plus origin epilogues.
- **Gifts of Wisdom** (inventions with costs; all can be abused): Groove Road, Waterwheel Mills, Clean-Well Sanitation, the Double Ledger, Semaphore Towers, Harbor Cranes, Thorn Hedgewalls.
- **The Lullaby** (Part 19) — exact text:
  > *Hush now, little seedling, the dark is only soil, / the root will hold your hand tonight and keep you from the toil. / And if they write you as a number, I will say your name. / Hush now, little seedling, the light will come the same.*

## 9. Systems with canonical numbers (check code against these)

- **Currency, the Rootmark Standard:** **Ash Bit** (iron, square hole) = 1; **Thorn** (silver) = 100 Bits; **Rootmark** (gold, Osric's face, "an Osric") = 100 Thorns; **Vault Note** (Deepholder paper, forgeable); **Lumen** (Towers only, priced in Thorns, always rising); **Scrip** (wooden; worthless outside guild stores); **Blanked coin** (refused everywhere). Prices: bread 2 Bits; Wenna's soup 3 Bits; room 20 Bits; sword 3 Thorns; horse 40 Thorns; **bondservant 8 Thorns**; carriage 2 Rootmarks; 1st-Circle spellbook 1 Lumen; guard bribe 5 Thorns; Quiet Mercy contract on a corrupt lord 3 Rootmarks. Death in solo or unrevived: wake at the last Thorn Shrine, one Wound, lose 10% of carried Bits.
- **Stars** 0–8: The Seed, Sprout, Briar, Bramble, Thicket, Grove, Canopy, Hallow, Rootfather's Star (only Osric). Walls: The Seed, Burden, Ink, Mirror (the **Thornmimic**), Origin Wall, Grief, The Name. Thorn XP 1,000 / 2,500 / 5,000 / 9,000 / 15,000 / 24,000 / Story. **Resonance** +25% Thorn XP per Star. 10 Levels per Star (1–70).
- **Abilities:** 30 shared (10 Offense, 10 Support, 10 Agility) + 12 origin signatures = 42; + 3 Infiltration (Take a Face, Thornveil, Masquerade) = 45; + 12 Thorn Stealth = **57**. Names in Part 12 (e.g. Thornlash, Briar Volley, Rootspring, Vine Grapple, Weave Bridge, Thornstride, Rootvein Dive, Thornsight, Briar Takedown). Loadout: 4 Offense + 4 Support, equipped at Thorn Shrines.
- **Reputation (Part 13):** per player, per group: Bias (−100..100), Standing (−100..100), Notoriety (0–100%). **Attitude = Bias × (1 − Notoriety) + Standing × Notoriety.** Labels: Hate / Discrimination / Neutral / Respect / Reverence. Fame tiers: Nameless, Whispered, Known, Renowned, Legend.
- **Attributes (7):** STR, AGI, VIT, THN, MND, WIL, PRS; cap 10 + 10 per Star.
- **Marrows (Part 20):** rarities Common 45% / Uncommon 30% / Rare 15% / Epic 7% / Legendary 2.5% / **Hallowed** 0.5%; awaken at 4 Stars; reroll currency **Grey Drops**; pity at 30 (Epic+) and 100 (Legendary+).
- **Hunger states:** Well-Fed 80–100, Fed 50–79, Peckish 25–49, Hungry 10–24, Starving 0–9 (never kills; drains health to 50%). One Meal buff plus one Drink buff, 20 min each.
- **Build order (Part 10):** smallest playable game = Gallery → Midroa → Lock-Eyes QTE → Wenna's soup → first caravan run.

## 10. Glossary (exact spelling and capitalization)

Embermarch · Thornmarch · the Absent Seven · Aurn the Lamp · Mother Hesk the Furrow · Oulen the Drowned Brother · Kessa the Loom · Varn the Anvil · Thessaly the Hush · the Seventh · the Long Argument · the Burning · the Cinder Years · Stigma · Apostle · Saint / Saintess · the Unnamed Hand · the Painter · Doorway · Paint it True / Paint it Kind · Gilt · Osric Caldrell · the Rootfather · the Hallowthorn · the Oath of Root · the Sworn Hundred · the Tithe · the Tithed · the Tithe Ledger · the Rooting · the Night of Thorns · the Hollow Years · Lumen · Lumenhold · the Pallid Choir · Chalk Saints · Scrapers · Pale Brides · Blanks · unface · the Great Whitewash · Emberfolk · Freefolk · Bondfolk · Cinderborn · Deepholders · Eldkin · Wolfmarked · Rootspire · Caldrell Keep · Midroa · Highmarket · Ledger Row · the Underbridge · Bellsquare · Saltgrave · Deepgate · Cinderreach · the Smolder · Goldenreach · Veilmoor · the Rootwell · the Hall of Empty Beds · the Gallery of Unfinished Things · Frame Key · the Naming Easel · Lanternfall Festival · the Gilded Ledger · the Wayward Wheel · Salt & Sail Company · the Black Tally · Gifts of Wisdom · the Groove Road · Echoes · Bound · Origin Mark · Vine Nature · Thorn Shrine · Rootveins · Hook Points · Husk-trees · Thorn Core · Stars · Circles · the Fifth Wall · Tower Arts · the Conclave of Six · Ivory Spire · Furrow Tower · Tidebell Tower · Loom Tower · Anvil Tower · Hush Tower · Blank Tower · the Mind Realm · the Inner Grove · Thornmimic · Ash Bit · Thorn · Rootmark · Vault Note · Scrip · Blanked coin · the Quiet Mercy · the Old Writ · the Stillwater · the Remnant · the Grey · Marrow · Grey Drops · Rootfist · the Hollow Orchard · the White Hand · Knots · Momentum · Barb · Paths: Blade / Hand / Circle · the Crossroads · the Second Oath · Unstitching · FORSWORN · the Banner · Posture · Broken · Wounds · Ash Cough · Hollow Stigma · Four seeds, one tree.

Watch out: **Marrow** (the birthright system) vs **Ysolde Marrow** vs **Gaunt Merrow** (e vs a). **Thorn** is a coin, the power ("the Thorn") and a Quiet Mercy rank. **Rootspire** is a place; **Ivory Spire** is a tower.

## 11. Open questions (unresolved — ask the user; don't decide)

1. **Thornmarch:** it's the game title, and also the realm House Caldrell rules (§1.4), but it isn't on the map in §1.7. Is Thornmarch a region or kingdom inside Embermarch, a name for the whole realm, or only the title?
2. **Severin's age vs the harvest:** he "looks thirty after three hundred years", yet as "a young mage" he began the harvest 400 years ago (the Tithe was real for its first 200 of 600 years). The Fifth Wall line also says "300 years". Which number is right?
3. **Varek's timeline:** he is 46; his hand was lost at 14, he saw the truth at 24 and served Severin "twenty years" (so 44 at the Night of Thorns?), then 5 Hollow Years. Yet his hand "turned to thorn twenty years ago" and he "hid [the thorn] for twenty years", when the hand was lost ~32+ years before Act V. Is 46 his age at the prologue or at Act III?
4. **Varek's hand and the Root cart:** the thorn took his hand at the Root cart while Liesl was Tithed, but by then (400-year harvest) the Tithed went to the Spire's vats, not the Root. Is there a Root contact point on the route, or does this need reworking?
5. **Ledger as names or numbers:** Act II calls the Tithe Ledger "600 years of names, ages and dates", and the walls in Act V carry Tithe names, but Part 11 says the Tithed "were written in the ledger as numbers, never names", and the Runaway's line is only a number. Were early entries named and later ones numbered, or something else?
6. **Tithe frequency:** "one each generation" (§1.4) vs "a Tithed person every few years" (same section).
7. **Who is thorn-blooded:** the Tithe needs thorn-blooded people, but Osric chose bondfolk, Cinderborn and orphans. Are all such people thorn-blooded, or only the descendants of Sworn Hundred lines? Was Varek, Liesl's brother, also thorn-blooded?
8. **How the Seventh's name was erased:** she gave her face *and name* as pigment (§1.3), but in Act IV the name was "scratched out by the Eldkin themselves". Are both true?
9. **Pigment wording:** §1.3 says she gave her face and name; §1.4 says the pigment was "her own face and a drop of his blood". Fine together, or should one change?
10. **"No new Stigma in 600 years"** vs the Painter's Doorways granting Stigma to players. Is the 600-year claim the public belief (trials happen but are unproven), or literally true until the players?
11. **The Painter "silent until Act IV"** vs saying "Not yet" in the prologue and pausing at the Naming Easel. Is "Not yet" the intended single exception?
12. **Hollow Stigma:** a "Ninth-Circle mark" branded by a mage, yet Stigma comes from a god's gaze and Saints/Apostles are "outside both ladders". Is it a Stigma at all, or a Circle-magic imitation?
13. **The Burning vs the Cinder Years:** the same era, or the Burning first and the Cinder Years its aftermath? The Cut ending says "the Cinder Years return".
14. **Lumenhold on the map:** Part 15 says "add it to the map in 1.7", but it isn't listed there. Confirm it's canon. Also undefined: "the frontier" (region? its city?), Cartbreak Hill, and where the Blank Tower's Doorway counts toward "one Doorway per region".
15. **Is Part 19 canon?** It's titled "Story Upgrades (Claude's suggestions)": the theme line, the Lullaby, dark mirrors, Last Letters, Osric's voice lines, the credits roll call, and others. Treat all of it as canon, or only what the user adopts?
16. **Thornsight unlock:** the stealth table unlocks it in Act I (Star 1–2), but Star 3 (Act II) grants "full Thornsight". Is that a basic version first, then the full one?
17. **Thornveil "Mask key":** no binding is given. Desktop keys already used: Space, RMB, Shift, C, LMB/Q/E/R, Tab, F, V, G, B, Z (Rootfist), E (Kick).
18. **Echo arrivals:** "Acts I–II: one at a gallows in Saltgrave, one at a bond auction". Saltgrave is Act II. Does any Echo arrive in Act I?
19. **Existing systems the Bible assumes:** "your merchant system", "your rumor system", "your revenge system" and "your current banner" (Part 23 says "I haven't seen your current banner"). Their real design will come from the code; reconcile it with the lore when the code lands.
20. **Pronouns:** the Painter, Vael, Maren and others are "she", Severin, Varek, Sable and others are "he"; the four origins and Echoes are unspecified (they/them assumed).
