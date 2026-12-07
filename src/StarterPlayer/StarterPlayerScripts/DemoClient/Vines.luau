--!nonstrict
-- Vines
-- The thorn vines of the Thorn Binding. A vine is one stem along a path p(t), t in 0..1 (an arc out of the
-- ground, a reach to a moving bone, a coil round a moving limb).
-- A thorn vine is solid: a chain of 2-stud Blender segments of bark (Assets.Thorn.VineSeg_A/B/C/D, a Root flare
-- for ground-born ones, a hooked Tip), one painted bark (Assets.VineBark) and ember veins burning along it. While
-- a vine grows or burns it sheds sparks from its tip. The motion is emb_assets/models/vines/motion_spec.md:
--   growth sprouts it segment by segment from the root (each overshooting a little, the Tip riding the front);
--   drawn back below its peak it retracts; fade withers it tip to root (shrinking, drooping, darkening,
--   splintering); v.lash = {A, c, w, T, dir} with v.lashT runs a whip wave along it; v.sway sways a held one.
--   color tints the bark, glow (0..1) brightens or dims its veins.
-- Vines with a texture of their own are drawn as chains of camera-facing beams instead, and so is any vine
-- once a cast has spent its 60 MeshParts.
-- Each scene keeps a garden: garden:vine(...) grows one, garden:draw() each frame, garden:destroy().

local RunService = game:GetService("RunService")
local PALETTE = require(game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("Thorn")).PALETTE

local Vines = {}
Vines.ART = {
	vine = "rbxassetid://112227855938848", -- beam textures run along the beam on the image's vertical axis
	veins = "rbxassetid://106890409006684",
	fibre = "rbxassetid://80487696073926",
}
Vines.EMBER = PALETTE.vein
Vines.BARK = PALETTE.bark
Vines.solid = true -- set false to draw every vine as beams

local Garden = {}
Garden.__index = Garden
local queue -- vines waiting to be built (Vines.build)

-- a garden's holder and stems folder, and a vine's spark tip, are put back for the next cast (a cast's
-- gardens and tips made and destroyed every time were most of the instances it built in a frame or two)
local spareGardens: { { holder: BasePart, stems: Folder } } = {}
local spareTips: { { Attachment | ParticleEmitter } } = {}
local SPARE_GARDENS, SPARE_TIPS = 24, 64

function Vines.garden(parent: Instance)
	local spare = table.remove(spareGardens)
	local holder, stems
	if spare then
		holder, stems = spare.holder, spare.stems
	else
		holder = Instance.new("Part")
		holder.Name = "VineNodes"
		holder.Anchored = true
		holder.CanCollide = false
		holder.CanQuery = false
		holder.CanTouch = false
		holder.Transparency = 1
		holder.Size = Vector3.new(0.2, 0.2, 0.2)
		stems = Instance.new("Folder")
		stems.Name = "Stems"
	end
	holder.CFrame = CFrame.identity
	holder.Parent = parent
	stems.Parent = parent
	return setmetatable({ holder = holder, stems = stems, list = {} }, Garden)
end

----- Beams (the fibre and thread, and the fallback) -----
local function beamVine(self, v, o)
	v.kind = "beams"
	v.nodes, v.beams, v.veins = {}, {}, {}
	local nodes, radius = v.n, v.radius
	for i = 1, nodes do
		local a = Instance.new("Attachment")
		a.Parent = self.holder
		v.nodes[i] = a
	end
	local glow = o.glow ~= false
	for i = 1, nodes - 1 do
		local b = Instance.new("Beam")
		b.Attachment0 = v.nodes[i]
		b.Attachment1 = v.nodes[i + 1]
		b.Texture = o.texture or Vines.ART.vine
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureLength = o.textureLength or radius * 10
		b.TextureSpeed = o.textureSpeed or 0
		b.FaceCamera = true
		b.Segments = 8
		b.LightInfluence = o.lightInfluence or 1
		b.LightEmission = o.emission or 0
		b.Transparency = NumberSequence.new(1)
		b.Parent = self.holder
		v.beams[i] = b
		if glow then
			local g = Instance.new("Beam")
			g.Attachment0 = v.nodes[i]
			g.Attachment1 = v.nodes[i + 1]
			g.Texture = Vines.ART.veins
			g.TextureMode = Enum.TextureMode.Wrap
			g.TextureLength = radius * 16
			g.TextureSpeed = 0.35 + math.random() * 0.3
			g.FaceCamera = true
			g.Segments = 8
			g.LightInfluence = 0
			g.LightEmission = 1
			g.ZOffset = 0.02
			g.Color = ColorSequence.new(Vines.EMBER)
			g.Transparency = NumberSequence.new(1)
			g.Parent = self.holder
			v.veins[i] = g
		end
	end
end

-- thicker at the root, thinning along the stem, drawn to a point at the tip (the beams' width is
-- the stem's diameter: twice the radius a solid stem gets)
local function thickness(v, g: number, s: number): number
	local r = v.radius * 2 * (1 - v.taper * g * s) * math.clamp((1 - s) * 3.2, 0, 1) ^ 0.7
	-- (and toward the tip it thickens as it arrives, rather than a full-width hose sliding out)
	r *= 1 - s * (1 - g * g * (3 - 2 * g))
	-- gnarled: it swells and pinches along its length, and bulges at its knots
	local along = s * g * (v.length or 4)
	local swell = 1 + 0.16 * math.noise(along * 1.3, v.seed or 0, 0.5)
	for _, knot in v.knots or {} do
		local d = (s - knot.s) / 0.035
		swell += knot.size * math.exp(-d * d)
	end
	return r * swell
end

-- growth eased in (a fast start that settles); wither callers use k^2 instead
function Vines.ease(k: number): number
	return 1 - (1 - math.clamp(k, 0, 1)) ^ 4
end

-- sparks shed from a growing or burning vine's tip
local function newTip(): (Attachment, ParticleEmitter)
	local at = Instance.new("Attachment")
	at.Name = "VineTip"
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxassetid://117356506915667" -- (fx_ember_mote, Kit.ART.ember)
	e.Color = ColorSequence.new(PALETTE.spark, Vines.EMBER)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.09), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.35, 0.8)
	e.Speed = NumberRange.new(0.8, 2.4)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Acceleration = Vector3.new(0, 2.5, 0)
	e.Drag = 2
	e.Rate = 0
	e.Parent = at
	return at, e
end
local function sparks(holder: BasePart): (Attachment, ParticleEmitter)
	local spare = table.remove(spareTips)
	local at, e
	if spare then
		at, e = spare[1], spare[2]
	else
		at, e = newTip()
	end
	at.Parent = holder
	return at, e
end

local function putTip(v)
	local at, e = v.tip, v.tipSparks
	v.tip, v.tipSparks = nil, nil
	if not at then
		return
	end
	if #spareTips >= SPARE_TIPS or e.Parent ~= at then
		at:Destroy()
		return
	end
	e.Rate = 0
	e:Clear()
	at.Parent = nil
	table.insert(spareTips, { at, e })
end

local function drawBeams(v, g: number, fade: number)
	local key = `{fade}/{v.glow}`
	if key ~= v.shown then
		v.shown = key
		for i, b in v.beams do
			b.Transparency = NumberSequence.new(fade)
			if v.veins[i] then
				v.veins[i].Transparency = NumberSequence.new(1 - 0.8 * (1 - fade) * v.glow)
			end
		end
	end
	if v.color ~= v.shownColor then
		v.shownColor = v.color
		for _, b in v.beams do
			b.Color = ColorSequence.new(v.color)
		end
	end
	if fade >= 1 or (v.still and v.drawnAt == g) then
		return
	end
	v.drawnAt = g
	local n = v.n
	local pts = table.create(n)
	for i = 1, n do
		pts[i] = v.path(g * (i - 1) / (n - 1))
	end
	for i = 1, n do
		local tangent = pts[math.min(n, i + 1)] - pts[math.max(1, i - 1)]
		tangent = if tangent.Magnitude > 1e-4 then tangent.Unit else Vector3.yAxis
		-- the attachment's axis (X) runs along the stem
		v.nodes[i].WorldCFrame = CFrame.lookAt(pts[i], pts[i] + tangent) * CFrame.Angles(0, math.pi / 2, 0)
	end
	for i = 1, n - 1 do
		local s0, s1 = (i - 1) / (n - 1), i / (n - 1)
		local reach = (pts[i + 1] - pts[i]).Magnitude / 3
		local b = v.beams[i]
		b.Width0, b.Width1 = thickness(v, g, s0) * 2, thickness(v, g, s1) * 2
		b.CurveSize0, b.CurveSize1 = reach, reach
		local glow = v.veins[i]
		if glow then
			glow.Width0, glow.Width1 = b.Width0 * 0.6, b.Width1 * 0.6
			glow.CurveSize0, glow.CurveSize1 = reach, reach
		end
	end
end

----- Solid stems: a chain of Blender segments -----
-- A solid vine is a chain of 2-stud MeshParts cloned from Assets.Thorn.VineSeg_* (emb_assets/models/vines,
-- motion_spec.md). Their end rings match whatever the variant, so any joins any. Each frame the joints are read
-- off the path (plus a lash wave or a sway) and every segment is rebuilt from its two joints, so they never part;
-- one BulkMoveTo per garden moves them all, and Size is only written where it changed.
local ASSETS = game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("Assets"):WaitForChild("Thorn")
-- per piece, the authored origin (the stem's axis) from the recentred mesh's centre: the import's PivotOffset. A segment is placed by -OFFSET so its axis lands on the path
local OFFSET = {
	A = Vector3.new(0.001, 0, 0),
	B = Vector3.new(-0.022, 0, -0.003),
	C = Vector3.new(-0.152, 0, 0.142),
	D = Vector3.new(0.265, -0.001, -0.084),
	Root = Vector3.new(0.052, 0, 0.16),
	Tip = Vector3.new(0.131, 0, 0.131),
}
Vines.OFFSET = OFFSET
local SEG_LEN, SEG_R = 2, 0.25 -- (a segment's authored length and radius)
local MAX_SEGS, CAST_PARTS = 24, 60 -- (per vine; per garden, a cast's whole budget of MeshParts)
local MIX = { { "A", 0.4 }, { "B", 0.25 }, { "C", 0.2 }, { "D", 0.15 } }
local DEAD = Color3.fromRGB(30, 22, 20)
local ROLL = math.rad(72)

local function outBack(u: number, c1: number): number
	local x = math.clamp(u, 0, 1) - 1
	return 1 + (c1 + 1) * x * x * x + c1 * x * x
end
local function outCubic(u: number): number
	local x = 1 - math.clamp(u, 0, 1)
	return 1 - x * x * x
end
local function inCubic(u: number): number
	local x = math.clamp(u, 0, 1)
	return x * x * x
end
Vines.outBack, Vines.outCubic, Vines.inCubic = outBack, outCubic, inCubic

-- the middle segments: A 40%, B 25%, C 20%, D 15%, never the same twice running. Thin vines only A and B (C and
-- D's thorns are sub-pixel under radius 0.07)
local function pickMid(prev: string?, thin: boolean): string
	for _ = 1, 8 do
		local k = "A"
		local x = math.random()
		if thin then
			k = if x < 0.6 then "A" else "B"
		else
			for _, m in MIX do
				x -= m[2]
				if x <= 0 then
					k = m[1]
					break
				end
			end
		end
		if k ~= prev then
			return k
		end
	end
	return if prev == "A" then "B" else "A"
end

-- segments put back, by variant: a cast after the first clones nothing
local spareSegs: { [string]: { MeshPart } } = {}
local SPARE_SEGS = 64
local function takeSeg(kind: string): MeshPart?
	local list = spareSegs[kind]
	local p = list and table.remove(list)
	if p then
		return p
	end
	local src = ASSETS:FindFirstChild("VineSeg_" .. kind)
	return src and src:Clone() or nil
end
local function putSeg(kind: string, p: MeshPart)
	local list = spareSegs[kind]
	if not list then
		list = {}
		spareSegs[kind] = list
	end
	if #list >= SPARE_SEGS or table.find(list, p) then
		if not table.find(list, p) then
			p:Destroy()
		end
		return
	end
	p.Transparency = 1
	p.Parent = nil
	table.insert(list, p)
end

local function frame(prev: Vector3?, tangent: Vector3): Vector3
	-- carry the ring's sideways axis along the stem without letting it twist (parallel transport)
	local n = prev or (if math.abs(tangent.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis)
	n -= tangent * n:Dot(tangent)
	if n.Magnitude < 1e-4 then
		n = if math.abs(tangent.Y) < 0.9 then Vector3.yAxis:Cross(tangent) else Vector3.xAxis:Cross(tangent)
	end
	return n.Unit
end

local DebrisMod, KitMod = nil, nil
local function crumble(at: Vector3)
	-- (a splinter and a shard of thorn off a withering segment, through the pooled Debris module)
	if DebrisMod == nil then
		local ok, m = pcall(require, script.Parent:FindFirstChild("Debris"))
		DebrisMod = ok and m or false
	end
	if DebrisMod then
		pcall(DebrisMod.burst, at, { kinds = { "Splinter", "ThornShard" }, count = 2, color = PALETTE.bark, material = Enum.Material.Wood, speed = { 2, 5 }, size = { 0.2, 0.35 } })
	end
end
local function rootPuff(at: Vector3)
	if KitMod == nil then
		local ok, m = pcall(require, script.Parent:FindFirstChild("Kit"))
		KitMod = ok and m or false
	end
	if KitMod and KitMod.puff then
		pcall(KitMod.puff, at, Color3.fromRGB(110, 96, 80), 2, 0.45)
	end
	crumble(at)
end

-- a vine's segments (false: no templates, or the cast's budget is spent; drawn as beams instead)
local function solidVine(self, v): boolean
	local length, last = 0, nil
	local p0, p1 = v.path(0), v.path(0.08)
	for i = 0, 12 do
		local p = v.path(i / 12)
		if last then
			length += (p - last).Magnitude
		end
		last = p
	end
	local n = math.clamp(math.ceil(length / SEG_LEN), 2, v.maxSegs or MAX_SEGS)
	self.parts = self.parts or 0
	n = math.min(n, CAST_PARTS - self.parts)
	if n < 2 or not ASSETS:FindFirstChild("VineSeg_A") then
		return false
	end
	-- (ground-born: the path starts heading up out of the ground; such a vine starts with the root flare)
	local rise = p1 - p0
	local rooted = v.rooted
	if rooted == nil then
		rooted = rise.Magnitude > 1e-3 and rise.Unit.Y > 0.55 and p0.Y <= v.path(1).Y
	end
	local thin = v.radius < 0.07
	local segs = table.create(n)
	local prev = nil
	for i = 1, n do
		local kind = if i == n then "Tip" elseif i == 1 then (if rooted then "Root" else "A") else pickMid(prev, thin)
		prev = kind
		local part = takeSeg(kind)
		if not part then
			for _, s in segs do
				putSeg(s.kind, s.part)
			end
			return false
		end
		part.Transparency = 1
		part.CastShadow = v.radius >= 0.12
		local sa = part:FindFirstChildOfClass("SurfaceAppearance")
		if sa then
			sa.Color = Vines.BARK
		end
		part.Parent = self.stems
		local tmpl = ASSETS:FindFirstChild("VineSeg_" .. kind)
		local base = if tmpl then tmpl.Size else part.Size
		segs[i] = { part = part, kind = kind, sa = sa, base = base, roll = ROLL * math.random(0, 4), off = OFFSET[kind], tr = 1, size = part.Size, tint = Vines.BARK }
	end
	self.parts += n
	v.segs, v.rooted, v.kind = segs, rooted, "solid"
	v.shownColor = nil
	-- the ember veins: a beam between each pair of joints, just proud of the bark (skipped on the thinnest)
	if v.wantsVeins and (v.radius >= 0.1 or v.thinVeins) then
		v.joints, v.veinBeams = table.create(n + 1), table.create(n)
		for k = 1, n + 1 do
			local a = Instance.new("Attachment")
			a.Parent = self.holder
			v.joints[k] = a
		end
		for k = 1, n do
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = v.joints[k], v.joints[k + 1]
			b.Texture = Vines.ART.veins
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength = v.radius * 16
			b.TextureSpeed = 0.35 + math.random() * 0.3
			b.FaceCamera = true
			b.Segments = 1
			b.LightInfluence = 0
			b.LightEmission = 1
			b.ZOffset = v.radius + 0.02
			b.Color = ColorSequence.new(Vines.EMBER)
			b.Transparency = NumberSequence.new(1)
			b.Parent = self.holder
			v.veinBeams[k] = b
		end
	end
	return true
end

local function releaseSegs(self, v)
	if v.segs then
		for _, s in v.segs do
			putSeg(s.kind, s.part)
		end
		if self then
			self.parts = math.max(0, (self.parts or 0) - #v.segs)
		end
		v.segs = nil
	end
	for _, list in { v.veinBeams or {}, v.joints or {} } do
		for _, inst in list do
			inst:Destroy()
		end
	end
	v.veinBeams, v.joints = nil, nil
end

-- the moves for the drawing garden's one BulkMoveTo
local movers: { BasePart } = {}
local moveTo: { CFrame } = {}

local function hideSolid(v)
	for _, s in v.segs do
		if s.tr ~= 1 then
			s.tr = 1
			s.part.Transparency = 1
		end
	end
	if v.veinBeams and v.veinsShown ~= 50 then
		v.veinsShown = 50
		for _, b in v.veinBeams do
			b.Transparency = NumberSequence.new(1)
		end
	end
end

local function drawSolid(v, g: number, fade: number, now: number)
	local segs = v.segs
	if not segs then
		return
	end
	if fade >= 1 then
		hideSolid(v)
		return
	end
	local lash, lashT = v.lash, v.lashT or 0
	local lashing = lash ~= nil and lashT < lash.T
	-- (nor while it holds: the same growth, fade and path, unmoved at root, middle and tip)
	local probe = v.path(0) + v.path(0.5) * 3 + v.path(1) * 7
	if not lashing and not v.sway and v.drawnAt == g and v.fadeAt == fade and v.probe == probe and v.color == v.shownColor then
		return
	end
	v.drawnAt, v.fadeAt, v.probe = g, fade, probe
	local n = #segs
	-- the joints, displaced by the lash's travelling wave or a held vine's sway
	local J = table.create(n + 1)
	for k = 0, n do
		J[k + 1] = v.path(k / n)
	end
	if lashing then
		local t = lashT
		local damp = 1 - t / lash.T
		for k = 1, n do
			local s = k / n
			local x = (s - lash.c * t) / lash.w
			J[k + 1] += lash.dir * (lash.A * s ^ 1.5 * math.exp(-x * x) * damp)
		end
	elseif v.sway then
		local across = (J[n + 1] - J[1]):Cross(Vector3.yAxis)
		across = if across.Magnitude > 1e-4 then across.Unit else Vector3.xAxis
		for k = 1, n - 1 do
			local s = k / n
			J[k + 1] += across * (0.08 * s * math.sin(2 * math.pi * (0.7 * now - s / 0.6)))
		end
	end
	-- growth: segment i starts at i*(1 - d)/(n - 2) of it and takes d, root first. Drawn back (growth fallen
	-- from its peak) it retracts instead: the front runs back, the segment straddling it shrinks from its base
	v.peak = math.max(v.peak or 0, g)
	local retract = g < v.peak - 1e-3
	local d = 0.45
	local mids = n - 1
	local front = g * mids -- (in segments, for a retract)
	local girthAll = if retract then 1 - 0.3 * (1 - g) else 1
	local wither = 0.55
	local tint = Color3.new(Vines.BARK.R * v.color.R, Vines.BARK.G * v.color.G, Vines.BARK.B * v.color.B)
	local right = nil
	local frontEnd, frontDir = J[1], nil
	for i = 1, n do
		local s = segs[i]
		local a, b = J[i], J[i + 1]
		local span = b - a
		local len = span.Magnitude
		local dir = if len > 1e-4 then span / len else (frontDir or Vector3.yAxis)
		local isTip = i == n
		local lenK, girth
		if isTip then
			lenK = if retract then math.clamp(front / 0.3, 0, 1) else outBack(g / d, 1.3)
			girth = if retract then girthAll else 0.35 + 0.65 * outCubic(g / d)
			-- (the tip rides the growing front)
			if g < 1 and frontDir then
				a, dir = frontEnd, frontDir
			end
		elseif retract then
			lenK = math.clamp(front - (i - 1), 0, 1)
			girth = girthAll
		else
			local u = if mids <= 1 then g / d else (g - (i - 1) * (1 - d) / (mids - 1)) / d
			u = math.clamp(u, 0, 1)
			lenK = outBack(u, 1.3)
			girth = 0.35 + 0.65 * outCubic(u)
			if u > 0 and i == 1 and v.rooted and not v.puffed then
				v.puffed = true
				rootPuff(a)
			end
		end
		-- wither, tip to root
		local w = 0
		if fade > 0 then
			w = math.clamp((fade - (n - i) / math.max(1, n - 1) * (1 - wither)) / wither, 0, 1)
			lenK *= 1 - inCubic(w)
			girth *= 1 - 0.25 * w
			if w > 0 then
				-- (drooping toward the ground)
				local axis = dir:Cross(-Vector3.yAxis)
				if axis.Magnitude > 1e-3 then
					dir = CFrame.fromAxisAngle(axis.Unit, math.rad(12) * w):VectorToWorldSpace(dir)
				end
			end
			if w >= 0.5 and not s.crumbled then
				s.crumbled = true
				if math.random() < 0.5 then
					crumble(a + dir * len * 0.5)
				end
			end
		end
		if not isTip and lenK > 0 then
			frontEnd, frontDir = a + dir * (len * math.min(lenK, 1)), dir
		end
		right = frame(right, dir)
		local tr = if lenK <= 0.002 or girth <= 0.002 then 1 else math.clamp((w - 0.7) / 0.3, 0, 1)
		if tr ~= s.tr then
			s.tr = tr
			s.part.Transparency = tr
		end
		if tr < 1 then
			local radius = v.radius * (1 - v.taper * ((i - 0.5) / n))
			local kXZ = math.max(radius, 0.02) / SEG_R * girth
			local segLen = math.max(len, if isTip then 0.5 else 0.05)
			local kY = segLen / SEG_LEN * 1.04 * lenK
			local size = s.base * Vector3.new(kXZ, kY, kXZ)
			if (size - s.size).Magnitude > 1e-3 then
				s.size = size
				s.part.Size = size
			end
			local mid = a + dir * (segLen * 1.04 * lenK / 2 - segLen * 0.02)
			local roll = s.roll
			if lashing then
				local x = ((i - 0.5) / n - lash.c * lashT) / lash.w
				roll += math.rad(18) * math.exp(-x * x) * (1 - lashT / lash.T)
			end
			table.insert(movers, s.part)
			table.insert(moveTo, CFrame.fromMatrix(mid, right, dir) * CFrame.Angles(0, roll, 0) * CFrame.new(-s.off * Vector3.new(kXZ, kY, kXZ)))
			-- colour: the vine's tint, going to dead bark as it withers
			local c = if w > 0 then tint:Lerp(DEAD, math.clamp(w / 0.6, 0, 1)) else tint
			if s.sa and c ~= s.tint then
				s.tint = c
				s.sa.Color = c
			end
		end
	end
	v.shownColor = v.color
	-- the veins: joints up to the front, the rest folded onto it
	local beams = v.veinBeams
	if beams then
		local key = math.floor((1 - 0.8 * (1 - fade) * v.glow) * 50 + 0.5)
		if key ~= v.veinsShown then
			v.veinsShown = key
			local seq = NumberSequence.new(key / 50)
			for _, bm in beams do
				bm.Transparency = seq
			end
		end
		local reached = if retract then front + 1 else g * n
		for k = 1, n + 1 do
			v.joints[k].WorldPosition = if k - 1 <= reached then J[k] else frontEnd
		end
		if v.veinGirth ~= girthAll then
			v.veinGirth = girthAll
			for k = 1, n do
				local r = v.radius * (1 - v.taper * ((k - 0.5) / n)) * 1.2 * girthAll
				beams[k].Width0, beams[k].Width1 = r, r
			end
		end
	end
end

----- Building, a few a frame -----
queue = {}
-- (a cast's segments come out of the pool or are cloned here, never more than this much of a frame on them;
-- the rest wait for the next)
local FRAME_BUDGET = 0.003
local function build(job)
	if job.warm then
		job.warm()
		return
	end
	local self, v, o = job.garden, job.v, job.o
	if self.dead or v.removed then
		return
	end
	local solid = false
	if Vines.solid then
		local ok, made = pcall(solidVine, self, v)
		solid = ok and made
		if not ok then
			warn("[Vines] solid stems unavailable, drawing beams: " .. tostring(made))
		end
	end
	if not solid and not self.dead and not v.removed then
		beamVine(self, v, o)
	end
end
RunService.Heartbeat:Connect(function()
	local began = os.clock()
	while queue[1] and os.clock() - began < FRAME_BUDGET do
		local job = table.remove(queue, 1)
		local ok, err = pcall(build, job)
		if not ok then
			warn("[Vines] build: " .. tostring(err))
		end
	end
end)

-- segments cloned into the pool a few a frame before anyone casts, so the first cast takes instead of cloning
local WARM = { A = 40, B = 24, C = 18, D = 14, Root = 12, Tip = 24 }
function Vines.prewarm()
	-- spark tips and gardens made a few a frame now, so the first casts take them instead of building
	task.spawn(function()
		local gardens = {}
		for i = 1, 32 do
			table.insert(spareTips, { newTip() })
			if i % 4 == 0 then
				table.insert(gardens, Vines.garden(nil :: any))
				task.wait()
			end
		end
		for _, g in gardens do
			g:destroy()
		end
	end)
	if not Vines.solid then
		return
	end
	for kind, count in WARM do
		for i = 1, count, 6 do
			table.insert(queue, { warm = function()
				local src = ASSETS:FindFirstChild("VineSeg_" .. kind)
				if not src then
					return
				end
				spareSegs[kind] = spareSegs[kind] or {}
				for _ = i, math.min(count, i + 5) do
					if #spareSegs[kind] < SPARE_SEGS then
						local p = src:Clone()
						p.Transparency = 1
						table.insert(spareSegs[kind], p)
					end
				end
			end })
		end
	end
end

----- The garden -----
function Garden:vine(path: (number) -> Vector3, nodes: number, radius: number, taper: number?, opts: { [string]: any }?)
	local o = opts or {}
	local v = { path = path, n = nodes, radius = radius, taper = taper or 0.75, growth = 0, fade = 0, glow = 1, color = Color3.new(1, 1, 1), shown = "", shownColor = nil }
	v.wantsVeins = o.glow ~= false
	v.thinVeins = o.thinVeins == true -- (veins even on a thin one: a tendril that must be seen)
	v.rooted = o.rooted -- (nil: guessed from the path)
	v.maxSegs = o.maxSegs -- (a cast of many long vines shares its 60 parts: fewer, longer segments each)
	local solid = Vines.solid and o.texture == nil
	if solid then
		-- built a few a frame (the queue above): until it's built a vine isn't drawn
		v.kind = "pending"
		table.insert(queue, { garden = self, v = v, o = o })
	else
		beamVine(self, v, o)
	end
	if o.sparks ~= false and v.wantsVeins then
		v.tip, v.tipSparks = sparks(self.holder)
	end
	table.insert(self.list, v)
	-- a thinner strand wound round it, grown and burning with it (beams only: a 2-stud segment chain can't follow
	-- a tight helix, and every strand would spend the cast's MeshPart budget)
	if o.twin and radius >= 0.06 and not solid then
		local length, last = 0, nil
		for i = 0, 10 do
			local p = path(i / 10)
			if last then
				length += (p - last).Magnitude
			end
			last = p
		end
		local turns = math.max(1.5, length / math.max(radius * 10, 0.5))
		local phase = math.random() * math.pi * 2
		local function around(t: number): Vector3
			local p = path(t)
			local ahead = path(math.min(1, t + 0.02)) - path(math.max(0, t - 0.02))
			local tan = if ahead.Magnitude > 1e-4 then ahead.Unit else Vector3.yAxis
			local side = tan:Cross(if math.abs(tan.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis).Unit
			local up = side:Cross(tan)
			local a = phase + t * turns * math.pi * 2
			return p + (side * math.cos(a) + up * math.sin(a)) * radius * 1.35 * (1 - 0.6 * t)
		end
		v.twin = self:vine(around, nodes, radius * 0.45, 0.6, { sparks = false, gnarled = false, texture = o.texture })
	end
	return v
end

-- the painted bark (Assets.VineBark, a SurfaceAppearance), if the game has one
local barkCache: Instance? = nil
function Vines.bark(): Instance?
	if barkCache and barkCache.Parent then
		return barkCache
	end
	local demo = game:GetService("ReplicatedStorage"):FindFirstChild("Demo")
	local assets = demo and demo:FindFirstChild("Assets")
	local found = assets and assets:FindFirstChild("VineBark", true)
	barkCache = if found and found:IsA("SurfaceAppearance") then found else nil
	return barkCache
end

local function drawVine(v, now: number)
	-- (its twin keeps step with it)
	local twin = v.twin
	if twin then
		twin.growth, twin.fade, twin.glow, twin.color = v.growth, v.fade, v.glow, v.color
	end
	if v.kind == "pending" then
		return
	end
	local g = v.growth
	local hidden = g <= 0.002 or v.fade >= 0.999
	if v.tip then
		-- sparks from the tip: thick while it grows, a few while it burns
		local growing = v.lastGrowth ~= nil and math.abs(g - v.lastGrowth) > 1e-4
		v.lastGrowth = g
		local rate = if hidden then 0 else (if growing then 45 else 5) * math.clamp(v.glow, 0, 1)
		if v.tipSparks.Rate ~= rate then
			v.tipSparks.Rate = rate
		end
		if rate > 0 then
			v.tip.WorldPosition = v.path(math.max(0, g - 0.02))
		end
	end
	local fade = if hidden then 1 else v.fade
	if hidden then
		v.drawnAt = nil
	end
	if v.kind == "solid" then
		drawSolid(v, g, fade, now)
	else
		drawBeams(v, g, fade)
	end
end

-- takes one vine out of the garden for good
function Garden:remove(v)
	local i = table.find(self.list, v)
	if i then
		table.remove(self.list, i)
	end
	v.removed = true
	releaseSegs(self, v)
	for _, list in { v.beams or {}, v.veins or {}, v.nodes or {} } do
		for _, inst in list do
			inst:Destroy()
		end
	end
	putTip(v)
	if v.twin then
		self:remove(v.twin)
	end
end

function Garden:draw()
	local now = os.clock()
	for _, v in self.list do
		drawVine(v, now)
	end
	if movers[1] then
		workspace:BulkMoveTo(movers, moveTo, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(movers)
		table.clear(moveTo)
	end
end

function Garden:destroy()
	for _, v in self.list do
		v.removed = true
		putTip(v)
		releaseSegs(self, v)
	end
	self.list = {}
	self.dead = true
	self.parts = 0
	if #spareGardens < SPARE_GARDENS then
		-- (what's left in them is beams and nodes; the segments went back to their pool)
		self.holder:ClearAllChildren()
		self.stems:ClearAllChildren()
		self.holder.Parent = nil
		self.stems.Parent = nil
		table.insert(spareGardens, { holder = self.holder, stems = self.stems })
	else
		self.holder:Destroy()
		self.stems:Destroy()
	end
end

return Vines
