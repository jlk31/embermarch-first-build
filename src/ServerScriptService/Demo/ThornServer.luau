--!nonstrict
-- ThornServer
-- The vine powers on the server (Story Bible, Part 12; the data is ReplicatedStorage.Demo.Thorn). Combat hands
-- every "Cast" here with its helpers. A cast is only taken from a slot (Thorn_O1..O4, Thorn_S1..S4: everything is
-- unlocked, contract rule 5), once its cooldown has passed, for its blood (Ember: the Nature's cost, the
-- Mod_emberCost on you, a Blood Tether's share). Everyone is told ("Thorn": caster, id, from, dir, target, extra)
-- so every screen draws it (DemoClient.ThornFx); blows land here when they would, on foes and on other players
-- (K.foesAround and K.enemies.damage take players' bodies too: PvP).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo.DemoConfig)
local clock = DemoConfig.clock -- (SA 2.1: time() on SA, os.clock on the old path)
local Thorn = require(Demo:WaitForChild("Thorn"))
local Progress = require(script.Parent:WaitForChild("Progress"))
local Line = require(script.Parent:WaitForChild("Line"))

local Lineage = DemoConfig.LINE
local LATENCY = 0.12

-- the world only (bodies and non-colliding VFX don't stop a cast's aim)
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.RespectCanCollide = true

local ThornServer = {}
local K = nil -- (Combat's helpers, set by ThornServer.init)

function ThornServer.init(kit)
	K = kit
end

-- K.foesAround, but only those the point can see (no thorn through a wall); a ground point looks from a little above it
local function seen(at: Vector3, radius: number, player: Player?): { Model }
	local out = {}
	local eye = at + Vector3.new(0, 1.5, 0)
	for _, foe in K.foesAround(at, radius, player) do
		if K.clear(eye, foe) then
			table.insert(out, foe)
		end
	end
	return out
end

local function slotted(player: Player, id: string): boolean
	for _, bank in Thorn.BANKS do
		for k = 1, 4 do
			if player:GetAttribute(Thorn.slotAttr(bank, k)) == id then
				return true
			end
		end
	end
	return false
end

local function originOf(character: Model, player: Player): string?
	return character:GetAttribute("Origin") or player:GetAttribute("Origin")
end

-- what this cast costs this player now
ThornServer.cost = Thorn.cost

local function bleed(player, foe, b, scale)
	if not b then
		return
	end
	for tick = 1, b.ticks do
		task.delay(tick * b.every, function()
			if K.enemyRoot(foe) and not foe:GetAttribute("Dead") then
				K.enemies.damage(foe, b.damage * scale, 0, player, { bleed = true }) -- (bleed: Combat's PvP cap)
			end
		end)
	end
end

local function shove(foe: Model, velocity: Vector3)
	local er = K.enemyRoot(foe)
	local p = Players:GetPlayerFromCharacter(foe)
	if p then
		-- (a player's body is their client's: it is told to throw itself, as a foe's kick does)
		if er then
			local flat = velocity * Vector3.new(1, 0, 1)
			K.fire(p, "Shove", er.Position - flat, flat.Magnitude, velocity.Y)
		end
		return
	end
	if er and not er.Anchored and not K.heavyFoe(foe) then
		er.AssemblyLinearVelocity = velocity
	end
end

-- toward the caster, hard (the hooked and the hallowed forms drag what they strike home)
local function haul(c, foe)
	local er = K.enemyRoot(foe)
	local _, _, now = K.body(c.player)
	if er and now then
		local toward = (now.Position - er.Position) * Vector3.new(1, 0, 1)
		if toward.Magnitude > 5 then
			shove(foe, toward.Unit * math.min(70, toward.Magnitude * 3.2) + Vector3.new(0, 12, 0))
		end
	end
end

-- did a blow that came to this (hitPlayer's word) land: on a foe always, on a player only as a wound. One rolled through,
-- turned, guarded, or stopped by a grace, a Wall or Vey's ring leaves no barbs and moves no one
local function lands(isPlayer: boolean, word: string?): boolean
	return not isPlayer or word == "hit"
end
assert(lands(false, nil) and lands(false, "guarded") and lands(true, "hit") and not lands(true, "dodged") and not lands(true, "blocked") and not lands(true, "parried") and not lands(true, nil), "[ThornServer] lands")

local hit
-- the form's traits, after a blow lands (Thorn.FORMS): barbs and embers bleed; on a cast's last blow a rose of
-- fire bursts round the foe (blooms) and the hallowed vine drags it in and drinks for the caster
local function traits(c, foe, final: boolean?)
	local f = c.form
	if not f or f.index == 0 then
		return
	end
	if f.barbs then
		bleed(c.player, foe, { ticks = if f.embers then 5 else 3, damage = if f.embers then 3 else 2, every = 0.6 }, c.scale * f.power)
	end
	if not final then
		return
	end
	local er = K.enemyRoot(foe)
	if f.blooms and er then
		local at = er.Position
		for _, other in seen(at, 7 * f.reach, c.player) do
			if other ~= foe then
				hit(c.player, c.character, c.id, other, 12 * f.power * c.scale, 10, { stun = 0.4, heavy = false })
			end
		end
	end
	if f.hallow then
		haul(c, foe)
		local _, h = K.body(c.player)
		if h and h.Health > 0 then
			h.Health = math.min(h.MaxHealth, h.Health + h.MaxHealth * 0.035)
		end
	end
end

-- a blow of the thorn. opts.c (the cast) gives it the form's traits; opts.final marks the cast's last blow. True if it
-- landed (on a player: not blocked, turned or dodged, so a guard keeps the barbs out too, nor throws or drags them)
hit = function(player, character, id, foe, damage, posture, opts)
	local o = opts or {}
	o.heavy = if o.heavy == nil then true else o.heavy
	o.art = id
	local c, final = o.c, o.final == true
	o.c, o.final = nil, nil
	if c and c.form and c.form.binds and final then
		o.stun = math.max(o.stun or 0, 1.4) -- (the bound: held where they stand)
	end
	local word = K.enemies.damage(foe, damage, posture or 0, player, o)
	local landed = lands(Players:GetPlayerFromCharacter(foe) ~= nil, word)
	K.fireAll("ThornHit", character, id, foe, final, c and c.star)
	if c and landed then
		traits(c, foe, final)
	end
	return landed
end

-- the caster and those on their side (same Team) within radius of a point: no heals or wards for an opponent (PvP)
local function friendsAround(at: Vector3, radius: number, me: Player): { Model }
	local out = {}
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if r and h and h.Health > 0 and (p == me or (p.Team ~= nil and p.Team == me.Team)) and (r.Position - at).Magnitude <= radius then
			table.insert(out, c)
		end
	end
	return out
end

local function heal(character: Model, frac: number)
	local h = character:FindFirstChildOfClass("Humanoid")
	if h and h.Health > 0 and not character:GetAttribute("Downed") then
		h.Health = math.min(h.MaxHealth, h.Health + h.MaxHealth * frac)
	end
end

-- the first foe (or other player) on a line from `from` along `dir` within `range` (radius wide), stopping at the world
local function firstOnLine(player: Player, from: Vector3, dir: Vector3, range: number, radius: number): (Model?, number)
	local skip = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(skip, other.Character)
		end
	end
	for _, enemy in CollectionService:GetTagged("DemoEnemy") do
		table.insert(skip, enemy)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	local wall = workspace:Raycast(from, dir * range, params)
	local reach = if wall then wall.Distance else range
	local foe, along = nil, reach
	for _, enemy in K.foesAround(from, range, player) do
		local er = K.enemyRoot(enemy)
		if er and not enemy:GetAttribute("Dead") then
			local rel = er.Position - from
			local a = rel:Dot(dir)
			if a > 0 and a < along and (rel - dir * a).Magnitude <= radius + (enemy:GetAttribute("Radius") or 1.5) then
				foe, along = enemy, a
			end
		end
	end
	return foe, along
end

local SHAPES = {}

----- Offense -----
SHAPES.lash = function(c)
	local def, player, root = c.def, c.player, c.root
	local i = c.chain
	local last = i >= def.chain
	for _, foe in seen(root.Position, def.reach, player) do
		local er = K.enemyRoot(foe)
		if er and K.inFront(root, er.Position, def.arc) then
			local landed = hit(player, c.character, c.id, foe, Thorn.nth(def.damage, i) * c.scale, Thorn.nth(def.posture, i), { stun = if last then 0.45 else 0.2, c = c, final = last })
			if not landed then
				continue
			end
			-- (every growth reached is on: from Star 5 the hook drags it in and the bind squeezes it there)
			if last and c.grown.hook then
				haul(c, foe)
			end
			if last and c.grown.bind then
				K.fireAll("ThornLand", c.character, "stranglerbind", foe)
				for tick = 1, 4 do
					task.delay(tick * 0.55, function()
						if K.enemyRoot(foe) and not foe:GetAttribute("Dead") then
							K.enemies.damage(foe, 6 * c.form.power * c.scale, 12, player, { art = c.id, stun = 0.6 })
						end
					end)
				end
			elseif last and not c.grown.hook then
				local toward = (root.Position - er.Position) * Vector3.new(1, 0, 1)
				if toward.Magnitude > 4 then
					shove(foe, toward.Unit * 22 + Vector3.new(0, 8, 0))
				end
			end
		end
	end
end

SHAPES.volley = function(c)
	local def = c.def
	local flatDir = c.dir
	for k = 1, def.count do
		local a = math.rad((k - (def.count + 1) / 2) * def.spread / (def.count - 1))
		local dir = (CFrame.fromAxisAngle(Vector3.yAxis, a) * flatDir).Unit
		local foe, along = firstOnLine(c.player, c.from, dir, def.range, def.radius)
		task.delay(along / def.speed, function()
			if foe and K.enemyRoot(foe) then
				local centre = k == math.ceil(def.count / 2)
				if hit(c.player, c.character, c.id, foe, def.damage * c.scale, def.posture, { stun = if c.grown.root then 0.9 else 0.15, heavy = false, c = c, final = centre }) then
					bleed(c.player, foe, { ticks = 2, damage = 2, every = 0.8 }, c.scale)
				end
				if c.grown.roses and not centre then
					local er = K.enemyRoot(foe)
					for _, other in if er then seen(er.Position, 5, c.player) else {} do
						if other ~= foe then
							hit(c.player, c.character, c.id, other, 8 * c.form.power * c.scale, 6, { stun = 0.3, heavy = false })
						end
					end
				end
			end
		end)
	end
end

SHAPES.spear = function(c)
	local def = c.def
	for _, foe in seen(c.target, def.radius, c.player) do
		local landed = hit(c.player, c.character, c.id, foe, def.damage * c.scale, def.posture, { stun = 0.8, c = c, final = true })
		if landed then
			shove(foe, Vector3.new(0, def.launch, 0))
		end
	end
end

SHAPES.snare = function(c)
	local def = c.def
	for _, foe in seen(c.target, def.radius, c.player) do
		if hit(c.player, c.character, c.id, foe, def.damage * c.scale, def.posture, { stun = def.hold, c = c, final = true }) then
			bleed(c.player, foe, def.bleed, c.scale)
		end
	end
end

SHAPES.coil = function(c)
	local def = c.def
	local foe, along = firstOnLine(c.player, c.from, c.dir, def.range, def.radius)
	task.delay(along / 120, function()
		if foe and K.enemyRoot(foe) then
			local landed = hit(c.player, c.character, c.id, foe, def.damage * c.scale, def.posture, { stun = def.stun })
			local er = K.enemyRoot(foe)
			local _, _, now = K.body(c.player)
			if landed and er and now then
				local toward = (now.Position - er.Position) * Vector3.new(1, 0, 1)
				if toward.Magnitude > 5 then
					shove(foe, toward.Unit * math.min(70, toward.Magnitude * 3.2) + Vector3.new(0, 12, 0))
				end
			end
			K.fireAll("ThornLand", c.character, c.id, foe)
		end
	end)
end

SHAPES.quake = function(c)
	local def = c.def
	local start = c.root.Position
	for _, enemy in seen(start, def.length, c.player) do
		local er = K.enemyRoot(enemy)
		if er and not enemy:GetAttribute("Dead") then
			local rel = (er.Position - start) * Vector3.new(1, 0, 1)
			local a = rel:Dot(c.dir)
			if a > 0 and a < def.length and (rel - c.dir * a).Magnitude <= def.width / 2 + 1.5 and math.abs(er.Position.Y - start.Y) < 9 then
				task.delay(a / 60, function()
					if K.enemyRoot(enemy) then
						local landed = hit(c.player, c.character, c.id, enemy, def.damage * c.scale, def.posture, { knockback = def.knockback, stun = 0.7 })
						if landed then
							shove(enemy, c.dir * def.knockback * 2 + Vector3.new(0, 18, 0))
						end
					end
				end)
			end
		end
	end
end

SHAPES.strangle = function(c)
	local def = c.def
	local best, bestD = nil, math.huge
	for _, foe in seen(c.target, def.radius + 2, c.player) do
		local er = K.enemyRoot(foe)
		local d = er and (er.Position - c.target).Magnitude or math.huge
		if d < bestD and (er.Position - c.root.Position).Magnitude <= def.range + 3 then
			best, bestD = foe, d
		end
	end
	if not best then
		return
	end
	K.fireAll("ThornLand", c.character, c.id, best)
	hit(c.player, c.character, c.id, best, def.damage * c.scale, def.posture, { stun = def.hold })
	for tick = 1, def.ticks - 1 do
		task.delay(tick * def.every, function()
			if K.enemyRoot(best) and not best:GetAttribute("Dead") then
				K.enemies.damage(best, def.damage * c.scale, def.posture / def.ticks, c.player, { art = c.id })
			end
		end)
	end
end

local mines = {}
SHAPES.mine = function(c)
	local def = c.def
	local mine = { player = c.player, character = c.character, at = c.target, ends = clock() + def.lasts, def = def, scale = c.scale, id = c.id }
	table.insert(mines, mine)
end
task.spawn(function()
	while true do
		task.wait(0.15)
		for i = #mines, 1, -1 do
			local m = mines[i]
			local near = K.foesAround(m.at, m.def.trigger, m.player)
			if #near > 0 or clock() > m.ends or not m.player.Parent then
				table.remove(mines, i)
				if #near > 0 then
					K.fireAll("ThornLand", m.character, m.id, m.at)
					for _, foe in seen(m.at, m.def.radius, m.player) do
						local landed = hit(m.player, m.character, m.id, foe, m.def.damage * m.scale, m.def.posture, { knockback = m.def.knockback, stun = 0.6 })
						local er = K.enemyRoot(foe)
						if landed and er then
							local away = (er.Position - m.at) * Vector3.new(1, 0, 1)
							shove(foe, (if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis) * m.def.knockback * 2 + Vector3.new(0, 20, 0))
						end
					end
				else
					K.fireAll("ThornLand", m.character, m.id, nil) -- (it withers unbloomed)
				end
			end
		end
	end
end)

SHAPES.nova = function(c)
	local def = c.def
	local at = c.root.Position
	for _, foe in seen(at, def.radius, c.player) do
		local landed = hit(c.player, c.character, c.id, foe, def.damage * c.scale, def.posture, { knockback = def.knockback, stun = 0.8 })
		local er = K.enemyRoot(foe)
		if landed and er then
			local away = (er.Position - at) * Vector3.new(1, 0, 1)
			shove(foe, (if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis) * def.knockback * 2.2 + Vector3.new(0, 22, 0))
		end
	end
end

SHAPES.storm = function(c)
	local def = c.def
	for pulse = 0, def.pulses - 1 do
		task.delay(pulse * def.every, function()
			local _, _, here = K.body(c.player)
			if not here then
				return
			end
			for _, foe in seen(here.Position, def.radius, c.player) do
				local word = K.enemies.damage(foe, def.damage * c.scale, def.posture, c.player, { art = c.id })
				local er = K.enemyRoot(foe)
				if er and lands(Players:GetPlayerFromCharacter(foe) ~= nil, word) then
					local toward = (here.Position - er.Position) * Vector3.new(1, 0, 1)
					if toward.Magnitude > 4 then
						shove(foe, toward.Unit * def.pull * 3 + toward.Unit:Cross(Vector3.yAxis) * 14 + Vector3.new(0, 6, 0))
					end
				end
				if pulse == 0 then
					K.fireAll("ThornHit", c.character, c.id, foe)
				end
			end
		end)
	end
end

SHAPES.crescent = function(c)
	local def = c.def
	c.met = c.met or {} -- (shared with the second arc: GROW.rosewindcut)
	for _, foe in seen(c.root.Position, def.reach, c.player) do
		local er = K.enemyRoot(foe)
		-- a race's second arc spares a player the first one reached: two flinches a cast won duels by themselves
		local spared = c.curve and c.met[foe] and Players:GetPlayerFromCharacter(foe)
		if er and not spared and K.inFront(c.root, er.Position, def.arc) then
			c.met[foe] = true
			local weak = foe:GetAttribute("Stunned") or foe:GetAttribute("Broken") or (foe:GetAttribute("Posture") or 0) >= (foe:GetAttribute("MaxPosture") or math.huge) * 0.7
			hit(c.player, c.character, c.id, foe, def.damage * c.scale * (if weak then def.weak else 1), def.posture, { stun = 0.35, c = c, final = true })
		end
	end
end

----- Support -----
local function until_(seconds: number): number
	return workspace:GetServerTimeNow() + seconds
end

SHAPES.mend = function(c)
	local def = c.def
	-- a friend under your aim, else yourself
	local who = c.character
	local best = def.range
	for _, other in friendsAround(c.target, 6, c.player) do
		local r = other:FindFirstChild("HumanoidRootPart")
		if other ~= c.character and r and (r.Position - c.root.Position).Magnitude <= best then
			who, best = other, (r.Position - c.root.Position).Magnitude
		end
	end
	K.fireAll("ThornLand", c.character, c.id, who)
	local ticks = 6
	for k = 1, ticks do
		task.delay(k * def.over / ticks, function()
			heal(who, def.heal / ticks * Lineage.mod(c.player, "flaskHeal"))
		end)
	end
end

local function field(c, radius: number, lasts: number, every: number, frac: number)
	local at = c.root.Position
	for k = 1, math.floor(lasts / every) do
		task.delay(k * every, function()
			-- (a race's ward heals the thorn's PvP share while its caster fights a player)
			local k2 = if c.curve and Lineage.inPvp(c.player) then Lineage.PVP_THORN else 1
			for _, who in friendsAround(at, radius, c.player) do
				heal(who, frac * k2)
			end
		end)
	end
	return at
end

SHAPES.bloom = function(c)
	field(c, c.def.radius, c.def.lasts, c.def.every, c.def.heal)
end

SHAPES.sigil = function(c)
	local at = field(c, c.def.radius, c.def.lasts, c.def.every, c.def.heal)
	for _, who in friendsAround(at, c.def.radius, c.player) do
		who:SetAttribute("WardedUntil", until_(c.def.lasts))
	end
end

SHAPES.guard = function(c)
	local def = c.def
	local look = c.dir
	local at = c.root.Position + look * 4
	local wall = Instance.new("Part")
	wall.Name = "Thornguard"
	wall.Anchored = true
	wall.CanCollide = true
	wall.CanQuery = true
	wall.Transparency = 1
	wall.Size = Vector3.new(def.width, def.height, 1.6)
	wall.CFrame = CFrame.lookAt(at, at + look) * CFrame.new(0, def.height / 2 - 2.5, 0)
	wall.Parent = workspace
	game:GetService("Debris"):AddItem(wall, def.lasts)
	c.character:SetAttribute("GuardUntil", until_(def.lasts))
	c.character:SetAttribute("GuardAt", at)
	c.character:SetAttribute("GuardDir", look)
	c.character:SetAttribute("GuardWidth", def.width)
end

SHAPES.ward = function(c)
	for _, who in friendsAround(c.root.Position, c.def.radius, c.player) do
		who:SetAttribute("RootedUntil", until_(c.def.lasts))
		K.fireAll("ThornLand", c.character, c.id, who)
	end
end

SHAPES.graft = function(c)
	local best, bestD = nil, c.def.range
	for _, p in Players:GetPlayers() do
		local other = p.Character
		local r = other and other:FindFirstChild("HumanoidRootPart")
		if other and other ~= c.character and r and other:GetAttribute("Downed") then
			local d = (r.Position - c.root.Position).Magnitude
			if d <= bestD then
				best, bestD = other, d
			end
		end
	end
	if best and K.downed then
		K.fireAll("ThornLand", c.character, c.id, best)
		K.downed.revive(best)
		best:SetAttribute("GraftScars", (best:GetAttribute("GraftScars") or 0) + 1)
	end
end

SHAPES.tether = function(c)
	local best, bestD = nil, c.def.range
	for _, p in Players:GetPlayers() do
		local other = p.Character
		local r = other and other:FindFirstChild("HumanoidRootPart")
		if other and other ~= c.character and r then
			local d = (r.Position - c.root.Position).Magnitude
			if d <= bestD then
				best, bestD = p, d
			end
		end
	end
	if best then
		for _, who in { c.player, best } do
			who:SetAttribute("TetherUntil", until_(c.def.lasts))
		end
		K.fireAll("ThornLand", c.character, c.id, best.Character)
	end
end

SHAPES.mantle = function(c)
	c.character:SetAttribute("MantleUntil", until_(c.def.lasts))
end

----- Growth: what the four become (Thorn.GROWTH) -----
-- (pass 23) a Nature's weight on a power's blows, and on what it grows into (as)
local function weigh(def, nature)
	if not nature or (nature.power or 1) == 1 then
		return def
	end
	local d = table.clone(def)
	for _, k in { "damage", "posture" } do
		local v = d[k]
		if type(v) == "number" then
			d[k] = v * nature.power
		elseif type(v) == "table" then
			local t = {}
			for i, x in v do
				t[i] = x * nature.power
			end
			d[k] = t
		end
	end
	return d
end
local function as(c, id: string, over: { [string]: any }?)
	local def = weigh(Thorn.formed(Thorn.ABILITIES[id], c.star, c.curve), Thorn.natureOf(c.character, c.player))
	if over then
		def = table.clone(def)
		for k, v in over do
			def[k] = v
		end
	end
	local c2 = table.clone(c)
	c2.def = def
	return c2
end
local GROW = {}
GROW.thornlash = function(c)
	if c.grown.storm and c.chain >= c.def.chain then
		SHAPES.storm(as(c, "thornstorm", { pulses = 5 }))
	end
end
GROW.briarvolley = function(c)
	if c.grown.twice then
		task.delay(0.3, function()
			local _, _, at = K.body(c.player)
			if at then
				local c2 = table.clone(c)
				c2.root = at
				SHAPES.volley(c2)
			end
		end)
	end
end
GROW.spearroot = function(c)
	if c.grown.snare then
		SHAPES.snare(as(c, "bramblesnare"))
	end
	if c.grown.quake then
		local run = (c.target - c.root.Position) * Vector3.new(1, 0, 1)
		SHAPES.quake(as(c, "rootquake", { length = math.max(8, run.Magnitude) }))
	end
	if c.grown.nova then
		local c2 = as(c, "thornnova")
		c2.root = { Position = c.target }
		SHAPES.nova(c2)
	end
end
GROW.bramblesnare = function(c)
	if c.grown.quake then
		local run = (c.target - c.root.Position) * Vector3.new(1, 0, 1)
		SHAPES.quake(as(c, "rootquake", { length = math.max(8, run.Magnitude) }))
	end
end
GROW.rosewindcut = function(c)
	if c.grown.back then
		task.delay(0.16, function()
			local _, _, at = K.body(c.player)
			if at then
				local c2 = table.clone(c)
				c2.root = at
				SHAPES.crescent(c2)
			end
		end)
	end
	if c.grown.furrow then
		for _, foe in seen(c.root.Position, c.def.reach, c.player) do
			local er = K.enemyRoot(foe)
			if er and K.inFront(c.root, er.Position, c.def.arc) then
				bleed(c.player, foe, { ticks = 4, damage = 4, every = 0.5 }, c.scale * c.form.power)
			end
		end
	end
end
GROW.mend = function(c)
	if c.grown.graft then
		SHAPES.graft(as(c, "lifegraft"))
	end
	if c.grown.wide then
		for _, who in friendsAround(c.target, 10 * c.form.reach, c.player) do
			if who ~= c.character then
				for k = 1, 4 do
					task.delay(k * 0.5, function()
						heal(who, c.def.heal / 6)
					end)
				end
			end
		end
	end
end
GROW.bloom = function(c)
	if c.grown.ward then
		SHAPES.ward(as(c, "rootward", { radius = c.def.radius, lasts = c.def.lasts }))
	end
	if c.grown.tether then
		for _, who in friendsAround(c.root.Position, c.def.radius, c.player) do
			local p = Players:GetPlayerFromCharacter(who)
			if p then
				p:SetAttribute("TetherUntil", until_(c.def.lasts))
			end
		end
	end
end
GROW.thornguard = function(c)
	if c.grown.ward then
		SHAPES.ward(as(c, "rootward"))
	end
	if c.grown.mantle then
		c.character:SetAttribute("MantleUntil", until_(4 + c.form.index))
	end
end
GROW.heraldicward = function(c)
	if c.grown.ward then
		SHAPES.ward(as(c, "rootward", { radius = c.def.radius, lasts = c.def.lasts }))
	end
end

-- (pass 23) the Rootward's wide growth (the Anvil Root grows as it): it reaches everyone in sight, not just near
GROW.rootward = function(c)
	if c.grown.wide then
		SHAPES.ward(as(c, "rootward", { radius = math.max(40, c.def.radius * 3), lasts = c.def.lasts }))
	end
end

----- The cast -----
function ThornServer.cast(player: Player, s, character: Model, root: BasePart, id: any, aim: any, way: any)
	local def = typeof(id) == "string" and Thorn.rowOf(player, id)
	if not def or not SHAPES[def.shape] or typeof(aim) ~= "Vector3" or aim ~= aim or not slotted(player, id) then
		return
	end
	local star = player:GetAttribute("Star") or 0
	local race = Line.gate(player) -- (nil: the Rootfather's Line, every power on the full curve)
	if not Thorn.known(id, originOf(character, player), race) then
		return
	end
	-- (in the form your Star has grown it into: its numbers, its traits, what it has grown into; a race on the
	-- player curve, race_lineage_plan 8.2)
	local curve = if race then "player" else nil
	def = Thorn.formed(def, star, curve)
	local form, grown = Thorn.curved(star, curve), Thorn.grown(id, star, curve)
	-- (pass 23) your Nature's weight: the Ironbriar hits harder, the Blackthorn lighter
	local nature = Thorn.natureOf(character, player)
	def = weigh(def, nature)
	if grown.circle then
		def = table.clone(def)
		def.arc = 360 -- (the cut all the way round)
	end
	if character:GetAttribute("NoThorn") then
		return -- (a Wall of pure strength: the Burden)
	end
	-- sheathed = no attacks (contract rule 7); support and agility stay yours
	if def.kind == "offense" then
		if character:GetAttribute("Sheathed") then
			return
		end
		character:SetAttribute("SpawnGrace", nil)
	end
	local now = clock()
	s.thorn = s.thorn or {}
	local st = s.thorn
	local key = "thorn:" .. id
	local cool = (nature and nature.cool) or 1 -- (pass 23: the Nature's speed)
	local rest, spare = Thorn.rest(player, def.cooldown * cool)
	if now < (s.cooldowns[key] or 0) - spare - LATENCY then
		return
	end
	-- the lash's chain: the next crack within a breath of the last, three to a chain
	local chain = 1
	if def.chain then
		if st.lashAt and now - st.lashAt < 1.25 and (st.lashIx or 0) < def.chain then
			chain = (st.lashIx or 0) + 1
		end
		st.lashAt, st.lashIx = now, chain
	end
	local cost = ThornServer.cost(player, def)
	-- (a heal is never paid in blood: overdraw on it would heal for free)
	if not Lineage.afford(player, cost, def.heal ~= nil) then
		return
	end
	if def.chain and chain >= def.chain then
		rest = Thorn.rest(player, def.chainCooldown * cool)
	end
	s.cooldowns[key] = (if spare > 0 then math.max(now, s.cooldowns[key] or 0) else now) + rest
	Lineage.spend(player, cost, def.heal ~= nil) -- (pass 26: past an empty pool, the body pays)
	Progress.cast(player, id, def) -- (a bank in a fight: P1 counters)
	local from = root.Position + root.CFrame.LookVector * 1.2 + Vector3.new(0, 1.1, 0)
	local dir = (aim - from) * Vector3.new(1, 0, 1)
	dir = if dir.Magnitude > 0.5 then dir.Unit else (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local target = aim
	if def.range then
		local off = (aim - root.Position) * Vector3.new(1, 0, 1)
		if off.Magnitude > def.range then
			off = off.Unit * def.range
		end
		-- (no higher or lower than the range reaches, and never past a wall in the way)
		local rise = math.clamp(aim.Y - root.Position.Y, -def.range, def.range)
		local want = root.Position + off + Vector3.new(0, rise, 0)
		local skip = CollectionService:GetTagged("DemoEnemy")
		for _, other in Players:GetPlayers() do
			if other.Character then
				table.insert(skip, other.Character)
			end
		end
		sightParams.FilterDescendantsInstances = skip
		local wall = workspace:Raycast(from, want - from, sightParams)
		if wall then
			want = wall.Position - (want - from).Unit * 1.5
		end
		target = K.groundAt(want)
	end
	if def.shape == "mine" and (aim - root.Position).Magnitude > def.range then
		target = K.groundAt(root.Position + dir * 2)
	end
	-- (the way it left the body: only drawn, so only checked against the power's own list)
	local ways = Thorn.VARIANTS[id]
	way = if typeof(way) == "string" and ways and table.find(ways, way) then way else nil
	K.fireAll("Thorn", character, id, from, dir, target, chain, way)
	if character:GetAttribute("MantleUntil") and def.kind == "offense" then
		character:SetAttribute("MantleUntil", nil) -- (Greenmantle breaks when you strike)
	end
	local scale = Lineage.vitalsOf(player).thornDamage
	task.delay(def.windup, function()
		local _, _, at = K.body(player)
		if not at then
			return
		end
		local c = { player = player, character = character, root = at, id = id, def = def, from = from, dir = dir, target = target, scale = scale, chain = chain, form = form, grown = grown, star = star, curve = curve }
		SHAPES[def.shape](c)
		local grow = GROW[id] or (def.growAs and GROW[def.growAs]) -- (pass 23: a signature grows as the power it's built on)
		if grow then
			grow(c)
		end
	end)
end

----- What a blow does to a body the thorn is guarding -----
-- (Combat.strikePlayer asks before a blow lands) "blocked" if a Thornguard wall stands between, else
-- the share of the damage that gets through (a Heraldic Ward or a Rootward takes some off)
function ThornServer.guard(character: Model, attacker: Model): (string?, number)
	local t = workspace:GetServerTimeNow()
	local from = attacker:FindFirstChild("HumanoidRootPart")
	if from and (character:GetAttribute("GuardUntil") or 0) > t then
		local at, look, width = character:GetAttribute("GuardAt"), character:GetAttribute("GuardDir"), character:GetAttribute("GuardWidth") or 10
		if typeof(at) == "Vector3" and typeof(look) == "Vector3" then
			-- only when the wall truly stands between: attacker in front of it, you behind it, and the line
			-- between you crossing the wall itself (not the endless plane through it)
			local me = character:FindFirstChild("HumanoidRootPart")
			local a = (from.Position - at) * Vector3.new(1, 0, 1)
			local b = me and (me.Position - at) * Vector3.new(1, 0, 1)
			local da, db = a:Dot(look), b and b:Dot(look)
			if b and da > -0.5 and db < 0.5 and da - db > 0.1 then
				local cross = a + (b - a) * math.clamp((da + 0.5) / (da - db), 0, 1)
				if math.abs(cross:Dot(look:Cross(Vector3.yAxis))) <= width / 2 + 1 then
					return "blocked", 0
				end
			end
		end
	end
	local share = 1
	-- (a race's ward against another player keeps only the thorn's PvP share of its cut)
	local me = Players:GetPlayerFromCharacter(character)
	local k = if me and Line.gate(me) and Players:GetPlayerFromCharacter(attacker) then Lineage.PVP_THORN else 1
	if (character:GetAttribute("WardedUntil") or 0) > t then
		share *= 1 - 0.25 * k
	end
	if (character:GetAttribute("RootedUntil") or 0) > t then
		share *= 1 - 0.2 * k
	end
	return nil, share
end

-- (pass 26) ROOTED DROP's landing (bible 12.3): the client's "slam" (Combat's Agile) strikes here. Every foe round where
-- you came down is struck, its guard shaken and thrown back; the Ironbriar's the heaviest (its Nature's power)
local DROP = { radius = 10, damage = 16, posture = 30, knockback = 38, stun = 0.7, rest = 2.5, near = 9, lasts = 3.5 }
-- the client's "drop" (Combat's Agile): a drop begun high enough off the ground is the only thing a slam may end
function ThornServer.dropStart(s, root: BasePart)
	s.thorn = s.thorn or {}
	s.thorn.dropAt = if root.Position.Y - K.groundAt(root.Position).Y > 6 then clock() else nil
	s.thorn.dropY = root.Position.Y
end
function ThornServer.slam(player: Player, s, character: Model, root: BasePart, at: Vector3)
	-- (at -120 studs/s the server's copy of the root trails the landing by 20+ studs: near is judged flat, and
	-- the point must lie under the root and on the ground)
	local flatOff = (at - root.Position) * Vector3.new(1, 0, 1)
	if at ~= at or flatOff.Magnitude > DROP.near or at.Y > root.Position.Y or at.Y - K.groundAt(at).Y > 4 or character:GetAttribute("NoThorn") then
		return
	end
	if not Thorn.known("rooteddrop", originOf(character, player), Line.gate(player)) then
		return
	end
	s.thorn = s.thorn or {}
	local now = clock()
	local began = s.thorn.dropAt
	s.thorn.dropAt = nil -- (one slam to each drop)
	-- (a slam ends a real fall: the body came down from where the drop began, and it took a moment)
	local fell = (s.thorn.dropY or -math.huge) - (at.Y + 3)
	if not began or now - began > DROP.lasts or now - began < 0.15 or fell < 4 or now < (s.thorn.slamAt or 0) then
		return
	end
	s.thorn.slamAt = now + DROP.rest
	character:SetAttribute("SpawnGrace", nil) -- (a blow: it ends the grace like any other)
	local nature = Thorn.natureOf(character, player)
	local power = (nature and nature.power) or 1
	local scale = Lineage.vitalsOf(player).thornDamage * power
	for _, foe in seen(at, DROP.radius * power, player) do
		K.enemies.damage(foe, DROP.damage * scale, DROP.posture * power, player, { heavy = true, art = "rooteddrop", knockback = DROP.knockback * power, stun = DROP.stun })
	end
end

return ThornServer
