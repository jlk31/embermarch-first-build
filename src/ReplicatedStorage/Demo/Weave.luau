--!strict
-- Weave (shared; p5_spec 1, 4, 5): the magic path's spell rows (16: 7 live in P5, 9 data only), every number (N), the
-- 8 reactions (REACT), the MVP roots, and the pure rules both sides use (fresh, known, steady, realm, answer). The server's
-- Weave casts and judges (ServerScriptService.Demo.Weave); DemoClient.Weave draws and asks. Numbers marked (tune) are
-- drafts; the PvP caps in N.pvp are caps: never raise them.
-- Container: ReplicatedStorage.Demo

local Weave = {}

Weave.ROOTS_MVP = { "ember", "sun" }
Weave.ROOT_NAME = { ember = "Ember", sun = "Sun", thorn = "Thorn" }
Weave.FORMS = { "mote", "step", "ray", "bond" } -- (Study's choices)
Weave.TRUTHS = { "weight", "focus", "bind" }

-- (tune) everything but N.pvp and REACT_CAP
Weave.N = {
	unsteady = 1.25, -- Ember x while Unsteady
	misfire = { base = 0.10, per = 0.08, stagger = 0.4, staggerOdds = 1 / 3 }, -- chance base - per * insight / 100
	emberBack = 0.5, -- of EMBER.onHit, on a spell's meaningful hit
	mark = 4, -- s a spell's root mark lasts
	REACT_CAP = 0.4, -- a reaction's bonus is at most this share of the hit that set it off
	react = { bonus = 0.4, alight = { 6, 4, radius = 8 }, flare = { 0.4, radius = 10 }, charcoal = { radius = 6, lasts = 3, every = 0.5, tick = { 4, 2 }, pvpTicks = 3 }, tangle = 1,
		zenith = { tell = 0.6, radius = 5, damage = { 8, 6 } } },
	dazzleCone = 90, -- a dazzle lands only when the flash is within this many degrees of where the victim looks
	foeWindupLeft = 0.15, -- a dazzle cuts a foe's windup only before its last 0.15 s
	foeDazzleRest = 3, -- s after a cut before a dazzle can cut that foe again (a Sun Mote is no endless interrupt)
	aimMax = 1000, -- studs from the caster: an aim further off (or NaN) is refused
	aimCone = 35, -- degrees: a ray's release aim may turn at most this far from its press aim (else the press aim)
	aimEarly = 0.05, -- s before its release the client sends a ray's release aim (the release never waits for it)
	insight = { strong = 3, react = 2, codex = 15, study = 25, cap = 12, window = 60 },
	studyLock = 300, -- s Study on a spell is refused after a wrong answer
	strong = { mote = 30, ray = 40 }, -- studs: a Mote from this far, a Ray from this far
	arrive = 3, -- studs: a Mote finds its target still this close to where it aimed, or it misses
	step = { reach = 12, radius = 1.5, short = 2, land = 0.25 }, -- the landing: no cast or guard for 0.25 s
	bond = { cut = 40 }, -- posture on the caster that cuts the chain
	hearth = { base = 3, per = 0.5 }, -- the client's ring: radius base + per x realm
	-- caps (never raise): one spell blow on a player, and one caster's spell damage on one player in `window` s
	pvp = { damage = 30, strain = 35, burst = 55, window = 4 },
}

-- the 16 rows (progression_plan 2.4). live: in play in P5 (Weave.known returns only these). opens: the realm it opens
-- at (2 = with its root at the altar; the roots it needs must be held). pvp: the numbers on a player
Weave.SPELLS = {
	{ id = "ember_mote", n = 1, name = "Ember Mote", roots = { "ember" }, form = "mote", truths = {}, opens = 2, live = true,
		ember = 6, windup = 0.30, rest = 0.9, reach = 60, speed = 110, radius = 1.2, damage = 16, posture = 10, pvp = { damage = 12, posture = 8 }, counter = "Sidestep it. It flies straight." },
	{ id = "sun_mote", n = 2, name = "Sun Mote", roots = { "sun" }, form = "mote", truths = {}, opens = 2, live = true,
		ember = 6, windup = 0.25, rest = 0.9, reach = 60, speed = 140, radius = 1.2, damage = 8, posture = 6, dazzle = 0.3, pvp = { damage = 6, posture = 4, dazzle = 0.3 }, counter = "Look away from the glint." },
	{ id = "cinder_slug", n = 3, name = "Cinder Slug", roots = { "ember" }, form = "mote", truths = { "weight" }, opens = 2, live = true,
		ember = 12, windup = 0.45, rest = 4, reach = 40, speed = 45, radius = 2, damage = 22, posture = 26, pvp = { damage = 18, posture = 22 }, counter = "Sidestep the slow coal." },
	{ id = "glintstep", n = 4, name = "Glintstep", roots = { "sun" }, form = "step", truths = {}, opens = 2, live = true,
		ember = 10, windup = 0.10, reach = 12, counter = "Wait for the landing." }, -- (its rest is the roll's: Combat's dodge rest)
	{ id = "kiln_needle", n = 5, name = "Kiln Needle", roots = { "ember" }, form = "ray", truths = { "focus" }, opens = 4, live = true,
		ember = 18, windup = 0.55, rest = 6, reach = 70, radius = 1, damage = 30, posture = 14, pvp = { damage = 22, posture = 10 }, counter = "It turns a little as it fires. Break line of sight." },
	{ id = "halo_shackle", n = 6, name = "Halo Shackle", roots = { "sun" }, form = "bond", truths = { "bind" }, opens = 4, live = true,
		ember = 16, windup = 0.40, rest = 12, reach = 24, radius = 3, bind = 2.5, damage = 0, posture = 0, pvp = { bind = 1.5, immune = 6, damage = 0, posture = 0 }, counter = "A heavy hit cuts the chain." },
	{ id = "coal_bulwark", n = 7, name = "Coal Bulwark", roots = { "ember" }, form = "bulwark", truths = {}, opens = 5, counter = "Walk around it." },
	{ id = "dawnlance", n = 8, name = "Dawnlance", roots = { "ember", "sun" }, form = "ray", truths = { "focus" }, opens = 3, live = true,
		ember = 20, windup = 0.50, rest = 8, reach = 60, radius = 1, damage = 26, posture = 18, sear = true, pvp = { damage = 20, posture = 12 }, counter = "It turns a little as it fires. Break line of sight." },
	{ id = "coalskin", n = 9, name = "Coalskin", roots = { "ember" }, form = "mantle", truths = { "hunger" }, opens = 5, counter = "Break its posture." },
	{ id = "dawnlance_volley", n = 10, name = "Dawnlance Volley", roots = { "ember", "sun" }, form = "ray", truths = { "focus", "echo" }, opens = 6, counter = "Dodge the second shot late." },
	{ id = "forgeglow", n = 11, name = "Forgeglow", roots = { "ember" }, form = "brand", truths = {}, opens = 6, counter = "Parry the coated blade." },
	{ id = "noonburst", n = 12, name = "Noonburst", roots = { "sun" }, form = "ring", truths = { "spread" }, opens = 6, counter = "Stay out of the ring." },
	{ id = "morning_seed", n = 13, name = "Morning Seed", roots = { "ember", "sun" }, form = "seed", truths = { "bloom" }, opens = 7, counter = "Watch the glow, step off." },
	{ id = "glintrun", n = 14, name = "Glintrun", roots = { "sun" }, form = "step", truths = { "echo" }, opens = 7, counter = "Wait for the second landing." },
	{ id = "sunmirror_ward", n = 15, name = "Sunmirror Ward", roots = { "ember", "sun" }, form = "bulwark", truths = { "turn" }, opens = 8, counter = "Feint the shot." },
	{ id = "wandering_noon", n = 16, name = "Wandering Noon", roots = { "sun" }, form = "ring", truths = { "spread" }, opens = 8, counter = "Watch where the ring lands." },
}
Weave.BY = {} :: { [string]: any }
for _, r in Weave.SPELLS do
	Weave.BY[r.id] = r
end

-- incoming root -> marked root -> reaction (p5_spec 5.3). The Codex key is "<incoming>_<marked>"
Weave.REACT = {
	ember = { ember = "stoke", thorn = "alight", sun = "flare" },
	thorn = { ember = "charcoal", thorn = "tangle" },
	sun = { ember = "sear", thorn = "wither", sun = "zenith" },
}
Weave.REACT_NAME = { stoke = "Stoke", alight = "Alight", flare = "Flare", charcoal = "Charcoal", tangle = "Tangle", sear = "Sear", wither = "Wither", zenith = "Zenith" }
Weave.CODEX = { "ember_ember", "ember_thorn", "ember_sun", "thorn_ember", "thorn_thorn", "sun_ember", "sun_thorn", "sun_sun" } -- (the page's 8 rows)

local function holds(roots: { string }, need: { string }): boolean
	for _, r in need do
		if not table.find(roots, r) then
			return false
		end
	end
	return true
end

-- the two spells a root opens with at the altar (Ember: Ember Mote, Cinder Slug. Sun: Sun Mote, Glintstep)
function Weave.base(root: string): { string }
	local out = {}
	for _, r in Weave.SPELLS do
		if r.live and r.opens == 2 and #r.roots == 1 and r.roots[1] == root then
			table.insert(out, r.id)
		end
	end
	return out
end

-- a new weave from the altar: the root, its two spells slotted on slots 1 2 (3..9 empty: "")
function Weave.fresh(root: string): any
	local b = Weave.base(root)
	return { roots = { root }, insight = {}, slots = { b[1] or "", b[2] or "", "", "", "", "", "", "", "" }, studied = {}, seen = {}, lock = {} }
end

-- the spells this prog may cast and slot: live rows opened by its realm whose roots it holds
function Weave.known(prog: any): { [string]: boolean }
	local out = {}
	local w = prog and prog.path == "magic" and prog.weave
	if not w then
		return out
	end
	for _, r in Weave.SPELLS do
		if r.live and (prog.realm or 0) >= r.opens and holds(w.roots, r.roots) then
			out[r.id] = true
		end
	end
	return out
end

-- the spells this realm's Wall asks you to Grasp (p5_spec 6): at II the altar root's two; at III the three Wall III gave
function Weave.graspSet(prog: any): { string }
	local w = prog and prog.weave
	if not w or (prog.realm ~= 2 and prog.realm ~= 3) then
		return {}
	end
	local first = Weave.base(w.roots[1])
	if prog.realm == 2 then
		return first
	end
	local out = {}
	for id in Weave.known(prog) do
		if not table.find(first, id) then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

-- steady: Grasped (100 Insight), or inside any Wall (plan 5.1)
function Weave.steady(insight: number?, inTrial: any): boolean
	return inTrial ~= nil and inTrial ~= false or (insight or 0) >= 100
end

-- the realm a player's spells have reached: Star on the magic path, else 0 (as SwordPath.realm)
function Weave.realm(player: Player?): number
	return if player and player:GetAttribute("Path") == "magic" then player:GetAttribute("Star") or 0 else 0
end

-- the Weave slots open at a realm: 4 to realm IV, then one more a realm, 9 at IX (keybinds final pass 12-08: a realm-8
-- magician out-damaged a realm-8 swordsman on a dummy, so the bar opens with the realms; the server refuses past it)
function Weave.slotCap(realm: number?): number
	return math.min(9, 4 + math.max(0, (realm or 0) - 4))
end

-- the slot list a player's Weave mirror holds ("-" is an empty slot)
function Weave.slotsOf(player: Player): { string }
	local out = {}
	for w in string.gmatch(player:GetAttribute("Weave") or "", "%S+") do
		local row = Weave.SPELLS[tonumber(w) or 0] -- (Progress writes row numbers; a name still reads)
		table.insert(out, if row then row.id elseif w == "-" then "" else w)
	end
	return out
end

-- Study: is this dissection right (roots, form, truths as sets; up to two of each)
local function sameSet(a: any, b: { string }): boolean
	if typeof(a) ~= "table" or #a ~= #b or #a > 2 or (#a == 2 and a[1] == a[2]) then
		return false -- (a repeat is no second root: {ember, ember} is not Dawnlance)
	end
	for _, v in a do
		if typeof(v) ~= "string" or not table.find(b, v) then
			return false
		end
	end
	return true
end
function Weave.answer(row: any, roots: any, form: any, truths: any): boolean
	return row ~= nil and form == row.form and sameSet(roots, row.roots) and sameSet(truths or {}, row.truths)
end

do -- self-check (p5_spec 8.1.1)
	local n = 0
	for _ in Weave.BY do
		n += 1
	end
	local live = 0
	for _, r in Weave.SPELLS do
		live += if r.live then 1 else 0
		assert(not r.live or (r.pvp == nil and r.form == "step") or (r.pvp.damage <= Weave.N.pvp.damage and r.pvp.posture <= Weave.N.pvp.strain), "[Weave] " .. r.id .. " over the PvP clamp")
		assert(not r.live or r.form == "step" or r.windup >= 0.25, "[Weave] " .. r.id .. " windup")
	end
	assert(n == 16 and live == 7, "[Weave] 16 rows, 7 live")
	local f = Weave.fresh("ember")
	assert(f.slots[1] == "ember_mote" and f.slots[2] == "cinder_slug" and f.slots[3] == "" and #f.slots == 9 and Weave.fresh("sun").slots[2] == "glintstep", "[Weave] fresh")
	local k2 = Weave.known({ path = "magic", realm = 2, weave = f })
	assert(k2.ember_mote and k2.cinder_slug and not k2.sun_mote and not k2.dawnlance, "[Weave] known at II")
	local both = { roots = { "sun", "ember" } }
	local k4, c = Weave.known({ path = "magic", realm = 4, weave = both }), 0
	for _ in k4 do
		c += 1
	end
	assert(c == 7 and not k4.coal_bulwark, "[Weave] known at IV")
	assert(#Weave.graspSet({ realm = 2, weave = f }) == 2 and #Weave.graspSet({ path = "magic", realm = 3, weave = both }) == 3, "[Weave] grasp sets")
	assert(Weave.answer(Weave.BY.dawnlance, { "sun", "ember" }, "ray", { "focus" }) and not Weave.answer(Weave.BY.dawnlance, { "sun" }, "ray", { "focus" })
		and Weave.answer(Weave.BY.ember_mote, { "ember" }, "mote", nil) and not Weave.answer(Weave.BY.ember_mote, { "ember" }, "mote", { "weight" })
		and not Weave.answer(Weave.BY.dawnlance, { "ember", "ember" }, "ray", { "focus" }), "[Weave] answer")
	local rows = 0
	for _, t in Weave.REACT do
		for _ in t do
			rows += 1
		end
	end
	assert(rows == 8 and #Weave.CODEX == 8, "[Weave] 8 reactions")
	assert(Weave.steady(0, "x") and Weave.steady(100, nil) and not Weave.steady(99, nil), "[Weave] steady")
	assert(Weave.slotCap(2) == 4 and Weave.slotCap(4) == 4 and Weave.slotCap(5) == 5 and Weave.slotCap(8) == 8 and Weave.slotCap(12) == 9 and Weave.slotCap(nil) == 4, "[Weave] slotCap")
end

return Weave
