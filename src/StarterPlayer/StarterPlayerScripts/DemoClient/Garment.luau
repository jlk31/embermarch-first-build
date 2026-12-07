--!nonstrict
-- Garment
-- The moving pieces of a Blender garment (Outfit.garment): its skirt / tails, an apron, a cord's tail -
-- skinned MeshParts whose bone chains hang from the waist. The server welds the rigid pieces; each client
-- hangs the moving ones (as the body wears them: GarmentHood / GarmentApron / GarmentDye) on every body
-- with a Garment attribute and tags them "SmartBone", so only they sway (Deepwoken's way: the coat holds
-- its shape, the skirt moves). Leg colliders keyed to it, so a striding leg
-- pushes the cloth instead of passing through it. SmartBone itself is started by Cloak.
-- Container: StarterPlayerScripts.DemoClient

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Garment = {}

local folder = Instance.new("Folder")
folder.Name = "DemoGarments"
folder.Parent = workspace

local Outfit = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("Outfit"))
local Perf = require(script.Parent.Perf) -- (pass 27: which bodies' cloth swings, and what the frame costs)

type Worn = { pieces: { MeshPart }, sig: string, torso: BasePart, colliders: { BasePart }, at: Vector3?, speed: number, calm: number, chains: { any }, legs: { BasePart }, pushers: { any }, long: boolean }
local worn: { [Model]: Worn } = {}
local keys = 0

-- what this body wears, as one string: a change of garment, hood, apron or dye hangs it afresh
local function signature(model: Model): string
	return `{model:GetAttribute("Garment")}|{model:GetAttribute("GarmentHood")}|{model:GetAttribute("GarmentApron")}|{model:GetAttribute("GarmentDye")}|{model:GetAttribute("Sheathed")}`
end

-- the moving pieces this body wears (the skirt; the apron if it has one on; a cord's tail)
local function sources(model: Model): { MeshPart }
	local name = model:GetAttribute("Garment")
	local assets = ReplicatedStorage:FindFirstChild("Demo") and ReplicatedStorage.Demo:FindFirstChild("Assets")
	local set = name and assets and assets:FindFirstChild("Garments") and assets.Garments:FindFirstChild(name)
	local out = {}
	if set then
		local wear = { hood = model:GetAttribute("GarmentHood") == true, apron = model:GetAttribute("GarmentApron") == true }
		for _, p in set:GetChildren() do
			if p:IsA("MeshPart") and p:GetAttribute("Moving") and Outfit.wears(p, wear) then
				table.insert(out, p)
			end
		end
	end
	return out
end

-- (pass 14a) the legs under the cloth. SmartBone's leg colliders only hold the bone tips, so a striding or
-- seated knee still came out through the cloth between them: now each frame, after the sim, a leg lifts the
-- panel in front of (or behind) it far enough to stay inside, and the panel falls back as the leg goes.
-- Under an ankle-length robe the legs aren't drawn at all, so nothing ever shows through the flowing hem;
-- the robe still strides (its panels follow the knees, at a little over half the angle).
local MARGIN = 0.15 -- (studs of cloth kept between the leg and the panel)
local FALL = 3 -- (radians a second the lifted panel settles back by)
local CAP = math.rad(100)
local LONG = -2.9 -- (a hem this far under the torso's centre reaches the ankles)
local STRIDE = 0.55 -- (how far a long robe's panels follow the knees, the legs being hidden)
local NEAR = 90 -- (studs from the camera: past it nobody can see the knees)
local SAMPLES = {}
for _, x in { -0.5, 0, 0.5 } do
	for _, y in { 0.6, 0.2, -0.2, -0.6, -1 } do
		for _, z in { -0.5, 0.5 } do
			table.insert(SAMPLES, Vector3.new(x, y, z))
		end
	end
end

-- a moving piece's bone chains, measured as they hang at rest (from the asset), in the torso's space
local function chainsOf(src: MeshPart, piece: MeshPart)
	local offset = src:GetAttribute("Offset") :: CFrame
	local bottom = offset.Y - src.Size.Y / 2
	local function rest(b: Instance): Vector3
		local cf = (b :: Bone).CFrame
		local p = b.Parent
		while p and p:IsA("Bone") do
			cf = (p :: Bone).CFrame * cf
			p = p.Parent
		end
		return offset * cf.Position
	end
	local data = { sides = { [-1] = {}, [1] = {} }, long = bottom < LONG }
	for _, name in string.split(src:GetAttribute("Roots") or "", ",") do
		local srcRoot = src:FindFirstChild(name, true)
		local root = piece:FindFirstChild(name, true)
		local c1 = root and root:FindFirstChildOfClass("Bone")
		if srcRoot and c1 then
			local srcLast = srcRoot
			while srcLast:FindFirstChildOfClass("Bone") do
				srcLast = srcLast:FindFirstChildOfClass("Bone") :: Bone
			end
			local last = c1
			while last:FindFirstChildOfClass("Bone") do
				last = last:FindFirstChildOfClass("Bone") :: Bone
			end
			local rp, lp = rest(srcRoot), rest(srcLast)
			local side = if rp.Z < 0 then -1 else 1 -- (front, -Z, or back)
			table.insert(data.sides[side], { root = root, c1 = c1, last = last, x = rp.X, side = side, len = (rp - lp).Magnitude + math.max(lp.Y - bottom, 0) + 0.1, held = 0, need = 0 })
		end
	end
	for _, list in data.sides do
		table.sort(list, function(a, b)
			return a.x < b.x
		end)
	end
	return data
end

local function showLegs(w: Worn)
	for _, leg in w.legs do
		leg.LocalTransparencyModifier = if w.torso.Parent then w.torso.LocalTransparencyModifier else 0
	end
end

local function destroy(model: Model)
	local w = worn[model]
	if not w then
		return
	end
	worn[model] = nil
	Perf.unsway(w.pieces)
	showLegs(w)
	for _, p in w.pieces do
		p:Destroy()
	end
	for _, p in w.colliders do
		p:Destroy()
	end
end

local function create(model: Model)
	destroy(model)
	local srcs = sources(model)
	local torso = model:FindFirstChild("Torso") :: BasePart?
	if #srcs == 0 or not torso then
		return
	end
	-- (their bones can still be replicating just after joining: SmartBone without its roots hangs stiff for good)
	for _, src in srcs do
		for _, root in string.split(src:GetAttribute("Roots") or "", ",") do
			if root ~= "" and not src:FindFirstChild(root, true) then
				return
			end
		end
	end
	local dye = model:GetAttribute("GarmentDye")
	local pieces = {}
	local chains = {}
	local long = false
	for _, src in srcs do
		local offset = src:GetAttribute("Offset") :: CFrame
		local piece = src:Clone()
		Outfit.dyed(piece, if typeof(dye) == "Color3" then dye else nil)
		piece.CFrame = torso.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0 = torso
		weld.Part1 = piece
		weld.C0 = offset
		weld.Parent = piece
		piece:SetAttribute("WindBase", piece:GetAttribute("WindInfluence") or 0.25)
		table.insert(pieces, piece)
		local data = chainsOf(src, piece)
		long = long or data.long
		table.insert(chains, data)
	end
	keys += 1
	local key = "Garment" .. keys
	local colliders = {}
	-- colliders keyed to this body's cloth, riding what they're welded to: the legs (a stride pushes the cloth
	-- instead of poking through it) and a sheathed blade (the scabbard lifts the skirt aside)
	local function collider(on: BasePart, size: Vector3)
		local p = Instance.new("Part")
		p.Name = "GarmentCollider"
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
	end
	for _, legName in { "Left Leg", "Right Leg" } do
		local leg = model:FindFirstChild(legName) :: BasePart?
		if leg then
			collider(leg, leg.Size * Vector3.new(1.05, 1, 1.05))
		end
	end
	local held = model:FindFirstChild("Weapon")
	local blade = held and held:FindFirstChild("Blade") :: BasePart?
	if blade and model:GetAttribute("Sheathed") then
		collider(blade, blade.Size + Vector3.new(0.2, 0, 0.2))
	end
	for _, piece in pieces do
		piece:SetAttribute("ColliderKey", key)
		piece.Parent = folder
	end
	Perf.sway(pieces, model, pieces) -- (pass 27: Perf tags the nearest bodies' cloth "SmartBone"; the rest hang still)
	local legs = {}
	for _, legName in { "Left Leg", "Right Leg" } do
		local leg = model:FindFirstChild(legName)
		if leg and leg:IsA("BasePart") then
			table.insert(legs, leg)
		end
	end
	-- (what lifts the cloth: the legs, and a blade worn at the hip, along its length)
	local pushers = {}
	for _, leg in legs do
		table.insert(pushers, { part = leg, at = SAMPLES })
	end
	if blade and model:GetAttribute("Sheathed") then
		local s = blade.Size
		local axis = if s.Y >= s.X and s.Y >= s.Z then Vector3.yAxis elseif s.X >= s.Z then Vector3.xAxis else Vector3.zAxis
		local half = math.max(s.X, s.Y, s.Z) / 2
		local at = {}
		for i = -2, 2 do
			table.insert(at, axis * (half * i / 2))
		end
		table.insert(pushers, { part = blade, at = at })
	end
	worn[model] = { pieces = pieces, sig = signature(model), torso = torso, colliders = colliders, speed = 0, calm = 1, chains = chains, legs = legs, pushers = pushers, long = long }
end

local function scan()
	local seen = {}
	local pools = { workspace:GetChildren() }
	for _, name in { "DemoRuntime" } do
		local holder = workspace:FindFirstChild(name)
		if holder then
			table.insert(pools, holder:GetChildren())
		end
	end
	for _, pool in pools do
		for _, model in pool do
			if model:IsA("Model") and model:GetAttribute("Garment") and not model:GetAttribute("Dead") then
				seen[model] = true
				local w = worn[model]
				if not w or w.sig ~= signature(model) or not w.pieces[1].Parent or w.torso ~= model:FindFirstChild("Torso") then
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
Perf.hook("Garment", RunService.Heartbeat, function(dt)
	local now = os.clock()
	if now - last > 0.25 then
		last = now
		scan()
	end
	local reset = {}
	for model, w in worn do
		local at = w.torso.Position
		-- a teleport would fling the chains across the map: hang it fresh (as with the capes: only a jump past
		-- what its speed covers, or a new Arrival; a Petalstep must not rebuild it)
		local arrival = model:GetAttribute("Arrival")
		if not w.at then
			w.arrival = arrival
		elseif arrival ~= w.arrival or (at - w.at).Magnitude > math.max(25, w.torso.AssemblyLinearVelocity.Magnitude * dt * 3) then
			table.insert(reset, model)
			continue
		end
		-- as with the capes: the breeze stirs it standing, gravity and damping carry it running
		local speed = if w.at then (at - w.at).Magnitude / math.max(dt, 1e-3) else 0
		w.at = at
		w.speed += (speed - w.speed) * math.min(dt * 6, 1)
		local calm = math.round(math.clamp(1 - (w.speed - 1) / 4, 0, 1) * 10) / 10
		if calm ~= w.calm then
			w.calm = calm
			for _, p in w.pieces do
				p:SetAttribute("WindInfluence", (p:GetAttribute("WindBase") or 0.25) * calm)
			end
		end
		local ltm = w.torso.LocalTransparencyModifier
		if ltm ~= w.ltm then -- (only when it changes: a write to every piece of every body each frame added up)
			w.ltm = ltm
			for _, p in w.pieces do
				p.LocalTransparencyModifier = ltm
			end
		end
		if w.long then
			for _, leg in w.legs do
				leg.LocalTransparencyModifier = 1
			end
		end
	end
	for _, model in reset do
		create(model)
	end
end)

-- after the sim (SmartBone writes on Heartbeat), before the frame is drawn: no knee through the cloth
Perf.hook("Garment knees", RunService.RenderStepped, function(dt)
	local camPos = workspace.CurrentCamera.CFrame.Position
	for _, w in worn do
		local T = w.torso.CFrame
		if (T.Position - camPos).Magnitude > NEAR or not Perf.swaying(w.pieces) then
			continue -- (cloth that hangs still has no knee to keep inside it)
		end
		for _, data in w.chains do
			local k = if data.long then STRIDE else 1
			for _, list in data.sides do
				for _, c in list do
					c.need = 0
				end
			end
			for _, src in w.pushers do
				local L = src.part.CFrame
				for _, s in src.at do
					local p = T:PointToObjectSpace(L * s)
					for side, list in data.sides do
						local n = #list
						if n == 0 then
							continue
						end
						-- the chains either side of the point carry the cloth across it: both must clear it
						local a, b
						if p.X <= list[1].x then
							a = list[1]
						elseif p.X >= list[n].x then
							a = list[n]
						else
							for i = 1, n - 1 do
								if p.X <= list[i + 1].x then
									a, b = list[i], list[i + 1]
									break
								end
							end
						end
						for _, c in { a, b } do
							local wv = T:PointToObjectSpace(c.root.WorldPosition)
							local o, d = side * (p.Z - wv.Z), wv.Y - p.Y
							local r = math.sqrt(o * o + d * d)
							if d > 0.05 and r > 0.05 and r < c.len then
								c.need = math.max(c.need, math.atan2(o, d) + math.asin(math.min(MARGIN / r, 0.95)))
							end
						end
					end
				end
			end
			for _, list in data.sides do
				for _, c in list do
					local wp = c.root.WorldPosition
					local wv, lp = T:PointToObjectSpace(wp), T:PointToObjectSpace(c.last.WorldPosition)
					local cur = math.atan2(c.side * (lp.Z - wv.Z), wv.Y - lp.Y)
					c.held = math.min(math.max(c.need * k, c.held - dt * FALL), CAP)
					local push = c.held - cur
					if push > 1e-3 then
						c.c1.WorldCFrame = CFrame.new(wp) * CFrame.fromAxisAngle(T.XVector, -c.side * push) * CFrame.new(-wp) * c.c1.WorldCFrame
					end
				end
			end
		end
	end
end)

return Garment
