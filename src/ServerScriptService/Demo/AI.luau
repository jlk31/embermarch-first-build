--!nonstrict
-- AI (server)
-- How everything that fights thinks, moves and works with its own side.
--   Moving: straight when the way is clear, a path round walls when it isn't (PathfindingService);
--     a hop, a sidestep or a fresh path when it's stuck; and a little room kept from its own side,
--     so a crowd spreads round you instead of piling into one spot.
--   Seeing and hearing: a cone of sight with a clear line, a short sense of what's right behind it,
--     and fighting carries: a blow or a shout draws everyone near enough to hear.
--   A side shares what it knows: who's been seen and where, and who is swinging at whom. Only two
--     swing at one foe at a time; the rest circle in their own places round it, flank, guard, back
--     off, shout for help, or cover a friend who's hurt. A leader calls it: "round the back",
--     "break his guard", "fall back". When the leader falls, the rest lose heart.
--   Choosing: every beat a fighter weighs what it could do against how things stand and its own
--     temper (aggression, caution, cunning) and does the best of them, each with its own animation.
--   At rest: a post, a patrol route, a seat, a blade to see to.
--   Squads: fighters who walk with a player and take that player's hand-signs (follow, hold, go
--     there, attack, on me, stand down).
-- Agents are Enemies' fighter entries; the bodies, blows and damage stay in Enemies (wired in hooks).

local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo:WaitForChild("DemoConfig"))
local clock = DemoConfig.clock -- (SA 2.1: time() on SA, os.clock on the old path)
local Anim = require(Demo:WaitForChild("Anim"))

local AI = {}
-- set by Enemies: attack(agent, target), face(agent, pos), release(agent), push(agent, dir, dist, time),
-- kick(agent, target), slam(agent, target), sheathe(agent, on), fireAll(...), combat
AI.hooks = {}
AI.agents = {} :: { any }
AI.squads = {} :: { [Player]: any }
AI.onOrder = nil :: ((Player, string) -> ())? -- a sign was given and somebody heeded it

local sides: { [string]: any } = {}

local function now(): number
	return clock()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unit(v: Vector3, fallback: Vector3?): Vector3
	return if v.Magnitude > 0.01 then v.Unit else (fallback or Vector3.zAxis)
end

----- Sides: what each knows, and who's swinging at whom -----
local function side(name: string)
	local s = sides[name]
	if not s then
		s = { known = {}, tokens = {}, flanker = {}, lastCall = 0, lastStart = {} }
		sides[name] = s
	end
	return s
end

-- who goes for whom on sight: every side but the players' own (ALLY) goes for players and for ALLY;
-- ALLY goes for everyone else. Enemy sides leave each other be.
local ALLY = "ally"
AI.ALLY = ALLY

local function keyOf(target): any
	return if target.player then target.player else target.agent
end

-- two at a time on one foe; a token is kept while you're at it, given up when you stop
local function most(a): number
	return if a.squad then 3 else 2
end

-- (updated in place: the habits read off a foe outlive each fresh sighting)
local function know(s, key, pos: Vector3)
	local k = s.known[key] or {}
	k.pos, k.t = pos, now()
	s.known[key] = k
end

local function holders(s, key): number
	local n = 0
	local t = s.tokens[key]
	if t then
		for agent, until_ in t do
			if until_ > now() and agent.state == "Active" and agent.model.Parent then
				n += 1
			else
				t[agent] = nil
			end
		end
	end
	return n
end

local function holds(a, key): boolean
	local t = side(a.side).tokens[key]
	return t ~= nil and t[a] ~= nil and t[a] > now()
end

local function takeToken(a, key): boolean
	local s = side(a.side)
	if holds(a, key) then
		s.tokens[key][a] = now() + 4
		return true
	end
	if holders(s, key) >= most(a) then
		return false
	end
	s.tokens[key] = s.tokens[key] or {}
	s.tokens[key][a] = now() + 4
	return true
end

local function dropToken(a, key)
	local s = side(a.side)
	local t = s.tokens[key]
	if t then
		t[a] = nil
	end
	if s.flanker[key] == a then
		s.flanker[key] = nil
	end
end

----- Who's who -----
-- a fresh body is nobody's mark for a few seconds: the dead come back where the fight can't camp them
-- (SPAWN_GRACE, or longer while the character's RespawnGrace, an os.clock deadline DemoServer sets, runs)
local SPAWN_GRACE = 5
local born = setmetatable({}, { __mode = "k" })
local function playerTarget(player: Player)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if c and not born[c] then
		born[c] = now()
	end
	if h and r and h.Health > 0 and not c:GetAttribute("Downed") and not player:GetAttribute("DevAway") and (now() - born[c] >= SPAWN_GRACE or player:GetAttribute("InTrial")) and now() >= (c:GetAttribute("RespawnGrace") or 0) then
		return { player = player, model = c, root = r, humanoid = h }
	end
	return nil
end
AI.playerTarget = playerTarget

local function fit(b): boolean
	return b.state == "Active" and b.model.Parent ~= nil and not b.down
end

local function agentTarget(b)
	return if fit(b) then { agent = b, model = b.model, root = b.root, humanoid = b.humanoid } else nil
end

local function hostileToPlayer(a, player: Player): boolean
	return a.side ~= ALLY
end
AI.hostileToPlayer = hostileToPlayer
AI.fit = fit

-- would a go for b (another fighter)?
local function hostile(a, b): boolean
	if a == b or a.side == b.side or not fit(b) then
		return false
	end
	if a.grudge[b] then
		return true
	end
	if a.def.focus then
		return false -- (it's here for you, and only you)
	end
	if a.squad then
		-- whoever is after the one I walk with, or after me
		if hostileToPlayer(b, a.squad) or (b.target and (b.target.player == a.squad or (b.target.agent and b.target.agent.squad == a.squad))) then
			return true
		end
	end
	return (a.side == ALLY) ~= (b.side == ALLY)
end

-- everyone this agent would fight
local function foesOf(a): { any }
	local out = {}
	for _, player in Players:GetPlayers() do
		if hostileToPlayer(a, player) then
			local t = playerTarget(player)
			if t then
				table.insert(out, t)
			end
		end
	end
	for _, b in AI.agents do
		if hostile(a, b) then
			table.insert(out, agentTarget(b))
		end
	end
	return out
end

local function friendsNear(a, radius: number): { any }
	local out = {}
	for _, b in AI.agents do
		if b ~= a and b.side == a.side and fit(b) and (b.root.Position - a.root.Position).Magnitude < radius then
			table.insert(out, b)
		end
	end
	return out
end

----- Seeing -----
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.RespectCanCollide = true
local sightRefresh = 0
local function refreshSight()
	if now() - sightRefresh < 1 then
		return
	end
	sightRefresh = now()
	local skip = { workspace:FindFirstChild("DemoRuntime") or workspace.CurrentCamera }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	sightParams.FilterDescendantsInstances = skip
end

local function clearLine(from: Vector3, to: Vector3): boolean
	refreshSight()
	local d = to - from
	if d.Magnitude < 0.5 then
		return true
	end
	return workspace:Raycast(from, d, sightParams) == nil
end

-- (pass 9g-8) ground a body can stand on, within `depth` below p: not water (sightParams sees the water's top, so the
-- Wend counted as floor and Merrow's crew walked, vaulted and sidestepped off their jetty into it), not Abyss
local function floorAt(p: Vector3, depth: number): RaycastResult?
	local f = workspace:Raycast(p, Vector3.new(0, -depth, 0), sightParams)
	if f and f.Material ~= Enum.Material.Water and not f.Instance:GetAttribute("Abyss") then
		return f
	end
	return nil
end

-- room for a body to walk it, not just a line of sight
local function clearWalk(from: Vector3, to: Vector3): boolean
	refreshSight()
	local d = flat(to - from)
	if d.Magnitude < 1 then
		return true
	end
	-- (a cast shape misses what it starts inside, so a body pressed to a wall needs the thin line too)
	local low = from - Vector3.new(0, 1, 0)
	if workspace:Raycast(low, d, sightParams) ~= nil or workspace:Spherecast(low, 1.3, d, sightParams) ~= nil then
		return false
	end
	-- (and ground under it all the way: no stepping off a ledge to get there straight)
	local steps = math.min(10, math.floor(d.Magnitude / 4))
	for i = 1, steps do
		if not floorAt(from + d * (i / (steps + 1)), 9) then
			return false
		end
	end
	return true
end

-- creeping, or under a Greenmantle (Story Bible 12: in foliage or shadow you're all but gone)
local function hidden(model: Model): boolean
	return model:GetAttribute("Sneaking") == true or (model:GetAttribute("MantleUntil") or 0) > workspace:GetServerTimeNow()
end

-- in its cone and in clear sight, or close enough to feel
-- (quiet: whoever is there is creeping. Seen from half as far, in a narrower cone, and only felt
-- from a couple of steps away)
function AI.sees(a, pos: Vector3, range: number?, quiet: boolean?): boolean
	local eye = a.root.Position + Vector3.new(0, 1.5, 0)
	local offset = pos - eye
	local dist = offset.Magnitude
	if dist > (range or a.def.aggro or 60) * (if quiet then 0.5 else 1) then
		return false
	end
	if dist > (if quiet then 3.5 else 10) then
		local look = a.root.CFrame.LookVector
		if look:Dot(offset.Unit) < (if quiet then 0.5 else 0.25) then -- (about 75 degrees either side; 60 for the quiet)
			return false
		end
	end
	return clearLine(eye, pos)
end

-- the ground it keeps, round its home (a squad's is its leader's: ground())
local function inLeash(a, pos: Vector3): boolean
	return a.squad ~= nil or (pos - a.home.Position).Magnitude <= (a.def.leash or 200)
end

-- a noise: everyone near enough hears where it came from (not past its leash)
function AI.noise(at: Vector3, radius: number)
	for _, b in AI.agents do
		if fit(b) and not b.target and not b.def.alone and (b.root.Position - at).Magnitude < radius and inLeash(b, at) then -- (9g-5: the alone keep to their own work)
			b.heard = { at = at, t = now() }
		end
	end
end

----- Barks -----
-- (generic lines only: no side's own words. The dead say nothing.)
local LINES = {
	spot = { "There!", "Over here!", "Found one!", "Blades out!" },
	flank = { "Round the back!", "Flank him!", "Cut him off!" },
	hit = { "Ha!", "Down you go!", "Got him!" },
	hurt = { "Argh!", "I'm cut!", "Gah!" },
	fall = { "Fall back!", "Pull back!", "I need a breath!" },
	call = { "To me! To me!", "Help here!", "Over here!" },
	kick = { "Open up!", "Drop that guard!" },
	taunt = { "Is that all?", "Come on, then!", "Should've kept walking." },
	cover = { "I've got you!", "Behind me!", "Get behind me!" },
	leaderDown = { "He's down! He's down!", "Who's giving orders now?" },
	order = { "Round the back!", "Break his guard!", "Two on him, the rest hold!", "Fall back, you're bleeding!" },
	-- (a squad's)
	join = { "Lead on.", "I'll walk with you." },
	part = { "Stay alive.", "Until the next fire." },
	follow = { "On you.", "Right behind.", "Moving." },
	hold = { "Holding.", "Not moving." },
	go = { "On my way.", "Going." },
	attack = { "He's mine.", "On him!" },
	guard = { "Closing up.", "At your shoulder." },
	stand = { "Easy. Blades down.", "As you say." },
	down = { "I'm down!", "Can't... get up..." },
	up = { "Still breathing.", "Back on my feet." },
	won = { "That's the last of them.", "Clear." },
}

function AI.bark(a, kind: string, force: boolean?)
	if a.def.silent or a.side == "dead" then
		return
	end
	if not force and now() - (a.lastBark or 0) < 4 then
		return
	end
	local pool = LINES[kind]
	if not pool then
		return
	end
	-- (one voice at a time: a side says a thing once, not all of them together)
	local s = side(a.side)
	s.said = s.said or {}
	if now() - (s.said[kind] or 0) < 2.5 then
		return
	end
	s.said[kind] = now()
	a.lastBark = now()
	if AI.hooks.fireAll then
		AI.hooks.fireAll("Bark", a.model, pool[math.random(1, #pool)])
	end
end

----- Moving -----
-- (pass 9g-8: water costs 20 a stud - a body takes the jetty, the bridge, the long way round, before it swims; it can't
-- climb out onto a jetty or a deck from the water)
local pathParams = { AgentRadius = 2, AgentHeight = 5.5, AgentCanJump = true, AgentCanClimb = false, WaypointSpacing = 4, Costs = { Abyss = math.huge, Water = 20 } }

local function face(a, pos: Vector3)
	if AI.hooks.face then
		AI.hooks.face(a, pos)
	end
end

local function release(a)
	if AI.hooks.release then
		AI.hooks.release(a)
	end
end

local function separation(a): Vector3
	local push = Vector3.zero
	for _, b in AI.agents do
		if b ~= a and b.side == a.side and fit(b) then
			local d = flat(a.root.Position - b.root.Position)
			local m = d.Magnitude
			if m > 0.01 and m < 4.5 then
				push += d.Unit * (4.5 - m) / 4.5
			end
		end
	end
	return push
end

local function computePath(a, goal: Vector3)
	local nav = a.nav
	if nav.computing then
		return
	end
	nav.computing = true
	nav.pathAt = now()
	task.spawn(function()
		local path = PathfindingService:CreatePath(pathParams)
		local ok = pcall(function()
			path:ComputeAsync(a.root.Position, goal)
		end)
		nav.computing = false
		if ok and path.Status == Enum.PathStatus.Success then
			nav.points = path:GetWaypoints()
			nav.index = 2
			nav.goal = goal
			nav.failed = 0
		else
			nav.points = nil
			nav.failed = (nav.failed or 0) + 1
		end
	end)
end

-- one step toward `goal`: straight when the way's clear, along a path when it isn't; unsticks itself
----- How a body goes -----
-- The last word on every step. Toward `point`, but as a body goes: it leans into a turn instead of
-- pivoting on the spot, and with room to, it wanders a little off the ruled line (each to his own
-- drift). A step is a direction, kept up by the watch at the foot of this module: a body nobody is
-- steering stops by itself.
local function go(a, point: Vector3, wander: boolean?)
	local nav = a.nav
	local to = flat(point - a.root.Position)
	local d = to.Magnitude
	if d < 0.5 then
		nav.going, nav.heading = nil, nil
		a.humanoid:Move(Vector3.zero)
		return
	end
	local want = to.Unit
	if wander and d > 5 then
		want = CFrame.Angles(0, math.noise(now() * 0.3, nav.seed or 0, 3) * math.clamp((d - 5) / 14, 0, 1) * 0.55, 0) * want
	end
	local had = nav.heading
	if had and now() - (nav.going or 0) < 0.4 then
		local turned = had:Lerp(want, 0.5)
		want = if turned.Magnitude > 0.05 then turned.Unit else want
	end
	-- (pass 9g-8) a body on dry footing takes no step off the edge into water or a drop with no floor: every way of
	-- moving comes through here - the chase, the circling, the crowding. (A swimmer swims; one already wading wades out.)
	local feet = a.humanoid.FloorMaterial
	if feet ~= Enum.Material.Air and feet ~= Enum.Material.Water and not floorAt(a.root.Position + want * 2.5, 9) and floorAt(a.root.Position, 9) then
		nav.going, nav.heading = nil, nil
		a.humanoid:Move(Vector3.zero)
		return
	end
	nav.heading = want
	nav.going = now()
	a.humanoid:Move(want)
end

-- What you can do at a wall, they can (the same reaches as yours: 1.1 to 3.4 studs is a vault, up
-- to 7.2 a climb, with your own animations). True if it has begun: the body is carried over, and
-- nothing else moves it until it is down.
local function traverse(a, toward: Vector3): boolean
	local nav = a.nav
	if nav.traversing or now() < (nav.traverseAt or 0) or a.busy or a.down then
		return false
	end
	local pos = a.root.Position
	local look = flat(toward - pos)
	if look.Magnitude < 2 then
		return false
	end
	look = look.Unit
	refreshSight()
	local feet = pos.Y - 3
	if not a.att or not a.align then
		return false
	end
	local wall = workspace:Raycast(Vector3.new(pos.X, feet + 1.4, pos.Z), look * 3.6, sightParams) or workspace:Raycast(pos + Vector3.new(0, 0.8, 0), look * 3.6, sightParams)
	if not wall or math.abs(wall.Normal.Y) > 0.5 then
		return false
	end
	local face = wall.Position
	local top = workspace:Raycast(Vector3.new(face.X, feet + 8.5, face.Z) + look * 0.7, Vector3.new(0, -8.5, 0), sightParams)
	if not top or top.Normal.Y < 0.7 then
		return false
	end
	local height = top.Position.Y - feet
	if height < 1.1 or height > 7.2 or workspace:Raycast(top.Position + Vector3.new(0, 0.3, 0), Vector3.new(0, 4.5, 0), sightParams) then
		return false
	end
	nav.traverseAt = now() + 1.5
	local start = pos
	local path: (number) -> Vector3
	local duration, anim
	if height <= 3.4 then
		-- over and down the far side, or onto the top if it runs on
		local finish = top.Position + look * 1.4 + Vector3.new(0, 3, 0)
		for d = 1.5, 7, 0.75 do
			local probe = workspace:Raycast(Vector3.new(face.X, top.Position.Y + 3, face.Z) + look * d, Vector3.new(0, -9, 0), sightParams)
			if probe and probe.Material == Enum.Material.Water then
				return false -- (pass 9g-8: never over a wall into water)
			end
			if probe and probe.Position.Y < top.Position.Y - 0.6 then
				finish = probe.Position + look * 1.2 + Vector3.new(0, 3, 0)
				break
			end
		end
		local control = (start + finish) / 2
		control = Vector3.new(control.X, (top.Position.Y + 1.7 - 0.25 * (start.Y + finish.Y)) / 0.5, control.Z)
		path = function(u: number): Vector3
			return start:Lerp(control, u):Lerp(control:Lerp(finish, u), u)
		end
		duration, anim = 0.5, "Vault"
	else
		-- up the face first, then over the lip
		local hang = Vector3.new(face.X, top.Position.Y + 0.6, face.Z) - look * 0.9
		local finish = top.Position + look * 1.3 + Vector3.new(0, 3, 0)
		path = function(u: number): Vector3
			if u < 0.62 then
				local k = u / 0.62
				return start:Lerp(hang, k * k * (3 - 2 * k))
			end
			local k = (u - 0.62) / 0.38
			return hang:Lerp(finish, 1 - (1 - k) ^ 2)
		end
		duration, anim = 0.45 + height * 0.06, "Climb"
	end
	nav.traversing = true
	nav.going, nav.heading = nil, nil
	a.humanoid:Move(Vector3.zero)
	local root = a.root
	local track = Anim.play(a.animator, anim, 0.05)
	if track and track.Length > 0 then
		track:AdjustSpeed(track.Length / duration)
	end
	-- carried by server-owned physics along the path, not an anchored CFrame: clients interpolate it
	pcall(root.SetNetworkOwner, root, nil)
	a.align.CFrame = CFrame.lookAlong(Vector3.zero, look)
	a.align.Enabled = true
	a.humanoid.AutoRotate = false
	local mover = Instance.new("LinearVelocity")
	mover.Attachment0 = a.att
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	mover.MaxForce = math.huge
	mover.VectorVelocity = Vector3.zero
	mover.Parent = root
	task.spawn(function()
		local t0 = now()
		local step = 1 / 60 / duration
		while a.model.Parent and a.state ~= "Dead" do
			local u = math.min(1, (now() - t0) / duration)
			if u >= 1 then
				break
			end
			local u2 = math.min(1, u + step)
			-- feed-forward along the curve, plus a small pull back onto it
			mover.VectorVelocity = (path(u2) - path(u)) / ((u2 - u) * duration) + (path(u) - root.Position) * 8
			game:GetService("RunService").PreSimulation:Wait()
		end
		mover:Destroy()
		release(a)
		nav.traversing = nil
		nav.points, nav.pathAt = nil, 0 -- (the way on is worked out afresh from where it came down)
	end)
	return true
end

function AI.moveTo(a, goal: Vector3, speed: number)
	local nav = a.nav
	if nav.traversing then
		return
	end
	local t = now()
	local pos = a.root.Position
	-- (bodies have weight: they gather a pace and lose it; no two keep quite the same one; and they
	-- ease up as they arrive)
	if not nav.seed then
		nav.seed = math.random() * 1000
	end
	speed *= (1 + math.noise(t * 0.25, nav.seed) * 0.14) * math.clamp(flat(goal - pos).Magnitude / 4.5, 0.5, 1)
	speed *= DemoConfig.LINE.slow(a.model) -- (an ancestor Echo's slow or root)
	local have = a.humanoid.WalkSpeed
	a.humanoid.WalkSpeed = if math.abs(speed - have) < 0.6 then speed else have + (speed - have) * 0.3
	release(a)
	-- stuck? (trying to get somewhere and barely moving for a second)
	if not nav.lastPos or (pos - nav.lastPos).Magnitude > 0.9 or t - (nav.lastCall or 0) > 0.6 then
		nav.lastPos, nav.lastMoved = pos, t
		if nav.lastCall and t - nav.lastCall <= 0.6 then
			nav.stuck = 0
		end
	end
	nav.lastCall = t
	if (goal - pos).Magnitude > 3 and t - nav.lastMoved > 1.1 then
		nav.stuck += 1
		nav.lastMoved = t
		if traverse(a, goal) then
			return -- (over it, rather than round)
		end
		a.humanoid.Jump = true
		local across = flat((goal - pos):Cross(Vector3.yAxis))
		if across.Magnitude > 0.01 then
			-- (pass 9g-8: only onto ground - a sidestep off a jetty is a swim nobody comes back from)
			local side = if nav.stuck % 2 == 0 then 5 else -5
			for _, s in { side, -side } do
				local to = pos + across.Unit * s
				if floorAt(to, 9) then
					nav.sidestepUntil = t + 0.6
					nav.sidestepTo = to
					break
				end
			end
		end
		nav.points = nil
		nav.pathAt = 0
		if nav.stuck >= 2 then
			nav.forcePath = t + 3 -- (the straight line keeps failing: trust only the path for a while)
		end
		computePath(a, goal)
	end
	if nav.sidestepUntil and t < nav.sidestepUntil then
		go(a, nav.sidestepTo)
		return
	end
	local spread = separation(a) * 2.2
	if t > (nav.forcePath or 0) and clearWalk(pos, goal) then
		nav.points = nil
		go(a, goal + spread, true)
		return
	end
	-- (something in the way that a man could simply get over: he does, as you would)
	if traverse(a, goal) then
		return
	end
	-- round the obstacle: (re)compute when there's no path, the goal has wandered, or it's old
	if not nav.points or (nav.goal and (nav.goal - goal).Magnitude > 7) or t - (nav.pathAt or 0) > 2.5 then
		if t - (nav.pathAt or 0) > 0.6 then
			computePath(a, goal)
		end
	end
	local points = nav.points
	if points and points[nav.index] then
		local wp = points[nav.index]
		-- skip ahead to the furthest waypoint already reached
		while points[nav.index + 1] and flat(wp.Position - pos).Magnitude < 2.6 do
			nav.index += 1
			wp = points[nav.index]
		end
		if wp.Action == Enum.PathWaypointAction.Jump then
			a.humanoid.Jump = true
		end
		go(a, wp.Position + spread * 0.5)
	elseif (nav.failed or 0) < 3 then
		-- (the path is still being worked out: wait for it rather than walk into the wall)
		a.humanoid:MoveTo(pos)
	else
		go(a, goal + spread) -- no path there at all: try the straight line anyway
	end
end

function AI.stop(a)
	a.nav.going, a.nav.heading = nil, nil
	a.humanoid:Move(Vector3.zero)
	a.humanoid:MoveTo(a.root.Position)
end

----- Doing (each its own animation; busy while it lasts) -----
local function play(a, name: string, fade: number?, speed: number?)
	-- (no speed given: the body's own tempo, and one of the gesture's ways: Anim)
	return Anim.play(a.animator, if speed then name else Anim.variant(name, a.animator), fade or 0.1, 1, speed)
end

-- a gesture outside the fight's timing begins a beat late (0-0.12s), so a squad never salutes or cheers as one
local function later(a, name: string, fade: number?)
	task.delay(math.random() * 0.12, function()
		if a.model.Parent then
			play(a, name, fade)
		end
	end)
end

local function stopIdle(a)
	if a.idleTrack then
		a.idleTrack:Stop(0.25)
		a.idleTrack = nil
	end
	a.idleName = nil
end

local function idleAnim(a, name: string)
	if a.idleName == name and a.idleTrack and a.idleTrack.IsPlaying then
		return
	end
	stopIdle(a)
	a.idleTrack = play(a, name, 0.3)
	a.idleName = name
end

local function sheathe(a, on: boolean)
	if a.def.sheathes and a.sheathed ~= on and AI.hooks.sheathe then
		a.sheathed = on
		AI.hooks.sheathe(a, on)
	end
end

-- still mine to finish? (not flinched out of it, not ordered elsewhere, its foe not gone past the leash)
local function mine(a, epoch: number, seq: number): boolean
	return a.epoch == epoch and a.seq == seq and a.state == "Active" and not a.down and (a.target == nil or inLeash(a, a.target.root.Position))
end

local function hold(a, seconds: number): boolean
	local epoch, seq = a.epoch, a.seq
	local t0 = now()
	while now() - t0 < seconds do
		task.wait(0.05)
		if not mine(a, epoch, seq) then
			return false
		end
	end
	return true
end

local function runSpeed(a): number
	return a.def.runSpeed * (a.gait or 1) * (a.speed or 1)
end

local function walkSpeed(a): number
	return a.def.walkSpeed * (a.speed or 1)
end

-- closing on a foe d away: at a run from `far`; a Wall's foe keeps up with a sprinter (21) right to its blade's edge
local TRIAL_RUN, TRIAL_FAR = 19, 8
local function closeSpeed(a, d: number, far: number): number
	if a.trial then
		return if d > TRIAL_FAR then TRIAL_RUN * (a.speed or 1) else walkSpeed(a)
	end
	return if d > far then runSpeed(a) else walkSpeed(a)
end

local ACTIONS = {}

-- in and swinging (with the token on that foe)
-- (no blow starts through a hedge or a wall: it would not land, so it comes round first)
local function inLine(a, tgt): boolean
	return clearLine(a.root.Position, tgt.root.Position)
end
ACTIONS.press = function(a, ctx)
	local tgt = ctx.target
	local reach = a.reach or 7
	local epoch, seq = a.epoch, a.seq
	local t0 = now()
	-- Nobody walks a ruled line at a man with a sword. He comes in on a curve, to one side or the
	-- other; and the careful ones check a pace out of reach, to look, before they commit.
	local bend = (if math.random() < 0.5 then 1 else -1) * (0.25 + math.random() * 0.5)
	local checks = math.random() < 0.25 + (if a.temper then a.temper.caution else 0.4) * 0.35
	while now() - t0 < 3 do
		if not mine(a, epoch, seq) or not tgt.root.Parent then
			return
		end
		local d = (tgt.root.Position - a.root.Position).Magnitude
		if d <= reach + 0.5 then
			if inLine(a, tgt) then
				break
			end
			AI.moveTo(a, tgt.root.Position, closeSpeed(a, d, 14))
			task.wait(0.1)
			continue
		end
		local to = unit(tgt.root.Position - a.root.Position)
		if checks and d < reach + 4.5 and d > reach + 2 then
			checks = false
			AI.stop(a)
			if math.random() < 0.6 then
				play(a, if bend > 0 then "AISideL" else "AISideR", 0.08)
			end
			local w0, span = now(), 0.25 + math.random() * 0.4
			while now() - w0 < span do
				if not mine(a, epoch, seq) or not tgt.root.Parent then
					return
				end
				face(a, tgt.root.Position)
				task.wait(0.05)
			end
			release(a)
		end
		local wide = math.clamp((d - reach) / 12, 0, 1) * bend * 6
		AI.moveTo(a, tgt.root.Position - to * (reach - 1.5) + Vector3.new(-to.Z, 0, to.X) * wide, closeSpeed(a, d, 14))
		task.wait(0.1)
	end
	if not mine(a, epoch, seq) or (tgt.root.Position - a.root.Position).Magnitude > reach + 1.5 or not inLine(a, tgt) then
		return
	end
	AI.stop(a)
	AI.noise(a.root.Position, 45)
	-- (no two blows at one foe begin within half a second: they overlap, but each can be read)
	local s, key = side(a.side), keyOf(tgt)
	while now() - (s.lastStart[key] or 0) < 0.5 do
		task.wait(0.05)
		if not mine(a, epoch, seq) then
			return
		end
	end
	s.lastStart[key] = now()
	if ctx.kickFirst and AI.hooks.kick then
		ACTIONS.kick(a, ctx)
		if not mine(a, epoch, seq) then
			return
		end
	end
	if AI.hooks.attack then
		AI.hooks.attack(a, tgt)
	end
	-- and out again, more often than not: a pace back or to the side with his eyes still on the
	-- foe, instead of standing where the answer will land
	if mine(a, epoch, seq) and tgt.root.Parent and not (a.trial and a.trial.plan) and math.random() < 0.55 then
		local from = unit(a.root.Position - tgt.root.Position)
		local aside = Vector3.new(-from.Z, 0, from.X) * (if math.random() < 0.5 then 1 else -1)
		local to = a.root.Position + (if math.random() < 0.5 then from * 3 else aside * 3 + from)
		local s0 = now()
		while now() - s0 < 0.45 and mine(a, epoch, seq) and tgt.root.Parent do
			AI.moveTo(a, to, walkSpeed(a) * 0.8)
			face(a, tgt.root.Position)
			task.wait(0.1)
		end
		release(a)
	end
end

-- waiting your turn: circling at your own place round the foe, now and then a sidestep
ACTIONS.circle = function(a, ctx)
	local tgt = ctx.target
	local radius = if a.trial and a.trial.plan then math.max(12, (a.reach or 7) + 3.5) else (a.reach or 7) + 3.5
	local angle = ctx.slotAngle or math.random() * math.pi * 2
	local drift = if math.random() < 0.5 then 1 else -1
	local epoch, seq = a.epoch, a.seq
	local t0 = now()
	local stepped = false
	local span = 1.2 + math.random() * 0.8
	-- He waits his turn the way a man does, not the way a clock does: a few paces round, a stop to
	-- look, a pace in or out, sometimes back the way he came. Each stretch is its own length.
	local stretch = { untilT = 0, pace = 0, rest = false, reach = 0 }
	while now() - t0 < span do
		if not mine(a, epoch, seq) or not tgt.root.Parent then
			return
		end
		local toMe = flat(a.root.Position - tgt.root.Position)
		if toMe.Magnitude > radius + 7 then
			-- still a way off: close in first (its place in the ring may be behind a wall from here)
			AI.moveTo(a, tgt.root.Position, closeSpeed(a, toMe.Magnitude, 30))
		else
			local tt = now()
			if tt >= stretch.untilT then
				local roll = math.random()
				stretch.rest = roll < 0.28
				stretch.untilT = tt + (if stretch.rest then 0.25 + math.random() * 0.5 else 0.35 + math.random() * 0.9)
				stretch.pace = 0.025 + math.random() * 0.06
				stretch.reach = (math.random() - 0.5) * 3
				if roll > 0.86 then
					drift = -drift
				end
			end
			local resting = stretch.rest
			if not resting then
				angle += drift * stretch.pace
			end
			local r = radius + stretch.reach
			local spot = tgt.root.Position + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
			if not clearLine(tgt.root.Position + Vector3.yAxis, spot + Vector3.yAxis) then
				-- a wall where its place would be: round the foe from where it stands instead, the other way
				drift = -drift
				angle = math.atan2(toMe.Z, toMe.X) + drift * 0.3
			else
				if resting then
					AI.stop(a)
				else
					AI.moveTo(a, spot, walkSpeed(a) * 0.6)
				end
				face(a, tgt.root.Position)
			end
		end
		if not stepped and math.random() < 0.06 then
			stepped = true
			play(a, if drift > 0 then "AISideL" else "AISideR", 0.05)
		end
		task.wait(0.1)
	end
	release(a)
end

-- round to the foe's back while a friend keeps it busy, then in
ACTIONS.flank = function(a, ctx)
	local tgt = ctx.target
	local key = keyOf(tgt)
	side(a.side).flanker[key] = a
	AI.bark(a, "flank") -- (said, not pointed: a hand thrown up mid-fight reads as a flinch)
	local epoch, seq = a.epoch, a.seq
	local t0 = now()
	while now() - t0 < 3.4 do
		if not mine(a, epoch, seq) or not tgt.root.Parent then
			return
		end
		-- wide of the foe, not through it
		local behind = tgt.root.Position - tgt.root.CFrame.LookVector * 6
		local toMe = flat(a.root.Position - tgt.root.Position)
		local goal = behind
		if toMe.Magnitude > 0.1 and toMe.Unit:Dot(tgt.root.CFrame.LookVector) > 0.2 then
			local sideways = tgt.root.CFrame.RightVector * (if tgt.root.CFrame.RightVector:Dot(toMe) > 0 then 1 else -1)
			goal = tgt.root.Position + sideways * 9
		end
		if (behind - a.root.Position).Magnitude < 3 then
			break
		end
		AI.moveTo(a, goal, runSpeed(a))
		task.wait(0.1)
	end
	if mine(a, epoch, seq) and takeToken(a, key) then
		ACTIONS.press(a, ctx)
	end
	if side(a.side).flanker[key] == a then
		side(a.side).flanker[key] = nil
	end
end

-- guard up: blows from the front glance off while it's raised
ACTIONS.guard = function(a, ctx)
	local tgt = ctx.target
	AI.stop(a)
	a.guarding = true
	a.lastReact = now()
	local track = play(a, a.def.blockAnim or "Block", 0.08)
	local epoch, seq = a.epoch, a.seq
	local t0 = now()
	local span = 0.7 + math.random() * 0.8
	local answer = false
	while now() - t0 < span do
		if not mine(a, epoch, seq) or not tgt.root.Parent then
			break
		end
		face(a, tgt.root.Position)
		if (a.guardedAt or 0) >= t0 then
			answer = true -- (a blow turned on the guard: answer it before the next comes)
			break
		end
		task.wait(0.05)
	end
	a.guarding = false
	if track then
		track:Stop(0.15)
	end
	release(a)
	if answer and mine(a, epoch, seq) and takeToken(a, keyOf(tgt)) then
		a.quick = 0.6
		ACTIONS.press(a, ctx)
		a.quick = nil
	end
end

-- out of reach of a blow that's coming: a quick step back or to the side
ACTIONS.evade = function(a, ctx)
	local tgt = ctx.target
	local away = unit(flat(a.root.Position - tgt.root.Position), -a.root.CFrame.LookVector)
	local name, dir
	local r = math.random()
	if r < 0.5 then
		name, dir = "AIBackstep", away
	else
		local left = r < 0.75
		local across = away:Cross(Vector3.yAxis).Unit * (if left then 1 else -1)
		name, dir = if left then "AISideL" else "AISideR", (across + away * 0.4).Unit
	end
	-- not into a wall
	if not clearWalk(a.root.Position, a.root.Position + dir * 6) then
		dir, name = away, "AIBackstep"
	end
	a.lastReact = now()
	-- (the quick ones go clean out of it, the way you do: a roll, twice as far)
	local roll = math.random() < 0.15 + (if a.temper then a.temper.cunning else 0.4) * 0.3 and clearWalk(a.root.Position, a.root.Position + dir * 12)
	face(a, if roll then a.root.Position + dir * 6 else tgt.root.Position)
	play(a, if roll then "Dodge" else name, 0.04)
	if AI.hooks.push then
		AI.hooks.push(a, dir, if roll then 12 else 6, if roll then 0.42 else 0.3)
	end
	hold(a, if roll then 0.5 else 0.4)
	release(a)
end

-- a kick at a raised guard: breaks it, shoves you back
ACTIONS.kick = function(a, ctx)
	local tgt = ctx.target
	AI.stop(a)
	face(a, tgt.root.Position)
	AI.bark(a, "kick")
	a.lastKick = now()
	local tell = if a.trial then 0.4 else 0.24 -- (a Wall's foe: Enemies' TELL)
	play(a, "AIKick", 0.05, if a.trial then 0.24 / tell else nil)
	if AI.hooks.fireAll then
		AI.hooks.fireAll("Telegraph", a.model, true, tell, tgt.model) -- (unblockable: red, and the edge if it's behind you)
	end
	if not hold(a, tell) then
		return
	end
	if tgt.root.Parent and (tgt.root.Position - a.root.Position).Magnitude < 7 and AI.hooks.kick then
		AI.hooks.kick(a, tgt)
	end
	hold(a, 0.35)
	release(a)
end

-- from a few strides out: a leap and a slam
ACTIONS.leap = function(a, ctx)
	local tgt = ctx.target
	AI.stop(a)
	a.lastLeap = now()
	face(a, tgt.root.Position)
	play(a, a.def.leapAnim or "AILeap", 0.08)
	if AI.hooks.fireAll then
		AI.hooks.fireAll("Telegraph", a.model, true, 0.7, tgt.model)
	end
	if not hold(a, 0.3) then
		return
	end
	local d = (tgt.root.Position - a.root.Position).Magnitude
	if AI.hooks.push then
		AI.hooks.push(a, unit(flat(tgt.root.Position - a.root.Position), a.root.CFrame.LookVector), math.max(0, d - 4), 0.4)
	end
	a.humanoid.Jump = true
	if not hold(a, 0.4) then
		return
	end
	if AI.hooks.slam then
		AI.hooks.slam(a, tgt)
	end
	hold(a, 0.45)
	release(a)
end

-- a blow landed, or the foe's down: a moment to crow about it
ACTIONS.taunt = function(a, ctx)
	AI.stop(a)
	face(a, ctx.target.root.Position)
	AI.bark(a, "taunt", true)
	later(a, a.def.tauntAnim or "AITaunt", 0.1)
	a.lastTaunt = now()
	hold(a, 1.1)
	release(a)
end

-- alone against too many, or hurt: a shout that brings friends running
ACTIONS.call = function(a, ctx)
	AI.stop(a)
	face(a, ctx.target.root.Position)
	AI.bark(a, "call", true)
	if ctx.dist > 9 then -- (up close it's only shouted)
		later(a, "AIShout", 0.1)
	end
	a.lastCall = now()
	side(a.side).lastCall = now()
	AI.alert(a, ctx.target, 90)
	hold(a, 0.9)
	release(a)
end

-- badly hurt: back toward friends (or home) to catch a breath
ACTIONS.retreat = function(a, ctx)
	AI.bark(a, "fall")
	local friends = friendsNear(a, 60)
	local to = a.home.Position
	if #friends > 0 then
		local c = Vector3.zero
		for _, b in friends do
			c += b.root.Position
		end
		to = c / #friends
	end
	local away = flat(a.root.Position - ctx.target.root.Position)
	if away.Magnitude > 0.01 then
		to = to:Lerp(a.root.Position + away.Unit * 16, 0.5)
	end
	local epoch, seq = a.epoch, a.seq
	local t0 = now()
	while now() - t0 < 2.4 do
		if not mine(a, epoch, seq) then
			return
		end
		AI.moveTo(a, to, runSpeed(a))
		task.wait(0.1)
	end
	a.retreatedAt = now()
	-- a breath: the worst of it comes back
	a.humanoid.Health = math.min(a.humanoid.MaxHealth, a.humanoid.Health + a.humanoid.MaxHealth * 0.08)
	release(a)
end

-- a friend down or nearly: between them and whoever's on them
ACTIONS.cover = function(a, ctx)
	local threat = ctx.coverThreat
	local wardRoot = ctx.coverRoot
	AI.bark(a, "cover")
	local epoch, seq = a.epoch, a.seq
	local t0 = now()
	while now() - t0 < 2.5 do
		if not mine(a, epoch, seq) or not wardRoot.Parent or not threat.root.Parent then
			return
		end
		local between = wardRoot.Position + unit(flat(threat.root.Position - wardRoot.Position)) * 4
		if (between - a.root.Position).Magnitude < 2.5 then
			break
		end
		AI.moveTo(a, between, runSpeed(a))
		task.wait(0.1)
	end
	if not mine(a, epoch, seq) then
		return
	end
	a.lastCover = now()
	ctx.target = threat
	if takeToken(a, keyOf(threat)) then
		ACTIONS.press(a, ctx)
	else
		ACTIONS.guard(a, ctx)
	end
end

-- is there a way to it on foot? (a path that ends at it, and no swim: go() keeps a body out of the water) - yields
local function reachable(a, pos: Vector3): boolean
	local path = PathfindingService:CreatePath(pathParams)
	local ok = pcall(function()
		path:ComputeAsync(a.root.Position, pos)
	end)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return false
	end
	local points = path:GetWaypoints()
	for _, wp in points do
		if wp.Label == "Water" then
			return false
		end
	end
	local last = points[#points]
	return last ~= nil and math.abs(last.Position.Y - (pos.Y - 3)) < 4.5
end

-- can't be got at (up a wall, on a ledge, over water): first it asks the ground for a way; with none it stands off
-- where it can watch, and after long enough at it walks home. It comes back in on the first path that reaches.
ACTIONS.regroup = function(a, ctx)
	local tgt, un = ctx.target, a.unreach
	local epoch, seq = a.epoch, a.seq
	local function resume()
		if a.unreach == un then
			a.unreach, a.unreachPast = nil, { key = un.key, since = un.since, n = un.n + 1, t = now() }
		end
	end
	-- (it may only have been slow going: a fresh way clears it at once, though not a third time running)
	if un.n < 2 and reachable(a, tgt.root.Position) then
		resume()
		return
	end
	if not mine(a, epoch, seq) or not tgt.root.Parent then
		return
	end
	un.at = un.at or tgt.root.Position
	local to = a.home.Position
	if now() - un.since < 10 then
		local away = unit(flat(a.root.Position - tgt.root.Position), -a.root.CFrame.LookVector)
		to = Vector3.new(tgt.root.Position.X, a.root.Position.Y, tgt.root.Position.Z) + away * ((a.reach or 7) + 8)
	end
	local t0 = now()
	while now() - t0 < 1.6 do
		if not mine(a, epoch, seq) or not tgt.root.Parent then
			return
		end
		if flat(to - a.root.Position).Magnitude > 2.5 then
			AI.moveTo(a, to, walkSpeed(a))
		else
			AI.stop(a)
		end
		face(a, tgt.root.Position)
		task.wait(0.1)
	end
	release(a)
	-- (after two false starts, only once the foe has gone somewhere new)
	if mine(a, epoch, seq) and tgt.root.Parent and (un.n < 2 or (tgt.root.Position - un.at).Magnitude > 6) and reachable(a, tgt.root.Position) then
		resume()
	end
end

----- Choosing -----
-- every beat: score what could be done by how things stand and the fighter's temper; do the best
local function decide(a, ctx): string
	if a.trial and a.trial.rest and now() < a.cooldown then
		return "circle" -- (a Wall's guardian at rest: no kick, flank or leap out of it)
	end
	if a.trial and a.trial.plan then
		-- a planned foe only presses or waits: its turn is the Wall's to give (trial.turn)
		return if now() < (a.cooldown or 0) or (a.trial.turn and not a.trial.turn(a)) then "circle" else "press"
	end
	local tm = a.temper
	local d, hp = ctx.dist, ctx.hp
	local scores = {}
	local function score(name: string, v: number)
		if a.ordered and a.ordered.action == name and now() < a.ordered.untilT then
			v += 0.8 -- (the leader said so)
		end
		if v > 0 then
			scores[name] = v + (math.random() - 0.5) * 0.18
		end
	end
	local reach = a.reach or 7
	-- a turn to swing: a free place at the foe, and breath back from the last blow
	local free = (ctx.hasToken or ctx.tokenFree) and now() >= (a.cooldown or 0)
	local shaken = if a.shaken then 0.3 else 0
	score("press", (if free then 0.55 + tm.aggression * 0.4 else 0) - (if hp < 0.3 and not a.def.hunter then tm.caution * 0.4 else 0) - shaken * 0.5)
	score("circle", if free then 0.15 else 0.45 + tm.caution * 0.15)
	score("flank", if not free and ctx.friendsOnIt >= 1 and not ctx.behind and d < 30 and not ctx.flankTaken then 0.35 + tm.cunning * 0.4 else 0)
	local habit = ctx.habit
	if ctx.incoming and d < reach + 2 and now() - (a.lastReact or 0) > 1.5 - tm.cunning then
		score("guard", if a.def.noGuard then 0 else 0.5 + tm.caution * 0.45 + (if habit and habit.spam >= 3 then 0.5 else 0))
		score("evade", 0.4 + tm.cunning * 0.45)
	end
	if ctx.blocking and d < 6.5 and now() - (a.lastKick or 0) > (if habit and habit.turtle > 1.5 then 2.5 else 4) then
		score("kick", 0.55 + tm.aggression * 0.35)
	end
	if d > 11 and d < 22 and ctx.clear and free and now() - (a.lastLeap or 0) > 9 and a.def.leaps then
		score("leap", 0.3 + tm.aggression * 0.35)
	end
	-- (a taunt is thrown across the gap, never in the middle of the swords: only with the foe well out
	-- of reach, and not often)
	if d > 12 and d < 34 and now() - (a.lastTaunt or 0) > 15 and not a.squad then
		score("taunt", (if ctx.justHit then 0.5 else 0.3) + tm.aggression * 0.2)
	end
	if (ctx.foesNear >= 2 and ctx.friendsNear == 0 or hp < 0.5) and now() - (a.lastCall or 0) > 14 and now() - side(a.side).lastCall > 5 and ctx.friendsFar > 0 then
		score("call", 0.55 + tm.cunning * 0.2)
	end
	if not a.trial and hp < 0.28 + shaken * 0.4 and now() - (a.retreatedAt or 0) > 25 and not a.def.focus and not a.def.undying then
		score("retreat", 0.45 + tm.caution * 0.5 + shaken)
	end
	if ctx.coverThreat and now() - (a.lastCover or 0) > 5 then
		score("cover", 0.6 + (1 - tm.aggression) * 0.3)
	end
	local best, bestV = "circle", -math.huge
	for name, v in scores do
		if v > bestV then
			best, bestV = name, v
		end
	end
	return best
end

-- tell your side: they all know where the foe is now
function AI.alert(a, target, radius: number)
	local s = side(a.side)
	know(s, keyOf(target), target.root.Position)
	for _, b in AI.agents do
		if b ~= a and b.side == a.side and fit(b) and not b.target and not b.def.alone and (b.root.Position - a.root.Position).Magnitude < radius and inLeash(b, target.root.Position) then
			b.alerted = { pos = target.root.Position, t = now(), player = target.player }
		end
	end
end

local function stillThere(t): boolean
	if not t.root.Parent or t.humanoid.Health <= 0 then
		return false
	end
	if t.player then
		return playerTarget(t.player) ~= nil
	end
	return fit(t.agent)
end

local function wants(a, t): boolean
	if t.player then
		return hostileToPlayer(a, t.player)
	end
	return hostile(a, t.agent)
end

-- where a squad member may fight: round its leader, round its post, or nowhere
local function leaderRoot(a): BasePart?
	local c = a.squad and a.squad.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function ground(a): (Vector3?, number)
	local sq = a.squad and AI.squads[a.squad]
	if not sq then
		return nil, a.def.leash or 200
	end
	local lr = leaderRoot(a)
	if sq.order == "hold" or sq.order == "go" then
		return a.spot or a.root.Position, 22
	elseif sq.order == "guard" then
		return lr and lr.Position, 15
	elseif sq.order == "stand" then
		return a.root.Position, 0
	end
	return lr and lr.Position, if sq.order == "attack" then 60 else 30
end

-- a Wall's foe (its Trial mark) always knows you are there: no creeping or Mantle hides you from it, this far
local TRIAL_SIGHT = 200

local function chooseTarget(a)
	local trial = a.model:GetAttribute("Trial") ~= nil
	local sq = a.squad and AI.squads[a.squad]
	if sq and sq.order == "attack" and sq.target and stillThere(sq.target) then
		a.seenAt = now()
		return sq.target
	end
	local centre, radius = ground(a)
	local s = side(a.side)
	local current = a.target
	if current and stillThere(current) and wants(a, current) then
		local pos = current.root.Position
		local d = (pos - a.root.Position).Magnitude
		local creeping = hidden(current.model)
		if d < (if trial then TRIAL_SIGHT elseif creeping then 3.5 else 9) or a.def.hunter or AI.sees(a, pos, (a.def.aggro or 60) * 1.5, creeping) then
			a.seenAt = now()
			know(s, keyOf(current), pos)
		elseif s.known[keyOf(current)] and now() - s.known[keyOf(current)].t < 2 then
			a.seenAt = now() -- (a friend still has eyes on it)
		end
		local inGround = if centre then (pos - centre).Magnitude < radius + 8 else (pos - a.home.Position).Magnitude < radius
		if inGround and now() - (a.seenAt or 0) < 7 then
			return current
		end
		-- lost: remember where it was last seen and go and look (gone past the leash: let it go, and home)
		a.lost = if inGround then { pos = (s.known[keyOf(current)] or { pos = pos }).pos, t = now(), player = current.player } else nil
	end
	if now() < (a.nextScan or 0) then
		return nil
	end
	a.nextScan = now() + 0.2 + math.random() * 0.1
	local best, bestD = nil, math.huge
	for _, t in foesOf(a) do
		local pos = t.root.Position
		local d = (pos - a.root.Position).Magnitude
		if centre and (pos - centre).Magnitude > radius then
			-- outside my ground: only if it's already on me or the one I walk with
			local on = t.agent and t.agent.target
			local onMe = on and on.agent == a
			local onLeader = on and a.squad ~= nil and on.player == a.squad
			if not (onMe or (onLeader and radius > 0)) then
				continue
			end
		elseif not centre and (pos - a.home.Position).Magnitude > radius then
			continue -- (past my leash)
		end
		local known = s.known[keyOf(t)]
		-- (a hunter came here for a fight: it needs no line of sight to find one)
		local creeping = hidden(t.model)
		-- (pass 9g-5: one who works alone - def.alone - learns nothing from its side)
		local spared = t.player ~= nil and a.spared[t.player] ~= nil
		local seen = d < (if trial then TRIAL_SIGHT elseif creeping then 3 else 8) or (a.def.hunter and not spared and d < (a.def.aggro or 60) * 1.4) or AI.sees(a, pos, nil, creeping) or (known ~= nil and not a.def.alone and now() - known.t < 6 and d < 80)
		if seen then
			local weight = d - (if t.player then 3 else 0)
			if weight < bestD then
				best, bestD = t, weight
			end
		end
	end
	if best then
		a.seenAt = now()
		a.lost = nil
		if not current then
			AI.bark(a, "spot")
			if not a.def.alone then -- (pass 9g-5: nor calls the rest)
				AI.alert(a, best, 60)
			end
		end
	end
	return best
end

local function context(a, tgt)
	local d = (tgt.root.Position - a.root.Position).Magnitude
	local key = keyOf(tgt)
	local s = side(a.side)
	local combat = AI.hooks.combat and AI.hooks.combat()
	local incoming, blocking = false, false
	local habit = nil
	if tgt.player and combat then
		-- (no incoming off a player's swing start: guarding on the frame you swing read as psychic; spam is turned in Enemies.damage)
		blocking = combat.isBlocking(tgt.player)
		-- the side reads the foe's habits: spam (swings in 2 s), rolls into a telegraph, time turtled
		local k = s.known[key]
		if k and combat.swingCount and combat.dodgeAge then
			habit = k.habit or { spam = 0, roll = 0, turtle = 0, at = now() }
			k.habit = habit
			local dt = now() - habit.at
			if dt >= 0.1 then -- (once per beat for the whole side, however many are reading)
				habit.at = now()
				habit.spam += (combat.swingCount(tgt.player, 2) - habit.spam) * (1 - math.exp(-dt / 3))
				habit.turtle = if blocking then habit.turtle + dt else 0
				local rolledAt = now() - combat.dodgeAge(tgt.player)
				if rolledAt > (habit.rolledAt or 0) + 0.2 then
					habit.rolledAt = rolledAt
					local telegraphed = false
					for _, b in AI.agents do
						if b.side == a.side and b.swinging and b.target and keyOf(b.target) == key then
							telegraphed = true
							break
						end
					end
					habit.roll += ((if telegraphed then 1 else 0) - habit.roll) * 0.35
				end
			end
		end
	elseif tgt.agent then
		incoming = tgt.agent.swinging == true and tgt.agent.target ~= nil and tgt.agent.target.agent == a
		blocking = tgt.agent.guarding == true
	end
	local friendsOn, friendsNearN, friendsFar = 0, 0, 0
	for _, b in AI.agents do
		if b ~= a and b.side == a.side and fit(b) then
			local bd = (b.root.Position - a.root.Position).Magnitude
			if bd < 25 then
				friendsNearN += 1
				if b.target and keyOf(b.target) == key then
					friendsOn += 1
				end
			elseif bd < 90 then
				friendsFar += 1
			end
		end
	end
	local foes = foesOf(a)
	local foesNear = 0
	for _, f in foes do
		if (f.root.Position - a.root.Position).Magnitude < 22 then
			foesNear += 1
		end
	end
	-- someone of mine down (or nearly) with a foe on them: a friend, or the one I walk with
	local coverRoot, coverThreat = nil, nil
	do
		local function threatOn(root: BasePart, isPlayer: Player?, friend)
			for _, f in foes do
				local ft = f.agent and f.agent.target
				if ft and ((isPlayer and ft.player == isPlayer) or (friend and ft.agent == friend)) and (f.root.Position - root.Position).Magnitude < 12 then
					return f
				end
			end
			return nil
		end
		local lr = leaderRoot(a)
		local lh = lr and lr.Parent:FindFirstChildOfClass("Humanoid")
		if lr and lh and lh.Health < lh.MaxHealth * 0.35 then
			local f = threatOn(lr, a.squad, nil)
			if f then
				coverRoot, coverThreat = lr, f
			end
		end
		if not coverThreat then
			for _, b in friendsNear(a, 30) do
				if b.humanoid.Health < b.humanoid.MaxHealth * 0.3 then
					local f = threatOn(b.root, nil, b)
					if f then
						coverRoot, coverThreat = b.root, f
						break
					end
				end
			end
		end
	end
	-- my place round the foe while I wait: spread evenly among those waiting on it
	local waiting = {}
	for _, b in AI.agents do
		if b.side == a.side and b.target and keyOf(b.target) == key and fit(b) then
			table.insert(waiting, b)
		end
	end
	table.sort(waiting, function(x, y)
		return x.id < y.id
	end)
	local slot = table.find(waiting, a) or 1
	local flanker = s.flanker[key]
	return {
		target = tgt,
		dist = d,
		hp = a.humanoid.Health / a.humanoid.MaxHealth,
		hasToken = holds(a, key),
		tokenFree = holders(s, key) < most(a),
		friendsOnIt = friendsOn,
		friendsNear = friendsNearN,
		friendsFar = friendsFar,
		foesNear = foesNear,
		behind = tgt.root.CFrame.LookVector:Dot(unit(flat(a.root.Position - tgt.root.Position))) < -0.4,
		flankTaken = flanker ~= nil and flanker ~= a and fit(flanker),
		incoming = incoming,
		blocking = blocking,
		clear = clearWalk(a.root.Position, tgt.root.Position),
		justHit = a.landedAt ~= nil and now() - a.landedAt < 1.5,
		coverRoot = coverRoot,
		coverThreat = coverThreat,
		slotAngle = (slot - 1) * (math.pi * 2 / math.max(1, #waiting)),
		waiting = waiting,
		habit = habit,
	}
end

-- the leader reads the fight and calls it: one order every few breaths, to whoever suits it
local function lead(a, ctx)
	if now() < (a.nextOrder or 0) then
		return
	end
	a.nextOrder = now() + 5 + math.random() * 3
	local key = keyOf(ctx.target)
	local pick, action = nil, nil
	for _, b in ctx.waiting do
		if b ~= a and not b.busy then
			if b.humanoid.Health < b.humanoid.MaxHealth * 0.3 then
				pick, action = b, "retreat"
				break
			elseif ctx.blocking and holds(b, key) then
				pick, action = b, "kick"
			elseif not pick and not holds(b, key) and not ctx.flankTaken then
				pick, action = b, "flank"
			end
		end
	end
	if pick then
		pick.ordered = { action = action, untilT = now() + 4 }
		if action == "kick" then
			pick.lastKick = 0
		end
		AI.bark(a, "order", true)
		if ctx.dist > 10 then -- (a pointed order only from out of the fight)
			later(a, "AIPoint", 0.1)
		end
	end
end

----- At rest -----
local function nearestPlayer(pos: Vector3, range: number): (Player?, BasePart?)
	local best, bestRoot, bestD = nil, nil, range
	for _, player in Players:GetPlayers() do
		local t = playerTarget(player)
		if t then
			local d = (t.root.Position - pos).Magnitude
			if d < bestD then
				best, bestRoot, bestD = player, t.root, d
			end
		end
	end
	return best, bestRoot
end

local STAND_IDLES = { "AILook", "AILean", "AIStretch", "AILook" }
local function routine(a)
	local t = now()
	local pos = a.root.Position
	if a.side == "dead" then
		-- the dead just go back to where they rose
		if (pos - a.home.Position).Magnitude > 5 then
			AI.moveTo(a, a.home.Position, walkSpeed(a))
		end
		return
	end
	local r = a.routine or "post"
	sheathe(a, r ~= "sharpen")
	-- a patrol: its route, a look about at each turn
	if r == "patrol" and a.route and #a.route > 0 then
		local wp = a.route[a.routeIndex or 1]
		if flat(pos - wp).Magnitude > 3.5 then
			stopIdle(a)
			a.waitUntil = nil
			AI.moveTo(a, wp, walkSpeed(a) * 0.75)
			return
		end
		if not a.waitUntil then
			a.waitUntil = t + 2.5 + math.random() * 2.5
			AI.stop(a)
			idleAnim(a, "AILook")
		elseif t > a.waitUntil then
			a.waitUntil = nil
			a.routeIndex = (a.routeIndex or 1) % #a.route + 1
		end
		return
	end
	-- a wanderer: somewhere near home, a pause, somewhere else
	if r == "wander" then
		if not a.wanderTo or t > (a.wanderUntil or 0) then
			local angle = math.random() * math.pi * 2
			local to = a.home.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (4 + math.random() * 9)
			if clearWalk(pos, to) then
				a.wanderTo = to
				a.wanderUntil = t + 9 + math.random() * 8
			end
		end
		if a.wanderTo and flat(pos - a.wanderTo).Magnitude > 3 then
			stopIdle(a)
			AI.moveTo(a, a.wanderTo, walkSpeed(a) * 0.6)
			return
		end
	elseif flat(pos - a.home.Position).Magnitude > 3.2 then
		-- back to where it belongs
		stopIdle(a)
		a.settled = false
		AI.moveTo(a, a.home.Position, walkSpeed(a) * 0.8)
		return
	elseif not a.settled then
		a.settled = true
		AI.stop(a)
		face(a, pos + a.home.LookVector * 6)
	end
	if t < (a.idleUntil or 0) then
		return
	end
	-- something to do while nothing's happening
	if r == "sit" then
		idleAnim(a, "AISit")
		a.idleUntil = t + 6
	elseif r == "warm" then
		idleAnim(a, "AIWarm")
		a.idleUntil = t + 6
	elseif r == "sharpen" then
		idleAnim(a, "AISharpen")
		a.idleUntil = t + 6
	else
		local name = STAND_IDLES[math.random(1, #STAND_IDLES)]
		if name == "AILean" and a.def.sheathes then
			name = "AILook"
		end
		idleAnim(a, name)
		a.idleUntil = t + (if name == "AILean" then 7 + math.random() * 6 else 4.2 + math.random() * 3)
	end
end

----- Squads -----
local SLOTS = { Vector3.new(-7.5, 0, 1.5), Vector3.new(7.5, 0, 2), Vector3.new(-3, 0, 13) }

-- Where a man who walks with you walks: behind you along the way you came (not pinned to your
-- shoulders, so he doesn't swing round when you turn), at his own distance and to his own side of
-- it, which he changes now and then.
local function trailSpot(a, sq, lr: BasePart, index: number, loose: number): Vector3
	local t = now()
	local trail = sq.trail
	if not trail then
		trail = {}
		sq.trail = trail
	end
	local here = lr.Position
	if trail[1] and flat(here - trail[1]).Magnitude > 30 then
		table.clear(trail) -- (you are suddenly somewhere else: the old road leads nowhere)
	end
	if not trail[1] or flat(here - trail[1]).Magnitude > 2 then
		table.insert(trail, 1, here)
		if #trail > 40 then
			table.remove(trail)
		end
	end
	if not a.followUntil or t > a.followUntil then
		a.followUntil = t + 6 + math.random() * 9
		a.followBack = (3.5 + index * 2.6 + math.random() * 2) * loose
		a.followSide = (math.random() - 0.5) * 7 * loose
	end
	local left = a.followBack
	local at, dir, prev = here, -flat(lr.CFrame.LookVector), here
	for _, p in trail do
		local step = flat(p - prev)
		if step.Magnitude > 0.01 then
			dir = step.Unit
			if step.Magnitude >= left then
				at = prev + dir * left
				left = 0
				break
			end
			left -= step.Magnitude
			at = p
		end
		prev = p
	end
	if left > 0 then
		at += dir * left -- (the road is shorter than his distance: on past its end, the same way)
	end
	return Vector3.new(at.X, here.Y, at.Z) + Vector3.new(-dir.Z, 0, dir.X) * a.followSide
end

local function squadDuty(a)
	local sq = AI.squads[a.squad]
	local lr = leaderRoot(a)
	if not sq or not lr then
		AI.stop(a)
		return
	end
	local index = table.find(sq.members, a) or 1
	local pos = a.root.Position
	local order = sq.order
	local goal
	if order == "hold" or order == "go" then
		goal = a.spot or pos
	elseif order == "guard" then
		local angle = index / #sq.members * math.pi * 2
		goal = lr.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 4
	else
		goal = trailSpot(a, sq, lr, index, if order == "stand" then 1.5 else 1)
	end
	local away = (lr.Position - pos).Magnitude
	if order ~= "hold" and order ~= "go" and away > 120 then
		-- left far behind: it catches up out of sight
		a.model:PivotTo(CFrame.new(goal + Vector3.new(0, 3, 0)))
		return
	end
	sheathe(a, order == "stand" or (order == "follow" and now() - (a.seenAt or 0) > 8))
	local d = flat(goal - pos).Magnitude
	if d > (if a.arrived then 5.5 else 2.2) then
		stopIdle(a)
		a.arrived = false
		-- (he keeps your pace, not his own: a walk when you walk, a run only to make up ground)
		local yours = flat(lr.AssemblyLinearVelocity).Magnitude
		AI.moveTo(a, goal, if d > 22 then math.max(runSpeed(a), 24) elseif d > 9 then math.max(runSpeed(a), yours + 3) else math.clamp(yours + (d - 3) * 0.9, 5.5, runSpeed(a)))
		return
	end
	if not a.arrived then
		a.arrived = true
		AI.stop(a)
		if order == "guard" then
			face(a, pos + unit(flat(pos - lr.Position)) * 6) -- (backs to the one they guard)
		else
			-- (each to his own: mostly out the way you are looking, give or take; sometimes at you)
			face(a, if math.random() < 0.3 then lr.Position else pos + CFrame.Angles(0, (math.random() - 0.5) * 1.4, 0) * lr.CFrame.LookVector * 6)
		end
		a.idleUntil = now() + 3 + math.random() * 4
	elseif now() > (a.idleUntil or 0) then
		idleAnim(a, "AILook")
		a.idleUntil = now() + 6 + math.random() * 6
	end
end

function AI.squad(player: Player)
	local sq = AI.squads[player]
	if not sq then
		sq = { members = {}, order = "follow" }
		AI.squads[player] = sq
	end
	return sq
end

function AI.join(a, player: Player): boolean
	local sq = AI.squad(player)
	if a.squad or #sq.members >= (DemoConfig.SQUAD_MAX or 3) then
		return false
	end
	table.insert(sq.members, a)
	a.squad = player
	a.spot = a.root.Position -- (joined under Hold or Go there: its post is here. With none it drifted off after each foe)
	a.seq += 1
	a.arrived = false
	a.model:SetAttribute("Squad", player.UserId)
	stopIdle(a)
	later(a, "AISalute", 0.1)
	AI.bark(a, "join", true)
	return true
end

function AI.leave(a, quiet: boolean?)
	local player = a.squad
	if not player then
		return
	end
	local sq = AI.squads[player]
	if sq then
		local i = table.find(sq.members, a)
		if i then
			table.remove(sq.members, i)
		end
	end
	a.squad = nil
	a.spot = nil
	a.seq += 1
	a.settled = false
	a.model:SetAttribute("Squad", nil)
	if not quiet and fit(a) then
		AI.bark(a, "part", true)
	end
end

local ORDERS = { follow = true, hold = true, go = true, attack = true, guard = true, stand = true }
-- a hand-sign from the leader: every member who can see or hear it obeys
function AI.order(player: Player, order: string, point: Vector3?, targetModel: Model?): boolean
	local sq = AI.squads[player]
	if not sq or #sq.members == 0 or not ORDERS[order] then
		return false
	end
	if now() - (sq.orderedAt or 0) < 0.5 then
		return false
	end
	sq.orderedAt = now()
	sq.order = order
	sq.target = nil
	if order == "attack" and targetModel then
		for _, b in AI.agents do
			if b.model == targetModel and fit(b) and not b.squad and b.side ~= ALLY then
				sq.target = agentTarget(b)
				-- (pointing at someone makes them fair game for the squad)
				for _, m in sq.members do
					m.grudge[b] = true
				end
			end
		end
	end
	local spoke = false
	for i, m in sq.members do
		-- (its post, a kneeling member's too: up again, it went back to the spot of the order before)
		if order == "hold" then
			m.spot = m.root.Position
		elseif order == "go" and point then
			local angle = i / #sq.members * math.pi * 2
			m.spot = point + (if #sq.members > 1 then Vector3.new(math.cos(angle), 0, math.sin(angle)) * 3.5 else Vector3.zero)
		end
		if fit(m) then
			m.seq += 1
			m.arrived = false
			m.ordered = nil
			if m.target then
				dropToken(m, keyOf(m.target))
			end
			if order == "stand" or order == "follow" or order == "go" or order == "hold" then
				m.target = nil
			end
			if not m.busy then
				stopIdle(m)
				later(m, "AISalute", 0.1)
			end
			if not spoke then
				spoke = true
				AI.bark(m, order, true)
			end
		end
	end
	if AI.onOrder then
		task.spawn(AI.onOrder, player, order)
	end
	return true
end

----- The beat -----
local function duty(a)
	if a.squad then
		squadDuty(a)
		return
	end
	if a.holdUntil and now() < a.holdUntil then
		return -- (someone's talking to it)
	end
	-- told of something (a scream, a body): there at a run, and a look round
	local told = a.investigate
	if told then
		if now() > told.untilT then
			a.investigate = nil
			a.settled = false
		else
			sheathe(a, false)
			if flat(told.pos - a.root.Position).Magnitude > 5 then
				stopIdle(a)
				AI.moveTo(a, told.pos, runSpeed(a))
			else
				AI.stop(a)
				idleAnim(a, "AISearch")
			end
			return
		end
	end
	if a.noticing and now() < a.noticing then
		return -- (something caught its eye: it stands and looks)
	end
	local look = a.lost or a.alerted
	if look and now() - look.t < 10 and a.side ~= ALLY then
		-- something was seen there (by it or by a friend): go and look
		if flat(look.pos - a.root.Position).Magnitude > 5 then
			stopIdle(a)
			AI.moveTo(a, look.pos, runSpeed(a) * 0.8)
		else
			AI.stop(a)
			idleAnim(a, "AISearch")
			if not look.arrived then
				look.arrived = true
				look.t = now() - 7 -- (three breaths of looking, then home)
			end
		end
		return
	end
	if a.heard and now() - a.heard.t < 8 and a.side ~= ALLY and a.side ~= "dead" then
		if flat(a.heard.at - a.root.Position).Magnitude > 6 then
			stopIdle(a)
			AI.moveTo(a, a.heard.at, walkSpeed(a))
			return
		end
		a.heard = nil
	end
	if a.lost or a.alerted then
		a.lost, a.alerted = nil, nil
		a.settled = false
		stopIdle(a)
	end
	routine(a)
end

function AI.think(a)
	if a.busy or a.state ~= "Active" or a.down then
		return
	end
	-- asleep while nobody's near enough to see it
	local t = now()
	if t > (a.nearCheck or 0) then
		a.nearCheck = t + 1
		a.asleep = not a.target and not a.squad and nearestPlayer(a.root.Position, 260) == nil
	end
	if a.asleep then
		return
	end
	local tgt = chooseTarget(a)
	if not tgt then
		if a.target then
			dropToken(a, keyOf(a.target))
			a.target = nil
			release(a)
			if a.side == ALLY and a.landedAt and now() - a.landedAt < 6 then
				later(a, "AICheer", 0.15)
				AI.bark(a, "won")
				a.idleUntil = now() + 1.5
			end
		end
		a.model:SetAttribute("Doing", nil)
		duty(a)
		return
	end
	stopIdle(a)
	sheathe(a, false)
	a.settled = false
	a.arrived = false
	if a.target and keyOf(a.target) ~= keyOf(tgt) then
		dropToken(a, keyOf(a.target))
	end
	a.target = tgt
	-- too far from the one it walks with: break off and catch up
	local lr = leaderRoot(a)
	local sq = a.squad and AI.squads[a.squad]
	if lr and sq and sq.order ~= "hold" and sq.order ~= "go" and (lr.Position - a.root.Position).Magnitude > 55 then
		dropToken(a, keyOf(tgt))
		a.target = nil
		squadDuty(a)
		return
	end
	local ctx = context(a, tgt)
	-- one who rolls every telegraph meets a blow held at the top (Enemies.attack reads it)
	a.feintChance = if a.trial and a.trial.plan then 0 elseif ctx.habit and ctx.habit.roll > 0.4 then ctx.habit.roll * 0.5 else 0
	if a.leader then
		lead(a, ctx)
	end
	local choice = decide(a, ctx)
	if a.ordered and a.ordered.action == choice then
		a.ordered = nil
	end
	if choice == "press" and not takeToken(a, keyOf(tgt)) then
		choice = "circle"
	end
	if choice == "kick" and ctx.dist > 6.5 then
		choice = "press"
		ctx.kickFirst = true
		if not takeToken(a, keyOf(tgt)) then
			choice = "circle"
		end
	end
	-- (can't be got at: closing on it, and no nearer - or still well above or below it - for 2 s. It regroups
	-- instead of hopping at the foot of the wall)
	local nav, key, reach = a.nav, keyOf(tgt), a.reach or 7
	-- (a Wall's foe on your own ground can get at you, however you run: it never stands off)
	local level = a.trial ~= nil and math.abs(tgt.root.Position.Y - a.root.Position.Y) < 4
	if a.unreach and (a.unreach.key ~= key or level) then
		a.unreach = nil
	end
	if not a.unreach then
		local close = ctx.dist <= reach + 1.5 and math.abs(tgt.root.Position.Y - a.root.Position.Y) < 4
		if nav.tryKey ~= key or close or ctx.dist < nav.bestD - 1.5 then
			nav.bestD, nav.gainAt = ctx.dist, t
		elseif t - nav.gainAt > 2 and not level then
			local past = a.unreachPast
			a.unreach = if past and past.key == key and t - past.t < 8 then { key = key, since = past.since, n = past.n } else { key = key, since = t, n = 0 }
		end
	end
	if a.unreach then
		choice = "regroup"
		dropToken(a, key)
	end
	local trying = choice == "press" or choice == "flank" or (choice == "circle" and flat(tgt.root.Position - a.root.Position).Magnitude > reach + 10.5)
	nav.tryKey = if trying then key else nil
	if ctx.hasToken and (choice == "circle" or choice == "retreat" or choice == "call" or choice == "taunt") then
		dropToken(a, keyOf(tgt))
	end
	a.busy = true
	a.action = choice
	a.model:SetAttribute("Doing", choice)
	local epoch = a.epoch
	task.spawn(function()
		local ok, err = pcall(ACTIONS[choice], a, ctx)
		if not ok then
			warn("[AI]", choice, err)
		end
		a.guarding = false
		if a.epoch == epoch then
			a.busy = false
		end
		a.action = nil
	end)
end

-- give a fighter its mind
local nextId = 0
function AI.register(a, sideName: string)
	-- (bodies destroyed without a word: forget them)
	for i = #AI.agents, 1, -1 do
		if not AI.agents[i].model.Parent then
			table.remove(AI.agents, i)
		end
	end
	nextId += 1
	a.id = nextId
	a.side = sideName
	a.seq = 0
	a.nav = { stuck = 0 }
	a.grudge = setmetatable({}, { __mode = "k" })
	a.spared = setmetatable({}, { __mode = "k" }) -- (players a hunter won't sniff out until seen or struck by)
	local r = Random.new()
	a.temper = { aggression = r:NextNumber(0.3, 1), caution = r:NextNumber(0.15, 0.9), cunning = r:NextNumber(0.2, 1) }
	for k, v in a.def.temper or {} do
		a.temper[k] = v
	end
	a.leader = a.def.leader == true
	table.insert(AI.agents, a)
end

function AI.unregister(a, quiet: boolean?)
	local i = table.find(AI.agents, a)
	if i then
		table.remove(AI.agents, i)
	end
	for _, s in sides do
		for _, t in s.tokens do
			t[a] = nil
		end
		for key, f in s.flanker do
			if f == a then
				s.flanker[key] = nil
			end
		end
	end
	if a.squad then
		AI.leave(a, true)
	end
	-- the leader's gone: the rest lose heart
	if a.leader and a.state == "Dead" and not quiet then
		local spoke = false
		for _, b in AI.agents do
			if b.side == a.side and fit(b) and (b.root.Position - a.root.Position).Magnitude < 120 then
				b.shaken = true
				if not spoke then
					spoke = true
					AI.bark(b, "leaderDown", true)
				end
			end
		end
	end
end

-- a blow of theirs landed: remember it (for a taunt), and let the side know where the foe is
-- nobody walks on without being steered: a body whose last step is a third of a second old stops
game:GetService("RunService").Heartbeat:Connect(function()
	local t = now()
	for _, a in AI.agents do
		local nav = a.nav
		if nav and nav.going and t - nav.going > 0.35 then
			nav.going, nav.heading = nil, nil
			if a.humanoid and a.humanoid.Parent then
				a.humanoid:Move(Vector3.zero)
			end
		end
	end
end)

function AI.landed(a, target)
	a.landedAt = now()
	if math.random() < 0.3 then
		AI.bark(a, "hit")
	end
	if target then
		know(side(a.side), keyOf(target), target.root.Position)
	end
end

-- struck (or woken) by a player or another fighter: it knows who, and so do those near
function AI.provoked(a, by)
	if not fit(a) then
		return
	end
	if math.random() < 0.25 then
		AI.bark(a, "hurt")
	end
	a.asleep = false
	if typeof(by) == "Instance" and by:IsA("Player") then
		a.spared[by] = nil
		local t = playerTarget(by)
		if t and hostileToPlayer(a, by) then
			a.seenAt = now()
			if not a.target then
				a.target = t
			end
			AI.alert(a, t, 45)
		end
	elseif typeof(by) == "table" and by ~= a and by.side ~= a.side then
		a.grudge[by] = true
		if not a.target and fit(by) then
			a.seenAt = now()
			a.target = agentTarget(by)
		end
	end
end

-- a player back from death starts clean: nobody is still on them, what the sides knew of them (habits
-- too) is gone, and the hunters don't sniff them out again until they're seen or strike first
function AI.forget(player: Player)
	for _, s in sides do
		s.known[player], s.tokens[player], s.flanker[player], s.lastStart[player] = nil, nil, nil, nil
	end
	for _, a in AI.agents do
		if a.target and a.target.player == player then
			a.target = nil
		end
		-- (only the search for them: another player's trail stays warm)
		if a.lost and a.lost.player == player then
			a.lost = nil
		end
		if a.alerted and a.alerted.player == player then
			a.alerted = nil
		end
		if a.def.hunter then
			a.spared[player] = true
		end
	end
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function()
		AI.forget(player)
	end)
end
Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	watch(player)
end

Players.PlayerRemoving:Connect(function(player)
	local sq = AI.squads[player]
	if sq then
		for _, m in table.clone(sq.members) do
			AI.leave(m, true)
		end
		AI.squads[player] = nil
	end
end)

return AI
