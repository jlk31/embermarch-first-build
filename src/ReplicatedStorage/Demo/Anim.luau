--!strict
-- Anim
-- Loads and caches animation tracks by name. A published id in DemoConfig.ANIM_IDS wins; until one
-- is pasted in, the KeyframeSequence in ReplicatedStorage.Demo.Animations is registered as a temporary
-- id, which Roblox only plays inside Studio (Studio: the workspace attribute AnimLocal = true makes the
-- sequences in the folder win over the published ids, to look at a fresh bake before it's published).
-- No two bodies move alike (pass 9c+): a body that isn't a player's has a tempo of its own (0.92..1.08)
-- and begins every loop somewhere in the middle of it, so a street of folk never nods or sweeps in step;
-- a one-shot runs a touch faster or slower each time. A one-shot whose caller sets the speed (an attack
-- fitted to its windup) is left alone; a loop at a set rate (a gait) is still scaled by the tempo. Anim.tempo(animator) is that body's tempo, for callers that set
-- the speed of a walk every tick.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")

local DemoConfig = require(script.Parent.DemoConfig)

local Anim = {}

local ids: { [string]: string } = {}
local warned: { [string]: boolean } = {}

function Anim.id(name: string): string?
	if ids[name] then
		return ids[name]
	end
	local published = DemoConfig.ANIM_IDS[name]
	if RunService:IsStudio() and workspace:GetAttribute("AnimLocal") then
		local folder = script.Parent:FindFirstChild("Animations")
		if folder and folder:FindFirstChild(name) then
			published = nil
		end
	end
	if published and published ~= "" then
		ids[name] = if string.find(published, "rbxassetid://") then published else "rbxassetid://" .. published
		return ids[name]
	end
	local folder = script.Parent:FindFirstChild("Animations") or (RunService:IsServer() and game:GetService("ServerStorage"):FindFirstChild("DemoAnimations") or nil)
	local seq = folder and folder:FindFirstChild(name)
	if seq and seq:IsA("KeyframeSequence") and RunService:IsStudio() then
		local ok, temp = pcall(function()
			return KeyframeSequenceProvider:RegisterKeyframeSequence(seq)
		 end)
		if ok then
			ids[name] = temp
			return temp
		end
	end
	if not warned[name] then
		warned[name] = true
		warn(`[Demo] animation '{name}' has no published id in DemoConfig.ANIM_IDS`)
	end
	return nil
end

-- (held strongly, and let go when the Animator is destroyed: an Instance kept only as a weak key can
-- drop out of the table while the Animator lives, and then the next play loads a second copy of a
-- track that is still playing, and the two blend. ponytail: an Animator thrown away without Destroy
-- keeps its tracks here)
local cache: { [Animator]: { [string]: AnimationTrack } } = {}

-- per body: names played in place of others (the player's own carriage has cuts of its own). An
-- alias is only taken while its animation can be had; otherwise the plain name plays
Anim.alias = {} :: { [Animator]: { [string]: string } }
local function real(animator: Animator, name: string): string
	local map = Anim.alias[animator]
	local other = map and map[name]
	if other and Anim.id(other) then
		return other
	end
	return name
end

-- Returns a loaded track (cached per animator), or nil if the animation is missing
function Anim.track(animator: Animator, name: string): AnimationTrack?
	name = real(animator, name)
	local tracks = cache[animator]
	if not tracks then
		tracks = {}
		cache[animator] = tracks
		animator.Destroying:Connect(function()
			cache[animator] = nil
			Anim.alias[animator] = nil
		end)
	end
	local existing = tracks[name]
	if existing then
		return existing
	end
	local id = Anim.id(name)
	if not id then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		return nil
	end
	tracks[name] = track
	return track
end

----- Tempo: a body's own pace -----
local rng = Random.new()
local tempos: { [Animator]: number } = {}
-- (nil for a player's own body, which keeps exact time)
function Anim.tempo(animator: Animator): number?
	local t = tempos[animator]
	if t then
		return if t > 0 then t else nil
	end
	local model = animator:FindFirstAncestorOfClass("Model")
	if not model or Players:GetPlayerFromCharacter(model) then
		tempos[animator] = -1
		return nil
	end
	t = 0.92 + rng:NextNumber() * 0.16
	tempos[animator] = t
	animator.Destroying:Connect(function()
		tempos[animator] = nil
	end)
	return t
end

-- a name, or one of its other ways (<name>B, <name>C ...) when those are published: at random, or, given
-- an NPC's animator, the same way every time for that body (its tempo is its seed) so no two folk match
function Anim.variant(name: string, animator: Animator?): string
	local ways = { name }
	for _, suffix in { "B", "C" } do
		if DemoConfig.ANIM_IDS[name .. suffix] or (RunService:IsStudio() and script.Parent:FindFirstChild("Animations") and script.Parent.Animations:FindFirstChild(name .. suffix)) then
			table.insert(ways, name .. suffix)
		end
	end
	local seed = animator and Anim.tempo(animator)
	if seed then
		return ways[(math.floor(seed * 10007) + #name) % #ways + 1]
	end
	return ways[rng:NextInteger(1, #ways)]
end

-- Plays a named animation; speed stretches it to fit a duration when given
function Anim.play(animator: Animator, name: string, fade: number?, weight: number?, speed: number?): AnimationTrack?
	local track = Anim.track(animator, name)
	if track then
		local tempo = Anim.tempo(animator)
		if tempo and speed == nil then
			speed = tempo * (0.97 + rng:NextNumber() * 0.06)
		elseif tempo and speed and track.Looped then
			-- (a loop at a set rate, a gait or a stance, still keeps the body's pace; one-shots, attacks fitted to a windup, are left exact)
			speed *= tempo
		end
		local wasPlaying = track.IsPlaying
		-- Play() on a running loop resets it to t=0 (the stance/gait pop): a loop already running only re-weighs
		if wasPlaying and track.Looped then
			track:AdjustWeight(weight or 1, fade or 0.08)
			track:AdjustSpeed(speed or 1)
			return track
		end
		track:Play(fade or 0.08, weight or 1, speed or 1)
		-- (a loop starts somewhere in the middle of itself, once its length is known)
		if tempo and not wasPlaying then
			local function spread()
				if track.IsPlaying and track.Looped and track.Length > 0 and track.TimePosition < 0.3 then
					track.TimePosition = rng:NextNumber() * track.Length
				end
			end
			if track.Length > 0 then
				spread()
			else
				task.delay(0.25, spread)
			end
		end
	end
	return track
end

function Anim.stop(animator: Animator, name: string, fade: number?)
	name = real(animator, name)
	local tracks = cache[animator]
	local track = tracks and tracks[name]
	if track and track.IsPlaying then
		track:Stop(fade or 0.12)
	end
end

-- Stops every cached track except the ones named in keep
function Anim.stopAll(animator: Animator, fade: number?, keep: { [string]: boolean }?)
	for name, track in cache[animator] or {} do
		if track.IsPlaying and not (keep and keep[name]) then
			track:Stop(fade or 0.12)
		end
	end
end

return Anim
