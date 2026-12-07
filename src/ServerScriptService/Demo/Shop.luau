--!strict
-- Shop
-- What Robux buys (race_lineage_plan 9.8 to 9.11, 12.4; R8): bought Seeds (the same pools, odds and pity as free ones),
-- Seedbed slots and Basin themes. The rows and prices are Rolls.PRICES.
--   The flag: ReplicatedStorage.Demo attribute Monetise. Unset it is on in Studio and off on live servers. Off, nothing
--   is offered; a receipt already paid is still honoured.
--   Policy: ArePaidRandomItemsRestricted, asked per player on the server. Restricted, or not answered yet: no bought
--   Seed is sold or planted (free Seeds, Shards, slots and themes stay). An unanswered check is asked again every 60 s.
--   Receipts: Seeds are credited, never rolled. The PurchaseId and what it bought are in one save write, and the receipt is
--   only answered PurchaseGranted once that write landed. The same PurchaseId never credits twice.
-- The client never prompts: Shop.buy does, after its checks, and only for a press of a Buy button.
-- Container: ServerScriptService.Demo

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local Rolls = require(Demo:WaitForChild("Rolls"))
local Profile = require(script.Parent:WaitForChild("Profile"))

local Shop = {}

Shop.onGrant = nil :: ((Player, string) -> ())? -- (wired by RollServer: the note, and the open screen's numbers)

if Demo:GetAttribute("Monetise") == nil then
	Demo:SetAttribute("Monetise", RunService:IsStudio())
end
function Shop.on(): boolean
	return Demo:GetAttribute("Monetise") == true
end

----- the rows by key and by Developer Product id -----
local ROW: { [string]: any } = {}
local BY_ID: { [number]: any } = {}
do
	local n = 0
	for _, rows in { Rolls.PRICES.random, Rolls.PRICES.fixed } do
		for _, row in rows :: { any } do
			n += 1
			ROW[row.key] = row
			-- (Studio: a row with no product yet answers to a negative id, so a receipt can be tried by hand)
			local id = if row.product > 0 then row.product elseif RunService:IsStudio() then -n else nil
			if id then
				assert(not BY_ID[id], "[Shop] two rows share product " .. id)
				BY_ID[id] = row
			end
		end
	end
end

----- policy (9.10): true = restricted, false = free to buy, nil = not answered yet (treated as restricted) -----
local policy: { [Player]: boolean } = setmetatable({} :: any, { __mode = "k" })
local forced: { [Player]: string } = setmetatable({} :: any, { __mode = "k" }) -- (Studio tests)
local RETRY = 60

local function ask(player: Player)
	while player.Parent and policy[player] == nil do
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if ok and typeof(info) == "table" and typeof(info.ArePaidRandomItemsRestricted) == "boolean" then
			policy[player] = info.ArePaidRandomItemsRestricted
			return
		end
		task.wait(RETRY)
	end
end
Players.PlayerAdded:Connect(ask)
for _, player in Players:GetPlayers() do
	task.spawn(ask, player)
end

-- "open" | "restricted" | "checking"
function Shop.policy(player: Player): string
	if forced[player] then
		return forced[player]
	end
	local p = policy[player]
	return if p == nil then "checking" elseif p then "restricted" else "open"
end
function Shop.force(player: Player, as: string?)
	forced[player] = if RunService:IsStudio() then as :: any else nil
end

local NO = {
	restricted = "Seeds for Robux are not available for your account. You can earn every Seed by play.",
	checking = "Seeds for Robux are not available right now. You can earn every Seed by play.",
}

----- the day (UTC): at most dayCap paid Seeds planted, and as many bought -----
local function today(bl: any): any
	local day = os.time() // 86400
	if bl.daySpins.day ~= day then
		bl.daySpins = { day = day, n = 0, bought = 0 }
	end
	return bl.daySpins
end

-- nil when a bought Seed may be planted now, else the words why not
function Shop.noPlant(player: Player, bl: any): string?
	local p = Shop.policy(player)
	if p ~= "open" then
		return if p == "restricted" then "Bought Seeds can't be planted on your account. They wait for you, or turn into Shards." else NO[p]
	end
	if today(bl).n >= Rolls.PRICES.dayCap then
		return `That is {Rolls.PRICES.dayCap} bought Seeds today. Come back tomorrow. Free Seeds still plant.`
	end
	return nil
end
function Shop.planted(bl: any)
	today(bl).n += 1
end

-- nil when this row may be bought now, else the words why not (pure but for the day)
local function noBuy(bl: any, row: any, how: string): string?
	if row.seeds then
		if how ~= "open" then
			return NO[how]
		elseif today(bl).bought + row.seeds > Rolls.PRICES.dayCap then
			return `At most {Rolls.PRICES.dayCap} bought Seeds a day. Come back tomorrow.`
		elseif bl.seeds[row.layer].paid + row.seeds > Rolls.SEEDS.cap then
			return "That bank is full."
		end
	elseif row.slots and bl.spots[row.layer] >= Rolls.SEEDBED.max[row.layer] then
		return "You have every save slot of this layer."
	elseif row.theme and bl.owned[row.theme] then
		return "You already have that theme."
	end
	return nil
end

-- one prompt at a time, until it is closed unbought or its receipt came: so a late receipt can't pass a cap, or buy a
-- theme twice. Forgotten after WAIT (a prompt that never answered)
local WAIT = 120
local waiting: { [Player]: { id: number, at: number } } = setmetatable({} :: any, { __mode = "k" })
MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, id: number, bought: boolean)
	local player = Players:GetPlayerByUserId(userId)
	if player and not bought and waiting[player] and waiting[player].id == id then
		waiting[player] = nil
	end
end)

-- a Buy button pressed (RollServer has checked the place, the fight and the waiting result)
function Shop.buy(player: Player, data: any, key: any): (boolean, string?)
	local row = if typeof(key) == "string" then ROW[key] else nil
	if not row or not Shop.on() then
		return false, "That is not for sale."
	end
	if not Profile.isLive(player) then
		return false, "Your save is not being written, so nothing can be bought now."
	end
	local why = noBuy(data.bl, row, Shop.policy(player))
	if why then
		return false, why
	end
	local w = waiting[player]
	if w and os.clock() - w.at < WAIT then
		return false, "Your last purchase is still closing. One moment."
	end
	if row.product <= 0 then
		return false, "Not on sale yet."
	end
	waiting[player] = { id = row.product, at = os.clock() }
	MarketplaceService:PromptProductPurchase(player, row.product)
	return true
end

----- receipts (12.4) -----
local KEEP = 500

-- what a row buys, onto the bloodline, with its PurchaseId in the same table (so in the same write). false: already there.
-- Paid for, so never refused: not by a cap, the flag or the policy (a restricted player's Seeds wait, 9.10)
local function credit(bl: any, row: any, purchase: string): boolean
	if bl.bought[purchase] then
		return false
	end
	bl.bought[purchase] = { p = row.key, t = os.time() }
	local n, oldest = 0, nil
	for id, e in bl.bought do
		n += 1
		if id ~= purchase and (not oldest or (e.t or 0) < (bl.bought[oldest].t or 0)) then
			oldest = id
		end
	end
	if n > KEEP and oldest then
		bl.bought[oldest] = nil
	end
	if row.seeds then
		bl.seeds[row.layer].paid += row.seeds
		today(bl).bought += row.seeds
	elseif row.slots then
		bl.spots[row.layer] += row.slots
	else
		bl.owned[row.theme], bl.theme = true, row.theme
	end
	return true
end

local NAMES = { race = "Race", echo = "Skill", trait = "Perks", mark = "Color" }
function Shop.receipt(info: any): Enum.ProductPurchaseDecision
	local LATER = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local row = BY_ID[info.ProductId]
	if not row then
		warn("[Shop] receipt for an unknown product " .. tostring(info.ProductId))
		return LATER
	end
	-- (Roblox sends an unfinished receipt once a join, often before the save is in: wait for it, or it waits for the next join)
	local t = os.clock()
	while player and player.Parent and not Profile.get(player) and os.clock() - t < 120 do
		task.wait(0.5)
	end
	local data: any = player and Profile.get(player)
	if not player or not data or not Profile.isLive(player) then
		return LATER -- (sent again on the next join or purchase)
	end
	local new = credit(data.bl, row, tostring(info.PurchaseId))
	if waiting[player] and waiting[player].id == info.ProductId then
		waiting[player] = nil
	end
	-- (a repeat is written again too: the first write may not have landed)
	if not Profile.flush(player) then
		return LATER
	end
	if new and Shop.onGrant then
		task.spawn(Shop.onGrant, player, if row.seeds then `Bought: {row.seeds} {NAMES[row.layer]} spin{if row.seeds > 1 then "s" else ""}.`
			elseif row.slots then `Bought: a {NAMES[row.layer]} save slot.`
			else `Bought: {Rolls.BY.theme[row.theme].name}.`)
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end
-- (the only receipt handler in the game; a second one would replace it)
MarketplaceService.ProcessReceipt = Shop.receipt

-- Studio: a receipt tried by hand (no prompt, no Robux). Returns the decision's name
function Shop.try(player: Player, key: string, purchase: string): string?
	if not RunService:IsStudio() then
		return nil
	end
	for id, row in BY_ID do
		if row.key == key then
			return Shop.receipt({ PlayerId = player.UserId, ProductId = id, PurchaseId = purchase }).Name
		end
	end
	return Shop.receipt({ PlayerId = player.UserId, ProductId = 0, PurchaseId = purchase }).Name
end

----- the rest -----
-- a bought Seed of an account that may not plant it (a confirmed answer, not a failed check): Shards, a direct exchange
function Shop.convert(player: Player, bl: any, layer: string): (boolean, string?)
	if Shop.policy(player) ~= "restricted" then
		return false, "Only for an account that can't plant bought Seeds."
	end
	if bl.seeds[layer].paid <= 0 then
		return false, "No bought Seed here."
	end
	if bl.shards[layer] + Rolls.SHARDS.paidSeed > Rolls.SHARDS.cap then
		return false, "Your Shards are full."
	end
	bl.seeds[layer].paid -= 1
	bl.shards[layer] += Rolls.SHARDS.paidSeed
	return true
end

-- a theme worn ("" takes it off)
function Shop.theme(bl: any, key: any): (boolean, string?)
	if key ~= "" and not (typeof(key) == "string" and bl.owned[key]) then
		return false, "You do not have that theme."
	end
	bl.theme = key
	return true
end

-- the screen's shop numbers (spins, buys = left today)
function Shop.view(player: Player, bl: any): any
	local d = today(bl)
	local cap = Rolls.PRICES.dayCap
	return { on = Shop.on(), policy = Shop.policy(player), spins = math.max(0, cap - d.n), buys = math.max(0, cap - d.bought), owned = bl.owned, theme = bl.theme }
end

if RunService:IsStudio() then
	-- one PurchaseId credits once, the log keeps the last 500, a wipe-proof bl is all it touches; caps and policy refuse a
	-- buy but never a receipt; a theme is sold once
	local bl = Profile.freshBl()
	assert(credit(bl, ROW.race5, "a") and not credit(bl, ROW.race5, "a") and bl.seeds.race.paid == 5 and today(bl).bought == 5, "[Shop] one PurchaseId, one grant")
	assert(credit(bl, ROW.race5, "b") and bl.seeds.race.paid == 10, "[Shop] two PurchaseIds, two grants")
	assert(noBuy(bl, ROW.trait10, "open") == nil and noBuy(bl, ROW.trait10, "restricted") == NO.restricted and noBuy(bl, ROW.race1, "checking") == NO.checking, "[Shop] policy")
	credit(bl, ROW.trait10, "c")
	assert(noBuy(bl, ROW.race1, "open") ~= nil and noBuy(bl, ROW.slotrace, "restricted") == nil, "[Shop] the day cap holds Seeds, not slots")
	credit(bl, ROW.slotrace, "d")
	credit(bl, ROW.themeash, "e")
	assert(bl.spots.race == 1 and bl.theme == "ash" and noBuy(bl, ROW.themeash, "open") ~= nil and not Shop.theme(bl, "winter") and Shop.theme(bl, ""), "[Shop] slots and themes")
	bl.spots.race = Rolls.SEEDBED.max.race
	assert(noBuy(bl, ROW.slotrace, "open") ~= nil, "[Shop] slots stop at the max")
	for i = 1, KEEP do
		bl.bought["x" .. i] = { p = "race1", t = i }
	end
	for _, k in { "a", "b", "c", "d", "e" } do
		bl.bought[k] = nil
	end
	credit(bl, ROW.race1, "new")
	assert(bl.bought.new and not bl.bought.x1 and bl.bought.x2, "[Shop] the log drops its oldest")
end

return Shop
