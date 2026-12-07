--!nonstrict
-- FolkLook (pass 19c): the folk's heads turn. On this client only, over whatever the server has them doing (the
-- neck's Transform after the animation, as Animate does for you): toward you when you're near and before them, though
-- not for long, they've their own business; toward whoever stands close in front of them (a talk, two at a stall); and
-- now and then a glance at nothing much. Eased, never further than a neck goes. Beyond NEAR nobody is touched at all.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local FolkLook = {}
local NEAR = 36
local ROOT_ROT = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) -- (R6 neck frame: torso yaw is the joint's Z)
local MAX_YAW, MAX_UP, MAX_DOWN = math.rad(60), math.rad(25), math.rad(30)
local rng = Random.new()
local camera = workspace.CurrentCamera
local heads = {} -- [model] = { torso, neck, head, yaw, pitch, ... }
local near = {} -- [model] = the same, those within NEAR (refreshed a few times a second)

local function add(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local torso = model:FindFirstChild("Torso")
	local neck = torso and torso:FindFirstChild("Neck")
	if neck and neck:IsA("Motor6D") then
		heads[model] = { torso = torso, neck = neck, head = model:FindFirstChild("Head"), yaw = 0, pitch = 0, nextGlance = os.clock() + rng:NextNumber(2, 9), seenSince = nil, boredUntil = 0 }
	end
end
local function undo(h)
	-- (put back the last turn if nothing has written the joint since)
	if h.wrote and h.neck.Parent and h.neck.Transform == h.wrote then
		h.neck.Transform = h.wrote * h.turn:Inverse()
	end
	h.wrote, h.turn = nil, nil
end
local function remove(model: Instance)
	local h = heads[model]
	if h then
		undo(h)
		heads[model], near[model] = nil, nil
	end
end

-- what each one looks at now: a point, or nil for straight ahead
local function choose(model, h, me: Vector3?, t: number)
	local tpos = h.torso.Position
	local fwd = h.torso.CFrame.LookVector
	if me and t > h.boredUntil then
		local to = me - tpos
		local d = to.Magnitude
		if d < 14 and d > 0.5 and fwd:Dot(to / d) > -0.15 then
			h.seenSince = h.seenSince or t
			if t - h.seenSince > h.patience then
				h.seenSince, h.boredUntil = nil, t + rng:NextNumber(6, 14)
			else
				return me
			end
		else
			h.seenSince = nil
		end
	end
	local best, bd = nil, 6.5
	for other, o in near do
		if other ~= model then
			local to = o.torso.Position - tpos
			local d = to.Magnitude
			if d < bd and d > 0.5 and fwd:Dot(to / d) > 0.35 then
				best, bd = o, d
			end
		end
	end
	if best then
		return (best.head or best.torso).Position
	end
	if t > h.nextGlance then
		h.nextGlance = t + rng:NextNumber(4, 12)
		h.glanceUntil = t + rng:NextNumber(1, 2.6)
		h.glance = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.15, 0.2), -rng:NextNumber(0.6, 1))
	end
	if h.glanceUntil and t < h.glanceUntil then
		return h.torso.CFrame:PointToWorldSpace(h.glance * 20 + Vector3.new(0, 1.5, 0))
	end
	return nil
end

function FolkLook.init()
	-- (and the Heir's night's guests, pass 19e)
	for _, tag in { "DemoFolk" } do
		for _, m in CollectionService:GetTagged(tag) do
			add(m)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(add)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	end

	local nextPick = 0
	RunService.Stepped:Connect(function(_, dt)
		local t = os.clock()
		local char = Players.LocalPlayer.Character
		local myHead = char and char:FindFirstChild("Head")
		local from = (myHead and myHead.Position) or camera.CFrame.Position
		if t >= nextPick then
			-- a few times a second: who is near, and what each of them looks at
			nextPick = t + 0.2
			local me = if myHead and camera.CameraType == Enum.CameraType.Custom then myHead.Position else nil
			for model, h in heads do
				local inRange = h.torso.Parent ~= nil and (h.torso.Position - from).Magnitude < NEAR
				if inRange and not near[model] then
					near[model] = h
					h.patience = h.patience or rng:NextNumber(4, 9)
				elseif not inRange and near[model] then
					undo(h)
					near[model] = nil
					h.yaw, h.pitch = 0, 0
				end
			end
			for model, h in near do
				h.target = choose(model, h, me, t)
			end
		end
		local k = math.min(1, dt * 4.5)
		for _, h in near do
			if not h.neck.Parent then
				continue
			end
			local wantYaw, wantPitch = 0, 0
			if h.target then
				local look = h.torso.CFrame:PointToObjectSpace(h.target) - Vector3.new(0, 1.5, 0)
				wantYaw = math.atan2(-look.X, -look.Z)
				if math.abs(wantYaw) > math.rad(105) then
					wantYaw = 0 -- (behind them: they'd turn round for it, not crane)
				end
				wantYaw = math.clamp(wantYaw, -MAX_YAW, MAX_YAW)
				wantPitch = math.clamp(math.atan2(look.Y, Vector2.new(look.X, look.Z).Magnitude), -MAX_DOWN, MAX_UP)
			end
			h.yaw += (wantYaw - h.yaw) * k
			h.pitch += (wantPitch - h.pitch) * k
			local base = h.neck.Transform
			if h.wrote and base == h.wrote then
				base = base * h.turn:Inverse() -- (nothing animated the neck this frame: don't turn it twice)
			end
			h.turn = ROOT_ROT:Inverse() * CFrame.Angles(h.pitch * 0.8, h.yaw * 0.85, 0) * ROOT_ROT
			h.wrote = base * h.turn
			h.neck.Transform = h.wrote
		end
	end)
end

FolkLook.init()
return FolkLook
