--!strict
-- Thorn
-- The vine powers (Story Bible, Part 12): what each is, when the Stars wake it, what it costs in blood.
--   Offense and Support are slotted, four of each, on Z X C V; Tab swaps the four keys between the two
--   banks. Agility is never slotted: it lives on the movement keys and never costs blood.
--   Each origin's Nature colours every vine; the Fallen Noble's is Briar (white-and-crimson rose-thorn,
--   embers flicking off it), with three Signatures of its own.
-- (emb) Everything is unlocked: every power is known (origins are parked: DemoConfig.ORIGINS_ON), every growth
-- your Star reaches is on. A player's Nature is their own choice (the Nature attribute); an NPC's is its origin's.
-- Fields: star (the Star that wakes it), blood (cost), cooldown, windup (seconds before it lands),
-- shape (what the server does: Combat's THORN table), glass (the rood screen's pane), anim (the cast).

local Thorn = {}

-- the one vine colour set: every vine, thorn, vein and ember everywhere reads this (Round 2: one colour everywhere)
Thorn.PALETTE = {
	bark = Color3.fromRGB(52, 38, 34),
	vein = Color3.fromRGB(255, 84, 34),
	thorn = Color3.fromRGB(74, 54, 46), -- (the bark's own hue a shade up, not ivory: one vine colour)
	spark = Color3.fromRGB(255, 160, 90),
	bloom = Color3.fromRGB(196, 24, 40),
}

Thorn.KEYS = { "1", "2", "3", "4", "5", "Z", "X", "C", "V" } -- (the 9 slots' default keys, and their count: the live binds are Demo.Keybinds)
Thorn.BANKS = { "offense", "support" }
Thorn.BANK_NAME = { offense = "THORN", support = "BLOOM", weave = "WEAVE" } -- (weave: the magic path's bar, p5_spec 3.1; not a Thorn.BANKS bank)

-- Pass 8g: the way a power leaves the body (the Prototype lesson: the vine is part of you and goes through you
-- into the world). Chosen by the caster for each cast, never the same twice running, and told to every screen.
--   kick  down the leg and out of the sole into the ground     palm  down the arm and out of the hand
--   blade down the arm and the drawn sword, out of its point   whip  wound round the forearm, out of the fist
--   back  torn out between the shoulder blades                 burst out of the whole body
Thorn.VARIANTS = {
	thornlash = { "whip", "back", "blade" },
	rosewindcut = { "palm", "kick", "blade" },
	briarvolley = { "palm", "back" },
	spearroot = { "palm", "kick", "blade" },
	bramblesnare = { "palm", "kick", "blade" },
	barbedcoil = { "whip", "back" },
	rootquake = { "kick", "palm", "blade" },
	stranglerbind = { "whip", "back" },
	rosemine = { "palm", "kick" },
	thornnova = { "burst", "palm" },
	thornstorm = { "burst" },
	bloom = { "palm", "kick" },
	thornguard = { "palm", "kick", "blade" },
	heraldicward = { "palm", "kick", "blade" },
	rootward = { "kick", "palm", "blade" },
}

Thorn.ABILITIES = {
	----- Offense -----
	thornlash = {
		name = "Thornlash", kind = "offense", star = 0, shape = "lash", glass = "thornlash", anim = "CastLash",
		desc = "A barbed whip of thorn torn out of your sleeve. Three cracks in a chain; the third bites deepest.",
		blood = 5, cooldown = 0.32, chainCooldown = 1.6, windup = 0.12, chain = 3,
		damage = { 13, 13, 22 }, posture = { 8, 8, 18 }, reach = 14, arc = 75,
	},
	briarvolley = {
		name = "Briar Volley", kind = "offense", star = 0, shape = "volley", glass = "briarvolley", anim = "CastFan",
		desc = "A fan of thorns flung from the open hand, at range. Each one that lands bleeds a little.",
		blood = 16, cooldown = 6, windup = 0.18,
		damage = 9, posture = 6, count = 5, spread = 36, range = 70, speed = 150, radius = 1.6,
	},
	spearroot = {
		name = "Spearroot", kind = "offense", star = 1, shape = "spear", glass = "spearroot", anim = "CastSlam",
		desc = "A root bursts up under where you look, spear-first. Small foes are thrown into the air.",
		blood = 22, cooldown = 6, windup = 0.32,
		damage = 26, posture = 22, radius = 5, range = 42, launch = 46,
	},
	bramblesnare = {
		name = "Bramble Snare", kind = "offense", star = 2, shape = "snare", glass = "bramblesnare", anim = "CastSlam",
		desc = "A net of thorn springs up round where you look and holds everything in it, bleeding them slowly.",
		blood = 28, cooldown = 12, windup = 0.36,
		damage = 8, posture = 18, radius = 11, range = 38, hold = 2.6, bleed = { ticks = 4, damage = 4, every = 0.7 },
	},
	barbedcoil = {
		name = "Barbed Coil", kind = "offense", star = 3, shape = "coil", glass = "barbedcoil", anim = "CastPull",
		desc = "A hooked vine shot down your line of sight. It bites the first foe it meets and drags them to you.",
		blood = 16, cooldown = 7, windup = 0.14,
		damage = 12, posture = 14, range = 44, radius = 2.2, stun = 0.7,
	},
	rootquake = {
		name = "Rootquake", kind = "offense", star = 4, shape = "quake", glass = "rootquake", anim = "CastStomp",
		desc = "Slam the ground. A line of vines erupts ahead of you and throws everything on it back.",
		blood = 30, cooldown = 10, windup = 0.42,
		damage = 28, posture = 30, length = 36, width = 7, knockback = 18,
	},
	stranglerbind = {
		name = "Strangler Bind", kind = "offense", star = 5, shape = "strangle", glass = "stranglerbind", anim = "CastPull",
		desc = "Vines wrap one foe and squeeze. Even the big ones stagger.",
		blood = 26, cooldown = 14, windup = 0.24,
		damage = 7, ticks = 5, every = 0.55, posture = 60, range = 30, radius = 3, hold = 3,
	},
	rosemine = {
		name = "Rose-Bloom Mine", kind = "offense", star = 5, shape = "mine", glass = "rosemine", anim = "CastPlant",
		desc = "Plant a seed. When a foe steps near, it blooms into a rose of burning thorns.",
		blood = 20, cooldown = 8, windup = 0.22,
		damage = 40, posture = 26, radius = 9, trigger = 6, range = 20, lasts = 30, knockback = 14,
	},
	thornnova = {
		name = "Thorn Nova", kind = "offense", star = 6, shape = "nova", glass = "thornnova", anim = "CastNova",
		desc = "Everything the blood has, at once: a ring of thorns bursts out of you in every direction.",
		blood = 55, cooldown = 20, windup = 0.5,
		damage = 46, posture = 46, radius = 13, knockback = 22, -- (13, not 17: a ring that wide cleared a whole pack unanswered)
	},
	thornstorm = {
		name = "Thornstorm", kind = "offense", star = 7, shape = "storm", glass = "thornstorm", anim = "CastStorm",
		desc = "The ultimate: a vine tornado, channelled, that drags the field into its thorns.",
		blood = 80, cooldown = 40, windup = 0.6,
		damage = 10, posture = 8, radius = 14, pulses = 14, every = 0.36, pull = 6,
	},
	----- Support -----
	mend = {
		name = "Mend", kind = "support", star = 0, shape = "mend", glass = "mend", anim = "CastMend",
		desc = "Vines stitch your wounds shut, or a friend's. What it grows, it takes: it costs your blood.",
		blood = 24, cooldown = 6, windup = 0.4,
		heal = 0.3, over = 2, range = 22,
	},
	bloom = {
		name = "Bloom", kind = "support", star = 0, shape = "bloom", glass = "bloom", anim = "CastPlant",
		desc = "A field of white flowers opens round you for eight breaths. Everyone standing in it heals.",
		blood = 34, cooldown = 16, windup = 0.3,
		radius = 11, lasts = 8, heal = 0.03, every = 0.5,
	},
	thornguard = {
		name = "Thornguard", kind = "support", star = 1, shape = "guard", glass = "thornguard", anim = "CastWall",
		desc = "A wall of vine heaves up in front of you. Arrows and blows from that side stop in it.",
		blood = 20, cooldown = 10, windup = 0.28,
		width = 12, height = 8, lasts = 6,
	},
	rootward = {
		name = "Rootward", kind = "support", star = 2, shape = "ward", glass = "rootward", anim = "CastStomp",
		desc = "Roots take you and everyone near you by the ankles. Nothing knocks you down or drags you off.",
		blood = 18, cooldown = 15, windup = 0.3,
		radius = 15, lasts = 8,
	},
	lifegraft = {
		name = "Lifegraft", kind = "support", star = 3, shape = "graft", glass = "lifegraft", anim = "CastMend",
		desc = "Graft a vine into a fallen friend and pull them back up. It leaves a scar.",
		blood = 40, cooldown = 30, windup = 0.6,
		range = 10,
	},
	bloodtether = {
		name = "Blood Tether", kind = "support", star = 5, shape = "tether", glass = "bloodtether", anim = "CastPull",
		desc = "Link your blood with a friend's: while the vine holds, the thorn asks a third less of both of you.",
		blood = 10, cooldown = 20, windup = 0.2,
		range = 30, lasts = 30, share = 0.7,
	},
	greenmantle = {
		name = "Greenmantle", kind = "support", star = 6, shape = "mantle", glass = "greenmantle", anim = "CastMantle",
		desc = "A cloak of leaf and thorn closes over you. In foliage or shadow you're all but gone. It breaks when you strike.",
		blood = 30, cooldown = 25, windup = 0.3,
		lasts = 12,
	},
	----- Agility (never slotted, never paid for) -----
	grapple = { name = "Vine Grapple", kind = "agility", star = 0, key = "RMB on a Hook Point", desc = "Aim at a Hook Point: a vine snaps there and pulls you to it." },
	swing = { name = "Vine Swing", kind = "agility", star = 0, key = "Hold RMB after latching", desc = "Keep holding after you latch on to swing; let go to fling." },
	ledgesnatch = { name = "Ledge Snatch", kind = "agility", star = 0, key = "(by itself)", desc = "A vine catches the ledges you nearly miss." },
	rootdash = { name = "Rootdash", kind = "agility", star = 1, key = "Q in the air", desc = "A vine kicks off any surface for a quick dash, once in the air." },
	rooteddrop = { name = "Rooted Drop", kind = "agility", star = 3, key = "Ctrl in the air", desc = "Vines spear down to brake you, then slam the ground when you land." },
}

-- the origins' Natures and Signatures (only the Fallen Noble's are built so far)
Thorn.NATURE = {
	noble = {
		name = "Briar", desc = "White-and-crimson rose-thorn; embers flick off it. Precise and elegant: the lowest blood cost, the slowest charge. Its own blink, Petalstep, takes Q in the air (the other Natures dash there with Rootdash).",
		cost = 0.9, charge = 1.15, cool = 1, power = 1,
	},
	-- (pass 23) the other three origins' Natures: cost (blood), cool (how soon a power comes back), power (its weight)
	runaway = {
		name = "Blackthorn", desc = "Black wood, sloe-dark thorns, white blossom. Quick and hungry: every power comes back sooner, and lands a little lighter.",
		cost = 1, charge = 0.9, cool = 0.88, power = 0.95,
	},
	blade = {
		name = "Ironbriar", desc = "Grey wood like hammered iron, steel thorns, forge-orange veins. Heavy: every strike lands harder, and asks more blood.",
		cost = 1.08, charge = 1.05, cool = 1, power = 1.12,
	},
	upstart = {
		name = "Gilded Thorn", desc = "Ivory wood leafed in gold, gilt thorns. Cunning: a little cheaper and a little quicker than it has any right to be.",
		cost = 0.95, charge = 1, cool = 0.95, power = 1,
	},
}
for _, n in Thorn.NATURE do
	n.vine, n.thorn, n.bloom, n.petal = Thorn.PALETTE.bark, Thorn.PALETTE.thorn, Thorn.PALETTE.bloom, Thorn.PALETTE.bloom
end
Thorn.SIGNATURES = {
	rosewindcut = {
		name = "Rosewind Cut", kind = "offense", star = 1, origin = "noble", shape = "crescent", glass = "rosewindcut", anim = "CastCut",
		desc = "A crescent of thorn swept in an arc, shearing the ground. It finds the weak point: a staggered or broken foe takes half again as much.",
		blood = 14, cooldown = 6, windup = 0.18,
		damage = 24, posture = 20, reach = 17, arc = 120, weak = 1.5,
	},
	heraldicward = {
		name = "Heraldic Ward", kind = "support", star = 2, origin = "noble", shape = "sigil", glass = "heraldicward", anim = "CastWall",
		desc = "A thorn sigil burns into the ground round you. What's thrown at those inside is turned back; they heal.",
		blood = 28, cooldown = 18, windup = 0.34,
		radius = 10, lasts = 7, heal = 0.02, every = 0.5,
	},
	petalstep = { name = "Petalstep", kind = "agility", star = 1, origin = "noble", key = "Q in the air", desc = "A short blink in a burst of embers and splintered thorn (the Briar's Rootdash).", distance = 16 },
	-- (pass 23) the other origins' signatures: each drawn and dealt by a proven power's look (fx) and growths (growAs)
	chainbreaker = {
		name = "Chainbreaker", kind = "offense", star = 1, origin = "runaway", shape = "coil", glass = "barbedcoil", anim = "CastPull", fx = "barbedcoil", growAs = "spearroot",
		desc = "The chain they put on you, made of thorn: it snaps out down your line of sight, bites the first foe and drags it to your feet, staggered.",
		blood = 15, cooldown = 6, windup = 0.12,
		damage = 14, posture = 26, range = 42, radius = 2.2, stun = 0.9,
	},
	nightveil = {
		name = "Nightshade Veil", kind = "support", star = 2, origin = "runaway", shape = "mantle", glass = "greenmantle", anim = "CastMantle", fx = "greenmantle",
		desc = "Black leaves close over you: in shadow or foliage you're all but gone. It breaks when you strike.",
		blood = 22, cooldown = 22, windup = 0.25,
		lasts = 10,
	},
	edgevine = {
		name = "Edgevine", kind = "offense", star = 1, origin = "blade", shape = "crescent", glass = "rosewindcut", anim = "CastCut", fx = "rosewindcut", growAs = "rosewindcut",
		desc = "A blade of iron thorn drawn along your own sword's line: a heavy arc that splits guards. A staggered or broken foe takes a third again.",
		blood = 16, cooldown = 6, windup = 0.2,
		damage = 28, posture = 28, reach = 15, arc = 100, weak = 1.35,
	},
	anvilroot = {
		name = "Anvil Root", kind = "support", star = 2, origin = "blade", shape = "ward", glass = "rootward", anim = "CastStomp", fx = "rootward", growAs = "rootward",
		desc = "Strike the ground like an anvil: roots take you and everyone near by the ankles, and nothing knocks you down or drags you off.",
		blood = 16, cooldown = 14, windup = 0.28,
		radius = 13, lasts = 9,
	},
	gildedsnare = {
		name = "Gilded Snare", kind = "offense", star = 1, origin = "upstart", shape = "snare", glass = "bramblesnare", anim = "CastSlam", fx = "bramblesnare", growAs = "spearroot",
		desc = "A net of gilt thorn opens round where you look: everything in it is held, and bleeds while it struggles.",
		blood = 24, cooldown = 11, windup = 0.32,
		damage = 9, posture = 20, radius = 10, range = 40, hold = 3, bleed = { ticks = 4, damage = 4, every = 0.7 },
	},
	borrowedblood = {
		name = "Borrowed Blood", kind = "support", star = 2, origin = "upstart", shape = "tether", glass = "bloodtether", anim = "CastPull", fx = "bloodtether",
		desc = "Tie your blood to a friend's with a gilt thread: while it holds, the thorn asks a third less of both of you.",
		blood = 8, cooldown = 18, windup = 0.2,
		range = 30, lasts = 30, share = 0.65,
	},
}
for id, def in Thorn.SIGNATURES do
	Thorn.ABILITIES[id] = def
	if def.fx and not Thorn.VARIANTS[id] then
		Thorn.VARIANTS[id] = Thorn.VARIANTS[def.fx] -- (it leaves the body the way its look does)
	end
end

Thorn.ORDER = {
	offense = { "thornlash", "briarvolley", "rosewindcut", "chainbreaker", "edgevine", "gildedsnare", "spearroot", "bramblesnare", "barbedcoil", "rootquake", "stranglerbind", "rosemine", "thornnova", "thornstorm" },
	support = { "mend", "bloom", "thornguard", "heraldicward", "nightveil", "anvilroot", "borrowedblood", "rootward", "lifegraft", "bloodtether", "greenmantle" },
	agility = { "grapple", "swing", "ledgesnatch", "rootdash", "petalstep", "rooteddrop" },
}

----- Pass 11d: the powers transform -----
-- You don't wake new powers as you climb. Each bank is four, yours from the start (SET); every Wall broken (a new
-- Star) TRANSFORMS them: the vine itself changes (FORMS: its wood, its veins, its thorns, the strands braided into
-- it, what bursts where it lands), every number grows, and each of the four grows into what the old higher powers
-- did (GROWTH: the lash hooks, then binds, then wrings into a storm; the spearroot springs a snare, then a quake,
-- then a nova). The old higher powers live on only as these forms.
Thorn.SET = {
	noble = { offense = { "thornlash", "briarvolley", "spearroot", "rosewindcut" }, support = { "mend", "bloom", "thornguard", "heraldicward" } },
	runaway = { offense = { "thornlash", "briarvolley", "spearroot", "chainbreaker" }, support = { "mend", "bloom", "thornguard", "nightveil" } },
	blade = { offense = { "thornlash", "briarvolley", "spearroot", "edgevine" }, support = { "mend", "bloom", "thornguard", "anvilroot" } },
	upstart = { offense = { "thornlash", "briarvolley", "spearroot", "gildedsnare" }, support = { "mend", "bloom", "thornguard", "borrowedblood" } },
	default = { offense = { "thornlash", "briarvolley", "spearroot", "bramblesnare" }, support = { "mend", "bloom", "thornguard", "rootward" } },
}

-- A form, by Star. power: damage, posture and healing; reach: every range and radius; extra: strands (more cracks
-- to the lash, more thorns to the volley, a wider cut). Traits, from the Star they first come in:
--   barbs (2)  hooked thorns: every blow bleeds          embers (4)  the veins burn: what they cut, burns
--   binds (5)  the last blow of a cast holds the foe     blooms (6)  a rose of fire bursts on the last blow
--   hallow (7) the last blow drags them in, and the vine drinks for you      crown (8) the Rootfather's: all of it
-- look (drawn by DemoClient.ThornFx; colour is always PALETTE): thick (the stems), thorns (their size), twin (a second strand braided round), leaves, flourish (what bursts where it lands).
Thorn.FORMS = {
	[0] = { name = "The Seed", line = "Green shoots. They answer you, barely.", power = 1, reach = 1, extra = 0,
		look = { thick = 0.82, thorns = 0.7, leaves = true, flourish = "sprig" } },
	[1] = { name = "Sprout", line = "The first true vine: it holds its shape, and its leaves.", power = 1.1, reach = 1.06, extra = 0,
		look = { thick = 0.92, thorns = 0.85, leaves = true, flourish = "sprig" } },
	[2] = { name = "Briar", line = "Hooked thorns: every blow they land bleeds.", power = 1.22, reach = 1.12, extra = 0, barbs = true,
		look = { thick = 1, thorns = 1.25, flourish = "shards" } },
	[3] = { name = "Bramble", line = "A second strand braids in: more thorns, more reach, and the vines hook.", power = 1.36, reach = 1.18, extra = 1, barbs = true,
		look = { thick = 1.1, thorns = 1.45, twin = true, flourish = "shards" } },
	[4] = { name = "Thicket", line = "Ember veins: what the vines cut, burns.", power = 1.52, reach = 1.25, extra = 1, barbs = true, embers = true,
		look = { thick = 1.18, thorns = 1.55, twin = true, flourish = "embers" } },
	[5] = { name = "Grove", line = "Black wood and molten veins: the last blow binds.", power = 1.7, reach = 1.32, extra = 2, barbs = true, embers = true, binds = true,
		look = { thick = 1.26, thorns = 1.7, twin = true, flourish = "buds" } },
	[6] = { name = "Canopy", line = "Roses of fire open where the last blow lands.", power = 1.9, reach = 1.4, extra = 2, barbs = true, embers = true, binds = true, blooms = true,
		look = { thick = 1.32, thorns = 1.8, twin = true, flourish = "roses" } },
	[7] = { name = "Hallow", line = "White-gold: the vines drag them in and drink for you.", power = 2.15, reach = 1.5, extra = 3, barbs = true, embers = true, binds = true, blooms = true, hallow = true,
		look = { thick = 1.38, thorns = 1.9, twin = true, flourish = "hallow" } },
	[8] = { name = "Rootfather's Crown", line = "Black iron and gold. Everything the thorn has ever been, at once.", power = 2.5, reach = 1.62, extra = 4, barbs = true, embers = true, binds = true, blooms = true, hallow = true, crown = true,
		look = { thick = 1.5, thorns = 2.1, twin = true, flourish = "crown" } },
}
for i, f in Thorn.FORMS do
	f.index = i
end
function Thorn.form(star: number?)
	return Thorn.FORMS[math.clamp(math.floor(star or 0), 0, 8)]
end

-- What each of the four grows into, at the Star given (drawn and dealt with the cast, as one power)
Thorn.GROWTH = {
	thornlash = {
		{ star = 3, key = "hook", text = "The last crack hooks the foe and drags it to you." },
		{ star = 5, key = "bind", text = "The last crack wraps the foe and squeezes." },
		{ star = 7, key = "storm", text = "The last crack wrings into a storm of thorn round you." },
	},
	briarvolley = {
		{ star = 5, key = "root", text = "Every thorn that lands roots the foe where it stands." },
		{ star = 6, key = "roses", text = "A rose of fire bursts where each thorn lands." },
		{ star = 7, key = "twice", text = "A second volley follows the first." },
	},
	spearroot = {
		{ star = 2, key = "snare", text = "A net of thorn springs up round the spear." },
		{ star = 4, key = "quake", text = "The ground erupts in a line all the way to it." },
		{ star = 6, key = "nova", text = "It bursts as a nova of thorn where it rises." },
	},
	rosewindcut = {
		{ star = 3, key = "back", text = "A second crescent sweeps back the other way." },
		{ star = 5, key = "furrow", text = "The ground it shears burns, and everything in it bleeds." },
		{ star = 7, key = "circle", text = "The cut goes all the way round you." },
	},
	bramblesnare = {
		{ star = 4, key = "quake", text = "The ground erupts in a line all the way to it." },
	},
	mend = {
		{ star = 3, key = "graft", text = "It lifts a fallen friend back to their feet." },
		{ star = 5, key = "wide", text = "It mends everyone near the one you chose." },
	},
	bloom = {
		{ star = 4, key = "ward", text = "Everyone in it is rooted: nothing knocks them down." },
		{ star = 6, key = "tether", text = "Everyone in it shares the thorn's cost: it asks a third less." },
	},
	thornguard = {
		{ star = 2, key = "ward", text = "Roots take you and your friends by the ankles behind it." },
		{ star = 6, key = "mantle", text = "A cloak of leaf and thorn closes over you behind it." },
	},
	heraldicward = {
		{ star = 6, key = "ward", text = "Everyone inside is rooted as well as warded." },
	},
	rootward = {
		{ star = 4, key = "wide", text = "It reaches everyone who can see you." },
	},
	-- (pass 23) the new signatures' growths
	chainbreaker = {
		{ star = 3, key = "snare", text = "A net of thorn springs up where it bites." },
		{ star = 6, key = "nova", text = "It bursts as a nova of thorn where it bites." },
	},
	edgevine = {
		{ star = 3, key = "back", text = "A second arc sweeps back, past any player the first met." },
		{ star = 5, key = "furrow", text = "The ground it splits burns, and everything in it bleeds." },
		{ star = 7, key = "circle", text = "The arc goes all the way round you." },
	},
	anvilroot = {
		{ star = 4, key = "wide", text = "It reaches everyone who can see you." },
	},
	gildedsnare = {
		{ star = 4, key = "quake", text = "The ground erupts in a line all the way to it." },
		{ star = 6, key = "nova", text = "It bursts as a nova of gilt thorn where it closes." },
	},
}
-- every growth the Star has reached is on. curve "player" (race_lineage_plan 4.1): a player's power grows to realm IV
-- only; the later steps are the Rootfather's Line's
function Thorn.grown(id: string, star: number?, curve: any): { [string]: boolean }
	local out = {}
	local reached = if curve == "player" then math.min(star or 0, 4) else (star or 0)
	for _, g in Thorn.GROWTH[id] or {} do
		if reached >= g.star then
			out[g.key] = true
		end
	end
	return out
end

-- a power's numbers in a form (a copy; Star 0 is the power as written). curve nil: FORMS as written (the Rootfather's
-- Line, x2.5); curve "player" (race_lineage_plan 8.2): power x1.0 to x1.4, reach x1.0 to x1.25, no extra strands
local REACHES = { "reach", "range", "radius", "length", "width", "height", "trigger" }
function Thorn.curved(star: number?, curve: any)
	local f = Thorn.form(star)
	if curve == "player" then
		f = table.clone(f)
		f.power = 1 + (f.power - 1) * 0.4 / 1.5
		f.reach = 1 + (f.reach - 1) * 0.25 / 0.62
		f.extra = 0
	end
	return f
end
function Thorn.formed(def, star: number?, curve: any)
	local f = Thorn.curved(star, curve)
	if not def or f.index == 0 or (def.kind ~= "offense" and def.kind ~= "support") then
		return def
	end
	local d = table.clone(def)
	local function mul(v, k)
		if type(v) == "table" then
			local t = {}
			for i, x in v do
				t[i] = x * k
			end
			return t
		end
		return if type(v) == "number" then v * k else v
	end
	d.damage = mul(def.damage, f.power)
	d.posture = mul(def.posture, f.power)
	if def.heal then
		d.heal = def.heal * (1 + (f.power - 1) * 0.6)
	end
	for _, key in REACHES do
		if type(def[key]) == "number" then
			d[key] = def[key] * f.reach
		end
	end
	if def.lasts then
		d.lasts = def.lasts * (1 + (f.power - 1) * 0.4)
	end
	if def.count then
		d.count = def.count + f.extra * 2
	end
	if def.chain then
		d.chain = def.chain + math.min(f.extra, 2)
	end
	if def.arc and def.shape == "crescent" then
		d.arc = math.min(def.arc + f.extra * 15, 175)
	end
	d.form = f.index
	return d
end
-- one entry of a damage or posture table, past its end the last (a longer chain keeps its last crack's weight)
function Thorn.nth(v, i: number): number
	if type(v) == "table" then
		return v[math.clamp(i, 1, #v)]
	end
	return v
end

-- is this power yours, in a body of this origin and race? Called as known(id, origin, race) or known(id, star,
-- origin, race); star is ignored (a race power is usable from realm 0). race nil: the whole kit (the Rootfather's
-- Line; NPCs). A race (race_lineage_plan 4.1) knows its one power (Rolls.RACES) and the free agility only.
-- (with origins on, a signature is also its origin's alone)
local FREE_AGILITY = { grapple = true, swing = true, ledgesnatch = true, petalstep = true } -- (8.1: Rootdash and Rooted Drop are the Line's)
-- the Wall kit (progression_plan 5.1): inside a Wall everyone, the Line too, has this one power and this agility. WALL
-- stands where a race key would (Line.gate, Thorn.raceOf); no Art is known to it (DemoConfig.knownArts)
Thorn.WALL, Thorn.WALL_POWER = "wall", "thornlash"
local WALL_AGILITY = { grapple = true, swing = true, ledgesnatch = true }
-- in there it bites no further than a blade: from 14 studs a sprinter could whip a Wall's foes to death unhurt
local WALL_ROW = table.clone(Thorn.ABILITIES[Thorn.WALL_POWER])
WALL_ROW.reach = 8
-- a power's row for this player (both sides' casts, and the drawing)
function Thorn.rowOf(player: Instance?, id: any): any
	return if id == Thorn.WALL_POWER and player and player:GetAttribute("InTrial") then WALL_ROW else Thorn.ABILITIES[id]
end
-- shortcut: Petalstep is open to every race; plan 8.1 gives it to Briar Nature only, gate it when Nature reaches known
function Thorn.known(id: string, star: any, origin: any, race: any): boolean
	if type(star) ~= "number" then
		origin, race = star, origin
	end
	local def = Thorn.ABILITIES[id]
	local open = not require(script.Parent.DemoConfig).ORIGINS_ON
	if not (def ~= nil and def.kind ~= "world" and id ~= "rootspring" and (open or def.origin == nil or def.origin == origin)) then
		return false
	end
	if race == nil then
		return true
	elseif race == Thorn.WALL then
		return id == Thorn.WALL_POWER or WALL_AGILITY[id] == true
	end
	local own = (require(script.Parent.Rolls) :: any).BY.race[race]
	return (own ~= nil and own.power == id) or (def.kind == "agility" and FREE_AGILITY[id] == true)
end

-- (the client's view, from the server's mirrors) the race whose kit a player's body carries, nil for the Rootfather's
-- Line (all of it); and the thorn curve that goes with it. The server gates from the save (Line.gate), not these
function Thorn.raceOf(player: Instance): string?
	if player:GetAttribute("InTrial") then
		return Thorn.WALL
	elseif player:GetAttribute("Line") then
		return nil
	end
	local r = player:GetAttribute("Race")
	return if type(r) == "string" and r ~= "" then r else "ashgraft"
end
function Thorn.curveOf(player: Instance?): string?
	return if player and player:IsA("Player") and (player:GetAttribute("InTrial") or not player:GetAttribute("Line")) then "player" else nil
end

-- the Nature a body's thorn wears (Thorn.NATURE key): the player's choice (Nature), else an NPC's origin's, else the Briar
function Thorn.natureKey(character: Instance?, player: Instance?): string
	local key = (character and character:GetAttribute("Nature")) or (player and player:GetAttribute("Nature"))
		or (character and character:GetAttribute("Origin")) or (player and player:GetAttribute("Origin"))
	return if type(key) == "string" and Thorn.NATURE[key] then key else "noble"
end

-- that Nature's numbers (cost, cool, power); inside a Wall they sleep, only its look stays
local PLAIN = { cost = 1, charge = 1, cool = 1, power = 1 }
function Thorn.natureOf(character: Instance?, player: Instance?): any
	return if player and player:GetAttribute("InTrial") then PLAIN else Thorn.NATURE[Thorn.natureKey(character, player)]
end

-- every slottable power of a bank that's yours, in order
function Thorn.knownIn(bank: string, star: number, origin: string?, race: string?): { string }
	local out = {}
	for _, id in Thorn.ORDER[bank] or {} do
		if Thorn.known(id, star, origin, race) then
			table.insert(out, id)
		end
	end
	return out
end

-- the attribute a slot lives in on the player: Thorn_O1..O4, Thorn_S1..S4
function Thorn.slotAttr(bank: string, k: number): string
	return `Thorn_{if bank == "support" then "S" else "O"}{k}`
end
-- (owner 12-08) are the Thorn and Bloom banks this player's? Not on the magic path: there the thorn merges into the Weave.
-- The Rootfather's Line keeps them (the only sword-mage), the unchosen keep them till they choose, and inside a Wall its
-- kit is everyone's. Read from the server's mirrors (Path, Line, InTrial), which clients can't write
function Thorn.banksOpen(player: Instance): boolean
	return player:GetAttribute("Path") ~= "magic" or player:GetAttribute("Line") == true or player:GetAttribute("InTrial") ~= nil
end

-- what a cast costs this player now: its blood, by the Nature's cost, the Mod_emberCost on them and a Blood
-- Tether's share (the server charges this; the rood screen shows it)
function Thorn.cost(player: Player, def): number
	local Lineage = require(script.Parent.DemoConfig).LINE
	local character = player.Character
	local nature = Thorn.natureOf(character, player)
	local share = if (player:GetAttribute("TetherUntil") or 0) > workspace:GetServerTimeNow() then 0.7 else 1
	return def.blood * (if nature then nature.cost else 1) * Lineage.mod(player, "emberCost") * Lineage.mod(player, "thornCost") * share
end

-- how long a power rests on this player, and how much of it a second charge lets them skip (Split Root). A power's
-- ready time is when every charge is back
function Thorn.rest(player: Player, cooldown: number): (number, number)
	local Lineage = require(script.Parent.DemoConfig).LINE
	local rest = cooldown * Lineage.mod(player, "thornCool")
	return rest, rest * (math.max(1, Lineage.mod(player, "thornCharges")) - 1)
end

return Thorn
