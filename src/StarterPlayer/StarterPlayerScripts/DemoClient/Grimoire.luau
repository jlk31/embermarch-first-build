--!nonstrict
-- Grimoire (client; grimoire_spec 3.5, 4, 7.2; G-B wiring): the Wakelight book on every magic body whose owner has it
-- equipped (the Player attribute "Grimoire", set by the server only), built here on each client. Its look follows the
-- public Star (Wall: its realm); the tell layer never reads it. The owner's own client plays the tracks on its own
-- Animator (Roblox replicates them; on SA, AnimMirror does): the v2 full-body cast from the server tell at TimePosition 0.60 - windup, so the
-- Release marker lands on the server release; the _Run twin above 2 studs/s at the same TimePosition; Wake on a tell
-- or a fight mark, Sleep after 10 s calm or in the Hall. Book VFX (Blender flipbooks) from release only; book foley as
-- separate Sounds. J asks the server to equip / put away. Weave calls Grimoire.onWeave from Fx "Weave".
-- Container: StarterPlayer.StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local G = require(Demo:WaitForChild("Grimoire"))
local Shared = require(Demo:WaitForChild("Weave"))
local LIGHT = require(Demo:WaitForChild("DemoConfig")).FX.light
local TEMPLATE = Demo:WaitForChild("Assets"):WaitForChild("Grimoire")

local modules = script.Parent
local Kit = require(modules.Kit)
local State = require(modules.State)
local Hud = require(modules.Hud)
local WeaveFx = require(modules.WeaveFx)
local SA = require(Demo:WaitForChild("DemoConfig")).SA
local AnimMirror = require(modules.AnimMirror)

local Grimoire = {}
local player = Players.LocalPlayer
local FLAT = Vector3.new(1, 0, 1)
local CALM = 10 -- s with no tell and no fight mark before the book sleeps
local ASLEEP_AT = 0.88 -- (GrimSleep is 0.90 s: held just before its end)

local function reduced(): boolean
	return GuiService.ReducedMotionEnabled
end

----- sounds: the book atlas and its takes -----
for name, t in G.FOLEY do
	Kit.SOUNDS[name] = "rbxassetid://" .. G.FOLEY_ID
	Kit.REGION[name] = NumberRange.new(t[1], t[1] + t[2])
	Kit.mix(name, "MagicFlourish", 0.7) -- (80-stud roll-off as Combat, same at every tier)
end
Kit.POOL["rbxassetid://" .. G.FOLEY_ID] = 8

----- the book on a body -----
local books: { [Model]: { book: Model, tier: number, chainShown: boolean, idleFx: ParticleEmitter? } } = {}

local function setLook(entry, tier: number)
	tier = math.clamp(tier, 1, 4)
	if entry.tier == tier then
		return
	end
	entry.tier = tier
	local looks = TEMPLATE:FindFirstChild("Looks")
	for _, p in entry.book:GetChildren() do
		local kind = p:IsA("MeshPart") and p:GetAttribute("Look")
		if kind then
			local old = p:FindFirstChildOfClass("SurfaceAppearance")
			local sa = looks[(if kind == "atlas" then "SA_T" else "Leaf_T") .. tier]:Clone()
			sa.Name = "SurfaceAppearance"
			sa.Parent = p
			if old then
				old:Destroy()
			end
		end
	end
	if entry.idleFx then
		entry.idleFx.Texture = "rbxassetid://" .. G.VFX.pages[tier]
	end
end

-- leaves past the tier's count, the chain while awake, and (past 60 studs, for others) every leaf
local function showParts(character: Model, entry)
	local seen = require(modules.Perception).bodies[character]
	if seen and seen.hidden then
		return -- (Perception hides this body and its book; it puts them back)
	end
	local far = 0
	if character ~= player.Character then
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		far = if root then (root.Position - workspace.CurrentCamera.CFrame.Position).Magnitude else 0
	end
	entry.far = far
	local leaves = G.LEAVES[entry.tier] or 2
	local reading = character == player.Character and Grimoire.mine and Grimoire.mine.reading -- (your own leaves are the reading cards meanwhile: BookView)
	entry.leafShow = entry.leafShow or {} -- (the leaves shown here: GrimGuard hides one for a frame, GrimClear gives it back)
	for _, p in entry.book:GetChildren() do
		if p:IsA("BasePart") then
			local n = tonumber(string.match(p.Name, "^Leaf_(%d)$"))
			local hide = (n ~= nil and (n > leaves or far > 60 or reading)) or (p.Name == "Chain" and not entry.chainShown) or (string.sub(p.Name, 1, 5) == "Flip_" and far > 120)
			if n then
				entry.leafShow[p.Name] = not hide
			end
			p.LocalTransparencyModifier = if hide then 1 else 0
		end
	end
	if entry.idleFx then
		entry.idleFx.Enabled = not entry.chainShown and not reduced() and far <= 60
	end
end

local function wants(p: Player, character: Model?): boolean
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	return character ~= nil and p:GetAttribute(G.ATTR) == true and p:GetAttribute("Path") == "magic" and hum ~= nil and hum.Health > 0
end

local function drop(character: Model, fade: boolean)
	local entry = books[character]
	books[character] = nil
	if not entry then
		return
	end
	if fade then -- (death: the book fades out over 0.4 s, no track)
		task.spawn(function()
			for i = 1, 8 do
				for _, p in entry.book:GetChildren() do
					if p:IsA("BasePart") then
						p.LocalTransparencyModifier = math.max(p.LocalTransparencyModifier, i / 8)
					end
				end
				task.wait(0.05)
			end
			entry.book:Destroy()
		end)
	else
		entry.book:Destroy()
	end
end

local watched: { [Animator]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local CASTS = {} -- (every cast track id: a cast opens the book too)
for name, n in G.ANIM do
	if string.sub(name, 1, 9) == "GrimCast_" then
		CASTS["rbxassetid://" .. n] = true
	end
end
-- (SA: another's book tracks are played here (casts below, the rest by AnimMirror); fetched once when the first foe's
-- book shows, or the first cast sits at its start until it loads, measured 54-205 ms late at the Release marker)
local fetchedAll = false
local function fetchAll()
	if fetchedAll then
		return
	end
	fetchedAll = true
	local anims = {}
	for _, n in G.ANIM do
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. n
		table.insert(anims, a)
	end
	task.spawn(pcall, game:GetService("ContentProvider").PreloadAsync, game:GetService("ContentProvider"), anims)
end
-- (SA) the casts are played on every screen from the server's tell (onWeave), not relayed: the relay comes two of the
-- caster's one-ways late, after a short windup's release
if SA then
	for _, ways in G.CAST do
		for _, base in ways do
			for _, name in { "GrimCast_" .. base, "GrimCast_" .. base .. "_Run" } do
				if G.ANIM[name] then
					AnimMirror.everywhere[tostring(G.ANIM[name])] = true
				end
			end
		end
	end
	AnimMirror.everywhere[tostring(G.ANIM.GrimCast_LandStep)] = true -- (the blink's landing: at Glintstep's release, below)
end
local foeTracks: { [Animator]: { [string]: AnimationTrack } } = {}
local foeCast: { [Model]: AnimationTrack } = {}
local function foeTrack(character: Model, name: string): AnimationTrack?
	local hum = character:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator or not G.ANIM[name] then
		return nil
	end
	local set = foeTracks[animator]
	if not set then
		set = {}
		foeTracks[animator] = set
		animator.Destroying:Once(function()
			foeTracks[animator] = nil
			foeCast[character] = nil
		end)
	end
	if not set[name] then
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. G.ANIM[name]
		local ok, loaded = pcall(animator.LoadAnimation, animator, a)
		if not ok then
			return nil
		end
		set[name] = loaded
	end
	return set[name]
end
local STILL = { Ring_Outer = true, Ring_Mid = true, Ring_Inner = true, Leaf_1 = true, Leaf_2 = true, Leaf_3 = true, Leaf_4 = true, Leaf_5 = true, Leaf_6 = true, Leaf_7 = true, Leaf_8 = true }
local function refresh(p: Player)
	local character = p.Character
	for c, _ in books do
		if Players:GetPlayerFromCharacter(c) == p and c ~= character then
			drop(c, false)
		end
	end
	if not character then
		return
	end
	if not wants(p, character) then
		drop(character, false)
		return
	end
	local entry = books[character]
	if not entry then
		local book = G.build(character, TEMPLATE)
		if not book then
			return
		end
		local looks = book:FindFirstChild("Looks")
		if looks then
			looks:Destroy()
		end
		entry = { book = book, tier = 0, chainShown = true, still = {}, motors = {}, parts = {}, leafC0 = {}, lastT = {}, far = 0 }
		for _, m in book:GetDescendants() do
			if m:IsA("Motor6D") then
				entry.motors[m.Name] = m
				entry.leafC0[m.Name] = m.C0 -- (clearLeaves moves the leaves' C0 from these)
				if STILL[m.Name] then
					table.insert(entry.still, m)
				end
			end
		end
		for _, p in book:GetChildren() do
			if p:IsA("BasePart") then
				entry.parts[p.Name] = p
			end
		end
		-- the idle page swirl (4.4): one looping flipbook particle at the spread, under every tell
		local page = book:FindFirstChild("GrimPage", true)
		if page then
			local e = Instance.new("ParticleEmitter")
			e.Name = "GrimPages"
			e.FlipbookLayout, e.FlipbookMode, e.FlipbookFramerate = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.Loop, NumberRange.new(30)
			e.Lifetime, e.Rate, e.Speed = NumberRange.new(2.1), 0.5, NumberRange.new(0)
			e.Size = NumberSequence.new(2.4)
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.35), NumberSequenceKeypoint.new(0.8, 0.35), NumberSequenceKeypoint.new(1, 1) })
			e.LightEmission, e.LightInfluence, e.ZOffset = LIGHT.emission, 0, -1
			e.LockedToPart = true
			e.Enabled = false
			e.Parent = page
			entry.idleFx = e
		end
		books[character] = entry
		if SA and character ~= player.Character then
			fetchAll()
		end
		-- the chain hides at Wake's Unhook and shows at Sleep's Latch, on every client (the tracks replicate)
		local hum = character:FindFirstChildOfClass("Humanoid")
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		if animator and not watched[animator] then
			watched[animator] = true
			local wake, sleep = "rbxassetid://" .. G.ANIM.GrimWake, "rbxassetid://" .. G.ANIM.GrimSleep
			animator.AnimationPlayed:Connect(function(track)
				local id = track.Animation and track.Animation.AnimationId
				local e = books[character]
				if not e then
					return
				end
				if id == wake or CASTS[id or ""] then
					e.chainShown = false -- (awake: a cast also opens it)
				elseif id == sleep then
					task.delay(0.85, function()
						if books[character] == e and track.IsPlaying then
							e.chainShown = true
						end
					end)
				end
			end)
		end
		if hum then
			hum.Died:Once(function()
				drop(character, true)
			end)
		end
	end
	setLook(entry, WeaveFx.tierFor(character))
	showParts(character, entry)
end

local function watch(p: Player)
	for _, a in { G.ATTR, "Path", "Star", "InTrial" } do
		p:GetAttributeChangedSignal(a):Connect(function()
			refresh(p)
		end)
	end
	p.CharacterAdded:Connect(function(c)
		c:WaitForChild("Torso", 10)
		c:WaitForChild("Humanoid", 10)
		refresh(p)
	end)
	if p.Character then
		task.spawn(refresh, p)
	end
end
for _, p in Players:GetPlayers() do
	watch(p)
end
Players.PlayerAdded:Connect(watch)
Players.PlayerRemoving:Connect(function(p)
	if p.Character then
		drop(p.Character, false)
	end
end)

-- LOD and leaf/chain visibility, twice a second
task.spawn(function()
	while true do
		task.wait(0.5)
		for character, entry in books do
			if not character.Parent or not entry.book.Parent then
				books[character] = nil
			else
				if entry.tellAt and os.clock() - entry.tellAt > CALM then
					entry.chainShown, entry.tellAt = true, nil -- (another's book: back to sleep as its owner's does)
				end
				showParts(character, entry)
			end
		end
	end
end)

-- ReducedMotion (4.1): leaves park and rings hold still on every book (the tracks still run; tells unchanged). Then
-- (owner 12-07) every shown leaf is pushed out of the book's body, at every tier and in every track (after the
-- Animator, before the frame draws). Past 60 studs the leaves are hidden, so nothing to do
local function clearAll()
	for _, entry in books do
		if entry.far <= 60 then
			G.clearLeaves(entry.motors, entry.parts, entry.leafC0, entry.lastT)
		end
	end
end
require(modules.Perf).hook("GrimClear", RunService.PreSimulation, function()
	for character, entry in books do -- (a leaf GrimGuard hid last frame is shown to the push again; Perception's own hide is its own)
		if entry.blink then
			local seen = require(modules.Perception).bodies[character]
			if not (seen and seen.hidden) then
				for leaf in entry.blink do
					if entry.leafShow[leaf.Name] then
						leaf.LocalTransparencyModifier = 0
					end
				end
			end
			entry.blink = nil
		end
	end
	if reduced() then
		for _, entry in books do
			for _, m in entry.still do
				m.Transform = CFrame.identity
			end
		end
	end
	clearAll()
end)

-- GrimGuard (12-07 test): the last word on clipping. A shown leaf that still cuts into the body as the frame is drawn (a
-- cast track's snap key, a track's start, Wake and Sleep crossing: the push above cannot guess a jump) is hidden for that
-- frame; GrimClear shows it again before the next push. Measured on the drawn frame, as the tests measure it
local PerfMod = require(modules.Perf)
PerfMod.cost.GrimGuard = 0
RunService:BindToRenderStep("GrimGuard", Enum.RenderPriority.Last.Value, function()
	local t0 = os.clock()
	local Perception = require(modules.Perception)
	for character, entry in books do
		local seen = Perception.bodies[character]
		if entry.far <= 60 and entry.leafShow and not (seen and seen.hidden) then
			for n = 1, 8 do
				local leaf = entry.parts["Leaf_" .. n]
				if leaf and leaf.LocalTransparencyModifier < 1 then
					local at, half = leaf.CFrame, leaf.Size / 2
					for _, b in G.BODY do
						local p = entry.parts[b]
						if p and p.LocalTransparencyModifier < 1 and G.boxesHit(at, half, p.CFrame, p.Size / 2, 0) then
							leaf.LocalTransparencyModifier = 1
							entry.blink = entry.blink or {}
							entry.blink[leaf] = true
							break
						end
					end
				end
			end
		end
	end
	PerfMod.cost.GrimGuard += ((os.clock() - t0) * 1000 - PerfMod.cost.GrimGuard) * 0.05
end)

----- the owner's tracks (own body only; they replicate) -----
local tracks: { [string]: AnimationTrack } = {}
local tracksOf: Animator? = nil
local function track(name: string): AnimationTrack?
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator or not G.ANIM[name] then
		return nil
	end
	if tracksOf ~= animator then
		tracksOf, tracks = animator, {}
	end
	local t = tracks[name]
	if not t then
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. G.ANIM[name]
		local ok, loaded = pcall(animator.LoadAnimation, animator, a)
		if not ok then
			return nil
		end
		t = loaded
		tracks[name] = t
	end
	return t
end
Grimoire.track = track

local mine = { awake = false, lastT = -math.huge, cast = nil :: AnimationTrack?, castName = nil :: string?, castRun = false, lastWay = {} :: { [string]: { string } }, idleSound = nil :: Sound? }
Grimoire.mine = mine

local function myBook(): any
	local c = player.Character
	return c and books[c]
end
Grimoire.myBook = myBook

-- every playing copy of a book track on your body (12-07: a held GrimSleep from an earlier load outlived the cache and
-- kept the book shut at the hip while it was read)
local function stop(name: string, fade: number)
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	local id = "rbxassetid://" .. tostring(G.ANIM[name])
	if animator then
		for _, t in animator:GetPlayingAnimationTracks() do
			if t.Animation and t.Animation.AnimationId == id then
				t:Stop(fade)
			end
		end
	end
end

local function bookPoint(character: Model): Attachment?
	local entry = books[character]
	return entry and entry.book:FindFirstChild("GrimPage", true) :: Attachment?
end

-- every book track loaded and fetched once per body when the book comes out: an unfetched track sits at its start
-- TimePosition for up to a second on its first Play, so the Release marker would miss the server release (measured)
local warmed: Animator? = nil
local function warm()
	if not track("GrimSleep") or warmed == tracksOf then
		return
	end
	warmed = tracksOf
	local anims = {}
	for name in G.ANIM do
		local t = track(name)
		if t then
			table.insert(anims, t.Animation)
		end
	end
	task.spawn(pcall, game:GetService("ContentProvider").PreloadAsync, game:GetService("ContentProvider"), anims)
end

local function holdAsleep()
	warm()
	local t = track("GrimSleep")
	if t then
		if not t.IsPlaying then
			t:Play(0.05, 1, 1)
		end
		t.TimePosition = ASLEEP_AT
		t:AdjustSpeed(0)
	end
end

local function sleep(quiet: boolean?)
	if not mine.awake or not myBook() then
		return
	end
	mine.awake = false
	stop("GrimIdle", 0.3)
	stop("GrimMove", 0.3)
	if mine.idleSound then
		mine.idleSound:Stop()
		mine.idleSound = nil
	end
	local t = track("GrimSleep")
	if t and not quiet then
		t:Play(0.1, 1, 1)
		Kit.sound("bk_stow", bookPoint(player.Character), 0.7)
		task.delay(ASLEEP_AT, function()
			if not mine.awake and t.IsPlaying then
				t.TimePosition = ASLEEP_AT
				t:AdjustSpeed(0)
			end
		end)
	else
		holdAsleep()
	end
end

-- casting: the cast is the wake (the track's book keys open it); a fight mark plays GrimWake
local function wake(withTrack: boolean)
	mine.lastT = os.clock()
	if mine.awake or not myBook() then
		return
	end
	mine.awake = true
	stop("GrimSleep", 0.05)
	if withTrack then
		local t = track("GrimWake")
		if t then
			t:Play(0.05, 1, 1)
		end
	end
	Kit.sound("bk_summon", bookPoint(player.Character), 0.7)
	local idle = track("GrimIdle")
	if idle and not idle.IsPlaying then
		idle:Play(0.3, 1, 1)
	end
	mine.idleSound = Kit.sound("bk_idle", bookPoint(player.Character), 0.35) -- (owner only: never replicated)
	mine.idleSound.Looped = true
end

local function speed(): number
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then (root.AssemblyLinearVelocity * FLAT).Magnitude else 0
end

local function cutCast(fade: number)
	if mine.cast and mine.cast.IsPlaying then
		mine.cast:Stop(fade)
	end
	mine.cast, mine.castName = nil, nil
end

-- a full-body track (planted) or its _Run twin (moving), started at `at`
local function playCast(base: string, at: number, fade: number)
	cutCast(0.05)
	local run = speed() > G.RUN_SPEED
	local t = track(base .. (if run then "_Run" else ""))
	if not t then
		return nil
	end
	t:Play(fade, 1, 1)
	t.TimePosition = at
	mine.cast, mine.castName, mine.castRun = t, base, run
	return t
end
Grimoire.playCast = playCast

-- above 2 studs/s mid-cast the other twin takes over at the same TimePosition (fade 0.1): feet never slide
RunService.Heartbeat:Connect(function()
	local t, base = mine.cast, mine.castName
	if t and base and t.IsPlaying then
		local run = speed() > G.RUN_SPEED
		if run ~= mine.castRun then
			local other = track(base .. (if run then "_Run" else ""))
			if other then
				local at = t.TimePosition
				other:Play(0.1, 1, 1)
				other.TimePosition = at
				t:Stop(0.1)
				mine.cast, mine.castRun = other, run
			end
		end
	elseif t and not t.IsPlaying then
		mine.cast, mine.castName = nil, nil
	end
	-- GrimMove by speed while awake
	if mine.awake then
		local mv = track("GrimMove")
		if mv then
			local w = math.clamp((speed() - 8) / 8, 0, 1)
			if w > 0.01 and not mv.IsPlaying then
				mv:Play(0.2, w, 1)
			elseif mv.IsPlaying then
				mv:AdjustWeight(math.max(w, 0.001), 0.2)
			end
		end
	end
end)

-- which way of a spell (A / B): random, never the same one 3 times running
local function way(id: string): string?
	local ways = G.CAST[id]
	if not ways then
		return nil
	end
	local last = mine.lastWay[id] or {}
	local pick = ways[math.random(#ways)]
	if #ways > 1 and #last >= 2 and last[#last] == pick and last[#last - 1] == pick then
		pick = if pick == ways[1] then ways[2] else ways[1]
	end
	table.insert(last, pick)
	if #last > 2 then
		table.remove(last, 1)
	end
	mine.lastWay[id] = last
	return pick
end
Grimoire.way = way

----- book VFX (Blender flipbooks; 4.1: from release only, under the tells, inside the 3.5 caps) -----
local function flipbook(at: Vector3, tex: number, size: number, life: number)
	local live = WeaveFx.live
	if live and (live.p > 400) then
		return
	end
	local e = Kit.emitterFor("GrimFlip", tostring(tex), CFrame.new(at), function(e)
		e.Texture = "rbxassetid://" .. tex
		e.FlipbookLayout, e.FlipbookMode, e.FlipbookFramerate = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot, NumberRange.new(30)
		e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(life), NumberRange.new(0), Vector2.zero
		e.Size = NumberSequence.new(size)
		e.LightEmission, e.LightInfluence, e.ZOffset = LIGHT.emission, 0, -1
		e.Transparency = NumberSequence.new(0)
	end)
	e:Emit(1)
	if WeaveFx.counted then
		WeaveFx.counted("p", 1, life)
	end
end

local function far(character: Model, at: Vector3): number
	return if character == player.Character then 0 else (at - workspace.CurrentCamera.CFrame.Position).Magnitude
end

-- Fx "Weave" (every client, every caster): the book's share of a cast
function Grimoire.onWeave(character: Model, id: string, what: string, a: any, b: any, c: any)
	local me = character == player.Character
	local page = bookPoint(character)
	if me and myBook() then
		local row = Shared.BY[id]
		if what == "tell" and row then
			wake(false)
			stop("GrimWake", 0.05)
			local base = way(id)
			local windup = if typeof(b) == "number" then b else row.windup
			if base then
				local fade = if id == "cinder_slug" or id == "kiln_needle" or id == "dawnlance" then 0.08 else 0.05
				playCast("GrimCast_" .. base, G.startAt(windup), fade)
			end
		elseif what == "lost" then
			cutCast(0.05)
			local t = track("GrimGutter")
			if t then
				t:Play(0.03, 1, 1)
			end
		elseif what == "react" and typeof(a) == "string" then
			local t = track("GrimReact_" .. string.upper(string.sub(a, 1, 1)) .. string.sub(a, 2))
			if t then
				t:Play(0.05, 1, 1)
			end
		elseif what == "cut" then
			local t = track("GrimCut")
			if t then
				t:Play(0.03, 1, 1)
			end
		end
	end
	if SA and not me and books[character] then
		-- (SA) another's cast, played here from its tell as the owner plays its own: Release lands on the release seen here
		local row, ways = Shared.BY[id], G.CAST[id]
		local old = foeCast[character]
		if (what == "tell" and row and ways) or what == "lost" then
			if old and old.IsPlaying then
				old:Stop(0.05)
			end
			foeCast[character] = nil
		end
		if what == "tell" and row and ways then
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local run = root ~= nil and (root.AssemblyLinearVelocity * FLAT).Magnitude > G.RUN_SPEED
			local t = foeTrack(character, "GrimCast_" .. ways[math.random(#ways)] .. (if run then "_Run" else ""))
			if t then
				t:Play(if id == "cinder_slug" or id == "kiln_needle" or id == "dawnlance" then 0.08 else 0.05, 1, 1)
				t.TimePosition = G.startAt(if typeof(b) == "number" then b else row.windup)
				foeCast[character] = t
			end
		elseif what == "release" and id == "glintstep" then
			local t = foeTrack(character, "GrimCast_LandStep") -- (the owner's comes from its blink, which only it is sent)
			if t then
				if old and old.IsPlaying then
					old:Stop(0.03)
				end
				t:Play(0.03, 1, 1)
				foeCast[character] = t
			end
		end
	end
	if not page then
		return
	end
	if not me and what == "tell" and books[character] then
		-- (SA: the tell opens a foe's chain here too, in case its mirrored cast track (AnimMirror) comes a moment later)
		books[character].chainShown, books[character].tellAt = false, os.clock()
	end
	local at = page.WorldPosition
	local d = far(character, at)
	if what == "release" and Shared.BY[id] then
		local tier = math.clamp(WeaveFx.tierFor(character), 1, 4)
		Kit.sound("bk_gest_" .. id, page, 0.6)
		if tier >= 2 then
			Kit.sound("bk_flourish_t" .. tier, page, 0.5)
		end
		if d <= 60 then
			local vfx = G.VFX[G.VFX_NAME[id]]
			if vfx then
				flipbook(at, vfx[tier], if reduced() then 4 else 6, 0.533)
			end
		end
	elseif what == "lost" then
		Kit.sound("bk_gutter", page, 0.6)
		if d <= 60 then
			flipbook(at, G.VFX.fizzle, 3, 0.533) -- (no tier: a misfire looks the same)
		end
	elseif what == "cut" then
		Kit.sound("bk_cut", page, 0.5)
	end
end

-- the blink (yours): the book reopens on landing
function Grimoire.onBlink()
	if myBook() then
		playCast("GrimCast_LandStep", 0, 0.03)
		Kit.sound("bk_land_step", bookPoint(player.Character), 0.6)
	end
end

----- wake and sleep (3.5): a fight mark wakes it, 10 s calm or the Hall puts it to sleep -----
local function hookBody(character: Model)
	character:GetAttributeChangedSignal("BlowAt"):Connect(function()
		wake(true)
	end)
	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if hum then
		local hp = hum.Health
		hum.HealthChanged:Connect(function(h)
			if h < hp - 0.5 and mine.awake and not (mine.cast and mine.cast.IsPlaying) then
				local t = track("GrimHit")
				if t then
					t:Play(0.03, 1, 1)
				end
			end
			hp = h
		end)
	end
	mine.awake = false
	task.delay(0.5, function()
		if player.Character == character and myBook() then
			holdAsleep()
		end
	end)
end
player.CharacterAdded:Connect(hookBody)
if player.Character then
	task.spawn(hookBody, player.Character)
end
player:GetAttributeChangedSignal(G.ATTR):Connect(function()
	mine.awake = false
	task.delay(0.3, function()
		if myBook() then
			holdAsleep()
		end
	end)
end)
task.spawn(function()
	while true do
		task.wait(1)
		if mine.awake and not mine.reading and (os.clock() - mine.lastT > CALM or player:GetAttribute("InHall")) and not (mine.cast and mine.cast.IsPlaying) then
			sleep()
		end
	end
end)

-- reading it (Menu, L): no read track, so Wake then the Idle loop, held awake while open; closed, it sleeps unless
-- something woke it meanwhile or it was already awake (a blow: then the calm sleeps it)
function Grimoire.read(on: boolean)
	mine.reading = on
	local entry = myBook()
	if entry then
		showParts(player.Character, entry) -- (your leaves hide while the cards are out, and come back on close)
	end
	if on then
		mine.wasAwake = mine.awake
		wake(true)
		mine.readAt = mine.lastT
	elseif not mine.wasAwake and mine.lastT <= (mine.readAt or 0) then
		sleep()
	end
end

----- equip: J asks the server -----
function Grimoire.equipped(): boolean
	return player:GetAttribute(G.ATTR) == true
end
local asking = false
function Grimoire.toggle()
	if asking or player:GetAttribute("Path") ~= "magic" then
		return
	end
	asking = true
	local on = not Grimoire.equipped()
	local res = State.request("GrimoireEquip", { on = on })
	asking = false
	if typeof(res) == "table" and res.ok then
		Hud.note(if on then "The grimoire wakes at your hip. L to read it." else "You put the grimoire away.")
	elseif typeof(res) == "table" and res.why then
		Hud.note(res.why)
	end
end
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == G.KEY and not UserInputService:GetFocusedTextBox() then
		task.spawn(Grimoire.toggle)
	end
end)

return Grimoire
