--!nonstrict
-- Cloak
-- Dynamic capes, the SmartBone way: a rigged, textured MeshPart (bone chains hanging from the collar)
-- welded to the torso of anyone with a Cloak attribute and tagged "SmartBone", so SmartBone simulates
-- it on this client. Same API as the old wedge cloth (watch / holdFor / release) and the same
-- attributes (Cloak, CloakColor), so the crypt previews, the awakening and the binding drive it unchanged.
-- DemoConfig.CAPES (ReplicatedStorage.Demo.CapeKit) maps each Cloak name to an asset in
-- ReplicatedStorage.Demo.Assets.Capes. The Caldrell standard is painted into the royal and Varek
-- textures, so it bends with the cloth.
-- What keeps the cloth smooth lives on the asset's bones (set when the assets were built):
--   XAxisLimits  each chain stays between its neighbours, so columns never cross or bunch up
--   ZAxisLimits  the cloth never passes into the back
--   YAxisLimits  hems stop at the feet and pool behind instead of sinking into the ground
--   RotationLimit 40 degrees per bone, so the cloth curves instead of kinking
-- plus two leg colliders added here, so a striding leg pushes the cloth instead of poking through it.
-- Container: StarterPlayerScripts.DemoClient

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local DemoConfig = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("DemoConfig"))
-- (SmartBone may not be in this place yet: without it the capes and skirts still hang, they just don't swing)
local smartBoneModule = ReplicatedStorage:WaitForChild("SmartBone", 5)
local SmartBone = if smartBoneModule then require(smartBoneModule) else nil
local Perf = require(script.Parent.Perf) -- (pass 27: which bodies' cloth swings, and what the frame costs)

local Cloak = {}

local DEFAULT_TINT = Color3.fromRGB(110, 96, 78)
-- the capes are modelled around the top of the torso (their Collar bone sits at its centre);
-- the importer turned them 180 degrees about Y
local COLLAR = CFrame.new(0, 1, 0) * CFrame.Angles(0, math.pi, 0)
local BLADE_PAD = Vector3.new(0.25, 0, 0.25)

local folder = Instance.new("Folder")
folder.Name = "DemoCapes"
folder.Parent = workspace

type Worn = { cape: MeshPart, kind: string, color: any, tattered: boolean, torso: BasePart, colliders: { BasePart }, blade: BasePart?, bladeBox: BasePart?, at: Vector3?, speed: number, calm: number, wind: number }
local worn: { [Model]: Worn } = {}
local hold: { [Model]: boolean } = {}
local extra: { [Model]: boolean } = {}
local keys = 0

if SmartBone then
	SmartBone.Start()
else
	warn("[Cloak] ReplicatedStorage.SmartBone is missing: cloth hangs still")
end

function Cloak.watch(model: Model)
	extra[model] = true
end

local function capes(): Instance?
	local demo = ReplicatedStorage:FindFirstChild("Demo")
	local assets = demo and demo:FindFirstChild("Assets")
	return assets and assets:FindFirstChild("Capes")
end

local function bladeOf(model: Model): BasePart?
	local held = model:FindFirstChild("Weapon")
	return held and held:FindFirstChild("Blade") :: BasePart?
end

local function destroy(character: Model)
	local w = worn[character]
	if not w then
		return
	end
	worn[character] = nil
	Perf.unsway(w.cape)
	w.cape:Destroy()
	for _, p in w.colliders do
		p:Destroy()
	end
end

local function create(character: Model)
	destroy(character)
	local kind = character:GetAttribute("Cloak")
	local spec = kind and DemoConfig.CAPES and DemoConfig.CAPES[kind]
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local source = spec and capes() and capes():FindFirstChild(spec.asset)
	if not spec or not torso or not source then
		return
	end
	-- (just after joining, a cape's bones can still be on their way to this client: wait for them (the
	-- scan comes back in a moment), or SmartBone loads it without its roots and it hangs stiff for good)
	for _, root in string.split(source:GetAttribute("Roots") or "", ",") do
		if root ~= "" and not source:FindFirstChild(root, true) then
			return
		end
	end
	local cape = source:Clone() :: MeshPart
	cape.Name = "Cape"
	local color = character:GetAttribute("CloakColor")
	-- past the first death the cloth is worn: dirt up from the hem, tears through it (Outfit.weather sets
	-- CloakWorn; each asset keeps that look in its Worn folder). It cuts its holes with alpha (AlphaMode
	-- Transparency), so the colour Overlay let show through comes from its tint instead
	local tattered = character:GetAttribute("CloakWorn") == true
	local wornLook = if tattered then cape:FindFirstChild("WornLook", true) :: SurfaceAppearance? else nil
	if wornLook then
		local own = cape:FindFirstChildOfClass("SurfaceAppearance")
		if own then
			own:Destroy()
		end
		wornLook.Parent = cape
	end
	if not spec.fixed then
		-- the cloth is see-through detail (SurfaceAppearance Overlay) over this colour
		cape.Color = if typeof(color) == "Color3" then color else DEFAULT_TINT
		if wornLook then
			wornLook.Color = cape.Color
		end
	end
	local collar = cape:GetAttribute("Collar")
	local offset = COLLAR * CFrame.new(-(if typeof(collar) == "Vector3" then collar else Vector3.zero))
	cape.CFrame = torso.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = torso
	weld.Part1 = cape
	weld.C0 = offset
	weld.Parent = cape
	-- colliders, keyed to this cape only, riding what they're welded to: the legs (a striding leg pushes
	-- the cloth instead of poking through it), the blade and the shield (a sword at the hip or a shield on
	-- the back lifts the cloth instead of passing through it)
	keys += 1
	local key = "Cape" .. keys
	local colliders = {}
	local function collider(on: BasePart, size: Vector3): BasePart
		local p = Instance.new("Part")
		p.Name = "CapeCollider"
		p.Size = size
		p.Transparency = 1
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = on.CFrame
		local lw = Instance.new("Weld")
		lw.Part0 = on
		lw.Part1 = p
		lw.Parent = p
		p:SetAttribute("ColliderKey", key)
		p.Parent = folder
		CollectionService:AddTag(p, "SmartCollider")
		table.insert(colliders, p)
		return p
	end
	for _, legName in { "Left Leg", "Right Leg" } do
		local leg = character:FindFirstChild(legName) :: BasePart?
		if leg then
			collider(leg, leg.Size * Vector3.new(0.9, 1, 0.9))
		end
	end
	local blade = bladeOf(character)
	local bladeBox = blade and collider(blade, blade.Size + BLADE_PAD)
	local held = character:FindFirstChild("Weapon")
	local shield = held and held:FindFirstChild("Shield") :: BasePart?
	if shield then
		collider(shield, shield.Size + Vector3.new(0.1, 0.1, 0.1))
	end
	cape:SetAttribute("ColliderKey", key)
	cape.Parent = folder
	Perf.sway(cape, character, { cape }) -- (pass 27: Perf tags it "SmartBone" while it's among the nearest; SmartBone reads the Roots / Damping / ... attributes the asset carries)
	worn[character] = { cape = cape, kind = kind, color = color, tattered = tattered, torso = torso, colliders = colliders, blade = blade, bladeBox = bladeBox, speed = 0, calm = 1, wind = cape:GetAttribute("WindInfluence") or 1 }
end

function Cloak.holdFor(character: Model)
	hold[character] = true
	destroy(character)
end

function Cloak.release(character: Model)
	hold[character] = nil
	if character:GetAttribute("Cloak") then
		create(character)
	end
end

local function wanted(model: Instance): boolean
	return model:IsA("Model") and model:GetAttribute("Cloak") ~= nil and not hold[model] and not model:GetAttribute("Dead")
end

local function scan()
	local seen = {}
	local pools = { workspace:GetChildren() }
	local runtime = workspace:FindFirstChild("DemoRuntime")
	if runtime then
		table.insert(pools, runtime:GetChildren())
	end
	local previews = {}
	for model in extra do
		if model.Parent then
			table.insert(previews, model)
		else
			extra[model] = nil
		end
	end
	table.insert(pools, previews)
	for _, pool in pools do
		for _, model in pool do
			if wanted(model) then
				seen[model] = true
				local w = worn[model]
				if not w or w.kind ~= model:GetAttribute("Cloak") or w.color ~= model:GetAttribute("CloakColor") or w.tattered ~= (model:GetAttribute("CloakWorn") == true) or not w.cape.Parent or w.torso ~= model:FindFirstChild("Torso") or w.blade ~= bladeOf(model) then
					create(model)
				end
			end
		end
	end
	for model in worn do
		if not seen[model] then
			destroy(model)
		end
	end
end

local last = 0
Perf.hook("Cloak", RunService.Heartbeat, function(dt)
	local now = os.clock()
	if now - last > 0.25 then
		last = now
		scan()
	end
	local reset = {}
	for model, w in worn do
		local torso = w.torso
		-- a teleport (respawn, cutscene, fast travel) would fling the chains across the map: start the cape fresh.
		-- (Only a jump well past what its own speed covers, or a new Arrival: a Petalstep's 16 studs, or a hitch
		-- at sprint speed, must not rebuild the chains)
		local at = torso.Position
		local arrival = model:GetAttribute("Arrival")
		if not w.at then
			w.arrival = arrival
		elseif arrival ~= w.arrival or (at - w.at).Magnitude > math.max(25, torso.AssemblyLinearVelocity.Magnitude * dt * 3) then
			table.insert(reset, model)
			continue
		end
		-- SmartBone multiplies its wind ~50x once the cloth moves, always along the world wind direction, so a
		-- running cape would stream sideways: let the wind die off as the wearer picks up speed (it reads the
		-- attribute live) and leave running to gravity, damping and inertia
		local speed = if w.at then (at - w.at).Magnitude / math.max(dt, 1e-3) else 0
		w.at = at
		w.speed += (speed - w.speed) * math.min(dt * 6, 1)
		local calm = math.round(math.clamp(1 - (w.speed - 1) / 4, 0, 1) * 10) / 10
		if calm ~= w.calm then
			w.calm = calm
			w.cape:SetAttribute("WindInfluence", w.wind * calm)
		end
		local hidden = (torso.Transparency >= 1 and torso:GetAttribute("HiddenBy") == nil) or torso.LocalTransparencyModifier >= 1
		w.cape.LocalTransparencyModifier = if hidden then 1 else 0
		if w.bladeBox and w.blade then
			-- (a jewel-bearer's put-away blade stays in the hand, hidden: its box mustn't lift the cloth)
			local away = model:GetAttribute("Thorned") == true and model:GetAttribute("Sheathed") == true
			local size = if away then Vector3.one * 0.05 else w.blade.Size + BLADE_PAD
			if w.bladeBox.Size ~= size then
				w.bladeBox.Size = size
			end
		end
	end
	for _, model in reset do
		create(model)
	end
end)

return Cloak
