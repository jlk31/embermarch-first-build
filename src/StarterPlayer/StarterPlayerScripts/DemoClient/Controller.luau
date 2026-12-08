--!nonstrict
-- Controller
-- Your hands in a fight. Everything happens on your screen the instant you press it (swings,
-- guard, rolls, draughts), and the server is told so it can referee. Inputs pressed a moment too
-- early are buffered, so chains feel smooth instead of eating clicks.
--   LMB strike (three-hit chain, ripostes a broken guard)   F heavy (hold to charge)
--   RMB guard, tap just before a blow lands to parry        Space jump   Q roll   Shift or W W sprint
--   Ctrl crouch or slide   6 7 your Art, your ancestor Echo (every key: Demo.Keybinds)   R a lantern draught   H blade away (no attacks)   T lock on
-- And the body in the world: Ctrl slides out of a run, Space vaults low walls and climbs ledges (else
-- jumps; in the air, a ledge grab), water is swum, and the feet find the ground under them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo:WaitForChild("DemoConfig"))
local Anim = require(Demo:WaitForChild("Anim"))

local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
-- (the Arts' looks; without ArtFx in DemoClient the arts still land, unseen)
local ArtFx = script.Parent:FindFirstChild("ArtFx") and require(script.Parent.ArtFx)
local CameraRig = require(script.Parent.CameraRig)
local Hud = require(script.Parent.Hud)
local Debris = require(script.Parent.Debris)
local Footfall = require(script.Parent.Footfall) -- the walking loops under your feet (the NewFootstep set)

local Controller = {}
Controller.recentHits = {} :: { [Model]: number } -- so Fx doesn't double our own impact effects
Controller.jumpAt = 0 -- os.clock of the last jump
Controller.ROLLS = require(Demo:WaitForChild("Rolls"))
Controller.ECHOES = Controller.ROLLS.BY.echo
Controller.quickSpent = 0 -- (the last EchoQuick a light used: Hask's Count)
Controller.SWORD = require(script.Parent.SwordPath) -- the sword path's hands: Tempered, Breath, Flare Edge (a field: this is at 200 locals)
Controller.KB = require(Demo:WaitForChild("Keybinds")) -- (every rebindable key: a field, this is at 200 locals)
Controller.SIM = require(Demo:WaitForChild("FightSim")) -- (SA4: the roll's persistent mover; a field for the same reason)
-- (SA7) the walk's pace on Server Authority: sent as the Speed action, and set inside the client's simulation step as
-- the server's step sets it (Combat.step), so the prediction matches
local saPace = { humanoid = nil :: Humanoid?, speed = 0, fallAt = nil :: number?, landT = -math.huge, liveT = -math.huge }
function Controller.saSpeed(humanoid: Humanoid, speed: number)
	saPace.humanoid, saPace.speed = humanoid, speed
	local ctx = Controller.SIM.context(Players.LocalPlayer)
	local act = ctx and ctx:FindFirstChild("Speed") :: InputAction?
	if act then
		act:Fire(Vector3.new(speed, 0, 0))
	end
end
if DemoConfig.SA then
	Controller.SIM.add(function()
		-- (read back from the action, as the server does: a rollback's replay gets each frame's own pace, not the newest)
		local h = saPace.humanoid
		local ctx = Controller.SIM.context(Players.LocalPlayer)
		local act = ctx and ctx:FindFirstChild("Speed") :: InputAction?
		local pace = act and act:GetState()
		local ws = if typeof(pace) == "Vector3" and pace.X == pace.X then math.max(0, pace.X) else saPace.speed
		if h and h.Parent and math.abs(h.WalkSpeed - ws) > 1e-3 then
			h.WalkSpeed = ws
		end
		-- (review 3) the jump's height as GoServer sets it: none while stunned (the server's Fight times), rolling (our own
		-- roll's mover) or within a real landing's lock (GoServer's rule: out of a fall over 0.35 s; 0.22 less 0.12 grace)
		local fight = h and h.Parent and h.Parent:FindFirstChild("Fight")
		local r = h and h.Parent and h.Parent:FindFirstChild("HumanoidRootPart") :: BasePart?
		if fight and r then
			local t = time()
			-- (live steps only: a rollback's replay re-runs earlier times and would skip or add a landing)
			if t > saPace.liveT then
				saPace.liveT = t
				if h:GetState() == Enum.HumanoidStateType.Freefall then
					saPace.fallAt = saPace.fallAt or t
				elseif saPace.fallAt then
					if t - saPace.fallAt > 0.35 then
						saPace.landT = t
					end
					saPace.fallAt = nil
				end
			end
			local function clear(key: string): boolean
				return t >= (tonumber(fight:GetAttribute(key)) or 0) - 0.12
			end
			Controller.SIM.jumpGate(h, clear("StaggerT") and clear("HurtT") and clear("BrokenT") and not Controller.SIM.rolling(r, 0.12)
				and t - (tonumber(fight:GetAttribute("DodgeT")) or 0) >= DemoConfig.PLAYER.dodgeTime - 0.12 -- (an Art dash's or a Glintstep's roll too)
				and (t < saPace.landT or t - saPace.landT >= 0.22 - 0.12))
		end
	end)
end

local player = Players.LocalPlayer
-- a host move with its graft's cost in it, as the server swings it (Rolls.grafted)
function Controller.grafted(def, host: string)
	return Controller.ROLLS.grafted(def, Controller.ROLLS.graftOn(player, host))
end
-- your body's numbers: the demo's, reshaped by your attributes and mods (DemoConfig.LINE: the server
-- writes Stat_ and Mod_ attributes on you)
local BASE = DemoConfig.PLAYER
local Lineage = DemoConfig.LINE
local P = table.clone(BASE)
local function mod(key: string): number
	return Lineage.mod(player, key)
end
local function applyBlood()
	local vit = Lineage.vitalsOf(player)
	P.walkSpeed = BASE.walkSpeed * vit.speed
	P.sprintSpeed = BASE.sprintSpeed * vit.speed
	P.slideSpeed = BASE.slideSpeed * vit.speed
	P.sneakSpeed = (BASE.sneakSpeed or 6.5) * mod("sneakSpeed")
	P.dodgeDistance = BASE.dodgeDistance * vit.dodgeDistance * mod("dodgeDistance")
end
local C = Kit.C
local TIMING = DemoConfig.TIMING -- (the server's stun clock: what it refuses, we don't play)
local BUFFER = TIMING.buffer
local HITSTOP = DemoConfig.FX.hitstop

local character: Model? = nil
local humanoid: Humanoid? = nil
local root: BasePart? = nil
local animator: Animator? = nil
local weapon = DemoConfig.WEAPONS.longsword
local blade: BasePart? = nil
local trail: Trail? = nil
local moveAttachment: Attachment? = nil

-- H puts the blade away: sheathed, the hands have no attacks (an Art pressed sheathed draws the blade instead; a cut draws it, then strikes)
local sheathed = false

applyBlood()
player.AttributeChanged:Connect(function(name: string)
	if string.sub(name, 1, 5) == "Stat_" or string.sub(name, 1, 4) == "Mod_" or name == "Star" or name == "InTrial" then
		applyBlood()
	end
	if name == "InTrial" and character then
		weapon = DemoConfig.weaponOf(character, player) -- (a unique blade's numbers sleep in a Wall)
	end
end)
local action = nil -- { kind, id, ends, cancel, track }
local actionId = 0
local swingId = 0
local comboIndex, comboUntil = 0, 0
local buffered = nil -- { kind, t }
local blocking = false
local blockWanted = false
local blockStarted = 0
local heavyHeld = false
local lastForward = 0
local running = false -- a double-tapped W runs until it's let go
local blockTrack: AnimationTrack? = nil
local stanceTrack: AnimationTrack? = nil

-- feel: the body leans into motion, every swing gets its own small flavour
local ROOT_ROT = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local HIP_ROT = { ["Right Leg"] = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), ["Left Leg"] = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) }
local hips = {} -- [leg] = { motor, c0, lift }
local pelvis = 0
local swimming = false
local swimAnim: string? = nil
local rootJoint: Motor6D? = nil
local rootC0 = CFrame.identity
-- (also the gait's smoothed state: sprint intent, eased walk pace, settled ground, filtered turn, the fall)
local lean = { pitch = 0, roll = 0, yaw = 0, walk = 0.46, turn = 0 }
local lastYaw = 0
local flavor = { yaw = 0, lean = 0, untilT = 0 }
local lastAnim: { [number]: string } = {}
local smoothSpeed = 0
local stepDistance = 0
local rng = Random.new()

-- your guard's strain is the server's: Posture / PostureMax on the body (GuardBroken while it's snapped)
Hud.posture = function()
	return character and character:GetAttribute("Posture") or 0, character and character:GetAttribute("PostureMax") or 100
end

local function now(): number
	return DemoConfig.clock() -- (SA 2.1: time() on SA, os.clock on the old path)
end

local function alive(): boolean
	return humanoid ~= nil and humanoid.Health > 0 and root ~= nil and not root.Anchored
end

-- the body's own state, set by the server: Downed, Carrying (someone), Gripping (someone), Chore (at the block:
-- held there, DemoClient.Chores has the hands), Hauling (a stack of crates: slow, no sprint, no blows)
local function bodyFlag(name: string): boolean
	-- (truthy, not merely set: GuardBroken is a bool the server leaves at false, contract rule 3)
	local value = character and character:GetAttribute(name)
	return value ~= nil and value ~= false
end

local function free(): boolean
	return State.inControl and not State.screenOpen() and alive() and not bodyFlag("Downed") and not bodyFlag("Gripping") and not bodyFlag("Chore")
end

-- defend (a roll, the guard) comes back TIMING.early before blows do out of a stun: the hit, the snapped guard, the turned blade
local STUNS = { hit = true, broken = true, deflected = true }
local brokenUntil = 0 -- (our clock for the server's GuardBroken: it clears the flag only at the end)
local function canAct(defend: boolean?): boolean
	local early = if defend then TIMING.early else 0
	local stunned = bodyFlag("GuardBroken") and not (defend and now() >= brokenUntil - early)
	return free() and not swimming and not bodyFlag("Calm") and not bodyFlag("Carrying") and not bodyFlag("Hauling") and not stunned and (action == nil or now() >= action.cancel - (if STUNS[action.kind] then early else 0))
end


local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

----- Actions -----
local function endAction()
	if action and action.onEnd then
		action.onEnd()
	end
	action = nil
	CameraRig.faceOverride = nil
	CameraRig.turnFreeze = false
end

local function begin(kind: string, duration: number, cancelAt: number, track: AnimationTrack?, onEnd: (() -> ())?)
	if action then
		if action.track and action.track ~= track and action.track.IsPlaying then
			action.track:Stop(0.15)
		end
		endAction()
	end
	-- (a blow taken wipes what you'd pressed before it: no buffered swing straight out of a hit reaction)
	if kind == "hit" or kind == "broken" then
		buffered = nil
	end
	actionId += 1
	action = { kind = kind, id = actionId, ends = now() + duration, cancel = now() + cancelAt, track = track, onEnd = onEnd }
	return actionId
end

local function current(id: number): boolean
	return action ~= nil and action.id == id
end

local function stopBlock()
	if not blocking then
		return
	end
	blocking = false
	State.combat("Block", false)
	if blockTrack then
		local bruiser = not sheathed and animator and (Anim.alias[animator] or {}).Block == "BBlock" -- (the parked backhand's guard only: a sword's own set has no block-out)
		blockTrack:Stop(if bruiser then 0.06 else 0.12)
		if bruiser then
			Anim.play(animator, "BBlockOut", 0.05) -- (round in front, and back to the trailing point)
		end
	end
end

local function startBlock()
	blocking = true
	blockStarted = now()
	State.combat("Block", true)
	blockTrack = Anim.play(animator, weapon.block.anim, 0.06)
end

----- Pushing the body around -----
-- (one table for the body's going: the Controller is at Luau's 200 locals)
-- push: the live push mover; controls: the PlayerModule's; coast: the way the body runs on after the keys are let go;
-- landT: the last real landing
local GO = { push = nil :: LinearVelocity?, controls = nil :: any, coast = nil :: Vector3?, landT = -math.huge, LAND_LOCK = 0.22 }
-- (SA feel) the move keys themselves, as the PlayerModule's move vector (x right, z back; zero while typing)
function GO.keyMove(): Vector3
	if UserInputService:GetFocusedTextBox() then
		return Vector3.zero
	end
	local function key(a: Enum.KeyCode, b: Enum.KeyCode): number
		return if UserInputService:IsKeyDown(a) or UserInputService:IsKeyDown(b) then 1 else 0
	end
	return Vector3.new(key(Enum.KeyCode.D, Enum.KeyCode.Right) - key(Enum.KeyCode.A, Enum.KeyCode.Left), 0, key(Enum.KeyCode.S, Enum.KeyCode.Down) - key(Enum.KeyCode.W, Enum.KeyCode.Up))
end
-- (kind: on SA the move's name for the server's check, FightSim.claim; the old path ignores it)
local function push(direction: Vector3, distance: number, duration: number, kind: string?)
	if not root or not moveAttachment or direction.Magnitude < 0.01 then
		return
	end
	-- (a push landing on another replaces it: two lunges stacked doubled the speed)
	if GO.push and GO.push.Parent then
		GO.push:Destroy()
	end
	local lv = Instance.new("LinearVelocity")
	GO.push = lv
	lv.Attachment0 = moveAttachment
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lv.LineDirection = flat(direction).Unit
	lv.LineVelocity = distance / duration
	lv.MaxForce = 80000
	lv.Parent = root
	if DemoConfig.SA then
		Controller.SIM.claim(lv, kind or "lunge") -- (SA movement port: the server's step moves the body)
	end
	task.delay(duration, function()
		lv:Destroy()
	end)
	return lv
end

----- Moving through the world -----
local worldParams = RaycastParams.new()
worldParams.FilterType = Enum.RaycastFilterType.Exclude
worldParams.IgnoreWater = true

local ignoreBuilt = -1
local function worldRay(from: Vector3, direction: Vector3): RaycastResult?
	-- the ignore list is rebuilt twice a second rather than for every ray (foot IK casts several a frame)
	if os.clock() - ignoreBuilt > 0.5 then
		ignoreBuilt = os.clock()
		local ignore = { workspace.CurrentCamera }
		if character then
			table.insert(ignore, character)
		end
		local fx = workspace:FindFirstChild("ThornFx") -- (pass 20b: the thorn's own drawings - vines up a wall - are never in the way)
		if fx then
			table.insert(ignore, fx)
		end
		for _, model in CollectionService:GetTagged("DemoEnemy") do
			table.insert(ignore, model)
		end
		for _, model in CollectionService:GetTagged("DemoDowned") do
			table.insert(ignore, model)
		end
		if DemoConfig.SA then
			worldParams.ExcludeInstances = ignore
		else
			worldParams.FilterDescendantsInstances = ignore
		end
	end
	return workspace:Raycast(from, direction, worldParams)
end

----- Sneaking -----
-- C drops you into a crouch: slower, lower, and far harder to notice (the server tells the watch).
-- Anything loud stands you back up: a sprint, a swing, a roll, a jump, a raised guard.
-- Crouched behind one of the living who hasn't turned on you, F (or a click) is the blade in his back.
local SNEAK_SPEED = DemoConfig.PLAYER.sneakSpeed or 6.5 -- (P.sneakSpeed: the Grey Heron's feather, Quiet Step)
local QUIET = { backstab = true, draw = true, sheathe = true, drink = true } -- what you can do without standing up
local sneaking = false
local hurrySince: number? = nil -- (when Shift went down: a jog first, and held, a run)
local foeSeen, foeCheck = false, 0

-- is there a foe near enough that you would not be strolling? (looked for four times a second)
local function foeNear(): boolean
	local t = os.clock()
	if t - foeCheck > 0.25 and root then
		foeCheck = t
		-- (in under 32, out past 40: walking the edge doesn't flip the pace)
		local reach = if foeSeen then 40 else 32
		foeSeen = false
		for _, model in CollectionService:GetTagged("DemoEnemy") do
			local theirs = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if theirs and (theirs.Position - root.Position).Magnitude < reach and model:GetAttribute("Kind") ~= "Dummy" and not model:GetAttribute("Dead") then
				foeSeen = true
				break
			end
		end
	end
	return foeSeen
end
local stabTarget: Model? = nil
local stabScan = 0

local stabMark = Instance.new("Highlight")
stabMark.Name = "DemoStabMark"
stabMark.FillTransparency = 1
stabMark.OutlineColor = C.EMBER
stabMark.OutlineTransparency = 0.15
stabMark.DepthMode = Enum.HighlightDepthMode.Occluded
stabMark.Enabled = false
stabMark.Parent = workspace.CurrentCamera

local function setSneak(on: boolean)
	if sneaking == on then
		return
	end
	sneaking = on
	lean.sneakAt = now()
	CameraRig.crouch = if on then -1.1 else 0
	task.spawn(State.request, "Sneak", on)
	if root then
		Kit.sound("cloth", root, 0.3, if on then 0.8 else 1.1)
	end
	if animator and alive() then
		Anim.play(animator, if on then "CrouchDown" else "CrouchUp", 0.08) -- (pass 20a: the shoulders dip into it, or rise)
	end
end

-- the nearest of the living whose back is to you, within a stride or two
local function findStab(): Model?
	if not root then
		return nil
	end
	local best, bestD = nil, 6.5 * mod("backstab")
	for _, m in CollectionService:GetTagged("DemoEnemy") do
		local r = m:FindFirstChild("HumanoidRootPart")
		local kind = m:GetAttribute("Kind")
		if r and r:IsA("BasePart") and not m:GetAttribute("Dead") and kind ~= "Dummy" and kind ~= "Champion" and kind ~= "RaidChampion" and m:FindFirstChild("Shirt") then
			local to = flat(root.Position - r.Position)
			local d = to.Magnitude
			if d < bestD and math.abs(root.Position.Y - r.Position.Y) < 4 and (d < 0.2 or r.CFrame.LookVector:Dot(to.Unit) < -0.3) then
				best, bestD = m, d
			end
		end
	end
	return best
end

local function backstab()
	local target = stabTarget
	if not target or not canAct() or not animator then
		return
	end
	stabTarget = nil
	local track = Anim.play(animator, "Backstab", 0.08)
	begin("backstab", 1.05, 1.05, track)
	CameraRig.turnFreeze = true
	task.spawn(function()
		if State.request("Backstab", target) then
			CameraRig.punch(0.5)
		elseif action and action.kind == "backstab" then
			-- (he turned, or he already knows you're there: nothing comes of it)
			if track then
				track:Stop(0.15)
			end
			endAction()
		end
	end)
end

-- (pass 20a) Out of a run, down onto the hip: a slide that goes as far as its speed and the ground let it. It keeps
-- the run's speed (a touch more), and the ground takes it back: mud, ice and wet stone let it run on, grass and bare
-- earth bite, sand stops it short; down a slope it gathers speed, up one it dies. It ends when it's slow: Ctrl still
-- held, it rolls forward into the crouch and glides on with what's left; else it's up into the run. Space out of it
-- is the leap, at the slide's speed. The body stays in its running state; a velocity along the ground does the work.
-- (one table: the Controller is at Luau's 200 locals)
local SLIDE = {
	DECEL = DemoConfig.SLIDE.DECEL, -- studs/s/s on ground of grip 1 (shared: GoServer models the slide on SA)
	GRIP = DemoConfig.SLIDE.GRIP,
	DUST = { Mud = Color3.fromRGB(78, 62, 44), Snow = Color3.fromRGB(235, 238, 242), Ice = Color3.fromRGB(200, 220, 235), Grass = Color3.fromRGB(86, 104, 58), LeafyGrass = Color3.fromRGB(80, 100, 52), Sand = Color3.fromRGB(196, 176, 130), Ground = Color3.fromRGB(110, 90, 66) },
	dir = Vector3.zero,
	speed = 0,
	mover = nil :: LinearVelocity?,
	loop = nil :: AnimationTrack?,
	glider = nil :: LinearVelocity?, -- (the crouch carrying on what a slide had)
	glideSpeed = 0,
	next = 0, -- (a breath after a slide before the next)
	puffAt = 0,
}

-- how hard the ground holds a body sliding on it
function SLIDE.grip(material: Enum.Material): number
	return SLIDE.GRIP[material.Name] or 0.8
end

local function slide()
	if (action and action.kind == "slide") or now() < SLIDE.next or not canAct() or not root or not humanoid or not moveAttachment then
		return
	end
	local velocity = flat(root.AssemblyLinearVelocity)
	if velocity.Magnitude < P.walkSpeed * 0.85 or humanoid.FloorMaterial == Enum.Material.Air then
		return
	end
	stopBlock()
	SLIDE.dir = velocity.Unit
	-- (a slide never adds speed on the flat: only a slope does, in slideStep; and its kick to slideSpeed is had once
	-- in a while, so Ctrl-chained slides carry the sprint they came out of instead of beating it)
	local fresh = now() - (SLIDE.lastAt or -math.huge) > 2.5
	SLIDE.lastAt = now()
	SLIDE.speed = if fresh then math.min(math.max(velocity.Magnitude, P.slideSpeed), P.slideSpeed * 1.1) else math.min(velocity.Magnitude, P.slideSpeed)
	local mover = Instance.new("LinearVelocity")
	mover.Attachment0 = moveAttachment
	mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	mover.PrimaryTangentAxis = Vector3.xAxis
	mover.SecondaryTangentAxis = Vector3.zAxis
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.MaxForce = 60000
	mover.PlaneVelocity = Vector2.new(SLIDE.dir.X, SLIDE.dir.Z) * SLIDE.speed
	mover.Parent = root
	if DemoConfig.SA then
		Controller.SIM.claim(mover, "slide")
	end
	SLIDE.mover = mover
	local enter = Anim.play(animator, "SlideEnter", 0.15) -- (a longer fade: its sword arm is far from the run's trailing blade)
	local id = begin("slide", 4, 0.25, enter, function()
		mover:Destroy()
		SLIDE.mover = nil
		SLIDE.next = now() + 0.8
		if SLIDE.loop then
			SLIDE.loop:Stop(0.12)
			SLIDE.loop = nil
		end
		CameraRig.crouch = 0
	end)
	-- (the drop, then held on the hip)
	task.delay(0.15, function()
		if current(id) and animator then
			SLIDE.loop = Anim.play(animator, "SlideLoop", 0.08)
		end
	end)
	CameraRig.faceOverride = SLIDE.dir
	CameraRig.crouch = -1.6
	CameraRig.shake(0.15)
	Kit.sound("slide", root, 0.7)
	;(require(script.Parent.SwordSfx) :: any).skill("slide", root, 0.6) -- (polish 12-08: its own scrape, not the grinding stone)
	comboIndex = 0
end

-- the crouch carries a speed on and lets it go over the ground's grip
function SLIDE.glide(dir: Vector3, speed: number)
	if not root or not moveAttachment or flat(dir).Magnitude < 0.05 or speed <= (P.sneakSpeed or SNEAK_SPEED) + 1 then
		return
	end
	if not SLIDE.glider then
		local g = Instance.new("LinearVelocity")
		g.Attachment0 = moveAttachment
		g.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
		g.RelativeTo = Enum.ActuatorRelativeTo.World
		g.MaxForce = 30000
		g.Parent = root
		if DemoConfig.SA then
			Controller.SIM.claim(g, "glide")
		end
		SLIDE.glider = g
	end
	SLIDE.glider.LineDirection = flat(dir).Unit
	SLIDE.glider.LineVelocity = speed
	SLIDE.glideSpeed = speed
end
function SLIDE.glideStep(dt: number)
	local g = SLIDE.glider
	if not g or not humanoid then
		return
	end
	SLIDE.glideSpeed -= SLIDE.DECEL * SLIDE.grip(humanoid.FloorMaterial) * dt
	if SLIDE.glideSpeed <= (P.sneakSpeed or SNEAK_SPEED) or not sneaking or action ~= nil or humanoid.FloorMaterial == Enum.Material.Air then
		g:Destroy()
		SLIDE.glider = nil
	else
		g.LineVelocity = SLIDE.glideSpeed
	end
end

-- out of a slide that has run down: rolled forward into the crouch if Ctrl is still held, else up into the run
function SLIDE.out()
	local speed = SLIDE.speed
	endAction()
	if not animator or not humanoid then
		return
	end
	if Controller.KB.down("Crouch") and humanoid.FloorMaterial ~= Enum.Material.Air then
		Anim.play(animator, "SlideCrouch", 0.08)
		running = false -- (else the sprint's own check stands the crouch straight back up)
		SLIDE.holdShift = Controller.KB.down("Sprint") -- (nor a Shift still held from the sprint)
		setSneak(true)
		SLIDE.glide(SLIDE.dir, speed)
	else
		Anim.play(animator, "SlideRise", 0.08)
	end
	smoothSpeed = speed
end

-- each frame of a slide: the ground under the hip takes its speed (or a slope gives it), A/D bends the line, the
-- ground kicks up, a wall ends it
local function slideStep(dt: number)
	if not root or not humanoid or not SLIDE.mover then
		return
	end
	local dir = SLIDE.dir
	local steer = humanoid.MoveDirection:Dot(dir:Cross(Vector3.yAxis))
	dir = CFrame.Angles(0, -steer * math.rad(P.slideSteer) * dt, 0):VectorToWorldSpace(dir)
	SLIDE.dir = dir
	local hit = worldRay(root.Position, Vector3.new(0, -5, 0))
	local material = if hit then hit.Material else humanoid.FloorMaterial
	-- (the floor's normal leans downhill by the sine of the slope: that much of gravity, along the slide)
	local downhill = if hit then Vector3.new(hit.Normal.X, 0, hit.Normal.Z):Dot(dir) * 60 else 0
	SLIDE.speed = math.clamp(SLIDE.speed + (downhill - SLIDE.DECEL * SLIDE.grip(material)) * dt, 0, P.sprintSpeed * 1.8)
	SLIDE.mover.PlaneVelocity = Vector2.new(dir.X, dir.Z) * SLIDE.speed
	CameraRig.faceOverride = dir
	if now() >= SLIDE.puffAt then
		SLIDE.puffAt = now() + 0.08
		Kit.puff(root.Position - Vector3.new(0, 2.8, 0) + dir * 1.2, SLIDE.DUST[material.Name] or Color3.fromRGB(110, 96, 84), 1, 0.5)
	end
	if worldRay(root.Position - Vector3.new(0, 1.5, 0), dir * 2.2) then
		endAction() -- (a wall ends it)
	elseif not hit or SLIDE.speed < (P.sneakSpeed or SNEAK_SPEED) + (if Controller.KB.down("Crouch") then 4 else 1.5) then
		SLIDE.out() -- (Ctrl held: handed to the crouch while there's still some speed for it to carry)
	end
end

-- carries the body along path(u) for u = 0..1 (pursuit, so walls still stop it)
local function follow(path: (number) -> Vector3, duration: number, animName: string, facing: Vector3, kind: string?)
	if not root or not moveAttachment then
		return
	end
	stopBlock()
	local track = Anim.track(animator, animName)
	if track then
		track:Play(0.05, 1, if track.Length > 0 then track.Length / duration else 1)
	end
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = moveAttachment
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.MaxForce = math.huge
	lv.Parent = root
	if DemoConfig.SA then
		Controller.SIM.claim(lv, "haul")
	end
	-- the path's own velocity at u (feed-forward), so the body moves with it instead of chasing it
	local function along(u: number): Vector3
		u = math.min(u, 0.98)
		return (path(u + 0.02) - path(u)) / (0.02 * duration)
	end
	local conn: RBXScriptConnection? = nil
	local id = begin(kind or "traverse", duration, duration, track, function()
		if conn then
			conn:Disconnect()
		end
		lv:Destroy()
		-- out of it with the path's way and speed (capped at a walk, or a run's when running)
		if root then
			local exit = along(1)
			local ground = flat(exit)
			local speed = math.min(ground.Magnitude, if lean.sprint then P.sprintSpeed else P.walkSpeed)
			ground = if ground.Magnitude > 0.1 then ground.Unit * speed else Vector3.zero
			if DemoConfig.SA then
				Controller.SIM.kick("exit", Vector3.new(ground.X, math.min(0, exit.Y), ground.Z))
			else
			root.AssemblyLinearVelocity = Vector3.new(ground.X, math.min(0, exit.Y), ground.Z)
			end
			smoothSpeed = speed
		end
	end)
	CameraRig.faceOverride = facing
	CameraRig.snapTrail()
	Kit.sound("cloth", root, 0.45, 1.2)
	local t0 = now()
	-- (before physics, not after it: a Heartbeat correction lands a frame late and jitters)
	conn = RunService.PreSimulation:Connect(function()
		if not current(id) or not root or not root.Parent then
			if conn then
				conn:Disconnect()
			end
			return
		end
		local u = math.min(1, (now() - t0) / duration)
		lv.VectorVelocity = along(u) + (path(u) - root.Position) * 8
	end)
end

-- Q at a wall: vault it if it's low, haul yourself up if it's a ledge. False when there's nothing
-- to climb (then Q is a plain jump).
local function traverse(climbOnly: boolean?): boolean
	if not root or not humanoid then
		return false
	end
	local pace = flat(root.AssemblyLinearVelocity).Magnitude
	local look = flat(humanoid.MoveDirection)
	if look.Magnitude < 0.1 then
		look = flat(root.CFrame.LookVector)
	end
	look = look.Unit
	local feet = root.Position.Y - 3
	local origin = Vector3.new(root.Position.X, 0, root.Position.Z)
	-- (the reach grows with speed: from a run you press early)
	local reach = 3.6 + pace * 0.12
	local wall = worldRay(origin + Vector3.new(0, feet + 1.4, 0), look * reach) or worldRay(root.Position + Vector3.new(0, 0.8, 0), look * reach)
	if not wall or math.abs(wall.Normal.Y) > 0.5 then
		return false
	end
	local face = wall.Position
	local top = worldRay(Vector3.new(face.X, feet + 8.5, face.Z) + look * 0.7, Vector3.new(0, -8.5, 0))
	if not top or top.Normal.Y < 0.7 then
		return false
	end
	local height = top.Position.Y - feet
	if height < 1.1 or height > 7.2 or worldRay(top.Position + Vector3.new(0, 0.3, 0), Vector3.new(0, 4.5, 0)) then
		return false
	end
	local start = root.Position
	local run = math.clamp((pace - P.walkSpeed) / math.max(1, P.sprintSpeed - P.walkSpeed), 0, 1)
	-- (a sprint carries over a lip a walk would have to climb)
	if height <= 3.4 + 0.8 * run then
		if climbOnly then
			return false
		end
		-- over and down the far side, or onto the top if it runs on
		local finish = top.Position + look * 1.4 + Vector3.new(0, 3, 0)
		for d = 1.5, 7, 0.75 do
			local probe = worldRay(Vector3.new(face.X, top.Position.Y + 3, face.Z) + look * d, Vector3.new(0, -9, 0))
			if probe and probe.Position.Y < top.Position.Y - 0.6 then
				finish = probe.Position + look * 1.2 + Vector3.new(0, 3, 0)
				break
			end
		end
		local apex = top.Position.Y + 1.7
		local control = (start + finish) / 2
		control = Vector3.new(control.X, (apex - 0.25 * (start.Y + finish.Y)) / 0.5, control.Z)
		-- (timed so the body crosses it at the pace it came in with: a fixed time braked a sprint in one frame)
		local across = flat(finish - start).Magnitude / math.max(pace, 1)
		follow(function(u)
			return start:Lerp(control, u):Lerp(control:Lerp(finish, u), u)
		end, math.clamp(across, 0.24, 0.5 - 0.12 * run), "Vault", look)
		return true
	end
	-- up the face first, then over the lip
	local hang = Vector3.new(face.X, top.Position.Y + 0.6, face.Z) - look * 0.9
	local finish = top.Position + look * 1.3 + Vector3.new(0, 3, 0)
	follow(function(u)
		if u < 0.62 then
			local k = u / 0.62
			return start:Lerp(hang, k * k * (3 - 2 * k))
		end
		local k = (u - 0.62) / 0.38
		return hang:Lerp(finish, 1 - (1 - k) ^ 2)
	end, 0.45 + height * 0.06, "Climb", look)
	return true
end

-- A face too tall to haul onto is climbed, if it's climbable: anything named Climb* or tagged Climb/Climbable (a
-- truss is the engine's own ladder). W up, S down, Space or Ctrl lets go; near the top traverse() hauls you over the
-- lip. Capped in height above the ground it started from, and in time (the arms give out and you drop).
GO.CLIMB_SPEED, GO.CLIMB_HEIGHT, GO.CLIMB_TIME, GO.climbRest = 9, 28, 5, 0
function GO.climbable(inst: Instance?): boolean
	for _ = 1, 2 do -- (the part, or the model it's in)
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

function GO.climbFace(dir: Vector3): RaycastResult?
	local hit = root and worldRay(root.Position + Vector3.new(0, 0.5, 0), dir * 2.6)
	if hit and math.abs(hit.Normal.Y) < 0.3 and not hit.Instance:IsA("TrussPart") and GO.climbable(hit.Instance) then
		return hit
	end
	return nil
end

function GO.climb(): boolean
	if not root or not humanoid or not moveAttachment or not animator or not canAct() or now() < GO.climbRest then
		return false
	end
	local look = flat(humanoid.MoveDirection)
	if look.Magnitude < 0.1 then
		look = flat(root.CFrame.LookVector)
	end
	local wall = GO.climbFace(look.Unit)
	if not wall then
		return false
	end
	stopBlock()
	setSneak(false)
	local normal = flat(wall.Normal).Unit
	-- (the cap is from the ground under you, not from where you caught on: a drop and a re-grab can't stack climbs)
	local floor = worldRay(root.Position, Vector3.new(0, -60, 0))
	local baseY = if floor then floor.Position.Y + 3 else root.Position.Y
	local track = Anim.play(animator, "LadderClimb", 0.15)
	local priority = track and track.Priority
	if track then
		track.Priority = Enum.AnimationPriority.Action2 -- (over the Fall the body plays while it's held off the ground)
	end
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = moveAttachment
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.MaxForce = math.huge
	lv.Parent = root
	if DemoConfig.SA then
		Controller.SIM.claim(lv, "climb")
	end
	local conn: RBXScriptConnection? = nil
	local t0 = now()
	GO.climbAt = t0
	local hauled = false -- (set while traverse() may take the body over the lip: then there's no letting go)
	local id = begin("climb", GO.CLIMB_TIME, math.huge, track, function()
		if conn then
			conn:Disconnect()
		end
		if GO.letting and not hauled then
			-- (held a beat off the face, along its normal only: a one-off shove was eaten by the air control)
			lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
			lv.LineDirection = normal
			lv.LineVelocity = 8
			task.delay(0.2, lv.Destroy, lv)
		else
			lv:Destroy()
		end
		if track then
			track:Stop(0.2)
			track.Priority = priority
		end
		GO.climbRest = now() + 0.6 -- (no catching straight back onto the face you let go of)
		if root and humanoid and not hauled and not worldRay(root.Position, Vector3.new(0, -3.4, 0)) then
			-- off the face, so the fall doesn't scrape down it
			if DemoConfig.SA then
				Controller.SIM.kick("offface", normal * 6 + Vector3.new(0, -2, 0))
			else
			root.AssemblyLinearVelocity = normal * 6 + Vector3.new(0, -2, 0)
			end
			-- (the hang wasn't a fall: a blip out of Freefall restarts its clock, so a drop lands as hard as its own height)
			if humanoid:GetState() == Enum.HumanoidStateType.Freefall then
				humanoid:ChangeState(Enum.HumanoidStateType.Running)
			end
			lean.fallAt, lean.fallVy = now(), 0
		end
	end)
	CameraRig.faceOverride = -normal
	CameraRig.snapTrail()
	Kit.sound("cloth", root, 0.45, 1.1)
	conn = RunService.PreSimulation:Connect(function()
		if not current(id) or not root or not root.Parent or not humanoid then
			if conn then
				conn:Disconnect()
			end
			return
		end
		local up = humanoid.MoveDirection:Dot(-normal)
		if up > -0.3 then
			hauled = true
			if traverse(true) then
				return -- (the lip's in reach: traverse's haul has the body now)
			end
			hauled = false
		end
		local face = worldRay(root.Position + Vector3.new(0, 0.5, 0), -normal * 3)
		if not face or math.abs(face.Normal.Y) > 0.3 or not GO.climbable(face.Instance) then
			endAction() -- (the face ran out under the hands with no lip to haul onto: let go)
			return
		end
		normal = flat(face.Normal).Unit
		CameraRig.faceOverride = -normal
		-- (held on a face isn't falling: the haul over the top lands soft, not as hard as the whole climb's air time)
		lean.fallAt, lean.fallVy = now(), 0
		Anim.stop(animator, "Fall", 0.1)
		local vy = if up > 0.3 or now() - t0 < 0.25 then GO.CLIMB_SPEED elseif up < -0.3 then -GO.CLIMB_SPEED else 0
		if vy > 0 and (root.Position.Y - baseY > GO.CLIMB_HEIGHT or worldRay(root.Position, Vector3.new(0, 3.4, 0))) then
			vy = 0 -- (no higher: the climb's spent its height, or there's stone over the head)
		elseif vy < 0 and worldRay(root.Position, Vector3.new(0, -3.4, 0)) then
			endAction() -- (climbed back down to the ground)
			return
		end
		-- held a hand's breadth off the face: pulled to it, never into it
		local gap = (root.Position - face.Position):Dot(normal)
		lv.VectorVelocity = normal * (1.2 - gap) * 10 + Vector3.new(0, vy, 0)
		if track then
			track:AdjustSpeed(vy / GO.CLIMB_SPEED)
		end
	end)
	return true
end

-- Space or Ctrl on a face or a truss: let go
function GO.letGo(): boolean
	if action and action.kind == "climb" then
		GO.letting = true
		endAction()
		GO.letting = nil
		return true
	elseif humanoid and root and humanoid:GetState() == Enum.HumanoidStateType.Climbing then
		-- (the ladder state stays off a moment, or the engine takes the hands straight back)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
		lean.ladderScan = now() + 0.6
		lean.ladderHold = true -- (and stays off at its foot until you walk at it again)
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		if DemoConfig.SA then
			Controller.SIM.kick("ladder", -flat(root.CFrame.LookVector).Unit * 8)
		else
		root.AssemblyLinearVelocity = -flat(root.CFrame.LookVector).Unit * 8
		end
		return true
	end
	return false
end

----- Who's in reach -----
local function targetable(model: Model): BasePart?
	local h = model:FindFirstChildOfClass("Humanoid")
	if model:GetAttribute("Dead") or model:GetAttribute("Dormant") or (h and h.Health <= 0) then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- who a blow can land on: the tagged foes (with `folk`, the common folk too: a blade doesn't care who's in front
-- of it) and every other player's body (PvP); never your own, an ally, or your own squad
local function foes(folk: boolean?): { Model }
	local list = {}
	for _, tag in if folk then { "DemoEnemy", "DemoFolk" } else { "DemoEnemy" } do
		for _, model in CollectionService:GetTagged(tag) do
			if not model:GetAttribute("Ally") and model:GetAttribute("Squad") ~= player.UserId then
				table.insert(list, model)
			end
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Character then
			table.insert(list, other.Character)
		end
	end
	return list
end

-- [character] = when its guard last snapped (Fx "Broken"): a player's is open only till its last beat, as the server counts it
Controller.brokeAt = setmetatable({}, { __mode = "k" }) :: { [Model]: number }

local function riposteTarget(): Model?
	if not root then
		return nil
	end
	local best, bestDist = nil, 7.5
	-- (a foe's snapped guard is Broken; a player's is GuardBroken, the server's posture)
	for _, model in foes() do
		local pvp = Players:GetPlayerFromCharacter(model) ~= nil
		if model:GetAttribute(if pvp then "GuardBroken" else "Broken") and (not pvp or now() < (Controller.brokeAt[model] or -math.huge) + TIMING.guardBroken - TIMING.early) then
			local er = targetable(model)
			if er then
				local offset = flat(er.Position - root.Position)
				local d = offset.Magnitude
				if d < bestDist and (d < 1 or flat(root.CFrame.LookVector).Unit:Dot(offset.Unit) > 0.2) then
					best, bestDist = model, d
				end
			end
		end
	end
	return best
end

----- Feel -----
-- frozen tracks: [track] = { speed (before the stop), till }. A second stop extends the first instead of
-- stacking, so the stored speed is never the frozen one. The action's own clocks (ends, cancel, the combo, the
-- strike's window) wait for the stop, and its lunge pauses with it, so body and anim stay together.
Controller.frozen = {} :: { [AnimationTrack]: { speed: number, till: number, push: LinearVelocity? } }
local function hitstop(track: AnimationTrack?, seconds: number)
	if not track then
		return
	end
	local t = now()
	local f = Controller.frozen[track]
	local added = seconds
	if f then
		added = math.max(0, t + seconds - f.till)
		f.till += added
	else
		f = { speed = track.Speed, till = t + seconds }
		Controller.frozen[track] = f
		track:AdjustSpeed(0.03)
	end
	if action and action.track == track and added > 0 then
		action.ends += added
		action.cancel += added
		comboUntil += added
		if action.stop then
			action.stop += added
		end
		if action.push and action.push.Parent then
			action.push.Enabled = false
			f.push = action.push
		end
	end
	task.delay(f.till - t, function()
		if Controller.frozen[track] ~= f or now() < f.till - 1e-3 then
			return
		end
		Controller.frozen[track] = nil
		if track.IsPlaying then
			track:AdjustSpeed(if f.speed > 0.05 then f.speed else 1)
		end
		if f.push and f.push.Parent then
			f.push.Enabled = true
		end
	end)
end

local function flash(model: Model, color: Color3)
	if Kit.highlight then
		Kit.highlight(model, color, 0.2)
	end
end

-- the body you struck, checked for an instant (its own motion held, then let go)
-- (another body's tracks are played by the server or by its own client, and replication puts a local
-- AdjustSpeed straight back: a pose pop. Only your own body is held; the flash and the kick carry the rest)
local function check(model: Model, seconds: number)
	if model ~= character or not animator then
		return
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		hitstop(track, seconds)
	end
end

Controller.check = check

-- what a body is made of, for what a blade does to it: straw, bone, plate, or a man
local function madeOf(model: Model): string
	local kind = model:GetAttribute("Kind")
	return if kind == "Dummy" then "straw" elseif kind == "Skeleton" or kind == "Champion" then "bone" elseif kind == "RaidChampion" then "plate" else "flesh"
end

-- A blow landing: the sound of the blade in what it met, what flies off it, the body checked for an
-- instant, the kick of it in the view. `light` is somebody else's blow, heard from where you stand:
-- quieter, and nothing in your hands or your eyes.
function Controller.impact(model: Model, at: Vector3, heavy: boolean, crit: boolean?, light: boolean?, fist: string?, react: string?)
	local made = madeOf(model)
	local part = model.PrimaryPart
	if light then
		-- (a melee is many blows: one sound for this one at most, and only now and then)
		if made == "flesh" then
			Kit.blood(at, nil, 6)
		end
		Kit.others(if made == "flesh" then "slice" elseif made == "bone" then "bone" elseif made == "plate" then "clash" else "slice", part, 0.3, 1.1)
		return
	end
	local loud = 1
	local from = if root then (at - root.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	local away = if from.Magnitude > 0.1 then from.Unit else Vector3.yAxis
	if made == "straw" then
		Kit.puff(at, Color3.fromRGB(196, 164, 104), 10, 0.6)
		if not (require(script.Parent.SwordSfx) :: any).play(character, "hit_flesh", part, 0.6) then
			Kit.sound("slice", part, 0.6 * loud, 1.1)
		end
	elseif made == "bone" then
		Kit.spark(at, C.BONE, if heavy then 18 else 10, 24, 0.3)
		Kit.puff(at, C.BONE, 4, 0.4)
		if (require(script.Parent.SwordSfx) :: any).pfx(character) then -- (polish 2: a kit sword's own bone crack)
			Kit.sound("SK_hit_bone", part, if heavy or crit then 0.9 else 0.7)
		else
			Kit.sound(if heavy or crit then "boneBig" else "bone", part, 0.75 * loud)
		end
	elseif made == "plate" then
		Kit.steel(at, if heavy then 26 else 14, 44)
		if not (require(script.Parent.SwordSfx) :: any).play(character, "hit_block", part, if heavy then 1 else 0.8) then
			Kit.sound("clash", part, 0.75 * loud, if heavy then 0.8 else 0.95)
			Kit.sound("weight", part, if heavy then 0.7 else 0.45, 0.45)
		end
	else
		-- a man: the blade's bite, the weight of it going in, and what comes out
		-- (polish 12-08: each sword's own bite, one sound, not a pile of thuds)
		Kit.blood(at, (away + Vector3.new(0, 0.5, 0)).Unit, if crit or heavy then 12 else 8)
		if not (require(script.Parent.SwordSfx) :: any).play(character, "hit_flesh", part, if heavy or crit then 1 else 0.8) then
			Kit.sound("slice", part, 0.6 * loud, if heavy then 0.8 else 1)
			Kit.sound("gore", part, 0.35 * loud, 1.1)
		end
	end
	if light then
		return
	end
	-- your blade's own light flies off it too
	local style = character and DemoConfig.STYLES[DemoConfig.styleOf(character)]
	if style and made ~= "straw" and made ~= "flesh" then -- (polish 12-08: no sparks off flesh; SwordFx draws the cut)
		Kit.spark(at, style.spark, if heavy or crit then 10 else 5, 26, 0.2)
	end
	flash(model, Color3.new(1, 1, 1))
	-- (a heavy blow on a body near the ground breaks some of it up)
	-- (polish 2: a kit sword throws no cube rubble; SwordFx draws its sparks, the arc and the dust)
	if (heavy or crit) and part and not (require(script.Parent.SwordSfx) :: any).pfx(character) and worldRay(part.Position, Vector3.new(0, -7, 0)) then
		Debris.burst(at, { count = 5 })
	end
	-- (sword final pass) the kick in the view goes by the blade's weight (GS/RF most, FW least), and only a big blow
	-- (heavy, finisher, Oathcut, Falling Star, crit) punches the camera; a light only ticks it
	local kw = Controller.SWORD_WEIGHT[require(Demo.SwordSets).PFX[character and character:GetAttribute("Weapon") or ""] or ""] or 1
	local big = heavy or crit or Controller.bigHit
	Controller.bigHit = nil
	if big then
		CameraRig.shake((if crit then 0.7 elseif heavy then 0.5 else 0.4) * kw)
		CameraRig.punch((if crit then 1 elseif heavy then 0.8 else 0.6) * kw)
	else
		CameraRig.shake(0.12 * kw)
	end
end
Controller.SWORD_WEIGHT = { GS = 1.3, RF = 1.3, RB = 1.3, SR = 0.85, FW = 0.65, BF = 0.65 }

----- Variety and aim -----
-- picks this swing's animation: the main one or an alternate, never the same twice running
local function pickAnim(def, index: number): string
	local options = { def.anim }
	for _, alt in def.alts or {} do
		table.insert(options, alt)
	end
	if #options == 1 then
		return def.anim
	end
	local choice = options[rng:NextInteger(1, #options)]
	if choice == lastAnim[index] and rng:NextNumber() < 0.7 then
		choice = options[(table.find(options, choice) :: number) % #options + 1]
	end
	lastAnim[index] = choice
	return choice
end

-- a little life in each swing: the twist of the hips, the lean, the tempo
local function season(duration: number): number
	flavor.yaw = math.rad(rng:NextNumber(-9, 9))
	flavor.lean = math.rad(rng:NextNumber(0, 6))
	flavor.untilT = now() + duration
	return rng:NextNumber(0.94, 1) -- (never quicker than the swing's own time: the server holds it to that)
end

-- soft aim: a swing turns you toward the foe you clearly meant
local function softAim(reach: number)
	if not root then
		return
	end
	local locked = CameraRig.lockTarget
	local best, bestScore = nil, -math.huge
	local look = flat(workspace.CurrentCamera.CFrame.LookVector)
	if look.Magnitude < 0.01 then
		return
	end
	look = look.Unit
	for _, model in foes() do
		local er = targetable(model)
		if er then
			local offset = flat(er.Position - root.Position)
			local d = offset.Magnitude
			if d > 0.5 and d < reach + 4 then
				local facing = look:Dot(offset.Unit)
				if facing > 0.35 or model == locked then
					local score = facing * 2 - d / (reach + 4) + (if model == locked then 3 else 0)
					if score > bestScore then
						best, bestScore = offset, score
					end
				end
			end
		end
	end
	if best then
		CameraRig.faceOverride = best
	end
end

----- Sheathing -----
-- H puts the blade away or takes it up, each sword style its own way: the sheathe is the draw played
-- backwards, and the blade changes hands (hand to sheath) the moment the hand meets the hilt.
-- Bare-handed you move a little faster, and have no attacks.
local moveTrack: AnimationTrack? = nil
local moveName: string? = nil

local function style()
	return DemoConfig.STYLES[DemoConfig.styleOf(character)]
end

-- this weapon in this style's hands: its stance, its run, and its draw
local function carriage(): (string, string, any)
	local s = style()
	local oneHanded = weapon.stance == "StanceL"
	local stance = if not oneHanded then weapon.stance elseif DemoConfig.PLAYER.gait == "bruiser" then "BruiserStance" else s.stance
	return stance, weapon.run or s.run, if weapon.stance == "StanceG" then DemoConfig.STYLES.blade else s
end

-- the bruiser carries his point trailing low behind him: his cuts, guard, parry and flinches begin and
-- end there (the plain ones begin in the forward guard, and swung from his stance they whipped the
-- blade round through his body)
-- parked: future dagger (owner 2026-12-07): the backhand carriage is retired for swords (DemoConfig.PLAYER.gait "new"); kept, not deleted
local BRUISER_CUTS = { Light1 = "BLight1", Light1B = "BLight1B", Light2 = "BLight2", Light2B = "BLight2B", Light3 = "BLight3", Heavy = "BHeavy", Block = "BBlock", Parry = "BParry", Riposte = "BRiposte", Hit = "BHit", HitB = "BHitB", Stagger = "BStagger" }

-- loads what this body can play now (not all ~390: an Animator refuses past 256 tracks), eight a frame
function Controller.warm()
	local a = animator
	if not a then
		return
	end
	local stance, run = carriage()
	local w = weapon
	local names = { stance, run, (string.gsub(run, "^Run", "Walk")), "RunFree", "WalkFree", "Sneak", "SneakIdle", "CrouchDown", "CrouchUp",
		"BruiserWalk", "BruiserRun", "BruiserWalkFree", "BruiserRunFree", "BruiserWalkG", "BruiserRunG", "BruiserWalkS", "BruiserRunS",
		"Dodge", "Hit", "HitB", "Stagger", "BBlockOut", "Slide", "SlideEnter", "SlideLoop", "SlideCrouch", "SlideRise", "SlideLeap", "Vault", "Climb",
		"Land", "LandRoll", "LandRun", "LandSoft", "Jump", "JumpRun", "JumpRunB", "JumpStand", "Fall", "Swim", "SwimIdle",
		DemoConfig.STYLES.blade.draw, "Grapple", "GrappleHold", "Blink", "DropDive", "DropSlam", "Snatch", "Backstab", "Drink" }
	for _, name in require(Demo.SwordSets).names(character and character:GetAttribute("Weapon")) do
		table.insert(names, name) -- (the held sword's own set and its Star moves; the rest of the 108 stay unloaded)
	end
	for _, def in w.lights do
		table.insert(names, def.anim)
		for _, alt in def.alts or {} do
			table.insert(names, alt)
		end
	end
	for _, def in { w.heavy, w.riposte, w.counter, w.block } do
		if def and def.anim then
			table.insert(names, def.anim)
		end
	end
	if w.parryAnim then
		table.insert(names, w.parryAnim)
	end
	for _, seq in Demo:FindFirstChild("Animations") and Demo.Animations:GetChildren() or {} do
		if string.sub(seq.Name, 1, 4) == "Cast" then
			table.insert(names, seq.Name)
		end
	end
	-- (the thorn's cast poses by their published ids too: the first cast of each was a load hitch)
	for name in DemoConfig.ANIM_IDS or {} do
		if string.sub(name, 1, 4) == "Cast" and not table.find(names, name) then
			table.insert(names, name)
		end
	end
	task.spawn(function()
		for i, name in names do
			if animator ~= a then
				return
			end
			Anim.track(a, name)
			if i % 8 == 0 then
				task.wait()
			end
		end
	end)
end

local function applyStance()
	if animator then
		-- (sword rework 12-07: each sword's own moveset over the old names, SwordMoves / Demo.SwordSets)
		local st, rn = carriage()
		Anim.alias[animator] = if st == "BruiserStance" then BRUISER_CUTS else require(script.Parent.SwordMoves).alias(Controller, animator, character, weapon, st, rn, DemoConfig.STYLES.blade.draw)
	end
	Controller.warm()
	-- (the same stance still playing is left alone: a restart is a pose pop)
	local name = (carriage())
	if not sheathed and stanceTrack and stanceTrack.IsPlaying and lean.stance == name then
		return
	end
	if stanceTrack then
		stanceTrack:Stop(if sheathed then 0.5 else 0.25)
		stanceTrack = nil
	end
	if not sheathed and animator then
		stanceTrack = Anim.play(animator, name, 0.3)
		lean.stance = name
	end
end
-- (a Star or path won mid-life: the tier's finisher and set now, not at the next draw)
player:GetAttributeChangedSignal("Star"):Connect(function() if character and character.Parent then applyStance() end end)
player:GetAttributeChangedSignal("Path"):Connect(function() if character and character.Parent then applyStance() end end)

-- a cut asked for while the blade was put away: it follows as soon as the blade is out
local afterDraw: (() -> ())? = nil

local function toggleSheathe()
	-- (pass 24a) any time you're your own: out of your own swing, heavy, counter or parry too
	local own = action ~= nil and (action.kind == "swing" or action.kind == "heavy" or action.kind == "counter" or action.kind == "parry")
	if not (canAct() or (own and free() and not swimming)) or not animator then
		return
	end
	afterDraw = nil
	stopBlock()
	local putAway = not sheathed
	-- (every style draws over the shoulder from the back)
	local draw = DemoConfig.STYLES.blade
	local track = Anim.track(animator, draw.draw)
	if track then
		local rate = if track.Length > 0 then track.Length / draw.time else 1
		if putAway then
			-- backwards from the end
			track:Play(0.1, 1, 0)
			track.TimePosition = math.max(0, track.Length - 0.02)
			track:AdjustSpeed(-rate)
		else
			track:Play(0.1, 1, rate)
		end
	end
	local id = begin(if putAway then "sheathe" else "draw", draw.time, draw.time * 0.75, track)
	if not (require(script.Parent.SwordSfx) :: any).pfx(character) then -- (a kit sword: its own draw / sheathe at the grab)
		Kit.sound("cloth", root, 0.4, if putAway then 0.9 else 1.2)
	end
	local done = false
	local function grab()
		if done or not current(id) then
			return
		end
		done = true
		sheathed = putAway
		-- (the weld moves here on the frame the hand meets the hilt; the server's lands on the same result)
		pcall(require(Demo.Outfit).sheathe, character, putAway)
		task.spawn(State.request, "Sheathe", putAway)
		if not (require(script.Parent.SwordSfx) :: any).play(character, if putAway then "sheathe" else "draw", root, 0.8) then
			Kit.sound(if putAway then "click" else "swing", root, 0.35, if putAway then 0.7 else 1.4)
		end
		applyStance()
		local follow = afterDraw
		afterDraw = nil
		if follow and not putAway then
			-- (anything done or taken since the draw stands in its place)
			task.delay(draw.time - draw.grab + 0.03, function()
				if actionId == id then
					follow()
				end
			end)
		end
	end
	-- (the track's Grab marker lands it on the frame the hand meets the hilt; the timer covers a published
	-- track that lacks the marker, whichever folder copy is in Studio)
	-- (polish 2: through SwordMoves.onMark, as the published signal fires on every frame from 0; strict: the timer is the fallback)
	local c = track and (require(script.Parent.SwordMoves) :: any).onMark(track, "Grab", grab, true)
	task.delay((if putAway then draw.time - draw.grab else draw.grab) + 0.05, function()
		if c then
			c:Disconnect()
		end
		grab()
	end)
end

-- (not while the Veil is up: the press that begins the game is no cut)
function Controller.drawThen(cut: (() -> ())?)
	if not player:GetAttribute("VeilOpen") then
		return
	end
	toggleSheathe()
	if action and action.kind == "draw" then
		afterDraw = cut -- (set after: toggleSheathe clears it)
	end
end

----- Strikes -----
-- E1: a blow we think landed, waiting on the server's word: flesh bleeds and the blade holds its full beat;
-- a guard or a turn only rings steel. No word (refused, or too late) and the guess stays a spark.
local pending = {} :: { [Model]: any }
State.fxHandlers.Struck = function(model: Model, swing: number, verdict: string?)
	local p = pending[model]
	if not p or (p.swing ~= swing and not DemoConfig.SA) then -- (SA5: the server numbers the swings itself; the model is the key)
		return
	end
	pending[model] = nil
	if verdict == "hit" or verdict == "downed" then
		Controller.bigHit = p.big
		Controller.impact(model, p.at, p.heavy, nil, nil, nil, p.react)
		-- (the pre-stop held on to the tier's length from contact: one beat. A word that comes after the blade
		-- moved on adds none, or it would hitch twice and push the next input out by the ping)
		local f = current(p.id) and Controller.frozen[action.track]
		if f and now() < f.till then
			hitstop(action.track, p.stop - (now() - p.t0))
		end
	elseif verdict == "guarded" or verdict == "turned" then
		-- ("parried" and PvP's "blocked" are left to the Parry and Blocked everyone sees: one clash for the blow, not three)
		Kit.steel(p.at, 10, 30)
		Kit.sound("clash", root, 0.5, 1.1)
	end
end

local function strike(def, id: number, heavy: boolean, charged: boolean?)
	if not current(id) or not root then
		return
	end
	CameraRig.faceOverride = nil
	CameraRig.turnFreeze = true
	if trail then
		trail:SetAttribute("Big", heavy or charged == true or (def.oath and true or false) or def.anim == "FallStar" or def.anim == weapon.lights[#weapon.lights].anim) -- (polish 2: SwordFx lifts the core edge and glints the apex)
		trail.Enabled = true
	end
	-- (polish 12-08: each sword its own swings, no take twice running; the finisher and the Oathcut their own)
	if not (require(script.Parent.SwordSfx) :: any).play(character, if heavy then "swing_heavy" elseif def.oath or def.anim == weapon.lights[#weapon.lights].anim then "swing_finisher" else "swing_light", root, 0.9) then
		Kit.sound(if heavy then "swingHeavy" else "swing", root, if heavy then 0.6 else 0.45, if heavy then 0.85 else 1.1)
		if heavy then
			Kit.sound("whoosh", root, 0.3, 0.75) -- (the weight of it through the air)
		end
	end
	if def.lunge then
		action.push = push(if def.side then root.CFrame.RightVector * def.side else root.CFrame.LookVector, def.lunge, def.active + 0.06, "lunge") -- (Tempered's step-cut goes to its side)
	end
	local hits = {}
	action.stop = now() + def.active -- (hitstop moves it on)
	while current(id) and now() < action.stop do
		local struck = foes(true)
		for _, model in struck do
			if hits[model] then
				continue
			end
			local er = targetable(model)
			if not er or math.abs(er.Position.Y - root.Position.Y) > 6 then
				continue
			end
			local offset = flat(er.Position - root.Position)
			local reach = def.reach + (model:GetAttribute("Radius") or 1.5)
			local from = root.Position + Vector3.new(0, 1, 0)
			local wall = if offset.Magnitude <= reach then worldRay(from, er.Position - from) else nil -- (no blade through a wall)
			if offset.Magnitude <= reach and (wall == nil or wall.Instance:IsDescendantOf(model)) and (offset.Magnitude < 1.5 or flat(root.CFrame.LookVector).Unit:Dot(offset.Unit) >= math.cos(math.rad(def.arc / 2))) then
				hits[model] = true
				Controller.recentHits[model] = now()
				State.combat("Hit", swingId, model)
				local at = er.Position + Vector3.new(0, 0.6, 0) - offset.Unit * 0.8
				if madeOf(model) ~= "flesh" then -- (polish 12-08: no gold sparks off a body)
					Kit.spark(at, C.GOLD, 4, 22, 0.15)
				end
				local p = { swing = swingId, id = id, t0 = now(), at = at, heavy = heavy, react = def.react, stop = if charged then HITSTOP.charged elseif heavy then HITSTOP.heavy elseif def.anim == weapon.lights[#weapon.lights].anim then HITSTOP.ender else HITSTOP.light }
				-- (sword final pass) a big blow (heavy, finisher, Oathcut, Falling Star) holds 2-4 frames by the blade's weight
				p.big = heavy or charged or def.oath or def.anim == "FallStar" or def.anim == weapon.lights[#weapon.lights].anim
				if p.big then
					p.stop = math.clamp(p.stop * (Controller.SWORD_WEIGHT[require(Demo.SwordSets).PFX[character and character:GetAttribute("Weapon") or ""] or ""] or 1), 0.067, 0.16)
				end
				-- (a heavy or charged blow freezes its whole tier on contact: online the word comes after the pre-stop, and its weight would be lost)
				hitstop(action and action.track, if heavy or charged then p.stop else HITSTOP.pre)
				pending[model] = p
				task.delay(0.5, function()
					if pending[model] == p then
						pending[model] = nil -- (a word this late is stale: the guess stands)
					end
				end)
			end
		end
		task.wait()
	end
	if trail then
		task.delay(0.08, function()
			if trail then
				trail.Enabled = false
			end
		end)
	end
	if current(id) then
		CameraRig.turnFreeze = false
		if next(hits) == nil and not (require(script.Parent.SwordSfx) :: any).pfx(character) then
			Kit.sound(if heavy then "swingHeavy" else "swing", root, 0.3, 0.8) -- (the whiff's low tail)
		end
	end
end

local function light()
	if sheathed then
		Controller.drawThen(light)
		return
	end
	local rip = riposteTarget()
	if rip and canAct() and weapon.riposte and not require(Demo.SwordSets).magic(player) then -- (a magician has no riposte: SwordRules)
		Controller.riposte(rip)
		return
	end
	if not canAct() then
		buffered = { kind = "light", t = now() }
		return
	end
	stopBlock()
	local w = weapon
	local SM = require(script.Parent.SwordMoves) -- (sword rework: the Oathcut past the chain at Star 5+, the dodge-cut)
	comboIndex = if now() <= comboUntil and comboIndex < #w.lights + SM.links(character) then comboIndex + 1 else 1
	local oath = comboIndex > #w.lights
	local host = if oath then nil elseif comboIndex == #w.lights then "finisher" else "light"
	-- (Tempered: the last light's form from the keys held, sent in the charge place; the server takes it only from the sword)
	local variant, side = 0, nil
	if host == "finisher" then
		variant, side = Controller.SWORD.variant(humanoid)
	end
	local def = if oath then SM.oath(character, w) else Controller.SWORD.move(Controller.grafted(w.lights[comboIndex], host), host, variant, side)
	swingId += 1
	State.combat("Swing", "light", comboIndex, variant, swingId)
	local total = def.windup + def.active + def.recover
	local tempo = season(total)
	-- (an opener out of a finisher's follow-through blends from far away: a longer fade, or the arm snaps)
	local track = Anim.play(animator, SM.dodgeCut(character, comboIndex, now() - (Controller.dodgedAt or -math.huge), P.dodgeTime) or pickAnim(def, comboIndex), if comboIndex == 1 then 0.18 else 0.1, 1, tempo)
	-- (the cut's contact frame lands on its windup: the anim is stretched to the swing's own length)
	if track and track.Length > 0 then
		track:AdjustSpeed(track.Length / total * tempo)
	end
	-- (the recovery is paid in full before the next cut: a light string can't be hammered faster than it swings;
	-- the server locks the same, DemoConfig.recovery)
	-- (Hask's Count: one light readied 0.1 s sooner, as the server counts it)
	local quick = player:GetAttribute("EchoQuick") or 0
	local sooner = math.max(if quick > Controller.quickSpent then Controller.ECHOES.hask.n.sooner else 0, Controller.SWORD.sooner(def)) -- (Ember Breath: never the sum)
	Controller.quickSpent = quick
	local lock = (def.windup + def.active + DemoConfig.recovery(def)) / tempo - sooner
	local id = begin("swing", lock, lock, track)
	softAim(def.reach)
	comboUntil = now() + lock + 0.4
	if sooner > 0 and track then
		track.TimePosition = sooner * track.Speed
	end
	task.delay(def.windup / tempo - sooner, strike, def, id, false)
end

-- (sword rework 12-07) Cinder Court (Star 7) and Falling Star (Star 8), on the first two slots no thorn power holds
-- (SwordMoves binds them). They ride the light Swing past the chain (SwordSets.LINK); SwordRules on the server decides
function Controller.swordArt(which: string): boolean
	if sheathed or not canAct() or not animator or not root then
		return false
	end
	local def = require(script.Parent.SwordMoves).art(character, weapon, which)
	if not def then
		return false
	end
	stopBlock()
	swingId += 1
	State.combat("Swing", "light", def.link, 0, swingId)
	local total = def.windup + def.active + def.recover
	local track = Anim.play(animator, def.anim, 0.12)
	if track and track.Length > 0 then
		track:AdjustSpeed(track.Length / total)
	end
	local lock = def.windup + def.active + DemoConfig.recovery(def)
	local id = begin("swing", lock, lock, track)
	comboIndex = 0
	if def.damage > 0 then
		softAim(def.reach)
		task.delay(def.windup, strike, def, id, true)
	end
	return true
end

local function heavyPress()
	if sheathed then
		Controller.drawThen(heavyPress)
		return
	end
	if not canAct() then
		buffered = { kind = "heavy", t = now() }
		return
	end
	local def = weapon.heavy and not require(Demo.SwordSets).magic(player) and Controller.SWORD.move(Controller.grafted(weapon.heavy, "heavy"), "heavy") -- (no heavy on a magician's blade: SwordRules)
	if not def then
		return
	end
	stopBlock()
	local track = Anim.play(animator, def.anim, 0.12)
	local rate = if track and track.Length > 0 then track.Length / (def.windup + def.active + def.recover) else 1
	if track then
		track:AdjustSpeed(rate)
	end
	local id = begin("heavy", 99, 99, track)
	State.combat("Swing", "heavy", 0, -1, 0) -- (the press: the server caps the charge by the time since)
	season(def.windup + def.active + def.recover + 1)
	softAim(def.reach)
	comboIndex = 0
	task.spawn(function()
		task.wait(def.windup * 0.85)
		if not current(id) then
			return
		end
		local charge = 0
		if def.charged and heavyHeld then
			-- hold the blow at its peak while the blade gathers heat
			if track then
				track:AdjustSpeed(0)
			end
			local glow = Instance.new("PointLight")
			glow.Color = C.EMBER
			glow.Range = 6
			glow.Brightness = 0
			glow.Parent = blade
			local hum = (require(script.Parent.SwordSfx) :: any).loop(character, "charge_loop", blade, 0.6)
			local maxCharge = (def.charged - 1) * 1.2
			local t0 = now()
			-- (The Two-Handed Widow: held a little longer, and a fresh guard press lets go of it unswung)
			local widow = player:GetAttribute("Echo") == "widow" and (player:GetAttribute("EchoUntil") or 0) > workspace:GetServerTimeNow()
			local guarding = blockWanted
			while heavyHeld and now() - t0 < maxCharge + (if widow then Controller.ECHOES.widow.n.hold else 0) and current(id) do
				charge = math.min(1, (now() - t0) / maxCharge)
				guarding = guarding and blockWanted
				if widow and blockWanted and not guarding then
					glow:Destroy()
					;(require(script.Parent.SwordSfx) :: any).stop(hum)
					State.combat("Echo", "cancel")
					begin("swing", 0.15, 0.1)
					return
				end
				glow.Brightness = charge * 1.5 -- (polish 12-08: a warmth on the steel, not a lamp)
				CameraRig.shake(0.01)
				task.wait()
			end
			glow:Destroy()
			;(require(script.Parent.SwordSfx) :: any).stop(hum)
			if not current(id) then
				return
			end
			if track then
				track:AdjustSpeed(rate)
			end
		elseif heavyHeld and Controller.SWORD.holdFor(def) > 0 then
			-- (Flare Edge: a heavy with no charge, held past its windup, throws the crescent; the server times the hold)
			if track then
				track:AdjustSpeed(0)
			end
			local t0 = now()
			while heavyHeld and now() - t0 < Controller.SWORD.holdFor(def) and current(id) do
				task.wait()
			end
			if not current(id) then
				return
			end
			if track then
				track:AdjustSpeed(rate)
			end
		end
		swingId += 1
		State.combat("Swing", "heavy", 0, charge, swingId)
		-- (a heavy is committed: its whole recovery, as the server locks it, before guard, roll or blow)
		local rest = def.windup * 0.15 + def.active + DemoConfig.recovery(def)
		action.ends = now() + rest
		action.cancel = action.ends
		task.wait(def.windup * 0.15)
		strike(def, id, true, charge > 0)
	end)
end

function Controller.riposte(model: Model)
	local er = targetable(model)
	if not er or not root then
		return
	end
	stopBlock()
	local def = weapon.riposte
	local track = Anim.play(animator, def.anim, 0.05)
	local id = begin("riposte", def.time, def.time, track)
	CameraRig.faceOverride = flat(er.Position - root.Position)
	State.combat("Riposte", model)
	if not (require(script.Parent.SwordSfx) :: any).play(character, "swing_finisher", root, 1) then
		Kit.sound("swingHeavy", root, 0.6, 0.8)
	end
	local graft = Controller.ROLLS.graftOn(player, "riposte")
	task.delay(def.time * 0.42 + (graft and graft.cost.windup or 0), function()
		if not current(id) then
			return
		end
		Controller.recentHits[model] = now()
		Controller.impact(model, er.Position + Vector3.new(0, 0.8, 0), true, true, nil, nil, def.react)
		hitstop(track, HITSTOP.riposte)
		Kit.tail(Kit.sound("ring", root, 0.5, 0.9), 0.3, 0.6)
	end)
end

local nextDodge = 0
-- one cooldown for the roll and the thorn's air dash (Thornwork's claimQ)
function Controller.dodgeRest(seconds: number)
	nextDodge = math.max(nextDodge, now() + seconds)
end
function Controller.dodgeReady(): boolean
	return now() >= nextDodge
end
local function dodge()
	-- a breath between rolls: Q held down or hammered doesn't chain them (and none is queued in one)
	if now() < nextDodge or (action and action.kind == "dodge") or not root or not humanoid then
		return
	end
	-- (no roll in the air: Q there is only ever the thorn's)
	if humanoid.FloorMaterial == Enum.Material.Air and not worldRay(root.Position, Vector3.new(0, -3.4, 0)) then
		return
	end
	if not canAct(true) or now() - GO.landT < GO.LAND_LOCK then -- (a landing takes its beat before the roll)
		buffered = { kind = "dodge", t = now() }
		return
	end
	if Lineage.rollStopped(character) then
		return -- (a Snag or a root: the server refuses it too)
	end
	nextDodge = now() + P.dodgeTime + 0.32
	Controller.dodgedAt = now() -- (a first light out of the roll is the sword's dodge-cut: SwordMoves)
	if not DemoConfig.SA then
		stopBlock()
	end
	local dir = flat(humanoid.MoveDirection)
	local keys = if DemoConfig.SA then GO.keyMove() else Vector3.zero
	local look = flat(workspace.CurrentCamera.CFrame.LookVector)
	if keys.Magnitude > 0.1 and look.Magnitude > 0.01 then
		-- (SA: the keys now, not MoveDirection, which is a frame or two behind them: D and Q from standing backstepped)
		dir = flat(CFrame.lookAlong(Vector3.zero, look.Unit):VectorToWorldSpace(keys))
	end
	local back = dir.Magnitude < 0.1
	if back then
		dir = -flat(root.CFrame.LookVector)
	end
	dir = dir.Unit
	local rollSeq = nil
	if DemoConfig.SA then
		State.combat("Dodge", dir) -- (SA4: the server rolls the body the same way, on its FightMove)
		rollSeq = State.cmdSeq
		-- (after the Dodge: one Cmd a step, so a guard's Block false first held the roll a frame; the server's roll
		-- drops the guard itself, and this Block false still lowers it if the roll is refused)
		stopBlock()
	else
		State.combat("Dodge")
	end
	Controller.SWORD.beat("roll") -- (Ember Breath's beat)
	local rate = 0.5 / P.dodgeTime
	local track = Anim.play(animator, "Dodge", 0.08, 1, rate)
	local id = begin("dodge", P.dodgeTime, P.dodgeTime * 0.82, track, function()
		if action and action.push then
			action.push:Destroy()
		end
	end)
	if back and track and track.Length > 0 then
		-- (a backstep keeps facing ahead and plays the roll backwards, instead of spinning round for it)
		track.TimePosition = track.Length - 0.02
		track:AdjustSpeed(-rate)
	else
		CameraRig.faceOverride = dir
	end
	local start = math.max(0, root.AssemblyLinearVelocity:Dot(dir))
	local lv = if DemoConfig.SA then nil else push(dir, P.dodgeDistance, P.dodgeTime)
	if DemoConfig.SA then
		-- (SA4: the persistent FightMove, driven in the step on both sides with the same profile; no mover made per roll)
		Controller.SIM.drive(root, dir, P.dodgeTime, Controller.SIM.rollSpeed(start, P.dodgeDistance / P.dodgeTime / 0.71), rollSeq)
	end
	action.push = lv
	if lv then
		-- (the roll eases in from the speed you had and settles out into the carry below, not a square step of
		-- speed; the profile averages 0.71 of its peak, so the same ground is covered)
		local peak = P.dodgeDistance / P.dodgeTime / 0.71
		task.spawn(function()
			local t0 = now()
			while lv.Parent do
				local u = math.min(1, (now() - t0) / P.dodgeTime)
				lv.LineVelocity = math.min(peak, math.max(start, peak * u / 0.12)) * (1 - 0.7 * u * u)
				RunService.Heartbeat:Wait()
			end
		end)
	end
	-- carry a little of the roll's momentum out of it, instead of stopping dead (not into whatever came next)
	task.delay(P.dodgeTime, function()
		if current(id) or action == nil then
			push(dir, 1.6, 0.16, "carry")
		end
	end)
	Kit.sound("dash", root, 0.45)
	Kit.sound("whoosh", root, 0.35, 0.9)
	comboIndex = 0
end

local function drink()
	if not canAct() or (player:GetAttribute("Flasks") or 0) <= 0 then
		return
	end
	stopBlock()
	local track = Anim.play(animator, "Drink", 0.08)
	local arm = character and character:FindFirstChild("Left Arm") :: BasePart?
	local vial = nil
	if arm then
		vial = Instance.new("Part")
		vial.Name = "Draught"
		vial.Size = Vector3.new(0.35, 0.6, 0.35)
		vial.Color = C.SOUL
		vial.Material = Enum.Material.Glass
		vial.Transparency = 0.2
		vial.CanCollide = false
		vial.CanQuery = false
		vial.Massless = true
		vial.CFrame = arm.CFrame * CFrame.new(0, -1.1, -0.2)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = arm
		weld.Part1 = vial
		weld.Parent = vial
		local light = Instance.new("PointLight")
		light.Color = C.SOUL
		light.Range = 6
		light.Brightness = 1.5
		light.Parent = vial
		vial.Parent = character
	end
	begin("drink", P.drinkTime, P.drinkTime, track, function()
		if vial then
			vial:Destroy()
		end
	end)
	State.combat("Drink")
end

----- Arts -----
local artReady: { [string]: number } = {} -- when each art can be used again
local spin: { start: number, length: number }? = nil

Hud.arts = function(slot: number): (string?, number)
	if slot == 2 then
		return player:GetAttribute("Echo"), math.max(0, (player:GetAttribute("EchoReady") or 0) - workspace:GetServerTimeNow())
	end
	local id = player:GetAttribute("Art" .. slot)
	local art = id and DemoConfig.ARTS[id]
	if not art then
		return nil, 0
	end
	return id, math.max(0, (artReady[id] or 0) - now())
end

-- what an art looks like, on anyone's body (ArtFx tells each one)
function Controller.artFx(model: Model, id: string, target: Model?)
	if ArtFx then
		ArtFx.play(model, id, target)
	end
end

-- one of your arts landed on something: a beat of hitstop, the camera kicked, the element on it
-- (one stop covers everything the art hits at once)
function Controller.artHit(model: Model, id: string)
	if animator then
		-- (already held, or still - a charge, a stop - is left alone)
		for _, t in animator:GetPlayingAnimationTracks() do
			if not Controller.frozen[t] and t.Speed > 0.05 then
				hitstop(t, 0.075)
			end
		end
	end
	CameraRig.shake(0.35)
	CameraRig.punch(0.9)
	if ArtFx then
		ArtFx.hit(model, id)
	end
end

local function castArt(slot: number)
	local id = player:GetAttribute("Art" .. slot)
	local art = id and DemoConfig.ARTS[id]
	if not art or not root or not humanoid or not character then
		return
	end
	-- the breaker answers a stun or nothing: out of a wound's flinch or a snapped guard, on Ember alone (as the server)
	if art.breaker then
		local stunned = bodyFlag("GuardBroken") or (action ~= nil and (action.kind == "hit" or action.kind == "broken"))
		if not free() or not stunned or not Lineage.afford(player, art.cost, true) then
			Kit.sound("click", nil, 0.25, 0.6)
			return
		end
	elseif not canAct() then
		return
	end
	if sheathed then
		Controller.drawThen(function()
			castArt(slot)
		end)
		return
	end
	if now() < (artReady[id] or 0) then
		Kit.sound("click", nil, 0.25, 0.6)
		return
	end
	stopBlock()
	artReady[id] = now() + art.cooldown * Lineage.vitalsOf(player).artCooldown
	State.combat("Art", id)
	local track = Anim.track(animator, art.anim)
	if track then
		track:Play(0.05, 1, if track.Length > 0 then track.Length / art.time else 1)
	end
	begin("art", art.time, art.time * 0.85, track)
	softAim(art.reach or 8)
	comboIndex = 0
	if art.shape == "dash" then
		local dir = flat(workspace.CurrentCamera.CFrame.LookVector)
		CameraRig.faceOverride = dir
		push(dir, art.reach, art.time * 0.8, "dash")
	end
	if art.spin then
		spin = { start = now() + art.windup * 0.4, length = art.time * 0.55 }
	end
	-- (a seizing art waits for the server to say whom it took)
	if art.shape ~= "grab" then
		Controller.artFx(character, id)
	end
end

-- the ancestor Echo (key 2): the server plays it (ServerScriptService.Demo.Echoes); here only the press and Garrick's stomp
function Controller.echo()
	local row = Controller.ECHOES[player:GetAttribute("Echo") or ""]
	if not root then
		return
	elseif not row then
		Hud.note("No skill yet. Get one in Spins.")
		return
	end
	local t = workspace:GetServerTimeNow()
	local speaks = (player:GetAttribute("Eyes") or 0) >= 6
	local rolling = speaks and row.key == "wren" and action ~= nil and action.kind == "dodge" and free()
	if not rolling and not canAct() then
		return
	end
	-- (a second press at Speak throws the lantern, rings the bell)
	local second = speaks and (row.key == "tobin" or row.key == "ione") and t < (player:GetAttribute("EchoUntil") or 0)
	if not second and t < (player:GetAttribute("EchoReady") or 0) then
		Kit.sound("click", nil, 0.25, 0.6)
		return
	end
	State.combat("Echo", "cast", Controller.aimPoint())
	if row.key == "garrick" and not player:GetAttribute("InTrial") then
		stopBlock()
		local track = Anim.play(animator, "Bash", 0.1, 1, 0.7)
		begin("art", row.n.lasts + 0.2, row.n.lasts + 0.1, track)
	end
end

-- where you're casting: your lock-on target, else whatever's under the mouse
local function aimPoint(): Vector3
	local target = CameraRig.lockTarget
	local tr = target and (target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart)
	if tr then
		return tr.Position
	end
	local camera = workspace.CurrentCamera
	local m = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(m.X, m.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, camera }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 400, params)
	return if hit then hit.Position else ray.Origin + ray.Direction * 400
end

----- Down, gripping -----

-- your body went down (on) or a shrine raised it (off)
function Controller.downed(on: boolean)
	if on then
		endAction()
		stopBlock()
		buffered = nil
		CameraRig.lockTarget = nil
		if animator then
			Anim.stopAll(animator, 0.2)
		end
	elseif stanceTrack then
		stanceTrack:Play(0.3)
	end
end

-- your sword style's rite over a downed body (the server has set you beside it)
function Controller.grip(style: string)
	local rite = DemoConfig.GRIPS[style] or DemoConfig.GRIPS.blade
	stopBlock()
	local track = Anim.play(animator, rite.anim, 0.1)
	begin("grip", rite.time, rite.time, track)
	CameraRig.turnFreeze = true
	CameraRig.lockTarget = nil
end

----- What the server tells us happened to us -----
function Controller.hurt(amount: number)
	if action and action.kind == "dodge" then
		return
	end
	stopBlock()
	local heavy = amount >= 25
	local track = Anim.play(animator, if heavy then "Stagger" elseif rng:NextNumber() < 0.5 then "HitB" else "Hit", if heavy then 0.12 else 0.08, 1, if heavy then 1.6 else rng:NextNumber(0.92, 1.08))
	begin("hit", if heavy then TIMING.hurtHeavy else TIMING.hurtLight, if heavy then 0.75 else 0.32, track)
	comboIndex = 0
	if Hud.hurt then
		Hud.hurt(amount)
	end
	CameraRig.shake(if heavy then 0.55 else 0.35)
	CameraRig.punch(0.4 + math.clamp(amount / 50, 0, 1) * 0.3)
	local by = Controller.hurtBy -- (Fx.Hurt: the blade that struck you, heard as its own)
	if not (by and os.clock() - by[2] < 0.3 and (require(script.Parent.SwordSfx) :: any).play(by[1], "hit_flesh", root, if heavy then 1 else 0.85)) then
		Kit.sound("slice", root, 0.5, 0.9)
		Kit.sound("thud", root, 0.8, if heavy then 0.65 else 0.85)
		Kit.sound("weight", root, if heavy then 0.8 else 0.5, 0.45)
		if heavy then
			Kit.sound("bone", root, 0.3, 0.8)
		end
	end
end

function Controller.blocked(taken: number, breaks: boolean?)
	-- the strain on the guard is the server's (Posture); this is how the blow on it sounds and looks. A guard
	-- raised a moment too late was a parry that failed: the red sparks
	local late = now() - blockStarted < 0.45
	if blade then
		Kit.steel(blade.Position, 10, 30)
		if late or breaks then
			Kit.parryFx(blade.Position, true)
		end
	end
	if not (require(script.Parent.SwordSfx) :: any).play(character, "hit_block", root, 0.85) then -- (polish 12-08: your blade's own ring under the blow)
		if now() > brokenUntil - TIMING.guardBroken + 0.1 then -- (the blow that snapped it rang in guardBroken)
			Kit.sound("clash", root, 0.7, 0.9)
		end
		Kit.sound("guard", root, 0.45, 0.9)
	end
	CameraRig.shake(0.2)
	if breaks and Kit.guardBreak then
		Kit.guardBreak(if blade then blade.Position elseif root then root.Position else Vector3.zero)
	end
end

-- the guard snapped (the server set GuardBroken): staggered open
local function guardBroken()
	if now() < brokenUntil - TIMING.guardBroken + 0.2 then
		return -- (one snap heard twice: the attribute and the Broken event)
	end
	stopBlock()
	local track = Anim.play(animator, "Stagger", 0.12, 1, 1.4)
	brokenUntil = now() + TIMING.guardBroken
	begin("broken", TIMING.guardBroken, TIMING.guardBroken, track)
	;(require(script.Parent.SwordSfx) :: any).skill("guard_break", root, 0.95) -- (polish 2: was clangBig 9119072674 + SwordClash 4953120611)
	CameraRig.shake(0.45)
	if blade then
		Kit.parryFx(blade.Position, true)
	end
end

-- (Fx "Broken" on our own body: a guard snapped again while GuardBroken was still up changes no attribute)
function Controller.guardBroken()
	if alive() then
		guardBroken()
	end
end

-- another player turned your blow (Fx "Parried"): the server holds your blade TIMING.parried, so stagger for it
-- (`quiet`: a man turned it, and his Parry already rang the clash; only a breaker met by no one rings its own)
function Controller.deflected(hold: number?, quiet: boolean?)
	stopBlock()
	local track = Anim.play(animator, "Stagger", 0.12, 1, 1.6)
	begin("deflected", hold or TIMING.parried, hold or TIMING.parried, track)
	if quiet then
		return
	end
	Kit.sound("clash", root, 0.7, 1.1)
	if blade then
		Kit.parryFx(blade.Position, true)
	end
end

local PARRY_STOP = HITSTOP.parry -- (the beat the world holds on a turned blow)
function Controller.parried()
	stopBlock()
	Controller.SWORD.beat("parry") -- (Ember Breath's beat, Low Guard's lean)
	local w = weapon
	local track = Anim.play(animator, w.parryAnim, 0.03)
	local counter = if require(Demo.SwordSets).magic(player) then nil else w.counter -- (a magician's parry answers with nothing: SwordRules)
	if counter then
		-- turned, and answered: the counter is struck out of the parry by itself (the server allows it a moment)
		local total = counter.windup + counter.active + counter.recover + PARRY_STOP
		local id = begin("counter", total, total - counter.recover * 0.6, track)
		swingId += 1
		State.combat("Swing", "counter", 0, 0, swingId)
		task.delay(counter.windup + PARRY_STOP, strike, counter, id, false)
	else
		begin("parry", 0.45, 0.2, track)
	end
	local at = if blade then blade.Position elseif root then root.Position else Vector3.zero
	-- the turn of the blade: steel, sharp; the blade left ringing; the weight of what you stopped
	Kit.clashBurst(at)
	Kit.parryFx(at)
	if not (require(script.Parent.SwordSfx) :: any).play(character, "parry", root, 0.9) then -- (polish 12-08: each sword's own parry ring)
		Kit.sound("parry", root, 0.7)
		Kit.sound("clash", root, 0.8, 1.3)
		Kit.tail(Kit.sound("ring", root, 0.8, 1.05), 0.5, 0.7)
		Kit.sound("weight", root, 0.8, 0.42)
	end
	hitstop(track, PARRY_STOP)
	CameraRig.shake(0.3)
	CameraRig.punch(1)
end

----- Lock-on -----
local function toggleLock()
	if CameraRig.lockTarget then
		CameraRig.lockTarget = nil
		return
	end
	if not root then
		return
	end
	local camera = workspace.CurrentCamera
	local best, bestScore = nil, -math.huge
	for _, model in foes() do
		local er = targetable(model)
		if er then
			local offset = er.Position - camera.CFrame.Position
			local d = (er.Position - root.Position).Magnitude
			local facing = camera.CFrame.LookVector:Dot(offset.Unit)
			if d < 55 and facing > 0.55 then
				local score = facing * 2 - d / 55
				if score > bestScore then
					best, bestScore = model, score
				end
			end
		end
	end
	CameraRig.lockTarget = best
	if best then
		Kit.sound("click", nil, 0.3, 0.7)
	end
end

----- Input -----
-- Q, both paths (DemoDodge below). (SA feel: the Fight context's Roll.Pressed came a frame after the key, and its
-- Dodge Cmd a frame after that: the key's own press starts the roll in the frame it was pressed, as Space does)
Controller.KB.bindAction("DemoDodge", "Dodge", Enum.ContextActionPriority.High.Value + 10, function(_, inputState)
	if UserInputService:GetFocusedTextBox() then
		return Enum.ContextActionResult.Pass
	end
	if inputState == Enum.UserInputState.Begin and free() then
		-- in the air the thorn may take it (Rootdash, Petalstep: Thornwork); otherwise the roll
		if not (Controller.claimQ and Controller.claimQ()) then
			dodge()
		end
	end
	return Enum.ContextActionResult.Sink
end, Enum.KeyCode.ButtonB)

-- Space: a jump, a vault or a climb (in the air only a ledge grab; the default jump never fires)
local function jumpPress()
	-- (a Space pressed into the catch, out of a slide say, is the climb's: it doesn't let straight go)
	if action and action.kind == "climb" and now() - (GO.climbAt or 0) < 0.2 then
		return
	end
	if GO.letGo() then
		return
	end
	if swimming and humanoid then
		-- (a swimmer strokes up on Jump, and hauls out over a lip if there is one)
		if DemoConfig.SA then
			Controller.SIM.kick("jump", Vector3.zero) -- (SA: the jump is taken in the step, FightSim)
		else
		humanoid.Jump = true
		end
		traverse()
		return
	end
	local sliding = action and action.kind == "slide"
	if sliding and root and GO.climbFace(flat(root.CFrame.LookVector).Unit) then
		endAction() -- (a slide into a climbable face takes the hands to it, not a leap)
		sliding = false
	end
	-- (no jump out of a roll: it would carry the roll's speed through the air)
	if (action and action.kind == "dodge") or not ((canAct() or sliding) and humanoid) or now() - GO.landT < GO.LAND_LOCK then
		return
	end
	if not sliding and (traverse() or GO.climb() or humanoid.FloorMaterial == Enum.Material.Air) then
		return
	end
	local carry = SLIDE.speed
	if sliding then
		endAction() -- leap out of the slide with its speed
	end
	if DemoConfig.SA then
		if not sliding then -- (out of a slide the leap below carries the lift itself: one kick, not two)
			Controller.SIM.kick("jump", Vector3.zero) -- (SA movement port: a client's jump outside the step is rolled back)
		end
	else
	humanoid.Jump = true
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping) -- (pass 13i: Jump alone was lost when the control script wrote it back within the frame)
	end
	Controller.jumpAt = os.clock()
	if sliding and root and animator then
		-- (pass 20a: the slide's speed goes up with you, and the leap is its own)
		local v = root.AssemblyLinearVelocity
		if DemoConfig.SA then
			local lift = if humanoid.UseJumpPower then Controller.SIM.JUMP_POWER else math.sqrt(2 * workspace.Gravity * Controller.SIM.JUMP_HEIGHT) -- (the full lift: the jump gate may hold it at 0)
			Controller.SIM.kick("leap", Vector3.new(SLIDE.dir.X * carry * 1.05, math.max(v.Y, lift), SLIDE.dir.Z * carry * 1.05))
		else
		root.AssemblyLinearVelocity = Vector3.new(SLIDE.dir.X * carry * 1.05, v.Y, SLIDE.dir.Z * carry * 1.05)
		end
		smoothSpeed = carry
		Anim.play(animator, "SlideLeap", 0.05)
	end
	-- (the thorn in a plain jump: a briar kicks off the ground out of the sole; Thornwork sets the hook)
	if lean.sprint and Controller.hop and character and character:GetAttribute("Thorned") then
		Controller.hop()
	end
end
Controller.jumpPress = jumpPress
Controller.KB.bindAction("DemoJump", "Jump", Enum.ContextActionPriority.High.Value + 10, function(_, inputState)
	if UserInputService:GetFocusedTextBox() then
		return Enum.ContextActionResult.Pass
	end
	if inputState == Enum.UserInputState.Begin then
		jumpPress()
	end
	return Enum.ContextActionResult.Sink
end, Enum.KeyCode.ButtonA)
-- (keybinds final pass) Jump moved off Space: the PlayerModule's own jump (its Input Action, CharacterContext.JumpAction)
-- lets go of Space, so Space never jumps through Roblox's controller. Nothing sinks Space (a CAS sink marks the key
-- game-processed, and the slot handlers skip a processed key): a slot bound to Space casts, with no hop
do
	local function spaceJump()
		local ctx = player:FindFirstChild("InputContexts")
		local jump = ctx and ctx:FindFirstChild("JumpAction", true)
		local kb = jump and jump:FindFirstChild("KeyboardBinding") :: InputBinding?
		if kb then
			kb.KeyCode = if Controller.KB.binds.Jump == "Space" then Enum.KeyCode.Space else Enum.KeyCode.Unknown
		end
	end
	Controller.KB.changed.Event:Connect(spaceJump)
	task.delay(2, spaceJump) -- (the PlayerModule's contexts come up after this script)
	spaceJump()
end

-- what the thorn's module (Thornwork) needs of the body
Controller.canAct = canAct
Controller.free = free
Controller.begin = begin
Controller.stopBlock = stopBlock
Controller.push = push
Controller.worldRay = worldRay
Controller.aimPoint = aimPoint
Controller.traverse = traverse
Controller.body = function()
	return character, humanoid, root, animator
end


Controller.began = function(input, processed)
	if UserInputService:GetFocusedTextBox() then
		return
	end
	local key = input.KeyCode
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseButton1 or key == Enum.KeyCode.ButtonR1 then
		if not processed and free() then
			if sneaking and stabTarget then
				backstab()
			else
				light()
			end
		end
	elseif kind == Enum.UserInputType.MouseButton2 or key == Enum.KeyCode.ButtonL1 then
		-- (aimed at a Hook Point, RMB is the grapple: Thornwork)
		if not (Controller.claimRMB and Controller.claimRMB()) then
			blockWanted = true
			lean.drawGuard = sheathed -- (the blade put away: this press draws it, once)
		end
	elseif key == Enum.KeyCode.W then
		running = now() - lastForward < 0.3
		lastForward = now()
	elseif Controller.KB.is(key, "Heavy") or key == Enum.KeyCode.ButtonR2 then
		if sneaking and stabTarget and free() then
			backstab()
			return
		end
		heavyHeld = true
		if free() then
			heavyPress()
		end
	elseif Controller.KB.is(key, "Crouch") or key == Enum.KeyCode.ButtonL3 then
		-- (on a face or a truss it lets go; in the air the thorn may take it: Rooted Drop)
		if GO.letGo() or (Controller.claimCtrl and Controller.claimCtrl()) then
			return
		end
		-- Ctrl: out of a sprint, a slide; otherwise down into a crouch, or up out of one
		local fast = root ~= nil and flat(root.AssemblyLinearVelocity).Magnitude > P.walkSpeed * 1.15
		if action and action.kind == "slide" then
			SLIDE.out() -- (a tap in a slide ends it into the crouch)
		elseif fast and not sneaking then
			if free() then
				slide()
			end
		elseif sneaking then
			if now() - (lean.sneakAt or -math.huge) > 0.35 then -- (a tap hard on the crouch's heels doesn't flicker it)
				setSneak(false)
			end
		-- (not with Shift held: the step stands a sprinting body straight back up, a crouch flicker)
		elseif not lean.sprint and free() and action == nil and not blocking and not swimming and not bodyFlag("Carrying") and humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
			setSneak(true)
			if root then
				SLIDE.glide(root.AssemblyLinearVelocity, flat(root.AssemblyLinearVelocity).Magnitude) -- (pass 20a: the pace carries into it)
			end
		end
	elseif Controller.KB.is(key, "Flask") or key == Enum.KeyCode.ButtonX then
		drink()
	elseif Controller.KB.is(key, "Sheathe") or key == Enum.KeyCode.ButtonY then
		if free() then
			toggleSheathe()
		end
	elseif Controller.KB.is(key, "Art") or Controller.KB.is(key, "Echo") then
		-- (your Art, Art1, and your ancestor Echo on the Art 2 key)
		-- (with N held the number picks a sign on Folk's wheel instead; the wheel may already have shut by now)
		if free() and not processed and not Controller.KB.down("Signs") then
			if Controller.KB.is(key, "Art") then
				castArt(1)
			else
				Controller.echo()
			end
		end
	elseif Controller.KB.is(key, "LockOn") or key == Enum.KeyCode.ButtonR3 or kind == Enum.UserInputType.MouseButton3 then
		if free() then
			toggleLock()
		end
	end
end
-- (SA3) the keys the Fight InputContext carries on Server Authority: LMB, RMB and F come through its actions instead
Controller.FIGHT_INPUT = { [Enum.UserInputType.MouseButton1] = true, [Enum.UserInputType.MouseButton2] = true, [Controller.KB.key("Heavy")] = true }
Controller.KB.changed.Event:Connect(function()
	Controller.FIGHT_INPUT = { [Enum.UserInputType.MouseButton1] = true, [Enum.UserInputType.MouseButton2] = true, [Controller.KB.key("Heavy")] = true }
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if DemoConfig.SA and (Controller.FIGHT_INPUT[input.UserInputType] or Controller.FIGHT_INPUT[input.KeyCode]) then
		return
	end
	Controller.began(input, processed)
end)

Controller.ended = function(input)
	local key = input.KeyCode
	if input.UserInputType == Enum.UserInputType.MouseButton2 or key == Enum.KeyCode.ButtonL1 then
		blockWanted = false
		if Controller.releaseRMB then
			Controller.releaseRMB()
		end
	elseif Controller.KB.is(key, "Heavy") or key == Enum.KeyCode.ButtonR2 then
		heavyHeld = false
	elseif key == Enum.KeyCode.W then
		running = false
	end
end
UserInputService.InputEnded:Connect(function(input)
	if DemoConfig.SA and (Controller.FIGHT_INPUT[input.UserInputType] or Controller.FIGHT_INPUT[input.KeyCode]) then
		return
	end
	Controller.ended(input)
end)
-- (SA3) Controller reads the Fight actions: each press or release is handed to the same code the keys ran
if DemoConfig.SA then
	task.spawn(function()
		local ctx = player:WaitForChild("Fight") :: InputContext
		local function as(kind, key)
			return { UserInputType = kind, KeyCode = key }
		end
		local LMB = as(Enum.UserInputType.MouseButton1, Enum.KeyCode.Unknown)
		local RMB = as(Enum.UserInputType.MouseButton2, Enum.KeyCode.Unknown)
		local F = as(Enum.UserInputType.Keyboard, Controller.KB.key("Heavy"))
		Controller.KB.syncFight(ctx) -- (Heavy, Roll, Breath on their binds)
		Controller.KB.changed.Event:Connect(function()
			F.KeyCode = Controller.KB.key("Heavy")
		end)
		;(ctx:WaitForChild("Light") :: InputAction).Pressed:Connect(function()
			Controller.began(LMB, false)
		end)
		;(ctx:WaitForChild("Guard") :: InputAction).Pressed:Connect(function()
			Controller.began(RMB, false)
		end)
		;(ctx:WaitForChild("Guard") :: InputAction).Released:Connect(function()
			Controller.ended(RMB)
		end)
		;(ctx:WaitForChild("Heavy") :: InputAction).Pressed:Connect(function()
			Controller.began(F, false)
		end)
		;(ctx:WaitForChild("Heavy") :: InputAction).Released:Connect(function()
			Controller.ended(F)
		end)
	end)
end

----- Footsteps -----
-- Each walk, run and creep animation carries a Footstep marker where each foot lands (Value "L" or
-- "R", the exact time in its At; put there by the scratchpad's add_footsteps.lua). As the track playing
-- passes one, that foot meets the ground: the sound of what it met (the pack's takes for stone, grass,
-- wood, iron, snow, ice, cloth) and a little of it kicked up in its own colour. Read from the
-- KeyframeSequence, so a published track keeps its steps too.
local STEP_SET = {
	[Enum.Material.Grass] = "stepGrass", [Enum.Material.LeafyGrass] = "stepGrass", [Enum.Material.Ground] = "stepGrass",
	[Enum.Material.Mud] = "stepGrass", [Enum.Material.Sand] = "stepGrass",
	[Enum.Material.Wood] = "stepWood", [Enum.Material.WoodPlanks] = "stepWood",
	[Enum.Material.Metal] = "stepIron", [Enum.Material.DiamondPlate] = "stepIron", [Enum.Material.CorrodedMetal] = "stepIron", [Enum.Material.Foil] = "stepIron",
	[Enum.Material.Snow] = "stepSnow", [Enum.Material.Salt] = "stepSnow",
	[Enum.Material.Ice] = "stepIce", [Enum.Material.Glacier] = "stepIce", [Enum.Material.Glass] = "stepIce",
	[Enum.Material.Fabric] = "stepFabric", [Enum.Material.Carpet] = "stepFabric",
}
local stepTimes: { [string]: { { any } } } = {}
local function stepsOf(name: string): { { any } }
	local cached = stepTimes[name]
	if cached then
		return cached
	end
	local list = {}
	local seq = Demo:FindFirstChild("Animations") and Demo.Animations:FindFirstChild(name)
	if seq and seq:IsA("KeyframeSequence") then
		for _, kf in seq:GetKeyframes() do
			for _, m in kf:GetMarkers() do
				if m.Name == "Footstep" then
					table.insert(list, { m:GetAttribute("At") or kf.Time, m.Value })
				end
			end
		end
	elseif Demo:FindFirstChild("Footsteps") then -- (the clips stay on the server: DemoServer baked their footstep times)
		local ok, baked = pcall(game:GetService("HttpService").JSONDecode, game:GetService("HttpService"), (Demo.Footsteps :: StringValue).Value)
		list = if ok and type(baked) == "table" and baked[name] then baked[name] else list
	end
	stepTimes[name] = list
	return list
end
local function footstep(side: string, loud: number, pitch: number?, landing: boolean?)
	local leg = character and character:FindFirstChild(if side == "L" then "Left Leg" else "Right Leg") :: BasePart?
	if not leg then
		return
	end
	local at = (leg.CFrame * CFrame.new(0, -0.9, 0)).Position
	local hit = worldRay(at + Vector3.new(0, 1.2, 0), Vector3.new(0, -3.6, 0))
	if not hit then
		return
	end
	local mat = hit.Material
	local set = STEP_SET[mat] or "stepStone"
	local soft = mat == Enum.Material.Mud or mat == Enum.Material.Ground or mat == Enum.Material.Sand
	-- (where a walking loop covers this ground, it is the walk's sound; a landing still thumps)
	if landing or not Footfall.covers(mat) then
		Kit.sound(set, leg, loud, (pitch or 1) * (if soft then 0.85 else 1))
	end
	if loud > 0.1 then
		local color = Color3.fromRGB(150, 140, 125)
		if hit.Instance:IsA("BasePart") then
			color = hit.Instance.Color
		else
			pcall(function()
				color = workspace.Terrain:GetMaterialColor(mat)
			end)
		end
		if set == "stepSnow" then
			color = Color3.fromRGB(235, 238, 242)
		end
		Kit.puff(hit.Position + Vector3.new(0, 0.15, 0), color:Lerp(Color3.fromRGB(150, 140, 125), 0.35), if loud > 0.28 then 3 else 1, if loud > 0.28 then 0.45 else 0.3)
	end
end
local stepTrack: AnimationTrack? = nil
local climbScan = 0
local lastStepPos = 0

----- Every frame -----
RunService.RenderStepped:Connect(function(dt)
	if not humanoid or not root then
		return
	end
	local t = now()
	if action and t >= action.ends then
		endAction()
	end
	if action and action.kind == "slide" then
		slideStep(dt)
	end
	SLIDE.glideStep(dt)
	if not alive() or bodyFlag("Downed") then
		Footfall.silence()
		Hud.riposteTarget = nil
		setSneak(false)
		stabTarget = nil
		stabMark.Enabled = false
		return
	end
	-- the weapon stance is the base layer under everything; keep it lit
	if stanceTrack and not stanceTrack.IsPlaying then
		stanceTrack:Play(0.3)
	end

	-- an input pressed a moment early fires as soon as it can
	if buffered and t - buffered.t > BUFFER then
		buffered = nil
	end
	if buffered and canAct(buffered.kind == "dodge") then
		local kind = buffered.kind
		buffered = nil
		if kind == "light" then
			light()
		elseif kind == "heavy" then
			heavyPress()
		elseif kind == "dodge" then
			dodge()
		end
	end

	-- guard: held, and kept up at least a moment so a tap still reads
	if blockWanted and not blocking and canAct(true) and not sheathed then
		lean.drawGuard = false
		startBlock()
	elseif blockWanted and sheathed and lean.drawGuard and canAct() then
		Controller.drawThen() -- (and again if a blow knocks the draw aside: the flag goes down with the guard up)
	elseif blocking and (not free() or (not blockWanted and t - blockStarted > 0.25)) then
		stopBlock()
	end

	-- what the keys ask for, from the PlayerModule (MoveDirection is the coast's below once they're let go)
	local want: Vector3? = nil
	local m: Vector3? = if GO.controls then GO.controls:GetMoveVector() else nil
	if DemoConfig.SA then
		-- (SA feel) the keys themselves: SA has no PlayerModule, and the engine's move comes two frames after them
		m = GO.keyMove()
	end
	if m then
		local look = flat(workspace.CurrentCamera.CFrame.LookVector)
		if m.Magnitude < 0.1 then
			want = Vector3.zero
		elseif look.Magnitude > 0.01 then
			local d = flat(CFrame.lookAlong(Vector3.zero, look.Unit):VectorToWorldSpace(m))
			want = if d.Magnitude > 0.01 then d.Unit * math.min(1, m.Magnitude) else Vector3.zero
		end
	end
	local moving = if want then want.Magnitude > 0.1 else humanoid.MoveDirection.Magnitude > 0.1
	-- Two paces: a walk is how you go, and Shift is the run. With a foe near (or one held in your
	-- eye) the walk becomes a fighting pace without asking.
	-- (the wish to run, kept apart from what the hands are doing: a swing doesn't flip the gait; the speed table
	-- below slows the body for the action)
	if SLIDE.holdShift and not Controller.KB.down("Sprint") then
		SLIDE.holdShift = nil
	end
	local hurrying = moving and not blocking and free() and not SLIDE.holdShift and (running or Controller.KB.down("Sprint"))
	hurrySince = if hurrying then (hurrySince or t) else nil
	local fighting = CameraRig.lockTarget ~= nil or foeNear()
	local sprinting = hurrying and not bodyFlag("Hauling")
	lean.sprint = sprinting
	local jogging = false

	-- in water you swim: strokes when moving, treading when still; no blade work (settled before the pace below)
	local wet = humanoid:GetState() == Enum.HumanoidStateType.Swimming
	-- (at the surface of a thin pool the engine flips Swimming > GettingUp > Running > Freefall > Swimming as the
	-- root bobs: the swim holds 0.4s past its last Swimming frame, and starts only once Swimming has held 0.15s, so
	-- strokes and actions aren't restarted. A haul out over the lip is dry till it's landed: the splash at the lip
	-- doesn't end the haul and replay the stroke)
	if action and action.kind == "traverse" then
		lean.dryT = t + 0.5
	end
	lean.wetSince = if wet then (lean.wetSince or t) else nil
	if wet then
		lean.wetT = t
	end
	local inWater = if t < (lean.dryT or 0) then false
		elseif swimming then t - (lean.wetT or -math.huge) < 0.4
		else wet and t - lean.wetSince >= 0.15
	if inWater ~= swimming then
		swimming = inWater
		-- (GettingUp stays on: the engine leaves Swimming for land only through it; the grace above covers the flaps)
		if swimming then
			stopBlock()
			endAction()
			Kit.sound("drips", root, 0.5, 1.2)
		end
	end
	-- a sprint into a wall climbs it (or vaults it), as Space would; from the shins, so low walls are seen
	-- (a swimmer stroking into a wall hauls out of the water the same way; a face too tall for that is climbed if it's
	-- climbable, and a leap into one catches on it)
	local airborne = not swimming and humanoid.FloorMaterial == Enum.Material.Air
	if (sprinting or (swimming and moving) or (airborne and moving)) and action == nil and t > climbScan then
		climbScan = t + 0.15
		local look = flat(root.CFrame.LookVector).Unit
		if humanoid.MoveDirection:Dot(look) > 0.7 then
			if airborne then
				GO.climb()
			elseif worldRay(root.Position - Vector3.new(0, 1.6, 0), look * 2.4) and not traverse() then
				GO.climb()
			end
		end
	end
	-- the engine's ladder-climb is for a truss only: elsewhere a lunge or a walk into a thin prop hangs the body on it
	if t >= (lean.ladderScan or 0) then
		lean.ladderScan = t + 0.2
		local ladder = false
		if action == nil then
			for _, part in workspace:GetPartBoundsInRadius(root.Position, 4) do
				if part:IsA("TrussPart") then
					ladder = true
					break
				end
			end
		end
		if ladder and lean.ladderHold then
			ladder = humanoid.FloorMaterial ~= Enum.Material.Air and humanoid.MoveDirection.Magnitude > 0.1
			lean.ladderHold = not ladder or nil
		elseif action == nil then
			lean.ladderHold = nil -- (walked clear of it)
		end
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, ladder)
	end
	-- anything loud stands you up out of a crouch
	if sneaking and (sprinting or blocking or swimming or bodyFlag("Carrying") or not State.inControl or humanoid:GetState() == Enum.HumanoidStateType.Jumping or (action ~= nil and not QUIET[action.kind])) then
		setSneak(false)
	end
	local pace = if sheathed then P.unarmedSpeed else weapon.speedScale
	local speed = P.walkSpeed * pace
	if not free() then
		speed = if State.isOpen("Book") then 0 elseif State.screenOpen() and alive() then P.walkSpeed * 0.5 else 0 -- (reading the 3D book: still)
	elseif action then
		local kind = action.kind
		speed = if kind == "dodge" or kind == "slide" or kind == "traverse" or kind == "climb" or kind == "grip" or kind == "grapple" then 0
			elseif kind == "draw" or kind == "sheathe" then P.walkSpeed * 0.8
			elseif kind == "drink" then 6
			elseif kind == "hit" or kind == "broken" then 2
			else 3
	elseif swimming then
		speed = P.swimSpeed
	elseif blocking then
		speed = 8
	elseif sprinting then
		speed = P.sprintSpeed * (if sheathed then P.unarmedSpeed else 1)
		-- (no sprint backwards: a backpedal is a walk, or facing a foe while backing off outruns every blade)
		if want and want.Magnitude > 0.1 and want.Unit:Dot(flat(root.CFrame.LookVector).Unit) < -0.3 then
			speed = P.walkSpeed * pace
		end
	end
	if sneaking then
		speed = math.min(speed, P.sneakSpeed or SNEAK_SPEED)
	end
	-- (a walk is how you go; a jog is asked for, and a fight asks for you: eased over about half a second)
	lean.walk += ((if fighting then 1 else 0.46) - lean.walk) * math.min(1, dt * 2)
	if moving and free() and action == nil and not blocking and not swimming and not sprinting and not jogging then
		speed *= lean.walk
	end
	-- momentum: a build to speed and a committed settle, never a snap; only where a LinearVelocity owns the
	-- motion is the walk zeroed outright
	local owned = action and (action.kind == "dodge" or action.kind == "slide" or action.kind == "traverse" or action.kind == "climb" or action.kind == "grapple")
	if owned then
		smoothSpeed = 0
	else
		-- (in the air the pace is what the body carries, so a dash or a leap lands into a settle, not a snap)
		if lean.ground == false then
			smoothSpeed = math.max(smoothSpeed, math.min(flat(root.AssemblyLinearVelocity).Magnitude, P.sprintSpeed * 1.2))
		end
		local goal = if moving then speed else 0
		-- (let go of the keys, the body carries on and settles over about half a second: the coast below steers it)
		smoothSpeed += (goal - smoothSpeed) * math.min(1, dt * (if sneaking then 5 elseif goal > smoothSpeed then 8 elseif moving then 6 else 3))
	end
	if DemoConfig.SA then
		-- (SA7) the server owns the body, so the pace goes to the step as the Fight context's Speed action and is set in
		-- the simulation on both sides (a WalkSpeed set here was ignored by the server and mispredicted every frame)
		local k = Lineage.slow(character) * (player:GetAttribute("DevSpeed") or 1)
		-- (the keys ask before the engine's move arrives: the step moves the body their way meanwhile; want is from the keys)
		Controller.saSpeed(humanoid, smoothSpeed * k)
	else
	humanoid.WalkSpeed = smoothSpeed * Lineage.slow(character) * (player:GetAttribute("DevSpeed") or 1) -- (pass 15b: the dev panel's speed)
	end

	-- legs and arms in motion: the blade carried your style's way (or the weapon's), or a free
	-- run with the blade put away; faster strides as you speed up
	-- settled ground: the floor, or one just under the feet while not rising or falling; a flip only counts once
	-- it has held 0.08s (step edges and a crouch flicker FloorMaterial, and each flicker restarted the gait)
	local vy = root.AssemblyLinearVelocity.Y
	local floorNow = humanoid.FloorMaterial ~= Enum.Material.Air or (math.abs(vy) < 2 and worldRay(root.Position, Vector3.new(0, -3.4, 0)) ~= nil)
	if not floorNow then
		lean.fallVy = math.min(lean.fallVy or 0, vy)
	end
	if floorNow ~= lean.ground then
		lean.groundSince = lean.groundSince or t
		-- (rising off the floor is a take-off, never a flicker: it counts at once, or the gait restarts mid-air)
		if t - lean.groundSince >= 0.08 or lean.ground == nil or (not floorNow and vy > 4) then
			lean.ground = floorNow
			lean.groundSince = nil
		end
	else
		lean.groundSince = nil
	end
	-- (a jump leaves the ground at once: the hysteresis is for flickers, not for take-off)
	-- (FloorMaterial lags a jump by a frame or two: without the jumpAt grace the run loop restarts in the air)
	local grounded = lean.ground and humanoid:GetState() ~= Enum.HumanoidStateType.Jumping and os.clock() - Controller.jumpAt > 0.25
	-- the coast (applied by the DemoCoast step, after the PlayerModule's Move): let go of the keys and the body runs
	-- on, settling as smoothSpeed does; in water the stroke stays level (the camera's pitch doesn't dive you)
	if want and moving then
		lean.heading = want.Unit
	end
	-- (none on SA: nothing moves the body by it there, and it only kept the gait playing on a body standing still)
	GO.coast = if not want or DemoConfig.SA then nil
		elseif swimming then (if moving then want else nil)
		elseif not moving and grounded and action == nil and free() and smoothSpeed > 1 then lean.heading
		else nil
	-- a swimmer under the surface rises to it (the engine's float was a slow crawl up a wall)
	if swimming then
		local surface = workspace:Raycast(root.Position + Vector3.new(0, 10, 0), Vector3.new(0, -10, 0), GO.water)
		if surface and surface.Material == Enum.Material.Water and surface.Position.Y - root.Position.Y > 1.6 and vy < 8 then
			if DemoConfig.SA then
				Controller.SIM.kick("swim", Vector3.new(root.AssemblyLinearVelocity.X, 8, root.AssemblyLinearVelocity.Z))
			else
			root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 8, root.AssemblyLinearVelocity.Z)
			end
		end
	end
	local _, armedRun = carriage()
	local runName = if sheathed or bodyFlag("Carrying") or bodyFlag("Hauling") then "RunFree" else armedRun
	-- under a sprint's pace you walk, with a walk's own stride (PLAYER.gait = "old" keeps the run's
	-- at every pace, as it was); crouched, you creep, or hold the crouch when still
	local gaitName = if sprinting or DemoConfig.PLAYER.gait == "old" then runName else (string.gsub(runName, "^Run", "Walk"))
	if DemoConfig.PLAYER.gait == "bruiser" then
		-- one carriage for every style: heavy and low, the blade trailing
		local hands = if runName == "RunFree" then "Free" elseif runName == "RunG" or runName == "RunS" then string.sub(runName, 4) else ""
		gaitName = (if sprinting or jogging then "BruiserRun" else "BruiserWalk") .. hands
	end
	-- (pressing into a wall is standing, not a treadmill: the gait follows the body's real speed once it's held a moment)
	local stuck = moving and grounded and (lean.going or 0) < 1.2
	lean.stuckT = if stuck then (lean.stuckT or t) else nil
	local held = lean.stuckT ~= nil and t - lean.stuckT > 0.25
	-- (and pressed to a face you just let go of, while the hands can't take it back, it's standing at once)
		or (moving and grounded and t < GO.climbRest and humanoid.MoveDirection.Magnitude > 0.1 and GO.climbFace(flat(humanoid.MoveDirection).Unit) ~= nil)
	-- (on a truss the ladder has the legs: the gait goes at once, not after the ground flag's hysteresis)
	local laddering = humanoid:GetState() == Enum.HumanoidStateType.Climbing
	-- (an action that owns the body (slide, roll, climb, swing) plays its own legs: the gait fades under it)
	local wantMove = if owned or laddering or not grounded or swimming or not free() then nil elseif sneaking then (if moving and not held then "Sneak" else "SneakIdle") elseif (moving and not held) or GO.coast then gaitName else nil
	if wantMove ~= moveName then
		local old = moveTrack
		moveTrack = if wantMove then Anim.play(animator, wantMove, 0.2) else nil
		-- (a gait swap keeps the stride's phase: the new loop picks up where the feet are)
		if old and moveTrack and old ~= moveTrack and old.Length > 0 and moveTrack.Length > 0 then
			moveTrack.TimePosition = old.TimePosition / old.Length * moveTrack.Length
		end
		if old and old ~= moveTrack then
			old:Stop(if laddering then 0.06 else 0.2)
		end
		moveName = wantMove
	end
	-- the stride's rate from a smoothed speed (raw physics speed jitters the anim)
	lean.going = (lean.going or 0) + (flat(root.AssemblyLinearVelocity).Magnitude - (lean.going or 0)) * math.min(1, dt * 8)
	if moveTrack then
		local going = lean.going
		local stride = going / P.walkSpeed
		-- (measured on the clips: a planted foot slides back 3.0 studs per second of clip in the Sneak, 6.5 in the
		-- remastered Bruiser walks (emb_assets/anims/remaster; v3 was 3.2), 14.2 in the remastered runs while the
		-- foot is down (v3 11.5). The run is capped just over a full sprint (~21 studs/s), never a scurry)
		if moveName == "Sneak" then
			stride = going / 3.0
		elseif string.sub(moveName, 1, 11) == "BruiserWalk" or string.sub(moveName, 1, 10) == "BruiserRun" then
			stride = if string.sub(moveName, 1, 10) == "BruiserRun" then math.min(going / 14.2, 1.5) else going / 6.5
		end
		-- (backpedalling plays the gait backwards rather than moonwalking forwards)
		local back = humanoid.MoveDirection:Dot(root.CFrame.LookVector) < -0.5
		moveTrack:AdjustSpeed(if moveName == "SneakIdle" then 1 else math.clamp(stride, 0.35, 2.4) * (if back then -1 else 1))
	end
	-- (the stroke outlasts a let-go key by a beat: W feathered doesn't flip stroke and tread every frame)
	if swimming and moving then
		lean.strokeT = t
	end
	local wantSwim = if not swimming then nil elseif t - (lean.strokeT or -math.huge) < 0.3 then "Swim" else "SwimIdle"
	if wantSwim ~= swimAnim then
		if swimAnim then
			Anim.stop(animator, swimAnim, 0.3)
		end
		-- (one already going is left where it is: Anim.play only re-weighs a running loop, never restarts it)
		if wantSwim then
			Anim.play(animator, wantSwim, 0.3)
		end
		swimAnim = wantSwim
	end

	-- the feet find the ground: the body settles onto the lower foot and the other leg lifts onto
	-- the step; a foot over nothing leaves you teetering at the edge
	local planting = action == nil and not swimming and humanoid.FloorMaterial ~= Enum.Material.Air and smoothSpeed < 15
	local base = root.Position.Y - 3
	local heights = {}
	local drop = 0
	local teeter = false
	for leg in hips do
		local part = character and character:FindFirstChild(leg) :: BasePart?
		if planting and part then
			local hit = worldRay((part.CFrame * CFrame.new(0, -0.8, 0)).Position + Vector3.new(0, 1.6, 0), Vector3.new(0, -3.8, 0))
			heights[leg] = if hit then hit.Position.Y - base else nil
			if hit then
				drop = math.min(drop, math.max(heights[leg], -0.9))
			else
				teeter = true
			end
		end
	end
	pelvis += ((if planting then drop else 0) - pelvis) * math.min(1, dt * 10)
	-- (out of your control, a cinematic has the hips and the root joint)
	if State.inControl then
		for leg, hip in hips do
			local raise = if heights[leg] then math.clamp(heights[leg] - pelvis, 0, 1.5) else 0
			hip.lift += (math.acos(1 - raise / 2) - hip.lift) * math.min(1, dt * 12)
			hip.motor.C0 = hip.c0 * (HIP_ROT[leg]:Inverse() * CFrame.Angles(hip.lift, 0, 0) * HIP_ROT[leg])
		end
	end

	-- the body leans into its motion: forward when running, into turns and strafes
	if rootJoint and State.inControl then
		local localVel = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity)
		local look = root.CFrame.LookVector
		local yaw = math.atan2(-look.X, -look.Z)
		local turn = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
		lastYaw = yaw
		-- (low-passed: raw turn/dt jitters with frame time)
		lean.turn += ((if dt > 0 then turn / dt else 0) - lean.turn) * math.min(1, dt * 10)
		local turnRate = lean.turn
		local forward = math.clamp(-localVel.Z / P.sprintSpeed, -1, 1)
		local side = math.clamp(localVel.X / P.sprintSpeed, -1, 1)
		local swinging = t < flavor.untilT
		local goalPitch = forward * math.rad(if sprinting then 9 else 4) + (if swinging then flavor.lean else 0) - (if teeter and not moving then math.rad(9) else 0)
		local goalRoll = math.clamp(-side * math.rad(5) - turnRate * 0.025, -0.16, 0.16)
		local goalYaw = if swinging then flavor.yaw else 0
		local k = math.min(1, dt * 9)
		lean.pitch += (goalPitch - lean.pitch) * k
		lean.roll += (goalRoll - lean.roll) * k
		lean.yaw += (goalYaw - lean.yaw) * math.min(1, dt * 12)
		if spin then
			local p = (t - spin.start) / spin.length
			if p >= 1 then
				spin = nil
				lean.yaw = goalYaw
			elseif p > 0 then
				lean.yaw = -math.pi * 2 * (1 - (1 - p) ^ 2)
			end
		end
		rootJoint.C0 = CFrame.new(0, pelvis, 0) * rootC0 * (ROOT_ROT:Inverse() * CFrame.Angles(-lean.pitch, lean.yaw, lean.roll) * ROOT_ROT)
	end

	-- footsteps, where the animation puts each foot down
	local times = if moveTrack and moveName then stepsOf(moveName) else {}
	if moveTrack ~= stepTrack then
		stepTrack = moveTrack
		lastStepPos = if moveTrack then moveTrack.TimePosition else 0
	end
	if moveTrack and #times > 0 then
		local tp = moveTrack.TimePosition
		if grounded and not swimming and (moving or sneaking) then
			local loud = if sprinting then 0.34 elseif sneaking then 0.07 else 0.2
			-- (played backwards the window runs the other way)
			local from, to = lastStepPos, tp
			if moveTrack.Speed < 0 then
				from, to = tp, lastStepPos
			end
			for _, s in times do
				local t = s[1]
				local passed = if to >= from then (t > from and t <= to) else (t > from or t <= to)
				if passed then
					footstep(s[2], loud, rng:NextNumber(0.92, 1.08))
				end
			end
		end
		lastStepPos = tp
	elseif moving and not sneaking and humanoid.FloorMaterial ~= Enum.Material.Air then
		-- (a gait with no steps in it: the old pace)
		stepDistance += flat(root.AssemblyLinearVelocity).Magnitude * dt
		if stepDistance > (if sprinting then 4.6 else 3.4) then
			stepDistance = 0
			footstep(if rng:NextNumber() < 0.5 then "L" else "R", if sprinting then 0.32 else 0.2, rng:NextNumber(0.9, 1.1))
		end
	end

	-- the walking loop for the ground underfoot, at the pace the feet go
	do
		local speedNow = flat(root.AssemblyLinearVelocity).Magnitude
		local walkingNow = grounded and not swimming and moving and speedNow > 2 and not root.Anchored and humanoid.FloorMaterial ~= Enum.Material.Air
		local ground: Enum.Material? = nil
		if walkingNow then
			ground = humanoid.FloorMaterial
			-- (terrain and parts both report here; a mesh floor reads as its part's material)
		end
		local loudNow = if sneaking then 0.35 elseif sprinting then 1.25 else 1
		Footfall.update(dt, ground, speedNow, loudNow)
	end

	Hud.riposteTarget = if free() and not sheathed and weapon.riposte then riposteTarget() else nil
	-- crouched behind someone who hasn't turned on you: the blade in the back is offered
	if sneaking and not sheathed and free() and action == nil then
		if t - stabScan > 0.1 then
			stabScan = t
			stabTarget = findStab()
		end
	else
		stabTarget = nil
	end
	stabMark.Adornee = stabTarget
	stabMark.Enabled = stabTarget ~= nil
	local target = CameraRig.lockTarget
	if target then
		local er = targetable(target)
		if not er or (er.Position - root.Position).Magnitude > 70 then
			CameraRig.lockTarget = nil
		end
	end
end)

-- the coast and the level swim, written after the PlayerModule's own Move each frame
RunService:BindToRenderStep("DemoCoast", Enum.RenderPriority.Input.Value + 1, function()
	if DemoConfig.SA then
		-- (SA feel) the engine's controls move the body from the MoveAction, read inside the step, and its key bindings
		-- reach it a frame or two late; a Move made out of the step is not the server's. So the keys are fired into that
		-- action here, each frame. (No coast: measured, the old path's coast Move is overwritten and it stops dead too)
		local ctx = player:FindFirstChild("InputContexts")
		local char = ctx and ctx:FindFirstChild("CharacterContext")
		local act = char and char:FindFirstChild("MoveAction") :: InputAction?
		if act then
			local k = GO.keyMove()
			local m = Vector2.new(k.X, -k.Z)
			act:Fire(if m.Magnitude > 1 then m.Unit else m)
		end
	elseif GO.coast and humanoid then
		humanoid:Move(GO.coast)
	end
end)
task.spawn(function()
	local ok, module = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 20))
	end)
	if ok and module then
		GO.controls = module:GetControls()
	end
end)

----- A new body -----
-- the weapon in your hands: its moves, its stance, and a trail along its edge (again whenever
-- the server hands you another)
local function takeWeapon()
	if not character or not animator then
		return
	end
	weapon = DemoConfig.weaponOf(character, player)
	local held = character:WaitForChild("Weapon", 5)
	blade = held and held:WaitForChild("Blade", 3) :: BasePart?
	trail = nil
	if blade then
		trail = Instance.new("Trail")
		trail.Attachment0 = blade:FindFirstChild("TrailTop")
		trail.Attachment1 = blade:FindFirstChild("TrailBottom")
		trail.Lifetime = 0.16
		trail.MinLength = 0.05
		trail.LightEmission = 0.7
		trail.FaceCamera = false
		local style = DemoConfig.STYLES[DemoConfig.styleOf(character)]
		trail.Color = ColorSequence.new(weapon.aura or (style and style.edge) or C.SOUL, C.BONE)
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		trail.Enabled = false
		trail.Parent = blade
		local t, c = trail, character
		pcall(function() require(script.Parent.SwordFx).style(t, c) end) -- (per-sword trail + Star tier look)
	end
	applyStance()
end

function Controller.bind(newCharacter: Model)
	character = newCharacter
	humanoid = newCharacter:WaitForChild("Humanoid") :: Humanoid
	GO.coast, GO.push, GO.landT = nil, nil, -math.huge
	GO.water = RaycastParams.new()
	GO.water.FilterType = Enum.RaycastFilterType.Exclude
	GO.water.FilterDescendantsInstances = { newCharacter }
	GO.water.IgnoreWater = false
	-- (a body held still through its arrival counts itself fallen, and takes seconds to rise: nothing here
	-- falls down on purpose, so that state is off, and a body already in it stands at once)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	if humanoid:GetState() == Enum.HumanoidStateType.FallingDown then
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	root = newCharacter:WaitForChild("HumanoidRootPart") :: BasePart
	animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
	action = nil
	blocking = false
	buffered = nil
	comboIndex = 0
	CameraRig.lockTarget = nil
	CameraRig.faceOverride = nil
	CameraRig.turnFreeze = false
	sneaking = false
	stabTarget = nil
	CameraRig.crouch = 0
	task.spawn(Footfall.bind, newCharacter)
	moveAttachment = Instance.new("Attachment")
	moveAttachment.Name = "DemoMove"
	moveAttachment.Parent = root
	rootJoint = root:FindFirstChild("RootJoint") :: Motor6D?
	local torso = newCharacter:FindFirstChild("Torso")
	hips = {}
	for leg, hipName in { ["Right Leg"] = "Right Hip", ["Left Leg"] = "Left Hip" } do
		local motor = torso and torso:FindFirstChild(hipName) :: Motor6D?
		if motor then
			hips[leg] = { motor = motor, c0 = motor.C0, lift = 0 }
		end
	end
	pelvis = 0
	swimming = false
	swimAnim = nil
	rootC0 = if rootJoint then rootJoint.C0 else CFrame.identity
	lean = { pitch = 0, roll = 0, yaw = 0, walk = 0.46, turn = 0 }
	smoothSpeed = 0
	humanoid.StateChanged:Connect(function(old, new)
		if new == Enum.HumanoidStateType.Freefall then
			lean.fallAt = now()
			lean.fallVy = 0
		elseif new == Enum.HumanoidStateType.Landed and old == Enum.HumanoidStateType.Freefall and root then
			-- (a curb or a step down is not a landing: only a real fall thumps, as hard as it hit)
			local impact = -math.min(lean.fallVy or 0, root.AssemblyLinearVelocity.Y)
			if now() - (lean.fallAt or now()) > 0.35 or impact > 25 then
				GO.landT = now()
				footstep("L", 0.42, 0.85, true)
				footstep("R", 0.36, 0.8, true)
				Kit.puff(root.Position - Vector3.new(0, 2.8, 0), Color3.fromRGB(90, 80, 74), 5, 0.6)
				CameraRig.shake(math.clamp(impact / 60, 0.05, 0.3))
			end
		end
	end)
	stanceTrack = nil
	moveTrack = nil
	moveName = nil
	sheathed = newCharacter:GetAttribute("Sheathed") == true
	takeWeapon() -- (its applyStance warms this body's anims)
	-- (the server can put the blade away too)
	newCharacter:GetAttributeChangedSignal("Sheathed"):Connect(function()
		local now = newCharacter:GetAttribute("Sheathed") == true
		if now ~= sheathed and newCharacter == character then
			sheathed = now
			applyStance()
		end
	end)
	-- the server snaps your guard (Posture is its truth): the stagger
	newCharacter:GetAttributeChangedSignal("GuardBroken"):Connect(function()
		if newCharacter == character and newCharacter:GetAttribute("GuardBroken") == true and alive() then
			guardBroken()
		end
	end)
	newCharacter:GetAttributeChangedSignal("Weapon"):Connect(function()
		-- the server swaps the blade a beat after the attribute lands
		task.delay(0.25, takeWeapon)
	end)
	-- another sword style chosen: its stance and its edge at once
	newCharacter:GetAttributeChangedSignal("Style"):Connect(function()
		if newCharacter == character then
			if trail then
				trail.Color = ColorSequence.new(weapon.aura or style().edge, C.BONE)
			end
			applyStance()
		end
	end)
	humanoid.Died:Connect(function()
		endAction()
		blocking = false
		CameraRig.lockTarget = nil
	end)
end

-- (pass 18) the dev panel's showcase presses the keys through these: the same paths a hand on the keys takes
Controller.press = {
	-- (pass 20a) a slide out of a run: the body brought to a run's speed the way it faces, then down onto the hip; and
	-- with `leap`, Space out of it a breath later
	slide = function(leap: boolean?)
		if not root then
			return
		end
		local dir = flat(root.CFrame.LookVector).Unit
		push(dir, P.sprintSpeed * 0.3, 0.3, "run")
		task.wait(0.25)
		slide()
		if leap then
			task.wait(0.45)
			jumpPress()
		end
	end,
	crouch = function()
		setSneak(not sneaking)
	end,
	light = light,
	guard = function(on: boolean)
		blockWanted = on -- (pass 24a: the showcase's RMB, held or let go)
	end,
	heavy = heavyPress,
	dodge = dodge,
	jump = function()
		jumpPress()
	end,
	rest = function()
		nextDodge = 0
	end,
}

return Controller