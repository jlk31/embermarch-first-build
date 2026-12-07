--!nonstrict
-- CameraRig
-- Over-the-shoulder third person with shift-lock always on: the mouse is captured and the body
-- turns with the camera. Any open screen (character sheet, dialogue, menus) frees the mouse.
-- Also: which shoulder (a setting), soft lock-on that steers the camera toward a target,
-- and trauma-based camera shake. The view sits well off the shoulder, toed in so its line meets your
-- body's a few dozen studs out, and trails your motion a touch so movement feels carried. Those
-- extra turns are taken back out before Roblox's camera updates, so they never accumulate.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local State = require(script.Parent.State)
local Demo = game:GetService("ReplicatedStorage"):WaitForChild("Demo")
local DemoConfig = require(Demo:WaitForChild("DemoConfig"))
local FightSim = require(Demo:WaitForChild("FightSim")) -- (SA4: the facing goes through the step)

local CameraRig = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

CameraRig.lockTarget = nil :: Model?
CameraRig.faceOverride = nil :: Vector3? -- a direction the body faces instead of the camera (dodges)
CameraRig.turnFreeze = false -- while true the body keeps its heading (committed swings)
CameraRig.crouch = 0 -- studs the view drops (slides)
CameraRig.lift = Vector3.zero -- (pass 20b) a world-space push for the view's focus: off a wall you're running up
CameraRig.steer = nil :: Vector3? -- (pass 20b) a point the view eases round to look at (up the wall, along the run)
local lift = Vector3.zero

local SHOULDER = Vector3.new(3, 0.6, 0)
local TOE_IN = math.rad(4) -- turned in toward the body's line
local applied = CFrame.identity -- rotation added after the camera module ran last frame
-- (BookView) the turn in the camera's CFrame now: a view saved and put back later must drop it, or the undo never sees it
function CameraRig.addedTurn(): CFrame
	return applied
end
local trail = Vector3.zero
local moved = Vector3.zero -- the body's velocity, smoothed (movers switch it in one frame)
local trauma = 0
local offset = Vector3.zero
local punch = 0
local kickP, kickV = Vector3.zero, Vector3.zero
local eased = nil :: number? -- the view's distance to its focus, eased in when the occlusion popper cuts it short
local sideRay = RaycastParams.new()
sideRay.FilterType = Enum.RaycastFilterType.Exclude
sideRay.RespectCanCollide = true

-- (pass 13c) a blow's weight in the view: knocked a hair along `dir` and sprung back (a stiff spring)
function CameraRig.kick(dir: Vector3, amount: number)
	if State.settings.shake and dir.Magnitude > 1e-3 then
		kickV += dir.Unit * amount * 9
	end
end

function CameraRig.shake(amount: number)
	if State.settings.shake then
		trauma = math.min(1, trauma + amount)
	end
end

-- (critic 12-07) a cataclysm's slam: two hard frames, then the trauma dies over `decay` s (as long as its rumble)
local hard, rate, rateUntil = 0, 1.6, 0
function CameraRig.slam(amount: number, decay: number)
	if State.settings.shake then
		trauma = math.min(1, trauma + amount)
		hard = 2
		rate, rateUntil = trauma / decay, os.clock() + decay
	end
end
-- (critic 12-07) the view thrown wide by `add` degrees over `up` s, easing back over `back` s (cosmetic: the camera only)
local fovAt, fovAdd, fovUp, fovBack = -1, 0, 0.05, 0.45
function CameraRig.fovKick(add: number, up: number, back: number)
	if State.settings.shake then
		fovAt, fovAdd, fovUp, fovBack = os.clock(), add, up, back
	end
end

-- a quick field-of-view kick (hits, parries)
function CameraRig.punch(amount: number)
	if State.settings.shake then
		punch = math.max(punch, amount)
	end
end

-- the trail catches up at once (teleports, traverse starts): no pop from the jump in velocity
function CameraRig.snapTrail()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	moved = if root then root.AssemblyLinearVelocity * Vector3.new(1, 0.25, 1) else Vector3.zero
	trail = moved
	eased = nil
end

function CameraRig.engaged(): boolean
	return State.inControl and not State.screenOpen() and camera.CameraType == Enum.CameraType.Custom
end

local function targetRoot(): BasePart?
	local target = CameraRig.lockTarget
	-- (a foe at 0 health is let go the same frame, not when the Dead mark or the Controller's sweep catches up)
	local h = target and target:FindFirstChildOfClass("Humanoid")
	if target and target.Parent and not target:GetAttribute("Dead") and not (h and h.Health <= 0) then
		return target:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	CameraRig.lockTarget = nil
	return nil
end

local function body(): (Humanoid?, BasePart?, boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return humanoid, root, CameraRig.engaged() and humanoid ~= nil and root ~= nil and humanoid.Health > 0
end

-- the body turns with the view through an AlignOrientation, set before physics steps: a root.CFrame write each
-- step teleported the simulated body, and showed as judder (a skipped step, then a double one)
local face: AlignOrientation? = nil
-- (SA4) the server owns the body, so the facing must be on the timeline: the look goes to the server as the Fight
-- context's Face action (Direction3D: flat look; Y 1 = an override's quicker turn; (0,1,0) = engaged but held still;
-- zero = not engaged), and the step turns the server-made DemoFace on both sides (FightSim.face)
local simFace = { root = nil :: BasePart?, look = Vector3.zero, on = false }
local function faceOnSA(root: BasePart?, engaged: boolean)
	local ctx = FightSim.context(player)
	local act = ctx and ctx:FindFirstChild("Face") :: InputAction?
	local v = Vector3.zero
	local on = false
	if root and engaged then
		local tRoot = targetRoot()
		local look = CameraRig.faceOverride or (if tRoot then tRoot.Position - root.Position else camera.CFrame.LookVector)
		look = Vector3.new(look.X, 0, look.Z)
		on = not root.Anchored and not CameraRig.turnFreeze and look.Magnitude > 0.01 and not root.Parent:GetAttribute("Downed")
		v = if on then look.Unit + Vector3.new(0, if CameraRig.faceOverride then 1 else 0, 0) else Vector3.yAxis
	end
	if act then
		act:Fire(v)
	end
	simFace.root, simFace.look, simFace.on = root, v, on
end
if DemoConfig.SA then
	FightSim.add(function()
		local root = simFace.root
		if root and root.Parent then
			-- (the client's prediction of the server's turn, from the Face action read back as Combat.step reads it: the
			-- same frame as the server, and a rollback's replay gets each frame's own look, not the newest)
			local ctx = FightSim.context(player)
			local act = ctx and ctx:FindFirstChild("Face") :: InputAction?
			local look = act and act:GetState()
			if typeof(look) == "Vector3" and look == look then
				local engaged = look.Magnitude > 0.01
				simFace.look = if engaged then look else Vector3.zero
				simFace.on = engaged and not root.Anchored and not root.Parent:GetAttribute("Downed")
			end
			FightSim.face(root, simFace.look, simFace.on)
			-- (SA7) AutoRotate too, by the step's own rule (Combat.step): written in a render step it was outside the
			-- prediction history, so every rollback put the old value back and it mispredicted about 50 times a second
			local humanoid = root.Parent:FindFirstChildOfClass("Humanoid")
			local want = not (simFace.look.Magnitude > 0.01)
			if humanoid and humanoid.AutoRotate ~= want then
				humanoid.AutoRotate = want
			end
		end
	end)
end
RunService.PreSimulation:Connect(function()
	local _, root, engaged = body()
	if DemoConfig.SA then
		faceOnSA(root, engaged)
		return
	end
	if face and (not root or face.Parent ~= root) then
		face = nil -- (a new body)
	end
	if not root then
		return
	end
	if not face then
		local at = Instance.new("Attachment")
		at.Name = "DemoFaceAt"
		at.Parent = root
		local f = Instance.new("AlignOrientation")
		f.Name = "DemoFace"
		f.Mode = Enum.OrientationAlignmentMode.OneAttachment
		f.Attachment0 = at
		f.MaxTorque = math.huge
		f.MaxAngularVelocity = math.huge
		f.Enabled = false
		f.Parent = root
		face = f
	end
	local tRoot = engaged and targetRoot()
	local look = CameraRig.faceOverride or (if tRoot then tRoot.Position - root.Position else camera.CFrame.LookVector)
	look = Vector3.new(look.X, 0, look.Z)
	-- (a downed body's ragdoll is the server's)
	local on = engaged and not root.Anchored and not CameraRig.turnFreeze and look.Magnitude > 0.01 and not root.Parent:GetAttribute("Downed")
	if on then
		face.CFrame = CFrame.lookAlong(Vector3.zero, look.Unit)
		face.Responsiveness = if CameraRig.faceOverride then 60 else 45
	end
	face.Enabled = on
end)

RunService:BindToRenderStep("DemoCameraUndo", Enum.RenderPriority.Camera.Value - 1, function(dt)
	if applied ~= CFrame.identity and camera.CameraType == Enum.CameraType.Custom then
		camera.CFrame *= applied:Inverse()
	end
	applied = CFrame.identity
	-- (the offset is set here, before the camera module reads it, so it lands the same frame)
	local humanoid, root, engaged = body()
	local side = if State.settings.side == "Left" then -1 else 1
	local goal = if engaged then Vector3.new(SHOULDER.X * side, SHOULDER.Y + CameraRig.crouch, SHOULDER.Z) else Vector3.zero
	-- a wall at the shoulder: the view slides in toward the head instead of the popper snapping it in
	local right = camera.CFrame.RightVector * Vector3.new(1, 0, 1)
	if engaged and root and right.Magnitude > 0.05 then
		sideRay.FilterDescendantsInstances = { player.Character }
		local hit = workspace:Raycast(root.Position + Vector3.new(0, 1.5, 0), right.Unit * side * (SHOULDER.X + 1), sideRay)
		if hit then
			goal = Vector3.new(math.max(0, hit.Distance - 1) * side, goal.Y, goal.Z)
		end
	end
	offset = offset:Lerp(goal, math.min(1, dt * 7))
	lift = lift:Lerp(CameraRig.lift, math.min(1, dt * 5))
	if humanoid then
		-- (Roblox reads CameraOffset in the root's frame: given in the camera's instead, a body turned
		-- for a roll, a slide or a climb doesn't swing the view round it)
		local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		if root and engaged and look.Magnitude > 0.05 then
			humanoid.CameraOffset = root.CFrame:VectorToObjectSpace(CFrame.lookAlong(Vector3.zero, look.Unit):VectorToWorldSpace(offset) + lift)
		else
			humanoid.CameraOffset = offset
		end
	end
end)

RunService:BindToRenderStep("DemoCameraRig", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local humanoid, root, engaged = body()

	if engaged then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
		if not DemoConfig.SA then -- (SA7: on SA the simulation step sets it)
			humanoid.AutoRotate = false
		end
		local tRoot = targetRoot()
		if tRoot then
			local aim = tRoot.Position + Vector3.new(0, -0.6, 0) - camera.CFrame.Position
			local flatAim = Vector3.new(aim.X, 0, aim.Z)
			-- (close in, the yaw eases over to the body's own line to the foe: one at your side or slipping past the
			-- shoulder the view sits off swung the camera's line through itself and spun the view; one on top of you
			-- leaves the yaw alone)
			local line = Vector3.new(tRoot.Position.X - root.Position.X, 0, tRoot.Position.Z - root.Position.Z)
			if flatAim.Magnitude > 0.1 and line.Magnitude > 1 then
				flatAim = flatAim.Unit:Lerp(line.Unit, math.clamp((14 - flatAim.Magnitude) / 8, 0, 1)) * flatAim.Magnitude
			end
			if flatAim.Magnitude > 0.1 and line.Magnitude > 1 then
				-- (pitch held to a band: a foe at your feet or collapsing would tip the view straight down, and the free
				-- camera keeps whatever pitch the lock leaves it at)
				local pitch = math.clamp(math.atan2(aim.Y, flatAim.Magnitude), math.rad(-30), math.rad(20))
				local look = flatAim.Unit * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0)
				camera.CFrame = camera.CFrame:Lerp(CFrame.lookAlong(camera.CFrame.Position, look), math.min(1, dt * 7))
			end
		elseif CameraRig.steer then
			camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(camera.CFrame.Position, CameraRig.steer), math.min(1, dt * 2.5))
		end
	else
		if humanoid and not humanoid.AutoRotate and not DemoConfig.SA then
			humanoid.AutoRotate = true
		end
		if State.screenOpen() or not State.inControl then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		end
	end

	local side = if State.settings.side == "Left" then -1 else 1
	if camera.CameraType == Enum.CameraType.Custom then
		local turn = CFrame.Angles(0, side * TOE_IN * (offset.X * side) / SHOULDER.X, 0)
		if trauma > 0 then
			local s = trauma * trauma * (if hard > 0 then 2 else 1)
			local t = os.clock() * 28
			turn *= CFrame.Angles(math.noise(t, 1.3) * 0.05 * s, math.noise(t, 2.7) * 0.05 * s, math.noise(t, 4.1) * 0.06 * s)
		end
		camera.CFrame *= turn
		applied = turn
		-- the popper snaps the view in at once when something cuts the line; take it in over a few frames
		-- (it eases back out on its own). Only while engaged: cutscenes and teleports keep the raw cut.
		local dist = (camera.CFrame.Position - camera.Focus.Position).Magnitude
		eased = if engaged and eased and dist < eased then eased + (dist - eased) * math.min(1, dt * 18) else dist
		if eased - dist > 0.05 then
			camera.CFrame -= camera.CFrame.LookVector * (eased - dist)
		end
		-- trail the body a hair so starts, stops and jumps have weight (kept small: more reads as drag)
		-- (on a smoothed velocity, Y slower, and never more than 0.4 studs: a mover switching on is not a pop)
		local velocity = if root then root.AssemblyLinearVelocity * Vector3.new(1, 0.25, 1) else Vector3.zero
		moved = moved:Lerp(velocity, math.min(1, dt * 12))
		local k = math.min(1, dt * 6)
		trail = Vector3.new(trail.X + (moved.X - trail.X) * k, trail.Y + (moved.Y - trail.Y) * math.min(1, dt * 3), trail.Z + (moved.Z - trail.Z) * k)
		local pull = (moved - trail) * 0.03
		if pull.Magnitude > 0.4 then
			pull = pull.Unit * 0.4
		end
		camera.CFrame -= pull
		-- (the kick springs back: stiff and a little underdamped, over in about a fifth of a second)
		local step = math.min(dt, 1 / 30)
		kickV += (-kickP * 260 - kickV * 24) * step
		kickP += kickV * step
		camera.CFrame += kickP
	end
	hard = math.max(0, hard - 1)
	trauma = math.max(0, trauma - dt * (if os.clock() < rateUntil then rate else 1.6))
	if camera.CameraType == Enum.CameraType.Custom then
		local e = os.clock() - fovAt
		local wide = if e < 0 or e >= fovUp + fovBack then 0 elseif e < fovUp then fovAdd * e / fovUp else fovAdd * (1 - (e - fovUp) / fovBack) ^ 2
		camera.FieldOfView = 70 - punch * 6 + wide
		punch = math.max(0, punch - dt * 5)
	end
end)

return CameraRig
