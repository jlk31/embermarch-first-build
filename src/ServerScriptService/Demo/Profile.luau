--!strict
-- Profile
-- What the grounds remember about a player, kept in a DataStore (one versioned key per user): their look
-- (choice), sword style, thorn colour, settings, the readied art and the thorn slots, and `made` once
-- the customisation hall is done. A failed load sends the player off with a word (in Studio: memory only). Nothing is
-- written either way, so a save is never overwritten with defaults. With Studio's API access off everything stays in memory.
-- `prog` is the one ladder (pc_p3_spec 1.1): the path chosen at Eye II, the realm, stage and counters, the Eyes and the
-- Walls. Only Progress writes it; the Star/Path/Eyes attributes are mirrors of it, never read back.
-- `death` is the permadeath state (decisions.md "Permadeath rules"): the Stained Banner and the deaths on this line.
-- It lives outside prog, is written at once when it changes (flush), and a permadeath wipe (Profile.wipe) clears it.
-- death.banner is race_lineage_plan 12.1's data.banner (one Stained Banner, not two).
-- v3 (race_lineage_plan 12.1): `line` is what this life wears (race, Echo, traits, mark, grafts), `bl` the bloodline
-- (Seeds, pity, Shards, Seedbed...), account-bound. Both survive the permadeath wipe (SURVIVES). The Rootfather's Line
-- is never a key here: it is granted by UserId each spawn (Demo.Line).
-- Session lock: the key holds { job, at } of the server that loaded it. Another server waits for its release (or
-- STALE), and a write that finds someone else's lock stops saving (memory only).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Rolls = require(game:GetService("ReplicatedStorage").Demo.Rolls)

local Profile = {}

Profile.VERSION = 5 -- 2: prog (v1 saves load with a fresh one, no migration code); 3: line and bl (v2 adopts empty ones); 4: prog is one ladder (adoptProg moves prog.thorn up); 5: prog.weave (magic, p5_spec 1)
local STORE = "EmbProfile"
local KEY = "p1_" -- never bump: the schema version lives in data.version
local THROTTLE = 6 -- seconds between writes of one player's change
local JOB = if game.JobId ~= "" then game.JobId else "studio-" .. HttpService:GenerateGUID(false)
local STALE = 600 -- seconds before a lock nobody refreshed may be taken over
local BEAT = 120 -- a live player is written at least this often, to keep the lock fresh
-- shortcut: lock heartbeat rides the 6 s throttle loop, move to its own loop if THROTTLE grows past 60

export type Settings = { side: string, shake: boolean, music: number, bookZoom: boolean, bookBlur: boolean, banner: { number }?, binds: { [string]: string }? }
export type Data = {
	version: number,
	made: boolean, -- the customisation hall is done
	choice: any?, -- Outfit choice
	style: string?, -- sword style (DemoConfig.STYLES key)
	thorn: string?, -- thorn colour (Thorn.NATURE key)
	arts: { string }, -- { Art1 } (Art 2 is the Echo: line.echo)
	slots: { [string]: string }, -- Thorn_O1..O9, Thorn_S1..S9 -> power id
	settings: Settings,
	prog: any, -- progression (plan 7.1): see freshProg
	death: { banner: boolean, deaths: number }, -- permadeath: the Stained Banner, and deaths on this line
	line: any, -- v3: what this life wears (see freshLine)
	bl: any, -- v3: the bloodline, kept by the wipe (see freshBl)
}

-- race_lineage_plan 12.1. race "" = none chosen yet (the body wears Ashgraft, Demo.Line.gate)
function Profile.freshLine(): any
	return { race = "", lustrous = false, echo = "", mark = "", traits = {}, grafts = {} }
end
local function layers(v: any): any
	return { race = table.clone(v), echo = table.clone(v), trait = table.clone(v), mark = table.clone(v) }
end
-- (a new bloodline starts with the Rebirth Seeds of a new life, race_lineage_plan 9.6)
function Profile.freshBl(): any
	local seeds = layers({ free = 0, paid = 0 })
	for layer, n in Rolls.FREE_SEEDS.rebirth do
		seeds[layer].free = n
	end
	return {
		seeds = seeds,
		pity = { race = { thorn = 0, heart = 0 }, echo = { bloom = 0, heart = 0 }, trait = { thorn = 0, heart = 0 } },
		shards = { race = 0, echo = 0, trait = 0, mark = 0 },
		bed = layers({}),
		spots = { race = 0, echo = 0, trait = 0, mark = 0 }, -- bought Seedbed slots (R8: the free ones, the old `slots`, are gone)
		remembered = { race = "", lustrous = false, echo = "", traits = {}, mark = "" },
		locks = { race = false, echo = false },
		pending = {},
		codex = layers({}),
		generation = 1,
		choice = 0, -- Seeds of your choice not yet given to a layer (a Wall's first clear, the daily one)
		daily = 0,
		best = { eye = 0, wall = 0 }, -- the highest Eye and Wall this account ever broke: their free Seeds come once, not once a life
		rebirthAt = os.time(), -- the last Rebirth Seeds (these first ones are a grant too)
		daySpins = { day = 0, n = 0, bought = 0 }, -- paid Seeds planted and bought this UTC day
		owned = {}, -- themes bought (owned[key] = true)
		theme = "", -- the one worn
		bought = {}, -- bought[PurchaseId] = { p = price key, t }, the last 500 (Shop)
		log = {},
	}
end

function Profile.freshProg(): any
	return {
		path = "", -- "" (not chosen), "sword", "magic", "line" (the Rootfather's Line, set by Progress.mirror)
		realm = 0, -- 0 to 8, the one ladder
		stage = 0, -- 0 to 2 (Low, High, Peak)
		counters = {}, -- toward the next Wall only (Progress.goals names the keys)
		eyes = {}, -- dense: eyes[tier] = "thorn" (I, II) | the path
		-- ledger: 3 strings, sword at realm III or more only (P3)
		early = {}, -- dense: tiers broken early (P6)
		walls = {}, -- walls["thorn.t1"] = { done, tries, scars, next }
		trials = {}, -- trials[id] = true (P6)
		codex = {}, -- codex[id] = os.time() (P5)
		habits = { parry = 0, rollLeft = 0, rollRight = 0, castFirst = 0, turtle = 0 },
	}
end

local function fresh(settings: Settings?): Data
	return {
		version = Profile.VERSION,
		made = false,
		arts = {},
		slots = {},
		settings = settings or { side = "Right", shake = true, music = 0.6, bookZoom = true, bookBlur = true },
		prog = Profile.freshProg(),
		death = { banner = false, deaths = 0 },
		line = Profile.freshLine(),
		bl = Profile.freshBl(),
	}
end

-- a whole number in lo..hi (lo when it is not a number)
local function int(v: any, lo: number, hi: number): number
	return if typeof(v) == "number" and v == v then math.clamp(math.floor(v), lo, hi) else lo
end

-- up to max string keys whose values pass ok (each value through fix)
local function map(raw: any, max: number, ok: (any) -> boolean, fix: (any) -> any): { [string]: any }
	local out, n = {}, 0
	if typeof(raw) ~= "table" then
		return out
	end
	for k, v in raw do
		if n >= max then
			break
		end
		if typeof(k) == "string" and ok(v) then
			out[k] = fix(v)
			n += 1
		end
	end
	return out
end

-- a dense list of up to max entries, stopping at the first one that fails ok
local function list(raw: any, max: number, ok: (any) -> boolean): { any }
	local out = {}
	if typeof(raw) ~= "table" then
		return out
	end
	for i = 1, max do
		if not ok(raw[i]) then
			break
		end
		out[i] = raw[i]
	end
	return out
end

local function isNum(v: any): boolean
	return typeof(v) == "number" and v == v
end
local function isStr(v: any): boolean
	return typeof(v) == "string"
end
local function same(v: any): any
	return v
end
local function counters(raw: any): { [string]: number }
	return map(raw, 12, isNum, function(v)
		return int(v, 0, 1e6)
	end)
end
local PATHS = { [""] = true, sword = true, magic = true, line = true }
local TAGS = { thorn = true, sword = true, magic = true } -- an eye's tag
local SwordPath = require(game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("SwordPath"))
local LEDGER = SwordPath.DEFAULT -- the default Form Ledger (pc_p3_spec 5.6)
local Weave = require(game:GetService("ReplicatedStorage").Demo:WaitForChild("Weave"))

-- a stored weave made safe (p5_spec 1.2), or nil: no known root at all (the player picks again at the Crossing)
local function adoptWeave(raw: any, realm: number): any
	if typeof(raw) ~= "table" then
		return nil
	end
	local w = { roots = {}, insight = {}, slots = {}, studied = {}, seen = {}, lock = {} }
	for _, r in (if typeof(raw.roots) == "table" then raw.roots else {}) :: { any } do
		if #w.roots < 2 and table.find(Weave.ROOTS_MVP, r) and not table.find(w.roots, r) then
			table.insert(w.roots, r)
		end
	end
	if #w.roots == 0 then
		return nil
	end
	if realm >= 3 and #w.roots == 1 then -- (Wall III gave the other root)
		table.insert(w.roots, if w.roots[1] == "ember" then "sun" else "ember")
	end
	local function known(k: any): boolean
		return typeof(k) == "string" and Weave.BY[k] ~= nil
	end
	for k, v in (if typeof(raw.insight) == "table" then raw.insight else {}) do
		if known(k) and isNum(v) then
			w.insight[k] = int(v, 0, 100)
		end
	end
	for _, field in { "studied", "seen" } do
		for k, v in (if typeof(raw[field]) == "table" then raw[field] else {}) do
			if known(k) and v == true then
				w[field][k] = true
			end
		end
	end
	for k, v in (if typeof(raw.lock) == "table" then raw.lock else {}) do
		if known(k) and isNum(v) then
			w.lock[k] = int(v, 0, 2 ^ 31)
		end
	end
	-- the 9 slots: an open spell or "" (empty), no repeats (a 4-slot save pads with "")
	local open = Weave.known({ path = "magic", realm = realm, weave = w })
	local rawSlots = if typeof(raw.slots) == "table" then raw.slots else {}
	for i = 1, 9 do
		local id = rawSlots[i]
		w.slots[i] = if typeof(id) == "string" and open[id] and not table.find(w.slots, id) then id else ""
	end
	return w
end
-- (Progress.goals, set by Progress: the counter row for a prog, or nil. Profile must not require Progress)
Profile.goalsOf = nil :: ((any) -> { [string]: number }?)?

-- a stored prog made safe: known keys only, every number capped, arrays dense; anything else gives a fresh one.
-- The old shape (v3 and before: the ladder in prog.thorn) is found by its shape, not the version, and moves up (1.2)
local function adoptProg(raw: any): any
	local prog = Profile.freshProg()
	if typeof(raw) ~= "table" then
		return prog
	end
	local src = if isStr(raw.path) then raw elseif typeof(raw.thorn) == "table" then raw.thorn else {}
	prog.path = if isStr(raw.path) and PATHS[raw.path] then raw.path else ""
	prog.realm = int(src.realm, 0, 8)
	prog.stage = int(src.stage, 0, 2)
	prog.counters = counters(src.counters)
	prog.eyes = list(raw.eyes, 8, function(v)
		return TAGS[v] == true
	end)
	prog.early = list(raw.early, 8, function(v)
		return isNum(v) and v == math.floor(v) and v >= 1 and v <= 8
	end)
	prog.walls = map(raw.walls, 24, function(v)
		return typeof(v) == "table"
	end, function(v)
		return { done = v.done == true, tries = int(v.tries, 0, 9999), scars = int(v.scars, 0, 3), next = int(v.next, 0, 2 ^ 31) }
	end)
	prog.trials = map(raw.trials, 64, function(v)
		return v == true
	end, same)
	prog.codex = map(raw.codex, 25, isNum, same)
	if typeof(raw.habits) == "table" then
		for k in prog.habits do
			if isNum(raw.habits[k]) then
				prog.habits[k] = raw.habits[k]
			end
		end
	end
	-- the magic path's weave (p5_spec 1.2), before the cap: no root (or no weave) sends the path back to the Crossing
	if prog.path == "magic" then
		prog.weave = adoptWeave(raw.weave, prog.realm)
		if not prog.weave then
			print(("[Profile] prog: magic at realm %d has no root: back to the Crossing"):format(prog.realm))
			prog.path = ""
		end
	end
	-- no Walls past II without a path that has them: a done row would lock that Wall for good
	if prog.path ~= "sword" and prog.path ~= "magic" and prog.realm > 2 then
		print(("[Profile] prog: path %q at realm %d goes back to realm 2"):format(prog.path, prog.realm))
		prog.realm, prog.stage, prog.counters = 2, 0, {}
		for key in prog.walls do
			if (tonumber(string.match(key, "%.t(%d+)$")) or 0) > 2 then
				prog.walls[key] = nil
			end
		end
	end
	-- one eye per realm: "thorn" for I and II, then the path's
	for i = 1, 8 do
		prog.eyes[i] = if i > prog.realm then nil else prog.eyes[i] or (if i <= 2 then "thorn" else prog.path)
	end
	-- counters toward this row's Wall only (none while it waits for a choice)
	local goal = if Profile.goalsOf then Profile.goalsOf(prog) else nil
	if Profile.goalsOf then
		for k in prog.counters do
			if not (goal and goal[k]) then
				prog.counters[k] = nil
			end
		end
	end
	if prog.path == "sword" and prog.realm >= 3 then
		local l = list(raw.ledger, 3, isStr)
		prog.ledger = if SwordPath.legal(l) then l else table.clone(LEDGER) -- (a bad or illegal one: the default chain)
	end
	return prog
end

Profile.adoptProg = adoptProg -- (Progress's DevProg "realm": a dev realm made whole as a load would)

do -- self-check (pc_p3_spec 1.2): caps, a dense eyes list, unknown keys dropped, the old shape moved up
	local p = adoptProg({ thorn = { realm = 99, stage = -1 }, eyes = { "thorn", "x", "thorn" }, junk = 1 })
	assert(p.realm == 2 and p.stage == 0 and #p.eyes == 2 and p.junk == nil and p.thorn == nil and p.path == "", "[Profile] adoptProg self-check")
	assert(adoptProg(nil).path == "" and adoptProg(nil).realm == 0 and #adoptProg(nil).eyes == 0, "[Profile] no prog")
	for realm = 0, 2 do -- an old save, Scars and counters kept
		local o = adoptProg({ thorn = { realm = realm, stage = 1, counters = { landed = 7, banks = 3 } }, eyes = { "thorn", "thorn" }, walls = { ["thorn.t1"] = { done = realm > 0, tries = 4, scars = 2 } },
			sword = { realm = 0, stage = 0, counters = {}, ledger = {} }, pvpFlag = false })
		assert(o.realm == realm and o.stage == 1 and o.counters.landed == 7 and #o.eyes == realm and o.walls["thorn.t1"].scars == 2
			and o.sword == nil and o.magic == nil and o.pvpFlag == nil, "[Profile] old save at realm " .. realm)
	end
	local new = { path = "sword", realm = 4, stage = 1, counters = { landed = 3 }, eyes = { "thorn", "thorn", "sword", "sword" }, early = {},
		walls = { ["sword.t3"] = { done = true, tries = 1, scars = 0, next = 0 } }, trials = {}, codex = {}, habits = { parry = 1, rollLeft = 0, rollRight = 0, castFirst = 0, turtle = 0 }, ledger = { "cut.early", "guard.late", "heavy.held" } }
	local twice = adoptProg(adoptProg(new))
	local function equal(a: any, b: any): boolean
		if typeof(a) ~= "table" or typeof(b) ~= "table" then
			return a == b
		end
		for k, v in a do
			if not equal(v, b[k]) then
				return false
			end
		end
		for k in b do
			if a[k] == nil then
				return false
			end
		end
		return true
	end
	assert(equal(twice, new), "[Profile] a new save unchanged after two passes")
	local far = adoptProg({ path = "", realm = 7, eyes = { "thorn", "thorn", "sword" }, walls = { ["sword.t3"] = { done = true }, ["thorn.t2"] = { done = true } } })
	assert(far.realm == 2 and #far.eyes == 2 and far.walls["sword.t3"] == nil and far.walls["thorn.t2"].done and far.ledger == nil, "[Profile] realm 7 with no path")
	assert(adoptProg({ path = "rogue", realm = 1 }).path == "" and adoptProg({ path = "line", realm = 5 }).realm == 2, "[Profile] unknown path")
	for _, junk in { "x", { realm = 0 / 0, stage = -3, counters = { landed = 0 / 0, banks = -5 } }, { realm = -2 } } :: { any } do
		local j = adoptProg({ thorn = junk })
		assert(j.realm == 0 and j.stage == 0 and (j.counters.landed or 0) == 0 and (j.counters.banks or 0) == 0, "[Profile] junk thorn")
	end
	local led = adoptProg({ path = "sword", realm = 3, ledger = { "cut.early", 5 } })
	assert(led.ledger and led.ledger[1] == LEDGER[1] and led.ledger[3] == LEDGER[3] and #led.eyes == 3 and led.eyes[3] == "sword", "[Profile] sword realm 3, broken ledger")
	assert(adoptProg({ path = "sword", realm = 3, ledger = { "cut.early", "heavy.held", "guard.late" } }).ledger[3] == LEDGER[3], "[Profile] an illegal ledger")
	-- the magic path (p5_spec 1.2)
	local m4 = adoptProg({ path = "magic", realm = 4, weave = { roots = { "sun" } } })
	assert(m4.path == "magic" and m4.realm == 4 and m4.weave.roots[1] == "sun" and m4.weave.roots[2] == "ember" and #m4.weave.roots == 2 and m4.eyes[3] == "magic", "[Profile] magic IV, one root")
	assert(adoptProg({ path = "magic", realm = 2 }).path == "", "[Profile] magic with no weave")
	local nr = adoptProg({ path = "magic", realm = 4, stage = 2, counters = { strong = 9 }, walls = { ["magic.t3"] = { done = true } } })
	assert(nr.path == "" and nr.realm == 2 and nr.walls["magic.t3"] == nil and next(nr.counters) == nil and nr.weave == nil, "[Profile] magic IV with no root")
	local bad = adoptProg({ path = "magic", realm = 2, weave = { roots = { "ember", "ember", "vein" }, slots = { "nope", "kiln_needle", "ember_mote", "ember_mote", "cinder_slug", "x" },
		insight = { ember_mote = -5, cinder_slug = 0 / 0, sun_mote = 300, junk = 4 } } })
	local bw = bad.weave
	assert(#bw.roots == 1 and bw.slots[1] == "" and bw.slots[2] == "" and bw.slots[3] == "ember_mote" and bw.slots[4] == "" and bw.slots[6] == "" and #bw.slots == 9, "[Profile] bad slots")
	assert(bw.insight.ember_mote == 0 and bw.insight.cinder_slug == nil and bw.insight.sun_mote == 100 and bw.insight.junk == nil, "[Profile] insight clamps")
	assert(adoptProg({ path = "sword", realm = 3, weave = { roots = { "sun" } } }).weave == nil, "[Profile] a weave off the magic path")
	local mw = { path = "magic", realm = 3, stage = 0, counters = {}, eyes = { "thorn", "thorn", "magic" }, early = {}, walls = {}, trials = {}, codex = { sun_ember = 5 }, habits = new.habits,
		weave = { roots = { "ember", "sun" }, insight = { ember_mote = 40 }, slots = { "ember_mote", "dawnlance", "", "sun_mote", "", "", "", "", "" }, studied = { ember_mote = true }, seen = { ember_mote = true }, lock = { sun_mote = 99 } } }
	assert(equal(adoptProg(adoptProg(mw)), mw), "[Profile] a magic save unchanged after two passes")
end

-- a stored line made safe: known race / Echo / mark keys only (else ""), traits dense, known and legal, grafts by
-- known graft key on a host it goes on (12.1)
local function known(layer: string): (any) -> boolean
	return function(v)
		return isStr(v) and Rolls.BY[layer][v] ~= nil
	end
end
-- a result the game no longer has (or no longer lets you slot) comes back as the Shards that pick another one
local function refund(bl: any, layer: string)
	if bl then
		bl.shards[layer] = math.min(Rolls.SHARDS.cap, bl.shards[layer] + Rolls.SHARDS.exchange.seed)
	end
end
-- (bl: where the refunds go)
local function adoptLine(raw: any, bl: any?): any
	local line = Profile.freshLine()
	if typeof(raw) ~= "table" then
		return line
	end
	for _, layer in { "race", "echo", "mark" } do
		if known(layer)(raw[layer]) then
			line[layer] = raw[layer]
		elseif isStr(raw[layer]) and raw[layer] ~= "" then
			refund(bl, layer)
		end
	end
	line.lustrous = line.race ~= "" and raw.lustrous == true
	for _, k in (if typeof(raw.traits) == "table" then raw.traits else {}) :: { any } do
		table.insert(line.traits, k)
		if not Rolls.legal(line.traits) then
			table.remove(line.traits)
			refund(bl, "trait")
		end
	end
	line.grafts = map(raw.grafts, 4, function(v)
		for _, g in Rolls.GRAFTS do
			if g.key == v then
				return true
			end
		end
		return false
	end, same)
	for host, key in line.grafts do
		line.grafts[host] = if Rolls.graftFits(key, host) then key else nil
	end
	return line
end

-- a stored bl made safe: the fresh shape, each number a whole number in 0..cap, each table of the shape kept only if
-- it is a table (R2 fills and checks the lists), unknown keys dropped. A missing bl loads fresh.
local BL_CAP = { seeds = 999, pity = 999, shards = 99999, spots = 99, generation = 1e6, best = 8, choice = 999, daily = 2 ^ 31, daySpins = 2 ^ 31 }
local function shaped(tmpl: any, raw: any, cap: number): any
	if typeof(raw) ~= "table" then
		return tmpl
	end
	for k, v in tmpl do
		local r = raw[k]
		if typeof(v) == "number" then
			tmpl[k] = if isNum(r) then int(r, if k == "generation" then 1 else 0, cap) else v
		elseif typeof(v) == "boolean" then
			tmpl[k] = r == true
		elseif typeof(v) == "string" then
			tmpl[k] = if isStr(r) then r else v
		elseif typeof(v) == "table" then
			tmpl[k] = if next(v) == nil then (if typeof(r) == "table" then r else v) else shaped(v, r, cap)
		end
	end
	return tmpl
end
local function adoptBl(raw: any): any
	local bl = Profile.freshBl()
	if typeof(raw) ~= "table" then
		return bl
	end
	for k, v in bl do
		local cap = BL_CAP[k] or 2 ^ 31
		-- (an empty template, log/owned/bought, takes the saved table whole: the passes below check it)
		bl[k] = if typeof(v) == "table" and next(v) == nil then (if typeof(raw[k]) == "table" then raw[k] else v)
			elseif typeof(v) == "table" then shaped(v, raw[k], cap)
			elseif isNum(raw[k]) then int(raw[k], if k == "generation" then 1 else 0, cap) else v
	end
	-- the lists (R2): known keys only, each capped
	for _, layer in Rolls.LAYERS do
		local function entry(v: any): any
			local row = typeof(v) == "table" and isStr(v.key) and Rolls.BY[layer][v.key]
			return if row then { key = v.key, tier = row.tier, lustrous = layer == "race" and v.lustrous == true } else nil
		end
		local bed = {}
		-- (more than the bought slots is fine: an old save's free ones stay, to take out or let go)
		for _, v in (if typeof(bl.bed[layer]) == "table" then bl.bed[layer] else {}) :: { any } do
			local e = entry(v)
			if e and #bed < BL_CAP.spots then
				table.insert(bed, e)
			else
				refund(bl, layer)
			end
		end
		bl.bed[layer] = bed
		local codex = {}
		for key, t in (if typeof(bl.codex[layer]) == "table" then bl.codex[layer] else {}) do
			if isStr(key) and Rolls.BY[layer][key] and isNum(t) then
				codex[key] = t
			end
		end
		bl.codex[layer] = codex
		local p = typeof(raw.pending) == "table" and layer ~= "trait" and entry(raw.pending[layer])
		local r = typeof(raw.pending) == "table" and raw.pending.trait
		if layer == "trait" and typeof(r) == "table" then
			-- a trait hand: up to 3 known keys, no repeats; its tier is its best card's
			local hand, new, best, seen = {}, {}, 0, {}
			for i, k in list(r.hand, Rolls.HAND, known("trait")) do
				if not seen[k] then
					seen[k] = true
					table.insert(hand, k)
					table.insert(new, typeof(r.new) == "table" and r.new[i] == true)
					best = math.max(best, Rolls.TIER[Rolls.BY.trait[k].tier])
				end
			end
			p = if #hand > 0 then { hand = hand, new = new, tier = Rolls.TIERS[best].key, exchange = r.exchange == true } else nil
		elseif p then
			local r = raw.pending[layer]
			p.new, p.dup, p.exchange = r.new == true, r.dup == true, r.exchange == true
		end
		if not p and typeof(raw.pending) == "table" and raw.pending[layer] ~= nil then
			refund(bl, layer)
		end
		bl.pending[layer] = p or nil
	end
	for k in bl.pending do
		if not Rolls.ROWS[k] then
			bl.pending[k] = nil
		end
	end
	bl.log = list(bl.log, 200, function(v)
		return typeof(v) == "table" and isStr(v.layer)
	end)
	bl.bought = map(bl.bought, 500, function(v)
		return typeof(v) == "table"
	end, same)
	bl.owned = map(bl.owned, 64, function(v)
		return v == true
	end, same)
	bl.theme = if isStr(raw.theme) and bl.owned[raw.theme] and Rolls.BY.theme[raw.theme] then raw.theme else ""
	local rem = bl.remembered
	for _, layer in { "race", "echo", "mark" } do
		rem[layer] = if known(layer)(rem[layer]) then rem[layer] else ""
	end
	rem.traits = list(rem.traits, #Rolls.TRAIT_SLOTS, known("trait"))
	return bl
end

do -- self-check: unknown race and an illegal trait dropped for Shards (the rest kept), bl numbers capped, unknown bl keys dropped
	local got = Profile.freshBl()
	local l = adoptLine({ race = "rootfathersline", traits = { "deeplungs", "deeplungs", "quickfeet" } }, got)
	local back = Rolls.SHARDS.exchange.seed
	assert(got.shards.race == back and got.shards.trait == back and got.shards.echo == 0, "[Profile] refund self-check")
	local b = adoptBl({ seeds = { race = { free = 5000, paid = -2 } }, generation = 0, junk = 1 })
	assert(l.race == "" and l.traits[1] == "deeplungs" and l.traits[2] == "quickfeet" and #l.traits == 2 and adoptLine({ race = "hedgekin" }).race == "hedgekin", "[Profile] adoptLine self-check")
	assert(b.seeds.race.free == 999 and b.seeds.race.paid == 0 and b.generation == 1 and b.junk == nil and b.spots.trait == 0, "[Profile] adoptBl self-check")
	local c = adoptBl({ bed = { race = { { key = "hedgekin" }, { key = "rootfathersline" }, { key = "ironbark" } } }, slots = { race = 2 }, spots = { echo = 1 }, theme = "ash", owned = { winter = true },
		pending = { race = { key = "scion", lustrous = true }, echo = { key = "nope" }, junk = 1 }, codex = { race = { hedgekin = 5, x = 1 } },
		log = { { layer = "race", src = "free" }, 7 } })
	assert(#c.bed.race == 2 and c.bed.race[2].key == "ironbark" and c.shards.race == back and c.shards.echo == back and c.slots == nil and c.spots.race == 0 and c.spots.echo == 1 and c.theme == "" and c.owned.winter and c.pending.race.key == "scion" and c.pending.race.tier == "heart" and c.pending.race.lustrous
		and c.pending.echo == nil and c.pending.junk == nil and c.codex.race.hedgekin == 5 and c.codex.race.x == nil and #c.log == 1, "[Profile] adoptBl lists self-check")
	assert(Profile.freshBl().seeds.race.free == Rolls.FREE_SEEDS.rebirth.race, "[Profile] rebirth Seeds self-check")
	local h = adoptBl({ pending = { trait = { hand = { "deeplungs", "firstflame", "deeplungs", "quickfeet" }, new = { true, false, true } } } }).pending.trait
	assert(h and #h.hand == 2 and h.hand[2] == "firstflame" and h.tier == "bloom", "[Profile] trait hand self-check")
end

-- a stored table made whole: missing fields from the defaults (an older version reads as this one)
local function adopt(raw: any): Data
	local data = fresh()
	if typeof(raw) ~= "table" then
		return data
	end
	data.made = raw.made == true
	data.choice = if typeof(raw.choice) == "table" then raw.choice else nil
	data.style = if typeof(raw.style) == "string" then raw.style else nil
	data.thorn = if typeof(raw.thorn) == "string" then raw.thorn else nil
	data.arts = if typeof(raw.arts) == "table" then { raw.arts[1] } else {}
	data.slots = if typeof(raw.slots) == "table" then raw.slots else {}
	if typeof(raw.settings) == "table" then
		for k, v in raw.settings do
			if typeof(v) == typeof((data.settings :: any)[k]) or k == "banner" then
				(data.settings :: any)[k] = v
			elseif k == "binds" then
				(data.settings :: any).binds = require(game:GetService("ReplicatedStorage").Demo.Keybinds).clean(v) -- (optional: missing or bad is the defaults)
			end
		end
	end
	data.prog = adoptProg(raw.prog)
	if typeof(raw.death) == "table" then
		data.death = { banner = raw.death.banner == true, deaths = int(raw.death.deaths, 0, 1e6) }
	end
	data.bl = adoptBl(raw.bl) -- (a v2 save has none: an empty line and bl)
	data.line = adoptLine(raw.line, data.bl)
	-- (a save from before `best`: what this life already broke has paid its Seeds)
	data.bl.best.eye = math.max(data.bl.best.eye, #data.prog.eyes)
	data.bl.best.wall = math.max(data.bl.best.wall, data.prog.realm)
	return data -- (raw.lock is never copied)
end

do -- self-check: death adopted with caps, a missing one fresh
	local d = adopt({ death = { banner = true, deaths = -3 } })
	assert(d.death.banner and d.death.deaths == 0 and adopt({}).death.banner == false, "[Profile] death self-check")
	local v2 = adopt({ version = 2, made = true, slots = { Thorn_O1 = "thornlash" } })
	assert(v2.version == Profile.VERSION and v2.made and v2.line.race == "" and v2.bl.generation == 1, "[Profile] v2 adopt self-check")
end

-- the stored copy was written by a newer server
local function newer(old: any): boolean
	return typeof(old) == "table" and (tonumber(old.version) or 0) > Profile.VERSION
end

-- another server holds the stored copy's lock, and it is fresh
local function held(old: any): boolean
	local lock = typeof(old) == "table" and old.lock
	return typeof(lock) == "table" and lock.job ~= JOB and os.time() - (tonumber(lock.at) or 0) < STALE
end

local store: DataStore? = nil
do
	local ok, got = pcall(DataStoreService.GetDataStore, DataStoreService, STORE)
	store = if ok then got else nil
	if not ok then
		warn("[Profile] no DataStore (" .. tostring(got) .. "): memory only")
	end
end

local profiles: { [Player]: Data } = {}
local live: { [Player]: boolean } = {} -- loaded from the store, so may write to it
local dirty: { [Player]: boolean } = {}
local lastWrite: { [Player]: number } = {}
local saving: { [Player]: boolean } = {}
local open: { [number]: Player } = {} -- UserId -> whose load, play or last write this server is still in (a rejoin waits for it)
local closing = false -- (shutdown: no write takes the lock back)

local function key(player: Player): string
	return KEY .. player.UserId
end

-- tries a store call a few times, backing off; ok and result
local function retry(fn: () -> any): (boolean, any)
	local ok, result
	for attempt = 1, 4 do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		if string.find(string.lower(tostring(result)), "api", 1, true) and RunService:IsStudio() then
			warn("[Profile] Studio can't reach DataStores: turn on Game Settings > Security > Enable Studio Access to API Services. Memory only.")
			return false, result
		end
		task.wait(2 ^ attempt)
	end
	return false, result
end

function Profile.load(player: Player): Data
	if profiles[player] then
		return profiles[player]
	end
	local data = fresh()
	local why: string? = nil
	local kick: string? = nil -- (playing on would look like a wiped save, and nothing earned would be kept)
	if store and player.UserId > 0 then
		local s = store :: DataStore
		local ok, raw
		for attempt = 1, 6 do -- a locked key: 5 retries, 6 s apart (a fast rejoin waits for the old server's release)
			if player.Parent == nil then
				break
			end
			if (open[player.UserId] or player) ~= player then
				-- your last visit to this server is still being written (held() lets this server's own lock through)
				ok, why = true, "locked"
				if attempt < 6 then
					task.wait(6)
				end
				continue
			end
			open[player.UserId] = player
			ok, raw = retry(function()
				why = nil
				return s:UpdateAsync(key(player), function(old)
					if newer(old) then
						why = "newer"
						return nil
					elseif held(old) then
						why = "locked"
						return nil
					end
					local t = if typeof(old) == "table" then old else fresh()
					t.lock = { job = JOB, at = os.time() } -- (a stale lock is taken over)
					return t
				end)
			end)
			if not (ok and why == "locked") or attempt == 6 or player.Parent == nil then
				break
			end
			task.wait(6)
		end
		if ok and why == "newer" then
			-- written by a newer server: don't downgrade it
			warn("[Profile] save for " .. player.Name .. " is a newer version: memory only, nothing will be saved")
			kick = "Your save is safe, but this server runs an older version of the game. Rejoin to reach a newer one."
		elseif ok and why == "locked" then
			warn("[Profile] save for " .. player.Name .. " is held by another server: kicked")
			kick = "Your save is safe, but still open on another server. Rejoin in a minute. After a server crash it can take up to 10 minutes."
		elseif ok then
			data = adopt(raw)
			live[player] = true
			lastWrite[player] = os.clock() -- (the load wrote the lock)
		else
			warn("[Profile] load failed for " .. player.Name .. " (" .. tostring(raw) .. "): memory only, nothing will be saved")
			kick = "Your save could not be loaded. It is safe and nothing was changed. Rejoin in a minute."
		end
	end
	if not live[player] and open[player.UserId] == player then
		open[player.UserId] = nil
	end
	if kick and player.Parent and (why == "locked" or not RunService:IsStudio()) then
		player:Kick(kick)
		return data -- (never in `profiles`: no body is built and nothing can be written)
	end
	if player.Parent == nil then
		if live[player] then -- left while loading: the lock we just took is let go
			profiles[player] = data
			Profile.release(player)
		end
		return data
	end
	profiles[player] = data
	return data
end

function Profile.get(player: Player): Data?
	return profiles[player]
end

-- the player's progression, or nil (the only way other modules read it)
function Profile.prog(player: Player): any
	local data = profiles[player]
	return data and data.prog
end

-- is this player's save being written (false: memory only)
function Profile.isLive(player: Player): boolean
	return live[player] == true
end

-- releasing: the lock is let go (on leave and shutdown)
local function write(player: Player, releasing: boolean?): boolean
	-- one write at a time, but never drop a later one: it carries the newest data
	while saving[player] do
		task.wait(0.1)
	end
	local data = profiles[player]
	if not data or not live[player] or not store then
		return false
	end
	saving[player] = true
	dirty[player] = nil
	lastWrite[player] = os.clock()
	local s = store :: DataStore
	local copy: any = table.clone(data)
	local refused = false -- (retry reports ok for a cancelled UpdateAsync)
	local ok, err = retry(function()
		refused = false
		return s:UpdateAsync(key(player), function(old)
			if newer(old) or held(old) then
				refused = true
				return nil
			end
			copy.lock = if releasing or closing then nil else { job = JOB, at = os.time() }
			return copy
		end)
	end)
	saving[player] = nil
	if ok and refused then
		live[player] = nil
		warn("[Profile] lost the save lock for " .. player.Name .. ": memory only, nothing more will be saved")
		return false
	elseif not ok then
		dirty[player] = true -- try again on the next pass or on leave
		warn("[Profile] save failed for " .. player.Name .. ": " .. tostring(err))
	end
	return ok
end

-- marks a change; it is written within THROTTLE seconds (and always on leave)
function Profile.save(player: Player)
	dirty[player] = true
end

-- writes now, whatever the throttle (yields)
function Profile.flush(player: Player): boolean
	return write(player)
end

-- the player's save wiped: a fresh character (made = false), settings kept. Memory only: the caller writes it (flush)
function Profile.reset(player: Player): Data?
	local old = profiles[player]
	if not old then
		return nil
	end
	local data = fresh(old.settings)
	data.prog = old.prog -- (a new look, the same path walked)
	data.death = old.death -- (a reset never clears the Stained Banner)
	data.line, data.bl = old.line, old.bl -- (nor the bloodline)
	profiles[player] = data
	return data
end

-- the save fields a permadeath wipe keeps (copied from the old save into the fresh one): the rolls (race_lineage_plan
-- 15 answer 2: they survive the second death). The life's Grafts do not (section 10)
-- shortcut: the worn line stays worn (no bl.remembered needed yet); the wipe adds a Generation and the Rebirth Seeds (once a week)
Profile.SURVIVES = { "line", "bl" } :: { string }

local REBIRTH = 7 * 86400 -- s between Rebirth Seeds: dying on purpose must not farm them

-- permadeath: the save back to zero (prog, loadout, look, made, death), settings and SURVIVES kept. The fresh
-- profile replaces the old in one step and is written at once (yields), so no half-wiped save is ever stored.
function Profile.wipe(player: Player): Data?
	local old: any = profiles[player]
	if not old then
		return nil
	end
	local data: any = fresh(old.settings)
	for _, field in Profile.SURVIVES do
		data[field] = old[field]
	end
	data.line.grafts = {}
	-- a new life (path "" again: the choice is freed): the next Generation and, once a week, its Rebirth Seeds (9.6, 10),
	-- in the same write. Only a life that chose its path gives them (the first life had its own in freshBl)
	data.bl.generation = math.min(data.bl.generation + 1, 1e6)
	if old.prog.path ~= "" and os.time() - data.bl.rebirthAt >= REBIRTH then
		data.bl.rebirthAt = os.time()
		for layer, n in Rolls.FREE_SEEDS.rebirth do
			data.bl.seeds[layer].free = math.min(Rolls.SEEDS.cap, data.bl.seeds[layer].free + n)
		end
	end
	profiles[player] = data
	write(player)
	return data
end

-- the server is shutting down (no death counts then: the kick is not the player's doing)
function Profile.closing(): boolean
	return closing
end

function Profile.release(player: Player)
	while saving[player] do
		task.wait(0.1)
	end
	write(player, true) -- (dirty or not: it lets the lock go)
	if profiles[player] and open[player.UserId] == player then -- (no profile: its load is still on its way, and lets go itself)
		open[player.UserId] = nil
	end
	profiles[player] = nil
	live[player] = nil
	dirty[player] = nil
	lastWrite[player] = nil
end

task.spawn(function()
	while true do
		task.wait(1)
		for player in live do
			if os.clock() - (lastWrite[player] or 0) > BEAT then
				dirty[player] = true -- (the lock heartbeat)
			end
		end
		for player in dirty do
			if os.clock() - (lastWrite[player] or 0) >= THROTTLE and player.Parent and not saving[player] then
				task.spawn(write, player)
			end
		end
	end
end)

game:BindToClose(function()
	closing = true
	local left = 0
	for player in live do
		left += 1
		task.spawn(function()
			write(player, true) -- (dirty or not: it lets the lock go)
			left -= 1
		end)
	end
	local t = os.clock()
	while (left > 0 or next(saving) ~= nil) and os.clock() - t < 25 do
		task.wait(0.1)
	end
end)

return Profile
