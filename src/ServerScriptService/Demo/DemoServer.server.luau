--!strict
-- DemoServer
-- Runs the emb testing grounds: builds every body as R6 (whatever the game's avatar setting says), raises
-- players at the TestingGrounds spawn with every thorn power and Art open (the Star from the dev panel), and
-- brings the dead back. Look, sword style, thorn Nature, settings and loadout are saved (Profile). Origins are
-- parked (DemoConfig.ORIGINS_ON): a player's Origin only picks the clothes, and is never shown.
-- A character not made yet (no save, or a reset) wakes in the hall (workspace.Hall) instead, held on its Dais while
-- DemoClient.Hall makes it; HallDone saves it (made) and sends the body to the TestingGrounds. Reset (DemoClient.Menu)
-- wipes the save and sends you back to the hall.
-- Container: ServerScriptService.Demo

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo.DemoConfig)
-- (perf) the clips' KeyframeSequences (~274k instances, ~1 GB in every client) go to ServerStorage before anyone
-- joins: every clip plays from its published id (DemoConfig.ANIM_IDS). Clients get only the footstep times (the
-- Demo.Footsteps StringValue, Controller's stepsOf). Studio with workspace AnimLocal keeps them, for the local preview
do
	local folder = Demo:FindFirstChild("Animations")
	if folder and not (RunService:IsStudio() and workspace:GetAttribute("AnimLocal")) then
		local steps = {}
		local okBake, why = pcall(function() -- (a failed bake must never stop DemoServer: no body would spawn)
		for _, seq in folder:GetChildren() do
			if seq:IsA("KeyframeSequence") then
				local list = {}
				for _, kf in seq:GetKeyframes() do
					for _, m in (kf :: Keyframe):GetMarkers() do
						if m.Name == "Footstep" then
							table.insert(list, { m:GetAttribute("At") or (kf :: Keyframe).Time, (m :: KeyframeMarker).Value })
						end
					end
				end
				if #list > 0 then
					steps[seq.Name] = list
				end
			end
		end
		end)
		if not okBake then
			warn("[Demo] footstep bake failed: " .. tostring(why))
		end
		local baked = Instance.new("StringValue") -- (not an attribute: attribute strings are capped)
		baked.Name = "Footsteps"
		baked.Value = game:GetService("HttpService"):JSONEncode(steps)
		baked.Parent = Demo
		if RunService:IsStudio() then -- (Studio only: RegisterKeyframeSequence, the dev tools and NPC preview read them)
			folder.Name = "DemoAnimations"
			folder.Parent = game:GetService("ServerStorage")
		else
			folder:Destroy() -- (live: every clip plays from its published id; ~274k instances off the server)
		end
	end
end
local clock = DemoConfig.clock -- (SA 2.1: time() on SA, os.clock on the old path)
local Outfit = require(Demo.Outfit)
local Thorn = require(Demo:WaitForChild("Thorn"))
local Lineage = require(Demo:WaitForChild("Lineage"))
local Rolls = require(Demo:WaitForChild("Rolls"))

local modules = script.Parent
local Profile = require(modules.Profile)
local Combat = require(modules.Combat)
local Enemies = require(modules.Enemies)
local Folk = require(modules.Folk)
local Downed = require(modules.Downed)
local Missiles = require(modules.Missiles)
local Thornsight = require(modules.Thornsight)
local Progress = require(modules.Progress)
local Walls = require(modules.Walls)
local AI = require(modules.AI)
local Line = require(modules.Line)
local RollServer = require(modules.RollServer)
local SwordPath = require(modules.SwordPath)
local Weave = require(modules:WaitForChild("Weave")) -- (the server Weave: SetWeave, Study, the Grimoire read)
local STARTED = clock()

-- we spawn bodies ourselves, always as R6
Players.CharacterAutoLoads = false

----- Remotes -----
local remotes = Demo:FindFirstChild("Remotes") or Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = Demo
local function remote(className: string, name: string): any
	local existing = remotes:FindFirstChild(name)
	if existing then
		return existing
	end
	local made = Instance.new(className)
	made.Name = name
	made.Parent = remotes
	return made
end
local request = remote("RemoteFunction", "Request") :: RemoteFunction
local combatEvent = remote("RemoteEvent", "Combat") :: RemoteEvent
local fx = remote("RemoteEvent", "Fx") :: RemoteEvent
if DemoConfig.SA then
	Combat.fxU = remote("UnreliableRemoteEvent", "FxU") -- (SA7: cosmetics only, spec 7)
	-- (SA animation replication, 2026-12-06) a client's own tracks never leave it on SA: DemoClient.AnimMirror sends its
	-- Animator's set here, and the others play it. Cosmetic only (never read for a hit); checked, capped at 60 a second
	local animRemote = remote("RemoteEvent", "Anim") :: RemoteEvent
	local animRate = setmetatable({}, { __mode = "k" }) :: any
	local function num(v: any, lo: number, hi: number): number?
		return if typeof(v) == "number" and v == v then math.clamp(v, lo, hi) else nil
	end
	animRemote.OnServerEvent:Connect(function(player, stamp, list)
		local character = player.Character
		local now = clock()
		local r = animRate[player]
		if not r or now - r.t >= 1 then
			r = { t = now, n = 0 }
			animRate[player] = r
		end
		r.n += 1
		stamp = num(stamp, 0, math.huge)
		if r.n > 60 or not character or not stamp or typeof(list) ~= "table" or #list > 12 then
			return
		end
		local clean = {}
		for i = 1, #list do -- (by index: # counts only the array part, so a keyed table would slip past the 12 cap)
			local e = list[i]
			if typeof(e) ~= "table" or typeof(e[1]) ~= "string" or #e[1] > 20 or not string.match(e[1], "^%d+$") or typeof(e[5]) ~= "boolean" then
				return
			end
			local tp, speed, weight, pri = num(e[2], 0, 600), num(e[3], -10, 10), num(e[4], 0, 10), num(e[6], 0, 1000)
			if not (tp and speed and weight and pri) then
				return
			end
			table.insert(clean, { e[1], tp, speed, weight, e[5], math.floor(pri), e[7] == true })
		end
		stamp = math.min(stamp, workspace:GetServerTimeNow()) -- (never ahead of now: a stamp in the future would freeze the tracks)
		for _, other in Players:GetPlayers() do
			if other ~= player then
				animRemote:FireClient(other, character, stamp, clean)
			end
		end
	end)
end

Combat.fx = fx
-- stones thrown at players, and the Slingpells that throw them
Missiles.fx = fx
Missiles.combat = Combat
Missiles.init()
Enemies.downed = Downed -- (a backstab downs its man; the grip finishes him)
Combat.enemies = Enemies
Enemies.fx = fx
Enemies.combat = Combat
Downed.fx = fx
Combat.downed = Downed
Progress.fx = fx
Walls.fx = fx
Walls.init()
Combat.onParried = function(player: Player, attacker: Model)
	Walls.parried(player, attacker)
	Progress.sword(player, "parries", attacker, Enemies.of(attacker)) -- (the sword's counter: only the perfect parry, never a held block)
end
-- beaten down: the rest come and finish what they started
Combat.onDowned = function(player: Player, attacker: Model)
	Enemies.finishOff(player, attacker)
end

----- Realm vitals (progression_plan 4.1, 6.4) -----
-- the realm's blood pool on a player (Lineage.emberScale over DemoConfig's base). In a PvP fight (a player's blow
-- given or taken in the last PVP_HOLD s) the realms' edge is held to Lineage.PVP_CAP
local PVP_HOLD = 20
local function applyVitals(player: Player)
	local max = math.floor(DemoConfig.EMBER.max * Lineage.emberScale(player:GetAttribute("Star") or 0, Lineage.inPvp(player)) * Lineage.mod(player, "emberMax"))
	player:SetAttribute("EmberMax", max)
	local now = player:GetAttribute("Ember")
	if typeof(now) == "number" and now > max then
		player:SetAttribute("Ember", max)
	end
end
local function pvpOver(player: Player)
	if not player.Parent then
		return
	end
	local left = (player:GetAttribute("PvpEnd") or 0) - workspace:GetServerTimeNow()
	if left > 0 then
		task.delay(left + 0.1, pvpOver, player)
	else
		player:SetAttribute("PvpEnd", nil)
		applyVitals(player)
	end
end
-- every blow on a player passes Combat.strikePlayer; one from a player's body marks both sides (called there, past grace)
-- shortcut: any player blow counts as PvP until the opt-in flag (plan 6.4) is decided; then read the flag here
-- shortcut: the cap starts at the first blow, so Ember over it (a realm's 30) can be spent on casts before that;
-- owner call: also mark PvpEnd when a cast or swing starts with another player in reach, if it matters
Combat.markPvp = function(victim: Player, by: Player)
	for _, p in { victim, by } do
		local fresh = not Lineage.inPvp(p)
		p:SetAttribute("PvpEnd", workspace:GetServerTimeNow() + PVP_HOLD)
		if fresh then
			applyVitals(p)
			task.delay(PVP_HOLD + 0.1, pvpOver, p)
		end
	end
	if DemoConfig.SA then
		Combat.duel(victim, by, PVP_HOLD) -- (SA7: both clients predict each other while the mark holds)
	end
end

----- Places -----
-- the TestingGrounds spawn (a SpawnLocation in or beside workspace.TestingGrounds)
local function spawnCFrame(): CFrame
	local grounds = workspace:FindFirstChild("TestingGrounds")
	local spawn = (grounds and grounds:FindFirstChildWhichIsA("SpawnLocation", true)) or workspace:FindFirstChildWhichIsA("SpawnLocation")
	if spawn then
		return spawn.CFrame * CFrame.new(0, 3.3, 0)
	end
	warn("[Demo] no SpawnLocation by the TestingGrounds; spawning at the world origin")
	return CFrame.new(0, 10, 0)
end

-- the spot stood on whatever's under it: a body mustn't hover or sink
local function onGround(at: CFrame): CFrame
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local skip = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(skip, other.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(at.Position + Vector3.new(0, 0.5, 0), Vector3.new(0, -20, 0), params)
	return if hit then at + Vector3.new(0, hit.Position.Y + 3 - at.Position.Y, 0) else at
end

----- Origin, Star, Arts and the thorn (contract rule 5: everything is open) -----
local function originOf(player: Player): string
	local o = player:GetAttribute("Origin")
	return if typeof(o) == "string" and DemoConfig.ORIGINS[o] then o else "blade"
end

-- what a player picks beyond the clothes: the sword style (DemoConfig.STYLES) and the thorn's Nature (Thorn.NATURE,
-- its colour). Each lives on the player and their body as an attribute, and in the save (data.style, data.thorn).
local PICKS: { [string]: { field: string, from: any, default: string } } = {
	Style = { field = "style", from = DemoConfig.STYLES, default = "blade" },
	Nature = { field = "thorn", from = Thorn.NATURE, default = "noble" },
}
local function pick(player: Player, attr: string, value: any): boolean
	local p = PICKS[attr]
	if not p or typeof(value) ~= "string" or not p.from[value] then
		return false
	end
	player:SetAttribute(attr, value)
	if player.Character then
		player.Character:SetAttribute(attr, value)
	end
	local data: any = Profile.get(player)
	if data and data[p.field] ~= value then
		data[p.field] = value
		Profile.save(player)
	end
	return true
end

-- the loadout as it stands (Art1 and the thorn slots; Art 2 is the ancestor Echo's key, data.line.echo) into the profile; saved when it changed
local function remember(player: Player)
	local data = Profile.get(player)
	if not data or player:GetAttribute("InTrial") then
		return -- (a Wall's kit is never yours to keep: the save holds what you wake to)
	end
	local changed = false
	-- (an empty slot is written empty too: a v2 save's slots and arts outside the race go, race_lineage_plan 4.1)
	local art = player:GetAttribute("Art1")
	if data.arts[1] ~= art or data.arts[2] ~= nil then
		data.arts = { art }
		changed = true
	end
	for _, bank in Thorn.BANKS do
		for k = 1, #Thorn.KEYS do
			local attr = Thorn.slotAttr(bank, k)
			local id = player:GetAttribute(attr)
			id = if typeof(id) == "string" then id else nil
			if data.slots[attr] ~= id then
				data.slots[attr] = id
				changed = true
			end
		end
	end
	if changed then
		Profile.save(player)
	end
end

-- the saved loadout back on the player (readyArts and readyThorn check it)
local function savedLoadout(player: Player, data: any)
	if typeof(data.arts[1]) == "string" then
		player:SetAttribute("Art1", data.arts[1])
	end
	for attr, id in data.slots do
		if typeof(attr) == "string" and typeof(id) == "string" and string.match(attr, "^Thorn_[OS][1-9]$") then
			player:SetAttribute(attr, id)
		end
	end
end

-- the readied art lives on the player as Art1: kept if known (the save puts it back), else the first known
local function readyArts(player: Player, fresh: boolean?)
	local known = DemoConfig.knownArts(originOf(player), Line.gate(player)) -- (a race: its one Art, in Art 1)
	if fresh or not table.find(known, player:GetAttribute("Art1")) then
		player:SetAttribute("Art1", known[1])
	end
end

-- four of each bank (Thorn_O1..O4 offense, Thorn_S1..S4 support): the origin's own four, unless a known power
-- was set there (`fresh`: back to the origin's four). A race (race_lineage_plan 4.1): its one power, in the first
-- slot of its bank, and nothing else (inside a Wall the kit's one power, the same way)
local function readyThorn(player: Player, fresh: boolean?)
	if not Thorn.banksOpen(player) then -- (owner 12-08: no Thorn or Bloom bank on the magic path; remember() then empties the save's slots)
		for _, bank in Thorn.BANKS do
			for k = 1, #Thorn.KEYS do
				player:SetAttribute(Thorn.slotAttr(bank, k), nil)
			end
		end
		return
	end
	local origin = originOf(player)
	local race = Line.gate(player)
	if race then
		local power = if race == Thorn.WALL then Thorn.WALL_POWER else Rolls.BY.race[race].power
		local first = Thorn.slotAttr(Thorn.ABILITIES[power].kind, 1)
		for _, bank in Thorn.BANKS do
			for k = 1, #Thorn.KEYS do
				local attr = Thorn.slotAttr(bank, k)
				player:SetAttribute(attr, if attr == first then power else nil)
			end
		end
		return
	end
	local set = Thorn.SET[origin] or Thorn.SET.default
	for _, bank in Thorn.BANKS do
		for k = 1, #Thorn.KEYS do
			local attr = Thorn.slotAttr(bank, k)
			local id = player:GetAttribute(attr)
			if fresh or typeof(id) ~= "string" or not Thorn.known(id, origin) then
				player:SetAttribute(attr, set[bank][k])
			end
		end
	end
end

-- a power into a slot: it swaps with whatever held it before
local function setThorn(player: Player, payload: any): boolean
	if typeof(payload) ~= "table" or not Thorn.banksOpen(player) then -- (owner 12-08: a magician has no thorn slot to fill)
		return false
	end
	local bank, slot, id = payload.bank, payload.slot, payload.id
	if not table.find(Thorn.BANKS, bank) or typeof(slot) ~= "number" or slot < 1 or slot > #Thorn.KEYS or slot ~= math.floor(slot) then
		return false
	end
	local def = if typeof(id) == "string" then Thorn.ABILITIES[id] else nil
	if not def or def.kind ~= bank or not Thorn.known(id, originOf(player), Line.gate(player)) then
		return false
	end
	local here = Thorn.slotAttr(bank, slot)
	for k = 1, #Thorn.KEYS do
		local attr = Thorn.slotAttr(bank, k)
		if attr ~= here and player:GetAttribute(attr) == id then
			player:SetAttribute(attr, player:GetAttribute(here))
		end
	end
	player:SetAttribute(here, id)
	return true
end

----- Bodies -----
local function buildBody(player: Player?): Model
	-- StarterPlayer.StarterCharacter is the body everyone wakes in: edit it head to toe in Studio
	local template = game:GetService("StarterPlayer"):FindFirstChild("StarterCharacter")
	if template and template:IsA("Model") and template:FindFirstChildOfClass("Humanoid") then
		local body = template:Clone()
		body.Name = if player then player.Name else "Body"
		-- bodies are placed by their root (PivotTo): a Head pivot sinks them 1.5 studs into the floor
		body.PrimaryPart = body:FindFirstChild("HumanoidRootPart") :: BasePart
		return body
	end
	local ok, description = pcall(function()
		return Players:GetHumanoidDescriptionFromUserId(math.max(1, if player then player.UserId else 1))
	end)
	local desc: HumanoidDescription = if ok and description then description else Instance.new("HumanoidDescription")
	-- modern clothes and hats give way to the origin's outfit; hair and face stay yours
	desc.Shirt = 0
	desc.Pants = 0
	desc.GraphicTShirt = 0
	desc.HatAccessory = ""
	desc.FrontAccessory = ""
	desc.BackAccessory = ""
	desc.WaistAccessory = ""
	desc.ShouldersAccessory = ""
	desc.NeckAccessory = ""
	local body = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
	body.Name = if player then player.Name else "Body"
	return body
end

local deathHooks: { [Player]: RBXScriptConnection } = {}
-- each player's last body: on a leave the engine clears player.Character before PlayerRemoving runs
local bodies: { [Player]: Model } = {}

----- Permadeath (decisions.md "Permadeath rules") -----
-- A death (the body dies: killed, finished or bled out while down) outside a Wall and the hall: the first stains the
-- banner, the second with the banner wipes the save back to zero (Profile.wipe) and sends you to the hall. Down and
-- revived is no death. The dev panel turns it off for the whole server (the Demo folder's Permadeath attribute).
local OWNER = 398326308 -- (with Studio: who may switch permadeath or the banner)
Demo:SetAttribute("Permadeath", true)

-- the loadout and picks off the player, or remember() and onPlayer's restore would carry them over
local function clearLoadout(player: Player)
	player:SetAttribute("Origin", nil)
	for attr, p in PICKS do
		player:SetAttribute(attr, p.default)
	end
	player:SetAttribute("Art1", nil)
	for _, bank in Thorn.BANKS do
		for k = 1, #Thorn.KEYS do
			player:SetAttribute(Thorn.slotAttr(bank, k), nil)
		end
	end
end

-- the stain is told to its owner's client alone (decisions.md: UI only, the health banner). Never an attribute, value or
-- instance: those replicate to everyone
local function tellStain(player: Player)
	local data = Profile.get(player)
	if data then
		fx:FireClient(player, "Stain", data.death.banner)
	end
end

local counted: { [Model]: boolean } = setmetatable({} :: any, { __mode = "k" }) -- (not an attribute: others could read it)
-- one death of the player's body (spawnBody's Died, once per body): "stained", "end" or nil (nothing changes).
-- Only memory here, nothing yields: the caller writes it.
local function onDeath(player: Player, body: Model): string?
	local data = Profile.get(player)
	if not data or not Demo:GetAttribute("Permadeath") or counted[body] or Profile.closing() then
		return nil
	end
	if player:GetAttribute("InTrial") or Walls.inside(player) or player:GetAttribute("InHall") then
		return nil -- (a Wall's pocket is a mental world: Walls fails the try, nothing more)
	end
	counted[body] = true
	data.death.deaths += 1
	if data.death.banner then
		return "end"
	end
	data.death.banner = true
	tellStain(player)
	return "stained"
end

----- Race (race_lineage_plan 3, 4.1, 6.2): the kit a body carries -----
-- The race on the player's read-only mirrors (Race; Line while the owner wears his own kit), its Mod_ leans
-- (Rolls.mods: race and traits, clamped to the key caps) and the MaxHealth line on a body already standing. The
-- Line has no leans. Every gate reads Line.gate (the save), never these attributes.
local function applyRace(player: Player)
	local data: any = Profile.get(player)
	local gate = Line.worn(player) -- (a Wall puts the Mod_ keys to sleep in Lineage.mod, never here)
	local worn = data and data.line.race
	player:SetAttribute("Race", gate or (if worn and worn ~= "" then worn else Line.DEFAULT_RACE))
	player:SetAttribute("Line", if gate == nil then true else nil)
	local echo = data and data.line.echo
	player:SetAttribute("Echo", if Rolls.BY.echo[echo] then echo else nil) -- (the HUD's; Echoes reads the save)
	local mark = data and data.line.mark
	player:SetAttribute("Mark", if Rolls.BY.mark[mark] then mark else nil) -- (looks only: every screen draws the thorn in it)
	local traits = data and RollServer.awake(data) or {}
	if data and Line.path(player) == "magic" then -- (the Guise's test path counts)
		-- shortcut: Iron Wrists is the one twin trait; its magic clause (Weight spells) waits for P5, so on magic it sleeps. P5: a path argument on Rolls.mods
		traits = table.clone(traits)
		local at = table.find(traits, "ironwrists")
		if at then
			table.remove(traits, at)
		end
	end
	local mods = if gate then Rolls.mods(gate, traits) else {} -- (traits past the open slots sleep)
	for name in player:GetAttributes() do
		if string.sub(name, 1, 4) == "Mod_" and mods[string.sub(name, 5)] == nil then
			player:SetAttribute(name, nil)
		end
	end
	for key, v in mods do
		player:SetAttribute("Mod_" .. key, v)
	end
	-- (the grafts in open slots, for both sides' swings: Rolls.graftOn)
	local grafts = if data then RollServer.grafts(player, data) else {}
	for _, host in Rolls.GRAFT_HOSTS do
		player:SetAttribute("Graft_" .. host.key, grafts[host.key])
	end
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		local frac = hum.Health / hum.MaxHealth
		hum.MaxHealth = DemoConfig.PLAYER.maxHealth * Lineage.mod(player, "maxHealth")
		hum.Health = hum.MaxHealth * frac
	end
	-- (Spare Flask taken off: its extra flask goes with it. Put on, the flask comes at the next spawn)
	player:SetAttribute("Flasks", math.min(player:GetAttribute("Flasks") or 0, DemoConfig.PLAYER.flasks + Lineage.mod(player, "flasks")))
	applyVitals(player) -- (Mod_emberMax)
end

-- into a Wall and out of it (Walls, once InTrial has changed): the Wall's one kit, 100 health and the plain Ember pool, or
-- your own back from the save. Nothing here writes the save
Walls.rekit = function(player: Player)
	local data = Profile.get(player)
	if not data then
		return
	end
	applyRace(player)
	if not player:GetAttribute("InTrial") then
		savedLoadout(player, data)
	end
	readyArts(player)
	readyThorn(player)
end
Walls.remember = remember -- (Walls' leave writes the loadout it woke to)

-- the second death: the save to zero (written before the respawn), the player's mirrors with it
local function lineEnds(player: Player)
	Profile.wipe(player) -- (the fresh profile is in memory before this yields)
	tellStain(player)
	clearLoadout(player)
	Progress.mirror(player) -- (Star 0, no eyes: the fresh prog)
end

----- The title screen -----
-- a player who just joined still looks at the title: their body is held at the spawn under the grace, still and in nobody's
-- way, until the client says it has begun (Request "Begun"), they act, or TITLE s after the join. Once a join: nothing renews it
local TITLE = 120
local title: { [Player]: number } = {} -- the server time it ends at the latest
local PhysicsService = game:GetService("PhysicsService")
PhysicsService:RegisterCollisionGroup("Title")
PhysicsService:CollisionGroupSetCollidable("Title", "Default", false)
PhysicsService:CollisionGroupSetCollidable("Title", "Title", false)
local function hold(body: Model, on: boolean, ends: number)
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = on
	for _, d in body:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = if on then "Title" else "Default"
		end
	end
	body:SetAttribute("SpawnGrace", ends)
	body:SetAttribute("RespawnGrace", clock() + ends - workspace:GetServerTimeNow()) -- (nor do foes mark it)
end
local function begin(player: Player)
	local ends, body = title[player], player.Character
	title[player] = nil
	if ends and body and body:GetAttribute("Spawn") == "Live" and body:FindFirstChild("HumanoidRootPart") then
		hold(body, false, math.min(ends, workspace:GetServerTimeNow() + DemoConfig.PLAYER.spawnGrace))
		if not DemoConfig.SA then -- (SA: no client network ownership; the server owns every body)
			pcall(function()
				(body :: any).HumanoidRootPart:SetNetworkOwner(player)
			end)
		end
	end
end

local function spawnBody(player: Player)
	local data = Profile.get(player)
	if not data then
		return
	end
	applyRace(player)
	local origin = originOf(player)
	player:SetAttribute("Origin", origin)
	if player:GetAttribute("Star") == nil then
		player:SetAttribute("Star", 0)
	end
	if not data.choice or data.choice.origin ~= origin then
		data.choice = Outfit.default(origin)
	end
	local choice = Outfit.validate(data.choice) or Outfit.default(origin) -- (a save gone stale: its weapon since removed)
	data.choice = choice
	local old = player.Character
	if old then
		old:Destroy()
	end
	local body = buildBody(player)
	body:SetAttribute("Thorned", true)
	if DemoConfig.SA then
		-- (SA 2.1) the predicted fight state, on its own instance (the 64-attribute limit); FightSim writes it in the step
		local fight = Instance.new("Configuration")
		fight.Name = "Fight"
		fight.Parent = body
		local lock = Instance.new("ObjectValue") -- (SA6) the lock-on the step aims a spell at (Combat.step writes it)
		lock.Name = "Lock"
		lock.Parent = fight
		-- (SA4) the persistent movers the step drives (FightSim): no mover is made or destroyed inside the step
		local r = body:FindFirstChild("HumanoidRootPart") :: BasePart
		local moveAt = Instance.new("Attachment")
		moveAt.Name = "FightMoveAt"
		moveAt.Parent = r
		local lv = Instance.new("LinearVelocity")
		lv.Name = "FightMove"
		lv.Attachment0 = moveAt
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
		lv.LineDirection = Vector3.zAxis
		lv.MaxForce = 80000 -- (Controller push's force)
		lv.Enabled = false
		lv.Parent = r
		-- (SA movement port) the body's own moves (slide, vault, climb, lunge...): FightSim.applyGo sets it in the step
		local go = Instance.new("LinearVelocity")
		go.Name = "MoveGo"
		go.Attachment0 = moveAt
		go.RelativeTo = Enum.ActuatorRelativeTo.World
		go.PrimaryTangentAxis = Vector3.xAxis
		go.SecondaryTangentAxis = Vector3.zAxis
		go.MaxForce = 80000
		go.Enabled = false
		go.Parent = r
		local faceAt = Instance.new("Attachment")
		faceAt.Name = "DemoFaceAt"
		faceAt.Parent = r
		local face = Instance.new("AlignOrientation") -- (CameraRig's, made here: the step turns it, FightSim.face)
		face.Name = "DemoFace"
		face.Mode = Enum.OrientationAlignmentMode.OneAttachment
		face.Attachment0 = faceAt
		face.MaxTorque = math.huge
		face.MaxAngularVelocity = math.huge
		face.Enabled = false
		face.Parent = r
	end
	Outfit.dress(body, choice)
	for attr in PICKS do
		body:SetAttribute(attr, player:GetAttribute(attr))
	end
	applyVitals(player) -- (the realm's blood pool)
	player:SetAttribute("Ember", math.min(DemoConfig.EMBER.start, player:GetAttribute("EmberMax") or DemoConfig.EMBER.max))
	Outfit.arm(body, choice.weapon)
	Outfit.sheathe(body, true) -- every life starts with the blade put away; H draws it
	player:SetAttribute("Grimoire", if player:GetAttribute("Path") == "magic" then true else nil) -- (owner 12-07: a mage's book is always with them)
	local humanoid = body:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.MaxHealth = DemoConfig.PLAYER.maxHealth * Lineage.mod(player, "maxHealth") -- (the race's and traits' Mod_maxHealth)
	humanoid.Health = humanoid.MaxHealth
	humanoid.WalkSpeed = DemoConfig.PLAYER.walkSpeed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.BreakJointsOnDeath = false
	body:SetAttribute("Spawn", "Live")
	body:SetAttribute("Arrival", "Respawn")
	-- AgentQuick (DemoConfig.agentQuick): the hall's Confirm with the draft it opens on (hallDone), so straight out
	if not data.made and DemoConfig.agentQuick(player) then
		for attr in PICKS do
			pick(player, attr, player:GetAttribute(attr))
		end
		data.made = true
	end
	-- not made yet: the hall's dais, held still (Awake leaves a "Hall" body anchored)
	local hall = workspace:FindFirstChild("Hall")
	local dais = if not data.made and hall then hall:FindFirstChild("Dais") :: BasePart? else nil
	if dais then
		body:SetAttribute("Spawn", "Hall")
		root.Anchored = true
	end
	local at = if dais then CFrame.new(dais.Position + Vector3.new(0, dais.Size.X / 2 + 3, 0)) else onGround(spawnCFrame())
	body:PivotTo(at)
	-- with streaming on, the ground there loads before the body lands on it
	task.spawn(pcall, player.RequestStreamAroundAsync, player, at.Position, 5) -- (no wait: a yield here let a leave or a second spawn in before bodies[player] is set)
	-- a few breaths no blow can land (Combat.strikePlayer; the AI leaves it be): no camping the spawn
	body:SetAttribute("SpawnGrace", workspace:GetServerTimeNow() + DemoConfig.PLAYER.spawnGrace)
	if title[player] and not dais then
		hold(body, true, title[player])
	end
	body.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- (streaming: another player's body arrives whole; Cloak/Garment/SwordFx read its parts)
	body.Parent = workspace
	player.Character = body
	bodies[player] = body
	if not DemoConfig.SA then -- (SA: the server owns every body)
		pcall(function()
			root:SetNetworkOwner(player)
		end)
	end
	Combat.reset(player)
	readyArts(player)
	readyThorn(player)
	remember(player)
	-- last: the hall's screen opens on this, and reads the body, arts and slots now in place
	player:SetAttribute("InHall", if dais then true else nil)

	if deathHooks[player] then
		deathHooks[player]:Disconnect()
	end
	deathHooks[player] = humanoid.Died:Connect(function()
		-- the dead fall as ragdolls, and let go of anyone they carried
		Downed.drop(body)
		Downed.ragdoll(body)
		local kind = onDeath(player, body)
		fx:FireClient(player, "Died", kind)
		if kind == "stained" then
			Profile.flush(player)
		elseif kind == "end" then
			lineEnds(player)
		end
		task.delay(DemoConfig.PLAYER.respawnDelay + (if kind == "end" then 3 else 0), function()
			if player.Parent and player.Character == body then
				spawnBody(player)
			end
		end)
	end)
end

-- (SA4) the SA2 PostSimulation mirror (Fight -> character Posture/PostureMax/GuardBroken, Fight -> player Ember) is
-- gone: in SA4 Combat's state is still the truth and Combat.step writes Fight from it each step, so a copy back could
-- only undo a write made between the step and PostSimulation. It returns when Fight becomes the predicted truth.

----- The hall -----
-- the character as the hall's screen has it (DemoClient.Hall), each piece checked before it goes on: the look and
-- clothes, the weapon (a starter), the sword style and the thorn's Nature, the two Arts and the eight thorn slots.
-- A piece that fails is left as it was.
local hallAt: { [Player]: number } = setmetatable({} :: any, { __mode = "k" })
local hallBusy: { [Player]: boolean } = setmetatable({} :: any, { __mode = "k" })
local function hallSet(player: Player, draft: any): boolean
	local data: any = Profile.get(player)
	if not data or data.made or not player:GetAttribute("InHall") or typeof(draft) ~= "table" then
		return false
	end
	local now = clock()
	if now - (hallAt[player] or 0) < 0.1 then
		return false -- (too quick: the screen sends its latest again)
	end
	hallAt[player] = now
	local choice = Outfit.validate(draft.choice)
	local capeOk = false
	for _, c in DemoConfig.PLAYER_CAPES do
		capeOk = capeOk or (choice ~= nil and (choice.cloak or "None") == c[1])
	end
	if choice and capeOk and table.find(DemoConfig.WEAPON_IDS, choice.weapon) then
		player:SetAttribute("Origin", choice.origin) -- (internal: the clothes set, never shown)
		data.choice = choice
		local body = player.Character
		if body then
			Outfit.dress(body, choice)
			Outfit.arm(body, choice.weapon) -- (keeps it sheathed or drawn as it was)
		end
	end
	pick(player, "Style", draft.style)
	pick(player, "Nature", draft.nature)
	if typeof(draft.arts) == "table" then
		local known = DemoConfig.knownArts(originOf(player), Line.gate(player)) -- (a race: Art 1 is its own, readyArts)
		local a = draft.arts[1]
		if table.find(known, a) then
			player:SetAttribute("Art1", a)
		end
	end
	if typeof(draft.slots) == "table" then
		for _, bank in Thorn.BANKS do
			for k = 1, #Thorn.KEYS do
				local id = draft.slots[Thorn.slotAttr(bank, k)]
				if id ~= nil then
					setThorn(player, { bank = bank, slot = k, id = id })
				end
			end
		end
	end
	remember(player)
	Profile.save(player)
	return true
end

-- Confirm: the last draft on, the character made and written now, and out into the TestingGrounds
local function hallDone(player: Player, draft: any): boolean
	local data: any = Profile.get(player)
	if not data or not player:GetAttribute("InHall") or hallBusy[player] then
		return false
	end
	hallAt[player] = nil -- (the confirm itself is never too quick; hallBusy stops a second)
	if not hallSet(player, draft) then
		return false
	end
	hallBusy[player] = true
	data.made = true
	Profile.flush(player) -- (memory-only: nothing is written, and the hall lets you go all the same)
	hallBusy[player] = nil
	if player.Parent then
		spawnBody(player)
	end
	return true
end

-- Reset (the menu's, confirmed there): the save wiped, the loadout and picks back to nothing, and back to the hall to
-- make a new character. Never out of a fight (Walls.unrest, as resting), once a minute at most. true, or why not
local RESET_EVERY = 60
local resetAt: { [Player]: number } = setmetatable({} :: any, { __mode = "k" })
local function resetCharacter(player: Player): boolean | string
	local no = Walls.unrest(player)
	if no then
		return no
	end
	local hum = (player.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
	if hum.Health < hum.MaxHealth then
		return "Not while you are hurt. Rest at the brazier." -- (no free heal)
	end
	local now = clock()
	if now - (resetAt[player] or -RESET_EVERY) < RESET_EVERY then
		return "Once a minute at most."
	end
	resetAt[player] = now
	Profile.reset(player)
	clearLoadout(player)
	spawnBody(player) -- (made is false: the hall)
	Profile.flush(player) -- (last: nothing yields between the checks and the old body's end, so no blow slips in)
	return true
end

----- The bloodline spins (RollServer) -----
RollServer.fx = fx
Progress.onPass = RollServer.passed -- (a Wall's first clear and a new Eye give free Seeds)
-- a race worn from a spin or the Seedbed: its kit and leans on the body now, as the dev command does
RollServer.onWear = function(player: Player, layer: string)
	applyRace(player) -- (the traits' Mod_ keys; the Echo and Mark mirrors)
	if layer == "race" then
		readyArts(player, true)
		readyThorn(player, true)
		remember(player)
	end
end

----- Requests -----
local function sanitizeSettings(raw: any, current: any): any
	if typeof(raw) ~= "table" then
		return current
	end
	return {
		side = if raw.side == "Left" then "Left" else "Right",
		shake = raw.shake ~= false,
		music = if typeof(raw.music) == "number" and raw.music == raw.music then math.clamp(raw.music, 0, 1) else current.music,
		bookZoom = raw.bookZoom ~= false,
		bookBlur = raw.bookBlur ~= false,
		banner = current.banner,
		binds = current.binds, -- (its own request: Binds)
	}
end

----- The dev panel -----
-- DV2: one gate. Studio, or a UserId in DemoConfig.DEV_IDS (the owner's among them). In Studio the Demo attribute
-- DevGateTest drops the Studio pass, so a test checks the list and the tiers as a live server would
local function studio(): boolean
	return RunService:IsStudio() and Demo:GetAttribute("DevGateTest") ~= true
end
local function isDev(player: Player): boolean
	return studio() or DemoConfig.isDevId(player.UserId)
end
-- (the panel's target picker) who a THORN request is for: the caller, or for a dev a live player in this server; nil: refused
local function thornTarget(player: Player, payload: any): Player?
	local id = if typeof(payload) == "table" then payload.target else nil
	if id == nil or id == player.UserId then
		return player
	elseif not (studio() or player.UserId == OWNER) or typeof(id) ~= "number" then
		return nil -- (another player's slots are their save: Studio's or the owner's, as devRun's others tier)
	end
	return Players:GetPlayerByUserId(id)
end
-- outside Studio a self grant that acts like heal or god waits out the fight (RollServer's own test). inWall: a trial
-- is always a fight, so there only a player on you counts. nil, or the words
local function fightWhy(player: Player, inWall: boolean?): string?
	if studio() then
		return nil
	elseif inWall then
		return if Lineage.inPvp(player) then "Not while a player is on you." else nil
	end
	return RollServer.inFight(player)
end

-- every dev action: the server log, and the last 100 in memory for the panel's LOG (UserIds, verbs and results only:
-- never a save or a Stain)
local devRing: { any } = {}
local function devLog(actor: Player, target: Player, what: string, args: string?, ok: boolean)
	print("[Dev]", actor.UserId, target.UserId, what, ok)
	table.insert(devRing, { t = os.time(), by = actor.UserId, to = target.UserId, what = what, args = args, ok = ok })
	if #devRing > 100 then
		table.remove(devRing, 1)
	end
end
-- a payload's plain fields, short, for the log
local function brief(p: any): string
	local parts = {}
	for k, v in p do
		if k ~= "to" and k ~= "what" and k ~= "target" and (typeof(v) == "string" or typeof(v) == "number" or typeof(v) == "boolean") then
			table.insert(parts, string.sub(tostring(k), 1, 12) .. "=" .. string.sub(tostring(v), 1, 24))
		end
		if #parts >= 6 then
			break
		end
	end
	table.sort(parts)
	return table.concat(parts, " ")
end

local devFoes: { [Player]: { Model } } = setmetatable({} :: any, { __mode = "k" }) -- the foes each dev made
local showFoes: { [Player]: { Model } } = setmetatable({} :: any, { __mode = "k" }) -- the showcase's dummies
local showStar: { [Player]: number } = setmetatable({} :: any, { __mode = "k" })
local showOrigin: { [Player]: any } = setmetatable({} :: any, { __mode = "k" })

-- the testing roster (decisions.md; TestingGrounds.ROSTER holds the same): the only foes a dev may set down
local ROSTER = { Skeleton = true, Raider = true, GorranSergeant = true, MercyBlade = true, GreyKnight = true, TownGuard = true, Champion = true, Warden = true }

local brokeAt: { [Player]: number } = setmetatable({} :: any, { __mode = "k" }) -- (a double click must not break two Walls)

-- the dev panel's PROGRESS page: it changes the real save. player: whose; the caller has checked who asks. ok, and what to say
local function devProg(player: Player, payload: any): (boolean, string)
	local op, body = payload.op, player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	local up = body ~= nil and hum ~= nil and hum.Health > 0 and not Downed.isDown(body)
	local key = Progress.nextWall(player)
	if not Profile.get(player) then
		return false, "That save is not loaded yet."
	elseif op == "win" then
		if up and Walls.devWin(player) then
			return true, "Wall won."
		end
		return false, "This works only inside a Wall, on your feet."
	elseif op == "fresh" then
		if Walls.inside(player) then
			return false, "You cannot do this inside a Wall or on the way home."
		end
		Progress.devFresh(player)
		applyRace(player) -- (the perk slots the Eyes held open)
		return true, "Progress is back to zero."
	elseif op ~= "fill" and op ~= "rest" and op ~= "break" then
		return false, "No such tool."
	elseif not key then
		return false, "No Wall past II yet."
	elseif key == "choice" and op ~= "rest" then
		return false, "Choose your path first. Meditate at a brazier." -- (the Crossing is no Wall: nothing to fill or break; its rest is Progress.crossRest)
	elseif op == "fill" then
		local which, frac = payload.which, payload.frac
		if (which ~= "landed" and which ~= "banks" and which ~= "both") or typeof(frac) ~= "number" or frac ~= frac then
			return false, "Fill what, and how far?"
		end
		frac = if frac >= 1 then 1 else 0.5
		Progress.devFill(player, frac, if which == "both" then nil else which)
		return true, if frac == 1 then "Filled." else "At least half full."
	elseif op == "rest" then
		Progress.devRest(player)
		return true, "The Wall's rest is cleared."
	end
	if Walls.inside(player) then
		return false, "You cannot do this inside a Wall or on the way home."
	elseif player:GetAttribute("InHall") then
		return false, "You cannot do this in the hall."
	elseif not up then
		return false, "You cannot do this while down or dead."
	elseif clock() - (brokeAt[player] or -math.huge) < 2 then
		return false, "A Wall broke just now. Wait 2 seconds."
	end
	brokeAt[player] = clock()
	local row = Walls.WALLS[key]
	local done = Profile.prog(player).walls[key]
	if done and done.done then -- (Progress.pass refuses a done row: say so, never "broken")
		return false, row.name .. " is done already. Nothing changed."
	end
	Progress.pass(player, key, row.tier)
	tellStain(player) -- (a pass clears it; a real one tells the client in its moment)
	return true, row.name .. " is broken. Realm " .. row.tier .. "."
end

----- the GRANTS page (DV2, dv2_spec 2-4): free dev Seeds and what only the console reached. The caller has checked
----- isDev and the tier; here: the fields, the state, the fight, then the shared functions
local HttpService = game:GetService("HttpService")
local WeaveData = require(Demo:WaitForChild("Weave")) -- (the shared one: BY, known)
local GRANTS = { seeds = true, choice = true, rolls = true, anywhere = true, path = true, realm = true, insight = true, root = true, open = true,
	choose = true, wall = true, counter = true, ember = true, ready = true, graft = true, mark = true, trait = true, weave = true, dump = true,
	fullmagic = true, grimoire = true }
local READ = { weave = true, dump = true }
local LAYER = { race = true, echo = true, trait = true, mark = true }
local WALL_CMD = { kill = true, fold = true, heat = true, half = true, toll = true, lamps = true }
local devAt: { [Player]: number } = setmetatable({} :: any, { __mode = "k" })

-- a whole number in lo..hi, or nil (NaN, inf, text and tables fail)
local function whole(n: any, lo: number, hi: number): number?
	return if typeof(n) == "number" and n == n and n % 1 == 0 and n >= lo and n <= hi then n else nil
end

-- ok, what to say, and what a read gives back
local function grantRun(player: Player, p: any): (boolean, string, any)
	local what = p.what
	local data: any = Profile.get(player)
	if not data then
		return false, "That save is not loaded yet.", nil
	elseif what == "weave" then
		local w = data.prog.weave
		local known = {}
		for id in if w then WeaveData.known(data.prog) else {} do
			table.insert(known, id)
		end
		table.sort(known)
		return true, "Read.", { path = data.prog.path, known = known, roots = if w then w.roots else {}, insight = if w then w.insight else {} }
	elseif what == "dump" then
		local bl = table.clone(data.bl)
		bl.log, bl.bought = nil, nil -- (and never data.death: the Stain is private)
		if studio() and p.log == true then
			bl.log = table.move(data.bl.log, math.max(1, #data.bl.log - 9), #data.bl.log, 1, {}) -- (Studio tests: the last 10, src "dev" checks)
		end
		local ok, text = pcall(HttpService.JSONEncode, HttpService, { prog = data.prog, line = data.line, bl = bl })
		return ok, if ok then "Your save." else "That save would not print.", { text = if ok then text else "" }
	end
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	if not body or not hum or hum.Health <= 0 or Downed.isDown(body) then
		return false, "You cannot do this while down or dead.", nil
	elseif what == "wall" then
		local why = fightWhy(player, true)
		local n = if p.n == nil then 0 else whole(p.n, 0, 100)
		if why then
			return false, why, nil
		elseif typeof(p.cmd) ~= "string" or not WALL_CMD[p.cmd] or not n then
			return false, "No such Wall tool, or a bad number.", nil
		elseif not Walls.devCmd(player, p.cmd, n) then
			return false, "That works only inside a Wall that has it.", nil
		end
		return true, "Done: " .. p.cmd .. ".", nil
	elseif Walls.inside(player) then
		return false, "You cannot do this inside a Wall or on the way home.", nil
	elseif player:GetAttribute("InHall") then
		return false, "You cannot do this in the hall.", nil
	end
	local why = fightWhy(player)
	if why then
		return false, why, nil
	end
	if what == "seeds" or what == "choice" then
		-- free Seeds only (RollServer.grant: the free bucket, capped); never the paid ones, the Shop or Robux
		local layer = if what == "choice" then "choice" else p.layer
		local n = whole(p.n, 1, 10)
		if what == "seeds" and not (typeof(layer) == "string" and LAYER[layer]) then
			return false, "No such layer.", nil
		elseif not n then
			return false, "Give 1 to 10 Seeds at a time.", nil
		end
		RollServer.grant(player, layer, n, "Dev", "dev")
		Profile.save(player)
		return true, `+{n} {layer} Seed{if n > 1 then "s" else ""}.`, nil
	elseif what == "rolls" then
		local layer = p.layer
		if not (typeof(layer) == "string" and LAYER[layer]) then
			return false, "No such layer.", nil
		end
		local q: any = { layer = layer } -- (only these fields: never the Studio Shop tests)
		if p.seeds ~= nil then
			q.seeds = whole(p.seeds, 0, Rolls.SEEDS.cap)
			if not q.seeds then
				return false, `Seeds go from 0 to {Rolls.SEEDS.cap}, whole.`, nil
			end
		elseif p.shards ~= nil then
			q.shards = whole(p.shards, 0, Rolls.SHARDS.cap)
			if not q.shards then
				return false, `Shards go from 0 to {Rolls.SHARDS.cap}, whole.`, nil
			end
		elseif p.pity == true then
			if #Rolls.PITY[layer] == 0 then
				return false, "This layer has no pity.", nil
			end
			q.pity = {}
			for _, rule in Rolls.PITY[layer] do
				q.pity[rule.counter] = 0
			end
		elseif p.clear == true then
			q.clear = true
		elseif p.echo ~= nil and layer == "echo" then
			if p.echo ~= "" and not (typeof(p.echo) == "string" and Rolls.BY.echo[p.echo]) then
				return false, "No such Echo.", nil
			end
			q.echo = p.echo
		else
			return false, "Set what?", nil
		end
		return RollServer.dev(player, q) ~= false, "Set.", nil
	elseif what == "anywhere" then
		if typeof(p.on) ~= "boolean" then
			return false, "On or off?", nil
		end
		RollServer.devAnywhere[player] = if p.on then true else nil
		player:SetAttribute("DevAnywhere", if p.on then true else nil) -- (the chip's light)
		return true, if p.on then "You may spin anywhere." else "Spins at a brazier again.", nil
	elseif what == "path" then
		if p.path ~= "sword" and p.path ~= "magic" and p.path ~= "" then
			return false, "No such path.", nil
		elseif p.path == "magic" and p.root ~= "ember" and p.root ~= "sun" then
			return false, "Which root: ember or sun?", nil
		end
		local ok, msg = Progress.devPath(player, p.path, if p.path == "magic" then p.root else nil)
		if ok then
			applyRace(player) -- (the Graft_ and Mod_ mirrors follow the path and the eyes)
		end
		if ok and Line.isLine(player) then -- (devPath put the Line in or out of Mortal Guise: its kit changes)
			readyArts(player, true)
			readyThorn(player, true)
			remember(player)
			msg ..= if p.path == "" then " Guise off: the Line again." else " Mortal Guise on (a rejoin is the Line again)."
		end
		return ok, msg, nil
	elseif what == "realm" then
		local n = whole(p.n, 0, 8)
		if not n then
			return false, "Realms go from 0 to 8.", nil
		end
		local ok, msg = Progress.devRealm(player, n)
		if ok then
			applyRace(player)
		end
		return ok, msg, nil
	elseif what == "insight" then
		local n = whole(p.n, 0, 100)
		if typeof(p.id) ~= "string" or not WeaveData.BY[p.id] or not n then
			return false, "No such spell, or Insight not 0 to 100.", nil
		end
		local ok, msg = Progress.devInsight(player, p.id, n)
		return ok, msg, nil
	elseif what == "root" then
		if p.root ~= "sun" and p.root ~= "ember" then
			return false, "No such root.", nil
		end
		local ok, msg = Progress.devRoot(player, p.root)
		return ok, msg, nil
	elseif what == "open" then
		if typeof(p.key) ~= "string" or not Walls.WALLS[p.key] then
			return false, "No such Wall.", nil
		end
		local ok, msg = Progress.devOpen(player, p.key)
		return ok, msg, nil
	elseif what == "choose" then
		Walls.meditate(player) -- (the Crossing by the brazier's way, from anywhere)
		return true, "To the Crossing.", nil
	elseif what == "counter" then
		local n = whole(p.n, 0, 100000)
		if typeof(p.which) ~= "string" or not n then
			return false, "Set which counter, and to what whole number?", nil
		end
		local ok, msg = Progress.devSet(player, p.which, n)
		return ok, msg, nil
	elseif what == "ember" then
		if typeof(p.full) ~= "boolean" then
			return false, "Full or empty?", nil
		end
		return Combat.dev(player, if p.full then "ember" else "emberEmpty"), if p.full then "Ember full." else "Ember empty.", nil
	elseif what == "ready" then
		return Combat.dev(player, "rest"), "Riposte and Echo ready.", nil
	elseif what == "graft" or what == "mark" or what == "trait" then
		local q: any = if what == "graft" then { layer = "trait", graft = { host = p.host, key = p.key } }
			elseif what == "mark" then { layer = "mark", mark = p.key }
			elseif p.clear == true then { layer = "trait", traitsClear = true }
			else { layer = "trait", trait = p.key }
		if what ~= "trait" and p.key == nil then
			return false, "Which one?", nil
		end
		local res = RollServer.dev(player, q)
		if typeof(res) == "table" and res.ok == false then
			return false, res.msg or "Not that one.", nil
		end
		return res ~= false, "Worn.", nil
	elseif what == "fullmagic" then
		-- every root, the top realm the path allows (Profile.adoptProg caps it), Insight 100 on every spell then known
		local prog = Profile.prog(player)
		if not (prog and prog.path == "magic" and prog.weave) then
			return false, "Set the magic path first.", nil
		end
		for _, r in { "ember", "sun" } do
			if not table.find(prog.weave.roots, r) then
				Progress.devRoot(player, r)
			end
		end
		local ok, msg = Progress.devRealm(player, 8)
		if not ok then
			return false, msg, nil
		end
		prog = Profile.prog(player)
		for id in WeaveData.known(prog) do
			prog.weave.insight[id] = 100
			if Progress.onInsight then
				Progress.onInsight(player, id)
			end
		end
		Progress.grasps(player)
		Profile.save(player)
		applyRace(player)
		return true, "Both roots, " .. msg .. " Every spell at Insight 100.", nil
	elseif what == "grimoire" then
		if typeof(p.on) ~= "boolean" then
			return false, "Out or away?", nil
		end
		local r = Weave.equip(player, { on = p.on })
		return r.ok == true, if r.ok then (if p.on then "The book is out." else "The book is away.") else (r.why or "Not now."), nil
	end
	return false, "No such grant.", nil
end

local function grant(actor: Player, player: Player, p: any): any
	local now = clock()
	if now - (devAt[actor] or -1) < 0.25 then
		return { ok = false, msg = "One moment." } -- (nothing changes)
	end
	devAt[actor] = now
	if typeof(p.what) ~= "string" or not GRANTS[p.what] then
		devLog(actor, player, "grant ?", nil, false)
		return { ok = false, msg = "No such grant." }
	elseif p.what == "wall" and p.cmd == "kill" and not (studio() or actor.UserId == OWNER) then
		devLog(actor, player, "wall kill", nil, false) -- (a real pass clears the Stain: the owner's alone live)
		return { ok = false, msg = "Only the owner may do that here." }
	end
	local ran, ok, msg, extra = pcall(grantRun, player, p)
	if not ran then
		warn("[Dev] grant " .. p.what .. " broke: " .. tostring(ok))
		ok, msg, extra = false, "That tool broke. Nothing was saved.", nil
	end
	if not READ[p.what] then
		devLog(actor, player, p.what, brief(p), ok == true)
	end
	local res = if typeof(extra) == "table" then extra else {}
	res.ok, res.msg = ok == true, msg
	return res
end

-- what any dev may aim at another player: reads and watching only (a grant, a race or a send rewrites their save)
local function targetAny(to: string, p: any): boolean
	return (to == "grant" and READ[p.what] == true) or (to == "walls" and p.op ~= "send")
end
local function devRun(player: Player, payload: any): any
	if typeof(payload) ~= "table" or typeof(payload.to) ~= "string" then
		-- what may be made to fight
		local foes = {}
		for kind, def in DemoConfig.ENEMIES :: any do
			if def.attacks and ROSTER[kind] then
				table.insert(foes, kind)
			end
		end
		table.sort(foes)
		return { foes = foes }
	end
	local to: string = payload.to
	-- WHO IT'S FOR: a dev's tool may be pointed at any player in the server (the panel's target bar); from here on
	-- `player` is theirs. `actor` stays the dev (the showcase, and where a foe is set down).
	local actor = player
	if typeof(payload.target) == "number" and payload.target ~= player.UserId then
		local other = Players:GetPlayerByUserId(payload.target)
		if not other then
			return false
		end
		player = other
	end
	-- (DV2) the others tier, once for every verb: a tool aimed at another player is Studio's or the owner's. The target
	-- picker (2026-12-06): other devs may aim only reads and watching (targetAny; still logged with both UserIds)
	if player ~= actor and not (studio() or actor.UserId == OWNER or targetAny(to, payload)) then
		devLog(actor, player, to, nil, false)
		return false
	end
	if to == "grant" then
		return grant(actor, player, payload)
	elseif to == "walls" then
		-- the WALLS page: tour (yourself, an empty room), send (the target, a normal trial), spectate (you, as a ghost in
		-- the target's trial), leave, list
		local op, key = payload.op, payload.key
		local ok, msg = false, "No such Wall tool."
		if op == "list" then
			return { ok = true, msg = "Rooms read.", rooms = Walls.devRooms(), away = Walls.visiting(actor) }
		end
		local why = if op == "tour" or op == "spectate" then fightWhy(actor) else nil
		if why then
			msg = why
		elseif op == "tour" and typeof(key) == "string" then
			ok, msg = Walls.devTour(actor, key)
		elseif op == "send" and typeof(key) == "string" then
			ok, msg = Walls.devSend(player, key)
		elseif op == "spectate" then
			ok, msg = Walls.devSpectate(actor, player)
		elseif op == "leave" then
			ok, msg = Walls.devLeave(actor)
		end
		devLog(actor, if op == "send" or op == "spectate" then player else actor, "walls " .. string.sub(tostring(op), 1, 12), if typeof(key) == "string" then string.sub(key, 1, 24) else nil, ok)
		return { ok = ok, msg = msg }
	elseif to == "log" then
		local out = {}
		for i = #devRing, 1, -1 do
			table.insert(out, devRing[i])
		end
		return out
	end
	if to == "heal" then
		local body = player.Character
		local humanoid = body and body:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = humanoid.MaxHealth
		end
	elseif to == "god" then
		player:SetAttribute("DevGod", if payload.on == true then true else nil)
	elseif to == "players" then
		local rows = {}
		for _, p in Players:GetPlayers() do
			table.insert(rows, { id = p.UserId, name = p.Name, display = p.DisplayName, star = p:GetAttribute("Star") })
		end
		return rows
	elseif to == "foe" then
		local kind = payload.kind
		local def = if typeof(kind) == "string" then (DemoConfig.ENEMIES :: any)[kind] else nil
		local body = player.Character
		local r = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not def or not def.attacks or not ROSTER[kind] or not r then
			return false
		end
		local at = (r.CFrame * CFrame.new(0, 0, -12)).Position
		local model = Enemies.devSpawn(kind, CFrame.lookAt(at, Vector3.new(r.Position.X, at.Y, r.Position.Z)), payload.held == true)
		if not model then
			return false
		end
		local mine = devFoes[player] or {}
		devFoes[player] = mine
		table.insert(mine, model)
	elseif to == "foeBreak" then
		local body = player.Character
		local r = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r then
			return false
		end
		local best, bd = nil, 30
		for _, m in CollectionService:GetTagged("DemoEnemy") do
			if m:IsA("Model") then
				local d = (m:GetPivot().Position - r.Position).Magnitude
				if d < bd then
					best, bd = m, d
				end
			end
		end
		return best ~= nil and Enemies.devBreak(best)
	elseif to == "foesClear" then
		for _, m in devFoes[player] or {} do
			if m.Parent then
				Enemies.remove(m)
			end
		end
		devFoes[player] = nil
	elseif to == "enemiesReset" then
		Enemies.reset()
	elseif to == "ally" then
		-- an ally set down in front of them, joining their squad while there's room
		local body = player.Character
		local r = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r or (payload.role ~= "guard" and payload.role ~= "captain") then
			return false
		end
		local marker = Instance.new("Part")
		marker.Anchored, marker.CanCollide, marker.CanQuery, marker.Transparency = true, false, false, 1
		marker.CFrame = r.CFrame * CFrame.new(0, 0, -8)
		marker.Parent = workspace
		local ok, a = pcall(Enemies.spawnAlly, marker, payload.role)
		if not ok or not a then
			marker:Destroy()
			return false
		end
		if AI.join(a, player) then
			player:SetAttribute("SquadOrder", AI.squad(player).order)
		end
	elseif to == "permadeath" or to == "banner" then
		if not (studio() or actor.UserId == OWNER) then
			return false
		end
		if to == "permadeath" then
			Demo:SetAttribute("Permadeath", payload.on == true) -- (server-wide)
			return true
		end
		local data = Profile.get(player)
		if not data then
			return false
		end
		data.death.banner = payload.on == true
		tellStain(player)
		Profile.flush(player)
	elseif to == "prog" then
		-- (DV2: any dev on themselves; another player is the owner's, checked above)
		if payload.target ~= nil and typeof(payload.target) ~= "number" then
			return false
		end
		local why = fightWhy(player, payload.op == "win")
		local ok, msg = false, why
		if not why then
			ok, msg = devProg(player, payload)
		end
		devLog(actor, player, "prog " .. tostring(payload.op), nil, ok)
		return { ok = ok, msg = msg }
	elseif to == "race" or to == "guise" then
		-- R1 (race_lineage_plan 14): a race set by hand until the spins land, and the owner's Mortal Guise (his own
		-- player race instead of the Line's kit). Studio or the owner only
		local data: any = Profile.get(player)
		if not data or (to == "guise" and not (studio() or actor.UserId == OWNER)) then
			return false
		end
		if to == "race" then
			-- (DV2: any dev on themselves, not in a fight)
			local why = fightWhy(player)
			local ok = typeof(payload.race) == "string" and Rolls.BY.race[payload.race] ~= nil and not why
			devLog(actor, player, "race", if typeof(payload.race) == "string" then string.sub(payload.race, 1, 24) else nil, ok)
			if not ok then
				return if why then { ok = false, msg = why } else false
			end
			data.line.race, data.line.lustrous = payload.race, false
			Profile.save(player)
		elseif Line.isLine(player) then
			-- (a test path goes through devPath, so a magic Guise has its Weave; Progress keeps the Line's own prog and
			-- puts it back when the Guise ends)
			local path = if payload.on == true and (payload.path == "sword" or payload.path == "magic") then payload.path else nil
			if path or payload.on ~= true then
				Progress.devPath(player, path or "", "ember")
			else
				Line.guise[player], Line.guisePath[player] = true, nil
				Progress.mirror(player)
			end
		else
			return false
		end
		applyRace(player)
		readyArts(player, true)
		readyThorn(player, true)
		remember(player)
		return { race = player:GetAttribute("Race"), line = player:GetAttribute("Line") == true }
	elseif to == "rolls" then
		-- Seeds, Shards and pity by hand (tests, and Bloodline's DevSpin). Studio or the owner only; the panel's own way is
		-- "grant" what = "rolls" (any dev on themselves, never the Shop fields)
		if not (studio() or actor.UserId == OWNER) then
			return false
		end
		return RollServer.dev(player, payload)
	elseif to == "stats" then
		return { fps = workspace:GetRealPhysicsFPS(), players = #Players:GetPlayers(), up = clock() - STARTED, version = game.PlaceVersion, mem = game:GetService("Stats"):GetTotalMemoryUsageMb() }
	elseif to == "wound" then
		local body = player.Character
		local hum = body and body:FindFirstChildOfClass("Humanoid")
		local n = math.clamp(tonumber(payload.n) or 10, 1, 1e6)
		if not hum or hum.Health <= 0 or n ~= n then
			return false
		end
		if payload.kill then
			player:SetAttribute("DevGod", nil)
			hum.Health = 0
		else
			hum:TakeDamage(n)
		end
	elseif to == "thorn" then
		-- a power into one of their lancets
		local slot = tonumber(payload.slot)
		local def = if typeof(payload.id) == "string" then Thorn.ABILITIES[payload.id] else nil
		if not def or not slot or not setThorn(player, { bank = payload.bank, slot = slot, id = payload.id }) then
			return false
		end
		return { msg = (def.name or payload.id) .. " in " .. Thorn.KEYS[slot] }
	-- THE SHOWCASE: a clean stage in front of the dev for one move: held dummies, the thorn ready; the panel then
	-- presses the keys
	elseif to == "showcase" then
		local me = actor
		local body = me.Character
		local r = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not body or not r then
			return false
		end
		for _, m in showFoes[me] or {} do
			if m.Parent then
				Enemies.remove(m)
			end
		end
		showFoes[me] = {}
		local list = {}
		local n = math.clamp(math.floor(tonumber(payload.n) or 1), 0, 3)
		local dist = tonumber(payload.dist) or 5.5
		dist = if dist == dist then math.clamp(dist, 2, 20) else 5.5 -- (NaN fails the self-compare)
		for i = 1, n do
			local at = (r.CFrame * CFrame.new((i - (n + 1) / 2) * 3.4, 0, -dist)).Position
			local m = Enemies.devSpawn("GorranSergeant", CFrame.lookAt(at, Vector3.new(r.Position.X, at.Y, r.Position.Z)), true)
			if m then
				local hum = tonumber(payload.stout) and m:FindFirstChildOfClass("Humanoid")
				if hum then -- (a stouter dummy, so a showing's last blows land on something standing)
					hum.MaxHealth *= math.clamp(tonumber(payload.stout) :: number, 1, 5)
					hum.Health = hum.MaxHealth
				end
				table.insert(list, m)
				table.insert(showFoes[me], m)
			end
		end
		local hum = body:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			hum.Health = hum.MaxHealth
		end
		Combat.dev(me, "rest")
		local res: any = { dummies = list }
		if typeof(payload.thorn) == "string" then
			-- (any power in the game: one another origin bears is shown in that origin's blood, put back after)
			local def = Thorn.ABILITIES[payload.thorn]
			if not def or not table.find(Thorn.BANKS, def.kind) then
				return false
			end
			local mine = originOf(me)
			local bearer = nil
			for _, o in { mine, "noble", "runaway", "blade", "upstart" } do
				if not bearer and Thorn.known(payload.thorn, o) then
					bearer = o
				end
			end
			if not bearer then
				return false
			end
			res.bank, res.slot = def.kind, 1
			if RunService:IsStudio() then -- (Star drives the thorn and the blood pool: no Star 8 in a live server)
				showStar[me] = showStar[me] or (me:GetAttribute("Star") or 0)
				me:SetAttribute("Star", 8) -- (for the cast; put back when the showing ends)
			end
			if bearer ~= (body:GetAttribute("Origin") or mine) then
				showOrigin[me] = showOrigin[me] or (body:GetAttribute("Origin") or false)
				body:SetAttribute("Origin", bearer)
			end
			me:SetAttribute(Thorn.slotAttr(res.bank, 1), payload.thorn)
			Combat.dev(me, "ember")
		end
		if payload.star and not showStar[me] and RunService:IsStudio() then
			showStar[me] = me:GetAttribute("Star") or 0
			me:SetAttribute("Star", 8)
		end
		if payload.blood == "empty" then
			Combat.dev(me, "emberEmpty") -- (overdrawn)
		end
		if payload.op == "break" and list[1] then
			task.delay(0.4, Enemies.devBreak, list[1])
		end
		return res
	elseif to == "showcaseOp" then
		local first = (showFoes[actor] or {})[1]
		if payload.op ~= "break" or not first then
			return false
		end
		Enemies.devBreak(first)
	elseif to == "showcaseEnd" then
		local me = actor
		if showStar[me] then
			Progress.mirror(me) -- (from the save: a Wall broken during the showcase is not rolled back)
			showStar[me] = nil
		end
		if showOrigin[me] ~= nil and me.Character then
			me.Character:SetAttribute("Origin", showOrigin[me] or nil)
		end
		showOrigin[me] = nil
		readyThorn(me)
		if payload.clear then
			for _, m in showFoes[me] or {} do
				if m.Parent then
					Enemies.remove(m)
				end
			end
			showFoes[me] = nil
		end
	else
		return false
	end
	return true
end

-- (protocol v2) the gate every dev verb passes. Live servers are permadeath: what heals, fills, breaks a Wall (a pass
-- clears the Stain), starts over or reaches the whole server is the owner's alone there; setting a foe or an ally down
-- waits out the fight. Every verb is rate-limited and logged (grant, prog and race log where they run)
local OWNER_VERBS = { heal = true, god = true, wound = true, showcase = true, showcaseOp = true, enemiesReset = true }
local OWNER_PROG = { win = true, ["break"] = true, fresh = true }
local FIGHT_VERBS = { foe = true, ally = true, foeBreak = true }
local READS = { log = true, stats = true, players = true }
local LOGGED = { grant = true, prog = true, race = true, log = true, stats = true, players = true, walls = true }
local verbAt: { [Player]: number } = setmetatable({} :: any, { __mode = "k" })
local function dev(player: Player, payload: any): any
	if not isDev(player) then
		return false
	end
	local to = if typeof(payload) == "table" and typeof(payload.to) == "string" then payload.to else nil
	if not to then
		return devRun(player, payload)
	elseif not READS[to] then
		if clock() - (verbAt[player] or -1) < 0.1 then
			return false -- (nothing changes, nothing logged: the panel's LOG cannot be flushed by spam)
		end
		verbAt[player] = clock()
	end
	local own = studio() or player.UserId == OWNER
	if not own and (OWNER_VERBS[to] or (to == "prog" and OWNER_PROG[payload.op])) then
		devLog(player, player, to, nil, false)
		return if to == "prog" then { ok = false, msg = "Only the owner may do that here." } else false
	elseif FIGHT_VERBS[to] and fightWhy(player) then
		devLog(player, player, to, nil, false)
		return false
	end
	local res = devRun(player, payload)
	if not LOGGED[to] then
		local target = if typeof(payload.target) == "number" then Players:GetPlayerByUserId(payload.target) else nil
		devLog(player, target or player, to, brief(payload), res ~= false and res ~= nil)
	end
	return res
end

-- Sneaking is only the client's word: it holds while the body moves like it is crouched. A crouched slide
-- outruns it for a moment, so the claim is kept and Sneaking comes back once the body is slow again.
local sneakClaim: { [Model]: Player } = setmetatable({}, { __mode = "k" }) :: any
local sneakFast: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local SNEAK_LIMIT = (DemoConfig.PLAYER.sneakSpeed or 6.5) + 2 -- (under a slow walk: a walker can't keep the claim)
task.spawn(function()
	while true do
		task.wait(0.2)
		for character, player in sneakClaim do
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not character.Parent or player.Character ~= character or not humanoid or not root or humanoid.Health <= 0 then
				sneakClaim[character] = nil
				continue
			end
			local fast = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > SNEAK_LIMIT
			sneakFast[character] = if fast then (sneakFast[character] or 0) + 0.2 else 0
			local ok = not character:GetAttribute("Downed") and (sneakFast[character] :: number) < 0.5
			if character:GetAttribute("Sneaking") and not ok then
				Thornsight.off(player)
			end
			character:SetAttribute("Sneaking", if ok then true else nil)
		end
	end
end)

request.OnServerInvoke = function(player: Player, action: any, payload: any): any
	local data = Profile.get(player)
	if not data or typeof(action) ~= "string" then
		return nil
	end
	if action == "Hello" then
		return { choice = data.choice, settings = data.settings, spawned = player.Character ~= nil }
	elseif action == "Stain" then
		return data.death.banner -- (the caller's own, never another player's)
	elseif action == "WallRest" then
		return Progress.wallRest(player) -- (the caller's own too)
	elseif action == "GraspStart" then
		return Walls.grasp(player, payload) -- (the Path Choice: a hold at an altar, timed on the server)
	elseif action == "GraspEnd" then
		return Walls.graspEnd(player, payload)
	elseif action == "SetLedger" then
		return SwordPath.setLedger(player, payload) -- (the Form Ledger: checked there)
	elseif action == "SetWeave" then
		return Weave.setWeave(player, payload) -- (p5_spec 3.4: checked there)
	elseif action == "Study" then
		return Weave.study(player, payload)
	elseif action == "Grimoire" then
		return Weave.grimoire(player) -- (the caller's own Insight and Codex)
	elseif action == "GrimoireEquip" then
		return Weave.equip(player, payload) -- (the book in hand or put away: checked there)
	elseif action == "Begun" then
		begin(player) -- (past the title; only the first one counts)
		return true
	elseif action == "Awake" then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if character and root and character:GetAttribute("Spawn") == "Cinematic" then
			character:SetAttribute("Spawn", "Live")
			root.Anchored = false
			if not DemoConfig.SA then -- (SA: the server owns every body)
				pcall(function()
					root:SetNetworkOwner(player)
				end)
			end
		end
		return true
	elseif action == "Sneak" then
		-- crouched and creeping (or up again): the watch is told how hard you are to notice
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and humanoid and humanoid.Health > 0 then
			sneakClaim[character] = if payload == true then player else nil
			character:SetAttribute("Sneaking", if payload == true and not character:GetAttribute("Downed") then true else nil)
		end
		if payload ~= true then
			Thornsight.off(player) -- standing up ends it
		end
		return true
	elseif action == "Backstab" then
		return Enemies.backstab(player, payload)
	elseif action == "Sign" then
		return Folk.sign(player, payload) -- a hand-sign to your squad
	elseif action == "Thornsight" then
		return Thornsight.request(player, payload)
	elseif action == "Hall" then
		return hallSet(player, payload)
	elseif action == "HallDone" then
		return hallDone(player, payload)
	elseif action == "Reset" then
		return resetCharacter(player)
	elseif action == "SetThorn" then
		local who = thornTarget(player, payload)
		if not who then
			return false
		end
		local ok = setThorn(who, payload)
		if ok then
			remember(who)
		end
		if who ~= player then
			devLog(player, who, "SetThorn", if typeof(payload) == "table" and typeof(payload.id) == "string" then string.sub(payload.id, 1, 24) else nil, ok == true)
		end
		return ok
	elseif action == "DevSetStar" then
		local n = tonumber(if typeof(payload) == "table" then payload.n else payload)
		local who = thornTarget(player, payload)
		if not isDev(player) or not n or n ~= n or not who then
			return false -- (Studio, or a DEV_IDS dev live; another player only by Studio or the owner: thornTarget. Logged)
		end
		who:SetAttribute("Star", math.clamp(math.floor(n), 0, 8))
		devLog(player, who, "DevSetStar", tostring(math.clamp(math.floor(n), 0, 8)), true)
		return true
	elseif action == "DevSetOrigin" then
		if typeof(payload) == "table" then
			payload = payload.origin
		end
		-- (origins parked: refused while DemoConfig.ORIGINS_ON is off)
		if not DemoConfig.ORIGINS_ON or not isDev(player) or typeof(payload) ~= "string" or not table.find(DemoConfig.ORIGIN_IDS, payload) then
			return false
		end
		player:SetAttribute("Origin", payload)
		data.choice = Outfit.default(payload)
		local body = player.Character
		if body then
			Outfit.dress(body, data.choice)
			Outfit.arm(body, data.choice.weapon)
			Outfit.sheathe(body, true)
		end
		readyArts(player, true)
		readyThorn(player, true)
		remember(player)
		Profile.save(player) -- (the new look)
		return true
	elseif action == "DevSetStyle" or action == "DevSetNature" then
		-- the dev panel's path to the sword style and the thorn's Nature
		local attr = if action == "DevSetStyle" then "Style" else "Nature"
		local value = if typeof(payload) == "table" then payload[string.lower(attr)] else payload
		local who = thornTarget(player, payload)
		if not isDev(player) or not who then
			return false
		end
		local ok = pick(who, attr, value)
		devLog(player, who, action, if typeof(value) == "string" then string.sub(value, 1, 24) else nil, ok == true)
		return ok
	elseif action == "Dev" then
		return dev(player, payload)
	elseif RollServer.ACTIONS[action] then
		return RollServer.request(player, action, payload) -- (Spin, Keep, the Seedbed... checked there)
	elseif action == "Grip" then
		-- payload: the downed body (a player's, or a test body in Studio)
		local me = player.Character
		if not me or typeof(payload) ~= "Instance" or not payload:IsA("Model") or payload == me or not payload:IsDescendantOf(workspace) then
			return false
		end
		local victim = Players:GetPlayerFromCharacter(payload)
		if (victim and (victim:GetAttribute("InTrial") or player:GetAttribute("InTrial"))) or not Downed.grip(me, payload) then
			return false
		end
		begin(player)
		me:SetAttribute("SpawnGrace", nil) -- (killing ends the grace, as a swing does)
		if victim and Combat.markPvp then
			Combat.markPvp(victim, player) -- (the rite is a blow of the fight: no meditating out of it)
		end
		return true
	elseif action == "Sheathe" then
		-- payload: true to put the blade away, false to take it up
		local me = player.Character
		if me and not Downed.isDown(me) and (payload == true or not me:GetAttribute("Disarmed")) then
			if payload ~= true and me:GetAttribute("Sheathed") then
				me:SetAttribute("DrawnAt", clock()) -- (Combat holds blows until the draw has played out)
			end
			Outfit.sheathe(me, payload == true)
		end
		return true
	elseif action == "SetDown" then
		-- set down the body you carry
		if player.Character then
			Downed.drop(player.Character)
		end
		return true
	elseif action == "TestBody" and RunService:IsStudio() then
		-- Studio only: a downed stranger beside you, to try gripping alone
		local me = player.Character
		local root = me and me:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return false
		end
		local body = buildBody(player)
		body.Name = "Stranger"
		Outfit.dress(body, Outfit.default("runaway"))
		local animate = body:FindFirstChild("Animate")
		if animate then
			animate:Destroy()
		end
		body:PivotTo(root.CFrame * CFrame.new(0, 0, -3.5))
		body.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		body.Parent = workspace
		task.wait(0.2)
		Downed.down(body, 180)
		return true
	elseif action == "Binds" then
		-- rebound keys (Keybinds.clean: known actions, allowed keys, no two on one key, size cap), one write per 2 s
		local t = os.clock()
		if t - (player:GetAttribute("BindsAt") or -math.huge) < 2 then
			return nil
		end
		player:SetAttribute("BindsAt", t)
		local binds = require(Demo:WaitForChild("Keybinds")).clean(payload)
		if not binds then
			return nil
		end
		data.settings.binds = if next(binds) then binds else nil
		Profile.save(player)
		return binds
	elseif action == "Settings" then
		data.settings = sanitizeSettings(payload, data.settings)
		player:SetAttribute("ShoulderSide", data.settings.side)
		Profile.save(player)
		return data.settings
	end
	return nil
end

-- the one door for a client's fight calls (now: SA5's step-read calls, run at once by Combat.post)
local function combatDoor(player: Player, action: any, a: any, b: any, c: any, d: any, now: boolean?)
	if player:GetAttribute("InHall") then
		return -- (the hall is a safe space: no blow or cast in or out of it)
	end
	if title[player] then
		begin(player) -- (who acts has begun)
	end
	if (action == "Art" and Walls.noArts(player)) or Walls.noCast(player, action, a) then
		return -- (no arts in a Wall, no thorn in the sword's; Walls sends the note)
	end
	if now then
		Combat.handleNow(player, action, a, b, c, d)
	else
		Combat.handle(player, action, a, b, c, d)
	end
end
-- (SA5, sa_spec 7) on Server Authority these come only through the Fight context's Cmd (Combat.step) or the server's
-- own callers (Combat.intend): a client firing them on the old remote is ignored, stale or hostile alike
local SA_DROPPED = { Hit = true, WeaveAim = true, Swing = true, Block = true, Dodge = true, Weave = true, Breath = true, Lock = true } -- (Lock: SA6, Cmd 9)
combatEvent.OnServerEvent:Connect(function(player, action, a, b, c, d)
	if DemoConfig.SA and SA_DROPPED[action] then
		return
	end
	combatDoor(player, action, a, b, c, d)
end)
if DemoConfig.SA then
	Combat.door = function(player: Player, action: any, a: any, b: any, c: any, d: any)
		combatDoor(player, action, a, b, c, d, true)
	end
end

----- Players -----
local function onPlayer(player: Player)
	if DemoConfig.SA and not player:FindFirstChild("Fight") then
		-- (SA3) the fight's keys: an InputContext must sit under its Player, so each gets a copy of the template
		local ctx = (ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("Fight") :: InputContext):Clone()
		ctx.Enabled = true
		ctx.Parent = player
	end
	local data = Profile.load(player) -- (yields on the DataStore)
	if not player.Parent then
		return
	end
	player:SetAttribute("ShoulderSide", data.settings.side)
	applyRace(player) -- (before the saved loadout comes back: readyArts and readyThorn check it against the race)
	Progress.mirror(player) -- (realm, eyes and counters from the save, never from the attribute)
	player:GetAttributeChangedSignal("Star"):Connect(function()
		applyVitals(player) -- (a Wall's break is felt at once)
	end)
	player:GetAttributeChangedSignal("Path"):Connect(function() -- (owner 12-08: choosing magic empties the thorn banks; a freed path fills them again)
		readyThorn(player)
		remember(player)
	end)
	-- the saved look keeps its origin (spawnBody redresses a choice of another), and the saved loadout comes back
	local saved = data.choice and data.choice.origin
	player:SetAttribute("Origin", if typeof(saved) == "string" and DemoConfig.ORIGINS[saved] then saved else originOf(player))
	-- the saved style and Nature, or the defaults (not written: nothing was chosen yet)
	for attr, p in PICKS do
		local value = (data :: any)[p.field]
		player:SetAttribute(attr, if typeof(value) == "string" and p.from[value] then value else p.default)
	end
	savedLoadout(player, data)
	title[player] = workspace:GetServerTimeNow() + TITLE
	task.delay(TITLE, begin, player)
	spawnBody(player)
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	-- combat logging: leaving while downed, or soon after a blow, is a death (onDeath skips the hall, a Wall's
	-- pocket and a shutdown); release below writes what it leaves in memory
	local body = bodies[player]
	bodies[player], title[player] = nil, nil
	-- (in Studio, Stop fires PlayerRemoving before BindToClose: count a leave only when Demo.CombatLogTest is set)
	local logRule = not game:GetService("RunService"):IsStudio() or Demo:GetAttribute("CombatLogTest") == true
	if logRule and body and (Downed.isDown(body) or workspace:GetServerTimeNow() - (body:GetAttribute("BlowAt") or -math.huge) < DemoConfig.PLAYER.combatLog) then
		if onDeath(player, body) == "end" then
			Profile.wipe(player)
		end
	end
	if deathHooks[player] then
		deathHooks[player]:Disconnect()
		deathHooks[player] = nil
	end
	Combat.forget(player)
	-- nobody stays stuck carrying, or carried by, someone who left
	if body then
		Downed.drop(body)
	end
	for _, other in Players:GetPlayers() do
		if other.Character and other.Character:GetAttribute("Carrying") == player.Name then
			Downed.drop(other.Character)
		end
	end
	Walls.leave(player) -- (a leave is a fail: its rest is written by the release)
	Profile.release(player)
end)

----- Grip dummies -----
-- four bodies, each dressed as one of the old origins' NPCs, lie downed beside the training dummies for good, to
-- grip; once one is gripped another lies down in its place
local yardAt = Vector3.new(30, 0, -30)
local GRIP_DUMMIES = {
	{ origin = "noble", at = yardAt + Vector3.new(8, 0, -18) },
	{ origin = "runaway", at = yardAt + Vector3.new(17, 0, -12) },
	{ origin = "blade", at = yardAt + Vector3.new(29, 0, -13) },
	{ origin = "upstart", at = yardAt + Vector3.new(38, 0, -19) },
}

local function layDummy(slot: number)
	local spec = GRIP_DUMMIES[slot]
	local body = buildBody(nil)
	body.Name = "Fallen" .. slot
	body.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	Outfit.dress(body, Outfit.default(spec.origin))
	local animate = body:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	local humanoid = body:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local ground = workspace:Raycast(spec.at + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0))
	local at = if ground then ground.Position else spec.at
	-- laid on its back, at a random heading
	body:PivotTo(CFrame.new(at + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0) * CFrame.Angles(math.pi / 2, 0, 0))
	body.Parent = workspace
	task.wait(0.3)
	Downed.down(body, math.huge)
	body:GetAttributeChangedSignal("Downed"):Once(function()
		task.wait(4)
		body:Destroy()
		layDummy(slot)
	end)
end
for slot in GRIP_DUMMIES do
	task.spawn(layDummy, slot)
end

Enemies.spawnAll() -- (the training dummies in workspace.DemoMarkers)

-- an NPC never climbs: with the state off its humanoid stops casting for ladders every step (LadderRaycast)
local function noClimb(d: Instance)
	if d:IsA("Humanoid") then
		task.defer(function()
			if d.Parent and not Players:GetPlayerFromCharacter(d.Parent) then
				d:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
			end
		end)
	end
end
for _, d in workspace:GetDescendants() do
	noClimb(d)
end
workspace.DescendantAdded:Connect(noClimb)
