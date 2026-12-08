--!strict
-- Walls
-- The Walls: trials in your Inner Hall that break you through to the next thorn realm (progression_plan 5).
-- Rest or meditate at a brazier (a ProximityPrompt tagged Meditate): hurt or short of flasks, you rest; whole, you meditate, once the counters are full (Progress): the room is cloned
-- from ServerStorage.Walls into one of 8 pockets far off the map, you are moved in, and the trial runs here on the
-- server. Pass gives the realm and the Eye (Progress.pass). Fail or leave (the Wake prompt, or leaving the game) costs
-- a try; a real try (t.earned, set by the run) gives a Scar and a 1 min rest, else a 3 min rest (Progress.fail).
-- The owner's rule: no two Walls are the same, and every Wall tops the one before it (room, mechanic, twist, foes,
-- sound and the reward moment). A new Wall is a row in WALLS, a room in ServerStorage.Walls, and its own run function.
-- Pure skill (plan 5.1): inside, everything rolled, raced or picked sleeps. InTrial alone does it: Lineage.mod, Thorn.natureOf,
-- Line.gate (the one kit, Thorn.WALL), Rolls.graftOn, Echoes and DemoConfig.weaponOf read it. Walls.rekit and Combat.sleep
-- set the body even on the way in; the same rekit and Combat.wake put it all back in finish, however the try ends.
-- The Path Choice (pc_p3_spec 2.1, 2.2) is a row here too, not a Wall: the Crossing (rule "choice") opens in the same slot
-- right after Hold the Hedge, or from a brazier at realm II with no path. No foes, no try, no Scar, no Seeds (a leave with no choice rests it, in memory only); a
-- grasp held 3 s at an altar (Request GraspStart / GraspEnd, timed here) writes the path, then the way home.
-- Container: ServerScriptService.Demo

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local DemoConfig = require(ReplicatedStorage.Demo.DemoConfig)
local clock = DemoConfig.clock -- (SA 2.1: time() on SA, os.clock on the old path)
local WeaveShared = require(ReplicatedStorage.Demo:WaitForChild("Weave")) -- (the lantern's roots: p5_spec 2.2)
local Lineage = require(ReplicatedStorage.Demo.Lineage)
local SwordPathShared = require(ReplicatedStorage.Demo.SwordPath)

local modules = script.Parent
local Profile = require(modules.Profile)
local Line = require(modules.Line)
local Progress = require(modules.Progress)
local Combat = require(modules.Combat)
local Enemies = require(modules.Enemies)
local Downed = require(modules.Downed)
local AI = require(modules.AI)
local Weave = require(modules.Weave) -- (the magic Walls' hooks: toll, pane, glowing; p5_spec 7.3)
local Missiles = require(modules.Missiles) -- (the Grey Lampbearer's Ash Arc)

local Walls = {}
Walls.fx = nil :: RemoteEvent?
Walls.rekit = nil :: ((Player) -> ())? -- the Wall's kit on, or your own back (DemoServer)
Walls.remember = nil :: ((Player) -> ())? -- the loadout as it stands into the save (DemoServer)

local EMBER = 60 -- everyone's Ember on the way in
local WARN = 20 -- s before a Wall's limit, its player is told
local BRIEF = 4 -- s from arrival to the first foes: time to read the entry words
-- flasks: what everyone has in that Wall
Walls.WALLS = {
	["thorn.t1"] = { tier = 1, room = "Thicket", rule = "B3", noArts = true, flasks = 1, min = 20, limit = 120, stay = 4.2, line = "The seed wakes.", name = "The Thicket Test" },
	["thorn.t2"] = { tier = 2, room = "Hedge", rule = "B1", noArts = true, flasks = 0, min = 20, hold = 60, limit = 150, snaps = 3, out = 3, stay = 5.4, line = "The hedge stands. So do you.", name = "Hold the Hedge" },
	-- the Path Choice: the same slots, queue, InTrial (no blow in or out, no grafts), Wake and way home; no foes
	choice = { tier = 2, room = "ThornwardCrossing", rule = "choice", noArts = true, flasks = 0, limit = 600, name = "The Crossing" },
	-- the sword's Walls (pc_p3_spec 7): noCast also refuses the thorn's Cast and the Agile drop and slam
	["sword.t3"] = { tier = 3, room = "FirstKindledBlade", rule = "fold", noArts = true, noCast = true, flasks = 1, min = 30, limit = 180, stay = 14, line = "The fire chose his hands. Now yours.", name = "First Kindled Blade" },
	["sword.t4"] = { tier = 4, room = "AshenReflection", rule = "duel", noArts = true, noCast = true, flasks = 1, min = 25, limit = 240, stay = 14, line = "It moved like you. You moved past it.", name = "Ashen Reflection" },
	-- the lantern's Walls (p5_spec 7): Ember 100 in, every spell steady; kit: the Weave bar inside ("slots": your four saved)
	["magic.t3"] = { tier = 3, room = "SelasLesson", rule = "bells", noArts = true, noCast = true, flasks = 1, ember = 100, min = 30, limit = 200, stay = 15, kit = { "ember_mote", "sun_mote", "dawnlance" }, line = "Two fires. One light.", name = "Sela's Lesson" },
	["magic.t4"] = { tier = 4, room = "ReflectionThatCasts", rule = "glass", noArts = true, noCast = true, flasks = 1, ember = 100, min = 25, limit = 240, stay = 16, kit = "slots", line = "Your own spell, turned. You turned it back.", name = "The Reflection That Casts" },
}
local HOME = 12 -- s after the choice before the way home (Wake works from 4 s)
local CROSS_REST = 180 -- s the Crossing rests after a leave with no choice, or as long as the stay if longer (Progress.crossRest)
local WALLS = Walls.WALLS

local SLOTS = 8
local slots: { [number]: Player } = {}
local queue: { Player } = {}
local trials: { [Player]: any } = {}
local busy: { [Player]: boolean } = {}
local meditateAt: { [Player]: number } = setmetatable({} :: any, { __mode = "k" })
local noteAt: { [Player]: number } = setmetatable({} :: any, { __mode = "k" })

local function send(player: Player, ...)
	if Walls.fx then
		Walls.fx:FireClient(player, "Wall", ...)
	end
end

local function slotCFrame(i: number): CFrame
	return CFrame.new(-3000, 600, -3500 + (i - 1) * 1000)
end

local function alive(e): boolean
	return e.model.Parent ~= nil and not e.model:GetAttribute("Dead")
end

-- a foe gone without a death (a dev Enemies.reset): the trial ends at no cost
local function voided(foes): boolean
	for _, e in foes do
		if not e.model.Parent and not e.model:GetAttribute("Dead") then
			return true
		end
	end
	return false
end

-- a marker's spot, facing Entry
local function facing(t, marker: string): CFrame
	local at, entry = t.room[marker].Position, t.room.Entry.Position
	return CFrame.lookAt(at, Vector3.new(entry.X, at.Y, entry.Z))
end

local TEMPER = { aggression = 0.9, caution = 0.35, cunning = 0.7 } -- (every trial foe's, every try: a fight you can learn)
-- a foe at a marker, on its player from the first moment (AI: a Trial foe needs no sight)
-- trial: a guardian's { rest, cap, steady } (Enemies); every trial foe gets the fair tells, and no knife in the back ends it
local function spawn(t, kind: string, marker: string, trial: any?, with: any?)
	local e = Enemies.spawnKind(kind, t.room[marker], facing(t, marker), with)
	if e then
		e.trial = trial or {}
		e.def = table.clone(e.def) -- (its own: the shared row stays as it is)
		e.def.duel = true
		e.def.steady = e.trial.steady
		e.temper = table.clone(TEMPER)
		e.model:SetAttribute("Trial", t.player.UserId) -- (only this player's blows land: Enemies.damage)
		table.insert(t.foes, e)
		AI.provoked(e, t.player)
	end
	return e
end

-- a guardian's rise: no blow in or out for that long, and its first no sooner than 0.7 s after
local function rise(e, seconds: number)
	e.state = "Rising"
	e.root.Anchored = true
	CollectionService:RemoveTag(e.model, "DemoEnemy") -- (nothing to strike, so no Ember or rally off it)
	task.delay(seconds, function()
		if e.state ~= "Rising" or not e.model.Parent then
			return
		end
		e.root.Anchored = false
		pcall(e.root.SetNetworkOwner, e.root, nil)
		CollectionService:AddTag(e.model, "DemoEnemy")
		e.state = "Active"
		e.cooldown = clock() + 0.7
	end)
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

----- Checks (3.5) -----
-- why the player may neither rest nor meditate (nor Reset, DemoServer) now, or nil
function Walls.unrest(player: Player): string?
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	if not body or not hum or hum.Health <= 0 or Downed.isDown(body) then
		return "Not while you are down."
	end
	-- (plan 7.4: never mid-fight; RallyEnd runs on after a blow you took, fighting after a thorn you landed; inPvp holds the
	-- striker of another player as long as combatLog holds the one struck)
	local struck = workspace:GetServerTimeNow() - (body:GetAttribute("BlowAt") or -math.huge) < DemoConfig.PLAYER.combatLog
	if struck or body:GetAttribute("Gripping") or (player:GetAttribute("RallyEnd") or 0) > workspace:GetServerTimeNow() or Progress.fighting(player) or Lineage.inPvp(player) then
		return "Not while you fight."
	end
	if player:GetAttribute("InHall") or player:GetAttribute("InTrial") or body:GetAttribute("Carrying") or busy[player] or trials[player] then
		return ""
	end
	return nil
end

-- a magic Wall's Weave bar inside: its row's spells, or ("slots") the player's saved slots that hold a spell
local function kitOf(player: Player, row: any): { string }
	if row.kit ~= "slots" then
		return row.kit
	end
	local prog = Profile.prog(player)
	local out = {}
	for _, id in if prog and prog.weave then prog.weave.slots else {} do
		if id ~= "" then
			table.insert(out, id)
		end
	end
	return out
end

-- why the player may not meditate now, or nil; and the Wall it would be
-- ({counts}: the client puts its counters there, Realm.counts)
local function refuse(player: Player): (string?, string?)
	local no = Walls.unrest(player)
	if no then
		return no
	end
	local key = Progress.nextWall(player)
	if not key or not WALLS[key] then
		local prog = Profile.prog(player)
		return if Progress.stained(player) then "The next Wall is not open yet. The stain stays."
			elseif prog and prog.path == "sword" then "The sword's first Wall is not open yet." -- (as the Ember Core page says)
			elseif prog and prog.path == "magic" then "The lantern's first Wall is not open yet."
			else "No Wall past II yet."
	end
	local ok, why, left = Progress.canTry(player, key)
	if not ok then
		if why == "cooldown" then
			return (if key == "choice" then "The Crossing rests. " else "The Wall rests. ") .. math.max(1, math.ceil((left or 0) / 60)) .. " min."
		end
		local path = (Profile.prog(player) or {}).path
		return if why == "closed" then (if path == "magic" then "Your lantern is not ready. {counts}" else "Your thorn is not ready. {counts}") else "This Wall is broken."
	end
	if WALLS[key].kit == "slots" and #kitOf(player, WALLS[key]) < 4 then -- (owner call 8)
		return "Fill all four Weave slots first."
	end
	if #AI.squad(player).members > 0 then
		return "Your allies cannot follow you in."
	end
	local hum = (player.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
	if hum.Health < hum.MaxHealth then
		return "Rest first. You are hurt."
	end
	return nil, key
end

local function note(player: Player, text: string)
	if text ~= "" then
		send(player, "note", text)
	end
end

----- Rooms -----
-- each run(t) is called every 0.2 s; it returns nil (go on), or "pass", or "fail", why

-- Wall I, The Thicket Test (B3, no arts): three Risen Bones, then a Grey Knight rises from the seed, and the ring
-- bites (a thorn sector lashes inward every 8 s; lure the knight into it)
local LASHES = { 1, 3, 2 } -- (the same every try)
local function thicket(t)
	local room, now = t.room, clock()
	if not t.phase then
		t.phase = 1
		for i = 1, 3 do
			spawn(t, "Skeleton", "Foe" .. i)
		end
	end
	if now - t.t0 > t.row.limit and not (t.knight and t.knight.model:GetAttribute("Dead")) then
		return "fail", "The thicket closes."
	end
	if t.phase == 1 then
		for _, e in t.foes do
			if alive(e) then
				return
			end
		end
		t.phase = 2
		send(t.player, "phase", 2, room.Rise.Position)
		local knight = spawn(t, "GreyKnight", "Rise", { rest = 1.5, cap = 0.35, steady = true })
		if knight then
			knight.humanoid.Health = knight.humanoid.MaxHealth * (1 - 0.05 * t.scars)
			rise(knight, 2)
			t.knight = knight
		end
		t.lashAt, t.lashN = now + 8, 0
		return
	end
	if t.knight and t.knight.humanoid.Health < t.knight.humanoid.MaxHealth / 2 then
		local turned = 0
		for _, e in t.foes do
			turned += e.trial.turned or 0
		end
		t.earned = turned >= 2 -- (a fight, not a chase: two blows blocked or parried)
	end
	if t.knight and t.knight.model:GetAttribute("Dead") then
		if now - t.t0 >= t.row.min then -- (a fast clear waits out the minimum: close() only throws out the impossible)
			return "pass"
		end
		return
	end
	if now >= t.lashAt and not t.tell then
		t.tell = room.Ring:FindFirstChild("Lash" .. LASHES[t.lashN % 3 + 1])
		t.lashN += 1
		t.tell.Highlight.Enabled = true -- (the tell, 1.2 s: the thorns, the ground under them and a sound)
		send(t.player, "tell", room:GetPivot(), t.tell:GetAttribute("Angle"))
		t.lashAt = now + 1.2
	elseif t.tell and now >= t.lashAt then
		local sector, centre = t.tell, room:GetPivot()
		sector.Highlight.Enabled = false
		t.tell = nil
		t.lashAt = now + 6.8
		local mid = sector:GetAttribute("Angle") :: number
		local at = (centre * CFrame.Angles(0, math.rad(mid), 0) * CFrame.new(0, 2, -17)).Position
		send(t.player, "lash", at)
		-- past radius 14, inside the sector's 120 degrees
		local function inArc(pos: Vector3): boolean
			local rel = centre:PointToObjectSpace(pos)
			if Vector3.new(rel.X, 0, rel.Z).Magnitude <= 14 then
				return false
			end
			local ang = math.deg(math.atan2(-rel.X, -rel.Z)) % 360
			return math.abs((ang - mid + 180) % 360 - 180) <= 60
		end
		for _, e in t.foes do
			if alive(e) and e.root and inArc(e.root.Position) then
				Enemies.damage(e.model, 8, 30, t.player, {}) -- (credited to you; Progress ignores trials)
			end
		end
		local body = t.player.Character
		local hum = body and body:FindFirstChildOfClass("Humanoid")
		local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and root and hum.Health > 1 and inArc(root.Position) then
			hum.Health -= math.min(10, hum.Health - 1) -- (it never downs you)
		end
	end
	return
end

-- Wall II, Hold the Hedge (B1, unending guard): hold the gap until the fourth post burns. The clock runs only while you
-- block, parry or take their blows, or with nobody left to trade with; a wave at each quarter, or 2 s after the last one fell. The
-- hedge breaks at half (a second lane); the last wave dead ends it at once (from row.min); out of the zone too long, or
-- the guard snapping too often, fails
local WAVES = { -- { kind, marker }
	{ { "Skeleton", "Foe1" }, { "Skeleton", "Foe2" } },
	{ { "Skeleton", "Foe3" }, { "Skeleton", "Foe4" }, { "Raider", "Foe1" } },
	{ { "Raider", "Foe5" }, { "Raider", "Foe6" }, { "Skeleton", "Foe4" } },
	{ { "Skeleton", "Foe3" }, { "Raider", "Foe1" }, { "Raider", "Foe2" } },
}
local BREACH = 3 -- (the wave that breaks it)
local MET, STUCK = 5, 4 -- s (MET: the clock runs that long after any foe's blow was blocked, parried or taken)
local SHOVED = 1.5 -- s a kick's shove out of the gap is not counted as leaving it
local function hedge(t)
	local room, row, now = t.room, t.row, clock()
	if not t.need then
		t.need = row.hold - 2 * t.scars
		t.wave, t.posts, t.pushed, t.outFor = 0, 0, t.pushed or 0, 0
		t.pending = {}
		t.lastT, t.ran, t.metAt, t.saidAt = now, 0, now, 0
	end
	local dt = now - t.lastT
	t.lastT = now
	local body = t.player.Character
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local zone, gap = room.HoldZone.Position, room.GapIn.Position
	local live, turned, shovedAt = 0, 0, -math.huge
	for _, e in t.foes do
		local trial = e.trial
		t.metAt = math.max(t.metAt, trial.metAt or 0)
		turned += trial.turned or 0
		shovedAt = math.max(shovedAt, trial.shovedAt or 0)
		if alive(e) and e.root then
			live += 1
			local at = e.root.Position
			local met = math.max(trial.metAt or 0, e.lastHurt)
			-- stuck past the hedge (the AI has no fallback when it cannot path): through the gap
			if not trial.stuckAt or room:GetPivot():PointToObjectSpace(at).X < 0 or flat(at, gap) < 6 or flat(at, trial.stuckAt) > 3 then
				trial.stuckAt, trial.stuckT = at, now
			elseif now - math.max(trial.stuckT, met) >= STUCK then
				trial.stuckAt = nil
				e.model:PivotTo(facing(t, "GapIn") + Vector3.new(0, 3, 0))
			end
		end
	end
	if live == 0 then
		t.metAt = now
	end
	if now - t.metAt <= MET then
		t.ran += dt
	elseif now - t.saidAt >= 1 then
		t.saidAt = now
		send(t.player, "waits")
	end
	-- every wave came and fell: nothing is left to hold against (a clear under row.min waits it out, as in Wall I)
	t.cleared = t.wave == #WAVES and live == 0 and #t.pending == 0 and now - t.t0 >= row.min
	local clock = if t.cleared then t.need else t.ran + t.pushed -- (the hold's clock: perfect parries push it on)
	if clock > t.need / 2 and turned >= 4 then
		t.earned = true
	end
	t.clearAt = if live == 0 and #t.pending == 0 then t.clearAt or now else nil
	if t.wave < #WAVES and (clock >= t.need * t.wave / 4 or (t.clearAt and now - t.clearAt >= 2)) then
		t.wave += 1
		t.clearAt = nil
		if t.wave == BREACH then
			local breach = room.Breach
			send(t.player, "breach", breach:GetPivot().Position)
			breach:Destroy()
		end
		table.move(WAVES[t.wave], 1, #WAVES[t.wave], #t.pending + 1, t.pending)
	end
	while live < 3 and #t.pending > 0 do -- (3 alive at most; the rest wait their turn)
		local due = table.remove(t.pending, 1)
		spawn(t, due[1], due[2])
		live += 1
	end
	-- the clock you can see and hear: a post lights at each quarter
	while t.posts < 4 and clock >= t.need * (t.posts + 1) / 4 do
		t.posts += 1
		local post = room:FindFirstChild("Post" .. t.posts)
		local flame = post and post:FindFirstChild("Flame")
		if flame then
			CollectionService:AddTag(flame, "EmberFire")
			local glow = flame:FindFirstChildOfClass("PointLight")
			if glow then
				glow.Enabled = true
			end
		end
		send(t.player, "post", t.posts)
	end
	if t.posts >= 4 then
		return "pass"
	end
	-- hold the gap
	local wasOut = t.out
	t.out = root ~= nil and now - shovedAt >= SHOVED and (flat(root.Position, zone) > 12 or math.abs(root.Position.Y - zone.Y) > 14) -- (14: a jump still counts, a hover does not)
	if t.out then
		if not wasOut then
			note(t.player, ("Back to the gap! %.1f s more outside and you fail."):format(row.out - t.outFor))
			t.saidAt = now + 1 -- ("waits" would wipe it)
		end
		t.outFor += dt
		if t.outFor >= row.out then
			t.scarless = true
			return "fail", "You left the gap."
		end
	end
	if (t.snapped or 0) >= row.snaps then
		return "fail", "Your guard broke."
	end
	if now - t.t0 > row.limit then
		return "fail", "The hedge waited too long."
	end
	return
end

-- the Crossing: no foes; home at its limit, or HOME s after the choice
local function crossing(t)
	if clock() - t.t0 >= t.row.limit or (t.chosenAt and clock() - t.chosenAt >= HOME) then
		return "home"
	end
	return
end

-- a foe out of the fight with no death: out of t.foes first (else `voided` ends the try), then gone (keep: the body stays)
local function retire(t, e, keep: boolean?)
	local i = table.find(t.foes, e)
	if i then
		table.remove(t.foes, i)
	end
	if e.model.Parent and not e.model:GetAttribute("Dead") then
		Enemies.remove(e.model, keep)
	end
end

local function bodyOf(t): (Humanoid?, BasePart?)
	local body = t.player.Character
	return body and body:FindFirstChildOfClass("Humanoid"), body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

-- Wall III, First Kindled Blade (fold, kind D and rhythm): seven perfect parries on the Ash Raiders fold the blade. The
-- bellows pulse on the server's clock (room BeatT0, BeatGap); Breath on a pulse feeds the forge, the forge cools by
-- itself, and every string's first blow lands on a pulse
local FOLDS = 7
local HEAT = { start = 70, max = 100, fall = 3, fold = 8, good = 12, bad = 4, before = 0.15, after = 0.15 }
local LATENCY = 0.12 -- (Combat's)
local SHIFT = 2 -- s with no blow at a phase change
local STRINGS = { -- { attack index, held }
	{ { { 1 } }, { { 1 }, { 2 } }, { { 3 } }, { { 2 }, { 1 } }, { { 1 }, { 2 }, { 3 } } }, -- phase 1, the same every try
	{ { { 1 }, { 2 } }, { { 3 } }, { { 2 }, { 3 } }, { { 1 }, { 1, true } } }, -- phase 2
}
local ASH = Color3.fromRGB(122, 120, 116)
local function ashRaider(health: number)
	local r = DemoConfig.ENEMIES.Raider
	local d = table.clone(r) -- (Enemies deep-copies it again at the spawn)
	d.display, d.health, d.posture, d.colour = "Ash Raider", health, 100, ASH
	d.hunter, d.leaps, d.duel, d.steady = nil, nil, true, true
	d.look = table.clone(r.look)
	d.look.cloak = "None"
	local function blow(i: number, windup: number, damage: number, reach: number)
		local b = table.clone(r.attacks[i])
		b.windup, b.damage, b.reach = windup, damage, reach
		return b
	end
	d.attacks = { blow(1, 0.55, 20, 7.5), blow(2, 0.5, 24, 7.5), blow(3, 0.85, 34, 8.5) }
	return d
end

-- the next pulse a blow `lead` s long can land on: its start, server time
local function onPulse(room: Model, lead: number): number
	local t0, gap = room:GetAttribute("BeatT0") :: number, room:GetAttribute("BeatGap") :: number
	return t0 + math.ceil((serverNow() + lead - t0) / gap) * gap - lead
end

local function beat(t, gap: number)
	t.room:SetAttribute("BeatGap", gap)
	t.room:SetAttribute("BeatT0", serverNow())
end

local function raiderPlan(t)
	return function(e, _tgt)
		if t.goal or t.over or clock() < (t.shiftUntil or 0) or (t.phase == 2 and not t.turn(e)) then
			return nil
		end
		local list = STRINGS[t.phase]
		t.si = t.si % #list + 1
		local token, plan, A = {}, {}, e.def.attacks
		for i, k in list[t.si] do
			local b = table.clone(A[k[1]])
			b.string, b.first, b.feint = token, i == 1, k[2]
			plan[i] = b
		end
		plan[1].gold = t.folds == FOLDS - 1 -- (the seventh fold: only this blow)
		local long = 0
		for _, b in plan do
			long += b.windup + b.active + b.recover + (if b.feint then 0.35 else 0)
		end
		if t.phase == 2 then -- (the other's turn: not before this string is done and 1.5 s more)
			t.turnAt = math.huge
		end
		-- the first blow lands on a pulse; till it starts, the guard is up (no free hits)
		local startAt = onPulse(t.room, plan[1].windup + plan[1].active / 2)
		if plan[1].gold then
			send(t.player, "gold", e.model, startAt)
		end
		local my = e.epoch
		e.guarding = true
		while serverNow() < startAt do
			task.wait()
			if e.epoch ~= my or t.over or t.goal or not alive(e) then
				e.guarding = false
				t.turnAt = clock() + 1.5
				return nil
			end
		end
		e.guarding = false
		if t.phase == 2 then
			t.turnOf, t.turnAt = e, clock() + long + 1.5
		end
		return plan
	end
end

local function raiderTurn(t)
	return function(e): boolean
		if t.phase ~= 2 then
			return true
		end
		local other = nil
		for _, f in t.raiders do
			if f ~= e and alive(f) then
				other = f
			end
		end
		if not other then
			return clock() >= (t.turnAt or 0) or t.turnOf ~= e
		end
		return clock() >= (t.turnAt or 0) and t.turnOf ~= e and not other.swinging
	end
end

local function raider(t, health: number)
	t.smoke = t.smoke % 4 + 1
	local marker = "Smoke" .. t.smoke
	local puff = t.room[marker]:FindFirstChild("Smoke")
	if puff then
		puff:Emit(30)
	end
	t.turn = t.turn or raiderTurn(t)
	local e = spawn(t, "Raider", marker, { rest = 1.6, steady = true, plan = raiderPlan(t), turn = t.turn }, { def = ashRaider(health) })
	if e then
		table.insert(t.raiders, e)
	end
	return e
end

-- the blade folds once
local function fold(t)
	t.folds += 1
	t.heat = math.min(HEAT.max, t.heat + HEAT.fold)
	local seg = t.room.AnvilBlade:FindFirstChild("Fold" .. t.folds) :: BasePart?
	if seg then
		seg.Material = Enum.Material.Neon
		seg.Color = Color3.fromRGB(255, 170, 70)
	end
	send(t.player, "fold", t.folds, t.heat)
	if t.folds == 4 or t.folds >= FOLDS then
		for _, e in table.clone(t.raiders) do
			retire(t, e)
		end
		table.clear(t.raiders)
	end
	if t.folds == 4 then -- the shift: 2 s, no hits; the channel floods; the bellows quicken
		t.shiftUntil, t.phase = clock() + SHIFT, 2
		t.si, t.spawnAt = 0, clock() + SHIFT
		beat(t, 2.0)
		send(t.player, "phase", 2)
	elseif t.folds >= FOLDS then
		t.goal = true
		send(t.player, "forged")
	end
end

local function forge(t)
	local room, row, now = t.room, t.row, clock()
	if not t.heat then
		t.heat, t.folds, t.phase, t.si, t.smoke, t.raiders = HEAT.start, 0, 1, 0, 0, {}
		t.lastT, t.hurtAt, t.awayFor, t.spawnAt = now, now, 0, now
		beat(t, 2.4)
	end
	local dt = now - t.lastT
	t.lastT = now
	local hum, root = bodyOf(t)
	t.earned = t.folds >= 4
	if t.goal then -- (frozen: heat, hazard and fails; a fast clear waits out row.min)
		return if now - t.t0 >= row.min then "pass" else nil
	end
	if now >= (t.shiftUntil or 0) then
		t.heat = math.max(0, t.heat - HEAT.fall * dt)
	end
	if now - (t.heatSent or 0) >= 0.5 then
		t.heatSent = now
		send(t.player, "heat", t.heat)
	end
	if t.heat <= 0 then
		return "fail", "The forge went cold."
	end
	-- raiders: one in phase 1, two (100 health) in phase 2; one falls, the next steps out 3 s later
	local live = 0
	for i = #t.raiders, 1, -1 do
		local e = t.raiders[i]
		if alive(e) then
			live += 1
		else
			table.remove(t.raiders, i)
			t.spawnAt = math.max(t.spawnAt, now + 3)
		end
	end
	if live < t.phase and now >= t.spawnAt then
		raider(t, if t.phase == 1 then 120 else 100)
		t.spawnAt = now + (if live + 1 < t.phase then 1.5 else 0)
	end
	-- the molten channel: radius 43 to 47 on the floor, read here (never Touched); it bites and throws you inward
	local centre = room:GetPivot().Position
	if hum and root and hum.Health > 0 then
		local r = flat(root.Position, centre)
		if r >= 43 and r <= 47 and math.abs(root.Position.Y - centre.Y) < 8 and now - t.hurtAt >= 0.5 then
			t.hurtAt = now
			hum.Health -= 8
			local out = Vector3.new(root.Position.X - centre.X, 0, root.Position.Z - centre.Z).Unit
			if DemoConfig.SA then
				require(ReplicatedStorage.Demo.FightSim).shove(t.player, root.Position + out * 6, 34) -- (SA-J: the server's step throws the body)
			end
			if Walls.fx then
				Walls.fx:FireClient(t.player, "Shove", root.Position + out * 6, 34)
			end
			send(t.player, "burn")
		end
		local away = flat(root.Position, room.Anvil.Position) > 40
		if away and t.awayFor == 0 then
			note(t.player, "Back to the anvil! 4 s and you fail.")
		end
		t.awayFor = if away then t.awayFor + dt else 0
		if t.awayFor >= 4 then
			t.scarless = true
			return "fail", "You left the anvil."
		end
	end
	if (t.snapped or 0) >= 2 then
		return "fail", "Your guard broke twice."
	end
	if now - t.t0 > row.limit then
		return "fail", "The blade stayed cold."
	end
	return
end

-- Bellows Breath inside Wall III (Combat "Breath" -> SwordPath -> here): +12 on a pulse once, -4 off it. True: handled
function Walls.breath(player: Player): boolean
	local t = trials[player]
	if not t or t.row.rule ~= "fold" then
		return false
	end
	if t.over or t.goal or not t.heat then
		return true
	end
	local t0, gap = t.room:GetAttribute("BeatT0") :: number, t.room:GetAttribute("BeatGap") :: number
	local x = (serverNow() - t0) / gap
	local k = math.floor(x + 0.5)
	local off = (x - k) * gap
	if off >= -HEAT.before and off <= HEAT.after + LATENCY then
		if t.breathK ~= k then
			t.breathK = k
			t.heat = math.min(HEAT.max, t.heat + HEAT.good)
			send(player, "breath", true, t.heat)
		end
	else
		t.heat = math.max(0, t.heat - HEAT.bad)
		send(player, "breath", false, t.heat)
	end
	return true
end

-- Wall IV, Ashen Reflection (duel, kind A): your own ash, your own blade and Form Ledger. Floors keep every phase: 0.5
-- till the shift ends, 0.25 till the last quarter, then 0.01, which is the pass. At half it walks through the panes
local PAUSE = { early = 0.1, held = 0.45, late = 0.9 }
local GLOW = 1.1 -- s a pane glows gold before it steps out (1.0 at least)
local HIDE = 1.6 -- s gone into the glass
local STEPS = 2 -- panes it steps out of before the last quarter: one Kindled riposte (126) tops the whole 25% band
local function mirrorDef(t, base: string)
	local W = DemoConfig.WEAPONS[base]
	local sumD, sumP, top = 0, 0, W.heavy.damage
	for _, l in W.lights do
		sumD += l.damage
		sumP += l.posture
		top = math.max(top, l.damage)
	end
	local blows = Enemies.blowsOf(base, 36 / top)
	for _, b in blows do
		b.windup = math.max(0.45, b.windup)
		b.damage = math.min(36, b.damage)
	end
	local d = table.clone(DemoConfig.ENEMIES.Raider)
	d.display, d.health, d.posture, d.postureRegen, d.regenAfter = "Ashen Reflection", 4.5 * sumD, 3 * sumP, 8, 3
	d.hunter, d.leaps, d.duel, d.steady, d.look, d.weapon, d.floor = nil, nil, true, true, nil, nil, 0.5
	d.silent = true -- (it never speaks: the Raider's barks are a soldier's, not your ash's)
	d.attacks = blows
	local n = #W.lights
	t.cut, t.last, t.heavy = blows[1], blows[n], blows[n + 1]
	t.lights = table.move(blows, 1, n, 1, {})
	t.check = { anim = "Bash", windup = 0.45, active = 0.18, recover = 0.6, damage = math.min(36, blows[1].damage * 0.4), reach = 5, arc = 90 }
	return d
end

-- the Reflection's three strings after phase 1: your Ledger chain; all your lights; the heavy held 0.35 s
local function ledgerChain(t): { any }
	local prog = Profile.prog(t.player)
	local chain = (prog and prog.ledger and #prog.ledger == 3 and prog.ledger) or SwordPathShared.DEFAULT
	local out = {}
	for i, s in chain do
		local link, timing = SwordPathShared.parse(s)
		local b = if link == "finish" then table.clone(t.last)
			elseif link == "step" then table.clone(t.last)
			elseif link == "check" then table.clone(t.check)
			elseif link == "heavy" then table.clone(t.heavy)
			elseif link == "guard" then { guard = 0.8 }
			else table.clone(t.cut)
		if link == "step" then
			b.step = 5
		end
		if i > 1 then
			b.pause = PAUSE[timing or "early"]
		end
		out[i] = b
	end
	return out
end

local function mirrorPlan(t)
	return function(e, _tgt)
		if t.goal or t.over or t.hidden or clock() < (t.shiftUntil or 0) then
			return nil
		end
		local plan, rest
		if t.phase == 1 then -- one fixed cycle
			t.ci = t.ci % 4 + 1
			if t.ci == 1 then
				plan, rest = ledgerChain(t), 1.6
			elseif t.ci == 2 then
				plan, rest = { table.clone(t.lights[1]), table.clone(t.lights[2]) }, 1.5
			elseif t.ci == 3 then
				plan, rest = { table.clone(t.heavy) }, 1.8
			else
				plan, rest = { { guard = 1.2, answer = table.clone(t.cut), open = 1.2 } }, 1.5
			end
		else
			t.ci = t.ci % 3 + 1
			rest = if t.phase == 2 then 1.6 else 1.5
			if t.ci == 1 then
				plan = ledgerChain(t)
			elseif t.ci == 2 then
				plan = {}
				for i, b in t.lights do
					plan[i] = table.clone(b)
				end
			else
				local h = table.clone(t.heavy)
				h.feint = true -- (held 0.35 s, Enemies.attack)
				plan = { h }
			end
		end
		e.trial.rest = rest
		if t.phase == 2 then -- back through the glass once this string is done
			local long = 0.4
			for _, b in plan do
				long += (b.pause or 0) + (b.guard or 0) + (if b.step then 0.25 else 0) + (b.windup or 0) + (b.active or 0) + (b.recover or 0) + (if b.feint then 0.35 else 0)
			end
			t.backAt = clock() + long
		end
		return plan
	end
end

-- into the glass: parked at Hidden, anchored and busy (the AI does not think there; no blow lands: Rising)
local function hide(t, e)
	t.hidden = clock()
	e.epoch += 1
	e.busy, e.state = true, "Rising"
	CollectionService:RemoveTag(e.model, "DemoEnemy")
	e.root.Anchored = true
	e.model:PivotTo(t.room.Hidden.CFrame + Vector3.new(0, 3, 0))
	t.pane = nil
end

-- a reflection's body: one colour and material, gold eyes, no clothes, never a name but its own
local function ashen(model: Model, colour: Color3, material: Enum.Material)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color, d.Material = colour, material
		elseif d:IsA("SurfaceAppearance") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
			d:Destroy()
		elseif d:IsA("Decal") then
			d.Color3 = Color3.fromRGB(255, 200, 90)
		end
	end
end

-- out of a pane (or MirrorSpot), facing you, on the fight again
local function emerge(t, e, at: CFrame)
	t.hidden, t.backAt = nil, nil
	if t.phase == 2 then
		t.steps = (t.steps or 0) + 1
	end
	local _, root = bodyOf(t)
	local look = if root then Vector3.new(root.Position.X, at.Position.Y, root.Position.Z) else at.Position + at.LookVector
	e.model:PivotTo(CFrame.lookAt(at.Position, look) + Vector3.new(0, 3, 0))
	e.root.Anchored = false
	pcall(e.root.SetNetworkOwner, e.root, nil)
	CollectionService:AddTag(e.model, "DemoEnemy")
	e.state, e.busy = "Active", false
	e.cooldown = clock() + 0.2
	AI.provoked(e, t.player)
end

-- the next pane by this try's fixed order: never the last one, never one within 10 studs of you
local function nextPane(t): number
	local _, root = bodyOf(t)
	for _ = 1, #t.order do
		t.oi = t.oi % #t.order + 1
		local n = t.order[t.oi]
		local out = t.paneOf(n).Out.Position
		if n ~= t.lastPane and not (root and flat(root.Position, out) < 10) then
			t.lastPane = n
			return n
		end
	end
	return (t.lastPane or 0) % #t.order + 1
end

-- a glass room's panes (p5_spec 7.3): Ashen's Pane<n> holds Glass, the Reflection That Casts' Glass<n> holds Pane. The
-- pane order is fixed for each try number
local function panes(t, model: string, glass: string, count: number)
	t.paneOf = function(n: number): Model
		return t.room[model .. n]
	end
	t.paneGlass = function(n: number): BasePart
		return t.room[model .. n][glass]
	end
	local prog = Profile.prog(t.player)
	local w = prog and prog.walls[t.key]
	local rng = Random.new(4000 + (if w then w.tries else 0))
	t.order = {}
	for i = 1, count do
		table.insert(t.order, rng:NextInteger(1, #t.order + 1), i)
	end
end

local function glow(t, n: number, on: boolean)
	local glass = t.paneGlass(n)
	local light = glass:FindFirstChild("Light") :: PointLight?
	if light then
		light.Enabled = on
		if t.key ~= "magic.t4" then -- (the glass hall keeps its pane's own mint: gold would sink into its champagne trim)
			light.Color = Color3.fromRGB(255, 196, 96)
		end
	end
	local skin = t.key == "magic.t4" and glass:FindFirstChildOfClass("SurfaceAppearance")
	if skin then -- the pane itself turns mint, so it reads at noon where a light alone does not
		pcall(function() -- shortcut: pcall only because this tint was set from the plugin, not yet seen in a play test; drop it once one has
			skin.Color = if on then Color3.fromRGB(150, 240, 220) else Color3.new(1, 1, 1)
		end)
	end
	glass:SetAttribute("Glow", on or nil)
end

local function crack(t, frac: number)
	t.cracks += 1
	local c = t.paneOf(t.order[(t.cracks * 3) % #t.order + 1]):FindFirstChild("Crack") :: BasePart?
	if c then
		c.Transparency = 0
	end
	send(t.player, "crack", frac)
end

local function duel(t)
	local room, row, now = t.room, t.row, clock()
	if not t.phase then
		t.phase, t.ci, t.cracks, t.oi, t.outFor, t.lastT = 1, 0, 0, 0, 0, now
		panes(t, "Pane", "Glass", 8)
		local body = t.body
		local id = body:GetAttribute("Weapon")
		local W = DemoConfig.WEAPONS[id] or DemoConfig.WEAPONS.longsword
		local base = W.base or (if DemoConfig.WEAPONS[id] then id else "longsword")
		local data = Profile.get(t.player)
		local model = Enemies.rig("Ashen Reflection", data and data.choice, base)
		model:ScaleTo(1)
		ashen(model, ASH, Enum.Material.Slate)
		local e = spawn(t, "Raider", "MirrorSpot", { rest = 1.6, steady = true, plan = mirrorPlan(t) }, { model = model, def = mirrorDef(t, base) })
		if not e then
			return "void"
		end
		model.Name = "Ashen Reflection"
		model:SetAttribute("Display", "Ashen Reflection")
		t.mirror = e
	end
	local dt = now - t.lastT
	t.lastT = now
	local e = t.mirror
	if t.goal then
		return if now - t.t0 >= row.min then "pass" else nil
	end
	local hum, root = bodyOf(t)
	-- out of the hall 2 s fails (a body over the bound or below the water)
	local centre = room:GetPivot().Position
	local out = root ~= nil and (flat(root.Position, centre) > 58 or root.Position.Y < centre.Y - 6)
	if out and t.outFor == 0 then
		note(t.player, "Back into the hall! 2 s and you fail.")
	end
	t.outFor = if out then t.outFor + dt else 0
	if t.outFor >= 2 then
		t.scarless = true
		return "fail", "You left the hall."
	end
	if now - t.t0 > row.limit then
		return "fail", "Your reflection outlasted you."
	end
	if not alive(e) then
		return
	end
	local frac = e.humanoid.Health / e.humanoid.MaxHealth
	for _, at in { 0.75, 0.5, 0.25 } do
		if frac <= at + 1e-3 and t.cracks < table.find({ 0.75, 0.5, 0.25 }, at) :: number then
			crack(t, at)
		end
	end
	if t.phase == 1 and frac <= 0.5 + 1e-3 then -- the shift: 2 s, no hits; every pane rings; it steps back into a mirror
		t.phase, t.shiftUntil, t.earned = 2, now + SHIFT, true
		e.epoch += 1
		e.busy, e.state = true, "Rising"
		e.root.Anchored = true
		send(t.player, "phase", 2)
	elseif t.phase == 2 and t.shiftUntil and now >= t.shiftUntil then
		t.shiftUntil = nil
		e.def.floor = 0.25
		hide(t, e)
	elseif t.phase == 2 and frac <= 0.25 + 1e-3 and (t.steps or 0) >= STEPS then -- the last quarter: it stays in the hall
		t.phase = 3
		e.def.floor = 0.01
		if t.pane then
			glow(t, t.pane, false)
		end
		if t.hidden then
			emerge(t, e, room.MirrorSpot.CFrame)
		end
		send(t.player, "phase", 3)
	elseif t.phase == 2 and not t.shiftUntil then
		if t.hidden then
			local gone = now - t.hidden
			if not t.pane and gone >= HIDE - GLOW then
				t.pane = nextPane(t)
				glow(t, t.pane, true)
				send(t.player, "pane", t.pane, t.paneGlass(t.pane).Position)
			elseif t.pane and gone >= HIDE then
				glow(t, t.pane, false)
				emerge(t, e, t.paneOf(t.pane).Out.CFrame)
			end
		elseif t.backAt and now >= t.backAt and not e.swinging then
			hide(t, e)
		end
	elseif t.phase == 3 and frac <= 0.01 + 1e-3 then -- the last floor reached: the pass. It bows (the body stays till finish)
		t.goal = true
		t.keep = e.model
		retire(t, e, true)
		e.root.Anchored = true
		send(t.player, "bow", e.model)
	end
	return
end

-- Wall III magic, Sela's Lesson (bells, kind D + F): strike a foe on each bell to keep her four lamps lit. Ash Acolytes
-- climb the stairs and snuff lamps; after six tolls the Grey Lampbearer comes, and only a Sear on it at the Great Bell
-- (the twelfth toll) ends it. Walls.toll judges every answer
local ACOLYTE = { health = 40, posture = 30, blow = { 0.6, 14, 6 }, snuff = 3, near = 8 } -- blow: windup, damage, reach
local BEARER = { health = 220, posture = 120, sweep = { 0.7, 22, 9 }, arc = { 0.9, 18, 30 }, snuff = 2, floor = 0.2, stun = 1.5, arcGap = 5 }
local STAIRS = { 1, 3, 2, 4 } -- (the same every try)
local GREAT = 12
local BELL = { before = 0.2, after = 0.25 } -- s round a bell a kit spell's request may answer it (+ LATENCY)
local function ashFoe(name: string, health: number, posture: number, blows: { { number } }, colour: Color3)
	local d = ashRaider(health)
	d.display, d.posture, d.colour = name, posture, colour
	local r = DemoConfig.ENEMIES.Raider
	d.attacks = {}
	for i, b in blows do
		local a = table.clone(r.attacks[i])
		a.windup, a.damage, a.reach = b[1], b[2], b[3]
		d.attacks[i] = a
	end
	d.reach = blows[1][3]
	return d
end

local function lampLit(t, i: number, on: boolean)
	t.lit[i] = on
	local flame = t.room["Lamp" .. i].Flame :: BasePart
	flame.Transparency = if on then 0 else 1
	flame.Size = Vector3.new(0.6, 1.2, 0.6)
	flame.Color = Color3.fromRGB(255, 196, 110)
	local light = flame:FindFirstChild("Light") :: PointLight?
	if light then
		light.Enabled = on
	end
end

local function lampsLit(t): number
	local n = 0
	for _, on in t.lit do
		n += if on then 1 else 0
	end
	return n
end

-- one toll more (an answered bell, or DevWall): a dark lamp lights; the sixth starts the shift
local function tollUp(t)
	t.tolls += 1
	local dark = table.find(t.lit, false)
	if dark then
		lampLit(t, dark, true)
	end
	if t.tolls == 6 then -- the shift: 2 s, no hits; a ward of the city lights; the bells quicken
		t.shiftUntil, t.phase = clock() + SHIFT, 2
		beat(t, 2.5)
		send(t.player, "phase", 2)
	end
	send(t.player, "toll", t.tolls, lampsLit(t))
end

-- a foe of the tower walks itself (busy) to its lamp; within reach of you the AI has it fight. True: it walks
local function drive(t, e, goal: Vector3?): boolean
	local _, root = bodyOf(t)
	local calm = clock() < (t.shiftUntil or 0) or clock() < (e.trial.stunUntil or 0)
	if not calm and root and flat(root.Position, e.root.Position) <= ACOLYTE.near then
		if t.walk[e] then
			t.walk[e] = nil
			e.busy = false
		end
		return false
	end
	if e.swinging then
		return false
	end
	if not t.walk[e] then
		t.walk[e] = true
		e.epoch += 1 -- (whatever the AI was doing ends)
		e.busy = true
	end
	if goal and not calm then
		AI.moveTo(e, goal, 10)
	else
		e.humanoid:MoveTo(e.root.Position)
	end
	return true
end

-- an Acolyte's or the Lampbearer's lamp: the nearest lit one, and its snuffing (3 s, or 2 for the Lampbearer; a hit on an
-- Acolyte, or a toll on or a posture break of the Lampbearer, stops it; the flame shrinks, gold for the Lampbearer)
local function snuffer(t, e, now: number, bearer: boolean)
	local ch = t.chan[e]
	if ch and (not t.lit[ch.lamp] or (if bearer then (t.tolledAt[e.model] or 0) > ch.t0 or e.model:GetAttribute("Broken") == true or now < (e.trial.stunUntil or 0) else e.lastHurt > ch.t0)) then
		if t.lit[ch.lamp] then
			lampLit(t, ch.lamp, true) -- (the flame back as it was)
		end
		t.chan[e], ch = nil, nil
	end
	local best, bd = nil, math.huge
	for i = 1, 4 do
		local d = flat(e.root.Position, t.room["Lamp" .. i].Snuff.Position)
		if t.lit[i] and d < bd then
			best, bd = i, d
		end
	end
	if not best then
		return
	end
	local at = t.room["Lamp" .. (if ch then ch.lamp else best)].Snuff.Position
	if not drive(t, e, if ch then nil else at) then
		if ch then -- (it turned to fight you: the channel is broken)
			lampLit(t, ch.lamp, true)
		end
		t.chan[e] = nil
		return
	end
	if not ch and bd <= 3 then
		t.chan[e] = { lamp = best, t0 = now }
	elseif ch then
		local k = (now - ch.t0) / (if bearer then BEARER.snuff else ACOLYTE.snuff)
		local flame = t.room["Lamp" .. ch.lamp].Flame :: BasePart
		flame.Size = Vector3.new(0.6, 1.2, 0.6) * math.max(0.2, 1 - k * 0.8)
		if bearer then
			flame.Color = Color3.fromRGB(255, 214, 120)
		end
		if k >= 1 then
			t.chan[e] = nil
			lampLit(t, ch.lamp, false)
			send(t.player, "lamps", lampsLit(t))
		end
	end
end

local function bells(t)
	local room, row, now = t.room, t.row, clock()
	if not t.tolls then
		t.tolls, t.phase, t.si, t.lastT, t.awayFor = 0, 1, 0, now, 0
		t.lit, t.walk, t.chan, t.tolledAt, t.acolytes = { true, true, true, true }, {}, {}, {}, {}
		t.spawnAt = now
		beat(t, 3.0)
		send(t.player, "toll", 0, 4)
	end
	local dt = now - t.lastT
	t.lastT = now
	t.earned = t.tolls >= 6
	if t.goal then
		return if now - t.t0 >= row.min then "pass" else nil
	end
	local hum, root = bodyOf(t)
	local centre = room:GetPivot().Position
	if root and root.Position.Y < centre.Y - 20 then
		return "fail", "You fell from the tower."
	end
	if lampsLit(t) == 0 then
		return "fail", "The tower went dark."
	end
	if root and hum and hum.Health > 0 then
		local away = flat(root.Position, room.Lectern.Position) > 48
		if away and t.awayFor == 0 then
			note(t.player, "Back onto the tower! 4 s and you fail.")
		end
		t.awayFor = if away then t.awayFor + dt else 0
		if t.awayFor >= 4 then
			t.scarless = true
			return "fail", "You left the tower."
		end
	end
	if now - t.t0 > row.limit then
		return "fail", "The bells fell silent."
	end
	-- Acolytes: one every 6 s up the stairs in order; 2 alive at most, 3 once the Lampbearer is up
	for i = #t.acolytes, 1, -1 do
		if not alive(t.acolytes[i]) then
			t.walk[t.acolytes[i]], t.chan[t.acolytes[i]] = nil, nil
			table.remove(t.acolytes, i)
		end
	end
	if now >= t.spawnAt and now >= (t.shiftUntil or 0) and #t.acolytes < (if t.phase == 1 then 2 else 3) then
		t.si = t.si % 4 + 1
		local e = spawn(t, "Raider", "Stair" .. STAIRS[t.si], { rest = 1.8, steady = true }, { def = ashFoe("Ash Acolyte", ACOLYTE.health, ACOLYTE.posture, { ACOLYTE.blow }, ASH) })
		if e then
			table.insert(t.acolytes, e)
		end
		t.spawnAt = now + 6
	end
	for _, e in t.acolytes do
		snuffer(t, e, now, false)
	end
	-- the Grey Lampbearer: up Stair1 once the shift is over; never under its floor before the Great Bell
	if t.phase == 2 and not t.bearer and now >= (t.shiftUntil or 0) then
		t.bearer = spawn(t, "Raider", "Stair1", { rest = 1.8, steady = true }, { def = ashFoe("Grey Lampbearer", BEARER.health, BEARER.posture, { BEARER.sweep }, Color3.fromRGB(150, 150, 152)) })
		if t.bearer then
			t.bearer.def.floor = BEARER.floor
			t.arcAt = now + BEARER.arcGap
		end
	end
	local b = t.bearer
	if b and alive(b) then
		if not b.trial.floored and b.humanoid.Health <= b.humanoid.MaxHealth * BEARER.floor + 1e-3 then
			b.trial.floored = true -- (at the floor: it staggers once and walks on)
			b.trial.stunUntil = now + BEARER.stun
		end
		snuffer(t, b, now, true)
		-- the Ash Arc: thrown from range while it walks (its lantern dims first); roll or Glintstep past it
		if root and now >= t.arcAt and t.walk[b] and not t.chan[b] and flat(root.Position, b.root.Position) <= BEARER.arc[3] and now >= (b.trial.stunUntil or 0) then
			t.arcAt = now + BEARER.arcGap
			send(t.player, "arc", b.model, BEARER.arc[1])
			-- shortcut: the Ash Arc flies as a Missiles stone (its look and its tell are the stone's); a drawn arc when the FX pass comes
			task.spawn(Missiles.throw, b.model, t.player, b.root.Position + Vector3.new(0, 2, 0), "stone", BEARER.arc[2], 50, BEARER.arc[1])
		end
	end
	return
end

-- Walls.toll (Weave, a kit spell landed in a trial): a bell answered if its request came 0.2 s before to 0.25 s (+
-- LATENCY) after the bell, on one of this Wall's foes; once a bell. The twelfth (the Great Bell) only as a Sear on the
-- Lampbearer: any other answer lights a lamp and the Great Bell rings again
function Walls.toll(player: Player, row: any, foe: Model, sear: boolean)
	local t = trials[player]
	if not t or t.over or t.goal or t.row.rule ~= "bells" or not t.tolls or clock() < (t.shiftUntil or 0) or typeof(row.sentAt) ~= "number" then
		return
	end
	local ours = false
	for _, e in t.foes do
		ours = ours or e.model == foe
	end
	local t0, gap = t.room:GetAttribute("BeatT0") :: number, t.room:GetAttribute("BeatGap") :: number
	local x = (row.sentAt - t0) / gap
	local k = math.floor(x + 0.5)
	local off = (x - k) * gap
	if not ours or off < -BELL.before or off > BELL.after + LATENCY or t.bellK == k then
		return
	end
	t.bellK = k
	t.tolledAt[foe] = clock()
	if t.tolls < GREAT - 1 then
		tollUp(t)
		return
	end
	local b = t.bearer
	if sear and b and foe == b.model and alive(b) then -- the Great Bell: the Lampbearer goes down, the ash stops
		t.tolls, t.goal = GREAT, true
		for _, e in table.clone(t.acolytes) do
			retire(t, e)
		end
		b.def.floor = nil
		retire(t, b)
		send(player, "toll", GREAT, lampsLit(t))
		send(player, "great")
	else
		local dark = table.find(t.lit, false)
		if dark then
			lampLit(t, dark, true)
		end
		send(player, "toll", t.tolls, lampsLit(t))
	end
end

-- Wall IV magic, The Reflection That Casts (glass, kind A): your four slots cast back at you. Floors as Ashen's. At half
-- every pane lifts and turns to you (on the server: the hitbox is where it is drawn) and it hides in the glass; a pane glows
-- and it casts from that pane's Out. A spell of yours on the glowing Pane turns it back (Walls.pane)
local CAST_GAP = 1.2 -- s from one release to the next in a cycle
local OPEN = 1.5 -- s it stands open after a cast turned back
local OUT_AFTER = 1.6 -- s after a pane's cast before it steps out
local WHITE = Color3.fromRGB(226, 224, 218)
local function castDef(): any
	local r = DemoConfig.ENEMIES.Raider
	local d = table.clone(r)
	d.display, d.health, d.posture, d.postureRegen, d.regenAfter = "The Reflection That Casts", 400, 180, 8, 3
	d.hunter, d.leaps, d.duel, d.steady, d.look, d.weapon, d.floor = nil, nil, true, true, nil, nil, 0.5
	d.silent, d.noGuard, d.reach = true, true, 24 -- (it keeps about 24 off, and has no guard: open between casts)
	local cut = table.clone(r.attacks[1])
	cut.windup, cut.damage, cut.reach = 0.5, 14, 6
	d.attacks = { cut }
	return d
end

local function slotCast(t, n: number, first: boolean): any
	local id = t.kit[n]
	local windup = math.max(Weave.NPC_WINDUP, WeaveShared.BY[id].windup)
	return { cast = id, windup = windup, pause = if first then nil else math.max(0, CAST_GAP - windup) }
end

local function castPlan(t)
	return function(e, _tgt)
		if t.goal or t.over or t.hidden or clock() < (t.shiftUntil or 0) or clock() < (t.openUntil or 0) then
			return nil
		end
		local plan, long = {}, 0.4
		if t.phase == 2 then -- out of the glass: two slots, then back in
			for i = 1, 2 do
				t.ci = t.ci % #t.kit + 1
				plan[i] = slotCast(t, t.ci, i == 1)
			end
		else -- the full cycle, the same every time
			for i = 1, #t.kit do
				plan[i] = slotCast(t, i, i == 1)
			end
		end
		for _, b in plan do
			long += (b.pause or 0) + b.windup
		end
		e.trial.rest = if t.phase == 1 then 2.0 else 1.6
		if t.phase == 2 then
			t.backAt = clock() + long + e.trial.rest
		end
		return plan
	end
end

-- at the shift every Pane (not Solid) lifts 2 and turns about its centre to face you, on the server; Rim and Crack go with it
local function turnPanes(t)
	local _, root = bodyOf(t)
	local centre = t.room:GetPivot().Position
	for n = 1, #t.order do
		local g = t.paneOf(n)
		local at = t.paneGlass(n).Position
		local to = if root then root.Position else centre
		local a = math.atan2(-(centre.X - at.X), -(centre.Z - at.Z))
		local b = math.atan2(-(to.X - at.X), -(to.Z - at.Z))
		local turn = CFrame.new(at) * CFrame.Angles(0, b - a, 0) * CFrame.new(-at) + Vector3.new(0, 2, 0)
		for _, part in { g:FindFirstChild("Pane"), g:FindFirstChild("Rim"), g:FindFirstChild("Crack") } do
			(part :: BasePart).CFrame = turn * (part :: BasePart).CFrame
		end
	end
end

local function glass(t)
	local room, row, now = t.room, t.row, clock()
	if not t.phase then
		t.phase, t.ci, t.cracks, t.oi, t.outFor, t.lastT = 1, 0, 0, 0, 0, now
		panes(t, "Glass", "Pane", 6)
		local id = t.body:GetAttribute("Weapon")
		local W = DemoConfig.WEAPONS[id] or DemoConfig.WEAPONS.longsword
		local base = W.base or (if DemoConfig.WEAPONS[id] then id else "longsword")
		local data = Profile.get(t.player)
		local model = Enemies.rig("The Reflection That Casts", data and data.choice, base)
		model:ScaleTo(1)
		ashen(model, WHITE, Enum.Material.SmoothPlastic)
		local e = spawn(t, "Raider", "MirrorSpot", { rest = 2.0, steady = true, plan = castPlan(t) }, { model = model, def = castDef() })
		if not e then
			return "void"
		end
		e.speed = 0.55 -- (it walks to keep its range, never runs)
		model.Name = "The Reflection That Casts"
		model:SetAttribute("Display", "The Reflection That Casts")
		t.mirror = e
	end
	local dt = now - t.lastT
	t.lastT = now
	local e = t.mirror
	if t.goal then
		return if now - t.t0 >= row.min then "pass" else nil
	end
	local _, root = bodyOf(t)
	local centre = room:GetPivot().Position
	local out = root ~= nil and (flat(root.Position, centre) > 58 or root.Position.Y < centre.Y - 6)
	if out and t.outFor == 0 then
		note(t.player, "Back into the hall! 2 s and you fail.")
	end
	t.outFor = if out then t.outFor + dt else 0
	if t.outFor >= 2 then
		t.scarless = true
		return "fail", "You left the hall."
	end
	if now - t.t0 > row.limit then
		return "fail", "Your reflection outlasted you."
	end
	if not alive(e) then
		return
	end
	local frac = e.humanoid.Health / e.humanoid.MaxHealth
	for _, at in { 0.75, 0.5, 0.25 } do
		if frac <= at + 1e-3 and t.cracks < table.find({ 0.75, 0.5, 0.25 }, at) :: number then
			crack(t, at)
		end
	end
	if t.phase == 1 and frac <= 0.5 + 1e-3 then -- the shift: 2 s, no hits; the panes turn to you; it steps into the glass
		t.phase, t.shiftUntil, t.earned = 2, now + SHIFT, true
		e.epoch += 1
		e.busy, e.state = true, "Rising"
		e.root.Anchored = true
		turnPanes(t)
		send(t.player, "phase", 2)
	elseif t.phase == 2 and t.shiftUntil and now >= t.shiftUntil then
		t.shiftUntil = nil
		e.def.floor = 0.25
		hide(t, e)
	elseif t.phase == 2 and frac <= 0.25 + 1e-3 and (t.steps or 0) >= STEPS then -- the last quarter: it stays out
		t.phase, t.paneCast = 3, nil
		e.def.floor = 0.01
		if t.pane then
			glow(t, t.pane, false)
		end
		if t.hidden then
			emerge(t, e, room.MirrorSpot.CFrame)
		end
		send(t.player, "phase", 3)
	elseif t.phase == 2 and not t.shiftUntil then
		if t.hidden then
			local gone = now - t.hidden
			if not t.pane and gone >= HIDE - GLOW then
				t.pane = nextPane(t)
				glow(t, t.pane, true)
				send(t.player, "pane", t.pane, t.paneGlass(t.pane).Position)
			elseif t.pane and gone >= HIDE and t.paneCast == nil then -- its cast from that pane's Out (it stays parked at Hidden)
				local token, n = {}, t.pane
				t.paneCast = token
				t.ci = t.ci % #t.kit + 1
				local id = t.kit[t.ci]
				task.spawn(function()
					if Enemies.npcCast then
						Enemies.npcCast(e.model, id, t.player, t.paneOf(n).Out.CFrame, WeaveShared.BY[id].windup, function()
							return t.paneCast == token and not t.over
						end)
					end
					if t.paneCast == token then -- (the glow missed: it steps out after a while)
						glow(t, n, false)
						t.paneCast, t.castAt = false, clock()
					end
				end)
			elseif t.pane and t.paneCast == false and now - t.castAt >= OUT_AFTER then
				local n = t.pane
				t.paneCast = nil
				emerge(t, e, t.paneOf(n).Out.CFrame)
			end
		elseif t.backAt and now >= t.backAt and not e.swinging then
			hide(t, e)
		end
	elseif t.phase == 3 and frac <= 0.01 + 1e-3 then -- the last floor: the pass. It lowers its hands (the body stays till finish)
		t.goal = true
		t.keep = e.model
		retire(t, e, true)
		e.root.Anchored = true
		send(t.player, "bow", e.model)
	end
	return
end

-- Walls.pane (Weave's second query hit the glowing Pane): the Reflection's cast is lost, it steps out of that pane's Out
-- and takes your spell's blow, open for OPEN s
function Walls.pane(player: Player, row: any, pane: BasePart)
	local t = trials[player]
	local e = t and t.mirror
	if not t or t.over or t.goal or t.row.rule ~= "glass" or not t.hidden or not t.pane or t.paneGlass(t.pane) ~= pane or t.paneCast == false or not e then
		return
	end
	local n = t.pane
	t.paneCast = nil
	glow(t, n, false)
	emerge(t, e, t.paneOf(n).Out.CFrame)
	t.openUntil = clock() + OPEN
	Enemies.damage(e.model, row.damage or 0, row.posture or 0, player, { spell = row.id })
	send(player, "turned", n)
end

-- the pane a spell may turn back now (Weave's Include query), or nil
local function glowing(player: Player): BasePart?
	local t = trials[player]
	if not t or t.over or t.row.rule ~= "glass" or not t.hidden or not t.pane or t.paneCast == false then -- (the whole glow: before its cast and in its windup)
		return nil
	end
	return t.paneGlass(t.pane)
end

do -- fair rules (p5_spec 7): every trial tell 0.4 s or more (the blows here, the casts' floor), a pane glows 1.0 s or more
	assert(ACOLYTE.blow[1] >= 0.4 and BEARER.sweep[1] >= 0.4 and BEARER.arc[1] >= 0.4 and Weave.NPC_WINDUP >= 0.4 and GLOW >= 1.0, "[Walls] a tell under 0.4 s")
	assert(ACOLYTE.blow[2] <= 40 and BEARER.sweep[2] <= 40 and BEARER.arc[2] <= 40, "[Walls] a hit over 40")
end

local RUN = { Thicket = thicket, Hedge = hedge, ThornwardCrossing = crossing, FirstKindledBlade = forge, AshenReflection = duel, SelasLesson = bells, ReflectionThatCasts = glass }

----- Pocket (3.6) -----
local serve: () -> ()

local function clearFoes(t)
	for _, e in t.foes do
		if e.model.Parent and not e.model:GetAttribute("Dead") then
			Enemies.remove(e.model)
		end
	end
end

local function finish(t)
	local player = t.player
	clearFoes(t)
	for _, c in t.links do
		c:Disconnect()
	end
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	if body and body == t.body then -- (before InTrial goes: a leave in the fade must not count its blows as a death)
		if Downed.isDown(body) then
			Downed.revive(body)
		end
		body:SetAttribute("BlowAt", nil)
	end
	local function fit(): boolean
		return body ~= nil and hum ~= nil and hum.Health > 0 and body == t.body and body == player.Character
	end
	if fit() then -- (home loads first: no waiting once the screen is black)
		pcall(player.RequestStreamAroundAsync, player, t.home.Position, 5)
	end
	if player.Parent then
		player:SetAttribute("InTrial", nil) -- (the client fades to black; the move waits for it, as in start)
		player:SetAttribute("WallKit", nil)
		if t.slept then -- (everything wakes: your race, rolls, Nature, loadout, flasks and Ember)
			Walls.rekit(player)
			if Walls.remember then -- (owner 12-08: a magician's emptied thorn slots reach the save on the way out, not at the next spawn)
				Walls.remember(player)
			end
			Combat.wake(player, t.slept)
		end
		task.wait(0.6)
	end
	if body and hum and fit() then
		hum.Health = hum.MaxHealth -- (the Inner Hall is a dream: its hurt stays there)
		body:PivotTo(t.home)
		-- a fresh body's grace (DemoServer spawnBody): no blow lands, no foe marks it. No camping the brazier
		body:SetAttribute("SpawnGrace", workspace:GetServerTimeNow() + DemoConfig.PLAYER.spawnGrace)
		body:SetAttribute("RespawnGrace", clock() + DemoConfig.PLAYER.spawnGrace)
		if t.passed and Walls.fx then
			Walls.fx:FireAllClients("Wall", "seen", body)
		end
	end -- (a dead body is left to spawnBody)
	-- (the floor and Walls.inside go only now: nobody falls out of the world on the way home, or dies of it)
	if t.keep then -- (Wall IV's bowing body)
		t.keep:Destroy()
	end
	t.room:Destroy()
	slots[t.slot] = nil
	trials[player] = nil
	task.defer(serve)
end

local hookWake: (any) -> ()
local watch: (any) -> ()

-- after Hold the Hedge: the Crossing in the same slot while this life has no path (the Line skips it), else the way
-- home. The Hedge's foes, links and snaps go and the body is healed before the move; the Hedge goes after it. The kit
-- (t.slept) and the saved home place carry over
local function cross(t)
	local player, body = t.player, t.body
	local hum = body:FindFirstChildOfClass("Humanoid")
	local template = ServerStorage:FindFirstChild("Walls") and ServerStorage.Walls:FindFirstChild(WALLS.choice.room)
	if Progress.nextWall(player) ~= "choice" or not player.Parent or player.Character ~= body or not hum or hum.Health <= 0 then
		finish(t)
		return
	elseif not template then
		warn("Walls: no room " .. WALLS.choice.room)
		finish(t)
		return
	end
	clearFoes(t)
	for _, c in t.links do
		c:Disconnect()
	end
	t.snapped = nil
	if Downed.isDown(body) then
		Downed.revive(body)
	end
	hum.Health = hum.MaxHealth
	local room = template:Clone()
	room.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	room:PivotTo(slotCFrame(t.slot))
	room.Parent = workspace
	pcall(player.RequestStreamAroundAsync, player, room.Entry.Position, 5)
	if not player.Parent or player.Character ~= body or hum.Health <= 0 then -- (gone, dead or moved on in that wait: the Hedge's links are already cut)
		room:Destroy()
		finish(t)
		return
	end
	local c = { player = player, key = "choice", row = WALLS.choice, room = room, slot = t.slot, body = body, home = t.home,
		foes = {}, links = {}, scars = 0, t0 = clock(), slept = t.slept, passed = t.passed } -- (passed: the Hedge's "seen" on the way home)
	trials[player] = c
	body:SetAttribute("BlowAt", nil)
	body:PivotTo(room.Entry.CFrame + Vector3.new(0, 3, 0))
	t.room:Destroy()
	player:SetAttribute("InTrial", "choice")
	send(player, "enter", "choice", 0)
	hookWake(c)
	watch(c)
end

-- the end of a try: records it, tells the player, takes them home (a pass waits row.stay for the moment first)
local function close(t, outcome: string, why: string?)
	if t.over then
		return
	end
	t.over = true
	local player, key, row = t.player, t.key, t.row
	if row.rule == "choice" then -- (the Crossing: never Progress.pass or fail; no try, Scar or Seeds. Only home)
		if not t.chosen then -- (a session rest, never saved: out of reach of PvP for at most half the time)
			local now = clock()
			Progress.crossRest[player.UserId] = now + math.max(CROSS_REST, now - t.t0)
		end
		task.spawn(finish, t)
		return
	end
	local took = clock() - t.t0
	if outcome == "pass" and not t.forced then
		local min = if row.hold and not t.cleared then t.need - t.pushed - 1 else row.min
		if took < min then
			warn(("Walls: %d passed %s in %.1f s (min %.1f), thrown out"):format(player.UserId, key, took, min))
			outcome, why, t.scarless = "fail", "Too fast.", true
		end
	end
	-- (dev help never reaches a real save, but for the owner's own "Win this Wall": t.forced, Walls.devWin)
	if outcome == "pass" and not t.forced and not RunService:IsStudio() and (player:GetAttribute("DevGod") or t.body:GetAttribute("DevGod")) then
		outcome = "void"
	end
	if outcome == "pass" then
		clearFoes(t) -- (no blow lands in the write or the reward moment)
		local eye, path, cleared = Progress.pass(player, key, row.tier)
		t.passed = true
		-- (the client: the sigil, then the Ember Core opens `eye`, then a cleared stain burns off; stay covers it, and is the
		-- same with no stain: InTrial is seen by all)
		send(player, "break", row.tier, row.line, eye, path, cleared, key) -- (key: the client's MOMENT row)
		task.delay(row.stay, if row.tier == 2 then cross else finish, t)
		return
	end
	if outcome ~= "void" then
		local scars, scar = Progress.fail(player, key, t.earned == true and not t.scarless, took)
		if player.Parent then
			send(player, "fail", why or "You woke.", scar, scars)
		end
	end
	task.spawn(finish, t) -- (it yields, and a leaving player's save must not wait for it)
end

-- forced: a dev sent this player (Walls.devSend): any built Wall, past its rest or closed counters; the body checks hold
local function start(player: Player, key: string, i: number, forced: boolean?)
	local row = WALLS[key]
	local template = ServerStorage:FindFirstChild("Walls") and ServerStorage.Walls:FindFirstChild(row.room)
	local body = player.Character
	if not template or not body then
		warn("Walls: no room " .. row.room)
		return
	end
	busy[player] = true
	slots[i] = player
	-- the room loads first, with you still in the world (and open to a blow): the entry words, the fade and the clock
	-- all start from the move
	local room = template:Clone()
	room.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	room:PivotTo(slotCFrame(i))
	room.Parent = workspace
	send(player, "opens")
	pcall(player.RequestStreamAroundAsync, player, slotCFrame(i).Position, 5)
	busy[player] = nil
	local why, still = refuse(player)
	if forced then
		why = Walls.unrest(player)
		still = if why then nil else key
	end
	if still ~= key or player.Character ~= body then -- (struck, gone or moved on in that wait)
		room:Destroy()
		slots[i] = nil
		if player.Parent then
			note(player, why or "")
		end
		task.defer(serve)
		return
	end
	busy[player] = true
	local scars = Progress.scars(player, key)
	local t = {
		player = player, key = key, row = row, room = room, slot = i, body = body, home = body:GetPivot(),
		foes = {}, links = {}, scars = scars, t0 = clock() + 0.6 + BRIEF,
	}
	trials[player] = t
	player:SetAttribute("InTrial", key)
	send(player, "enter", key, scars)
	task.wait(0.6) -- (the client fades)
	busy[player] = nil
	if t.over then
		return
	end
	if not player.Parent or player.Character ~= body then
		t.scarless = true
		close(t, "fail", "You woke.")
		return
	end
	-- everyone starts even: no ward, cloak or tether comes in
	t.slept = Combat.sleep(player, row.flasks, row.ember or EMBER)
	if row.kit then -- (Weave.cast takes only these inside; the client's bar shows them)
		t.kit = kitOf(player, row)
		player:SetAttribute("WallKit", table.concat(t.kit, " "))
	end
	Walls.rekit(player)
	for _, attr in { "GuardUntil", "WardedUntil", "RootedUntil", "MantleUntil", "SpawnGrace", "RespawnGrace" } do
		body:SetAttribute(attr, nil)
	end
	player:SetAttribute("TetherUntil", nil)
	if row.rule == "choice" then
		body:SetAttribute("BlowAt", nil)
	end
	body:PivotTo(room.Entry.CFrame + Vector3.new(0, 3, 0))
	hookWake(t)
	table.insert(t.links, body:GetAttributeChangedSignal("GuardBroken"):Connect(function()
		if body:GetAttribute("GuardBroken") then
			t.snapped = (t.snapped or 0) + 1
		end
	end))
	task.wait(BRIEF)
	watch(t)
end

-- the room's Wake prompt: a leave (after a choice, only from 4 s on: its moment plays first)
hookWake = function(t)
	local player = t.player
	table.insert(t.links, t.room.Brazier.Brazier.Wake.Triggered:Connect(function(who)
		if who == player and not (t.chosenAt and clock() - t.chosenAt < 4) then
			Walls.leave(player)
		end
	end))
end

-- every 0.2 s until the try is over: gone, fallen, voided, strayed, or the room's own run. While a choice is being
-- written (t.choosing) nothing here may end the room
watch = function(t)
	local player, body, room, row = t.player, t.body, t.room, t.row
	local run = RUN[row.room]
	while not t.over do
		if t.choosing then
			task.wait(0.1)
			continue
		end
		local now = player.Character
		local hum = now and now:FindFirstChildOfClass("Humanoid")
		if not player.Parent then
			Walls.leave(player)
		elseif now ~= body or not hum or hum.Health <= 0 or Downed.isDown(body) then
			close(t, "fail", "You fell.") -- (Downed first: removing the foes cuts a grip short)
		elseif voided(t.foes) then
			close(t, "void")
		elseif (body:GetPivot().Position - room:GetPivot().Position).Magnitude > (row.radius or 80) then
			t.scarless = true -- (the body left the pocket: an escape never earns a Scar)
			close(t, "fail", "You left the hall.")
		else
			if not t.warned and clock() - t.t0 > row.limit - WARN then
				t.warned = true
				note(player, WARN .. " seconds left.")
				t.saidAt = clock() + 2 -- (Hold the Hedge's "waits" would wipe it)
			end
			local outcome, why = run(t)
			if outcome then
				close(t, outcome, why)
			end
		end
		task.wait(0.2)
	end
end

local function freeSlot(): number?
	for i = 1, SLOTS do
		if not slots[i] then
			return i
		end
	end
	return nil
end

-- the queue's head goes in when a slot frees, if it still passes every check (else it is dropped, with its note)
serve = function()
	while #queue > 0 do
		local i = freeSlot()
		if not i then
			return
		end
		local player = table.remove(queue, 1)
		local why, key = refuse(player)
		if key and player.Parent then
			task.spawn(start, player, key, i)
		elseif player.Parent and why then
			note(player, why)
		end
	end
end

----- API -----
-- rest at the brazier, out of a fight: health and flasks full again (health never comes back by itself). False: already whole
local function rest(player: Player): boolean
	local body = player.Character :: Model
	local hum = body:FindFirstChildOfClass("Humanoid") :: Humanoid
	local flasks = DemoConfig.PLAYER.flasks + Lineage.mod(player, "flasks")
	if hum.Health >= hum.MaxHealth and (player:GetAttribute("Flasks") or 0) >= flasks then
		return false
	end
	hum.Health = hum.MaxHealth
	player:SetAttribute("Flasks", flasks)
	if Walls.fx then
		Walls.fx:FireAllClients("Healed", body)
	end
	return true
end

-- the Meditate prompt: a rest if you need one, else checks (3.5), then in, or into the queue
function Walls.meditate(player: Player)
	local now = clock()
	if now - (meditateAt[player] or 0) < 1 then
		return
	end
	meditateAt[player] = now
	if not Walls.unrest(player) and rest(player) then
		local left = refuse(player)
		note(player, "You rested. " .. (left or "Meditate again to enter the Wall."))
		return
	end
	local why, key = refuse(player)
	if not key then
		note(player, why or "")
		return
	end
	if table.find(queue, player) then
		return
	end
	local i = freeSlot()
	if not i then
		table.insert(queue, player)
		note(player, "The Inner Hall is busy. You are next.")
		return
	end
	task.spawn(start, player, key, i)
end

-- in a Wall, or on the way home from it (InTrial goes first, for the fade), or on a dev tour or watch: a death there is not a death (DemoServer)
function Walls.inside(player: Player): boolean
	return trials[player] ~= nil or Walls.visiting(player) ~= nil
end

-- ends a running trial as a leave (the Wake prompt, or leaving the game): a try and the rest, never a Scar
function Walls.leave(player: Player)
	local at = table.find(queue, player)
	if at then
		table.remove(queue, at)
	end
	local t = trials[player]
	while t and t.choosing do -- (a choice being written ends first: it stands only if that write saved)
		task.wait(0.1)
	end
	if t and not t.over then
		t.scarless = true
		close(t, "fail", "You woke.")
	end
end

----- Dev visits (the DevPanel's WALLS page; DemoServer checks the dev) -----
-- tour: an empty copy of a Wall's room in a free pocket, no trial, no foes; ghost: inside another player's running
-- trial, anchored, unseen (clients hide DevAway "ghost"), no collision or queries, and no blow in or out (Combat,
-- AI and Enemies skip DevAway). Neither is in `trials`, so nothing a trial counts sees them. Leave puts the body back.
local visits: { [Player]: any } = {}
local PhysicsService = game:GetService("PhysicsService")
local GHOST = "DevGhost"

-- the Wall keys whose room is in this place (ServerStorage.Walls)
function Walls.devRooms(): { any }
	local out = {}
	local store = ServerStorage:FindFirstChild("Walls")
	for key, row in WALLS do
		if store and store:FindFirstChild(row.room) then
			table.insert(out, { key = key, name = row.name, tier = row.tier })
		end
	end
	table.sort(out, function(a, b)
		return if a.tier ~= b.tier then a.tier < b.tier else a.key < b.key
	end)
	return out
end

local function ghostPart(v: any, p: BasePart)
	if not v.parts[p] then
		v.parts[p] = { p.CanCollide, p.CanQuery, p.CanTouch, p.CollisionGroup }
	end
	p.CanCollide, p.CanQuery, p.CanTouch, p.CollisionGroup = false, false, false, GHOST
end

local function ghostOn(v: any)
	if not PhysicsService:IsCollisionGroupRegistered(GHOST) then
		PhysicsService:RegisterCollisionGroup(GHOST)
	end
	for _, g in PhysicsService:GetRegisteredCollisionGroups() do
		PhysicsService:CollisionGroupSetCollidable(GHOST, g.name, false)
	end
	v.parts = {}
	for _, d in v.body:GetDescendants() do
		if d:IsA("BasePart") then
			ghostPart(v, d)
		end
	end
	table.insert(v.links, v.body.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			ghostPart(v, d)
		end
	end))
	local hum = v.body:FindFirstChildOfClass("Humanoid")
	if hum then
		v.display = hum.DisplayDistanceType
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end

local function ghostOff(v: any)
	for p, was in v.parts or {} do
		if p.Parent then
			p.CanCollide, p.CanQuery, p.CanTouch, p.CollisionGroup = was[1], was[2], was[3], was[4]
		end
	end
	local hum = v.body:FindFirstChildOfClass("Humanoid")
	if hum and v.display then
		hum.DisplayDistanceType = v.display
	end
end

local function away(player: Player): string?
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	if visits[player] then
		return "Leave where you are first."
	elseif not body or not hum or hum.Health <= 0 or Downed.isDown(body) or not body:FindFirstChild("HumanoidRootPart") then
		return "Not while down."
	elseif trials[player] or busy[player] or table.find(queue, player) or player:GetAttribute("InTrial") or player:GetAttribute("InHall") then
		return "Not from a Wall, its queue or the hall."
	end
	return nil
end

function Walls.visiting(player: Player): string?
	return visits[player] and visits[player].kind
end

-- back where you were (or only the state, if this body is gone)
function Walls.devLeave(player: Player): (boolean, string)
	local v = visits[player]
	if not v then
		return false, "You are not on a tour or a watch."
	end
	visits[player] = nil
	for _, c in v.links do
		c:Disconnect()
	end
	local root = v.body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if v.kind == "ghost" then
		ghostOff(v)
	end
	if root and v.body == player.Character and player.Parent then
		pcall(player.RequestStreamAroundAsync, player, v.home.Position, 5)
		if v.body == player.Character and player.Parent then -- (still here after that wait)
			v.body:PivotTo(v.home)
			root.Anchored = false
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
	if player.Parent then
		player:SetAttribute("DevAway", nil)
		player:SetAttribute("DevWatch", nil)
	end
	if v.kind == "tour" then
		v.room:Destroy()
		slots[v.slot] = nil
		task.defer(serve)
	end
	return true, "Back."
end

local function leaveOnDeath(player: Player, v: any)
	local hum = v.body:FindFirstChildOfClass("Humanoid")
	-- (deferred: DemoServer's Died and PlayerRemoving read Walls.inside first, so the visit is still exempt)
	table.insert(v.links, player.CharacterRemoving:Connect(function()
		task.defer(Walls.devLeave, player)
	end))
	if hum then
		table.insert(v.links, hum.Died:Connect(function()
			task.defer(Walls.devLeave, player)
		end))
	end
end

-- a dev to an empty copy of a Wall's room: no trial starts, no foe comes
function Walls.devTour(player: Player, key: string): (boolean, string)
	local row = WALLS[key]
	local template = row and ServerStorage:FindFirstChild("Walls") and ServerStorage.Walls:FindFirstChild(row.room)
	local no = away(player)
	if not template then
		return false, "That Wall's room is not in this place."
	elseif no then
		return false, no
	end
	local i = freeSlot()
	if not i then
		return false, "Every pocket is in use."
	end
	slots[i] = player
	local room = template:Clone()
	room.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	room:PivotTo(slotCFrame(i))
	room.Parent = workspace
	local body = player.Character :: Model
	local v = { kind = "tour", room = room, slot = i, body = body, home = body:GetPivot(), links = {} }
	visits[player] = v
	player:SetAttribute("DevAway", "tour")
	leaveOnDeath(player, v)
	pcall(player.RequestStreamAroundAsync, player, slotCFrame(i).Position, 5)
	if visits[player] ~= v or player.Character ~= body then
		return false, "You moved on."
	end
	body:PivotTo(room.Entry.CFrame + Vector3.new(0, 3, 0))
	task.spawn(function() -- (as a trial's watch: a body that strays off the pocket goes home, never falls out of the world)
		while visits[player] == v do
			if (body:GetPivot().Position - room:GetPivot().Position).Magnitude > (row.radius or 80) then
				Walls.devLeave(player)
				break
			end
			task.wait(0.2)
		end
	end)
	return true, "Touring " .. row.name .. ". Leave brings you back."
end

-- a player into a chosen Wall as a normal trial (Progress still only passes their next Wall: Progress.pass)
function Walls.devSend(player: Player, key: string): (boolean, string)
	local row = WALLS[key]
	local template = row and ServerStorage:FindFirstChild("Walls") and ServerStorage.Walls:FindFirstChild(row.room)
	if not template or key == "choice" then
		return false, "No such Wall in this place."
	end
	local no = away(player) or Walls.unrest(player)
	if no then
		return false, if no == "" then "They are in the hall, a Wall or a queue." else no
	end
	local i = freeSlot()
	if not i then
		return false, "Every pocket is in use."
	end
	task.spawn(start, player, key, i, true)
	return true, "Sent into " .. row.name .. "."
end

-- a dev into another player's running trial as a ghost; it ends when the room goes
function Walls.devSpectate(player: Player, target: Player): (boolean, string)
	local t = trials[target]
	local no = away(player)
	if target == player or not t or t.over or not t.room.Parent then
		return false, "They are not in a Wall."
	elseif no then
		return false, no
	end
	local body = player.Character :: Model
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart
	local v = { kind = "ghost", room = t.room, body = body, home = body:GetPivot(), links = {} }
	visits[player] = v
	player:SetAttribute("DevAway", "ghost") -- (first: nothing may strike or mark the body on its way in)
	player:SetAttribute("DevWatch", target.UserId) -- (the client's follow camera)
	ghostOn(v)
	leaveOnDeath(player, v)
	pcall(player.RequestStreamAroundAsync, player, t.room:GetPivot().Position, 5)
	if visits[player] ~= v or player.Character ~= body or not t.room.Parent then
		Walls.devLeave(player)
		return false, "The trial ended."
	end
	root.Anchored = true
	body:PivotTo(t.room.Entry.CFrame + Vector3.new(0, 10, 0))
	task.spawn(function()
		while visits[player] == v do
			if not t.room.Parent then
				Walls.devLeave(player)
				break
			end
			task.wait(0.5)
		end
	end)
	return true, "Watching " .. target.Name .. " in " .. t.row.name .. ". Leave brings you back."
end

----- The Path Choice's grasp (pc_p3_spec 2.2): the client sends GraspStart when a hold begins and GraspEnd when it ends;
-- the server times the hold and commits at HOLD s -----
local HOLD = 3
local graspAt: { [Player]: number } = setmetatable({} :: any, { __mode = "k" })

-- why this grasp may not start or go on, or nil (every check, again each tick)
local function ungrasp(player: Player, t: any, path: string): string?
	local prog = Profile.prog(player)
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not prog or not player.Parent then
		return "Your save is still loading."
	elseif not Profile.isLive(player) and not RunService:IsStudio() then
		return "Your save is not live." -- (only Studio may choose in memory)
	elseif prog.realm ~= 2 or prog.path ~= "" or Line.isLine(player) then
		return "Your path is chosen for this life."
	elseif not body or not hum or not root or hum.Health <= 0 or Downed.isDown(body) then
		return "Not while you are down."
	elseif not t or t.over or t.row.rule ~= "choice" or t.choosing or t.chosen or body ~= t.body then
		return "Only in your Crossing."
	end
	local altar = t.room:FindFirstChild("Altar_" .. path)
	if not altar or (root.Position - altar.Position).Magnitude > 8 then
		return "Come closer to the altar."
	elseif not DemoConfig.PATHS_OPEN[path] then
		return "Not lit yet. You may wait, or take the sword." -- (the lantern card's own words, pc_p3_spec 3.1)
	end
	return nil
end

-- the hold done: the path written and saved before anything shows it. A failed write puts it all back.
-- root: magic's (its weave is written in the same flush, so a saved magic path never exists without it)
local function commit(t, path: string, root: string?)
	local player = t.player
	local prog = Profile.prog(player)
	t.choosing, t.grasp = true, nil -- (nothing commits twice or closes the room while the save yields)
	local was = { path = prog.path, counters = prog.counters, stage = prog.stage, weave = prog.weave }
	prog.path, prog.counters, prog.stage = path, {}, 0
	prog.weave = if path == "magic" and root then WeaveShared.fresh(root) else nil
	local saved = if Profile.isLive(player) then Profile.flush(player) else true -- (Studio's memory-only profile counts as saved)
	if not saved then
		prog.path, prog.counters, prog.stage, prog.weave = was.path, was.counters, was.stage, was.weave
		Profile.save(player)
		t.choosing = false
		if player.Parent then
			note(player, "The save did not hold. Try again.")
		end
		return
	end
	t.chosen, t.chosenAt, t.choosing = path, clock(), false
	if player.Parent then
		Progress.mirror(player)
		Walls.rekit(player) -- (the graft mirrors: slot 1 opens with the path, and wakes outside the Inner Hall)
		if Walls.fx then
			Walls.fx:FireClient(player, "Choice", path, root) -- (the owner's alone)
		end
	end
end

-- Request GraspStart {path}: { ok = true } or { ok = false, why }. A new start replaces the old grasp
function Walls.grasp(player: Player, payload: any): any
	local now = clock()
	if typeof(payload) ~= "table" or now - (graspAt[player] or -math.huge) < 0.5 then
		return { ok = false, why = "Too fast." }
	end
	graspAt[player] = now
	local path, t = payload.path, trials[player]
	if path ~= "sword" and path ~= "magic" then
		return { ok = false, why = "No such path." }
	end
	-- the lantern's root, checked only for magic (a sword grasp ignores one); anything else is refused with no word
	local root = if path == "magic" then payload.root else nil
	if path == "magic" and not (typeof(root) == "string" and table.find(WeaveShared.ROOTS_MVP, root)) then
		return { ok = false }
	end
	local why = ungrasp(player, t, path)
	if why then
		return { ok = false, why = why }
	end
	local g = { path = path, t0 = now }
	t.grasp = g
	task.spawn(function()
		while t.grasp == g do
			task.wait(0.1)
			if t.grasp ~= g then
				return
			elseif ungrasp(player, t, path) then
				t.grasp = nil
			elseif clock() - g.t0 >= HOLD then
				commit(t, path, root)
			end
		end
	end)
	return { ok = true }
end

-- Request GraspEnd {}: the player let go (a late or too fast one still lets go)
function Walls.graspEnd(player: Player, payload: any): any
	local t = trials[player]
	if t then
		t.grasp = nil
	end
	local now = clock()
	if typeof(payload) ~= "table" or now - (graspAt[player] or -math.huge) < 0.5 then
		return { ok = false, why = "Too fast." }
	end
	graspAt[player] = now
	return { ok = true }
end

-- the dev panel's "Win this Wall" (DemoServer checks who: Studio or the owner): a running trial passed as a real one is,
-- with its moment and the way home. Nothing else sets t.forced. Not in the fade in (busy): the body is not there yet
function Walls.devWin(player: Player): boolean
	local t = trials[player]
	if not t or t.over or busy[player] then
		return false
	end
	t.forced = true
	close(t, "pass")
	return true
end

-- Hold the Hedge: a perfect parry pushes the hold on 1 s (10 s a try at most)
-- First Kindled Blade: a perfect parry on a raider's planned string folds the blade, once a string (not its answer to
-- spam, not in the shift; the seventh only on a gold first blow)
function Walls.parried(player: Player, attacker: Model)
	local t = trials[player]
	if t and not t.over and t.row.hold and (t.pushed or 0) < 10 then
		t.pushed = (t.pushed or 0) + 1
		send(player, "push")
	elseif t and not t.over and t.row.rule == "fold" and t.folds and not t.goal and clock() >= (t.shiftUntil or 0) then
		for _, e in t.raiders do
			local b = e.blow
			if e.model == attacker and b and b.string and e.trial.folded ~= b.string and (t.folds < FOLDS - 1 or b.gold) then
				e.trial.folded = b.string
				fold(t)
				return
			end
		end
	end
end

-- a sword Wall (row.noCast) refuses the thorn: Cast, and the Agile drop and slam (the note shared with noArts)
function Walls.noCast(player: Player, action: string, a: any): boolean
	local t = trials[player]
	if not (t and t.row.noCast) or not (action == "Cast" or (action == "Agile" and (a == "drop" or a == "slam"))) then
		return false
	end
	local now = clock()
	if now - (noteAt[player] or 0) >= 2 then
		noteAt[player] = now
		note(player, if t.row.kit then "No thorn in the lantern's Walls. Tab to the Weave." else "No thorn in the sword's Walls.")
	end
	return true
end

-- a Wall with noArts (the note at most once per 2 s)
function Walls.noArts(player: Player): boolean
	local t = trials[player]
	if not (t and t.row.noArts) then
		return false
	end
	local now = clock()
	if now - (noteAt[player] or 0) >= 2 then
		noteAt[player] = now
		note(player, "No arts in the Inner Hall.")
	end
	return true
end

-- DV2: a dev's hand on the trial they are in (the panel's in-Wall section and the DevWall hook): "kill" (each live trial
-- foe takes a real Enemies.damage blow), "fold N" / "heat N" (Wall III), "half" (Wall IV: the Reflection to half),
-- "toll N" / "lamps N" (magic Wall III). The caller checks who asks. ok: it applied to this trial
function Walls.devCmd(player: Player, word: string, n: number?): boolean
	local t = trials[player]
	if not t or t.over then
		return false
	end
	n = n or 0
	if word == "toll" and t.tolls then
		while t.tolls < math.min(GREAT - 1, n) do
			tollUp(t)
		end
	elseif word == "lamps" and t.tolls then
		for i = 1, 4 do
			lampLit(t, i, i <= n)
		end
		send(player, "lamps", lampsLit(t))
	elseif word == "fold" and t.folds then
		while t.folds < math.min(FOLDS, n) and not t.goal do
			fold(t)
		end
	elseif word == "heat" and t.heat then
		t.heat = math.clamp(n, 0, HEAT.max)
	elseif word == "half" and t.mirror and alive(t.mirror) then
		local h = t.mirror.humanoid
		h.Health = math.min(h.Health, h.MaxHealth * 0.5)
	elseif word == "kill" then
		for _, e in t.foes do
			for _ = 1, 3 do -- (a guardian's cap: three blows; a dead foe takes none)
				Enemies.damage(e.model, 9999, 0, player, {})
			end
		end
	else
		return false
	end
	return true
end

function Walls.init()
	Progress.devChoose = Walls.meditate -- (DevProg "choose": the Crossing by the brazier's way, from anywhere)
	require(modules.SwordPath).wallBreath = Walls.breath -- (Breath in Wall III feeds the forge instead of 5.2)
	Weave.toll, Weave.pane, Weave.glowing = Walls.toll, Walls.pane, glowing -- (the magic Walls judge kit spells: p5_spec 7.3)
	local function hook(prompt: Instance)
		if prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player)
				local at, root = prompt.Parent :: BasePart, player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and (root.Position - at.Position).Magnitude <= prompt.MaxActivationDistance + 4 then -- (the client's word on where it stands is not enough to heal)
					Walls.meditate(player)
				end
			end)
		end
	end
	CollectionService:GetInstanceAddedSignal("Meditate"):Connect(hook)
	for _, prompt in CollectionService:GetTagged("Meditate") do
		hook(prompt)
	end
	-- (execute_luau gets its own copy of each module, so a test kills this trial's foes through an attribute:
	-- set DevWall on the Player to "kill" (each live trial foe takes a real Enemies.damage blow) or "meditate"
	-- (the prompt's path, for test clients whose prompts never show)
	if RunService:IsStudio() then
		local function dev(player: Player)
			player:GetAttributeChangedSignal("DevWall"):Connect(function()
				local cmd = player:GetAttribute("DevWall")
				if cmd == "meditate" then
					player:SetAttribute("DevWall", nil)
					Walls.meditate(player)
					return
				end
				local word, n = string.match(typeof(cmd) == "string" and cmd or "", "^(%a+)%s*(%d*)$")
				if word then
					player:SetAttribute("DevWall", nil)
					Walls.devCmd(player, word, tonumber(n))
				end
			end)
		end
		Players.PlayerAdded:Connect(dev)
		for _, p in Players:GetPlayers() do
			dev(p)
		end
	end
end

return Walls
