--!strict
-- Combat (server)
-- The referee. Clients swing, block, dodge and drink on their own screens for zero-latency feel;
-- the server checks each claim (timing, reach, facing, cooldowns) before any damage is real, and
-- decides how blows land on a player (a foe's, or another player's: PvP): dodged through, parried, blocked, or taken.
-- Posture is the server's (Posture / PostureMax / GuardBroken on the character).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo.DemoConfig)
local clock = DemoConfig.clock -- (SA 2.1: time() on SA, os.clock on the old path)
local FightSim = require(Demo:WaitForChild("FightSim")) -- (SA 2.2: the shared step; used only when DemoConfig.SA)
local Progress = require(script.Parent:WaitForChild("Progress"))
local Thorn = require(Demo:WaitForChild("Thorn"))
local Echoes = require(script.Parent:WaitForChild("Echoes"))
local Grafts = require(script.Parent:WaitForChild("Grafts"))
local Rolls = require(Demo:WaitForChild("Rolls"))
local Line = require(script.Parent:WaitForChild("Line"))
local SwordPath = require(Demo:WaitForChild("SwordPath")) -- (the move and numbers, shared with the client)
local Sword = require(script.Parent:WaitForChild("SwordPath")) -- (Breath, the crescent, the barbs, the Ledger)
local SwordRules = require(script.Parent:WaitForChild("SwordRules")) -- (sword rework: a magician's self-defence, the Star moves)
local Weave = require(script.Parent:WaitForChild("Weave")) -- (the magic path's spells, p5_spec 5)
local WeaveShared = require(Demo:WaitForChild("Weave")) -- (SA6: a Cmd spell's row by number)
local STUDIO = game:GetService("RunService"):IsStudio()

local Combat = {}

-- wired by DemoServer
Combat.fx = nil :: RemoteEvent?
Combat.enemies = nil :: any
Combat.onLanded = nil :: ((Player, Model) -> ())?
Combat.onParried = nil :: ((Player, Model) -> ())?
Combat.onDowned = nil :: ((Player, Model) -> ())?
Combat.downed = nil :: any -- the Downed module
Combat.markPvp = nil :: ((Player, Player) -> ())? -- both sides are in a PvP fight (DemoServer)
Combat.door = nil :: any -- (SA5) DemoServer's door checks, then handleNow: the clients' Cmd calls go through it

local LATENCY = 0.12 -- grace for the round trip when checking timings
local FIRST_GAP = 10 -- s with no blow landed: the next one opens a new fight (Mod_firstFlame)
local STILL = 0.5 -- s stood still before Mod_stillGuard holds
local judgeAt: number? = nil -- (SA5) the rewound time a server-found blade blow is judged at (Combat.saHits); nil: now
local REWIND_CAP = 0.2 -- (SA5, owner call SA-D) no blow is judged further back than this
-- (SA7) a player's round trip as the rewind reads it; one function so the lag rows can stand a simulated ping in for it
function Combat.ping(player: Player): number
	return player:GetNetworkPing()
end
local PLAYER = DemoConfig.PLAYER
local Lineage = DemoConfig.LINE

-- gap: how soon after t0 the client could start its next swing; early: the soonest a Hit may follow the Swing
type Swing = { def: any, t0: number, charge: number, hits: { [Model]: boolean }, light: boolean?, index: number?, gap: number, early: number, host: string?, grafted: boolean?, late: number?, form: string?, contact: number? } -- (host: the graft host it is; grafted: its graft fired)
type State = {
	swings: { [number]: Swing },
	lastSwing: number,
	blocking: boolean,
	blockT: number,
	dodgeT: number,
	dodgeAt: Vector3?, -- where the roll began (no ground covered, no i-frames past its first instant)
	drinkT: number,
	riposteT: number,
	budget: number,
	budgetT: number,
	cooldowns: { [string]: number },
	rally: number,
	rallyT: number,
	buff: { kind: string, amount: number, untilT: number }?,
	parriedT: number?, -- when a blow was last turned (a counter may follow it)
	parryFree: number?, -- when a parry last earned the next raise its window at once
	raiseT: number?, -- the last guard raise of any kind (a raise too soon after it earns no window)
	chargeT: number?, -- when the client said its heavy began (the charge is capped by the time since)
	pvpT: { [Player]: number }, -- when each player was last struck by this one's blade
	posture: number, -- the guard's strain (contract rule 3: the server's is the truth)
	postureHold: number, -- it eases back only after this
	brokenT: number, -- the guard is snapped until then
	staggerT: number, -- a blow of theirs turned by a player's parry: no blows until then
	hurtT: number, -- flinching from a wound until then (the client's own hit stun, by the same 25-damage line)
	hurtAt: number?, -- the last wound (a swing begun before it lands nothing)
	landT: number?, -- the last blade blow landed (First Flame: the first after FIRST_GAP of none)
	movedT: number?, -- the last time the body moved (Rootbound Will: still for 0.5 s)
	blockWanted: number?, -- a guard asked for inside this swing's lock: raised when it ends
	agileT: number, -- the Agile relay's budget (agileN in the second from agileT)
	agileN: number,
	thorn: any?, -- ThornServer's own
	echo: any?, -- the ancestor Echo at work (Echoes), and what it leaves:
	echoParry: number?, -- the last perfect parry (Lark's window)
	echoSooner: boolean?, -- the next light is readied sooner (Hask)
	echoImage: number?, -- an after-image may turn a blow until then (Lark)
	echoNote: number?,
	thornMemory: boolean?, -- (a trait: the next graft fires twice)
	controlT: number?, -- no rolled root or roll stop until then (race_lineage_plan 11.6b)
	rollStop: number?, -- no roll until then, since rollStopAt
	rollStopAt: number?,
	breathFrom: number?, -- (the sword path, SwordPath server) Ember Breath's beat began: a parry or a roll
	breathT: number?, -- an on-beat Breath: the next light inside 1.5 s comes sooner
	breathRest: number?,
	leanParry: number?, -- Low Guard: the parry the next light answers
}

local states: { [Player]: State } = {}

----- Ember: what Emberthorn burns -----
local EMBER = DemoConfig.EMBER
local function ember(player: Player, delta: number)
	local now = player:GetAttribute("Ember")
	if typeof(now) == "number" then
		player:SetAttribute("Ember", math.clamp(now + delta, math.min(0, now), player:GetAttribute("EmberMax") or EMBER.max)) -- (an Ember Debt is paid, never forgiven)
	end
end
-- it creeps back on its own, but only as far as one cast (once a second: this loop, or on SA the step, Combat.step)
function Combat.emberTick()
		for _, player in Players:GetPlayers() do
			local now = player:GetAttribute("Ember")
			local floor = EMBER.floor + Lineage.mod(player, "emberFloor")
			-- (Ember Debt: 1 health a second until it's paid, never the last one)
			local body = player.Character
			local h = typeof(now) == "number" and now < 0 and body and body:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 1 and not body:GetAttribute("Downed") then
				h.Health = math.max(1, h.Health - 1)
			end
			-- (9g-6: nor while Thornsight is open)
			if typeof(now) == "number" and now < floor and not player:GetAttribute("Thornsight") then
				player:SetAttribute("Ember", math.min(floor, now + EMBER.regen * Lineage.mod(player, "emberRegen")))
			end
		end
end
task.spawn(function()
	while true do
		task.wait(1)
		if not DemoConfig.SA then
			Combat.emberTick()
		end
	end
end)

function Combat.reset(player: Player)
	states[player] = {
		swings = {},
		lastSwing = 0,
		blocking = false,
		blockT = -math.huge,
		dodgeT = -math.huge,
		drinkT = -math.huge,
		riposteT = -math.huge,
		budget = 0,
		budgetT = 0,
		cooldowns = {},
		buff = nil,
		rally = 0,
		rallyT = 0,
		posture = 0,
		postureHold = 0,
		brokenT = 0,
		staggerT = 0,
		hurtT = 0,
		agileT = 0,
		agileN = 0,
		pvpT = setmetatable({} :: any, { __mode = "k" }),
	}
	player:SetAttribute("Flasks", PLAYER.flasks + Lineage.mod(player, "flasks"))
	local character = player.Character
	if character then
		character:SetAttribute("Posture", 0)
		character:SetAttribute("PostureMax", PLAYER.maxPosture)
		character:SetAttribute("GuardBroken", false)
	end
end

-- a Wall's even start (progression_plan 5.1): a fresh state (no strain, blessing or cooldown comes in), these flasks and
-- this Ember. Gives back what Combat.wake puts right at the end of the try, however it ends
function Combat.sleep(player: Player, flasks: number, emberNow: number): any
	local old = { state = states[player], body = player.Character, flasks = player:GetAttribute("Flasks"), ember = player:GetAttribute("Ember") }
	Combat.reset(player)
	player:SetAttribute("Flasks", flasks)
	player:SetAttribute("Ember", emberNow)
	player:SetAttribute("Rally", 0)
	player:SetAttribute("BlessingEnd", 0)
	return old
end
function Combat.wake(player: Player, old: any)
	if not states[player] then
		return -- (they left: forget has run)
	end
	Combat.reset(player) -- (the guard whole again; a body reborn in the reward moment: its full flasks)
	if player.Character ~= old.body or not old.state then
		return
	end
	old.state.blocking, old.state.blockWanted, old.state.posture = false, nil, 0
	states[player] = old.state
	player:SetAttribute("Flasks", old.flasks)
	player:SetAttribute("Ember", old.ember)
	player:SetAttribute("Rally", 0)
end

local duels: { [Player]: { [Player]: number } } = {} -- (SA7) [me][foe] = server time the duel mark lapses
function Combat.forget(player: Player)
	states[player] = nil
	if DemoConfig.SA then
		duels[player] = nil
	end
end

local function fireAll(...: any)
	if Combat.fx then
		Combat.fx:FireAllClients(...)
	end
end

local function fire(player: Player, ...: any)
	if DemoConfig.SA and (...) == "Shove" then
		FightSim.shove(player, select(2, ...)) -- (SA-J: the server owns the body, so its step throws it; the client only shakes)
	end
	if Combat.fx then
		Combat.fx:FireClient(player, ...)
	end
end

local function body(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, root
end

----- (SA7) opponent prediction in duels (spec 4, owner call SA-B) -----
-- A PvP mark (DemoServer's markPvp, SA only) tells both clients the other's body (Fx "Duel", with the server time it
-- lapses). Each client predicts its PREDICT_MAX nearest marked foes (DemoClient.Duel); the server keeps the same list,
-- so a blow or ray on a predicted foe is judged at now (rewind 0: that screen shows the foe near the present).
Combat.PREDICT_MAX = 2
Combat.fxU = nil :: UnreliableRemoteEvent? -- (SA7) pure cosmetics only (the Agile relay); never damage or results
function Combat.duel(a: Player, b: Player, hold: number)
	local lapse = workspace:GetServerTimeNow() + hold
	for _, pair in { { a, b }, { b, a } } do
		local me, foe = pair[1], pair[2]
		duels[me] = duels[me] or {}
		duels[me][foe] = lapse
		if foe.Character then
			fire(me, "Duel", foe.Character, lapse)
		end
	end
end
function Combat.predicted(player: Player): { [Model]: boolean }
	local out = {}
	local marks = duels[player]
	local _, _, root = body(player)
	if not marks or not root then
		return out
	end
	local now = workspace:GetServerTimeNow()
	local list = {}
	for foe, lapse in marks do
		if lapse < now or not foe.Parent then
			marks[foe] = nil
			continue
		end
		local c, _, r = body(foe)
		if c and r then
			table.insert(list, { c = c, d = (r.Position - root.Position).Magnitude })
		end
	end
	table.sort(list, function(x, y)
		return x.d < y.d
	end)
	for i = 1, math.min(Combat.PREDICT_MAX, #list) do
		out[list[i].c] = true
	end
	return out
end

-- the blade in hand; put away there is none, and no blow (contract rule 7: no Brawling, no Rootfist)
local function weaponOf(character: Model): any
	if character:GetAttribute("Sheathed") then
		return nil
	end
	return DemoConfig.weaponOf(character, Players:GetPlayerFromCharacter(character))
end

-- true when target sits inside a cone of arc degrees in front of from
function Combat.inFront(from: BasePart, target: Vector3, arc: number): boolean
	local flat = (target - from.Position) * Vector3.new(1, 0, 1)
	if flat.Magnitude < 0.5 then
		return true
	end
	local look = from.CFrame.LookVector * Vector3.new(1, 0, 1)
	return look.Unit:Dot(flat.Unit) >= math.cos(math.rad(arc / 2))
end

local function enemyRoot(enemy: any): BasePart?
	if typeof(enemy) ~= "Instance" or not enemy:IsA("Model") or not (CollectionService:HasTag(enemy, "DemoEnemy") or CollectionService:HasTag(enemy, "DemoFolk")) then
		return nil
	end
	if enemy:GetAttribute("Dead") then
		return nil
	end
	return enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
end
-- PvP (contract rule 4): another player's body is a target like any foe; never your own
local function playerOf(model: any): Player?
	return if typeof(model) == "Instance" and model:IsA("Model") then Players:GetPlayerFromCharacter(model) else nil
end

local function targetRoot(model: any, me: Model?): BasePart?
	if not playerOf(model) then
		return enemyRoot(model)
	end
	if model == me or model:GetAttribute("Downed") then
		return nil
	end
	local h = model:FindFirstChildOfClass("Humanoid")
	return if h and h.Health > 0 then model:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

----- Posture (contract rule 3): the server's; the character's Posture / PostureMax / GuardBroken show it -----
local TIMING = DemoConfig.TIMING -- (the client's staggers read the same table)
local GUARD_BROKEN = TIMING.guardBroken
local PARRIED_STAGGER = TIMING.parried

local function strain(player: Player, s: State, character: Model, amount: number)
	local now = clock()
	s.posture = math.clamp(s.posture + amount, 0, PLAYER.maxPosture)
	if amount > 0 then
		s.postureHold = now + PLAYER.postureDelay
	end
	if s.posture >= PLAYER.maxPosture then
		-- the guard snaps: no guard and no parry until it's back, and a riposte may be taken on it
		s.posture = PLAYER.maxPosture * 0.35
		s.blocking = false
		s.brokenT = now + GUARD_BROKEN
		character:SetAttribute("GuardBroken", true)
		fireAll("Broken", character)
		if not DemoConfig.SA then -- (SA 2.2: the step clears it by the clock, Combat.step)
			task.delay(GUARD_BROKEN, function()
				if states[player] == s and clock() >= s.brokenT - 0.01 then
					character:SetAttribute("GuardBroken", false)
				end
			end)
		end
	end
	character:SetAttribute("Posture", s.posture)
end

-- it eases back postureDelay after the last strain: faster the healthier you are, slower behind a raised guard
function Combat.postureTick(dt: number)
		for player, s in states do
			local character, humanoid, root = body(player)
			if root and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 1 then
				s.movedT = clock()
			end
			if character and humanoid and s.posture > 0 and clock() > s.postureHold then
				s.posture = math.max(0, s.posture - PLAYER.postureRegen * dt * (if root then Combat.echoRegen(player, root) else 1) * (0.5 + 0.5 * humanoid.Health / humanoid.MaxHealth) * (if s.blocking then 0.4 else 1))
				character:SetAttribute("Posture", s.posture)
			end
		end
end
task.spawn(function()
	local dt = 0.1
	while true do
		task.wait(dt)
		if not DemoConfig.SA then -- (SA: the step runs it every 0.1 s of time())
			Combat.postureTick(dt)
		end
	end
end)

-- Studio: what a player dealt other players, damage and guard strain together, by source: the duel test
-- (race_lineage_plan 8.4) reads Tally_sword and Tally_thorn
local function tally(player: Player?, source: string, amount: number)
	if STUDIO and player then
		local k = "Tally_" .. source
		player:SetAttribute(k, (player:GetAttribute(k) or 0) + amount)
	end
end

----- Wounds -----
-- a blow that would end them puts them down instead (whatever let it through, a guard's chip too)
local function down(player: Player, s: State, character: Model, attacker: Model): string
	s.rally = 0
	player:SetAttribute("Rally", 0)
	Combat.downed.down(character)
	if Combat.onDowned then
		task.spawn(Combat.onDowned, player, attacker)
	end
	return "downed"
end

-- a wound taken: down if it's the last, else part of it held as rally for a few breaths
local function wound(player: Player, s: State, character: Model, humanoid: Humanoid, attacker: Model, damage: number): string
	if damage <= 0 then
		return "hit" -- (a blow with no edge, the breaker's shove: no flinch, ember or rally off it, so nothing to break back)
	end
	local downing = humanoid.Health - damage <= 0 and Combat.downed ~= nil
	fireAll("Hurt", character, attacker, damage, downing)
	if downing then
		return down(player, s, character, attacker)
	end
	humanoid:TakeDamage(damage)
	local now = clock()
	s.hurtT = now + (if damage >= 25 then TIMING.hurtHeavy else TIMING.hurtLight)
	s.hurtAt = now -- (a wound cuts the swing in hand, as on the client: onHit)
	if now > s.rallyT then
		s.rally = 0
	end
	s.rally = math.min(humanoid.MaxHealth, s.rally + damage * PLAYER.rallyShare * Lineage.mod(player, "rallyShare"))
	s.rallyT = now + PLAYER.rallyTime
	player:SetAttribute("Rally", s.rally)
	player:SetAttribute("RallyEnd", workspace:GetServerTimeNow() + PLAYER.rallyTime)
	ember(player, EMBER.onHurt)
	return "hit"
end

local hostile: (Player, Model) -> boolean -- (defined with the Echoes' kit below)

-- (p5_spec 5.6) the per-pair burst caps: one attacker's damage on one player, by kind, in the window. Caps: never raised
Combat.MELEE_BURST = 110 -- in Weave.N.pvp.window s (about 4 lights: it stops future buffs, not today's)
local bursts = setmetatable({}, { __mode = "k" }) :: any
-- what is left of the cap, and the list a blow that lands goes into
local function burstRoom(attacker: Player, victim: Player, kind: string, cap: number): (number, { any })
	local mine = bursts[attacker] or setmetatable({}, { __mode = "k" })
	bursts[attacker] = mine
	local pair = mine[victim] or {}
	mine[victim] = pair
	local list = pair[kind] or {}
	pair[kind] = list
	local now, sum = clock(), 0
	for i = #list, 1, -1 do
		if now - list[i].t > Weave.N.pvp.window then
			table.remove(list, i)
		else
			sum += list[i].n
		end
	end
	return math.max(0, cap - sum), list
end

-- one player's blow on another, resolved like any foe's (Combat.strikePlayer); a blow turned throws the
-- striker's arm wide (no blows for a moment) and strains their guard
local function hitPlayer(attacker: Player, victim: Player, damage: number, posture: number, opts: any?): string?
	local character = attacker.Character
	local o = opts or {}
	if victim == attacker or not character or victim:GetAttribute("InTrial") or attacker:GetAttribute("InTrial") or victim:GetAttribute("DevAway") or attacker:GetAttribute("DevAway") then
		return nil -- (a Wall is one player's alone: no blows in or out of the Inner Hall; nor a dev's tour or ghost, Walls.devTour)
	end
	-- a thorn's blow (and its bleed) on a player is held to the PvP cap of the realms' edge, as the blood pool is
	-- shortcut: growths and traits (barbs, snare, ward) still come with the realm in PvP; cap them if they decide fights
	if (o.art and Thorn.ABILITIES[o.art]) or o.bleed then
		local k = math.min(1, Lineage.PVP_CAP / Thorn.form(attacker:GetAttribute("Star") or 0).power)
		damage, posture = damage * k, posture * k
	end
	if (o.art or o.bleed) and damage > 0 and Line.gate(attacker) then -- (an Art with no edge, Ember Ward's shove, keeps its push)
		damage, posture = damage * Lineage.PVP_THORN, posture * Lineage.PVP_THORN
	end
	-- a bleed on a player wounds and no more, as a graft's sting: no flinch (a tick every 0.6 s would cut every swing), no
	-- Ember or rally off it, and never the blow that puts them down
	if o.bleed then
		local vc, vh = body(victim)
		if vc and vh and vh.Health > 1 and not vc:GetAttribute("Downed") and hostile(attacker, vc) then
			damage = math.min(damage, vh.Health - 1)
			vh.Health -= damage
			tally(attacker, "thorn", damage)
		end
		return nil
	end
	-- (Vey's glass ring turns a thorn back on its caster)
	if o.art and Thorn.ABILITIES[o.art] and Echoes.mirror(attacker, victim, damage, posture) then
		return "blocked"
	end
	-- (p5_spec 5.6) a spell: no blow over 30 damage or 35 strain (its reaction bonus inside), 55 a pair in 4 s; melee: its own burst
	local burst = nil
	if o.spell then
		local left
		left, burst = burstRoom(attacker, victim, "spell", Weave.N.pvp.burst)
		damage, posture = math.min(damage, Weave.N.pvp.damage, left), math.min(posture, Weave.N.pvp.strain)
	elseif o.melee then
		local left
		left, burst = burstRoom(attacker, victim, "melee", Combat.MELEE_BURST)
		damage = math.min(damage, left)
	end
	-- the whole blow, as a foe's would land: its strain on a guard too (a shield's Bash breaks guards in PvP as well)
	local vh = victim.Character and victim.Character:FindFirstChildOfClass("Humanoid")
	local before = vh and vh.Health
	local outcome = Combat.strikePlayer(victim, character, { damage = damage, posture = posture, unblockable = o.unblockable, guardBreak = o.guardBreak, label = "pvp", strain = o.strain,
		strainMax = if o.spell then Weave.N.pvp.strain else nil, source = if o.spell then "spell" elseif o.melee or o.wave then "sword" else "thorn" })
	if burst and (outcome == "hit" or outcome == "downed") and damage > 0 then
		table.insert(burst, { t = clock(), n = damage })
	elseif burst and o.spell and vh and before and before > vh.Health then
		table.insert(burst, { t = clock(), n = before - vh.Health }) -- (a guarded spell's chip counts in the 55 too; it is a share of damage, so under `left`)
	end
	-- (only a blade's blow throws the arm wide: a thorn's tick, a mine or an art turned costs its caster nothing)
	if outcome == "parried" and o.melee then
		local s = states[attacker]
		if s then
			s.staggerT = clock() + PARRIED_STAGGER
			strain(attacker, s, character, PLAYER.maxPosture * 0.3)
		end
		fire(attacker, "Parried", character, victim.Character)
	elseif (outcome == "hit" or outcome == "downed") and victim.Character and damage > 0 then
		local _, vh = body(victim)
		fireAll("Damage", victim.Character, math.floor((if vh then math.min(damage, vh.MaxHealth * PLAYER.blowCap) else damage) + 0.5), if o.crit then "crit" else "hit", if o.art then attacker.UserId else nil, o.art, attacker.UserId) -- (the last: who struck, for Perception's engaged rule)
	end
	return outcome
end

-- a blow on whatever it struck: a player's body (above), else a foe (Enemies.damage)
-- (what came of it: hitPlayer's outcome, or Enemies.damage's verdict)
local function struck(model: Model, damage: number, posture: number, player: Player, opts: any?): string?
	local victim = playerOf(model)
	if victim then
		return if victim ~= player then hitPlayer(player, victim, damage, posture, opts) else nil
	end
	Progress.blow(player, model, Combat.enemies.of(model))
	local _, verdict = Combat.enemies.damage(model, damage, posture, player, opts or {})
	if verdict == "hit" and opts and opts.art then
		Progress.landed(player, model, opts.art, Combat.enemies.of(model)) -- (a thorn that landed on a foe: P1 counters)
	end
	if verdict == "hit" and opts and opts.art and Thorn.ABILITIES[opts.art] then
		Weave.thornMark(player, model, false) -- (p5_spec 5.3: a thorn power's hit marks Thorn)
	end
	return verdict
end

----- Thorn helpers (ThornServer's kit, and the Arts) -----
local function heavyFoe(enemy: Instance): boolean
	local kind = enemy:GetAttribute("Kind")
	return kind == "Champion" or kind == "RaidChampion" or CollectionService:HasTag(enemy, "DemoBoss")
end

-- every foe within radius (flat) of a point: the fighters, and every player's body but the caster's (PvP)
local function foesAround(at: Vector3, radius: number, caster: Player?): { Model }
	local out = {}
	local bodies: { Instance } = CollectionService:GetTagged("DemoEnemy")
	for _, p in Players:GetPlayers() do
		if p ~= caster and p.Character then
			table.insert(bodies, p.Character)
		end
	end
	for _, enemy in bodies do
		local er = targetRoot(enemy)
		if er and not enemy:GetAttribute("Dead") then
			local off = er.Position - at
			if math.abs(off.Y) < 9 and (off * Vector3.new(1, 0, 1)).Magnitude <= radius + (enemy:GetAttribute("Radius") or 1.5) then
				table.insert(out, enemy)
			end
		end
	end
	return out
end

local function bodies(): { Instance }
	local skip = CollectionService:GetTagged("DemoEnemy")
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(skip, other.Character)
		end
	end
	return skip
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
-- the ground under a point (or the point, over a drop)
local function groundAt(p: Vector3): Vector3
	if DemoConfig.SA then
		groundParams.ExcludeInstances = bodies()
	else
		groundParams.FilterDescendantsInstances = bodies()
	end
	local hit = workspace:Raycast(p + Vector3.new(0, 8, 0), Vector3.new(0, -60, 0), groundParams)
	return if hit then hit.Position else p
end

-- line of sight from a point to a body: no blade or thorn through a wall (VFX and other non-colliding parts don't count)
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.RespectCanCollide = true
local function clear(from: Vector3, model: Model, to: Vector3?): boolean -- (to: SA5's rewound root; nil, the root now)
	local r = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then
		return false
	end
	if DemoConfig.SA then
		sightParams.ExcludeInstances = bodies()
	else
		sightParams.FilterDescendantsInstances = bodies()
	end
	return workspace:Raycast(from, (to or r.Position) - from, sightParams) == nil
end
Combat.clear = clear

----- The vine powers: ThornServer, with Combat's own helpers -----
local ThornServer = require(script.Parent:WaitForChild("ThornServer"))
-- (a thorn's blow on a player's body goes through hitPlayer like a sword's; everything else is Enemies')
local thornFoes = setmetatable({ damage = struck }, {
	__index = function(_, k)
		return Combat.enemies[k]
	end,
})
local thornKit = setmetatable({
	enemyRoot = targetRoot,
	foesAround = foesAround,
	groundAt = groundAt,
	clear = clear,
	heavyFoe = heavyFoe,
	fireAll = fireAll,
	fire = fire,
	body = body,
	inFront = Combat.inFront,
	enemies = thornFoes,
}, {
	__index = function(_, k)
		if k == "downed" then
			return Combat.downed
		end
		return nil
	end,
})
ThornServer.init(thornKit)

----- The ancestor Echoes (Art 2): Echoes, with the same helpers -----
-- may an Echo take hold of this body: not a player in a Wall, the hall, a roll, or beyond hurting. It opens a PvP fight
hostile = function(player: Player, model: Model): boolean
	local victim = playerOf(model)
	if not victim then
		return enemyRoot(model) ~= nil
	end
	local s = states[victim]
	if victim == player or not s or not targetRoot(model) or victim:GetAttribute("InTrial") or player:GetAttribute("InTrial") or victim:GetAttribute("InHall") or victim:GetAttribute("DevAway") or player:GetAttribute("DevAway")
		or victim:GetAttribute("DevGod") or (model:GetAttribute("SpawnGrace") or 0) > workspace:GetServerTimeNow() or clock() - s.dodgeT < PLAYER.iframes + LATENCY then
		return false
	end
	if Combat.markPvp then
		Combat.markPvp(victim, player)
	end
	model:SetAttribute("BlowAt", workspace:GetServerTimeNow())
	return true
end
Combat.echoRegen = Echoes.regen
Combat.atBack = Echoes.atBack
local echoKit = setmetatable({
	tally = tally,
	graft = Grafts.landed,
	states = states,
	strain = strain,
	ember = ember,
	bodies = bodies,
	hostile = hostile,
	strikePlayer = function(player: Player, attacker: Model, blow: any)
		return Combat.strikePlayer(player, attacker, blow)
	end,
	-- (SA6) how far back this player's view of the others is (ping + a frame, at most REWIND_CAP), and a blow judged then
	-- (SA7) and 0 for a foe this player's client predicts (Combat.predicted)
	rewind = function(player: Player, model: Model?): number
		if model and Combat.predicted(player)[model] then
			return 0
		end
		return math.min(Combat.ping(player) + 1 / 60, REWIND_CAP)
	end,
	-- (SA7, defender first) how long a spell on this player waits before it is judged: their round trip, at most
	-- REWIND_CAP. A roll or guard they pressed before their screen showed the release has reached the server by then
	grace = function(target: Player): number
		return math.min(Combat.ping(target), REWIND_CAP)
	end,
	judged = function(t: number, fn: (...any) -> any, ...: any): any
		judgeAt = t
		local ok, r = pcall(fn, ...)
		judgeAt = nil
		if not ok then
			warn("[SA judged] " .. tostring(r))
		end
		return r
	end,
	aimLook = function(player: Player, facing: Vector3, deg: number): Vector3
		return Weave.saLook(player, facing, deg)
	end,
}, { __index = thornKit })
Echoes.init(echoKit)
Grafts.init(echoKit)
Sword.init(echoKit)
Weave.init(echoKit)

----- Player actions -----
local function onSwing(player: Player, s: State, character: Model, kind: any, index: any, charge: any, id: any)
	-- a heavy's press: only marks when it began, so the release can't claim a charge it never held
	if kind == "heavy" and charge == -1 then
		-- (not in the first half of the last swing: no charging a heavy through a blow; the release still waits out its gap)
		local last = s.swings[s.lastSwing]
		if not (last and clock() - last.t0 < last.gap * 0.5) then
			s.chargeT = clock()
		end
		return
	end
	if typeof(id) ~= "number" or id ~= id or id >= 2 ^ 31 or id <= s.lastSwing then
		return
	end
	local weapon = weaponOf(character)
	if not weapon then
		return
	end
	-- (sword rework: a magician's blade is self-defence only; the Star moves ride on light indices past the chain)
	local ruled, commit = SwordRules.swing(player, s, character, weapon, kind, index)
	if ruled == false then
		return
	end
	local def = if ruled then ruled elseif kind == "heavy" then weapon.heavy
		elseif kind == "counter" then (if clock() - (s.parriedT or -math.huge) < 0.6 + LATENCY then weapon.counter else nil)
		elseif kind == "light" and typeof(index) == "number" then weapon.lights[index]
		else nil
	if not def then
		return
	end
	-- the graft this host wears: its windup, reach or damage cost is in the move, as on the client
	local host = if ruled then nil elseif kind == "heavy" then "heavy" elseif kind == "counter" then nil elseif index == #weapon.lights then "finisher" else "light"
	def = if host then Rolls.grafted(def, Rolls.graftOn(player, host)) else def
	-- the sword path's form of it (Tempered's variant rides in the light's charge place: 1 step-cut, 2 check, last light only)
	local variant = if host == "finisher" and SwordPath.realm(player) >= 2 and (charge == 1 or charge == 2) then charge else 0
	def = SwordPath.move(player, def, host, variant, if kind == "light" then Sword.sinceParry(s) else nil)
	-- swings can't start sooner than the client's own swing lets the next one (a counter answers a parry, not a swing)
	local now = clock()
	local previous = s.swings[s.lastSwing]
	if previous and kind ~= "counter" and now - previous.t0 < previous.gap - LATENCY then
		return
	end
	-- a light string goes 1, 2, 3 in order: no picking the strongest link over and over
	if kind == "light" and index ~= 1 and not (ruled and ruled.alone) and not (previous and previous.light and previous.index == index - 1) then
		return
	end
	if kind == "counter" then
		s.parriedT = nil -- (one answer to each parry)
	end
	-- (the client's timings: a light's Swing goes at its start, a heavy's at the release, a counter's out of the parry;
	-- lights and heavies lock their whole recovery here as on the client, DemoConfig.recovery, with one LATENCY of grace)
	local gap = if kind == "heavy" then def.windup * 0.15 + def.active + DemoConfig.recovery(def)
		elseif kind == "counter" then (def.windup + def.active + def.recover * 0.4) * 0.9
		else def.windup + def.active + DemoConfig.recovery(def)
	local sooner = if kind == "light" then math.max(Echoes.sooner(player, s), Sword.sooner(player, s, def)) else 0 -- (Hask's Count, Ember Breath: never the sum)
	gap -= sooner
	-- the charge is only what the time since the press could have held (the client's word caps it)
	local held = if def.charged and typeof(charge) == "number" and charge == charge then math.clamp(charge, 0, 1) else 0
	local since = 0 -- (a heavy's: s since its press)
	if kind == "heavy" then
		-- a heavy is released only after its press and a real windup (the client sends it at windup * 0.85)
		since = if s.chargeT then now - s.chargeT else -math.huge
		s.chargeT = nil
		if since < def.windup * 0.85 - LATENCY then
			return
		end
		if held > 0 then
			held = math.clamp(math.min(held, (since - def.windup * 0.85 + LATENCY) / ((def.charged - 1) * 1.2)), 0, 1)
		end
	end
	s.lastSwing = id
	if commit then
		commit() -- (the Star move is spent only once the swing is taken)
	end
	s.blocking = false -- (a blow lowers the guard: the referee doesn't take the client's word that it did)
	s.swings[id] = { def = def, t0 = now, charge = held, hits = {}, host = host, light = kind == "light", index = if kind == "light" then index else nil, gap = gap,
		-- (a heavy's t0 is its release: only the last of its windup and its blow are left after it)
		late = if kind == "heavy" then def.windup * 0.15 + def.active else def.windup + def.active,
		early = if kind == "heavy" then math.max(0, def.windup * 0.15 - LATENCY * 0.5) else def.windup * 0.85 - LATENCY * 0.5 - sooner,
		-- (SA-J) the contact frame, where the client's strike begins: the server's own test starts here, not at early
		contact = if kind == "heavy" then def.windup * 0.15 else def.windup - sooner }
	s.swings[id - 6] = nil
	s.swings[id].form = def.form -- (Tempered's: "step" or "check", for the Ledger)
	Echoes.swung(player, s, character, weapon, s.swings[id])
	Grafts.tell(player, character, host, held, if kind == "heavy" then def.windup * 0.15 else def.windup - sooner)
	Sword.swung(player, s, character, weapon, s.swings[id], since) -- (Flare Edge's crescent)
end

local function onHit(player: Player, s: State, character: Model, root: BasePart, id: any, enemy: any, tested: boolean?)
	local swing = if typeof(id) == "number" then s.swings[id] else nil
	local target = targetRoot(enemy, character)
	local weapon = weaponOf(character)
	if not swing or not target or not weapon or swing.hits[enemy] or (s.hurtAt or 0) > swing.t0 + LATENCY then
		return -- (nor from a swing a wound cut short after it began)
	end
	local def = swing.def
	if not tested then -- (SA5: the server's step already ran its own test on the rewound root, Combat.saHits)
		local elapsed = clock() - swing.t0
		if elapsed > swing.late + LATENCY * 2 or elapsed < swing.early then
			return
		end
		local radius = (enemy :: Model):GetAttribute("Radius") or 1.5
		-- the client's own test (flat reach, 6 studs of height) plus slack for where each body was a ping ago;
		-- shortcut: no position rewind, so the slack is 1.5 / 30 not 1.0 / 20; tighten when HRP history lands
		local off = target.Position - root.Position
		if math.abs(off.Y) > 6 + 1.5 or (off * Vector3.new(1, 0, 1)).Magnitude > def.reach + radius + 1.5 then
			return
		end
		if not Combat.inFront(root, target.Position, math.min(def.arc + 30, 300)) then
			return
		end
		if not clear(root.Position, enemy) then
			return -- (not through a wall)
		end
	end
	swing.hits[enemy] = true
	if CollectionService:HasTag(enemy, "DemoFolk") then
		return -- (the common folk: no fight in them, and no one here to hurt them)
	end
	local victim = playerOf(enemy)
	if victim then
		-- one blade blow on the same player per 0.2 s at most (no real string lands faster)
		if clock() - (s.pvpT[victim] or -math.huge) < 0.2 then
			return
		end
		s.pvpT[victim] = clock()
	end
	if not victim and Combat.onLanded then
		Combat.onLanded(player, enemy)
	end
	local scale = if def.charged then 1 + (def.charged - 1) * swing.charge else 1
	local crit = false
	local buff = s.buff
	if buff and clock() < buff.untilT then
		if buff.kind == "damage" then
			-- (a race's blessing is thorn on the blade: on a player it gives the same share a thorn blow does)
			scale *= if victim and Line.gate(player) then 1 + (buff.amount - 1) * Lineage.PVP_THORN else buff.amount
		elseif buff.kind == "crit" then
			scale *= 2
			crit = true
			s.buff = nil
			player:SetAttribute("BlessingEnd", 0)
		end
	end
	-- the attributes: Strength behind heavy blows and greatswords, Agility behind the rest; Strength behind the
	-- strain on a guard
	local heavy = def.charged ~= nil or def.anim == "Bash" or def.shock == "big" or weapon.stance == "StanceG"
	local vit = Lineage.vitalsOf(player)
	local might = if heavy then vit.heavyDamage else vit.lightDamage
	local rolled = Lineage.mod(player, "postureDamage") * (if heavy then Lineage.mod(player, "heavyPosture") else 1)
		* (if enemy:GetAttribute("GuardBroken") then Lineage.mod(player, "staggerPosture") else 1) -- (a Roseheir on a staggered foe)
		* (if clock() - (s.landT or -math.huge) > FIRST_GAP then Lineage.mod(player, "firstFlame") else 1) -- (First Flame)
	-- the sword path (pc_p3_spec 5.0): High Guard's heavy lean; Kindled Blade on a raised guard (a player's here; a foe's
	-- through guardPosture). In PvP rolled x kindled x lean is held to 1.12: the one number behind strain and posture
	local swordRealm = SwordPath.realm(player)
	local heavyHost = swing.host == "heavy"
	local lean = SwordPath.lean(player)
	if heavyHost and lean and lean.heavy then
		rolled *= lean.heavy
	end
	if victim then
		local vs = states[victim]
		rolled = math.min(rolled * (if heavyHost and swordRealm >= 3 and vs and vs.blocking then SwordPath.N.kindled.pvpGuard else 1), SwordPath.N.clamp)
	end
	local push = vit.postureDamage * rolled
	local damage = def.damage * scale * (weapon.damageScale or 1) * might * (if victim and def.pvpScale then def.pvpScale else 1) -- (Falling Star: x1.0 of the heavy on a player)
		* (if Combat.inFront(target, root.Position, 180) then 1 else Lineage.mod(player, "backstab")) -- (Backbiter: from behind)
	local openKey = if victim then "GuardBroken" else "Broken"
	local wasOpen = (enemy :: Model):GetAttribute(openKey) == true
	local function graft(onGuard: boolean)
		Grafts.landed(player, character, root, enemy, swing, damage, not wasOpen and enemy:GetAttribute(openKey) == true, onGuard)
	end
	if victim then
		local outcome = hitPlayer(player, victim, damage, def.posture * scale * (weapon.postureScale or 1) * push, { crit = crit, melee = true, strain = rolled, unblockable = def.unblockable, guardBreak = def.guardBreak })
		fire(player, "Struck", enemy, id, outcome) -- (E1: the striker's own word on the blow: blood, or steel)
		if outcome == "hit" or outcome == "blocked" or outcome == "downed" then
			s.landT = clock() -- (a dodged or parried blow keeps the First Flame)
			Sword.landed(player, enemy, SwordPath.link(swing.host, swing.form))
			if heavyHost then
				Progress.sword(player, "heavies", enemy, nil)
			end
		end
		if outcome == "blocked" then
			Sword.guarded(player, enemy, swing) -- (the barb mark)
		elseif outcome == "hit" and swing.form == "check" then
			fire(victim, "Shove", root.Position, SwordPath.N.check.pvpKnock * 3, 4) -- (the check's knockback; a player's body is their client's to move)
		end
		if outcome ~= "hit" and outcome ~= "downed" then
			if outcome == "blocked" then
				graft(true)
			end
			return -- (dodged, turned or guarded: nothing won back)
		end
	else
		Progress.blow(player, enemy, Combat.enemies.of(enemy))
		local turned, verdict = Combat.enemies.damage(enemy, damage, def.posture * scale * (weapon.postureScale or 1) * push, player, { knockback = def.knockback, heavy = def.charged ~= nil or def.anim == "Bash" or def.shock == "big", crit = crit, launch = def.launch, melee = true, since = clock() - swing.t0,
			guardPosture = if heavyHost and swordRealm >= 3 then SwordPath.N.kindled.guard else nil })
		fire(player, "Struck", enemy, id, verdict)
		if verdict == "hit" or verdict == "guarded" then
			Sword.landed(player, enemy, SwordPath.link(swing.host, swing.form))
			if heavyHost then
				Progress.sword(player, "heavies", enemy, Combat.enemies.of(enemy))
			end
		end
		if verdict == "guarded" then
			Sword.guarded(player, enemy, swing)
		end
		if turned or verdict == "guarded" then
			graft(true)
		end
		if turned then
			return -- (a spam blow turned clean by the foe's read: nothing won back off it)
		end
		s.landT = clock()
		if (enemy :: Model):GetAttribute("Kind") == "Dummy" then
			return -- (straw bleeds nothing: no ember, lifesteal or rally off a dummy)
		end
	end
	Echoes.landed(player, character, root, enemy, weapon, swing)
	graft(false)
	ember(player, EMBER.onHit * Lineage.mod(player, "emberOnHit"))
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if weapon.lifesteal and humanoid and humanoid.Health > 0 then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + weapon.lifesteal)
	end
	-- rally: striking back wins back part of a fresh wound
	if s.rally > 0 and clock() < s.rallyT and humanoid and humanoid.Health > 0 then
		local back = math.min(s.rally, def.damage * scale * PLAYER.rallyPerHit)
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + back)
		s.rally -= back
		player:SetAttribute("Rally", s.rally)
	end
end

-- a riposte: on a foe's Broken guard, or a player's GuardBroken one (PvP); close enough, once a second
local function onRiposte(player: Player, s: State, character: Model, root: BasePart, enemy: any)
	local target = targetRoot(enemy, character)
	local victim = playerOf(enemy)
	local weapon = weaponOf(character)
	local now = clock()
	-- (a player's snapped guard by the referee's clock: in its last beat it's back up, as strikePlayer and Block count it)
	local vs = if victim then states[victim] else nil
	local open = if vs then now < vs.brokenT - TIMING.early else not victim and (enemy :: Model):GetAttribute("Broken")
	if not target or not weapon or not open or now - s.riposteT < 1 or not SwordRules.riposte(player) then -- (a magician's parry opens a cast, not a riposte)
		return
	end
	if (target.Position - root.Position).Magnitude > 9 or not clear(root.Position, enemy) then
		return
	end
	s.riposteT = now
	local riposte = weapon.riposte
	-- (its graft: the blow comes later by a windup cost, the next riposte by a cooldown one)
	local graft = Rolls.graftOn(player, "riposte")
	local at = riposte.time * 0.42 + (graft and graft.cost.windup or 0)
	s.riposteT += graft and graft.cost.cooldown or 0
	local swing = { host = "riposte", def = riposte, charge = 0 }
	Progress.sword(player, "ripostes", enemy, if victim then nil else Combat.enemies.of(enemy)) -- (the sword's counter)
	Grafts.tell(player, character, "riposte", 0, at)
	Echoes.riposted(player, character, enemy, at + 0.02)
	if victim then
		-- the snapped guard is spent on it, and nothing turns it
		if vs then
			vs.brokenT = 0
		end
		enemy:SetAttribute("GuardBroken", false)
		fireAll("Riposted", enemy, character)
		task.delay(at, function()
			local vc, vh = body(victim)
			local vs2 = states[victim]
			if victim:GetAttribute("InTrial") or player:GetAttribute("InTrial") or victim:GetAttribute("DevAway") or player:GetAttribute("DevAway") then
				return -- (no blows in or out of the Inner Hall, nor a dev's tour or ghost)
			end
			if vc == enemy and vh and vs2 and not vc:GetAttribute("Downed") and not victim:GetAttribute("DevGod") then
				if Combat.markPvp then
					Combat.markPvp(victim, player) -- (it skips strikePlayer, so it marks the fight itself)
				end
				vc:SetAttribute("BlowAt", workspace:GetServerTimeNow())
				local dealt = math.min(riposte.damage, vh.MaxHealth * PLAYER.riposteCap) -- (never a kill from full off one snapped guard)
				wound(victim, vs2, vc, vh, character, dealt)
				fireAll("Damage", vc, math.floor(dealt + 0.5), "crit")
				tally(player, "sword", dealt)
				Grafts.landed(player, character, root, vc, swing, dealt, true, false)
			end
		end)
		return
	end
	Combat.enemies.riposted(enemy, player)
	task.delay(at, function()
		if enemyRoot(enemy) then
			-- (Kindled Blade: a riposte bites a foe harder; on a player nothing changes)
			local dealt = riposte.damage * (if SwordPath.realm(player) >= 3 then SwordPath.N.kindled.riposte else 1)
			Combat.enemies.damage(enemy, dealt, 0, player, { riposte = true })
			Grafts.landed(player, character, root, enemy, swing, dealt, true, false)
		end
	end)
end

local function onDrink(player: Player, s: State, humanoid: Humanoid)
	local now = clock()
	local flasks = player:GetAttribute("Flasks") or 0
	if flasks <= 0 or now - s.drinkT < PLAYER.drinkTime then
		return
	end
	s.drinkT = now
	player:SetAttribute("Flasks", flasks - 1)
	local whole, trial = humanoid.Health, player:GetAttribute("InTrial")
	task.delay(PLAYER.drinkTime * 0.55, function()
		if trial and humanoid.Health < whole then
			return -- (in a Wall a hit before it lands spills it)
		end
		if humanoid.Health > 0 and not (humanoid.Parent and humanoid.Parent:GetAttribute("Downed")) then
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + PLAYER.flaskHeal * Lineage.mod(player, "flaskHeal"))
			local feed = Lineage.mod(player, "flaskEmber")
			if feed > 0 then
				ember(player, feed) -- (the Founder's Lantern: every draught feeds the jewel too)
			end
			fireAll("Healed", humanoid.Parent)
		end
	end)
end

-- An art: readied, off cooldown; after its windup it blesses the blade or strikes its shape
local function onArt(player: Player, s: State, character: Model, id: any)
	local art = typeof(id) == "string" and DemoConfig.ARTS[id]
	if not art or player:GetAttribute("Art1") ~= id then
		return
	end
	local now = clock()
	if now < (s.cooldowns[id] or 0) - LATENCY then
		return
	end
	-- no art out of a swing still in its blow (as Block and Dodge): a swing can't be cancelled into the rush's i-frames
	local swing = s.swings[s.lastSwing]
	if swing ~= nil and now - swing.t0 < swing.gap - LATENCY then
		return
	end
	-- the breaker answers a stun or nothing: only out of a wound's flinch or a snapped guard, paid in Ember alone
	if art.breaker and (now > math.max(s.brokenT, s.hurtT) + LATENCY or not Lineage.spend(player, art.cost, true)) then
		return
	end
	-- Thorn Affinity: the thorns answer sooner (and bite harder, below)
	s.cooldowns[id] = now + art.cooldown * Lineage.vitalsOf(player).artCooldown
	Progress.art(player) -- (a race's counters: P1)
	-- the drowning root takes one foe: the nearest in front, chosen now so everyone sees the same one
	local seized = nil
	if art.shape == "grab" then
		local _, _, from = body(player)
		local best = math.huge
		for _, enemy in if from then foesAround(from.Position, art.reach + 2, player) else {} do
			local er = targetRoot(enemy)
			if from and er and clear(from.Position, enemy) then
				local offset = er.Position - from.Position
				local d = (offset * Vector3.new(1, 0, 1)).Magnitude - (enemy:GetAttribute("Radius") or 1.5)
				if d <= art.reach and math.abs(offset.Y) < 7 and d < best and Combat.inFront(from, er.Position, art.arc) then
					best, seized = d, enemy
				end
			end
		end
	end
	fireAll("Art", character, id, seized)
	-- the rush can't be caught, but its i-frames keep the roll's rate so they never chain end to end
	if art.shape == "dash" and now - s.dodgeT > PLAYER.dodgeTime + 0.32 - LATENCY then
		s.dodgeT = now
		s.dodgeAt = nil
	end
	task.delay(art.windup, function()
		local _, _, from = body(player)
		if not from or states[player] ~= s then
			return
		end
		if art.shape == "grab" then
			-- lifted into the water (a champion is too heavy: only held), pinned until it lets go
			-- (a player's body is their own client's to move: held and struck, not lifted)
			local er = seized and not playerOf(seized) and enemyRoot(seized)
			if er and seized:GetAttribute("Kind") ~= "Champion" then
				local TweenService = game:GetService("TweenService")
				local wasAnchored = er.Anchored
				local home = er.CFrame
				er.Anchored = true
				TweenService:Create(er, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = home * CFrame.new(0, 2.6, 0) * CFrame.Angles(math.rad(12), 0, math.rad(-8)) }):Play()
				task.delay(0.5 + art.hold, function()
					if not er.Parent then
						return
					end
					if wasAnchored then
						TweenService:Create(er, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = home }):Play()
					else
						er.Anchored = false
						pcall(er.SetNetworkOwner, er, nil)
						er.AssemblyLinearVelocity = Vector3.new(0, -14, 0)
					end
				end)
			end
			-- held under: a blow at each breath
			local scale = (if s.buff and s.buff.kind == "damage" and clock() < s.buff.untilT then s.buff.amount else 1) * Lineage.vitalsOf(player).thornDamage
			for tick = 1, art.ticks do
				task.delay(0.35 + (tick - 1) * art.hold / art.ticks, function()
					if seized and targetRoot(seized, character) then
						struck(seized, art.damage * scale, art.posture, player, { heavy = true, stun = art.hold - (tick - 1) * art.hold / art.ticks, art = id })
					end
				end)
			end
			return
		end
		if art.shape == "buff" then
			s.buff = { kind = art.buff, amount = art.amount or 1, untilT = clock() + art.seconds }
			player:SetAttribute("Blessing", art.name)
			player:SetAttribute("BlessingEnd", workspace:GetServerTimeNow() + art.seconds)
			return
		end
		local look = (from.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
		local scale = (if s.buff and s.buff.kind == "damage" and clock() < s.buff.untilT then s.buff.amount else 1) * Lineage.vitalsOf(player).thornDamage
		local pushed, met = 0, false
		for _, enemy in foesAround(from.Position, math.huge, player) do
			local er = targetRoot(enemy)
			if not er or not clear(from.Position, enemy) then
				continue
			end
			local offset = er.Position - from.Position
			local flat = offset * Vector3.new(1, 0, 1)
			local radius = enemy:GetAttribute("Radius") or 1.5
			local along = flat:Dot(look)
			local hit = math.abs(offset.Y) < 7
				and if art.shape == "ring" then flat.Magnitude <= art.reach + radius
					elseif art.shape == "cone" then flat.Magnitude <= art.reach + radius and Combat.inFront(from, er.Position, art.arc)
					else along > -1.5 and along <= art.reach + radius and (flat - look * along).Magnitude <= art.width / 2 + radius
			if hit and art.breaker then
				-- the breaker lands at once on everyone round you: thrown clear, or met
				local outcome = struck(enemy, art.damage * scale, art.posture, player, { shove = art.push, heavy = true, art = id })
				if outcome == "hit" or outcome == "downed" then
					pushed += 1
					local victim = playerOf(enemy)
					if victim then
						fire(victim, "Shove", from.Position, art.push * 4, 8) -- (a player's body is their client's to move)
					end
				elseif outcome == "guarded" or outcome == "blocked" or outcome == "parried" then
					met = true
				end
			elseif hit then
				-- a crescent reaches the far ones a moment later
				task.delay(if art.shape == "wave" then math.max(0, along) / DemoConfig.ART_WAVE_SPEED else 0, function()
					if targetRoot(enemy) then
						struck(enemy, art.damage * scale, art.posture, player, { knockback = art.knockback, heavy = true, stun = art.stun, art = id })
					end
				end)
			end
		end
		-- a breaker that moved no one, or that a guard met, leaves its user open (the stagger a turned blow gives)
		if art.breaker and (pushed == 0 or met) then
			s.staggerT = clock() + art.stunOnFail
			fire(player, "Parried", character, nil, art.stunOnFail)
		end
	end)
end

function Combat.handleNow(player: Player, action: any, a: any, b: any, c: any, d: any)
	local s = states[player]
	local character, humanoid, root = body(player)
	if not s or not character or not humanoid or not root or typeof(action) ~= "string" then
		return
	end
	-- flood guard: 60 actions a second is far beyond any real hands
	local now = clock()
	if now - s.budgetT > 1 then
		s.budget = 0
		s.budgetT = now
	end
	s.budget += 1
	if s.budget > 60 or character:GetAttribute("Downed") or character:GetAttribute("Carrying") or character:GetAttribute("Gripping") or player:GetAttribute("DevAway") == "ghost" then
		return -- (a dev ghost does nothing: Walls.devSpectate)
	end
	-- a blade put away strikes nothing (contract rule 7), nor an arm a parry has just thrown wide
	if (action == "Swing" or action == "Hit" or action == "Riposte" or action == "Art") and (character:GetAttribute("Sheathed") or now < s.staggerT) then
		return
	end
	-- nor a cast or a spell out of the parried stagger (the punish window is the parrier's); a roll only its last beat
	if ((action == "Cast" or action == "Weave") and now < s.staggerT) or (action == "Dodge" and now < s.staggerT - TIMING.early) then
		return
	end
	-- nor a draught out of any stun (the client's canAct, held here too): a flask is no answer to a snapped guard
	if action == "Drink" and (now < s.staggerT or now < s.brokenT or now < s.hurtT - LATENCY) then
		return
	end
	-- the blade drawn over the shoulder is in hand only once the draw has played out (the client's own lock, less latency)
	local style = DemoConfig.STYLES.blade
	if (action == "Swing" or action == "Art") and now - (character:GetAttribute("DrawnAt") or -math.huge) < style.time - style.grab - LATENCY * 2 then
		return
	end
	-- a snapped guard is a stagger: no blow or cast out of it (but the breaker art, its answer), and the roll only in its last beat
	local breaker = action == "Art" and typeof(a) == "string" and DemoConfig.ARTS[a] ~= nil and DemoConfig.ARTS[a].breaker == true
	if (action == "Swing" or action == "Hit" or action == "Riposte" or (action == "Art" and not breaker) or action == "Cast" or action == "Weave") and now < s.brokenT or action == "Dodge" and now < s.brokenT - TIMING.early then
		return
	end
	-- nor a blow or another spell while a spell winds up (the client's one-action lock, held here: Weave.cast sets castUntil)
	if (action == "Swing" or action == "Art" or action == "Riposte" or action == "Cast" or action == "Weave") and now < (s.castUntil or 0) - LATENCY then
		return
	end
	-- striking out ends the spawn grace (a spell's ends it in Weave.cast, once it is paid)
	if (action == "Swing" or action == "Art" or action == "Riposte") and character:GetAttribute("SpawnGrace") then
		character:SetAttribute("SpawnGrace", nil)
	end
	if action == "Swing" then
		onSwing(player, s, character, a, b, c, d)
	elseif action == "Hit" then
		onHit(player, s, character, root, a, b)
	elseif action == "Riposte" then
		onRiposte(player, s, character, root, a)
	elseif action == "Block" then
		-- (no guard inside a roll's i-frames, nor in a swing still in its blow: none of them stack)
		local swing = s.swings[s.lastSwing]
		local swinging = swing ~= nil and now - swing.t0 < swing.gap - LATENCY
		local raising = a == true and not s.blocking and not swinging
		s.blocking = a == true and not swinging and now >= s.brokenT - TIMING.early and now - s.dodgeT > PLAYER.iframes and now >= (s.glintT or 0) -- (a snapped guard can't be raised till its last beat; nor in a Glintstep's landing)
		-- a guard asked for a hair inside the swing's lock (its packet came late) is kept and raised when the lock ends,
		-- with no parry window: the client sends Block once, so a refusal left its guard up on screen only
		s.blockWanted = if a == true and swinging then s.lastSwing else nil
		if s.blockWanted then
			local id = s.lastSwing
			task.delay(swing.t0 + swing.gap - LATENCY - now, function()
				local t = clock()
				if s.blockWanted == id and s.lastSwing == id and t >= s.brokenT - TIMING.early and t - s.dodgeT > PLAYER.iframes and not character:GetAttribute("Downed") then
					s.blocking = true
					s.raiseT = t
				end
				s.blockWanted = nil
			end)
		end
		-- a fresh parry window only after a rest well past the window itself, so toggling guard doesn't parry
		-- everything; a parry earns the next raise its window at once, but only inside the flurry (0.8 s)
		local held = weaponOf(character)
		local rest = SwordRules.rest(player, if held then 2 * held.block.parryWindow + LATENCY else 0.45) -- (a magician's: x1.5)
		-- the rest counts from the last raise of any kind, so a toggling guard keeps putting its next window off
		local lastRaise = s.raiseT or -math.huge
		if raising then
			s.raiseT = now
		end
		if raising and s.blocking and ((s.parryFree and now - s.parryFree < 0.8 and SwordRules.flurry(player)) or now - lastRaise > rest) then
			s.blockT = now
			s.parryFree = nil
		end
	elseif action == "Dodge" then
		-- (the client rolls every dodgeTime + 0.32 at most; anything sooner would chain the i-frames end to end)
		-- and none out of a swing still in its blow, nor with the guard up
		local swing = s.swings[s.lastSwing]
		local swinging = swing ~= nil and now - swing.t0 < swing.gap - LATENCY
		-- (SA movement port: nor within a Rootdash's or Petalstep's rest, one rest with the roll; GoServer sets dashT)
		if now - s.dodgeT > PLAYER.dodgeTime + 0.32 - LATENCY and now - (s.dashT or -math.huge) >= 2.2 - LATENCY and not swinging and not Echoes.stopped(s) then
			s.dodgeT = now
			s.dodgeAt = root.Position
			Sword.beat(s, false) -- (Ember Breath's beat)
			Echoes.rolled(player, character, root)
			s.blocking = false
			s.blockWanted = nil
			-- (SA4) the server owns the body: the roll moves it here, on the root's persistent FightMove, the client's way
			-- (a: the client's flat roll direction; only its direction is taken)
			if DemoConfig.SA and typeof(a) == "Vector3" and a == a and (a * Vector3.new(1, 0, 1)).Magnitude > 0.01 then
				local dir = (a * Vector3.new(1, 0, 1)).Unit
				local distance = PLAYER.dodgeDistance * Lineage.vitalsOf(player).dodgeDistance * Lineage.mod(player, "dodgeDistance")
				local start = math.max(0, root.AssemblyLinearVelocity:Dot(dir))
				-- (the roll's clock from the frame whose step saw the Cmd: this post runs a frame's time after it, and
				-- the client's prediction starts on that frame too, FightSim.drive)
				FightSim.drive(root, dir, PLAYER.dodgeTime, FightSim.rollSpeed(start, distance / PLAYER.dodgeTime / 0.71), nil, time() - 1 / 60)
			end
		end
	elseif action == "Drink" then
		onDrink(player, s, humanoid)
	elseif action == "Art" then
		onArt(player, s, character, a)
	elseif action == "Lock" and DemoConfig.SA then
		-- (SA6) the lock-on the step aims at (Fight.Lock): a body that can be struck, or none
		s.lock = if typeof(a) == "Instance" and a:IsA("Model") and targetRoot(a, character) then a else nil
	elseif action == "Cast" then
		-- nor a cast out of a swing still in its blow: the swing is committed, a cast doesn't cancel it
		local swing = s.swings[s.lastSwing]
		if DemoConfig.SA then
			b = Weave.saAim(player, s, root) -- (SA6: the server's aim at release, the camera or the lock; the client's is ignored)
		end
		if not (swing ~= nil and now - swing.t0 < swing.gap - LATENCY) then
			local had = player:GetAttribute("Ember")
			ThornServer.cast(player, s, character, root, a, b, c)
			if (player:GetAttribute("Ember") or 0) < (had or 0) then
				Echoes.burn(player, root, b) -- (Maren's hedge: Ember spent at it burns it)
			end
		end
	elseif action == "Weave" then
		-- a spell: the Cast guards above, and not out of a swing still in its blow (p5_spec 5.0)
		local swing = s.swings[s.lastSwing]
		if not (swing ~= nil and now - swing.t0 < swing.gap - LATENCY) then
			Weave.cast(player, s, character, root, a, b, c)
		end
	elseif action == "WeaveAim" then
		Weave.aimAt(player, s, root, a, b) -- (a ray's release aim: Weave checks it)
	elseif action == "Echo" then
		if DemoConfig.SA and a == "cast" then
			b = Weave.saAim(player, s, root) -- (SA6: as Cast)
		end
		Echoes.press(player, s, character, root, a, b)
	elseif action == "Breath" then
		Sword.breath(player, s, character) -- (Ember Breath, B: judged on the server's beat)
	elseif action == "Agile" then
		-- the thorn's movement is the client's own body; everyone else is only told, to draw it. No "spring" (the
		-- Rootspring is gone), and a dozen a second at most, so one client can't flood every screen
		if now - s.agileT > 1 then
			s.agileT, s.agileN = now, 0
		end
		s.agileN += 1
		local ok = typeof(a) == "string" and #a <= 12 and a ~= "spring" and (b == nil or typeof(b) == "Vector3" or typeof(b) == "number")
		if ok and s.agileN <= 12 then
			if DemoConfig.SA and Combat.fxU then
				Combat.fxU:FireAllClients("Agile", character, a, b) -- (SA7: a cosmetic relay, a lost one costs nothing)
			else
				fireAll("Agile", character, a, b)
			end
			if a == "drop" then
				ThornServer.dropStart(s, root)
			elseif a == "slam" and typeof(b) == "Vector3" and now >= s.brokenT and now >= s.staggerT then
				ThornServer.slam(player, s, character, root, b) -- (pass 26: Rooted Drop's landing strikes)
			end
		end
	end
end

----- Server Authority (SA3, SA4): the intent queue and the server's step -----
-- On SA every action (a client's remote, a bot's, the harness's) waits in the queue and is resolved once a frame
-- right after the step (Combat.post, PostSimulation, whose time() reads 1/60 past the step's: measured 2026-12-07);
-- on the old path Combat.handle runs it at once.
-- (Not inside the bound step itself: simulation callbacks refuse GetService and other calls the resolution code makes,
-- e.g. Line.worn. The server never resimulates, so a resolution there is not rolled back either way.)
local intents: { any } = {}
local queued: { [Player]: number } = {} -- (SA-J) this frame's intents per player
function Combat.intend(player: Player, action: any, ...: any)
	local n = queued[player] or 0
	if n < 8 then -- (a flood cap per player, so one client can't crowd out the rest; handleNow's 60 a second still holds)
		queued[player] = n + 1
		table.insert(intents, table.pack(player, action, ...))
	end
end

function Combat.handle(player: Player, action: any, a: any, b: any, c: any, d: any)
	if DemoConfig.SA then
		Combat.intend(player, action, a, b, c, d)
		return
	end
	Combat.handleNow(player, action, a, b, c, d)
end

local SIM = { keys = setmetatable({} :: any, { __mode = "k" }), posture = 0, ember = 0, seq = setmetatable({} :: any, { __mode = "k" }), cmds = {} :: { any }, skipped = 0 }
local FIGHT_OUT = { "SwingId", "SwingT0", "Blocking", "BlockT", "DodgeT", "StaggerT", "HurtT", "BrokenT", "CastUntil", "BreathT", "Posture", "PostureMax", "GuardBroken", "Ember", "AimDir" }
function Combat.step(dt: number)
	local t = clock()
	-- the keys: each player's Fight actions as the step sees them (logged for the SA3 proof), and the body's facing
	for _, player in Players:GetPlayers() do
		local ctx = FightSim.context(player)
		if not ctx then
			continue
		end
		local keys = SIM.keys[player] or {}
		SIM.keys[player] = keys
		for _, name in FightSim.ACTIONS do
			local act = ctx:FindFirstChild(name) :: InputAction?
			local on = act ~= nil and act:GetState() == true
			if on ~= (keys[name] == true) then
				keys[name] = on
				if workspace:GetAttribute("FightSimLog") then -- (a test turns it on: the SA3 proof that keys reach the step)
					print(string.format("[FightSim] %.3f %s %s %s", t, player.Name, name, if on then "down" else "up"))
				end
			end
		end
		-- (SA5) the client's fight calls (DemoClient.State): Cmd = (seq, code, arg), one per frame; a new seq is a new call
		local cmdAct = ctx:FindFirstChild("Cmd") :: InputAction?
		local v = cmdAct and cmdAct:GetState()
		if typeof(v) == "Vector3" then
			local seq = math.round(v.X)
			local last = SIM.seq[player]
			if seq ~= 0 and seq ~= last then
				if last and seq ~= last % 999 + 1 then
					SIM.skipped += 1 -- (a call the step never saw: counted for the report)
				end
				SIM.seq[player] = seq
				table.insert(SIM.cmds, { player, math.round(v.Y), math.round(v.Z) })
			end
		end
		local character, humanoid, root = body(player)
		local faceAct = ctx:FindFirstChild("Face") :: InputAction?
		if character and humanoid and root and faceAct then
			local look = faceAct:GetState()
			local engaged = typeof(look) == "Vector3" and look == look and look.Magnitude > 0.01 -- (zero: the client isn't engaged)
			FightSim.face(root, if engaged then look else Vector3.zero, engaged and not root.Anchored and not character:GetAttribute("Downed"))
			if humanoid.AutoRotate == engaged then
				humanoid.AutoRotate = not engaged -- (the CameraRig's rule: engaged, the view turns the body; else the walk)
			end
		end
		-- (SA7) the walk's pace from the client's Controller (Speed action: sprint, guard, a stance's slow), never past a
		-- sprint's carry with every slow and the dev panel's speed in it
		local speedAct = ctx:FindFirstChild("Speed") :: InputAction?
		local pace = speedAct and speedAct:GetState()
		if character and humanoid and typeof(pace) == "Vector3" and pace.X == pace.X then
			-- (the blood's speed and the free run's are in the client's sprint: without them a fast blood's sprint was cut)
			-- (the free run's only with the blade away, as the client's sprint: review 6)
			local cap = PLAYER.sprintSpeed * (if weaponOf(character) then 1 else math.max(1, PLAYER.unarmedSpeed or 1)) * Lineage.vitalsOf(player).speed * 1.5 * Lineage.slow(character) * (tonumber(player:GetAttribute("DevSpeed")) or 1)
			local ws = math.clamp(pace.X, 0, cap)
			if math.abs(humanoid.WalkSpeed - ws) > 1e-3 then
				humanoid.WalkSpeed = ws
			end
		end
	end
	for player, s in states do
		local character = player.Character
		-- character.Fight, written only here, from Combat's state (still the truth in SA4)
		local fight = character and character:FindFirstChild("Fight")
		if character and fight then
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				Weave.aimStep(player, s, root, t) -- (SA6: a ray's live AimDir)
			end
			local lockValue = fight:FindFirstChild("Lock") :: ObjectValue?
			if lockValue and lockValue.Value ~= s.lock then
				lockValue.Value = s.lock
			end
			local swing = s.swings[s.lastSwing]
			local v = { s.lastSwing, swing and swing.t0 or 0, s.blocking, s.blockT, s.dodgeT, s.staggerT, s.hurtT, s.brokenT, s.castUntil or 0, s.breathT or 0,
				character:GetAttribute("Posture"), character:GetAttribute("PostureMax"), character:GetAttribute("GuardBroken"), player:GetAttribute("Ember"), s.aimDir or Vector3.zero }
			for i, key in FIGHT_OUT do
				local x = v[i]
				if typeof(x) == "number" and x == -math.huge then
					x = 0 -- (never: attributes keep no infinities)
				end
				if x ~= nil and fight:GetAttribute(key) ~= x then
					fight:SetAttribute(key, x)
				end
			end
		end
	end
end

-- once a frame right after the step (server only): what came in since, resolved in arrival order, then the old loops'
-- beats on the step's clock (posture eases every 0.1 s, Ember creeps every 1 s) and a snapped guard back by the clock
function Combat.post(dt: number)
	local t = clock()
	-- (SA5) the clients' fight calls from the step, in order, through DemoServer's door checks (the hall, the Walls)
	local cmds = SIM.cmds
	SIM.cmds = {}
	for _, c in cmds do
		local player, code, arg = c[1], c[2], c[3]
		local s = states[player]
		local door = Combat.door or Combat.handleNow
		if not s then
			continue
		end
		if code == 1 then
			task.spawn(door, player, "Swing", "light", arg // 10, arg % 10, s.lastSwing + 1)
		elseif code == 2 then
			task.spawn(door, player, "Swing", "heavy", 0, -1, 0)
		elseif code == 3 then
			task.spawn(door, player, "Swing", "heavy", 0, arg / 1000, s.lastSwing + 1)
		elseif code == 4 then
			task.spawn(door, player, "Swing", "counter", 0, 0, s.lastSwing + 1)
		elseif code == 5 then
			local r = math.rad(arg)
			task.spawn(door, player, "Dodge", Vector3.new(math.sin(r), 0, math.cos(r)))
		elseif code == 6 then
			task.spawn(door, player, "Breath")
		elseif code == 7 or code == 8 then
			task.spawn(door, player, "Block", code == 7)
		elseif code == 9 then
			task.spawn(door, player, "Lock", if arg == 1 then Weave.lockPick(player) else nil) -- (SA6)
		elseif code == 10 then
			-- (SA6) a spell: its row in WeaveShared.SPELLS and a blink's flat way in whole degrees (+180); other forms aim on the server
			local row = WeaveShared.SPELLS[arg // 1000]
			local _, _, root = body(player)
			local r = math.rad(arg % 1000 - 180)
			if row and root then
				task.spawn(door, player, "Weave", row.id, root.Position + Vector3.new(math.sin(r), 0, math.cos(r)) * 12, nil)
			end
		end
	end
	local queue = intents
	intents = {}
	table.clear(queued)
	for _, it in queue do
		task.spawn(Combat.handleNow, table.unpack(it, 1, it.n)) -- (task.spawn: a handler that yields can't stall the rest)
	end
	Weave.releaseDue(t) -- (SA6: spells released on the step's clock)
	Combat.saHits(t)
	SIM.posture += dt
	while SIM.posture >= 0.1 do
		SIM.posture -= 0.1
		Combat.postureTick(0.1)
	end
	SIM.ember += dt
	while SIM.ember >= 1 do
		SIM.ember -= 1
		Combat.emberTick()
	end
	for player, s in states do
		-- a snapped guard comes back by the clock (the old path's task.delay in strain)
		local character = player.Character
		if character and character:GetAttribute("GuardBroken") == true and t >= s.brokenT - 0.01 then
			character:SetAttribute("GuardBroken", false)
		end
	end
end
-- (SA5) the server finds the blade's hits: every swing in its active window (SwingT0 + early to + late, time(), no
-- latency grace), tested as the client's strike tests (6 studs of height, flat reach + Radius, half the arc, 1.5 studs
-- point-blank, no wall between) against each body's root where the attacker saw it: HitHistory at now - rewind
-- (rewind = ping + a frame, at most REWIND_CAP). A pass is the old onHit from its swing.hits on, judged at that time.
local HitHistory = require(script.Parent:WaitForChild("HitHistory"))
local FLAT = Vector3.new(1, 0, 1)
function Combat.saHits(t: number)
	local targets: { Model } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(targets, p.Character)
		end
	end
	for _, e in CollectionService:GetTagged("DemoEnemy") do
		if e:IsA("Model") then
			table.insert(targets, e)
		end
	end
	for player, s in states do
		local swing = s.swings[s.lastSwing]
		local character, _, root = body(player)
		if not swing or not character or not root then
			continue
		end
		local elapsed = t - swing.t0
		if elapsed < (swing.contact or swing.early) or elapsed > (swing.late or 0) then
			continue
		end
		local def = swing.def
		local back = t - math.min(Combat.ping(player) + 1 / 60, REWIND_CAP)
		local predicted = Combat.predicted(player) -- (SA7: those foes are judged at now)
		local look = (root.CFrame.LookVector * FLAT).Unit
		local cosArc = math.cos(math.rad(def.arc / 2))
		for _, model in targets do
			if swing.hits[model] or model == character then
				continue
			end
			local er = targetRoot(model, character)
			if not er then
				continue
			end
			local bt = if predicted[model] then t else back
			local at = if predicted[model] then er.Position else (HitHistory.at(model, bt) or er.CFrame).Position
			local off = (at - root.Position) * FLAT
			if math.abs(at.Y - root.Position.Y) > 6 or off.Magnitude > def.reach + (model:GetAttribute("Radius") or 1.5) then
				continue
			end
			if off.Magnitude >= 1.5 and look:Dot(off.Unit) < cosArc then
				continue
			end
			if not clear(root.Position, model, at) then
				continue
			end
			judgeAt = bt
			local ok, err = pcall(onHit, player, s, character, root, s.lastSwing, model, true)
			judgeAt = nil
			if not ok then
				warn("[SA hits] " .. tostring(err))
			end
		end
	end
	-- this frame's roots, for the next frames' tests
	for _, model in targets do
		local er = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if er then
			HitHistory.record(model, t, er.CFrame)
		end
	end
	if math.random() < 0.01 then
		HitHistory.prune()
	end
end
function Combat.cmdSkipped(): number
	return SIM.skipped
end

if DemoConfig.SA then
	FightSim.add(Combat.step)
	-- (SA movement port) the body's own moves: checked, capped and driven in the step (GoServer)
	local GoServer = require(script.Parent:WaitForChild("GoServer")) :: any
	GoServer.stateOf = function(player: Player): any
		return states[player]
	end
	FightSim.add(GoServer.step)
	game:GetService("RunService").PostSimulation:Connect(Combat.post)
end

-- (pass 18) the dev panel's hand on a fighter's state: the ember full or emptied, the riposte's rest gone
function Combat.dev(player: Player, what: string, _a: any?): boolean
	local s = states[player]
	if not s or not player.Character then
		return false
	end
	if what == "ember" then
		ember(player, 1e6)
	elseif what == "emberEmpty" then
		player:SetAttribute("Ember", 0)
	elseif what == "rest" then
		s.riposteT = -math.huge
		s.cooldowns.echo = nil -- (the Echo's too)
		player:SetAttribute("EchoReady", nil)
	else
		return false
	end
	return true
end

-- for the fighters' wits: how long since this player began a swing, and whether their guard is up
function Combat.swingAge(player: Player): number
	local s = states[player]
	local swing = s and s.swings[s.lastSwing]
	return if swing then clock() - swing.t0 else math.huge
end

-- habit reads for the fighters: swings begun in the last `window` seconds (only the last six are kept)
function Combat.swingCount(player: Player, window: number): number
	local s = states[player]
	local n, since = 0, clock() - window
	for _, swing in s and s.swings or {} do
		if swing.t0 >= since then
			n += 1
		end
	end
	return n
end

function Combat.dodgeAge(player: Player): number
	local s = states[player]
	return if s then clock() - s.dodgeT else math.huge
end

function Combat.isBlocking(player: Player): boolean
	local s = states[player]
	return s ~= nil and s.blocking
end

----- Enemy blows -----
export type Blow = { damage: number, posture: number?, unblockable: boolean?, guardBreak: boolean?, label: string?, missile: boolean?, strain: number?, source: string?, strainMax: number? } -- (source: "sword", "thorn" or "spell", for the duel test; strainMax: a spell's 35)

-- A blow reaches a player (a foe's, a thrown one, or another player's: hitPlayer). Returns "dodged", "parried",
-- "blocked", "hit", "downed" or nil.
function Combat.strikePlayer(player: Player, attacker: Model, blow: Blow): string?
	-- (SA-J) the rewound time is the first struck body's alone: splash, alight or a mirror inside this blow is judged now
	local rewound = judgeAt
	judgeAt = nil
	local s = states[player]
	local character, humanoid, root = body(player)
	-- (a thrower need not be a body: a Slingpell is a post and an arm)
	local from = (attacker:FindFirstChild("HumanoidRootPart") or attacker.PrimaryPart) :: BasePart?
	if not s or not character or not humanoid or not root or not from or character:GetAttribute("Downed") then
		return nil
	end
	if player:GetAttribute("DevGod") or player:GetAttribute("DevAway") or (character:GetAttribute("SpawnGrace") or 0) > workspace:GetServerTimeNow() then
		return nil -- (the dev panel's "cannot be hurt", a dev's Wall tour or ghost; a fresh body's grace)
	end
	local by = playerOf(attacker)
	if by and by ~= player and Combat.markPvp then
		Combat.markPvp(player, by) -- (both sides, so neither may meditate or plant for a while. Not on a blow grace stopped)
	end
	character:SetAttribute("BlowAt", workspace:GetServerTimeNow()) -- (permadeath: leaving soon after is a death, DemoServer)
	-- the thorn standing guard: a Thornguard wall between, a Heraldic Ward or a Rootward round you
	local walled, share = ThornServer.guard(character, attacker)
	if walled then
		fireAll("ThornHit", character, "thornguard", attacker)
		return "blocked"
	end
	if share < 1 then
		blow = table.clone(blow)
		blow.damage *= share
	end
	-- no one blow, a foe's or a player's, takes more than blowCap of a body
	if blow.damage > humanoid.MaxHealth * PLAYER.blowCap then
		blow = table.clone(blow)
		blow.damage = humanoid.MaxHealth * PLAYER.blowCap
	end
	-- a thrown stone stops in Maren's hedge
	if blow.missile and Echoes.walled(from.Position, root.Position) then
		return "blocked"
	end
	local now = clock()
	-- (SA5, defender first: a blade blow the server found on a rewound root is judged at that rewound time, so a roll or
	-- a guard that came in after it, up to now, still answers it; the old path judges at now)
	local judge = if rewound then math.min(now, rewound) else now
	local rolled = not s.dodgeAt or now - s.dodgeT < LATENCY + 0.1 or (root.Position - s.dodgeAt).Magnitude > 2
	if judge - s.dodgeT < PLAYER.iframes + Lineage.mod(player, "iframes") + LATENCY and rolled then
		fire(player, "Dodged", attacker)
		Weave.dodged(player, s, attacker) -- (a Glintstep's: strong)
		return "dodged"
	end
	if Echoes.imageParry(s, character, root, from, blow) then
		return "parried"
	end
	-- no blade in hand, no guard; a snapped guard, none till it's back
	local weapon = weaponOf(character)
	local guarded = weapon ~= nil and now >= s.brokenT - TIMING.early and not blow.unblockable and Combat.inFront(root, from.Position, 200)
	local inWindow = weapon ~= nil and judge - s.blockT <= weapon.block.parryWindow * SwordRules.window(s, root) + LATENCY -- (x2 in your Cinder Court)
	if guarded and (s.blocking or inWindow) then
		if inWindow then
			if weapon.parryHeal then
				humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + weapon.parryHeal)
			end
			fireAll("Parry", character, attacker)
			s.parriedT = now -- (a counter may answer it: Sword and Rondel)
			Sword.beat(s, true) -- (Ember Breath's beat, Low Guard's lean; parriedT is no use: a counter swing clears it)
			Sword.landed(player, attacker, "guard") -- (the Ledger's guard link)
			s.parryFree = now -- (a blade turned earns the next raise its window at once: a flurry can be met blow for blow)
			strain(player, s, character, -PLAYER.parryEase)
			Echoes.met(player, s, attacker, true)
			Grafts.parried(player, s, attacker)
			-- (Star 8: a perfect parry throws back a star-glint cut; unblockable, so it can't be parried back in turn)
			local glint = SwordRules.glint(player, playerOf(attacker) ~= nil)
			if glint then
				task.defer(function()
					local by = playerOf(attacker)
					if by then
						Combat.strikePlayer(by, character, { damage = glint, unblockable = true, label = "pvp", source = "sword" })
					elseif CollectionService:HasTag(attacker, "DemoEnemy") and Combat.enemies then
						Combat.enemies.damage(attacker, glint, 0, player, {})
					end
				end)
			end
			if Combat.onParried then
				Combat.onParried(player, attacker)
			end
			return "parried"
		end
		local taken = blow.damage * (1 - weapon.block.reduce) * Lineage.mod(player, "guardWound")
		-- the guard takes the strain of what the blow would have done (a guard-breaker snaps it whatever's left)
		-- (a blow's own posture when it carries one and it's more; a player's blow never past strainCap: the
		-- anti-one-shot is PvP's, a foe's heavy still snaps a fresh guard)
		-- (Mod_guard: a stronger guard takes less of it; Mod_wardGuard inside a ward, a Glasswood's)
		local lean = SwordPath.lean(player) -- (Soldier's Guard: sturdy / 0.96, inside the live guard cap)
		local guardMod = Lineage.mod(player, "guard")
		guardMod = if lean and lean.guard then math.max(guardMod, math.min(guardMod / lean.guard, Rolls.KEY_CAPS.guard[2])) else guardMod
		local sturdy = guardMod * (if (character:GetAttribute("WardedUntil") or 0) > workspace:GetServerTimeNow() then Lineage.mod(player, "wardGuard") else 1)
			* (if now - (s.movedT or -math.huge) >= STILL then Lineage.mod(player, "stillGuard") else 1) -- (Rootbound Will)
		-- (strain: the striker's rolled posture keys; a blow's damage sets the strain on a guard, so they must reach it here)
		local strained = math.max(blow.damage * PLAYER.guardStrain * (blow.strain or 1), blow.posture or 0) / sturdy
		local pvpCap = math.min(PLAYER.maxPosture * PLAYER.strainCap, blow.strainMax or math.huge)
		strain(player, s, character, if blow.guardBreak then PLAYER.maxPosture elseif blow.label == "pvp" then math.min(strained, pvpCap) else strained)
		fireAll("Blocked", character, attacker, taken, blow.guardBreak == true)
		Echoes.met(player, s, attacker, false)
		tally(playerOf(attacker), blow.source or "thorn", taken + math.min(strained, pvpCap))
		-- the chip can be the last of them too: down, like any other blow
		if humanoid.Health - taken <= 0 and Combat.downed then
			return down(player, s, character, attacker)
		end
		humanoid:TakeDamage(taken)
		return "blocked"
	end
	tally(playerOf(attacker), blow.source or "thorn", blow.damage)
	return wound(player, s, character, humanoid, attacker, blow.damage)
end

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

return Combat