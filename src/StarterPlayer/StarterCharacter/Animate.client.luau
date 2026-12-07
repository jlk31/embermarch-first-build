--!nonstrict
-- Animate (pass 8d: Motion) -- the body's own layer, under everything the Controller plays.
-- Replaces Roblox's stock R6 Animate and its nine borrowed animations (kept in ServerStorage.Backup_Pass8 as
-- Animate_stock). It plays Choreo's own: Idle (still and unarmed; the Controller's stances lie over it when a
-- blade is out), Jump, Fall, Land (as hard as the fall was long), LadderClimb, Sit, through Anim (the published
-- ids, or in Studio the KeyframeSequences), and adds what a keyframe can't know:
--   the head turns toward where you look (the camera's line), as far as a neck goes, eased, never in a scene;
--   a long fall lands heavier, a hop barely at all.
-- The walk, the run, swimming and every fight move stay the Controller's.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local character = script.Parent
local humanoid = character:WaitForChild("Humanoid")
local torso = character:WaitForChild("Torso")
local neck = torso:WaitForChild("Neck") :: Motor6D
local animator = humanoid:WaitForChild("Animator", 10) or Instance.new("Animator", humanoid)
local Anim = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("Anim"))
local camera = workspace.CurrentCamera
local mine = Players:GetPlayerFromCharacter(character) == Players.LocalPlayer

local current: AnimationTrack? = nil
local currentName: string? = nil
local function only(name: string?, fade: number?)
	if name == currentName then
		return current
	end
	if current then
		current:Stop(fade or 0.2)
	end
	currentName = name
	current = if name then Anim.play(animator, name, fade or 0.2) else nil
	return current
end

-- the still body breathes under everything
local idle = Anim.play(animator, "Idle", 0.3)

local airborneAt: number? = nil
local climbSince: number? = nil -- (when an unbroken Climbing began)
local wetAt = -math.huge -- (the last time the body went into Swimming)
local fallMark = 0 -- (bumped on every state change: a Fall only for one unbroken stretch of Freefall)
local function onState(new: Enum.HumanoidStateType)
	local S = Enum.HumanoidStateType
	fallMark += 1
	if new == S.Swimming then
		wetAt = os.clock()
		-- (and a one-frame dip at a pool's lip isn't a swim: the fall, landing or breath it cut into is left alone unless
		-- the swim holds)
		task.delay(0.15, function()
			if humanoid:GetState() == S.Swimming then
				climbSince, airborneAt = nil, nil
				only(nil, 0.2)
				if idle then
					idle:Stop(0.3)
				end
			end
		end)
		return
	elseif os.clock() - wetAt < 0.4 and (new == S.GettingUp or new == S.Running or new == S.RunningNoPhysics or new == S.Freefall or new == S.Landed) then
		-- (bobbing at a thin pool's surface flaps the state for a few frames: once it settles, it's taken as it is)
		task.delay(0.45, function()
			local now = humanoid:GetState()
			if now ~= S.Swimming and os.clock() - wetAt >= 0.4 then
				onState(now)
			end
		end)
		return
	end
	climbSince = if new == S.Climbing then (climbSince or os.clock()) else nil
	if new == S.Jumping then
		airborneAt = os.clock()
		-- (pass 20a) from a stand, off both feet; out of a run, off one (either foot)
		local root = humanoid.RootPart
		local v = if root then root.AssemblyLinearVelocity else Vector3.zero
		only(if Vector3.new(v.X, 0, v.Z).Magnitude > 9 then Anim.variant("JumpRun") else "JumpStand", 0.08)
	elseif new == S.Freefall then
		airborneAt = airborneAt or os.clock()
		-- (a step down isn't a fall: only after a breath in the air)
		local mark = fallMark
		task.delay(0.1, function() -- (a run off a 10-stud ledge is only ~0.3s of air: 0.18 left it no Fall at all)
			if fallMark == mark and humanoid:GetState() == S.Freefall and currentName ~= "Fall" then
				only("Fall", 0.25)
			end
		end)
	elseif new == S.Landed then
		local fell = if airborneAt then os.clock() - airborneAt else 0
		airborneAt = nil
		only(nil, 0.12)
		-- (pass 20a) the landing as hard and as fast as the fall: a hop's dip; down out of a run, a step that runs on;
		-- a long drop, low with a hand down; long and fast, over a shoulder and up running. Left alone when the thorn
		-- has its own landing going (the Rooted Drop's slam), which starts a beat after this
		local root = humanoid.RootPart
		local v = if root then root.AssemblyLinearVelocity else Vector3.zero
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local name = if fell > 1 and speed > 14 then "LandRoll" elseif fell > 0.85 then "Land" elseif fell > 0.22 and speed > 9 then "LandRun" elseif fell > 0.22 then "LandSoft" else nil
		if name then
			task.delay(0.03, function()
				for _, t in animator:GetPlayingAnimationTracks() do
					if t.Priority.Value >= Enum.AnimationPriority.Action2.Value and t.TimePosition < 0.2 then
						return
					end
				end
				local land = Anim.play(animator, name, 0.05, if name == "Land" then math.clamp((fell - 0.3) / 0.8, 0.5, 1) else 1)
				if land and name == "Land" then
					land:AdjustSpeed(if fell > 1.2 then 0.8 else 1.1)
				end
			end)
		end
	elseif new == S.Climbing then
		airborneAt = nil
		-- (a ledge or a step edge flicks the state to Climbing and back: only a climb held unbroken is one)
		local mark = climbSince
		task.delay(0.25, function()
			if humanoid:GetState() == S.Climbing and climbSince == mark then
				only("LadderClimb", 0.2)
				if idle then
					idle:Stop(0.3)
				end
			end
		end)
	elseif new == S.Seated then
		airborneAt = nil
		only("Sit", 0.3)
	elseif new == S.Running or new == S.RunningNoPhysics or new == S.Swimming or new == S.Dead then
		airborneAt = nil
		only(nil, 0.2)
	end
	if idle then
		if new == S.Seated or new == S.Swimming or new == S.Dead then
			idle:Stop(0.3)
		elseif not idle.IsPlaying and new ~= S.Climbing then
			-- (bobbing at a pool's surface flips Swimming off and on: the breath comes back only once it's over)
			task.delay(0.4, function()
				local now = humanoid:GetState()
				if not idle.IsPlaying and now ~= S.Swimming and now ~= S.Climbing and now ~= S.Seated and now ~= S.Dead then
					idle:Play(0.3)
				end
			end)
		end
	end
end
humanoid.StateChanged:Connect(function(_, new)
	onState(new)
end)
-- (a wall climb holds the body in Freefall the whole way up: the air is timed from the hands leaving the face,
-- so the haul over the top lands soft and a drop lands as hard as its own height)
local ladder = Anim.track(animator, "LadderClimb")
if ladder then
	ladder.Stopped:Connect(function()
		if airborneAt then
			airborneAt = os.clock()
		end
	end)
end

-- the ladder: the hands keep pace with the climb
humanoid.Climbing:Connect(function(speed)
	if currentName == "LadderClimb" and current then
		current:AdjustSpeed(math.clamp(math.abs(speed) / 6, 0, 1.6))
	end
end)

-- the head finds where you look (R6 neck frame: torso yaw is the joint's Z, pitch its -X)
local ROOT_ROT = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local yaw, pitch = 0, 0
if mine then
	RunService.Stepped:Connect(function(_, dt)
		if not neck.Parent or humanoid.Health <= 0 then
			return
		end
		local wantYaw, wantPitch = 0, 0
		if camera.CameraType == Enum.CameraType.Custom then
			local look = torso.CFrame:VectorToObjectSpace(camera.CFrame.LookVector)
			wantYaw = math.atan2(-look.X, -look.Z)
			wantPitch = math.asin(math.clamp(look.Y, -1, 1))
			-- (looking back over a shoulder: the neck gives up and faces ahead)
			if math.abs(wantYaw) > math.rad(110) then
				wantYaw = 0
			end
			wantYaw = math.clamp(wantYaw, -math.rad(55), math.rad(55))
			wantPitch = math.clamp(wantPitch, -math.rad(30), math.rad(35))
		end
		local k = math.min(1, dt * 6)
		yaw += (wantYaw - yaw) * k
		pitch += (wantPitch - pitch) * k
		local turn = ROOT_ROT:Inverse() * CFrame.Angles(pitch * 0.8, yaw * 0.85, 0) * ROOT_ROT
		neck.Transform = neck.Transform * turn
	end)
end
