--!nonstrict
-- SwordKit
-- The six kit swords and the two pauldron styles, registered into DemoConfig so the rest of the demo
-- (Outfit.arm, Combat, the HUD) treats them like any other weapon or piece.
-- DemoConfig requires this at its end:  require(script.Parent:WaitForChild("SwordKit"))(DemoConfig)
-- Container: ReplicatedStorage.Demo
--
-- Swords (ids are what character:GetAttribute("Weapon") / Pack.give use):
--   fenwater     short, steel   Fenwater Shortsword   quick cuts, lunging stab
--   briarfang    short, thorn   Briar Fang            + lifesteal, thorn burst on hit
--   marchwarden  long,  steel   Marchwarden           the honest longsword, a touch stronger than the starter
--   thornwright  long,  thorn   Thornwright           + lifesteal, thorn burst on hit
--   redfield     great, steel   Redfield Greatsword   guard-breaking posture damage
--   rootbreaker  great, thorn   Rootbreaker           + damage, thorn burst on hit
-- A "shortsword" base class is added (moves, timings, its own animations: see AnimBuilderSwords);
-- the long and great kit swords borrow the existing longsword / greatsword move sets.
-- Every kit sword carries vfx = "steel" | "thorn": the client's SwordFx module reads DemoConfig.SWORD_VFX[vfx].

local THORN_EMBER = require(script.Parent:WaitForChild("Thorn")).PALETTE.vein
local STEEL_GLINT = Color3.fromRGB(228, 236, 246)

local function swing(anim, windup, active, recover, damage, posture, reach, arc, _stamina, extra)
	local s = { anim = anim, windup = windup, active = active, recover = recover, damage = damage, posture = posture, reach = reach, arc = arc }
	for k, v in extra or {} do
		s[k] = v
	end
	return s
end

return function(DemoConfig)
	local W = DemoConfig.WEAPONS

	-- a found blade: borrows a class's moves, changes the model and the bite (same shape DemoConfig uses)
	local function unique(base, fields)
		local w = table.clone(W[base])
		for k, v in fields do
			w[k] = v
		end
		w.base = base
		w.unique = true
		return w
	end

	----- the shortsword class: fast, close, forgiving to parry with -----
	W.shortsword = {
		name = "Shortsword",
		blurb = "Close and quick. Three snapping cuts, a lunge to finish, and a guard that turns a blow with time to spare.",
		models = { right = "Fenwater" },
		stance = "StanceSh",
		lights = {
			swing("ShLight1", 0.12, 0.12, 0.2, 13, 8, 6.5, 110, 9, { alts = { "ShLight1B" } }),
			swing("ShLight2", 0.12, 0.12, 0.18, 13, 8, 6.5, 110, 9),
			swing("ShLight3", 0.18, 0.14, 0.3, 19, 14, 7, 70, 12, { knockback = 6, lunge = 5 }),
		},
		heavy = swing("ShHeavy", 0.3, 0.16, 0.4, 26, 22, 7, 80, 18, { charged = 1.5, lunge = 6 }),
		riposte = { anim = "ShRiposte", damage = 75, time = 0.9 },
		block = { anim = "Block", reduce = 0.6, parryWindow = 0.26 },
		parryAnim = "Parry",
		speedScale = 1.08,
	}

	----- the six kit swords -----
	W.fenwater = unique("shortsword", {
		name = "Fenwater Shortsword",
		blurb = "A leaf-bladed shortsword from the Hollowfen levies: broad, honest steel with a wrapped grip and a knob pommel.",
		models = { right = "Fenwater" },
		vfx = "steel",
	})
	W.briarfang = unique("shortsword", {
		name = "Briar Fang",
		blurb = "A shortsword the thorns have taken for their own. Briars curl round the hilt and the blade drinks: every cut gives a little blood back, and the ground answers each one.",
		models = { right = "BriarFang" },
		damageScale = 1.1,
		lifesteal = 2,
		aura = THORN_EMBER,
		vfx = "thorn",
	})
	W.marchwarden = unique("longsword", {
		name = "Marchwarden",
		blurb = "The March's own pattern of longsword: a fullered blade, down-swept quillons and a wheel pommel. Balanced a shade better than the starter blade.",
		models = { right = "Marchwarden" },
		damageScale = 1.05,
		postureScale = 1.1,
		vfx = "steel",
	})
	W.thornwright = unique("longsword", {
		name = "Thornwright",
		blurb = "A longsword grown through with thorn-vine. The quillons curl like briars and the blade is dark with sap; it drinks, and every landed blow drags the thorns up out of the earth.",
		models = { right = "Thornwright" },
		damageScale = 1.15,
		lifesteal = 3,
		aura = THORN_EMBER,
		vfx = "thorn",
	})
	W.redfield = unique("greatsword", {
		name = "Redfield Greatsword",
		blurb = "A forge-chapel zweihander: ricasso, parrying hooks and a long, long blade. Slow, and heavy enough to crack a guard by leaning on it.",
		models = { right = "Redfield" },
		postureScale = 1.3,
		vfx = "steel",
	})
	W.rootbreaker = unique("greatsword", {
		name = "Rootbreaker",
		blurb = "The greatsword the thorns kept. Its vines root into whoever it opens: every blow hits harder, and the earth bursts with briars around the struck.",
		models = { right = "Rootbreaker" },
		damageScale = 1.2,
		postureScale = 1.3,
		aura = THORN_EMBER,
		vfx = "thorn",
	})

	----- what the client draws for each theme (SwordFx) -----
	DemoConfig.SWORD_VFX = {
		steel = {
			swingSparks = 6, -- glints flicked off the edge when a swing starts
			sparkColor = STEEL_GLINT,
			hitSparks = 14, -- sparks at the struck body
		},
		thorn = {
			swingSparks = 10,
			sparkColor = THORN_EMBER,
			hitSparks = 8,
			-- vines tear out of the ground round whoever the blade opens
			thornBurst = { vines = 4, reach = 2.2, up = 2.6, radius = 0.11, grow = 0.16, hold = 0.45, wither = 0.4 },
			thornBurstHeavy = { vines = 7, reach = 3.4, up = 3.2, radius = 0.14, grow = 0.2, hold = 0.7, wither = 0.5 }, -- crits and ripostes
			drawPulse = 3, -- the aura light flares to this brightness when the blade is taken up
		},
	}

	----- pauldrons: pieces for the outfit system (toggles per origin) and an index for anything else -----
	DemoConfig.PAULDRONS = {
		knight = { label = "Knight's pauldrons", pieces = { "PauldronKnightR", "PauldronKnightL" } },
		thorn = { label = "Thorn pauldrons", pieces = { "PauldronThornR", "PauldronThornL" } },
	}
	local wear = { blade = "knight", noble = "knight", upstart = "knight", runaway = "thorn" }
	for origin, style in wear do
		local o = DemoConfig.ORIGINS[origin]
		if o and o.toggles then
			local p = DemoConfig.PAULDRONS[style]
			table.insert(o.toggles, { key = style .. "pauldrons", label = p.label, pieces = p.pieces, default = false })
		end
	end

	DemoConfig.SWORD_KIT_IDS = { "fenwater", "briarfang", "marchwarden", "thornwright", "redfield", "rootbreaker" }
end
