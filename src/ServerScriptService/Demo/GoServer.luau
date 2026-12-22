--!nonstrict
-- GoServer (SA movement port, 2026-12-06): the server's half of the body's own moves on Server Authority.
-- Each step it reads a player's Go / GoMode actions (FightSim), checks the move is allowed now (the state it needs,
-- its rest, a stun, a Downed body, the thorn the player knows, a dev for the dev tools), caps its speed and the ground
-- it may cover, and only then drives the root's MoveGo (FightSim.applyGo). A refused move never moves the server's
-- body, so the client's prediction of it is rolled back. Only on SA (Combat adds the hook); the old path never loads it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local STUDIO = game:GetService("RunService"):IsStudio()

local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo:WaitForChild("DemoConfig"))
local FightSim = require(Demo:WaitForChild("FightSim"))
local Thorn = require(Demo:WaitForChild("Thorn"))
local Line = require(script.Parent:WaitForChild("Line"))

local PLAYER = DemoConfig.PLAYER
local SLIDE = DemoConfig.SLIDE
local Lineage = DemoConfig.LINE
local LATENCY = 0.12
local DASH_REST = 2.2 -- (Rootdash and Petalstep: one rest with the roll, Thornwork's dodgeRest)
local LAND_LOCK = 0.22 -- (Controller's GO.LAND_LOCK: no jump this soon after a real landing)
local REEL = 16 -- (Thornwork's: the swing's reel; off the ground it may draw twice this)
local PUMP = 18 -- (Thornwork's: W A S D along the swing, studs/s/s)
local GROUND_MAX = 14 -- (Thornwork's: the swing's speed a reel drags you at on the ground)
local PENDING = 0.25 -- (a move whose state comes by remote or Cmd may reach the step first: its gate is asked again this long)

local GoServer = {}
GoServer.stateOf = function(_player: Player): any
	return nil
end -- (Combat's states, set by Combat)
GoServer.refused = 0 -- (counted for the report)

local gs: { [Player]: any } = setmetatable({} :: any, { __mode = "k" })

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
rayParams.IgnoreWater = true
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
local function bodies(): { Instance }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local fx = workspace:FindFirstChild("ThornFx")
	if fx then
		table.insert(list, fx)
	end
	return list
end
local function ray(from: Vector3, dir: Vector3): RaycastResult?
	return workspace:Raycast(from, dir, rayParams)
end
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function dev(player: Player): boolean
	return (STUDIO and Demo:GetAttribute("DevGateTest") ~= true) or DemoConfig.isDevId(player.UserId)
end
-- what each player's thorn knows, looked up outside the step four times a second (Line.gate requires and calls
-- GetService, which a simulation callback refuses)
local KNOWN_IDS = { "rootdash", "petalstep", "rooteddrop", "grapple" }
local known: { [Player]: { [string]: boolean } } = setmetatable({} :: any, { __mode = "k" })
local knownAt = 0
game:GetService("RunService").Heartbeat:Connect(function()
	if os.clock() - knownAt < 0.25 then
		return
	end
	knownAt = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local row = {}
		for _, id in KNOWN_IDS do
			local ok, yes = pcall(function()
				return Thorn.known(id, (character and character:GetAttribute("Origin")) or player:GetAttribute("Origin"), Line.gate(player))
			end)
			row[id] = ok and yes == true
		end
		known[player] = row
	end
end)
local function knows(player: Player, _character: Model, id: string): boolean
	return known[player] ~= nil and known[player][id] == true
end
local function grounded(humanoid: Humanoid, root: BasePart): boolean
	return humanoid.FloorMaterial ~= Enum.Material.Air or ray(root.Position, Vector3.new(0, -3.6, 0)) ~= nil
end
-- (Controller's GO.climbable: a part named Climb*, or tagged Climb / Climbable, or in a model that is)
local function climbable(inst: Instance?): boolean
	for _ = 1, 2 do
		if not inst or inst == workspace then
			return false
		end
		if string.sub(inst.Name, 1, 5) == "Climb" or CollectionService:HasTag(inst, "Climb") or CollectionService:HasTag(inst, "Climbable") then
			return true
		end
		inst = inst.Parent
	end
	return false
end
local function faceNear(root: BasePart, radius: number): boolean
	for _, part in workspace:GetPartBoundsInRadius(root.Position, radius, overlap) do
		if not part:IsA("TrussPart") and climbable(part) then
			return true
		end
	end
	return false
end
-- (Controller's traverse, its checks only: a face ahead within the reach, with a top to stand on no higher than a haul)
local function ledgeAhead(root: BasePart, dir: Vector3, pace: number): boolean
	if dir.Magnitude < 0.05 then
		dir = flat(root.CFrame.LookVector)
	end
	dir = dir.Unit
	local feet = root.Position.Y - 3
	local reach = 3.6 + pace * 0.12 + 1.5
	local wall = ray(Vector3.new(root.Position.X, feet + 1.4, root.Position.Z), dir * reach) or ray(root.Position + Vector3.new(0, 0.8, 0), dir * reach)
	if not wall or math.abs(wall.Normal.Y) > 0.5 then
		return false
	end
	local top = ray(Vector3.new(wall.Position.X, feet + 9, wall.Position.Z) + dir * 0.7, Vector3.new(0, -9.5, 0))
	return top ~= nil and top.Normal.Y >= 0.7 and top.Position.Y - feet <= 7.8
end
-- the ground under a slide or a glide: its grip, and how much of gravity a slope gives along `dir` (Controller's slideStep)
local function slope(root: BasePart, humanoid: Humanoid, dir: Vector3): (number, number)
	local hit = ray(root.Position, Vector3.new(0, -5, 0))
	local material = if hit then hit.Material else humanoid.FloorMaterial
	local along = if hit and dir.Magnitude > 0.01 then Vector3.new(hit.Normal.X, 0, hit.Normal.Z):Dot(dir.Unit) * 60 else 0
	return SLIDE.GRIP[material.Name] or 0.8, along
end
-- a stun, a snapped guard, a wound's flinch: the client's canAct says no to these too
local function stunned(s: any, t: number): boolean
	return s ~= nil and (t < s.staggerT - LATENCY or t < s.hurtT - LATENCY or t < s.brokenT - LATENCY)
end

-- what a move leaves behind when it ends: its end time (its rest, and the exit out of it: a slide's leap, a swing's fling).
-- Only a move the server let run leaves one: a refused slide or swing once opened a free leap or fling
local function finish(g: any, t: number)
	if g.kind and g.ran and not g.done then
		g.ends[g.kind] = t
	end
end
-- may an exit out of move k be taken now: k is running, or ended under `within` ago, and this run of it gave none yet
local function mayExit(g: any, k: string, within: number, t: number): boolean
	return not g.left[k] and ((g.kind == k and g.ok == true and not g.done) or t - (g.ends[k] or -math.huge) < within)
end
do -- self-check
	local g = { ends = {}, left = {}, kind = "slide", ok = false, done = false } :: any
	finish(g, 1)
	assert(g.ends.slide == nil and not mayExit(g, "slide", 0.35, 1), "a refused move opens no exit")
	g.ran, g.ok = true, true
	assert(mayExit(g, "slide", 0.35, 1), "a running move does")
	finish(g, 2)
	g.done = true
	assert(mayExit(g, "slide", 0.35, 2.2) and not mayExit(g, "slide", 0.35, 2.5), "and for a moment after it")
	g.left.slide = true
	assert(not mayExit(g, "slide", 0.35, 2.2), "one exit to a move")
end

-- the caps: h flat speed, up / down the vertical, rise the most a move may lift the body; dur its longest; dist the
-- most flat ground it may cover; modes allowed (sp: the blood's speed and the dev panel's; a slack of 15%).
-- A lunge's and an Art dash's own h, dist and dur come from the server's swing or Art (start, g.lim)
local RULES = {
	lunge = { modes = { [1] = true }, dur = 0.9, h = 45 },
	carry = { modes = { [1] = true }, dur = 0.35, h = 11, dist = 2.5 }, -- (push 1.6 studs in 0.16 s)
	dash = { modes = { [1] = true }, dur = 0.55, h = 60 },
	tdash = { modes = { [1] = true }, dur = 0.35, h = 35, dist = 9 }, -- (push 7 studs in 0.22 s)
	run = { modes = { [1] = true }, dur = 0.4, h = PLAYER.sprintSpeed },
	slide = { modes = { [2] = true }, dur = 4.3, h = PLAYER.sprintSpeed * 1.8 },
	glide = { modes = { [1] = true }, dur = 3.5, h = PLAYER.slideSpeed * 1.1 },
	haul = { modes = { [3] = true }, dur = 1.3, h = 60, up = 40, down = 60, rise = 9.5, dist = 16 }, -- (a vault's widest: reach + 7 + 1.2)
	climb = { modes = { [1] = true, [3] = true }, dur = 5.6, h = 20, up = 9 * 1.25, down = 13, rise = 32 }, -- (28 over the ground)
	swing = { modes = { [6] = true }, dur = 8.3, all = 45 },
	drop = { modes = { [6] = true }, dur = 3.3, h = 0.01, up = 2, down = 120 },
	fly = { modes = { [3] = true }, dur = math.huge, all = 175 },
	-- one-offs
	exit = { h = PLAYER.sprintSpeed, up = 0, down = 200 },
	offface = { h = 6.5, up = 0, down = 200 },
	ladder = { h = 8.5, up = 0, down = 200 },
	leap = { h = PLAYER.sprintSpeed * 1.8 * 1.05, up = 55, down = 200 },
	swim = { h = (PLAYER.swimSpeed or 11) * 1.6, up = 8, down = 200 },
	fling = { h = 34.5, up = 34.5, down = 200 },
}
GoServer.RULES = RULES

local function cap(rule: any, v: Vector3, sp: number): Vector3
	if rule.all then
		return if v.Magnitude > rule.all * sp then v.Unit * rule.all * sp else v
	end
	local h = flat(v)
	local most = (rule.h or 0) * sp
	if h.Magnitude > most then
		h = if h.Magnitude > 0 then h.Unit * most else Vector3.zero
	end
	return h + Vector3.new(0, math.clamp(v.Y, -(rule.down or 0), (rule.up or 0) * sp), 0)
end

-- may this continuous move start now? (s: Combat's state; g: this player's moves)
-- Rootdash and Petalstep share one rest with the roll (Thornwork: "can't chain dash, land, roll, dash"): not within
-- the roll's own rest, nor DASH_REST after the last dash (Combat's roll checks s.dashT the other way)
local function dashReady(s: any, g: any, t: number): boolean
	return s ~= nil and t - s.dodgeT > PLAYER.dodgeTime + 0.32 - LATENCY and t - (g.dashT or -math.huge) >= DASH_REST - LATENCY
end

local function start(player: Player, s: any, g: any, kind: string, v: Vector3, character: Model, humanoid: Humanoid, root: BasePart, t: number, sp: number): boolean
	local pace = flat(root.AssemblyLinearVelocity).Magnitude
	if kind == "fly" then
		return dev(player)
	elseif kind == "run" then
		return dev(player) -- (the dev panel's showcase only)
	elseif kind == "lunge" then
		local swing = s and s.swings[s.lastSwing]
		local def = swing and swing.def
		if swing and def and def.lunge and t - swing.t0 < swing.gap + 0.35 and g.lungeSwing ~= s.lastSwing then
			g.lungeSwing = s.lastSwing -- (one lunge to a swing)
			-- (the client's push(def.lunge, def.active + 0.06): its speed, its ground, its time and a hitstop's slack)
			local d = def.active + 0.06
			g.lim = { h = def.lunge / d * 1.15, dist = def.lunge * 1.25, dur = d + 0.25 }
			return true
		end
		return false
	elseif kind == "carry" then
		if s and t - s.dodgeT < PLAYER.dodgeTime + 0.6 and g.carryDodge ~= s.dodgeT then
			g.carryDodge = s.dodgeT -- (one carry out of a roll)
			return true
		end
		return false
	elseif kind == "dash" then
		local id = player:GetAttribute("Art1")
		local art = typeof(id) == "string" and DemoConfig.ARTS[id]
		if not s or not art or art.shape ~= "dash" or not s.cooldowns[id] then
			return false
		end
		local began = s.cooldowns[id] - art.cooldown * Lineage.vitalsOf(player).artCooldown -- (onArt's accepted press)
		if t - began < art.time + 0.3 and g.dashArt ~= began then
			g.dashArt = began
			-- (the client's push(art.reach, art.time * 0.8))
			g.lim = { h = art.reach / (art.time * 0.8) * 1.15, dist = art.reach * 1.25, dur = art.time * 0.8 + 0.2 }
			return true
		end
		return false
	end
	if stunned(s, t) then
		return false
	elseif kind == "tdash" then
		if not grounded(humanoid, root) and knows(player, character, "rootdash") and dashReady(s, g, t) then
			g.dashT, s.dashT = t, t
			return true
		end
		return false
	elseif kind == "slide" then
		if grounded(humanoid, root) and t - (g.ends.slide or -math.huge) >= 0.8 - LATENCY and pace >= PLAYER.walkSpeed * 0.5 then
			-- (Controller's slide: a fresh one kicks to slideSpeed x 1.1; one chained within 2.5 s only keeps its pace)
			local fresh = t - (g.slideAt or -math.huge) > 2.5 - LATENCY
			g.slideAt = t
			g.most = (if fresh then PLAYER.slideSpeed * 1.1 else math.min(pace, PLAYER.slideSpeed)) * math.max(1.15, sp) + 1
			return true
		end
		return false
	elseif kind == "glide" then
		-- (the crouch carries what you had: out of a slide just ended (once) its last speed, else a walk's pace at most;
		-- a crouch can't be had again this soon, so restarts can't ratchet it up)
		local ended = g.ends.slide or -math.huge
		local fromSlide = t - ended < 0.5 and g.glideFrom ~= ended
		if not grounded(humanoid, root) or (not fromSlide and t - (g.ends.glide or -math.huge) < 0.35 - LATENCY) then
			return false
		end
		if fromSlide then
			g.glideFrom = ended
		end
		g.most = (if fromSlide then g.slideV or 0 else math.min(pace, PLAYER.walkSpeed * 1.15 * math.max(1.15, sp))) + 2
		return true
	elseif kind == "haul" then
		return ledgeAhead(root, flat(v), pace)
	elseif kind == "climb" then
		if t - (g.ends.climb or -math.huge) >= 0.6 - LATENCY and faceNear(root, 4) then
			-- (the rise is counted from the ground under you, as the client's cap: a drop and a re-grab can't stack climbs)
			local floor = ray(root.Position, Vector3.new(0, -60, 0))
			g.y0 = if floor then floor.Position.Y + 3 else root.Position.Y
			return true
		end
		return false
	elseif kind == "swing" then
		return FightSim.ropes[root] ~= nil and t - (g.hookT or -math.huge) < 0.5
	elseif kind == "drop" then
		return not grounded(humanoid, root) and ray(root.Position, Vector3.new(0, -9, 0)) == nil and knows(player, character, "rooteddrop") and t - (g.ends.drop or -math.huge) >= 1
	end
	return false
end

-- not stunned, not rolling, not hard on a real landing's heels (the jump kick's gate, and the engine jump's height)
local function jumpFree(s: any, g: any, t: number): boolean
	local rolling = s ~= nil and t - s.dodgeT < PLAYER.dodgeTime - LATENCY
	return not stunned(s, t) and not rolling and t - (g.landT or -math.huge) >= LAND_LOCK - LATENCY
end

-- a one-off, checked and capped: the value to apply, or nil (refused)
local function once(player: Player, s: any, g: any, kind: string, mode: number, v: Vector3, character: Model, humanoid: Humanoid, root: BasePart, t: number, sp: number): Vector3?
	local from = nil :: string? -- (the move this is the exit of)
	local function recent(k: string, within: number): boolean
		from = k
		return mayExit(g, k, within, t)
	end
	if mode == 5 then
		if kind == "warp" then
			return if dev(player) then v else nil
		elseif kind == "blink" and not stunned(s, t) and not grounded(humanoid, root) and dashReady(s, g, t) then
			local off = v - root.Position
			local reach = (Thorn.ABILITIES.petalstep and Thorn.ABILITIES.petalstep.distance or 16) + 1
			local okNature, nature = pcall(Thorn.natureKey, character, player)
			off = flat(off) -- (flat only: the body fell on while the press came; it blinks at the height the server has it)
			if off.Magnitude <= reach and knows(player, character, "petalstep") and okNature and nature == "noble"
				and (off.Magnitude < 0.1 or not ray(root.Position, off + off.Unit * 1.5)) then
				g.dashT, s.dashT = t, t
				return root.Position + off
			end
		end
		return nil
	elseif mode == 7 then
		if kind ~= "hook" or stunned(s, t) or FightSim.ropes[root] or not knows(player, character, "grapple") then
			return nil
		end
		local d = (v - root.Position).Magnitude
		if d < 5 or d > 76 then
			return nil
		end
		for _, inst in CollectionService:GetTagged("HookPoint") do
			local part = if inst:IsA("BasePart") then inst elseif inst:IsA("Model") then (inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)) else nil
			if part and (part.Position - v).Magnitude < 2.5 then
				local from = root.Position + Vector3.new(0, 1.5, 0)
				local hit = ray(from, part.Position - from)
				if not hit or hit.Instance:IsDescendantOf(inst) or (hit.Position - part.Position).Magnitude < 2 then
					g.hookT = t
					return part.Position -- (the hook where the server has it)
				end
			end
		end
		return nil
	end
	if kind == "jump" then -- (no rule row: it carries no velocity, only the state)
		local swimming = humanoid:GetState() == Enum.HumanoidStateType.Swimming
		-- (as the client's jumpPress: not out of a roll, it would carry the roll's speed through the air; not stunned;
		-- not hard on a real landing's heels)
		if (swimming or (grounded(humanoid, root) and jumpFree(s, g, t)))
			and t - (g.jumpT or -math.huge) >= 0.2 then
			g.jumpT = t
			return Vector3.zero
		end
		return nil
	end
	local rule = RULES[kind]
	if not rule then
		return nil
	end
	local allowed = if kind == "exit" then recent("haul", 0.3)
		elseif kind == "offface" then recent("climb", 0.3)
		elseif kind == "ladder" then humanoid:GetState() == Enum.HumanoidStateType.Climbing or humanoid:GetState() == Enum.HumanoidStateType.Freefall
		elseif kind == "leap" then recent("slide", 0.35) and not stunned(s, t)
		elseif kind == "swim" then humanoid:GetState() == Enum.HumanoidStateType.Swimming
		elseif kind == "fling" then recent("swing", 0.3)
		else false
	if not allowed then
		return nil
	end
	if from then
		g.left[from] = true
	end
	local out = cap(rule, v, sp)
	if kind == "leap" then
		-- (the slide's own speed carried up with you, x 1.05: never more than the server's slide had)
		local h, most = flat(out), (g.slideV or 0) * 1.05 * 1.15 + 1
		if h.Magnitude > most then
			out = h.Unit * most + Vector3.new(0, out.Y, 0)
		end
	end
	return out
end

-- the swing (Thornwork's rule: "it swings, it doesn't fly"): gravity is the physics' own, already in the velocity, so
-- every way the velocity may only change by the pump (a turn or a brake every frame hovered: gravity cancelled),
-- but it may slow down to GROUND_MAX (Thornwork's caps: SWING_MAX, GROUND_MAX); up the rope faster only by the reel
-- while the rope still draws in; and never up past the hook's height
local function swung(root: BasePart, out: Vector3, dt: number, sp: number): Vector3
	local rope = FightSim.ropes[root]
	local off = rope and rope.at - root.Position
	if not off or off.Magnitude < 0.1 then
		return out
	end
	local dist = off.Magnitude
	local axis = off / dist
	local cur = root.AssemblyLinearVelocity
	local most = PUMP * dt * 1.5 + 0.2
	local a0, a1 = cur:Dot(axis), out:Dot(axis)
	a1 = math.clamp(a1, math.min(a0, 0) - most, if dist > rope.target + 0.5 then math.max(a0, REEL * 2 * sp) else a0 + most)
	local side0, side1 = cur - axis * a0, out - axis * out:Dot(axis)
	local push = side1 - side0
	local ahead = if side0.Magnitude > 1e-3 then side0.Unit else Vector3.zero
	local brake = math.clamp(push:Dot(ahead), -(most + math.max(0, side0.Magnitude - GROUND_MAX)), most)
	local turn = push - ahead * push:Dot(ahead)
	if turn.Magnitude > most then
		turn = turn.Unit * most
	end
	side1 = side0 + ahead * brake + turn
	out = side1 + axis * a1
	if off.Y < 0 then
		out = Vector3.new(out.X, math.min(out.Y, math.max(cur.Y, 0)), out.Z)
	end
	return out
end

-- one player's frame
local function stepOne(player: Player, t: number, dt: number)
	local ctx = FightSim.context(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local goAct = ctx and ctx:FindFirstChild("Go") :: InputAction?
	local modeAct = ctx and ctx:FindFirstChild("GoMode") :: InputAction?
	local kickAct = ctx and ctx:FindFirstChild("GoKick") :: InputAction?
	if not root or not humanoid or not goAct or not modeAct or not kickAct then
		return
	end
	local g = gs[player]
	if not g or g.root ~= root then
		g = { root = root, ends = {}, left = {}, z = nil, y = nil }
		gs[player] = g
	end
	-- (a real landing, as the client's GO.landT: out of a fall longer than 0.35 s)
	if humanoid:GetState() == Enum.HumanoidStateType.Freefall then
		g.fallAt = g.fallAt or t
	elseif g.fallAt then
		if t - g.fallAt > 0.35 then
			g.landT = t
		end
		g.fallAt = nil
	end
	-- (review 3) the engine's own JumpAction jumps past the kick's gate: no height while the gate would refuse
	FightSim.jumpGate(humanoid, jumpFree(GoServer.stateOf(player), g, t))
	local v, m, kv = goAct:GetState(), modeAct:GetState(), kickAct:GetState()
	if typeof(v) ~= "Vector3" or typeof(m) ~= "Vector3" or typeof(kv) ~= "Vector3" or v ~= v or m ~= m or kv ~= kv or v.Magnitude > 1e5 or kv.Magnitude > 1e5 then
		return
	end
	local code = math.round(m.X)
	local kind = FightSim.GO_KINDS[code // 10]
	local mode = code % 10
	local ky, mz = math.round(m.Y), math.round(m.Z)
	local s = GoServer.stateOf(player)
	local down = character:GetAttribute("Downed") or root.Anchored or humanoid.Health <= 0
	local sp = Lineage.vitalsOf(player).speed * (tonumber(player:GetAttribute("DevSpeed")) or 1) * 1.15
	if g.y == nil then
		g.y, g.z = ky, mz -- (the state as it stood when we first looked: nothing old is replayed)
	end
	if root:GetAttribute("GoKickY") ~= ky then
		root:SetAttribute("GoKickY", ky) -- (the kick taken, on the timeline: the client's replay reads it and never takes it twice)
	end
	-- a one-off (its own fields: kick code * 1000 + kick seq, and GoKick), then the live move as every frame: a kick
	-- never takes the live move's place, so the move's checks run on every frame
	if ky ~= g.y then
		g.y = ky
		local kcode = ky // 1000
		local kkind, kmode = FightSim.GO_KINDS[kcode // 10], kcode % 10
		local out = kkind and (kmode == 4 or kmode == 5 or kmode == 7) and not down and once(player, s, g, kkind, kmode, kv, character, humanoid, root, t, sp)
		if out then
			FightSim.applyGo(root, kkind, kmode, out)
		else
			GoServer.refused += 1
		end
	end
	if mz ~= g.z then
		finish(g, t)
		g.z, g.kind, g.t0, g.y0, g.ok, g.ran, g.done = mz, kind, t, root.Position.Y, nil, false, false
		g.lim, g.gone, g.most = nil, 0, nil
	end
	if not kind then
		if g.kind == "slide" and g.ran and not g.done then
			g.slideV = flat(root.AssemblyLinearVelocity).Magnitude
		end
		finish(g, t)
		g.done = true
		FightSim.applyGo(root, nil, 0, Vector3.zero)
		return
	end
	local rule = RULES[kind]
	if mode == 0 and kind == g.kind and not g.done then
		FightSim.applyGo(root, kind, 0, Vector3.zero) -- (paused: a hitstop holds the lunge; its clock runs on)
		return
	end
	if g.done or kind ~= g.kind or not rule or not rule.modes or not rule.modes[mode] or down then
		g.ok = false -- (a move's kind never changes under its number, and a finished one never comes back)
	elseif g.ok == nil then
		if start(player, s, g, kind, v, character, humanoid, root, t, sp) then
			g.ok, g.ran, g.left[kind] = true, true, nil
		elseif t - g.t0 > PENDING then
			g.ok = false
			GoServer.refused += 1
		end
	end
	local lim = g.lim or rule
	if g.ok and (t - g.t0 > (lim.dur or rule.dur) or (lim.dist and g.gone > lim.dist) or (rule.rise and root.Position.Y - g.y0 > rule.rise and v.Y > 0)
		or (kind == "climb" and math.floor(t * 10) ~= g.faceT and not faceNear(root, 4.5)) or (kind == "swing" and not FightSim.ropes[root])
		or (kind == "fly" and not dev(player))) then
		g.ok = false
	end
	if kind == "climb" then
		g.faceT = math.floor(t * 10) -- (the face is looked for ten times a second)
	end
	if not g.ok then
		FightSim.applyGo(root, nil, 0, Vector3.zero)
		return
	end
	local out = cap(rule, v, sp)
	local most = g.lim and g.lim.h
	if kind == "slide" or kind == "glide" then
		-- (the ground takes the speed back as on the client, and only a slope gives it: a glide has no slope)
		local grip, downhill = slope(root, humanoid, flat(out))
		g.most = math.clamp((g.most or 0) + ((if kind == "slide" then downhill else 0) - SLIDE.DECEL * grip) * dt, 0, rule.h * sp)
		most = g.most
	elseif kind == "swing" then
		out = swung(root, out, dt, sp)
	end
	if most and flat(out).Magnitude > most then
		out = flat(out).Unit * most + Vector3.new(0, out.Y, 0)
	end
	if kind == "slide" then
		g.slideV = flat(out).Magnitude
	end
	g.gone += flat(out).Magnitude * dt
	FightSim.applyGo(root, kind, mode, out)
end

function GoServer.step(dt: number)
	local t = time()
	local list = bodies()
	rayParams.FilterDescendantsInstances = list
	overlap.FilterDescendantsInstances = list
	for _, player in Players:GetPlayers() do
		local ok, err = pcall(stepOne, player, t, dt)
		if not ok then
			warn("[GoServer] " .. tostring(err))
		end
	end
end

return GoServer
