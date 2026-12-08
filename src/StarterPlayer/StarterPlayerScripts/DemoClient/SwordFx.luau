--!nonstrict
-- SwordFx
-- The kit swords' effects, driven by what the demo already broadcasts (no new remotes):
--   draw   the local blade appears in the character's Weapon folder -> a thorn blade's aura flares
--   swing  the Controller lights the blade's Trail -> glints / embers flick off the edge
--   hit    the server's "Damage" fx (victim, amount, kind, by) -> sparks at the struck body; a thorn
--          blade tears vines up out of the ground round the victim (bigger on crits and ripostes)
-- Reads DemoConfig.SWORD_VFX[weapon.vfx] (see ReplicatedStorage.Demo.SwordKit). Vines come from the
-- demo's own Vines module, so they match the Binding's thorns everywhere else.
-- Boot requires this once:  require(modules.SwordFx)
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DemoConfig = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("DemoConfig"))
local PALETTE = require(ReplicatedStorage.Demo:WaitForChild("Thorn")).PALETTE
local LIGHT = DemoConfig.FX.light -- (P8b: the effect light limits)
local State = require(script.Parent.State)
local Vines = require(script.Parent.Vines)
local Kit = require(script.Parent.Kit)

local SwordFx = {}
local player = Players.LocalPlayer
local DIRT = Color3.fromRGB(70, 58, 48)
local SPARK = Kit.ART.flare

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

----- sparks -----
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
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0, 1)
	e.Lifetime = NumberRange.new(0.25, 0.55)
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
	light.Range = 9
	light.Brightness = 0
	light.Parent = root
	TweenService:Create(light, TweenInfo.new(0.12), { Brightness = math.min(2.5, LIGHT.brightness) }):Play()
	task.delay(0.15, function()
		TweenService:Create(light, TweenInfo.new(spec.hold), { Brightness = 0 }):Play()
		task.delay(spec.hold + 0.1, function()
			light:Destroy()
		end)
	end)
end

----- each sword's own trail (sword final pass 12-08; critic must-do 4) -----
-- thin, tapered, half-clear, 0.08-0.15 s: it draws the arc and never covers the body. Then the Star tier on top:
-- T2 (Star 3-4) an ember edge, T3 (5-6) the Nature's colour and the eyes alight on lock-on, T4 (7-8) starlight
local SwordSets = require(ReplicatedStorage.Demo:WaitForChild("SwordSets"))
local SwordPath = require(ReplicatedStorage.Demo:WaitForChild("SwordPath"))
local Thorn = require(ReplicatedStorage.Demo:WaitForChild("Thorn"))
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
SwordFx.TRAIL = {
	LS = { a = rgb(236, 242, 252), b = rgb(150, 164, 190), life = 0.12, w0 = 1, w1 = 0.25, t0 = 0.35 }, -- white steel
	MW = { a = rgb(255, 196, 98), b = rgb(196, 112, 36), life = 0.14, w0 = 1, w1 = 0.35, t0 = 0.3 }, -- the amber wheel
	TW = { a = rgb(255, 196, 98), b = PALETTE.vein, life = 0.14, w0 = 1, w1 = 0.3, t0 = 0.3, thorn = true },
	FW = { a = rgb(110, 228, 214), b = rgb(30, 128, 140), life = 0.09, w0 = 0.55, w1 = 0.05, t0 = 0.4 }, -- thin teal flicks
	BF = { a = rgb(110, 228, 214), b = PALETTE.vein, life = 0.09, w0 = 0.55, w1 = 0.05, t0 = 0.4, thorn = true },
	RF = { a = rgb(255, 132, 56), b = rgb(140, 36, 18), life = 0.15, w0 = 1, w1 = 0.5, t0 = 0.25 }, -- heavy ember
	RB = { a = rgb(255, 132, 56), b = PALETTE.vein, life = 0.15, w0 = 1, w1 = 0.5, t0 = 0.25, thorn = true },
	GS = { a = rgb(206, 200, 194), b = rgb(110, 104, 98), life = 0.15, w0 = 1, w1 = 0.7, t0 = 0.45, dust = true }, -- wide ash smear
	SS = { a = rgb(214, 160, 86), b = rgb(130, 84, 38), life = 0.08, w0 = 0.8, w1 = 0.2, t0 = 0.3 }, -- short bronze arcs
	SR = { a = rgb(230, 58, 54), b = rgb(110, 18, 18), life = 0.1, w0 = 0.45, w1 = 0.05, t0 = 0.3, twin = true }, -- twin thin red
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
-- dress a blade's Trail for its sword and its holder's tier (a sword with no set of its own keeps what it had)
function SwordFx.style(trail: Trail, character: Model)
	local s = SwordFx.TRAIL[pfxOf(character) or ""]
	if not s then
		return
	end
	local owner = ownerOf(character)
	local tier = if owner and not SwordSets.magic(owner) then SwordFx.tier(owner) else 1
	local a, b = s.a, s.b
	if tier == 3 then
		b = Thorn.NATURE[Thorn.natureKey(character, owner)].petal -- (the Nature's own colour runs down the trail)
	elseif tier >= 4 then
		a, b = rgb(255, 246, 214), rgb(255, 214, 120) -- (starlight)
	end
	local keys = { ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(1, b) }
	if tier >= 2 then -- (the ember edge from T2 up: the leading edge burns)
		keys = { ColorSequenceKeypoint.new(0, Kit.C.EMBER), ColorSequenceKeypoint.new(0.18, a), ColorSequenceKeypoint.new(1, b) }
	end
	trail.Color = ColorSequence.new(keys)
	trail.Lifetime = s.life
	trail.WidthScale = NumberSequence.new(s.w0, s.w1)
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, s.t0), NumberSequenceKeypoint.new(0.6, 0.7), NumberSequenceKeypoint.new(1, 1) })
	trail.LightEmission = if tier >= 4 then 1 else 0.6
	trail.Texture = if tier >= 4 then "rbxasset://textures/particles/sparkles_main.dds" else ""
	trail.TextureMode = Enum.TextureMode.Wrap
	trail.TextureLength = 1.5
	trail.FaceCamera = false
	trail.MinLength = 0.05
	trail:SetAttribute("SwordStyle", true)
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
	top.Position, bottom.Position = Vector3.new(0, off.Size.Y * 0.45, 0), Vector3.new(0, off.Size.Y * 0.05, 0)
	top.Parent, bottom.Parent = off, off
	local t = trail:Clone()
	t.Name = "TwinTrail"
	t.Attachment0, t.Attachment1 = top, bottom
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
	local t = blade:FindFirstChildOfClass("Trail")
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
	if not t:GetAttribute("SwordStyle") then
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
function SwordFx.flick(character: Model)
	local t = trailOf(character)
	if not t then
		return
	end
	t.Enabled = true
	task.delay(0.2, function()
		t.Enabled = false
	end)
end

----- Star 8: the perfect parry's star-glint, a gold crescent thrown back at the one who swung (everyone sees it) -----
local function crescent(from: Vector3, to: Vector3)
	local dir = to - from
	if dir.Magnitude < 0.5 then
		return
	end
	local host = Instance.new("Part")
	host.Anchored, host.CanCollide, host.CanQuery, host.CanTouch, host.Transparency = true, false, false, false, 1
	host.Size = Vector3.one * 0.2
	host.CFrame = CFrame.lookAt(from, to)
	host.Parent = folder
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(-1.6, 0, 0), Vector3.new(1.6, 0, 0)
	a0.Parent, a1.Parent = host, host
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.CurveSize0, beam.CurveSize1 = -1.4, 1.4 -- (bowed toward its flight: a crescent, horns back)
	beam.Width0, beam.Width1 = 0.05, 0.05
	beam.Segments = 16
	beam.FaceCamera = true
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Kit.C.GOLD)
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.9) })
	beam.Parent = host
	local mid = Instance.new("Beam") -- (the thick middle of the crescent)
	mid.Attachment0, mid.Attachment1 = a0, a1
	mid.CurveSize0, mid.CurveSize1 = -1.4, 1.4
	mid.Width0, mid.Width1, mid.Segments, mid.FaceCamera = 0.45, 0.45, 16, true
	mid.LightEmission, mid.LightInfluence = 1, 0
	mid.Color = beam.Color
	mid.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(1, 1) })
	mid.Parent = host
	Kit.flash(from, Kit.C.GOLD, 3, 10, 0.3)
	Kit.sound("ring", nil, 0.5, 1.8)
	animate(0.22, function(k)
		host.CFrame = CFrame.lookAt(from + dir * k, to + dir)
		if k >= 1 then
			sparks(to, Kit.C.GOLD, 14, 10, 0.16)
			host:Destroy()
		end
	end)
end

----- hits (everyone sees these) -----
State.fxRemote.OnClientEvent:Connect(function(kind, model, amount, hitKind, by, art)
	if kind == "Parry" and typeof(model) == "Instance" and typeof(amount) == "Instance" then
		local owner = ownerOf(model)
		if owner and not SwordSets.magic(owner) and SwordPath.realm(owner) >= SwordSets.GLINT.from then
			local a = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			local b = amount:FindFirstChild("HumanoidRootPart") or amount:FindFirstChild("Torso")
			if a and b and b:IsA("BasePart") then
				crescent(a.Position + Vector3.new(0, 1, 0), b.Position + Vector3.new(0, 0.5, 0))
			end
		end
		return
	end
	local from = nil
	if kind == "Damage" and not art and typeof(by) == "number" then
		local attacker = Players:GetPlayerByUserId(by)
		from = attacker and attacker.Character
	elseif kind == "Hurt" and typeof(amount) == "Instance" then
		from = amount -- (a player struck: Hurt(victim, attacker, damage), PvP included)
	end
	if not from or typeof(model) ~= "Instance" then
		return
	end
	local weapon, vfx = weaponOf(from)
	if not vfx then
		return
	end
	local root = model:FindFirstChild("Torso") or model:FindFirstChild("HumanoidRootPart")
	if root then
		sparks(root, vfx.sparkColor, vfx.hitSparks, 9, 0.22)
	end
	if vfx.thornBurst then
		SwordFx.thornBurst(model, if hitKind == "crit" and vfx.thornBurstHeavy then vfx.thornBurstHeavy else vfx.thornBurst)
	end
end)

----- the local blade: draw flare and swing glints -----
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
		sparks(blade, vfx.sparkColor, 12, 4, 0.16)
	end
	-- the Controller enables the Trail for every swing; glints come off the edge with it
	local function hook(trail: Instance)
		if trail:IsA("Trail") then
			trail:GetPropertyChangedSignal("Enabled"):Connect(function()
				if trail.Enabled then
					sparks(blade, vfx.sparkColor, vfx.swingSparks, 6, 0.14)
					local s = SwordFx.TRAIL[pfxOf(character) or ""]
					if s and s.thorn then -- (a thorn form's swing sheds the vein's sparks)
						sparks(blade, PALETTE.vein, 5, 5, 0.12)
					end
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
	-- (sword final pass) every blade this body takes up wears its sword's trail; the Greatsword's blow kicks dust
	local function dressed(blade: BasePart)
		task.spawn(function()
			local t = trailOf(character)
			if t and SwordFx.TRAIL[pfxOf(character) or ""] and SwordFx.TRAIL[pfxOf(character)].dust then
				t:GetPropertyChangedSignal("Enabled"):Connect(function()
					if not t.Enabled and blade.Parent then
						local tip = blade:FindFirstChild("TrailTop") :: Attachment?
						if tip then
							Kit.puff(ground(tip.WorldPosition) + Vector3.new(0, 0.3, 0), Kit.C.ASH, 6, 1)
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

----- T3+: the eyes alight while you hold a lock-on (your own body) -----
do
	local CameraRig = require(script.Parent.CameraRig) :: any
	local lit: { BasePart } = {}
	RunService.Heartbeat:Connect(function()
		local c = player.Character
		local want = c ~= nil and CameraRig.lockTarget ~= nil and not SwordSets.magic(player) and SwordFx.tier(player) >= 3 and pfxOf(c) ~= nil
		if want and #lit == 0 then
			local head = c:FindFirstChild("Head") :: BasePart?
			if head then
				local tint = Thorn.NATURE[Thorn.natureKey(c, player)].petal
				for _, x in { -0.2, 0.2 } do
					local p = Instance.new("Part")
					p.Name = "LockEye"
					p.Size = Vector3.new(0.12, 0.06, 0.05)
					p.Material = Enum.Material.Neon
					p.Color = tint
					p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = false, false, false, false, true
					p.CFrame = head.CFrame * CFrame.new(x, 0.12, -0.6)
					local w = Instance.new("WeldConstraint")
					w.Part0, w.Part1 = head, p
					w.Parent = p
					p.Parent = c
					table.insert(lit, p)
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

return SwordFx
