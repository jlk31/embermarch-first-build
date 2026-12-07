--!strict
-- Downed (server)
-- Falling to nothing doesn't kill a player outright. They go down: a ragdoll bleeding out on the
-- ground. A player or a foe can grip them, a finishing rite each sword style performs its own way (Lifegraft
-- raises them). Left alone, they bleed out. Any body that dies falls as a ragdoll too.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DemoConfig = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("DemoConfig"))

local Downed = {}
Downed.fx = nil :: RemoteEvent?

local REACH = 8 -- how close you must be to grip

local function fireAll(...: any)
	if Downed.fx then
		Downed.fx:FireAllClients(...)
	end
end

local function parts(model: Model): { BasePart }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

local function living(model: Model?): (Humanoid?, BasePart?)
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid and root and humanoid.Health > 0 then
		return humanoid, root
	end
	return nil, nil
end

function Downed.isDown(model: Model?): boolean
	return model ~= nil and model:GetAttribute("Downed") == true
end

----- Ragdolls -----
-- every motor but the root's becomes a limited ball socket, and each limb gets a collider so it
-- lands on the ground instead of through it
function Downed.ragdoll(model: Model)
	if model:GetAttribute("Ragdoll") then
		return
	end
	model:SetAttribute("Ragdoll", true)
	for _, motor in model:GetDescendants() do
		if motor:IsA("Motor6D") and motor.Name ~= "RootJoint" and motor.Part0 and motor.Part1 then
			local a0 = Instance.new("Attachment")
			a0.Name = "RagA0"
			a0.CFrame = motor.C0
			a0.Parent = motor.Part0
			local a1 = Instance.new("Attachment")
			a1.Name = "RagA1"
			a1.CFrame = motor.C1
			a1.Parent = motor.Part1
			local socket = Instance.new("BallSocketConstraint")
			socket.Name = "Rag"
			socket.Attachment0 = a0
			socket.Attachment1 = a1
			socket.LimitsEnabled = true
			socket.UpperAngle = if motor.Name == "Neck" then 35 else 80
			socket.TwistLimitsEnabled = true
			socket.TwistLowerAngle = -35
			socket.TwistUpperAngle = 35
			socket.Parent = motor.Part0
			motor.Enabled = false
		end
	end
	local solid: { BasePart } = {}
	for _, name in { "Torso", "Head" } do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			table.insert(solid, p)
		end
	end
	for _, name in { "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
		local limb = model:FindFirstChild(name) :: BasePart?
		if limb then
			local collider = Instance.new("Part")
			collider.Name = "RagCollider"
			collider.Size = if name == "Head" then Vector3.new(1, 1, 1) else limb.Size * 0.9
			collider.Transparency = 1
			collider.Massless = true
			collider.CanQuery = false
			collider.CFrame = limb.CFrame
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = limb
			weld.Part1 = collider
			weld.Parent = collider
			collider.Parent = limb
			table.insert(solid, collider)
		end
	end
	-- the colliders overlap the torso and each other across the sockets: left to collide, they shove the
	-- body along the floor by themselves (it skates). Each pair is kept apart ("Rag": unragdoll clears them)
	for i = 1, #solid do
		for j = i + 1, #solid do
			local nc = Instance.new("NoCollisionConstraint")
			nc.Name = "Rag"
			nc.Part0 = solid[i]
			nc.Part1 = solid[j]
			nc.Parent = solid[i]
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid then
		humanoid.PlatformStand = true
		humanoid.AutoRotate = false
	end
	if root then
		root.CanCollide = false
		-- a player's own body stays theirs (server ownership lags their ragdoll and snaps it on revive)
		if not Players:GetPlayerFromCharacter(model) then
			pcall(function()
				root:SetNetworkOwner(nil)
			end)
		end
	end
	-- the body falls while it lies there. A nudge alone lets it settle
	-- (and sleep) balanced on its legs, so a brief torque tips the torso over
	local torso = model:FindFirstChild("Torso") :: BasePart?
	if torso and torso.CFrame.UpVector.Y > 0.6 then
		local pivot = Instance.new("Attachment")
		pivot.Name = "Topple"
		pivot.Parent = torso
		local spin = Instance.new("AngularVelocity")
		spin.Attachment0 = pivot
		spin.RelativeTo = Enum.ActuatorRelativeTo.World
		spin.AngularVelocity = torso.CFrame.RightVector * (if math.random() < 0.5 then -4 else 4) + torso.CFrame.LookVector * (math.random() - 0.5) * 2
		spin.MaxTorque = 6000
		spin.Parent = torso
		task.delay(0.45, function()
			pivot:Destroy()
			spin:Destroy()
		end)
	end
end

function Downed.unragdoll(model: Model)
	model:SetAttribute("Ragdoll", nil)
	for _, d in model:GetDescendants() do
		if d.Name == "Rag" or d.Name == "RagA0" or d.Name == "RagA1" or d.Name == "RagCollider" then
			d:Destroy()
		elseif d:IsA("Motor6D") then
			d.Enabled = true
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = false
		humanoid.AutoRotate = true
	end
	local player = Players:GetPlayerFromCharacter(model)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and player and not DemoConfig.SA then -- (SA: no client network ownership; the server owns every body)
		pcall(function()
			root:SetNetworkOwner(player)
		end)
	end
end

----- Going down -----
-- called instead of a killing blow; the body ragdolls and starts to bleed out (for seconds, or
-- the usual bleed-out)
function Downed.down(model: Model, seconds: number?)
	local humanoid = living(model)
	if not humanoid or Downed.isDown(model) then
		return
	end
	humanoid.Health = 1
	local token = (model:GetAttribute("DownToken") or 0) + 1
	model:SetAttribute("DownToken", token)
	model:SetAttribute("Downed", true)
	local bleed = seconds or DemoConfig.PLAYER.bleedOut
	model:SetAttribute("BleedEnd", workspace:GetServerTimeNow() + bleed)
	Downed.ragdoll(model)
	-- the tag lets every client (and anyone who streams the body in later) offer carry and grip
	CollectionService:AddTag(model, "DemoDowned")
	fireAll("Downed", model)
	if bleed == math.huge then
		return -- a training body: it lies there until someone grips it
	end
	task.spawn(function()
		-- (BleedEnd can be pushed on: Downed.pause)
		repeat
			task.wait(math.max(0.03, (model:GetAttribute("BleedEnd") or 0) - workspace:GetServerTimeNow()))
		until (model:GetAttribute("BleedEnd") or 0) <= workspace:GetServerTimeNow() or model:GetAttribute("DownToken") ~= token
		if model.Parent and model:GetAttribute("DownToken") == token and Downed.isDown(model) and not model:GetAttribute("GrippedBy") then
			Downed.finish(model)
		end
	end)
end

-- Ione's Bell: the bleed-out waits this long
function Downed.pause(model: Model, seconds: number)
	local ends = model:GetAttribute("BleedEnd")
	if Downed.isDown(model) and typeof(ends) == "number" and ends ~= math.huge then
		model:SetAttribute("BleedEnd", ends + seconds)
	end
end

-- the end of a downed body (bled out or gripped): it dies where it lies
function Downed.finish(model: Model)
	local carrier = model:GetAttribute("CarriedBy")
	if carrier then
		local player = Players:FindFirstChild(carrier)
		if player and player:IsA("Player") and player.Character then
			Downed.drop(player.Character)
		end
	end
	model:SetAttribute("Downed", nil)
	CollectionService:RemoveTag(model, "DemoDowned")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0
	end
end

-- back on their feet, with a little life (Lifegraft's doing)
function Downed.revive(model: Model)
	local carrier = model:GetAttribute("CarriedBy")
	if carrier then
		local player = Players:FindFirstChild(carrier)
		if player and player:IsA("Player") and player.Character then
			Downed.drop(player.Character)
		end
	end
	model:SetAttribute("Downed", nil)
	CollectionService:RemoveTag(model, "DemoDowned")
	model:SetAttribute("BleedEnd", nil)
	model:SetAttribute("GrippedBy", nil) -- (left set, the next downing could never be gripped nor bleed out)
	Downed.unragdoll(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = humanoid.MaxHealth * 0.35
	end
	fireAll("Revived", model)
end

----- Carrying -----
-- (carrying the downed is gone; this sets down whoever a body still carries, just in front of it, and is
-- harmless on one that carries no one)
function Downed.drop(bearer: Model)
	local torso = bearer:FindFirstChild("Torso") :: BasePart?
	local weld = torso and torso:FindFirstChild("CarryWeld") :: Weld?
	local body = weld and weld.Part1
	bearer:SetAttribute("Carrying", nil)
	if weld then
		weld:Destroy()
	end
	local target = body and body.Parent :: Model?
	if not target or not body or not torso then
		return
	end
	target:SetAttribute("CarriedBy", nil)
	for _, p in parts(target) do
		p.Massless = false
		p.CanCollide = p.Name == "RagCollider" or p.Name == "Torso" or p.Name == "Head"
	end
	-- (a player's body is never moved or taken over by the server: it lies where its owner's client has it)
	local own = Players:GetPlayerFromCharacter(target) ~= nil
	if not own then
		body.CFrame = torso.CFrame * CFrame.new(0, -1.2, -2.6) * CFrame.Angles(math.rad(-90), 0, 0)
	end
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and not own then
		root.CanCollide = false
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	fireAll("Dropped", bearer, target)
end

----- Gripping -----
-- the finishing rite: the gripper is set beside the body, performs their style's rite, and at its
-- stroke the downed body dies
function Downed.grip(gripper: Model, target: Model): boolean
	local _, root = living(gripper)
	local body = target:FindFirstChild("Torso") :: BasePart?
	if not root or not body or Downed.isDown(gripper) or gripper:GetAttribute("Carrying") or gripper:GetAttribute("Gripping") then
		return false
	end
	if not Downed.isDown(target) or target:GetAttribute("CarriedBy") or target:GetAttribute("GrippedBy") then
		return false
	end
	if (body.Position - root.Position).Magnitude > REACH then
		return false
	end
	-- (the gripper's sword style: a player's chosen Style, a foe's origin's)
	local owner = Players:GetPlayerFromCharacter(gripper)
	local style = DemoConfig.styleOf(gripper)
	local rite = DemoConfig.GRIPS[style] or DemoConfig.GRIPS.blade
	target:SetAttribute("GrippedBy", gripper.Name)
	gripper:SetAttribute("Gripping", target.Name)
	-- stand over the body, facing it
	local side = (root.Position - body.Position) * Vector3.new(1, 0, 1)
	side = if side.Magnitude > 0.1 then side.Unit else Vector3.new(1, 0, 0)
	local spot = Vector3.new(body.Position.X, root.Position.Y, body.Position.Z) + side * rite.distance
	local stand = CFrame.lookAt(spot, Vector3.new(body.Position.X, spot.Y, body.Position.Z))
	-- a player's body is their client's to move: it places itself (Fx 'Place')
	if owner and not DemoConfig.SA then -- (SA-J: on SA the server owns the body and places it itself)
		if Downed.fx then
			Downed.fx:FireClient(owner, "Place", stand)
		end
	else
		gripper:PivotTo(stand)
	end
	fireAll("Grip", gripper, target, style)
	task.delay(rite.strike, function()
		if not (target.Parent and Downed.isDown(target) and target:GetAttribute("GrippedBy") == gripper.Name) then
			return
		end
		if living(gripper) and not Downed.isDown(gripper) then
			fireAll("GripStrike", gripper, target, style)
			Downed.finish(target)
		else
			-- (a gripper killed or downed mid-rite lets go; a bleed that ran out meanwhile ends as it would have)
			target:SetAttribute("GrippedBy", nil)
			if workspace:GetServerTimeNow() >= (target:GetAttribute("BleedEnd") or math.huge) then
				Downed.finish(target)
			end
		end
	end)
	task.delay(rite.time, function()
		gripper:SetAttribute("Gripping", nil)
	end)
	return true
end

return Downed
