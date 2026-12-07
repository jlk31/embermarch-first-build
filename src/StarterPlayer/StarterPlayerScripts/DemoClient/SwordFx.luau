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

----- hits (everyone sees these) -----
State.fxRemote.OnClientEvent:Connect(function(kind, model, amount, hitKind, by, art)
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
	local function watchHeld(held: Instance)
		if held.Name ~= "Weapon" then
			return
		end
		local blade = held:FindFirstChild("Blade")
		if blade then
			watchBlade(character, blade)
		end
		held.ChildAdded:Connect(function(child)
			if child.Name == "Blade" then
				watchBlade(character, child)
			end
		end)
	end
	local held = character:FindFirstChild("Weapon")
	if held then
		watchHeld(held)
	end
	character.ChildAdded:Connect(watchHeld)
end

if player.Character then
	watchCharacter(player.Character)
end
player.CharacterAdded:Connect(watchCharacter)

return SwordFx
