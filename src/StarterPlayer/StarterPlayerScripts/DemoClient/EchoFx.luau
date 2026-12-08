--!nonstrict
-- EchoFx (R4, race_lineage_plan 5)
-- What the ancestor Echoes look and sound like, on anyone's body: every one has its tell (Rolls.ECHOES[..].tell). The
-- server (ServerScriptService.Demo.Echoes) sends Fx "Echo": character, key, what, ... Nothing here decides a blow.
-- shortcut: simple parts; the Blender remake replaces them with the Core's eight-eyed silhouettes (R5)
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Hud = require(script.Parent.Hud)
local Controller = require(script.Parent.Controller)
local LIGHT = require(game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("DemoConfig")).FX.light -- (P8b: the effect light limits)

local EchoFx = {}

local player = Players.LocalPlayer
local rgb = Color3.fromRGB
local ASH, BRASS, GLASS, VIOLET, ROOT = rgb(150, 144, 138), rgb(255, 200, 110), rgb(190, 225, 235), rgb(170, 80, 255), rgb(70, 52, 38)

local folder = Instance.new("Folder")
folder.Name = "DemoEchoFx"
folder.Parent = workspace

local function rootOf(model: any): BasePart?
	return typeof(model) == "Instance" and model:FindFirstChild("HumanoidRootPart") or nil
end

local function part(size: Vector3, cf: CFrame, color: Color3, life: number, props: { [string]: any }?): BasePart
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, Enum.Material.SmoothPlastic
	for k, v in props or {} do
		(p :: any)[k] = v
	end
	p.Parent = folder
	Debris:AddItem(p, life)
	return p
end

-- a part that rides a body part for a while
local function worn(to: BasePart?, size: Vector3, offset: CFrame, color: Color3, life: number, props: { [string]: any }?): BasePart?
	if not to then
		return nil
	end
	local p = part(size, to.CFrame * offset, color, life, props)
	p.Massless = true
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.C0 = to, p, offset
	w.Parent = p
	p.Anchored = false
	return p
end

local function bladeOf(character: Model): BasePart?
	local held = character:FindFirstChild("Weapon")
	local blade = held and held:FindFirstChild("Blade")
	return if blade and blade:IsA("BasePart") then blade else character:FindFirstChild("Right Arm") :: BasePart?
end

-- a colour laid over the blade while an Echo is ready on it
local function veil(character: Model, color: Color3, life: number)
	local blade = bladeOf(character)
	if blade then
		worn(blade, blade.Size + Vector3.new(0.12, 0.12, 0.12), CFrame.new(), color, life, { Transparency = 0.45, Material = Enum.Material.ForceField }) -- (P8b: Neon is for small cores)
	end
end

local function light(to: BasePart, color: Color3, range: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = color, math.min(range, LIGHT.range), math.min(2, LIGHT.brightness)
	l.Parent = to
end

local lanterns = {} :: { [Model]: BasePart }
local decoys = {} :: { [number]: { BasePart } }

-- the tell of the cast itself: [key](character, root, seconds)
local CAST = {}
function CAST.hask(character, root, seconds)
	for k = -1, 1 do
		worn(root, Vector3.new(0.08, 0.7, 0.08), CFrame.new(k * 0.3 - 0.8, 0.6, -1.6), BRASS, seconds, { Material = Enum.Material.Neon })
	end
	Kit.sound("steel", root, 0.4, 1.4)
end
function CAST.tobin(character, root, seconds)
	local arm = character:FindFirstChild("Left Arm") or root
	local lantern = worn(arm, Vector3.new(0.6, 0.8, 0.6), CFrame.new(0, -1.5, 0), BRASS, seconds, { Material = Enum.Material.Neon })
	if lantern then
		light(lantern, BRASS, 15)
		lanterns[character] = lantern
	end
	Kit.sound("flame", root, 0.5, 1.1)
end
function CAST.edda(character, root, seconds)
	task.spawn(function()
		for _ = 1, math.floor(seconds / 0.25) do
			if not root.Parent then
				return
			end
			Kit.puff(root.Position - Vector3.new(0, 2.7, 0), ASH, 2, 0.4)
			task.wait(0.25)
		end
	end)
	Kit.sound("cloth", root, 0.5, 0.8)
end
function CAST.widow(character, root, seconds)
	veil(character, rgb(170, 170, 178), seconds)
	Kit.sound("cloth", root, 0.5, 0.6)
end
function CAST.vey(_character, root, seconds)
	local ring = worn(root, Vector3.new(0.35, 7, 7), CFrame.Angles(0, 0, math.rad(90)), GLASS, seconds, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Glass, Transparency = 0.5 })
	if ring then
		light(ring, GLASS, 10)
	end
	Kit.sound("ring", root, 0.5, 1.6)
end
function CAST.corvin(character, root, seconds)
	local blade = bladeOf(character)
	local long = blade and math.max(blade.Size.X, blade.Size.Y, blade.Size.Z) or 2
	for k = -2, 2 do
		local along = if blade and blade.Size.Y == long then Vector3.new(0, k, 0) elseif blade and blade.Size.X == long then Vector3.new(k, 0, 0) else Vector3.new(0, 0, k)
		worn(blade, Vector3.new(0.45, 0.12, 0.12), CFrame.new(along * long / 5) * CFrame.Angles(0, k, 0.6), rgb(110, 20, 24), seconds)
	end
	Kit.sound("bone", root, 0.4, 1.3)
end
function CAST.garrick(character, root, seconds)
	-- (the foot is up: dust gathers and the ground cracks along its line before it falls)
	for k = 1, 5 do
		task.delay(seconds * k / 6, function()
			if root.Parent then
				local at = root.CFrame * CFrame.new((k % 2 - 0.5) * 0.5, -2.95, -k * 1.7)
				part(Vector3.new(0.35, 0.08, 1.9), at * CFrame.Angles(0, (k % 2 - 0.5) * 0.9, 0), rgb(24, 16, 12), 1.4)
				Kit.puff(at.Position, ROOT, 1, 0.4)
			end
		end)
	end
	Kit.sound("grind", root, 0.6, 0.7)
end
function CAST.maud(character, root, seconds)
	local arm = character:FindFirstChild("Right Arm") or root
	for k = 0, 2 do
		worn(arm, Vector3.new(1.2, 0.16, 1.2), CFrame.new(0, -0.3 - k * 0.28, 0), rgb(190, 150, 100), seconds)
	end
	Kit.sound("cloth", root, 0.5, 1.2)
end
function CAST.ione(_character, root)
	Kit.sound("bell", root, 0.5, 1.2)
end
function CAST.lark(character, root, seconds)
	veil(character, VIOLET, seconds)
	Kit.sound("ring2", root, 0.4, 1.4)
end

local ON = {}

ON["wren.drop"] = function(_character, at: { Vector3 }, seconds: number)
	for _, p in at do
		for k = 1, 3 do
			part(Vector3.new(0.16, 1.1, 0.16), CFrame.new(p + Vector3.new(0, 0.3, 0)) * CFrame.Angles(k * 2.1, k, 0.9), rgb(96, 24, 22), seconds)
		end
	end
	local holder = part(Vector3.one * 0.2, CFrame.new(at[2]), ROOT, 2, { Transparency = 1 })
	Kit.sound("bone", holder, 0.7, 1.5)
end

ON["hask.count"] = function(character, n: number)
	local r = rootOf(character)
	if r then
		Kit.spark(r.Position + r.CFrame.LookVector * 1.6, BRASS, 6 + n * 2, 8, 0.2)
		Kit.sound("steel", r, 0.4, 1.2 + 0.15 * math.min(n, 4))
	end
end

ON["tobin.throw"] = function(character, at: Vector3, seconds: number)
	local old = lanterns[character]
	if old then
		old:Destroy()
	end
	light(part(Vector3.new(0.6, 0.8, 0.6), CFrame.new(at), BRASS, seconds, { Material = Enum.Material.Neon }), BRASS, 15)
end
ON["tobin.show"] = function(_character, body: Model)
	local r = rootOf(body)
	if r then
		Kit.highlight(body, BRASS, 0.5)
		Kit.spark(r.Position, BRASS, 2, 3, 0.2)
	end
end

-- a still body of ash where the roll began; it casts no shadow
ON["edda.decoy"] = function(character, id: number, seconds: number, where: CFrame)
	local parts = {}
	local r = rootOf(character)
	local back = if r then where * r.CFrame:Inverse() else CFrame.identity -- (the body has rolled on since)
	for _, p in character:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Transparency < 1 then
			table.insert(parts, part(if p.Name == "Head" then Vector3.one * 1.2 else p.Size, back * p.CFrame, p.Color:Lerp(ASH, 0.5), seconds))
		end
	end
	decoys[id] = parts
	task.delay(seconds, function()
		decoys[id] = nil
	end)
	Kit.puff(where.Position, ASH, 4, 0.8)
end
ON["edda.flinch"] = function(_character, id: number)
	for _, p in decoys[id] or {} do
		p.CFrame *= CFrame.Angles(math.rad(-9), 0, 0)
		Kit.puff(p.Position, ASH, 1, 0.5)
	end
end

ON["widow.glint"] = function(character)
	local blade = bladeOf(character)
	if blade then
		Kit.spark(blade.Position, Color3.new(1, 1, 1), 8, 6, 0.3)
		Kit.sound("steel", blade, 0.5, 1.7)
	end
end

ON["vey.bounce"] = function(character, caster: Model)
	local a, b = rootOf(character), rootOf(caster)
	if a and b then
		local off = b.Position - a.Position
		local beam = part(Vector3.new(0.2, 0.2, off.Magnitude), CFrame.lookAt(a.Position, b.Position) * CFrame.new(0, 0, -off.Magnitude / 2), GLASS, 0.3, { Material = Enum.Material.Neon, Transparency = 0.2 })
		Kit.tween(beam, 0.28, { Transparency = 1 })
		Kit.spark(a.Position, GLASS, 14, 16, 0.3)
		Kit.sound("ring", a, 0.7, 1.9)
	end
end

-- a Snag, a hook, a root: something thorned round the legs
local function bound(foe: Model?, color: Color3, seconds: number)
	local r = rootOf(foe)
	if r then
		worn(r, Vector3.new(0.25, 3, 3), CFrame.new(0, -2.3, 0) * CFrame.Angles(0, 0, math.rad(90)), color, seconds, { Shape = Enum.PartType.Cylinder })
		Kit.puff(r.Position - Vector3.new(0, 2.5, 0), ROOT, 3, 0.5)
		Kit.sound("bone", r, 0.5, 0.9)
	end
end
ON["corvin.snag"] = function(_character, foe: Model)
	bound(foe, rgb(110, 20, 24), 1)
end
ON["maud.hook"] = function(_character, foe: Model)
	bound(foe, rgb(190, 150, 100), 0.4)
end
ON["maud.pulled"] = function(_character, toward: Vector3, studs: number)
	if not require(game:GetService("ReplicatedStorage").Demo.DemoConfig).SA then -- (SA-J: on SA the server's step pulls the body, Echoes)
		Controller.push(toward, studs, 0.12)
	end
end
ON["garrick.stomp"] = function(character, _at, _look, _cone, foe: Model?)
	local r = rootOf(character)
	if r then
		Kit.puff(r.Position - Vector3.new(0, 2.8, 0), ROOT, 8, 1)
		Kit.sound("thud", r, 0.9, 0.6)
	end
	bound(foe, ROOT, 0.5)
end

local function bellSound(model: Model?, pitch: number, volume: number)
	local at = model and model.PrimaryPart
	if at then
		Kit.sound("bell", at, volume, pitch)
		Kit.spark(at.Position, BRASS, 8, 8, 0.25)
	end
end
ON["ione.toll"] = function(_character, model: Model?)
	bellSound(model, 0.9, 1)
end
ON["ione.struck"] = function(_character, model: Model?)
	bellSound(model, 1.7, 0.5)
end
ON["ione.broken"] = function(character)
	local r = rootOf(character)
	if r then
		Kit.sound("clangBig", r, 0.6, 1.3)
	end
end
ON["ione.bleed"] = function(_character, body: Model)
	if body == player.Character then
		task.wait(0.2) -- (the new BleedEnd replicates first)
		Hud.downed(body:GetAttribute("BleedEnd"))
	end
end

ON["maren.grow"] = function(_character, spots: { CFrame }, width: number, rise: number)
	for _, cf in spots do
		for k = -2, 2 do
			local at = cf * CFrame.new(k * width / 5, 0.2, 0)
			local p = part(Vector3.new(0.4, 0.4, 2.4), at * CFrame.Angles(0, k * 0.6, 0), ROOT, rise + 0.1)
			Kit.tween(p, rise, { CFrame = at * CFrame.new(0, 1.6, 0) * CFrame.Angles(math.rad(80), 0, 0) })
		end
		Kit.puff(cf.Position, ROOT, 4, 0.8)
	end
	Kit.sound("SK_thornguard", part(Vector3.one * 0.2, spots[1], ROOT, 2, { Transparency = 1 }), 0.7, 0.9) -- (polish 2: roots, not the stone-slide grind)
end
local function wallEnds(color: Color3, speed: number)
	return function(_character, spots: { CFrame })
		for _, cf in spots do
			Kit.spark(cf.Position + Vector3.new(0, 3, 0), color, 14, speed, 0.4)
			Kit.puff(cf.Position, ROOT, 4, 0.8)
		end
	end
end
ON["maren.burst"] = wallEnds(rgb(150, 30, 30), 26)
ON["maren.burnt"] = wallEnds(rgb(255, 130, 50), 10)
ON["maren.wither"] = wallEnds(ROOT, 4)

ON["lark.flash"] = function(character, seconds: number)
	local r = rootOf(character)
	if r then
		Kit.flash(r.Position + r.CFrame.LookVector * 2, VIOLET, 5, 14, 0.4)
		Kit.spark(r.Position + r.CFrame.LookVector * 2, VIOLET, 16, 10, 0.4)
		Kit.sound("ring2", r, 0.6, 1.8)
		veil(character, VIOLET, seconds)
	end
end
ON["lark.cut"] = function(_character, where: CFrame)
	for k = -2, 2 do
		local p = part(Vector3.new(0.15, 0.15, 5), where * CFrame.Angles(0, k * 0.35, 0) * CFrame.new(0, 0.3, -3.5), VIOLET, 0.3, { Material = Enum.Material.Neon, Transparency = 0.3 })
		Kit.tween(p, 0.28, { Transparency = 1 })
	end
end
ON["lark.turned"] = function(character)
	local blade = bladeOf(character)
	if blade then
		Kit.clashBurst(blade.Position)
		Kit.sound("parry", blade, 0.6, 1.2)
	end
end

State.fxHandlers.Echo = function(character: Model?, key: string, what: string, ...)
	if what == "note" then
		Hud.note((...))
		return
	end
	local root = rootOf(character)
	if not root then
		return -- (streamed out)
	end
	local f = if what == "cast" then CAST[key] else ON[key .. "." .. what]
	if what == "cast" and f then
		f(character, root, ...)
	elseif f then
		f(character, ...)
	end
end

-- Grafts (R6): the red barb flash on the blade before the effect, thorn sparks where it lands, the shard's line
State.fxHandlers.Graft = function(character: Model?, key: string, what: string, foe: any, off: Vector3?)
	local root = rootOf(character)
	if not root or not character then
		return
	end
	local RED = rgb(220, 30, 44)
	if what == "tell" then
		veil(character, RED, 0.25)
		Kit.sound("bone", root, 0.3, 1.6)
	elseif what == "shard" and off then
		local mid = foe + off / 2 + Vector3.new(0, -1, 0)
		Kit.tween(part(Vector3.new(0.25, 0.25, off.Magnitude), CFrame.lookAlong(mid, off), RED, 0.35, { Material = Enum.Material.Neon }), 0.33, { Transparency = 1 })
	else
		local at = rootOf(foe)
		if at then
			Kit.spark(at.Position, RED, if what == "twice" then 14 else 7, 18, 0.25)
		end
	end
end

return EchoFx
