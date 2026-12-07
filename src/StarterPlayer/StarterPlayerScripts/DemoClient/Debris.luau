--!nonstrict
-- Debris (client)
-- Everything that flies when something is smashed. None of it is left to the physics engine: each
-- chunk is an anchored part moved by hand every frame (gravity, a bounce and a skid off whatever's
-- under it, a tumble that dies down), so hundreds can fly at once and not one of them ever shoves a
-- body or blocks a path. Chunks settle where they land, lie a while, then sink away. Parts are
-- pooled, and there's a cap: when it's full the oldest go first.
--   Debris.burst(at, opts)            chunks thrown from a point
--   Debris.crater(at, radius, opts)   the ground torn up round a blow: slabs heaved up in a ring,
--                                     cracks, dust, and the floor's own stone thrown out
--   Debris.rupture(from, dir, length, opts)  a line torn through the ground as something passes along it
--   Debris.shatter(part, origin, power)  a thing broken into pieces of itself
--   Debris.clear()                    all of it gone at once

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Kit)
local CameraRig = require(script.Parent.CameraRig)

local Debris = {}
Debris.CRACK = "rbxassetid://79911399108107" -- a decal of cracks laid in a crater

local MAX = 280 -- chunks in the air or on the ground at once
local RAYS = 60 -- flying chunks raycast a frame; the rest settle at the floor found when thrown
local REACH = 120 -- nothing is thrown further than this from the camera
local GRAVITY = 150
local player = Players.LocalPlayer

local folder = Instance.new("Folder")
folder.Name = "DemoDebrisSim"
folder.Parent = workspace

local pools: { [string]: { BasePart } } = {} -- per kind: "Part", or a child of Assets.Thorn.Debris
local kindOf: { [BasePart]: string } = {}
local stamp: { [BasePart]: number } = {} -- (how many times each part has been handed out, so a late timer knows it has moved on)
local live: { any } = {}
local rng = Random.new()

local meshes: Instance? = nil
local function meshOf(kind: string?): BasePart?
	if not kind then
		return nil
	end
	if not meshes then
		local thorn = game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("Assets"):WaitForChild("Thorn", 5)
		meshes = thorn and thorn:FindFirstChild("Debris")
	end
	local m = meshes and meshes:FindFirstChild(kind)
	return if m and m:IsA("BasePart") then m else nil
end

local SHAPES = { WedgePart = true, CornerWedgePart = true } -- (critic 12-07: broken rock, not boxes)
local SCORCHED = Color3.fromRGB(60, 40, 30)

local function take(kind: string?): BasePart
	local mesh = if kind and SHAPES[kind] then nil else meshOf(kind)
	local k = if mesh then kind :: string elseif kind and SHAPES[kind] then kind else "Part"
	local pool = pools[k]
	if not pool then
		pool = {}
		pools[k] = pool
	end
	local p = table.remove(pool)
	if not p then
		p = if mesh then mesh:Clone() else Instance.new(k)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		if not mesh then
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
		end
		kindOf[p] = k
	end
	p.Transparency = 0
	p.CastShadow = false
	p.Parent = folder
	stamp[p] = (stamp[p] or 0) + 1
	return p
end

local function give(p: BasePart)
	p.Parent = nil
	for _, d in p:GetChildren() do
		if d:IsA("Decal") then -- (a crater's cracks; a mesh's own look stays)
			d:Destroy()
		end
	end
	table.insert(pools[kindOf[p] or "Part"], p)
end

----- What's under a point -----
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
local refreshed = 0
local function params(): RaycastParams
	if os.clock() - refreshed > 1 then
		refreshed = os.clock()
		local skip: { Instance } = { folder }
		for _, name in { "DemoRuntime" } do
			local f = workspace:FindFirstChild(name)
			if f then
				table.insert(skip, f)
			end
		end
		for _, other in Players:GetPlayers() do
			if other.Character then
				table.insert(skip, other.Character)
			end
		end
		table.insert(skip, workspace.CurrentCamera)
		rayParams.FilterDescendantsInstances = skip
	end
	return rayParams
end

-- the floor under a point: where, which way is up there, and what it's made of
local function floorAt(at: Vector3): (Vector3, Vector3, Color3, Enum.Material)
	local hit = workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -24, 0), params())
	if not hit then
		return at, Vector3.yAxis, Color3.fromRGB(90, 86, 80), Enum.Material.Slate
	end
	local color = Color3.fromRGB(90, 86, 80)
	local material = hit.Material
	if hit.Instance:IsA("Terrain") then
		color = workspace.Terrain:GetMaterialColor(hit.Material)
	elseif hit.Instance:IsA("BasePart") then
		color = hit.Instance.Color
	end
	return hit.Position, hit.Normal, color, material
end
Debris.floorAt = floorAt
-- (critic pass 2) what a smooth or plastic floor breaks into: rock, not cardboard (other floors keep their own)
local SMOOTH = { [Enum.Material.SmoothPlastic] = true, [Enum.Material.Plastic] = true, [Enum.Material.Neon] = true, [Enum.Material.Glass] = true, [Enum.Material.ForceField] = true }
function Debris.rocky(material: Enum.Material): Enum.Material
	return if SMOOTH[material] then Enum.Material.Slate else material
end

local function shade(color: Color3, by: number): Color3
	local h, s, v = color:ToHSV()
	return Color3.fromHSV(h, s, math.clamp(v * by, 0, 1))
end

----- Chunks -----
local function retire(index: number)
	local c = live[index]
	live[index] = live[#live]
	live[#live] = nil
	give(c.part)
end

-- one chunk: where, how fast, how big, what of
-- floor: the height it settles at if it flies on an unraycast frame. kind: a mesh from Assets.Thorn.Debris
-- rock: one bounce at 30%, then a roll to a stop (0.5-1.5 s, so a heap settles staggered), and a slower tumble
local function chunk(pos: Vector3, vel: Vector3, size: Vector3, color: Color3, material: Enum.Material, life: number, shadow: boolean?, floor: number?, kind: string?, rock: boolean?)
	if (pos - workspace.CurrentCamera.CFrame.Position).Magnitude > REACH then
		return
	end
	if #live >= MAX then
		-- (full: the oldest goes, lying or not)
		local oldest, age = 1, -1
		for i, c in live do
			if c.age > age then
				oldest, age = i, c.age
			end
		end
		retire(oldest)
	end
	local p = take(kind)
	if kindOf[p] ~= "Part" and not SHAPES[kindOf[p]] then
		-- (a mesh keeps its shape: its longest side is the size asked for)
		local base = (meshOf(kind) :: BasePart).Size
		size = base * (math.max(size.X, size.Y, size.Z) / math.max(base.X, base.Y, base.Z))
	end
	p.Size = size
	p.Color = color
	p.Material = material
	p.CastShadow = shadow == true
	local rot = CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
	p.CFrame = rot + pos
	table.insert(live, {
		part = p,
		pos = pos,
		vel = vel,
		rot = rot,
		axis = rng:NextUnitVector(),
		spin = (if rock then rng:NextNumber(2, 8) else rng:NextNumber(4, 14)) * (if rng:NextNumber() < 0.5 then -1 else 1),
		rock = rock,
		radius = math.min(size.X, size.Y, size.Z) * 0.5,
		size = size,
		life = life,
		age = 0,
		bounces = 0,
		state = "fly",
		floor = floor or -math.huge,
	})
end

RunService.Heartbeat:Connect(function(dt)
	if #live == 0 then
		return
	end
	dt = math.min(dt, 1 / 20)
	local ray = params()
	local rays = 0
	local parts, frames = {}, {}
	for i = #live, 1, -1 do
		local c = live[i]
		c.age += dt
		if c.state == "fly" then
			c.vel += Vector3.new(0, -GRAVITY * dt, 0)
			local step = c.vel * dt
			local hit = nil
			if rays < RAYS then
				rays += 1
				hit = if step.Magnitude > 1e-3 then workspace:Raycast(c.pos, step + step.Unit * c.radius, ray) else nil
			elseif c.vel.Y < 0 and c.pos.Y + step.Y - c.radius <= c.floor then
				-- (over the ray budget: down onto the floor found when it was thrown, and lie there)
				c.pos = Vector3.new(c.pos.X + step.X, c.floor + c.radius, c.pos.Z + step.Z)
				c.state = "rest"
				c.restAt = c.age
				step = Vector3.zero
			end
			if hit then
				local n = hit.Normal
				c.pos = hit.Position + n * c.radius
				local into = c.vel:Dot(n)
				local along = c.vel - n * into
				if c.rock then
					if c.bounces == 0 and c.vel.Magnitude > 4 then
						c.vel = (along - n * into) * 0.3
						c.bounces = 1
					else
						c.state = "roll"
						c.vel = along * 0.6
						c.rollFor = rng:NextNumber(0.5, 1.5)
						c.rollEnd = c.age + c.rollFor
						local side = Vector3.yAxis:Cross(c.vel)
						c.axis = if side.Magnitude > 1e-3 then side.Unit else c.axis
						c.spin = math.min(12, c.vel.Magnitude / math.max(c.radius, 0.1)) -- (rolling: v / r)
					end
				else
					c.vel = along * 0.68 - n * into * 0.34
					c.spin *= 0.55
					c.axis = (c.axis + rng:NextUnitVector() * 0.6).Unit
					c.bounces += 1
					if c.vel.Magnitude < 7 or c.bounces >= 4 then
						c.state = "rest"
						c.restAt = c.age
					end
				end
			else
				c.pos += step
			end
			c.rot = CFrame.fromAxisAngle(c.axis, c.spin * dt) * c.rot
			table.insert(parts, c.part)
			table.insert(frames, c.rot + c.pos)
			if c.pos.Y < -500 or c.age > c.life + 6 then
				retire(i)
			end
		elseif c.state == "roll" then
			local left = c.rollEnd - c.age
			if left <= 0 then
				c.state = "rest"
				c.restAt = c.age
			else
				local f = left / c.rollFor
				c.pos += c.vel * f * dt
				c.rot = CFrame.fromAxisAngle(c.axis, c.spin * f * dt) * c.rot
				table.insert(parts, c.part)
				table.insert(frames, c.rot + c.pos)
			end
		elseif c.state == "rest" then
			if c.age > c.life then
				c.state = "sink"
				c.sinkAt = c.age
			end
		else
			-- sinking away: down into the floor, and smaller
			local k = (c.age - c.sinkAt) / 0.9
			if k >= 1 then
				retire(i)
			else
				c.part.Size = c.size * (1 - k * 0.7)
				table.insert(parts, c.part)
				table.insert(frames, c.rot + (c.pos - Vector3.new(0, k * c.radius * 2.4, 0)))
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

local function range(r, fallback: number): number
	if typeof(r) == "table" then
		return rng:NextNumber(r[1], r[2])
	end
	return r or fallback
end

-- opts: count, size {min, max}, speed {min, max}, up (how much of the throw is upward, 0-1.5),
-- dir (a way to throw them; nil = all round), spread (0 = dead along dir, 1 = anywhere),
-- color, material, life {min, max}, big (cast shadows), kinds (names in Assets.Thorn.Debris, picked at
-- random; plain blocks if none), floor (the floor's height, if the caller knows it).
-- (critic 12-07) rock (bounce once, roll to a stop), wedge (the share thrown as WedgePart / CornerWedgePart),
-- launch {min, max} degrees (instead of up), cone (a flat way: 75% within 35 degrees of it), scorch (up to this much
-- toward the scorched 3c281e)
function Debris.burst(at: Vector3, opts)
	opts = opts or {}
	local color = opts.color or Color3.fromRGB(90, 86, 80)
	local material = opts.material or Enum.Material.Slate
	local kinds = opts.kinds
	local floor = opts.floor or (floorAt(at)).Y
	for _ = 1, opts.count or 12 do
		local s = range(opts.size, 0.9)
		local size = Vector3.new(s, s * rng:NextNumber(0.4, 1), s * rng:NextNumber(0.6, 1.3))
		local out = rng:NextUnitVector()
		out = Vector3.new(out.X, 0, out.Z)
		out = if out.Magnitude > 0.05 then out.Unit else Vector3.xAxis
		if opts.cone and rng:NextNumber() < 0.75 then
			out = CFrame.Angles(0, math.rad(rng:NextNumber(-35, 35)), 0):VectorToWorldSpace(opts.cone.Unit)
		elseif opts.dir then
			out = (opts.dir.Unit * (1 - (opts.spread or 0.5)) + out * (opts.spread or 0.5))
			out = if out.Magnitude > 0.05 then out.Unit else opts.dir.Unit
		end
		local speed = range(opts.speed, 26)
		local vel
		if opts.launch then
			local a = math.rad(range(opts.launch, 45))
			vel = out * speed * math.cos(a) + Vector3.new(0, speed * math.sin(a), 0)
		else
			vel = out * speed + Vector3.new(0, speed * (opts.up or 0.8) * rng:NextNumber(0.6, 1.3), 0)
		end
		local kind = if opts.wedge and rng:NextNumber() < opts.wedge then (if rng:NextNumber() < 0.5 then "WedgePart" else "CornerWedgePart")
			elseif kinds and #kinds > 0 then kinds[rng:NextInteger(1, #kinds)] else nil
		local col = shade(color, rng:NextNumber(0.75, 1.15))
		if opts.scorch then -- (a number: 0 to it; {min, max}: between)
			col = col:Lerp(SCORCHED, if typeof(opts.scorch) == "table" then range(opts.scorch, 0) else rng:NextNumber(0, opts.scorch))
		end
		chunk(at + out * rng:NextNumber(0, 1.2) + Vector3.new(0, 0.4, 0), vel, size, col, material, range(opts.life, 6), opts.big, floor, kind, opts.rock)
	end
end

----- The ground torn up -----
-- slabs that heave up out of the floor in a ring, stand a while, and go back down
local function slab(base: CFrame, size: Vector3, color: Color3, material: Enum.Material, life: number, kind: string?): (BasePart, number, CFrame)
	local p = take(kind)
	p.Size = size
	p.Color = color
	p.Material = material
	p.CastShadow = true
	local sunk = base * CFrame.new(0, -size.Y * 1.1, 0)
	local my = stamp[p]
	p.CFrame = sunk
	TweenService:Create(p, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = base }):Play()
	task.delay(life, function()
		if stamp[p] ~= my or p.Parent ~= folder then
			return
		end
		local t = TweenService:Create(p, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = sunk })
		t:Play()
		t.Completed:Wait()
		if stamp[p] == my and p.Parent == folder then
			give(p)
		end
	end)
	return p, my, sunk
end

-- (critic 12-07) the cataclysm's ground, not a crown: 12 slabs at random angles (12 degrees apart at least, 6 inside a
-- ray's cone) with 2-3 empty arcs of 40-60 degrees, 3.5-12 out (more of them far), three at the crack's ends; 2
-- monoliths, 5 slabs, 5 shards (some leaning in); yaw +-35, roll 2-4; 40% wedges; scorched toward the middle, the
-- inner shards lit from beneath in the spell's colour (cooling with the crack, 2.5 s); each wobbles 3 degrees as the
-- second wave passes. opts: dir (a ray's flat way: 75% of them in its 70 degree cone), crackA, glow, wave {t0, dur, r0, r1}
local function brokenRing(up: CFrame, radius: number, color: Color3, material: Enum.Material, life: number, opts)
	local k = radius / 8 -- (laid out for the cataclysm's 8)
	local dir = opts.dir :: Vector3?
	local function angOf(v: Vector3): number
		return math.deg(math.atan2(v.X, -v.Z))
	end
	local function diff(a: number, b: number): number
		return math.abs((a - b + 540) % 360 - 180)
	end
	local gaps = {}
	local ng = rng:NextInteger(2, 3)
	local g0 = if dir then angOf(dir) + 180 else rng:NextNumber(0, 360)
	for i = 1, ng do
		table.insert(gaps, { g0 + (i - 1) * 360 / ng + rng:NextNumber(-15, 15), rng:NextNumber(40, 60) })
	end
	local angles, placed = {}, {}
	local function free(a: number, gap: number): boolean
		for _, g in gaps do
			if diff(a, g[1]) < g[2] / 2 then
				return false
			end
		end
		for _, b in angles do
			if diff(a, b) < gap then
				return false
			end
		end
		return true
	end
	local crackA = opts.crackA or rng:NextNumber(0, 360)
	for i = 1, 12 do
		local a, d = 0, 0
		if i <= 3 then
			a, d = crackA + (i - 1) * 120 + rng:NextNumber(-10, 10), rng:NextNumber(8.5, 9.5)
		else
			for _ = 1, 40 do
				a = if dir and rng:NextNumber() < 0.75 then angOf(dir) + rng:NextNumber(-35, 35) else rng:NextNumber(0, 360)
				if free(a, if dir then 6 else 12) then
					break
				end
			end
			d = 3.5 + 8.5 * math.sqrt(rng:NextNumber())
		end
		table.insert(angles, a)
		placed[i] = { a, d * k }
	end
	local bands = { "mono", "mono", "mid", "mid", "mid", "mid", "mid", "shard", "shard", "shard", "shard", "shard" }
	for i = #bands, 2, -1 do
		local j = rng:NextInteger(1, i)
		bands[i], bands[j] = bands[j], bands[i]
	end
	local wave = opts.wave
	for i, pl in placed do
		local a, d, band = pl[1], pl[2], bands[i]
		local size, tilt
		if band == "mono" then
			size, tilt = Vector3.new(rng:NextNumber(3.5, 4.5), rng:NextNumber(2.5, 3), rng:NextNumber(1.2, 1.6)) * k, rng:NextNumber(55, 75)
		elseif band == "mid" then
			size, tilt = Vector3.new(radius * rng:NextNumber(0.2, 0.36), radius * rng:NextNumber(0.14, 0.3), radius * rng:NextNumber(0.08, 0.16)), rng:NextNumber(28, 58)
		else
			local s = rng:NextNumber(0.8, 1.4) * k
			size, tilt = Vector3.new(s * rng:NextNumber(0.6, 1), s, s * rng:NextNumber(0.4, 0.8)), rng:NextNumber(15, 40) * (if rng:NextNumber() < 0.4 then -1 else 1)
		end
		local base = up * CFrame.Angles(0, -math.rad(a), 0) * CFrame.new(0, size.Y * 0.18, -d) * CFrame.Angles(0, math.rad(rng:NextNumber(-35, 35)), 0)
			* CFrame.Angles(-math.rad(tilt), 0, math.rad(rng:NextNumber(2, 4)) * (if rng:NextNumber() < 0.5 then -1 else 1))
		local near = math.clamp(1 - (d / k - 3.5) / 8.5, 0, 1)
		local col = shade(color, rng:NextNumber(0.7, 1.05)):Lerp(SCORCHED, 0.25 + 0.45 * near) -- (pass 2: 70% in the middle, 25% at the edge)
		local kind = if rng:NextNumber() < 0.4 then (if rng:NextNumber() < 0.5 then "WedgePart" else "CornerWedgePart") else nil
		local lit = band ~= "mono" and opts.glow ~= nil and d / k < 8
		local L = math.max(if lit then 2.6 else 1.2, life + rng:NextNumber(-1.5, 1.5))
		local p, my, sunk = slab(base, size, col, material, L, kind)
		-- a thin piece riding the slab up; it fades out (fade s) or goes back down with the slab
		local function rider(sz: Vector3, off: CFrame, c: Color3, mat: Enum.Material, t: number, fade: number?)
			local s = take()
			local smy = stamp[s]
			s.Size, s.Material, s.Color, s.Transparency, s.CastShadow = sz, mat, c, t, false
			s.CFrame = sunk * off
			TweenService:Create(s, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = base * off }):Play()
			local function done()
				if stamp[s] == smy and s.Parent == folder then
					give(s)
				end
			end
			if fade then
				TweenService:Create(s, TweenInfo.new(fade, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
				task.delay(fade + 0.05, done)
			else
				task.delay(L, function()
					if stamp[s] ~= smy or s.Parent ~= folder then
						return
					end
					local tw = TweenService:Create(s, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = sunk * off })
					tw:Play()
					tw.Completed:Wait()
					done()
				end)
			end
		end
		if lit then -- (pass 2) heated from beneath: a Neon sliver proud of the bottom edge, on the face the camera sees
			local side = if base:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position).Z >= 0 then 1 else -1
			rider(Vector3.new(size.X * 0.9, size.Y * 0.3, 0.15), CFrame.new(0, -size.Y * 0.3, side * (size.Z / 2 + 0.05)), opts.glow, Enum.Material.Neon, 0.25, 2.5)
		end
		if band == "mono" and not kind then -- (pass 2) a light dust cap, so the top stands off the floor
			rider(Vector3.new(size.X * 0.96, 0.1, size.Z * 0.96), CFrame.new(0, size.Y / 2 + 0.05, 0), color:Lerp(Color3.new(1, 1, 1), 0.2), material, 0)
		end
		if wave then
			local f = math.clamp((d - wave[3]) / (wave[4] - wave[3]), 0, 1)
			local at = wave[1] + wave[2] * (1 - math.sqrt(1 - f)) -- (the wave grows Quad-out: when it reaches this slab)
			task.delay(at, function()
				if stamp[p] == my and p.Parent == folder then
					TweenService:Create(p, TweenInfo.new(0.05, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, true), { CFrame = base * CFrame.Angles(math.rad(3), 0, 0) }):Play()
				end
			end)
		end
	end
end

-- opts: life (how long the ring stands), chunks (how many fly), quiet (no sound or shake), color, material
function Debris.crater(at: Vector3, radius: number, opts)
	opts = opts or {}
	local pos, normal, color, material = floorAt(at)
	color = opts.color or color
	material = opts.material or material
	local across = normal:Cross(Vector3.zAxis)
	local up = if across.Magnitude > 0.05 then CFrame.fromMatrix(pos, across.Unit, normal) else CFrame.new(pos)
	local life = opts.life or 11
	-- the ring: each slab tilted out from the middle, no two the same
	local count = if opts.broken then 0 else math.clamp(math.floor(radius * 1.5), 6, 15)
	if opts.broken then
		brokenRing(up, radius, color, material, life, opts)
	end
	for k = 1, count do
		local a = k / count * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local d = radius * rng:NextNumber(0.7, 1)
		local size = Vector3.new(radius * rng:NextNumber(0.2, 0.36), radius * rng:NextNumber(0.14, 0.3), radius * rng:NextNumber(0.08, 0.16))
		local base = up * CFrame.Angles(0, -a, 0) * CFrame.new(0, size.Y * 0.18, -d) * CFrame.Angles(-math.rad(rng:NextNumber(28, 58)), rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.25, 0.25))
		slab(base, size, shade(color, rng:NextNumber(0.7, 1.05)), material, life + rng:NextNumber(-1.5, 1.5))
	end
	-- the cracks, laid flat in the middle
	if Debris.CRACK ~= "" then
		local plate = take()
		local my = stamp[plate]
		plate.Size = Vector3.new(radius * 2.6, 0.05, radius * 2.6)
		plate.Transparency = 1
		plate.CFrame = up * CFrame.new(0, 0.04, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		local decal = Instance.new("Decal")
		decal.Texture = Debris.CRACK
		decal.Face = Enum.NormalId.Top
		decal.Color3 = Color3.new(0, 0, 0)
		decal.Transparency = 0.1
		decal.Parent = plate
		task.delay(life, function()
			TweenService:Create(decal, TweenInfo.new(1.2), { Transparency = 1 }):Play()
			task.wait(1.25)
			if stamp[plate] == my and plate.Parent == folder then
				give(plate)
			end
		end)
	end
	local rock, wedge, scorch = opts.broken, if opts.broken then 0.4 else nil, if opts.broken then { 0.25, 0.7 } else nil
	Debris.burst(pos, { count = opts.chunks or math.floor(radius * 2.2), size = { radius * 0.07, radius * 0.2 }, speed = { radius * 2.2, radius * 5 }, up = 1.1, color = color, material = material, life = { 5, 9 }, floor = pos.Y, rock = rock, wedge = wedge, scorch = scorch, cone = opts.dir })
	Debris.burst(pos, { count = math.floor(radius * 1.2), size = { 0.18, 0.4 }, speed = { radius * 3, radius * 7 }, up = 1.4, color = shade(color, 0.8), material = material, life = { 2, 4 }, floor = pos.Y, rock = rock, wedge = wedge, scorch = scorch, cone = opts.dir })
	Kit.puff(pos + normal, shade(color, 1.1), math.floor(6 + radius), radius * 0.28)
	if not opts.quiet then
		Kit.sound("boom", nil, math.clamp(radius / 12, 0.3, 0.9), 0.7 + rng:NextNumber(0, 0.25))
		Kit.sound("rumble", nil, 0.35, 1.2)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local d = (root.Position - pos).Magnitude
			CameraRig.shake(math.clamp(radius / 9, 0.2, 0.9) * math.clamp(1 - d / 90, 0, 1))
		end
	end
end

-- a line torn through the ground from `from`, `length` studs along `dir`, a little crater every few
-- studs, as fast as `speed` runs along it
function Debris.rupture(from: Vector3, dir: Vector3, length: number, opts)
	opts = opts or {}
	local flat = dir * Vector3.new(1, 0, 1)
	if flat.Magnitude < 1e-3 or length <= 0 then
		return
	end
	local to = from + flat.Unit * length
	local span = length
	local step = opts.step or 4.5
	local speed = opts.speed or 60
	for d = step, span, step do
		task.delay(d / speed, function()
			local at = from:Lerp(to, d / span) + rng:NextUnitVector() * Vector3.new(0.8, 0, 0.8)
			Debris.crater(at, opts.radius or 2.6, { life = opts.life or 7, chunks = 5, quiet = true })
		end)
	end
end

----- A thing broken into pieces of itself -----
-- part: what broke. origin: where the blow came from. power: how hard (studs a second, roughly)
function Debris.shatter(part: BasePart, origin: Vector3, power: number)
	local size = part.Size
	local longest = math.max(size.X, size.Y, size.Z)
	local cell = math.max(1.1, longest / 4)
	local nx = math.clamp(math.round(size.X / cell), 1, 4)
	local ny = math.clamp(math.round(size.Y / cell), 1, 4)
	local nz = math.clamp(math.round(size.Z / cell), 1, 4)
	local piece = Vector3.new(size.X / nx, size.Y / ny, size.Z / nz)
	local color, material = part.Color, part.Material
	local floor = (floorAt(part.Position - Vector3.new(0, size.Y / 2 + 4.2, 0))).Y -- (from under it, not off its own top)
	for ix = 1, nx do
		for iy = 1, ny do
			for iz = 1, nz do
				local offset = Vector3.new((ix - 0.5) * piece.X - size.X / 2, (iy - 0.5) * piece.Y - size.Y / 2, (iz - 0.5) * piece.Z - size.Z / 2)
				local pos = part.CFrame * offset
				local away = pos - origin
				away = if away.Magnitude > 0.1 then away.Unit else rng:NextUnitVector()
				local vel = (away + rng:NextUnitVector() * 0.45) * power * rng:NextNumber(0.5, 1.2) + Vector3.new(0, power * rng:NextNumber(0.35, 0.9), 0)
				chunk(pos, vel, piece * rng:NextNumber(0.7, 0.98), shade(color, rng:NextNumber(0.8, 1.1)), material, rng:NextNumber(7, 12), longest > 3, floor)
			end
		end
	end
	-- splinters and dust
	Debris.burst(part.Position, { count = 8, size = { 0.15, 0.4 }, speed = { power * 0.6, power * 1.4 }, up = 1, color = color, material = material, life = { 2, 4 }, floor = floor })
	Kit.puff(part.Position, shade(color, 1.2), 8, math.clamp(longest * 0.22, 0.6, 2.2))
	Kit.sound(if material == Enum.Material.Wood or material == Enum.Material.WoodPlanks then "boneBig" else "boom", part, 0.7, 0.8 + rng:NextNumber(0, 0.4))
end

function Debris.clear()
	for i = #live, 1, -1 do
		retire(i)
	end
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") then
			give(p)
		end
	end
end

return Debris
