--!nonstrict
-- Echoes (R4, race_lineage_plan 5)
-- The ancestor Echo a player wears (data.line.echo), an active on the Art 2 key. The words and numbers are
-- ReplicatedStorage.Demo.Rolls.ECHOES. Combat hands every "Echo" press here with its helpers, and calls the hooks below
-- where a blow, a guard, a roll or a riposte is judged. Which Echo and how many Eyes are read from the save, never from
-- an attribute. Stir works at once, Wake at Eye III, Speak at Eye VI.
-- A twin Echo runs its sword clause until the Path Choice and on the sword path; on the magic path its magic clause
-- would run, and it sleeps until P5 (so does Vey's spell part).
-- Everyone is told (Fx "Echo": character, key, what, ...) so every screen draws the tell (DemoClient.EchoFx).
-- shortcut: "allies" are players on your Team, as ThornServer's; nobody has a Team yet, so it is only you until squads of players land

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo.DemoConfig)
local clock = DemoConfig.clock -- (SA 2.1: time() on SA, os.clock on the old path)
local Rolls = require(Demo:WaitForChild("Rolls"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Line = require(script.Parent:WaitForChild("Line"))

local Lineage = DemoConfig.LINE
local PLAYER = DemoConfig.PLAYER
local LATENCY = 0.12
local FLAT = Vector3.new(1, 0, 1)
local ROW = Rolls.BY.echo

local Echoes = {}
local K = nil -- (Combat's helpers, set by Echoes.init)
local bells = {} :: { [Player]: any } -- { model, at, hits, untilT, rung, tollT }
local decoys = {} :: { any } -- { owner, at, untilT, id }
local walls = {} :: { BasePart }
local hedges = {} :: { [any]: boolean } -- { owner, untilT, parts, burnt }
local decoyId = 0

function Echoes.init(kit)
	K = kit
end

local function stamp(seconds: number): number
	return workspace:GetServerTimeNow() + seconds
end

-- does this step of the Echo answer yet (the Eyes in the save)
local function has(player: Player, step: string): boolean
	local data = Profile.get(player)
	return data ~= nil and #data.prog.eyes >= Rolls.ECHO_EYES[step]
end

-- the Echo at work on this player, if it is `key`: nil once its time or its uses are spent, and inside a Wall
local function running(player: Player, key: string)
	local s = K.states[player]
	local e = s and s.echo
	local asleep = ROW[key].twin and Line.path(player) == "magic" -- (the sword clause is not this path's; the Guise's test path counts)
	return if e and e.key == key and clock() < e.untilT and e.left > 0 and not asleep and not player:GetAttribute("InTrial") then e else nil
end

-- one use spent; the last ends it
local function use(player: Player, e)
	e.left -= 1
	if e.left <= 0 then
		player:SetAttribute("EchoUntil", 0)
	end
end

-- a number of the Echo against this body (a player's: the PvP one)
local function num(key: string, k: string, foe: Model?): number
	local row = ROW[key]
	return if foe and Players:GetPlayerFromCharacter(foe) and row.p and row.p[k] then row.p[k] else row.n[k]
end

local function ally(a: Player, b: Player): boolean
	return a == b or (a.Team ~= nil and a.Team == b.Team)
end

local function alongFlat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

----- What an Echo does to a foe (K.hostile first: no player in a Wall, a roll, the hall or their grace) -----
-- a body carries one slow at a time (k: what is left of its pace, 0 a root). The deeper of two holds while it lasts, and what
-- the other has left past it follows. Returns k and seconds to set now, then k and seconds to set after (nil: nothing)
local function deeper(k: number, seconds: number, has: number, left: number): (number, number, number?, number?)
	if left <= 0 then
		return k, seconds
	elseif k == has then
		return k, math.max(seconds, left)
	elseif k < has then
		return k, seconds, if left > seconds then has else nil, if left > seconds then left - seconds else nil
	end
	return has, left, if seconds > left then k else nil, if seconds > left then seconds - left else nil
end

local function slow(foe: Model, k: number, seconds: number)
	local left = (foe:GetAttribute("EchoSlowUntil") or 0) - workspace:GetServerTimeNow()
	local nk, ns, thenK, thenS = deeper(k, seconds, foe:GetAttribute("EchoSlow") or 1, left)
	foe:SetAttribute("EchoSlow", nk)
	foe:SetAttribute("EchoSlowUntil", stamp(ns))
	if thenK and thenS then
		task.delay(ns, slow, foe, thenK, thenS)
	end
	local h = foe:FindFirstChildOfClass("Humanoid")
	-- (a foe keeps a slow where its pace is set, AI.moveTo and the Champion's circling: Lineage.slow. A root stops it at once)
	if h and k == 0 and h.WalkSpeed > 0 and not Players:GetPlayerFromCharacter(foe) then
		local pace = h.WalkSpeed
		h.WalkSpeed = 0
		local function free()
			if h.WalkSpeed ~= 0 or not foe.Parent then
				return
			elseif Lineage.slow(foe) == 0 then
				task.delay(0.05, free) -- (another root, or a longer one, still holds it)
				return
			end
			h.WalkSpeed = pace
		end
		task.delay(seconds, free)
	end
end

-- 11.6b: after a rolled root, roll stop, hook or Snag a player can't be rooted or roll-stopped by one for CONTROL_GUARD s
local function held(foe: Model, seconds: number): boolean
	local p = Players:GetPlayerFromCharacter(foe)
	local s = p and K.states[p]
	if s then
		if clock() < (s.controlT or 0) then
			return false
		end
		s.controlT = clock() + seconds + Rolls.CONTROL_GUARD
		s.rollStop = clock() + seconds
		s.rollStopAt = clock()
	end
	foe:SetAttribute("EchoStopUntil", stamp(seconds))
	return true
end
Echoes.slow, Echoes.held = slow, held -- (the Grafts' too, as chip, guarded and pull)
local function guarded(foe: Model)
	local p = Players:GetPlayerFromCharacter(foe)
	local s = p and K.states[p]
	if s then
		s.controlT = math.max(s.controlT or 0, clock() + Rolls.CONTROL_GUARD)
	end
end

-- a chip of posture: never the one that snaps a player's guard
local function chip(player: Player, foe: Model, amount: number)
	local victim = Players:GetPlayerFromCharacter(foe)
	if victim then
		local s = K.states[victim]
		local room = PLAYER.maxPosture - 1 - s.posture
		if room > 0 then
			K.strain(victim, s, foe, math.min(amount, room))
			K.tally(player, "thorn", math.min(amount, room))
		end
	else
		K.enemies.damage(foe, 0, amount, player, { echo = true })
	end
end

-- a short hook toward this body, never into it. True if it moved them
local function pull(root: BasePart, foe: Model, studs: number): boolean
	local er = K.enemyRoot(foe)
	local off = (root.Position - er.Position) * FLAT
	studs = math.min(studs, off.Magnitude - 2.5)
	if studs <= 0.1 then
		return false
	end
	local victim = Players:GetPlayerFromCharacter(foe)
	if victim and DemoConfig.SA then
		-- (SA-J: the server owns the body; its step drives the hook on the FightMove, as EchoFx's push would)
		require(Demo.FightSim).drive(er, off.Unit, 0.12, function()
			return studs / 0.12
		end)
	elseif victim then
		K.fire(victim, "Echo", foe, "maud", "pulled", off.Unit, studs) -- (a player's body is their client's to move)
	elseif not er.Anchored then
		foe:PivotTo(foe:GetPivot() + off.Unit * studs)
	end
	guarded(foe)
	return true
end
Echoes.guarded, Echoes.chip, Echoes.pull = guarded, chip, pull

-- a roll begun inside a root or a roll stop is refused (with a grace for the press already on its way)
function Echoes.stopped(s): boolean
	local now = clock()
	return now < (s.rollStop or 0) and now > (s.rollStopAt or 0) + LATENCY
end

-- the nearest of these bodies a hold may take ({ foe, d }), or nil. K.hostile opens the PvP fight on the body it says yes to
-- (the mark, BlowAt), so it is asked nearest first and no further: a player it passes over is not in a fight
local function nearest(player: Player, found: { any }): (Model?, number?)
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	for _, f in found do
		if K.hostile(player, f.foe) then
			return f.foe, f.d
		end
	end
	return nil, nil
end
Echoes.nearest = nearest -- (Splinter's too)

----- The casts -----
local CAST = {}

function CAST.wren(player, character, root)
	local n = ROW.wren.n
	local back = root.CFrame * CFrame.new(0, 0, 3)
	local at = {}
	for k = -1, 1 do
		at[k + 2] = K.groundAt((back * CFrame.new(k * 2.2, 0, math.abs(k) * 0.8)).Position)
	end
	K.fireAll("Echo", character, "wren", "drop", at, n.lasts)
	local chipped = {}
	local untilT = clock() + n.lasts
	task.spawn(function()
		while clock() < untilT and player.Parent and not player:GetAttribute("InTrial") do
			for _, p in at do
				for _, foe in K.foesAround(p, 0.6, player) do
					local er = K.enemyRoot(foe)
					-- (feet on them: a jump clears them)
					if er and er.Position.Y - p.Y < 4.2 and K.hostile(player, foe) then
						slow(foe, n.slow, n.slowFor)
						if not chipped[foe] and has(player, "wake") then
							chipped[foe] = true
							chip(player, foe, n.chip)
						end
					end
				end
			end
			task.wait(0.15)
		end
	end)
end

function CAST.tobin(player, character, _root, e)
	local n = ROW.tobin.n
	task.spawn(function()
		while running(player, "tobin") == e do
			local _, _, r = K.body(player)
			if not r then
				return
			end
			local from = e.at or r.Position + Vector3.new(0, 2, 0)
			for _, p in Players:GetPlayers() do
				local body, _, pr = K.body(p)
				local hidden = body and (body:GetAttribute("Sneaking") or (body:GetAttribute("MantleUntil") or 0) > workspace:GetServerTimeNow())
				if hidden and pr and not ally(p, player) and (pr.Position - from).Magnitude <= n.reach and K.clear(from, body) then
					for _, seer in Players:GetPlayers() do
						if seer == player or (ally(seer, player) and has(player, "wake")) then
							K.fire(seer, "Echo", character, "tobin", "show", body)
						end
					end
				end
			end
			task.wait(0.3)
		end
	end)
end

function CAST.edda(player, _character, _root, e)
	e.left = if has(player, "speak") then 2 else 1
end
CAST.widow = CAST.edda
CAST.corvin = CAST.edda

function CAST.garrick(player, character, root)
	local n = ROW.garrick.n
	local s, t0 = K.states[player], clock()
	task.delay(n.lasts, function()
		local body, _, from = K.body(player)
		if body ~= character or not from or K.states[player] ~= s or (s.hurtAt or 0) > t0 or clock() < s.staggerT or player:GetAttribute("InTrial") then
			return -- (a blow in the wind-up stops the stomp)
		end
		local cone = has(player, "wake")
		local look = (from.CFrame.LookVector * FLAT).Unit
		local found = {}
		for _, foe in K.foesAround(from.Position, n.reach, player) do
			local er = K.enemyRoot(foe)
			local off = (er.Position - from.Position) * FLAT
			local ahead = off:Dot(look)
			local inside = if cone then K.inFront(from, er.Position, n.arc) else ahead > 0 and (off - look * ahead).Magnitude <= n.width / 2 + (foe:GetAttribute("Radius") or 1.5) * 0.5
			-- (feet on the ground: a jump clears it)
			if inside and er.Position.Y - K.groundAt(er.Position).Y < 4.2 and K.clear(from.Position, foe) then
				table.insert(found, { foe = foe, d = off.Magnitude })
			end
		end
		local best = nearest(player, found)
		K.fireAll("Echo", character, "garrick", "stomp", from.Position, look, cone, best)
		if not best then
			return
		end
		local secs = num("garrick", "root", best)
		if not K.heavyFoe(best) and held(best, secs) then
			slow(best, 0, secs)
		end
		if has(player, "speak") then
			chip(player, best, n.chip)
		end
	end)
end

local function part(model: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): BasePart
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.Parent = model
	return p
end

function CAST.ione(player, character, root, e)
	local n = ROW.ione.n
	local at = K.groundAt((root.CFrame * CFrame.new(1.5, 0, -2)).Position)
	local model = Instance.new("Model")
	model.Name = "EchoBell"
	local wood, bronze = Color3.fromRGB(58, 40, 30), Color3.fromRGB(176, 128, 60)
	part(model, Vector3.new(0.3, 4.4, 0.3), CFrame.new(at + Vector3.new(0, 2.2, 0)), wood, Enum.Material.Wood)
	part(model, Vector3.new(1.6, 0.25, 0.25), CFrame.new(at + Vector3.new(0.6, 4.2, 0)), wood, Enum.Material.Wood)
	model.PrimaryPart = part(model, Vector3.new(1, 1.1, 1), CFrame.new(at + Vector3.new(1.1, 3.4, 0)), bronze, Enum.Material.Metal)
	part(model, Vector3.new(1.3, 0.25, 1.3), CFrame.new(at + Vector3.new(1.1, 2.8, 0)), bronze, Enum.Material.Metal)
	model.Parent = workspace
	Debris:AddItem(model, n.lasts)
	bells[player] = { model = model, at = at, hits = 0, untilT = e.untilT, tollT = 0 }
end

-- one wall part per segment, in front; at Wake three that bend round you. Collidable, so no thorn, throw or blade
-- passes it (K.clear, ThornServer's lines)
function CAST.maren(player, character, root)
	local n = ROW.maren.n
	local bent = has(player, "wake")
	local base = CFrame.lookAlong(root.Position, (root.CFrame.LookVector * FLAT).Unit)
	local spots = {}
	for _, deg in if bent then { -42, 0, 42 } else { 0 } do
		local cf = base * CFrame.Angles(0, math.rad(deg), 0) * CFrame.new(0, 0, -4.5)
		table.insert(spots, cf.Rotation + K.groundAt(cf.Position))
	end
	local width = if bent then n.width / 2 else n.width
	local lasts = if Lineage.inPvp(player) then ROW.maren.p.lasts else n.lasts
	K.fireAll("Echo", character, "maren", "grow", spots, width, n.rise)
	task.delay(n.rise, function()
		if not player.Parent or player:GetAttribute("InTrial") then
			return
		end
		local hedge = { owner = player, untilT = clock() + lasts, parts = {} }
		for _, cf in spots do
			local p = part(workspace, Vector3.new(width, 7, 1.1), cf * CFrame.new(0, 3.5, 0), Color3.fromRGB(48, 62, 34), Enum.Material.LeafyGrass)
			p.Name = "EchoWall"
			p.CanCollide, p.CanQuery = true, true
			table.insert(hedge.parts, p)
			table.insert(walls, p)
		end
		hedges[hedge] = true
		while clock() < hedge.untilT do
			task.wait(0.05)
		end
		hedges[hedge] = nil
		for _, p in hedge.parts do
			table.remove(walls, table.find(walls, p))
			p:Destroy()
		end
		local bursts = has(player, "speak") and not hedge.burnt and not player:GetAttribute("InTrial")
		K.fireAll("Echo", character, "maren", if bursts then "burst" elseif hedge.burnt then "burnt" else "wither", spots)
		if bursts then
			local struck = {}
			for _, cf in spots do
				for _, foe in K.foesAround(cf.Position, n.burst, player) do
					if not struck[foe] and K.hostile(player, foe) then
						struck[foe] = true
						chip(player, foe, n.chip)
					end
				end
			end
		end
	end)
end

-- the trigger whiffs when no light follows in the window (the after-image that strikes no one whiffs too: below)
local function whiff(player: Player)
	K.ember(player, -ROW.lark.whiff)
end
function CAST.lark(player, _character, _root, e)
	task.delay(e.untilT - clock() + LATENCY, function()
		local s = K.states[player]
		if not e.swung and s and s.echo == e then
			whiff(player)
		end
	end)
end

----- The press (Combat's "Echo" action) -----
-- Widow's cancel: the heavy in hand is let go of, unswung
local function cancel(player: Player, s, character: Model)
	local e = running(player, "widow")
	if e and s.chargeT then
		s.chargeT = nil
		use(player, e)
		if has(player, "wake") then
			K.fireAll("Echo", character, "widow", "glint")
		end
	end
end

function Echoes.press(player: Player, s, character: Model, root: BasePart, what: any, aim: any)
	if what == "cancel" then
		cancel(player, s, character)
		return
	end
	local data = Profile.get(player)
	local row = data and ROW[data.line.echo]
	if not row then
		return
	end
	local now = clock()
	if player:GetAttribute("InTrial") then
		if now - (s.echoNote or 0) > 2 then
			s.echoNote = now
			K.fire(player, "Echo", character, row.key, "note", "Your ancestor is silent inside a Wall.")
		end
		return
	end
	-- out of no stun, roll (but Wren's Speak) or swing still in its blow
	local swing = s.swings[s.lastSwing]
	if now < s.staggerT or now < s.brokenT or now < s.hurtT - LATENCY or (swing and now - swing.t0 < swing.gap - LATENCY)
		or (now - s.dodgeT < PLAYER.dodgeTime * 0.82 - LATENCY and not (row.key == "wren" and has(player, "speak"))) then
		return
	end
	-- the second press, at Speak: throw the lantern; ring the bell
	if has(player, "speak") then
		local up = row.key == "tobin" and running(player, "tobin")
		if up and not up.at and typeof(aim) == "Vector3" and aim == aim then
			local off = aim - root.Position
			off = if off.Magnitude > up.throw then off.Unit * up.throw else off
			local params = RaycastParams.new()
			params.RespectCanCollide = true
			params.FilterDescendantsInstances = K.bodies()
			local wall = workspace:Raycast(root.Position, off, params)
			local to = if wall then wall.Position - off.Unit * 0.5 else root.Position + off
			up.at = K.groundAt(to) + Vector3.new(0, 2, 0)
			K.fireAll("Echo", character, "tobin", "throw", up.at, up.untilT - now)
			return
		end
		local bell = row.key == "ione" and running(player, "ione") and bells[player]
		if bell and not bell.rung then
			for _, p in Players:GetPlayers() do
				local body = p.Character
				if body and p ~= player and ally(p, player) and body:GetAttribute("Downed") and alongFlat(body:GetPivot().Position, bell.at) <= ROW.ione.n.reach then
					bell.rung = true
					K.downed.pause(body, ROW.ione.n.pause)
					K.fireAll("Echo", character, "ione", "toll", bell.model)
					K.fire(p, "Echo", character, "ione", "bleed", body)
					break
				end
			end
			return
		end
	end
	if now < (s.cooldowns.echo or 0) - LATENCY then
		return
	end
	if row.key == "vey" and not has(player, "wake") then
		K.fire(player, "Echo", character, "vey", "note", "Vey's Mirror is Sleeping. It wakes at Eye III, or with your first spell.")
		return
	end
	local lasts = if row.key == "vey" and has(player, "speak") then row.n.spoken else row.n.lasts
	if row.key == "lark" then
		lasts = (s.echoParry or -math.huge) + lasts - now -- (what is left of the parry's window)
		if lasts <= 0 then
			return
		end
	end
	s.cooldowns.echo = now + row.cooldown
	character:SetAttribute("SpawnGrace", nil)
	local e = { key = row.key, untilT = now + lasts, left = 1, counts = 0, throw = row.n.throw }
	s.echo = e
	player:SetAttribute("EchoReady", stamp(row.cooldown))
	player:SetAttribute("EchoUntil", stamp(lasts))
	K.fireAll("Echo", character, row.key, "cast", lasts)
	if CAST[row.key] then
		CAST[row.key](player, character, root, e)
	end
end

----- Hooks in Combat -----
-- Hask: a blow met on the guard (or, at Wake, turned) gives Ember back; three counts at Speak ready a sooner light
function Echoes.met(player: Player, s, attacker: Model, parried: boolean)
	if parried then
		s.echoParry = clock() -- (Lark's window)
	end
	local e = running(player, "hask")
	if not e or (parried and not has(player, "wake")) then
		return
	end
	K.ember(player, num("hask", if parried then "parry" else "block", attacker))
	e.counts += 1
	K.fireAll("Echo", player.Character, "hask", "count", e.counts)
	if e.counts == ROW.hask.n.counts and has(player, "speak") then
		s.echoSooner = true
		player:SetAttribute("EchoQuick", (player:GetAttribute("EchoQuick") or 0) + 1) -- (the client: one light per step of it)
	end
end
-- how much sooner this light comes (the readied one, once)
function Echoes.sooner(player: Player, s): number
	if s.echoSooner and not player:GetAttribute("InTrial") then
		s.echoSooner = nil
		return ROW.hask.n.sooner
	end
	return 0
end

-- Edda: a roll leaves a decoy where it began
function Echoes.rolled(player: Player, character: Model, root: BasePart)
	local e = running(player, "edda")
	if e then
		use(player, e)
		decoyId += 1
		local d = { owner = player, at = root.Position, untilT = clock() + ROW.edda.n.decoy, id = decoyId }
		table.insert(decoys, d)
		task.delay(ROW.edda.n.decoy, function()
			table.remove(decoys, table.find(decoys, d))
		end)
		K.fireAll("Echo", character, "edda", "decoy", decoyId, ROW.edda.n.decoy, root.CFrame)
	end
end

-- Ione (Wake): the bell tolls when a foe swings at the back of its owner or an ally near it
function Echoes.atBack(attacker: Model, victim: Model)
	local from, r = attacker:FindFirstChild("HumanoidRootPart"), victim:FindFirstChild("HumanoidRootPart")
	local vp = Players:GetPlayerFromCharacter(victim)
	if not from or not r or not vp or K.inFront(r, from.Position, 200) then
		return
	end
	for owner, bell in bells do
		if running(owner, "ione") and not bell.broken and ally(owner, vp) and alongFlat(r.Position, bell.at) <= ROW.ione.n.reach and clock() - bell.tollT > 0.8 and has(owner, "wake") then
			bell.tollT = clock()
			K.fireAll("Echo", victim, "ione", "toll", bell.model)
		end
	end
end
-- a bell's pace on a player's returning posture
function Echoes.regen(player: Player, root: BasePart): number
	for owner, bell in bells do
		if running(owner, "ione") and not bell.broken and ally(owner, player) and alongFlat(root.Position, bell.at) <= ROW.ione.n.reach then
			return ROW.ione.n.regen
		end
	end
	return 1
end

-- a swing begun (and accepted): Lark's after-image rides a light; at its blow, bells and decoys in its arc are struck
function Echoes.swung(player: Player, s, character: Model, weapon: any, swing: any)
	local def = swing.def
	local at = if def.charged and not swing.light then def.windup * 0.15 else def.windup
	for _, p in Players:GetPlayers() do
		local body, _, r = K.body(p)
		local _, _, from = K.body(player)
		if p ~= player and body and r and from and alongFlat(r.Position, from.Position) <= def.reach + 3 and K.inFront(from, r.Position, 120) then
			Echoes.atBack(character, body)
		end
	end
	task.delay(at, function()
		local _, _, root = K.body(player)
		if not root or (s.hurtAt or 0) > swing.t0 then
			return
		end
		local function inArc(p: Vector3): boolean
			return math.abs(p.Y - root.Position.Y) < 7.5 and alongFlat(p, root.Position) <= def.reach + 1.5 and K.inFront(root, p, math.min(def.arc + 30, 300))
		end
		for owner, bell in bells do
			if running(owner, "ione") and not bell.broken and not ally(owner, player) and inArc(bell.at) then
				bell.hits += 1
				bell.broken = bell.hits >= ROW.ione.n.hits
				K.fireAll("Echo", character, "ione", if bell.broken then "broken" else "struck", bell.model)
				if bell.broken then
					bell.model:Destroy()
				end
			end
		end
		for _, d in decoys do
			if d.owner ~= player and inArc(d.at) and has(d.owner, "wake") then
				K.fireAll("Echo", character, "edda", "flinch", d.id)
			end
		end
	end)
	local e = swing.light and running(player, "lark")
	if not e or e.swung then
		return
	end
	e.swung = true
	local n = ROW.lark.n
	K.fireAll("Echo", character, "lark", "flash", at + n.after)
	if has(player, "wake") then
		s.echoImage = clock() + at + n.after
	end
	local where = nil
	task.delay(at, function()
		local _, _, root = K.body(player)
		where = root and root.CFrame
	end)
	task.delay(at + n.after, function()
		s.echoImage = nil
		local body = K.body(player)
		if body ~= character or not where or (s.hurtAt or 0) > swing.t0 or player:GetAttribute("InTrial") then
			return -- (a wound ends the after-image too)
		end
		local k = (weapon.damageScale or 1) * Lineage.vitalsOf(player).lightDamage
		local pk = weapon.postureScale or 1
		local any = false
		local image = { host = swing.host, def = def, charge = 0 }
		for _, foe in K.foesAround(where.Position, def.reach, player) do
			local er = K.enemyRoot(foe)
			local off = er and (er.Position - where.Position) * FLAT
			if off and (off.Magnitude < 1.5 or (where.LookVector * FLAT).Unit:Dot(off.Unit) >= math.cos(math.rad(def.arc / 2))) and K.clear(where.Position, foe) then
				any = true
				local share = num("lark", "share", foe)
				local word = K.enemies.damage(foe, def.damage * k * share, def.posture * pk * share, player, { echo = true })
				-- (Speak: it carries the light's graft, at its own share of the effect and the cost)
				if word == "hit" and has(player, "speak") then
					K.graft(player, character, body:FindFirstChild("HumanoidRootPart"), foe, image, def.damage * k, false, false, share)
				end
			end
		end
		K.fireAll("Echo", character, "lark", "cut", where)
		if not any then
			whiff(player)
		end
	end)
end
-- Lark (Wake): the after-image turns one blow from the front
function Echoes.imageParry(s, character: Model, root: BasePart, from: BasePart, blow: any): boolean
	if clock() < (s.echoImage or 0) and not blow.unblockable and K.inFront(root, from.Position, 200) then
		s.echoImage = nil
		K.fireAll("Echo", character, "lark", "turned")
		return true
	end
	return false
end

-- Maud: the chain's last link (at Wake, the heavy) hooks what it wounds a little toward you
function Echoes.landed(player: Player, character: Model, root: BasePart, foe: Model, weapon: any, swing: any)
	local e = running(player, "maud")
	if not e or not ((swing.light and swing.index == #weapon.lights) or (swing.host == "heavy" and has(player, "wake"))) then
		return
	end
	local er = K.enemyRoot(foe)
	if not er or K.heavyFoe(foe) or not K.hostile(player, foe) then
		return
	end
	pull(root, foe, num("maud", "hook", foe))
	K.fireAll("Echo", character, "maud", "hook", foe)
	if has(player, "speak") then
		chip(player, foe, ROW.maud.n.chip)
	end
end

-- Corvin: a riposte leaves a Snag, when its blow lands
function Echoes.riposted(player: Player, character: Model, foe: Model, delay: number)
	local e = running(player, "corvin")
	if not e then
		return
	end
	use(player, e)
	task.delay(delay, function()
		if not K.enemyRoot(foe) or not K.hostile(player, foe) then
			return
		end
		slow(foe, ROW.corvin.n.slow, num("corvin", "slowFor", foe))
		if has(player, "wake") then
			held(foe, num("corvin", "stop", foe))
		end
		guarded(foe)
		K.fireAll("Echo", character, "corvin", "snag", foe)
	end)
end

-- Vey (Wake): another player's thorn that strikes the ring goes back to them at PvP's share. It never bounces twice
-- (the bounce goes straight to strikePlayer)
-- shortcut: only the blow bounces; a thorn's own pull or push still lands, make those ask here if it decides fights
function Echoes.mirror(attacker: Player, victim: Player, damage: number, posture: number): boolean
	local body = victim.Character
	if not running(victim, "vey") or not body or not attacker.Character or not K.hostile(attacker, body) then
		return false
	end
	local k = num("vey", "share", attacker.Character)
	K.fireAll("Echo", body, "vey", "bounce", attacker.Character)
	K.strikePlayer(attacker, body, { damage = damage * k, posture = posture * k, label = "pvp" })
	return true
end

-- Maren: does a hedge stand between these points (a thrown stone asks; casts and blades meet the wall by themselves)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
function Echoes.walled(from: Vector3, to: Vector3): BasePart?
	if #walls == 0 then
		return nil
	end
	params.FilterDescendantsInstances = walls
	local hit = workspace:Raycast(from, to - from, params)
	return hit and hit.Instance
end
-- a power cast at a hedge (Ember spent on it) burns it fast
function Echoes.burn(player: Player, root: BasePart, aim: any)
	if typeof(aim) ~= "Vector3" or aim ~= aim or (aim - root.Position).Magnitude < 0.5 then
		return
	end
	local wall = Echoes.walled(root.Position, root.Position + (aim - root.Position).Unit * 40)
	for hedge in if wall then hedges else {} do
		if table.find(hedge.parts, wall) and hedge.owner ~= player then
			hedge.burnt = true
			hedge.untilT = math.min(hedge.untilT, clock() + 0.4)
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	bells[player] = nil
end)

do -- self-check: a weaker slow never lifts a root, and the longer of two comes back after the deeper
	local function is(want: { any }, ...)
		local got = { ... }
		for i = 1, 4 do
			assert(if want[i] and got[i] then math.abs(want[i] - got[i]) < 1e-6 else want[i] == got[i], "[Echoes] deeper")
		end
	end
	is({ 0.9, 1 }, deeper(0.9, 1, 0, -1)) -- (the old one is over)
	is({ 0, 0.28, 0.9, 1.22 }, deeper(0.9, 1.5, 0, 0.28)) -- (Corvin's snag on Rootgrip's root)
	is({ 0, 0.3, 0.9, 0.7 }, deeper(0, 0.3, 0.9, 1))
	is({ 0, 2 }, deeper(0.9, 0.5, 0, 2))
	is({ 0.9, 1.5 }, deeper(0.9, 0.6, 0.9, 1.5))
end

return Echoes
