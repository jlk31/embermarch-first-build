--!strict
-- RollServer
-- The bloodline spins on the server (race_lineage_plan 9, 12.3, 14 R2). What Robux buys is ServerScriptService.Demo.Shop.
--   Spin {layer, paid}      one Seed planted, a free one first; a bought one only when asked (paid = true, R8): the server rolls (Rolls.roll, one Random), spends the Seed, steps the
--                           pity, gives Shards, marks the Codex, writes the pending result and the log, saves, then
--                           answers { key, tier, lustrous }. The client only animates it.
--   Keep {layer, choice, pick}   wear | store | letgo. Wear turns the old one into Shards, as a let-go does. Store needs
--                           a bought slot (no free ones, owner 2026-12-02); pick: the entry to replace when it is full.
--   Buy {key} / Theme {key} / Convert   (layer too) Shop's: a price row, a theme worn, a restricted account's bought Seed.
--   Exchange {layer, key}   Shards for a result of your choice (a direct pick, never a Seed): it becomes the pending.
--   Swap / Release {layer, index}   a stored result worn (free; drop = true when the worn one has no bought slot to go
--                           to: view swapLoses) / let go for Shards. Lock {layer, on}. Choose {layer}:
--                           a Seed of your choice given to a layer. BloodView: the screen's numbers.
--   Graft {layer = "trait", host, key}   a graft worn on a host move, "" takes it off (chosen, not rolled: 8.3).
-- Every change: profile loaded, in the hall or at a brazier, not in a fight (or struck in the last 20 s), hurt, downed, a Wall or the PvP hold,
-- once a second. A pending result is saved before it is shown, so it survives a disconnect.
-- Free Seeds (9.6): a new life (Profile, once a week), each Wall broken and each new Eye (Progress.onPass), once an
-- account (bl.best: a wipe can't farm them), the daily one.
-- Trait hands (6.1, R3): a Trait Seed draws a hand of 3 (Keep takes card = 1..3 and, to replace, slot = 1..3). Every card
-- not taken is a Trait Shard. Slots open by Eye (0 / III / VI); traits past the open slots sleep (RollServer.awake).
-- Container: ServerScriptService.Demo

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local Rolls = require(Demo:WaitForChild("Rolls"))
local Lineage = require(Demo:WaitForChild("Lineage"))
local DemoConfig = require(Demo:WaitForChild("DemoConfig"))
local clock = DemoConfig.clock -- (SA 2.1: time() on SA, os.clock on the old path)
local Profile = require(script.Parent:WaitForChild("Profile"))
local Progress = require(script.Parent:WaitForChild("Progress"))
local Line = require(script.Parent:WaitForChild("Line"))
local Shop = require(script.Parent:WaitForChild("Shop"))

local RollServer = {}

RollServer.fx = nil :: RemoteEvent? -- (wired by DemoServer)
-- a worn result changed (DemoServer: the race's kit and leans on the body)
RollServer.onWear = nil :: ((Player, string) -> ())?

RollServer.ACTIONS = { BloodView = true, Spin = true, Keep = true, Exchange = true, Swap = true, Release = true, Lock = true, Choose = true, Graft = true, Buy = true, Theme = true, Convert = true }
local ANYWHERE = { Lock = true, Choose = true, Buy = true, Theme = true, Convert = true } -- (no hall or brazier needed)
local PLANT = { race = true, echo = true, trait = true, mark = true }
local EVERY = 1 -- s between changes (plan 12.3)
local BRAZIER = 14 -- studs from a Meditate brazier
local LOG = 200
local CHOICE_DAILY = Rolls.FREE_SEEDS.daily.store -- unspent Seeds of your choice the daily one stops at

local rng = Random.new()
local lastAt: { [Player]: number } = setmetatable({} :: any, { __mode = "k" })
local busy: { [Player]: boolean } = setmetatable({} :: any, { __mode = "k" })
local played: { [Player]: number } = setmetatable({} :: any, { __mode = "k" }) -- s played this session (daily Seed)

local NAMES = { race = "Race", echo = "Skill", trait = "Perks", mark = "Color" } -- (players' words, as on the spin screen)

----- what a player wears, as the roll sees it -----
-- race "" (none chosen yet) is worn as Ashgraft, so a spin never lands on it either
local function worn(data: any, layer: string): string?
	if layer == "trait" then
		return nil
	end
	local k = data.line[layer]
	if layer == "race" and k == "" then
		return Line.DEFAULT_RACE
	end
	return if k ~= "" then k else nil
end

local function stateFor(data: any, layer: string): any
	local owned = nil
	if layer == "trait" then
		-- (slotted only: if the Seedbed counted, bought slots would raise the odds of the rest)
		owned = {}
		for _, k in data.line.traits do
			owned[k] = true
		end
	end
	return { wear = worn(data, layer), owned = owned, pity = data.bl.pity[layer] }
end

----- trait slots (6.1) -----
-- the slots open at this life's Eye
function RollServer.open(data: any): number
	return Rolls.slotsAt(#data.prog.eyes)
end
-- the slotted traits that act: those past the open slots sleep (a wipe takes the Eyes, not the traits)
function RollServer.awake(data: any): { string }
	return table.move(data.line.traits, 1, math.min(#data.line.traits, RollServer.open(data)), 1, {})
end

----- grafts (8.3) -----
-- the graft slots open at this life's Eye (the Line: every host), and the grafts that act. None before the Path Choice:
-- a realm II graft worn from before sleeps until then (pc_p3_spec 1.3)
function RollServer.graftSlots(player: Player, data: any): number
	if Line.gate(player) == nil then
		local n = 0
		for _, h in Rolls.GRAFT_HOSTS do
			n += if h.path == nil then 1 else 0 -- (every host of the Line's: the spell hosts are the magic path's)
		end
		return n
	end
	return if data.prog.path == "" then 0 else Rolls.graftAt(Rolls.GRAFT_SLOTS, #data.prog.eyes)
end
function RollServer.grafts(player: Player, data: any): { [string]: string }
	local open = {}
	for _, h in Rolls.GRAFT_HOSTS do
		if Rolls.hostOpen(h, data.prog.path, data.prog.realm) then
			open[h.key] = data.line.grafts[h.key]
		end
	end
	return Rolls.graftsAwake(open, RollServer.graftSlots(player, data))
end
-- a graft onto a host, or off it (""): the new set, or nil and the words why not. One per host, each worn once.
-- path, realm: a spell host opens only on its path (Rolls.hostOpen)
local function graftIn(grafts: any, slots: number, host: any, key: any, path: string?, realm: number?): (any, string?)
	local out = table.clone(grafts)
	if key == "" and typeof(host) == "string" and out[host] then
		out[host] = nil
		return out
	end
	local row = nil
	for _, h in Rolls.GRAFT_HOSTS do
		row = if h.key == host then h else row
	end
	if typeof(host) ~= "string" or typeof(key) ~= "string" or not Rolls.graftFits(key, host) or not (row and Rolls.hostOpen(row, path, realm)) then
		return nil, "That graft does not go there."
	end
	out[host] = key
	local n = 0
	for h, k in out do
		n += 1
		if k == key and h ~= host then
			return nil, "You already wear that graft on another move."
		end
	end
	if n > slots then
		return nil, if slots == 0 then "The first graft slot opens at Eye II." else "Every open graft slot is full. Take one off first."
	end
	return out
end

----- where and when a change may happen -----
local function atBrazier(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, prompt in CollectionService:GetTagged("Meditate") do
		local p = prompt.Parent
		local at = if p and p:IsA("BasePart") then p.Position elseif p and p:IsA("Attachment") then p.WorldPosition else nil
		if at and (at - root.Position).Magnitude <= BRAZIER then
			return true
		end
	end
	return false
end

-- the fight test: struck lately, fighting, in PvP or hurt. Also the dev panel's grants (DemoServer, DV2). nil, or the words
function RollServer.inFight(player: Player): string?
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	if not body or not hum then
		return nil
	end
	local struck = workspace:GetServerTimeNow() - (body:GetAttribute("BlowAt") or -math.huge) < DemoConfig.PLAYER.combatLog
	if struck or Progress.fighting(player) or Lineage.inPvp(player) or hum.Health < hum.MaxHealth - 0.5 then
		return "Not in a fight, and not while hurt."
	end
	return nil
end
-- devs who may spin away from a brazier (the dev panel's Spin anywhere; DemoServer sets it, isDev only)
RollServer.devAnywhere = setmetatable({} :: any, { __mode = "k" }) :: { [Player]: boolean }

-- nil when this player may change their bloodline now, else the words why not
local function refuse(player: Player): string?
	local data = Profile.get(player)
	if not data then
		return "Your save is still loading."
	end
	if player:GetAttribute("InTrial") then
		return "Not inside a Wall."
	end
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	if not body or not hum or hum.Health <= 0 or body:GetAttribute("Downed") then
		return "Not while you are down."
	end
	local fight = RollServer.inFight(player)
	if fight then
		return fight
	end
	if not player:GetAttribute("InHall") and not atBrazier(player) and not RollServer.devAnywhere[player] then
		return "Plant in the hall or at a brazier."
	end
	return nil
end

----- the screen's numbers -----
-- the hand chances walk every 3-card hand, so a player's last answer is kept while what they slot and their pity stay the same
local hands: { [Player]: { id: string, chance: any } } = setmetatable({} :: any, { __mode = "k" })
local function handChance(player: Player, data: any, state: any): any
	local p = data.bl.pity.trait
	local id = table.concat(data.line.traits, ",") .. "|" .. p.thorn .. "|" .. p.heart
	if not hands[player] or hands[player].id ~= id then
		hands[player] = { id = id, chance = Rolls.handChance(state) }
	end
	return hands[player].chance
end

function RollServer.view(player: Player): any
	local data: any = Profile.get(player)
	if not data then
		return nil
	end
	local bl = data.bl
	local out: any = { layers = {}, choice = bl.choice, generation = bl.generation, live = Profile.isLive(player), codex = bl.codex, why = refuse(player),
		daily = bl.daily // 86400 >= os.time() // 86400, -- (today's free spin is taken)
		grafts = data.line.grafts, graftSlots = RollServer.graftSlots(player, data), shop = Shop.view(player, bl) }
	for _, layer in Rolls.LAYERS do
		local state = stateFor(data, layer)
		local odds, guard = Rolls.oddsFor(layer, state)
		local spins = 0
		local lost, seen = {}, { [worn(data, layer) or ""] = true } -- the names this layer let go or took off, newest first (at most 7, once each)
		for i = #bl.log, 1, -1 do
			local e = bl.log[i]
			if e.layer == layer and (e.src == "free" or e.src == "paid") then
				spins += 1
			end
			local k = if e.layer ~= layer or e.src ~= "keep" or layer == "trait" then nil elseif e.choice == "letgo" then e.key elseif e.choice == "wear" then e.old else nil
			if type(k) == "string" and k ~= "" and not seen[k] and #lost < 7 then
				seen[k] = true
				table.insert(lost, k)
			end
		end
		out.layers[layer] = {
			free = bl.seeds[layer].free, paid = bl.seeds[layer].paid, shards = bl.shards[layer], pity = bl.pity[layer] or {},
			bed = bl.bed[layer], slots = bl.spots[layer], swapLoses = #bl.bed[layer] > bl.spots[layer], wear = worn(data, layer), chosen = data.line[layer] ~= "",
			lustrous = layer == "race" and data.line.lustrous, locked = bl.locks[layer] == true, pending = bl.pending[layer],
			odds = odds, guard = guard, spins = spins, plant = PLANT[layer] == true, traits = if layer == "trait" then data.line.traits else nil,
			open = if layer == "trait" then RollServer.open(data) else nil, eye = #data.prog.eyes, lost = lost,
			chance = if layer == "trait" then handChance(player, data, state) else nil, -- (each live trait's chance to be in the next hand)
		}
	end
	return out
end

----- the log and the Codex -----
local function log(bl: any, e: any)
	e.t = os.time()
	table.insert(bl.log, e)
	while #bl.log > LOG do
		table.remove(bl.log, 1)
	end
end

local function shard(bl: any, layer: string, n: number)
	bl.shards[layer] = math.min(Rolls.SHARDS.cap, bl.shards[layer] + n)
end

local function inBed(bl: any, layer: string, key: string): boolean
	for _, e in bl.bed[layer] do
		if e.key == key then
			return true
		end
	end
	return false
end

----- the changes -----
local function spin(player: Player, data: any, layer: string, paid: boolean): (boolean, any)
	local bl = data.bl
	if not PLANT[layer] then
		return false, if layer == "trait" then "Trait hands open in a later update. Your Trait Seeds are kept." else "No such lectern."
	end
	if bl.pending[layer] then
		return false, "Choose for the result you have first."
	end
	-- (free first, whatever was asked; a bought one is never spent by a press that did not name it)
	local src = if bl.seeds[layer].free > 0 then "free" else "paid"
	if src == "paid" then
		if not paid then
			return false, "No free " .. NAMES[layer] .. " Seed left."
		elseif bl.seeds[layer].paid <= 0 then
			return false, "No " .. NAMES[layer] .. " Seed left."
		end
		local why = Shop.noPlant(player, bl)
		if why then
			return false, why
		end
	end
	local state = stateFor(data, layer)
	local res = Rolls.roll(layer, state, if layer == "trait" then { rng:NextNumber(), rng:NextNumber(), rng:NextNumber() } else rng:NextNumber())
	if not res then
		return false, "Nothing is left to roll on this layer."
	end
	local before = table.clone(bl.pity[layer] or {})
	bl.seeds[layer][src] -= 1
	if src == "paid" then
		Shop.planted(bl)
	end
	if bl.pity[layer] then
		bl.pity[layer] = Rolls.pityStep(layer, bl.pity[layer], res.tier) -- (a hand counts by its best card)
	end
	if layer == "trait" then
		-- a hand never holds a trait you slot, and gives no duplicate Shards (2 cards are Shards already)
		local new = {}
		for i, k in res.hand do
			new[i] = bl.codex.trait[k] == nil
			bl.codex.trait[k] = bl.codex.trait[k] or os.time()
		end
		shard(bl, layer, Rolls.SHARDS.perSpin)
		bl.pending.trait = { hand = res.hand, tier = res.tier, new = new }
		log(bl, { layer = layer, src = src, key = table.concat(res.hand, ","), tier = res.tier, pity = before })
		Profile.flush(player)
		return true, bl.pending.trait
	end
	local dup = bl.codex[layer][res.key] ~= nil -- (landed before: the Codex, not the Seedbed, or bought slots would pay Shards)
	shard(bl, layer, Rolls.SHARDS.perSpin + (if dup then Rolls.SHARDS.duplicate else 0))
	if not dup then
		bl.codex[layer][res.key] = os.time()
	end
	bl.pending[layer] = { key = res.key, tier = res.tier, lustrous = res.lustrous, new = not dup, dup = dup }
	log(bl, { layer = layer, src = src, key = res.key, tier = res.tier, lustrous = res.lustrous, pity = before })
	Profile.flush(player) -- (saved before it is shown: a disconnect keeps it)
	return true, bl.pending[layer]
end

-- a worn result coming off for a stored one (Swap; at: where that one was): into its place while a bought slot holds it,
-- else let go (an old save's free slot takes nothing new in)
local function shelve(bl: any, layer: string, at: number, entry: any)
	table.remove(bl.bed[layer], at)
	if entry and #bl.bed[layer] < bl.spots[layer] then
		table.insert(bl.bed[layer], at, entry)
	elseif entry then
		shard(bl, layer, Rolls.SHARDS.letGo)
	end
end

-- nil when a result may be stored (pick: over that entry when full), else the words why not
local function noStore(bl: any, layer: string, pick: any): string?
	if bl.spots[layer] <= 0 then
		return "You have no save slot."
	elseif #bl.bed[layer] >= bl.spots[layer] and not (typeof(pick) == "number" and bl.bed[layer][pick]) then
		return "Your Seedbed is full. Pick one to replace, or let it go."
	end
	return nil
end
local function store(bl: any, layer: string, pick: any, entry: any)
	if #bl.bed[layer] < bl.spots[layer] then
		table.insert(bl.bed[layer], entry)
	else
		bl.bed[layer][pick] = entry
		shard(bl, layer, Rolls.SHARDS.letGo) -- (the one it replaced)
	end
end

local function wear(player: Player, data: any, layer: string, e: any)
	data.line[layer] = e.key
	if layer == "race" then
		data.line.lustrous = e.lustrous == true
	end
	if RollServer.onWear then
		RollServer.onWear(player, layer)
	end
end

-- a trait into slot (1..open: over the one there, which is returned too), or into the next open slot. nil when it may
-- not: the words why. Legal: one per family, within the 10 points (Rolls.legal)
local function slotIn(data: any, key: string, slot: any): (any, string?, string?)
	local open = RollServer.open(data)
	local traits = table.clone(data.line.traits)
	local old = nil
	if typeof(slot) == "number" and slot >= 1 and slot <= open and traits[slot] then
		old = traits[slot]
		traits[slot] = key
	elseif #traits < open then
		table.insert(traits, key)
	else
		return nil, nil, if open < #Rolls.TRAIT_SLOTS then "Every open slot is full. Pick one to replace. More open at Eyes III and VI." else "Every slot is full. Pick one to replace."
	end
	local ok, why = Rolls.legal(traits)
	if not ok then
		return nil, nil, `Not with what you slot: {why}.`
	end
	return traits, old
end

-- a worn result no bought slot can take is only destroyed when the press said so (p.drop)
local function noDrop(bl: any, layer: string, old: any, p: any): string?
	return if old and old ~= "" and #bl.bed[layer] > bl.spots[layer] and p.drop ~= true then "You lose what you wear. Press again." else nil
end

local function bedEntry(key: string): any
	return { key = key, tier = Rolls.BY.trait[key].tier, lustrous = false }
end

-- a trait hand (6.1): one card worn into a slot or stored, or all let go. Every card not taken is a Trait Shard
local function keepTrait(player: Player, data: any, p: any, choice: any, card: any, slot: any, pick: any): (boolean, string?)
	local bl = data.bl
	local key = typeof(card) == "number" and p.hand[card]
	if (choice == "wear" or choice == "store") and not key then
		return false, "Pick a card first."
	end
	if choice ~= "letgo" and key and inBed(bl, "trait", key) then
		return false, "That one is in your Seedbed already."
	end
	if choice == "wear" then
		local traits, old, why = slotIn(data, key, slot)
		if not traits then
			return false, why
		end
		if old then
			shard(bl, "trait", Rolls.SHARDS.letGo)
		end
		data.line.traits = traits
	elseif choice == "store" then
		local why = noStore(bl, "trait", pick)
		if why then
			return false, why
		end
		store(bl, "trait", pick, bedEntry(key))
	elseif choice ~= "letgo" then
		return false, "Wear it, store it or let it go."
	end
	shard(bl, "trait", (#p.hand - (if choice == "letgo" then 0 else 1)) * Rolls.SHARDS.unpickedCard)
	bl.pending.trait = nil
	log(bl, { layer = "trait", src = "keep", key = key or table.concat(p.hand, ","), tier = p.tier, choice = choice })
	if choice == "wear" and RollServer.onWear then
		RollServer.onWear(player, "trait")
	end
	Profile.flush(player)
	return true
end

local function keep(player: Player, data: any, layer: string, choice: any, pick: any, card: any, slot: any): (boolean, string?)
	local bl = data.bl
	local p = bl.pending[layer]
	if not p then
		return false, "Nothing waits on this lectern."
	end
	if layer == "trait" then
		return keepTrait(player, data, p, choice, card, slot, pick)
	end
	local entry = { key = p.key, tier = p.tier, lustrous = p.lustrous == true }
	local old = if choice == "wear" then worn(data, layer) else nil -- (the Ledger strikes it on a twig)
	if choice == "wear" then
		if bl.locks[layer] then
			return false, "This layer is locked. Unlock it to wear a new one."
		end
		if data.line[layer] ~= "" then
			shard(bl, layer, Rolls.SHARDS.letGo) -- (the old one is let go: the button said so)
		end
		wear(player, data, layer, entry)
	elseif choice == "store" then
		local why = noStore(bl, layer, pick)
		if why then
			return false, why
		end
		store(bl, layer, pick, entry)
	elseif choice == "letgo" then
		shard(bl, layer, Rolls.SHARDS.letGo)
	else
		return false, "Wear it, store it or let it go."
	end
	bl.pending[layer] = nil
	log(bl, { layer = layer, src = "keep", key = p.key, tier = p.tier, choice = choice, old = old })
	Profile.flush(player)
	return true
end

local function exchange(player: Player, data: any, layer: string, key: any): (boolean, string?)
	local bl = data.bl
	local row = typeof(key) == "string" and Rolls.BY[layer][key]
	if not row or (layer == "trait" and row.live == false) then
		return false, "No such result."
	end
	if bl.pending[layer] then
		return false, "Choose for the result you have first."
	end
	if key == worn(data, layer) or (layer == "trait" and (stateFor(data, layer).owned[key] or inBed(bl, layer, key))) then
		return false, "You already have it."
	end
	local cost = Rolls.SHARDS.exchange[row.tier]
	if bl.shards[layer] < cost then
		return false, "Not enough Shards."
	end
	bl.shards[layer] -= cost
	local new = bl.codex[layer][key] == nil
	if new then
		bl.codex[layer][key] = os.time()
	end
	bl.pending[layer] = if layer == "trait" then { hand = { key }, tier = row.tier, new = { new }, exchange = true }
		else { key = key, tier = row.tier, lustrous = false, new = new, exchange = true }
	log(bl, { layer = layer, src = "exchange", key = key, tier = row.tier })
	Profile.flush(player)
	return true
end

local function change(player: Player, data: any, action: string, layer: string, p: any): (boolean, any)
	local bl = data.bl
	if action == "Spin" then
		return spin(player, data, layer, p.paid == true)
	elseif action == "Keep" then
		return keep(player, data, layer, p.choice, p.pick, p.card, p.slot)
	elseif action == "Exchange" then
		return exchange(player, data, layer, p.key)
	elseif action == "Swap" or action == "Release" then
		local e = typeof(p.index) == "number" and bl.bed[layer][p.index]
		if not e then
			return false, "Nothing in that bed."
		end
		if action == "Release" then
			table.remove(bl.bed[layer], p.index)
			shard(bl, layer, Rolls.SHARDS.letGo)
		else
			if layer == "trait" then
				-- a stored trait into a slot (over the one there: they change places)
				local traits, old, why = slotIn(data, e.key, p.slot)
				why = if traits then noDrop(bl, layer, old, p) else why
				if why then
					return false, why
				end
				shelve(bl, "trait", p.index, old and bedEntry(old))
				data.line.traits = traits
				if RollServer.onWear then
					RollServer.onWear(player, "trait")
				end
				log(bl, { layer = layer, src = "swap" })
				Profile.flush(player)
				return true
			elseif bl.locks[layer] then
				return false, "This layer is locked. Unlock it to wear a new one."
			end
			local old = data.line[layer]
			local why = noDrop(bl, layer, old, p)
			if why then
				return false, why
			end
			shelve(bl, layer, p.index, old ~= "" and { key = old, tier = Rolls.BY[layer][old].tier, lustrous = layer == "race" and data.line.lustrous })
			wear(player, data, layer, e)
		end
	elseif action == "Lock" then
		if layer ~= "race" and layer ~= "echo" then
			return false, "Locks are for Race and Echo."
		end
		bl.locks[layer] = p.on == true
		Profile.save(player) -- (nothing spent: the throttled write will do, and the log keeps its room for rolls)
		return true
	elseif action == "Graft" then
		if p.key ~= "" and data.prog.path == "" and Line.gate(player) ~= nil then
			return false, "Choose your path first." -- (taking one off still works)
		end
		local grafts, why = graftIn(data.line.grafts, RollServer.graftSlots(player, data), p.host, p.key, data.prog.path, data.prog.realm)
		if not grafts then
			return false, why
		end
		data.line.grafts = grafts
		if RollServer.onWear then
			RollServer.onWear(player, "trait") -- (the Graft_ mirrors)
		end
		Profile.save(player) -- (chosen freely, nothing spent)
		return true
	elseif action == "Choose" then
		if bl.choice <= 0 then
			return false, "No Seed of your choice to give."
		end
		if bl.seeds[layer].free >= Rolls.SEEDS.cap then
			return false, "That bank is full."
		end
		bl.choice -= 1
		bl.seeds[layer].free += 1
	elseif action == "Buy" then
		if bl.pending[layer] then
			return false, "Choose for the result you have first." -- (never a purchase on top of a reveal)
		end
		return Shop.buy(player, data, p.key)
	elseif action == "Theme" then
		local ok, why = Shop.theme(bl, p.key)
		if ok then
			Profile.save(player)
		end
		return ok, why
	elseif action == "Convert" then
		local ok, why = Shop.convert(player, bl, layer)
		if not ok then
			return false, why
		end
	else
		return false, nil
	end
	log(bl, { layer = layer, src = string.lower(action) })
	Profile.flush(player)
	return true
end

-- one Request: { ok, why, result, view }
function RollServer.request(player: Player, action: string, payload: any): any
	local data: any = Profile.get(player)
	if not data then
		return nil
	end
	if action == "BloodView" then
		return RollServer.view(player)
	end
	local p = if typeof(payload) == "table" then payload else {}
	local layer = p.layer
	if typeof(layer) ~= "string" or not Rolls.ROWS[layer] then
		return { ok = false, why = "No such lectern." }
	end
	local now = clock()
	if busy[player] or now - (lastAt[player] or -EVERY) < EVERY then
		return { ok = false, why = "One moment." } -- (no view: a spammed press must cost nothing; the screen keeps its own)
	end
	-- (ANYWHERE: nothing on the body changes; still not in a fight)
	local why = refuse(player)
	if why and not (ANYWHERE[action] and why == "Plant in the hall or at a brazier.") then
		return { ok = false, why = why, view = RollServer.view(player) }
	end
	lastAt[player] = now
	busy[player] = true
	local ok, res = change(player, data, action, layer, p)
	busy[player] = nil
	return { ok = ok, why = if ok then nil else res, result = if ok and action == "Spin" then res else nil, view = RollServer.view(player) }
end

----- free Seeds (9.6) -----
local function tell(player: Player, text: string)
	if RollServer.fx and player.Parent then
		RollServer.fx:FireClient(player, "Seeds", text)
	end
end

Shop.onGrant = tell

-- n free Seeds of a layer, or of your choice (layer "choice"); not saved here (the caller saves). src: the log's ("dev" from
-- the dev panel, so a dev Seed is told apart; default "grant")
function RollServer.grant(player: Player, layer: string, n: number, why: string, src: string?)
	local data: any = Profile.get(player)
	if not data then
		return
	end
	local bl = data.bl
	if layer == "choice" then
		bl.choice = math.min(Rolls.SEEDS.cap, bl.choice + n)
	else
		bl.seeds[layer].free = math.min(Rolls.SEEDS.cap, bl.seeds[layer].free + n)
	end
	log(bl, { layer = layer, src = src or "grant", n = n, why = why })
	tell(player, `{why}: {n} free {if layer == "choice" then "" else NAMES[layer] .. " "}spin{if n > 1 then "s" else ""}{if layer == "choice" then " for any tab" else ""}.`)
end

-- a Wall broken (Progress.pass, before its write): the first clear gives a Seed of your choice, a new Eye a Trait
-- Seed, and Eyes III, V and VI their extra. Each once an account (bl.best), not once a life
function RollServer.passed(player: Player, first: boolean, eye: number?)
	local data: any = Profile.get(player)
	if not data then
		return
	end
	local best, wall = data.bl.best, data.prog.realm -- (Progress.pass has set the realm)
	if first and wall > best.wall then
		best.wall = wall
		RollServer.grant(player, "choice", Rolls.FREE_SEEDS.wallFirstClear, "First clear of a Wall")
	end
	if eye and RollServer.onWear then
		RollServer.onWear(player, "trait") -- (a slot opened at Eye III or VI: a sleeping trait wakes)
	end
	if eye and eye > best.eye then
		best.eye = eye
		if table.find(Rolls.TRAIT_SLOTS, eye) then
			RollServer.grant(player, "trait", 1, "A new perk slot") -- (6.1: the slot's free hand)
		end
		for layer, n in Rolls.FREE_SEEDS.eachEye do
			RollServer.grant(player, layer, n, "A new Eye")
		end
		for layer, n in Rolls.FREE_SEEDS.eye[eye] or {} do
			RollServer.grant(player, layer, n, "Eye " .. eye)
		end
	end
end

-- the daily Seed: after 15 min of play in a UTC day, one Seed of your choice, while fewer than 3 wait
-- shortcut: minutes count per session (a rejoin starts again at 0); keep them in bl if players complain
local DAILY = Rolls.FREE_SEEDS.daily.minutes * 60
task.spawn(function()
	local STEP = 30
	while true do
		task.wait(STEP)
		for _, player in Players:GetPlayers() do
			local data: any = Profile.get(player)
			if data then
				played[player] = (played[player] or 0) + STEP
				local bl = data.bl
				local today = os.time() // 86400
				if played[player] >= DAILY and bl.daily // 86400 < today and bl.choice < CHOICE_DAILY then
					bl.daily = os.time()
					RollServer.grant(player, "choice", Rolls.FREE_SEEDS.daily.seeds, "Today's spin")
					Profile.save(player)
				end
			end
		end
	end
end)

----- Studio or the owner: Seeds and pity by hand (tests) -----
-- Studio only (Shop): { paid = n (bought Seeds), spots = n, policy = "open" | "restricted" | "checking" | "" (the real one),
-- receipt = { key, id } (a pretend receipt, no Robux: answers the decision), day = n (paid Seeds planted today),
-- pend = key (a waiting result, to look at its spin) }
-- payload { layer, seeds = n, pity = { counter = n }, clear = true (pending gone), shards = n, eyes = n (Studio: the trait slots) }
function RollServer.dev(player: Player, payload: any): any
	local data: any = Profile.get(player)
	local layer = payload.layer
	if not data or typeof(layer) ~= "string" or not Rolls.ROWS[layer] then
		return false
	end
	local bl = data.bl
	-- (DV2: every field changed here leaves a log line, src "dev", so a dev's hand is told apart in the history)
	local function noted(field: string, from: any, to: any)
		log(bl, { layer = layer, src = "dev", field = field, from = from, to = to })
	end
	-- graft, mark and trait (DV2): checked like the real ones, only the brazier and the chosen path skipped
	if typeof(payload.graft) == "table" then
		local grafts, why = graftIn(data.line.grafts, RollServer.graftSlots(player, data), payload.graft.host, payload.graft.key, data.prog.path, data.prog.realm)
		if not grafts then
			return { ok = false, msg = why }
		end
		noted("graft", data.line.grafts[payload.graft.host] or "", payload.graft.key)
		data.line.grafts = grafts
		if RollServer.onWear then
			RollServer.onWear(player, "trait") -- (the Graft_ mirrors)
		end
	elseif payload.mark ~= nil then
		if payload.mark ~= "" and not (typeof(payload.mark) == "string" and Rolls.BY.mark[payload.mark]) then
			return { ok = false, msg = "No such mark." }
		end
		noted("mark", data.line.mark, payload.mark)
		data.line.mark = payload.mark
		if RollServer.onWear then
			RollServer.onWear(player, "mark")
		end
	elseif payload.trait ~= nil or payload.traitsClear == true then
		local traits = {}
		if payload.traitsClear ~= true then
			local row = typeof(payload.trait) == "string" and Rolls.BY.trait[payload.trait]
			if not row or row.live == false then
				return { ok = false, msg = "No such trait." }
			elseif table.find(data.line.traits, payload.trait) then
				return { ok = false, msg = "You wear that trait already." }
			end
			local t, _, why = slotIn(data, payload.trait)
			if not t then
				return { ok = false, msg = why }
			end
			traits = t
		end
		noted("traits", table.concat(data.line.traits, ","), table.concat(traits, ","))
		data.line.traits = traits
		if RollServer.onWear then
			RollServer.onWear(player, "trait")
		end
	end
	if typeof(payload.seeds) == "number" and payload.seeds == payload.seeds then
		local from = bl.seeds[layer].free
		bl.seeds[layer].free = math.clamp(math.floor(payload.seeds), 0, Rolls.SEEDS.cap)
		noted("seeds", from, bl.seeds[layer].free)
	end
	if typeof(payload.pity) == "table" and bl.pity[layer] then
		local from = table.clone(bl.pity[layer])
		for _, rule in Rolls.PITY[layer] do
			local n = payload.pity[rule.counter]
			if typeof(n) == "number" and n == n then
				bl.pity[layer][rule.counter] = math.clamp(math.floor(n), 0, rule.by - 1)
			end
		end
		noted("pity", from, table.clone(bl.pity[layer]))
	end
	if payload.clear then
		noted("pending", if bl.pending[layer] then "waiting" else "", "")
		bl.pending[layer] = nil
	end
	if typeof(payload.shards) == "number" and payload.shards == payload.shards then
		local from = bl.shards[layer]
		bl.shards[layer] = math.clamp(math.floor(payload.shards), 0, Rolls.SHARDS.cap)
		noted("shards", from, bl.shards[layer])
	end
	if typeof(payload.eyes) == "number" and payload.eyes == payload.eyes and RunService:IsStudio() then
		local eyes = {}
		for i = 1, math.clamp(math.floor(payload.eyes), 0, 8) do
			eyes[i] = data.prog.eyes[i] or "thorn"
		end
		noted("eyes", #data.prog.eyes, #eyes)
		data.prog.eyes = eyes
		Progress.mirror(player)
		if RollServer.onWear then
			RollServer.onWear(player, "trait") -- (a slot opened or closed)
		end
	end
	if RunService:IsStudio() then
		if typeof(payload.paid) == "number" and payload.paid == payload.paid then
			noted("paid", bl.seeds[layer].paid, math.clamp(math.floor(payload.paid), 0, Rolls.SEEDS.cap))
			bl.seeds[layer].paid = math.clamp(math.floor(payload.paid), 0, Rolls.SEEDS.cap)
		end
		if typeof(payload.spots) == "number" and payload.spots == payload.spots then
			noted("spots", bl.spots[layer], math.clamp(math.floor(payload.spots), 0, Rolls.SEEDBED.max[layer]))
			bl.spots[layer] = math.clamp(math.floor(payload.spots), 0, Rolls.SEEDBED.max[layer])
		end
		if typeof(payload.day) == "number" and payload.day == payload.day then
			noted("day", bl.daySpins.n, math.max(0, math.floor(payload.day)))
			bl.daySpins = { day = os.time() // 86400, n = math.max(0, math.floor(payload.day)), bought = bl.daySpins.bought }
		end
		if typeof(payload.policy) == "string" then
			Shop.force(player, if payload.policy ~= "" then payload.policy else nil)
		end
		local row = Rolls.BY[layer][payload.pend]
		if row then
			noted("pending", "", row.key)
			bl.pending[layer] = if layer == "trait" then { hand = { row.key }, tier = row.tier, new = { true } } else { key = row.key, tier = row.tier, lustrous = false, new = true }
		end
		if typeof(payload.receipt) == "table" then
			return { decision = Shop.try(player, tostring(payload.receipt.key), tostring(payload.receipt.id)), view = RollServer.view(player) }
		end
	end
	-- an Echo worn by hand ("" takes it off)
	if payload.echo == "" or (typeof(payload.echo) == "string" and Rolls.BY.echo[payload.echo]) then
		noted("echo", data.line.echo, payload.echo)
		data.line.echo = payload.echo
		if RollServer.onWear then
			RollServer.onWear(player, "echo")
		end
	end
	Profile.save(player)
	return RollServer.view(player)
end

Players.PlayerRemoving:Connect(function(player)
	played[player] = nil
end)

if RunService:IsStudio() then
	assert(worn({ line = { race = "" } }, "race") == Line.DEFAULT_RACE, "[RollServer] no race worn is Ashgraft")
	-- trait slots: one at Eye 0, the rest sleep; a family clash and a full slot row are refused, a replace is allowed
	local d = { prog = { eyes = {} }, line = { traits = { "deeplungs", "quickfeet" } }, bl = { bed = { trait = {} }, spots = { trait = 0 }, shards = { trait = 0 } } }
	local a = RollServer.awake(d)
	assert(#a == 1 and a[1] == "deeplungs" and RollServer.open(d) == 1, "[RollServer] sleeping traits")
	d.prog.eyes = { "thorn", "thorn", "thorn" }
	d.line.traits = { "deeplungs" }
	assert(slotIn(d, "longbreath") == nil and slotIn(d, "quickfeet")[2] == "quickfeet", "[RollServer] one per family")
	d.line.traits = { "deeplungs", "quickfeet" }
	local t, old = slotIn(d, "thickskin", 1)
	assert(slotIn(d, "thickskin") == nil and t[1] == "thickskin" and old == "deeplungs", "[RollServer] full slots, replace")
	-- storage: none without a bought slot; a swap out of an old free slot turns the worn one into Shards, a bought slot keeps it
	assert(noStore(d.bl, "trait", 1) == "You have no save slot.", "[RollServer] no free slots")
	d.bl.bed.trait = { bedEntry("quickfeet"), bedEntry("thickskin") }
	shelve(d.bl, "trait", 1, bedEntry("deeplungs"))
	assert(#d.bl.bed.trait == 1 and d.bl.shards.trait == Rolls.SHARDS.letGo, "[RollServer] an old free slot takes nothing in")
	d.bl.spots.trait = 1
	shelve(d.bl, "trait", 1, bedEntry("deeplungs"))
	assert(d.bl.bed.trait[1].key == "deeplungs" and noStore(d.bl, "trait") ~= nil and noStore(d.bl, "trait", 1) == nil, "[RollServer] a bought slot")
	-- a Swap destroys the worn one only when the press said so (drop); with a bought slot they change places
	local s: any = { prog = d.prog, line = { race = "ashgraft", lustrous = true, traits = { "deeplungs", "quickfeet" } }, bl = { locks = {}, log = {}, spots = { race = 0, trait = 0 },
		shards = { race = 0, trait = 0 }, bed = { race = { { key = "hedgekin" }, { key = "ironbark" } }, trait = { bedEntry("thickskin") } } } }
	local nobody = {} :: any
	assert(not change(nobody, s, "Swap", "race", { index = 1 }) and s.line.race == "ashgraft" and #s.bl.bed.race == 2 and s.bl.shards.race == 0, "[RollServer] a Swap without drop")
	assert(not change(nobody, s, "Swap", "trait", { index = 1, slot = 1 }) and s.line.traits[1] == "deeplungs" and #s.bl.bed.trait == 1 and s.bl.shards.trait == 0, "[RollServer] a trait Swap without drop")
	assert(change(nobody, s, "Swap", "race", { index = 1, drop = true }) and s.line.race == "hedgekin" and #s.bl.bed.race == 1 and s.bl.shards.race == Rolls.SHARDS.letGo, "[RollServer] a Swap with drop")
	s.bl.spots.race, s.bl.spots.trait = 1, 1
	assert(change(nobody, s, "Swap", "race", { index = 1 }) and s.line.race == "ironbark" and s.bl.bed.race[1].key == "hedgekin" and s.bl.shards.race == Rolls.SHARDS.letGo, "[RollServer] a Swap with a bought slot")
	assert(change(nobody, s, "Swap", "trait", { index = 1, slot = 1 }) and s.line.traits[1] == "thickskin" and s.bl.bed.trait[1].key == "deeplungs" and s.bl.shards.trait == 0, "[RollServer] a trait Swap with a bought slot")
	-- storage buys no luck: a full Seedbed leaves the trait odds as they were
	local full = { line = { traits = { "deeplungs" } }, bl = { pity = {}, bed = { trait = {} } } }
	local plain = Rolls.oddsFor("trait", stateFor(full, "trait"))
	for _, row in { "quickfeet", "thickskin", "brittlefury", "splitroot" } do
		table.insert(full.bl.bed.trait, bedEntry(row))
	end
	for i, o in Rolls.oddsFor("trait", stateFor(full, "trait")) do
		assert(o.key == plain[i].key and o.p == plain[i].p, "[RollServer] the Seedbed moved the odds")
	end
	-- grafts: no slot at Eye 0, only on a host it fits, each worn once, a full row refused, taking one off always allowed
	assert(graftIn({}, 0, "light", "sap") == nil and graftIn({}, 1, "heavy", "sap") == nil and graftIn({}, 1, "light", "sap").light == "sap", "[RollServer] graft fits")
	assert(graftIn({ light = "barb" }, 4, "heavy", "barb") == nil and graftIn({ light = "barb" }, 1, "heavy", "hook") == nil and next(graftIn({ light = "barb" }, 0, "light", "")) == nil, "[RollServer] graft slots")
	assert(graftIn({}, 4, {}, 5) == nil and graftIn({}, 4, "x", "barb") == nil, "[RollServer] bad graft payloads")
	assert(graftIn({}, 4, "mote", "sap", "sword", 4) == nil and graftIn({}, 4, "mote", "sap", "magic", 2) == nil and graftIn({}, 4, "mote", "sap", "magic", 3).mote == "sap"
		and graftIn({}, 4, "ray", "hook", "magic", 3) == nil and graftIn({}, 4, "ray", "hook", "magic", 4).ray == "hook", "[RollServer] spell hosts open on the magic path only")
end

return RollServer
