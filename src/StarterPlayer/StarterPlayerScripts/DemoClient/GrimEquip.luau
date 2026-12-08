--!strict
-- GrimEquip (client; 2026-12-07): the grimoire draw's authored arm. v448's draw posed the arm procedurally (Left Shoulder
-- C0 in DemoClient.Grimoire); this is the real R6 track, authored in Blender (emb_assets/blender/anim_src/grim_equip.py:
-- Left Arm + Head only, 0.6 s, Action; the arm leaves the hip, rises before you as the book reaches the hand at 0.2 s,
-- the palm turns up through the unclasp to 0.4 s, settles, and lowers by 0.6 s, the procedural book's own beats) and
-- uploaded through Open Cloud (emb_assets/models/progression/swords/uploaded_ids.json, GrimEquip).
-- Grimoire.poseBooks asks playing(character, drawT) on each frame of a draw: true while this track carries the arm (the
-- procedural C0 then stays off); false (no id, the track would not load, or it isn't fetched yet) keeps the procedural arm.
-- Every screen plays it for every drawing body, as it already poses the book there (the draw's drawT is set on every
-- screen), so AnimMirror is told not to relay it (it would play twice, late).
local Players = game:GetService("Players")
local Demo = game:GetService("ReplicatedStorage"):WaitForChild("Demo")
local Anim = require(Demo.Anim)
local SwordSets = require(Demo.SwordSets) -- (its ids, GrimEquip's among them, join ANIM_IDS)

local GrimEquip = {}
local NAME = "GrimEquip"
GrimEquip.ID = SwordSets.IDS[NAME]
pcall(function()
	require(script.Parent.AnimMirror).everywhere[GrimEquip.ID] = true
end)

local started: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local carried: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function animatorOf(character: Model): Animator?
	local hum = character:FindFirstChildOfClass("Humanoid")
	return hum and hum:FindFirstChildOfClass("Animator")
end

-- is the authored track carrying this draw's arm (starts it on the draw's first frame)
function GrimEquip.playing(character: Model, drawT: number, length: number): boolean
	if started[character] == drawT then
		return carried[character] == true
	end
	started[character] = drawT
	local ok = false
	local animator = animatorOf(character)
	local track = animator and Anim.track(animator, NAME)
	if track and track.Length > 0 then
		track.Priority = Enum.AnimationPriority.Action
		track:Play(0.06, 1, track.Length / length)
		ok = true
	end
	carried[character] = ok
	return ok
end

-- fetched ahead, so the first draw already has it (a body with no fetched track falls back to the procedural arm)
local function warm(character: Model)
	task.spawn(function()
		local hum = character:WaitForChild("Humanoid", 10)
		local animator = hum and hum:WaitForChild("Animator", 10)
		if animator then
			Anim.track(animator :: Animator, NAME)
		end
	end)
end
local function watch(p: Player)
	if p.Character then
		warm(p.Character)
	end
	p.CharacterAdded:Connect(warm)
end
for _, p in Players:GetPlayers() do
	watch(p)
end
Players.PlayerAdded:Connect(watch)

return GrimEquip
