--!nonstrict
-- Perception
-- The perception gap (emb_notes/combat_depth/perception.md; this slice: perception_slice.md). A fighter far stronger
-- than your sight moves too fast for your eyes: while they act, their body is hidden on YOUR screen and you see only
-- smoke-grey afterimages where each action started and ended. Presentation only: the server never reads any of it.
-- Gap = their realm (an NPC's `Realm` attribute, a player's `Star`) - your sight (your `Star`; Eyes later).
-- Bands: 0 Clear (gap < 2), 1 Blur (afterimages, body shows), 2 Flicker (body hidden while acting), 3 Unseen (gap 6+:
-- hidden for the whole exchange, its hits too; Star 0 watching two Star 8s sees only afterimages, sparks and blood).
-- Never hidden: anyone engaged with you (a Telegraph at you, a blow between you, or near you) and bosses -> Blur at
-- most; Down and Dead bodies. Below Unseen also Broken, GuardBroken and OpenUntil bodies, hurt and stagger tracks.
-- Container: StarterPlayerScripts.DemoClient (required from the end of Fx)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Demo = game:GetService("ReplicatedStorage"):WaitForChild("Demo")

local CFG = require(Demo:WaitForChild("PerceptionConfig"))
local DemoConfig = require(Demo:WaitForChild("DemoConfig"))
local State = require(script.Parent.State)
local Perf = require(script.Parent.Perf)

local Perception = {}
local CLEAR, BLUR, FLICKER, UNSEEN = 0, 1, 2, 3
Perception.CLEAR, Perception.BLUR, Perception.FLICKER, Perception.UNSEEN = CLEAR, BLUR, FLICKER, UNSEEN

local player = Players.LocalPlayer
local bodies = {} -- model -> rec
local engagedUntil = setmetatable({}, { __mode = "k" }) -- model -> os.clock() a Telegraph at you holds it to
local liveGhosts = 0

-- track id digits -> the ANIM_IDS name, to know a hurt or stagger when it plays
local animName = {}
for name, id in DemoConfig.ANIM_IDS or {} do
	local digits = tostring(id):match("%d+")
	if digits then
		animName[digits] = string.lower(tostring(name))
	end
end
local HURT = { "hit", "hurt", "stagger", "flinch", "broken", "break", "knock", "down", "fall", "die", "death", "getup" }
-- ("hit": the flinches a blow plays, Hit, HitB and a bruiser's BHit; no attack's name holds it)
local function isHurt(name: string?): boolean
	if not name then
		return false
	end
	for _, w in HURT do
		if name:find(w, 1, true) then
			return true
		end
	end
	return false
end

----- the gap -----
function Perception.sight(): number
	return player:GetAttribute("Star") or 0
end

-- pure: the band for a gap, after the caps
function Perception.bandFor(gap: number, engaged: boolean?, boss: boolean?): number
	local band = if gap >= CFG.UNSEEN_GAP then UNSEEN elseif gap >= CFG.FLICKER_GAP then FLICKER elseif gap >= CFG.BLUR_GAP then BLUR else CLEAR
	if band > BLUR and (engaged or boss) then
		band = BLUR
	end
	return band
end

local function rootOf(model: Instance?): BasePart?
	return model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function engaged(model: Model, owner: Player?): boolean
	if (engagedUntil[model] or 0) > os.clock() or model:GetAttribute("TargetId") == player.UserId then
		return true
	end
	local a, b = rootOf(model), rootOf(player.Character)
	if a ~= nil and b ~= nil and (a.Position - b.Position).Magnitude <= (if owner then CFG.PVP_ENGAGE_RANGE else CFG.ENGAGE_RANGE) then
		engagedUntil[model] = os.clock() + CFG.ENGAGE_HOLD -- (a buffer at the range edge: no flip-flop)
		return true
	end
	return false
end

function Perception.band(model: Model): number
	if not CFG.ON or model == player.Character then
		return CLEAR
	end
	local owner = Players:GetPlayerFromCharacter(model)
	local realm = if owner then owner:GetAttribute("Star") else model:GetAttribute("Realm")
	if typeof(realm) ~= "number" then
		return CLEAR
	end
	local def = (DemoConfig.ENEMIES :: any)[model:GetAttribute("Kind") or ""]
	return Perception.bandFor(realm - Perception.sight(), engaged(model, owner), def ~= nil and def.boss == true)
end

-- the moments a weaker eye is allowed to catch: never hidden (Unseen: only the fallen; a watcher there catches nothing)
local function protected(rec, band: number): boolean
	local m = rec.model
	local h = m:FindFirstChildOfClass("Humanoid")
	if m:GetAttribute("Down") or m:GetAttribute("Downed") or m:GetAttribute("Dead") or (h ~= nil and h.Health <= 0) then
		return true
	elseif band >= UNSEEN then
		return false
	elseif m:GetAttribute("Broken") or m:GetAttribute("GuardBroken") then
		return true
	end
	local open = m:GetAttribute("OpenUntil")
	if typeof(open) == "number" and open > workspace:GetServerTimeNow() then
		return true
	end
	return rec.hurtUntil > os.clock()
end

----- hide and show -----
local OFF = { ParticleEmitter = true, Beam = true, Trail = true, PointLight = true, SpotLight = true, SurfaceLight = true, Highlight = true }

local function hide(rec)
	if rec.hidden then
		return
	end
	rec.hidden = true
	for _, d in rec.model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.LocalTransparencyModifier < 1 then
				rec.parts[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = 1
			end
		elseif OFF[d.ClassName] and (d :: any).Enabled then
			rec.off[d] = true
			(d :: any).Enabled = false
		end
	end
end

local function reveal(rec)
	if not rec.hidden then
		return
	end
	rec.hidden = false
	for p, ltm in rec.parts do
		if p.Parent then
			p.LocalTransparencyModifier = ltm
		end
	end
	for d in rec.off do
		if d.Parent then
			(d :: any).Enabled = true
		end
	end
	table.clear(rec.parts)
	table.clear(rec.off)
end

-- a smoke-grey ghost of the body's pose right now (its real pose: hidden parts still move)
local function ghost(rec)
	local now = os.clock()
	if now - rec.lastGhost < CFG.GHOST_GAP or liveGhosts >= (CFG.GHOST_CAP[Perf.tier] or 20) then
		return
	end
	rec.lastGhost = now
	for _, part in rec.model:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 1 then
			local g = Instance.new("Part")
			g.Anchored, g.CanCollide, g.CanQuery, g.CanTouch, g.CastShadow = true, false, false, false, false
			g.Size = if part.Name == "Head" then Vector3.new(1.2, 1.2, 1.2) else part.Size
			g.CFrame = part.CFrame
			g.Material = Enum.Material.SmoothPlastic
			g.Color = CFG.GHOST_COLOR
			g.Transparency = CFG.GHOST_ALPHA
			g.Parent = workspace.CurrentCamera
			liveGhosts += 1
			TweenService:Create(g, TweenInfo.new(CFG.GHOST_FADE), { Transparency = 1, Size = g.Size * 1.08 }):Play()
			Debris:AddItem(g, CFG.GHOST_FADE + 0.05)
			g.Destroying:Once(function()
				liveGhosts -= 1
			end)
		end
	end
end

----- watching bodies -----
local function played(rec, track: AnimationTrack)
	local now = os.clock()
	local id = track.Animation and track.Animation.AnimationId or ""
	local name = animName[id:match("%d+") or ""]
	if name and string.sub(name, 1, 4) == "draw" and Players:GetPlayerFromCharacter(rec.model) then
		return -- (a player's H: DrawBlade and the styles' Draw*, also played backwards to sheathe, are no fight action; a foe's draw on waking still is)
	end
	local hurt = isHurt(name)
	local band = Perception.band(rec.model)
	if hurt and band < UNSEEN then
		rec.hurtUntil = now + math.max(track.Length, 0.5)
		reveal(rec)
		return
	end
	local p = track.Priority
	if not hurt and (p == Enum.AnimationPriority.Core or p.Value < Enum.AnimationPriority.Action.Value) then
		return -- idles, walks: a master standing or walking is fully visible
	end
	if band == CLEAR or protected(rec, band) then
		return
	end
	ghost(rec) -- where it started
	if band >= FLICKER then
		local len = math.clamp(track.Length / math.max(track.Speed, 0.1), 0.3, CFG.MAX_ACTION)
		rec.hiddenUntil = math.max(rec.hiddenUntil, now + len + (if band == UNSEEN then CFG.UNSEEN_TAIL else CFG.TAIL))
		hide(rec)
	end
	track.Stopped:Once(function()
		if rec.model.Parent and Perception.band(rec.model) ~= CLEAR then
			ghost(rec) -- and where it ended
		end
	end)
end

local function drop(model)
	local rec = bodies[model]
	if rec then
		reveal(rec)
		for _, c in rec.conns do
			c:Disconnect()
		end
		bodies[model] = nil
	end
end

local function watch(model: Instance)
	if not model:IsA("Model") or bodies[model] or model == player.Character then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") or model:WaitForChild("Humanoid", 5)
	local animator = humanoid and (humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator", 5))
	if not animator or not model.Parent or bodies[model] then
		return
	end
	local rec = { model = model, hidden = false, hiddenUntil = 0, hurtUntil = 0, lastGhost = 0, parts = {}, off = {}, conns = {} }
	bodies[model] = rec
	table.insert(rec.conns, (animator :: Animator).AnimationPlayed:Connect(function(track)
		played(rec, track)
	end))
	table.insert(rec.conns, model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			drop(model)
		end
	end))
end

local function watchPlayer(p: Player)
	if p == player then
		return
	end
	p.CharacterAdded:Connect(function(c)
		task.spawn(watch, c)
	end)
	if p.Character then
		task.spawn(watch, p.Character)
	end
end
Players.PlayerAdded:Connect(watchPlayer)
for _, p in Players:GetPlayers() do
	watchPlayer(p)
end

task.spawn(function()
	local runtime = workspace:WaitForChild("DemoRuntime", 30)
	if runtime then
		runtime.ChildAdded:Connect(function(m)
			task.spawn(watch, m)
		end)
		for _, m in runtime:GetChildren() do
			task.spawn(watch, m)
		end
	end
end)

-- engaged with you: its body shows at once and stays at Blur at most for ENGAGE_HOLD
local function engage(model: Instance?)
	if typeof(model) ~= "Instance" then
		return
	end
	engagedUntil[model] = os.clock() + CFG.ENGAGE_HOLD
	local rec = bodies[model]
	if rec then
		reveal(rec)
	end
end
-- a blow wound up at you (from the windup on), or a blow landed between you and them
-- (Damage: victim, amount, kind, art's by, art, who struck; Combat.hitPlayer)
State.fxRemote.OnClientEvent:Connect(function(kind, model, _a, _b, c, _d, from)
	if typeof(model) ~= "Instance" then
		return
	elseif kind == "Telegraph" and c ~= nil and c == player.Character then
		engage(model)
	elseif kind == "Duel" then -- a PvP mark with you (every blow, blocked or not): shown until it lapses
		engage(model)
		engagedUntil[model] = os.clock() + math.max(CFG.ENGAGE_HOLD, (if typeof(_a) == "number" then _a else 0) - workspace:GetServerTimeNow())
	elseif kind == "Damage" then
		from = if typeof(from) == "number" then from else c
		if typeof(from) ~= "number" then
			return
		elseif model == player.Character and from ~= player.UserId then
			local foe = Players:GetPlayerByUserId(from)
			engage(foe and foe.Character)
		elseif from == player.UserId then
			engage(model)
		end
	end
end)

-- the body shows again when its time is up, or the moment it may not be hidden
Perf.hook("perception", RunService.Heartbeat, function()
	local now = os.clock()
	for _, rec in bodies do
		if rec.hidden then
			local band = Perception.band(rec.model)
			if now >= rec.hiddenUntil or band < FLICKER or protected(rec, band) then
				reveal(rec)
			end
		end
	end
end)

-- self-check of the band table and its caps
assert(Perception.bandFor(1) == CLEAR and Perception.bandFor(2) == BLUR and Perception.bandFor(5) == FLICKER and Perception.bandFor(6) == UNSEEN, "perception bands")
assert(isHurt("hitb") and isHurt("bhit") and isHurt("stagger") and not isHurt("heavy") and not isHurt("light1"), "perception: a wound is not an action")
assert(Perception.bandFor(8, true) == BLUR and Perception.bandFor(8, false, true) == BLUR, "perception caps")

Perception.bodies = bodies -- (for the dev panel and tests)
return Perception
