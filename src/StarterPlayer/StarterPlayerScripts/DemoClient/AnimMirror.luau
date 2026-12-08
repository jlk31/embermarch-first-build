--!nonstrict
-- AnimMirror (SA only; sa_report "SA animation replication", 2026-12-06)
-- On Server Authority a client's own AnimationTracks never leave it (the server owns the body, docs: Server authority >
-- Animations; measured: server and other clients see 0 tracks). So each client sends what its own Animator is playing
-- (id, TimePosition, Speed, WeightTarget, Looped, Priority, stamped with GetServerTimeNow) through Remotes.Anim, and
-- plays every other body's set on its own copy of that Animator. Every track is caught at the Animator (Animate,
-- Controller, Grimoire, Hall alike): no caller changes.
-- Timing: a track the owner started from a server Fx about its own body (a cast from its tell, a hit reaction) runs
-- here at the owner's TimePosition at the same server time, so the cast's 0.60 meets the release this screen sees. A
-- track the owner started itself (a swing, a roll, the gait) runs from when it arrives here, as Roblox's own
-- replication did: the server acts on that input about as late, so the blade meets the hit this screen sees.
-- The old path (Automatic) never loads this: Roblox replicates the tracks there.
-- Container: StarterPlayer.StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local AnimMirror = {}
if not require(Demo:WaitForChild("DemoConfig")).SA then
	return AnimMirror
end

local remote = Demo:WaitForChild("Remotes"):WaitForChild("Anim") :: RemoteEvent
local player = Players.LocalPlayer
local PRIORITY = {}
for _, e in Enum.AnimationPriority:GetEnumItems() do
	PRIORITY[e.Value] = e
end

local function animatorOf(character: Model?): Animator?
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	return hum and hum:FindFirstChildOfClass("Animator")
end

-- wrap a TimePosition difference into (-len/2, len/2] on a loop
local function wrap(d: number, len: number, looped: boolean): number
	return if looped and len > 0 then (d + len / 2) % len - len / 2 else d
end

-- ids every client plays itself from the server's own event (Grimoire's casts, from the tell): never sent. Relayed,
-- they would come two owner one-ways late, after a short windup's release (Glintstep at 100 ms)
AnimMirror.everywhere = {} :: { [string]: boolean }

----- the owner: what my Animator plays, sent when it changes -----
local sent: { [string]: { any } } = {} -- id -> the entry last sent
local sentClock, sentOf = 0, nil :: Animator?
local frame, fxFrame = 0, -10 -- (the frame an Fx about my body last came in: a track begun then is the server's)
local function onFx(_kind, model)
	if model ~= nil and model == player.Character then
		fxFrame = frame
	end
end
local remotes = Demo.Remotes
remotes:WaitForChild("Fx").OnClientEvent:Connect(onFx)
task.spawn(function()
	remotes:WaitForChild("FxU").OnClientEvent:Connect(onFx)
end)
RunService.Heartbeat:Connect(function()
	frame += 1
	local animator = animatorOf(player.Character)
	if not animator then
		return
	end
	if animator ~= sentOf then
		sentOf, sent, sentClock = animator, {}, 0
	end
	local now = os.clock()
	local list, seen = {}, {}
	local must, soft = false, false -- must: a track came, went or jumped (sent at once); soft: speed or weight (20 Hz)
	for _, t in animator:GetPlayingAnimationTracks() do
		local id = t.Animation and string.match(t.Animation.AnimationId, "%d+$")
		if id and not seen[id] and not AnimMirror.everywhere[id] and t.WeightTarget > 0 and #list < 12 then
			seen[id] = true
			local p = sent[id]
			local e = { id, t.TimePosition, t.Speed, t.WeightTarget, t.Looped, t.Priority.Value, if p then p[7] else frame - fxFrame <= 2 }
			table.insert(list, e)
			if not p or p[5] ~= e[5] or p[6] ~= e[6] then
				must = true
			elseif math.abs(wrap(e[2] - (p[2] + (now - sentClock) * p[3]), t.Length, e[5])) > 0.08 then
				must = true -- (replayed, or TimePosition set: the cast's 0.60 - windup start)
			elseif math.abs(p[3] - e[3]) > 0.02 or math.abs(p[4] - e[4]) > 0.05 then
				soft = true
			end
		end
	end
	for id in sent do
		if not seen[id] then
			must = true
			break
		end
	end
	if must or (soft and now - sentClock >= 0.05) or now - sentClock >= 1 then
		sent, sentClock = {}, now
		for _, e in list do
			sent[e[1]] = e
		end
		remote:FireServer(workspace:GetServerTimeNow(), list)
	end
end)

----- everyone else: their set, played here -----
local mirrors: { [Model]: { animator: Animator, tracks: { [string]: AnimationTrack }, anchor: { [string]: { any } }, stamp: number } } = {}

-- where the track is now: its sent TimePosition plus the server time since its base (the stamp, or the arrival)
local function due(e: { any }, base: number, len: number): number
	local tp = e[2] + math.clamp(workspace:GetServerTimeNow() - base, 0, 1) * e[3]
	if len > 0 then
		tp = if e[5] then tp % len else math.min(tp, len - 0.001)
	end
	return math.max(tp, 0)
end

remote.OnClientEvent:Connect(function(character: Model, stamp: number, list: { { any } })
	if character == player.Character or typeof(character) ~= "Instance" or not character.Parent then
		return
	end
	local animator = animatorOf(character)
	if not animator then
		return
	end
	local m = mirrors[character]
	if not m or m.animator ~= animator then
		m = { animator = animator, tracks = {}, anchor = {}, stamp = -math.huge }
		mirrors[character] = m
		character.Destroying:Once(function()
			mirrors[character] = nil
		end)
	end
	if stamp < m.stamp then
		return
	end
	m.stamp = stamp
	local arrived = workspace:GetServerTimeNow()
	local want = {}
	for _, e in list do
		want[e[1]] = e
	end
	for id, t in m.tracks do
		if not want[id] and t.IsPlaying then
			t:Stop(0.15)
		end
	end
	m.anchor = {}
	for id, e in want do
		local t = m.tracks[id]
		if not t then
			local a = Instance.new("Animation")
			a.AnimationId = "rbxassetid://" .. id
			local ok, loaded = pcall(animator.LoadAnimation, animator, a)
			if not ok then
				continue
			end
			t = loaded
			m.tracks[id] = t
			-- (sword final pass: a sword track's markers light their effects on this body here too, for the one it is aimed at)
			local ok2, moves = pcall(require, script.Parent.SwordMoves)
			if ok2 and moves.IDS and moves.IDS[id] then
				moves.mark(t, character)
			end
		end
		t.Looped = e[5]
		t.Priority = PRIORITY[e[6]] or t.Priority
		local base = if e[7] then stamp else arrived
		if not t.IsPlaying then
			local tp = due(e, base, t.Length)
			if not e[5] and e[3] ~= 0 and t.Length > 0 and (if e[3] < 0 then tp <= 0.05 else tp >= t.Length - 0.05) then -- (the roll runs backwards)
				continue -- (over here already: the owner's last frames, sent before it ended there. A held pose, speed 0, always plays)
			end
			t:Play(0.1, e[4], e[3])
			t.TimePosition = tp
		else
			if math.abs(t.Speed - e[3]) > 0.001 then
				t:AdjustSpeed(e[3])
			end
			if math.abs(t.WeightTarget - e[4]) > 0.001 then
				t:AdjustWeight(e[4], 0.1)
			end
			local tp = due(e, base, t.Length)
			if math.abs(wrap(t.TimePosition - tp, t.Length, e[5])) > 0.05 then
				t.TimePosition = tp
			end
		end
		if t.Length <= 0 then
			m.anchor[id] = { e, base } -- (not fetched yet: it would sit at its start; put in place once it loads)
		end
	end
end)

RunService.Heartbeat:Connect(function()
	for character, m in mirrors do
		if not character.Parent then -- (streamed out or gone: its tracks go too, or a stream-in loads a second set on the same Animator)
			for _, t in m.tracks do
				t:Stop(0)
				t:Destroy()
			end
			mirrors[character] = nil
			continue
		end
		for id, a in m.anchor do
			local t = m.tracks[id]
			if t and t.Length > 0 then
				m.anchor[id] = nil
				if t.IsPlaying then
					t.TimePosition = due(a[1], a[2], t.Length)
				end
			end
		end
	end
end)

AnimMirror.mirrors = mirrors
return AnimMirror
