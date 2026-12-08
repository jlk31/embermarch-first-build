--!nonstrict
-- Rolls
-- The bloodline spins (race_lineage_plan 4 to 9): the four layers a player rolls (Race, Ancestor Echo, Traits,
-- Bloodmark), their tiers, odds and pity, and the Seeds, Shards, Seedbed and prices around them.
--   Data rows first, then pure maths: oddsFor (one player's odds now), pityStep, roll (given its random numbers),
--   handChance (a trait's chance to be in your hand), mods (a build's clamped Mod_ keys), legal (a trait set).
--   Nothing here grants anything: the server (RollServer, R2) spends the Seed, rolls with one Random and saves.
-- Shared by client and server: the client reads it only to draw cards and odds. The server's copy decides.
-- The Founder's own kit is not in here and never will be: it lives server-side, by UserId.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Thorn = require(ReplicatedStorage.Demo.Thorn)
local DemoConfig = require(ReplicatedStorage.Demo.DemoConfig)

local Rolls = {}

Rolls.LAYERS = { "race", "echo", "trait", "mark" }

----- Tiers (9.1): a glyph and a colour each, so a colour-blind player reads them too -----
-- (no gold anywhere in this module: gold is the Founder's colour)
Rolls.TIERS = {
	{ key = "seed", name = "Seed", glyph = "a seed", color = Color3.fromRGB(150, 146, 140), meaning = "simple, solid basics" },
	{ key = "bud", name = "Bud", glyph = "a closed bud", color = Color3.fromRGB(96, 128, 72), meaning = "a twist" },
	{ key = "thorn", name = "Thorn", glyph = "a barb", color = Color3.fromRGB(176, 30, 44), meaning = "build-shaping, with a trade" },
	{ key = "bloom", name = "Bloom", glyph = "an open rose", color = Color3.fromRGB(226, 214, 245), meaning = "complex, showy" },
	{ key = "heart", name = "Heartwood", glyph = "a ring of roots", color = Color3.fromRGB(92, 52, 140), trim = Color3.fromRGB(200, 204, 214), meaning = "the strangest style, the grandest reveal" },
}
Rolls.TIER = {} -- tier key -> rank, 1 (seed) to 5 (heart)
for i, t in Rolls.TIERS do
	t.rank = i
	Rolls.TIER[t.key] = i
end

----- Races (4.2): one thorn power + one Art (Thorn.ABILITIES / DemoConfig Art ids), a sword lean, a magic lean,
-- +4 / -4 points of Mod_ keys (1 point = 1%; a plus that works only in a set case may be 1.06 and still counts 4).
-- Keys that only work in a set case: staggerPosture (on staggered foes), wardGuard (inside your own ward),
-- thornCost (thorn powers and grafts only). They ride on a plain key (Rolls.ON) and share its cap. nature = the home Nature (Thorn.NATURE key). Sword and magic leans
-- show "Sleeping" until the Form Ledger (P3) and spells (P5) land.
Rolls.RACES = {
	{
		key = "ashgraft", name = "Ashgraft", tier = "seed", power = "thornguard", art = "shadowslip",
		sword = { style = "Soldier's Guard", lean = "blocks cost less posture" }, magic = { roots = { "ember" }, insight = 0.2 },
		mods = { guardWound = 0.96, dodgeDistance = 0.96 }, nature = "noble",
		fights = "the wall; holds ground, trades blows", counter = "circle them; their rolls are short",
		look = { skin = Color3.fromRGB(122, 112, 104), vein = Color3.fromRGB(220, 92, 50), height = { 1.0, 1.08 }, sprout = "palm", voice = "low" },
	},
	{
		key = "hedgekin", name = "Hedgekin", tier = "seed", power = "bramblesnare", art = "chainlash",
		sword = { style = "Flourish", lean = "an extra step-cut link" }, magic = { roots = { "sun" }, insight = 0.2 },
		mods = { dodgeDistance = 1.04, guard = 0.96 }, nature = "noble",
		fights = "trap-and-poke skirmisher", counter = "stay off fresh ground; push them",
		look = { skin = Color3.fromRGB(150, 128, 98), vein = Color3.fromRGB(120, 170, 70), height = { 0.92, 1.0 }, sprout = "kick", voice = "light" },
	},
	{
		key = "sloeborn", name = "Sloeborn", tier = "bud", power = "nightveil", art = "gildedlash",
		sword = { style = "Low Guard", lean = "an extra late-thrust link" }, magic = { roots = { "mind" }, insight = 0.2 },
		mods = { backstab = 1.02, sneakSpeed = 1.02, maxHealth = 0.96 }, nature = "runaway",
		fights = "ambusher; hit and vanish", counter = "listen; face them early",
		look = { skin = Color3.fromRGB(88, 84, 100), vein = Color3.fromRGB(120, 90, 170), height = { 0.94, 1.02 }, sprout = "whip", voice = "hushed" },
	},
	{
		key = "ironbark", name = "Ironbark", tier = "bud", power = "anvilroot", art = "oathbrand",
		sword = { style = "High Guard", lean = "a heavy posture lean" }, magic = { roots = { "ember" }, insight = 0.2 },
		mods = { postureDamage = 1.04, dodgeDistance = 0.96 }, nature = "blade",
		fights = "the breaker; cracks guards", counter = "bait the slow wind-up, parry it",
		look = { skin = Color3.fromRGB(104, 104, 108), vein = Color3.fromRGB(240, 120, 40), height = { 1.04, 1.12 }, sprout = "blade", voice = "deep" },
	},
	{
		key = "roseheir", name = "Roseheir", tier = "thorn", power = "heraldicward", art = "gildedcrescent",
		sword = { style = "High Guard", lean = "a wider riposte window" }, magic = { roots = { "sun" }, insight = 0.2 },
		mods = { staggerPosture = 1.06, guardWound = 1.04 }, nature = "noble",
		fights = "duelist who punishes mistakes", counter = "do not stagger; keep posture",
		look = { skin = Color3.fromRGB(214, 190, 180), vein = Color3.fromRGB(196, 24, 40), height = { 0.98, 1.06 }, sprout = "palm", voice = "clear" },
	},
	{
		key = "giltsap", name = "Giltsap", tier = "thorn", power = "borrowedblood", art = "warcry",
		sword = { style = "Flourish", lean = "feints cost less posture" }, magic = { roots = { "vein" }, insight = 0.2 },
		mods = { emberOnHit = 1.04, emberMax = 0.96 }, nature = "upstart",
		fights = "tempo trickster", counter = "starve them; block, do not trade",
		look = { skin = Color3.fromRGB(176, 150, 120), vein = Color3.fromRGB(170, 70, 60), height = { 0.94, 1.02 }, sprout = "palm", voice = "quick" },
	},
	{
		key = "veinwarden", name = "Veinwarden", tier = "bloom", power = "bloodtether", art = "drowningroot",
		sword = { style = "Soldier's Guard", lean = "an extra hold link" }, magic = { roots = { "vein" }, insight = 0.2 },
		mods = { rallyShare = 1.04, dodgeDistance = 0.96 }, nature = "noble",
		fights = "tether controller; punishes running", counter = "cut the tether with a heavy",
		look = { skin = Color3.fromRGB(132, 100, 100), vein = Color3.fromRGB(200, 40, 60), height = { 1.0, 1.08 }, sprout = "whip", voice = "low" },
	},
	{
		key = "glasswood", name = "Glasswood", tier = "bloom", power = "rootward", art = "bannerbloom",
		sword = { style = "Low Guard", lean = "faster parry recovery" }, magic = { roots = { "mind" }, insight = 0.2 },
		mods = { wardGuard = 1.06, maxHealth = 0.96 }, nature = "noble",
		fights = "space control; walls and zones", counter = "fight outside the ward; break it first",
		look = { skin = Color3.fromRGB(190, 200, 204), vein = Color3.fromRGB(140, 200, 220), height = { 0.98, 1.06 }, sprout = "kick", voice = "ringing" },
	},
	{
		key = "scion", name = "Thornsworn Scion", tier = "heart", power = "edgevine", art = "lanternflare",
		sword = { style = "any", lean = "Barbed Edge: pick one Ledger link; landed on its written timing, a thorn barb flies off the cut, 8 studs straight ahead, 6% of the link's value" },
		magic = { roots = "any two", pick = 2, insight = 0.1, lean = "Thorn Edge: pick one spell; when it hits a foe within 5 studs, a short thorn blade cuts from it, 6% of the spell's value in posture" },
		mods = { postureDamage = 1.02, emberRegen = 1.02, maxHealth = 0.96 }, nature = "noble",
		fights = "the Rootfather's heir, strong on whichever path it takes", counter = "sidestep after the marked link; stay outside 5 studs",
		look = { skin = Color3.fromRGB(150, 140, 150), vein = Color3.fromRGB(150, 110, 220), height = { 1.0, 1.08 }, sprout = "blade", voice = "even" },
	},
}
Rolls.LUSTROUS = 0.04 -- of any race result: the same race, silver bark and brighter veins. Look only (4.2)
Rolls.LUSTROUS_LOOK = { bark = Color3.fromRGB(196, 200, 210), glow = 1.4 }
-- the soft counter ring (a target for the R9 tuning pass, not a rule): ring[a] = the race a beats. The Scion has none
Rolls.RING = {
	ironbark = "ashgraft", ashgraft = "sloeborn", sloeborn = "glasswood", glasswood = "hedgekin", hedgekin = "ironbark",
	roseheir = "giltsap", giltsap = "veinwarden", veinwarden = "roseheir",
}
-- the Mod_ keys that only work in a set case, and what each is worth in points (a 1.06 there is 4 points)
Rolls.SITUATIONAL = { staggerPosture = 4, wardGuard = 4, stillGuard = 3 }
-- the plain key each set-case key multiplies (6.4): plain x every set case that can stack stays inside the plain cap.
-- thornCost is the plan's "emberCost 0.94 (thorn only)"
Rolls.ON = { staggerPosture = "postureDamage", firstFlame = "postureDamage", wardGuard = "guard", stillGuard = "guard", thornCost = "emberCost" }
-- the keys where less is better (a value under 1 is the plus)
Rolls.LESS_IS_MORE = { guardWound = true, emberCost = true, thornCost = true, thornCool = true }

----- Ancestor Echoes (5): an active on the Art 2 key that grows by Eyes (Stir, Wake at Eye III, Speak at Eye VI) -----
-- Its damage or posture never passes 10% of the host move. twin = a sword clause and a magic clause: only the chosen
-- path's runs (until the Path Choice, the sword's). needs = a path whose part sleeps without it.
-- n = the numbers ServerScriptService.Demo.Echoes plays, p = the ones that differ on a player (the pvp line in words)
Rolls.ECHO_EYES = { stir = 0, wake = 3, speak = 6 }
Rolls.ECHOES = {
	{ key = "wren", name = "Old Wren's Caltrops", tier = "seed", cooldown = 14, n = { lasts = 8, slow = 0.9, slowFor = 0.6, chip = 2 },
		stir = "Drop 3 thorn caltrops behind you. Foes on them slow 10% for 0.6 s.", wake = "They chip 2 posture.", speak = "Drop them mid-roll.",
		pvp = "same", tell = "a rattle of thorn as they fall", counter = "do not chase in a straight line" },
	{ key = "hask", name = "Hask's Count", tier = "seed", cooldown = 18, twin = true, n = { lasts = 5, block = 3, parry = 5, counts = 3, sooner = 0.1 }, p = { block = 2, parry = 3 },
		stir = "For 5 s, each hit you block gives 3 Ember back.", wake = "Parries count too, 5 Ember.", speak = "After 3 counts: sword, your next light is 0.1 s sooner; magic, your next cast is 0.1 s sooner.",
		pvp = "Ember 2 / 3", tell = "tally marks glow on the guard", counter = "stop hitting the guard" },
	{ key = "tobin", name = "Tobin's Lantern", tier = "seed", cooldown = 25, n = { lasts = 4, reach = 15, throw = 25 },
		stir = "Raise a lantern 4 s. Hidden foes in 15 studs show.", wake = "Allies see them too.", speak = "The lantern can be thrown.",
		pvp = "same", tell = "the lantern light itself", counter = "break line of sight" },
	{ key = "edda", name = "Edda's Stride", tier = "bud", cooldown = 12, n = { lasts = 3, decoy = 1 },
		stir = "Your next dodge in 3 s leaves a 1 s ash decoy.", wake = "The decoy flinches when hit.", speak = "Two dodges, two decoys.",
		pvp = "same", tell = "ash flakes off your heels", counter = "decoys cast no shadow" },
	{ key = "widow", name = "The Two-Handed Widow", tier = "bud", cooldown = 10, twin = true, n = { lasts = 4, hold = 0.3 },
		stir = "For 4 s: sword, hold a charged heavy 0.3 s longer, then cancel it with no posture cost; magic, hold a cast 0.3 s longer, then cancel it with no Ember cost.", wake = "The cancel leaves a feint glint.", speak = "Two cancels per use.",
		pvp = "same", tell = "a grey veil over the blade", counter = "wait it out; punish the real swing" },
	{ key = "vey", name = "Vey's Mirror", tier = "bud", cooldown = 20, needs = "spell", n = { lasts = 1, spoken = 1.2, share = 0.5 }, p = { share = 0.35 },
		stir = "A 1 s glass ring. A spell that hits you bounces back at 50%.", wake = "Thorn powers bounce too.", speak = "Window 1.2 s.",
		pvp = "35%", tell = "a glass ring round you", counter = "wait out the glass ring" },
	{ key = "corvin", name = "Corvin Barbtongue", tier = "thorn", cooldown = 12, twin = true, n = { lasts = 3, slow = 0.9, slowFor = 1.5, stop = 0.2 }, p = { slowFor = 1, stop = 0.1 },
		stir = "For 3 s, your next riposte (sword) or your next Bulwark block (magic) leaves a Snag: foe 10% slower for 1.5 s.", wake = "Snag also stops a roll for 0.2 s.", speak = "Two per use.",
		pvp = "1 s; roll stop 0.1 s", tell = "barbs along the blade's edge", counter = "do not swing into their guard" },
	{ key = "garrick", name = "Garrick's Barrow Root", tier = "thorn", cooldown = 16, n = { lasts = 0.5, reach = 10, width = 3, arc = 70, root = 0.4, chip = 4 }, p = { root = 0.25 },
		stir = "A stomp roots one foe in front for 0.4 s. Clear wind-up.", wake = "A cone, not a line.", speak = "Root chips 4 posture.",
		pvp = "0.25 s", tell = "a raised foot, the ground cracking", counter = "jump or sidestep the wind-up" },
	{ key = "maud", name = "Maud of the Nine Knots", tier = "thorn", cooldown = 14, twin = true, n = { lasts = 4, hook = 1.5, chip = 3 }, p = { hook = 1 },
		stir = "For 4 s: sword, your chain's last link hooks the foe 1.5 studs toward you; magic, your next Mote or Bond hit does.", wake = "Hook also on the heavy (sword) or a Ray (magic).", speak = "Hooked foe loses 3 posture.",
		pvp = "1 stud", tell = "knotted cord round the wrist", counter = "step back before the last link" },
	{ key = "ione", name = "Ione's Bell", tier = "bloom", cooldown = 30, n = { lasts = 8, reach = 12, regen = 1.25, hits = 3, pause = 5 },
		stir = "Plant a bell for 8 s. Allies near it regain posture faster.", wake = "It rings when a foe swings at your back.", speak = "Ring it once to pause a downed ally's bleed-out for 5 s.",
		pvp = "same", tell = "the bell itself, and its toll", counter = "break the bell (3 hits)" },
	{ key = "maren", name = "Maren's Hedge", tier = "bloom", cooldown = 24, n = { lasts = 3, width = 6, rise = 0.4, chip = 4, burst = 5 }, p = { lasts = 2 },
		stir = "Grow a 6-stud living wall for 3 s. It blocks projectiles and spells.", wake = "The wall bends round you.", speak = "It bursts into barbs when it ends (4 posture).",
		pvp = "wall 2 s", tell = "roots crawl out before the wall", counter = "walk round it; Ember burns it fast" },
	{ key = "lark", name = "Lark, the Second Cut", tier = "heart", cooldown = 14, twin = true, needs = "spell", whiff = 3, n = { lasts = 1.5, share = 0.25, after = 0.35 }, p = { share = 0.1 },
		stir = "Within 1.5 s of a perfect parry, an after-image repeats your next move at 25%: sword, your next light; magic, your next spell (it pays no Ember and starts no cooldown).",
		wake = "The after-image can parry once (sword) or block one Mote (magic).", speak = "The after-image carries your graft.",
		pvp = "10%; violet flash tell", tell = "a violet flash beside the after-image", counter = "the after-image has a violet flash; step aside" },
}

----- Traits (6): the passives layer. A hand of 3, pick 1; about 3 points each (2 to 4), at most 10 slotted,
-- one per family. live = false: kept out of the pool (the odds page reads the live pool) until the game has what they act on: no sneaking foes to hear (Light Sleeper), no unarmed blows
-- (Hard Knuckles), no health regen (Second Wind, Barkhide), no burns (Scorch Habit), no Ember from flasks (Bottled Ember).
-- Additive keys (Rolls.ADD) add up; the rest multiply.
local FLASKS = DemoConfig.PLAYER.flasks -- Spare Flask: n + 1 flasks at n / (n + 1) each, same total healing
Rolls.TRAITS = {
	{ key = "deeplungs", name = "Deep Lungs", tier = "seed", family = "sustain", pts = 3, live = true, desc = "Ember comes back 6% faster", mods = { emberRegen = 1.06 } },
	{ key = "thickskin", name = "Thick Skin", tier = "seed", family = "body", pts = 3, live = true, desc = "4% more health", mods = { maxHealth = 1.04 } },
	{ key = "quickfeet", name = "Quick Feet", tier = "seed", family = "move", pts = 3, live = true, desc = "Rolls go 6% farther", mods = { dodgeDistance = 1.06 } },
	{ key = "steadygrip", name = "Steady Grip", tier = "seed", family = "guard", pts = 3, live = true, desc = "Blocked hits wound you 5% less", mods = { guardWound = 0.95 } },
	{ key = "spareflask", name = "Spare Flask", tier = "seed", family = "flask", pts = 2, live = true, desc = "+1 flask; each heals less, so total flask healing stays the same", mods = { flasks = 1, flaskHeal = FLASKS / (FLASKS + 1) } },
	{ key = "lightsleeper", name = "Light Sleeper", tier = "seed", family = "sense", pts = 2, live = false, desc = "Hear sneaking foes from farther", mods = { notice = 1.15 } },
	{ key = "longbreath", name = "Long Breath", tier = "seed", family = "sustain", pts = 3, live = true, desc = "5% more Ember", mods = { emberMax = 1.05 } },
	{ key = "hardknuckles", name = "Hard Knuckles", tier = "seed", family = "body", pts = 2, live = false, desc = "Unarmed hits 15% harder", mods = { unarmed = 1.15 } },
	{ key = "secondwind", name = "Second Wind", tier = "bud", family = "body", pts = 3, live = false, desc = "Below 30% health, regen x1.5 for 6 s. Once per 60 s", mods = { lowHealthRegen = 1.5 } },
	{ key = "coalhunger", name = "Coal Hunger", tier = "bud", family = "sustain", pts = 3, live = true, desc = "+10% Ember on hit, -5% Ember regen", mods = { emberOnHit = 1.1, emberRegen = 0.95 } },
	{ key = "emberfloor", name = "Ember Floor", tier = "bud", family = "sustain", pts = 3, live = true, desc = "Ember never drains below 5", mods = { emberFloor = 5 } },
	{ key = "softtread", name = "Soft Tread", tier = "bud", family = "move", pts = 2, live = true, desc = "Sneak 10% faster", mods = { sneakSpeed = 1.1 } },
	{ key = "ironwrists", name = "Iron Wrists", tier = "bud", family = "break", pts = 3, live = true, desc = "Twin: heavy hits (sword) or Weight spells (magic) deal 8% more posture", mods = { heavyPosture = 1.08 } },
	{ key = "allysheart", name = "Ally's Heart", tier = "bud", family = "team", pts = 3, live = true, desc = "Rally share 15% stronger", mods = { rallyShare = 1.15 } },
	{ key = "surefooting", name = "Sure Footing", tier = "bud", family = "move", pts = 4, live = true, desc = "+0.02 s of roll i-frames", mods = { iframes = 0.02 } },
	{ key = "backbiter", name = "Backbiter", tier = "thorn", family = "break", pts = 3, live = true, desc = "Hits from behind +12%. Guard 5% weaker", mods = { backstab = 1.12, guard = 0.95 } },
	{ key = "brittlefury", name = "Brittle Fury", tier = "thorn", family = "break", pts = 3, live = true, desc = "+8% posture damage. Blocked hits wound 5% more", mods = { postureDamage = 1.08, guardWound = 1.05 } },
	{ key = "scorchhabit", name = "Scorch Habit", tier = "thorn", family = "element", pts = 3, live = false, desc = "Burns last one tick longer. Thorn and spells cost 3% more", mods = { burnTicks = 1, emberCost = 1.03 } },
	{ key = "barkhide", name = "Barkhide", tier = "thorn", family = "guard", pts = 3, live = false, desc = "A hit on your guard costs the attacker 3 posture. Health regen 10% slower", mods = { thornhide = 3, hpRegen = 0.9 } },
	{ key = "bottledember", name = "Bottled Ember", tier = "thorn", family = "flask", pts = 3, live = false, desc = "Flasks give 25% more Ember, heal 10% less", mods = { flaskEmber = 1.25, flaskHeal = 0.9 } },
	{ key = "thriftythorn", name = "Thrifty Thorn", tier = "thorn", family = "thorn", pts = 3, live = true, desc = "Thorn power and grafts cost 6% less Ember. Thorn cooldowns 5% longer", mods = { thornCost = 0.94, thornCool = 1.05 } },
	{ key = "firstflame", name = "First Flame", tier = "bloom", family = "break", pts = 2, live = true, desc = "Your first hit each fight deals +12% posture", mods = { firstFlame = 1.12 } },
	{ key = "rootboundwill", name = "Rootbound Will", tier = "bloom", family = "guard", pts = 3, live = true, desc = "Stand still 0.5 s: guard 5% stronger. Rolls 6% shorter", mods = { stillGuard = 1.05, dodgeDistance = 0.94 } },
	{ key = "sapthief", name = "Sap Thief", tier = "bloom", family = "sustain", pts = 3, live = true, desc = "A perfect parry steals 4 Ember from the foe", mods = { parrySteal = 4 }, pvp = { parrySteal = 2 } },
	{ key = "mirrorthorn", name = "Mirror Thorn", tier = "bloom", family = "thorn", pts = 3, live = true, desc = "A perfect parry throws a small barb back, 4 damage", mods = { parryBarb = 4 }, pvp = { parryBarb = 2 } },
	{ key = "thornmemory", name = "Thorn Memory", tier = "heart", family = "rule", pts = 3, live = true, desc = "After a perfect parry, your next graft fires twice at 50% each (a root or slow graft splits its time, never doubles it)", mods = { graftTwice = 0.5 }, pvp = { graftTwice = 0.4 } },
	{ key = "emberdebt", name = "Ember Debt", tier = "heart", family = "rule", pts = 3, live = true, desc = "Cast down to -15 Ember. Debt drains 1 health a second until paid, never below 1 health", mods = { emberDebt = 15 } },
	{ key = "splitroot", name = "Split Root", tier = "heart", family = "rule", pts = 3, live = true, desc = "Your race thorn power has 2 charges. Its cooldown is 60% longer (sleeps on the magic path)", mods = { thornCharges = 2, thornCool = 1.6 } },
}
-- the PvP value of a key whose trait has one (the Mod_ attributes hold the PvE value; the hit reads this on a player)
Rolls.PVP_MODS = {}
for _, t in Rolls.TRAITS do
	for k, v in t.pvp or {} do
		Rolls.PVP_MODS[k] = v
	end
end
Rolls.HAND = 3
Rolls.TRAIT_CAP = 10 -- points slotted, all traits together
Rolls.TRAIT_SLOTS = { 0, 3, 6 } -- the Eye that opens slot 1, 2, 3 (a new slot comes with a free hand)
Rolls.ADD = { iframes = true, flasks = true, emberFloor = true, burnTicks = true, thornhide = true, parrySteal = true, parryBarb = true, emberDebt = true, thornCharges = true }

----- Key caps (6.4): race, Echo and traits multiply (or add), then clamp. Hard caps (blowCap, riposteCap,
-- strainCap, Lineage.PVP_CAP) win over every roll and live where they are.
Rolls.KEY_CAPS = {
	emberRegen = { 0.9, 1.12 }, emberMax = { 0.9, 1.12 }, emberOnHit = { 0.9, 1.12 },
	maxHealth = { 0.92, 1.06 },
	dodgeDistance = { 0.9, 1.1 },
	guardWound = { 0.9, 1.1 }, guard = { 0.9, 1.1 },
	postureDamage = { 0.9, 1.12 }, heavyPosture = { 0.9, 1.12 }, backstab = { 0.9, 1.12 },
	emberCost = { 0.92, 1.08 },
	iframes = { 0, 0.03 },
	flasks = { 0, 1 },
}

----- Bloodmarks (7.1): looks only, equal odds. No numbers, ever. No gold. -----
-- vine / thorn colours, the sprout spot (a Thorn.VARIANTS way), the vein glow, the Core eye glint, the Sword VI Heartflame tint
local function C(r, g, b)
	return Color3.fromRGB(r, g, b)
end
Rolls.MARKS = {
	{ key = "ashrose", name = "Ashrose", vine = C(70, 52, 50), thorn = C(200, 190, 186), sprout = "palm", glow = "steady", glint = C(255, 120, 110), flame = C(230, 80, 90) },
	{ key = "frostsloe", name = "Frostsloe", vine = C(40, 40, 56), thorn = C(180, 200, 230), sprout = "whip", glow = "flicker", glint = C(170, 210, 255), flame = C(140, 180, 255) },
	{ key = "slagbriar", name = "Slagbriar", vine = C(76, 74, 76), thorn = C(120, 110, 104), sprout = "blade", glow = "pulse", glint = C(255, 140, 60), flame = C(255, 110, 40) },
	{ key = "paleleaf", name = "Paleleaf", vine = C(170, 160, 140), thorn = C(230, 226, 214), sprout = "kick", glow = "ripple", glint = C(220, 240, 220), flame = C(210, 240, 210) },
	{ key = "emberthread", name = "Emberthread", vine = C(60, 36, 30), thorn = C(110, 60, 44), sprout = "whip", glow = "ripple", glint = C(255, 96, 40), flame = C(255, 90, 30) },
	{ key = "cinderbark", name = "Cinderbark", vine = C(40, 36, 36), thorn = C(90, 84, 84), sprout = "back", glow = "flicker", glint = C(255, 70, 50), flame = C(200, 60, 40) },
	{ key = "mossvein", name = "Mossvein", vine = C(54, 64, 40), thorn = C(110, 130, 80), sprout = "kick", glow = "steady", glint = C(150, 220, 110), flame = C(120, 200, 90) },
	{ key = "nightsap", name = "Nightsap", vine = C(30, 26, 40), thorn = C(70, 60, 90), sprout = "back", glow = "pulse", glint = C(160, 120, 230), flame = C(130, 90, 210) },
	{ key = "duskbramble", name = "Duskbramble", vine = C(66, 40, 56), thorn = C(140, 96, 120), sprout = "palm", glow = "ripple", glint = C(240, 130, 170), flame = C(220, 100, 150) },
	{ key = "bloodknot", name = "Bloodknot", vine = C(70, 20, 26), thorn = C(150, 40, 50), sprout = "whip", glow = "pulse", glint = C(255, 50, 60), flame = C(210, 30, 40) },
	{ key = "hollowglow", name = "Hollowglow", vine = C(44, 50, 54), thorn = C(120, 140, 150), sprout = "burst", glow = "steady", glint = C(140, 230, 230), flame = C(110, 210, 220) },
	{ key = "thistledown", name = "Thistledown", vine = C(110, 96, 110), thorn = C(210, 196, 220), sprout = "palm", glow = "flicker", glint = C(230, 200, 255), flame = C(200, 170, 240) },
	{ key = "coalheart", name = "Coalheart", vine = C(26, 24, 24), thorn = C(60, 56, 56), sprout = "burst", glow = "pulse", glint = C(255, 60, 30), flame = C(240, 70, 30) },
	{ key = "wrenwing", name = "Wrenwing", vine = C(100, 78, 60), thorn = C(160, 130, 100), sprout = "back", glow = "ripple", glint = C(255, 170, 130), flame = C(240, 150, 110) },
	{ key = "rustroot", name = "Rustroot", vine = C(96, 50, 34), thorn = C(150, 80, 50), sprout = "blade", glow = "steady", glint = C(255, 120, 80), flame = C(220, 100, 60) },
	{ key = "moonbark", name = "Moonbark", vine = C(150, 150, 160), thorn = C(210, 214, 226), sprout = "kick", glow = "flicker", glint = C(200, 210, 255), flame = C(180, 190, 250) },
}
for _, m in Rolls.MARKS do
	m.tier = "seed" -- (marks have no rarity: one tier so the maths treats every layer the same)
end

----- Grafts (8.3): chosen, not rolled. A small thorn rider on one host move; it never makes a new hit -----
-- hosts = the plan's hosts on both paths; GRAFT_HOSTS says which of them the game has today (the rest sleep until the
-- Ledger, P3, and spells, P5). n = the numbers ServerScriptService.Demo.Grafts plays, p = the ones that differ on a player
Rolls.GRAFTS = {
	{ key = "barb", name = "Barb", hosts = { "hit" }, effect = "a sting: 4% of host damage over 2 s", cost = { ember = 2 }, pvp = "same", n = { share = 0.04, ticks = 2 } },
	{ key = "snag", name = "Snag", hosts = { "finisher", "mote" }, effect = "foe 10% slower for 0.8 s", cost = { windup = 0.03 }, pvp = "0.5 s", n = { slow = 0.9, slowFor = 0.8 }, p = { slowFor = 0.5 } },
	{ key = "hook", name = "Hook", hosts = { "lastLink", "heavy", "bond", "ray" }, effect = "pull 1 stud toward you", cost = { reach = -0.5 }, pvp = "no pull through guard", n = { pull = 1 } },
	{ key = "sap", name = "Sap", hosts = { "lightChain", "mote" }, effect = "+2 Ember on hit", cost = { damage = 0.97 }, pvp = "+1", n = { ember = 2 }, p = { ember = 1 } },
	{ key = "bark", name = "Bark", hosts = { "guardLink", "bulwark" }, effect = "+5% guard for 0.5 s after", cost = { ember = 3 }, pvp = "same" },
	{ key = "bloom", name = "Bloom", hosts = { "finisher", "riposte", "brand", "ray" }, effect = "on posture break, heal 2%", cost = { windup = 0.03 }, pvp = "1%", n = { heal = 0.02 }, p = { heal = 0.01 } },
	{ key = "splinter", name = "Splinter", hosts = { "crescent", "chargedHeavy", "mote", "ray" }, effect = "a 30% shard splits off at 20 degrees (a charged heavy: posture only)", cost = { ember = 3 }, pvp = "same", n = { share = 0.3, angle = 20, reach = 12, width = 2 } },
	{ key = "rootgrip", name = "Rootgrip", hosts = { "guardLink", "riposte", "bond", "bulwark" }, effect = "root 0.3 s on hit", cost = { ember = 4, cooldown = 1 }, pvp = "0.15 s", n = { root = 0.3 }, p = { root = 0.15 } },
}
Rolls.GRAFT_SLOTS = { [2] = 1, [4] = 2, [6] = 3, [8] = 4 } -- by Thorn realm (Bloom II .. VIII)
Rolls.GRAFT_BUDGET = { [2] = 0.06, [4] = 0.08, [6] = 0.10 } -- share of the host's value (damage + posture), from that realm up
Rolls.GRAFT_PER_MOVE = 1
-- today's sword hosts, and the plan's hosts each one stands for. The order is the one slots are counted in
Rolls.GRAFT_HOSTS = {
	{ key = "light", name = "Light chain", as = { "hit", "lightChain" } },
	{ key = "finisher", name = "Finisher", as = { "hit", "finisher" } }, -- (the light chain's last link)
	{ key = "heavy", name = "Heavy", as = { "hit", "heavy", "chargedHeavy" } },
	{ key = "riposte", name = "Riposte", as = { "hit", "riposte" } },
	-- (P5, p5_spec 5.8) a spell host: open only on its path from its realm (Rolls.hostOpen)
	{ key = "mote", name = "Mote", path = "magic", from = 3, as = { "mote" } },
	{ key = "ray", name = "Ray", path = "magic", from = 4, as = { "ray" } },
}
-- may a graft sit on this host for this path and realm: a host with no path is everyone's
function Rolls.hostOpen(h, path, realm)
	return h.path == nil or (h.path == path and (realm or 0) >= h.from)
end
Rolls.GRAFT_REACTION = 0.4 -- a graft reaction is at most 40% of a full one
Rolls.CONTROL_GUARD = 3 -- seconds immune to rolled roots and roll stops after one (11.6b)

----- Odds (9.2): each row's base weight, by its tier. Excluded rows scale the rest up to 100% -----
Rolls.ODDS = {
	race = { seed = 0.18, bud = 0.14, thorn = 0.10, bloom = 0.06, heart = 0.04 },
	echo = { seed = 0.12, bud = 0.09, thorn = 0.07, bloom = 0.06, heart = 0.04 },
	trait = { seed = 0.05, bud = 0.04, thorn = 0.03, bloom = 0.025, heart = 0.04 / 3 },
	mark = { seed = 1 / 16 },
}
Rolls.ROUNDING_NOTE = "Probabilities are rounded; total of displayed individual probabilities may not equal 100%."

----- Pity (9.4): free, never sold, never reset in silence. by = the spin that is guaranteed that tier or better.
-- Counters count every spin of the layer, free and paid. A trait counter counts hands (the best card in it).
Rolls.PITY = {
	race = { { counter = "thorn", tier = "thorn", by = 10 }, { counter = "heart", tier = "heart", by = 50 } },
	echo = { { counter = "bloom", tier = "bloom", by = 20 }, { counter = "heart", tier = "heart", by = 50 } },
	trait = { { counter = "thorn", tier = "thorn", by = 8 }, { counter = "heart", tier = "heart", by = 40 } },
	mark = {},
}

----- Seeds (9.5, 9.6): one kind per layer, free or bought, kept apart; free spent first. Never expire -----
Rolls.SEEDS = { cap = 999, spend = { "free", "paid" } }
Rolls.FREE_SEEDS = {
	rebirth = { race = 3, echo = 2, trait = 2, mark = 1 }, -- a new life (first time, or after a wipe)
	eachEye = { trait = 1 }, -- each new Eye, I to VIII
	eye = { [3] = { race = 1 }, [5] = { echo = 1 }, [6] = { race = 1 } },
	wallFirstClear = 1, -- a Seed of your choice
	daily = { seeds = 1, minutes = 15, store = 3 }, -- of your choice
	weekly = { race = 1 }, -- the Ashen Tithe
}

----- Shards (9.7): every spin gives something. They buy direct picks, never a Seed -----
Rolls.SHARDS = {
	perSpin = 1, duplicate = 4, letGo = 2, unpickedCard = 1, cap = 99999,
	exchange = { seed = 60, bud = 60, thorn = 60, bloom = 60, heart = 60 }, -- a result of your choice (one price: a rare tier is rare to land, never dear to pick, so free play reaches each one)
	paidSeed = 10, -- a bought Seed banked while restricted converts to this many (9.10)
}

----- Seedbed (9.9; owner 2026-12-02: no free slots, bought ones are the only storage) -----
Rolls.SEEDBED = { max = { race = 6, echo = 6, trait = 10, mark = 10 } } -- where each layer's slots stop selling

----- Basin themes (9.8): the screen's colours, looks only (top, middle, bottom of the backdrop). No gold -----
Rolls.THEMES = {
	{ key = "winter", name = "Winter Basin", sky = { C(38, 52, 70), C(18, 24, 36), C(8, 10, 16) } },
	{ key = "ash", name = "Ash Chapel", sky = { C(62, 58, 56), C(28, 26, 26), C(10, 9, 10) } },
	{ key = "orchard", name = "Starlit Orchard", sky = { C(40, 28, 72), C(20, 16, 42), C(8, 7, 18) } },
}

----- Prices (9.8): draft. ServerScriptService.Demo.Shop sells them, behind the Demo attribute Monetise -----
-- product = the Developer Product id: the owner makes the product and fills it in here (0: it can't be bought yet).
-- Once an id is in, the price shown is Roblox's own for that player; robux is only the draft.
-- Never turn on a Developer Product's sale outside the game for the random ones: the odds would not be shown.
-- Not sold yet: the wardrobe pass, blade skins (9.8; nothing to sell) and Bloodmark colours by choice (a chosen result)
Rolls.PRICES = {
	random = {
		{ key = "race1", product = 0, layer = "race", seeds = 1, robux = 49 },
		{ key = "race5", product = 0, layer = "race", seeds = 5, robux = 219 },
		{ key = "echo1", product = 0, layer = "echo", seeds = 1, robux = 39 },
		{ key = "echo5", product = 0, layer = "echo", seeds = 5, robux = 179 },
		{ key = "trait3", product = 0, layer = "trait", seeds = 3, robux = 49 },
		{ key = "trait10", product = 0, layer = "trait", seeds = 10, robux = 149 },
		{ key = "mark3", product = 0, layer = "mark", seeds = 3, robux = 25 },
	},
	fixed = {
		{ key = "slotrace", product = 0, layer = "race", slots = 1, robux = 99 },
		{ key = "slotecho", product = 0, layer = "echo", slots = 1, robux = 99 },
		{ key = "slottrait", product = 0, layer = "trait", slots = 1, robux = 99 },
		{ key = "slotmark", product = 0, layer = "mark", slots = 1, robux = 99 },
		{ key = "themewinter", product = 0, theme = "winter", robux = 149 },
		{ key = "themeash", product = 0, theme = "ash", robux = 149 },
		{ key = "themeorchard", product = 0, theme = "orchard", robux = 149 },
	},
	dayCap = 20, -- paid spins a day (planted, and bought), all layers together
}

----- Lookups -----
Rolls.ROWS = { race = Rolls.RACES, echo = Rolls.ECHOES, trait = Rolls.TRAITS, mark = Rolls.MARKS }
Rolls.BY = {}
for layer, rows in Rolls.ROWS do
	local by = {}
	for _, row in rows do
		by[row.key] = row
	end
	Rolls.BY[layer] = by
end

Rolls.BY.theme = {}
for _, row in Rolls.THEMES do
	Rolls.BY.theme[row.key] = row
end

Rolls.BY.graft = {}
for _, row in Rolls.GRAFTS do
	Rolls.BY.graft[row.key] = row
end

local ON_ORDER = {}
for k in Rolls.ON do
	table.insert(ON_ORDER, k)
end
table.sort(ON_ORDER)

----- The maths (pure: same state in, same numbers out) -----
-- state = { wear = key worn (race, echo, mark), owned = { [traitKey] = true } (slotted; a stored one can still come, or a bought slot would raise the odds),
--           pity = { [counter] = n }, allTraits = true (the test bench: new-key traits too) }

-- what this player can land on: never what they wear, never a trait they slot, only live traits
local function pool(layer, state)
	local out = {}
	for _, row in Rolls.ROWS[layer] do
		if row.key ~= state.wear and not (state.owned and state.owned[row.key]) and not (state.drawn and state.drawn[row.key])
			and (row.live ~= false or state.allTraits) then
			table.insert(out, row)
		end
	end
	return out
end

local function has(rows, rank)
	for _, row in rows do
		if Rolls.TIER[row.tier] == rank then
			return true
		end
	end
	return false
end

-- the guarantee due on this spin: the strictest rule whose counter reaches its number. If that tier is empty
-- for this player it moves down one tier (9.3), once; if that is empty too the guarantee lapses for this spin
-- (lapsed: the page says so) and the spin uses the plain odds. Returns the tier rank the spin must land, or nil
local function guarantee(layer, state, rows)
	local need, counter = nil, nil
	if not state.noPity then
		for _, rule in Rolls.PITY[layer] do
			local t = Rolls.TIER[rule.tier]
			if ((state.pity and state.pity[rule.counter]) or 0) + 1 >= rule.by and t > (need or 0) then
				need, counter = t, rule.counter
			end
		end
	end
	local moved, lapsed = false, false
	if need and not has(rows, need) then
		need, moved = need - 1, true
		if not has(rows, need) then
			need, lapsed = nil, true
		end
	end
	return need, counter, moved, lapsed
end

-- this player's odds now: a list of { key, tier, p (, lustrous) } summing to 1 (the last row takes the
-- rounding), and what the guarantee did: { need = the tier rank this spin must land (nil: plain odds),
-- counter = the pity that fired, moved = it moved down a tier, lapsed = nothing left even one tier down }
-- On a guaranteed spin only that tier is left, at 100%, split evenly inside it (9.4).
function Rolls.oddsFor(layer, state)
	state = state or {}
	local rows = pool(layer, state)
	local need, counter, moved, lapsed = guarantee(layer, state, rows)
	local w = Rolls.ODDS[layer]
	local out, total = {}, 0
	for _, row in rows do
		if not need or Rolls.TIER[row.tier] == need then
			local p = if need then 1 else w[row.tier]
			if layer == "race" then
				table.insert(out, { key = row.key, tier = row.tier, lustrous = false, p = p * (1 - Rolls.LUSTROUS) })
				table.insert(out, { key = row.key, tier = row.tier, lustrous = true, p = p * Rolls.LUSTROUS })
			else
				table.insert(out, { key = row.key, tier = row.tier, p = p })
			end
			total += p
		end
	end
	local sum = 0
	for i, o in out do
		if i < #out then
			o.p /= total
			sum += o.p
		else
			o.p = 1 - sum
		end
	end
	return out, { need = need, counter = counter, moved = moved, lapsed = lapsed }
end

-- the pity after one spin (or one hand) that landed this tier: a counter resets only when its tier (or better)
-- lands (9.4). Otherwise it climbs and holds at "due" (by - 1): while that tier is empty for the player, every
-- spin carries the moved-down guarantee, and the vine says so.
function Rolls.pityStep(layer, pity, tier)
	local rank = Rolls.TIER[tier] or tier
	local out = table.clone(pity or {})
	for _, rule in Rolls.PITY[layer] do
		out[rule.counter] = if rank >= Rolls.TIER[rule.tier] then 0 else math.min((out[rule.counter] or 0) + 1, rule.by - 1)
	end
	return out
end

local function pick(odds, r)
	local acc = 0
	for _, o in odds do
		acc += o.p
		if r < acc then
			return o
		end
	end
	return odds[#odds] -- (nil when the pool is empty)
end

-- a trait card's state: no repeats in a hand, and only the first card carries the pity guarantee
local function card(state, drawn, later)
	return { wear = state.wear, owned = state.owned, pity = state.pity, allTraits = state.allTraits, drawn = drawn, noPity = later }
end

-- one spin, given its random number(s) in [0, 1): r is a number, or for a trait hand a list of three.
-- Returns { key, tier, lustrous } or, for traits, { hand = { keys }, tier = the best card's tier }; nil if nothing is left
function Rolls.roll(layer, state, r)
	state = state or {}
	if layer ~= "trait" then
		local o = pick((Rolls.oddsFor(layer, state)), r)
		return o and { key = o.key, tier = o.tier, lustrous = o.lustrous == true }
	end
	assert(type(r) == "table", "a trait hand takes a list of " .. Rolls.HAND .. " random numbers")
	local hand, best, drawn = {}, 0, {}
	for i = 1, Rolls.HAND do
		local o = pick((Rolls.oddsFor("trait", card(state, drawn, i > 1))), r[i])
		if not o then
			break
		end
		drawn[o.key] = true
		table.insert(hand, o.key)
		best = math.max(best, Rolls.TIER[o.tier])
	end
	return if #hand > 0 then { hand = hand, tier = Rolls.TIERS[best].key } else nil
end

-- each trait's chance to be in this player's hand (9.2: shown on the odds page), worked out exactly
function Rolls.handChance(state)
	state = state or {}
	local chance, drawn = {}, {}
	local function walk(n, p)
		for _, o in (Rolls.oddsFor("trait", card(state, drawn, n > 1))) do
			local q = p * o.p
			chance[o.key] = (chance[o.key] or 0) + q
			if n < Rolls.HAND then
				drawn[o.key] = true
				walk(n + 1, q)
				drawn[o.key] = nil
			end
		end
	end
	walk(1, 1)
	return chance
end

-- how many trait slots are open at this Eye
function Rolls.slotsAt(eye)
	local n = 0
	for _, e in Rolls.TRAIT_SLOTS do
		if (eye or 0) >= e then
			n += 1
		end
	end
	return n
end

-- can these traits be slotted together: no repeats, one per family, within the slots and the 10-point cap
function Rolls.legal(traitKeys, slots)
	if #traitKeys > (slots or #Rolls.TRAIT_SLOTS) then
		return false, "slots"
	end
	local seen, families, pts = {}, {}, 0
	for _, key in traitKeys do
		local t = Rolls.BY.trait[key]
		if not t or seen[key] then
			return false, "unknown or repeated"
		end
		if families[t.family] then
			return false, "two from the " .. t.family .. " family"
		end
		seen[key], families[t.family] = true, true
		pts += t.pts
	end
	if pts > Rolls.TRAIT_CAP then
		return false, "over " .. Rolls.TRAIT_CAP .. " points"
	end
	return true
end

----- Grafts: which, where, and what they cost the host move -----
-- does this graft go on this host of today's
function Rolls.graftFits(key, host)
	local row = Rolls.BY.graft[key]
	for _, h in Rolls.GRAFT_HOSTS do
		for _, as in if row and h.key == host then h.as else {} do
			if table.find(row.hosts, as) then
				return true
			end
		end
	end
	return false
end
-- the value of a by-realm table (GRAFT_SLOTS, GRAFT_BUDGET) at this realm; 0 before its first
function Rolls.graftAt(byRealm, realm)
	local best, v = 0, 0
	for r, x in byRealm do
		if (realm or 0) >= r and r > best then
			best, v = r, x
		end
	end
	return v
end
-- of the grafts a life wears ({ [host] = key }), the ones in open slots
function Rolls.graftsAwake(grafts, slots)
	local out, n = {}, 0
	for _, h in Rolls.GRAFT_HOSTS do
		if grafts[h.key] and n < slots then
			out[h.key] = grafts[h.key]
			n += 1
		end
	end
	return out
end
-- the graft at work on this player's host move (the server's Graft_<host> mirror), never inside a Wall
function Rolls.graftOn(player, host)
	-- (sword rework: a magician's sword earns no progress, so no sword-host graft rides it; the spell hosts still do)
	local swordHost = host == "light" or host == "finisher" or host == "heavy" or host == "riposte"
	return if player:GetAttribute("InTrial") or (swordHost and player:GetAttribute("Path") == "magic") then nil else Rolls.BY.graft[player:GetAttribute("Graft_" .. host)]
end
-- the host move with its graft's cost in it (windup, reach, damage). Client and server both swing this one
function Rolls.grafted(def, row)
	local cost = row and row.cost
	if not cost or not (cost.windup or cost.reach or cost.damage) then
		return def
	end
	local out = table.clone(def)
	out.windup = def.windup and def.windup + (cost.windup or 0)
	out.reach = def.reach and def.reach + (cost.reach or 0)
	out.damage = def.damage * (cost.damage or 1)
	return out
end

-- a build's Mod_ keys: race and traits multiply (or add, Rolls.ADD), then clamp to the key caps.
-- pvp = true takes a trait's PvP numbers where it has them
function Rolls.mods(raceKey, traitKeys, pvp)
	local out = {}
	local function apply(m)
		for k, v in m do
			out[k] = if Rolls.ADD[k] then (out[k] or 0) + v else (out[k] or 1) * v
		end
	end
	local race = Rolls.BY.race[raceKey]
	if race then
		apply(race.mods)
	end
	for _, key in traitKeys or {} do
		local t = Rolls.BY.trait[key]
		local m = t.mods
		if pvp and t.pvp then
			m = table.clone(t.mods)
			for k, v in t.pvp do
				m[k] = v
			end
		end
		apply(m)
	end
	for k, cap in Rolls.KEY_CAPS do
		if out[k] then
			out[k] = math.clamp(out[k], cap[1], cap[2])
		end
	end
	-- set-case keys: clamp plain x case, in a fixed order, so plain x the cases that stack stays inside the plain cap
	local run = {}
	for _, k in ON_ORDER do
		if out[k] then
			local base = Rolls.ON[k]
			local cap = Rolls.KEY_CAPS[base]
			local before = run[base] or out[base] or 1
			local after = math.clamp(before * out[k], cap[1], cap[2])
			out[k], run[base] = after / before, after
		end
	end
	return out
end

-- the sprout spot for a body: the Bloodmark's way when the race's thorn power can leave the body that way
-- (Thorn.VARIANTS, which the server already checks), else the race's own
function Rolls.sprout(raceKey, markKey)
	local race = Rolls.BY.race[raceKey]
	if not race then
		return nil
	end
	local ways = Thorn.VARIANTS[race.power]
	local mark = markKey and Rolls.BY.mark[markKey]
	if mark and ways and table.find(ways, mark.sprout) then
		return mark.sprout
	end
	return race.look.sprout
end

return Rolls
