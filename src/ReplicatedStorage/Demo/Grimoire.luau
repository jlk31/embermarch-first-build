--!strict
-- Grimoire (shared; grimoire_spec 2, 3, 7 and grimoire_spell_moves_v2 0.2): the Wakelight grimoire's data. The 21 Motor6Ds
-- (src/grim_joints.json), the uploaded track ids, which cast track a spell plays, the Blender VFX flipbooks, the book
-- foley and the spell SFX swap table. build() makes the book on a body (every client builds every book; nothing on the
-- server). Cosmetic only: no timing, tell, hitbox or damage reads anything here.
-- Ids: emb_assets/models/progression/Grimoire/uploaded_ids.json ("anims", "mesh_model", "model", "vfx_blender", "audio_book")
-- Container: ReplicatedStorage.Demo

local Grimoire = {}

-- the equip state: a Player attribute the server alone sets (Request "GrimoireEquip", ServerScriptService.Demo.Weave.equip)
Grimoire.ATTR = "Grimoire"
Grimoire.KEY = Enum.KeyCode.J -- (free on PC; Path Choice magic only)
Grimoire.READ_KEY = Enum.KeyCode.L -- (open the book and read it: DemoClient.Menu; B is Ember Breath)
assert(Grimoire.READ_KEY ~= Grimoire.KEY, "[Grimoire] READ_KEY is not KEY")

-- tier from public Star (spec 1.4): 2 -> T1, 3-4 -> T2, 5-6 -> T3, 7-8 -> T4; 0 below Star 2
function Grimoire.tierOf(star: number): number
	return if star >= 7 then 4 elseif star >= 5 then 3 elseif star >= 3 then 2 elseif star >= 2 then 1 else 0
end
Grimoire.LEAVES = { 1, 2, 3, 4 } -- leaves shown per tier (owner 12-07: fewer; each is a page lifting off the page block)

-- { motor, part0, part1, C0, C1 } (CFrame components), parents before children
local J = {
	{ "GrimoireRoot", "Torso", "Grimoire", { -3.65, -0.4, -0.5, 0.906308, 0, 0.422618, -0.422618, 0, 0.906308, 0, -1, 0 }, { 0, -0.169, 0.025, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Cover_F", "Grimoire", "Cover_F", { 0.17, -0.169, 0.025, 0.819152, 0, -0.573577, 0, 1, 0, 0.573577, 0, 0.819152 }, { -0.636, 0, -0.026, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Cover_B", "Grimoire", "Cover_B", { -0.17, -0.169, 0.025, -0.819152, 0, 0.573576, 0, -1, 0, 0.573576, 0, 0.819152 }, { -0.647, 0, -0.031, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Ring_Outer", "Grimoire", "Ring_Outer", { 0, 1.091, 0.025, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Ring_Mid", "Ring_Outer", "Ring_Mid", { 0, 0, 0, 1, 0, 0, 0, 0.866025, -0.5, 0, 0.5, 0.866025 }, { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Ring_Inner", "Ring_Mid", "Ring_Inner", { 0, 0, 0, 0.819152, -0.573577, 0, 0.573577, 0.819152, 0, 0, 0, 1 }, { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Lantern", "Ring_Inner", "Lantern", { 0.04015, 0.05734, 0.12124, 0.819152, 0.286788, -0.496732, -0.573577, 0.409576, -0.709406, 0, 0.866025, 0.5 }, { 0, 0.13145, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Leaf_1", "Grimoire", "Leaf_1", { 1.20104, 0.32849, 0.94891, -0.382683, 0.707733, 0.593858, 0.92388, 0.293153, 0.245984, 0, 0.642788, -0.766044 }, { 0, 0, -0.04, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Leaf_2", "Grimoire", "Leaf_2", { 0.49749, 1.03204, 0.84439, -0.92388, 0.293153, 0.245984, 0.382683, 0.707733, 0.593858, 0, 0.642788, -0.766044 }, { 0, 0, -0.04, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Leaf_3", "Grimoire", "Leaf_3", { -0.49749, 1.03204, 0.84439, -0.92388, -0.293153, -0.245984, -0.382683, 0.707733, 0.593858, 0, 0.642788, -0.766044 }, { 0, 0, -0.04, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Leaf_4", "Grimoire", "Leaf_4", { -1.20104, 0.32849, 0.94891, -0.382683, -0.707733, -0.593858, -0.92388, 0.293153, 0.245984, 0, 0.642788, -0.766044 }, { 0, 0, -0.04, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Leaf_5", "Grimoire", "Leaf_5", { -1.20104, -0.66649, 0.80109, 0.382683, -0.707733, -0.593858, -0.92388, -0.293153, -0.245984, 0, 0.642788, -0.766044 }, { 0, 0, -0.04, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Leaf_6", "Grimoire", "Leaf_6", { -0.49749, -1.37004, 0.90561, 0.92388, -0.293153, -0.245984, -0.382683, -0.707733, -0.593858, 0, 0.642788, -0.766044 }, { 0, 0, -0.04, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Leaf_7", "Grimoire", "Leaf_7", { 0.49749, -1.37004, 0.90561, 0.92388, 0.293153, 0.245984, 0.382683, -0.707733, -0.593858, 0, 0.642788, -0.766044 }, { 0, 0, -0.04, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Leaf_8", "Grimoire", "Leaf_8", { 1.20104, -0.66649, 0.80109, 0.382683, 0.707733, 0.593858, 0.92388, -0.293153, -0.245984, 0, 0.642788, -0.766044 }, { 0, 0, -0.04, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Flip_A1", "Grimoire", "Flip_A1", { 0.14605, -0.169, 0.19867, 0.819152, 0, -0.573577, 0, 1, 0, 0.573577, 0, 0.819152 }, { -0.225, 0, -0.006, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Flip_A2", "Flip_A1", "Flip_A2", { 0.225, 0, -0.006, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { -0.225, 0, -0.006, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Flip_B1", "Grimoire", "Flip_B1", { -0.14605, -0.169, 0.19867, -0.819152, 0, 0.573576, 0, -1, 0, 0.573576, 0, 0.819152 }, { -0.225, 0, -0.006, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Flip_B2", "Flip_B1", "Flip_B2", { 0.225, 0, -0.006, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { -0.225, 0, -0.006, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Clasp", "Cover_B", "Clasp", { 0.625, 0, -0.056, -0.965926, 0, 0.258819, 0, 1, 0, -0.258819, 0, -0.965926 }, { -0.24, 0, 0.013, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
	{ "Chain", "Grimoire", "Chain", { 0, -1.079, -0.077, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { -0.002, 0.48478, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 } },
}
Grimoire.JOINTS = J

-- uploaded Animation ids (Approved, creator 398326308)
Grimoire.ANIM = {
	GrimCast_CinderSlug = 128049669944350, GrimCast_CinderSlug_Run = 108751980770422,
	GrimCast_Dawnlance_A = 100532942191434, GrimCast_Dawnlance_A_Run = 88568195250897,
	GrimCast_Dawnlance_B = 129234249795301, GrimCast_Dawnlance_B_Run = 124752870459600,
	GrimCast_EmberMote_A = 94057237592941, GrimCast_EmberMote_A_Run = 105668212674354,
	GrimCast_EmberMote_B = 135550396018774, GrimCast_EmberMote_B_Run = 81728957176099,
	GrimCast_Glintstep = 127516177229285, GrimCast_Glintstep_Run = 106917620649803,
	GrimCast_HaloShackle = 78785397715668, GrimCast_HaloShackle_Run = 119610860674886,
	GrimCast_KilnNeedle = 111108301617697, GrimCast_KilnNeedle_Run = 110950375469872,
	GrimCast_LandStep = 115958207496414, GrimCast_LandStep_Run = 105105068470843,
	GrimCast_SunMote_A = 139935434006369, GrimCast_SunMote_A_Run = 105476641232994,
	GrimCast_SunMote_B = 92340640856722, GrimCast_SunMote_B_Run = 139014744209728,
	GrimCut = 85531309426363, GrimGutter = 120404284329957, GrimHit = 92701219404056,
	GrimIdle = 78137894414514, GrimMove = 81290070965076, GrimWake = 80262641703730, GrimSleep = 107390561287873,
	GrimRead = 84091590544530, GrimRead_M = 134147855862762, -- (12-08 r8: authored for the body book at 0.7 (DemoClient.Grimoire readDress): its centre 0.87 from the chest, the spread facing the face 0.96, 0 intersections; _M for BookView's mirrored shot)
	GrimLandStep_Book = 119723711323975,
	GrimReact_Alight = 106876492604108, GrimReact_Charcoal = 124853265717136, GrimReact_Flare = 124620526682536,
	GrimReact_Sear = 111675100289738, GrimReact_Stoke = 89943072941719, GrimReact_Tangle = 94031432487872,
	GrimReact_Wither = 105324889412936, GrimReact_Zenith = 102189774967368,
}

-- a spell's cast tracks (GrimCast_<name>, +_Run): A / B ways are picked at random, never the same one 3 times running
Grimoire.CAST = {
	ember_mote = { "EmberMote_A", "EmberMote_B" }, sun_mote = { "SunMote_A", "SunMote_B" }, cinder_slug = { "CinderSlug" },
	glintstep = { "Glintstep" }, kiln_needle = { "KilnNeedle" }, halo_shackle = { "HaloShackle" }, dawnlance = { "Dawnlance_A", "Dawnlance_B" },
}
Grimoire.RELEASE = 0.60 -- every cast track's Release marker (f18 at 30 fps)
Grimoire.RUN_SPEED = 2 -- studs/s: above it the _Run twin plays (no legs, no Root translation)
-- the TimePosition a cast track starts at so its Release lands on the windup's end (spec 3.2)
function Grimoire.startAt(windup: number): number
	return math.max(0, Grimoire.RELEASE - windup)
end

-- Blender VFX (grimoire_vfx_blender.md): 16-frame Grid4x4 sheets, 30 fps, Size 6, at GrimPage from release only
Grimoire.VFX_NAME = { ember_mote = "EmberMote", sun_mote = "SunMote", cinder_slug = "CinderSlug", glintstep = "Glintstep", kiln_needle = "KilnNeedle", halo_shackle = "HaloShackle", dawnlance = "Dawnlance" }
Grimoire.VFX = {
	CinderSlug = { 119658177979314, 124995363587691, 108323207204710, 115927278203804 },
	Dawnlance = { 85502449225772, 101567886163679, 126068678251055, 114367271470970 },
	EmberMote = { 134402242540805, 78436991732479, 102534007529750, 124424261234861 },
	Glintstep = { 86653645604723, 114273982393242, 123275364995985, 76174600286626 },
	HaloShackle = { 102712281505849, 118953181632150, 102174430463482, 79190876256273 },
	KilnNeedle = { 100150672602891, 75513601906116, 72809110637912, 97280180317506 },
	SunMote = { 123149577188266, 111008826175391, 119887806554260, 86918412428206 },
	pages = { 87468250779526, 110026141766147, 90758039399148, 139083636044227 }, -- (idle swirl, looped)
	fizzle = 114664168412500, -- (lost and misfire: no tier)
}

-- book foley (audio/book/atlas_manifest.json, 130760625187505 Approved): separate Sounds (lead default O4), name -> {start, length}
Grimoire.FOLEY_ID = 130760625187505
Grimoire.FOLEY = {
	bk_summon = { 0.0, 1.4 }, bk_stow = { 1.65, 1.1 }, bk_idle = { 4.15, 4.0 }, bk_gutter = { 24.4, 0.75 }, bk_land_step = { 25.4, 0.4 }, bk_cut = { 26.05, 0.3 },
	bk_gest_ember_mote = { 15.15, 0.95 }, bk_gest_sun_mote = { 16.35, 0.9 }, bk_gest_cinder_slug = { 17.5, 1.3 }, bk_gest_glintstep = { 19.05, 0.65 },
	bk_gest_kiln_needle = { 19.95, 1.3 }, bk_gest_halo_shackle = { 21.5, 1.15 }, bk_gest_dawnlance = { 22.9, 1.25 },
	bk_flourish_t2 = { 26.6, 1.2 }, bk_flourish_t3 = { 28.05, 1.2 }, bk_flourish_t4 = { 29.5, 1.2 },
}

-- SPELL SFX SWAP TABLE (owner S1: one windup per ROOT, a release take per spell). The new grimoire spell takes
-- (Grimoire/audio/spells/spell_base.ogg, rebuilt 2026-12-06) are NOT uploaded: the owner listens first. Until then
-- these point at the live, uploaded vfx_magic atlas (magic_base 105615004728654, 1.5 s slots). To swap: upload
-- spell_base.ogg, then set id and each {start, length} from its atlas_manifest.json (w_ember, w_sun, r_<spell>).
Grimoire.SPELL_SFX = {
	id = 105615004728654,
	windup = { ember = { 0.0, 0.55 }, sun = { 1.5, 0.55 } }, -- (per root; ends on the release catch)
	release = {
		ember_mote = { 7.5, 0.4 }, sun_mote = { 9.0, 0.4 }, cinder_slug = { 10.5, 0.6 }, glintstep = { 12.0, 0.3 },
		kiln_needle = { 13.5, 0.5 }, halo_shackle = { 15.0, 0.6 }, dawnlance = { 16.5, 0.7 },
	},
}

----- clearance (owner 2026-12-07: the floating leaves went through the book's edges) -----
-- the book's body: every part but the 8 leaves. A leaf (or a reading card) may never cut into one
Grimoire.BODY = { "Grimoire", "Cover_F", "Cover_B", "Ring_Outer", "Ring_Mid", "Ring_Inner", "Lantern", "Clasp", "Chain", "Flip_A1", "Flip_A2", "Flip_B1", "Flip_B2" }
Grimoire.CLEAR = 0.06 -- studs kept between a leaf's box and any body part's box (covers a physics step of leaf travel)
-- extra gap per stud a leaf's or body part's corner moved last step, up to 0.4 (12-07 lag model, 38 tracks + blends: 1
-- halves the one-step clips, 67 -> 34 in 11,032 steps; 2 and 3 gain nothing and cost more). The clips left were the cast
-- tracks' snap keys (a leaf jumps 0.3-0.45 studs in one step, ~0.57 s in: GrimCast_SunMote_B, GrimCast_Dawnlance_A)
Grimoire.SPEED_PAD = 1
-- (critic 12-07) no leaf moves more than SLEW studs in one 60 Hz frame against the book: a snap key is eased over the
-- next few frames here, the same as re-keying it. Timed, not counted: on Server Authority the step runs again for a
-- re-simulation (measured 12-07: 2-4 times in one frame), so a per-call cap let 0.6 through in one frame. shortcut: done at run time, not in the uploaded tracks (an animation upload
-- needs Studio's Animation Editor); re-key grim_moves.py and re-upload when the tracks are next rebuilt
Grimoire.SLEW = 0.15
local drawnAt: { [Motor6D]: { p: Vector3, t: number } } = setmetatable({}, { __mode = "k" }) :: any -- (each leaf motor's last eased spot, Grimoire part space, and when)
-- the eased spot: raw, held to within SLEW a 60th of a second (up to 2 frames' worth) of the last (nil: no last)
function Grimoire.slew(raw: Vector3, last: Vector3?, dt: number): Vector3
	if not last then
		return raw
	end
	local d = raw - last
	local cap = Grimoire.SLEW * math.clamp(dt * 60, 0, 2)
	return if d.Magnitude > cap then last + d.Unit * cap else raw
end
local SPREAD = Vector3.new(0, -0.17, 0) -- (the leaves ring this point in the Grimoire part's space: pushed straight out from it)

-- do two boxes (frame at the centre, half size) come within pad of each other? Separating axis test, 15 axes (Ericson
-- 4.4.1, no allocation: it runs thousands of times a second). On the 9 edge axes pad is not scaled down by the axis's
-- length: a little more often "hit", never less
local abs = math.abs
function Grimoire.boxesHit(a: CFrame, ha: Vector3, b: CFrame, hb: Vector3, pad: number): boolean
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = a:ToObjectSpace(b):GetComponents()
	local reach = ha.Magnitude + hb.Magnitude + pad
	if x * x + y * y + z * z > reach * reach then
		return false -- (their spheres are apart)
	end
	local a0, a1, a2, b0, b1, b2 = ha.X, ha.Y, ha.Z, hb.X, hb.Y, hb.Z
	local e = 1e-6
	local q00, q01, q02, q10, q11, q12, q20, q21, q22 = abs(r00) + e, abs(r01) + e, abs(r02) + e, abs(r10) + e, abs(r11) + e, abs(r12) + e, abs(r20) + e, abs(r21) + e, abs(r22) + e
	if abs(x) > a0 + b0 * q00 + b1 * q01 + b2 * q02 + pad or abs(y) > a1 + b0 * q10 + b1 * q11 + b2 * q12 + pad or abs(z) > a2 + b0 * q20 + b1 * q21 + b2 * q22 + pad then
		return false
	end
	if abs(x * r00 + y * r10 + z * r20) > a0 * q00 + a1 * q10 + a2 * q20 + b0 + pad or abs(x * r01 + y * r11 + z * r21) > a0 * q01 + a1 * q11 + a2 * q21 + b1 + pad
		or abs(x * r02 + y * r12 + z * r22) > a0 * q02 + a1 * q12 + a2 * q22 + b2 + pad then
		return false
	end
	return not (abs(z * r10 - y * r20) > a1 * q20 + a2 * q10 + b1 * q02 + b2 * q01 + pad
		or abs(z * r11 - y * r21) > a1 * q21 + a2 * q11 + b0 * q02 + b2 * q00 + pad
		or abs(z * r12 - y * r22) > a1 * q22 + a2 * q12 + b0 * q01 + b1 * q00 + pad
		or abs(x * r20 - z * r00) > a0 * q20 + a2 * q00 + b1 * q12 + b2 * q11 + pad
		or abs(x * r21 - z * r01) > a0 * q21 + a2 * q01 + b0 * q12 + b2 * q10 + pad
		or abs(x * r22 - z * r02) > a0 * q22 + a2 * q02 + b0 * q11 + b1 * q10 + pad
		or abs(y * r00 - x * r10) > a0 * q10 + a1 * q00 + b1 * q22 + b2 * q21 + pad
		or abs(y * r01 - x * r11) > a0 * q11 + a1 * q01 + b0 * q22 + b2 * q20 + pad
		or abs(y * r02 - x * r12) > a0 * q12 + a1 * q02 + b0 * q21 + b1 * q20 + pad)
end

-- each book part's frame in the Grimoire part's space, down its motors (C0 * Transform * C1^-1; parents first).
-- tf: a motor's Transform to use instead of its own (the next step's guess, below)
function Grimoire.localFrames(motors: { [string]: Motor6D }, tf: { [Motor6D]: CFrame }?): { [string]: CFrame }
	local out: { [string]: CFrame } = { Grimoire = CFrame.identity }
	for _, j in J do
		local m, base = motors[j[1]], out[j[2]]
		if m and base then
			out[j[3]] = base * m.C0 * (tf and tf[m] or m.Transform) * m.C1:Inverse()
		end
	end
	return out
end

-- a shown leaf that cuts into a shown body part is pushed straight out from the spread until it clears. The push is a
-- move of its motor's C0 (base: each leaf motor's own C0 from build), not of Transform: on Server Authority the joints
-- are solved from the Animator's Transform, and a Transform written after it never draws (measured 12-07). Run it every
-- frame after the Animator, as the frame is drawn (RenderStep: a 12-07 A/B found PreSimulation read a Transform a frame
-- old, 4 guard hides a window against 0, clearance 0.000 against 0.060). Returns how many leaves were pushed
-- prev: the Transforms last read, per motor (kept by the caller). The push must also clear the next step's pose, guessed
-- at the same speed: the joints are solved once more before the next read (a re-simulated step), so a push for this
-- pose alone lags a fast leaf by a step (measured 12-07). A jump (a track starting) is not guessed
function Grimoire.clearLeaves(motors: { [string]: Motor6D }, parts: { [string]: BasePart }, base: { [string]: CFrame }, prev: { [Motor6D]: CFrame }?): number
	local f = Grimoire.localFrames(motors)
	local nextT: { [Motor6D]: CFrame }? = nil
	local moved: { [Motor6D]: number } = {}
	local turned: { [Motor6D]: number } = {}
	if prev then
		nextT = {}
		for _, m in motors do
			local t, p = m.Transform, prev[m]
			local step = if p then p:Inverse() * t else CFrame.identity
			local _, angle = step:ToAxisAngle()
			moved[m], turned[m] = step.Position.Magnitude, math.abs(angle) -- (how far the joint just went)
			;(nextT :: any)[m] = if step.Position.Magnitude < 0.3 and math.abs(angle) < 0.5 then t * step else t
			prev[m] = t
		end
	end
	local fNext = if nextT then Grimoire.localFrames(motors, nextT) else nil
	local halves: { [string]: Vector3 } = {}
	local bodyMove: { [string]: number } = {} -- (how far a body part's far corner just went on its own joint)
	for _, b in Grimoire.BODY do
		local p = parts[b]
		if p and p.LocalTransparencyModifier < 1 then -- (a hidden part is not there to cut into)
			halves[b] = p.Size / 2
			local bm = motors[b]
			bodyMove[b] = if bm then (moved[bm] or 0) + (turned[bm] or 0) * halves[b].Magnitude else 0
		end
	end
	local pushed = 0
	for n = 1, 8 do
		local name = "Leaf_" .. n
		local m, leaf, c0 = motors[name], parts[name], base[name]
		if m and not (leaf and leaf.LocalTransparencyModifier < 1) then
			drawnAt[m] = nil
		end
		local lf = m and c0 and c0 * m.Transform * m.C1:Inverse() -- (the leaf as the Animator puts it)
		local lfNext = m and c0 and nextT and c0 * nextT[m] * m.C1:Inverse()
		if m and lf and leaf and leaf.LocalTransparencyModifier < 1 then
			local half = leaf.Size / 2
			-- a fast pair keeps a wider gap: the guess misses a turn or a track's start (a blend), so the gap carries it
			local leafMove = (moved[m] or 0) + (turned[m] or 0) * half.Magnitude
			local function cuts(off: Vector3): boolean
				for k = 1, if fNext then 2 else 1 do
					local at, frames = if k == 1 then lf + off else (lfNext :: CFrame) + off, if k == 1 then f else fNext :: any
					for b, hb in halves do
						local bf = frames[b]
						if bf and Grimoire.boxesHit(at, half, bf, hb, Grimoire.CLEAR + math.min(Grimoire.SPEED_PAD * (leafMove + bodyMove[b]), 0.4)) then
							return true
						end
					end
				end
				return false
			end
			local off = Vector3.zero
			if cuts(Vector3.zero) then
				local d = lf.Position - SPREAD
				d = if d.Magnitude > 1e-3 then d.Unit else Vector3.zAxis
				-- (warm start from the last push: kept while it clears and 80% of it would not, so most steps cost 3 tests)
				local prev = (m.C0.Position - c0.Position).Magnitude
				local lo, hi, steps = 0, math.max(prev, 0.25), 6
				if prev > 0.01 and not cuts(d * prev) then
					if cuts(d * prev * 0.8) then
						lo, hi, steps = prev * 0.8, prev, 0
					else
						hi, steps = prev * 0.8, 5
					end
				end
				while steps > 0 and hi < 4 and cuts(d * hi) do
					lo, hi = hi, hi * 2
				end
				for _ = 1, steps do -- (hi is always a clear push: the search only ever lowers it to a clear one)
					local mid = (lo + hi) / 2
					if cuts(d * mid) then
						lo = mid
					else
						hi = mid
					end
				end
				off = d * hi
				pushed += 1
			end
			-- (eased: a snap key or a push's jump comes SLEW a frame, unless the eased spot is inside CLEAR of the body this
			-- frame. The speed pad and next-frame guess above stay for the push; on the ease they refused most eases, 12-07)
			local fp, now = lf.Position + off, os.clock()
			local last = if prev then drawnAt[m] else nil
			local function near(o: Vector3): boolean
				for b, hb in halves do
					local bf = f[b]
					if bf and Grimoire.boxesHit(lf + o, half, bf, hb, Grimoire.CLEAR) then
						return true
					end
				end
				return false
			end
			if last then
				local e = Grimoire.slew(fp, last.p, now - last.t)
				if (e - fp).Magnitude > 1e-4 and not near(off + e - fp) then
					off += e - fp
				end
			end
			drawnAt[m] = { p = lf.Position + off, t = now }
			local want = CFrame.new(off) * c0
			if m.C0 ~= want then
				m.C0 = want
			end
		end
	end
	return pushed
end

local function cf(t: { number }): CFrame
	return CFrame.new(table.unpack(t))
end

-- the book on a body (R6 Torso): a clone of the template and its 21 Motor6Ds in the body's Model "Grimoire". Returns it
function Grimoire.build(character: Model, template: Model): Model?
	local torso = character:FindFirstChild("Torso") :: BasePart?
	if not torso then
		return nil
	end
	local book = template:Clone()
	book.Name = "GrimoireBook"
	local parts: { [string]: BasePart } = { Torso = torso }
	for _, p in book:GetChildren() do
		if p:IsA("BasePart") then
			parts[p.Name] = p
			p.Anchored, p.Massless, p.CanCollide, p.CanQuery, p.CanTouch = false, true, false, false, false
		end
	end
	for _, j in J do
		local p0, p1 = parts[j[2]], parts[j[3]]
		local m = Instance.new("Motor6D")
		m.Name = j[1]
		m.C0, m.C1 = cf(j[4]), cf(j[5])
		m.Part0, m.Part1 = p0, p1
		-- (12-07) the root joint lives in the book, not the Torso: it goes with the book (a dropped book left it behind) and
		-- the client finds it with the book's own motors (its carry/draw/read pose moves this C0)
		m.Parent = if j[2] == "Torso" then p1 else p0
		p1.CFrame = p0.CFrame * m.C0 * m.C1:Inverse()
	end
	book.Parent = character
	return book
end

do -- self-check: 21 motors, every tier maps, the cast start lands Release on the windup
	assert(#J == 21, "[Grimoire] 21 joints")
	local t = Grimoire.tierOf
	assert(t(1) == 0 and t(2) == 1 and t(3) == 2 and t(4) == 2 and t(5) == 3 and t(6) == 3 and t(7) == 4 and t(8) == 4, "[Grimoire] tierOf")
	assert(math.abs(Grimoire.startAt(0.55) - 0.05) < 1e-9 and Grimoire.startAt(0.9) == 0, "[Grimoire] startAt")
	local s = Grimoire.slew
	assert(s(Vector3.new(1, 0, 0), nil, 0) == Vector3.new(1, 0, 0) and math.abs(s(Vector3.new(1, 0, 0), Vector3.zero, 1 / 60).X - 0.15) < 1e-5
		and s(Vector3.new(1, 0, 0), Vector3.zero, 0).Magnitude < 1e-5 and (s(Vector3.new(0.1, 0, 0), Vector3.zero, 1 / 60) - Vector3.new(0.1, 0, 0)).Magnitude < 1e-5, "[Grimoire] slew")
	local one = Vector3.one / 2
	assert(Grimoire.boxesHit(CFrame.new(), one, CFrame.new(0.9, 0, 0), one, 0) and not Grimoire.boxesHit(CFrame.new(), one, CFrame.new(1.1, 0, 0), one, 0)
		and not Grimoire.boxesHit(CFrame.new(), one, CFrame.new(1.3, 1.3, 0) * CFrame.Angles(0, 0, math.pi / 4), one, 0)
		and Grimoire.boxesHit(CFrame.new(), one, CFrame.new(1.05, 0, 0), one, 0.1), "[Grimoire] boxesHit")
	for _, ways in Grimoire.CAST do
		for _, w in ways do
			assert(Grimoire.ANIM["GrimCast_" .. w] and Grimoire.ANIM["GrimCast_" .. w .. "_Run"], "[Grimoire] cast " .. w)
		end
	end
end

return Grimoire
