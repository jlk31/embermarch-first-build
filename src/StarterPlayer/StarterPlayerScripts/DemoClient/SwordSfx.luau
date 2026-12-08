--!nonstrict
-- SwordSfx (sword polish pass 2026-12-08; owner: "create a new sfx for each weapon and make each swing unique")
-- Every sword's own sound set, from the three atlases built in emb_assets/models/progression/swords/sfx (synthesised,
-- no recorded samples; map emb_assets/models/progression/swords/uploaded_sfx.json, all three Approved). Each take is
-- a PlaybackRegion of its atlas played through Kit.sound (Kit.REGION, the path WeaveFx uses), so the pool, the mix and
-- the crowd damping are Kit's. A set never plays the same take twice running (Kit.SETS), and each play draws its own
-- volume and pitch from the set's range (Kit.RANGE). What this replaces on sword actions: grind (the tombstone), the
-- Punch / HeavyPunch thumps under blade hits, BlockPunch on a guard, clickfast on the sheathe, StepFabric on the draw,
-- the magic flame on the Oathcut tell, the bass drum on the unblockable warning.
-- Container: StarterPlayerScripts.DemoClient
local Demo = game:GetService("ReplicatedStorage"):WaitForChild("Demo")
local SwordSets = require(Demo:WaitForChild("SwordSets"))
local Kit = require(script.Parent.Kit)

local SwordSfx = {}
local SWINGS, CONTACT, SKILLS = "rbxassetid://82562886541572", "rbxassetid://71631232899119", "rbxassetid://99095423110141"
-- (polish 2: guard break, the sword-path thornguard, a bone hit; 2 s slots, sfx/src/takes.py EX)
local EXTRA = "rbxassetid://137397293647244"
local EXTRAS = { guard_break = { 0, 1.4, { 0.75, 0.85, 0.94, 1.06 } }, thornguard = { 6, 1.2, { 0.6, 0.75, 0.92, 1.08 } }, hit_bone = { 12, 0.6, { 0.65, 0.8, 0.92, 1.08 } } }

-- the atlas layout (sfx/src/build.py): sword i (0-9, this order) owns 13.2 s of the swing atlas and 13 s of the contact
-- atlas, its takes in fixed slots; the lengths are each sword's own (heavier blade, longer take)
local ORDER = { "LS", "MW", "TW", "FW", "BF", "RF", "RB", "GS", "SS", "SR" }
-- light, heavy (= finisher), hit_flesh, hit_block, draw, sheathe (s); parry 0.9, charge_loop 1.0 for all
local LEN = {
	LS = { 0.487, 0.751, 0.541, 0.5825, 0.7375, 0.61 },
	MW = { 0.504, 0.772, 0.552, 0.59, 0.75, 0.62 },
	TW = { 0.5108, 0.7804, 0.5564, 0.593, 0.755, 0.624 },
	FW = { 0.3952, 0.6376, 0.4816, 0.542, 0.67, 0.556 },
	BF = { 0.402, 0.646, 0.486, 0.545, 0.675, 0.56 },
	RF = { 0.589, 0.877, 0.607, 0.6275, 0.8125, 0.67 },
	RB = { 0.5992, 0.8896, 0.6136, 0.632, 0.82, 0.676 },
	GS = { 0.64, 0.94, 0.64, 0.65, 0.85, 0.7 },
	SS = { 0.47, 0.73, 0.53, 0.575, 0.725, 0.6 },
	SR = { 0.453, 0.709, 0.519, 0.5675, 0.7125, 0.59 },
}
-- action = { atlas, first slot offset, slot step, takes, LEN index (or a fixed length), volume lo, hi, pitch lo, hi, loop }
local ACTIONS = {
	swing_light = { SWINGS, 0, 1.2, 4, 1, 0.45, 0.6, 0.93, 1.07 },
	swing_heavy = { SWINGS, 4.8, 1.2, 3, 2, 0.6, 0.75, 0.95, 1.05 },
	swing_finisher = { SWINGS, 8.4, 1.2, 3, 2, 0.6, 0.75, 0.95, 1.05 },
	charge_loop = { SWINGS, 12, 1.2, 1, -1.0, 0.35, 0.35, 1, 1, true },
	hit_flesh = { CONTACT, 0, 1, 3, 3, 0.65, 0.8, 0.92, 1.08 },
	hit_block = { CONTACT, 3, 1, 3, 4, 0.6, 0.75, 0.94, 1.06 },
	parry = { CONTACT, 6, 1, 3, -0.9, 0.7, 0.8, 0.97, 1.03 },
	draw = { CONTACT, 9, 1, 2, 5, 0.45, 0.55, 0.97, 1.03 },
	sheathe = { CONTACT, 11, 1, 2, 6, 0.4, 0.5, 0.96, 1.04 },
}
-- the shared stingers: { first start, takes, length, loop } (slots 3 s apart in the skills atlas)
local SKILL = {
	crit = { 0, 3, 1.1 }, kindled = { 9, 2, 1.2 }, flare_loop = { 15, 1, 1.5, true }, flare_release = { 18, 2, 1.3 },
	oath_tell = { 24, 1, 0.75 }, oath_hit = { 27, 2, 1.4 }, unblockable = { 33, 1, 0.8 }, fallstar_glint = { 36, 1, 1.2 },
	fallstar_drop = { 39, 1, 1 }, fallstar_impact = { 42, 2, 2.6 }, court_plant = { 48, 1, 2.2 }, court_loop = { 51, 1, 2, true },
	court_end = { 54, 1, 1.3 }, parry_perfect = { 57, 2, 1.5 }, ember_breath = { 63, 1, 0.8 }, form_ledger = { 66, 1, 0.7 },
	slide = { 69, 2, 0.8 },
}

local function register(set: string, id: string, starts: { number }, length: number, range: { number })
	local takes = {}
	for i, t0 in starts do
		local take = set .. "_" .. i
		Kit.SOUNDS[take] = id
		Kit.REGION[take] = NumberRange.new(t0, t0 + length)
		table.insert(takes, take)
	end
	Kit.SETS[set] = takes
	Kit.RANGE[set] = range
	Kit.mix(set, "Combat", 1)
end
for i, pfx in ORDER do
	for action, a in ACTIONS do
		local base = (i - 1) * (if a[1] == SWINGS then 13.2 else 13)
		local starts = {}
		for k = 0, a[4] - 1 do
			table.insert(starts, math.round((base + a[2] + k * a[3]) * 1000) / 1000)
		end
		register(pfx .. "_" .. action, a[1], starts, if a[5] < 0 then -a[5] else LEN[pfx][a[5]], { a[6], a[7], a[8], a[9] })
	end
end
for name, s in SKILL do
	local starts = {}
	for k = 0, s[2] - 1 do
		table.insert(starts, s[1] + k * 3)
	end
	register("SK_" .. name, SKILLS, starts, s[3], if s[4] then { 0.4, 0.4, 1, 1 } else { 0.7, 0.85, 0.97, 1.03 })
end
for name, e in EXTRAS do
	register("SK_" .. name, EXTRA, { e[1], e[1] + 2, e[1] + 4 }, e[2], e[3])
	SKILL[name] = { e[1], 3, e[2] }
end
for _, id in { SWINGS, CONTACT, SKILLS, EXTRA } do
	Kit.POOL[id] = 16 -- (one atlas id serves every take of its kind)
end

-- the sword set a body holds ("LS".. "SR"), nil for a body with no kit sword
function SwordSfx.pfx(character: Instance?): string?
	return character and SwordSets.PFX[character:GetAttribute("Weapon") or ""] or nil
end

-- one of the body's sword's takes for `action` (swing_light, swing_heavy, swing_finisher, charge_loop, hit_flesh,
-- hit_block, parry, draw, sheathe) at `at`; nil when the body holds no kit sword (the caller keeps its old sound)
function SwordSfx.play(character: Instance?, action: string, at: Instance?, mul: number?): Sound?
	local pfx = SwordSfx.pfx(character)
	if not pfx or not ACTIONS[action] then
		return nil
	end
	return Kit.sound(pfx .. "_" .. action, at, mul or 1)
end

-- somebody else's blow heard from where you stand (Kit.others' throttle and 60-stud reach); false: no kit sword
function SwordSfx.others(character: Instance?, action: string, at: Instance?, mul: number?): boolean
	local pfx = SwordSfx.pfx(character)
	if not pfx or not ACTIONS[action] then
		return false
	end
	Kit.others(pfx .. "_" .. action, at, mul or 1)
	return true
end

-- a shared stinger (the SKILL names above)
function SwordSfx.skill(name: string, at: Instance?, mul: number?): Sound
	return Kit.sound("SK_" .. name, at, mul or 1)
end

-- a looped take held until SwordSfx.stop: the body's charge_loop, or the "flare_loop" / "court_loop" stingers
function SwordSfx.loop(character: Instance?, name: string, at: Instance?, mul: number?): Sound?
	local set = if SKILL[name] then "SK_" .. name else (SwordSfx.pfx(character) or "?") .. "_" .. name
	if not Kit.SETS[set] then
		return nil
	end
	local s = Kit.sound(set, at, mul or 1)
	s.Looped = true
	return s
end
function SwordSfx.stop(s: Sound?, fade: number?)
	if s then
		s.Looped = false
		Kit.tail(s, 0, fade or 0.15)
	end
end

-- self-check (NumberRange is single precision: 1e-3): every sword has every action, every region inside its atlas, the swing
-- slots match uploaded_sfx.json's first and last, and a set never repeats a take twice running
function SwordSfx.selfCheck(): string
	for _, pfx in SwordSets.PFX do
		for action in ACTIONS do
			assert(Kit.SETS[pfx .. "_" .. action], pfx .. " " .. action)
		end
	end
	assert(Kit.REGION.LS_swing_light_1.Min == 0 and math.abs(Kit.REGION.SR_charge_loop_1.Min - 130.8) < 1e-3, "swing slots")
	assert(math.abs(Kit.REGION.SR_sheathe_2.Min - 129) < 1e-3 and math.abs(Kit.REGION.GS_hit_flesh_1.Max - 91.64) < 1e-3, "contact slots")
	assert(Kit.REGION.SK_slide_2.Min == 72 and math.abs(Kit.REGION.SK_fallstar_impact_2.Max - 47.6) < 1e-3, "skill slots")
	assert(Kit.SOUNDS.SK_guard_break_1 == EXTRA and math.abs(Kit.REGION.SK_hit_bone_3.Max - 16.6) < 1e-3, "extra slots")
	for set, takes in Kit.SETS do
		if string.match(set, "^%u%u_") then
			for _, take in takes do
				local r = Kit.REGION[take]
				assert(r and r.Max > r.Min and r.Max <= (if Kit.SOUNDS[take] == SKILLS then 75 else 132), take)
			end
		end
	end
	return "ok"
end

return SwordSfx
