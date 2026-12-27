--!nonstrict
-- SwordPath (server; pc_p3_spec 5): Ember Breath, Flare Edge's crescent, the barb mark and line, and the Form Ledger
-- (matching, SetLedger). Combat calls in where a swing begins and lands, at a parry and a roll; its helpers come in
-- through init (the Echoes' kit), as Grafts' do. Numbers and the move: ReplicatedStorage.Demo.SwordPath.
-- Earned techniques stay awake in a Wall; the barbs (graft riders) do not.
-- Container: ServerScriptService.Demo

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo.DemoConfig)
local clock = DemoConfig.clock -- (SA 2.1: time() on SA, os.clock on the old path)
local Lineage = require(Demo:WaitForChild("Lineage"))
local Rolls = require(Demo:WaitForChild("Rolls"))
local Shared = require(Demo:WaitForChild("SwordPath"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Progress = require(script.Parent:WaitForChild("Progress"))

local N = Shared.N
local LATENCY = 0.12 -- (Combat's)
local FLAT = Vector3.new(1, 0, 1)
local BRAZIER = 14 -- studs from a Meditate brazier (RollServer's)

local Sword = {}
local K = nil -- (Combat's helpers, the Echoes' kit)

function Sword.init(kit)
	K = kit
end

-- any graft at work on this player (never inside a Wall: Rolls.graftOn), on a host open to its path (Rolls.hostOpen)
local function grafted(player: Player): boolean
	for _, h in Rolls.GRAFT_HOSTS do
		if Rolls.hostOpen(h, player:GetAttribute("Path"), player:GetAttribute("Star")) and Rolls.graftOn(player, h.key) then
			return true
		end
	end
	return false
end

----- Ember Breath (5.2) -----
-- the beat begins: a parry turned (it also starts Low Guard's lean), or a roll the referee took
function Sword.beat(s, parry: boolean)
	local now = clock()
	s.breathFrom = now
	if parry then
		s.leanParry = now
	end
end

-- B: on the beat the guard eases and the next light comes sooner, then a rest; off it a short rest, nothing lost
Sword.wallBreath = nil :: ((Player) -> boolean)? -- (Walls.breath: inside Wall III the bellows judge it instead)
function Sword.breath(player: Player, s, character: Model)
	if Sword.wallBreath and Sword.wallBreath(player) then
		return
	end
	local now = clock()
	if Shared.realm(player) < 2 or now < (s.breathRest or 0) or character:GetAttribute("Sheathed") or now < s.brokenT or now < s.staggerT then
		return
	end
	local dt = now - (s.breathFrom or -math.huge)
	-- (a parry's beat arrives a full ping late, so the top is loose; the reward is small for that)
	if dt >= N.breath.from and dt <= N.breath.to + 2 * LATENCY then
		K.strain(player, s, character, -(if Lineage.inPvp(player) then N.breath.pvpEase else N.breath.ease))
		s.breathT, s.breathFrom, s.breathRest = now, nil, now + N.breath.rest
		K.fire(player, "Breath", true)
	else
		s.breathRest = now + N.breath.miss
		K.fire(player, "Breath", false)
	end
end

-- how much sooner this light comes: an on-beat Breath's, once, inside 1.5 s of it
function Sword.sooner(player: Player, s, def): number
	local t = s.breathT
	s.breathT = nil
	return if t and clock() - t <= N.breath.within then Shared.sooner(def, Lineage.inPvp(player)) else 0
end

-- s since the parry this light is the first after (Low Guard), once
function Sword.sinceParry(s): number?
	local t = s.leanParry
	s.leanParry = nil
	return if t then clock() - t else nil
end

----- The barbs (5.3, 5.5) -----
local marks: { [Player]: { [Model]: number } } = {}
local lines: { [Player]: any } = {}

-- a heavy met on a guard (III, a graft on, not in a Wall): that body carries the barb mark 6 s, seen by both
function Sword.guarded(player: Player, model: Model, swing)
	if swing.host ~= "heavy" or Shared.realm(player) < 3 or player:GetAttribute("InTrial") or not grafted(player) then
		return
	end
	local m = marks[player] or setmetatable({}, { __mode = "k" }) :: any
	marks[player] = m
	m[model] = clock() + N.barb.mark
	K.fireAll("BarbMark", model, N.barb.mark)
end

-- the graft's red flash comes this long before its blow while a body you marked stands within 12 studs (it warns
-- them), else nil (Grafts' own lead). No damage
function Sword.lead(player: Player, character: Model): number?
	local root = character:FindFirstChild("HumanoidRootPart")
	for model, untilT in marks[player] or {} do
		local er = model:FindFirstChild("HumanoidRootPart")
		if untilT > clock() and root and er and (er.Position - root.Position).Magnitude <= N.barb.near then
			return N.barb.tell
		end
	end
	return nil
end

-- IV with a graft on, outside the Inner Hall: the crescent leaves a line of barbs, 6 by 1.5, for 2 s. It glows 0.4 s
-- before it can bite; one bite per body, no posture or flinch (a player's goes the bleed way: never a down). One a player
-- shortcut: 3 damage a bite is not summed into the 8% graft budget per swing; sum it if barbs decide fights
local function barbLine(player: Player, character: Model, a: Vector3, dir: Vector3)
	local line = { bit = setmetatable({}, { __mode = "k" }) }
	lines[player] = line
	local b = a + dir * N.barb.long
	K.fireAll("BarbLine", character, a, b, N.barb.arm, N.barb.life)
	local t0 = clock()
	task.wait(N.barb.arm)
	while lines[player] == line and clock() - t0 < N.barb.life do
		for _, model in K.foesAround((a + b) / 2, N.barb.long / 2 + 1, player) do
			local er = model:FindFirstChild("HumanoidRootPart")
			local off = er and (er.Position - a) * FLAT
			local along = off and off:Dot(dir)
			if er and not line.bit[model] and along >= -0.5 and along <= N.barb.long + 0.5 and math.abs(er.Position.Y - a.Y) < 6
				and (off - dir * along).Magnitude <= N.barb.wide / 2 + (model:GetAttribute("Radius") or 1.5) * 0.5 then
				line.bit[model] = true
				K.enemies.damage(model, if Players:GetPlayerFromCharacter(model) then N.barb.pvpBite else N.barb.bite, 0, player, { bleed = true, sting = true })
			end
		end
		task.wait(0.1)
	end
	if lines[player] == line then
		lines[player] = nil
	end
end

----- Flare Edge's crescent (5.5) -----
-- a heavy just released (Combat.onSwing), at IV: held to half its charge, or a charge-less one held 0.5 s past its
-- windup (heldFor: s since its press), throws a crescent when the blade's own late window ends. Origin and way are fixed
-- now, as the tell (Fx "Flare") starts; it runs from the reach to 6 past it at 46 studs a second, 40 degrees wide
function Sword.swung(player: Player, s, character: Model, weapon, swing, heldFor: number)
	local def = swing.def
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if swing.host ~= "heavy" or Shared.realm(player) < 4 or not root then
		return
	end
	if not (if def.charged then swing.charge >= N.flare.held else heldFor >= def.windup + N.flare.hold - LATENCY) then
		return
	end
	local from = root.Position
	local dir = (root.CFrame.LookVector * FLAT).Unit
	if DemoConfig.SA then
		dir = K.aimLook(player, dir, N.flare.arc) -- (SA6: the camera's flat look at release, within the arc of the facing)
	end
	local wait = swing.late + LATENCY * 2 -- (the blade's own blow lands first)
	local barbed = grafted(player) and not player:GetAttribute("InTrial")
	K.fireAll("Flare", character, from, dir, def.reach, wait, barbed)
	local scale = if def.charged then 1 + (def.charged - 1) * swing.charge else 1
	task.delay(wait, function()
		local _, hum = K.body(player)
		local now = clock()
		if K.states[player] ~= s or not hum or character:GetAttribute("Downed") or now < s.brokenT or now < s.staggerT or (s.hurtAt or 0) > swing.t0 then
			return -- (downed, broken, staggered or hurt since it began: no wave)
		end
		local spread = math.tan(math.rad(N.flare.arc / 2))
		for _, model in K.foesAround(from, def.reach + N.flare.past, player) do
			local er = model:FindFirstChild("HumanoidRootPart")
			local off = er and (er.Position - from)
			local along = off and (off * FLAT):Dot(dir)
			local radius = model:GetAttribute("Radius") or 1.5
			if not er or swing.hits[model] or math.abs(off.Y) > N.flare.height or along + radius < def.reach or along - radius > def.reach + N.flare.past
				or ((off * FLAT) - dir * along).Magnitude > math.max(along, 0) * spread + radius or not K.clear(from, model) then
				continue
			end
			swing.hits[model] = true -- (nothing is struck twice: not by the blade, not by the wave)
			local pvp = Players:GetPlayerFromCharacter(model) ~= nil
			local share = if pvp then N.flare.pvpShare else N.flare.share
			local flat = if pvp then N.flare.pvpFlat else N.flare.flat
			-- shortcut: the share is of the heavy's own numbers and weapon scale, not the thrower's rolled mods; add them if it matters
			local damage = if def.charged then def.damage * scale * (weapon.damageScale or 1) * share else flat[1]
			local posture = if def.charged then def.posture * scale * (weapon.postureScale or 1) * share else flat[2]
			task.delay(math.max(0, along - def.reach) / N.flare.speed, function()
				if K.enemyRoot(model) then
					K.enemies.damage(model, damage, posture, player, { wave = true })
				end
			end)
		end
		if barbed then
			barbLine(player, character, from + dir * def.reach, dir)
		end
	end)
end

----- The Form Ledger (5.6) -----
local chains: { [Player]: { [Model]: any } } = {} -- each foe's own chain: { i = links done, t = the last one, t0 = the first }
local landedOn: { [Player]: { [Model]: number } } = {}

-- true when it counted
local function complete(player: Player, model: Model): boolean
	local seen = landedOn[player] or setmetatable({}, { __mode = "k" }) :: any
	landedOn[player] = seen
	if clock() - (seen[model] or -math.huge) < N.ledger.again then
		return false
	end
	seen[model] = clock()
	Progress.sword(player, "chains", model, K.enemies.of(model)) -- (+1 chains on a foe that fights back; no damage, no buff)
	K.fire(player, "Ledger")
	return true
end

-- a link landed on a body (a swing's, verdict hit or guarded on a foe, hit or blocked on a player; or "guard", a parry).
-- One foe, in order, inside 8 s; other cuts between do not break it, nor do blows on another foe (each has its own chain);
-- a repeat of the current link restarts its timing. A chain that counts ends them all: one swing never fills two
function Sword.landed(player: Player, model: Model, link: string?)
	local prog = link and Shared.realm(player) >= 3 and Profile.prog(player)
	local ledger = prog and prog.ledger
	if not ledger then
		return
	end
	local now = clock()
	local mine = chains[player] or setmetatable({}, { __mode = "k" }) :: any
	chains[player] = mine
	local c = mine[model]
	if c and now - c.t0 <= N.ledger.within then
		local cur = Shared.parse(ledger[c.i])
		local want, timing = Shared.parse(ledger[c.i + 1])
		if link == want and Shared.timing(now - c.t) == timing then
			c.i, c.t = c.i + 1, now
			if c.i == 3 then
				mine[model] = nil
				if complete(player, model) then
					chains[player] = nil
				end
			end
			return
		elseif link == cur then
			c.t = now
			return
		elseif link == "cut" then
			return
		end
	end
	mine[model] = if link == Shared.parse(ledger[1]) then { i = 1, t = now, t0 = now } else nil
end

local function atBrazier(root: BasePart): boolean
	for _, prompt in CollectionService:GetTagged("Meditate") do
		local p = prompt.Parent
		local at = if p and p:IsA("BasePart") then p.Position elseif p and p:IsA("Attachment") then p.WorldPosition else nil
		if at and (at - root.Position).Magnitude <= BRAZIER then
			return true
		end
	end
	return false
end

-- Request SetLedger {links}: { ok = true } or { ok = false, why }. Sword at III up, three known links, legal; in the hall or
-- at a brazier, not in a Wall, a fight or down
local setAt: { [Player]: number } = {}
function Sword.setLedger(player: Player, payload: any): any
	local prog = Profile.prog(player)
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if clock() - (setAt[player] or -math.huge) < 0.5 then
		return { ok = false, why = "Too fast." }
	end
	setAt[player] = clock()
	if not prog or prog.path ~= "sword" or prog.realm < 3 then
		return { ok = false, why = "The Form Ledger opens at Eye III of the sword." }
	end
	local n = 0
	for _ in if typeof(payload) == "table" then payload else {} do
		n += 1
	end
	local ok, why = Shared.legal(payload)
	if n ~= 3 or not ok then
		return { ok = false, why = why or "A chain has three links." }
	end
	if player:GetAttribute("InTrial") then
		return { ok = false, why = "Not inside a Wall." }
	elseif not body or not hum or not root or hum.Health <= 0 or body:GetAttribute("Downed") then
		return { ok = false, why = "Not while you are down." }
	elseif workspace:GetServerTimeNow() - (body:GetAttribute("BlowAt") or -math.huge) < DemoConfig.PLAYER.combatLog or Progress.fighting(player) or Lineage.inPvp(player) then
		return { ok = false, why = "Not in a fight." }
	elseif not player:GetAttribute("InHall") and not atBrazier(root) then
		return { ok = false, why = "Write it at a brazier or in the hall." }
	end
	prog.ledger = { payload[1], payload[2], payload[3] }
	Profile.save(player)
	player:SetAttribute("Ledger", table.concat(prog.ledger, " "))
	chains[player] = nil
	return { ok = true }
end

Players.PlayerRemoving:Connect(function(player)
	marks[player], lines[player], chains[player], landedOn[player], setAt[player] = nil, nil, nil, nil, nil
end)

return Sword
