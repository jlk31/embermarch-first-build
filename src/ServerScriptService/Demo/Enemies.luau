--!nonstrict
-- Enemies (server)
-- The bodies of everything that fights, and how blows land on them: risen skeletons that lie as
-- bone piles until you come close, training dummies (one only takes hits, the parry post swings
-- back), the bosses (a duelist held to its ground by a leash, faster at half health), soldiers, and the
-- friendly folk (allies, a squad that walks with you). How they think is AI's; only the dummies
-- and the bosses keep their own simple brains here.
-- Spawn points: the TestingGrounds pads and the dev panel, and (if there is one) parts in
-- workspace.DemoMarkers with a Kind attribute (Skeleton, Dummy, Champion).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo.DemoConfig)
local clock = DemoConfig.clock -- (SA 2.1: time() on SA, os.clock on the old path)
local Outfit = require(Demo.Outfit)
local Anim = require(Demo.Anim)
local Thorn = require(Demo.Thorn)
local AI = require(script.Parent.AI)
local Wreck = require(script.Parent.Wreck)
local Missiles = require(script.Parent.Missiles)

local Enemies = {}
Enemies.combat = nil -- wired by DemoServer
Enemies.fx = nil :: RemoteEvent?
-- a spell cast by a foe (p5_spec 7.0): (model, id, player, origin: CFrame?, windup, still: () -> boolean). Set by the
-- server Weave's init; nil until then (a plan's cast entry is skipped)
Enemies.npcCast = nil :: any

local runtime = workspace:FindFirstChild("DemoRuntime") or Instance.new("Folder")
runtime.Name = "DemoRuntime"
runtime.Parent = workspace
local markers = workspace:FindFirstChild("DemoMarkers") -- (optional: no world, no markers)
local assets = Demo:WaitForChild("Assets")

local list = {}
local byModel: { [Model]: any } = {}

local function fireAll(...)
	if Enemies.fx then
		Enemies.fx:FireAllClients(...)
	end
end
Wreck.fire = fireAll

----- Looking around -----
local function fighter(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 and character:GetAttribute("Spawn") ~= "Cinematic" and not character:GetAttribute("Downed") and not player:GetAttribute("DevAway") then
		return root, humanoid
	end
	return nil, nil
end

-- a body fresh from death is nobody's mark until its RespawnGrace (an os.clock deadline DemoServer sets) runs out
local function graced(root: BasePart): boolean
	return clock() < (root.Parent:GetAttribute("RespawnGrace") or 0)
end

local function nearest(pos: Vector3, range: number): (Player?, BasePart?, number)
	local best, bestRoot, bestDist = nil, nil, range
	for _, player in Players:GetPlayers() do
		local root = fighter(player)
		if root and not graced(root) then
			local d = (root.Position - pos).Magnitude
			if d < bestDist then
				best, bestRoot, bestDist = player, root, d
			end
		end
	end
	return best, bestRoot, bestDist
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function ground(pos: Vector3): Vector3
	local ignore = { runtime, markers }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -60, 0), groundParams)
	return if hit then hit.Position else pos
end

----- Bodies -----
-- (built once and cloned: building a rig from a description is the dearest part of a spawn)
local rigTemplate: Model? = nil
local function makeRig(name: string): Model
	if not rigTemplate then
		local model = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R6)
		local animate = model:FindFirstChild("Animate")
		if animate then
			animate:Destroy()
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.BreakJointsOnDeath = false
		humanoid.RequiresNeck = false
		if not humanoid:FindFirstChildOfClass("Animator") then
			Instance.new("Animator").Parent = humanoid
		end
		rigTemplate = model
	end
	local model = (rigTemplate :: Model):Clone()
	model.Name = name
	return model
end

local function skeletonize(model: Model)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = 1
			for _, decal in part:GetChildren() do
				if decal:IsA("Decal") then
					decal:Destroy()
				end
			end
		end
	end
	local bones = Outfit.folder(model, "Bones")
	for _, bone in assets.Skeleton:GetChildren() do
		Outfit.attach(model, "Skeleton", bone.Name, bones)
	end
end

-- every visible piece of an enemy: bones, armour, weapon
local function visibles(model: Model): { BasePart }
	local out = {}
	for _, folderName in { "Bones", "Armour", "Weapon" } do
		local f = model:FindFirstChild(folderName)
		if f then
			for _, part in f:GetChildren() do
				if part:IsA("BasePart") then
					table.insert(out, part)
				end
			end
		end
	end
	return out
end

local function setVisible(model: Model, visible: boolean)
	for _, part in visibles(model) do
		part.Transparency = if visible then 0 else 1
	end
end

----- Turning and lunging -----
local function face(e, pos: Vector3)
	local p = e.root.Position
	local flat = Vector3.new(pos.X, p.Y, pos.Z)
	if (flat - p).Magnitude > 0.2 then
		e.align.CFrame = CFrame.lookAt(p, flat)
	end
	e.align.Enabled = true
	e.humanoid.AutoRotate = false
end

local function release(e)
	if not e.align then
		return -- (a training dummy has no turning gear)
	end
	e.align.Enabled = false
	e.humanoid.AutoRotate = true
end

local function push(e, distance: number, duration: number, dir: Vector3?)
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = e.att
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lv.LineDirection = (dir or e.root.CFrame.LookVector) * Vector3.new(1, 0, 1)
	lv.LineVelocity = distance / duration
	lv.MaxForce = 60000
	lv.Parent = e.root
	task.delay(duration, function()
		lv:Destroy()
	end)
end

----- Posture, flinches, breaks -----
local function setPosture(e, value: number)
	e.posture = math.clamp(value, 0, e.def.posture or 0)
	e.model:SetAttribute("Posture", e.posture)
end

local function flinch(e, time: number)
	e.epoch += 1
	e.busy = true
	e.stunned = clock() + time
	if e.humanoid then
		release(e)
		Anim.stopAll(e.animator, 0.1, { Walk = true, [e.strideName or "Walk"] = true })
		Anim.play(e.animator, if math.random() < 0.5 then "HitB" else "Hit", 0.08, 1, 0.9 + math.random() * 0.2)
	end
	local my = e.epoch
	task.delay(time, function()
		if e.epoch == my then
			e.busy = false
		end
	end)
end

local function breakPosture(e)
	e.epoch += 1
	e.busy = true
	setPosture(e, e.def.posture)
	e.model:SetAttribute("Broken", true)
	if e.humanoid then
		release(e)
		Anim.stopAll(e.animator, 0.12, { Walk = true, [e.strideName or "Walk"] = true })
		Anim.play(e.animator, "Stagger", 0.12)
	end
	fireAll("Broken", e.model)
	local my = e.epoch
	task.delay(2.4, function()
		if e.epoch == my and e.state ~= "Dead" then
			e.model:SetAttribute("Broken", nil)
			setPosture(e, 0)
			e.busy = false
		end
	end)
end

local GUARDIAN_HOLD = 3 -- s a parry keeps a Wall's guardian's strain from easing, so parries alone can break it
local function parried(e)
	if e.trial and e.trial.steady then
		e.strainHold = clock() + GUARDIAN_HOLD
	end
	if e.def.boss or e.def.steady then
		setPosture(e, e.posture + e.def.posture * 0.3)
		if e.posture >= e.def.posture then
			breakPosture(e)
		else
			flinch(e, 0.75)
		end
	else
		-- (a parry strains a soldier's guard; it takes a second clean one to break it)
		setPosture(e, e.posture + e.def.posture * 0.6)
		if e.posture >= e.def.posture then
			breakPosture(e)
		else
			flinch(e, 0.9)
		end
	end
end

-- the HUD's boss bar is shared: it goes only when no other boss is still fighting
local function bossEnd(e, ...)
	for _, other in list do
		if other ~= e and other.def.boss and other.state == "Active" then
			return
		end
	end
	fireAll("BossEnd", ...)
end

----- The friendly folk: your guards on the night of the raid, the wayfarers -----
-- They don't die. Hurt badly, one drops to a knee for a few breaths and gets back up.
local allies = {}
Enemies.allies = allies

local function hurtFriend(a, amount: number, by: any?)
	if a.down or not a.model.Parent then
		return
	end
	if a.guarding and by and Enemies.combat.inFront(a.root, by.root.Position, 150) then
		amount *= 0.3
		fireAll("Guarded", a.model)
	end
	a.humanoid.Health = math.max(1, a.humanoid.Health - amount)
	a.lastHurt = clock()
	if a.guarding then
		a.guardedAt = clock()
	end
	if by then
		AI.provoked(a, by)
	end
	if a.humanoid.Health <= a.humanoid.MaxHealth * 0.2 then
		a.down = true
		a.busy = true
		a.epoch += 1
		a.guarding = false
		release(a)
		a.humanoid:MoveTo(a.root.Position)
		Anim.stopAll(a.animator, 0.08)
		Anim.play(a.animator, "AIKneel", 0.25)
		a.model:SetAttribute("Down", true)
		AI.bark(a, "down", true)
		local my = a.epoch
		task.delay(a.def.recover or 4, function()
			if a.model.Parent and a.epoch == my then
				Anim.stop(a.animator, "AIKneel", 0.3)
				if not a.sheathed then
					Anim.play(a.animator, a.stance, 0.3)
				end
				a.humanoid.Health = a.humanoid.MaxHealth * 0.6
				a.down = false
				a.busy = false
				a.model:SetAttribute("Down", nil)
				AI.bark(a, "up", true)
			end
		end)
	elseif not a.busy then
		Anim.play(a.animator, "Hit", 0.05, 1, 1)
	end
end

----- Attacks -----
-- A Wall's foe carries e.trial (Walls.spawn): { rest = s after a chain, cap = the share of its health one blow takes },
-- and what it traded with its player (metAt, turned, shovedAt). Nothing outside a Wall has it.
local TELL = 0.4 -- a Wall's foe never winds up shorter (progression_plan 5.9)
local SLAM = 38 -- nor does its leap land harder
local HEAVY_SHARE, HEAVY_POSTURE = 0.5, 30 -- one heavy blow takes no more of a Wall's foe: no clearing the room by charged heavies alone

-- its blow on a player; blocked, parried and taken blows are a real exchange, a dodged one is not
local function strikePlayer(e, player: Player, blow): string?
	if player.Character and not Enemies.combat.clear(e.root.Position, player.Character) then
		return nil -- (no foe strikes through a hedge, a wall or a sign: your blade cannot either)
	end
	local outcome = Enemies.combat.strikePlayer(player, e.model, blow)
	if e.trial and outcome and outcome ~= "dodged" then
		e.trial.metAt = clock()
		if outcome == "blocked" or outcome == "parried" then
			e.trial.turned = (e.trial.turned or 0) + 1
		end
	end
	return outcome
end

local function rest(e)
	if e.trial and e.trial.rest then
		e.cooldown = clock() + e.trial.rest
	end
end

-- a fighter's blow lands on another fighter
local function strike(e, tgt, damage: number)
	local victim = tgt.agent
	if victim.def.friendly then
		hurtFriend(victim, damage, e)
	else
		if e.def.mercy then
			damage = math.min(damage, math.max(0, victim.humanoid.Health - 10)) -- (the killing blow is yours)
		end
		Enemies.damage(victim.model, damage, damage * 0.5, nil, { by = e })
	end
end

----- What a champion's blow does besides land -----
-- the ground where a blow comes down, torn up, and whatever stood there broken
local function impact(e, atk)
	local look = (e.root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	if atk.quake then
		local at = ground(e.root.Position + look * (atk.reach * 0.62))
		fireAll("Quake", at, atk.quake)
		Wreck.smash(at, atk.quake + 2, 42)
	end
	if atk.wreck then
		fireAll("Sweep", e.model, atk.wreck)
		Wreck.smash(e.root.Position + look * 3, atk.wreck, 48)
	end
end

----- How they stand and how they cut -----
-- Each kind stands its own way (and no two men of a kind quite alike), and cuts with the clean cuts
-- (AnimBuilder's AICut1/AICut2/AIHeavy/AIThrust) instead of the player's old ones.
-- (every side its own: FactionAnims. Two cuts of each, so a line of them never stands in step)
local STANCES = {
	TownGuard = { "StanceWatchA", "StanceWatchB" },
	Raider = { "StanceRaiderA", "StanceRaiderB", "AIStanceLow" },
	GorranSergeant = { "StanceLeaderA" },
	Skeleton = { "AIStanceSkel" },
	GreyKnight = { "AIStanceGuard" },
}
local FRIEND_STANCES = { "StanceCaldrellA", "StanceCaldrellB" } -- House Caldrell's men
local SWORD_STANCES = { "StanceWatchB", "StanceSlaverB", "StanceTraitorB", "StanceRaiderB" } -- sellswords and wanderers
-- (a stance that isn't there yet falls back to the old guard)
local function stanceOr(animator, name: string): string
	return if Anim.track(animator, name) then name else "StanceL"
end
local CUTS = { Light1 = "AICut1", Light1B = "AICut1", Light2 = "AICut2", Light2B = "AICut2", Heavy = "AIHeavy", Thrust = "AIThrust" }
for kind, def in DemoConfig.ENEMIES do
	if not def.boss and def.attacks then
		for _, atk in def.attacks do
			atk.anim = CUTS[atk.anim] or atk.anim
		end
	end
end
-- where in each cut the top of the wind-up, the end of the blow, and the end are (the clip is played
-- to the blow's own timing: the steel lands when the blow does)
-- (the rest measured off the KeyframeSequences: the top is where the limbs start to move fast, and the
-- blow is centred on the fastest frame, which is when the damage lands. A cut not listed is fitted whole)
local CUT_TIMES = {
	AICut1 = { 0.16, 0.3, 0.56 },
	AICut2 = { 0.15, 0.29, 0.56 },
	AIHeavy = { 0.42, 0.6, 1.1 },
	AIThrust = { 0.22, 0.34, 0.8 },
	Light3 = { 0.24, 0.4, 0.82 },
	Light1 = { 0.1, 0.28, 0.56 },
	Light2 = { 0.085, 0.265, 0.54 },
	Heavy = { 0.35, 0.56, 1.1 },
	Thrust = { 0.64, 0.92, 1.54 },
	SkelAttack1 = { 0.57, 0.78, 1.31 },
	SkelAttack2 = { 0.5, 0.71, 1.4 },
	AIKick = { 0.135, 0.28, 0.62 },
	VarekThrust1 = { 0.135, 0.35, 0.52 },
	VarekThrust2 = { 0.185, 0.4, 0.56 },
	VarekSweep = { 0.22, 0.43, 0.7 },
	TuskOverhead = { 0.94, 1.22, 2.17 },
	TuskSweep = { 0.81, 1.15, 2.05 },
	TuskUpper = { 0.64, 0.99, 1.7 },
	KaelPalm2 = { 0.12, 0.3, 0.6 },
	KaelSmear = { 0.785, 0.965, 1.1 },
}

-- one blow at tgt ({ player? | agent?, root, model }): wind up (tracking), commit, land or miss
-- (returns what the blow came to: "hit", "blocked", "parried" or "miss"; nil if it was cut short)
local function attack(e, tgt, atk, chained: boolean): string?
	local troot: BasePart = tgt.root
	e.epoch += 1
	local my = e.epoch
	e.busy = true
	e.swinging = true
	e.blow = atk -- (the blow in hand: a Wall reads which one a parry met, Walls.parried)
	e.humanoid:MoveTo(e.root.Position)
	face(e, troot.Position)
	Anim.stop(e.animator, "Walk", 0.12)
	-- no two blows quite alike: each one comes a touch faster or slower
	local planned = e.trial and e.trial.plan -- (a planned foe (Walls III, IV): every tell exactly as written, so it can be learned)
	local speed = if planned then 1 else e.speed * (0.9 + math.random() * 0.2)
	local windup = atk.windup / speed * (if planned then 1 else e.quick or 1) -- (e.quick: a guard's answer comes sooner)
	e.quick = nil
	if e.trial then
		windup = math.max(TELL, windup)
	end
	local active = atk.active / speed
	local recover = atk.recover / speed * (if chained then 0.35 else 1)
	local times = CUT_TIMES[atk.anim]
	-- the clip fitted to the blow: by its marks, or else whole over windup + active + recover
	local fitted = if times then times[1] / windup else nil
	local track = Anim.play(e.animator, atk.anim, 0.08, 1, fitted or speed)
	local function fit(): number
		if not fitted and track and track.Length > 0 then
			fitted = track.Length / (windup + active + recover)
			track:AdjustSpeed(fitted)
		end
		return fitted or speed
	end
	fit()
	local hold = if planned then (if atk.feint and track then 0.35 else nil)
		elseif (atk.feint or math.random() < (e.feintChance or 0)) and track then 0.3 + math.random() * 0.35 else nil
	-- (a held blow's glint runs on when it really falls, not on the windup it pretends: the hold is the bait, the cue never lies)
	fireAll("Telegraph", e.model, if atk.unblockable then true elseif atk.guardBreak then "break" else false, windup + (hold or 0), tgt.model) -- ("break": the amber cue, parry or roll it)
	e.strikeAt = clock() + windup + (hold or 0) -- (a dazzle reads it: Enemies.dazzle)
	if tgt.player then
		Enemies.combat.atBack(e.model, tgt.model) -- (Ione's Bell)
	end
	if hold and track then
		-- the Champion lifts the blow, holds it until you flinch, then lets it fall
		task.wait(windup * 0.6)
		if e.epoch ~= my then
			return nil
		end
		track:AdjustSpeed(0)
		task.wait(hold)
		if e.epoch ~= my then
			return nil
		end
		fitted = nil
		track:AdjustSpeed(if times then times[1] / windup else fit())
		task.wait(windup * 0.4)
	else
		local t0 = clock()
		while clock() - t0 < windup do
			task.wait()
			if e.epoch ~= my then
				return nil
			end
			fit()
			if troot.Parent then
				face(e, troot.Position)
			end
		end
	end
	if e.epoch ~= my then
		return nil
	end
	-- committed: no more tracking, so a sidestep or roll works
	release(e)
	if times and track then
		track:AdjustSpeed((times[2] - times[1]) / active)
		task.delay(active, function()
			if e.epoch == my and track.IsPlaying then
				track:AdjustSpeed((times[3] - times[2]) / math.max(0.1, recover))
			end
		end)
	end
	if atk.lunge then
		push(e, atk.lunge, active + 0.08)
	end
	task.wait(active * 0.5)
	if e.epoch ~= my then
		return nil
	end
	e.swinging = false
	local outcome = nil
	if troot.Parent and (troot.Position - e.root.Position).Magnitude <= atk.reach + 1.5 and Enemies.combat.inFront(e.root, troot.Position, atk.arc + 20) then
		if tgt.agent then
			strike(e, tgt, atk.damage)
			outcome = "hit"
		elseif tgt.player then
			outcome = strikePlayer(e, tgt.player, { damage = atk.damage, unblockable = atk.unblockable, guardBreak = atk.guardBreak })
		end
		if outcome == "hit" or outcome == "downed" then
			AI.landed(e, tgt)
		end
	end
	if outcome == "parried" then
		parried(e)
		rest(e)
		return "parried"
	end
	-- (a boot through a guard ends the chain, runPlan: its recovery plays whole, not the quick flow into the next)
	if chained and atk.guardBreak and outcome == "blocked" then
		recover = atk.recover / speed
	end
	-- (a body put down is a hit; a roll, a ward or a blow short of you, a miss)
	local verdict = if outcome == "hit" or outcome == "downed" then "hit" elseif outcome == "blocked" then "blocked" else "miss"
	-- the opening (combat_depth): a whiffed or guarded blow anywhere in the plan adds its extra (the biggest, not the sum);
	-- the plan's last blow, or one that stops it, leaves the body open that long on the server's clock. Mid-plan blows
	-- keep their quick flow and open nothing. The recovery is held at least as long, so nothing comes out of it early
	if not e.def.friendly then
		local base, extra, openKind = DemoConfig.opening(atk, verdict, not chained)
		e.openExtra = math.max(e.openExtra or 0, extra)
		if not chained or (atk.guardBreak and outcome == "blocked") then
			local len = math.max(DemoConfig.OPENINGS.minOpen, base / speed) + e.openExtra
			recover = math.max(recover + e.openExtra, len - active * 0.5)
			e.openFrom = workspace:GetServerTimeNow()
			e.model:SetAttribute("OpenUntil", e.openFrom + len)
			e.model:SetAttribute("OpenKind", openKind)
			-- (not to a player it just struck or broke: they are stunned through the opening, so the cue would lie to them)
			local stunned = tgt.player and (verdict == "hit" or (atk.guardBreak and outcome == "blocked")) and tgt.player or nil
			for _, p in Players:GetPlayers() do
				if p ~= stunned and Enemies.fx then
					Enemies.fx:FireClient(p, "Opening", e.model, len, openKind, e.openExtra > 0)
				end
			end
			e.openExtra = nil
		end
	end
	if atk.quake or atk.wreck then
		impact(e, atk)
	end
	task.wait(active * 0.5 + recover)
	if e.epoch ~= my then
		return nil
	end
	e.busy = false
	e.cooldown = clock() + (if e.def.boss or e.def.steady then 0.35 + math.random() * 0.55 else 0.35 + math.random() * 0.65)
	rest(e)
	return verdict
end

local function runPlan(e, tgt, plan)
	local char = tgt.player and tgt.model
	e.openExtra = nil -- (a fresh plan: no whiff carried over from one cut short)
	for i, atk in plan do
		-- no blow, chained or fresh, starts into a snapped guard (whoever snapped it): he holds till it's back,
		-- turned on you (held, not dropped: he's no softer for it, but nothing lands inside GuardBroken),
		-- then a breath's jitter so the blow after isn't a metronome
		if char and char:GetAttribute("GuardBroken") then
			local my, t0 = e.epoch, clock()
			e.busy = true
			while char:GetAttribute("GuardBroken") and char.Parent and e.epoch == my and clock() - t0 < 3 do
				if tgt.root.Parent then
					face(e, tgt.root.Position)
				end
				task.wait()
			end
			if e.epoch == my and char.Parent and not (e.trial and e.trial.plan) then
				task.wait(math.random() * 0.25)
			end
			if e.epoch ~= my then
				return
			end
			if not char.Parent then
				e.busy = false -- (gone or respawned: no chain swung at air; think finds the new body)
				return
			end
		end
		-- a cast in a plan ({ cast = id, windup, pause }: Wall IV's Reflection): the server Weave casts it at the player
		if atk.cast then
			local my = e.epoch
			e.busy = true
			if atk.pause then
				task.wait(atk.pause)
			end
			if e.epoch ~= my or not tgt.player or not Enemies.npcCast then
				return
			end
			face(e, tgt.root.Position)
			Enemies.npcCast(e.model, atk.cast, tgt.player, nil, atk.windup, function()
				return e.epoch == my
			end)
			if e.epoch ~= my then
				return
			end
			if i == #plan then
				e.busy = false
				e.cooldown = clock() + 0.35
				rest(e)
			end
			continue
		end
		-- a planned foe's written beats (Wall IV's Ledger chain): a pause before the link, a side step, a raised guard
		if atk.pause or atk.step or atk.guard then
			local my = e.epoch
			e.busy = true
			if atk.pause then
				task.wait(atk.pause)
			end
			if atk.step and e.epoch == my and tgt.root.Parent then
				local to = ((tgt.root.Position - e.root.Position) * Vector3.new(1, 0, 1)).Unit
				push(e, atk.step, 0.25, Vector3.new(-to.Z, 0, to.X) * (if i % 2 == 0 then 1 else -1))
				task.wait(0.25)
			end
			if atk.guard and e.epoch == my then
				-- struck while it stands guarded: light 1 at once; left alone: the guard drops, open for 1.2 s
				local t0 = clock()
				e.guarding = true
				while clock() - t0 < atk.guard and e.epoch == my and (e.guardedAt or 0) < t0 do
					if tgt.root.Parent then
						face(e, tgt.root.Position)
					end
					task.wait()
				end
				e.guarding = false
				if e.epoch ~= my then
					return -- (staggered, or its guard broken: that frees it at its own end, never this beat)
				end
				if (e.guardedAt or 0) >= t0 and atk.answer then
					attack(e, tgt, atk.answer, false)
					return
				end
				if not atk.anim then
					e.busy = false
					if i == #plan then
						e.cooldown = clock() + (atk.open or 0)
						rest(e)
						e.cooldown = math.max(e.cooldown, clock() + (atk.open or 0))
					end
					continue
				end
			end
			if e.epoch ~= my then
				return
			end
		end
		local outcome = attack(e, tgt, atk, i < #plan)
		if not outcome or outcome == "parried" then
			e.swinging = false
			return
		end
		-- a guard-breaker (the Warden's boot) through your guard is not followed up: a blow into a snapped
		-- guard has no answer. He stands off half a breath more besides (rolled, the chain goes on)
		if atk.guardBreak and outcome == "blocked" then
			e.cooldown += 0.5
			return
		end
	end
end

local function championPlan(e, dist: number)
	local A = e.def.attacks -- 1-3 slashes, 4 thrust (unblockable), 5 delayed overhead
	if dist > 9 then
		return { A[4] }
	end
	local r = math.random()
	if r < 0.45 then
		return if e.phase2 or math.random() < 0.5 then { A[1], A[2], A[3] } else { A[1], A[2] }
	elseif r < 0.65 then
		return { A[5] }
	elseif r < 0.8 then
		return { A[4] }
	elseif e.phase2 then
		return { A[1], A[2], A[4] }
	end
	return { A[1], A[4] }
end

-- Ser Aldren: the champion's cuts, and his own: the shield in your guard (6, breaks it), the oath-strike
-- (7, wide, unblockable: roll it). Wiser and quicker to them once his knights have risen.
local function wardenPlan(e, dist: number)
	local A = e.def.attacks
	if dist > 9 then
		return if math.random() < 0.6 then { A[4] } else { A[7] }
	end
	local r = math.random()
	if r < 0.3 then
		return if e.phase2 then { A[1], A[2], A[3] } else { A[1], A[2] }
	elseif r < 0.48 then
		return { A[6], A[3] } -- (the 3 only if the boot lands clean: runPlan)
	elseif r < 0.64 then
		return { A[7] }
	elseif r < 0.78 then
		return { A[5] }
	elseif e.phase2 then
		return { A[6], A[1], A[7] }
	end
	return { A[1], A[4] }
end

-- A player beaten down isn't left to bleed while their killer looks on: whoever downed them (or else the
-- nearest of those hunting them) comes over and grips them, the finishing rite (Downed.grip), the
-- soldier's mercy played on the killer's own body. An ally carrying them off, or another grip first,
-- and the killer goes back to the fight.
function Enemies.finishOff(player: Player, attacker: Model?)
	local body = player.Character
	local torso = body and body:FindFirstChild("Torso") :: BasePart?
	local downed = Enemies.downed
	if not body or not torso or not downed then
		return
	end
	local pick, best = nil, 45
	for _, a in AI.agents do
		if AI.fit(a) and AI.hostileToPlayer(a, player) and (a.model == attacker or not a.busy) then
			local d = if a.model == attacker then 0 else (a.root.Position - torso.Position).Magnitude
			if d < best then
				pick, best = a, d
			end
		end
	end
	if not pick then
		return
	end
	local a = pick
	task.spawn(function()
		local t0 = clock()
		task.wait(2.5) -- (a few breaths, as the body falls: time for an ally to come, or a carry)
		-- (the blow that put you down is still being swung: it ends, then he comes; claimed only then, or
		-- the swing's own end would hand him back to the fight halfway over)
		while a.busy and clock() - t0 < 3 do
			task.wait(0.1)
		end
		if a.busy then
			return
		end
		a.busy = true
		local my = a.epoch
		while clock() - t0 < 14 and AI.fit(a) and body.Parent and downed.isDown(body) and not body:GetAttribute("CarriedBy") and not body:GetAttribute("GrippedBy") do
			-- (a blow that staggers him, breaks his guard or spends it takes him over: he stands it out, then comes on)
			if a.epoch ~= my then
				if a.busy then
					task.wait(0.05)
					continue
				end
				a.busy, my = true, a.epoch
			end
			local gap = (torso.Position - a.root.Position) * Vector3.new(1, 0, 1)
			if gap.Magnitude < 5 then
				AI.stop(a)
				if downed.grip(a.model, body) then
					local rite = DemoConfig.GRIPS.blade
					Anim.play(a.animator, rite.anim, 0.1)
					task.wait(rite.time)
				end
				break
			end
			AI.moveTo(a, torso.Position, 11)
			task.wait(0.15)
		end
		if a.epoch == my then
			a.busy = false -- (else the stagger still has him, and lets him go at its own end: freed early, his next swing would leave his guard broken for good)
		end
	end)
end

local function skeletonPlan(e)
	local A = e.def.attacks
	local r = math.random()
	if r < 0.25 then
		return { A[1], A[2] } -- a clumsy two-blow chain
	elseif r < 0.4 then
		return { A[2], A[1] }
	end
	return { A[math.random(1, #A)] }
end

-- the folk with a real weapon: a chain of cuts, or the heavy blow
local function friendPlan(e)
	local A = e.def.attacks -- lights 1-3, then the heavy
	local r = math.random()
	if r < 0.45 then
		return { A[1], A[2] }
	elseif r < 0.65 then
		return { A[1], A[2], A[3] }
	elseif r < 0.85 then
		return { A[4] }
	end
	return { A[math.random(1, 2)] }
end

----- What AI needs of a body -----
AI.hooks.fireAll = fireAll
AI.hooks.face = face
AI.hooks.release = release
AI.hooks.push = function(e, dir: Vector3, distance: number, duration: number)
	push(e, distance, duration, dir)
end
AI.hooks.combat = function()
	return Enemies.combat
end
AI.hooks.attack = function(e, tgt)
	if e.trial and e.trial.plan then
		local plan = e.trial.plan(e, tgt) -- (nil: not this foe's turn yet)
		if plan then
			runPlan(e, tgt, plan)
		end
		return
	end
	runPlan(e, tgt, if e.def.friendly then friendPlan(e) else skeletonPlan(e))
end

-- the boot: it goes through a raised guard and throws you back
AI.hooks.kick = function(e, tgt)
	fireAll("Kick", e.model, tgt.model)
	if tgt.player then
		local outcome = strikePlayer(e, tgt.player, { damage = 12, unblockable = true })
		rest(e)
		if outcome == "hit" and e.trial then
			e.trial.shovedAt = clock() -- (Hold the Hedge: a shove is not leaving the gap)
		end
		if outcome == "hit" and DemoConfig.SA then
			require(Demo.FightSim).shove(tgt.player, e.root.Position, 34) -- (SA-J: the server's step throws the body)
		end
		if outcome == "hit" and Enemies.fx then
			Enemies.fx:FireClient(tgt.player, "Shove", e.root.Position, 34)
		end
	elseif tgt.agent then
		tgt.agent.guarding = false
		strike(e, tgt, 5)
	end
end
-- the end of a leap: whoever it leapt at, if they're still under it
AI.hooks.slam = function(e, tgt)
	local heavy = e.def.attacks[#e.def.attacks]
	local damage = if e.trial then math.min(SLAM, heavy.damage * 1.2) else heavy.damage * 1.2
	fireAll("Slam", e.model, e.root.Position)
	if not tgt.root.Parent or (tgt.root.Position - e.root.Position).Magnitude > 7.5 then
		return
	end
	if tgt.player then
		if strikePlayer(e, tgt.player, { damage = damage, unblockable = true }) == "hit" then
			AI.landed(e, tgt)
		end
	elseif tgt.agent then
		strike(e, tgt, damage)
	end
end
-- blade away, or out again with a flourish
AI.hooks.sheathe = function(e, on: boolean)
	Outfit.sheathe(e.model, on)
	if on then
		Anim.stop(e.animator, e.stance, 0.3) -- (no guard held up round an empty hand)
	else
		Anim.play(e.animator, e.stance, 0.25)
		Anim.play(e.animator, "DrawBlade", 0.1, 1, 1.4)
	end
end

----- Lifecycle -----
local function wake(e, waker: Player?)
	if e.state ~= "Dormant" then
		return
	end
	e.state = "Rising"
	fireAll("Rise", e.model, e.pile, 1.3)
	task.delay(1.35, function()
		if e.state ~= "Rising" then
			return
		end
		if e.pile then
			e.pile:Destroy()
			e.pile = nil
		end
		setVisible(e.model, true)
		e.root.Anchored = false
		pcall(function()
			e.root:SetNetworkOwner(nil)
		end)
		e.model:SetAttribute("Dormant", nil)
		e.state = "Active"
		e.cooldown = clock() + 0.7
		if waker then
			AI.provoked(e, waker)
		end
	end)
end

local function makeDormant(e)
	e.state = "Dormant"
	e.root.Anchored = true
	e.model:SetAttribute("Dormant", true)
	local pile = Instance.new("Model")
	pile.Name = "BonePile"
	local base = ground(e.home.Position)
	local parts = visibles(e.model)
	for i, part in parts do
		local bone = part:Clone()
		bone:ClearAllChildren()
		bone.Anchored = true
		bone.CanCollide = false
		bone.Transparency = 0
		local a = i / #parts * math.pi * 2 + math.random()
		local r = 0.5 + math.random() * 1.6
		local lying = math.min(bone.Size.X, bone.Size.Z) / 2
		bone.CFrame = CFrame.new(base + Vector3.new(math.cos(a) * r, lying, math.sin(a) * r)) * CFrame.Angles(math.pi / 2, math.random() * 6.28, 0)
		bone.Parent = pile
	end
	setVisible(e.model, false)
	pile.Parent = runtime
	e.pile = pile
end

local function startBoss(e)
	e.state = "Active"
	e.cooldown = clock() + 1.2
	fireAll("BossStart", e.model, e.def.display, e.def.subtitle)
end

-- a boss's summoned followers go with him (put down, or the fight given up)
local function clearAdds(e)
	for _, a in e.adds or {} do
		if a.state ~= "Dead" then
			a.state = "Dead"
			AI.unregister(a, true)
		end
		if a.model.Parent then
			a.model:Destroy()
		end
	end
	e.adds = nil
end

local function resetBoss(e)
	clearAdds(e)
	e.epoch += 1
	e.busy = false
	e.phase2 = false
	e.speed = 1
	e.humanoid.Health = e.humanoid.MaxHealth
	setPosture(e, 0)
	e.model:SetAttribute("Broken", nil)
	e.model:PivotTo(e.home + Vector3.new(0, 3, 0))
	e.state = "Waiting"
	bossEnd(e, false)
end

local function die(e, killer: Player?, quiet: boolean?)
	if e.state == "Dead" then
		return
	end
	e.state = "Dead"
	e.epoch += 1
	CollectionService:RemoveTag(e.model, "DemoEnemy")
	AI.unregister(e, quiet) -- (quiet: nobody is told, nobody loses heart)
	if e.def.look then
		-- the living fall where they stand, and are gone
		if e.def.boss then
			-- (a boss in a body of its own, the Warden: its followers and its bar go with it)
			clearAdds(e)
			bossEnd(e, true, e.def.display)
		end
		release(e)
		e.root.Anchored = true
		Anim.stopAll(e.animator, 0.1)
		Anim.play(e.animator, "Death", 0.1)
		e.model:SetAttribute("Dead", true)
		fireAll("Fell", e.model)
		task.wait(1.15)
		for _, d in e.model:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				TweenService:Create(d, TweenInfo.new(0.55), { Transparency = 1 }):Play()
			end
		end
		task.wait(0.6)
		e.model:Destroy()
		return
	end
	if e.def.boss then
		clearAdds(e)
		release(e)
		Anim.stopAll(e.animator, 0.1)
		Anim.play(e.animator, "Death", 0.1)
		e.root.Anchored = true
		bossEnd(e, true, e.def.display)
		task.wait(1.7)
	end
	e.model:SetAttribute("Dead", true)
	fireAll("Shatter", e.model)
	task.delay(0.4, function()
		e.model:Destroy()
	end)
end

----- Taking hits (called by Combat after it has checked the claim) -----
-- (true back when the blow was turned clean: Combat wins nothing back off it; then the striker's word on it,
-- "hit", "guarded" or "turned", which Combat passes on so blood is only drawn where it was)
function Enemies.damage(model: Model, amount: number, posture: number, player: Player, opts): (boolean?, string?)
	local e = byModel[model]
	if not e or e.state == "Dead" or e.state == "Dormant" or e.state == "Rising" then
		return
	end
	local owner = model:GetAttribute("Trial") -- (a Wall's foe: only its own player's blows land)
	if owner and not (player and player.UserId == owner) then
		return
	end
	opts = opts or {}
	e.lastHurt = clock()
	-- who did it: you, or a fighter (one who walks with you kills in your name)
	local by = opts.by
	local credit = player or (by and by.squad)
	local from = if player then fighter(player) else (by and by.root)
	if e.def.boss then
		e.prey = player or e.prey
	elseif e.kind ~= "Dummy" then
		AI.provoked(e, player or by)
	end
	if e.state == "Waiting" then
		startBoss(e)
	end
	-- Spam is read: a light thrown hard on the last finds the guard coming up, and the third of a string is
	-- turned clean and answered at once (the swing that wins is the one that's read, not the fastest click)
	local caught, turned, verdict = false, false, "hit"
	local light = opts.melee and not opts.riposte and not opts.art and not opts.heavy
	-- a counter-hit (combat_depth): a player's blade into this body's opening, by the server's clock. The puncher's ping is
	-- grace on the close (capped), and the blow must have started inside the opening, not before it. It can't be guarded
	local O = DemoConfig.OPENINGS
	local openUntil = model:GetAttribute("OpenUntil")
	local counter = false
	if typeof(openUntil) == "number" and player and opts.melee and not opts.riposte and not model:GetAttribute("Broken") then
		local t = workspace:GetServerTimeNow()
		local grace = math.min(player:GetNetworkPing(), O.grace)
		counter = t <= openUntil + grace and t - (opts.since or 0) >= (e.openFrom or 0) - O.early
		if counter then
			model:SetAttribute("OpenUntil", nil) -- (one counter-hit to each opening)
			model:SetAttribute("OpenKind", nil)
			amount *= O.damage
			posture *= O.posture
			if game:GetService("RunService"):IsStudio() then
				print(string.format("[Openings] counter-hit on %s by %s: margin %.3f s, ping %.3f, dmg %.1f, posture %.1f", e.kind, player.Name, openUntil - t, grace, amount, posture))
			end
		end
	end
	-- (a thorn cast counts toward the string too, once a second however often it bites, though it's never turned
	-- itself: cast-then-lights is read as lights, so the cast can't stand in for the first link)
	local cast = not opts.melee and opts.art ~= nil and Thorn.ABILITIES[opts.art] ~= nil and clock() - (e.castAt or 0) > 1
	-- (every armed fighter reads it, not only the dressed ones; the string is counted even through a flinch or a
	-- swing of its own, so a third light can't slip in just because the second stunned it or it was mid-press)
	-- (only a blade's light blows make a string: a bleed's ticks or a dev kill aren't spam, and one man's string isn't
	-- another's; a held or broken guard reads nothing, and comes back with the count clean)
	if player and from and (light or cast) and e.state == "Active" and e.humanoid and e.def.attacks and not e.def.noGuard then
		local t = clock()
		if cast then
			e.castAt = t
		end
		-- (a string's blows land about 2s apart at the weighty pace: a shorter window never saw a third)
		e.chain = if t - (e.chainAt or 0) < 2.6 and e.chainBy == player then (e.chain or 0) + 1 else 1
		e.chainAt, e.chainBy = t, player
		local able = not counter and not e.held and not model:GetAttribute("Broken") and Enemies.combat.inFront(e.root, from.Position, 150)
		if e.held or model:GetAttribute("Broken") then
			e.chain = 0
		end
		turned = light and able and e.chain >= 3
		if turned then
			e.chain = 0 -- (the third is turned and the string starts over, answered or not: not every light after it)
		end
		caught = turned or (light and able and not e.swinging and clock() >= (e.stunned or 0) and e.chain == 2 and not (e.trial and e.trial.plan) and math.random() < 0.35 + (if e.temper then e.temper.caution else 0.4) * 0.4)
	end
	-- a Wall's foe that stands and watches a heavy come meets it on its guard: land one into its swing, its opening, its
	-- broken guard or its back
	if e.trial and opts.heavy and from and not counter and not e.def.noGuard and not e.swinging and not e.held and not model:GetAttribute("Broken") and clock() >= (e.stunned or 0) then
		caught = true
	end
	-- a raised guard turns most of a blow from the front (and strains for it)
	if (e.guarding or caught) and not counter and from and not opts.riposte and Enemies.combat.inFront(e.root, from.Position, 150) then
		amount *= if turned then 0 else 0.25
		posture *= if turned then 0.3 else 1.6 * (opts.guardPosture or 1) -- (a blow turned clean costs the one who threw it, not the guard; Kindled Blade's heavy strains it more)
		e.guardedAt = clock() -- (AI's guard answers it)
		fireAll("Guarded", model)
		verdict = if turned then "turned" else "guarded"
	end
	if e.trial and opts.heavy then
		amount = math.min(amount, e.humanoid.MaxHealth * HEAVY_SHARE)
		posture = math.min(posture, HEAVY_POSTURE)
	end
	if e.trial and e.trial.cap then
		amount = math.min(amount, e.humanoid.MaxHealth * e.trial.cap) -- (a Wall's guardian falls to no one blow or riposte)
	end
	if amount > 0 then
		fireAll("Damage", model, math.floor(amount + 0.5), if opts.riposte or opts.crit then "crit" else "hit", if opts.art and player then player.UserId else nil, opts.art)
	end

	if e.kind == "Dummy" then
		TweenService:Create(e.mesh, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), { CFrame = e.meshHome * CFrame.Angles(math.rad(-6), 0, 0) }):Play()
	else
		e.humanoid.Health -= amount
		if e.def.floor then
			e.humanoid.Health = math.max(e.humanoid.Health, e.humanoid.MaxHealth * e.def.floor)
		end
		if e.humanoid.Health <= 0 then
			task.spawn(die, e, credit)
			return turned, verdict
		end
		if (opts.knockback or opts.launch) and not e.def.boss and not e.def.champion then
			if from then
				local away = ((e.root.Position - from.Position) * Vector3.new(1, 0, 1)).Unit
				e.root.AssemblyLinearVelocity = away * (opts.knockback or 0) * 3 + Vector3.new(0, opts.launch or 8, 0)
			end
		end
		-- the breaker's shove: thrown clear whatever it was doing, a boss too (that's the point: it cuts the string)
		if opts.shove and from and e.att and verdict == "hit" then
			flinch(e, 0.5)
			for _, lv in e.root:GetChildren() do
				if lv:IsA("LinearVelocity") then
					lv:Destroy() -- (the cut swing's own lunge would pull against the shove)
				end
			end
			push(e, opts.shove, 0.25, ((e.root.Position - from.Position) * Vector3.new(1, 0, 1)).Unit)
		end
		if e.def.boss and e.def.phaseTwo and not e.phase2 and e.humanoid.Health <= e.humanoid.MaxHealth * e.def.phaseTwo then
			e.phase2 = true
			e.speed = 1.2
			fireAll("BossPhase", model)
			if e.def.summon and Enemies.summon then
				task.spawn(Enemies.summon, e)
			end
		end
	end

	if opts.riposte or model:GetAttribute("Broken") then
		return turned, verdict
	end
	setPosture(e, e.posture + posture)
	if counter then
		fireAll("Counter", model, player.UserId)
	end
	if e.posture >= e.def.posture then
		breakPosture(e)
	elseif counter then
		-- (one flinch through hyper armour: the opening is spent, so it can't chain into a stunlock)
		flinch(e, if e.def.boss then O.bossFlinch else O.flinch)
	elseif turned and player and e.def.attacks and not e.swinging and not e.down and clock() >= (e.stunned or 0) and not (e.trial and e.trial.rest and clock() < e.cooldown) then
		-- the answer: a quick cut into the spammer's recovery (not gated on busy: AI.think marks every action busy; attack's epoch bump cancels it)
		e.quick = if e.trial and e.trial.plan then nil else 0.5 -- (a planned foe answers at its written pace)
		task.spawn(runPlan, e, { player = player, root = from, model = from.Parent }, { e.def.attacks[1] })
	elseif e.def.staggerOnHit and not opts.sting and not caught and not e.swinging and (opts.heavy or opts.crit or opts.stun or e.posture >= e.def.posture * 0.6) then
		-- poise: light blows don't stop a fighter, and one already committed to a swing takes them (hyper armour)
		flinch(e, if opts.stun then (if e.def.boss then opts.stun * 0.35 else opts.stun) elseif e.def.boss then 0.5 else 0.4)
	end
	return turned, verdict
end

-- a riposte has started: the broken guard is spent
function Enemies.riposted(model: Model, player: Player)
	local e = byModel[model]
	if not e then
		return
	end
	e.epoch += 1
	e.busy = true
	model:SetAttribute("Broken", nil)
	setPosture(e, 0)
	local my = e.epoch
	task.delay(1.4, function()
		if e.epoch == my then
			e.busy = false
		end
	end)
end

-- A blade in the back: crouched, behind one of the living who hasn't turned on you. It makes no
-- noise that carries and nobody is told. Not for champions, nor the risen dead.
function Enemies.backstab(player: Player, model: any): boolean
	local e = if typeof(model) == "Instance" then byModel[model] else nil
	if e and e.model:GetAttribute("Trial") and e.model:GetAttribute("Trial") ~= player.UserId then
		return false -- (a Wall's foe is its own player's)
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not e or not character or not root or not humanoid or humanoid.Health <= 0 or not character:GetAttribute("Sneaking") or character:GetAttribute("Downed") or character:GetAttribute("Sheathed") then
		return false
	end
	-- (bosses and the named few take no knife in the back: one sneak must never end a fight built to be long)
	if e.state ~= "Active" or not e.def.look or e.def.champion or e.def.duel or e.def.boss or e.def.undying or e.def.plan or (e.def.health or 0) > 400 or e.stabbed then
		return false
	end
	local to = (root.Position - e.root.Position) * Vector3.new(1, 0, 1)
	if to.Magnitude > 7.5 * (DemoConfig.LINE.mod(player, "backstab") or 1) or math.abs(root.Position.Y - e.root.Position.Y) > 4 then
		return false
	end
	if to.Magnitude > 0.2 and e.root.CFrame.LookVector:Dot(to.Unit) > -0.2 then
		return false -- (not behind him)
	end
	if e.target and e.target.model == character then
		return false -- (he's already on you: too late for that)
	end
	e.stabbed = true
	e.busy = true
	e.epoch += 1
	model:SetAttribute("Broken", nil) -- (a guard already broken is spent on it, as on a riposte: its own timer ends here, and he would wake with it broken for good)
	setPosture(e, 0)
	release(e)
	e.humanoid:MoveTo(e.root.Position)
	e.root.Anchored = true
	Anim.stopAll(e.animator, 0.1)
	Anim.play(e.animator, "Stabbed", 0.1)
	-- you, close at his back (placed by your own client: your character is yours to move)
	local behind = (e.root.CFrame * CFrame.new(0, 0, 2.2)).Position
	local stand = CFrame.lookAt(Vector3.new(behind.X, root.Position.Y, behind.Z), Vector3.new(e.root.Position.X, root.Position.Y, e.root.Position.Z))
	if DemoConfig.SA then
		character:PivotTo(stand) -- (SA movement port: the server owns the body and places it itself)
	elseif Enemies.fx then
		Enemies.fx:FireClient(player, "Place", stand)
	end
	fireAll("Backstab", character, e.model)
	task.delay(0.5, function()
		if e.state == "Dead" or not e.model.Parent then
			return
		end
		fireAll("Damage", e.model, math.floor(e.humanoid.Health + 0.5), "crit")
		local downed = Enemies.downed
		if not downed then
			e.humanoid.Health = 0
			die(e, player, true)
			return
		end
		-- he goes down, not dead: out of the fight and unseen by his own, until he is gripped (the end
		-- of him) or, left lying too long, comes to and knows who did it
		e.state = "Down"
		AI.unregister(e, true)
		CollectionService:RemoveTag(e.model, "DemoEnemy")
		Anim.stopAll(e.animator, 0.1)
		e.root.Anchored = false
		pcall(e.root.SetNetworkOwner, e.root, nil)
		e.humanoid.Died:Once(function()
			die(e, player, true)
		end)
		downed.down(e.model, math.huge)
		task.delay(35, function()
			if e.state == "Down" and e.model.Parent and downed.isDown(e.model) and not e.model:GetAttribute("GrippedBy") and not e.model:GetAttribute("CarriedBy") then
				downed.revive(e.model)
				e.state = "Active"
				e.busy = false
				e.stabbed = nil
				CollectionService:AddTag(e.model, "DemoEnemy")
				AI.register(e, e.def.side or "dead")
				e.voice = e.def.voice
				Anim.play(e.animator, e.stance, 0.3)
				AI.provoked(e, player)
			end
		end)
	end)
	return true
end

----- Brains -----
-- the Varrish Champion keeps a duelist's simple mind: you, and nothing else
local function combatTick(e, now: number)
	local leash = e.def.leash
	local player, troot, dist = nil, nil, math.huge
	if e.prey then
		local root = fighter(e.prey)
		if root and not graced(root) and (root.Position - e.home.Position).Magnitude < leash then
			player, troot, dist = e.prey, root, (root.Position - e.root.Position).Magnitude
		end
	end
	if not player then
		player, troot, dist = nearest(e.root.Position, e.def.aggro * 1.4)
		e.prey = player
	end
	if not player then
		release(e)
		resetBoss(e)
		return
	end
	local tgt = { player = player, root = troot, model = troot.Parent }
	local reach = 8
	if dist > reach + 1 then
		if dist < 15 and now >= e.cooldown and math.random() < 0.08 then
			task.spawn(runPlan, e, tgt, { e.def.attacks[4] })
			return
		end
		local toward = (troot.Position - e.root.Position).Unit
		AI.moveTo(e, troot.Position - toward * (reach - 1.5), (if dist > 18 then e.def.runSpeed else e.def.walkSpeed) * e.speed)
		return
	end
	face(e, troot.Position)
	if now >= e.cooldown then
		task.spawn(runPlan, e, tgt, (if e.def.plan == "warden" then wardenPlan else championPlan)(e, dist))
		return
	end
	-- between blows: circle at the edge of reach
	if math.random() < 0.04 then
		e.strafe = -(e.strafe or 1)
	end
	local around = CFrame.lookAt(troot.Position, e.root.Position) * CFrame.Angles(0, math.rad(28 * (e.strafe or 1)), 0)
	e.humanoid.WalkSpeed = e.def.walkSpeed * 0.55 * e.speed * DemoConfig.LINE.slow(e.model)
	e.humanoid:MoveTo(troot.Position + around.LookVector * (reach + 1))
end

local function dummyTick(e, now: number)
	if e.dummyKind ~= "Parry" or e.busy or now < e.cooldown then
		return
	end
	local player, troot = nearest(e.root.Position, 9)
	if not player or not Enemies.combat.inFront(e.root, troot.Position, 160) then
		return
	end
	e.busy = true
	e.epoch += 1
	local my = e.epoch
	fireAll("Telegraph", e.model, false, 0.6, troot.Parent)
	task.delay(0.6, function()
		if e.epoch ~= my then
			return
		end
		TweenService:Create(e.mesh, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), { CFrame = e.meshHome * CFrame.Angles(0, math.rad(35), 0) }):Play()
		if troot.Parent and (troot.Position - e.root.Position).Magnitude < 9 then
			local outcome = Enemies.combat.strikePlayer(player, e.model, { damage = 6 })
			if outcome == "parried" then
				setPosture(e, e.posture + e.def.posture * 0.5)
				if e.posture >= e.def.posture then
					breakPosture(e)
					return
				end
			end
		end
		e.busy = false
		e.cooldown = clock() + 2.6
	end)
end

local function brain(e)
	local last = clock()
	while e.state ~= "Dead" and e.model.Parent do
		task.wait(0.1)
		if not e.root.Parent or e.root.Position.Y < workspace.FallenPartsDestroyHeight + 50 then
			-- fallen out of the world (its root eaten by FallenPartsDestroyHeight): gone, not left lingering headless
			if e.def.friendly then
				Enemies.removeFriend(e)
			else
				if e.def.boss then
					clearAdds(e)
					bossEnd(e, false)
				end
				Enemies.remove(e.model)
			end
			break
		end
		local now = clock()
		local dt = now - last
		last = now
		if e.posture > 0 and not e.model:GetAttribute("Broken") and now - e.lastHurt > (e.def.regenAfter or 1.8) and now >= (e.strainHold or 0) then
			setPosture(e, e.posture - e.def.postureRegen * dt)
		end
		if e.kind == "Dummy" then
			dummyTick(e, now)
		elseif e.state == "Dormant" then
			local waker = nearest(e.root.Position, e.def.aggro * (e.marker:GetAttribute("Aggro") or 1))
			if waker then
				wake(e, waker)
			end
		elseif e.state == "Waiting" then
			if nearest(e.home.Position, (e.marker:GetAttribute("Radius") or 42) * 0.8) then
				startBoss(e)
			end
		elseif e.state == "Active" and not e.busy then
			if e.def.boss then
				combatTick(e, now)
			else
				-- left alone a while, wounds close
				if not e.target and now - e.lastHurt > 6 and e.humanoid.Health < e.humanoid.MaxHealth then
					e.humanoid.Health = math.min(e.humanoid.MaxHealth, e.humanoid.Health + e.humanoid.MaxHealth * 0.1 * dt)
				end
				AI.think(e)
			end
		end
	end
end

----- Spawning -----
local function register(e)
	CollectionService:AddTag(e.model, "DemoEnemy")
	e.model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	e.model:SetAttribute("Kind", e.kind)
	e.model:SetAttribute("Rank", e.def.rank or 2) -- (how well it thinks, 1-5: veteran_ai.md; its Realm is PerceptionTags')
	e.model:SetAttribute("Display", e.def.display)
	e.model:SetAttribute("MaxPosture", e.def.posture)
	e.model:SetAttribute("Posture", 0)
	table.insert(list, e)
	byModel[e.model] = e
	-- a body destroyed by anyone (a pad cleared, the fallen-parts floor) leaves no entry and no mind behind
	-- (deferred: reset and bossEnd walk `list` while bodies are destroyed)
	e.model.Destroying:Once(function()
		task.defer(function()
			if e.state ~= "Dead" then
				e.state = "Dead"
				AI.unregister(e, true)
			end
			if byModel[e.model] == e then
				byModel[e.model] = nil
			end
			local i = table.find(list, e)
			if i then
				table.remove(list, i)
			end
		end)
	end)
	if e.kind ~= "Dummy" then
		AI.register(e, e.def.side or "dead")
		e.voice = e.def.voice
		e.reach = e.def.reach
	end
	task.spawn(brain, e)
end

----- Dressing the living: raiders and your guards -----
local STEEL = Color3.fromRGB(92, 94, 100)

local function faceless(model: Model)
	local head = model:FindFirstChild("Head")
	if head then
		for _, d in head:GetChildren() do
			if d:IsA("Decal") then
				d:Destroy()
			end
		end
		CollectionService:RemoveTag(head, "LivingFace")
	end
end

local function hairColour(model: Model, colour: Color3)
	-- hair accessories take the colour as a tint over their strands
	for _, acc in model:GetChildren() do
		if acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hair then
			local handle = acc:FindFirstChild("Handle")
			local sa = handle and handle:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				pcall(function()
					(sa :: any).Color = colour
				end)
			end
			acc:SetAttribute("HairColor", colour)
		end
	end
	model:SetAttribute("HairColor", colour)
	local look = model:FindFirstChild("Look")
	if look then
		for _, p in look:GetDescendants() do
			if p:IsA("BasePart") then
				p.Color = colour
				if p:IsA("MeshPart") then
					p.TextureID = ""
				end
			end
		end
	end
end

Enemies.makeRig = makeRig
Enemies.hairColour = hairColour

-- the household's men are dressed in turn, so no two that stand together are alike
local liveries = 0
local function nextLivery(): number
	liveries += 1
	return liveries
end

local function kettleHelm(model: Model, folder: Instance)
	local head = model:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local dome = Instance.new("Part")
	dome.Name = "Helm"
	dome.Size = Vector3.new(1.3, 0.75, 1.3)
	dome.Color = STEEL
	dome.Material = Enum.Material.Metal
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = dome
	Outfit.weld(dome, head, CFrame.new(0, 0.38, 0))
	dome.Parent = folder
	local brim = Instance.new("Part")
	brim.Name = "Brim"
	brim.Shape = Enum.PartType.Cylinder
	brim.Size = Vector3.new(0.12, 2, 2)
	brim.Color = STEEL
	brim.Material = Enum.Material.Metal
	Outfit.weld(brim, head, CFrame.new(0, 0.32, 0) * CFrame.Angles(0, 0, math.pi / 2))
	brim.Parent = folder
end

-- dressed from the def: a rival house's man (dark green and black over a gambeson, a kettle helm, no
-- face you'd know), a turned Caldrell guard, the captain himself, or the champion in plate
-- takes the named pieces his origin dressed him in back off (and shows the limb they hid)
local function bare(model: Model, names: { string }?)
	for _, name in names or {} do
		local piece = model:FindFirstChild(name, true)
		if piece and piece:IsA("BasePart") then
			for _, limb in model:GetChildren() do
				if limb:IsA("BasePart") and limb:GetAttribute("HiddenBy") == name then
					limb.Transparency = 0
					limb:SetAttribute("HiddenBy", nil)
				end
			end
			piece:Destroy()
		end
	end
end

-- (pass 25d) which kind a def is (its key in DemoConfig.ENEMIES): the armour kit dresses by kind
local KIND_OF = {}
for k, d in DemoConfig.ENEMIES do
	KIND_OF[d] = k
end

local function dressRaider(model: Model, def)
	Outfit.dress(model, def.look)
	bare(model, def.bare)
	model:SetAttribute("Cloak", def.cape or (if def.cloak then "Short" else nil)) -- (def.cape: a cape from DemoConfig.CAPES)
	model:SetAttribute("CloakColor", def.cloak)
	model:SetAttribute("Origin", nil)
	if not def.face and not def.household then
		faceless(model)
	end
	hairColour(model, def.hair or Color3.fromRGB(44, 34, 28))
	local livery = if def.household then Outfit.household(model, nextLivery()) else nil
	-- (pass 25d) the armour kit, by kind: it replaces the painted-on pieces, the box tabard, the sphere helm and the old
	-- pauldrons (DemoConfig.ARMOUR)
	local loadout = not def.champion and DemoConfig.ARMOUR and DemoConfig.ARMOUR[KIND_OF[def] or ""]
	if loadout then
		Outfit.armour(model, loadout, def.colour)
		return
	end
	local armour = Outfit.folder(model, "Armour")
	for _, piece in def.pieces or (if def.champion then {} else { "Gambeson" }) do
		Outfit.attach(model, "Clothes", piece, armour)
	end
	if def.helm or (livery and livery.helm) then
		kettleHelm(model, armour)
	end
	local torso = model:FindFirstChild("Torso") :: BasePart?
	if torso and def.colour then
		for _, z in { -0.53, 0.53 } do
			local tab = Instance.new("Part")
			tab.Name = "Tabard"
			tab.Size = Vector3.new(2.06, 2.3, 0.1)
			tab.Color = def.colour
			tab.Material = Enum.Material.Fabric
			Outfit.weld(tab, torso, CFrame.new(0, -0.2, z))
			tab.Parent = armour
			local band = Instance.new("Part")
			band.Name = "TabardBand"
			band.Size = Vector3.new(2.08, 0.4, 0.11)
			band.Color = Color3.fromRGB(16, 16, 16)
			band.Material = Enum.Material.Fabric
			Outfit.weld(band, torso, CFrame.new(0, 0.55, z))
			band.Parent = armour
		end
		kettleHelm(model, armour)
	end
	Outfit.pauldrons(model, armour) -- (the knight's pair, over the painted clothes)
end

-- They walk and run as you do: the same heavy stride and the same driving run (the Bruiser's), by
-- what they carry, at a cadence set by how fast they are really going, so the feet keep the ground.
-- (`plain` names a walk of their own instead: the dead and the champion keep theirs. And where the
-- Bruiser's aren't to be had, it is the old plain walk.)
local function stride(e, plain: string?)
	local hands = if e.stance == "StanceG" then "G" elseif e.stance == "StanceS" then "S" else ""
	local playing: string? = nil
	local running = false
	local lastMove = 0
	e.humanoid.Running:Connect(function(speed)
		local want: string? = nil
		-- (a band between walk and run, so a pace hovering at the edge doesn't flip the legs back and forth)
		running = if running then speed >= 9.5 else speed > 11.5
		-- (between MoveTo updates and side steps the speed reads ~0 for a moment: the legs stop only once
		-- that has held 0.25s, or every pause restarts the loop from its first step)
		if speed <= 0.6 and playing then
			task.delay(0.25, function()
				if playing and clock() - lastMove >= 0.25 then
					Anim.stop(e.animator, playing, 0.2)
					playing = nil
					e.strideName = nil
				end
			end)
			return
		end
		if speed > 0.6 then
			lastMove = clock()
			want = plain or ((if running then "BruiserRun" else "BruiserWalk") .. hands)
			if not Anim.track(e.animator, want :: string) then
				want = "Walk"
			end
		end
		local track = want and Anim.track(e.animator, want)
		local rate = 1
		if track then
			local bruiser = string.sub(want :: string, 1, 7) == "Bruiser"
			rate = if not bruiser then speed / 11 elseif not running then math.clamp(speed / 6.85, 0.5, 2.4) else math.clamp(speed / 16.6, 0.6, 1.6) -- (the Blender clips' planted-foot speeds, as the Controller's)
		end
		-- (replayed too if a flinch or a fall stopped it under us)
		if want ~= playing or (track and not track.IsPlaying) then
			local old = playing and playing ~= want and Anim.track(e.animator, playing)
			if playing and playing ~= want then
				Anim.stop(e.animator, playing, 0.2)
			end
			if track then
				-- (Anim scales a loop's rate by the body's tempo and starts it at random; a change of gait carries on from the same point in the step)
				Anim.play(e.animator, want :: string, 0.2, 1, rate)
				if old and old.Length > 0 and track.Length > 0 then
					track.TimePosition = (old.TimePosition / old.Length) * track.Length
				end
			end
			playing = want
			e.strideName = want
		elseif track then
			track:AdjustSpeed(rate * (Anim.tempo(e.animator) or 1))
		end
	end)
end

-- a thrower (def.knives: the Mercy's) throws at whoever it's after while it closes, from out of reach
local function knives(e)
	local k = e.def.knives
	while e.state ~= "Dead" and e.model.Parent do
		task.wait(k.every * (0.8 + math.random() * 0.4))
		local player = e.target and e.target.player
		local root = player and fighter(player)
		local d = root and (root.Position - e.root.Position).Magnitude
		if d and d > k.near and d < k.far and e.state == "Active" then
			local hand = e.model:FindFirstChild("Right Arm") :: BasePart?
			local from = if hand then (hand.CFrame * CFrame.new(0, -1.1, 0)).Position else e.root.Position + Vector3.new(0, 1, 0)
			fireAll("Telegraph", e.model, false, k.wind, player.Character) -- (a knife from behind pulses the edge too)
			task.spawn(Missiles.throw, e.model, player, from, "knife", k.damage, k.speed, k.wind)
		end
	end
end

local function deepCopy(t)
	local c = table.clone(t)
	for k, v in c do
		if type(v) == "table" then
			c[k] = deepCopy(v)
		end
	end
	return c
end

local function spawnFighter(kind: string, marker: BasePart, opts: any?)
	-- (a Wall's own def is copied whole: nothing it sets can reach the shared row)
	local def = if opts and opts.def then deepCopy(opts.def) else DemoConfig.ENEMIES[kind]
	local model = if opts and opts.model then opts.model else makeRig(def.display) -- (pass 13k: or a body made elsewhere)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	humanoid.MaxHealth = def.health
	humanoid.Health = def.health
	humanoid.WalkSpeed = def.walkSpeed
	if opts and opts.model then
		-- (dressed already)
	elseif def.look then
		dressRaider(model, def)
	else
		skeletonize(model)
	end
	local held = Outfit.folder(model, "Weapon")
	if def.weapon then
		Outfit.hold(model, def.weapon, held)
	end
	if def.boss then
		if not def.look then
			-- (the Varrish champion's plate and red cloak over the bones)
			local armour = Outfit.folder(model, "Armour")
			for _, piece in assets.Boss:GetChildren() do
				Outfit.attach(model, "Boss", piece.Name, armour)
			end
			model:SetAttribute("Cloak", "Champion")
			model:SetAttribute("CloakColor", Color3.fromRGB(120, 18, 24))
		end
		model:SetAttribute("Radius", 1.8)
		CollectionService:AddTag(model, "DemoBoss")
	end
	if marker:GetAttribute("Shield") or def.shield then
		Outfit.attach(model, "Weapons", "Shield", held)
	end
	local att = Instance.new("Attachment")
	att.Name = "BrainAttachment"
	att.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.Responsiveness = if def.boss then 30 else 10 -- (a man turns; he doesn't snap round)
	align.MaxTorque = 1e6
	align.Enabled = false
	align.Parent = root

	local place = if opts and opts.at then opts.at else marker.CFrame
	local home = CFrame.new(ground(place.Position)) * (place - place.Position)
	if def.scale then
		model:ScaleTo(def.scale)
	end
	model:PivotTo(home + Vector3.new(0, 3.2 * (def.scale or 1), 0))
	model.Parent = runtime
	pcall(function()
		root:SetNetworkOwner(nil)
	end)

	local e = {
		kind = kind,
		def = def,
		model = model,
		humanoid = humanoid,
		root = root,
		animator = humanoid:FindFirstChildOfClass("Animator"),
		att = att,
		align = align,
		marker = marker,
		home = home,
		state = "Active",
		posture = 0,
		epoch = 0,
		busy = false,
		cooldown = 0,
		speed = 1,
		lastHurt = 0,
		gait = 0.88 + math.random() * 0.24,
		routine = marker:GetAttribute("Idle"),
	}
	local own = STANCES[kind]
	local stance = def.stance or (if own then own[math.random(#own)] elseif def.boss then "ChampStance" else "StanceL")
	stance = stanceOr(e.animator, stance)
	e.stance = stance
	Anim.play(e.animator, stance, 0.2)
	stride(e, def.walk or (if def.look then nil else "Walk"))
	if def.boss then
		e.state = "Waiting"
	elseif not (opts and opts.active) and marker:GetAttribute("Dormant") ~= false then
		makeDormant(e)
	end
	register(e)
	if def.knives then
		task.spawn(knives, e)
	end
	return e
end

local function spawnDummy(marker: BasePart)
	local source = assets.Props:FindFirstChild("Dummy")
	if not source then
		return
	end
	local base = ground(marker.Position)
	local model = Instance.new("Model")
	model.Name = "Training Dummy"
	local facing = marker.CFrame - marker.Position
	local mesh = source:Clone()
	mesh.Anchored = true
	mesh.CFrame = CFrame.new(base + Vector3.new(0, mesh.Size.Y / 2, 0)) * facing
	mesh.Parent = model
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CFrame = CFrame.new(base + Vector3.new(0, 3, 0)) * facing
	root.Parent = model
	model.PrimaryPart = root
	model.Parent = runtime
	local dummyKind = marker:GetAttribute("Dummy") or "Striking"
	local e = {
		kind = "Dummy",
		dummyKind = dummyKind,
		def = { display = if dummyKind == "Parry" then "Parry Post" else "Straw Dummy", posture = 80, postureRegen = 20 },
		model = model,
		root = root,
		mesh = mesh,
		meshHome = mesh.CFrame,
		marker = marker,
		home = root.CFrame,
		state = "Active",
		posture = 0,
		epoch = 0,
		busy = false,
		cooldown = 0,
		speed = 1,
		lastHurt = 0,
	}
	register(e)
	return e
end
Enemies.spawnDummy = spawnDummy

----- The friendly folk: bodies -----
-- the allies a pad makes: a guard, or a captain who calls the fight (def.leader)
local ALLY_LOOKS = {
	guard = { name = "Guard", household = true, health = 150, damage = 0.375, choice = { origin = "noble", palette = 1, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 2, face = 1, hair = 1, hairColor = 1 } } },
	captain = { name = "Captain", household = true, health = 220, damage = 0.5, leader = true, choice = { origin = "blade", palette = 1, toggles = {}, cloak = "None", weapon = "longsword", look = { skin = 2, face = 2, hair = 2, hairColor = 1 } } },
}

-- a weapon's own blows, slowed to a pace you can read and scaled to the hand that swings them
local function blowsOf(weaponId: string, damage: number)
	local weapon = DemoConfig.WEAPONS[weaponId]
	local out = {}
	local k = DemoConfig.PLAYER_SWING or 1 -- (the player's quickening taken back out)
	local function add(w)
		table.insert(out, { anim = CUTS[w.anim] or w.anim, windup = w.windup / k * 1.5 + 0.12, active = w.active / k, recover = w.recover / k * 1.3, damage = w.damage * damage, reach = w.reach, arc = w.arc, lunge = w.lunge })
	end
	for _, w in weapon.lights do
		add(w)
	end
	add(weapon.heavy)
	return out
end

-- spec: name, side, voice, choice (an Outfit choice), weapon, health, damage (a scale on the weapon's
-- own), hair, pieces, helm, faceless, keepCloak, and anything a def takes (mercy, sheathes, temper, leaps...)
function Enemies.spawnFriend(marker: BasePart, spec)
	local weaponId = spec.weapon or "longsword"
	local weapon = DemoConfig.WEAPONS[weaponId]
	local model = makeRig(spec.name)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	Outfit.dress(model, spec.choice)
	bare(model, spec.bare)
	if not spec.keepCloak then
		model:SetAttribute("Cloak", nil)
	end
	if spec.hair then
		hairColour(model, spec.hair)
	end
	if spec.faceless then
		faceless(model)
	end
	local livery = if spec.household then Outfit.household(model, nextLivery()) else nil
	-- (pass 25d) the armour kit: the spec's own loadout, or Caldrell's soldiers' (DemoConfig.ARMOUR.Ally)
	local loadout = spec.armour or (if spec.kind == "Ally" and DemoConfig.ARMOUR then DemoConfig.ARMOUR.Ally else nil)
	if loadout then
		Outfit.armour(model, loadout, spec.colour)
	else
		local armour = Outfit.folder(model, "Armour")
		for _, piece in spec.pieces or {} do
			Outfit.attach(model, "Clothes", piece, armour)
		end
		if spec.helm or (livery and livery.helm) then
			kettleHelm(model, armour)
		end
	end
	Outfit.arm(model, weaponId)
	humanoid.MaxHealth = spec.health
	humanoid.Health = spec.health
	local att = Instance.new("Attachment")
	att.Name = "BrainAttachment"
	att.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.Responsiveness = 10
	align.MaxTorque = 1e6
	align.Enabled = false
	align.Parent = root
	local home = CFrame.new(ground(marker.Position)) * (marker.CFrame - marker.Position)
	model:PivotTo(home + Vector3.new(0, 3.2, 0))
	model:SetAttribute("Ally", true)
	model:SetAttribute("Display", spec.name)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(model, "DemoAlly")
	model.Parent = runtime
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	local def = {
		display = spec.name,
		friendly = true,
		health = spec.health,
		walkSpeed = spec.walkSpeed or 12,
		runSpeed = spec.runSpeed or 18,
		aggro = spec.aggro or 70,
		leash = spec.leash or 90,
		attacks = blowsOf(weaponId, spec.damage or 0.5),
		blockAnim = weapon.block.anim,
		mercy = spec.mercy,
		hunter = spec.hunter,
		sheathes = spec.sheathes,
		temper = spec.temper,
		leaps = spec.leaps,
		leader = spec.leader,
		recover = spec.recover,
		undying = true,
	}
	local a = {
		kind = spec.kind or "Friend",
		def = def,
		model = model,
		humanoid = humanoid,
		root = root,
		animator = humanoid:FindFirstChildOfClass("Animator"),
		att = att,
		align = align,
		marker = marker,
		home = home,
		state = "Active",
		posture = 0,
		epoch = 0,
		busy = false,
		cooldown = 0,
		speed = 1,
		lastHurt = 0,
		gait = 0.92 + math.random() * 0.16,
		role = spec.role,
		routine = spec.routine or marker:GetAttribute("Idle"),
		stance = if spec.stance then spec.stance elseif weapon.stance == "StanceL" then (if (spec.side or AI.ALLY) == AI.ALLY then FRIEND_STANCES[math.random(#FRIEND_STANCES)] else SWORD_STANCES[math.random(#SWORD_STANCES)]) else weapon.stance,
		reach = weapon.lights[1].reach - 0.5,
	}
	a.stance = stanceOr(a.animator, a.stance)
	Anim.play(a.animator, a.stance, 0.2)
	stride(a)
	AI.register(a, spec.side or AI.ALLY)
	a.voice = spec.voice
	task.spawn(brain, a)
	return a
end

function Enemies.spawnAlly(marker: BasePart, role: string)
	local look = ALLY_LOOKS[role] or ALLY_LOOKS.guard
	local a = Enemies.spawnFriend(marker, { name = look.name, choice = look.choice, household = look.household, weapon = "longsword", health = look.health, damage = look.damage, leader = look.leader, hunter = true, sheathes = true, role = role, kind = "Ally", leash = 400, aggro = 120 })
	a.model:SetAttribute("Role", role)
	table.insert(allies, a)
	return a
end

function Enemies.removeFriend(a)
	a.state = "Dead"
	a.epoch += 1
	AI.unregister(a, true)
	if a.model.Parent then
		a.model:Destroy()
	end
end

function Enemies.clearAllies()
	for _, a in allies do
		Enemies.removeFriend(a)
	end
	table.clear(allies)
end

-- a fighter of some kind at a marker, up and about (House Gorran's soldiers, anything in ENEMIES)
-- (Wall IV) a rig in someone's look and weapon, as spawnFriend dresses one; the plain look if dressing fails
function Enemies.rig(name: string, choice: any, weaponId: string): Model
	local model = makeRig(name)
	if not pcall(Outfit.dress, model, choice) then
		model:Destroy()
		model = makeRig(name)
	end
	pcall(Outfit.arm, model, weaponId)
	return model
end
Enemies.blowsOf = blowsOf

-- (with: { model = a body made elsewhere, def = a def of its own })
function Enemies.spawnKind(kind: string, marker: BasePart, at: CFrame?, with: any?)
	return spawnFighter(kind, marker, { active = true, at = at, model = with and with.model, def = with and with.def })
end

-- (pass 13k) the fighter a model is (nil if none)
function Enemies.of(model: Model)
	return byModel[model]
end

-- (p5_spec 5.3) a flash in its eyes: a windup not yet in its last `left` s is cut (a flinch of secs). True if it cut one
function Enemies.dazzle(model: Model, secs: number, left: number): boolean
	local e = byModel[model]
	if not e or e.trial or e.state == "Dead" or not e.swinging or clock() > (e.strikeAt or 0) - left then
		return false -- (a Wall's foes keep their fixed plan: a flash never cuts it)
	end
	e.swinging = false
	flinch(e, secs)
	return true
end

-- (pass 13k) a fighter taken out of the fight without a death (a trial over): nobody is told; `keep` leaves the body
function Enemies.remove(model: Model, keep: boolean?)
	local e = byModel[model]
	if not e or e.state == "Dead" then
		return
	end
	e.state = "Dead"
	e.epoch += 1
	e.busy = false
	release(e)
	AI.unregister(e, true)
	CollectionService:RemoveTag(model, "DemoEnemy")
	byModel[model] = nil
	if e.humanoid then
		e.humanoid:MoveTo(e.root.Position)
	end
	if not keep then
		model:Destroy()
	end
end

-- a boss calls up his followers (def.summon: their kind; two, at his sides)
function Enemies.summon(e)
	if not e.model.Parent or e.state ~= "Active" then
		return
	end
	fireAll("Bark", e.model, e.def.summonLine or "Rise.")
	e.adds = e.adds or {}
	for _, side in { -1, 1 } do
		local at = e.root.CFrame * CFrame.new(side * 9, 0, 3)
		local add = spawnFighter(e.def.summon, e.marker, { active = true, at = at })
		add.boss = e
		fireAll("Shatter", add.model)
		table.insert(e.adds, add)
	end
end

local groundCheck = RaycastParams.new()
groundCheck.FilterType = Enum.RaycastFilterType.Exclude
function Enemies.spawnAll()
	markers = workspace:FindFirstChild("DemoMarkers")
	if not markers then
		return
	end
	groundCheck.FilterDescendantsInstances = { markers }
	for _, marker in markers:GetChildren() do
		-- (pass 9f-4) the markers are common to every world; a fighter whose ground isn't in this one stays unborn
		if marker:IsA("BasePart") and workspace:Raycast(marker.Position + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), groundCheck) then
			local kind = marker:GetAttribute("Kind")
			if kind == "Skeleton" then
				spawnFighter("Skeleton", marker)
			elseif DemoConfig.ENEMIES[kind] and DemoConfig.ENEMIES[kind].boss then
				spawnFighter(kind, marker) -- (the Champion, the warden behind the great door)
			elseif kind == "Dummy" then
				spawnDummy(marker)
			end
		end
	end
end

-- everything rises again (resting at a shrine, or dying)
function Enemies.reset()
	for _, e in list do
		e.state = "Dead"
		e.epoch += 1
		AI.unregister(e, true)
		if e.pile then
			e.pile:Destroy()
		end
		if e.model.Parent then
			e.model:Destroy()
		end
	end
	table.clear(list)
	table.clear(byModel)
	fireAll("BossEnd", false)
	Enemies.spawnAll()
end

-- a boss after a player who died lets them go (AI.forget does the same for the rest)
local function watch(player: Player)
	player.CharacterAdded:Connect(function()
		for _, e in list do
			if e.prey == player then
				e.prey = nil
			end
		end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	watch(player)
end

-- (a boss's first spawn paid for the rig and for registering its clips in one frame: both readied at boot,
-- a few clips a frame)
task.defer(function()
	makeRig("Prewarm"):Destroy()
	local names = { ChampStance = true, StanceL = true, Death = true, Stagger = true, Hit = true, HitB = true, Walk = true, DrawBlade = true }
	for _, kinds in STANCES do
		for _, n in kinds do
			names[n] = true
		end
	end
	for _, def in DemoConfig.ENEMIES do
		for _, atk in def.attacks or {} do
			if atk.anim then
				names[atk.anim] = true
			end
		end
		for _, n in { def.stance, def.walk, def.blockAnim } do
			names[n] = true
		end
	end
	local n = 0
	local folder = Demo:FindFirstChild("Animations")
	for name in names do
		if not DemoConfig.ANIM_IDS[name] and not (folder and folder:FindFirstChild(name)) then
			continue -- (a clip that isn't there: left to warn when something really asks for it)
		end
		Anim.id(name)
		n += 1
		if n % 6 == 0 then
			task.wait()
		end
	end
end)

-- Studio only, for testing: set the workspace attribute DebugKill to a Kind (Raider, GorranSoldier...)
-- and everything of that kind falls to the first player
if game:GetService("RunService"):IsStudio() then
	-- DebugHurt = "<Kind>:<fraction>": that kind's health down to that fraction, as if the first player hit it
	workspace:GetAttributeChangedSignal("DebugHurt"):Connect(function()
		local v = workspace:GetAttribute("DebugHurt")
		workspace:SetAttribute("DebugHurt", nil)
		if typeof(v) ~= "string" then
			return
		end
		local kind, frac = v:match("^(%w+):([%d%.]+)$")
		if not kind then
			return
		end
		for _, e in table.clone(list) do
			if e.kind == kind and e.state == "Active" then
				Enemies.damage(e.model, math.max(0, e.humanoid.Health - e.humanoid.MaxHealth * tonumber(frac)), 0, Players:GetPlayers()[1], {})
			end
		end
	end)
	workspace:GetAttributeChangedSignal("DebugKill"):Connect(function()
		local kind = workspace:GetAttribute("DebugKill")
		if typeof(kind) ~= "string" then
			return
		end
		workspace:SetAttribute("DebugKill", nil)
		for _, e in table.clone(list) do
			if e.kind == kind and e.state == "Active" then
				Enemies.damage(e.model, 9999, 0, Players:GetPlayers()[1], {})
			end
		end
	end)
end

-- (pass 15b) the dev panel's foe: a fighter of any kind there, awake; `held`: it neither moves nor swings
function Enemies.devSpawn(kind: string, cf: CFrame, held: boolean?): Model?
	local def = DemoConfig.ENEMIES[kind]
	if not def or not def.attacks then
		return nil
	end
	local marker = Instance.new("Part")
	marker.Name = "DevFoeMarker"
	marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch, marker.Transparency = true, false, false, false, 1
	marker.CFrame = cf
	marker:SetAttribute("Dormant", false)
	marker.Parent = runtime
	local foe = spawnFighter(kind, marker, { active = true })
	foe.held = held
	if held then
		task.spawn(function()
			while foe.state ~= "Dead" and foe.model.Parent do
				foe.busy = true
				task.wait(0.05)
			end
		end)
	end
	foe.model.Destroying:Connect(function()
		marker:Destroy()
	end)
	return foe.model
end

-- (pass 15b) the dev panel: break a fighter's guard
function Enemies.devBreak(model: Model): boolean
	local e = byModel[model]
	if e and e.state == "Active" then
		breakPosture(e)
		return true
	end
	return false
end

-- (Studio, pass 13f) ServerStorage.DebugFoe, a BindableFunction for tests: Invoke("spawn", kind, CFrame, overrides) makes
-- a fighter of that kind there, awake but held (it neither moves nor swings: a body to try blows on), and returns
-- its model; Invoke("break", model) breaks its guard.
if game:GetService("RunService"):IsStudio() then
	local hook = Instance.new("BindableFunction")
	hook.Name = "DebugFoe"
	hook.OnInvoke = function(action, a, b, c)
		if action == "spawn" then
			local def = table.clone(DemoConfig.ENEMIES[a])
			for k, v in c or {} do
				def[k] = v
			end
			DemoConfig.ENEMIES.DebugFoe = def
			local marker = Instance.new("Part")
			marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch, marker.Transparency = true, false, false, false, 1
			marker.CFrame = b
			marker:SetAttribute("Dormant", false)
			marker.Parent = runtime
			local foe = spawnFighter("DebugFoe", marker, { active = true })
			foe.held = true
			task.spawn(function()
				while foe.state ~= "Dead" and foe.model.Parent do
					foe.busy = true
					task.wait(0.05)
				end
			end)
			return foe.model
		elseif action == "break" then
			local foe = byModel[a]
			if foe then
				breakPosture(foe)
			end
			return foe ~= nil
		end
		return nil
	end
	hook.Parent = game:GetService("ServerStorage")
end

return Enemies
