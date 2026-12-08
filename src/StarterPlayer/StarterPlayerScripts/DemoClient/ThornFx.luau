--!nonstrict
-- ThornFx
-- How the vine powers look (Story Bible, Part 12.1: vines are buildable things, solid briars that shoot out
-- and draw back), on anyone's body, all in the one vine colour (Thorn.PALETTE). Every briar is a DemoClient.Vines stem; the solid pieces are Blender
-- meshes in ReplicatedStorage.Demo.Assets.Thorn (the vine kit, emb_assets/models/vines: Spike_Dart, Spike_Root,
-- RoseBloom, RoseBud, Briar, ThornguardWall, ThornCoil; and WhiteFlower, LeafWing, HookPoint). Their motion is
-- emb_assets/models/vines/motion_spec.md. The kit wears one bark (a SurfaceAppearance), so a tint goes on that.
-- Pass 8d: they hit like it. Each power's MIGHT (its Star, its blood, the caster's Star) sets how many vines,
-- how much of the ground is thrown up (Blender debris in Assets.Thorn.Debris, work/debris: rocks, clods,
-- broken thorn, the heaved Uplift ring), the cracks burnt into the ground and how hard the view shakes.
-- No petals: the Briar sheds embers and splintered thorn.
--   ThornFx.cast(character, id, from, dir, target, chain): the power, from the caster's hand.
--   ThornFx.land(character, id, what): where it took (a foe, a friend, a point), for those that wait to hear.
--   ThornFx.agile(character, kind, a): the plain jump's hop, the grapple's vine, Rootdash/Petalstep,
--     Rooted Drop, Ledge Snatch.
-- Every effect is a small object stepped each frame until it says it's done.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Thorn = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("Thorn"))
local LIGHT = require(ReplicatedStorage.Demo:WaitForChild("DemoConfig")).FX.light -- (P8b: the effect light limits)
local Kit = require(script.Parent.Kit)
local Vines = require(script.Parent.Vines)
local CameraRig = require(script.Parent.CameraRig)
local Debris = require(script.Parent.Debris)
require(script.Parent.SwordSfx) -- (registers SK_thornguard, the thorn powers' rise; polish 2)

local player = Players.LocalPlayer
local ThornFx = {}

local CRACK = "rbxassetid://79911399108107" -- (work/debris/paint_crack.py)
local ASSETS = ReplicatedStorage.Demo:WaitForChild("Assets"):WaitForChild("Thorn")
local NATURE = Thorn.NATURE
local PALETTE = Thorn.PALETTE

-- a Bloodmark worn (Rolls.MARKS; the Mark mirror) colours the vine, thorn and bloom. Looks only: the numbers stay the Nature's
local MARKS = require(ReplicatedStorage.Demo:WaitForChild("Rolls")).BY.mark
local function natureOf(character: Model)
	local owner = character and Players:GetPlayerFromCharacter(character)
	local nature = NATURE[Thorn.natureKey(character, owner)]
	local mark = owner and MARKS[owner:GetAttribute("Mark") or ""]
	if mark then
		local bark = Vines.BARK -- (Vines tints BARK x color)
		nature = table.clone(nature)
		nature.vine, nature.thorn, nature.bloom, nature.petal = mark.vine, mark.thorn, mark.glint, mark.flame
		nature.tint = Color3.new(mark.vine.R / bark.R, mark.vine.G / bark.G, mark.vine.B / bark.B)
	end
	return nature
end

-- the form the cast being drawn is in (Thorn.FORMS[star].look, pass 11d): every briar it grows and everything it
-- spawns, even a moment later, takes it (each effect keeps the look it was made under)
local look = nil
local FLOURISH: any = nil -- (the forms' bursts, below: the volley's thorns use them too)
local live = {}
local function add(fx)
	fx.t = 0
	fx.look = look
	table.insert(live, fx)
	return fx
end

local holderFolder = Instance.new("Folder")
holderFolder.Name = "ThornFx"
holderFolder.Parent = workspace

-- a garden of briars for one effect, its holder at `at`
local function garden(at: Vector3)
	local g = Vines.garden(holderFolder)
	g.holder.CFrame = CFrame.new(at)
	return g
end

local function briar(g, path, nodes: number, radius: number, nature, opts)
	local o = table.clone(opts or {})
	if look then
		-- (the form: thicker stems, bigger thorns, a second strand braided round, leaves on the young ones)
		radius *= look.thick or 1
		o.thornScale = look.thorns
		o.twin = o.twin or (look.twin == true and radius >= 0.2) -- (only the great stems: every strand is a mesh off the device's budget)
		o.leaves = o.leaves or look.leaves
	end
	local v = g:vine(path, nodes, radius, o.taper or 0.75, o)
	v.color = nature and nature.tint or Color3.new(1, 1, 1) -- (Vines tints BARK x color: white is the palette's bark)
	v.glow = 1
	return v
end

local function clone(name: string, cf: CFrame, scale: number?): MeshPart?
	local src = ASSETS:FindFirstChild(name)
	if not src then
		return nil
	end
	local m = src:Clone()
	if scale and scale ~= 1 then
		m.Size *= scale
	end
	m.CFrame = cf
	m.Parent = holderFolder
	return m
end

local outBack, outCubic, inCubic = Vines.outBack, Vines.outCubic, Vines.inCubic

-- the kit carries its colour in its SurfaceAppearance (MeshPart.Color is hidden under it)
local function tint(p: BasePart, c: Color3)
	local sa = p:FindFirstChildOfClass("SurfaceAppearance")
	if sa then
		sa.Color = c
	else
		p.Color = c
	end
end

-- a ThornCoil wound round `part` from its local y0 to y1 (a limb, the drawn blade): it spins in from -540 degrees
-- while it tightens from 1.6x, squeezes every 0.55 s if it strangles, and on release() loosens to 1.4x, turns
-- half round and fades. coil.step(t) each frame on the caller's clock; false once it's gone.
local COIL_SIZE = Vector3.new(2.633, 2.4, 2.495)
local function coilOn(part: BasePart, y0: number?, y1: number?, squeeze: boolean?)
	local p = clone("ThornCoil", part.CFrame, 1)
	if not p then
		return nil
	end
	p.Transparency = 1
	local a, b = y0 or part.Size.Y / 2, y1 or -part.Size.Y / 2
	local r = math.max(part.Size.X, part.Size.Z) / 2
	local k = (r + 0.1) / 1.1
	local spin0 = math.random() * math.pi * 2
	local c = { part = p }
	function c.release(t: number)
		c.relT = c.relT or t
	end
	function c.step(t: number): boolean
		if not part.Parent then
			return false
		end
		local u = t / 0.25
		local spin = math.rad(-540) * (1 - outCubic(u))
		local xz = 1.6 - 0.6 * outBack(u, 1.2)
		if squeeze and u > 1 then
			local ph = (t - 0.25) % 0.55
			if ph < 0.18 then
				xz *= 1 - 0.12 * math.sin(math.pi * ph / 0.18)
			end
		end
		local gone = 0
		if c.relT then
			gone = math.clamp((t - c.relT) / 0.3, 0, 1)
			xz += (1.4 - xz) * outCubic(gone)
			spin += math.pi * outCubic(gone)
		end
		p.Transparency = if t <= 0 then 1 else gone
		p.Size = Vector3.new(COIL_SIZE.X * k * xz, math.abs(a - b), COIL_SIZE.Z * k * xz)
		p.CFrame = part.CFrame * CFrame.new(0, (a + b) / 2, 0) * CFrame.Angles(0, spin0 + spin, 0)
		return gone < 1
	end
	return c
end

-- a briar knot (Assets.Thorn.Briar) grown from its base at `base` with outBack(1.3) over 0.2 s after `delay`,
-- held `hold`, then sunk away with inCubic over 0.6 s
local BRIAR_OFF = Vector3.new(0.011, 0.656, 0.014) -- (minus the import's PivotOffset: the base sits at its origin)
local function knot(base: Vector3, scale: number, delay: number, hold: number)
	local p = clone("Briar", CFrame.new(base), 1)
	if not p then
		return
	end
	p.Transparency = 1
	local full = ASSETS.Briar.Size * scale
	local turn = CFrame.Angles(0, math.random() * 6.28, 0)
	add({
		update = function(self)
			local t = self.t - delay
			if t < 0 then
				return true
			end
			local k = math.max(0.02, outBack(t / 0.2, 1.3) * (1 - inCubic((t - 0.2 - hold) / 0.6)))
			p.Transparency = 0
			p.Size = full * k
			p.CFrame = CFrame.new(base) * turn * CFrame.new(BRIAR_OFF * scale * k)
			return t < 0.8 + hold
		end,
		cleanup = function()
			p:Destroy()
		end,
	})
end

local function handOf(character: Model): Vector3?
	local arm = character:FindFirstChild("Right Arm")
	return arm and (arm.CFrame * CFrame.new(0, -1, 0)).Position
end
local function rootOf(model: Instance?): BasePart?
	if not model then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart") or (model:IsA("Model") and model.PrimaryPart) or nil
end

local function ease(t: number): number
	return 1 - (1 - math.clamp(t, 0, 1)) ^ 3
end

-- a vine that grows over `grow`, holds, and withers over `fade`; `step` (optional) runs each frame
local function stemFx(g, vines: { any }, grow: number, hold: number, fade: number, step: ((number, number) -> ())?)
	return add({
		update = function(self, dt)
			local t = self.t
			local growth = Vines.ease(t / grow)
			local f = math.clamp((t - grow - hold) / fade, 0, 1)
			for _, v in vines do
				v.growth = growth
				v.fade = f
			end
			if step then
				step(t, dt)
			end
			g:draw()
			return t < grow + hold + fade
		end,
		cleanup = function()
			g:destroy()
		end,
	})
end

-- a curved path from a to b, bowed sideways by `bow` (with a wobble), for one briar
local function arcPath(a: Vector3, b: Vector3, bow: Vector3)
	return function(s: number): Vector3
		local p = a:Lerp(b, s)
		return p + bow * math.sin(s * math.pi) + Vector3.new(0, math.sin(s * 9) * 0.08, 0)
	end
end

local function ground(at: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { holderFolder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(at + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position else at
end

----- Weight: the stronger the power, the harder it lands -----
-- might (0.7 .. 2.6): a power that wakes at a later Star, costs more blood, or comes from someone deeper in
-- the climb lands harder. ThornFx.cast sets it before drawing; each drawing takes its own copy.
local might = 1
local function mightOf(character: Model, def): number
	local p = Players:GetPlayerFromCharacter(character)
	local star = (p and p:GetAttribute("Star")) or character:GetAttribute("Star") or 0
	return math.clamp(0.75 + (def.star or 0) * 0.17 + star * 0.07 + (def.blood or 0) / 110, 0.7, 2.6)
end

local DEBRIS = ASSETS:FindFirstChild("Debris")
local BARE = { [Enum.Material.Air] = true, [Enum.Material.Water] = true, [Enum.Material.Glass] = true, [Enum.Material.Neon] = true, [Enum.Material.ForceField] = true }

-- the ground at `at`: where, its colour, what it's made of, which way is up
local function groundAt(at: Vector3): (Vector3, Color3, Enum.Material, Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { holderFolder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(at + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
	if not hit then
		return at, Color3.fromRGB(92, 84, 74), Enum.Material.Slate, Vector3.yAxis
	end
	local color = Color3.fromRGB(92, 84, 74)
	if hit.Instance:IsA("Terrain") then
		local ok, c = pcall(workspace.Terrain.GetMaterialColor, workspace.Terrain, hit.Material)
		if ok then
			color = c
		end
	elseif hit.Instance:IsA("BasePart") then
		color = hit.Instance.Color
	end
	return hit.Position, color, if BARE[hit.Material] then Enum.Material.Slate else hit.Material, hit.Normal
end

-- the ground thrown up: handed to Debris (pooled, hand-moved chunks: no physics clones).
-- opts: kinds, color, material, dir (thrown that way), spread, speed, size, here (from `at` itself, not the ground)
local ROCKS = { "RockA", "RockB", "RockC", "Clod", "ThornShard", "Splinter" }
local function chunks(at: Vector3, n: number, power: number, opts: { [string]: any }?)
	local o = opts or {}
	local base, color, material = at, o.color or Color3.fromRGB(92, 84, 74), Enum.Material.Slate
	if not o.here then
		base, color, material = groundAt(at)
	end
	local fast = 22 * math.sqrt(power) * (o.speed or 1)
	Debris.burst(base, {
		kinds = o.kinds or ROCKS,
		count = math.floor(n + 0.5),
		color = o.color or color,
		material = o.material or material,
		speed = { fast * 0.6, fast },
		size = { 0.4 * (o.size or 1), math.min(1.7, 0.7 + power * 0.3) * (o.size or 1) },
		dir = o.dir,
	})
end

-- where a briar bites: embers, and splinters of thorn snapping off it (the Briar's petals are gone)
local function embers(at: Vector3, n: number, nature, speed: number?)
	Kit.spark(at, nature.bloom, math.floor(n * 1.4), speed or 9, 0.22)
	Kit.spark(at, PALETTE.spark, math.floor(n * 0.6), (speed or 9) * 1.4, 0.12)
	chunks(at, math.max(1, n / 6), 0.6, { here = true, kinds = { "ThornShard" }, color = PALETTE.bark, material = Enum.Material.Wood, speed = 0.45, size = 0.7 })
end

-- the ground split where it was struck: dark cracks, the thorn's glow dying in them
local function crack(at: Vector3, size: number, nature, lasts: number?)
	local base, _, _, normal = groundAt(at)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = true, false, false, false, false, 1
	p.Size = Vector3.new(size, 0.05, size)
	p.CFrame = CFrame.lookAt(base + normal * 0.04, base + normal) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.Angles(0, math.random() * 6.28, 0)
	p.Parent = holderFolder
	local dark = Instance.new("Decal")
	dark.Texture, dark.Face, dark.Color3, dark.Transparency = CRACK, Enum.NormalId.Top, Color3.fromRGB(22, 16, 12), 0.08
	dark.Parent = p
	local glow = Instance.new("Decal")
	glow.Texture, glow.Face, glow.Color3, glow.Transparency = CRACK, Enum.NormalId.Top, PALETTE.vein, 0
	glow.ZIndex = 2
	glow.Parent = p
	local hold = lasts or 4
	add({
		update = function(self)
			glow.Transparency = math.clamp(self.t / 1.6, 0, 1)
			dark.Transparency = 0.08 + 0.92 * math.clamp((self.t - hold) / 1.2, 0, 1)
			return self.t < hold + 1.2
		end,
		cleanup = function()
			p:Destroy()
		end,
	})
end

-- the ground heaved up round a strike in broken slabs (Assets.Thorn.Debris.Uplift), settling back after `hold`
local function uplift(at: Vector3, scale: number, hold: number?)
	local src = DEBRIS and DEBRIS:FindFirstChild("Uplift")
	if not src then
		return
	end
	local base, color, material, normal = groundAt(at)
	local u = src:Clone()
	u.Size *= scale
	u.Color = color:Lerp(Color3.new(0, 0, 0), 0.2)
	u.Material = material
	u.Parent = holderFolder
	local up = CFrame.lookAt(base, base + normal) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.Angles(0, math.random() * 6.28, 0)
	local h = u.Size.Y
	local stay = hold or 2.6
	add({
		update = function(self)
			local rise = ease(self.t / 0.08)
			local sink = math.clamp((self.t - stay) / 0.9, 0, 1)
			u.CFrame = up * CFrame.new(0, -h * (1 - rise) - h * 1.1 * sink * sink, 0)
			return sink < 1
		end,
		cleanup = function()
			u:Destroy()
		end,
	})
end

-- the view shaken by what happened near you (nothing past 70 studs)
local function quake(at: Vector3, amount: number)
	local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not me then
		return
	end
	local k = math.clamp(1 - (me.Position - at).Magnitude / 70, 0, 1)
	if k > 0 then
		CameraRig.shake(amount * k)
		if amount > 0.35 then
			CameraRig.punch(math.min(1.4, amount * 0.6) * k)
		end
	end
end

-- run `fn` after `seconds` of the effects' own clock (so Studio's FxSlow slows the whole cast together)
local function later(seconds: number, fn: () -> ())
	add({
		update = function(self)
			if self.t < seconds then
				return true
			end
			local ok, err = pcall(fn)
			if not ok then
				warn("[ThornFx] " .. tostring(err))
			end
			return false
		end,
		cleanup = function() end,
	})
end

----- Conduits (pass 8g): the vine goes through you into the world -----
-- Prototype's lesson: a power is the body turned into the weapon. Every cast has a way out of the body (its
-- variant, Thorn.VARIANTS, chosen by the caster and told to every screen): the vine tears out of the torso and
-- runs wound round the leg, the arm or the drawn blade while the cast winds up, and at the release it goes on
-- into the world: into the ground (a kick, a palm, a point driven in), or off the fist, the point, the sole, the
-- shoulders. What goes into the ground runs under it to its mark (a furrow: the earth stitched open, split and
-- thrown up as it passes) and erupts there. The limb burns from inside while the vine is in it.
local how = nil -- (the way the cast being drawn took: ThornFx.cast sets it beside `might`)

local function at(part: BasePart, x: number, y: number, z: number): Vector3
	return (part.CFrame * CFrame.new(x, y, z)).Position
end

-- pieces strung end to end, each (u 0..1 -> a point, read live as the body moves) taking `w` of the vine
local function route(pieces)
	local total = 0
	for _, p in pieces do
		total += p.w
	end
	return function(s: number): Vector3
		local x = s * total
		for i, p in pieces do
			if x <= p.w or i == #pieces then
				return p.f(math.clamp(x / p.w, 0, 1))
			end
			x -= p.w
		end
		return pieces[#pieces].f(1)
	end
end

-- wound round a limb (or a blade) from its local y0 to y1, `turns` times, r off its axis
local function helix(part: BasePart, y0: number, y1: number, turns: number, r: number, phase: number)
	return function(u: number): Vector3
		local a = phase + u * turns * math.pi * 2
		return at(part, math.cos(a) * r, y0 + (y1 - y0) * u, math.sin(a) * r)
	end
end

-- the drawn blade, its grip and its point in the blade's own space (nil when sheathed or unarmed)
local function bladeOf(character: Model): (BasePart?, Vector3?, Vector3?)
	if character:GetAttribute("Sheathed") then
		return nil
	end
	local held = character:FindFirstChild("Weapon")
	local b = held and held:FindFirstChild("Blade")
	if not b or not b:IsA("BasePart") then
		return nil
	end
	local g = b:GetAttribute("Grip")
	local grip = if typeof(g) == "CFrame" then g.Position else Vector3.new(0, -b.Size.Y / 2 + 0.4, 0)
	return b, grip, Vector3.new(0, (if grip.Y <= 0 then 1 else -1) * b.Size.Y / 2, 0)
end

-- where a power leaves the body along `via` (read live, as the cast moves it)
local function originOf(character: Model, via: string?): () -> Vector3
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local leg = character:FindFirstChild("Right Leg") :: BasePart?
	local blade, _, tip = bladeOf(character)
	if via == "blade" and blade and tip then
		return function()
			return at(blade, tip.X, tip.Y, tip.Z)
		end
	elseif via == "kick" and leg then
		return function()
			return at(leg, 0, -1, -0.2)
		end
	elseif via == "back" and torso then
		return function()
			return at(torso, 0.75, 2.1, 0.8)
		end
	elseif via == "burst" and torso then
		return function()
			return torso.Position
		end
	end
	return function()
		return handOf(character) or (torso and torso.Position) or Vector3.zero
	end
end

-- the vine through the body along `via` (kick, palm, whip, blade; `side` -1 for the left limb), grown over `lead`
-- (the windup). At the release (h.release(), or on its own at `lead`) it goes on: with `dive` its point plunges
-- into the ground (h.ground is where it went in). It holds h.hold, then draws back up the limb into the body
-- (h.drop() draws it back now). Nil when the body hasn't the limb.
local function conduit(character: Model, via: string, lead: number, nature, m: number, dive: boolean, side: number?)
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local sx = side or 1
	local arm = character:FindFirstChild(if sx > 0 then "Right Arm" else "Left Arm") :: BasePart?
	local leg = character:FindFirstChild(if sx > 0 then "Right Leg" else "Left Leg") :: BasePart?
	if not torso then
		return nil
	end
	local blade, grip, point = nil, nil, nil
	if via == "blade" then
		blade, grip, point = bladeOf(character)
		if not blade then
			via = "palm"
		end
	end
	local h = { dive = 0, hold = 0.32 }
	local phase = math.random() * math.pi * 2
	-- (the last piece: a claw of vine off the end of the limb, then on into the ground once it dives)
	local endOf
	local function onward(u: number): Vector3
		local e, d = endOf()
		local near = e + d * 0.55
		return e:Lerp(if h.exitAt then near:Lerp(h.exitAt, h.dive) else near, u)
	end
	local function core(to: () -> Vector3)
		return { w = 0.14, f = function(u)
			return torso.Position:Lerp(to(), u)
		end }
	end
	-- (the vine runs down the limb's axis, hidden in it; the ThornCoil wound round the limb is what shows)
	local function down(part: BasePart, y0: number, y1: number)
		return function(u: number): Vector3
			return at(part, 0, y0 + (y1 - y0) * u, 0)
		end
	end
	local limb, pieces
	if via == "kick" and leg then
		limb = leg
		endOf = function()
			return at(leg, 0, -1.02, -0.15), -leg.CFrame.UpVector
		end
		pieces = {
			core(function()
				return at(torso, 0.5 * sx, -0.85, 0)
			end),
			{ w = 0.6, f = down(leg, 0.92, -0.9) },
			{ w = 0.26, f = onward },
		}
	elseif via == "blade" and arm and blade and grip and point then
		limb = arm
		endOf = function()
			local p = at(blade, point.X, point.Y, point.Z)
			return p, (p - at(blade, grip.X, grip.Y, grip.Z)).Unit
		end
		pieces = {
			core(function()
				return at(torso, 1 * sx, 0.75, 0)
			end),
			{ w = 0.36, f = down(arm, 0.95, -0.92) },
			-- (along the steel, hilt to point, under its own coil)
			{ w = 0.46, f = down(blade, grip.Y, point.Y) },
			{ w = 0.18, f = onward },
		}
	elseif arm then
		limb = arm
		endOf = function()
			return at(arm, 0, -1.05, 0), -arm.CFrame.UpVector
		end
		pieces = {
			core(function()
				return at(torso, 1 * sx, 0.75, 0)
			end),
			{ w = 0.6, f = down(arm, 0.95, -0.92) },
			{ w = 0.26, f = onward },
		}
	else
		return nil
	end
	local g = garden(torso.Position)
	local v = briar(g, route(pieces), if via == "blade" then 36 else 28, 0.105 * (0.9 + 0.12 * m), nature, { twin = true, taper = 0.5 })
	v.glow = 0.3
	local coils = { coilOn(limb) }
	if via == "blade" and blade and grip and point then
		table.insert(coils, coilOn(blade, grip.Y, point.Y))
	end
	-- (the limb burns from inside while the vine is in it)
	local light = Instance.new("PointLight")
	light.Color = nature.bloom
	light.Range = 7
	light.Brightness = 0
	light.Shadows = false
	light.Parent = limb
	-- (where it tears out of the body: embers and a spatter of dark sap, and the sound of it)
	Kit.spark(torso.Position, nature.bloom, 6, 4, 0.18)
	Kit.spark(torso.Position, Color3.fromRGB(70, 10, 14), 5, 3, 0.2)
	Kit.sound("SK_thornguard", torso, 0.22) -- (polish 2: was grind 9113807062, the "tombstone")
	local clock = 0
	function h.release()
		if h.relAt then
			return
		end
		h.relAt = clock
		if not dive then
			return
		end
		local e, d = endOf()
		local g0 = ground(e)
		if e.Y - g0.Y > 1.5 then
			-- (the limb isn't down yet on this screen, a breath behind the word: where the cast puts it)
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local ahead = if via == "kick" then Vector3.new(0.5 * sx, 0, -1.9) elseif via == "blade" then Vector3.new(0.9 * sx, 0, -1.8) else Vector3.new(1.0 * sx, 0, -1.7)
			if root then
				g0 = ground(root.CFrame:PointToWorldSpace(ahead))
			end
		end
		h.ground = g0
		h.exitAt = if via == "blade" and e.Y - g0.Y < 1.2 then e + d * 1.6 else g0 - Vector3.new(0, 1.3, 0)
		-- (it goes in: the ground broken round the sole, the hand, the point)
		chunks(g0, 2 + 2 * m, 0.55 * m, { speed = 0.7, size = 0.8 })
		crack(g0, 2.5 + m, nature, 2.5)
		embers(g0 + Vector3.new(0, 0.4, 0), 5 * m, nature, 7)
		Kit.puff(g0, Color3.fromRGB(110, 96, 80), 3, 0.7)
		if via == "blade" then
			Kit.spark(e, Color3.fromRGB(255, 222, 170), 10, 12, 0.12) -- (steel on stone)
		end
		Kit.sound("thornCrack", nil, 0.3, 0.85) -- (polish 2: was thud, a punch)
		quake(g0, 0.1 * m)
	end
	function h.drop()
		if h.relAt then
			h.hold = clock - h.relAt
		end
	end
	add({
		update = function(self)
			clock = self.t
			local grown = math.min(1, clock / math.max(lead, 0.06))
			if not h.relAt and clock >= lead then
				h.release()
			end
			local after = if h.relAt then clock - h.relAt else 0
			h.dive = math.clamp(after / 0.07, 0, 1)
			-- (then drawn back up the limb into the body)
			local back = if h.relAt then math.clamp((after - h.hold) / 0.3, 0, 1) else 0
			v.growth = Vines.ease(grown) * (1 - inCubic(back))
			for _, c in coils do
				if back > 0 then
					c.release(clock)
				end
				c.step(clock)
			end
			v.glow = 0.35 + 0.65 * grown
			light.Brightness = math.min(1.8, LIGHT.brightness) * grown * (1 - back)
			g.holder.CFrame = CFrame.new(torso.Position)
			g:draw()
			return back < 1 and character.Parent ~= nil
		end,
		cleanup = function()
			g:destroy()
			light:Destroy()
			for _, c in coils do
				c.part:Destroy()
			end
		end,
	})
	return h
end

-- the vine run under the ground from `a` to `b`: it stitches in and out of the earth, splitting it and throwing it
-- up along its line, a glow running ahead of it under the soil. Returns how long it takes to get there (0: too near)
local function furrow(a: Vector3, b: Vector3, nature, m: number, speed: number?): number
	local a0, b0 = ground(a), ground(b)
	local flat = (b0 - a0) * Vector3.new(1, 0, 1)
	local len = flat.Magnitude
	if len < 2 then
		return 0
	end
	local along = flat.Unit
	local side = along:Cross(Vector3.yAxis)
	local n = math.clamp(math.floor(len / 2.5), 3, 18)
	local floor = {}
	for i = 0, n do
		floor[i] = ground(a0:Lerp(b0, i / n))
	end
	local function onFloor(s: number): Vector3
		local x = math.clamp(s, 0, 1) * n
		local i = math.min(math.floor(x), n - 1)
		return floor[i]:Lerp(floor[i + 1], x - i)
	end
	local stitches = math.max(2, math.floor(len / 3))
	local wob = math.random() * 6
	local g = garden(a0)
	local v = briar(g, function(s)
		-- (stitched through the earth the whole way: humps breaking the surface, dipping under it between)
		return onFloor(s) + Vector3.new(0, math.abs(math.sin(s * math.pi * stitches)) * 0.6 - 0.16, 0) + side * math.sin(s * 5.1 + wob) * 0.35
	end, math.clamp(math.floor(len * 1.1), 12, 44), 0.13 * (0.85 + 0.15 * m), nature, { taper = 0.35, twin = m >= 1.5 })
	v.still = true
	local T = math.clamp(len / (speed or math.max(80, len / 0.2)), 0.08, 0.7)
	local glow = Instance.new("Part")
	glow.Anchored, glow.CanCollide, glow.CanQuery, glow.CanTouch, glow.Transparency = true, false, false, false, 1
	glow.Size = Vector3.new(0.2, 0.2, 0.2)
	glow.CFrame = CFrame.new(a0)
	glow.Parent = holderFolder
	local pl = Instance.new("PointLight")
	pl.Color = nature.bloom
	pl.Range = 10
	pl.Brightness = math.min(2.2, LIGHT.brightness)
	pl.Parent = glow
	local STEP = 2.4
	local broke = 0
	Kit.sound("SK_thornguard", nil, 0.32) -- (polish 2: was grind 9113807062, the "tombstone")
	add({
		update = function(self)
			local k = math.clamp(self.t / T, 0, 1)
			v.growth = k
			v.fade = math.clamp((self.t - T - 0.6) / 0.6, 0, 1)
			glow.CFrame = CFrame.new(onFloor(k) + Vector3.new(0, 0.5, 0))
			pl.Brightness = math.min(2.2, LIGHT.brightness) * (1 - math.clamp((self.t - T) / 0.4, 0, 1))
			-- (the ground breaking open over the head as it passes)
			local reached = math.floor(k * len / STEP)
			while broke < reached do
				broke += 1
				local here = onFloor(broke * STEP / len)
				chunks(here, 1 + 0.5 * m, 0.45 + 0.25 * m, { dir = along, speed = 0.75, size = 0.7 })
				if broke % 2 == 0 then
					crack(here, 2 + m, nature, 2.2)
				end
				if broke % 3 == 0 then
					Kit.puff(here, Color3.fromRGB(110, 96, 80), 2, 0.5)
				end
			end
			g:draw()
			return self.t < T + 1.25
		end,
		cleanup = function()
			g:destroy()
			glow:Destroy()
		end,
	})
	return T
end

-- a power that went into the ground through the body (h.ground; h.ground2 from the other hand) runs under it to
-- `to` and `go`es when it gets there; one that didn't comes up at once. Returns the wait.
local function arrive(h, to: Vector3, nature, m: number, go: () -> ()): number
	local T = 0
	if h and h.ground then
		T = furrow(h.ground, to, nature, m)
		if h.ground2 then
			T = math.max(T, furrow(h.ground2, to, nature, m * 0.75))
		end
	end
	if T > 0 then
		later(T, go)
	else
		go()
	end
	return T
end

-- spokes run out from where it went in to `count` points on a ring round `centre`; returns the longest wait (0 if
-- it didn't go in)
local function spokes(h, centre: Vector3, radius: number, count: number, nature, m: number): number
	if not (h and h.ground) then
		return 0
	end
	local T = 0
	local turn = math.random() * math.pi * 2
	for k = 1, count do
		local a = turn + k / count * math.pi * 2
		local from = if h.ground2 and k % 2 == 0 then h.ground2 else h.ground
		T = math.max(T, furrow(from, centre + Vector3.new(math.cos(a), 0, math.sin(a)) * radius, nature, m * 0.8))
	end
	return T
end

----- Offense -----
local CAST = {}

CAST.thornlash = function(character, def, from, dir, target, chain, nature)
	local root = rootOf(character)
	if not root then
		return
	end
	local via = how and how.via or "whip"
	local origin = originOf(character, via)
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local side = dir:Cross(Vector3.yAxis).Unit
	local swing = if (chain or 1) % 2 == 1 then 1 else -1
	local reach = def.reach * (if via == "blade" then 1 else 0.85)
	local g = garden(root.Position)
	local function arc(s: number): Vector3
		local here = root.Position + Vector3.new(0, 0.6, 0)
		local a = math.rad((-55 + 110 * s) * swing) * (if chain >= def.chain then 1.2 else 1)
		local out = (dir * math.cos(a) + side * math.sin(a)).Unit
		local r = 1.4 + (reach - 1.4) * math.min(1, s * 2.4)
		return here + out * r + Vector3.new(0, (0.6 - s) * (if chain >= def.chain then 3 else 1.6), 0)
	end
	local function path(s: number): Vector3
		if via == "back" and torso then
			-- (torn out between the shoulder blades, reared up over the shoulder, then the crack)
			if s < 0.2 then
				local u = s / 0.2
				return torso.Position:Lerp(origin(), u) + torso.CFrame.LookVector * -math.sin(u * math.pi) * 0.7
			end
			return origin():Lerp(arc(s), math.min(1, (s - 0.2) * 4))
		end
		return origin():Lerp(arc(s), math.min(1, s * 4))
	end
	local m = might
	local v = briar(g, path, if via == "back" then 24 else 20, (if chain >= def.chain then 0.16 else 0.11) * (0.85 + m * 0.15) * (if via == "back" then 1.35 else 1), nature, { twin = chain >= def.chain or m >= 1.4 or via == "back" })
	local vines = { v }
	-- (a mightier lash tears out with a second, thinner briar whipping a breath behind it)
	if m >= 1.15 then
		local lag = function(s: number): Vector3
			return path(math.max(0, s - 0.06)) + Vector3.new(0, -0.35, 0) + side * 0.25 * s
		end
		table.insert(vines, briar(g, lag, 16, 0.06, nature, { taper = 0.9, sparks = false }))
	end
	Kit.sound("swing", root, 0.45, 1.3 + (chain or 1) * 0.08)
	if chain >= def.chain then
		Kit.sound("swingHeavy", root, 0.35, 1.1)
	end
	if via == "back" and torso then
		embers(at(torso, 0, 0.5, 0.6), 6, nature, 6) -- (where it tore out)
	end
	-- the whip: a wave run root to tip along the vine (Vines' v.lash), the crack when it reaches the tip
	local heavy = chain >= def.chain or via == "back"
	local wave = if heavy then { A = 0.9 * reach / 14, c = 1 / 0.26, w = 0.24, T = 0.45 } else { A = 0.55 * reach / 14, c = 1 / 0.2, w = 0.18, T = 0.35 }
	wave.dir = side * swing
	for _, vv in vines do
		vv.lash = wave
	end
	stemFx(g, vines, 0.09, 1 / wave.c - 0.09, 0.26, function(t)
		g.holder.CFrame = CFrame.new(root.Position)
		for _, vv in vines do
			vv.lashT = t
		end
		if wave.c * t >= 1 and not v.cracked then
			v.cracked = true
			local tip = path(1)
			embers(tip, (if chain >= def.chain then 14 else 6) * m, nature, 9)
			Kit.sound("thornCrack", nil, 0.3, 1.25)
			chunks(tip, 2, 0.4, { here = true, kinds = { "Splinter", "ThornShard" }, color = PALETTE.bark, material = Enum.Material.Wood, speed = 0.5, size = 0.6 })
			if chain >= def.chain then
				-- (the third crack bites the ground at its tip)
				local g0 = ground(tip)
				if (g0 - tip).Magnitude < 4 then
					chunks(g0, 3 + 3 * m, 0.6 * m, { dir = dir })
					crack(g0, 3 + 2 * m, nature, 2.5)
				end
				quake(tip, 0.16 * m)
			else
				quake(tip, 0.05 * m)
			end
		end
	end)
end

CAST.rosewindcut = function(character, def, from, dir, target, chain, nature)
	local root = rootOf(character)
	if not root then
		return
	end
	local side = dir:Cross(Vector3.yAxis).Unit
	local g = garden(root.Position)
	local vines = {}
	local m = might
	local via = how and how.via or "palm"
	local origin = originOf(character, via)
	-- (off the sweeping leg it shears shin-high and flat; off the blade, chest-high; off the hand, between)
	local low = via == "kick"
	local lift = if low then -2.3 elseif via == "blade" then 0.3 else 0
	local rise = if low then 0.35 else 1.0
	local layers = 4 + math.floor(m * 1.5)
	for k = 0, layers do
		local r = def.reach * (0.55 + k * 0.5 / layers)
		local h = 0.4 + k * rise / layers + lift
		local start = math.rad(-def.arc / 2)
		local first = root.Position + (dir * math.cos(start) + side * math.sin(start)) * r + Vector3.new(0, h, 0)
		-- (every layer leaves the limb: a fan of briars off the hand, the point or the shin, swept round)
		local back = chain == -1
		if back then
			first = root.Position + (dir * math.cos(-start) + side * math.sin(-start)) * r + Vector3.new(0, h, 0)
		end
		local path = function(s: number): Vector3
			if s < 0.12 then
				return origin():Lerp(first, s / 0.12)
			end
			local u = (s - 0.12) / 0.88
			if back then
				u = 1 - u
			end
			local a = math.rad(-def.arc / 2 + def.arc * u)
			return root.Position + (dir * math.cos(a) + side * math.sin(a)) * r + Vector3.new(0, h - u * (if low then 0.2 else 0.8), 0)
		end
		table.insert(vines, briar(g, path, 20, 0.07, nature, { taper = 0.9, sparks = false, maxSegs = math.max(2, math.floor(56 / (layers + 1))) }))
	end
	Kit.sound("swingHeavy", root, 0.5, 1.25)
	if low then
		Kit.sound("SK_thornguard", nil, 0.3) -- (polish 2: was grind 9113807062, the "tombstone")
	end
	-- (the crescent shears along the ground: a furrow of thrown earth and cracks under its arc)
	for k = 0, 6 do
		local a = math.rad(-def.arc / 2 + def.arc * k / 6)
		local at = root.Position + (dir * math.cos(a) + side * math.sin(a)) * def.reach * 0.75
		embers(at + Vector3.new(0, 1, 0), 3 * m, nature, 11)
		chunks(at, (1 + m) * (if low then 1.8 else 1), 0.7 * m, { dir = (dir * math.cos(a) + side * math.sin(a)) })
		if k % 3 == 0 or (low and k % 2 == 0) then
			crack(at, 3 + m * 1.5, nature, 2.5)
		end
	end
	quake(root.Position, 0.18 * m)
	stemFx(g, vines, 0.12, 0.05, 0.3)
end

CAST.briarvolley = function(character, def, from, dir, target, chain, nature)
	local root = rootOf(character)
	if not root then
		return
	end
	Kit.sound("swing", root, 0.4, 1.7)
	local m = might
	local via = how and how.via or "palm"
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local aimFrom = from
	-- the thorns leave from the hand, or (back) off the tips of briars torn out of the back and reared over the
	-- shoulders like a mane of spines
	local starts = {}
	if via == "back" and torso then
		local g = garden(torso.Position)
		local mane = {}
		for k = 1, def.count do
			local f = if def.count > 1 then (k - (def.count + 1) / 2) / ((def.count - 1) / 2) else 0
			local tip = Vector3.new(f * 2.1, 2.7 - math.abs(f) * 0.9, -0.5)
			starts[k] = at(torso, tip.X, tip.Y, tip.Z)
			table.insert(mane, briar(g, function(s)
				local a = at(torso, f * 0.45, 0.3, 0.5)
				local b = at(torso, f * 1.3, 2.4 - math.abs(f) * 0.5, 1.3)
				local c = at(torso, tip.X, tip.Y, tip.Z)
				return a:Lerp(b, s):Lerp(b:Lerp(c, s), s)
			end, 12, 0.1, nature, { sparks = false }))
		end
		embers(at(torso, 0, 0.4, 0.6), 10, nature, 7)
		Kit.sound("SK_thornguard", torso, 0.3) -- (polish 2: was grind 9113807062, the "tombstone")
		stemFx(g, mane, 0.08, 0.3, 0.3, function()
			g.holder.CFrame = CFrame.new(torso.Position)
		end)
	else
		local hand = originOf(character, via)()
		for k = 1, def.count do
			starts[k] = hand
		end
		embers(hand, 6, nature, 7)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, holderFolder }
	for k = 1, def.count do
		local a = math.rad((k - (def.count + 1) / 2) * def.spread / (def.count - 1))
		local from = starts[k] or aimFrom
		local d = (aimFrom + (CFrame.fromAxisAngle(Vector3.yAxis, a) * dir).Unit * def.range - from).Unit
		local hit = workspace:Raycast(from, d * def.range, params)
		local len = if hit then hit.Distance else def.range
		-- (Spike_Dart: its length runs up +Y from its base; laid along `d`, its point leading, rolling 540 deg/s)
		local function dartAt(head: Vector3, roll: number): CFrame
			return CFrame.lookAt(head, head + d) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.Angles(0, roll, 0) * CFrame.new(0, -0.8, 0)
		end
		local spike = clone("Spike_Dart", dartAt(from, 0), 1)
		if spike then
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0, 0.6, 0)
			a0.Parent = spike
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(0, -0.6, 0)
			a1.Parent = spike
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Color = ColorSequence.new(PALETTE.spark, PALETTE.vein)
			trail.Transparency = NumberSequence.new(0.3, 1)
			trail.Lifetime = 0.18
			trail.LightEmission = 0.5
			trail.FaceCamera = true
			trail.Parent = spike
			add({
				update = function(self)
					if self.stuck then
						-- (it sticks where it struck for 0.4 s, then drops out and fades)
						local k = math.clamp((self.t - self.stuck - 0.4) / 0.3, 0, 1)
						spike.CFrame = CFrame.new(0, -1.2 * k * k, 0) * self.at * CFrame.Angles(k * math.pi / 2, 0, 0)
						spike.Transparency = k
						return k < 1
					end
					local along = math.min(len, self.t * def.speed)
					spike.CFrame = dartAt(from + d * along, self.t * math.rad(540))
					if along >= len then
						self.stuck, self.at = self.t, spike.CFrame
						trail.Enabled = false
						Kit.spark(from + d * along, PALETTE.spark, 6, 10, 0.25)
						if self.look and self.look.roseEnds and FLOURISH then
							FLOURISH.roses(from + d * along, nature, 0.55)
						end
						if hit then
							-- (a thorn that strikes stone or earth chips it)
							chunks(hit.Position, 1 + m * 0.6, 0.35, { here = true, color = if hit.Instance:IsA("BasePart") then hit.Instance.Color else nil, speed = 0.5, size = 0.6 })
						end
						return true
					end
					return true
				end,
				cleanup = function()
					spike:Destroy()
				end,
			})
		end
	end
end

-- a root spike bursting up out of the ground and sinking again
local function rootBurst(at: Vector3, scale: number, delay: number, hold: number, nature, tilt: Vector3?)
	local base = ground(at)
	local spike = clone("Spike_Root", CFrame.new(base - Vector3.new(0, 8 * scale, 0)), scale)
	if not spike then
		return
	end
	spike.Transparency = 1
	local off = Vector3.new(-0.004, 3.647, -0.006) * scale -- (its base sits at its origin)
	local up = CFrame.new(base) * CFrame.Angles(tilt and tilt.X or (math.random() - 0.5) * 0.35, math.random() * 6.28, tilt and tilt.Z or (math.random() - 0.5) * 0.35)
	local h = spike.Size.Y
	add({
		update = function(self)
			local t = self.t - delay
			if t < 0 then
				return true
			end
			if not self.burst then
				self.burst = true
				spike.Transparency = 0
				Kit.puff(base, Color3.fromRGB(110, 96, 80), 3, 0.6 * scale)
				Kit.sound("thud", nil, 0.25 * scale, 0.8)
				-- (the earth it tears through goes up with it)
				chunks(base, 1 + scale * 4, scale * 1.4)
			end
			-- (up from a full length under the ground with outBack(2.2) over 0.12 s; down again with inCubic over 0.4 s)
			local y = -h * (1 - outBack(t / 0.12, 2.2)) - h * inCubic((t - 0.12 - hold) / 0.4)
			spike.CFrame = up * CFrame.new(0, y, 0) * CFrame.new(off)
			return t < 0.12 + hold + 0.4
		end,
		cleanup = function()
			spike:Destroy()
		end,
	})
end

CAST.spearroot = function(character, def, from, dir, target, chain, nature)
	local m, h = might, how
	-- (gone into the ground through the body, it runs under it to the mark and comes up when it gets there)
	local wait = if h and h.ground then 0 else 0.22
	arrive(h, target, nature, m, function()
		rootBurst(target, 0.75 + 0.2 * m, wait, 0.6, nature, Vector3.new(0, 0, 0))
		-- (lesser roots come up round the great one, the mightier the more)
		for k = 1, 1 + math.floor(m * 1.6) do
			local a = math.random() * math.pi * 2
			local near = target + Vector3.new(math.cos(a), 0, math.sin(a)) * (2 + math.random() * 2.5)
			rootBurst(near, 0.3 + math.random() * 0.15, wait + 0.04 + k * 0.03, 0.4, nature, Vector3.new(math.sin(a) * 0.5, 0, -math.cos(a) * 0.5))
		end
		local g = garden(target)
		local vines = {}
		local n = 4 + math.floor(m * 2)
		for k = 1, n do
			local a = k / n * math.pi * 2
			local out = Vector3.new(math.cos(a), 0, math.sin(a)) * (3 + m)
			table.insert(vines, briar(g, arcPath(ground(target), ground(target + out), Vector3.new(0, 2.4, 0)), 12, 0.1, nature))
		end
		later(wait, function()
			uplift(target, 0.55 + 0.2 * m, 1.6)
			crack(target, 6 + 3 * m, nature)
			chunks(target, 5 * m, 1.1 * m)
			quake(target, 0.22 * m)
		end)
		stemFx(g, vines, 0.32, 0.5, 0.5)
	end)
end

CAST.bramblesnare = function(character, def, from, dir, target, chain, nature)
	local base = ground(target)
	local m, h = might, how
	arrive(h, base, nature, m, function()
		local g = garden(base)
		local vines = {}
		-- (fewer, solid briars now: each is a chain of segments, and a cast keeps to 60 parts)
		local n = 5 + math.floor(m * 1.5)
		knot(base, 1 + 0.15 * m, 0.05, def.hold + 0.35)
		for k = 1, n do
			local a = k / n * math.pi * 2
			local p0 = ground(base + Vector3.new(math.cos(a), 0, math.sin(a)) * def.radius * 0.9)
			local p1 = ground(base + Vector3.new(math.cos(a + 2.4), 0, math.sin(a + 2.4)) * def.radius * 0.5)
			table.insert(vines, briar(g, arcPath(p0, p1, Vector3.new(0, 5.5, 0)), 16, 0.13, nature, { twin = k % 2 == 0, maxSegs = math.floor(58 / n) }))
			if k % 2 == 0 then
				chunks(p0, 1 + m, 0.7 * m)
			end
		end
		crack(base, def.radius * 1.7, nature, def.hold + 1)
		quake(base, 0.2 * m)
		Kit.sound("SK_thornguard", nil, 0.35) -- (polish 2: was grind 9113807062, the "tombstone")
		stemFx(g, vines, 0.4, def.hold, 0.7)
	end)
end

CAST.barbedcoil = function(character, def, from, dir, target, chain, nature)
	local root = rootOf(character)
	if not root then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, holderFolder }
	local hit = workspace:Raycast(from, dir * def.range, params)
	local tip = if hit then hit.Position else from + dir * def.range
	local g = garden(from)
	local via = how and how.via or "whip"
	local origin = originOf(character, via)
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local v = briar(g, function(s)
		if via == "back" and torso then
			-- (out of the back and over the shoulder, then flung at it)
			if s < 0.15 then
				return torso.Position:Lerp(origin(), s / 0.15)
			end
			s = (s - 0.15) / 0.85
		end
		return origin():Lerp(tip, s) + dir:Cross(Vector3.yAxis) * math.sin(s * math.pi * 3) * 0.3
	end, 22, if via == "back" then 0.13 else 0.1, nature, { taper = 0.5, twin = via == "back" })
	Kit.sound("swing", root, 0.4, 1.0)
	if hit and not (hit.Instance.Parent and hit.Instance.Parent:FindFirstChildOfClass("Humanoid")) then
		-- (it bit the wall instead: stone chips off where the hook went in)
		task.delay(0.14, function()
			chunks(tip, 2 + might, 0.45, { here = true, color = if hit.Instance:IsA("BasePart") then hit.Instance.Color else nil, speed = 0.45, size = 0.6 })
			embers(tip, 6, nature, 7)
		end)
	end
	add({
		update = function(self)
			local t = self.t
			-- (drawn back: the front runs home with inCubic over 0.3 s)
			local k = math.clamp((t - 0.3) / 0.3, 0, 1)
			v.growth = if t < 0.14 then Vines.ease(t / 0.14) else 1 - inCubic(k)
			g:draw()
			return t < 0.62
		end,
		cleanup = function()
			g:destroy()
		end,
	})
end

CAST.rootquake = function(character, def, from, dir, target, chain, nature)
	local root = rootOf(character)
	if not root then
		return
	end
	Kit.sound("boom", nil, 0.3, 1.4)
	local m, h = might, how
	local n = 12 + math.floor(m * 6)
	local side = dir:Cross(Vector3.yAxis)
	-- (gone in through the body, the quake starts where it went in and a briar runs ahead of it under the ground)
	local start = root.Position
	local first = 0.4
	if h and h.ground then
		start = if h.ground2 then h.ground:Lerp(h.ground2, 0.5) else h.ground
		first = 0.06
		furrow(start, start + dir * def.length, nature, m, def.length / 0.56)
	end
	quake(start, 0.3 * m)
	uplift(start + dir * 2.5, 0.5 + 0.15 * m, 1.8)
	for k = 1, n do
		local at = start + dir * (k * def.length / n) + side * (math.random() - 0.5) * def.width * 0.6
		local delay = first + k * 0.045 * 12 / n
		rootBurst(at, (0.45 + math.random() * 0.25) * (0.85 + m * 0.15), delay, 0.45, nature)
		-- (the quake runs out along the line: the ground splits and heaves as it goes, the shake rolling with it)
		if k % 4 == 0 then
			task.delay(delay, function()
				uplift(at, 0.4 + 0.12 * m, 1.4)
				crack(at, 4 + 2 * m, nature, 3)
				quake(at, 0.14 * m)
			end)
		end
	end
end

CAST.stranglerbind = function(character, def, from, dir, target, chain, nature)
	-- (the vine reaches out, off the fist or out of the back; ThornFx.land wraps whoever it took)
	local g = garden(from)
	local via = how and how.via or "whip"
	local origin = originOf(character, via)
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local v = briar(g, function(s)
		if via == "back" and torso then
			if s < 0.15 then
				return torso.Position:Lerp(origin(), s / 0.15)
			end
			s = (s - 0.15) / 0.85
		end
		return origin():Lerp(target + Vector3.new(0, 2, 0), s) + Vector3.new(0, math.sin(s * math.pi) * 1.2, 0)
	end, 18, if via == "back" then 0.12 else 0.09, nature, { twin = via == "back" })
	stemFx(g, { v }, 0.22, 0.05, 0.3)
end

local mines = {} -- caster -> the bud waiting to bloom
CAST.rosemine = function(character, def, from, dir, target, chain, nature)
	local base = ground(target)
	local bud = clone("RoseBud", CFrame.new(base), 1.2)
	if not bud then
		return
	end
	tint(bud, nature.bloom)
	local budSize = bud.Size
	local light = Instance.new("PointLight")
	light.Color = nature.bloom
	light.Range = 6
	light.Brightness = 0.6
	light.Parent = bud
	local entry = { bud = bud, at = base, nature = nature, done = false }
	mines[character] = mines[character] or {}
	table.insert(mines[character], entry)
	-- (sown through the body: it runs under the ground to the spot, and the bud only shows when it gets there)
	if how and how.ground then
		bud.Transparency, light.Enabled = 1, false
		entry.hidden = true
		arrive(how, base, nature, might * 0.7, function()
			bud.Transparency, light.Enabled = 0, true
			entry.hidden = false
			embers(base + Vector3.new(0, 0.5, 0), 6, nature, 5)
			chunks(base, 3, 0.6, { speed = 0.6, size = 0.7 })
		end)
	end
	add({
		update = function(self)
			if entry.done then
				return false
			end
			light.Brightness = 0.4 + 0.4 * math.sin(self.t * 4)
			-- (it pops up with outBack(2.0) over 0.15 s, then breathes)
			if entry.hidden then
				return true
			end
			self.shownAt = self.shownAt or self.t
			local u = self.t - self.shownAt
			local k = math.max(0.02, outBack(u / 0.15, 2.0)) * (1 + 0.04 * math.sin(2 * math.pi * 1.3 * u))
			bud.Size = budSize * k
			bud.CFrame = CFrame.new(base) * CFrame.Angles(0, self.t * 0.6, 0) * CFrame.new(Vector3.new(0.043, 0.35, 0) * (bud.Size.Y / 0.7))
			return self.t < def.lasts + 1
		end,
		cleanup = function()
			bud:Destroy()
		end,
	})
end

CAST.thornnova = function(character, def, from, dir, target, chain, nature)
	local root = rootOf(character)
	if not root then
		return
	end
	local base = ground(root.Position)
	local g = garden(base)
	local vines = {}
	local m, h = might, how
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local fists = h and h.ground ~= nil
	-- burst: the briars explode out of the whole body, rear and dive into the ground all round; fists: both
	-- driven into the ground, the briars run out under it from the hands and the ring comes up where they arrive
	local wait = if fists then spokes(h, base, def.radius * 0.8, 8, nature, m) else 0
	if not fists then
		local n = 16 + math.floor(m * 4) -- (each briar is an EditableMesh: the device's budget for them is the ceiling)
		for k = 1, n do
			local a = k / n * math.pi * 2
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local lift = 2 + (k % 3) * 0.8
			local rear = 0.3 + (k % 3) * 0.45
			table.insert(vines, briar(g, function(s)
				local core = if torso then torso.Position else base + Vector3.new(0, 3, 0)
				local p1 = core + out * 1.8 + Vector3.new(0, rear, 0)
				if s < 0.18 then
					return core:Lerp(p1, s / 0.18)
				end
				local u = (s - 0.18) / 0.82
				return p1:Lerp(base + out * (1.8 + u * def.radius), u) + Vector3.new(0, math.sin(u * math.pi) * lift, 0)
			end, 16, 0.16, nature, { twin = k % 5 == 0 }))
		end
		if torso then
			embers(torso.Position, 18, nature, 9) -- (torn out of the body all at once)
			Kit.spark(torso.Position, Color3.fromRGB(70, 10, 14), 12, 6, 0.22)
		end
	end
	local bursts = 10 + math.floor(m * 6)
	for k = 1, bursts do
		local a = k / bursts * math.pi * 2
		rootBurst(base + Vector3.new(math.cos(a), 0, math.sin(a)) * def.radius * (0.45 + (k % 2) * 0.3), 0.5 + 0.1 * m, wait * (0.55 + (k % 2) * 0.45) + 0.1 + (k % 2) * 0.12, 0.5, nature)
	end
	-- (the ground under you breaks open: a ring heaved up, the field split, everything thrown)
	uplift(base, 1 + 0.35 * m, 3)
	crack(base, def.radius * 1.9, nature, 5)
	chunks(base, 14 * m, 1.6 * m, { spread = 3 })
	embers(base + Vector3.new(0, 2, 0), 30, nature, 20)
	quake(base, 0.8 * m)
	Kit.sound("boom", nil, 0.45, 0.9)
	Kit.sound("boom", nil, 0.3, 0.6)
	stemFx(g, vines, 0.25, 0.5, 0.8)
end

CAST.thornstorm = function(character, def, from, dir, target, chain, nature)
	local root = rootOf(character)
	if not root then
		return
	end
	local g = garden(root.Position)
	local vines = {}
	local T = def.pulses * def.every
	local spin = 0
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local floor = ground(root.Position)
	for k = 1, 6 do
		local phase = k / 6 * math.pi * 2
		-- (the storm's briars come out of the body and are wrung round it, climbing)
		table.insert(vines, briar(g, function(s)
			local r = rootOf(character)
			local c = if r then r.Position else root.Position
			local a = phase + spin + s * 5
			local rad = 2 + s * def.radius * 0.8
			local p = Vector3.new(c.X, floor.Y, c.Z) + Vector3.new(math.cos(a) * rad, s * 15, math.sin(a) * rad)
			if torso and s < 0.1 then
				return torso.Position:Lerp(p, s / 0.1)
			end
			return p
		end, 24, 0.14, nature, { twin = k % 2 == 0 }))
	end
	Kit.sound("wind", root, 0.6, 1.3)
	if torso then
		embers(torso.Position, 14, nature, 8)
	end
	stemFx(g, vines, 0.5, T - 0.5, 0.8, function(t, dt)
		spin += dt * 4.5
		local r = rootOf(character)
		if r then
			floor = ground(r.Position) -- (once a frame, not for every node of every briar)
			g.holder.CFrame = CFrame.new(r.Position)
			if math.random() < dt * 8 then
				embers(r.Position + Vector3.new((math.random() - 0.5) * 10, math.random() * 10, (math.random() - 0.5) * 10), 3, nature, 14)
			end
			-- (it tears the ground up as it turns: earth and stone sucked up into the storm, the view trembling)
			if math.random() < dt * 5 then
				local a = math.random() * math.pi * 2
				chunks(r.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * def.radius * 0.6, 2, 1.4, { dir = Vector3.new(-math.sin(a), 0.4, math.cos(a)) })
			end
			if math.random() < dt * 3 then
				quake(r.Position, 0.08)
			end
		end
	end)
end

----- Support -----
CAST.mend = function(character, def, from, dir, target, chain, nature)
	Kit.sound("cloth", nil, 0.3, 0.9)
end

-- a ThornCoil round each limb (the legs, or the torso and arms), held `seconds`; `squeeze` strangles
local function wrap(model: Model, nature, seconds: number, legs: boolean?, squeeze: boolean?)
	local coils = {}
	for i, name in (if legs then { "Left Leg", "Right Leg" } else { "Torso", "Left Arm", "Right Arm" }) do
		local limb = model:FindFirstChild(name)
		local c = limb and limb:IsA("BasePart") and coilOn(limb, nil, nil, squeeze)
		if c then
			c.delay = (i - 1) * 0.04
			table.insert(coils, c)
		end
	end
	if #coils == 0 then
		return
	end
	add({
		update = function(self)
			local alive = false
			for _, c in coils do
				local t = self.t - c.delay
				if t >= 0.25 + seconds then
					c.release(t)
				end
				if c.step(t) then
					alive = true
				end
			end
			return alive
		end,
		cleanup = function()
			for _, c in coils do
				c.part:Destroy()
			end
		end,
	})
end

CAST.bloom = function(character, def, from, dir, target, chain, nature)
	local root = rootOf(character)
	if not root then
		return
	end
	local base = ground(root.Position)
	local light = Instance.new("Part")
	light.Anchored, light.CanCollide, light.CanQuery, light.Transparency = true, false, false, 1
	light.CFrame = CFrame.new(base + Vector3.new(0, 3, 0))
	light.Parent = holderFolder
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 236, 214)
	pl.Range = math.min(def.radius * 1.6, LIGHT.range)
	pl.Brightness = 0
	pl.Parent = light
	local flowers = {}
	-- (sown through the body: it runs out under the ground first, and they open behind it)
	local wait = spokes(how, base, def.radius * 0.7, 3, nature, 0.7)
	for k = 1, 26 do
		local a, rr = math.random() * math.pi * 2, math.sqrt(math.random()) * def.radius
		local at = ground(base + Vector3.new(math.cos(a) * rr, 0, math.sin(a) * rr))
		local f = clone("WhiteFlower", CFrame.new(at) * CFrame.Angles(0, math.random() * 6.28, 0), 0.01)
		if f then
			f.Color = Color3.fromRGB(240, 236, 228)
			table.insert(flowers, { part = f, at = at, delay = wait * rr / def.radius + rr / def.radius * 0.5, size = ASSETS.WhiteFlower.Size * (1.1 + math.random() * 0.9), spin = math.random() * 6.28 })
		end
	end
	Kit.spark(base + Vector3.new(0, 1, 0), Color3.fromRGB(240, 236, 214), 18, 3, 0.14)
	Kit.sound("flame", nil, 0.2, 1.8)
	add({
		update = function(self)
			local t = self.t
			local close = math.clamp((t - def.lasts) / 0.6, 0, 1)
			pl.Brightness = 1.2 * math.min(1, t / 0.5) * (1 - close)
			for _, f in flowers do
				local k = ease((t - f.delay) / 0.4) * (1 - close)
				f.part.Size = f.size * math.max(0.01, k)
				f.part.CFrame = CFrame.new(f.at + Vector3.new(0, f.part.Size.Y * 0.5, 0)) * CFrame.Angles(0, f.spin + t * 0.2, 0)
			end
			if math.random() < 0.1 then
				-- (motes of pale light rise off the flowers)
				Kit.spark(base + Vector3.new((math.random() - 0.5) * def.radius * 1.6, 0.6, (math.random() - 0.5) * def.radius * 1.6), Color3.fromRGB(236, 240, 214), 1, 1.2, 0.12)
			end
			return t < def.lasts + 0.7
		end,
		cleanup = function()
			for _, f in flowers do
				f.part:Destroy()
			end
			light:Destroy()
		end,
	})
end

CAST.thornguard = function(character, def, from, dir, target, chain, nature)
	local root = rootOf(character)
	if not root then
		return
	end
	local centre = ground(root.Position + dir * 4)
	local side = dir:Cross(Vector3.yAxis).Unit
	local m = might
	-- (through the body into the ground, a short run under it, and the wall heaves up where it arrives)
	local wait = arrive(how, centre, nature, m, function() end)
	-- the wall: ThornguardWall sections 4 wide (3 for the width of 12), heaved up out of the ground centre first,
	-- outer ones 0.06 s behind, rumbling as they rise; a briar knot at each end. The server's invisible wall is
	-- what stops things: this is only its look.
	local count = math.max(1, math.round(def.width / 4))
	local src = ASSETS:FindFirstChild("ThornguardWall")
	local sy = def.height / (if src then src.Size.Y else 7.829)
	local face = CFrame.lookAt(Vector3.zero, -dir) -- (its front, +Z, away from the caster)
	local sections = {}
	for k = 1, count do
		local x = (k - (count + 1) / 2) * def.width / count
		local p = clone("ThornguardWall", CFrame.new(centre), 1)
		if p then
			p.Size = p.Size * Vector3.new(def.width / count / 4, sy, 1)
			p.Transparency = 1
			local foot = ground(centre + side * x)
			table.insert(sections, { part = p, at = CFrame.new(foot) * face, delay = wait + (if math.abs(x) > 0.01 then 0.06 else 0), off = Vector3.new(0, 3.488 * sy, -0.021) })
		end
	end
	for _, e in { -1, 1 } do
		knot(ground(centre + side * e * def.width / 2), 0.9 + 0.1 * m, wait + 0.12, def.lasts - wait - 0.12)
	end
	local H = def.height
	add({
		update = function(self)
			for _, s in sections do
				local t = self.t - s.delay
				if t >= 0 then
					s.part.Transparency = 0
					local y = -H * (1 - outBack(t / 0.35, 1.4)) - H * inCubic((self.t - def.lasts) / 0.6)
					local rumble = if t < 0.5 then 0.05 * math.sin(2 * math.pi * 12 * t) else 0
					s.part.CFrame = s.at * CFrame.new(rumble, y, 0) * CFrame.new(s.off)
				end
			end
			return self.t < def.lasts + 0.6
		end,
		cleanup = function()
			for _, s in sections do
				s.part:Destroy()
			end
		end,
	})
	later(wait, function()
		Kit.sound("SK_thornguard", nil, 0.4) -- (polish 2: was grind 9113807062, the "tombstone")
		-- (the wall heaves the earth up with it)
		for k = -1, 1 do
			chunks(centre + side * k * def.width * 0.35, 2 + m, 0.8, { dir = -dir })
		end
		crack(centre, def.width * 0.9, nature, def.lasts)
		quake(centre, 0.12 * m)
	end)
end

CAST.heraldicward = function(character, def, from, dir, target, chain, nature)
	local root = rootOf(character)
	if not root then
		return
	end
	local base = ground(root.Position)
	local disc = Instance.new("Part")
	disc.Anchored, disc.CanCollide, disc.CanQuery, disc.CanTouch = true, false, false, false
	disc.Transparency = 1
	disc.Size = Vector3.new(def.radius * 2, 0.1, def.radius * 2)
	disc.CFrame = CFrame.new(base + Vector3.new(0, 0.08, 0))
	disc.Parent = holderFolder
	local decal = Instance.new("Decal")
	decal.Texture = "rbxassetid://111306216970156" -- (the Star's thorn emblem, the house's sigil burnt into the ground)
	decal.Face = Enum.NormalId.Top
	decal.Color3 = Color3.fromRGB(255, 196, 140)
	decal.Transparency = 1
	decal.Parent = disc
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 190, 130)
	pl.Range = math.min(def.radius * 1.5, LIGHT.range)
	pl.Brightness = 0
	pl.Parent = disc
	local g = garden(base)
	local vines = {}
	for k = 1, 12 do
		local a = k / 12 * math.pi * 2
		local p = base + Vector3.new(math.cos(a), 0, math.sin(a)) * def.radius
		table.insert(vines, briar(g, arcPath(ground(p), ground(p) + Vector3.new(0, 3.5, 0) - Vector3.new(math.cos(a), 0, math.sin(a)) * 0.8, Vector3.new(math.cos(a), 0, math.sin(a)) * 0.6), 10, 0.1, nature))
	end
	Kit.sound("bell", nil, 0.35, 1.4)
	-- (gone in through the body: it runs out under the ground to the ring before the ring stands up)
	local wait = spokes(how, base, def.radius, 4, nature, might)
	stemFx(g, vines, 0.35 + wait, def.lasts - 0.35 - wait, 0.6, function(t)
		local on = math.min(1, t / 0.4) * (1 - math.clamp((t - def.lasts) / 0.6, 0, 1))
		decal.Transparency = 1 - on * (0.55 + 0.15 * math.sin(t * 3))
		pl.Brightness = on * 1.4
		disc.CFrame = CFrame.new(base + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, t * 0.3, 0)
	end)
	task.delay(def.lasts + 1, disc.Destroy, disc)
end

CAST.rootward = function(character, def, from, dir, target, chain, nature)
	Kit.sound("SK_thornguard", nil, 0.35) -- (polish 2: was grind 9113807062, the "tombstone")
	local root = rootOf(character)
	if root then
		quake(root.Position, 0.25)
		crack(root.Position, 9, nature, def.lasts)
		-- (gone in through the body, it runs out to the ring under the ground and the roots come up as it arrives)
		local wait = math.max(0.25, spokes(how, ground(root.Position), 4, 4, nature, might))
		for k = 1, 8 do
			local a = k / 8 * math.pi * 2
			rootBurst(root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * 4, 0.3, wait, 0.8, nature)
		end
	end
end

CAST.lifegraft = function() end
CAST.bloodtether = function() end

CAST.greenmantle = function(character, def, from, dir, target, chain, nature)
	local root = rootOf(character)
	local torso = character:FindFirstChild("Torso")
	if not root or not torso then
		return
	end
	local leaves = {}
	for k = 1, 5 do
		local leaf = clone("LeafWing", torso.CFrame, 0.55)
		if leaf then
			leaf.Color = Color3.fromRGB(50, 84, 44)
			local w = Instance.new("WeldConstraint")
			leaf.Anchored = false
			leaf.Massless = true
			leaf.CFrame = torso.CFrame * CFrame.new(-1.1 + k * 0.45, 0.4 - (k % 2) * 0.6, 0.7) * CFrame.Angles(0, math.rad(90), math.rad(-80 + k * 8))
			w.Part0, w.Part1 = leaf, torso
			w.Parent = leaf
			table.insert(leaves, leaf)
		end
	end
	Kit.puff(root.Position, Color3.fromRGB(58, 84, 46), 10, 1.2) -- (leaf-dust as it closes)
	add({
		update = function(self)
			local on = (character:GetAttribute("MantleUntil") or 0) > workspace:GetServerTimeNow() or self.t < 0.4
			local fade = if on then 0.55 else 0
			local seen = require(script.Parent.Perception).bodies[character]
			if seen and seen.hidden then
				return on and self.t < def.lasts + 1 -- (Perception hides this body; it puts it back)
			end
			for _, p in character:GetDescendants() do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = fade
				end
			end
			return on and self.t < def.lasts + 1
		end,
		cleanup = function()
			local seen = require(script.Parent.Perception).bodies[character]
			for _, p in character:GetDescendants() do
				if p:IsA("BasePart") then
					if seen and seen.hidden then
						if seen.parts[p] then
							seen.parts[p] = 0 -- (hidden now: shown plain when Perception reveals it)
						end
					else
						p.LocalTransparencyModifier = 0
					end
				end
			end
			for _, l in leaves do
				l:Destroy()
			end
		end,
	})
end

----- What took -----
local LAND = {}
LAND.stranglerbind = function(character, def, what, nature)
	if typeof(what) == "Instance" then
		wrap(what, nature, def.hold, false, true)
		Kit.sound("SK_thornguard", nil, 0.4) -- (polish 2: was grind 9113807062, the "tombstone")
	end
end
LAND.mend = function(character, def, what, nature)
	if typeof(what) == "Instance" then
		wrap(what, nature, def.over, false)
		local r = rootOf(what)
		if r then
			Kit.spark(r.Position, Color3.fromRGB(180, 240, 150), 14, 6, 0.25)
		end
	end
end
LAND.rootward = function(character, def, what, nature)
	if typeof(what) == "Instance" then
		wrap(what, nature, def.lasts, true)
	end
end
LAND.lifegraft = function(character, def, what, nature)
	if typeof(what) ~= "Instance" then
		return
	end
	local tr = rootOf(what)
	local hand = handOf(character)
	if not tr or not hand then
		return
	end
	local g = garden(hand)
	local v = briar(g, function(s)
		local h = handOf(character) or hand
		local r = rootOf(what)
		return h:Lerp(if r then r.Position else tr.Position, s) + Vector3.new(0, math.sin(s * math.pi) * 1.5, 0)
		end, 18, 0.1, nature, { twin = true })
	embers(tr.Position, 16, nature, 6)
	Kit.sound("bell", nil, 0.3, 1.6)
	stemFx(g, { v }, 0.5, 1.2, 0.6)
end
LAND.bloodtether = function(character, def, what, nature)
	if typeof(what) ~= "Instance" then
		return
	end
	local a, b = character:FindFirstChild("Torso"), what:FindFirstChild("Torso")
	if not a or not b then
		return
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = a, b
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Texture = Vines.ART and Vines.ART.vine or ""
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 3
	beam.TextureSpeed = 0.6
	beam.Width0, beam.Width1 = 0.35, 0.35
	beam.Color = ColorSequence.new(PALETTE.vein)
	beam.LightEmission = 0.4
	beam.FaceCamera = true
	beam.CurveSize0, beam.CurveSize1 = 2, -2
	beam.Parent = a
	task.delay(def.lasts, function()
		beam:Destroy()
		a0:Destroy()
		a1:Destroy()
	end)
end
LAND.barbedcoil = function(character, def, what, nature)
	if typeof(what) == "Instance" then
		local r = rootOf(what)
		if r then
			embers(r.Position, 10, nature, 8)
			quake(r.Position, 0.12)
		end
	end
end
LAND.rosemine = function(character, def, what, nature)
	local list = mines[character] or {}
	-- the oldest bud waiting is the one that went (bloomed at `what`, or withered with nil)
	local entry = nil
	for i, e in list do
		if not e.done and (typeof(what) ~= "Vector3" or (e.at - what).Magnitude < 4) then
			entry = e
			table.remove(list, i)
			break
		end
	end
	if not entry then
		return
	end
	entry.done = true
	if typeof(what) ~= "Vector3" then
		return
	end
	local rose = clone("RoseBloom", CFrame.new(entry.at), 0.1)
	if rose then
		tint(rose, nature.bloom)
		local full = ASSETS.RoseBloom.Size * 2.6
		add({
			update = function(self)
				-- (opens with outBack(1.7) over 0.18 s, spinning 2 rad/s; withers flat, Y to 0.3x and XZ to 1.2x
				-- over 0.5 s, then fades)
				local open = math.max(0.02, outBack(self.t / 0.18, 1.7))
				local w = outCubic((self.t - 0.9) / 0.5)
				local k = Vector3.new(open * (1 + 0.2 * w), open * (1 - 0.7 * w), open * (1 + 0.2 * w))
				rose.Size = full * k
				rose.Transparency = math.clamp((self.t - 1.4) / 0.3, 0, 1)
				rose.CFrame = CFrame.new(entry.at) * CFrame.Angles(0, self.t * 2, 0) * CFrame.new(Vector3.new(0.001, 0.357, 0) * 2.6 * k)
				return self.t < 1.7
			end,
			cleanup = function()
				rose:Destroy()
			end,
		})
	end
	local m = mightOf(character, def)
	embers(entry.at + Vector3.new(0, 1, 0), 30, nature, 18)
	for k = 1, 8 do
		local a = k / 8 * math.pi * 2
		rootBurst(entry.at + Vector3.new(math.cos(a), 0, math.sin(a)) * 3, 0.35, 0, 0.35, nature, Vector3.new(math.sin(a) * 0.6, 0, -math.cos(a) * 0.6))
	end
	uplift(entry.at, 0.7 + 0.2 * m, 2)
	crack(entry.at, 8 + 3 * m, nature)
	chunks(entry.at, 9 * m, 1.3 * m)
	Kit.sound("boom", nil, 0.35, 1.3)
	quake(entry.at, 0.4 * m)
end

----- Agility -----
-- the caster's Star, and so the form (Studio: player attribute DebugForm draws your own in that form)
local function starOf(character: Model): number
	local p = Players:GetPlayerFromCharacter(character)
	if p == player and RunService:IsStudio() and typeof(player:GetAttribute("DebugForm")) == "number" then
		return player:GetAttribute("DebugForm")
	end
	return (p and p:GetAttribute("Star")) or character:GetAttribute("Star") or 0
end
ThornFx.starOf = starOf
-- (a form no longer recolours the Nature: every vine is Thorn.PALETTE; the form only shapes it)
local function inForm(nature, _form)
	return nature
end

local AGILE = {}
-- a plain jump, the thorn in it: a briar kicks out of the sole and shoves off the ground
AGILE.hop = function(character)
	local r = rootOf(character)
	local leg = character:FindFirstChild("Right Leg") :: BasePart?
	if not r or not leg then
		return
	end
	local form = Thorn.form(starOf(character))
	local nature = inForm(natureOf(character), form)
	local base = ground(r.Position)
	local spot = ground(base - (r.CFrame.LookVector * Vector3.new(1, 0, 1)) * 1.4)
	look = form.look
	local g = garden(base)
	local v = briar(g, function(s)
		local from = (leg.CFrame * CFrame.new(0, -0.95, 0)).Position
		return from:Lerp(spot, s)
	end, 10, 0.07, nature, { sparks = false })
	stemFx(g, { v }, 0.05, 0.08, 0.18)
	look = nil
	Kit.puff(spot, Color3.fromRGB(120, 108, 94), 3, 0.5)
	chunks(spot, 2, 0.4, { speed = 0.6 })
end

-- the grapple's vine from the hand to the hook (held while `h.on`). h.slack (rope length minus the
-- distance, set by Thornwork) sags it: straight when taut, drooping when slack
function ThornFx.tether(character: Model, hook: Vector3): any
	local nature = natureOf(character)
	local hand = handOf(character)
	if not hand then
		return nil
	end
	local g = garden(hand)
	local h = { on = true, hook = hook, slack = 0 }
	local v = briar(g, function(s)
		local from = h.from or hand
		return from:Lerp(h.hook, s) - Vector3.new(0, math.max(0, h.slack) * 0.5 * math.sin(math.pi * s), 0)
	end, 22, 0.1, nature, { taper = 0.4, glow = false, rooted = false }) -- (bare bark, as the cast vines: one colour everywhere)
	v.sway = true -- (a held vine sways a little)
	Kit.sound("swing", nil, 0.4, 0.9)
	-- (it comes out of the arm: wound round it from the shoulder for as long as it holds)
	local coil = conduit(character, "whip", 0.08, nature, 1, false, 1)
	if coil then
		coil.hold = math.huge
	end
	add({
		update = function(self)
			local t = self.t
			v.growth = Vines.ease(t / 0.12) -- (grown once; after that only its ends move)
			if not h.on then
				-- (let go: it retracts into the hand, the front running home with inCubic over 0.2 s)
				h.offT = h.offT or t
				v.sway = false
				v.growth = math.min(v.growth, 1 - inCubic((t - h.offT) / 0.2))
				if coil then
					coil.drop()
				end
			end
			local from = handOf(character)
			if from then
				h.from = from
				g.holder.CFrame = CFrame.new(from)
			end
			g:draw()
			return h.on or t - h.offT < 0.25
		end,
		cleanup = function()
			g:destroy()
		end,
	})
	return h
end

AGILE.dash = function(character, dir)
	local nature = natureOf(character)
	local r = rootOf(character)
	if not r then
		return
	end
	embers(r.Position, 8, nature, 8)
	local g = garden(r.Position)
	local back = if typeof(dir) == "Vector3" then -dir else -r.CFrame.LookVector
	local v = briar(g, arcPath(r.Position - Vector3.new(0, 2, 0), r.Position - Vector3.new(0, 2, 0) + back * 4 - Vector3.new(0, 1.5, 0), Vector3.new(0, 0.6, 0)), 10, 0.1, nature)
	Kit.sound("swing", r, 0.35, 1.6)
	stemFx(g, { v }, 0.06, 0.08, 0.25)
end

AGILE.petalstep = function(character, from)
	local nature = natureOf(character)
	local r = rootOf(character)
	-- (a blink in a burst of embers and splintered thorn: gone from there, here)
	if typeof(from) == "Vector3" then
		embers(from, 16, nature, 10)
		Kit.puff(from, Color3.fromRGB(40, 30, 30), 6, 1)
	end
	if r then
		embers(r.Position, 16, nature, 10)
		Kit.sound("cloth", r, 0.4, 1.6)
		Kit.sound("swing", r, 0.3, 2)
	end
end

AGILE.drop = function(character)
	local nature = natureOf(character)
	local r = rootOf(character)
	if not r then
		return
	end
	local g = garden(r.Position)
	local vines = {}
	for k = 1, 4 do
		local a = k / 4 * math.pi * 2
		local off = Vector3.new(math.cos(a), 0, math.sin(a))
		table.insert(vines, briar(g, function(s)
			local rr = rootOf(character)
			local c = if rr then rr.Position else r.Position
			return c - Vector3.new(0, 2.5, 0) + off * (0.4 + s * 1.2) - Vector3.new(0, s * 7, 0)
		end, 12, 0.12, nature))
	end
	Kit.sound("swingHeavy", r, 0.4, 0.8)
	stemFx(g, vines, 0.12, 0.35, 0.3, function()
		local rr = rootOf(character)
		if rr then
			g.holder.CFrame = rr.CFrame
		end
	end)
end

AGILE.slam = function(character, at)
	local nature = natureOf(character)
	local base = if typeof(at) == "Vector3" then at else (rootOf(character) and rootOf(character).Position or Vector3.zero)
	for k = 1, 8 do
		local a = k / 8 * math.pi * 2
		rootBurst(base + Vector3.new(math.cos(a), 0, math.sin(a)) * 3.5, 0.38, 0, 0.3, nature, Vector3.new(math.sin(a) * 0.7, 0, -math.cos(a) * 0.7))
	end
	Kit.puff(base, Color3.fromRGB(120, 108, 94), 10, 1.2)
	embers(base + Vector3.new(0, 1, 0), 14, nature, 12)
	uplift(base, 0.9, 2.2)
	crack(base, 11, nature)
	chunks(base, 12, 1.5, { spread = 2 })
	Kit.sound("boom", nil, 0.4, 1.1)
	quake(base, 0.65)
end

AGILE.snatch = function(character, ledge)
	local nature = natureOf(character)
	local hand = handOf(character)
	if not hand or typeof(ledge) ~= "Vector3" then
		return
	end
	local g = garden(hand)
	local v = briar(g, function(s)
		return (handOf(character) or hand):Lerp(ledge, s)
	end, 10, 0.09, nature)
	Kit.sound("swing", nil, 0.3, 1.4)
	conduit(character, "whip", 0.06, nature, 1, false, 1)
	stemFx(g, { v }, 0.08, 0.2, 0.25)
end

-- (for someone else's: their grapple's vine for a breath)
AGILE.grapple = function(character, hook)
	if typeof(hook) == "Vector3" then
		local h = ThornFx.tether(character, hook)
		if h then
			task.delay(0.9, function()
				h.on = false
			end)
		end
	end
end
----- Entry points -----
----- Pass 11d: the forms -----
-- What bursts where a power lands, by its form (Thorn.FORMS[*].look.flourish), each form keeping the one before:
--   sprig   torn young leaves fluttering down                 shards  splintered thorn thrown up
--   embers  a fountain of burning motes and a fire in the ground
--   buds    black rose-buds shoving up out of the earth and burning closed
--   roses   a rose of fire opening as wide as a man, burning, falling to ash
--   hallow  a pillar of white-gold light from the ground into the sky, gold motes rising
--   crown   the Rootfather's: a crown of black root spears round it, and a gold ring thrown out across the ground
FLOURISH = {}
local function fadePart(p: BasePart, grow: number, hold: number, fade: number, from: Vector3, to: Vector3, light: PointLight?)
	add({
		update = function(self)
			local t = self.t
			local k = ease(t / grow)
			local f = math.clamp((t - grow - hold) / fade, 0, 1)
			p.Size = from:Lerp(to, k)
			p.Transparency = 0.35 + 0.65 * f
			if light then
				light.Brightness = (1 - f) * math.min(4, LIGHT.brightness) * k
			end
			return t < grow + hold + fade
		end,
		cleanup = function()
			p:Destroy()
		end,
	})
end
FLOURISH.sprig = function(at: Vector3, nature, k: number)
	for _ = 1, math.floor(3 + 3 * k) do
		local leaf = clone("LeafWing", CFrame.new(at + Vector3.new(0, 1, 0)), 0.18 + math.random() * 0.12)
		if leaf then
			leaf.Color = nature.thorn:Lerp(Color3.fromRGB(120, 170, 70), 0.6)
			local v = Vector3.new((math.random() - 0.5) * 9, 6 + math.random() * 6, (math.random() - 0.5) * 9)
			local spin = Vector3.new(math.random() * 6, math.random() * 6, math.random() * 6)
			local p0 = leaf.Position
			add({
				update = function(self)
					local t = self.t
					local p = p0 + v * t + Vector3.new(math.sin(t * 5) * 0.6, -9 * t * t, 0)
					leaf.CFrame = CFrame.new(p) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
					leaf.Transparency = math.clamp((t - 0.9) / 0.5, 0, 1)
					return t < 1.4
				end,
				cleanup = function()
					leaf:Destroy()
				end,
			})
		end
	end
end
FLOURISH.shards = function(at: Vector3, nature, k: number)
	chunks(at, 4 + 5 * k, 0.7 + 0.5 * k, { kinds = { "ThornShard", "Splinter" }, color = PALETTE.bark, material = Enum.Material.Wood, size = 0.9 })
	Kit.spark(at + Vector3.new(0, 1, 0), nature.bloom, math.floor(10 * k), 12, 0.2)
end
FLOURISH.embers = function(at: Vector3, nature, k: number)
	local base = ground(at)
	Kit.spark(base + Vector3.new(0, 0.5, 0), PALETTE.spark, math.floor(26 * k), 16, 0.22)
	Kit.spark(base + Vector3.new(0, 0.5, 0), nature.bloom, math.floor(14 * k), 9, 0.3)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = true, false, false, false, false, 1
	p.Size = Vector3.new(2, 0.2, 2)
	p.CFrame = CFrame.new(base)
	p.Parent = holderFolder
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = 3 + 3 * k, 8
	fire.Color, fire.SecondaryColor = PALETTE.vein, nature.bloom
	fire.Parent = p
	task.delay(1.4 + k, function()
		fire.Enabled = false
	end)
	task.delay(3 + k, p.Destroy, p)
end
FLOURISH.buds = function(at: Vector3, nature, k: number)
	local base = ground(at)
	for i = 1, math.floor(3 + 2 * k) do
		local a = i * 2.4 + math.random()
		local spot = ground(base + Vector3.new(math.cos(a), 0, math.sin(a)) * (1.5 + math.random() * 2.5))
		local bud = clone("RoseBud", CFrame.new(spot - Vector3.new(0, 1.5, 0)), 0.8 + math.random() * 0.4)
		if bud then
			tint(bud, Color3.fromRGB(26, 18, 18))
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = nature.bloom, 5, 0
			light.Parent = bud
			local tilt = CFrame.Angles((math.random() - 0.5) * 0.6, math.random() * 6.28, (math.random() - 0.5) * 0.6)
			local delay = i * 0.05
			add({
				update = function(self)
					local t = self.t - delay
					if t < 0 then
						return true
					end
					local up = ease(t / 0.18)
					local down = math.clamp((t - 1.3) / 0.6, 0, 1)
					bud.CFrame = CFrame.new(spot + Vector3.new(0, -1.5 + 1.9 * up - 2 * down, 0)) * tilt
					tint(bud, Color3.fromRGB(26, 18, 18):Lerp(nature.bloom, math.clamp((t - 0.2) / 0.8, 0, 1) * (1 - down)))
					light.Brightness = math.min(2, LIGHT.brightness) * up * (1 - down)
					return t < 1.9
				end,
				cleanup = function()
					bud:Destroy()
				end,
			})
		end
	end
	chunks(base, 3 * k, 0.6)
end
FLOURISH.roses = function(at: Vector3, nature, k: number)
	local base = ground(at)
	local rose = clone("RoseBloom", CFrame.new(base + Vector3.new(0, 0.5, 0)), 0.1)
	if not rose then
		return
	end
	-- (the form's rose of fire takes the Nature's bloom, not the bark; its fire and light glow, the petals don't: Neon is for small cores)
	local sa = rose:FindFirstChildOfClass("SurfaceAppearance")
	if sa then
		sa:Destroy()
	end
	rose.Color = nature.bloom
	rose.Material = Enum.Material.SmoothPlastic
	local full = ASSETS.RoseBloom.Size * (1.8 + 1.4 * k)
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = 4 * k + 2, 12
	fire.Color, fire.SecondaryColor = PALETTE.spark, nature.bloom
	fire.Parent = rose
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = nature.bloom, math.min(10 * k + 4, LIGHT.range), math.min(3, LIGHT.brightness)
	light.Parent = rose
	local spin = math.random() * 6.28
	add({
		update = function(self)
			local t = self.t
			local open = ease(t / 0.16)
			local burn = math.clamp((t - 0.7) / 0.7, 0, 1)
			rose.Size = full * math.max(0.02, open * (1 - 0.6 * burn))
			rose.Color = nature.bloom:Lerp(Color3.fromRGB(30, 20, 18), burn)
			rose.Transparency = burn * burn
			rose.CFrame = CFrame.new(base + Vector3.new(0, rose.Size.Y * 0.45, 0)) * CFrame.Angles(0, spin + t * 1.5, 0)
			light.Brightness = math.min(3, LIGHT.brightness) * (1 - burn)
			if burn > 0.3 then
				fire.Enabled = false
			end
			return t < 1.4
		end,
		cleanup = function()
			rose:Destroy()
		end,
	})
	Kit.spark(base + Vector3.new(0, 1, 0), PALETTE.vein, math.floor(30 * k), 14, 0.25)
	Kit.sound("thornCrack", nil, 0.25 * k, 0.8)
end
FLOURISH.hallow = function(at: Vector3, nature, k: number)
	local base = ground(at)
	local pillar = Instance.new("Part")
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Anchored, pillar.CanCollide, pillar.CanQuery, pillar.CanTouch, pillar.CastShadow = true, false, false, false, false
	pillar.Material = Enum.Material.ForceField -- (P8b: a pale shaft, not a white bar; Neon is for small cores)
	pillar.Color = Color3.fromRGB(255, 236, 190)
	pillar.CFrame = CFrame.new(base + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	pillar.Size = Vector3.new(60, 0.2, 0.2)
	pillar.Parent = holderFolder
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 220, 150), LIGHT.range, 0
	light.Parent = pillar
	fadePart(pillar, 0.1, 0.12, 0.6, Vector3.new(60, 0.1, 0.1), Vector3.new(60, 0.9 * k + 0.4, 0.9 * k + 0.4), light)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
	ring.Material = Enum.Material.SmoothPlastic -- (gilt catches light, it never gives it)
	ring.Color = Color3.fromRGB(255, 214, 120)
	ring.CFrame = CFrame.new(base + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = holderFolder
	ring.Color = Color3.fromRGB(200, 150, 70)
	fadePart(ring, 0.3, 0, 0.35, Vector3.new(0.1, 1, 1), Vector3.new(0.1, 10 * k + 4, 10 * k + 4))
	-- gold motes going up
	for _ = 1, 3 do
		Kit.spark(base + Vector3.new((math.random() - 0.5) * 3, 1 + math.random() * 4, (math.random() - 0.5) * 3), Color3.fromRGB(255, 226, 150), math.floor(10 * k), 6, 0.18)
	end
	Kit.sound("bell", nil, 0.25 * k, 1.7)
end
FLOURISH.crown = function(at: Vector3, nature, k: number)
	local base = ground(at)
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2
		rootBurst(base + Vector3.new(math.cos(a), 0, math.sin(a)) * (3 + 2 * k), 0.45 + 0.15 * k, i * 0.025, 0.5, nature, Vector3.new(math.sin(a) * -0.55, 0, math.cos(a) * 0.55))
	end
	uplift(base, 0.6 + 0.3 * k, 1.6)
	crack(base, 9 + 5 * k, nature, 3)
	quake(base, 0.35 * k)
	Kit.sound("boom", nil, 0.4 * k, 0.75)
end
local STACK = {
	[0] = { "sprig" }, [1] = { "sprig" }, [2] = { "shards" }, [3] = { "shards" }, [4] = { "shards", "embers" },
	[5] = { "embers", "buds" }, [6] = { "embers", "roses" }, [7] = { "roses", "hallow" }, [8] = { "embers", "hallow", "crown" },
}
-- the form's bursts at a point (k: how big, 0.4 .. 1.4)
local function flourish(at: Vector3, form, nature, k: number)
	for _, name in STACK[form.index] or {} do
		local fn = FLOURISH[name]
		if fn then
			local ok, err = pcall(fn, at, nature, k)
			if not ok then
				warn("[ThornFx] flourish " .. name .. ": " .. tostring(err))
			end
		end
	end
end

-- a nova of thorn where the spear came up (the spearroot grown to its sixth Star)
local function novaAt(at: Vector3, radius: number, nature, m: number)
	local base = ground(at)
	local n = 8 + math.floor(m * 3)
	for k = 1, n do
		local a = k / n * math.pi * 2
		rootBurst(base + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * (0.45 + (k % 2) * 0.35), 0.5 + 0.1 * m, 0.08 + (k % 2) * 0.1, 0.5, nature, Vector3.new(math.sin(a) * -0.5, 0, math.cos(a) * 0.5))
	end
	uplift(base, 0.9 + 0.3 * m, 2.4)
	crack(base, radius * 1.8, nature, 4)
	chunks(base, 10 * m, 1.4 * m, { spread = 3 })
	embers(base + Vector3.new(0, 2, 0), 24, nature, 18)
	quake(base, 0.6 * m)
	Kit.sound("boom", nil, 0.4, 0.95)
end

-- what each of the four has grown into (Thorn.GROWTH), drawn with the cast
local GROWFX = {}
GROWFX.thornlash = function(c)
	if c.grown.storm and c.chain >= c.def.chain then
		local storm = table.clone(Thorn.formed(Thorn.ABILITIES.thornstorm, c.star))
		storm.pulses = 5
		CAST.thornstorm(c.character, storm, c.from, c.dir, c.target, 1, c.nature)
	end
end
GROWFX.briarvolley = function(c)
	if c.grown.twice then
		later(0.3, function()
			CAST.briarvolley(c.character, c.def, c.from, c.dir, c.target, 1, c.nature)
		end)
	end
end
GROWFX.spearroot = function(c)
	local root = rootOf(c.character)
	if c.grown.snare then
		CAST.bramblesnare(c.character, Thorn.formed(Thorn.ABILITIES.bramblesnare, c.star), c.from, c.dir, c.target, 1, c.nature)
	end
	if c.grown.quake and root then
		local q = table.clone(Thorn.formed(Thorn.ABILITIES.rootquake, c.star))
		q.length = math.max(8, ((c.target - root.Position) * Vector3.new(1, 0, 1)).Magnitude)
		CAST.rootquake(c.character, q, c.from, c.dir, c.target, 1, c.nature)
	end
	if c.grown.nova then
		later(0.3, function()
			novaAt(c.target, Thorn.formed(Thorn.ABILITIES.thornnova, c.star).radius * 0.8, c.nature, c.m)
		end)
	end
end
GROWFX.bramblesnare = function(c)
	local root = rootOf(c.character)
	if c.grown.quake and root then
		local q = table.clone(Thorn.formed(Thorn.ABILITIES.rootquake, c.star))
		q.length = math.max(8, ((c.target - root.Position) * Vector3.new(1, 0, 1)).Magnitude)
		CAST.rootquake(c.character, q, c.from, c.dir, c.target, 1, c.nature)
	end
end
GROWFX.rosewindcut = function(c)
	if c.grown.back then
		later(0.16, function()
			CAST.rosewindcut(c.character, c.def, c.from, c.dir, c.target, -1, c.nature)
		end)
	end
	if c.grown.furrow then
		local root = rootOf(c.character)
		if root then
			local side = c.dir:Cross(Vector3.yAxis).Unit
			for k = 0, 5 do
				local a = math.rad(-c.def.arc / 2 + c.def.arc * k / 5)
				FLOURISH.embers(root.Position + (c.dir * math.cos(a) + side * math.sin(a)) * c.def.reach * 0.7, c.nature, 0.5)
			end
		end
	end
end
GROWFX.thornguard = function(c)
	if c.grown.mantle and CAST.greenmantle then
		CAST.greenmantle(c.character, Thorn.ABILITIES.greenmantle, c.from, c.dir, c.target, 1, c.nature)
	end
end

-- where a cast's flourish bursts: on the ground it took, or out ahead where the vines swept
local AHEAD = { thornlash = 0.85, rosewindcut = 0.75 }

local mine = {} -- (our own casts, drawn at once, so the server's echo doesn't draw them twice)

-- the powers whose kick / palm / blade goes on into the ground, and those a palm casts with both hands
local GROUND = { spearroot = true, bramblesnare = true, rootquake = true, rosemine = true, bloom = true, thornnova = true, thornguard = true, heraldicward = true, rootward = true }
local BOTH = { rootquake = true, rootward = true, thornnova = true, thornguard = true, heraldicward = true }
local THROUGH = { kick = true, palm = true, whip = true, blade = true } -- (the ways that run down a limb)

-- `way`: how it leaves the body (Thorn.VARIANTS; nil draws it the old way, straight out of the air)
function ThornFx.cast(character: Model, id: string, from: Vector3, dir: Vector3, target: Vector3?, chain: number?, own: boolean?, way: string?)
	local def = Thorn.rowOf(Players:GetPlayerFromCharacter(character), id)
	local fn = CAST[id] or (def and def.fx and CAST[def.fx]) -- (pass 23: a signature drawn as the power it's built on)
	if not def or not fn or not character then
		return
	end
	if character == player.Character then
		if own then
			mine[id] = os.clock()
		elseif os.clock() - (mine[id] or 0) < 0.8 then
			return -- (already drawn when we pressed it)
		end
	end
	local flatDir = dir * Vector3.new(1, 0, 1)
	flatDir = if flatDir.Magnitude > 0.01 then flatDir.Unit else Vector3.zAxis
	-- (in its form: the Star's numbers, colours, thorns, and what it has grown into)
	local star = starOf(character)
	local form = Thorn.form(star)
	-- (every growth the Star allows is on: no Thorn Tree here; a race's on the player curve, as the server casts it)
	local curve = Thorn.curveOf(Players:GetPlayerFromCharacter(character))
	local grown = Thorn.grown(id, star, curve)
	def = Thorn.formed(def, star, curve)
	if grown.circle then
		def = table.clone(def)
		def.arc = 360
	end
	local nature = inForm(natureOf(character), form)
	local m = math.min(2.6, mightOf(character, def) * (0.85 + 0.15 * form.power))
	local castLook = table.clone(form.look)
	castLook.roseEnds = grown.roses
	look = castLook
	local via = if typeof(way) == "string" then way else nil
	if via == "blade" and not bladeOf(character) then
		via = "palm" -- (sheathed since it was chosen: the arm, then)
	end
	-- (it shows when it lands: after the windup, less the time the word took to arrive; meanwhile the vine runs
	-- through the body to where it will leave it)
	local lead = math.max(0, def.windup - (if own then 0 else 0.1))
	local c1, c2 = nil, nil
	if via and THROUGH[via] then
		local dive = GROUND[id] == true
		c1 = conduit(character, via, lead, nature, m, dive, 1)
		if via == "palm" and BOTH[id] then
			c2 = conduit(character, via, lead, nature, m, dive, -1)
		end
	end
	later(lead, function()
		for _, c in { c1, c2 } do
			c.release()
		end
		might = m
		how = { via = via, ground = c1 and c1.ground, ground2 = c2 and c2.ground }
		local ok, err = pcall(fn, character, def, from, flatDir, target or from, chain or 1, nature)
		how = nil
		if not ok then
			warn("[ThornFx] " .. id .. ": " .. tostring(err))
		end
		local c = { character = character, def = def, from = from, dir = flatDir, target = target or from, chain = chain or 1, nature = nature, star = star, form = form, grown = grown, m = m }
		local gfx = GROWFX[id] or (def.growAs and GROWFX[def.growAs])
		if gfx then
			local ok2, err2 = pcall(gfx, c)
			if not ok2 then
				warn("[ThornFx] grow " .. id .. ": " .. tostring(err2))
			end
		end
		-- (the form's burst where it took: the ground powers at their mark, the swept ones out ahead)
		local root = rootOf(character)
		if def.kind == "offense" and root then
			local ahead = AHEAD[id]
			local spot = if ahead then root.Position + flatDir * (def.reach or 10) * ahead else (target or from)
			local last = not def.chain or (chain or 1) >= def.chain
			if def.shape ~= "volley" and last then
				later(if GROUND[id] then 0.25 else 0.08, function()
					flourish(spot, form, nature, math.clamp(0.45 + 0.25 * form.power, 0.5, 1.3))
				end)
			end
		end
	end)
	look = nil
end

function ThornFx.land(character: Model, id: string, what: any)
	local def = Thorn.ABILITIES[id]
	local fn = LAND[id]
	if def and fn and character then
		might = mightOf(character, def)
		local ok, err = pcall(fn, character, def, what, natureOf(character))
		if not ok then
			warn("[ThornFx] land " .. id .. ": " .. tostring(err))
		end
	end
end

function ThornFx.agile(character: Model, kind: string, a: any)
	local fn = AGILE[kind]
	if fn and character then
		local ok, err = pcall(fn, character, a)
		if not ok then
			warn("[ThornFx] agile " .. kind .. ": " .. tostring(err))
		end
	end
end

function ThornFx.hit(character: Model, id: string, foe: Model?, final: boolean?)
	local r = rootOf(foe)
	if r then
		local form = Thorn.form(starOf(character))
		local nature = inForm(natureOf(character), form)
		local def = Thorn.ABILITIES[id]
		local m = if def then mightOf(character, def) else 1
		Kit.spark(r.Position, nature.bloom, math.floor(8 * m), 8, 0.25)
		Kit.blood(r.Position, nil, math.floor(3 * m))
		if form.embers then
			Kit.spark(r.Position, PALETTE.spark, math.floor(10 * m), 11, 0.18)
		end
		if final and form.index >= 5 then
			look = form.look
			flourish(r.Position, form, nature, 0.55)
			look = nil
		end
		if final and form.hallow then
			-- (the vine drinks: a gold thread from the struck back to the caster)
			local me = rootOf(character)
			if me then
				local g = garden(r.Position)
				local v = briar(g, function(s)
					local a, b = r.Position, me.Position
					return a:Lerp(b, s) + Vector3.new(0, math.sin(s * math.pi) * 2.5, 0)
				end, 14, 0.05, nature, { thinVeins = true, sparks = false })
				stemFx(g, { v }, 0.18, 0.2, 0.35)
			end
		end
		if character == player.Character then
			CameraRig.shake(0.12 + 0.06 * m + (if final then 0.05 * form.index else 0))
		end
	end
end

-- Studio only: DebugFx = "thornnova" (or "agile:slam") draws that power on you, wherever you stand, nothing spent
if RunService:IsStudio() then
	player:GetAttributeChangedSignal("DebugFx"):Connect(function()
		local v = player:GetAttribute("DebugFx")
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if typeof(v) ~= "string" or not root then
			return
		end
		player:SetAttribute("DebugFx", nil)
		local look = root.CFrame.LookVector
		local kind = v:match("^agile:(.+)$")
		if kind then
			ThornFx.agile(character, kind, root.Position)
		else
			-- ("spearroot:kick": that power, out of the body that way)
			local id, way = v:match("^(%w+):?(%a*)$")
			ThornFx.cast(character, id or v, root.Position + Vector3.new(0, 1, 0), look, root.Position + look * 14, 3, true, if way and way ~= "" then way else nil)
		end
	end)
end

local studio = RunService:IsStudio()
RunService.RenderStepped:Connect(function(dt)
	if studio then
		dt *= player:GetAttribute("FxSlow") or 1 -- (Studio: slow the drawings down to look at them)
	end
	for i = #live, 1, -1 do
		local fx = live[i]
		fx.t += dt
		look = fx.look
		local ok, keep = pcall(fx.update, fx, dt)
		look = nil
		if not ok or not keep then
			if not ok then
				warn("[ThornFx] " .. tostring(keep))
			end
			pcall(fx.cleanup)
			table.remove(live, i)
		end
	end
end)

return ThornFx
