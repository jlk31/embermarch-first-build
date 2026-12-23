--!nonstrict
-- Weave (server; p5_spec 5): the magic path's spells. Combat hands every "Weave" action here (after the Cast guards)
-- with the Echoes' kit, as Sword and Grafts. A spell is taken only from the saved slots (or the Wall kit InTrial), off
-- its rest, for its Ember (x1.25 while Unsteady). Everyone is told (Fx "Weave": caster, id, "tell" | "release" |
-- "lost", ...) so every screen draws it (DemoClient.Weave). Every blow goes through K.enemies.damage (Combat's struck:
-- a player's body meets hitPlayer, its InTrial guard and the spell clamp), never K.strikePlayer.
-- Also: root marks and the 8 reactions (5.3), Insight (5.2), Study, SetWeave, the Codex and the Grimoire read (3.4).
-- Numbers: ReplicatedStorage.Demo.Weave (N).
-- Container: ServerScriptService.Demo

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo.DemoConfig)
local clock = DemoConfig.clock -- (SA 2.1: time() on SA, os.clock on the old path)
local Lineage = require(Demo:WaitForChild("Lineage"))
local Rolls = require(Demo:WaitForChild("Rolls"))
local Shared = require(Demo:WaitForChild("Weave"))
local GRIM = require(Demo:WaitForChild("Grimoire")).ATTR -- (the Player attribute only Weave.equip sets)
local Profile = require(script.Parent:WaitForChild("Profile"))
local Progress = require(script.Parent:WaitForChild("Progress"))
local Echoes = require(script.Parent:WaitForChild("Echoes"))
local Grafts = require(script.Parent:WaitForChild("Grafts"))
local HitHistory = require(script.Parent:WaitForChild("HitHistory")) -- (SA6: a ray is judged where its caster saw the bodies)

local N = Shared.N
local PLAYER = DemoConfig.PLAYER
local EMBER = DemoConfig.EMBER
local LATENCY = 0.12 -- (Combat's)
local FLAT = Vector3.new(1, 0, 1)

local Weave = {}
Weave.N = N
local K = nil -- (Combat's helpers, the Echoes' kit)
-- the Walls' hooks (p5_spec 7.3; Walls.init sets them, Weave cannot require Walls): a kit spell landed in a trial
-- (player, row with sentAt, foe, sear), the glowing pane a spell may turn back (player) -> BasePart?, and that turn (player, row, pane)
Weave.toll = nil :: any
Weave.glowing = nil :: any
Weave.pane = nil :: any

-- the world only: bodies and non-colliding VFX stop no spell's flight
local worldParams = RaycastParams.new()
worldParams.FilterType = Enum.RaycastFilterType.Exclude
worldParams.RespectCanCollide = true
-- Wall IV's second query: only the glowing Pane, which has collision off (p5_spec 7.2)
local paneParams = RaycastParams.new()
paneParams.FilterType = Enum.RaycastFilterType.Include
paneParams.RespectCanCollide = false

local marks: { [Model]: { root: string, by: Player, untilT: number, graft: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local immune: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- a Halo Shackle's after-time
local veiled: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- a dazzle never stacks
local gains: { [Player]: { [string]: { any } } } = {} -- Insight in the last window, per spell (the 12 cap)

local function now(): number
	return clock()
end

local function weaveOf(player: Player): any
	local prog = Profile.prog(player)
	return if prog and prog.path == "magic" then prog.weave else nil
end

-- the race's lean (5.2): x(1 + its insight) on a spell of its home root (Vein or Mind: the first root picked; the Scion: both)
local function lean(player: Player, row: any): number
	local data = Profile.get(player)
	local race = data and Rolls.BY.race[data.line.race]
	local m = race and race.magic
	local w = data and data.prog.weave
	if not m or not w then
		return 1
	end
	if m.roots == "any two" then
		return 1 + m.insight
	end
	local home = if typeof(m.roots) == "table" then m.roots[1] else m.roots
	home = if home == "vein" or home == "mind" then w.roots[1] else home
	return if table.find(row.roots, home) then 1 + m.insight else 1
end

----- Insight (5.2) -----
-- n Insight to a spell. capped: the 12 a minute cap (Study and the Codex burst skip it). Never in a Wall or the Hall but Study's
local function gain(player: Player, id: string, n: number, capped: boolean)
	local w = weaveOf(player)
	local was = w and (w.insight[id] or 0)
	if not w or was >= 100 or n <= 0 then
		return
	end
	if capped then
		local mine = gains[player] or {}
		gains[player] = mine
		local list, t, sum = mine[id] or {}, now(), 0
		for i = #list, 1, -1 do
			if t - list[i].t > N.insight.window then
				table.remove(list, i)
			else
				sum += list[i].n
			end
		end
		mine[id] = list
		n = math.min(n, N.insight.cap - sum)
		if n <= 0 then
			return
		end
		table.insert(list, { t = t, n = n })
	end
	w.insight[id] = math.min(100, was + n)
	Profile.save(player)
	K.fire(player, "Insight", id, w.insight[id])
	if w.insight[id] >= 100 then
		K.fire(player, "Grasped", id)
		Progress.grasps(player)
	end
end
Weave.gain = gain

-- the Codex (5.3): the first meaningful trigger of a row for this player. True if it was new
local function codex(player: Player, key: string): boolean
	local prog = Profile.prog(player)
	if not prog or prog.path ~= "magic" or prog.codex[key] then
		return false
	end
	local n = 0
	for _ in prog.codex do
		n += 1
	end
	if n >= 25 then
		return false
	end
	prog.codex[key] = os.time()
	Profile.save(player)
	K.fire(player, "Codex", key, prog.codex[key])
	return true
end

----- dazzles -----
-- a flash from `from`: on a foe it cuts a windup not yet in its last 0.15 s; on a player who looks toward it (90 degrees), a
-- white veil on their screen for secs. No stat
local function dazzle(player: Player, foe: Model, from: Vector3, secs: number)
	local er = K.enemyRoot(foe)
	if not er or not K.hostile(player, foe) then
		return
	end
	local look = er.CFrame.LookVector * FLAT
	local to = (from - er.Position) * FLAT
	if to.Magnitude > 0.5 and look.Unit:Dot(to.Unit) < math.cos(math.rad(N.dazzleCone)) then
		return -- (looked away)
	end
	if (veiled[foe] or 0) > now() then
		return -- (one veil at a time; a foe's windup is cut at most once a foeDazzleRest)
	end
	local victim = Players:GetPlayerFromCharacter(foe)
	if victim then
		veiled[foe] = now() + secs
		K.fire(victim, "Weave", foe, "veil", secs)
	elseif K.enemies.dazzle and K.enemies.dazzle(foe, secs, N.foeWindupLeft) then
		veiled[foe] = now() + N.foeDazzleRest
	end
end

----- reactions (5.3) -----
-- the reaction an incoming root sets off on this body's mark (nil: none), its share (a graft's mark: GRAFT_REACTION) and
-- its Codex key. The mark stays until the blow lands: its own new mark takes the place (a blow rolled through uses nothing up)
local function reaction(foe: Model, incoming: string): (string?, number, string?)
	local m = marks[foe]
	if not m or m.untilT < now() then
		return nil, 1, nil
	end
	return Shared.REACT[incoming][m.root], if m.graft then Rolls.GRAFT_REACTION else 1, incoming .. "_" .. m.root
end

-- a reaction's own blow on one body: a spell's (the clamp and burst cap hold on a player), no flinch
local function react(player: Player, foe: Model, damage: number, id: string)
	if damage > 0 and K.enemyRoot(foe) then
		K.enemies.damage(foe, damage, 0, player, { spell = id, react = true, heavy = false })
	end
end

-- what a reaction adds to the hit that sets it off (bonus damage, bonus posture), known before the blow. hit: the hit's own
-- damage and posture. Every bonus is at most REACT_CAP of that hit
local function bonusOf(name: string?, k: number, hit: { number }): (number, number)
	local share = math.min(N.react.bonus * k, N.REACT_CAP)
	if name == "stoke" or name == "wither" then
		return 0, hit[2] * share
	end
	return if name == "sear" then hit[1] * share else 0, 0
end

-- what a reaction does round the body, once the blow has landed (never off one rolled through). at: where the body stood when
-- it was struck, since the blow may have ended it. Capped as bonusOf
local function setOff(player: Player, name: string, k: number, foe: Model, id: string, hit: { number }, at: Vector3)
	local cap = N.REACT_CAP * math.max(hit[1], 1)
	local r = N.react
	K.fireAll("Weave", player.Character, id, "react", name, at)
	if name == "alight" then
		for _, other in K.foesAround(at, r.alight.radius, player) do
			react(player, other, math.min((if Players:GetPlayerFromCharacter(other) then r.alight[2] else r.alight[1]) * k, cap), id)
		end
	elseif name == "flare" then
		for _, other in K.foesAround(at, r.flare.radius, player) do
			dazzle(player, other, at, r.flare[1])
		end
	elseif name == "tangle" then
		for _, a in { "EchoSlowUntil", "EchoStopUntil" } do
			local t = foe:GetAttribute(a)
			if typeof(t) == "number" and t > workspace:GetServerTimeNow() then
				foe:SetAttribute(a, t + r.tangle * k)
			end
		end
	elseif name == "charcoal" then
		local c = r.charcoal
		task.spawn(function()
			local ticks: { [Model]: number } = {}
			for _ = 1, math.floor(c.lasts / c.every) do
				task.wait(c.every)
				for _, other in K.foesAround(at, c.radius, player) do
					local pvp = Players:GetPlayerFromCharacter(other) ~= nil
					ticks[other] = (ticks[other] or 0) + 1
					if not pvp or ticks[other] <= c.pvpTicks then
						react(player, other, math.min((if pvp then c.tick[2] else c.tick[1]) * k, cap), id)
					end
				end
			end
		end)
	elseif name == "zenith" then
		local z = r.zenith
		task.delay(z.tell, function()
			for _, other in K.foesAround(at, z.radius, player) do
				react(player, other, math.min((if Players:GetPlayerFromCharacter(other) then z.damage[2] else z.damage[1]) * k, cap), id)
			end
		end)
	end
end

-- Insight, the Codex and the reactions counter for a reaction this player set off on a meaningful hit (id: the spell, or
-- nil for a thorn blow on a spell's mark)
local function credit(player: Player, key: string, id: string?, foe: Model, counted: boolean)
	if not counted or player:GetAttribute("InTrial") then
		return
	end
	local fresh = codex(player, key)
	if id then
		gain(player, id, N.insight.react * lean(player, Shared.BY[id]), true)
		if fresh then
			gain(player, id, N.insight.codex, false)
		end
	end
	Progress.magic(player, "reactions", foe, K.enemies.of(foe))
end

-- a thorn blow (a power's, or a landed graft's: graft) on a body: it marks Thorn, setting off Charcoal or Tangle on a
-- spell's mark (Combat `struck` and Grafts.onLanded call it)
function Weave.thornMark(player: Player, foe: Model, graft: boolean, markOnly: boolean?)
	local er = K and K.enemyRoot(foe)
	if not er then
		return
	end
	-- markOnly: a graft on a spell's host (5.5) only marks; the same hit's own mark must not set off a reaction
	local name, k, key = nil, 1, nil
	if not markOnly then
		name, k, key = reaction(foe, "thorn")
	end
	if name and key then
		-- shortcut: a thorn blow's reaction is sized on an 8 / 8 hit (no spell set it off); size it on the blow if it matters
		setOff(player, name, if graft then k * Rolls.GRAFT_REACTION else k, foe, "thorn", { 8, 8 }, er.Position)
		credit(player, key, nil, foe, Progress.counts(player, foe, K.enemies.of(foe)))
	end
	marks[foe] = { root = "thorn", by = player, untilT = now() + N.mark, graft = graft }
end

----- a spell landing -----
-- incoming root: Dawnlance's built-in Sear makes it Sun
local function incomingOf(row: any): string
	return if row.sear then "sun" else row.roots[1]
end

-- a spell's blow on a body: reaction, the blow, then Ember back, its mark, Insight, counters and the host's graft.
-- dist: how far it flew (strong). Returns what came of the blow
-- the spell has been seen at work (Study needs it): a hit or a bind on a counting foe, or a blink; never in a Wall
local function saw(player: Player, id: string)
	local w = weaveOf(player)
	if w and not w.seen[id] and not player:GetAttribute("InTrial") then
		w.seen[id] = true
		Profile.save(player)
	end
end

local function land(player: Player, s, character: Model, row: any, foe: Model, dist: number, from: Vector3): string?
	local pvp = Players:GetPlayerFromCharacter(foe) ~= nil
	local nums = if pvp then row.pvp else row
	local damage, posture = nums.damage or 0, nums.posture or 0
	local incoming = incomingOf(row)
	local e = K.enemies.of(foe)
	local counted = Progress.counts(player, foe, e) and not player:GetAttribute("InTrial")
	local name, k, key = reaction(foe, incoming)
	local bd, bp = bonusOf(name, k, { damage, posture })
	if row.sear and name ~= "sear" then -- (Dawnlance: Sear always, under the same cap)
		bd = damage * math.min(N.react.bonus, N.REACT_CAP)
	end
	local er = K.enemyRoot(foe)
	local at = er and er.Position or foe:GetPivot().Position
	local word = K.enemies.damage(foe, damage + bd, posture + bp, player, { spell = row.id, heavy = row.form == "ray" })
	local meaningful = word == "hit" or word == "guarded" or word == "turned" or word == "blocked" or word == "downed"
	if not meaningful then
		return word -- (rolled through, or met by nothing: no reaction, and the mark waits for the next)
	end
	if name then
		setOff(player, name, k, foe, row.id, { damage, posture }, at)
	end
	if row.sentAt and Weave.toll then -- (a kit spell in a Wall: Sela's bells judge it)
		Weave.toll(player, row, foe, name == "sear" or row.sear == true)
	end
	K.ember(player, EMBER.onHit * N.emberBack)
	marks[foe] = { root = if row.sear then "sun" else incoming, by = player, untilT = now() + N.mark, graft = false }
	if key then
		credit(player, key, row.id, foe, counted)
	end
	if nums.dazzle then
		dazzle(player, foe, from, nums.dazzle)
	end
	local broke = foe:GetAttribute("Broken") == true
	if counted then
		saw(player, row.id)
		local strong = if row.form == "mote" then (if row.id == "cinder_slug" then broke else dist >= N.strong.mote)
			elseif row.form == "ray" then dist >= N.strong.ray else false
		if strong then
			Weave.strong(player, row.id, foe)
		end
	end
	-- the host's graft (5.8): a pseudo-swing, charge 1 so splinter runs
	if row.form == "mote" or row.form == "ray" then
		local _, _, root = K.body(player)
		if root then
			Grafts.landed(player, character, root, foe, { host = row.form, charge = 1, def = row, grafted = false }, damage, broke, word == "guarded" or word == "blocked")
		end
	end
	return word
end

-- a strong use of a spell (section 6): +3 Insight (the race lean), and the strong counter
function Weave.strong(player: Player, id: string, foe: Model?)
	if player:GetAttribute("InTrial") then
		return
	end
	gain(player, id, N.insight.strong * lean(player, Shared.BY[id]), true)
	if foe then
		Progress.magic(player, "strong", foe, K.enemies.of(foe))
	end
end

-- the first body on a line from `from` along dir, out to `reach` (stopped by the world), within `radius` of it:
-- body, how far along, and where the line ends
local function firstOnLine(player: Player, from: Vector3, dir: Vector3, reach: number, radius: number, back: number?): (Model?, number, Vector3)
	if DemoConfig.SA then
		worldParams.ExcludeInstances = K.bodies()
	else
		worldParams.FilterDescendantsInstances = K.bodies()
	end
	local wall = workspace:Spherecast(from, math.min(radius, 1), dir * reach, worldParams)
	local far = if wall then wall.Distance else reach
	local best, bd = nil, far
	for _, foe in K.foesAround(from, reach, player) do
		local er = K.enemyRoot(foe)
		-- (SA6, back: the body where the caster saw it, HitHistory at the rewound time; nil: now, the old path)
		-- (SA7: a foe the caster's client predicts is where the server has it now)
		local at = er and (if back and K.rewind(player, foe) > 0 then (HitHistory.at(foe, back) or er.CFrame).Position else er.Position)
		local off = at and at - from
		local along = off and off:Dot(dir)
		if er and along > 0 and along <= bd and (off - dir * along).Magnitude <= radius + (foe:GetAttribute("Radius") or 1.5) and K.clear(from, foe, if back then at else nil) then
			best, bd = foe, along
		end
	end
	return best, bd, from + dir * bd
end

-- Wall IV: a kit spell that meets the glowing Pane before anything solid turns the Reflection's cast back. The hit point, or nil
local function turnBack(player: Player, row: any, from: Vector3, dir: Vector3, along: number): Vector3?
	local pane = row.sentAt and Weave.glowing and Weave.glowing(player)
	if not pane then
		return nil
	end
	if DemoConfig.SA then
		paneParams.IncludeInstances = { pane }
	else
		paneParams.FilterDescendantsInstances = { pane }
	end
	local far = dir * (along + pane.Size.Magnitude / 2) -- (the pane turned to you but its Solid did not: a hit up to its half-span past the first solid counts)
	local hit = if row.form == "mote" then workspace:Spherecast(from, math.min(row.radius, 1), far, paneParams) else workspace:Raycast(from, far, paneParams)
	if hit and Weave.pane then
		Weave.pane(player, row, pane)
		return hit.Position
	end
	return nil
end

----- the forms -----
local FORM = {}

function FORM.mote(player, s, character, row, from, dir)
	local back = if DemoConfig.SA then clock() - K.rewind(player) else nil -- (SA-J: the caster's view, as a ray's)
	local foe, along, to = firstOnLine(player, from, dir, row.reach, row.radius, back)
	local at = turnBack(player, row, from, dir, along)
	if at then
		K.fireAll("Weave", character, row.id, "release", from, at, (at - from).Magnitude / row.speed)
		return
	end
	local flight = along / row.speed
	K.fireAll("Weave", character, row.id, "release", from, to, flight)
	if not foe then
		return
	end
	-- (SA7, defender first: a player's sidestep pressed before their screen showed the landing has reached the server
	-- one round trip later, K.grace. SA-J: both ends of the flight shift by it, the release place too, so a walking
	-- target has the flight alone to leave, as on the old path. Foes and the old path: release to landing)
	local target = DemoConfig.SA and Players:GetPlayerFromCharacter(foe)
	local grace = if target then K.grace(target) else 0
	local function fly()
		local er = K.enemyRoot(foe)
		local aimed = er and er.Position
		task.delay(flight, function()
			local now2 = K.enemyRoot(foe)
			-- (a sidestep in flight dodges it: the target must still be within 3 studs of where it was)
			if now2 and aimed and ((now2.Position - aimed) * FLAT).Magnitude <= N.arrive then
				land(player, s, character, row, foe, along, from)
			end
		end)
	end
	if grace > 0 then
		task.delay(grace, fly)
	else
		fly() -- (the old path: read at the release, as before)
	end
end

function FORM.ray(player, s, character, row, from, dir)
	local back = if DemoConfig.SA then clock() - K.rewind(player) else nil -- (SA6: the caster's view, as a blade's)
	local foe, along, to = firstOnLine(player, from, dir, row.reach, row.radius, back)
	local at = turnBack(player, row, from, dir, along)
	if at then
		K.fireAll("Weave", character, row.id, "release", from, at, 0)
		return
	end
	K.fireAll("Weave", character, row.id, "release", from, to, 0)
	if foe and back then
		-- (SA6) on the timeline: judged at the rewound time, so a roll or guard the defender raised by then counts (no pingOf wait)
		local at = if K.rewind(player, foe) > 0 then back else clock()
		-- (SA7, defender first: a player target is judged at that time but only after their round trip, K.grace, so a roll
		-- or guard they pressed at the solid tell, before their screen showed the beam, has come in. On the timeline)
		local target = Players:GetPlayerFromCharacter(foe)
		local wait = if target then K.grace(target) else 0
		if wait > 0 then
			table.insert(Weave.due, { t = clock() + wait, fn = function()
				K.judged(at, land, player, s, character, row, foe, along, from)
			end })
		else
			K.judged(at, land, player, s, character, row, foe, along, from)
		end
	elseif foe then
		-- a ray on a player lands when that player's screen shows the release, so a guard or roll raised in time there counts
		local target = Players:GetPlayerFromCharacter(foe)
		local late = if target then Weave.pingOf(target) else 0
		if late > 0 then
			task.delay(late, land, player, s, character, row, foe, along, from)
		else
			land(player, s, character, row, foe, along, from)
		end
	end
end

-- a player's one-way lag (half the measured round trip), at most LATENCY so a lag switch buys no more than that
function Weave.pingOf(p: Player): number
	return math.clamp(p:GetNetworkPing() / 2, 0, LATENCY)
end

-- the blink: flat toward the aim, 12 at most, 2 short of anything in the way; the caster's client moves its own body
function FORM.step(player, s, character, row, from, dir)
	local _, _, root = K.body(player)
	if not root then
		return
	end
	local flat = dir * FLAT
	flat = if flat.Magnitude > 0.1 then flat.Unit else (root.CFrame.LookVector * FLAT).Unit
	if DemoConfig.SA then
		worldParams.ExcludeInstances = { character }
	else
		worldParams.FilterDescendantsInstances = { character }
	end
	local hit = workspace:Spherecast(root.Position, N.step.radius, flat * N.step.reach, worldParams)
	local go = if hit then math.max(0, hit.Distance - N.step.short) else N.step.reach
	local to = root.Position + flat * go
	s.glintT = clock() + N.step.land -- (the landing: no cast or guard)
	if DemoConfig.SA then
		-- (SA6) the server owns the body: the blink moves it here, at the release on the step's clock (the client's own
		-- move below is only its prediction)
		local look = root.CFrame.LookVector * FLAT
		root.CFrame = CFrame.lookAt(to, to + (if look.Magnitude > 0.1 then look else Vector3.zAxis))
		root.AssemblyLinearVelocity = Vector3.zero
	end
	K.fire(player, "Weave", character, "blink", to)
	saw(player, row.id) -- (a step lands no blow: its blink is what Study watches)
	K.fireAll("Weave", character, row.id, "release", root.Position, to, 0)
end

-- the chain: one body held (no walking, no roll) for bind s; a heavy wound or 40 posture on the caster cuts it
function FORM.bond(player, s, character, row, from, dir)
	local foe, along, to = firstOnLine(player, from, dir, row.reach, row.radius)
	K.fireAll("Weave", character, row.id, "release", from, to, 0)
	if not foe or not K.hostile(player, foe) then
		return
	end
	local pvp = Players:GetPlayerFromCharacter(foe) ~= nil
	if (immune[foe] or 0) > now() then
		return
	end
	local word = land(player, s, character, row, foe, along, from)
	if word ~= "hit" and word ~= "guarded" then
		return
	end
	local bind = if pvp then row.pvp.bind else row.bind
	if pvp and not Echoes.held(foe, bind) then
		return -- (the control guard: a root or roll stop just ended)
	end
	Echoes.slow(foe, 0, bind)
	if not pvp then
		Echoes.held(foe, bind)
	end
	immune[foe] = now() + bind + (if pvp then row.pvp.immune else 0)
	K.fireAll("Weave", character, row.id, "bind", foe, bind)
	if Progress.counts(player, foe, K.enemies.of(foe)) then
		saw(player, row.id) -- (a bind does no damage: land may not count it)
	end
	local t0, p0, cut = now(), s.posture, false
	while now() - t0 < bind do
		task.wait(0.1)
		if K.states[player] ~= s or s.posture - p0 >= N.bond.cut or ((s.hurtAt or 0) > t0 and clock() < s.hurtT and s.hurtT - s.hurtAt > DemoConfig.TIMING.hurtLight) then
			cut = true
			break
		end
	end
	if cut then
		-- shortcut: a cut chain ends the stop attributes; a foe's WalkSpeed comes back when Echoes' own slow ends
		foe:SetAttribute("EchoSlowUntil", workspace:GetServerTimeNow())
		foe:SetAttribute("EchoStopUntil", workspace:GetServerTimeNow())
		local fs = K.states[Players:GetPlayerFromCharacter(foe)] -- (F1: the server's roll stop ends with the chain too)
		if fs then
			fs.rollStop = 0
		end
		K.fireAll("Weave", character, row.id, "cut", foe)
	elseif not pvp and Progress.counts(player, foe, K.enemies.of(foe)) then
		-- shortcut: "held through one of its blows" is read as held the whole bind; read the foe's swing if it is too easy
		Weave.strong(player, row.id, foe)
	end
end

-- (Combat's dodge branch) a blow went through a Glintstep's i-frames: a strong step, once a step
function Weave.dodged(player: Player, s, attacker: Model)
	if s.glintT and clock() - s.glintT < PLAYER.iframes + LATENCY + 0.3 and not s.glintStrong then
		s.glintStrong = true
		Weave.strong(player, "glintstep", attacker)
	end
end

----- the cast (5.0) -----
-- an aim the caller may trust: a Vector3, finite, at most aimMax from the root
local function fair(aim: any, root: BasePart): boolean
	if typeof(aim) ~= "Vector3" then
		return false
	end
	local off = (aim - root.Position).Magnitude
	return off == off and off <= N.aimMax -- (NaN fails the first, infinity the second)
end

-- Combat.handle "WeaveAim" (owner call H, rays aim at release): the caster's client sends its cursor or locked target
-- just before the release of ray cast n. Taken once, for this caster's pending ray with the same n, between its press
-- and its release (the release never waits for it), finite, within aimMax, and at most N.aimCone degrees off the
-- press aim (the tell faces the press aim, so it still says who is shot). True if taken
function Weave.aimAt(player: Player, s, root: BasePart, n: any, aim: any): boolean
	if DemoConfig.SA then
		return false -- (SA6: the step aims a ray from the camera or the lock, Weave.aimStep)
	end
	local p = s.rayAim
	local t = clock()
	if not p or p.aim or typeof(n) ~= "number" or n ~= p.n or t < p.t0 or t > p.t0 + p.windup or not fair(aim, root) then
		return false
	end
	local d = aim - root.Position
	if d.Magnitude < 0.5 or d.Unit:Dot(p.dir) < math.cos(math.rad(N.aimCone)) then
		return false
	end
	p.aim = aim
	return true
end

-- Combat.handle "Weave" (past the stagger, broken, swing-lock and SpawnGrace guards): id a spell in the slots (or the
-- Wall kit InTrial), aim a point; n: the client's number for this cast (a ray waits for its release aim, WeaveAim n)
function Weave.cast(player: Player, s, character: Model, root: BasePart, id: any, aim: any, n: any)
	local row = typeof(id) == "string" and Shared.BY[id]
	if DemoConfig.SA and row and row.form ~= "step" then
		aim = Weave.saAim(player, s, root) -- (SA6: the server's aim, the camera or the lock; the client's is ignored but a blink's way)
	end
	if not row or not row.live or not fair(aim, root) or character:GetAttribute("Sheathed") then
		return -- (NaN or infinite aims, or one past any reach: nothing is paid, nothing is sent to the screens)
	end
	if player:GetAttribute(GRIM) ~= true then
		Weave.noBook = (Weave.noBook or 0) + 1 -- (owner 2026-12-06: magic only with the grimoire equipped; nothing paid or shown)
		return
	end
	local trial = player:GetAttribute("InTrial")
	local w = weaveOf(player)
	if trial then
		local kit = player:GetAttribute("WallKit")
		if typeof(kit) ~= "string" or not table.find(string.split(kit, " "), id) then
			return
		end
	elseif not (w and table.find(w.slots, id) and Shared.known(Profile.prog(player))[id]) then
		return
	end
	local t0 = clock()
	local sent = workspace:GetServerTimeNow() -- (a Wall judges the request's time, as Walls.breath)
	local key = "weave:" .. id
	if t0 < (s.cooldowns[key] or 0) - LATENCY or t0 < (s.glintT or 0) then
		return
	end
	-- Glintstep shares the roll's rest (owner call 3), and a roll stop holds it too
	if row.form == "step" and (t0 - s.dodgeT <= PLAYER.dodgeTime + 0.32 - LATENCY or Echoes.stopped(s)) then
		return
	end
	local insight = if w then w.insight[id] or 0 else 0
	local steady = Shared.steady(insight, trial)
	local cost = row.ember * (if steady then 1 else N.unsteady)
	if not Lineage.afford(player, cost) then
		return
	end
	Lineage.spend(player, cost)
	character:SetAttribute("SpawnGrace", nil)
	if row.rest then
		s.cooldowns[key] = t0 + row.rest
	end
	s.castUntil = t0 + row.windup -- (one action at a time: Combat refuses a blow or another spell till the release)
	if row.form == "step" then
		s.dodgeT, s.dodgeAt, s.glintStrong = t0, nil, nil -- (the roll's rest starts, and its i-frames)
	end
	-- a ray re-aims at release (owner call H): the release aim that came in by then, else the press aim
	local pressDir = aim - root.Position
	local pending = if row.form == "ray" and typeof(n) == "number" and pressDir.Magnitude >= 0.5
		then { n = n, t0 = t0, windup = row.windup, dir = pressDir.Unit, aim = nil }
		else nil
	if DemoConfig.SA then
		-- (SA6) the step turns a ray's AimDir after the camera or the lock, within aimCone of the press, frozen for the last aimCommit
		local d = aim - (root.Position + Vector3.new(0, 1.1, 0))
		pending = if row.form == "ray" and d.Magnitude >= 0.5 then { sa = true, t0 = t0, windup = row.windup, dir = d.Unit, dirNow = d.Unit } else nil
	end
	s.rayAim = pending
	K.fireAll("Weave", character, id, "tell", aim, row.windup)
	local function release()
		if pending and not pending.sa then
			pending.n = nil -- (no aim is taken after the release)
			aim = pending.aim or aim
		end
		local _, hum, r = K.body(player)
		if K.states[player] ~= s or not hum or not r or character:GetAttribute("Downed") then
			return
		end
		-- a hurt caster loses the spell (the Ember is spent)
		if (s.hurtAt or 0) > t0 or clock() < s.staggerT or clock() < s.brokenT then
			K.fireAll("Weave", character, id, "lost")
			return
		end
		-- Unsteady: a misfire now and then (a fizzle, or one in three a short self-stagger). Never in a Wall
		if not steady and math.random() < N.misfire.base - N.misfire.per * insight / 100 then
			if math.random() < N.misfire.staggerOdds then
				s.staggerT = clock() + N.misfire.stagger
				K.fire(player, "Parried", character, nil, N.misfire.stagger)
			end
			K.fireAll("Weave", character, id, "lost", "misfire")
			Weave.misfires = (Weave.misfires or 0) + 1
			return
		end
		local from = r.Position + Vector3.new(0, 1.1, 0)
		local dir = aim - from
		dir = if dir.Magnitude > 0.5 then dir.Unit else r.CFrame.LookVector
		if pending and pending.sa then
			dir = pending.dirNow -- (SA6: along the frozen AimDir the tell showed)
		end
		local used = row
		if trial then
			used = table.clone(row)
			used.sentAt = sent
		end
		FORM[row.form](player, s, character, used, from, dir)
	end
	if DemoConfig.SA then
		table.insert(Weave.due, { t = t0 + row.windup, fn = release }) -- (SA6: released by the step's clock, Weave.releaseDue)
	else
		task.delay(row.windup, release)
	end
end

----- Server Authority (SA6): the server's aim, the live AimDir, the commit beat, releases on the timeline -----
local AIM_COMMIT = 0.25 -- (owner call SA-A; SA-J (b) 2026-12-06) the last s of a ray's windup: AimDir frozen, the tell solid
Weave.AIM_COMMIT = AIM_COMMIT
Weave.due = {} :: { any }
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude

-- want turned toward base until it is at most deg off it (both unit)
local function within(base: Vector3, want: Vector3, deg: number): Vector3
	local c = math.cos(math.rad(deg))
	if want:Dot(base) >= c then
		return want
	end
	local side = want - base * want:Dot(base)
	return if side.Magnitude < 1e-4 then base else (base * c + side.Unit * math.sin(math.rad(deg))).Unit
end
Weave.within = within

-- where this player aims: the locked body where they saw it (HitHistory, their rewind), else their camera's ray
-- (Player:GetCameraState, synced from the client) to the first thing it meets. Never past N.aimMax of the root
function Weave.saAim(player: Player, s, root: BasePart): Vector3
	local lock = s and s.lock
	local lr = lock and lock.Parent and K.enemyRoot(lock, player.Character)
	if lr then
		local rw = K.rewind(player, lock)
		local cf = rw > 0 and HitHistory.at(lock, clock() - rw)
		return if cf then cf.Position else lr.Position
	end
	local ok, cs = pcall(function()
		return player:GetCameraState()
	end)
	local cf = ok and cs and cs.CFrame
	if typeof(cf) ~= "CFrame" then
		return root.Position + root.CFrame.LookVector * 40
	end
	aimParams.ExcludeInstances = { player.Character }
	local reach = N.aimMax * 0.5
	local hit = workspace:Raycast(cf.Position, cf.LookVector * reach, aimParams)
	return if hit then hit.Position else cf.Position + cf.LookVector * reach
end

-- the flat look of this player's camera, within deg of `facing` (Flare Edge's release)
function Weave.saLook(player: Player, facing: Vector3, deg: number): Vector3
	local ok, cs = pcall(function()
		return player:GetCameraState()
	end)
	local look = ok and cs and typeof(cs.CFrame) == "CFrame" and cs.CFrame.LookVector * FLAT
	if not look or look.Magnitude < 0.1 then
		return facing
	end
	return within(facing, look.Unit, deg)
end

-- the step (Combat.step, every frame): a ray in its windup turns AimDir after the aim, within aimCone of the press, till
-- the commit beat; then it holds. s.aimDir: what Fight.AimDir shows (nil: no ray winding up)
function Weave.aimStep(player: Player, s, root: BasePart, t: number)
	local p = s.rayAim
	if not p or not p.sa or t > p.t0 + p.windup then
		s.aimDir = nil
		return
	end
	if t < p.t0 + p.windup - Weave.AIM_COMMIT then -- (read live: a test may vary the beat)
		local want = Weave.saAim(player, s, root) - (root.Position + Vector3.new(0, 1.1, 0))
		if want.Magnitude > 0.5 then
			p.dirNow = within(p.dir, want.Unit, N.aimCone)
		end
	end
	s.aimDir = p.dirNow
end

-- the step's releases whose time has come (Combat.post, after the step, same time())
function Weave.releaseDue(t: number)
	local list = Weave.due
	for i = #list, 1, -1 do
		if t >= list[i].t then
			local fn = table.remove(list, i).fn
			task.spawn(fn)
		end
	end
end

-- the lock a client asked for (Cmd 9): the body its CameraRig would pick (Controller toggleLock's score), from the
-- server's copy of its camera
function Weave.lockPick(player: Player): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local ok, cs = pcall(function()
		return player:GetCameraState()
	end)
	local cf = ok and cs and cs.CFrame
	if not root or typeof(cf) ~= "CFrame" then
		return nil
	end
	local best, bestScore = nil, -math.huge
	for _, model in K.foesAround(root.Position, 55, player) do
		local er = K.enemyRoot(model, character)
		if er then
			local off = er.Position - cf.Position
			local facing = cf.LookVector:Dot(off.Unit)
			local d = (er.Position - root.Position).Magnitude
			if d < 55 and facing > 0.55 and facing * 2 - d / 55 > bestScore then
				best, bestScore = model, facing * 2 - d / 55
			end
		end
	end
	return best
end

do -- self-check: within() keeps an aim inside the cone and leaves one in it alone
	local z = Vector3.zAxis
	assert(within(z, z, 35) == z)
	local turned = within(z, Vector3.xAxis, 35)
	assert(math.abs(math.deg(math.acos(math.clamp(turned:Dot(z), -1, 1))) - 35) < 0.01)
	local back = within(z, -z, 35)
	assert(back == z)
end

----- a foe's cast (p5_spec 7.0, Wall IV) -----
-- the same row's PvE numbers at the player: no Ember, steady, damage at most NPC_CAP, windup NPC_WINDUP at least. From
-- origin (a pane's Out) when given, else the caster's hands. Aimed where the player stands at release (a Mote tracks
-- until release only, then a sidestep dodges it). still(): the caster still on this blow. Yields through the windup
local NPC_CAP, NPC_WINDUP = 30, 0.5
Weave.NPC_WINDUP = NPC_WINDUP
function Weave.npcCast(model: Model, id: string, player: Player, origin: CFrame?, windup: number?, still: (() -> boolean)?)
	local row = Shared.BY[id]
	local er = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local _, _, pr = K.body(player)
	if not row or not row.live or not er or not pr then
		return
	end
	windup = math.max(NPC_WINDUP, windup or row.windup)
	K.fireAll("Weave", model, id, "tell", pr.Position, windup)
	local t0 = clock()
	while clock() - t0 < windup do
		task.wait()
		if (still and not still()) or not model.Parent then
			K.fireAll("Weave", model, id, "lost")
			return
		end
	end
	_, _, pr = K.body(player)
	if not pr then
		return
	end
	local from = if origin then origin.Position + Vector3.new(0, 2.5, 0) else er.Position + Vector3.new(0, 1.1, 0)
	local aimed = pr.Position
	local dir = aimed - from
	local dist = dir.Magnitude
	dir = if dist > 0.5 then dir.Unit else er.CFrame.LookVector
	if row.form == "step" then -- (Glintstep: it blinks aside, harmless)
		local side = Vector3.new(-dir.Z, 0, dir.X) * 8
		if not er.Anchored then
			model:PivotTo(model:GetPivot() + side)
		end
		K.fireAll("Weave", model, id, "release", er.Position - side, er.Position, 0)
		return
	end
	if DemoConfig.SA then
		worldParams.ExcludeInstances = K.bodies()
	else
		worldParams.FilterDescendantsInstances = K.bodies()
	end
	local wall = workspace:Raycast(from, dir * math.min(dist, row.reach or 60), worldParams)
	local reach = dist <= (row.reach or 60) and not wall
	local to = if reach then aimed elseif wall then wall.Position else from + dir * (row.reach or 60)
	local flight = if row.form == "mote" then (to - from).Magnitude / row.speed else 0
	K.fireAll("Weave", model, id, "release", from, to, flight)
	if not reach or row.form == "bond" then -- shortcut: a foe's Halo Shackle only shows (no loadout at Wall IV can hold it)
		return
	end
	task.delay(flight, function()
		local _, _, now2 = K.body(player)
		if now2 and ((now2.Position - aimed) * FLAT).Magnitude <= N.arrive then
			K.strikePlayer(player, model, { damage = math.min(NPC_CAP, row.damage or 0), posture = row.posture, missile = true, label = id, source = "spell", strainMax = N.pvp.strain })
		end
	end)
end

----- Requests (3.4) -----
-- the checks SetWeave and Study share (Sword.setLedger's, in order, but anywhere: owner 2026-12-07): the prog, or nil and the words why not
local reqAt: { [Player]: number } = {}
local function gate(player: Player): (any, string?)
	local prog = Profile.prog(player)
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if clock() - (reqAt[player] or -math.huge) < 0.5 then
		return nil, "Too fast."
	end
	reqAt[player] = clock()
	if not prog or prog.path ~= "magic" or not prog.weave then
		return nil, "The Weave is the lantern's."
	elseif player:GetAttribute("InTrial") then
		return nil, "Not inside a Wall."
	elseif not body or not hum or not root or hum.Health <= 0 or body:GetAttribute("Downed") then
		return nil, "Not while you are down."
	elseif workspace:GetServerTimeNow() - (body:GetAttribute("BlowAt") or -math.huge) < PLAYER.combatLog or Progress.fighting(player) or Lineage.inPvp(player) then
		return nil, "Not in a fight."
	end
	return prog
end

-- Request SetWeave {slot = 1..4, id}: id nil empties the slot. { ok } or { ok = false, why }
function Weave.setWeave(player: Player, payload: any): any
	local prog, why = gate(player)
	if not prog then
		return { ok = false, why = why }
	end
	local slot = typeof(payload) == "table" and payload.slot
	local id = typeof(payload) == "table" and payload.id
	if typeof(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > 4 then
		return { ok = false, why = "Z, X, C or V." }
	end
	if id ~= nil and not (typeof(id) == "string" and Shared.known(prog)[id]) then
		return { ok = false, why = "You do not know that spell yet." }
	end
	local slots = prog.weave.slots
	for i, other in slots do
		if i ~= slot and id ~= nil and other == id then
			slots[i] = "" -- (moved, not doubled)
		end
	end
	slots[slot] = id or ""
	Profile.save(player)
	Progress.mirror(player)
	return { ok = true }
end

-- an array of 1 or 2 strings, else nil
local function pair(v: any): { string }?
	if typeof(v) ~= "table" or #v < 1 or #v > 2 then
		return nil
	end
	for i = 1, #v do
		if typeof(v[i]) ~= "string" then
			return nil
		end
	end
	return v
end

-- Request Study {id, roots, form, truths}: a spell you know and have seen land; right gives +25 once, wrong locks it 5 min
function Weave.study(player: Player, payload: any): any
	local prog, why = gate(player)
	if not prog then
		return { ok = false, why = why }
	end
	local p = if typeof(payload) == "table" then payload else {}
	local row = typeof(p.id) == "string" and Shared.known(prog)[p.id] and Shared.BY[p.id]
	local w = prog.weave
	local truths = if p.truths == nil or (typeof(p.truths) == "table" and #p.truths == 0) then {} else pair(p.truths)
	if not row or not w.seen[row.id] then
		return { ok = false, why = "Watch it land first." }
	elseif (w.lock[row.id] or 0) > os.time() then
		return { ok = false, why = "Not quite. Study it again later.", until_ = w.lock[row.id] }
	elseif w.studied[row.id] then
		return { ok = false, why = "You have studied it." }
	elseif not pair(p.roots) or typeof(p.form) ~= "string" or not truths then
		return { ok = false, why = "A root, a form, and up to two truths." }
	end
	if not Shared.answer(row, p.roots, p.form, truths) then
		w.lock[row.id] = os.time() + N.studyLock
		Profile.save(player)
		return { ok = false, why = "Not quite. Study it again later." }
	end
	w.studied[row.id] = true
	gain(player, row.id, N.insight.study, false)
	Profile.save(player)
	return { ok = true, insight = w.insight[row.id] }
end

-- Request GrimoireEquip {on}: take the grimoire out (magic path only, alive, up) or put it away; never mid-spell.
-- The Player attribute it sets is what Weave.cast reads and every client draws. { ok } or { ok = false, why }
local equipAt: { [Player]: number } = {}
function Weave.equip(player: Player, payload: any): any
	local on = typeof(payload) == "table" and payload.on
	if typeof(on) ~= "boolean" then
		return { ok = false }
	end
	if clock() - (equipAt[player] or -math.huge) < 0.3 then
		return { ok = false, why = "Too fast." }
	end
	equipAt[player] = clock()
	local prog = Profile.prog(player)
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	local s = K and K.states[player]
	if on and not (prog and prog.path == "magic") then
		return { ok = false, why = "The grimoire is the lantern's." }
	elseif on and (not body or not hum or hum.Health <= 0 or body:GetAttribute("Downed")) then
		return { ok = false, why = "Not while you are down." }
	elseif s and clock() < (s.castUntil or 0) then
		return { ok = false, why = "Not mid-spell." }
	end
	player:SetAttribute(GRIM, if on then true else nil)
	return { ok = true }
end

-- Request Grimoire: the player's own Insight, Study state and Codex (never an attribute)
function Weave.grimoire(player: Player): any
	local prog = Profile.prog(player)
	local w = prog and prog.path == "magic" and prog.weave
	if not w then
		return { ok = false }
	end
	local known = {}
	for id in Shared.known(prog) do
		table.insert(known, id)
	end
	return { ok = true, insight = w.insight, studied = w.studied, seen = w.seen, lock = w.lock, codex = prog.codex, roots = w.roots, slots = w.slots, known = known, now = os.time() }
end

function Weave.init(kit)
	K = kit
	local Enemies = require(script.Parent:WaitForChild("Enemies")) -- (its plans' cast entries come here: Enemies cannot require this module)
	Enemies.npcCast = Weave.npcCast
	Progress.onInsight = function(player: Player, id: string)
		local w = weaveOf(player)
		if w then
			K.fire(player, "Insight", id, w.insight[id] or 0)
			if (w.insight[id] or 0) >= 100 then
				K.fire(player, "Grasped", id)
			end
		end
	end
	-- a landed graft marks Thorn; one from a spell's host is a bloom (section 6)
	Grafts.onLanded = function(player: Player, foe: Model, swing: any)
		Weave.thornMark(player, foe, true, swing.host == "mote" or swing.host == "ray")
		if (swing.host == "mote" or swing.host == "ray") and Progress.counts(player, foe, K.enemies.of(foe)) then
			Progress.magic(player, "blooms", foe, K.enemies.of(foe))
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	gains[player], reqAt[player], equipAt[player] = nil, nil, nil
end)

do -- self-check: reactions cover the 8 Codex rows, and every live spell has a form here
	local d, p = bonusOf("sear", 1, { 10, 20 })
	assert(math.abs(d - 10 * N.REACT_CAP) < 1e-6 and p == 0, "[Weave] sear adds damage, inside the cap")
	d, p = bonusOf("stoke", 1, { 10, 20 })
	assert(d == 0 and math.abs(p - 20 * N.REACT_CAP) < 1e-6, "[Weave] stoke adds posture, inside the cap")
	d, p = bonusOf("alight", 1, { 10, 20 })
	assert(d == 0 and p == 0, "[Weave] alight adds nothing to the hit itself")
	for _, r in Shared.SPELLS do
		assert(not r.live or FORM[r.form], "[Weave] no form for " .. r.id)
	end
	local names = {}
	for a, t in Shared.REACT do
		for b, name in t do
			assert(table.find(Shared.CODEX, a .. "_" .. b), "[Weave] codex row " .. a .. "_" .. b)
			names[name] = true
		end
	end
	for name in Shared.REACT_NAME do
		assert(names[name], "[Weave] reaction " .. name)
	end
end

return Weave
