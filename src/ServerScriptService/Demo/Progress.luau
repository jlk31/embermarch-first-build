--!strict
-- Progress (server; P1, PC): the one ladder (pc_p3_spec 1.4): the path, realm, stage and Eyes, kept in Profile's `prog`
-- and mirrored onto Player attributes for the client. prog is written first, the attributes after; nothing reads an
-- attribute back. The path is chosen at Eye II (Walls' Crossing); until then the counters wait.
-- Owns the counters of the goal row (root: landed, banks), their caps and variety check. A race holds one power and one Art, so for it
-- they are "power or Art used" and "Art used" in a fight (Progress.used); the Rootfather's Line keeps thorns landed and banks.
-- Owns also the stages, and the Walls' records
-- (tries, cooldown, Scars, the break). Callers pass what it needs: it never requires Combat, Enemies or Walls.
-- Container: ServerScriptService.Demo

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Profile = require(script.Parent:WaitForChild("Profile"))
local Line = require(script.Parent:WaitForChild("Line"))
local Thorn = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("Thorn"))
local Weave = require(ReplicatedStorage.Demo:WaitForChild("Weave"))

local Progress = {}

Progress.fx = nil :: RemoteEvent? -- (wired by DemoServer)
-- a Wall broken, before its write (DemoServer: RollServer.passed, the free Seeds): first clear?, the Eye it opened
Progress.onPass = nil :: ((Player, boolean, number?) -> ())?

-- (recon_counters 4; tuned in P7) GOALS[path][realm to reach]: root holds I and II for everyone; the sword III and IV
-- (pc_p3_spec 6, unmeasured: log counts a minute in tests and retune)
local GOALS = { root = { [1] = { landed = 120, banks = 30 }, [2] = { landed = 360, banks = 90 } },
	sword = { [3] = { parries = 60, ripostes = 25, heavies = 40 }, [4] = { parries = 90, ripostes = 40, chains = 40 } },
	-- (p5_spec 6, unmeasured) grasps is state, not an event: Progress.grasps sets it from Insight, never count()
	magic = { [3] = { strong = 150, reactions = 40, grasps = 2 }, [4] = { strong = 220, reactions = 70, grasps = 3, blooms = 30 } } }
local CAP = { landed = 10, banks = 4, parries = 6, ripostes = 3, heavies = 5, chains = 4, strong = 8, reactions = 4, blooms = 4 } -- per rolling 60 s (a key with no cap here: 10)
local DUEL = { fights = 3, per = 6, gap = 30 } -- PvP sword counts: first 3 fights a day per opponent, 6 per key a fight
local FIGHT = 6 -- s after a thorn hit on a foe that you count as "in a fight"
local SAME_POWER = 4 -- of the last 10 counted landed
local PER_FOE = 6 -- counted landed per foe model
local SAME_BLOOM = 2 -- of the last 5 counted banks
local COOLDOWN = 180 -- s after a fail that earned nothing, or a leave
local SCAR_REST = 60 -- s after a real try (one that earns a Scar, though a Stained player gets none)
local MAX_SCARS = 3

-- this session's memory per player (never saved): when each counter counted, the last powers and blooms, per foe
type Recent = { at: { [string]: { number } }, powers: { string }, blooms: { string }, foes: { [Model]: number }, art: { [string]: number }, fight: number, foe: Model?, blow: number, sword: { [string]: { [Model]: number } } }
local recent: { [Player]: Recent } = {}
-- the sword path's PvP fights per player (Progress.sword); declared here so PlayerRemoving can clear it
local duels: { [Player]: { [number]: any } } = {}

local function mem(player: Player): Recent
	local r = recent[player]
	if not r then
		r = { at = {}, powers = {}, blooms = {}, foes = setmetatable({}, { __mode = "k" }) :: any, art = {}, fight = -math.huge, blow = -math.huge, sword = {} }
		recent[player] = r
	end
	return r
end

Players.PlayerRemoving:Connect(function(player)
	recent[player] = nil
	duels[player] = nil
end)

----- pure parts (self-checked below) -----
-- the goal row toward this prog's next Wall, or nil: realm II with no path waits for the choice, and nothing counts
function Progress.goals(prog: any): { [string]: number }?
	local row = if prog.realm < 2 then GOALS.root else GOALS[prog.path]
	return row and row[prog.realm + 1]
end
Profile.goalsOf = Progress.goals -- (adoptProg keeps only this row's counters)

-- how full the row is, 0 to 1 (each key weighs the same)
local function fill(c: { [string]: number }, goal: { [string]: number }): number
	local sum, n = 0, 0
	for k, g in goal do
		sum += math.min((c[k] or 0) / g, 1)
		n += 1
	end
	return sum / n
end

local function stageOf(f: number): number
	return if f >= 2 / 3 then 2 elseif f >= 1 / 3 then 1 else 0
end

local function isOpen(c: { [string]: number }, goal: { [string]: number }): boolean
	for k, g in goal do
		if (c[k] or 0) < g then
			return false
		end
	end
	return true
end

-- how often `id` sits in the last `n` of `list`
local function seen(list: { string }, id: string, n: number): number
	local k = 0
	for i = math.max(1, #list - n + 1), #list do
		if list[i] == id then
			k += 1
		end
	end
	return k
end

local function push(list: { string }, id: string, n: number)
	table.insert(list, id)
	if #list > n then
		table.remove(list, 1)
	end
end

-- events in the last 60 s (old ones dropped)
local function inMinute(times: { number }, now: number): number
	while times[1] and now - times[1] >= 60 do
		table.remove(times, 1)
	end
	return #times
end

-- what a failed try leaves: a Scar? (never while Stained), and the rest in s (the try's alone: others can see a retry, and
-- it must not show who is Stained)
local function toll(earned: boolean, stained: boolean): (boolean, number)
	return earned and not stained, if earned then SCAR_REST else COOLDOWN
end

-- the stain (death.banner) off, when this is the first pass of a Wall this life. true: it was there
local function cleanse(death: any, first: boolean): boolean
	local clears = first and death.banner
	if clears then
		death.banner = false
	end
	return clears
end

do -- self-check (spec 2.6)
	local d = { banner = true }
	assert(not cleanse(d, false) and d.banner and cleanse(d, true) and not d.banner and not cleanse(d, true), "cleanse")
	for _, c in { { true, false, true, 60 }, { true, true, false, 60 }, { false, false, false, 180 }, { false, true, false, 180 } } :: { any } do
		local scar, rest = toll(c[1], c[2])
		assert(scar == c[3] and rest == c[4], "toll")
	end
	local g = GOALS.root[1]
	assert(Progress.goals({ realm = 0, path = "" }) == g and Progress.goals({ realm = 1, path = "sword" }) == GOALS.root[2], "goals")
	assert(Progress.goals({ realm = 2, path = "" }) == nil and Progress.goals({ realm = 2, path = "line" }) == nil and Progress.goals({ realm = 2, path = "magic" }) == GOALS.magic[3], "frozen until the choice")
	assert(Progress.goals({ realm = 2, path = "sword" }) == GOALS.sword[3] and Progress.goals({ realm = 3, path = "sword" }) == GOALS.sword[4] and Progress.goals({ realm = 4, path = "sword" }) == nil, "sword rows")
	assert(stageOf(fill({ landed = 0, banks = 0 }, g)) == 0)
	assert(stageOf(fill({ landed = 40, banks = 10 }, g)) == 1)
	assert(stageOf(fill({ landed = 120, banks = 30 }, g)) == 2 and isOpen({ landed = 120, banks = 30 }, g))
	assert(not isOpen({ landed = 120, banks = 29 }, g))
	local list = {}
	for _ = 1, SAME_POWER do
		assert(seen(list, "thornlash", 10) < SAME_POWER)
		push(list, "thornlash", 10)
	end
	assert(seen(list, "thornlash", 10) >= SAME_POWER) -- (the 5th same power in 10 is refused)
end

-- grasps toward this row (p5_spec 6): the row's spells at 100 Insight, up to the goal. true when it moved
local function regrasp(prog: any): boolean
	local goal = Progress.goals(prog)
	if prog.path ~= "magic" or not prog.weave or not (goal and goal.grasps) then
		return false
	end
	local n = 0
	for _, id in Weave.graspSet(prog) do
		n += if (prog.weave.insight[id] or 0) >= 100 then 1 else 0
	end
	n = math.min(goal.grasps, n)
	local moved = (prog.counters.grasps or 0) ~= n
	prog.counters.grasps = n
	return moved
end

----- mirrors -----
-- (protocol v2) the Line's own prog, kept when Mortal Guise first takes it over and put back when the Guise ends. Memory
-- only: a rejoin in Guise has none, so its prog is made whole as a load would ("line" caps at realm 2)
local lineSnap: { [Player]: any } = setmetatable({} :: any, { __mode = "k" })
local function deep(t: any): any
	if typeof(t) ~= "table" then
		return t
	end
	local c = {}
	for k, v in t do
		c[k] = deep(v)
	end
	return c
end
local function snapLine(player: Player, prog: any)
	if prog.path == "line" and Line.isLine(player) and not lineSnap[player] then
		lineSnap[player] = deep(prog)
	end
end
-- the save's progress onto the player's attributes (read-only for clients). It runs after every load, wipe and devFresh,
-- so it also sets the Line's path first (Profile must not require Line): the Line holds "line", nobody else may.
-- Mortal Guise shows the dev-picked path (Line.guisePath) and never writes it. Nothing here carries the stain
function Progress.mirror(player: Player)
	local prog = Profile.prog(player)
	if not prog then
		return
	end
	local line = Line.isLine(player) and not Line.guise[player] -- (in Mortal Guise the Line's save may hold a test path; out of it, "line" again)
	if line ~= (prog.path == "line") then
		local data: any = Profile.get(player)
		if line then -- (the Guise ends: the Line's own prog back, never the test path's realm, eyes or Walls)
			prog.path = "line"
			data.prog = lineSnap[player] or Profile.adoptProg(prog)
			lineSnap[player] = nil
			prog = data.prog
		else
			snapLine(player, prog)
			prog.path = ""
		end
		Profile.save(player)
	end
	if regrasp(prog) then -- (a load: Insight decides it, p5_spec 6)
		Profile.save(player)
	end
	local goal = Progress.goals(prog)
	player:SetAttribute("Star", prog.realm)
	player:SetAttribute("Path", Line.path(player))
	-- (the book is the lantern's: a path change puts it away; owner 12-07: on the magic path it is always out)
	player:SetAttribute("Grimoire", if Line.path(player) == "magic" then true else nil)
	player:SetAttribute("Eyes", #prog.eyes)
	player:SetAttribute("Stage", prog.stage)
	for name in player:GetAttributes() do -- (a new row: the old keys go)
		local k = string.match(name, "^Count_(.+)$") or string.match(name, "^Goal_(.+)$")
		if k and not (goal and goal[k]) then
			player:SetAttribute(name, nil)
		end
	end
	for k, g in goal or {} do
		player:SetAttribute("Count_" .. k, prog.counters[k] or 0)
		player:SetAttribute("Goal_" .. k, g)
	end
	local nextWall = Progress.nextWall(player)
	player:SetAttribute("WallOpen", if goal and nextWall and isOpen(prog.counters, goal) then true else nil) -- (full counters with no Wall built yet: not open)
	player:SetAttribute("WallNext", nextWall)
	player:SetAttribute("Ledger", if prog.ledger then table.concat(prog.ledger, " ") else nil)
	-- (P5) the Weave's slots ("-" empty) and roots; Insight goes to the client by event only
	local w = prog.weave
	local slots = {}
	for i, id in if w then w.slots else {} do
		-- (each spell as its row number in Weave.SPELLS: 9 ids by name pass the 50-character attribute cap; Weave.slotsOf reads it)
		slots[i] = if id == "" then "-" else tostring(table.find(Weave.SPELLS, Weave.BY[id]) or "-")
	end
	player:SetAttribute("Weave", if w then table.concat(slots, " ") else nil)
	player:SetAttribute("Roots", if w then table.concat(w.roots, " ") else nil)
	if not goal then
		player:SetAttribute("Variety", nil)
	end
	-- (P2: the Ember Core page) each eye's path and the early ones
	player:SetAttribute("EyePaths", table.concat(prog.eyes, " "))
	player:SetAttribute("EyesEarly", table.concat(prog.early, " "))
end

-- the next Wall's Scars and when its rest ends, for its owner's Ember Core page alone (DemoServer "WallRest"). Never an
-- attribute: both move with the stain, and others can read those. realm: the saved one (the dev tools can fake Star)
function Progress.wallRest(player: Player): { scars: number, next: number, realm: number }
	local prog = Profile.prog(player)
	local key = Progress.nextWall(player)
	local w = prog and key and prog.walls[key]
	return { scars = if w then w.scars else 0, next = if w then w.next else 0, realm = if prog then prog.realm else 0 }
end

-- the stage only climbs; a climb is saved and shown once
local function restage(player: Player, prog: any, goal: any)
	local s = stageOf(fill(prog.counters, goal))
	if s > prog.stage then
		prog.stage = s
		Profile.save(player)
		if Progress.fx then
			Progress.fx:FireClient(player, "Prog", "stage", prog.realm, s)
		end
	end
end

-- one event for counter `k`: checked in order (in a trial, goal, rate cap, variety), then counted
-- (why: the variety refusal, or nil to count it)
local function count(player: Player, k: string, why: (r: Recent) -> string?, note: (r: Recent) -> ())
	if player:GetAttribute("InTrial") or player:GetAttribute("InHall") then
		return -- (no farming a Wall)
	end
	local prog = Profile.prog(player)
	local goal = prog and Progress.goals(prog)
	if not goal or not goal[k] then
		return -- (no row, or this key is not in it: nothing counts. A thorn cast on the sword path lands here)
	end
	local c = prog.counters
	if (c[k] or 0) >= goal[k] then
		return -- (full: waits for the Wall)
	end
	local r = mem(player)
	local now = os.clock()
	r.at[k] = r.at[k] or {}
	local refused = if inMinute(r.at[k], now) >= (CAP[k] or 10) then "cap" else why(r)
	if refused then
		player:SetAttribute("Variety", refused)
		return
	end
	table.insert(r.at[k], now)
	note(r)
	c[k] = (c[k] or 0) + 1
	player:SetAttribute("Variety", nil)
	restage(player, prog, goal)
	Profile.save(player)
	Progress.mirror(player)
end

----- counters (spec 2.2) -----
-- a foe whose fight counts (e: Enemies' entry): one that fights back; the dummy only before realm I. Never from past its
-- leash: there it only walks home and heals
local function counts(player: Player, e: any): boolean
	local prog = Profile.prog(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not prog or not e or e.def.friendly or not root or (root.Position - e.home.Position).Magnitude > (e.def.leash or 200) then
		return false
	end
	return if e.kind == "Dummy" then prog.realm == 0 else e.def.attacks ~= nil
end

-- a race's power or Art used (past its cost and cooldown) within FIGHT s of a blow it landed: a race has one of each, often
-- one that strikes nothing, so use counts, not landing, and there is no power to vary. The same caps hold
local function used(player: Player, art: boolean)
	local r = mem(player)
	local foe = r.foe
	if os.clock() - r.fight >= FIGHT then
		return
	end
	count(player, "landed", function(m)
		return if foe and (m.foes[foe] or 0) >= PER_FOE then "foe" else nil
	end, function(m)
		if foe then
			m.foes[foe] = (m.foes[foe] or 0) + 1
		end
	end)
	if art then
		count(player, "banks", function()
			return nil
		end, function() end)
	end
end

-- an Art used (Combat.onArt, past its checks)
function Progress.art(player: Player)
	if Line.gate(player) then
		used(player, true)
	end
end

-- a thorn blow that got the verdict "hit" on a foe (Combat `struck`; players' bodies never come here)
function Progress.landed(player: Player, model: Model, art: string, e: any)
	local def = Thorn.ABILITIES[art]
	if not def or def.kind ~= "offense" or not counts(player, e) then
		return
	end
	local r = mem(player)
	local now = os.clock()
	r.fight, r.foe = now, model
	if Line.gate(player) then
		return -- (its cast counted: used)
	end
	-- shortcut: a cast counts once a second per power, not by cast id; pass a cast id from ThornServer if chains feel under-counted
	if now - (r.art[art] or -math.huge) < 1 then
		return
	end
	r.art[art] = now
	count(player, "landed", function(m)
		if (m.foes[model] or 0) >= PER_FOE then
			return "foe"
		end
		return if seen(m.powers, art, 10) >= SAME_POWER then "power" else nil
	end, function(m)
		m.foes[model] = (m.foes[model] or 0) + 1
		push(m.powers, art, 10)
	end)
end

-- a power cast (ThornServer.cast, after the spend): the Line's support powers, or a race's own, count while you are in a fight
function Progress.cast(player: Player, id: string, def: any)
	if Line.gate(player) then
		used(player, false)
		return
	end
	if def.kind ~= "support" or os.clock() - mem(player).fight >= FIGHT then
		return
	end
	count(player, "banks", function(m)
		return if seen(m.blooms, id, 5) >= SAME_BLOOM then "bloom" else nil
	end, function(m)
		push(m.blooms, id, 5)
	end)
end

-- the sword path's counters (pc_p3_spec 6): k is parries, ripostes, heavies or chains, model what it was done to (e: its
-- Enemies entry). A foe that fights back, 6 per key per foe; a player in your first 3 fights a day with them, 6 per key a
-- fight (no chains). A fight with them ends after 30 s with none.
-- shortcut: the fights live in session memory, so a rejoin resets them; move them into the save if people farm it
function Progress.sword(player: Player, k: string, model: Model, e: any)
	local victim = Players:GetPlayerFromCharacter(model)
	if victim then
		if victim == player or k == "chains" then
			return
		end
		local mine = duels[player] or {}
		duels[player] = mine
		local day = os.time() // 86400
		local d = mine[victim.UserId]
		if not d or d.day ~= day then
			d = { day = day, fights = 0, last = -math.huge, n = {} }
			mine[victim.UserId] = d
		end
		local now = os.clock()
		if now - d.last > DUEL.gap then
			d.fights, d.n = d.fights + 1, {}
		end
		d.last = now
		count(player, k, function()
			return if d.fights > DUEL.fights or (d.n[k] or 0) >= DUEL.per then "foe" else nil
		end, function()
			d.n[k] = (d.n[k] or 0) + 1
		end)
		return
	end
	if not counts(player, e) then
		return -- (a Dummy past realm 0, a foe with no blows, one past its leash)
	end
	count(player, k, function(m)
		return if ((m.sword[k] or {})[model] or 0) >= PER_FOE then "foe" else nil
	end, function(m)
		local per = m.sword[k] or setmetatable({}, { __mode = "k" }) :: any
		m.sword[k] = per
		per[model] = (per[model] or 0) + 1
	end)
end

-- the magic path's counters (p5_spec 6): k is strong, reactions or blooms; the same rules as the sword's (duels and foes)
Progress.magic = Progress.sword

-- a Grasp (Study, the Codex burst, a strong hit): grasps set from Insight, with no foe, Hall or cap gate
function Progress.grasps(player: Player)
	local prog = Profile.prog(player)
	if prog and regrasp(prog) then
		restage(player, prog, Progress.goals(prog))
		Profile.save(player)
		Progress.mirror(player)
	end
end

-- does a hit on this body count toward Insight and the Codex (p5_spec 5.2): a foe that counts, or another player
function Progress.counts(player: Player, model: Model, e: any): boolean
	local victim = Players:GetPlayerFromCharacter(model)
	if victim then
		return victim ~= player
	end
	return counts(player, e)
end

-- any blow you dealt a foe (Combat: blade or thorn; Lineage.inPvp has the ones on players); model and e: the foe, for a race's counters
function Progress.blow(player: Player, model: Model?, e: any)
	local r = mem(player)
	r.blow = os.clock()
	if model and Line.gate(player) and counts(player, e) then
		r.fight, r.foe = r.blow, model
	end
end

-- true while a thorn of yours landed, or you struck a foe, in the last FIGHT seconds (Walls: no Meditate mid-fight)
function Progress.fighting(player: Player): boolean
	local r = mem(player)
	return os.clock() - math.max(r.fight, r.blow) < FIGHT
end

----- Walls (spec 2.5) -----
local function row(prog: any, key: string): any
	local w = prog.walls[key]
	if not w then
		w = { done = false, tries = 0, scars = 0, next = 0 }
		prog.walls[key] = w
	end
	return w
end

-- the next Wall's key, or nil (No Wall past II yet). "choice": realm II with no path, the Crossing (Walls.WALLS.choice).
-- The Line holds "line" and stays at II until its own Walls (P6). P3 adds sword.t3 (sword at II) and sword.t4 (sword at III)
function Progress.nextWall(player: Player): string?
	local prog = Profile.prog(player)
	if not prog then
		return nil
	end
	if prog.realm < 2 then
		return "thorn.t" .. (prog.realm + 1)
	end
	if (prog.path == "sword" or prog.path == "magic") and (prog.realm == 2 or prog.realm == 3) then
		return prog.path .. ".t" .. (prog.realm + 1)
	end
	return if prog.realm == 2 and prog.path == "" and not Line.isLine(player) then "choice" else nil
end

-- the Crossing's rest after a leave with no choice (Walls sets it): os.clock() it ends, by UserId so a rejoin keeps it.
-- Session only, never saved: no row, try or Scar. Without it the Crossing is a room out of reach of PvP, again and again
Progress.crossRest = {} :: { [number]: number }

-- ok, why ("closed" | "cooldown" (+ seconds left) | "done")
function Progress.canTry(player: Player, key: string): (boolean, string?, number?)
	local prog = Profile.prog(player)
	if not prog then
		return false, "closed"
	end
	local w = prog.walls[key]
	if w and w.done then
		return false, "done"
	end
	if key == "choice" then -- (no counters and no saved rest: it is not a Wall. A leave with no choice rests it, Progress.crossRest)
		local left = (Progress.crossRest[player.UserId] or 0) - require(ReplicatedStorage.Demo.DemoConfig).clock() -- (SA: Walls sets it on DemoConfig.clock)
		if left > 0 then
			return false, "cooldown", left
		end
		return Progress.nextWall(player) == key, "closed"
	end
	local goal = Progress.goals(prog)
	if not goal or not isOpen(prog.counters, goal) then
		return false, "closed"
	end
	local left = (if w then w.next else 0) - os.time()
	if left > 0 then
		return false, "cooldown", left
	end
	return true
end

-- (read on the server only: nothing others can read may change with it)
function Progress.stained(player: Player): boolean
	local data = Profile.get(player)
	return data ~= nil and data.death.banner
end

-- the Scars that help in there (asleep while Stained)
function Progress.scars(player: Player, key: string): number
	local prog = Profile.prog(player)
	local w = prog and prog.walls[key]
	return if w and not Progress.stained(player) then w.scars else 0
end

-- a fail or a leave (scar = false). Returns the Scar count, and whether this try gave one (toll). took: the try's length;
-- the rest is never shorter, so a Wall stalled to its limit cannot keep you out of PvP reach most of the time
function Progress.fail(player: Player, key: string, scar: boolean, took: number?): (number, boolean)
	local prog = Profile.prog(player)
	if not prog then
		return 0, false
	end
	local given, rest = toll(scar, Progress.stained(player))
	local w = row(prog, key)
	w.tries = math.min(9999, w.tries + 1)
	if given then
		w.scars = math.min(MAX_SCARS, w.scars + 1)
	end
	w.next = os.time() + math.max(rest, math.ceil(took or 0))
	Profile.save(player)
	Progress.mirror(player)
	return w.scars, given
end

-- the Wall broken: the realm, a fresh stage and counters, the Eye, and the stain cleared; one write, now. Returns the eye
-- it opened and its path (nil when that eye was already open), and whether a stain cleared (for its owner's client alone)
function Progress.pass(player: Player, key: string, tier: number): (number?, string?, boolean)
	local data = Profile.get(player)
	local prog = data and data.prog
	if not data or not prog then
		return nil, nil, false
	end
	-- only the next Wall, once: no replay, no double pass
	if key ~= Progress.nextWall(player) or (prog.walls[key] and prog.walls[key].done) then
		warn(("Progress.pass: %d may not pass %s now, nothing changed"):format(player.UserId, key))
		return nil, nil, false
	end
	local opened = nil
	local w = row(prog, key)
	local first = not w.done
	w.tries = math.min(9999, w.tries + 1)
	w.done = true
	local cleared = cleanse(data.death, first)
	prog.realm, prog.stage, prog.counters = tier, 0, {}
	if key == "magic.t3" and prog.weave then -- (p5_spec 7.1: Sela's second root; its two spells fill empty slots, never move one)
		for _, r in Weave.ROOTS_MVP do
			if not table.find(prog.weave.roots, r) then
				table.insert(prog.weave.roots, r)
				for _, id in Weave.base(r) do
					local i = table.find(prog.weave.slots, "")
					if i and i <= Weave.slotCap(prog.realm) and not table.find(prog.weave.slots, id) then
						prog.weave.slots[i] = id
					end
				end
			end
		end
	end
	if #prog.eyes == tier - 1 then
		prog.eyes[tier] = if tier <= 2 then "thorn" else prog.path -- (dense)
		opened = tier
	end
	recent[player] = nil -- (a new realm: the foes and powers count afresh)
	player:SetAttribute("Variety", nil)
	if Progress.onPass then
		Progress.onPass(player, first, opened)
	end
	Progress.mirror(player)
	Profile.flush(player)
	return opened, if opened then prog.eyes[opened] else nil, cleared
end

----- dev tools -----
-- no gate in here: the caller checks who may (DemoServer "prog": Studio or the owner; DevProg below: Studio)
-- a counter (or both: which nil) up to frac of its goal, never down
function Progress.devFill(player: Player, frac: number, which: string?)
	local prog = Profile.prog(player)
	local goal = prog and Progress.goals(prog)
	if not goal then
		return
	end
	local c = prog.counters
	for k, n in goal do
		if which == nil or which == k then
			c[k] = math.max(c[k] or 0, math.ceil(n * frac))
		end
	end
	restage(player, prog, goal)
	Profile.save(player)
	Progress.mirror(player)
end

-- the next Wall's rest over
function Progress.devRest(player: Player)
	local prog = Profile.prog(player)
	local key = Progress.nextWall(player)
	local w = prog and key and prog.walls[key]
	if w then
		w.next = 0
		Profile.save(player)
	end
	Progress.crossRest[player.UserId] = nil
end

function Progress.devFresh(player: Player)
	local data = Profile.get(player)
	if not data then
		return
	end
	data.prog = Profile.freshProg()
	recent[player] = nil
	player:SetAttribute("Variety", nil)
	Progress.mirror(player)
	Profile.flush(player)
end

-- (dev only) empty Weave slots get the held roots' open base spells, as the altar and Wall III give them
local function devSlots(prog: any)
	local w = prog.path == "magic" and prog.weave
	if not w then
		return
	end
	local open = Weave.known(prog)
	for _, r in w.roots do
		for _, id in Weave.base(r) do
			local i = table.find(w.slots, "")
			if i and open[id] and not table.find(w.slots, id) then
				w.slots[i] = id
			end
		end
	end
end

-- DV2: the dev panel's grants (DemoServer "grant" has checked who asks, the fields and the state); the DevProg hook
-- below calls the same ones. Each: ok, and what to say
function Progress.devPath(player: Player, path: string, root: string?): (boolean, string)
	local data = Profile.get(player)
	if not data then
		return false, "That save is not loaded yet."
	end
	local prog = data.prog
	if Line.isLine(player) then -- (the Line tests a path in Mortal Guise; no path takes the Guise off and puts its own prog back. A rejoin is the Line again)
		snapLine(player, prog)
		Line.guise[player] = if path ~= "" then true else nil
		Line.guisePath[player] = if path ~= "" then path else nil
	end
	for i = #prog.eyes, 3, -1 do -- (Eye III on: the new path's, adoptProg tags them)
		prog.eyes[i] = nil
	end
	prog.path, prog.counters, prog.stage = path, {}, 0
	prog.weave = if path == "magic" then Weave.fresh(root or "ember") else nil
	if path ~= "" then
		prog.realm = math.max(prog.realm, 2) -- (a path is chosen at Eye II)
	end
	data.prog = Profile.adoptProg(prog) -- (slots, roots, eyes, the Ledger and the cap, as a load gives them)
	devSlots(data.prog)
	Profile.save(player)
	Progress.mirror(player)
	return true, if path == "" then "No path now." else "Path: " .. path .. "."
end

-- realm 0..8: its eyes and the default Ledger as a load gives them (past II only on the sword)
function Progress.devRealm(player: Player, n: number): (boolean, string)
	local data = Profile.get(player)
	if not data then
		return false, "That save is not loaded yet."
	end
	local prog = data.prog
	if n < 2 and (prog.path == "sword" or prog.path == "magic") then
		return false, "A path starts at realm II. Take No path first."
	end
	for key in prog.walls do -- (a done row above the new realm would lock that Wall for good)
		if (tonumber(string.match(key, "%.t(%d+)$")) or 0) > n then
			prog.walls[key] = nil
		end
	end
	prog.realm, prog.stage, prog.counters = n, 0, {}
	data.prog = Profile.adoptProg(prog) -- (eyes, the realm cap off the sword and the Ledger, as a load)
	devSlots(data.prog)
	Profile.save(player)
	Progress.mirror(player)
	return true, "Realm " .. data.prog.realm .. "."
end

function Progress.devInsight(player: Player, id: string, n: number): (boolean, string)
	local prog = Profile.prog(player)
	if not (prog and prog.weave) then
		return false, "Insight is for the magic path only."
	elseif not Weave.known(prog)[id] then
		return false, "You do not know that spell yet."
	end
	prog.weave.insight[id] = n
	if Progress.onInsight then
		Progress.onInsight(player, id)
	end
	Progress.grasps(player)
	Profile.save(player)
	return true, "Insight " .. n .. "."
end

function Progress.devRoot(player: Player, root: string): (boolean, string)
	local prog = Profile.prog(player)
	if not (prog and prog.weave) then
		return false, "Roots are for the magic path only."
	elseif table.find(prog.weave.roots, root) or #prog.weave.roots >= 2 then
		return false, "You hold that root already, or two roots."
	end
	table.insert(prog.weave.roots, root)
	Profile.save(player)
	Progress.mirror(player)
	return true, "The " .. root .. " root is yours."
end

-- any Wall's rest over (not only the next one's)
function Progress.devOpen(player: Player, key: string): (boolean, string)
	local prog = Profile.prog(player)
	if not (prog and prog.walls[key]) then
		return false, "That Wall has no rest to clear."
	end
	prog.walls[key].next = 0
	Profile.save(player)
	return true, "Its rest is over."
end

-- a counter set exactly (0 to its goal; it can go down)
function Progress.devSet(player: Player, which: string, n: number): (boolean, string)
	local prog = Profile.prog(player)
	local goal = prog and Progress.goals(prog)
	if not goal or not goal[which] then
		return false, "That counter is not on your bar now."
	end
	prog.counters[which] = math.clamp(n, 0, goal[which])
	restage(player, prog, goal)
	Profile.save(player)
	Progress.mirror(player)
	return true, which .. " " .. prog.counters[which] .. " / " .. goal[which] .. "."
end

-- (execute_luau gets its own copy of each module, so tests reach this live one through an attribute:
-- set DevProg on the Player to "fill 0.4", "fresh", "open thorn.t2", "path sword", "path none", "realm 3" (its eyes and
-- the default Ledger as a load gives them; past II only on the sword), "choose" (the Crossing, by Walls' meditate) or
-- "dump"; each puts prog's JSON in DevProgOut)
Progress.devChoose = nil :: ((Player) -> ())? -- (set by Walls: Progress never requires it)
Progress.onInsight = nil :: ((Player, string) -> ())? -- (set by the server Weave: the client's Insight event)
if RunService:IsStudio() then
	local function dev(player: Player)
		player:GetAttributeChangedSignal("DevProg"):Connect(function()
			local cmd = player:GetAttribute("DevProg")
			if typeof(cmd) ~= "string" then
				return
			end
			player:SetAttribute("DevProg", nil)
			local verb, arg = cmd:match("^(%a+)%s*(.*)$")
			local prog = Profile.prog(player)
			if verb == "fill" then
				Progress.devFill(player, tonumber(arg) or 1)
			elseif verb == "fresh" then
				Progress.devFresh(player)
			elseif verb == "open" and prog and prog.walls[arg] then
				Progress.devOpen(player, arg)
			elseif verb == "path" and prog and (arg == "sword" or arg == "none") then
				Progress.devPath(player, if arg == "none" then "" else "sword")
			elseif verb == "path" and prog and (arg == "magic ember" or arg == "magic sun") then
				Progress.devPath(player, "magic", string.sub(arg, 7))
			elseif verb == "insight" and prog and prog.weave then -- "insight <id> <n>"
				local id, n = string.match(arg, "^(%S+)%s+(%S+)$")
				if id and Weave.BY[id] and tonumber(n) then
					Progress.devInsight(player, id, math.clamp(math.floor(tonumber(n) :: number), 0, 100))
				end
			elseif verb == "root" and arg == "sun" and prog then
				Progress.devRoot(player, "sun")
			elseif verb == "realm" and prog and tonumber(arg) then
				Progress.devRealm(player, math.clamp(math.floor(tonumber(arg) :: number), 0, 8))
			elseif verb == "choose" and Progress.devChoose then
				Progress.devChoose(player)
			end
			prog = Profile.prog(player)
			player:SetAttribute("DevProgOut", if prog then HttpService:JSONEncode(prog) else nil)
		end)
	end
	Players.PlayerAdded:Connect(dev)
	for _, p in Players:GetPlayers() do
		dev(p)
	end
end

return Progress
