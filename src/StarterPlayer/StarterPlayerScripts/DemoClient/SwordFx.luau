--!nonstrict
-- SwordFx
-- The kit swords' effects, driven by what the demo already broadcasts (no new remotes):
--   draw   the local blade appears in the character's Weapon folder -> a thorn blade's aura flares
--   swing  the Controller lights the blade's Trail -> an edge smear on the real steel (core + faint ghost, tier layers)
--   hit    the server's "Damage" / "Hurt" fx (victim, amount, kind, by) -> by what was struck: a cut line through a
--          body, streak sparks off plate and bone; a crit draws its slash arc (everyone sees it)
--   skills the sword tracks' markers (SwordMoves.mark, own and mirrored bodies alike) -> SwordFx.oathTell / oathHit /
--          kindled / flourish / starGlint / starDrop / starHit / courtPlant; the Court's zone part -> SwordFx.court
-- Sword polish pass 2026-12-08 (emb_notes/progression/build/sword_vfx_spec.md; owner: "trail bigger than the blade,
-- too bright, crits a boring circle on the ground"): trails sit on the outer edge and never span past the steel,
-- nothing blooms, crits and skills are slash arcs, impact frames, cracks with ember seams, afterimages. All cosmetic:
-- no damage, hitbox or timing is read or changed here.
-- Reads DemoConfig.SWORD_VFX[weapon.vfx] (see ReplicatedStorage.Demo.SwordKit). Vines come from the
-- demo's own Vines module, so they match the Binding's thorns everywhere else.
-- Boot requires this once:  require(modules.SwordFx)
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local DemoConfig = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("DemoConfig"))
local PALETTE = require(ReplicatedStorage.Demo:WaitForChild("Thorn")).PALETTE
local LIGHT = DemoConfig.FX.light -- (P8b: the effect light limits)
local State = require(script.Parent.State)
local Vines = require(script.Parent.Vines)
local Kit = require(script.Parent.Kit)
local CameraRig = require(script.Parent.CameraRig) :: any
local SwordSfx = require(script.Parent.SwordSfx) :: any
local Rubble = require(script.Parent.Debris) :: any

local SwordFx = {}
local player = Players.LocalPlayer
local DIRT = Color3.fromRGB(70, 58, 48)
local SPARK = Kit.ART.flare
local EMBER = Color3.fromRGB(255, 150, 70)
local STARLIGHT = Color3.fromRGB(210, 200, 170)
local NSK = NumberSequenceKeypoint.new
-- the approved images this reuses (emb_assets/vfx_magic/uploaded_ids_fx.json, uploaded_ids_ground.json)
local TX = {
	streak = "rbxassetid://121042910547963", glint = "rbxassetid://101338516615159", mote = "rbxassetid://75067120003578",
	ember = "rbxassetid://71274950187412", smoke = "rbxassetid://75722298095419", sheath = "rbxassetid://103953257921820",
	thread = "rbxassetid://121652176866944", ring = "rbxassetid://135402351105722",
	slash = "rbxassetid://133059891382551", scorch = "rbxassetid://92304662414642", burst = "rbxassetid://119020759169107", -- (polish 2: tx_slash_crescent, tx_ground_scorch, tx_impact_burst_8x8)
}
SwordFx.TX = TX

local folder = Instance.new("Folder")
folder.Name = "SwordFx"
folder.Parent = workspace
local garden = Vines.garden(folder)
RunService.RenderStepped:Connect(function()
	if #garden.list > 0 then
		garden:draw()
	end
end)

local function weaponOf(character: Model?)
	local id = character and character:GetAttribute("Weapon")
	local weapon = id and DemoConfig.WEAPONS[id]
	return weapon, weapon and weapon.vfx and DemoConfig.SWORD_VFX[weapon.vfx]
end

local function bladeOf(character: Model?): BasePart?
	local held = character and character:FindFirstChild("Weapon")
	return held and held:FindFirstChild("Blade")
end

local function animate(duration: number, fn: (number) -> ())
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - t0) / duration, 0, 1)
		fn(k)
		if k >= 1 then
			conn:Disconnect()
		end
	end)
end

----- sparks (draw flare, thorn veins) -----
local function sparks(at: Vector3 | BasePart, color: Color3, count: number, speed: number, size: number)
	local host = if typeof(at) == "Instance" then at else nil
	local holder
	if not host then
		holder = Instance.new("Part")
		holder.Anchored = true
		holder.CanCollide = false
		holder.CanQuery = false
		holder.Transparency = 1
		holder.Size = Vector3.new(0.2, 0.2, 0.2)
		holder.CFrame = CFrame.new(at)
		holder.Parent = folder
		host = holder
	end
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARK
	e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	e.LightEmission = 0.5 -- (polish 12-08: under the bloom)
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0, 1)
	e.Lifetime = NumberRange.new(0.15, 0.35)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -14, 0)
	e.Drag = 2
	e.Rate = 0
	e.Enabled = false
	e.Parent = host
	e:Emit(count)
	task.delay(1.2, function()
		e:Destroy()
		if holder then
			holder:Destroy()
		end
	end)
end

----- the thorn burst: vines out of the ground round a body -----
local function bezier(a, b, c, d, t)
	local u = 1 - t
	return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
end

local function ground(at: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, player.Character }
	local hit = workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -9, 0), params)
	return if hit then hit.Position else at - Vector3.new(0, 2.5, 0)
end

function SwordFx.thornBurst(victim: Model, spec)
	local root = victim:FindFirstChild("HumanoidRootPart") or victim:FindFirstChild("Torso") or victim.PrimaryPart
	if not root then
		return
	end
	local centre = root.Position
	local floor = ground(centre)
	local ring = math.random() * math.pi * 2
	for i = 1, spec.vines do
		local a = ring + (i - 1) / spec.vines * math.pi * 2 + (math.random() - 0.5) * 0.6
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local from = floor + out * spec.reach * (0.8 + math.random() * 0.4)
		local to = centre + out * 0.45 + Vector3.new(0, (math.random() - 0.5) * 1.4, 0)
		local up = spec.up * (0.8 + math.random() * 0.4)
		local v = garden:vine(function(t: number): Vector3
			return bezier(from - Vector3.new(0, 0.7, 0), from + Vector3.new(0, up, 0), to + out * 1.2 + Vector3.new(0, 0.8, 0), to, t)
		end, 9, spec.radius, 0.6)
		v.still = true
		v.glow = 1
		v.color = Color3.new(1, 1, 1) -- (BARK x white: the palette's bark, as every cast's)
		animate(spec.grow, function(k)
			v.growth = Vines.ease(k)
		end)
		task.delay(spec.grow + spec.hold, function()
			animate(spec.wither, function(k)
				v.growth = 1 - k * k
			end)
			task.delay(spec.wither + 0.05, function()
				garden:remove(v)
			end)
		end)
		Kit.puff(from + Vector3.new(0, 0.2, 0), DIRT, 2, 0.6)
	end
	-- an ember flash on the body
	local light = Instance.new("PointLight")
	light.Color = PALETTE.vein
	light.Range = 8
	light.Brightness = 0
	light.Parent = root
	TweenService:Create(light, TweenInfo.new(0.12), { Brightness = math.min(1.5, LIGHT.brightness) }):Play()
	task.delay(0.15, function()
		TweenService:Create(light, TweenInfo.new(spec.hold), { Brightness = 0 }):Play()
		task.delay(spec.hold + 0.1, function()
			light:Destroy()
		end)
	end)
end

----- the shared pieces (spec 0, 2.3, 3): holders, particles, arcs, cut lines, cracks, ghosts, the impact frame -----
-- shortcut: crit / skill pieces are made per event and destroyed (no pool); they fire a few times a fight, never per
-- swing. Pool them if a profile shows them.
local function holderAt(cf: CFrame, life: number): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency, p.Size, p.CFrame = 1, Vector3.one * 0.2, cf
	p.Parent = folder
	task.delay(life, p.Destroy, p)
	return p
end
local function far(at: Vector3): boolean
	return (workspace.CurrentCamera.CFrame.Position - at).Magnitude > 120 -- (spec 0.4: skipped past 120 studs)
end
local function emit(cf: CFrame, n: number, props: { [string]: any }): ParticleEmitter
	local h = holderAt(cf, 2.5)
	local e = Instance.new("ParticleEmitter")
	e.Rate, e.Enabled, e.LightInfluence, e.ZOffset = 0, false, 0, 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = h
	e:Emit(math.min(n, 60)) -- (spec 0.4: 60 a piece at most)
	return e
end
local function look(at: Vector3, dir: Vector3?): CFrame
	return if dir and dir.Magnitude > 1e-3 then CFrame.lookAlong(at, dir.Unit) else CFrame.new(at) * CFrame.Angles(-math.pi / 2, 0, 0)
end
-- streak sparks in a cone along `dir` (the edge's travel)
function SwordFx.streaks(at: Vector3, dir: Vector3?, n: number, color: Color3?, speed: number?, cone: number?)
	emit(look(at, dir), n, { Texture = TX.streak, Orientation = Enum.ParticleOrientation.VelocityParallel, EmissionDirection = Enum.NormalId.Front,
		Color = ColorSequence.new(color or Color3.fromRGB(255, 190, 120), Color3.fromRGB(200, 80, 30)), LightEmission = 0.5,
		Size = NumberSequence.new(0.12, 0.05), Squash = NumberSequence.new(1.6, 0.4), Transparency = NumberSequence.new(0, 1),
		Lifetime = NumberRange.new(0.15, 0.3), Speed = NumberRange.new((speed or 32) * 0.75, speed or 32),
		SpreadAngle = Vector2.new(cone or 25, cone or 25), Drag = 3, Acceleration = Vector3.new(0, -40, 0) })
end
-- embers flung along `dir`, falling
function SwordFx.embers(at: Vector3, dir: Vector3?, n: number, speed: number?, cone: number?)
	emit(look(at, dir), n, { Texture = TX.ember, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		EmissionDirection = Enum.NormalId.Front, Color = ColorSequence.new(EMBER, Color3.fromRGB(150, 50, 20)), LightEmission = 0.4,
		Size = NumberSequence.new(0.18, 0.05), Transparency = NumberSequence.new(0.1, 1), Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new((speed or 12) * 0.6, speed or 12), SpreadAngle = Vector2.new(cone or 30, cone or 30), Drag = 2, Acceleration = Vector3.new(0, -18, 0) })
end
-- star motes that drift up and settle (T4)
function SwordFx.motes(at: Vector3, n: number, color: Color3?)
	emit(CFrame.new(at), n, { Texture = TX.mote, Color = ColorSequence.new(color or STARLIGHT), LightEmission = 0.4, Size = NumberSequence.new(0.18, 0),
		Transparency = NumberSequence.new(0.2, 1), Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180),
		Drag = 4, Acceleration = Vector3.new(0, 1.5, 0) })
end
-- dust / breath puffs thrown along `dir`
function SwordFx.smoke(at: Vector3, dir: Vector3?, n: number, color: Color3?, size: number?, speed: number?, cone: number?)
	local s = size or 0.9
	emit(look(at, dir), n, { Texture = TX.smoke, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		EmissionDirection = Enum.NormalId.Front, Color = ColorSequence.new(color or Color3.fromRGB(150, 140, 128)), LightInfluence = 0.6,
		Size = NumberSequence.new(s * 0.45, s), Transparency = NumberSequence.new(0.6, 1), Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new((speed or 2) * 0.6, speed or 2), SpreadAngle = Vector2.new(cone or 25, cone or 25), Drag = 2.5 })
end
-- a shockwave ring laid on the floor: out to `radius` in `life` s and gone (the only ring anywhere, and it moves)
function SwordFx.shock(at: Vector3, radius: number, life: number, color: Color3?)
	emit(CFrame.new(ground(at) + Vector3.new(0, 0.12, 0)), 1, { Texture = TX.ring, Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		EmissionDirection = Enum.NormalId.Top, Speed = NumberRange.new(0.01), Lifetime = NumberRange.new(life), LockedToPart = true,
		Size = NumberSequence.new({ NSK(0, 0.6), NSK(1, radius * 2) }), Transparency = NumberSequence.new({ NSK(0, 0.55), NSK(1, 1) }),
		Color = ColorSequence.new(color or Color3.fromRGB(230, 200, 170)), LightEmission = 0.3 })
end

-- (polish 2) a scorch burnt where a blow struck the floor (tx_ground_scorch), faded out by `life`
function SwordFx.scorch(at: Vector3, size: number, life: number)
	local g = ground(at)
	local p = holderAt(CFrame.new(g + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0), life + 0.1)
	p.Size = Vector3.new(size, 0.05, size)
	local d = Instance.new("Decal")
	d.Face, d.Texture, d.Transparency = Enum.NormalId.Top, TX.scorch, 0.1
	d.Parent = p
	TweenService:Create(d, TweenInfo.new(math.min(1, life * 0.5), Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, life - math.min(1, life * 0.5)), { Transparency = 1 }):Play()
end
-- (polish 2) the impact itself: one hot flipbook burst at the point, a breath long
function SwordFx.burst(at: Vector3, size: number, color: Color3?)
	emit(CFrame.new(at), 1, { Texture = TX.burst, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = ColorSequence.new(color or Color3.fromRGB(255, 196, 140)), LightEmission = 0.4, Size = NumberSequence.new(size * 0.6, size),
		Transparency = NumberSequence.new(0.15, 1), Lifetime = NumberRange.new(0.22), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 360), ZOffset = 0.5 })
end
-- (polish 2) sparks skimming out along the floor round `at`, `n` of them, no cube rubble
function SwordFx.skim(at: Vector3, n: number, speed: number)
	for i = 1, n do
		local a = (i + math.random() * 0.6) / n * math.pi * 2
		SwordFx.streaks(at, Vector3.new(math.cos(a), 0.25, math.sin(a)), 2, nil, speed, 12)
	end
end

-- A slash arc (polish 2; owner: "make it cool"): a crescent in the plane (u, v) round `c`, radius r (to r1 while it
-- travels), `span` degrees centred on u, drawn the way the blade drew it: the leading horn sweeps out along v over the
-- first 40% of its life with a glint on it, then the tail wipes after it and it is gone. Two layers: a flat band in
-- the swing plane (tx_slash_crescent: the hard edge on the radius, the smear inside it; attachment +Y = out) and a
-- thin hot line on the edge that faces the camera, so it still reads edge-on. An optional rim just outside.
-- `hold` > 0 (a thrown crescent): drawn whole at once, held while it travels, then faded.
-- opts: c, u, v, r, r1, span, w, color, rim, floor, life, hold, drift, delay, glint (false: none)
function SwordFx.arc(o: { [string]: any })
	local function go()
		local life = o.life or 0.18
		local h = holderAt(CFrame.new(o.c), life + 0.1)
		local u, v = o.u.Unit, (o.v - o.u.Unit * o.v:Dot(o.u.Unit)).Unit
		local w = o.w or 0.5
		local col = o.color or STARLIGHT
		local layers = {}
		local function layer(width: number, color: Color3, out: number, face: boolean, tex: boolean, emission: number, z: number)
			local a = { Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Attachment") }
			for _, x in a do
				x.Parent = h
			end
			local bs = {}
			for i = 1, 2 do
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = a[i], a[i + 1]
				b.Width0, b.Width1 = if i == 1 then width * 0.1 else width, if i == 1 then width else width * 0.1
				b.Segments, b.FaceCamera, b.ZOffset = 20, face, z
				b.Color = ColorSequence.new(color)
				b.LightEmission, b.LightInfluence = emission, 0.25
				b.Transparency = NumberSequence.new(1)
				if tex then
					b.Texture, b.TextureMode, b.TextureLength = TX.slash, Enum.TextureMode.Stretch, 1
				end
				b.Parent = h
				bs[i] = b
			end
			table.insert(layers, { a = a, b = bs, out = out, tex = tex })
		end
		layer(w * 2.4, col, -w * 0.95, false, true, 0.3, 0) -- (the band: its outer edge on the radius)
		layer(w * 0.2, col:Lerp(Color3.new(1, 1, 1), 0.4), 0, true, false, 0.4, 0.1) -- (the hot edge)
		if o.rim then
			layer(w * 0.28, o.rim, w * 0.22, true, false, 0.35, 0.05)
		end
		local floorT, hold = o.floor or 0.2, o.hold or 0
		local half0 = math.rad(o.span or 150) / 2
		local glinted = o.glint == false or life < 0.12
		local t0 = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local k = math.clamp((os.clock() - t0) / life, 0, 1)
			local s, e, tr, r
			if hold > 0 then -- (thrown: whole, travelling, then fading)
				local travel = math.min(1, k / hold)
				local fade = if k <= hold then 0 else (k - hold) / math.max(1e-3, 1 - hold)
				r = (o.r or 3) + ((o.r1 or o.r or 3) - (o.r or 3)) * travel
				local half = half0 * (0.9 + 0.22 * fade)
				s, e, tr = -half, half, floorT + (1 - floorT) * fade ^ 1.5
			else -- (drawn: the horn sweeps out, then the tail wipes after it)
				local grow = 1 - (1 - math.min(1, k / 0.4)) ^ 3
				local wipe = math.max(0, (k - 0.4) / 0.6)
				r = (o.r or 3) + ((o.r1 or o.r or 3) - (o.r or 3)) * k
				e = -half0 + 2 * half0 * grow
				s = -half0 + (e + half0) * 0.92 * wipe ^ 1.3
				tr = floorT + (1 - floorT) * wipe ^ 1.5
			end
			local centre = if o.drift then o.drift * (if hold > 0 then math.min(1, k / hold) else k) else Vector3.zero
			for _, L in layers do
				local R = math.max(0.2, r + L.out)
				local m = (s + e) / 2
				local kk = 4 / 3 * math.tan((e - s) / 8) * R -- (a Bezier handle for each half of what is drawn)
				for i, ang in { s, m, e } do
					local radial = u * math.cos(ang) + v * math.sin(ang)
					L.a[i].CFrame = CFrame.fromMatrix(radial * R + centre, -u * math.sin(ang) + v * math.cos(ang), radial)
				end
				for _, b in L.b do
					b.CurveSize0, b.CurveSize1 = kk, kk
					b.Transparency = NumberSequence.new(if L.tex then tr else math.min(1, tr + 0.1))
				end
			end
			if not glinted and k >= 0.4 then -- (the glint on the horn as the stroke lands)
				glinted = true
				local horn = h.Position + centre + (u * math.cos(e) + v * math.sin(e)) * r
				emit(CFrame.new(horn), 1, { Texture = TX.glint, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
					Color = ColorSequence.new(col:Lerp(Color3.new(1, 1, 1), 0.5)), LightEmission = 0.45, Size = NumberSequence.new({ NSK(0, w * 2.4), NSK(1, 0) }),
					Transparency = NumberSequence.new(0.1, 1), Lifetime = NumberRange.new(0.12), Speed = NumberRange.new(0), ZOffset = 0.5 })
			end
			if k >= 1 or not h.Parent then
				conn:Disconnect()
				h:Destroy()
			end
		end)
	end
	if o.delay and o.delay > 0 then
		task.delay(o.delay, go)
	else
		go()
	end
end

-- the cut line (spec 2.3): a dark line drawn through the body along the swing, with a thin edge in the blade's colour
function SwordFx.cutLine(victim: Model, dir: Vector3, edge: Color3, scale: number?)
	local torso = victim:FindFirstChild("Torso") or victim:FindFirstChild("UpperTorso") or victim:FindFirstChild("HumanoidRootPart")
	if not (torso and torso:IsA("BasePart")) or dir.Magnitude < 1e-3 or far(torso.Position) then
		return
	end
	local s = scale or 1
	local half = dir.Unit * 1.1 * s
	local h = holderAt(CFrame.new(torso.Position), 0.4)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = -half, half
	a0.Parent, a1.Parent = h, h
	local function beam(color: Color3, tr: number, emission: number, influence: number): Beam
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.FaceCamera, b.Segments, b.ZOffset = a0, a1, true, 1, 1.4 -- (drawn over the body it cuts)
		b.Color, b.LightEmission, b.LightInfluence = ColorSequence.new(color), emission, influence
		b.Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.15, tr), NSK(0.85, tr), NSK(1, 1) })
		b.Width0, b.Width1 = 0, 0
		b.Parent = h
		return b
	end
	local core, rim = beam(Color3.fromRGB(40, 8, 8), 0.1, 0, 1), beam(edge, 0.2, 0.3, 0.3)
	animate(0.033, function(k)
		core.Width0, core.Width1 = 0.12 * s * k, 0.12 * s * k
		rim.Width0, rim.Width1 = 0.03 + 0.12 * s * k, 0.03 + 0.12 * s * k
	end)
	task.delay(0.083, function()
		animate(0.2, function(k)
			core.Width0, core.Width1 = 0.12 * s * (1 - k), 0.12 * s * (1 - k)
			rim.Width0, rim.Width1 = (0.03 + 0.12 * s) * (1 - k), (0.03 + 0.12 * s) * (1 - k)
		end)
	end)
end

-- ground cracks (spec 3.8 / 3.9): `n` jagged lines racing out from `at` to `radius` in `run` s, an ember seam in each that
-- breathes, cools from ember to ash and fades at `life`. opts: angles (their headings), wide, seam (false: none)
function SwordFx.cracks(at: Vector3, n: number, radius: number, run: number, life: number, opts: { [string]: any }?)
	local o = opts or {}
	local floor = ground(at) + Vector3.new(0, 0.03, 0)
	local made, seams = {}, {}
	local start = math.random() * math.pi * 2
	local order = {}
	for i = 1, n do
		table.insert(order, math.random(1, i), i) -- (a shuffle: the race goes round in no set order)
	end
	for i = 1, n do
		local heading = if o.angles then o.angles[i] else start + (i - 1) / n * math.pi * 2 + (math.random() - 0.5) * 0.4
		local lag = (o.stagger or 0) * ((table.find(order, i) or 1) - 1) / math.max(1, n - 1) -- (polish 2: they race out one after another)
		local tip: Part? = nil
		if o.tips then -- (a hot point running ahead of each crack)
			tip = Instance.new("Part")
			local tp = tip :: Part
			tp.Anchored, tp.CanCollide, tp.CanQuery, tp.CanTouch, tp.CastShadow = true, false, false, false, false
			tp.Material, tp.Color, tp.Transparency, tp.Shape = Enum.Material.Neon, Color3.fromRGB(255, 176, 96), 1, Enum.PartType.Ball
			tp.Size, tp.CFrame = Vector3.new(0.28, 0.28, 0.28), CFrame.new(floor)
			tp.Parent = folder
			table.insert(made, tp)
		end
		local p = floor
		local len = radius * (0.75 + math.random() * 0.25)
		for s = 1, 3 do
			local a = heading + (math.random() - 0.5) * 0.55
			local q = p + Vector3.new(math.cos(a), 0, math.sin(a)) * len / 3
			local w = (o.wide or 0.4) * (1 - (s - 1) * 0.3)
			local mid = (p + q) / 2
			local seg = Instance.new("Part")
			seg.Anchored, seg.CanCollide, seg.CanQuery, seg.CanTouch, seg.CastShadow = true, false, false, false, false
			seg.Material, seg.Color = Enum.Material.Slate, Color3.fromRGB(26, 20, 18)
			seg.Size = Vector3.new(w, 0.06, 0.05)
			seg.CFrame = CFrame.lookAt(p, q)
			seg.Parent = folder
			table.insert(made, seg)
			local seam
			if o.seam ~= false then
				seam = Instance.new("Part")
				seam.Anchored, seam.CanCollide, seam.CanQuery, seam.CanTouch, seam.CastShadow = true, false, false, false, false
				seam.Material, seam.Color, seam.Transparency = Enum.Material.Neon, Color3.fromRGB(200, 84, 34), 0.55
				seam.Size = Vector3.new(w * 0.3, 0.07, 0.05)
				seam.CFrame = seg.CFrame
				seam.Parent = folder
				table.insert(made, seam)
				table.insert(seams, seam)
			end
			local delay = lag + run * (s - 1) / 3
			local last = s == 3
			local from = p
			if lag > 0 then
				seg.Transparency = 1
				if seam then
					seam.Transparency = 1
				end
			end
			task.delay(delay, function()
				seg.Transparency = 0
				if seam then
					seam.Transparency = 0.55
				end
				if tip then
					tip.Transparency = 0.1
					tip.CFrame = CFrame.new(from + Vector3.new(0, 0.05, 0))
					TweenService:Create(tip, TweenInfo.new(run / 3), { CFrame = CFrame.new(q + Vector3.new(0, 0.05, 0)) }):Play()
					if last then
						local t = tip
						task.delay(run / 3, function()
							SwordFx.streaks(q + Vector3.new(0, 0.1, 0), (q - from) + Vector3.new(0, 0.4, 0), 3, nil, 12, 30)
							TweenService:Create(t, TweenInfo.new(0.2), { Transparency = 1, Size = Vector3.new(0.05, 0.05, 0.05) }):Play()
						end)
					end
				end
				local l = (q - p).Magnitude
				local cf = CFrame.lookAt(mid, q)
				TweenService:Create(seg, TweenInfo.new(run / 3), { Size = Vector3.new(w, 0.06, l), CFrame = cf }):Play()
				if seam then
					TweenService:Create(seam, TweenInfo.new(run / 3), { Size = Vector3.new(w * 0.3, 0.07, l), CFrame = cf + Vector3.new(0, 0.005, 0) }):Play()
				end
			end)
			p = q
		end
	end
	local t0 = os.clock()
	local breathe
	breathe = RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		if t > life - 1 then
			breathe:Disconnect()
			return
		end
		local tr = 0.62 + 0.13 * math.sin(t * math.pi * 2 / 1.2) -- (the seams breathe, 1.2 s)
		for _, s in seams do
			s.Transparency = tr
		end
	end)
	task.delay(math.max(0, life - 1), function()
		for _, p in made do
			if p.Material == Enum.Material.Neon then
				TweenService:Create(p, TweenInfo.new(1), { Color = Color3.fromRGB(60, 30, 20), Transparency = 1 }):Play()
			else
				TweenService:Create(p, TweenInfo.new(0.8), { Transparency = 1 }):Play()
			end
		end
		task.delay(1.05, function()
			for _, p in made do
				p:Destroy()
			end
		end)
	end)
end

-- a ghost of the blade where it is now (the Kindled wheel, the Oathcut gather): the steel only, tinted, fading
function SwordFx.ghost(character: Model, color: Color3, life: number?, from: number?)
	local blade = bladeOf(character)
	if not blade or far(blade.Position) then
		return
	end
	local g = blade:Clone()
	g:ClearAllChildren()
	g.Anchored, g.CanCollide, g.CanQuery, g.CanTouch, g.CastShadow = true, false, false, false, false
	g.Material, g.Color, g.Transparency = Enum.Material.SmoothPlastic, color, from or 0.7
	if g:IsA("MeshPart") then
		g.TextureID = ""
	end
	g.Parent = folder
	TweenService:Create(g, TweenInfo.new(life or 0.18), { Transparency = 1 }):Play()
	task.delay((life or 0.18) + 0.05, g.Destroy, g)
end
-- a ghost of the whole body (the dash, the gather, the rise)
function SwordFx.afterimage(character: Model, color: Color3, from: number?, life: number?)
	for _, name in { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local g = Instance.new("Part")
			g.Anchored, g.CanCollide, g.CanQuery, g.CanTouch, g.CastShadow = true, false, false, false, false
			g.Size = if name == "Head" then Vector3.new(1.2, 1.2, 1.2) else part.Size
			g.CFrame = part.CFrame
			g.Material, g.Color, g.Transparency = Enum.Material.ForceField, color, from or 0.75
			g.Parent = folder
			TweenService:Create(g, TweenInfo.new(life or 0.3), { Transparency = 1 }):Play()
			task.delay((life or 0.3) + 0.05, g.Destroy, g)
		end
	end
	SwordFx.ghost(character, color, life, from)
end

-- the impact frame (spec 0.2): 2-3 frames of a washed-out world with the two fighters as dark silhouettes, no white
-- flash. Only the attacker's and the victim's screens (the callers check), at most once every 0.35 s (photosensitivity)
local impactCC = Lighting:FindFirstChild("ImpactCC") :: ColorCorrectionEffect?
if not impactCC then
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "ImpactCC"
	cc.Parent = Lighting
	impactCC = cc
end
local impactAt = -math.huge
function SwordFx.impactFrame(frames: number, a: Model?, b: Model?)
	local now = os.clock()
	if now - impactAt < 0.35 then
		return
	end
	impactAt = now
	local cc = impactCC :: ColorCorrectionEffect
	local hs = {}
	for _, m in { a, b } do
		if m and m.Parent then
			local h = Instance.new("Highlight")
			h.Adornee, h.DepthMode = m, Enum.HighlightDepthMode.Occluded
			h.FillColor, h.OutlineColor = Color3.fromRGB(18, 12, 10), Color3.fromRGB(255, 222, 190)
			h.Parent = folder
			table.insert(hs, h)
		end
	end
	local STEPS = { { 0.7, -0.9, -0.05, 0.2 }, { 0.4, -0.5, 0, 0.6 }, { 0.15, -0.2, 0, 1 } }
	task.spawn(function()
		cc.TintColor = Color3.fromRGB(255, 236, 218)
		for i = 1, math.clamp(frames, 1, 3) do
			local s = STEPS[i]
			cc.Contrast, cc.Saturation, cc.Brightness = s[1], s[2], s[3]
			for _, h in hs do
				h.FillTransparency, h.OutlineTransparency = s[4], if s[4] >= 1 then 1 else 0
			end
			RunService.RenderStepped:Wait()
		end
		cc.Contrast, cc.Saturation, cc.Brightness, cc.TintColor = 0, 0, 0, Color3.new(1, 1, 1)
		for _, h in hs do
			h:Destroy()
		end
	end)
end
local function mine(...: Model?): boolean
	local me = player.Character
	for _, m in { ... } do
		if m ~= nil and m == me then
			return true
		end
	end
	return false
end

----- each sword's own trail (polish 12-08, spec 1) -----
-- the core smear rides the outer edge only (TrailCoreIn to TrailTop: `core` is how far up the edge it starts), a faint
-- ghost spans the whole edge, MaxLength caps the sweep, colours are muted and nothing blooms. Then the Star tier on
-- top: T2 (Star 3-4) a thin ember line on the cutting edge, T3 (5-6) the tail toward the Nature's colour, T4 (7-8)
-- starlight with star motes off the tip
local SwordSets = require(ReplicatedStorage.Demo:WaitForChild("SwordSets"))
local SwordPath = require(ReplicatedStorage.Demo:WaitForChild("SwordPath"))
local Thorn = require(ReplicatedStorage.Demo:WaitForChild("Thorn"))
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
SwordFx.TRAIL = {
	LS = { a = rgb(178, 186, 198), b = rgb(96, 104, 120), life = 0.09, t0 = 0.55, core = 0.415, max = 4 }, -- cold steel
	SS = { a = rgb(176, 150, 112), b = rgb(92, 74, 52), life = 0.07, t0 = 0.55, core = 0.415, max = 3.6 }, -- bronze steel
	SR = { a = rgb(176, 70, 64), b = rgb(80, 28, 26), life = 0.07, t0 = 0.58, core = 0.415, max = 3.6, twin = true }, -- oxblood
	FW = { a = rgb(96, 170, 162), b = rgb(36, 84, 90), life = 0.07, t0 = 0.6, core = 0.34, max = 3 }, -- dull teal
	BF = { a = rgb(96, 170, 162), b = rgb(110, 40, 34), life = 0.07, t0 = 0.6, core = 0.34, max = 3, thorn = true },
	MW = { a = rgb(196, 150, 92), b = rgb(110, 70, 34), life = 0.1, t0 = 0.55, core = 0.375, max = 4 }, -- old amber
	TW = { a = rgb(196, 150, 92), b = rgb(130, 44, 24), life = 0.1, t0 = 0.55, core = 0.375, max = 4, thorn = true },
	RF = { a = rgb(198, 110, 64), b = rgb(96, 38, 22), life = 0.11, t0 = 0.55, core = 0.44, max = 5.5 }, -- ember iron
	RB = { a = rgb(198, 110, 64), b = rgb(120, 36, 26), life = 0.11, t0 = 0.55, core = 0.44, max = 5.5, thorn = true },
	GS = { a = rgb(150, 146, 140), b = rgb(72, 68, 64), life = 0.12, t0 = 0.6, core = 0.43, max = 6, dust = true }, -- ash
}
function SwordFx.tier(owner: Player?): number
	local r = SwordPath.realm(owner)
	return if r >= 7 then 4 elseif r >= 5 then 3 elseif r >= 3 then 2 else 1
end
local function ownerOf(character: Model?): Player?
	return character and Players:GetPlayerFromCharacter(character)
end
local function pfxOf(character: Model?): string?
	return character and SwordSets.PFX[character:GetAttribute("Weapon") or ""]
end
local function tierOf(character: Model?): number
	local owner = ownerOf(character)
	return if owner and not SwordSets.magic(owner) then SwordFx.tier(owner) else 1
end
local function attach(blade: Instance, name: string, at: Vector3): Attachment
	local a = blade:FindFirstChild(name) :: Attachment?
	if not a then
		a = Instance.new("Attachment")
		a.Name = name
		a.Parent = blade
	end
	(a :: Attachment).Position = at
	return a :: Attachment
end
-- a layer that lights and goes out with the blade's own trail (the Controller switches only that one)
local function follow(trail: Trail, name: string, a0: Attachment, a1: Attachment, props: { [string]: any }): Trail
	local blade = trail.Parent :: Instance
	local t = blade:FindFirstChild(name) :: Trail?
	if not t then
		t = Instance.new("Trail")
		t.Name = name
		t.Enabled = trail.Enabled
		t.Parent = blade
		local me = t :: Trail
		trail:GetPropertyChangedSignal("Enabled"):Connect(function()
			me.Enabled = trail.Enabled
		end)
	end
	local x = t :: Trail
	x.Attachment0, x.Attachment1 = a0, a1
	x.FaceCamera, x.MinLength, x.TextureMode, x.Texture = false, 0.05, Enum.TextureMode.Stretch, ""
	for k, v in props do
		(x :: any)[k] = v
	end
	return x
end
-- dress a blade's Trail for its sword and its holder's tier (a sword with no set of its own keeps what it had)
function SwordFx.style(trail: Trail, character: Model)
	local s = SwordFx.TRAIL[pfxOf(character) or ""]
	local blade = trail.Parent
	local top, bottom = blade and blade:FindFirstChild("TrailTop"), blade and blade:FindFirstChild("TrailBottom")
	if not (s and top and bottom) then
		return
	end
	local tier = tierOf(character)
	local a, b, t0 = s.a, s.b, s.t0
	if tier == 3 then
		b = b:Lerp(Thorn.NATURE[Thorn.natureKey(character, ownerOf(character))].petal, 0.4) -- (the Nature's own colour in the tail)
	elseif tier >= 4 then
		a, b, t0 = STARLIGHT, rgb(120, 110, 90), 0.5
	end
	local along = top.Position - bottom.Position
	local coreIn = attach(blade, "TrailCoreIn", bottom.Position + along * s.core)
	trail.Attachment0, trail.Attachment1 = top, coreIn
	trail.Color = ColorSequence.new(a, b)
	trail.Lifetime = s.life
	trail.MaxLength = s.max
	trail.WidthScale = NumberSequence.new({ NSK(0, 1), NSK(0.4, 0.6), NSK(1, 0) })
	trail.Transparency = NumberSequence.new({ NSK(0, t0), NSK(0.5, 0.8), NSK(1, 1) })
	trail.LightEmission, trail.LightInfluence, trail.Brightness = if tier >= 2 then 0.25 else 0.15, 0.35, 1
	trail.Texture = ""
	trail.TextureMode = Enum.TextureMode.Stretch
	trail.FaceCamera = false
	trail.MinLength = 0.05
	trail:SetAttribute("T0", t0)
	if not trail:GetAttribute("BigHook") then -- (polish 2: a heavy, finisher or skill swing reads: core edge 0.4, a glint at the apex)
		trail:SetAttribute("BigHook", true)
		trail:GetPropertyChangedSignal("Enabled"):Connect(function()
			if not trail.Enabled then
				return
			end
			local big = trail:GetAttribute("Big") == true
			local from = if big then 0.4 else (trail:GetAttribute("T0") or 0.55)
			trail.Transparency = NumberSequence.new({ NSK(0, from), NSK(0.5, if big then 0.72 else 0.8), NSK(1, 1) })
			SwordFx.apex[character] = if big then { peak = 0, t = os.clock() } else nil
		end)
	end
	trail:SetAttribute("SwordStyle", (pfxOf(character) or "") .. tier) -- (the set and tier it was dressed for: trailOf redresses on a change)
	follow(trail, "SwordGhost", top, bottom, { Color = ColorSequence.new(b), Lifetime = s.life * 0.7, MaxLength = s.max,
		WidthScale = NumberSequence.new(1, 0), Transparency = NumberSequence.new({ NSK(0, 0.86), NSK(1, 1) }), LightEmission = 0, LightInfluence = 0.6 })
	local edge = blade:FindFirstChild("SwordEdge")
	if tier >= 2 then
		local edgeIn = attach(blade, "TrailEdgeIn", top.Position - along.Unit * 0.22)
		follow(trail, "SwordEdge", top, edgeIn, { Color = ColorSequence.new(EMBER), Lifetime = 0.05, MaxLength = s.max,
			WidthScale = NumberSequence.new(1, 0.3), Transparency = NumberSequence.new({ NSK(0, 0.35), NSK(1, 1) }), LightEmission = 0.35, LightInfluence = 0.2 })
	elseif edge then
		edge:Destroy()
	end
	local motes = top:FindFirstChild("SwordMotes4")
	if tier >= 4 and not motes then
		local e = Instance.new("ParticleEmitter")
		e.Name = "SwordMotes4"
		e.Texture, e.Color, e.LightEmission, e.LightInfluence = TX.mote, ColorSequence.new(STARLIGHT), 0.4, 0
		e.Rate, e.Lifetime, e.Speed, e.Drag = 30, NumberRange.new(0.3), NumberRange.new(0.5), 4
		e.Size, e.Transparency, e.SpreadAngle = NumberSequence.new(0.2, 0.12), NumberSequence.new(0.3, 1), Vector2.new(180, 180)
		e.Enabled = trail.Enabled
		e.Parent = top
		trail:GetPropertyChangedSignal("Enabled"):Connect(function()
			e.Enabled = trail.Enabled
		end)
	elseif tier < 4 and motes then
		motes:Destroy()
	end
end
-- the Sword and Rondel's second line: a trail down the rondel, lit with the sword's
local function twinTrail(character: Model, trail: Trail)
	local held = character:FindFirstChild("Weapon")
	local off = held and held:FindFirstChild("Offhand")
	if not (off and off:IsA("BasePart")) or off:FindFirstChild("TwinTrail") then
		return
	end
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Name, bottom.Name = "TwinTop", "TwinBottom"
	top.Position, bottom.Position = Vector3.new(0, off.Size.Y * 0.45, 0), Vector3.new(0, off.Size.Y * 0.2, 0) -- (outer half only, as the sword's core)
	top.Parent, bottom.Parent = off, off
	local t = trail:Clone()
	t.Name = "TwinTrail"
	t.Attachment0, t.Attachment1 = top, bottom
	t.Lifetime, t.MaxLength = 0.06, 2
	t.Parent = off
	trail:GetPropertyChangedSignal("Enabled"):Connect(function()
		t.Enabled = trail.Enabled
	end)
end
-- a body's blade trail, made here if it has none (another player's blade: its owner's Controller made theirs)
local function trailOf(character: Model): Trail?
	local blade = bladeOf(character)
	if not blade then
		return nil
	end
	local t = blade:FindFirstChild("Trail") :: Trail?
	if not t and character == player.Character then
		t = blade:WaitForChild("Trail", 3) :: Trail? -- (your own: the Controller makes it, and lights it per swing)
		if not t then
			return nil
		end
	end
	if not t then
		local top, bottom = blade:FindFirstChild("TrailTop"), blade:FindFirstChild("TrailBottom")
		if not (top and bottom) then
			return nil
		end
		t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = top, bottom
		t.Enabled = false
		t.Parent = blade
	end
	if t:GetAttribute("SwordStyle") ~= (pfxOf(character) or "") .. tierOf(character) then -- (a swapped blade can replicate before its Weapon attribute, a Star can rise)
		SwordFx.style(t, character)
	end
	if pfxOf(character) == "SR" then -- (the rondel comes after the blade, and your own trail is styled by the Controller)
		local trail = t
		task.spawn(function()
			local held = character:FindFirstChild("Weapon")
			if held then
				held:WaitForChild("Offhand", 3)
			end
			twinTrail(character, trail)
		end)
	end
	return t
end
SwordFx.trailOf = trailOf
-- another body's swing as this screen sees it (AnimMirror's Hit marker): its trail lit round the contact
function SwordFx.flick(character: Model, big: boolean?)
	local t = trailOf(character)
	if not t then
		return
	end
	t:SetAttribute("Big", big == true)
	t.Enabled = true
	task.delay(0.16, function()
		t.Enabled = false
	end)
end

----- the swing plane: where each blade has been travelling (for arcs in the real plane of the cut) -----
local swingDir: { [Model]: { any } } = setmetatable({}, { __mode = "k" }) :: any
SwordFx.apex = setmetatable({}, { __mode = "k" }) :: any -- (a big swing's tip speed, for its apex glint)
local function apexGlint(top: Attachment, color: Color3)
	emit(CFrame.new(top.WorldPosition), 1, { Texture = TX.glint, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = ColorSequence.new(color), LightEmission = 0.4, Size = NumberSequence.new({ NSK(0, 1.1), NSK(1, 0.2) }), Transparency = NumberSequence.new(0.15, 1),
		Lifetime = NumberRange.new(0.07), Speed = NumberRange.new(0), ZOffset = 0.4 })
end
local lastTip: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any
RunService.RenderStepped:Connect(function(dt)
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local blade = bladeOf(c)
		local top = blade and blade:FindFirstChild("TrailTop") :: Attachment?
		if c and top then
			local tip = top.WorldPosition
			local prev = lastTip[c]
			lastTip[c] = tip
			if prev and dt > 0 then
				local v = (tip - prev) / dt
				if v.Magnitude > 6 then
					swingDir[c] = { v.Unit, os.clock() }
				end
				local ap = SwordFx.apex[c]
				if ap then -- (the apex: the tip at its fastest, the frame it starts to slow)
					if v.Magnitude > ap.peak then
						ap.peak = v.Magnitude
					elseif ap.peak > 20 and v.Magnitude < ap.peak * 0.8 then
						SwordFx.apex[c] = nil
						if not far(tip) then
							local s = SwordFx.TRAIL[pfxOf(c) or ""]
							apexGlint(top, (if s then s.a else STARLIGHT):Lerp(Color3.new(1, 1, 1), 0.5))
						end
					end
					if ap.t and os.clock() - ap.t > 0.7 then
						SwordFx.apex[c] = nil
					end
				end
			end
		end
	end
end)
-- the plane of `from`'s last cut through `target`: { c = the hand, u = hand to target, v = the way the edge travels,
-- n = the plane's normal, r = the reach }
local function planeOf(from: Model, target: Vector3)
	local blade = bladeOf(from)
	local root = from:FindFirstChild("HumanoidRootPart") :: BasePart?
	local bottom = blade and blade:FindFirstChild("TrailBottom") :: Attachment?
	local hand = if bottom then bottom.WorldPosition elseif root then root.Position + Vector3.new(0, 1, 0) else target - Vector3.new(0, 0, 3)
	local d = target - hand
	if d.Magnitude < 0.5 then
		d = if root then root.CFrame.LookVector * 2 else Vector3.new(0, 0, -2)
	end
	local rec = swingDir[from]
	local travel = if rec and os.clock() - rec[2] < 0.5 then rec[1] elseif root then root.CFrame.RightVector else Vector3.xAxis
	local n = d:Cross(travel)
	if n.Magnitude < 0.05 then
		n = d:Cross(Vector3.yAxis)
		if n.Magnitude < 0.05 then
			n = Vector3.xAxis
		end
	end
	n = n.Unit
	local u = d.Unit
	local v = n:Cross(u)
	if v:Dot(travel) < 0 then
		v, n = -v, -n
	end
	return { c = hand, u = u, v = v, n = n, r = math.clamp(d.Magnitude, 1.5, 6.5) }
end
SwordFx.planeOf = planeOf

----- hits by what was struck, and the crit (spec 2, 3.1; everyone sees these) -----
local function madeOf(model: Model): string
	local kind = model:GetAttribute("Kind")
	return if kind == "Dummy" then "straw" elseif kind == "Skeleton" or kind == "Champion" then "bone" elseif kind == "RaidChampion" then "plate" else "flesh"
end
function SwordFx.crit(from: Model, victim: Model, P, s, riposte: boolean?)
	local torso = victim:FindFirstChild("Torso") or victim:FindFirstChild("HumanoidRootPart")
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	local at = torso.Position
	local tier = tierOf(from)
	local col = s.a:Lerp(Color3.new(1, 1, 1), 0.15)
	local base = { c = P.c, u = P.u, v = P.v, r = P.r + 0.5, span = 150, w = 0.55, color = col, rim = if tier >= 2 then EMBER else nil, floor = 0.2, life = 0.2 }
	SwordFx.arc(base)
	for _, sign in { 1, -1 } do -- (the split: the cut goes through)
		local half = table.clone(base)
		half.delay, half.life, half.floor, half.w, half.rim, half.drift = 0.083, 0.14, 0.3, 0.35, nil, P.n * 0.35 * sign
		half.hold, half.glint = 0.3, false -- (polish 2: the two halves of the cut, whole, sliding apart)
		SwordFx.arc(half)
	end
	if tier >= 3 then -- (the delayed arc: the afterimage of the swing, toward the Nature's colour)
		local owner = ownerOf(from)
		local tint = col:Lerp(Thorn.NATURE[Thorn.natureKey(from, owner)].petal, 0.4)
		local late = table.clone(base)
		late.delay, late.floor, late.color, late.rim, late.life, late.glint = 0.1, 0.5, tint, nil, 0.22, false
		SwordFx.arc(late)
	end
	if riposte and tier >= 4 then -- (a riposte crit at Star 7+: two arcs in an X)
		local x = table.clone(base)
		x.v, x.delay = P.n, 0.05 -- (the same cut turned a quarter about its line)
		SwordFx.arc(x)
	end
	SwordFx.streaks(at, P.v, 8, nil, 30)
	if tier >= 2 then
		SwordFx.embers(at, P.v, 8, 14)
	end
	if tier >= 4 then
		SwordFx.motes(at, 12)
	end
	if madeOf(victim) == "flesh" then
		Kit.blood(at, (P.v + Vector3.new(0, 0.3, 0)).Unit, 12)
	end
	SwordSfx.skill("crit", torso, 0.8)
	if mine(from, victim) then
		SwordFx.impactFrame(if tier >= 3 then 3 else 2, from, victim)
		CameraRig.kick(P.v, 0.6)
	end
end
-- one blow of `from`'s sword on `victim`
function SwordFx.blow(from: Model, victim: Model, crit: boolean, riposte: boolean?, vfx)
	local torso = victim:FindFirstChild("Torso") or victim:FindFirstChild("HumanoidRootPart")
	if not (torso and torso:IsA("BasePart")) or far(torso.Position) then
		return
	end
	local s = SwordFx.TRAIL[pfxOf(from) or ""] or SwordFx.TRAIL.LS
	local P = planeOf(from, torso.Position)
	local made = madeOf(victim)
	if made == "flesh" then -- (no sparks off flesh: the line drawn through the body)
		SwordFx.cutLine(victim, P.v, s.a, if crit then 1 else 0.6)
	elseif made == "plate" then
		SwordFx.streaks(torso.Position, P.v, 12)
	elseif made == "bone" then
		SwordFx.streaks(torso.Position, P.v, 4, Color3.fromRGB(200, 170, 130))
	end
	if crit or riposte then
		SwordFx.crit(from, victim, P, s, riposte)
		if vfx and vfx.thornBurst then -- (a thorn blade's crit: three vines lash out of the cut)
			local spec = table.clone(vfx.thornBurstHeavy or vfx.thornBurst)
			spec.vines = 3
			SwordFx.thornBurst(victim, spec)
		end
	end
end

----- Star 8: the perfect parry's star-glint, a crescent thrown back at the one who swung (spec 3.10; everyone sees it) -----
local function crescent(parrier: Model, attacker: Model)
	local a = parrier:FindFirstChild("HumanoidRootPart") :: BasePart?
	local b = attacker:FindFirstChild("Torso") or attacker:FindFirstChild("HumanoidRootPart")
	if not (a and b and b:IsA("BasePart")) then
		return
	end
	local from, to = a.Position + Vector3.new(0, 1, 0), b.Position
	local dir = to - from
	if dir.Magnitude < 0.5 or far(from) then
		return
	end
	local right = dir.Unit:Cross(Vector3.yAxis)
	right = if right.Magnitude > 0.05 then right.Unit else Vector3.xAxis
	-- one 4-stud crescent, horns back, flown to the attacker in 0.3 s (0.22 was too quick to see)
	SwordFx.arc({ c = from - dir.Unit * 1.2, u = dir.Unit, v = right, r = 2, span = 120, w = 0.5, color = STARLIGHT, rim = Color3.fromRGB(255, 214, 150),
		floor = 0.2, life = 0.42, hold = 0.72, drift = dir })
	SwordSfx.skill("parry_perfect", a, 0.8)
	task.delay(0.3, function()
		if not attacker.Parent then
			return
		end
		local at = b.Position
		local up = Vector3.yAxis
		for _, tilt in { 1, -1 } do -- (a small X on arrival)
			SwordFx.arc({ c = at - (up + right * tilt).Unit * 1.4, u = (up + right * tilt).Unit, v = (right - up * tilt).Unit, r = 1.4, span = 110, w = 0.35,
				color = STARLIGHT, floor = 0.25, life = 0.16 })
		end
		SwordFx.motes(at, 10)
		SwordFx.streaks(at, dir, 8)
		SwordFx.cutLine(attacker, right, STARLIGHT, 0.8)
		if mine(attacker) then
			CameraRig.shake(0.3)
		end
	end)
end

local lastHit: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
State.fxRemote.OnClientEvent:Connect(function(kind, model, amount, hitKind, by, art, who)
	if kind == "Parry" and typeof(model) == "Instance" and typeof(amount) == "Instance" then
		local owner = ownerOf(model)
		if owner and not SwordSets.magic(owner) and SwordPath.realm(owner) >= SwordSets.GLINT.from then
			crescent(model, amount)
		end
		return
	end
	local from = nil
	if kind == "Damage" and not art then
		-- (a plain blow's Damage carries no art id: PvP names the striker last, an NPC's carries no one, so the nearest
		-- sword in reach is taken; shortcut: a guess for VFX only, upgrade if the server ever names NPC strikers)
		local id = if typeof(by) == "number" then by elseif typeof(who) == "number" then who else nil
		local attacker = id and Players:GetPlayerByUserId(id)
		from = attacker and attacker.Character
		local torso = not from and typeof(model) == "Instance" and model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if torso then
			local best = 12
			for _, p in Players:GetPlayers() do
				local r = p.Character and p.Character ~= model and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r and pfxOf(p.Character) and (r.Position - torso.Position).Magnitude < best then
					from, best = p.Character, (r.Position - torso.Position).Magnitude
				end
			end
		end
	elseif kind == "Hurt" and typeof(amount) == "Instance" then
		from = amount -- (a player struck: Hurt(victim, attacker, damage), PvP included)
	end
	if not from or typeof(model) ~= "Instance" then
		return
	end
	local _, vfx = weaponOf(from)
	if not vfx and not pfxOf(from) then
		return
	end
	local crit = kind == "Damage" and hitKind == "crit"
	local riposte = kind == "Damage" and hitKind == "riposte"
	local now = os.clock()
	if not (crit or riposte) and now - (lastHit[model] or -math.huge) < 0.12 then
		return -- (PvP sends a blow as Hurt and as Damage: one mark for it)
	end
	lastHit[model] = now
	SwordFx.blow(from, model, crit, riposte, vfx)
end)

----- the sword techniques (SwordMoves wires the markers here; spec 3.2-3.9) -----
local function rootOf(c: Model?): BasePart?
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function flatLook(c: Model): Vector3
	local root = rootOf(c)
	local l = if root then root.CFrame.LookVector * Vector3.new(1, 0, 1) else Vector3.new(0, 0, -1)
	return if l.Magnitude > 1e-3 then l.Unit else Vector3.new(0, 0, -1)
end
-- the body this one is most likely cutting: the nearest other body within `reach` in front (a guess for VFX only)
local function foeOf(c: Model, reach: number): Model?
	local root = rootOf(c)
	if not root then
		return nil
	end
	local best, bestD = nil, reach
	local fwd = flatLook(c)
	local function try(m: Instance)
		if m == c or not m:IsA("Model") or not m:FindFirstChildOfClass("Humanoid") then
			return
		end
		local r = rootOf(m :: Model)
		if r then
			local d = r.Position - root.Position
			if d.Magnitude < bestD and (d.Magnitude < 2 or (d * Vector3.new(1, 0, 1)).Unit:Dot(fwd) > 0.3) then
				best, bestD = m :: Model, d.Magnitude
			end
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			try(p.Character)
		end
	end
	if CameraRig.lockTarget and c == player.Character then
		try(CameraRig.lockTarget)
	end
	return best
end
local function tipOf(c: Model): Vector3?
	local blade = bladeOf(c)
	local top = blade and blade:FindFirstChild("TrailTop") :: Attachment?
	return top and top.WorldPosition
end
-- a band of light that runs up the edge from guard to tip over `time` (Ember Breath, the Ledger, Flare Edge's heat)
function SwordFx.edgePulse(c: Model, time: number, color: Color3?, hold: boolean?)
	local blade = bladeOf(c)
	local top, coreIn = blade and blade:FindFirstChild("TrailTop"), blade and (blade:FindFirstChild("TrailCoreIn") or blade:FindFirstChild("TrailBottom"))
	if not (top and coreIn) or far(blade.Position) then
		return
	end
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = coreIn, top
	b.Width0, b.Width1, b.FaceCamera, b.Segments, b.ZOffset = 0.08, 0.04, true, 8, 0.2
	b.Texture, b.TextureSpeed = TX.sheath, 1.5
	b.Color = ColorSequence.new(color or EMBER)
	b.LightEmission, b.LightInfluence = 0.4, 0.2
	b.Transparency = NumberSequence.new(1)
	b.Parent = blade
	animate(time, function(k)
		local band = math.clamp(k, 0.02, 0.98)
		if hold then -- (heat: everything up to the band lit, climbing)
			b.Transparency = NumberSequence.new({ NSK(0, 0.3), NSK(band, 0.3), NSK(math.min(0.999, band + 0.02), 1), NSK(1, 1) })
		else
			b.Transparency = NumberSequence.new({ NSK(0, 1), NSK(math.max(0.001, band - 0.12), 1), NSK(band, 0.25), NSK(math.min(0.999, band + 0.12), 1), NSK(1, 1) })
		end
		if k >= 1 then
			task.delay(if hold then 0.05 else 0, b.Destroy, b)
		end
	end)
	return b
end

-- Ember Breath's beat (Star 2+, every parry or roll): a warm breath from the mouth, an ember pulse up the blade (spec 3.2)
function SwordFx.breath(c: Model)
	local head = c:FindFirstChild("Head") :: BasePart?
	if head then
		SwordFx.smoke((head.CFrame * CFrame.new(0, -0.1, -0.5)).Position, head.CFrame.LookVector + Vector3.new(0, 0.4, 0), 2, Color3.fromRGB(190, 170, 150), 0.9, 2, 15)
	end
	SwordFx.edgePulse(c, 0.2)
	task.delay(0.2, function()
		local tip = tipOf(c)
		if tip then
			SwordFx.embers(tip, Vector3.new(0, -1, 0), 4, 3, 60)
		end
	end)
	SwordSfx.skill("ember_breath", head or rootOf(c), 0.35)
end
-- the Form Ledger landed (Star 3): three notches flare on the blade flat, an ember ripple to the tip (spec 3.3)
function SwordFx.ledger(c: Model)
	local blade = bladeOf(c)
	local top, bottom = blade and blade:FindFirstChild("TrailTop") :: Attachment?, blade and blade:FindFirstChild("TrailCoreIn") :: Attachment?
	if blade and top and bottom then
		local along = top.Position - bottom.Position
		for _, f in { 0.3, 0.55, 0.8 } do
			local at = bottom.Position + along * f
			local side = along:Cross(Vector3.xAxis)
			side = (if side.Magnitude > 0.01 then side else along:Cross(Vector3.zAxis)).Unit * 0.1
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Position, a1.Position = at - side, at + side
			a0.Parent, a1.Parent = blade, blade
			local n = Instance.new("Beam")
			n.Attachment0, n.Attachment1, n.FaceCamera, n.Segments = a0, a1, true, 1
			n.Width0, n.Width1, n.Color, n.LightEmission, n.LightInfluence = 0.05, 0.05, ColorSequence.new(Color3.fromRGB(255, 170, 90)), 0.35, 0.2
			n.Transparency = NumberSequence.new(0.1)
			n.Parent = blade
			task.delay(0.033, function()
				n.Transparency = NumberSequence.new(0.3)
			end)
			task.delay(1.2, function()
				animate(0.25, function(k)
					n.Transparency = NumberSequence.new(0.3 + 0.7 * k)
					if k >= 1 then
						a0:Destroy()
						a1:Destroy()
					end
				end)
			end)
		end
	end
	SwordFx.edgePulse(c, 0.2)
	task.delay(0.2, function()
		local tip = tipOf(c)
		if tip then
			SwordFx.streaks(tip, Vector3.yAxis, 6, nil, 14, 60)
		end
	end)
	SwordSfx.skill("form_ledger", rootOf(c), 0.6)
end

-- the Kindled finisher's contact (L3K Hit, Star 3+): a crit-style arc with an ember rim, whether or not it crits (spec 3.5)
function SwordFx.kindled(c: Model)
	local foe = foeOf(c, 9)
	local at = if foe and rootOf(foe) then (rootOf(foe) :: BasePart).Position else (rootOf(c) and (rootOf(c) :: BasePart).Position + flatLook(c) * 3.5)
	if not at or far(at) then
		return
	end
	local P = planeOf(c, at)
	local s = SwordFx.TRAIL[pfxOf(c) or ""] or SwordFx.TRAIL.LS
	SwordFx.arc({ c = P.c, u = P.u, v = P.v, r = P.r + 0.5, span = 150, w = 0.5, color = s.a, rim = EMBER, floor = 0.3, life = 0.2 })
	SwordFx.embers(at, P.v, 6, 12)
	SwordSfx.skill("kindled", rootOf(c), 0.7)
	if mine(c) then
		CameraRig.shake(0.12)
	end
end
-- the Kindled flourish (the blade spun in the recovery): a wheel of blade afterimages, then embers flicked off (spec 3.5)
local GHOSTS = { MW = 4, TW = 4, FW = 2, BF = 2, GS = 2, RF = 2, RB = 2, SS = 2, SR = 2 }
function SwordFx.flourish(c: Model)
	local pfx = pfxOf(c) or "LS"
	local n = (GHOSTS[pfx] or 3) + 2 -- (polish 2: a wheel of 4-6 blade ghosts, 0.04 s apart, the body's ghost under the first)
	local life = if pfx == "GS" then 0.25 else 0.18
	SwordFx.afterimage(c, Color3.fromRGB(220, 120, 60), 0.8, 0.25)
	for i = 0, n - 1 do
		task.delay(i * 0.04, function()
			if c.Parent then
				SwordFx.ghost(c, Color3.fromRGB(220, 120, 60), life, 0.7)
			end
		end)
	end
	SwordSfx.play(c, "swing_light", rootOf(c), 0.45)
	task.delay(n * 0.04 + 0.05, function()
		local tip, rec = tipOf(c), swingDir[c]
		if tip then
			SwordFx.embers(tip, if rec then rec[1] else flatLook(c), 10, 14, 20)
			SwordFx.smoke(tip, Vector3.yAxis, 1, nil, 0.6, 1)
		end
	end)
end

-- the Oathcut's tell (EyeGlow, Star 5+; the PvP cue): a glint runs guard to tip, two ghosts gather behind (spec 3.7)
function SwordFx.oathTell(c: Model)
	local blade = bladeOf(c)
	local bottom, top = blade and blade:FindFirstChild("TrailBottom") :: Attachment?, blade and blade:FindFirstChild("TrailTop") :: Attachment?
	if bottom and top then
		local g = Instance.new("Attachment")
		g.Parent = blade
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.FlipbookLayout, e.FlipbookMode = TX.glint, Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
		e.Color, e.LightEmission, e.LightInfluence, e.LockedToPart, e.ZOffset = ColorSequence.new(Color3.fromRGB(255, 226, 180)), 0.5, 0, true, 1
		e.Size, e.Lifetime, e.Speed, e.Rate = NumberSequence.new({ NSK(0, 0.9), NSK(1, 0.2) }), NumberRange.new(0.25), NumberRange.new(0), 0
		e.Parent = g
		g.Position = bottom.Position
		animate(0.2, function(k)
			g.Position = bottom.Position:Lerp(top.Position, k)
		end)
		for i = 0, 2 do
			task.delay(i * 0.09, function()
				e:Emit(1)
			end)
		end
		task.delay(0.6, g.Destroy, g)
	end
	for i = 0, 1 do
		task.delay(i * 0.1, function()
			if c.Parent then
				SwordFx.afterimage(c, Color3.fromRGB(220, 120, 60), 0.75, 0.3)
			end
		end)
	end
	SwordSfx.skill("oath_tell", c:FindFirstChild("Head") or rootOf(c), 0.75)
end
-- the Oathcut's blow (its Hit marker): each sword its own shape, all slash arcs (spec 3.7)
function SwordFx.oathHit(c: Model)
	local root = rootOf(c)
	if not root then
		return
	end
	local fwd, up = flatLook(c), Vector3.yAxis
	local right = fwd:Cross(up)
	local foe = foeOf(c, 11)
	local at = if foe and rootOf(foe) then (rootOf(foe) :: BasePart).Position else root.Position + fwd * 4
	if far(at) then
		return
	end
	local pfx = pfxOf(c) or "LS"
	local s = SwordFx.TRAIL[pfx] or SwordFx.TRAIL.LS
	local tier = tierOf(c)
	local function arcAt(u: Vector3, v: Vector3, r: number, span: number, delay: number, rim: Color3?, color: Color3?)
		SwordFx.arc({ c = at - u * r, u = u, v = v, r = r, span = span, w = 0.55, color = color or s.a, rim = rim, floor = 0.2, life = 0.22, delay = delay })
	end
	if pfx == "LS" then -- the Krumphau: an X, the second at +3 f
		arcAt((up + right).Unit, (right - up).Unit, 2.4, 140, 0, EMBER)
		arcAt((up - right).Unit, (-right - up).Unit, 2.4, 140, 0.1, EMBER)
	elseif pfx == "MW" or pfx == "TW" then -- the double wheel: two near-full rings in the forward plane
		for i, d in { 0, 0.13 } do
			for j = 0, 2 do
				local a = j * math.rad(120) + i * 0.4
				local u = up * math.cos(a) + fwd * math.sin(a)
				SwordFx.arc({ c = at, u = u, v = -up * math.sin(a) + fwd * math.cos(a), r = 2.2, span = 115, w = 0.45, color = s.a, rim = EMBER, floor = 0.25, life = 0.24, delay = d })
			end
		end
	elseif pfx == "FW" or pfx == "BF" then -- the triple flick: three small arcs, three angles
		for i = 0, 2 do
			local a = math.rad(-50 + i * 50)
			local u = (up * math.cos(a) + right * math.sin(a)).Unit
			arcAt(u, (right * math.cos(a) - up * math.sin(a)).Unit, 1.5, 120, i * 0.067)
			task.delay(i * 0.067, SwordFx.streaks, at, u, 5, nil, 22)
		end
	elseif pfx == "RF" or pfx == "RB" then -- the ricasso thrust: a spear streak through, sparks out of the back
		local h = holderAt(CFrame.new(root.Position), 0.4)
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = h, h
		a0.WorldPosition, a1.WorldPosition = root.Position + fwd * 1 + Vector3.new(0, 0.6, 0), at + fwd * 4 + Vector3.new(0, 0.2, 0)
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.FaceCamera, b.Segments = a0, a1, true, 2
		b.Width0, b.Width1, b.Texture, b.TextureSpeed = 0.35, 0, TX.thread, 2
		b.Color, b.LightEmission, b.LightInfluence = ColorSequence.new(s.a, EMBER), 0.35, 0.2
		b.Parent = h
		animate(0.3, function(k)
			b.Transparency = NumberSequence.new(0.2 + 0.8 * k)
		end)
		SwordFx.streaks(at + fwd * 0.6, fwd, 16, nil, 36, 30)
		SwordFx.smoke(at + fwd * 1.2 - Vector3.new(0, 2.4, 0), fwd, 4, nil, 1, 6, 40)
	elseif pfx == "GS" then -- the jump spin: a full horizontal 360 at the waist, then dust thrown out on landing
		for j = 0, 2 do
			local a = j * math.rad(120)
			local u = fwd * math.cos(a) + right * math.sin(a)
			SwordFx.arc({ c = root.Position, u = u, v = -fwd * math.sin(a) + right * math.cos(a), r = 4, span = 125, w = 0.6, color = s.a, rim = EMBER, floor = 0.25, life = 0.26, delay = j * 0.03 })
		end
		task.delay(0.2, function()
			local g = ground(root.Position)
			for i = 1, 10 do
				local a = i / 10 * math.pi * 2
				SwordFx.smoke(g + Vector3.new(0, 0.4, 0), Vector3.new(math.cos(a), 0.1, math.sin(a)), 1, nil, 1.3, 7, 10)
			end
			SwordFx.skim(g + Vector3.new(0, 0.3, 0), 8, 22) -- (polish 2: sparks, not cube rubble)
		end)
	elseif pfx == "SS" then -- the shield vault cut: a rim glint, then one big arc down through
		local held = c:FindFirstChild("Weapon")
		local shield = held and (held:FindFirstChild("Shield") or held:FindFirstChild("Offhand"))
		if shield and shield:IsA("BasePart") then
			SwordFx.streaks(shield.Position, up, 4, Color3.fromRGB(255, 226, 180), 8, 60)
		end
		arcAt((up + fwd * 0.3).Unit, -right, 3, 150, 0.05, EMBER)
	else -- SR, the twin X-cross: two arcs at once, steel and oxblood
		arcAt((up + right).Unit, (right - up).Unit, 2.2, 140, 0, nil, rgb(178, 186, 198))
		arcAt((up - right).Unit, (-right - up).Unit, 2.2, 140, 0, nil, s.a)
	end
	if tier >= 4 then
		SwordFx.motes(at, 12)
	end
	SwordSfx.skill("oath_hit", root, 0.85)
	local me = rootOf(player.Character)
	if mine(c) or (foe and mine(foe)) or (me and (me.Position - at).Magnitude < 3) then
		SwordFx.impactFrame(3, c, foe)
		CameraRig.shake(0.4)
		CameraRig.fovKick(5, 0.05, 0.25)
	end
end

-- Falling Star (Star 8): the glint at the hang (Glint marker), the meteor streak (Drop), the crater (Hit) (spec 3.9)
local hang: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any
function SwordFx.starGlint(c: Model)
	local blade = bladeOf(c)
	local top = blade and blade:FindFirstChild("TrailTop") :: Attachment?
	local root = rootOf(c)
	if not (top and root) then
		return
	end
	hang[c] = top.WorldPosition
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.FlipbookLayout, e.FlipbookMode = TX.glint, Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
	e.Color, e.LightEmission, e.LightInfluence, e.LockedToPart, e.ZOffset = ColorSequence.new(STARLIGHT), 0.6, 0, true, 1
	e.Size, e.Lifetime, e.Speed, e.Rate = NumberSequence.new({ NSK(0, 0.2), NSK(0.75, 2.5), NSK(1, 0.4) }), NumberRange.new(0.3), NumberRange.new(0), 0
	e.Parent = top
	e:Emit(1)
	task.delay(0.6, e.Destroy, e)
	Kit.flash(top.WorldPosition, STARLIGHT, 2, 12, 0.15)
	-- the faint thread from the sky to the tip
	local h = holderAt(CFrame.new(top.WorldPosition + Vector3.new(0, 40, 0)), 0.6)
	local a0 = Instance.new("Attachment")
	a0.Parent = h
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1, b.FaceCamera, b.Segments = a0, top, true, 2
	b.Width0, b.Width1, b.Texture, b.TextureSpeed = 0.25, 0.08, TX.thread, 3
	b.Color, b.LightEmission, b.LightInfluence = ColorSequence.new(STARLIGHT), 0.3, 0
	b.Parent = h
	animate(0.5, function(k)
		b.Transparency = NumberSequence.new(0.6 + 0.4 * k)
	end)
	for i = 0, 1 do
		task.delay(i * 0.13, function()
			if c.Parent then
				SwordFx.afterimage(c, STARLIGHT, 0.75, 0.3)
			end
		end)
	end
	SwordFx.motes(root.Position, 10)
	SwordSfx.skill("fallstar_glint", root, 0.8)
	if mine(c) then
		CameraRig.fovKick(-6, 0.2, 0.3) -- (the breath in)
	end
end
function SwordFx.starDrop(c: Model)
	local blade = bladeOf(c)
	local top = blade and blade:FindFirstChild("TrailTop") :: Attachment?
	local root = rootOf(c)
	if not (top and root) then
		return
	end
	-- the meteor streak: from where it hung to the blade's tip, wherever the tip goes (the one piece wider than a trail;
	-- 0.3 still under the blade's face)
	local h = holderAt(CFrame.new(hang[c] or top.WorldPosition + Vector3.new(0, 6, 0)), 0.9)
	local a0 = Instance.new("Attachment")
	a0.Parent = h
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1, b.FaceCamera, b.Segments = a0, top, true, 4
	b.Width0, b.Width1, b.Texture, b.TextureSpeed = 0.3, 0, TX.thread, 4
	b.Color, b.LightEmission, b.LightInfluence = ColorSequence.new(STARLIGHT, EMBER), 0.35, 0.1
	b.Transparency = NumberSequence.new(0.3)
	b.Parent = h
	task.delay(0.4, function()
		animate(0.4, function(k)
			b.Transparency = NumberSequence.new(0.3 + 0.7 * k)
		end)
	end)
	SwordFx.embers(top.WorldPosition, Vector3.new(0, 1, 0), 20, 6, 60)
	SwordSfx.skill("fallstar_drop", root, 0.8)
end
function SwordFx.starHit(c: Model)
	local root = rootOf(c)
	if not root then
		return
	end
	local tip = tipOf(c) or root.Position + flatLook(c) * 3
	local pfx = pfxOf(c) or "LS"
	local fwd, up = flatLook(c), Vector3.yAxis
	local right = fwd:Cross(up)
	local g = ground(tip)
	local big = pfx == "GS"
	-- the ground (polish 2, the owner's "boring circle" gone: no ring, no cube crater): a scorch where it struck, cracks
	-- racing out one after another with hot tips and ember seams in the sword's shape, sparks skimming the floor, a
	-- dust wall; all of it gone in 3 s
	local RACE = { stagger = 0.15, tips = true }
	local function race(extra)
		local o = table.clone(RACE)
		for k, x in extra or {} do
			o[k] = x
		end
		return o
	end
	SwordFx.scorch(g, if big then 7 else 5.5, 3)
	SwordFx.burst(g + up * 0.8, if big then 7 else 5.5)
	if pfx == "MW" or pfx == "TW" then
		SwordFx.cracks(g, 1, 7, 0.25, 3, race({ angles = { math.atan2(fwd.Z, fwd.X) }, wide = 0.55 }))
		SwordFx.cracks(g, 4, 3.5, 0.2, 3, race())
	elseif pfx == "RF" or pfx == "RB" then
		SwordFx.cracks(g, 1, 9, 0.3, 3, race({ angles = { math.atan2(fwd.Z, fwd.X) }, wide = 0.5 }))
		SwordFx.cracks(g + fwd * 2, 3, 3, 0.2, 3, race())
	elseif pfx == "FW" or pfx == "BF" then
		local a = math.atan2(fwd.Z, fwd.X)
		SwordFx.cracks(g, 3, 5, 0.25, 3, race({ angles = { a, a + 2.3, a + 4.6 } }))
	elseif pfx == "SR" then
		local a = math.atan2(fwd.Z, fwd.X)
		SwordFx.cracks(g, 4, 6, 0.25, 3, race({ angles = { a + 0.785, a + 2.356, a + 3.927, a + 5.498 }, wide = 0.45 }))
	else -- LS a star of 8, GS the biggest, SS 6 round its dent
		SwordFx.cracks(g, if pfx == "SS" then 6 else 8, if big then 7 else 6, 0.25, 3, race())
	end
	SwordFx.skim(g + Vector3.new(0, 0.3, 0), if big then 12 else 9, 34)
	for i = 1, 8 do -- (a ground dust wall thrown out)
		local a = i / 8 * math.pi * 2
		SwordFx.smoke(g + Vector3.new(0, 0.5, 0), Vector3.new(math.cos(a), 0.15, math.sin(a)), 1, nil, 1.6, 9, 8)
	end
	-- the cut itself, in the sword's shape
	local s = SwordFx.TRAIL[pfx] or SwordFx.TRAIL.LS
	if pfx == "SR" then
		for _, t in { 1, -1 } do
			SwordFx.arc({ c = tip - (up + right * t).Unit * 2.2, u = (up + right * t).Unit, v = (right * t - up).Unit, r = 2.2, span = 130, w = 0.5, color = s.a, floor = 0.2, life = 0.25 })
		end
	elseif pfx == "MW" or pfx == "TW" then
		for j = 0, 2 do
			local a = j * math.rad(120)
			SwordFx.arc({ c = tip + up * 1.5, u = up * math.cos(a) + fwd * math.sin(a), v = -up * math.sin(a) + fwd * math.cos(a), r = 2, span = 115, w = 0.45, color = s.a, rim = EMBER, floor = 0.25, life = 0.25 })
		end
	else -- (polish 2: LS, RF and RB get their downward cut too)
		SwordFx.arc({ c = tip + up * (if big then 4.2 else 3), u = -up, v = fwd, r = if big then 4.2 else 3, span = 140, w = if big then 0.8 else 0.55, color = s.a, rim = EMBER, floor = 0.2, life = 0.26 })
	end
	SwordFx.motes(tip, 14)
	SwordSfx.skill("fallstar_impact", root, 0.9)
	local me = rootOf(player.Character)
	local d = if me then (me.Position - g).Magnitude else math.huge
	if mine(c) or d < 6 then
		SwordFx.impactFrame(3, c, if mine(c) then nil else player.Character)
		CameraRig.slam(0.5, 0.4)
		CameraRig.fovKick(8, 0.05, 0.35)
	elseif d < 25 then
		CameraRig.shake(0.25)
	end
end

-- Cinder Court (Star 7): the plant (Plant marker on SW_CourtRaise) and the zone the server leaves (spec 3.8)
function SwordFx.courtPlant(c: Model)
	local root = rootOf(c)
	if not root then
		return
	end
	local at = ground(root.Position + flatLook(c) * 1.5)
	SwordFx.streaks(at + Vector3.new(0, 0.2, 0), Vector3.yAxis, 12, nil, 22, 50)
	SwordFx.burst(at + Vector3.new(0, 0.6, 0), 4) -- (polish 2: a hot burst, sparks and a scorch, not cube rubble)
	SwordFx.skim(at + Vector3.new(0, 0.3, 0), 8, 26)
	SwordFx.scorch(at, 3.5, SwordSets.COURT.lasts or 6)
	SwordSfx.skill("court_plant", root, 0.9)
	local me = rootOf(player.Character)
	if mine(c) then
		SwordFx.impactFrame(2, c)
		CameraRig.shake(0.45)
	elseif me and (me.Position - at).Magnitude < 20 then
		CameraRig.shake(0.2)
	end
end
-- the Court's zone (SwordRules' CinderCourt part, invisible since the polish pass): cracks out to the edge, one
-- shockwave, then for its life a wall of rising embers on the boundary (it reads in or out at a glance), ash inside
function SwordFx.court(zone: BasePart)
	local lasts = zone:GetAttribute("Lasts") or SwordSets.COURT.lasts
	local late = math.max(0, workspace:GetServerTimeNow() - (zone:GetAttribute("At") or workspace:GetServerTimeNow()))
	lasts -= late -- (streaming: a court that streams in again shows only what is left of it)
	if lasts < 1 then
		return
	end
	local radius = SwordSets.COURT.radius
	local centre = zone.Position + Vector3.new(0, 0.1, 0)
	SwordFx.cracks(centre, 8, radius, 0.25, lasts, { wide = 0.4, stagger = 0.25, tips = true }) -- (polish 2: a staggered race, hot tips)
	SwordFx.shock(centre, radius, 0.3, Color3.fromRGB(255, 170, 110))
	local h = holderAt(CFrame.new(centre), lasts + 1.5)
	local walls = {}
	for i = 1, 16 do
		local a = i / 16 * math.pi * 2
		local at = Instance.new("Attachment")
		at.Position = Vector3.new(math.cos(a), 0, math.sin(a)) * radius
		at.Parent = h
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.FlipbookLayout, e.FlipbookMode = TX.ember, Enum.ParticleFlipbookLayout.Grid8x8, Enum.ParticleFlipbookMode.OneShot
		e.Color, e.LightEmission, e.LightInfluence = ColorSequence.new(EMBER, Color3.fromRGB(150, 50, 20)), 0.4, 0
		e.Rate, e.Lifetime, e.Speed, e.SpreadAngle = 2.5, NumberRange.new(0.8, 1.3), NumberRange.new(2, 3.5), Vector2.new(12, 12)
		e.EmissionDirection, e.Acceleration, e.Drag = Enum.NormalId.Top, Vector3.new(0, 0.5, 0), 0.5
		e.Size, e.Transparency = NumberSequence.new(0.45, 0.2), NumberSequence.new({ NSK(0, 0.3), NSK(1, 1) })
		e.Parent = at
		table.insert(walls, e)
	end
	local ash = Instance.new("ParticleEmitter")
	ash.Texture, ash.FlipbookLayout, ash.FlipbookMode = TX.smoke, Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
	ash.Color, ash.LightInfluence, ash.Rate, ash.Lifetime = ColorSequence.new(Color3.fromRGB(120, 110, 100)), 0.6, 2, NumberRange.new(1.5, 2.5)
	ash.Shape, ash.ShapeStyle = Enum.ParticleEmitterShape.Cylinder, Enum.ParticleEmitterShapeStyle.Volume
	ash.Size, ash.Transparency, ash.Speed, ash.Acceleration = NumberSequence.new(1, 2), NumberSequence.new(0.85, 1), NumberRange.new(0.3, 0.8), Vector3.new(0, 0.4, 0)
	local vol = Instance.new("Part")
	vol.Anchored, vol.CanCollide, vol.CanQuery, vol.CanTouch, vol.Transparency = true, false, false, false, 1
	vol.Size, vol.CFrame = Vector3.new(radius * 1.6, 0.2, radius * 1.6), CFrame.new(centre + Vector3.new(0, 0.5, 0))
	vol.Parent = h
	ash.Parent = vol
	local hum = SwordSfx.loop(nil, "court_loop", h, 0.7)
	task.delay(math.max(0, lasts - 1), function()
		for _, e in walls do
			e.Rate = 0
		end
		ash.Rate = 0
		SwordSfx.stop(hum, 0.8)
		SwordSfx.skill("court_end", h, 0.7)
	end)
end
workspace.ChildAdded:Connect(function(child)
	if child.Name == "CinderCourt" and child:IsA("BasePart") then
		SwordFx.court(child)
	end
end)

-- Flare Edge (Star 4, a held heavy): heat climbs the blade while held, then a real crescent wave on release (spec 3.6)
function SwordFx.flare(character: Model, from: Vector3, dir: Vector3, reach: number, wait: number, past: number, speed: number)
	local blade = bladeOf(character)
	local hum = SwordSfx.loop(nil, "flare_loop", blade or rootOf(character), 0.7)
	if blade then
		SwordFx.edgePulse(character, math.max(0.05, wait), EMBER, true)
		local tip = blade:FindFirstChild("TrailTop") :: Attachment?
		if tip then
			local haze = Instance.new("ParticleEmitter")
			haze.Texture, haze.FlipbookLayout, haze.FlipbookMode = TX.ember, Enum.ParticleFlipbookLayout.Grid8x8, Enum.ParticleFlipbookMode.OneShot
			haze.Color, haze.LightEmission, haze.LightInfluence, haze.Rate = ColorSequence.new(EMBER), 0.35, 0, 6
			haze.Size, haze.Lifetime, haze.Speed, haze.Acceleration = NumberSequence.new(0.2, 0.05), NumberRange.new(0.6), NumberRange.new(0.5, 1), Vector3.new(0, 2, 0)
			haze.Parent = tip
			task.delay(wait, haze.Destroy, haze)
		end
	end
	if mine(character) and wait > 0.2 then
		task.delay(wait - 0.2, CameraRig.fovKick, -3, 0.2, 0.05)
	end
	task.delay(wait, function()
		SwordSfx.stop(hum, 0.08)
		local root = rootOf(character)
		SwordSfx.skill("flare_release", blade or root, 0.85)
		local tip = tipOf(character)
		if tip then -- (fully charged: one glint, "release now" past)
			SwordFx.streaks(tip, dir, 4, nil, 10, 40)
		end
		local d = if dir.Magnitude > 1e-3 then (dir * Vector3.new(1, 0, 1)).Unit else flatLook(character)
		local right = d:Cross(Vector3.yAxis)
		local travel = past / math.max(1, speed)
		local life = travel + 0.15
		SwordFx.arc({ c = from, u = d, v = right, r = reach, r1 = reach + past, span = 40 * 1.25, w = 0.7, color = Color3.fromRGB(90, 40, 20), rim = EMBER,
			floor = 0.2, life = life, hold = travel / life })
		task.delay(travel, SwordFx.streaks, from + d * (reach + past), d, 8, nil, 20, 40)
		-- the groove it scorches where it skims the ground
		local g = ground(from)
		if from.Y - g.Y < 4 then
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Material, p.Color, p.Transparency = Enum.Material.Slate, Color3.fromRGB(34, 22, 18), 0.25
			p.Size = Vector3.new(0.5, 0.05, past)
			p.CFrame = CFrame.lookAlong(g + d * (reach + past / 2) + Vector3.new(0, 0.03, 0), d)
			p.Parent = folder
			TweenService:Create(p, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
			task.delay(2.05, p.Destroy, p)
		end
		if mine(character) then
			CameraRig.shake(0.15)
			CameraRig.fovKick(4, 0.04, 0.25)
		end
	end)
end

----- the local blade: draw flare and the thorn veins -----
local function watchBlade(character: Model, blade: BasePart)
	-- (a thorn sword's own vine mesh wears the one vine colour and the painted bark, like every briar)
	for _, d in (blade.Parent or blade):GetDescendants() do
		if d.Name == "Vine" and d:IsA("BasePart") then
			d.Color = PALETTE.bark
			local bark = Vines.bark()
			if bark and not d:FindFirstChildOfClass("SurfaceAppearance") and d:IsA("MeshPart") then
				bark:Clone().Parent = d
			end
		end
	end
	local weapon, vfx = weaponOf(character)
	if not vfx then
		return
	end
	-- the aura light Outfit.arm gives a unique blade flares as it is taken up
	local light = blade:FindFirstChildOfClass("PointLight")
	if light and vfx.drawPulse then
		local rest = light.Brightness
		light.Brightness = math.min(vfx.drawPulse, LIGHT.brightness)
		TweenService:Create(light, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = rest }):Play()
		sparks(blade, vfx.sparkColor, 6, 4, 0.12)
	end
	-- (polish 12-08: no sparks on a whiff; a thorn form's swing sheds at most three of the vein's, small)
	local function hook(trail: Instance)
		if trail:IsA("Trail") and trail.Name == "Trail" then
			trail:GetPropertyChangedSignal("Enabled"):Connect(function()
				local s = SwordFx.TRAIL[pfxOf(character) or ""]
				if trail.Enabled and s and s.thorn then
					sparks(blade, PALETTE.vein, 3, 5, 0.08)
				end
			end)
		end
	end
	for _, c in blade:GetChildren() do
		hook(c)
	end
	blade.ChildAdded:Connect(hook)
end

local function watchCharacter(character: Model)
	-- (sword final pass) every blade this body takes up wears its sword's trail; a tip that scrapes the ground sparks
	local function dressed(blade: BasePart)
		task.spawn(function()
			local t = trailOf(character)
			if t and SwordFx.TRAIL[pfxOf(character) or ""] then
				-- (spec 2: sparks only where the tip scrapes the ground, never on a whiff; the Greatsword kicks dust too)
				t:GetPropertyChangedSignal("Enabled"):Connect(function()
					local s = SwordFx.TRAIL[pfxOf(character) or ""]
					if not t.Enabled and blade.Parent and s then
						local tip = blade:FindFirstChild("TrailTop") :: Attachment?
						if tip and tip.WorldPosition.Y - ground(tip.WorldPosition).Y < 0.8 then
							SwordFx.streaks(tip.WorldPosition, Vector3.yAxis, 4, nil, 14, 50)
							SwordFx.smoke(ground(tip.WorldPosition) + Vector3.new(0, 0.3, 0), Vector3.yAxis, if s.dust then 3 else 2, nil, 1, 2, 60)
						end
					end
				end)
			end
		end)
	end
	local function watchHeld(held: Instance)
		if held.Name ~= "Weapon" then
			return
		end
		local blade = held:FindFirstChild("Blade")
		if blade then
			watchBlade(character, blade)
			dressed(blade)
		end
		held.ChildAdded:Connect(function(child)
			if child.Name == "Blade" then
				watchBlade(character, child)
				dressed(child)
			end
		end)
	end
	local held = character:FindFirstChild("Weapon")
	if held then
		watchHeld(held)
	end
	character.ChildAdded:Connect(watchHeld)
end

-- every player's body (their trail, their dust), not only this one's
local function watchPlayer(p: Player)
	if p.Character then
		watchCharacter(p.Character)
	end
	p.CharacterAdded:Connect(watchCharacter)
end
for _, p in Players:GetPlayers() do
	watchPlayer(p)
end
Players.PlayerAdded:Connect(watchPlayer)

----- T3+: the eyes alight while you hold a lock-on (your own body): a glint per eye that streaks as the head turns -----
do
	local lit: { Instance } = {}
	RunService.Heartbeat:Connect(function()
		local c = player.Character
		local want = c ~= nil and CameraRig.lockTarget ~= nil and not SwordSets.magic(player) and SwordFx.tier(player) >= 3 and pfxOf(c) ~= nil
		if want and #lit == 0 then
			local head = c:FindFirstChild("Head") :: BasePart?
			if head then
				local tint = Thorn.NATURE[Thorn.natureKey(c, player)].petal
				for _, x in { -0.2, 0.2 } do
					local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
					a0.Name, a1.Name = "LockEye", "LockEye"
					a0.Position, a1.Position = Vector3.new(x, 0.12, -0.6), Vector3.new(x, 0.17, -0.6)
					a0.Parent, a1.Parent = head, head
					local e = Instance.new("ParticleEmitter")
					e.Texture, e.FlipbookLayout, e.FlipbookMode = TX.glint, Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.Loop
					e.Color, e.LightEmission, e.LightInfluence, e.LockedToPart = ColorSequence.new(tint), 0.3, 0, true
					e.Rate, e.Lifetime, e.Speed, e.Size, e.Transparency = 6, NumberRange.new(0.35), NumberRange.new(0), NumberSequence.new(0.25), NumberSequence.new(0.4, 1)
					e.Parent = a0
					local t = Instance.new("Trail")
					t.Attachment0, t.Attachment1, t.Lifetime, t.FaceCamera = a0, a1, 0.25, true
					t.Color, t.LightEmission, t.LightInfluence = ColorSequence.new(tint), 0.3, 0
					t.Transparency = NumberSequence.new(0.4, 1)
					t.Parent = head
					table.insert(lit, a0)
					table.insert(lit, a1)
					table.insert(lit, t)
				end
			end
		elseif not want and #lit > 0 then
			for _, p in lit do
				p:Destroy()
			end
			table.clear(lit)
		end
	end)
end

-- self-check (Studio: require it and call it, or run its body): every sword's trail stays inside its blade, nothing
-- over the brightness caps (spec 0.1, 8.1)
function SwordFx.selfCheck(): string
	for pfx, s in SwordFx.TRAIL do
		assert(s.core > 0.3 and s.core < 0.5, pfx .. " core")
		assert(s.t0 >= 0.5 and s.max <= 6 and s.life <= 0.16, pfx .. " caps")
		for _, c in { s.a, s.b } do
			assert(math.max(c.R, c.G, c.B) <= 210 / 255 + 1e-6, pfx .. " colour")
		end
	end
	return "ok"
end

return SwordFx
