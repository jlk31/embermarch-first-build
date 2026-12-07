--!strict
-- FightSim (SA 2.2): the fight's shared step on Server Authority, required by the server (Combat) and the client
-- (Controller, CameraRig). Nothing here runs on the old path: every caller checks DemoConfig.SA first.
-- One BindToSimulation callback per side runs every hook added with FightSim.add, then the persistent movers.
-- The server's hook (Combat.step) reads each player's Fight InputContext (keys, Face) and writes character.Fight.
-- Simulation callbacks refuse some APIs (GetService among them), so keep hooks to reads, attributes and properties.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players") -- (cached: a simulation callback can't GetService)

local FightSim = {}

FightSim.ACTIONS = { "Light", "Heavy", "Guard", "Roll", "Breath" } -- (Bool; "Face" is the Direction3D the CameraRig fires)

local hooks: { (number) -> () } = {}
local bound = false

-- the persistent movers (SA4): a roll drives the root's FightMove LinearVelocity from the step, never a new instance
-- [root] = { t0, dur, dir, speed(u) }
local moves: { [BasePart]: any } = {}
-- (the entry a newer drive replaced: a replay from before the new one's t0 still drives the old one)
local prev: { [BasePart]: any } = {}

-- (cmd: the client's prediction waits for its own Cmd (seq) in the step, as the server's does, and its clock starts on
-- the frame that saw it. The server drives it in Combat.post, after that frame's step, with that step's time as t0
-- (post's time() is 1/60 past the step's, hence Combat's time() - 1/60; the two speed curves match step for step).
-- Without it the client's roll ran a frame or two ahead of the server's and mispredicted all the way)
function FightSim.drive(root: BasePart, dir: Vector3, duration: number, speed: (number) -> number, cmd: number?, t0: number?)
	if dir.Magnitude < 0.01 or duration <= 0 then
		return
	end
	prev[root] = moves[root]
	moves[root] = { t0 = t0 or time(), cmd = cmd, dur = duration, dir = Vector3.new(dir.X, 0, dir.Z).Unit, speed = speed }
end

-- (client) is this root's own roll on at this step's time, as the server's s.dodgeT says (less its latency grace)
function FightSim.rolling(root: BasePart, grace: number): boolean
	local m, t = moves[root], time()
	if m and prev[root] and t < m.t0 then
		m = prev[root]
	end
	-- (+1/60: the server's dodgeT is set in post, a step after the client's clock starts on the Cmd)
	return m ~= nil and not m.cmd and t >= m.t0 and t - m.t0 < m.dur - grace + 1 / 60
end

-- (review 3) the engine's own JumpAction jumps in its step, past GoServer's jump gate: no height while that gate would
-- refuse (stunned, rolling, a landing's lock). Both steps set it, so the prediction matches. A swimmer's stroke is kept
-- (the StarterCharacter's Humanoid has UseJumpPower on: JumpPower 50 is the live one, measured 2026-12-07)
FightSim.JUMP_POWER = game:GetService("StarterPlayer").CharacterJumpPower
FightSim.JUMP_HEIGHT = game:GetService("StarterPlayer").CharacterJumpHeight
function FightSim.jumpGate(humanoid: Humanoid, ok: boolean)
	ok = ok or humanoid:GetState() == Enum.HumanoidStateType.Swimming
	if humanoid.UseJumpPower then
		local p = if ok then FightSim.JUMP_POWER else 0
		if math.abs(humanoid.JumpPower - p) > 1e-3 then
			humanoid.JumpPower = p
		end
	else
		local h = if ok then FightSim.JUMP_HEIGHT else 0
		if math.abs(humanoid.JumpHeight - h) > 1e-3 then
			humanoid.JumpHeight = h
		end
	end
end

function FightSim.stop(root: BasePart)
	if moves[root] then
		moves[root].dur = 0 -- (the next step lets go of the mover)
	end
end

-- the roll's speed over its length u in [0, 1]: eased in from `start`, settled out (Controller's old loop, same numbers)
function FightSim.rollSpeed(start: number, peak: number): (number) -> number
	return function(u: number): number
		return math.min(peak, math.max(start, peak * u / 0.12)) * (1 - 0.7 * u * u)
	end
end

-- (SA-J) a kick or a slam that throws a player's body (the Fx Shove handler's numbers). On SA the server owns the body
-- and a client's write outside the step is rolled back, so the server's step sets the velocity once
local kicks: { [BasePart]: Vector3 } = {}
function FightSim.shove(player: Player, from: Vector3, power: number, up: number?)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local away = (root.Position - from) * Vector3.new(1, 0, 1)
	if away.Magnitude > 0.1 or up then
		kicks[root] = (if away.Magnitude > 0.1 then away.Unit * power else Vector3.zero) + Vector3.new(0, up or 16, 0)
	end
end

local function stepMoves()
	for root, v in kicks do
		if root.Parent then
			root.AssemblyLinearVelocity = v
		end
	end
	table.clear(kicks)
	local t = time()
	for root, m in moves do
		local lv = root.Parent and root:FindFirstChild("FightMove") :: LinearVelocity?
		if not lv then
			moves[root], prev[root] = nil, nil
			continue
		end
		local p = prev[root]
		if p and t - p.t0 > p.dur + 1 then
			prev[root], p = nil, nil
		end
		if p and t < m.t0 then
			m = p -- (a replay from before this move: the one it replaced)
		elseif m.cmd then
			local ctx = FightSim.context(Players.LocalPlayer)
			local act = ctx and ctx:FindFirstChild("Cmd") :: InputAction?
			local v = act and act:GetState()
			if typeof(v) == "Vector3" and math.round(v.X) == m.cmd then
				m.t0, m.cmd = t, nil
			elseif t - m.t0 > 0.5 then
				moves[root], prev[root] = nil, nil -- (never sent)
				continue
			else
				continue
			end
		end
		local u = if m.dur > 0 then (t - m.t0) / m.dur else 1
		if u < 0 then
			lv.Enabled = false -- (a replay from before the move began: it is still to come, so it is kept)
		elseif u >= 1 then
			-- (let go in the first frames after its end only: held off for the whole second it cancelled the server's
			-- later drive of this mover on the client, an Echoes pull, and snapped)
			if t - m.t0 < m.dur + 2.5 / 60 then
				lv.Enabled = false
			end
			if t - m.t0 > m.dur + 1 and m == moves[root] then
				moves[root], prev[root] = nil, nil -- (kept a second past its end: a replay from inside the roll still drives it)
			end
		else
			lv.LineDirection = m.dir
			lv.LineVelocity = m.speed(u)
			lv.Enabled = true
		end
	end
end

----- (SA movement port, 2026-12-06) the body's own moves on Server Authority -----
-- A slide, a vault, a climb, a lunge, a thorn dash... were client-made LinearVelocities and velocity writes: on SA the
-- server owns the body and never sees them. Now each is one persistent server-made `MoveGo` LinearVelocity on the root,
-- set in the step on both sides: the client from the move it is making (FightSim.claim / want / kick), the server from
-- the Fight context's Go (the live move's velocity), GoKick (a one-off's velocity, or point) and GoMode (move code =
-- kind * 10 + mode, kick code * 1000 + kick seq, move seq) actions: a kick never takes the live move's place,
-- after GoServer has checked the move is allowed now and capped it. On the old path none of this runs.
-- modes: 0 off, 1 line, 2 plane (flat), 3 vector, 4 set the velocity once, 5 put the body at a point once,
-- 6 set the velocity every frame, 7 take a hook (the grapple's rope, kept here as a length: no instance made in the step)
FightSim.GO_KINDS = { "lunge", "carry", "dash", "tdash", "blink", "slide", "glide", "haul", "climb", "exit", "offface", "ladder", "leap", "swim", "drop", "hook", "swing", "fling", "fly", "warp", "run", "jump" }
FightSim.GO_ID = {} :: { [string]: number }
for i, name in FightSim.GO_KINDS do
	FightSim.GO_ID[name] = i
end
-- the mover's force per kind (the old movers' own; never the client's word)
FightSim.GO_FORCE = { lunge = 80000, carry = 80000, dash = 80000, tdash = 80000, run = 80000, slide = 60000, glide = 30000, haul = math.huge, climb = math.huge, fly = 1e7 }
FightSim.ROPE_MAX = 38

-- [root] = the hook a swing hangs from: { at, L (the rope's length, only ever shortened), target }
local ropes: { [BasePart]: any } = setmetatable({} :: any, { __mode = "k" })
FightSim.ropes = ropes
local lastKind: { [BasePart]: string? } = setmetatable({} :: any, { __mode = "k" })
-- a hung body stands on nothing: PlatformStand can't be written in a simulation callback, so it follows the ropes
-- here, each frame, outside the step (both sides)
local stood: { [BasePart]: boolean } = setmetatable({} :: any, { __mode = "k" })
local function standOf(root: BasePart, on: boolean)
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.PlatformStand ~= on then
		humanoid.PlatformStand = on
	end
end
RunService.Heartbeat:Connect(function()
	for root in ropes do
		stood[root] = true
		standOf(root, true)
	end
	for root in stood do
		if not ropes[root] then
			stood[root] = nil
			standOf(root, false)
		end
	end
end)

-- the swing's hang (Thornwork's rule): the arc's low point clears the ground under the hook and under you
local hookParams = RaycastParams.new()
hookParams.FilterType = Enum.RaycastFilterType.Exclude
hookParams.RespectCanCollide = true
hookParams.IgnoreWater = true
function FightSim.hookTarget(at: Vector3, root: BasePart): number
	hookParams.FilterDescendantsInstances = { root.Parent :: Instance }
	local under = workspace:Raycast(at - Vector3.new(0, 3, 0), Vector3.new(0, -80, 0), hookParams)
	local below = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), hookParams)
	local floor = math.max(if under then under.Position.Y else at.Y - 80, if below then below.Position.Y else root.Position.Y - 60)
	return math.max(4, math.min((at - root.Position).Magnitude, FightSim.ROPE_MAX, at.Y - floor - 6))
end

-- one frame of a move on this side's copy of the body (kind: a GO_KINDS name; v: a velocity, or a point for 5 and 7)
function FightSim.applyGo(root: BasePart, kind: string?, mode: number, v: Vector3)
	local lv = root:FindFirstChild("MoveGo") :: LinearVelocity?
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if lastKind[root] == "swing" and kind ~= "swing" and mode ~= 4 then
		ropes[root] = nil -- (the swing's over: the body is its own again)
	end
	if mode ~= 4 and mode ~= 5 and mode ~= 7 then
		lastKind[root] = kind
	end
	if v ~= v then
		mode = 0
	end
	if mode == 4 then
		local cur = root.AssemblyLinearVelocity
		if kind == "jump" then
			-- (a client's Jump or ChangeState outside the step is rolled back on SA: the jump is taken here, both sides)
			if humanoid then
				-- (a walker: the state change jumps, or the lift itself where the state change is refused. A swimmer: nothing
				-- here. The engine's own JumpAction (Space) sets Jump in its step, as the old path's PlayerModule did; a lift
				-- here threw a floating swimmer 7 studs out of water where the old path's stroke rises about 0.1)
				if humanoid:GetState() == Enum.HumanoidStateType.Swimming then
					return
				end
				local ok = pcall(humanoid.ChangeState, humanoid, Enum.HumanoidStateType.Jumping)
				if not ok then
					local up = if humanoid.UseJumpPower then humanoid.JumpPower else math.sqrt(2 * workspace.Gravity * humanoid.JumpHeight)
					root.AssemblyLinearVelocity = Vector3.new(cur.X, math.max(cur.Y, up), cur.Z)
				end
			end
			return
		elseif kind == "leap" then
			-- (out of a slide: the jump and the leap in one kick; two kicks a frame apart can be one sample to the server)
			local ok = humanoid ~= nil and pcall(humanoid.ChangeState, humanoid, Enum.HumanoidStateType.Jumping)
			-- (the state's own lift, as the old write kept v.Y; the sent lift where the jump gate has that at 0)
			local lifted = ok and (if humanoid.UseJumpPower then humanoid.JumpPower else humanoid.JumpHeight) > 0
			v = Vector3.new(v.X, if lifted then cur.Y else math.max(cur.Y, v.Y), v.Z)
		elseif kind == "swim" then
			v = Vector3.new(cur.X, v.Y, cur.Z)
		elseif kind == "ladder" and humanoid then
			pcall(humanoid.ChangeState, humanoid, Enum.HumanoidStateType.Freefall) -- (off the truss: the client's own change is rolled back)
		end
		root.AssemblyLinearVelocity = v
		return
	elseif mode == 5 then
		local from = root.Position
		root.CFrame = root.CFrame.Rotation + v
		local way = (v - from) * Vector3.new(1, 0, 1)
		root.AssemblyLinearVelocity = if kind == "blink" and way.Magnitude > 0.01 then way.Unit * 10 + Vector3.new(0, 8, 0) else Vector3.zero -- (Petalstep's own carry)
		return
	elseif mode == 7 then
		ropes[root] = { at = v, L = (v - root.Position).Magnitude, target = FightSim.hookTarget(v, root) }
		if humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
			root.AssemblyLinearVelocity += Vector3.new(0, 18, 0) -- (off the ground: the hop that lets the reel lift)
		end
		return
	elseif mode == 6 then
		local rope = kind == "swing" and ropes[root]
		if rope then
			-- the vine: drawn in to its hang, never let out; a body past it keeps only what swings round the hook
			local off = root.Position - rope.at
			local dist = off.Magnitude
			if dist > rope.target + 0.5 then
				rope.L = math.max(rope.target, math.min(rope.L, dist))
			end
			if dist > rope.L and dist > 0.1 then
				local out = off / dist
				local away = v:Dot(out)
				v -= out * (math.max(0, away) + (dist - rope.L) * 10)
			end
		end
		root.AssemblyLinearVelocity = v
		mode = 0 -- (and the mover off)
	end
	if not lv then
		return
	end
	if mode == 0 then
		if lv.Enabled then
			lv.Enabled = false
		end
		return
	end
	local force = FightSim.GO_FORCE[kind or ""] or 80000
	if lv.MaxForce ~= force then
		lv.MaxForce = force
	end
	if mode == 1 then
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
		if v.Magnitude > 1e-3 then
			lv.LineDirection = v.Unit
		end
		lv.LineVelocity = v.Magnitude
	elseif mode == 2 then
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		lv.PlaneVelocity = Vector2.new(v.X, v.Z)
	else
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.VectorVelocity = v
	end
	if not lv.Enabled then
		lv.Enabled = true
	end
end

-- the client's side: the live moves (a stack; the newest alive one is sent), kicks waiting for the next step
FightSim.testLag = 0 -- (a test's one-way input lag in seconds: the step sees the moves this late; never set in play)
local mine = { out = {} :: { any }, stack = {} :: { any }, kicks = {} :: { any }, moveSeq = 0, kickSeq = 0, hooked = false, sentCode = -1, sentV = nil :: Vector3?, sentZ = 0, sentY = 0, kickAt = {} :: { [string]: number }, kickY = 0, kickV = Vector3.zero, kickStep = -1 }
local KICK_GAP = 0.1 -- (a kind's own rest: a swim stroke a frame can't pile up; other kinds may follow a step later)
local function goActions(): (InputAction?, InputAction?, InputAction?)
	local ctx = FightSim.context(Players.LocalPlayer)
	return ctx and ctx:FindFirstChild("Go") :: InputAction?, ctx and ctx:FindFirstChild("GoMode") :: InputAction?, ctx and ctx:FindFirstChild("GoKick") :: InputAction?
end
local function modeOf(lv: LinearVelocity): (number, Vector3)
	if not lv.Enabled then
		return 0, Vector3.zero -- (held: a hitstop pauses a lunge)
	elseif lv.VelocityConstraintMode == Enum.VelocityConstraintMode.Line then
		return 1, lv.LineDirection.Unit * lv.LineVelocity
	elseif lv.VelocityConstraintMode == Enum.VelocityConstraintMode.Plane then
		return 2, Vector3.new(lv.PlaneVelocity.X, 0, lv.PlaneVelocity.Y)
	end
	return 3, lv.VectorVelocity
end
-- (SA feel, 2026-12-06) the actions are fired here, outside the step (PreSimulation, or at once from kick), and both
-- sides read them back with GetState inside the step: the same frame on the client and the server, and a rollback's
-- replay sees them again. Fired from inside the step they reached the server a frame late and a replay lost the kick
-- (every jump mispredicted twice)
local function pump()
	local go, goMode, goKick = goActions()
	if not go or not goMode or not goKick then
		return
	end
	local kind, mode, v = nil, 0, Vector3.zero
	-- (one kick a step: two fired before one step are one sample, and the first is never seen)
	local k = nil
	if mine.kickStep ~= FightSim.steps then
		for i, e in mine.kicks do
			if time() - (mine.kickAt[e.kind] or -math.huge) >= KICK_GAP then
				k = table.remove(mine.kicks, i)
				break
			end
		end
	end
	if k then
		mine.kickSeq = mine.kickSeq % 999 + 1
		mine.kickAt[k.kind] = time()
		mine.kickStep = FightSim.steps
		mine.kickY = (FightSim.GO_ID[k.kind] * 10 + k.mode) * 1000 + mine.kickSeq
		mine.kickV = k.v
	end
	local now = time()
	for i = #mine.stack, 1, -1 do
		local e = mine.stack[i]
		local alive = if e.lv then e.lv.Parent ~= nil else now - e.at < 0.12
		if not alive then
			table.remove(mine.stack, i)
		elseif not kind then
			kind = e.kind
			if e.lv then
				mode, v = modeOf(e.lv)
			else
				mode, v = e.mode, e.v
			end
			mine.sentZ = e.seq
		end
	end
	local code = (if kind then FightSim.GO_ID[kind] else 0) * 10 + mode
	if code ~= mine.sentCode or v ~= mine.sentV or mine.kickY ~= mine.sentY then
		mine.sentCode, mine.sentV, mine.sentY = code, v, mine.kickY
		table.insert(mine.out, { time() + FightSim.testLag, v, Vector3.new(code, mine.kickY, mine.sentZ), mine.kickV })
	end
	while mine.out[1] and mine.out[1][1] <= time() do
		local o = table.remove(mine.out, 1)
		go:Fire(o[2])
		goKick:Fire(o[4])
		goMode:Fire(o[3])
	end
end
-- (the prediction, inside the step: what the server's step does with the same actions, the kick first, as there. A
-- kick is taken once: GoKickY on the root is written by both steps, so a rollback puts back whether it was taken)
local function clientGo()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local go, goMode, goKick = goActions()
	if not root or not go or not goMode or not goKick then
		return
	end
	local v, m, kv = go:GetState(), goMode:GetState(), goKick:GetState()
	if typeof(v) ~= "Vector3" or typeof(m) ~= "Vector3" or typeof(kv) ~= "Vector3" or v ~= v or m ~= m or kv ~= kv then
		return
	end
	local code = math.round(m.X)
	local ky = math.round(m.Y)
	local seen = root:GetAttribute("GoKickY")
	if seen ~= ky then
		root:SetAttribute("GoKickY", ky)
		local kcode = ky // 1000
		local kkind, kmode = FightSim.GO_KINDS[kcode // 10], kcode % 10
		if seen ~= nil and kkind and (kmode == 4 or kmode == 5 or kmode == 7) then
			FightSim.applyGo(root, kkind, kmode, kv)
		end
	end
	FightSim.applyGo(root, FightSim.GO_KINDS[code // 10], code % 10, v)
end
local function hook()
	if not mine.hooked then
		mine.hooked = true
		FightSim.add(clientGo)
		RunService.PreSimulation:Connect(pump)
	end
end
-- (client) a move's own LinearVelocity becomes only the holder of its numbers (unattached, so it moves nothing; its
-- Enabled still says paused or not): read each step, sent and applied to MoveGo
function FightSim.claim(lv: LinearVelocity, kind: string): LinearVelocity
	lv.Attachment0 = nil
	mine.moveSeq = mine.moveSeq % 999 + 1
	table.insert(mine.stack, { lv = lv, kind = kind, seq = mine.moveSeq })
	hook()
	return lv
end
-- (client) a move held by a velocity written each frame (the swing, the drop): alive while it is written
function FightSim.want(kind: string, v: Vector3, mode: number?)
	local top = mine.stack[#mine.stack]
	if top and not top.lv and top.kind == kind and time() - top.at < 0.12 then
		top.v, top.at = v, time()
		return
	end
	mine.moveSeq = mine.moveSeq % 999 + 1
	table.insert(mine.stack, { kind = kind, mode = mode or 6, v = v, at = time(), seq = mine.moveSeq })
	hook()
end
-- (client) a one-off: a velocity set once (mode 4), the body put at a point (5), a hook taken (7)
function FightSim.kick(kind: string, v: Vector3, mode: number?)
	for _, k in mine.kicks do
		if k.kind == kind then -- (one of a kind waits: a newer one takes its place, so a stroke a frame can't pile up)
			k.v, k.mode = v, mode or 4
			return
		end
	end
	table.insert(mine.kicks, { kind = kind, v = v, mode = mode or 4 })
	hook()
	pump() -- (at once: a press before this frame's step goes in it)
end
-- (client) the move of this kind ends now (the swing let go)
function FightSim.release(kind: string)
	for i = #mine.stack, 1, -1 do
		if mine.stack[i].kind == kind and not mine.stack[i].lv then
			table.remove(mine.stack, i)
		end
	end
end

-- the body's facing (SA4): the root's server-made DemoFace, turned to `look` (flat); Y of the Face action = 1 is an override
function FightSim.face(root: BasePart, look: Vector3, on: boolean)
	local face = root:FindFirstChild("DemoFace") :: AlignOrientation?
	if not face then
		return
	end
	local flat = Vector3.new(look.X, 0, look.Z)
	on = on and flat.Magnitude > 0.01
	if on then
		face.CFrame = CFrame.lookAlong(Vector3.zero, flat.Unit)
		face.Responsiveness = if look.Y > 0.5 then 60 else 45
	end
	if face.Enabled ~= on then
		face.Enabled = on
	end
end

-- a player's Fight InputContext (cloned into the Player on join, SA3)
function FightSim.context(player: Player): InputContext?
	return player:FindFirstChild("Fight") :: InputContext?
end

function FightSim.template(): InputContext
	return ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("Fight") :: InputContext
end

-- the live steps so far: a rollback's replay steps re-run earlier times and are not counted (State's Cmd and the
-- pump's kick, one per live step, share it; counted with the replays, a call could be overwritten before a live step)
FightSim.steps = 0
local stepT = -math.huge

-- adds a hook to this side's simulation step (bound once, Hz60: owner call SA-C)
function FightSim.add(fn: (number) -> ())
	table.insert(hooks, fn)
	if bound then
		return
	end
	bound = true
	RunService:BindToSimulation(function(dt: number)
		local t = time()
		if t > stepT then
			stepT = t
			FightSim.steps += 1
		end
		for _, hook in hooks do
			local ok, err = pcall(hook, dt)
			if not ok then
				warn("[FightSim] " .. tostring(err))
			end
		end
		stepMoves()
	end, Enum.StepFrequency.Hz60, 2000)
end

return FightSim
