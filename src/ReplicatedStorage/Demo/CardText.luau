--!strict
-- CardText
-- The words a technique card needs that the power tables don't carry: the Type line (from a power's shape) and
-- the Counter line (every card says how to beat it: progression_plan 2.9). Read by DemoClient.Card.
-- Add a COUNTER line here whenever a power or art is added to Thorn or DemoConfig.ARTS.

local CardText = {}

-- shape -> "Form · Kind" (Thorn.ABILITIES and DemoConfig.ARTS shapes)
CardText.TYPE = {
	-- thorn
	lash = "Lash · Chain", volley = "Volley · Range", spear = "Root · Burst", snare = "Snare · Field",
	coil = "Hook · Pull", quake = "Quake · Line", strangle = "Bind · Hold", mine = "Seed · Trap",
	nova = "Nova · Ring", storm = "Storm · Channel", mend = "Mend · Heal", bloom = "Field · Heal",
	guard = "Wall · Guard", ward = "Ward · Field", graft = "Graft · Revive", tether = "Tether · Link",
	mantle = "Mantle · Veil", crescent = "Cut · Arc", sigil = "Sigil · Field",
	-- arts
	wave = "Cut · Wave", ring = "Field · Ring", grab = "Guard · Grab", buff = "Guard · Edge", dash = "Step · Charge", cone = "Cut · Cone",
	-- agility (no shape)
	agility = "Step · Move",
}

-- id -> one short line: how to beat it
CardText.COUNTER = {
	-- offense
	thornlash = "Step out of reach before the third crack.",
	briarvolley = "Strafe sideways. The fan opens gaps at range.",
	spearroot = "Keep moving. It rises where they look.",
	bramblesnare = "Leave the circle before the net closes.",
	barbedcoil = "Break line of sight, or put a body between.",
	rootquake = "Step off the line. It only runs ahead.",
	stranglerbind = "Stay out of its range, or behind cover.",
	rosemine = "Watch for the seed. Don't step near it.",
	thornnova = "Back off when they plant their feet.",
	thornstorm = "Run outward early. The pull is slow.",
	rosewindcut = "Stay steady. A staggered foe takes half again.",
	chainbreaker = "Break line of sight before it bites.",
	edgevine = "Don't guard it. Step back out of the arc.",
	gildedsnare = "Leave the gilt circle before it closes.",
	-- support
	mend = "Press the healer. Every mend costs blood.",
	bloom = "Drive them out of the flowers.",
	thornguard = "Go round the wall. It guards one side.",
	rootward = "Pushes fail. Trade plain blows instead.",
	lifegraft = "Stand over the fallen. The graft is slow.",
	bloodtether = "Split the pair apart.",
	greenmantle = "Search the shade. It breaks when they strike.",
	heraldicward = "Don't throw into the sigil. Step in and cut.",
	nightveil = "Search the shadows. It breaks when they strike.",
	anvilroot = "Pushes fail. Trade plain blows instead.",
	borrowedblood = "Split the pair apart.",
	-- agility
	grapple = "Wait at the Hook Point they aim for.",
	swing = "Strike as they let go. The fling flies straight.",
	ledgesnatch = "Hit them while they climb.",
	rootdash = "One dash per jump. Bait it, then strike.",
	petalstep = "Watch where the embers land. It is short.",
	rooteddrop = "Step back from where they will land.",
	-- arts
	gildedcrescent = "Step sideways. It runs straight ahead.",
	warcry = "Hold your swing. If it moves no one, they are open.",
	chainlash = "Back out of reach. Don't hold guard.",
	drowningroot = "Keep your distance from the nearest grab.",
	oathbrand = "Give ground for eight breaths. Don't trade.",
	shadowslip = "Sidestep the charge.",
	gildedlash = "Stay out of the cone in front of them.",
	bannerbloom = "Keep your distance while the banner flies.",
	lanternflare = "Back off. It only reaches close.",
	-- sword techniques (pc_p3_spec 3.1)
	tempered = "It always comes last in the chain. Roll it or parry it.",
	breath = "Wait a moment before you answer a parry.",
	kindled = "Do not hold guard against a heavy. Parry or roll.",
	flare = "Parry it, block it, roll it or step aside.",
	barbs = "Roll their heavies. Step off a glowing line.",
	-- grafts (Rolls.GRAFTS; the red barb flashes just before, and a graft never fires into a guard, Bloom aside)
	graft_barb = "Guard the blow that flashes red. A guarded blow never stings.",
	graft_snag = "Guard the finisher that flashes red, and the slow never lands.",
	graft_hook = "Guard the flashed blow. No pull goes through a guard.",
	graft_sap = "Guard their lights. It feeds only on hits.",
	graft_bark = "Strike after their guard drops, not into it.",
	graft_bloom = "Keep your guard and posture whole. It heals only on a break.",
	graft_splinter = "Step off the line beside the charged blow.",
	graft_rootgrip = "Do not get parried: the riposte roots you.",
	-- the Form Ledger's links (SwordPath.LINKS)
	link_cut = "Count the cuts. Answer the one that ends the chain.",
	link_finish = "Parry the third light.",
	link_step = "Turn with them. It cuts from the side.",
	link_check = "Roll it. It shoves hard but cuts little.",
	link_heavy = "Roll a heavy. Do not hold guard against it.",
	link_guard = "Do not swing into the parry. Feint, then cut.",
	-- the Walls' tells (DemoClient.Walls ROOMS)
	["thorn.t1"] = "The ground glows red where the ring will lash. Step off it.",
	["thorn.t2"] = "Hold the gap. Block or parry; never stand outside it.",
	["sword.t3"] = "Parry the smith's blows. Breathe on the bellows' pulse.",
	["sword.t4"] = "Your own chain opens it. At half, go to the glowing pane.",
	["magic.t3"] = "Land a spell on a foe as each bell rings. End on a Sear: Dawnlance, or a Sun Mote on an Ember mark.",
	["magic.t4"] = "Your four slots, in order. At half, hit the pane that glows.",
}

-- id -> the keyboard key a card names (PC only). Thorn slots use Thorn.KEYS, an agility power its own `key`, an Art "6" (defaults: DemoClient.Card shows the live binds for thorn slots)
CardText.KEY = {
	tempered = "A or D or W, held on the 3rd LMB", breath = "B", kindled = "F", flare = "Hold F", barbs = "F into a guard",
	link_cut = "LMB", link_finish = "3rd LMB", link_step = "A or D + 3rd LMB", link_check = "W + 3rd LMB", link_heavy = "F", link_guard = "RMB on the blow",
	host_light = "LMB", host_finisher = "3rd LMB", host_heavy = "F", host_riposte = "LMB after a parry",
	echo = "7", art = "6", path = "Hold E at the altar",
	weave = "Tab Weave, 1-5 Z X C V cast", host_mote = "A Mote spell", host_ray = "A Ray spell",
	["magic.t3"] = "Slot keys: strike a foe as the bell rings", ["magic.t4"] = "Slot keys cast, LMB strike",
	["thorn.t1"] = "Q roll, Space jump", ["thorn.t2"] = "RMB guard and parry", ["sword.t3"] = "RMB parry, B breathe", ["sword.t4"] = "RMB parry, LMB at the glowing pane",
}

-- id -> the PvP clamp line (progression_plan 6.4), when a card is clamped in PvP. The sword techniques' lines are
-- built from SwordPath.N by Card.fromTech, so their numbers live in one place
CardText.PVP = {}

-- card id -> the subject a Rolls row's bare PvP value needs ("0.25 s" says nothing alone): Card shows "lead value"
CardText.PVP_LEAD = {
	echo_hask = "Block / parry gives", echo_vey = "Bounce", echo_corvin = "Snag", echo_garrick = "Root", echo_maud = "Hook", echo_lark = "After-image",
	graft_snag = "Slow", graft_sap = "Ember on hit", graft_bloom = "Heal", graft_rootgrip = "Root",
}

-- the sword path's techniques (pc_p3_spec 3.1): the card's name, effect and the Eye it comes with (numbers: Card.fromTech)
CardText.TECH = {
	tempered = { name = "Tempered", tier = 2, effect = "Finish a chain three ways. Hold nothing: your finisher. Hold a side: a step-cut. Hold forward: a shoulder check." },
	breath = { name = "Ember Breath", tier = 2, effect = "Press B on the beat after a parry or a roll. Your guard eases and your next cut comes sooner." },
	kindled = { name = "Kindled Blade", tier = 3, effect = "Heavy blows strain a raised guard more. Ripostes hurt foes more." },
	flare = { name = "Flare Edge", tier = 4, effect = "A heavy held long throws a short crescent. Your reach grows by a stud." },
	barbs = { name = "Barbs", tier = 3, effect = "With a graft on, a heavy met on a guard marks that foe. Near a marked foe your graft flashes earlier. From Eye IV your crescent leaves a line of barbs." },
}

-- the lantern's live spells (p5_spec 5.1): what each does (numbers and PvP: Card.fromSpell, from Weave's rows)
CardText.SPELL = {
	ember_mote = "A coal flies straight at where you aim. It marks Ember.",
	sun_mote = "A quick glint. A foe looking at it is dazzled for a moment. It marks Sun.",
	cinder_slug = "A slow, heavy coal that strains a guard hard. It marks Ember. Best on a foe that stands or guards: a moving player sidesteps it.",
	glintstep = "Blink up to 12 studs toward your aim. It shares the roll's rest. No guard or cast for a moment after.",
	kiln_needle = "An instant line of heat at long range. It marks Ember.",
	halo_shackle = "A ring of light holds a foe in place. It can still swing and guard.",
	dawnlance = "An instant lance of dawn. It always sears, then marks Sun.",
}
-- the same, while a spell is Unsteady and not Studied: no root, form or weight named (p5_spec 3.2: not the answer sheet)
CardText.SPELL_HIDDEN = {
	ember_mote = "Strikes where you aim.",
	sun_mote = "Strikes fast. A foe looking at it is dazzled for a moment.",
	cinder_slug = "Strikes slowly and strains a guard hard. Best on a foe that stands or guards.",
	glintstep = "Moves you up to 12 studs toward your aim. It shares the roll's rest. No guard or cast for a moment after.",
	kiln_needle = "Strikes at long range.",
	halo_shackle = "Holds a foe in place. It can still swing and guard.",
	dawnlance = "Strikes at range, and always burns a little more.",
}

return CardText
