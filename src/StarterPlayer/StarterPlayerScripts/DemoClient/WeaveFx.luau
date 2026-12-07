--!nonstrict
-- WeaveFx (client; vfx_spec 2-4, VFX-B): every magic look and sound, moved out of DemoClient.Weave (which keeps input
-- and calls tell/release/react/lost/bind/cut here). Two layers: the TELL a defender reads (drawn by the tell* builders,
-- which take no tier: the same shape, size, colour, light and loudness at every tier) and the FLOURISH (tier 1-4 from
-- the caster's public Star on the magic path; a Wall draws its own realm). Everything is pooled under the camera.
-- Assets: emb_assets/vfx_magic/uploaded_ids.json (all ours, generated). Mesh templates: ReplicatedStorage.Demo.Assets.VFX.Magic
-- Container: StarterPlayer.StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local Shared = require(Demo:WaitForChild("Weave"))
local LIGHT = require(Demo:WaitForChild("DemoConfig")).FX.light
local Kit = require(script.Parent.Kit)
local CameraRig = require(script.Parent.CameraRig)
local Rubble = require(script.Parent.Debris) -- (the pooled chunks)
local Ui = Kit.Ui
local MESH = Demo:WaitForChild("Assets"):WaitForChild("VFX"):WaitForChild("Magic")

local WeaveFx = {}
local player = Players.LocalPlayer
local N = Shared.N
local FLAT = Vector3.new(1, 0, 1)
local SEQ = NumberSequence.new
local KP = NumberSequenceKeypoint.new

-- tell colours (fixed, today's) and the flourish palette (1: colour logic)
local ROOT_COLOR = { ember = Color3.fromRGB(255, 120, 48), sun = Color3.fromRGB(255, 206, 110), thorn = Color3.fromRGB(92, 74, 46) }
WeaveFx.ROOT_COLOR = ROOT_COLOR
local HEARTH = Color3.fromRGB(214, 196, 140)
local ASH = Color3.fromRGB(90, 84, 80)
local WHITE = Color3.new(1, 1, 1)
local STAR, VIOLET = Color3.fromRGB(190, 210, 255), Color3.fromRGB(150, 130, 220)
local ACCENT = { -- [root][tier]
	ember = { Color3.fromRGB(255, 160, 70), Color3.fromRGB(255, 196, 120), Color3.fromRGB(240, 150, 130), STAR },
	sun = { Color3.fromRGB(255, 206, 110), Color3.fromRGB(255, 232, 180), Color3.fromRGB(245, 232, 200), STAR },
}

-- image / audio ids (uploaded_ids.json, all Approved)
WeaveFx.ART = {
	ember_lick = 71274950187412, impact_burst = 119020759169107, ash_smoke = 75722298095419, sun_glint = 101338516615159,
	spark_streak = 121042910547963, star_mote = 75067120003578, trail_ember = 94242897278226, trail_rune = 138498275732612,
	ray_sheath = 103953257921820, ray_sun_sheath = 77529443974449, chain_link = 116245588069879, wing_light = 101135978629603,
	skyfall = 121652176866944, -- (tx_skyfall_thread_beam: the thread cut for Beams)
	hearth_disc = 73393810907918, rims_a = 107341869709015, rims_b = 94468524030465, rune_circle = 134786800292769,
	sigils = 96062656714104, shockring = 135402351105722, scorch = 92304662414642, charcoal = 89405578918185,
	zenith_ring = 84720212605062, screen_edge = 110946105190271,
	magic_base = 105615004728654, magic_tier = 71725411176553,
}
local ART = WeaveFx.ART
local HOT = tonumber(string.match(Kit.ART.ember, "%d+")) :: number -- (the white glow sprite: a hot core tints it)
local function img(n: number): string
	return "rbxassetid://" .. n
end

-- the tell numbers (2.1): the same at every tier; checked against the shared rows below
WeaveFx.TELL = { ball = { 0.2, 0.45 }, core = 0.45, glowT = 0.75, trail = 0.15, line = 0.3, lineLife = 0.3, bind = 2.5, landing = 4,
	zenith = { 5, 0.6 }, charcoal = { 6, 3 }, alight = { 8, 0.3 }, flare = 10 }
local TELL = WeaveFx.TELL

----- sound: two atlases (audio/atlas_manifest.json), played through Kit.sound with a PlaybackRegion -----
local BASE = { -- slot i starts at (i - 1) x 1.5 s in magic_base
	{ "w_ember", 0.55 }, { "w_sun", 0.55 }, { "l_ember_mote", 1 }, { "l_sun_mote", 1 }, { "l_cinder_slug", 1 }, { "r_ember_mote", 0.4 },
	{ "r_sun_mote", 0.4 }, { "r_cinder_slug", 0.6 }, { "r_glint_depart", 0.3 }, { "r_kiln_needle", 0.5 }, { "r_halo_shackle", 0.6 },
	{ "r_dawnlance", 0.7 }, { "i_ember_mote", 0.7 }, { "i_sun_mote", 0.6 }, { "i_cinder_slug", 1.2 }, { "i_kiln_needle", 0.6 },
	{ "i_dawnlance", 0.9 }, { "i_glint_land", 0.3 }, { "i_halo_clasp", 0.5 }, { "i_halo_cut", 0.5 }, { "x_stoke", 0.8 }, { "x_alight", 0.9 },
	{ "x_flare", 0.5 }, { "x_charcoal", 1.2 }, { "x_tangle", 0.8 }, { "x_sear", 0.8 }, { "x_wither", 1 }, { "x_zenith_tell", 0.6 },
	{ "x_zenith", 1.2 }, { "x_fizzle", 0.4 }, { "u_click", 0.1 }, { "u_grasped", 1.5 },
}
for i, t in BASE do
	local at = (i - 1) * 1.5
	Kit.SOUNDS[t[1]] = img(ART.magic_base)
	Kit.REGION[t[1]] = NumberRange.new(at, at + t[2])
	Kit.mix(t[1], if string.sub(t[1], 1, 2) == "u_" then "Ui" else "Combat", 1)
	local pre = string.sub(t[1], 1, 2)
	if pre == "w_" or pre == "l_" or pre == "r_" or t[1] == "i_glint_land" or t[1] == "i_halo_clasp" or t[1] == "i_halo_cut" or t[1] == "x_zenith_tell" then
		Kit.NOCROWD[t[1]] = true -- (a tell: a second caster's is as loud as the first's)
	end
end
Kit.POOL[img(ART.magic_base)], Kit.POOL[img(ART.magic_tier)] = 16, 8 -- (every take shares these two ids)
do -- tier takes: slot 3.0 s in magic_tier, t2 t3 t4 x (ember release, ember impact, sun release, sun impact); pre-mixed
	local k = 0
	for tier, len in { [2] = 1.2, [3] = 2.0, [4] = 2.8 } do
		for j, what in { "ember_release", "ember_impact", "sun_release", "sun_impact" } do
			local name = `t{tier}_{what}`
			local at = ((tier - 2) * 4 + j - 1) * 3
			Kit.SOUNDS[name] = img(ART.magic_tier)
			Kit.REGION[name] = NumberRange.new(at, at + len)
			Kit.mix(name, "MagicFlourish", 0.7)
			k += 1
		end
	end
	assert(k == 12 and Kit.REGION.t4_sun_impact.Min == 33 and Kit.REGION.x_stoke.Min == 30 and Kit.REGION.u_grasped.Min == 46.5, "[WeaveFx] atlas map")
end
do -- (critic 12-07) the cataclysm's own names, so Kit.sound's same-breath 0.3x rule never eats them under the T4 boom:
	-- its sub boom, and its crack (the Kiln Needle's impact take, re-pitched); both in Scene, so the hush never ducks them
	Kit.SOUNDS.boom_cata = Kit.SOUNDS.boom
	Kit.mix("boom_cata", "Scene", 1)
	Kit.SOUNDS.cata_crack = img(ART.magic_base)
	Kit.REGION.cata_crack = Kit.REGION.i_kiln_needle
	Kit.mix("cata_crack", "Scene", 1)
end
local REL = { ember_mote = "r_ember_mote", sun_mote = "r_sun_mote", cinder_slug = "r_cinder_slug", glintstep = "r_glint_depart", kiln_needle = "r_kiln_needle", halo_shackle = "r_halo_shackle", dawnlance = "r_dawnlance" }
do -- (grimoire G-B, owner S1) the windup per root and the release per spell come from Grimoire.SPELL_SFX, the table to swap ids in
	local SFX = require(Demo:WaitForChild("Grimoire")).SPELL_SFX
	local function reg(name: string, t: { number })
		Kit.SOUNDS[name] = img(SFX.id)
		Kit.REGION[name] = NumberRange.new(t[1], t[1] + t[2])
		Kit.mix(name, "Combat", 1)
		Kit.NOCROWD[name] = true -- (a tell)
	end
	for root, t in SFX.windup do
		reg("spell_w_" .. root, t)
	end
	for id, t in SFX.release do
		reg("spell_r_" .. id, t)
		REL[id] = "spell_r_" .. id
	end
	Kit.POOL[img(SFX.id)] = math.max(Kit.POOL[img(SFX.id)] or 0, 16)
end
local IMP = { ember_mote = "i_ember_mote", sun_mote = "i_sun_mote", cinder_slug = "i_cinder_slug", kiln_needle = "i_kiln_needle", dawnlance = "i_dawnlance" }
local LOOP = { ember_mote = "l_ember_mote", sun_mote = "l_sun_mote", cinder_slug = "l_cinder_slug" }
local MESH_OF = { ember_mote = "m_ember_tongue", sun_mote = "m_sun_cage", cinder_slug = "m_slug_coal" }

----- tier (2): Star on the magic path; a Wall draws its own realm for everyone in it -----
function WeaveFx.tierOf(star: number): number
	return if star >= 7 then 4 elseif star >= 5 then 3 elseif star >= 3 then 2 elseif star >= 2 then 1 else 0
end
local function wallRealm(p: Player?): number?
	local key = p and p:GetAttribute("InTrial")
	local n = typeof(key) == "string" and tonumber(string.match(key, "%.t(%d)$"))
	return n and math.max(2, n) or nil
end
function WeaveFx.tierFor(character: Instance): number
	local p = Players:GetPlayerFromCharacter(character)
	-- (a Wall foe has no player: it draws the Wall the watcher is in)
	return WeaveFx.tierOf(wallRealm(p or player) or Shared.realm(p))
end

local function reduced(): boolean
	return GuiService.ReducedMotionEnabled
end
local UGS = UserSettings():GetService("UserGameSettings")
local function quality(): number
	local q = UGS.SavedQualityLevel.Value -- (0: automatic)
	return if q == 0 then 1 else math.max(0.3, q / 10)
end

local function rootOf(id: string): string
	local row = Shared.BY[id]
	return if row then (if row.sear then "sun" else row.roots[1]) else "thorn"
end
local function colorOf(id: string): Color3
	return ROOT_COLOR[rootOf(id)]
end
WeaveFx.colorOf = colorOf

----- pools (3.1): nothing made per cast after warm-up -----
local HIDE = CFrame.new(0, 1e4, 0)
local fxFolder: Folder? = nil
local function folder(): Folder
	if not fxFolder or not fxFolder.Parent then
		local f = Instance.new("Folder")
		f.Name = "WeaveFx"
		f.Parent = workspace.CurrentCamera
		fxFolder = f
	end
	return fxFolder :: Folder
end
local function newPart(): BasePart
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CFrame = HIDE
	p.Parent = folder()
	return p
end
local rigPart: BasePart? = nil -- (Beams, sound points and sigils hang off one still part at the origin)
local function rig(): BasePart
	if not rigPart or not rigPart.Parent then
		rigPart = newPart()
		rigPart.Transparency = 1
		rigPart.CFrame = CFrame.identity
	end
	return rigPart :: BasePart
end

local pools: { [string]: { Instance } } = {}
local busy: { [Instance]: number } = {}
local killed: { [Instance]: boolean } = {}
local serial = 0
local function take(kind: string, make: () -> Instance): any
	local list = pools[kind]
	if not list then
		list = {}
		pools[kind] = list
	end
	local x = table.remove(list)
	while x and not x.Parent do
		x = table.remove(list)
	end
	x = x or make()
	serial += 1
	busy[x], killed[x] = serial, nil
	return x
end
local function hide(x: Instance)
	if x:IsA("BasePart") then
		local t = x:FindFirstChildOfClass("Trail")
		if t then -- (off before the jump: a live Trail would draw a line up to HIDE)
			t.Enabled = false
			t:Clear()
		end
		x.CFrame = HIDE
	elseif x:IsA("Beam") then
		x.Enabled = false
	elseif x:IsA("Attachment") then
		local g = x:FindFirstChildOfClass("BillboardGui")
		if g then
			g.Enabled = false
		end
	end
end
local function give(kind: string, x: Instance, after: number)
	local token = busy[x]
	task.delay(after, function()
		if busy[x] == token then
			busy[x] = nil
			hide(x)
			table.insert(pools[kind], x)
		end
	end)
end
-- a new tell from the same caster ends that caster's live flourishes at once (2.2)
local owned: { [Instance]: { any } } = setmetatable({}, { __mode = "k" }) :: any
local function own(c: Instance, x: Instance)
	local l = owned[c] or {}
	owned[c] = l
	table.insert(l, { x, busy[x] })
end
local function kill(c: Instance)
	for _, e in owned[c] or {} do
		if busy[e[1]] == e[2] then
			killed[e[1]] = true
			hide(e[1])
		end
	end
	owned[c] = nil
end

-- step(a 0..1, dt) every frame for `life` s; returns a stop
local function animate(life: number, step: (number, number) -> ()): () -> ()
	local t0 = os.clock()
	local c
	c = RunService.RenderStepped:Connect(function(dt)
		local a = math.min(1, (os.clock() - t0) / life)
		step(a, dt)
		if a >= 1 then
			c:Disconnect()
		end
	end)
	return function()
		c:Disconnect()
	end
end

-- a pooled plain part (Weave's old part(), now reused)
local function part(props: any, life: number): BasePart
	local p = take("part", newPart)
	p.Shape, p.Material, p.Size, p.Color, p.Transparency = Enum.PartType.Block, Enum.Material.Neon, Vector3.one, WHITE, 0
	for k, v in props do
		(p :: any)[k] = v
	end
	give("part", p, life)
	return p
end
local function mesh(name: string, life: number): BasePart
	local m = take("mesh:" .. name, function()
		local c = MESH[name]:Clone()
		c.Parent = folder()
		return c
	end)
	give("mesh:" .. name, m, life)
	return m
end
local function point(at: Vector3): Attachment -- a place a sound plays from
	local a = take("pt", function()
		local a = Instance.new("Attachment")
		a.Parent = rig()
		return a
	end)
	a.Position = at
	give("pt", a, 3)
	return a
end

-- has the client fetched this content yet (a tell mesh or image falls back to plain parts until it has)
local function ready(id: string): boolean
	return ContentProvider:GetAssetFetchStatus(id) == Enum.AssetFetchStatus.Success
end

----- flourish budget (3.4) -----
local live = { p = 0, b = 0 }
local function counted(key: string, n: number, life: number)
	live[key] += n
	task.delay(life, function()
		live[key] -= n
	end)
end
WeaveFx.live, WeaveFx.counted = live, counted -- (the grimoire's flourish counts in the same caps)
local function lodOf(at: Vector3, c: Instance): number
	if c == player.Character then
		return 1
	end
	local d = (at - workspace.CurrentCamera.CFrame.Position).Magnitude
	return if d > 120 then 0 elseif d > 60 then 0.5 else 1
end
-- the tier this cast's flourish draws at (0: tells only), and its particle share
local function castTier(c: Instance, at: Vector3): (number, number)
	local k = lodOf(at, c)
	if k == 0 then
		return 0, 0
	end
	local tier = WeaveFx.tierFor(c)
	if live.p > 400 or live.b > 12 then
		tier = math.min(tier, 1)
	end
	return tier, k
end
-- the impact's size per tier (flourish only: the tell and the hit radius never change)
local POW = { [0] = 1, 1, 1.35, 1.8, 2.4 }

----- particles: flourish only (rates drop with quality; tells never live here) -----
local PFX = {
	lick = function(e, s)
		e.Texture = img(ART.ember_lick)
		e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid8x8, Enum.ParticleFlipbookMode.OneShot
		e.Lifetime, e.Speed, e.Acceleration, e.Drag = NumberRange.new(0.35, 0.55), NumberRange.new(1, 4), Vector3.new(0, 5, 0), 2
		e.Size = SEQ(0.9 * s, 0.5 * s)
		e.RotSpeed = NumberRange.new(-60, 60)
	end,
	burst = function(e, s)
		e.Texture = img(ART.impact_burst)
		e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid8x8, Enum.ParticleFlipbookMode.OneShot
		e.Lifetime, e.Speed = NumberRange.new(0.25), NumberRange.new(0)
		e.Size = SEQ(s)
		e.Transparency = SEQ(0.1, 0.4)
	end,
	spark = function(e, s)
		e.Texture = img(ART.spark_streak)
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = SEQ(1.2)
		e.Lifetime, e.Speed, e.Drag, e.Acceleration = NumberRange.new(0.2, 0.4), NumberRange.new(12, 26), 4, Vector3.new(0, -24, 0)
		e.Size = SEQ({ KP(0, 0.3 * s), KP(1, 0) })
	end,
	glint = function(e, s)
		e.Texture = img(ART.sun_glint)
		e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
		e.Lifetime, e.Speed, e.Drag = NumberRange.new(0.3, 0.5), NumberRange.new(3, 10), 5
		e.Size = SEQ(0.8 * s, 0.3 * s)
	end,
	ash = function(e, s)
		e.Texture = img(ART.ash_smoke)
		e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
		e.Lifetime, e.Speed, e.Acceleration = NumberRange.new(0.8, 1.2), NumberRange.new(1, 3), Vector3.new(0, 1.5, 0)
		e.LightEmission, e.LightInfluence = 0, 1
		e.Size = SEQ(1 * s, 2.5 * s)
		e.Transparency = SEQ(0.4, 1)
	end,
	column = function(e, s) -- (the cataclysm's dust column: rises and hangs ~3 s)
		e.Texture = img(ART.ash_smoke)
		e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
		-- (critic 12-07) short and fat, from the ground up: a stem, not a chimney
		e.Lifetime, e.Speed, e.Acceleration, e.Drag = NumberRange.new(1.8, 2.4), NumberRange.new(3, 6), Vector3.new(0, 1, 0), 0.6
		e.SpreadAngle, e.RotSpeed = Vector2.new(14, 14), NumberRange.new(-30, 30)
		e.LightEmission, e.LightInfluence = 0, 1
		e.Size = SEQ(4 * s, 10 * s)
		e.Transparency = SEQ({ KP(0, 0.35), KP(0.6, 0.6), KP(1, 1) })
	end,
	gust = function(e, s) -- (the cataclysm's wind: dust thrown flat and outward)
		e.Texture = img(ART.ash_smoke)
		e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
		e.Shape, e.ShapeStyle, e.ShapeInOut = Enum.ParticleEmitterShape.Cylinder, Enum.ParticleEmitterShapeStyle.Surface, Enum.ParticleEmitterShapeInOut.Outward
		e.SpreadAngle = Vector2.new(6, 6)
		-- (critic 12-07) big and slow to die: it hugs the ground and rolls out before it rises
		e.Lifetime, e.Speed, e.Drag, e.Acceleration = NumberRange.new(1.4, 2.2), NumberRange.new(34, 52), 4, Vector3.new(0, 2, 0)
		e.LightEmission, e.LightInfluence = 0, 1
		e.Size = SEQ({ KP(0, 7 * s, 2 * s), KP(1, 12 * s) })
		e.Transparency = SEQ(0.35, 1)
	end,
	settle = function(e, s) -- (critic 12-07) the dust settling: a second, slower ring at +0.6 s
		e.Texture = img(ART.ash_smoke)
		e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
		e.Shape, e.ShapeStyle, e.ShapeInOut = Enum.ParticleEmitterShape.Cylinder, Enum.ParticleEmitterShapeStyle.Surface, Enum.ParticleEmitterShapeInOut.Outward
		e.SpreadAngle = Vector2.new(8, 8)
		e.Lifetime, e.Speed, e.Drag = NumberRange.new(3), NumberRange.new(8), 1
		e.LightEmission, e.LightInfluence = 0, 1
		e.Size = SEQ(6 * s)
		e.Transparency = SEQ(0.6, 1)
	end,
	ember = function(e, s) -- (critic 12-07) the heat a hit leaves: embers rising off it (pass 2: 0.25-0.45, lit, ~2 s)
		e.Texture = Kit.ART.ember
		e.LightEmission = 1
		e.SpreadAngle = Vector2.new(35, 35)
		e.Lifetime, e.Speed, e.Acceleration, e.Drag = NumberRange.new(1.8, 2.4), NumberRange.new(1, 2), Vector3.new(0, 1, 0), 0.5
		e.Size = SEQ({ KP(0, 0.35 * s, 0.1 * s), KP(0.75, 0.3 * s, 0.05 * s), KP(1, 0) })
		e.Transparency = SEQ({ KP(0, 0), KP(0.7, 0.2), KP(1, 1) })
	end,
	drift = function(e, s) -- (critic 12-07) a cataclysm's embers, drifting up for 4 s
		e.Texture = Kit.ART.ember
		e.SpreadAngle = Vector2.new(60, 60)
		e.Lifetime, e.Speed, e.Acceleration, e.Drag = NumberRange.new(3.4, 4), NumberRange.new(1, 3), Vector3.new(0, 0.8, 0), 0.6
		e.Size = SEQ({ KP(0, 0.25 * s, 0.08 * s), KP(1, 0) })
	end,
	driftmote = function(e, s) -- (and its star motes with them)
		e.Texture = img(ART.star_mote)
		e.SpreadAngle = Vector2.new(60, 60)
		e.Lifetime, e.Speed, e.Acceleration, e.Drag = NumberRange.new(3.4, 4), NumberRange.new(1, 3), Vector3.new(0, 0.8, 0), 0.6
		e.Size = SEQ({ KP(0, 0.35 * s, 0.1 * s), KP(1, 0) })
	end,
	mote = function(e, s)
		e.Texture = img(ART.star_mote)
		e.Lifetime, e.Speed, e.Drag = NumberRange.new(0.5, 0.8), NumberRange.new(0.5, 2), 1
		e.Size = SEQ(0.4 * s, 0)
	end,
}
local LIVES = { column = 2.4, gust = 2.2, settle = 3, ember = 2.5, drift = 4, driftmote = 4 } -- (held in the budget as long as they live)
local function share(): number -- the particle share quality and ReducedMotion leave
	return quality() * (if reduced() then 0.5 else 1)
end
-- exact: n is already scaled (a per-tick shed scales its rate instead)
local function emit(kind: string, at: Vector3, color: Color3, n: number, k: number, size: number?, exact: boolean?)
	if not exact then
		n = math.floor(n * k * share() + 0.5)
	end
	if n < 1 then
		return
	end
	local s = size or 1
	local e = Kit.emitterFor("WeaveFx_" .. kind, color:ToHex() .. s, CFrame.new(at), function(e)
		e.SpreadAngle = Vector2.new(180, 180)
		e.LightEmission, e.LightInfluence, e.ZOffset = 0.5, 0, -0.5 -- (2.1: flourish under FX.light.emission, behind the tell)
		e.Color = ColorSequence.new(color)
		e.Transparency = SEQ(0.1, 1)
		PFX[kind](e, s)
	end)
	e:Emit(n)
	counted("p", n, LIVES[kind] or 1.2)
end

----- beams and ground decals -----
local function newBeam(): Beam
	local r = rig()
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = r, r
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.LightInfluence, b.FaceCamera, b.Enabled = 0, true, false
	b.Parent = r
	return b
end
local function beam(from: Vector3, to: Vector3, tex: number, color: Color3, life: number, o: any?): Beam
	o = o or {}
	local b = take("beam", newBeam)
	b.Attachment0.Position, b.Attachment1.Position = from, to
	b.Texture, b.TextureMode = img(tex), o.mode or Enum.TextureMode.Wrap
	b.TextureLength, b.TextureSpeed = o.len or 4, o.speed or 0
	b.Width0, b.Width1 = o.w0 or o.w or 1, o.w1 or o.w or 1
	b.CurveSize0, b.CurveSize1 = o.c0 or 0, o.c1 or 0
	b.Segments = if o.c0 or o.c1 then 16 else 2
	b.Color = ColorSequence.new(color)
	b.LightEmission, b.Brightness, b.ZOffset = LIGHT.emission, 1, -1 -- (behind the tell line)
	local t0 = math.max(0.5, o.t or 0.5) -- (2.1: a sheath is never more solid than half)
	b.Transparency = SEQ(t0)
	b.Enabled = true
	animate(life, function(a)
		b.Transparency = SEQ(t0 + (1 - t0) * a * a)
	end)
	give("beam", b, life + 0.05)
	counted("b", 1, life)
	return b
end
local function newDecal(): BasePart
	local p = newPart()
	p.Transparency = 1
	local g = Instance.new("SurfaceGui")
	g.Face, g.LightInfluence, g.SizingMode, g.CanvasSize = Enum.NormalId.Top, 0, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(512, 512)
	g.Parent = p
	local i = Instance.new("ImageLabel")
	i.Name, i.BackgroundTransparency, i.Size = "I", 1, UDim2.fromScale(1, 1)
	i.AnchorPoint, i.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	i.Parent = g
	return p
end
-- a flat image of radius r at `at` (image edge = radius: hearth, charcoal, zenith are drawn that way)
local function decal(at: Vector3, r: number, tex: number, color: Color3, t: number, life: number, rect: { Vector2 }?, z: number?): (BasePart, ImageLabel)
	local p = take("decal", newDecal)
	p.Size = Vector3.new(2 * r, 0.05, 2 * r)
	p.CFrame = CFrame.new(at)
	local g = p:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
	g.ZOffset = z or 0
	local i = g:FindFirstChild("I") :: ImageLabel
	i.Image, i.ImageColor3, i.ImageTransparency, i.Rotation = img(tex), color, t, 0
	i.ImageRectOffset = if rect then rect[1] else Vector2.zero
	i.ImageRectSize = if rect then rect[2] else Vector2.zero
	give("decal", p, life + 0.05)
	return p, i
end
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
local function ground(at: Vector3, depth: number): Vector3?
	local skip = { workspace.CurrentCamera }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(at + Vector3.new(0, 0.5, 0), Vector3.new(0, -(depth + 0.5), 0), rayParams)
	return hit and hit.Position + Vector3.new(0, 0.04, 0)
end

-- a thin ring of short Neon cores (P8: Neon only under half a stud) flat round `at`: the plain-part fallback
local function ringParts(at: Vector3, r: number, color: Color3, transparency: number, life: number): ({ BasePart }, { CFrame })
	local out, rel, n = {}, {}, 16
	for i = 1, n do
		local a = (i - 0.5) / n * math.pi * 2
		local off = Vector3.new(math.cos(a), 0, math.sin(a)) * r
		local cf = CFrame.lookAt(off, off + Vector3.new(-math.sin(a), 0, math.cos(a)))
		table.insert(rel, cf)
		table.insert(out, part({ Size = Vector3.new(0.18, 0.06, 2 * math.pi * r / n * 0.8), CFrame = CFrame.new(at) * cf, Color = color, Transparency = transparency }, life))
	end
	return out, rel
end

----- the shared flourish pieces (3.2-3.3 and the tier ladder) -----
-- (protocol v2) a soft filled bloom, never a ground ring: rings are area tells (Alight uses tx_shockring)
local function shock(at: Vector3, color: Color3, r: number, transparency: number?)
	local p = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.5, CFrame = CFrame.new(at + Vector3.new(0, 0.6, 0)), Color = color, Transparency = transparency or 0.75, Material = Enum.Material.SmoothPlastic }, 0.35)
	Kit.tween(p, 0.3, { Size = Vector3.one * r, Transparency = 1 })
end
-- (critic pass 2) a travelling front: n thin Neon bars on a hollow ring running out flat from g (Quad out, r0 to r1
-- over life), fading faster than it grows (fully gone at o.by of its run). Never a filled disc: a disc floods the floor.
-- o.w: bar width; o.trail: a fainter set 0.6 behind it (0.6 to 1); o.dull: past this radius the bars go SmoothPlastic
-- so a wide wave stops lighting the floor
local function front(g: Vector3, color: Color3, r0: number, r1: number, life: number, t0: number, n: number, o: any?)
	o = o or {}
	local sets, w = if o.trail then 2 else 1, o.w or 0.35
	local bars = {}
	for i = 1, n * sets do
		bars[i] = part({ Size = Vector3.new(w, 0.15, 0.1), CFrame = CFrame.new(g), Color = color, Transparency = 1 }, life + 0.05)
	end
	counted("p", n * sets, life)
	local dull = false
	animate(life, function(a)
		local f = 1 - (1 - a) ^ 2
		local r = r0 + (r1 - r0) * f
		local fade = math.min(1, f / (o.by or 0.7))
		if o.dull and not dull and r > o.dull then
			dull = true
			for _, b in bars do
				b.Material = Enum.Material.SmoothPlastic
			end
		end
		for s = 1, sets do
			local rr = math.max(0.1, r - (s - 1) * 0.6)
			local t = if s == 1 then t0 + (1 - t0) * fade else 0.6 + 0.4 * fade
			for i = 1, n do
				local b = bars[(s - 1) * n + i]
				local ang = (i - 0.5) / n * math.pi * 2
				local off = Vector3.new(math.cos(ang) * rr, 0.08, math.sin(ang) * rr)
				b.Size = Vector3.new(w, 0.15, 2 * math.pi * rr / n * 1.08) -- (a hair over: no dashes)
				b.CFrame = CFrame.lookAt(g + off, g + off + Vector3.new(-math.sin(ang), 0, math.cos(ang)))
				b.Transparency = t
			end
		end
	end)
end
local function runeStamp(at: Vector3, color: Color3, r: number, life: number, frame: number)
	local _, i = decal(at, r, ART.rune_circle, color, 0.35, life, { Vector2.new((frame - 1) % 2 * 512, (frame - 1) // 2 * 512), Vector2.new(512, 512) }, -1)
	Kit.tween(i, life, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
end
local function skyfall(at: Vector3, life: number)
	beam(at + Vector3.new(-1.6, 28, -0.8), at, ART.skyfall, STAR, life, { mode = Enum.TextureMode.Stretch, w = 0.8 }) -- (one thread: 3.5 beam budget)
end
local function wings(c: Instance, cf: CFrame, k: number)
	if k < 1 or reduced() then
		return
	end
	for s = -1, 1, 2 do -- (behind the back: +Z is behind a look CFrame)
		own(c, beam(cf * Vector3.new(0.3 * s, 1.2, 0.6), cf * Vector3.new(3.4 * s, 3.4, 1.6), ART.wing_light, STAR, 0.45,
			{ mode = Enum.TextureMode.Stretch, w0 = 0.3, w1 = 2.6, c0 = 1.2 * s, t = 0.35 }))
	end
end
local function newSigil(): Attachment
	local a = Instance.new("Attachment")
	local g = Instance.new("BillboardGui")
	g.Size, g.LightInfluence, g.Enabled = UDim2.fromScale(1.1, 1.1), 0, false
	g.Parent = a
	local i = Instance.new("ImageLabel")
	i.Name, i.BackgroundTransparency, i.Size, i.Image, i.ImageRectSize = "I", 1, UDim2.fromScale(1, 1), img(ART.sigils), Vector2.new(256, 256)
	i.Parent = g
	a.Parent = rig()
	return a
end
local function sigils(c: Instance, center: () -> Vector3, color: Color3, life: number, k: number, tier: number)
	if k < 1 then
		return
	end
	local set = {}
	for i = 1, 3 do
		local a = take("sigil", newSigil)
		local g = a:FindFirstChildOfClass("BillboardGui") :: BillboardGui
		local im = g:FindFirstChild("I") :: ImageLabel
		local cell = if tier >= 4 then i + 1 else i -- (T4: cells 2-4, the starlit fourth among them)
		im.ImageRectOffset, im.ImageColor3, im.ImageTransparency = Vector2.new((cell - 1) % 2 * 256, (cell - 1) // 2 * 256), color, 0.2
		g.Enabled = true
		own(c, a)
		give("sigil", a, life)
		set[i] = { a, im }
	end
	animate(life, function(t)
		local at = center()
		for i, s in set do
			if not killed[s[1]] then
				local ang = i * math.pi * 2 / 3 + (if reduced() then 0 else t * math.pi)
				s[1].Position = at + Vector3.new(math.cos(ang) * 2.2, 1, math.sin(ang) * 2.2)
				s[2].ImageTransparency = 0.2 + 0.8 * t * t
			end
		end
	end)
end
-- the caster's own screen only (3.3): a faint root-tinted edge for 0.25 s, star specks at T4
local edgeGui = Ui.screen("DemoWeaveEdge", 29)
local edge = Ui.make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = img(ART.screen_edge), ImageTransparency = 1,
	ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(64, 64, 448, 192), ImageRectSize = Vector2.new(512, 256), Parent = edgeGui })
local function screenEdge(c: Instance, color: Color3, tier: number)
	if c ~= player.Character or tier < 3 or reduced() then
		return
	end
	edge.ImageColor3, edge.ImageRectOffset = color, Vector2.new(if tier >= 4 then 512 else 0, 0)
	animate(0.25, function(a)
		edge.ImageTransparency = 0.85 + 0.15 * math.abs(a * 2 - 1) -- (peak 0.85: 3.3)
	end)
end
local function tierSound(kind: string, root: string, tier: number, at: Instance)
	if tier >= 2 then
		Kit.sound(`t{tier}_{if root == "ember" then "ember" else "sun"}_{kind}`, at, 0.6 + 0.1 * tier, 1)
	end
end

----- the tells (no tier argument, 2.1) -----
-- a little burst of light at a point (a landing, a reaction, a fizzle): a small Neon core in a soft unlit glow
local function flash(at: Vector3, color: Color3, size: number)
	local core = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.4, CFrame = CFrame.new(at), Color = color, Transparency = 0.1 }, 0.35)
	local glow = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * size * 0.3, CFrame = CFrame.new(at), Color = color, Transparency = 0.7, Material = Enum.Material.SmoothPlastic }, 0.35)
	Kit.tween(glow, 0.3, { Size = Vector3.one * size * 0.8, Transparency = 1 })
	Kit.tween(core, 0.3, { Transparency = 1 })
end
-- the old Hearth ring (survey 1.3), kept as the tell: 16 Neon cores, grows 0.6x to 1x, fades over 0.6 s
local function hearthRing(at: Vector3, r: number, color: Color3)
	for _, p in ringParts(at, if reduced() then r else r * 0.6, color, 0.1, 0.7) do
		if not reduced() then
			Kit.tween(p, 0.25, { Position = at + (p.Position - at) / 0.6 })
		end
		Kit.tween(p, 0.6, { Transparency = 1 })
	end
end
-- the Hearth (3.2): radius 3 + 0.5 x realm. Tell: today's pale ring (and from realm III the thorn ring 0.5 out); the
-- root-tinted disc is drawn inside it once loaded (protocol v2: the disc alone read below today's)
local function tellHearth(at: Vector3, r: number, color: Color3, realm: number)
	hearthRing(at, r, HEARTH)
	if realm >= 3 then
		hearthRing(at, r + 0.5, ROOT_COLOR.thorn)
	end
	if ready(img(ART.hearth_disc)) then
		local p, i = decal(at - Vector3.new(0, 0.005, 0), if reduced() then r else r * 0.6, ART.hearth_disc, color, 0.1, 0.65)
		if not reduced() then
			Kit.tween(p, 0.25, { Size = Vector3.new(2 * r, 0.05, 2 * r) })
		end
		Kit.tween(i, 0.6, { ImageTransparency = 1 })
	end
end
-- an area tell's edge in plain geometry at the server's exact radius: drawn at once, never waits for an image
local function tellEdge(at: Vector3, r: number, color: Color3, life: number)
	local list = ringParts(at, r, color, 0.15, life + 0.05)
	task.delay(math.max(0, life - 0.3), function()
		for _, p in list do
			Kit.tween(p, math.min(0.3, life), { Transparency = 1 })
		end
	end)
end
-- the growing chest ball (0.2 to 0.45 over exactly the windup, root colour)
local function tellBall(root: BasePart, color: Color3, windup: number)
	local ball = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * TELL.ball[1], CFrame = CFrame.new(root.Position + root.CFrame.LookVector * 1.4 + Vector3.new(0, 1.1, 0)), Color = color, Transparency = 0.2 }, windup)
	Kit.tween(ball, windup, { Size = Vector3.one * TELL.ball[2] })
	return ball
end
-- the ray / bond line: 0.3 x 0.3 from `from` to `to`, fading over 0.3 s
local function tellLine(from: Vector3, to: Vector3, color: Color3)
	local line = part({ Size = Vector3.new(TELL.line, TELL.line, (to - from).Magnitude), CFrame = CFrame.lookAt((from + to) / 2, to), Color = color, Transparency = 0.1 }, TELL.lineLife + 0.05)
	Kit.tween(line, TELL.lineLife, { Transparency = 1 })
end
local function newCore(): BasePart
	local p = newPart()
	p.Shape, p.Material, p.Size = Enum.PartType.Ball, Enum.Material.Neon, Vector3.one * TELL.core
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.15, 0), Vector3.new(0, -0.15, 0)
	a0.Parent, a1.Parent = p, p
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1, t.Lifetime, t.LightEmission = a0, a1, TELL.trail, 0.6
	t.Transparency = SEQ(0.3, 1)
	t.Parent = p
	return p
end
local function newFTrail(): BasePart -- the flourish trail: textured, wider, behind the tell's
	local p = newPart()
	p.Transparency = 1
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.35, 0), Vector3.new(0, -0.35, 0)
	a0.Parent, a1.Parent = p, p
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1, t.Lifetime, t.LightEmission, t.LightInfluence = a0, a1, 0.3, LIGHT.emission, 0
	t.FaceCamera, t.TextureMode = true, Enum.TextureMode.Stretch
	t.Transparency, t.WidthScale = SEQ(0.2, 1), SEQ(1, 0.2) -- (protocol v2: 0.35 read as nothing at T1-T2)
	t.Parent = p
	return p
end

----- the cataclysm's pieces -----
local CRACK = tonumber(string.match(Rubble.CRACK, "%d+"))
local cataFree, dimAt, dimToken = 0, 0, 0
local dimFx: ColorCorrectionEffect? = nil
local SCORCHED, BOWL, WARM, SMOKE = Color3.fromRGB(60, 40, 30), Color3.fromRGB(26, 18, 16), Color3.fromRGB(107, 90, 80), Color3.fromRGB(74, 58, 53)
local function isTop(c: Instance): boolean
	local p = Players:GetPlayerFromCharacter(c)
	return p ~= nil and wallRealm(p) == nil and Shared.realm(p) >= 8
end
-- will a blow at `at`, `lead` s from now, break the world (impact() reads the same rule; a mote asks at release, to
-- draw the inhale inside its flight). Returns the ground point
local function cataAt(c: Instance, at: Vector3, tier: number, k: number, lead: number): Vector3?
	if tier < 4 or k < 1 or os.clock() + lead < cataFree or reduced() or not isTop(c) then
		return nil
	end
	local g = ground(at, 3)
	return if g and (g - workspace.CurrentCamera.CFrame.Position).Magnitude <= 120 then g else nil
end
local function dimmer(): ColorCorrectionEffect
	if not dimFx or not dimFx.Parent then
		dimFx = Instance.new("ColorCorrectionEffect")
		;(dimFx :: any).Name = "WeaveFxDim"
		;(dimFx :: any).Parent = workspace.CurrentCamera
	end
	return dimFx :: ColorCorrectionEffect
end
local function undim(time: number)
	Kit.tween(dimmer(), time, { Brightness = 0, Saturation = 0, Contrast = 0, TintColor = WHITE })
end
-- (critic 12-07) the hush before the boom: the fight's sound and the tier takes duck to 0.35 in 0.04 s, then come back
-- over 0.6 s from `hold` (client mix only; one per cataclysm)
local SoundService = game:GetService("SoundService")
local duckBase: { [Instance]: number } = {}
local function duck(hold: number)
	for _, name in { "DemoCombat", "DemoMagicFlourish" } do
		local sg = SoundService:FindFirstChild(name)
		if sg and sg:IsA("SoundGroup") then
			local base = duckBase[sg] or sg.Volume
			duckBase[sg] = base
			Kit.tween(sg, 0.04, { Volume = base * 0.35 }, Enum.EasingStyle.Linear)
			task.delay(hold, function()
				Kit.tween(sg, 0.6, { Volume = base })
				task.delay(0.65, function()
					duckBase[sg] = nil
				end)
			end)
		end
	end
end
-- (critic 12-07) the inhale, in the last 0.35 s before the blow: 12 star motes fall into the point, the light is drawn
-- in (range 6; the hit's own flash pops it back out), the view dims a hair, the fight's sound ducks
local function inhale(g: Vector3, window: number)
	window = math.max(0.08, window)
	local lead = math.min(window, 0.35)
	task.delay(window - lead, function()
		for i = 1, 12 do
			local a = (i + math.random() * 0.5) / 12 * math.pi * 2
			local from = g + Vector3.new(math.cos(a) * 9, 1 + math.random() * 4, math.sin(a) * 9)
			local m = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.3, CFrame = CFrame.new(from), Color = STAR, Transparency = 0.15 }, lead + 0.03)
			Kit.tween(m, lead, { CFrame = CFrame.new(g + Vector3.new(0, 0.6, 0)), Size = Vector3.one * 0.1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
		counted("p", 12, lead)
		Kit.flash(g + Vector3.new(0, 1, 0), STAR, LIGHT.brightness, 6, lead)
	end)
	task.delay(math.max(0, window - 0.04), duck, 0.04)
	if (g - workspace.CurrentCamera.CFrame.Position).Magnitude <= 60 and os.clock() - dimAt >= 0.5 then
		dimToken += 1
		local my = dimToken
		task.delay(math.max(0, window - 0.08), function()
			if dimToken == my then
				Kit.tween(dimmer(), 0.08, { Brightness = -0.08 })
			end
		end)
		task.delay(window + 0.2, function() -- (no blow came after all: let it go)
			if dimToken == my then
				undim(0.3)
			end
		end)
	end
end
-- (critic 12-07) the sky lance: a STAR thread straight down from 120 studs, width 6 to 0, the spell's colour inside it
local function lance(g: Vector3, color: Color3)
	local top = g + Vector3.new(0, 120, 0)
	for _, b in { beam(top, g, ART.skyfall, STAR, 0.35, { mode = Enum.TextureMode.Stretch, w = 6 }), beam(top, g, ART.skyfall, color, 0.35, { mode = Enum.TextureMode.Stretch, w = 2 }) } do
		Kit.tween(b, 0.35, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
end

----- the casts -----
-- CATACLYSM (owner 2026-12-07): a caster at the very top (Star 8 on the magic path) breaks the world round the blow.
-- Looks only, from the same impact cue, AFTER the hit: no new hit area, the tell untouched. One at a time per viewer.
-- dir: a ray's flat way (its slabs, chunks and crack follow it)
local function cataclysm(c: Instance, id: string, at: Vector3, g: Vector3, color: Color3, acc: Color3, k: number, big: number, dir: Vector3?)
	cataFree = math.max(cataFree, os.clock() + 4.5)
	local mine = c == player.Character
	local d = (g - workspace.CurrentCamera.CFrame.Position).Magnitude
	local _, _, fc, fm = Rubble.floorAt(g)
	fm = Rubble.rocky(fm)
	-- the bloom, two-tone (critic 12-07): the spell's colour inside, a thin STAR shell round it, a crisp Neon edge in
	-- the root colour running out to 35 studs, and at +0.28 s a second wave along the ground. (The edge is 32 thin bars
	-- that run out and fade in 0.45 s: a filled Neon disc flooded the whole floor; a tell's ring never moves)
	task.delay(0.06, function()
		-- (critic pass 2) short shells, kept off the camera (a camera inside one tints the whole screen): the spell's
		-- colour 2 to 9 in 0.12 s, the STAR dome out and back in, gone by 0.3 s; the edge a blast front (48 bars and a
		-- fainter trail, 0.1 to gone at 35 studs)
		local cap = math.max(1, 1.6 * (g - workspace.CurrentCamera.CFrame.Position).Magnitude)
		local inner = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * math.min(2, cap), CFrame = CFrame.new(g + Vector3.new(0, 0.6, 0)), Color = color, Transparency = 0.55, Material = Enum.Material.SmoothPlastic }, 0.13)
		Kit.tween(inner, 0.12, { Size = Vector3.one * math.min(9, cap), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local dome = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * math.min(4, cap), CFrame = CFrame.new(g), Color = STAR, Transparency = 0.82, Material = Enum.Material.SmoothPlastic }, 0.24)
		Kit.tween(dome, 0.1, { Size = Vector3.one * math.min(24, cap) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(0.1, function()
			Kit.tween(dome, 0.13, { Size = Vector3.one * math.min(10, cap), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		front(g, color, 2, 35, 0.45, 0.1, 48, { trail = true, by = 1 })
	end)
	task.delay(0.28, function() -- (the second wave: a hollow front, matte past 30 studs)
		front(g, color, 3, 45, 0.6, 0.55, 40, { by = 0.7, dull = 30 })
	end)
	emit("burst", at + Vector3.new(0, 1, 0), acc, 1, 1, 9 * big)
	emit("spark", at, acc, 30, k, 1.6)
	emit("lick", g + Vector3.new(0, 0.5, 0), color, 24, k, 3) -- (the molten heart of it, in the spell's colour)
	lance(g, color)
	-- the crater: a wide scorch, a dark bowl sunk in the middle, cracks that glow in the spell's colour then cool
	-- (along a ray's way), the floor broken up round it
	local _, sc = decal(g, 7 * big, ART.scorch, WHITE, 0.05, 5.5, nil, -2)
	Kit.tween(sc, 5.5, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local _, bowl = decal(g + Vector3.new(0, 0.015, 0), 4 * big, ART.scorch, BOWL, 0, 5.5, nil, -2)
	Kit.tween(bowl, 5.5, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local crackA = if dir then math.deg(math.atan2(dir.Z, dir.X)) else math.random(0, 359)
	if CRACK then
		local _, ci = decal(g + Vector3.new(0, 0.03, 0), 10, CRACK, color, 0, 5.5, nil, -1)
		ci.Rotation = crackA
		task.delay(1.2, function() -- (glow, then cool)
			Kit.tween(ci, 2.5, { ImageColor3 = SCORCHED })
		end)
		Kit.tween(ci, 5.5, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		if id == "cinder_slug" then -- (signature: magma pooled in the cracks, the last of it to cool, 6 s)
			local _, mi = decal(g + Vector3.new(0, 0.06, 0), 6, CRACK, color, 0.1, 6, nil, 0)
			mi.Rotation = crackA + 37
			Kit.tween(mi, 6, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end
	if id == "kiln_needle" then -- (signature: the needle left standing in the middle of it, 3 s)
		mesh("m_needle_shard", 3):PivotTo(CFrame.lookAt(g + Vector3.new(0, 1.2, 0), g))
	elseif id == "dawnlance" and dir then -- (signature: a brand 20 studs long burnt along the lance)
		local bp, bi = decal(g + Vector3.new(0, 0.02, 0), 1, ART.scorch, ROOT_COLOR.sun, 0.15, 3, nil, -1)
		bp.Size = Vector3.new(20, 0.05, 1.4)
		bp.CFrame = CFrame.lookAt(g + Vector3.new(0, 0.02, 0), g + Vector3.new(0, 0.02, 0) + dir) * CFrame.Angles(0, math.pi / 2, 0)
		Kit.tween(bi, 3, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	local ck = Rubble.CRACK -- (blank it for this call: crater would lay its own black crack plate under ours)
	Rubble.CRACK = ""
	Rubble.crater(g, 8, { life = 2.6, chunks = 0, quiet = true, color = fc, material = fm, broken = true, dir = dir, glow = color, crackA = crackA, wave = { 0.28, 0.6, 3, 45 } })
	Rubble.CRACK = ck
	-- the rubble thrown (critic 12-07): 4 big in high slow arcs, 10 middling, 12 small fast and flat, 16 pebbles
	local sh = share()
	local n1, n2, n3, n4 = math.floor(4 * sh + 0.5), math.floor(10 * sh + 0.5), math.floor(12 * sh + 0.5), math.floor(16 * sh + 0.5)
	Rubble.burst(g, { count = n1, size = { 1.8, 2.4 }, speed = { 18, 24 }, launch = { 60, 75 }, color = fc, material = fm, life = { 2.5, 4 }, floor = g.Y, rock = true, wedge = 0.4, scorch = { 0.25, 0.7 }, cone = dir })
	Rubble.burst(g, { count = n2, size = { 0.5, 1.5 }, speed = { 20, 38 }, up = 1.3, color = fc, material = fm, life = { 2, 3.5 }, floor = g.Y, rock = true, wedge = 0.4, scorch = { 0.25, 0.7 }, cone = dir })
	Rubble.burst(g, { count = n3, size = { 0.25, 0.5 }, speed = { 34, 48 }, launch = { 8, 20 }, color = fc, material = fm, life = { 2, 3 }, floor = g.Y, rock = true, wedge = 0.4, scorch = { 0.25, 0.7 }, cone = dir })
	Rubble.burst(g, { count = n4, size = { 0.12, 0.25 }, speed = { 24, 40 }, up = 0.8, color = fc, material = fm, life = { 0.8, 0.8 }, floor = g.Y, cone = dir })
	counted("p", n1 + n2 + n3 + n4 + 30, 5)
	-- the dust (critic 12-07): a short stem from the ground, lit from beneath in the spell's colour (FX.light caps the
	-- light at 1.5 / 14 / 1.2 s), a gust that hugs the floor, a slow settling ring at +0.6 s
	emit("column", g + Vector3.new(0, 0.3, 0), SMOKE, 18, k, 1)
	Kit.flash(g + Vector3.new(0, 1.5, 0), color, LIGHT.brightness, LIGHT.range, LIGHT.life)
	-- the heat left: embers and star motes drifting up for 4 s
	emit("drift", g + Vector3.new(0, 0.5, 0), color, 20, k, 1)
	emit("driftmote", g + Vector3.new(0, 0.5, 0), STAR, 10, k, 1)
	-- the world answers: one dim of the view (<= 1 per 0.5 s), the gust (ReducedMotion never gets here)
	if d <= 60 then
		local dust = fc:Lerp(WARM, 0.3)
		emit("gust", g + Vector3.new(0, 1.2, 0), dust, 24, k, 1)
		task.delay(0.6, function()
			emit("settle", g + Vector3.new(0, 0.8, 0), dust, 10, k, 1)
		end)
		if os.clock() - dimAt >= 0.5 then
			-- (critic 12-07) the impact frame: 0.06 s dark, hard and a little blue, then the old -0.12 state, gone over 1 s
			dimAt = os.clock()
			dimToken += 1
			local my = dimToken
			local cc = dimmer()
			cc.Brightness, cc.Contrast, cc.Saturation, cc.TintColor = -0.25, 0.35, 0.15, WHITE:Lerp(STAR, 0.25)
			task.delay(0.06, function()
				if dimToken == my then
					Kit.tween(cc, 0.08, { Brightness = -0.12, Saturation = -0.3, Contrast = 0.1, TintColor = WHITE })
					task.delay(0.1, function()
						if dimToken == my then
							undim(1)
						end
					end)
				end
			end)
		end
	end
	-- the sound (critic 12-07): a crack on top, the sub boom under its own name, the rumble at +0.12 left to run out,
	-- then the rubble rattling down (the hush before it was the inhale's)
	Kit.sound("cata_crack", point(g), 0.5, 1.4)
	Kit.sound("boom_cata", point(g), 0.55, 0.5)
	task.delay(0.12, function()
		Kit.sound("rumble", point(g), 0.5 / 0.55, 0.65) -- (rumble sits at 0.55 in Scene: heard at 0.5)
	end)
	local rattle = if Kit.SETS.stepStone then "stepStone" else nil
	for _, t in { 0.35, 0.6, 0.9 } do
		task.delay(t, function()
			local at2 = point(g + Vector3.new(math.random() * 8 - 4, 0, math.random() * 8 - 4))
			if rattle then
				Kit.sound(rattle, at2, 0.15 + math.random() * 0.1, 1.2 + math.random() * 0.4)
			else
				Kit.sound("boom_cata", at2, 0.1, 2.2)
			end
		end)
	end
	-- the shake: a two-frame slam, then dying with the rumble (0.7 s); up to 0.9 within 15 studs, none by 70; the view
	-- thrown 5 degrees wide within 40
	local near = math.clamp((70 - d) / 55, 0, 1)
	if near > 0 then
		CameraRig.slam(0.9 * near, 0.7)
	end
	if d <= 40 then
		CameraRig.fovKick(5, 0.05, 0.45)
	end
	if mine then
		CameraRig.punch(0.4)
	end
end
WeaveFx.isTop = isTop

-- dir: a ray's way (its scorch runs 2:1 along it, its chunks go with it); pre: the mote drew the inhale already
local function impact(c: Instance, id: string, at: Vector3, tier: number, k: number, big: number, dir: Vector3?, pre: boolean?)
	local root, color = rootOf(id), colorOf(id)
	Kit.flash(at, color, LIGHT.brightness, LIGHT.range, 0.35 + 0.15 * tier) -- (the cast's one light, inside FX.light; lasts longer per tier)
	if IMP[id] then
		Kit.sound(IMP[id], point(at), 0.8)
	end
	if tier < 1 then
		return
	end
	local pow = POW[tier]
	tierSound("impact", root, tier, point(at))
	local acc = ACCENT[root][tier]
	local flat = dir and dir * FLAT
	flat = if flat and flat.Magnitude > 0.05 then flat.Unit else nil
	emit("burst", at, color, 1, 1, 2.5 * big * pow)
	emit("spark", at, acc, (if big >= 2 then 12 else 8) * pow, k)
	local g = ground(at, 3)
	local cata = g ~= nil and cataAt(c, at, tier, k, 0) ~= nil
	if g then
		local fade = 1.5 + 0.5 * tier
		local r = 1.6 * big * pow
		local sp, i = decal(g, r, ART.scorch, WHITE, 0.2, fade, nil, -2)
		if flat then -- (critic 12-07: a ray's scorch runs 2:1 along it)
			sp.Size = Vector3.new(2.8 * r, 0.05, 1.4 * r)
			sp.CFrame = CFrame.lookAt(g, g + flat) * CFrame.Angles(0, math.pi / 2, 0)
		end
		Kit.tween(i, fade, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		if tier >= 4 then -- (critic 12-07) a hot core and its embers: the hit stays warm after the flash
			-- (critic pass 2) the glow sprite, not the dark scorch tinted: still ~0.4 at 1 s (Quad in)
			local _, hot = decal(g + Vector3.new(0, 0.01, 0), r * 0.6, HOT, color, 0.1, 1.6, nil, -1)
			Kit.tween(hot, 1.6, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			emit("ember", g + Vector3.new(0, 0.3, 0), color, 12, k, 1)
		elseif tier == 1 then -- (critic 12-07) T1's crisp beat: a small hollow front on the floor (pass 2: never a disc)
			front(g, color, 0.3, 2 * big, 0.12, 0.55, 16, { w = 0.2 })
		end
		if k >= 1 then -- (the floor's own stuff thrown up: pooled chunks, counted in the flourish budget)
			local _, _, fc, fm = Rubble.floorAt(g)
			fm = Rubble.rocky(fm)
			local n = math.floor((2 + 2 * tier) * big * share() + 0.5)
			if n > 0 then
				Rubble.burst(g, { count = n, size = { 0.2 * pow, 0.45 * pow }, speed = { 10 * pow, 20 * pow }, up = 1.1, color = fc, material = fm, life = { 2, 3.5 }, floor = g.Y, rock = true, wedge = 0.4, cone = flat })
				counted("p", n, 3.5)
			end
			local m = math.floor((if tier >= 2 then 3 * tier else 4) * share() + 0.5)
			Kit.puff(g, fc, m, if tier >= 2 then pow else 0.8)
			counted("p", m, 1.2)
		end
	end
	-- the thump: heard near (others' through Kit.others), felt only close by (full within 12 studs, none past 40).
	-- (critic 12-07) T1 0.2 heard rising to T4's 0.24 (boom sits at 0.35 in Scene); under a cataclysm it is the crack on top
	local boomAt = point(at)
	local vol = (0.2 + (tier - 1) * 0.04 / 3) / 0.35
	local pitch = if cata then 1 elseif tier == 1 then 1.15 else 1.15 - 0.08 * tier
	if c == player.Character then
		Kit.sound("boom", boomAt, vol, pitch)
	else
		Kit.others("boom", boomAt, vol, pitch)
	end
	if cata then
		cataFree = os.clock() + 4.5
		if pre then
			cataclysm(c, id, at, g :: Vector3, color, acc, k, big, flat)
		else -- (a ray has no flight: the inhale takes 0.1 s after the line, then the world breaks)
			inhale(g :: Vector3, 0.1)
			task.delay(0.1, cataclysm, c, id, at, g :: Vector3, color, acc, k, big, flat)
		end
	end
	local near = math.clamp((40 - (at - workspace.CurrentCamera.CFrame.Position).Magnitude) / 28, 0, 1)
	if near > 0 and not cata then
		CameraRig.shake((0.1 + 0.08 * tier) * math.sqrt(big) * near)
	end
	if c == player.Character and tier >= 3 then
		CameraRig.punch(0.25)
	end
	if tier >= 2 then
		shock(g or at, acc, (if big >= 2 then 6 else 4) * pow, 0.75 - 0.08 * tier)
		emit("lick", at, acc, 8, k, pow)
	end
	if tier >= 3 then
		runeStamp(g or at, acc, (if big >= 2 then 3 else 2) * pow, 0.8, 1)
	end
	if tier >= 4 then
		skyfall(g or at, 0.5)
		emit("mote", at, STAR, 16, k)
	end
end

local function mote(c: Instance, row: any, from: Vector3, to: Vector3, flight: number, tier: number, k: number)
	local fl = math.max(0.05, flight)
	local color, root = colorOf(row.id), rootOf(row.id)
	local unit = if (to - from).Magnitude > 0.01 then (to - from).Unit else Vector3.zAxis
	local look = CFrame.lookAt(from, from + unit)
	-- tell: the 0.45 core, its glow ball and short trail, flown straight over the server's flight time
	local core = take("core", newCore)
	core.Color, core.CFrame = color, look
	local trail = core:FindFirstChildOfClass("Trail") :: Trail
	trail.Color = ColorSequence.new(color)
	trail:Clear()
	trail.Enabled = true
	local glow = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * row.radius, CFrame = look, Color = color, Transparency = TELL.glowT, Material = Enum.Material.SmoothPlastic }, fl + 0.05)
	local cg = cataAt(c, to, tier, k, fl) -- (critic 12-07: a cataclysm to come inhales inside the flight)
	if cg then
		inhale(cg, fl)
	end
	local loop = Kit.sound(LOOP[row.id], core, 0.6, 1)
	loop.Looped, loop.PlaybackSpeed = true, 1
	-- flourish
	local m, ft, glints = nil, nil, {}
	if tier >= 1 then
		m = mesh(MESH_OF[row.id], fl + 0.05)
		m:PivotTo(look)
		own(c, m)
		ft = take("ftrail", newFTrail)
		give("ftrail", ft, fl + 0.4)
		ft.CFrame = look
		local t = ft:FindFirstChildOfClass("Trail") :: Trail
		t.Texture = img(if tier >= 3 then ART.trail_rune else ART.trail_ember)
		t.Color = ColorSequence.new(if tier >= 3 then ACCENT[root][3] else color)
		t:Clear()
		t.Enabled = true
		if tier >= 2 and not reduced() then
			for i = 1, 2 do
				glints[i] = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.18, CFrame = look, Color = ACCENT[root][tier] }, fl + 0.05)
				own(c, glints[i])
			end
		end
	end
	local orbitR = row.radius + (if row.radius >= 2 then 0.3 else 0.2) -- (2.1: orbit outside the glow)
	local shed = ({ ember_mote = { "lick", 12 }, sun_mote = { "glint", 10 }, cinder_slug = { "ash", 8 } })[row.id]
	local acc, spin = 0, 0
	local rate = if shed then shed[2] * k * share() / fl else 0 -- (LOD and quality scale the rate, not each single emit)
	local fly = animate(fl, function(a, dt)
		local p = from:Lerp(to, a)
		local cf = CFrame.lookAt(p, p + unit)
		core.CFrame, glow.CFrame = cf, cf
		spin += dt * math.pi * 2 * 1.5
		if m and not killed[m] then
			m:PivotTo(if row.id == "sun_mote" then cf * CFrame.Angles(spin * 0.5, spin, 0) elseif row.id == "cinder_slug" then cf * CFrame.Angles(spin * 0.2, 0, spin * 0.1) else cf)
		end
		if ft then
			ft.CFrame = cf
		end
		for i, g in glints do
			if not killed[g] then
				local ang = spin * 0.8 + i * math.pi
				g.CFrame = cf * CFrame.new(math.cos(ang) * orbitR, math.sin(ang) * orbitR, 0)
			end
		end
		if tier >= 1 and shed then
			acc += dt * rate
			while acc >= 1 do
				acc -= 1
				emit(shed[1], p, if shed[1] == "ash" then ASH else ACCENT[root][1], 1, k, nil, true)
				if tier >= 4 then
					emit("mote", p, STAR, 1, k, nil, true)
				end
			end
		end
	end)
	task.delay(fl, function()
		loop:Stop()
		fly() -- (before the core goes back: a last frame must not set it down at `to` after the hide)
		give("core", core, 0)
		flash(to, color, row.radius * 3) -- (tell: as today)
		impact(c, row.id, to, tier, k, if row.radius >= 2 then 2 else 1, nil, cg ~= nil)
	end)
end

local function ray(c: Instance, row: any, from: Vector3, to: Vector3, tier: number, k: number)
	local len = (to - from).Magnitude
	if len < 0.1 then
		return
	end
	local color, root = colorOf(row.id), rootOf(row.id)
	local unit = (to - from).Unit
	tellLine(from, to, color)
	Kit.sound(REL[row.id], point(from), 0.9) -- (the crack: a tell, same at every tier)
	if row.form == "bond" then
		Kit.flash(from, color, LIGHT.brightness, LIGHT.range, 0.4)
		if tier >= 1 then
			tierSound("release", root, tier, point(from))
			beam(from, to, ART.chain_link, ACCENT[root][tier], 0.3, { speed = 6, len = 1.2, w = 0.6, t = 0.5 })
		end
		return
	end
	if tier >= 1 then
		tierSound("release", root, tier, point(from))
		local acc = ACCENT[root][tier]
		local speed = if tier >= 2 then 8 else 4
		local sh
		if row.sear then -- Dawnlance: gold sheath and an ember wrap braided round it
			sh = beam(from, to, ART.ray_sun_sheath, color, 0.35, { speed = speed, w = 1.2 })
			beam(from, to, ART.ray_sheath, ROOT_COLOR.ember, 0.35, { speed = speed, w = 0.7, c0 = 1.2, c1 = -1.2 })
			local h = mesh("m_dawn_head", 0.3)
			local hc = to - unit * 1.2
			h:PivotTo(CFrame.lookAt(hc, hc + unit))
			own(c, h)
			local g = ground(to, 6)
			if g then
				runeStamp(g, acc, 2, 0.6, 2) -- (the Sear brand)
			end
		else
			sh = beam(from, to, ART.ray_sheath, color, 0.35, { speed = speed, w = 1.2 })
			local n = mesh("m_needle_shard", 0.6)
			local nc = to - unit * 0.6
			n:PivotTo(CFrame.lookAt(nc, nc + unit))
			own(c, n)
		end
		Kit.tween(sh, 0.12, { Width0 = 0.05, Width1 = 0.6 }) -- (critic 12-07: the sheath tapers into a smear behind the hit)
		if tier >= 3 then
			beam(from, to, ART.trail_rune, ACCENT[root][3], 0.35, { speed = speed, w = 0.9, len = 6 })
		end
		for i = 1, 5 do
			emit("spark", from:Lerp(to, i / 6), acc, 2, k, 0.7)
			if tier >= 4 then
				emit("mote", from:Lerp(to, (i - 0.5) / 6), STAR, 2, k)
			end
		end
	end
	impact(c, row.id, to, tier, k, 1, unit)
end

local function step(c: Instance, row: any, from: Vector3, to: Vector3, tier: number, k: number)
	local color = colorOf(row.id)
	flash(from, color, TELL.landing)
	flash(to, color, TELL.landing)
	Kit.sound("i_glint_land", point(to), 0.8) -- (the landing chime: a tell, no tier)
	Kit.sound(REL[row.id], point(from), 0.8)
	Kit.flash(to, color, LIGHT.brightness, LIGHT.range, 0.4)
	if tier < 1 then
		return
	end
	tierSound("release", "sun", tier, point(from))
	local acc = ACCENT.sun[tier]
	emit("glint", from, acc, 10, k)
	beam(from, to, ART.ray_sun_sheath, color, 0.2, { w = 0.6, speed = 6 })
	if tier >= 2 then
		shock(from - Vector3.new(0, 2.8, 0), acc, 4)
	end
	if tier >= 3 then
		sigils(c, function()
			return from
		end, acc, 0.4, k, tier)
	end
	-- (critic 12-07) the landing scuffs the floor at every tier: a small scorch and three chips of it
	local lg = ground(to, 6)
	if lg then
		local _, si = decal(lg, 2, ART.scorch, WHITE, 0.15, 1.2, nil, -2)
		Kit.tween(si, 1.2, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local n = math.floor(3 * k * share() + 0.5)
		if n > 0 then
			local _, _, fc, fm = Rubble.floorAt(lg)
			Rubble.burst(lg, { count = n, size = { 0.2, 0.4 }, speed = { 8, 14 }, up = 1, color = fc, material = Rubble.rocky(fm), life = { 1.5, 2.5 }, floor = lg.Y, rock = true, wedge = 0.4, scorch = { 0.25, 0.7 } })
			counted("p", n, 2.5)
		end
	end
	if tier >= 4 then
		local d = (to - from) * FLAT
		local face = if d.Magnitude > 0.1 then d.Unit else Vector3.zAxis
		wings(c, CFrame.lookAt(from, from + face), k)
		if isTop(c) and not reduced() then -- (critic 12-07) Star 8: three afterimages along the blink, a flat bloom where it lands
			for i = 1, 3 do
				local p0 = from:Lerp(to, i / 4) - Vector3.new(0, 0.5, 0)
				local ghost = part({ Size = Vector3.new(1.6, 4.4, 0.3), CFrame = CFrame.lookAt(p0, p0 + face), Color = STAR, Transparency = 0.6 }, 0.3)
				Kit.tween(ghost, 0.25, { Transparency = 1 })
			end
			if lg then
				front(lg, color, 0.3, 4, 0.2, 0.55, 24, { w = 0.25 }) -- (pass 2: a hollow front, never a disc)
			end
		end
	end
end

----- the events (Weave calls these from Fx "Weave") -----
-- the Hearth under a caster: the tell disc, then the realm's rim and (T2+) its turning runes inside the disc
function WeaveFx.hearth(character: Model, id: string, windup: number?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local realm = Shared.realm(Players:GetPlayerFromCharacter(character))
	local r = N.hearth.base + N.hearth.per * realm
	local at = root.Position - Vector3.new(0, 2.9, 0)
	tellHearth(at, r, colorOf(id), realm)
	local tier = castTier(character, at)
	if tier < 1 then
		return
	end
	-- (flourish while the windup runs: only inside the disc, on the ground, same alpha envelope, drawn under it)
	local rim = ({ [2] = { 0, 0, 1 }, [3] = { 512, 0, 1 }, [4] = { 0, 512, 1 }, [5] = { 512, 512, 1 }, [6] = { 0, 0, 2 }, [7] = { 512, 0, 2 }, [8] = { 0, 512, 2 } })[wallRealm(Players:GetPlayerFromCharacter(character) or player) or realm] or { 512, 512, 2 }
	local _, i = decal(at - Vector3.new(0, 0.01, 0), r * 0.92, if rim[3] == 1 then ART.rims_a else ART.rims_b, HEARTH, 0.25, 0.65, { Vector2.new(rim[1], rim[2]), Vector2.new(512, 512) }, -1)
	Kit.tween(i, 0.6, { ImageTransparency = 1 })
	if tier >= 2 and not reduced() then
		Kit.tween(i, windup or 0.4, { Rotation = 30 })
	end
	if tier >= 3 then
		local _, inner = decal(at - Vector3.new(0, 0.01, 0), r * 0.5, ART.rune_circle, ACCENT[rootOf(id)][3], 1, 0.65, { Vector2.zero, Vector2.new(512, 512) }, -1)
		Kit.tween(inner, 0.3, { ImageTransparency = 0.45 }).Completed:Connect(function()
			Kit.tween(inner, 0.3, { ImageTransparency = 1 })
		end)
	end
end

local windups: { [Instance]: { any } } = setmetatable({}, { __mode = "k" }) :: any -- (the live windup per caster: lost() ends it)
function WeaveFx.tell(character: Model, id: string, windup: number?, mine: boolean)
	kill(character) -- (a new windup ends this caster's last flourishes)
	if not mine then
		WeaveFx.hearth(character, id, windup)
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and windup then
		local ball = tellBall(root, colorOf(id), windup)
		-- the windup sound: 0.55 s long, ending on the release catch, so it starts at 0.55 - windup (5.1). It starts
		-- mid-take, so it rises from silence over one frame (no click; the catch's level is unchanged)
		local w = if rootOf(id) == "ember" then "spell_w_ember" else "spell_w_sun" -- (one windup per root, Grimoire.SPELL_SFX)
		local s = Kit.sound(w, root, 0.8, 1)
		local vol = s.Volume
		s.Volume = 0
		s.PlaybackSpeed = 1
		s.TimePosition = Kit.REGION[w].Min + math.max(0, 0.55 - windup)
		Kit.tween(s, 0.012, { Volume = vol })
		windups[character] = { s, ball, os.clock() + windup }
	end
end

function WeaveFx.release(character: Model, id: string, from: Vector3, to: Vector3, flight: number)
	local row = Shared.BY[id]
	if not row then
		return
	end
	local tier, k = castTier(character, from)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- caster flourishes at release: sigils (T3), wings (T4), the caster's own screen edge
	if tier >= 1 and row.form ~= "step" then
		if row.form == "mote" then
			Kit.sound(REL[id], point(from), 0.8)
			tierSound("release", rootOf(id), tier, point(from))
		end
		if tier >= 3 and root then
			sigils(character, function()
				return root.Position
			end, ACCENT[rootOf(id)][3], 0.6, k, tier)
		end
		if tier >= 4 and root then
			wings(character, root.CFrame, k)
		end
	elseif row.form == "mote" then
		Kit.sound(REL[id], point(from), 0.8)
	end
	screenEdge(character, colorOf(id), tier)
	if row.form == "mote" then
		mote(character, row, from, to, flight, tier, k)
	elseif row.form == "step" then
		step(character, row, from, to, tier, k)
	else
		ray(character, row, from, to, tier, k)
	end
end

----- the top of the ladder (owner 12-07, A2: Star 8 with Insight looked "medium, what I would expect from mid level") -----
-- On a cast's tell, round the caster, in crisp line art and the book's own leaves (no soft sprites): T4 a gilded rune
-- circle 2.2x the Hearth on the ground with a counter-turning inner ring; Star 8 makes it 2.8x and adds a ring of
-- leaves orbiting against it at chest height, rising; Star 8 with the spell Grasped (Insight 100) adds a tall slow light
-- column and, on the caster's own screen, a short warm grade and gold vignette as it opens. Insight is the caster's
-- alone (never sent to anyone), so that third layer is drawn on the caster's screen only. Cosmetic: nothing here reads
-- or writes a number the server uses (damage, hitbox and timing tables untouched)
local GRIM = Demo:WaitForChild("Assets"):WaitForChild("Grimoire")
local AURA_GOLD = Color3.fromRGB(236, 196, 120)
local AURA_LEAVES = 12
local function newLeaf(): BasePart
	local p = GRIM:WaitForChild("Leaf_1"):Clone()
	p:ClearAllChildren()
	for key in p:GetAttributes() do
		p:SetAttribute(key, nil)
	end
	local sa = GRIM:WaitForChild("Looks"):WaitForChild("Leaf_T4"):Clone()
	sa.Name = "SurfaceAppearance"
	sa.Parent = p
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = true, false, false, false, false, true
	p.Size = Vector3.new(0.66, 0.88, 0.03)
	p.CFrame = HIDE
	p.Parent = folder()
	return p
end
local grade: ColorCorrectionEffect? = nil
function WeaveFx.aura(character: Model, id: string, grasped: boolean?): number
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not Shared.BY[id] then
		return 0
	end
	local p = Players:GetPlayerFromCharacter(character)
	local tier, k = castTier(character, root.Position)
	if tier < 4 or k < 1 then
		return 0
	end
	local realm = wallRealm(p or player) or Shared.realm(p)
	local top = realm >= 8
	local layers = if top and grasped and character == player.Character then 3 elseif top then 2 else 1
	local still = reduced()
	local g = ground(root.Position, 6) or root.Position - Vector3.new(0, 2.9, 0)
	local r = (N.hearth.base + N.hearth.per * realm) * (if top then 2.8 else 2.2)
	local life = if layers >= 3 then 2.6 else 2.0
	local function env(a: number): number -- 0 shown .. 1 gone: in over 0.15 of its life, out over the last 0.4
		return if a < 0.15 then 1 - a / 0.15 elseif a < 0.6 then 0 else (a - 0.6) / 0.4
	end
	-- 1: the gilded circle (the rune circle's starlit cell) and its inner ring turning against it
	local outer, ring = decal(g + Vector3.new(0, 0.02, 0), r, ART.rune_circle, AURA_GOLD, 1, life, { Vector2.new(512, 512), Vector2.new(512, 512) }, -2)
	local inner, rim = decal(g + Vector3.new(0, 0.03, 0), r * 0.6, ART.rune_circle, AURA_GOLD, 1, life, { Vector2.new(0, 512), Vector2.new(512, 512) }, -2)
	own(character, outer)
	own(character, inner)
	Kit.sound("bk_flourish_t4", point(g), 0.45, 0.9)
	-- 2: the leaves, a ring orbiting against the circle, rising from the waist to over the head
	local leaves = {}
	if layers >= 2 and not still then
		for i = 1, AURA_LEAVES do
			local l = take("auraLeaf", newLeaf)
			l.Transparency = 1
			own(character, l)
			give("auraLeaf", l, life)
			leaves[i] = l
		end
		counted("p", AURA_LEAVES, life)
	end
	-- 3: the column, its light and (yours) the grade and the vignette
	if layers >= 3 then
		local top3 = g + Vector3.new(0, 70, 0)
		own(character, beam(g, top3, ART.skyfall, AURA_GOLD, life, { mode = Enum.TextureMode.Stretch, w0 = 7, w1 = 3 }))
		own(character, beam(g, top3, ART.skyfall, WHITE:Lerp(AURA_GOLD, 0.4), life, { mode = Enum.TextureMode.Stretch, w0 = 2.2, w1 = 0.8 }))
		Kit.flash(g + Vector3.new(0, 4, 0), AURA_GOLD, 3, 30, life * 0.7)
		Kit.sound("t4_sun_release", point(g), 0.55, 0.85)
		if not still then
			if not grade or not grade.Parent then
				grade = Instance.new("ColorCorrectionEffect")
				grade.Name = "DemoAuraGrade"
				grade.Enabled = false
				grade.Parent = workspace.CurrentCamera
			end
			local cc = grade :: ColorCorrectionEffect
			cc.Enabled = true
			edge.ImageColor3, edge.ImageRectOffset = AURA_GOLD, Vector2.zero
			animate(0.7, function(a)
				local v = if a < 0.35 then a / 0.35 else 1 - (a - 0.35) / 0.65 -- (one pulse, no flashing)
				cc.Brightness, cc.Contrast, cc.TintColor = 0.06 * v, 0.08 * v, WHITE:Lerp(Color3.fromRGB(255, 232, 196), v)
				edge.ImageTransparency = 1 - 0.3 * v
				if a >= 1 then
					cc.Enabled = false
					edge.ImageTransparency = 1
				end
			end)
		end
	end
	local h = root.Position.Y - g.Y
	animate(life, function(a)
		local e = env(a)
		local grow = if still then 1 else 0.6 + 0.4 * (1 - (1 - math.min(1, a / 0.15)) ^ 2)
		if not killed[outer] then
			outer.Size = Vector3.new(2 * r * grow, 0.05, 2 * r * grow)
			ring.ImageTransparency = 0.15 + 0.85 * e
			ring.Rotation = if still then 0 else a * 40
		end
		if not killed[inner] then
			inner.Size = Vector3.new(1.2 * r * grow, 0.05, 1.2 * r * grow)
			rim.ImageTransparency = 0.25 + 0.75 * e
			rim.Rotation = if still then 0 else -a * 70
		end
		for i, l in leaves do
			if not killed[l] then
				local ang = i / AURA_LEAVES * math.pi * 2 - a * 2.6 -- (against the circle's turn)
				local rr = 3.4 + 0.5 * math.sin(i * 1.7)
				local y = h - 1 + 3.2 * a + 0.4 * math.sin(i * 2.3)
				local at = g + Vector3.new(math.cos(ang) * rr, y, math.sin(ang) * rr)
				l.CFrame = CFrame.lookAt(at, Vector3.new(g.X, at.Y, g.Z)) * CFrame.Angles(math.rad(15), 0, math.rad(20 * math.sin(a * 6 + i)))
				l.Transparency = e
			end
		end
	end)
	return layers
end

local REACT_SOUND = { stoke = "x_stoke", alight = "x_alight", flare = "x_flare", charcoal = "x_charcoal", tangle = "x_tangle", sear = "x_sear", wither = "x_wither", zenith = "x_zenith" }
function WeaveFx.react(character: Model, id: string, name: string, at: Vector3)
	local color = colorOf(id)
	local tier, k = castTier(character, at)
	local g = ground(at, 6) or at - Vector3.new(0, 2.9, 0)
	local r = N.react
	flash(at, color, 8) -- (as today, every reaction)
	if name == "zenith" then -- tell: the gold ring r 5 for 0.6 s, then the pillar
		tellEdge(g, r.zenith.radius, ROOT_COLOR.sun, r.zenith.tell)
		local _, i = decal(g, r.zenith.radius / 0.925, ART.zenith_ring, WHITE, 0.1, r.zenith.tell) -- (its band peaks at 0.90-0.95 of the image)
		Kit.sound("x_zenith_tell", point(g), 0.8)
		Kit.tween(i, r.zenith.tell, { Rotation = if reduced() then 0 else 45 })
		task.delay(r.zenith.tell, function()
			beam(g + Vector3.new(0, 30, 0), g, ART.skyfall, ROOT_COLOR.sun, 0.35, { mode = Enum.TextureMode.Stretch, w = 3 })
			Kit.sound("x_zenith", point(g), 0.9)
			Kit.flash(g, ROOT_COLOR.sun, LIGHT.brightness, LIGHT.range, 0.4)
		end)
	else
		Kit.sound(REACT_SOUND[name] or "x_stoke", point(at), 0.8)
		Kit.flash(at, color, LIGHT.brightness, LIGHT.range, 0.4)
	end
	if name == "charcoal" then -- tell: the dark patch r 6 for its 3 s
		tellEdge(g, r.charcoal.radius, Color3.fromRGB(170, 160, 150), r.charcoal.lasts) -- (light ash: ASH read as nothing on dark ground)
		local _, i = decal(g, r.charcoal.radius, ART.charcoal, WHITE, 0.1, r.charcoal.lasts)
		task.delay(r.charcoal.lasts - 0.5, function()
			Kit.tween(i, 0.5, { ImageTransparency = 1 })
		end)
		emit("ash", g, ASH, 6, k)
	elseif name == "alight" then -- tell: the ember edge ring r 8 flashes 0.3 s
		tellEdge(g, r.alight.radius, ROOT_COLOR.ember, TELL.alight[2])
		local _, i = decal(g, r.alight.radius / 0.925, ART.shockring, ROOT_COLOR.ember, 0.1, TELL.alight[2])
		Kit.tween(i, TELL.alight[2], { ImageTransparency = 1 })
		emit("lick", g, ROOT_COLOR.ember, 10, k, 1.4)
	elseif name == "stoke" then
		emit("lick", at, ACCENT.ember[1], 12, k)
	elseif name == "flare" then
		emit("glint", at, ROOT_COLOR.sun, 6, k, 1.6)
	elseif name == "tangle" then
		emit("spark", g, ROOT_COLOR.thorn, 12, k, 0.8)
	elseif name == "sear" then
		runeStamp(g, ROOT_COLOR.sun, 2, 0.6, 2)
	elseif name == "wither" then
		emit("ash", at, Color3.fromRGB(150, 140, 110), 8, k, 0.7)
	end
	if tier >= 2 then
		shock(g, ACCENT[rootOf(id)][tier], 4)
	end
	if tier >= 4 then
		emit("mote", at, STAR, 8, k)
	end
end

-- lost and misfire: the same grey puff and fizzle (2.4: a misfire is no tell)
function WeaveFx.lost(character: Model)
	kill(character)
	local w = windups[character]
	windups[character] = nil
	if w and os.clock() < w[3] then -- (still winding up: no release catch, no full ball for a cast that never came)
		w[1]:Stop()
		w[2].Transparency = 1
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local at = root.Position + Vector3.new(0, 1, 0)
		flash(at, ASH, 2)
		emit("ash", at, ASH, 6, 1, 0.6)
		Kit.sound("x_fizzle", point(at), 0.7)
	end
end

-- the Halo bind: the r 2.5 ring follows the bound body and ends on cut or at bind end
local binds: { [Instance]: () -> () } = {}
function WeaveFx.bind(character: Model, id: string, foe: Instance, secs: number)
	local fr = foe:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not fr then
		return
	end
	if binds[foe] then
		binds[foe]()
	end
	Kit.sound("i_halo_clasp", fr, 0.8)
	local tier = castTier(character, fr.Position)
	local color = ROOT_COLOR.sun
	local ring: BasePart? = nil
	local parts, rel = {}, {}
	if ready(MESH.m_halo_ring.MeshId) then
		ring = mesh("m_halo_ring", secs + 0.05)
		ring.Color, ring.Transparency = color, 0.2
	else
		parts, rel = ringParts(fr.Position - Vector3.new(0, TELL.bind, 0), TELL.bind, color, 0.2, secs + 0.05)
	end
	local rune = nil
	if tier >= 3 then
		rune = decal(fr.Position - Vector3.new(0, TELL.bind + 0.02, 0), TELL.bind * 1.2, ART.rune_circle, ACCENT.sun[3], 0.6, secs, { Vector2.zero, Vector2.new(512, 512) }, -1)
	end
	if tier >= 4 then
		skyfall(fr.Position - Vector3.new(0, TELL.bind, 0), 0.4)
	end
	local spin = 0
	local stop = animate(secs, function(_, dt)
		if not fr.Parent then
			return
		end
		local at = CFrame.new(fr.Position - Vector3.new(0, TELL.bind, 0))
		spin += dt * (if reduced() then 0 else 0.8)
		if ring then
			ring.CFrame = at * CFrame.Angles(0, spin, 0)
		end
		for i, p in parts do
			p.CFrame = at * rel[i]
		end
		if rune then
			rune.CFrame = at * CFrame.new(0, -0.02, 0)
		end
	end)
	local over = false
	local function finish()
		if over then
			return
		end
		over = true
		stop()
		binds[foe] = nil
		for _, x in { ring, rune, table.unpack(parts) } do
			if x then
				killed[x] = true
				hide(x)
			end
		end
	end
	binds[foe] = finish
	task.delay(secs, finish)
end
function WeaveFx.cut(foe: Instance)
	local f = binds[foe]
	if not f then
		return
	end
	f()
	local fr = foe:FindFirstChild("HumanoidRootPart") :: BasePart?
	if fr then
		local at = fr.Position - Vector3.new(0, TELL.bind, 0)
		emit("glint", at, ROOT_COLOR.sun, 12, 1)
		Kit.sound("i_halo_cut", point(at), 0.8)
	end
end

-- everything fetched on join (3.1)
task.spawn(function()
	local list = {}
	for key, n in ART do
		if key == "magic_base" or key == "magic_tier" then
			local s = Instance.new("Sound")
			s.SoundId = img(n)
			table.insert(list, s)
		else
			table.insert(list, img(n))
		end
	end
	for _, m in MESH:GetChildren() do
		table.insert(list, m)
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, list)
end)

do -- self-check (vfx_spec 9.2)
	for key, n in ART do
		assert(typeof(n) == "number" and n > 0, "[WeaveFx] ART." .. key)
	end
	for _, name in { "m_ember_tongue", "m_sun_cage", "m_slug_coal", "m_needle_shard", "m_halo_ring", "m_dawn_head" } do
		assert(MESH:FindFirstChild(name), "[WeaveFx] mesh template " .. name)
	end
	local t = WeaveFx.tierOf
	assert(t(0) == 0 and t(2) == 1 and t(3) == 2 and t(4) == 2 and t(5) == 3 and t(6) == 3 and t(7) == 4 and t(8) == 4, "[WeaveFx] tierOf")
	local r = N.react
	assert(TELL.zenith[1] == r.zenith.radius and TELL.zenith[2] == r.zenith.tell and TELL.charcoal[1] == r.charcoal.radius and TELL.charcoal[2] == r.charcoal.lasts
		and TELL.alight[1] == r.alight.radius and TELL.flare == r.flare.radius, "[WeaveFx] reaction tells")
	assert(TELL.core == 0.45 and TELL.trail == 0.15 and TELL.line == 0.3 and TELL.lineLife == 0.3 and TELL.bind == 2.5 and TELL.landing == 4 and TELL.glowT == 0.75, "[WeaveFx] tell numbers")
end

return WeaveFx
