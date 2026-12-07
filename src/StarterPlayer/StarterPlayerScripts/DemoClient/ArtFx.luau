--!nonstrict
-- ArtFx
-- What the arts look like, on anyone's body. Every art is the thorns answering: vines tear up out of
-- the ground (solid stems where the device allows, see Vines) and the element comes with them, a
-- crescent of gold, a gale, a cyclone, burning roots, a thorned chain, a tunnel of shadow, a spray of
-- grit, gilded coils, the drowning root's well of water. Each gathers through its windup and lands at
-- its release with a flash, a shockwave and the camera kicked, and most leave something behind.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DemoConfig = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("DemoConfig"))
local LIGHT = DemoConfig.FX.light -- (P8b: the effect light limits)
local Kit = require(script.Parent.Kit)
local Vines = require(script.Parent.Vines)
local CameraRig = require(script.Parent.CameraRig)

local ArtFx = {}

local player = Players.LocalPlayer
local RING = "rbxassetid://123869444722137"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local DIRT = Color3.fromRGB(70, 58, 48)
local WATER = Color3.fromRGB(70, 150, 210)

----- The stage: one folder and one garden for every art on this screen -----
local folder = Instance.new("Folder")
folder.Name = "DemoArtFx"
folder.Parent = workspace
local garden = Vines.garden(folder)
RunService.RenderStepped:Connect(function()
	if #garden.list > 0 then -- (pass 19a)
		garden:draw()
	end
end)

local function outCubic(k: number): number
	return 1 - (1 - k) ^ 3
end
local function bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: number): Vector3
	local u = 1 - t
	return a * u * u * u + b * 3 * u * u * t + c * 3 * u * t * t + d * t * t * t
end

-- runs fn(k) every frame for `duration` seconds, k going 0 -> 1 through ease
local function animate(duration: number, fn: (number) -> (), ease: ((number) -> number)?)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - t0) / duration, 0, 1)
		fn(if ease then ease(k) else k)
		if k >= 1 then
			conn:Disconnect()
		end
	end)
end

local function part(props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = folder
	return p
end

local function soundAt(at: Vector3, name: string, volume: number, pitch: number?)
	local holder = part({ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(at) })
	Kit.sound(name, holder, volume, pitch)
	Debris:AddItem(holder, 6)
end

-- the floor under a point (bodies and effects looked through)
local params = RaycastParams.new()
params.RespectCanCollide = true
local function ground(at: Vector3): Vector3
	local skip = { folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, e in CollectionService:GetTagged("DemoEnemy") do
		table.insert(skip, e)
	end
	params.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(at + Vector3.new(0, 1.5, 0), Vector3.new(0, -9, 0), params)
	return if hit then hit.Position else at - Vector3.new(0, 3, 0)
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

----- Pieces -----
-- a vine that tears up out of the ground at root and reaches to `to`, holds, and goes back down
local function burst(root: Vector3, to: Vector3, o: { [string]: any }?)
	o = o or {}
	local up, over = o.up or 2.2, o.over or 1
	local path = o.path or function(t: number): Vector3
		return bezier(root - Vector3.new(0, 0.7, 0), root + Vector3.new(0, up, 0), to + Vector3.new(0, over, 0), to, t)
	end
	local v = garden:vine(path, o.nodes or 9, o.radius or 0.12, o.taper or 0.6)
	v.still = not o.moving
	v.glow = o.glow or 1 -- (its colour is the one vine colour, Thorn.PALETTE via Vines; arts don't tint it)
	local grow, hold, wither = o.grow or 0.16, o.hold or 0.4, o.wither or 0.4
	animate(grow, function(k)
		v.growth = Vines.ease(k)
	end)
	task.delay(grow + hold, function()
		animate(wither, function(k)
			v.growth = 1 - k * k
		end)
		task.delay(wither + 0.05, function()
			garden:remove(v)
		end)
	end)
	if not o.quiet then
		Kit.puff(root + Vector3.new(0, 0.2, 0), DIRT, 3, 0.7)
	end
	return v
end

-- a ring of light rolling out over the ground
local function shockwave(center: Vector3, radius: number, color: Color3, duration: number, brightness: number?)
	local plate = part({ Size = Vector3.new(1, 0.05, 1), CFrame = CFrame.new(center + Vector3.new(0, 0.12, 0)), Transparency = 1 })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.Brightness = math.min(brightness or 3, LIGHT.brightness)
	gui.CanvasSize = Vector2.new(256, 256)
	gui.Parent = plate
	local img = Instance.new("ImageLabel")
	img.Image = RING
	img.ImageColor3 = color
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Parent = gui
	Kit.tween(plate, duration, { Size = Vector3.new(radius * 2, 0.05, radius * 2) }, Enum.EasingStyle.Quart)
	Kit.tween(img, duration, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(plate, duration + 0.05)
end

local function dustRing(center: Vector3, radius: number, count: number, color: Color3?)
	for i = 1, count do
		local a = i / count * math.pi * 2
		Kit.puff(center + Vector3.new(math.cos(a) * radius, 0.3, math.sin(a) * radius), color or DIRT, 3, 1.1)
	end
end

-- glowing cracks torn out across the ground from a point
local function cracks(center: Vector3, n: number, length: number, color: Color3, life: number)
	for i = 1, n do
		local a = i / n * math.pi * 2 + math.random() * 0.5
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local l = length * (0.55 + math.random() * 0.6)
		local from = center + dir * 0.6 + Vector3.new(0, 0.04, 0)
		local p = part({ Size = Vector3.new(0.1, 0.03, 0.1), Material = Enum.Material.Neon, Color = color, Transparency = 0.05 })
		animate(0.18, function(k)
			local len = math.max(0.1, l * k)
			p.Size = Vector3.new(0.1, 0.03, len)
			p.CFrame = CFrame.lookAt(from + dir * len / 2, from + dir * (len + 1))
		end, outCubic)
		task.delay(0.25, function()
			Kit.tween(p, life, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		Debris:AddItem(p, life + 0.4)
	end
end

-- a burst of light (P8b: a coloured edge round a dark core, never a white ball: ForceField, not Neon)
local function flash(at: Vector3, color: Color3, size: number, range: number, duration: number)
	local ball = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.4, 0.4, 0.4), CFrame = CFrame.new(at), Material = Enum.Material.ForceField, Color = color, Transparency = 0.4 })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(range, LIGHT.range)
	light.Brightness = LIGHT.brightness
	light.Parent = ball
	animate(duration, function(k)
		local e = outCubic(k)
		ball.Size = Vector3.one * (0.4 + size * e)
		ball.Transparency = 0.4 + 0.6 * k
		light.Brightness = LIGHT.brightness * (1 - k)
	end)
	Debris:AddItem(ball, duration + 0.05)
end

-- motes drawn in to the sword hand through the windup
local function gather(model: Model, color: Color3, duration: number)
	local hand = model:FindFirstChild("Right Arm") :: BasePart?
	if not hand or duration <= 0.05 then
		return
	end
	for _ = 1, 12 do
		local mote = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.16, 0.16, 0.16), Material = Enum.Material.Neon, Color = color, Transparency = 1 })
		local dir = Vector3.new(math.random() - 0.5, math.random() * 0.8 - 0.2, math.random() - 0.5).Unit
		local dist = 2.5 + math.random() * 2.5
		local delay = math.random() * 0.35
		animate(duration, function(k)
			local e = math.clamp((k - delay) / (1 - delay), 0, 1)
			local target = (hand.CFrame * CFrame.new(0, -1, 0)).Position
			mote.CFrame = CFrame.new(target + dir * dist * (1 - e * e))
			mote.Transparency = if e <= 0 then 1 else 0.15 + 0.6 * e * e
		end)
		Debris:AddItem(mote, duration + 0.05)
	end
end

-- streaks of wind flung out from a point
local function streaks(center: Vector3, n: number, radius: number, color: Color3, duration: number)
	for i = 1, n do
		local a = i / n * math.pi * 2 + math.random() * 0.3
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local y = 0.5 + math.random() * 2.6
		local s = part({ Size = Vector3.new(0.05, 0.05, 2.6 + math.random() * 1.5), Material = Enum.Material.Neon, Color = color, Transparency = 0.4 })
		animate(duration, function(k)
			local r = 1.2 + radius * outCubic(k)
			local p = center + dir * r + Vector3.new(0, y, 0)
			s.CFrame = CFrame.lookAt(p, p + dir)
			s.Transparency = 0.4 + 0.6 * k
		end)
		Debris:AddItem(s, duration + 0.05)
	end
end

-- a breath of particles left drifting (embers, bubbles, motes)
local function linger(at: Vector3, color: Color3, count: number, life: number, opts: { [string]: any }?)
	local o = opts or {}
	local holder = part({ Size = Vector3.new(o.width or 3, 0.2, o.width or 3), CFrame = CFrame.new(at), Transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Texture = o.texture or SPARKLE
	e.Color = ColorSequence.new(color)
	e.LightEmission = o.emission or LIGHT.emission
	e.LightInfluence = 0
	e.Size = o.size or NumberSequence.new(0.18, 0)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(life * 0.5, life)
	e.Speed = o.speed or NumberRange.new(0.5, 2)
	e.SpreadAngle = Vector2.new(30, 30)
	e.Acceleration = o.accel or Vector3.new(0, 2.5, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Rate = 0
	e.Parent = holder
	e:Emit(count)
	Debris:AddItem(holder, life + 0.2)
	return holder, e
end

-- a dark scorch on the ground that fades
local function scorch(center: Vector3, radius: number, life: number)
	local p = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.04, radius * 2, radius * 2), CFrame = CFrame.new(center + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(22, 16, 14), Material = Enum.Material.Slate, Transparency = 0.25 })
	task.delay(life * 0.4, function()
		Kit.tween(p, life * 0.6, { Transparency = 1 })
	end)
	Debris:AddItem(p, life + 0.1)
end

-- the caster's camera feels it
local function kick(model: Model, shake: number, punch: number)
	if model == player.Character then
		CameraRig.shake(shake)
		CameraRig.punch(punch)
	end
end

local function rootOf(model: Model?): BasePart?
	if not model then
		return nil
	end
	return (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart) :: BasePart?
end

----- The arts -----
local ARTS = {}

-- Gilded Crescent: the light flies, and a crescent of vines runs with it, tearing up as it passes
ARTS.gildedcrescent = function(model, art, r)
	gather(model, art.color, art.windup)
	Kit.sound("flame", r, 0.3, 0.6)
	task.delay(art.windup, function()
		if not r.Parent then
			return
		end
		local base = r.CFrame
		local look = flat(base.LookVector)
		local side = Vector3.new(-look.Z, 0, look.X)
		local g = ground(base.Position)
		flash(base.Position + look * 1.5, art.color, 3, 16, 0.35)
		shockwave(g, 7, art.color, 0.4)
		cracks(g, 7, 3.5, art.color, 1.2)
		kick(model, 0.35, 0.7)
		Kit.sound("swingHeavy", r, 0.7, 1.1)
		Kit.sound("thornCrack", r, 0.7, 1.0)
		Kit.sound("boom", r, 0.45, 1.3)
		-- the crescent of light itself: two tapering beams bowed out from a leading point
		local anchor = part({ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = base * CFrame.new(0, 0.3, -1.5) })
		for _, s in { -1, 1 } do
			local lead = Instance.new("Attachment")
			lead.Position = Vector3.new(0, 0, -0.7)
			lead.Axis = Vector3.new(s, 0, 0)
			lead.Parent = anchor
			local tip = Instance.new("Attachment")
			tip.Position = Vector3.new(s * art.width / 2, 0, 1)
			tip.Parent = anchor
			local beam = Instance.new("Beam")
			beam.Attachment0 = lead
			beam.Attachment1 = tip
			beam.Width0 = 2.4
			beam.Width1 = 0.1
			beam.CurveSize0 = art.width * 0.45
			beam.Segments = 14
			beam.FaceCamera = true
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.Color = ColorSequence.new(Color3.new(1, 1, 1), art.color)
			beam.Transparency = NumberSequence.new(0, 0.3)
			beam.Parent = anchor
			local halo = beam:Clone()
			halo.Width0 = 5
			halo.Width1 = 0.6
			halo.Color = ColorSequence.new(art.color)
			halo.LightEmission = LIGHT.emission
			halo.Transparency = NumberSequence.new(0.7, 0.95)
			halo.Parent = anchor
		end
		local light = Instance.new("PointLight")
		light.Color = art.color
		light.Range = math.min(14, LIGHT.range)
		light.Brightness = math.min(3, LIGHT.brightness)
		light.Parent = anchor
		local flight = art.reach / DemoConfig.ART_WAVE_SPEED
		Kit.tween(anchor, flight, { CFrame = anchor.CFrame * CFrame.new(0, 0, -art.reach) }, Enum.EasingStyle.Linear)
		Debris:AddItem(anchor, flight + 0.05)
		-- the vines in its wake, a pair every two studs, leaning the way it went
		local steps = math.floor(art.reach / 2)
		for i = 1, steps do
			task.delay(flight * i / steps, function()
				local gp = ground(base.Position + look * (i / steps * art.reach))
				for _, s in { -1, 1 } do
					local root = gp + side * s * art.width * (0.25 + math.random() * 0.2)
					burst(root, root + side * s * 0.7 + look * 1.4 + Vector3.new(0, 1.7, 0), { radius = 0.16, up = 1.8, over = 0.3, grow = 0.12, hold = 0.35, wither = 0.4, nodes = 8, quiet = true })
				end
				Kit.spark(gp + Vector3.new(0, 0.4, 0), art.color, 6, 12, 0.3)
				Kit.puff(gp + Vector3.new(0, 0.2, 0), DIRT, 2, 0.8)
				if i % 3 == 0 then
					soundAt(gp, "thornCrack", 0.35, 1.2)
				end
			end)
		end
		task.delay(flight, function()
			local gp = ground(base.Position + look * art.reach)
			flash(gp + Vector3.new(0, 1, 0), art.color, 2, 12, 0.3)
			shockwave(gp, 4, art.color, 0.3)
		end)
	end)
end

-- Oathbrand: thorns coil up the blade and it catches fire
ARTS.oathbrand = function(model, art, r)
	gather(model, art.color, art.windup)
	task.delay(art.windup, function()
		local held = model:FindFirstChild("Weapon")
		local blade = held and held:FindFirstChild("Blade") :: BasePart?
		if not blade or not r.Parent then
			return
		end
		local top = blade:FindFirstChild("TrailTop") :: Attachment?
		local bottom = blade:FindFirstChild("TrailBottom") :: Attachment?
		local a0 = if bottom then bottom.Position else Vector3.new(0, -blade.Size.Y * 0.2, 0)
		local a1 = if top then top.Position else Vector3.new(0, blade.Size.Y / 2, 0)
		for n = 0, 1 do
			local phase = n * math.pi
			burst(Vector3.zero, Vector3.zero, {
				moving = true,
				radius = 0.07,
				taper = 0.4,
				nodes = 12,
				grow = 0.35,
				hold = art.seconds - 0.9,
				wither = 0.5,
				quiet = true,
				path = function(t: number): Vector3
					if not blade.Parent then
						return Vector3.zero
					end
					local a = phase + t * math.pi * 2 * 3
					local w = 0.26 * (1 - t * 0.35)
					return (blade.CFrame * CFrame.new(a0:Lerp(a1, t) + Vector3.new(math.cos(a) * w, 0, math.sin(a) * w))).Position
				end,
			})
		end
		-- the lantern's fire, burning the length of the blade
		Kit.flame(blade, 0.32, { seconds = art.seconds, rate = 2 })
		local embers = Instance.new("ParticleEmitter")
		embers.Texture = SPARKLE
		embers.Color = ColorSequence.new(Vines.EMBER)
		embers.LightEmission = 1
		embers.Size = NumberSequence.new(0.12, 0)
		embers.Lifetime = NumberRange.new(0.5, 1.1)
		embers.Speed = NumberRange.new(0.5, 2)
		embers.Acceleration = Vector3.new(0, 4, 0)
		embers.SpreadAngle = Vector2.new(180, 180)
		embers.Rate = 30
		embers.Parent = blade
		Debris:AddItem(embers, art.seconds)
		flash(blade.Position, Vines.EMBER, 2.5, 14, 0.4)
		shockwave(ground(r.Position), 5, Vines.EMBER, 0.35)
		kick(model, 0.25, 0.5)
		Kit.sound("flame", r, 0.6, 1.0)
		Kit.sound("thornCrack", r, 0.5, 1.2)
	end)
end

-- War Cry: thorns burst up all round and lash outward, and a gale goes out with the shout
ARTS.warcry = function(model, art, r)
	gather(model, Color3.new(1, 1, 1), art.windup)
	task.delay(art.windup, function()
		if not r.Parent then
			return
		end
		local g = ground(r.Position)
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2 + math.random() * 0.25
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			burst(g + dir * 2.2, g + dir * (6 + math.random() * 2), { radius = 0.14, up = 2.6, over = 1.4, grow = 0.13, hold = 0.35, wither = 0.4, quiet = true })
		end
		shockwave(g, art.reach, Color3.fromRGB(235, 235, 230), 0.45, 2)
		task.delay(0.08, function()
			shockwave(g, art.reach * 0.8, art.color, 0.5)
		end)
		streaks(g, 22, art.reach, Color3.fromRGB(240, 240, 235), 0.45)
		dustRing(g, 3, 8)
		task.delay(0.15, function()
			dustRing(g, 7, 12)
		end)
		cracks(g, 8, 4, Vines.EMBER, 1.0)
		kick(model, 0.5, 0.8)
		Kit.sound("drum", r, 0.8, 0.7)
		Kit.sound("boom", r, 0.6, 0.85)
		Kit.sound("whoosh", r, 0.7, 0.8)
		Kit.sound("thornCrack", r, 0.6, 0.9)
	end)
end

-- Whirlwind: the thorns spiral up and turn with you, then fly outward
ARTS.whirlwind = function(model, art, r)
	task.delay(art.windup, function()
		if not r.Parent then
			return
		end
		local g = ground(r.Position)
		local t0 = os.clock()
		for i = 1, 6 do
			local phase = i / 6 * math.pi * 2
			burst(Vector3.zero, Vector3.zero, {
				moving = true,
				radius = 0.11,
				nodes = 12,
				grow = 0.15,
				hold = art.time * 0.7,
				wither = 0.3,
				quiet = true,
				path = function(t: number): Vector3
					local spin = (os.clock() - t0) * 14
					local a = phase + t * math.pi * 1.6 + spin
					local rad = 1.4 + t * 2.2
					return g + Vector3.new(math.cos(a) * rad, t * 3.6 - 0.4, math.sin(a) * rad)
				end,
			})
		end
		-- wind wheeling round
		for i = 1, 14 do
			local phase = i / 14 * math.pi * 2
			local y = 0.4 + math.random() * 2.8
			local rad = 2 + math.random() * 1.5
			local s = part({ Size = Vector3.new(0.05, 0.05, 2.2), Material = Enum.Material.Neon, Color = Color3.fromRGB(235, 232, 222), Transparency = 0.5 })
			animate(art.time, function(k)
				local a = phase + k * math.pi * 3.2
				local p = g + Vector3.new(math.cos(a) * rad, y, math.sin(a) * rad)
				s.CFrame = CFrame.lookAt(p, p + Vector3.new(-math.sin(a), 0, math.cos(a)))
				s.Transparency = 0.5 + 0.5 * k
			end)
			Debris:AddItem(s, art.time + 0.05)
		end
		dustRing(g, 2.5, 8)
		Kit.sound("whoosh", r, 0.7, 1.1)
		Kit.sound("swingHeavy", r, 0.6, 0.9)
		Kit.sound("thornCrack", r, 0.4, 1.3)
		kick(model, 0.25, 0.4)
		task.delay(art.time * 0.7, function()
			shockwave(g, art.reach, art.color, 0.35)
			streaks(g, 16, art.reach, Color3.fromRGB(235, 232, 222), 0.35)
			dustRing(g, 5, 10)
			kick(model, 0.3, 0.6)
			Kit.sound("whoosh", r, 0.6, 0.8)
		end)
	end)
end

-- Chain Lash: the shackle chain, thorned through every link, swept round in a full circle
ARTS.chainlash = function(model, art, r)
	task.delay(art.windup, function()
		local hand = model:FindFirstChild("Right Arm") :: BasePart?
		if not hand or not r.Parent then
			return
		end
		local t0 = os.clock()
		local sweep = art.time * 0.75
		local start = math.atan2(-r.CFrame.LookVector.Z, r.CFrame.LookVector.X)
		local function angle(): number
			return start - math.pi * 2 * math.clamp((os.clock() - t0) / sweep, 0, 1)
		end
		burst(Vector3.zero, Vector3.zero, {
			moving = true,
			radius = 0.1,
			taper = 0.35,
			nodes = 14,
			grow = 0.1,
			hold = sweep,
			wither = 0.25,
			quiet = true,
			path = function(t: number): Vector3
				local from = (hand.CFrame * CFrame.new(0, -1, 0)).Position
				-- the far end trails the turn a little, and sags
				local a = angle() + t * 0.55
				return from + Vector3.new(math.cos(a), 0, -math.sin(a)) * (t * (art.reach - 1)) - Vector3.new(0, t * t * 0.8, 0)
			end,
		})
		-- sparks thrown off the tip as it goes round
		for i = 1, 8 do
			task.delay(sweep * i / 8, function()
				local a = angle() + 0.55
				local tip = r.Position + Vector3.new(math.cos(a), 0, -math.sin(a)) * (art.reach - 1) - Vector3.new(0, 0.6, 0)
				Kit.spark(tip, Color3.fromRGB(255, 200, 140), 6, 16, 0.25)
			end)
		end
		local g = ground(r.Position)
		shockwave(g, art.reach, art.color, 0.45)
		streaks(g, 12, art.reach, art.color, 0.4)
		kick(model, 0.35, 0.5)
		Kit.sound("steel", r, 0.6, 0.8)
		Kit.sound("whoosh", r, 0.6, 1.2)
		Kit.sound("clang", r, 0.35, 0.7)
		Kit.sound("thornCrack", r, 0.4, 1.1)
	end)
end

-- Shadow Slip: into the thorns' dark, and the vines rip up along where you went
ARTS.shadowslip = function(model, art, r)
	local shade = Color3.fromRGB(120, 104, 170)
	local g0 = ground(r.Position)
	Kit.puff(g0 + Vector3.new(0, 1, 0), Color3.fromRGB(40, 32, 56), 12, 1.6)
	shockwave(g0, 4, shade, 0.3)
	Kit.sound("fade", r, 0.5, 1.4)
	Kit.sound("whoosh", r, 0.7, 1.3)
	kick(model, 0.2, 0.5)
	task.delay(art.windup, function()
		-- an arch of thorns over the path every few studs, behind you as you go
		local samples = 7
		for i = 1, samples do
			task.delay(art.time * 0.85 * i / samples, function()
				if not r.Parent then
					return
				end
				local look = flat(r.CFrame.LookVector)
				local side = Vector3.new(-look.Z, 0, look.X)
				local gp = ground(r.Position - look * 1.2)
				burst(gp + side * 1.6, gp - side * 1.6, { radius = 0.11, up = 2.4, over = 2.4, grow = 0.1, hold = 0.25, wither = 0.35, quiet = true })
				Kit.puff(gp + Vector3.new(0, 0.6, 0), Color3.fromRGB(40, 32, 56), 4, 1.2)
				if i % 2 == 0 then
					soundAt(gp, "thornCrack", 0.3, 1.4)
				end
			end)
		end
		local streak = part({ Size = Vector3.new(0.12, 0.12, art.reach), CFrame = r.CFrame * CFrame.new(0, 0.4, -art.reach / 2), Material = Enum.Material.Neon, Color = shade, Transparency = 0.3 })
		Kit.tween(streak, 0.4, { Transparency = 1, Size = Vector3.new(0.02, 0.02, art.reach) })
		Debris:AddItem(streak, 0.42)
		task.delay(art.time * 0.85, function()
			if not r.Parent then
				return
			end
			local g1 = ground(r.Position)
			shockwave(g1, 5, shade, 0.35)
			Kit.puff(g1 + Vector3.new(0, 1, 0), Color3.fromRGB(40, 32, 56), 10, 1.4)
			Kit.spark(r.Position, shade, 16, 18, 0.35)
			Kit.sound("thornCrack", r, 0.5, 1.0)
		end)
	end)
end

-- Pocket Sand: vines snap up in front and fling a spray of grit
ARTS.pocketsand = function(model, art, r)
	task.delay(art.windup, function()
		if not r.Parent then
			return
		end
		local look = flat(r.CFrame.LookVector)
		local side = Vector3.new(-look.Z, 0, look.X)
		local g = ground(r.Position + look * 2)
		for _, s in { -1, 0, 1 } do
			local root = g + side * s * 1.1
			burst(root, root + look * 3 + side * s * 0.8 + Vector3.new(0, 1.2, 0), { radius = 0.1, up = 1.4, over = 0.6, grow = 0.08, hold = 0.2, wither = 0.3, quiet = true })
		end
		local holder = part({ Size = Vector3.new(1.4, 1.4, 0.2), CFrame = CFrame.lookAt(g + Vector3.new(0, 1.2, 0), g + Vector3.new(0, 1.4, 0) + look), Transparency = 1 })
		local grit = Instance.new("ParticleEmitter")
		grit.Texture = SPARKLE
		grit.Color = ColorSequence.new(art.color, DIRT)
		grit.LightEmission = 0.1
		grit.LightInfluence = 1
		grit.Size = NumberSequence.new(0.14, 0.06)
		grit.Lifetime = NumberRange.new(0.35, 0.7)
		grit.Speed = NumberRange.new(22, 40)
		grit.SpreadAngle = Vector2.new(art.arc / 2.4, 18)
		grit.Acceleration = Vector3.new(0, -30, 0)
		grit.Drag = 3
		grit.EmissionDirection = Enum.NormalId.Front
		grit.Rate = 0
		grit.Parent = holder
		grit:Emit(160)
		Debris:AddItem(holder, 1)
		for i, d in { 2.5, 5.5, 8.5 } do
			Kit.puff(r.Position + look * d + Vector3.new(0, 0.6, 0), art.color, 5 + i * 3, 0.5 + i * 0.35)
		end
		kick(model, 0.2, 0.35)
		Kit.sound("cloth", r, 0.5, 1.4)
		Kit.sound("whoosh", r, 0.6, 1.5)
		Kit.sound("thornCrack", r, 0.4, 1.5)
	end)
end

-- Loaded Die: gilded thorns curl round your sword arm
ARTS.loadeddie = function(model, art, r)
	local arm = model:FindFirstChild("Right Arm") :: BasePart?
	task.delay(art.windup, function()
		if not arm or not r.Parent then
			return
		end
		burst(Vector3.zero, Vector3.zero, {
			moving = true,
			radius = 0.06,
			taper = 0.3,
			nodes = 12,
			grow = 0.3,
			hold = art.seconds - 0.8,
			wither = 0.5,
			color = Color3.fromRGB(255, 220, 140),
			quiet = true,
			path = function(t: number): Vector3
				local a = t * math.pi * 2 * 2.5
				return (arm.CFrame * CFrame.new(math.cos(a) * 0.62, 0.9 - t * 1.9, math.sin(a) * 0.62)).Position
			end,
		})
		flash((arm.CFrame * CFrame.new(0, -1, 0)).Position, art.color, 1.6, 10, 0.35)
		Kit.spark(arm.Position, art.color, 18, 10, 0.3)
		kick(model, 0.1, 0.3)
		Kit.sound("bell", r, 0.5, 1.4)
		Kit.sound("thornCrack", r, 0.3, 1.5)
	end)
end

-- Lantern's Flare: burning vines tear up all round, and the ground is scorched
ARTS.lanternflare = function(model, art, r)
	gather(model, Vines.EMBER, art.windup)
	Kit.sound("flame", r, 0.35, 0.5)
	task.delay(art.windup, function()
		if not r.Parent then
			return
		end
		local g = ground(r.Position)
		for i = 1, 12 do
			local a = i / 12 * math.pi * 2 + math.random() * 0.2
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local root = g + dir * 1.8
			local to = g + dir * (art.reach * (0.45 + math.random() * 0.3))
			burst(root, to, { radius = 0.15, up = 2.8, over = 1.6, grow = 0.14, hold = 0.5, wither = 0.5, quiet = true })
			-- each one burning where it lands (the lantern's fire)
			task.delay(0.14, function()
				local spot = part({ Size = Vector3.new(1.2, 0.3, 1.2), CFrame = CFrame.new(to + Vector3.new(0, 0.2, 0)), Transparency = 1 })
				Kit.flame(spot, 0.4, { seconds = 1.1, rate = 3, noLight = i % 3 ~= 0 })
				Debris:AddItem(spot, 8)
			end)
		end
		flash(r.Position, art.color, 6, 22, 0.45)
		shockwave(g, art.reach, art.color, 0.45)
		task.delay(0.06, function()
			shockwave(g, art.reach * 0.7, Vines.EMBER, 0.5)
		end)
		cracks(g, 10, 4.5, Vines.EMBER, 2.2)
		scorch(g, 4.5, 4)
		linger(g + Vector3.new(0, 0.4, 0), Vines.EMBER, 40, 3, { width = 8 })
		kick(model, 0.45, 0.8)
		Kit.sound("flame", r, 0.8, 0.9)
		Kit.sound("boom", r, 0.6, 1.0)
		Kit.sound("thornCrack", r, 0.6, 0.9)
	end)
end

-- Drowning Root: thorns seize the foe and the earth gives up its water round them
ARTS.drowningroot = function(model, art, r, target)
	gather(model, WATER, art.windup)
	local tr = rootOf(target)
	local look = flat(r.CFrame.LookVector)
	local function center(): Vector3
		return if tr and tr.Parent then tr.Position else r.Position + look * art.reach * 0.6
	end
	task.delay(art.windup, function()
		if not r.Parent then
			return
		end
		local g = ground(center())
		local hold = if tr then art.hold else 0.9
		-- the vines take it: bursting round its feet and coiling up it
		for i = 1, 6 do
			local phase = i / 6 * math.pi * 2
			burst(Vector3.zero, Vector3.zero, {
				moving = true,
				radius = 0.12,
				nodes = 12,
				grow = 0.25,
				hold = hold,
				wither = 0.45,
				quiet = true,
				path = function(t: number): Vector3
					local c = center()
					local base = Vector3.new(c.X, g.Y, c.Z)
					if t < 0.3 then
						local out = base + Vector3.new(math.cos(phase), 0, math.sin(phase)) * 2.2
						return bezier(out - Vector3.new(0, 0.7, 0), out + Vector3.new(0, 1, 0), base + Vector3.new(math.cos(phase) * 1.4, 1.2, math.sin(phase) * 1.4), base + Vector3.new(math.cos(phase + 0.6) * 1.1, 1.2, math.sin(phase + 0.6) * 1.1), t / 0.3)
					end
					local u = (t - 0.3) / 0.7
					local a = phase + 0.6 + u * math.pi * 2 * 1.4
					return base + Vector3.new(math.cos(a) * 1.1, 1.2 + u * 3.2, math.sin(a) * 1.1)
				end,
			})
		end
		Kit.puff(g + Vector3.new(0, 0.3, 0), DIRT, 10, 1.3)
		Kit.sound("thornCrack", r, 0.6, 0.85)
		Kit.sound("rumble", r, 0.5, 1.3)
		-- the water wells up round it
		local column = part({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Glass, Color = WATER, Transparency = 0.45, Size = Vector3.new(0.1, 3.4, 3.4) })
		local skin = part({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.ForceField, Color = Color3.fromRGB(120, 200, 255), Transparency = 0.1, Size = Vector3.new(0.1, 3.7, 3.7) })
		local bubbles = Instance.new("ParticleEmitter")
		bubbles.Texture = SPARKLE
		bubbles.Color = ColorSequence.new(Color3.fromRGB(200, 235, 255))
		bubbles.LightEmission = 0.4
		bubbles.Size = NumberSequence.new(0.12, 0.2)
		bubbles.Transparency = NumberSequence.new(0.2, 0.8)
		bubbles.Lifetime = NumberRange.new(0.8, 1.6)
		bubbles.Speed = NumberRange.new(2, 4)
		bubbles.Acceleration = Vector3.new(0, 2, 0)
		bubbles.SpreadAngle = Vector2.new(15, 15)
		bubbles.EmissionDirection = Enum.NormalId.Right -- (a cylinder's axis is its X)
		bubbles.Shape = Enum.ParticleEmitterShape.Cylinder
		bubbles.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		bubbles.Rate = 40
		bubbles.Parent = column
		local light = Instance.new("PointLight")
		light.Color = WATER
		light.Range = 12
		light.Brightness = math.min(1.6, LIGHT.brightness)
		light.Parent = column
		local HEIGHT = 7
		local height = 0
		local live = true
		local conn = RunService.RenderStepped:Connect(function()
			if not live then
				return
			end
			local c = center()
			local cf = CFrame.new(c.X, g.Y + height / 2, c.Z) * CFrame.Angles(0, 0, math.pi / 2)
			column.Size = Vector3.new(math.max(height, 0.05), 3.4, 3.4)
			column.CFrame = cf
			skin.Size = Vector3.new(math.max(height + 0.1, 0.05), 3.7, 3.7)
			skin.CFrame = cf
		end)
		animate(0.5, function(k)
			height = HEIGHT * k
		end, outCubic)
		task.delay(0.1, function()
			local gc = ground(center())
			shockwave(gc, 6, WATER, 0.4)
			Kit.spark(gc + Vector3.new(0, 1, 0), Color3.fromRGB(180, 225, 255), 26, 16, 0.3)
		end)
		Kit.sound("splash", r, 0.8, 0.8)
		Kit.sound("bubbles", r, 0.6, 1.0)
		kick(model, 0.3, 0.6)
		-- the one held under: the last of its breath bursting out of it, and it thrashes
		if tr then
			local gasp = Instance.new("ParticleEmitter")
			gasp.Texture = SPARKLE
			gasp.Color = ColorSequence.new(Color3.fromRGB(220, 240, 255))
			gasp.LightEmission = 0.5
			gasp.Size = NumberSequence.new(0.22, 0.32)
			gasp.Transparency = NumberSequence.new(0.1, 0.9)
			gasp.Lifetime = NumberRange.new(0.6, 1.2)
			gasp.Speed = NumberRange.new(3, 6)
			gasp.Acceleration = Vector3.new(0, 4, 0)
			gasp.SpreadAngle = Vector2.new(35, 35)
			gasp.EmissionDirection = Enum.NormalId.Top
			gasp.Rate = 0
			gasp.Parent = tr
			for n = 0, math.floor(hold / 0.45) do
				task.delay(0.3 + n * 0.45, function()
					if gasp.Parent then
						gasp:Emit(10)
						if n % 2 == 0 then
							soundAt(tr.Position, "bubbleBurst", 0.4, 0.9 + math.random() * 0.3)
						end
					end
				end)
			end
			Debris:AddItem(gasp, hold + 1.5)
		end
		-- and lets go: it falls in a splash
		task.delay(0.5 + hold, function()
			animate(0.3, function(k)
				height = HEIGHT * (1 - k * k)
				column.Transparency = 0.45 + 0.55 * k
				skin.Transparency = 0.1 + 0.9 * k
			end)
			local c = center()
			local gc = ground(c)
			local holder, spray = linger(gc + Vector3.new(0, 2, 0), Color3.fromRGB(170, 215, 255), 80, 1.1, { texture = SPARKLE, size = NumberSequence.new(0.22, 0.1), speed = NumberRange.new(10, 18), accel = Vector3.new(0, -35, 0), width = 3, emission = 0.3 })
			spray.SpreadAngle = Vector2.new(70, 70)
			shockwave(gc, 7, WATER, 0.45)
			dustRing(gc, 3, 8, Color3.fromRGB(150, 190, 220))
			-- a wet stain left behind
			local puddle = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.04, 6, 6), CFrame = CFrame.new(gc + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(40, 60, 76), Material = Enum.Material.Glass, Transparency = 0.35 })
			task.delay(1.5, function()
				Kit.tween(puddle, 2.5, { Transparency = 1 })
			end)
			Debris:AddItem(puddle, 4.2)
			Kit.sound("splash", r, 0.9, 0.65)
			Kit.sound("bubbleBurst", r, 0.6, 0.9)
			kick(model, 0.3, 0.5)
			task.delay(0.32, function()
				live = false
				conn:Disconnect()
				column:Destroy()
				skin:Destroy()
			end)
		end)
	end)
end

-- anything without its own telling: a ring of thorns
local function generic(model, art, r)
	task.delay(art.windup, function()
		if not r.Parent then
			return
		end
		local g = ground(r.Position)
		for i = 1, 8 do
			local a = i / 8 * math.pi * 2
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			burst(g + dir * 2, g + dir * 5, { radius = 0.12, quiet = true })
		end
		shockwave(g, art.reach or 8, art.color, 0.4)
		kick(model, 0.3, 0.5)
		Kit.sound("thornCrack", r, 0.5, 1.0)
	end)
end

-- an art landing on something: its element bursts off it, and a couple of thorns snap up round it
local HIT = {
	gildedcrescent = { color = Color3.fromRGB(255, 214, 130), count = 18 },
	lanternflare = { color = Vines.EMBER, count = 20, fire = true },
	whirlwind = { color = Color3.fromRGB(235, 232, 222), count = 14, wind = true },
	warcry = { color = Color3.fromRGB(235, 232, 222), count = 10, wind = true },
	chainlash = { color = Color3.fromRGB(255, 200, 140), count = 16 },
	shadowslip = { color = Color3.fromRGB(150, 135, 190), count = 12, smoke = true },
	pocketsand = { color = Color3.fromRGB(214, 190, 140), count = 10, smoke = true },
	drowningroot = { color = Color3.fromRGB(170, 215, 255), count = 16, water = true },
}
function ArtFx.hit(model: Model, id: string)
	local tr = rootOf(model)
	if not tr then
		return
	end
	local h = HIT[id] or { color = Color3.new(1, 1, 1), count = 12 }
	local at = tr.Position + Vector3.new(0, 0.6, 0)
	Kit.spark(at, h.color, h.count, 26, 0.32)
	flash(at, h.color, 1.6, 10, 0.2)
	if h.fire then
		local spot = part({ Size = Vector3.new(1.4, 2, 1.4), CFrame = CFrame.new(at), Transparency = 1 })
		Kit.flame(spot, 0.4, { seconds = 0.7, rate = 3, noLight = true })
		Debris:AddItem(spot, 8)
	elseif h.smoke then
		Kit.puff(at, h.color, 6, 1)
	elseif h.water then
		local _, spray = linger(at + Vector3.new(0, 1, 0), h.color, 20, 0.6, { size = NumberSequence.new(0.18, 0.08), speed = NumberRange.new(6, 12), accel = Vector3.new(0, -30, 0), width = 1.2, emission = 0.3 })
		spray.SpreadAngle = Vector2.new(60, 60)
	elseif h.wind then
		streaks(Vector3.new(at.X, ground(at).Y, at.Z), 6, 4, h.color, 0.3)
	end
	if id ~= "drowningroot" then
		local g = ground(tr.Position)
		for _, s in { -1, 1 } do
			local a = math.random() * math.pi * 2
			local root = g + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.6
			burst(root, Vector3.new(tr.Position.X, g.Y + 2.2, tr.Position.Z) + Vector3.new(math.cos(a) * 0.4, 0, math.sin(a) * 0.4) * s, { radius = 0.1, up = 1.8, over = 0.6, grow = 0.08, hold = 0.18, wither = 0.3, quiet = true })
		end
	end
end

function ArtFx.play(model: Model, id: string, target: Model?)
	local art = DemoConfig.ARTS[id]
	local r = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not art or not r then
		return
	end
	local fn = ARTS[id] or generic
	local ok, err = pcall(fn, model, art, r, target)
	if not ok then
		warn("[ArtFx] " .. id .. ": " .. tostring(err))
	end
end

return ArtFx
