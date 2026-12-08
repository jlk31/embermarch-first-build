--!nonstrict
-- Bloodline
-- The spin screen (emb_notes/races/ui_simple/spec.md): four tabs (Race, Skill, Perks, Color), one page at a time.
--   main     what you use, SPIN, and the way to My races, Chances and Get spins
--   result   USE IT / SAVE IT (only with a bought save slot) / Throw away. Choose later closes and the result waits
--   perks    a spin's three cards: pick 1
--   list, item, full, replace, chances, exact, spins, grafts
-- Exact numbers come before every spin for Robux: a price button opens them, and only there is the Buy button. A bought
-- spin is used from there too. Save slots are a fixed price: no chances page.
-- Words for players only: the save and the server keep the old keys (echo = Skill, trait = Perks, mark = Color, Seeds =
-- spins, Shards = points, Seedbed = save slots, lustrous = silver look).
-- Every number comes from the server (RollServer: BloodView, Spin, Keep...). The client never decides.
-- The look of main and result, and the spin's motion, are DemoClient.Ledger (the Blood Ledger); the other pages draw over it.
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")

local modules = script.Parent
local Ui = require(modules.Kit).Ui
local Cloth = require(modules.Cloth)
local State = require(modules.State)
local SpinStage = require(modules.SpinStage)
local Ledger = require(modules.Ledger)
local Demo = ReplicatedStorage:WaitForChild("Demo")
local Rolls = require(Demo.Rolls)

local Bloodline = {}
Bloodline.closed = Instance.new("BindableEvent") -- (the hall reads the new race's slots back)

local player = Players.LocalPlayer

----- the look -----
local TITLE = Font.fromEnum(Enum.Font.Fondamento)
local BODY = Font.fromEnum(Enum.Font.Merriweather)
local BOLD = Font.new(BODY.Family, Enum.FontWeight.Bold)
local CAPS = Font.new(BODY.Family, Enum.FontWeight.Heavy) -- (SPIN, USE IT...: the mock's Cinzel is not in Roblox)
local hex = Color3.fromHex
local TEXT, HI, QUIET, GOLD = hex("eae3d4"), hex("fbf5e8"), hex("d2c9b8"), hex("ffd496")
local GOOD, BAD = hex("a6d488"), hex("ff9c88")
local PANEL, LINE, DARK = hex("171214"), hex("a89260"), hex("1c0e04")
local OFF, OFF_LINE = hex("3a3330"), hex("7a7068")
local WHITE = Color3.new(1, 1, 1)
local WARM, COOL = hex("5a2a1c"), hex("2c2838") -- the room: a tab, a page of words
local TIERS = SpinStage.TIERS

----- the words -----
local TIER_WORD = { seed = "Common", bud = "Uncommon", thorn = "Rare", bloom = "Epic", heart = "Legendary" }
local TAB = { race = "Race", echo = "Skill", trait = "Perks", mark = "Color" }
local ONE = { race = "race", echo = "skill", trait = "perk", mark = "color" }
local MANY = { race = "races", echo = "skills", trait = "perks", mark = "colors" }
local ROMAN = { [3] = "III", [6] = "VI" }
-- a race: the line on the main page, and what it does
local RACE = {
	ashgraft = { "Blocked hits hurt less. Dodges are shorter.", "Holds its ground" },
	hedgekin = { "Dodges are longer. Blocks are weaker.", "Sets traps and pokes from range" },
	sloeborn = { "Hits from behind hurt more. Less health.", "Strikes from hiding, then leaves" },
	ironbark = { "Breaks guards. Dodges are shorter.", "Slow hits that break guards" },
	roseheir = { "Punishes stunned enemies. Blocked hits hurt more.", "A duelist who punishes mistakes" },
	giltsap = { "Hits give more Ember. Holds less Ember.", "A tricky, fast fighter" },
	veinwarden = { "Wins back more health. Dodges are shorter.", "Ties enemies down" },
	glasswood = { "Strong blocks in its own ward. Less health.", "Holds a piece of ground" },
	scion = { "A little of everything. Less health.", "Heir of the Rootfather" },
}
local PERK = {
	deeplungs = "Ember comes back 6% faster", thickskin = "4% more health", quickfeet = "Dodge 6% farther", steadygrip = "Blocked hits hurt you 5% less",
	spareflask = "1 more flask. Each one heals less, so the total stays the same", longbreath = "5% more total Ember",
	coalhunger = "10% more Ember when you hit. Ember comes back 5% slower", emberfloor = "Ember never drains below 5", softtread = "Sneak 10% faster",
	ironwrists = "Heavy hits do 8% more guard damage", allysheart = "Win back 15% more lost health", surefooting = "Dodges protect you 0.02 seconds longer",
	backbiter = "Hits from behind are 12% stronger. Your blocks are 5% weaker", brittlefury = "8% more guard damage. Blocked hits hurt you 5% more",
	thriftythorn = "Thorn powers and grafts cost 6% less Ember. Thorn cooldowns are 5% longer", firstflame = "Your first hit in each fight does 12% more guard damage",
	rootboundwill = "Stand still 0.5 seconds: blocks are 5% stronger. Dodge 6% shorter", sapthief = "A perfect parry steals 4 Ember (2 from a player)",
	mirrorthorn = "A perfect parry throws a small barb back: 4 damage (2 to a player)",
	thornmemory = "Perfect parry: your next graft works twice, at 50% power and time (40% on players)",
	emberdebt = "Cast down to -15 Ember. Debt costs 1 health a second, never below 1 health",
	splitroot = "Your race's thorn power has 2 charges. Its cooldown is 60% longer (sleeps on the magic path)",
}
-- a Mod_ key in words: the sentence (number, word), the word when it is more, the word when it is less
local MOD_WORDS = {
	guardWound = { "Blocked hits hurt you %s %s", "more", "less" }, dodgeDistance = { "Dodge %s %s", "farther", "shorter" },
	guard = { "Your blocks are %s %s", "stronger", "weaker" }, backstab = { "Hits from behind are %s %s", "stronger", "weaker" },
	sneakSpeed = { "Sneak %s %s", "faster", "slower" }, maxHealth = { "%s %s health", "more", "less" },
	postureDamage = { "%s %s guard damage", "more", "less" }, staggerPosture = { "%s %s guard damage to stunned enemies", "more", "less" },
	emberOnHit = { "%s %s Ember when you hit", "more", "less" }, emberMax = { "%s %s total Ember", "more", "less" },
	emberRegen = { "Ember comes back %s %s", "faster", "slower" }, rallyShare = { "Win back %s %s lost health", "more", "less" },
	wardGuard = { "Blocks are %s %s in your own ward", "stronger", "weaker" },
}
local function leans(race)
	local plus, minus, keys = {}, {}, {}
	for k in race.mods do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b) -- (the fight first, Ember last: the order of the approved still)
		local ea, eb = string.sub(a, 1, 5) == "ember", string.sub(b, 1, 5) == "ember"
		return if ea ~= eb then eb else a < b
	end)
	for _, k in keys do
		local v = race.mods[k]
		local good = if Rolls.LESS_IS_MORE[k] then v < 1 else v > 1
		local w = MOD_WORDS[k] or { k .. " %s %s", "more", "less" }
		table.insert(if good then plus else minus, string.format(w[1], math.floor(math.abs(v - 1) * 100 + 0.5) .. "%", if v > 1 then w[2] else w[3]))
	end
	return table.concat(plus, ". "), table.concat(minus, ". "), plus, minus
end
if RunService:IsStudio() then
	for _, r in Rolls.RACES do
		assert(RACE[r.key], "[Bloodline] no words for the race " .. r.key)
		for k in r.mods do
			assert(MOD_WORDS[k], "[Bloodline] no words for " .. k)
		end
	end
	for _, t in Rolls.TRAITS do
		assert(t.live == false or PERK[t.key], "[Bloodline] no words for the perk " .. t.key)
	end
end
-- the game's own words, made plain (the skills' and grafts' texts are shared with the fight)
local PLAIN = { { "%f[%a]foe", "enemy" }, { "%f[%a]Foe", "Enemy" }, { "enemys", "enemies" }, { "Enemys", "Enemies" }, { "posture", "guard" }, { "%f[%a]roll%f[%A]", "dodge" }, { "projectiles", "missiles" } }
local function plain(s)
	for _, p in PLAIN do
		s = string.gsub(s, p[1], p[2])
	end
	return s
end
-- a refusal of the server, in this screen's words
local SAY = { { "Seedbed", "save slots" }, { "Seeds", "spins" }, { "Seed", "spin" }, { "Shards", "points" }, { "planted", "used" }, { "still plant", "still work" }, { "plant", "use" }, { "lectern", "tab" }, { "layer", "tab" } }
local function sayWhy(why, action)
	if why == "Plant in the hall or at a brazier." then
		return if action == "Spin" then "Go to the hall or a brazier to spin." else "Go to the hall or a brazier to do this."
	elseif string.match(why, "^No .*Seed left%.$") then
		return "No spins left."
	elseif string.match(why, "^Not with what you slot") then
		return "These two perks do not fit together."
	end
	for _, p in SAY do
		why = string.gsub(why, p[1], p[2])
	end
	return why
end
local function count(n, word)
	return `{n} {word}{if n == 1 then "" else "s"}`
end
-- (never shorter than 5 places; a whole number stays whole)
local function pct(p)
	local v = p * 100
	return (if math.abs(v - math.floor(v + 0.5)) < 1e-9 then tostring(math.floor(v + 0.5)) else string.format("%.5f", v)) .. "%"
end
-- the odds with nothing worn, owned or due, over the live rows only, so they add to 100%
local BASE = {}
local function base(layer, key)
	if not BASE[layer] then
		BASE[layer] = {}
		for _, o in (Rolls.oddsFor(layer, {})) do
			BASE[layer][o.key] = (BASE[layer][o.key] or 0) + o.p
		end
	end
	return BASE[layer][key] or 0
end

----- the screen -----
local gui = Ui.screen("DemoBloodline", 32)
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.Enabled = false
local function new(class, props, parent)
	local inst = Instance.new(class)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end
-- (a pad stays inside: the hall's own screen is under this one)
local root = new("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, SelectionGroup = true, SelectionBehaviorUp = Enum.SelectionBehavior.Stop,
	SelectionBehaviorDown = Enum.SelectionBehavior.Stop, SelectionBehaviorLeft = Enum.SelectionBehavior.Stop, SelectionBehaviorRight = Enum.SelectionBehavior.Stop }, gui)
-- (a phone under the 844x390 canvas scrolls instead of shrinking below 0.95)
local pan = new("ScrollingFrame", { Name = "Pan", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScrollBarThickness = 6, ScrollBarImageColor3 = LINE, CanvasSize = UDim2.new(), Selectable = false }, root)
local canvas = new("Frame", { Name = "Canvas", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1 }, pan)
local scale = new("UIScale", {}, canvas)
local corner = new("Frame", { Name = "Bar", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), BackgroundTransparency = 1, ZIndex = 2 }, root) -- (Close, Back, Choose later: the screen's own edge)
local cornerScale = new("UIScale", {}, corner)
local toast = new("TextLabel", { Name = "Toast", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = PANEL, TextColor3 = HI, FontFace = BOLD, Visible = false, ZIndex = 5 }, root)
new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }, toast)
new("UICorner", { CornerRadius = UDim.new(0, 10) }, toast)
new("UIStroke", { Color = GOLD, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, toast)
local ring = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }) -- (what a pad has selected)
new("UICorner", { CornerRadius = UDim.new(0, 12) }, ring)
new("UIStroke", { Color = GOLD, Thickness = 4 }, ring)

----- state -----
local isOpen = false
local visit = 0 -- one number per opening: an answer that comes after a close is dropped
local view = nil -- the server's numbers (RollServer.view)
local layer = "race"
local page = "main"
local small = false -- the phone's canvas
local busy, spinning = false, false
local armed, armedAt = nil, 0 -- a choice pressed once that asks "Sure?"
local readyAt = 0 -- a result's buttons count only for a press that began after this
local pressAt = 0
local later = {} -- layers left with Choose later: opening the screen does not jump to them again
local card = nil -- the perk picked out of a spin's three (1..3)
local slotSel = nil -- the perk chosen to be replaced (its place, 1..3)
local item = nil -- the page of one result: { key, index = its place in the save slots, using }
local pack = nil -- the exact numbers are for this price row, or "use" (a bought spin), or nil
local backTo = "main" -- where the replace page goes back to
local act, focus, scroll, stage = nil, nil, nil, nil -- of the page drawn: the corner button, a pad's first button, what scrolls, the pictures
local draw, go -- (below)

local function P(wide, phone)
	return if small then phone else wide
end
local function pad()
	return string.find(UserInputService:GetLastInputType().Name, "Gamepad") ~= nil
end

----- fading: every transparency of the page drawn, times one number (and another for its buttons) -----
local FADES = { { "GuiObject", "BackgroundTransparency" }, { "TextLabel", "TextTransparency" }, { "ImageLabel", "ImageTransparency" }, { "UIStroke", "Transparency" } }
local parts = {}
local shade = 1
local reduced = false -- (GuiService.ReducedMotionEnabled, read on every opening)
local function paint()
	local press = if busy or os.clock() < readyAt then 0.45 else 1
	for _, p in parts do
		p[1][p[2]] = 1 - (1 - p[3]) * shade * (if p[4] then press else 1)
	end
end
local function collect()
	parts = {}
	for _, top in { canvas, corner } do
		for _, d in top:GetDescendants() do
			for _, f in FADES do
				if d:IsA(f[1]) and d[f[2]] < 1 then
					table.insert(parts, { d, f[2], d[f[2]], d:IsA("TextButton") or d:FindFirstAncestorWhichIsA("TextButton") ~= nil })
				end
			end
		end
	end
	paint()
end
local fadeToken = 0
local middle = UDim2.new() -- (fit: where the canvas stands)
local function fade(to)
	fadeToken += 1
	local mine, t0 = fadeToken, os.clock()
	local slide = if to == "result" and not reduced then P(40, 18) * scale.Scale else 0
	shade = 0
	paint()
	task.spawn(function()
		while mine == fadeToken and shade < 1 do
			task.wait()
			local t = math.min(1, (os.clock() - t0) / 0.28)
			shade = t * t * (3 - 2 * t)
			canvas.Position = middle + UDim2.fromOffset((1 - t) ^ 3 * slide, 0)
			paint()
		end
	end)
end
-- the spin begins: the page goes
local function fadeOut()
	fadeToken += 1
	local mine, t0 = fadeToken, os.clock()
	task.spawn(function()
		while mine == fadeToken and shade > 0 do
			shade = math.max(0, 1 - (os.clock() - t0) / 0.16)
			paint()
			task.wait()
		end
		if mine == fadeToken then
			canvas.Visible, corner.Visible = false, false
		end
	end)
end
-- the result page: nothing counts for 0.6 s, so the press that skipped the spin can't choose
local landedAt = 0 -- when that page came
local function ready(at)
	if isOpen and readyAt == at then
		paint()
		if pad() and focus then
			GuiService.SelectedObject = root:FindFirstChild(focus, true)
		end
	end
end
local function guard()
	landedAt = os.clock()
	readyAt = landedAt + 0.6
	task.delay(0.62, ready, readyAt)
end

----- talking to the server -----
local sayToken = 0
local function say(text)
	sayToken += 1
	local mine = sayToken
	toast.Text, toast.TextSize, toast.Visible = text, P(28, 17) * 1.23 * scale.Scale, true
	task.delay(3.5, function()
		if mine == sayToken then
			toast.Visible = false
		end
	end)
end
local function refresh()
	local v = State.request("BloodView")
	if type(v) == "table" then
		view = v
	end
end
-- one change at a time, a second apart (the server's limit). nil when it was refused (said) or the screen closed meanwhile
local lastCall = 0
local function apply(action, p)
	local mine = visit
	busy = true
	paint()
	if os.clock() - lastCall < 1.1 then
		task.wait(lastCall + 1.1 - os.clock())
	end
	if visit ~= mine then
		return nil
	end
	p.layer = layer
	local res = State.request(action, p)
	lastCall = os.clock()
	if visit ~= mine then
		return nil
	end
	busy = false
	if type(res) == "table" and res.view then
		view = res.view
	end
	if type(res) == "table" and res.ok then
		return res
	end
	say(if type(res) == "table" and res.why then sayWhy(res.why, action) else "No answer. Try again.")
	draw()
	return nil
end

----- builders (canvas offsets) -----
-- the spec's text sizes are letter heights, a TextSize is the whole line's: measured side by side with the mock
local BODY_EM, TITLE_EM = 1.23, 1.35
local function label(parent, x, y, w, h, text, font, size, color, props)
	local p = props or {}
	size *= if font == TITLE then TITLE_EM else BODY_EM
	local k = math.max(1, size / 100) -- (a TextSize stops at 100: the rest is a UIScale)
	p.Position, p.Size, p.BackgroundTransparency = UDim2.fromOffset(x, y), UDim2.fromOffset(w / k, h / k), 1
	p.Text, p.FontFace, p.TextSize, p.TextColor3 = text, font, size / k, color
	p.TextWrapped = p.TextWrapped ~= false
	local l = new("TextLabel", p, parent)
	if k > 1 then
		new("UIScale", { Scale = k }, l)
	end
	return l
end
-- one line or more, centred on x
local function mid(parent, x, y, w, h, text, font, size, color, props)
	return label(parent, x - w / 2, y, w, h, text, font, size, color, props)
end
local function round(f, r)
	new("UICorner", { CornerRadius = UDim.new(0, r) }, f)
end
local function edge(f, color, thick, alpha)
	return new("UIStroke", { Color = color, Thickness = thick, Transparency = alpha or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
end
-- a dashed edge (what you do not have): four thin lines, their dashes in a gradient
local DASH = {}
for i = 0, 19 do
	DASH[i + 1] = NumberSequenceKeypoint.new(i / 19, if i % 2 == 0 then 0.35 else 1)
end
local DASHES = NumberSequence.new(DASH)
local function dashed(f)
	local t = P(3, 2)
	for _, e in { { 0, 0, 1, 0 }, { 0, 1, 1, 0 }, { 0, 0, 0, 1 }, { 1, 0, 0, 1 } } do
		local across = e[3] == 1
		local l = new("Frame", { AnchorPoint = Vector2.new(e[1], e[2]), Position = UDim2.fromScale(e[1], e[2]), Size = if across then UDim2.new(1, 0, 0, t) else UDim2.new(0, t, 1, 0), BackgroundColor3 = LINE }, f)
		new("UIGradient", { Transparency = DASHES, Rotation = if across then 0 else 90 }, l)
	end
end
local function wire(b, fn)
	b.SelectionImageObject = ring
	b.Activated:Connect(function()
		if busy or spinning or pressAt < readyAt then
			return
		end
		Ui.play("click", 0.25)
		fn()
	end)
end
local function button(parent, name, x, y, w, h, text, fn, o)
	o = o or {}
	local b = new("TextButton", { Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = if o.off then OFF else o.color or PANEL, BackgroundTransparency = if o.bare then 1 else 0,
		Text = "", AutoButtonColor = not o.off, Active = not o.off, Selectable = not o.off }, parent)
	round(b, P(12, 10))
	if not o.bare then
		edge(b, if o.off then OFF_LINE else o.line or LINE, 2)
	end
	label(b, 0, 0, w, h, text, BOLD, o.size or P(28, 17), if o.off then QUIET else o.text or HI, { Name = "Words", TextXAlignment = if o.bare then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center })
	if fn and not o.off then
		wire(b, fn)
	end
	return b
end
-- a big worded button: caps, and a small line under them. gold = the one to press
local function big(parent, name, x, y, w, h, text, sub, fn, o)
	o = o or {}
	local gold = o.gold and not o.off
	if gold then
		new("ImageLabel", { Image = SpinStage.image("glow"), ImageColor3 = hex("ff9a3c"), ImageTransparency = 0.72, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x + w / 2, y + h / 2), Size = UDim2.fromOffset(w * 1.7, h * 2.6), ZIndex = 0 }, parent)
	end
	local b = new("TextButton", { Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = if o.off then OFF elseif gold then WHITE else PANEL, Text = "", AutoButtonColor = not o.off, Active = not o.off, Selectable = not o.off }, parent)
	round(b, P(16, 14))
	edge(b, if o.off then OFF_LINE elseif gold then hex("fff0cf") else LINE, P(3, 2))
	if gold then
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, hex("ffe2b4")), ColorSequenceKeypoint.new(0.55, hex("f0b45e")), ColorSequenceKeypoint.new(1, hex("c9802e")) }) }, b)
	end
	local size, sz = o.size or P(46, 25), o.sub or P(26, 16)
	local color = if gold then DARK elseif o.off then QUIET else HI
	local top = if sub then (h - size - sz * 1.2) / 2 else (h - size) / 2
	label(b, 0, top, w, size, text, CAPS, size, color, { Name = "Words", TextWrapped = false })
	if sub then
		label(b, 0, top + size + P(4, 2), w, sz * 1.2, sub, BOLD, sz, color, { Name = "Sub", TextWrapped = false })
	end
	if fn and not o.off then
		wire(b, fn)
	end
	return b
end
local function wideFor(w, sub) -- (a long name under a button)
	return math.max(w, #(sub or "") * P(26, 16) * 0.57 + P(50, 26))
end
-- asks before it does it: the first press arms it, the second counts after 0.5 s, and it forgets after 3 s
local function twice(key, fn)
	return function()
		if armed ~= key then
			armed, armedAt = key, os.clock()
			local at = armedAt
			draw()
			task.delay(3, function()
				if isOpen and armed == key and armedAt == at then
					armed = nil
					draw()
				end
			end)
		elseif pressAt >= armedAt + 0.5 then
			armed = nil
			fn()
		end
	end
end
local function scroller(x, y, w, h)
	scroll = new("ScrollingFrame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, ScrollBarThickness = 6, ScrollBarImageColor3 = LINE, ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Selectable = false }, canvas)
	return scroll
end
local function top(text, fn)
	act = fn
	local w, h = P(if #text > 6 then 235 else 138, if #text > 6 then 144 else 86), P(72, 46)
	button(corner, "Corner", -P(40, 24) - w, P(16, 4), w, h, text, fn)
end
local function head(title, to)
	mid(canvas, P(960, 422), 0, P(1100, 480), P(104, 54), title, TITLE, P(50, 30), HI)
	top("Back", function()
		go(to)
	end)
end
local function tierLabel(row)
	return if layer == "mark" then "" else TIER_WORD[row.tier]
end
local function tag(parent, text, color, props)
	props.BackgroundColor3, props.Text, props.FontFace, props.TextSize, props.TextColor3 = color, text, BOLD, P(24, 15) * BODY_EM, DARK
	props.Size, props.AutomaticSize = UDim2.fromOffset(0, P(36, 21)), Enum.AutomaticSize.X
	local t = new("TextLabel", props, parent)
	new("UIPadding", { PaddingLeft = UDim.new(0, P(16, 9)), PaddingRight = UDim.new(0, P(16, 9)) }, t)
	return t
end
-- the wreath's place on the page: the stage draws it there. What has no emblem shows its name in it, a color its two swatches
local function art(x, y, size, key, o)
	local f = new("Frame", { Name = "Art", Position = UDim2.fromOffset(x - size / 2, y - size / 2), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1 }, canvas)
	local row = Rolls.BY[layer][key or ""]
	if row and layer == "mark" then
		for i, c in { row.vine, row.thorn } do
			local s = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.21 + i * 0.19, 0.5), Size = UDim2.fromScale(0.17, 0.17), BackgroundColor3 = c }, f)
			new("UICorner", { CornerRadius = UDim.new(1, 0) }, s)
			edge(s, LINE, 2)
		end
	elseif row and layer ~= "race" then
		label(f, size * 0.2, size * 0.25, size * 0.6, size * 0.5, row.name, TITLE, size * 0.11, HI)
	end
	o.art, o.key, o.tier = f, if layer == "race" then key else nil, if row then row.tier else "seed"
	stage = o
end

----- a skill in words: what works now, what comes with later Eyes; greyed, what can't answer yet (a twin's magic clause, a spell's part) -----
local function skillWords(row)
	local eyes = player:GetAttribute("Eyes") or 0
	local function grey(w)
		return `<font color="#8f877b">{w}</font>`
	end
	local now, soon = {}, {}
	for _, name in { "stir", "wake", "speak" } do
		local words = plain(row[name])
		if row.key == "vey" and name == "stir" then
			words = grey(words)
		elseif row.twin then
			words = string.gsub(words, "; magic,.*$", grey)
			words = string.gsub(words, " or [^%(%.]* %(magic%)", grey)
		end
		local at = Rolls.ECHO_EYES[name]
		table.insert(if eyes >= at then now else soon, (if eyes >= at then "" else `Eye {ROMAN[at]}: `) .. words)
	end
	return table.concat(now, " "), table.concat(soon, " "), row.twin or row.key == "vey"
end

----- one result's words, down the right side, ending just over the red line -----
local function column(key, o)
	local row = Rolls.BY[layer][key]
	local t = TIERS[row.tier]
	local x, w = P(930, 335), P(820, 460)
	local y0, y1 = P(130, 54), P(616, 222)
	local pane = scroller(x, y0, w + 12, y1 - y0)
	local f = new("Frame", { Size = UDim2.fromOffset(w, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, pane)
	f:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() -- (words longer than the room start at its top and scroll)
		f.Position = UDim2.fromOffset(0, math.max(0, y1 - y0 - f.AbsoluteSize.Y / scale.Scale))
	end)
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, P(8, 2)) }, f)
	local n = 0
	local function line(text, font, size, color, props)
		n += 1
		local p = props or {}
		p.AutomaticSize, p.LayoutOrder, p.RichText = Enum.AutomaticSize.Y, n, true
		p.TextXAlignment = Enum.TextXAlignment.Left
		return label(p.Parent or f, 0, 0, w, 0, text, font, size, color, p)
	end
	if layer == "race" or layer == "mark" then
		line(row.name, TITLE, if #row.name > 12 then P(88, 42) else P(112, 46), HI, { LineHeight = 0.95 }) -- (a long name stays on one line: "Bad" must not scroll out)
	end
	n += 1
	local tags = new("Frame", { Size = UDim2.fromOffset(w, P(44, 23)), BackgroundTransparency = 1, LayoutOrder = n }, f)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, P(16, 10)) }, tags)
	if layer ~= "mark" then
		label(tags, 0, 0, 0, P(44, 23), TIER_WORD[row.tier], BOLD, P(36, 19), t.hi, { AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false, LayoutOrder = 1 })
	end
	for i, e in { { o.silver, "SILVER", hex("cfd3de") }, { o.new, "NEW", t.col } } do
		if e[1] then
			local g = tag(tags, e[2], e[3], { LayoutOrder = 1 + i })
			round(g, 99)
		end
	end
	local function pair(word, color, text)
		n += 1
		local r = new("Frame", { Size = UDim2.fromOffset(w, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = n }, f)
		local left = P(118, 62)
		label(r, 0, 0, left, P(44, 22), word, BOLD, P(31, 17), color, { TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false })
		label(r, left, 0, w - left, P(44, 22), text, BODY, if layer == "race" then P(31, 17) else P(26, 16), TEXT, { TextXAlignment = Enum.TextXAlignment.Left, AutomaticSize = Enum.AutomaticSize.Y, RichText = true })
	end
	if layer == "race" then
		local plus, minus = leans(row)
		line(RACE[key][2], BODY, P(30, 17), TEXT)
		pair("Good", GOOD, plus)
		pair("Bad", BAD, minus)
	elseif layer == "echo" then
		local now, soon, sleeps = skillWords(row)
		line(`Cooldown: {row.cooldown} seconds`, BODY, P(26, 16), TEXT)
		pair("Now", GOOD, now)
		if soon ~= "" then
			pair("Later", GOLD, soon)
		end
		if row.pvp ~= "same" then
			pair("In PvP", BAD, plain(row.pvp))
		end
		if sleeps then
			line("The grey part is asleep. It is for magic, which is not open yet.", BODY, P(24, 16), QUIET)
		end
	elseif layer == "mark" then
		line("Vine and thorn colors. Changes your look only.", BODY, P(30, 17), TEXT)
	else
		line(PERK[key] or row.desc, BODY, P(30, 17), TEXT)
	end
	art(P(500, 167), P(580, 217), P(660, 236), key, { tint = o.tint, side = pane, result = o.result })
end
local function lossLine(text)
	label(canvas, P(930, 335), P(632, 228), P(900, 500), P(40, 22), text, BOLD, P(28, 16), BAD, { Name = "Loss", TextXAlignment = Enum.TextXAlignment.Left })
end
local function isRare(key)
	return layer ~= "mark" and Rolls.TIER[Rolls.BY[layer][key].tier] >= Rolls.TIER.bloom
end
local function unlock(L, x, y)
	big(canvas, "Use", x, y, P(345, 200), P(127, 69), "UNLOCK", `Your {ONE[layer]} is locked`, function()
		if apply("Lock", { on = false }) then
			draw()
		end
	end, { gold = true })
end

----- a card (My races, a perk, one to throw away) -----
local function cardOf(parent, x, y, w, h, o)
	local f = new(if o.fn then "TextButton" else "Frame", { Name = o.name or "Card", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = if o.dim then hex("0f0c0e") else PANEL }, parent)
	if o.fn then
		f.Text = ""
		wire(f, o.fn)
	end
	round(f, P(14, 10))
	if o.dim then
		dashed(f)
	else
		edge(f, if o.on then GOLD else LINE, if o.on then P(6, 4) else P(3, 2), if o.on then 0 else 0.6)
	end
	local alpha = if o.dim and o.faded then 0.45 else 0
	local body = new("Frame", { Size = UDim2.new(1, -P(24, 14), 1, 0), Position = UDim2.fromOffset(P(12, 7), 0), BackgroundTransparency = 1 }, f)
	new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = if o.emblem or not o.text then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top, SortOrder = Enum.SortOrder.LayoutOrder }, body)
	if o.text and not o.emblem then
		new("UIPadding", { PaddingTop = UDim.new(0, o.pad or P(52, 22)) }, body)
	end
	if o.emblem then
		new("ImageLabel", { Image = SpinStage.image("em_" .. o.emblem), ImageTransparency = if o.dim then 0.45 else 0, BackgroundTransparency = 1, Size = UDim2.fromOffset(P(200, 54), P(200, 54)), LayoutOrder = 1 }, body)
	end
	if o.swatch then
		local s = new("Frame", { Size = UDim2.fromOffset(P(88, 46), P(44, 26)), BackgroundTransparency = 1, LayoutOrder = 1 }, body)
		for i, c in { o.swatch.vine, o.swatch.thorn } do
			local k = new("Frame", { Position = UDim2.fromOffset((i - 1) * P(48, 25), 0), Size = UDim2.fromOffset(P(40, 21), P(40, 21)), BackgroundColor3 = c }, s)
			new("UICorner", { CornerRadius = UDim.new(1, 0) }, k)
			edge(k, LINE, 1)
		end
	end
	local function line(text, font, size, color, order)
		return label(body, 0, 0, w - P(24, 14), 0, text, font, size, color, { AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, TextTransparency = alpha })
	end
	if o.title then
		line(o.title, BOLD, if o.emblem then P(30, 18) else P(34, 19), HI, 2).Name = "Title"
	end
	if o.tier then
		line(TIER_WORD[o.tier], BOLD, P(26, 16), TIERS[o.tier].hi, 3)
	end
	if o.text then
		local t = line(o.text, BODY, P(26, 16), o.color or TEXT, 4)
		if not o.emblem then -- (the rest of the card: a list's long skill ends in dots, its own page has it all)
			t.AutomaticSize, t.TextTruncate, t.TextYAlignment = Enum.AutomaticSize.None, Enum.TextTruncate.AtEnd, Enum.TextYAlignment.Top
			t.Size = UDim2.fromOffset(w - P(24, 14), h - (o.pad or P(52, 22)) - (if o.title then P(42, 24) else 0) - (if o.tier then P(32, 20) else 0) - P(8, 4))
		end
	end
	if o.tag then
		round(tag(f, o.tag, GOLD, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), ZIndex = 3 }), P(10, 8))
	end
	return f
end

----- the perks' slots -----
-- the place a perk goes to: the one picked, else the one of its family (one per family: it must replace that one), else
-- nil (the next open place). true = every open place is full and the player must pick one first
local function target(L, key)
	if slotSel and slotSel <= L.open and L.traits[slotSel] then
		return slotSel, false
	end
	local fam = key and Rolls.BY.trait[key].family
	for s, k in L.traits do
		if s <= L.open and Rolls.BY.trait[k].family == fam then
			return s, false
		end
	end
	if #L.traits < L.open then
		return nil, false
	end
	return if L.open == 1 then 1 else nil, L.open > 1
end

----- the spin -----
-- main and result are the Blood Ledger's (DemoClient.Ledger): these pages lay its words and hand it the presses
local function gated(fn)
	return function()
		if busy or spinning or pressAt < readyAt then
			return
		end
		Ui.play("click", 0.25)
		fn()
	end
end
local spaceFn = nil -- Space on the main page: the seal
local spunOnce = false -- (only a repeat spin of this session can be skipped)
local fresh = false -- the result page comes straight from its spin
local function usable(L)
	return if view.shop.policy == "open" then math.min(L.paid, view.shop.spins) else 0
end
local function left(L)
	return L.free + view.choice + usable(L)
end
local function reveal(res)
	local mine = visit
	spinning = true
	fadeOut()
	GuiService.SelectedObject = nil
	local row = res.key and Rolls.BY[layer][res.key]
	Ledger.spin({ tier = res.tier, key = if layer == "race" then res.key else nil, name = if row then row.name else "Pick 1 perk", again = spunOnce, next = tostring(left(view.layers[layer])) })
	spunOnce = true
	if visit ~= mine then
		return
	end
	spinning = false
	fadeToken += 1
	canvas.Visible, corner.Visible = true, true
	fresh = true
	go("result")
end
local function spin(paid)
	-- (free spins of this tab first, then one of your choice, given to this tab. If the spin then fails it is a free one here)
	if not paid and view.layers[layer].free <= 0 and not apply("Choose", {}) then
		return
	end
	local res = apply("Spin", { paid = paid })
	if res and res.result then
		reveal(res.result)
	end
end
-- a thrown away result: torn through, then the rest page
local function throw()
	if apply("Keep", { choice = "letgo" }) then
		busy = true
		Ledger.tear()
		busy = false
		if isOpen then
			go("main")
		end
	end
end

----- the pages -----
local PAGES = {}

local function tabs()
	local t = {}
	for _, lay in Rolls.LAYERS do
		t[lay] = gated(function()
			if lay ~= layer then
				layer = lay
				go(if view.layers[lay].pending then "result" else "main")
			end
		end)
	end
	return t
end
local function lostNames(L) -- the names this tab let go, struck on the twigs
	local out = {}
	for _, k in L.lost or {} do
		local row = Rolls.BY[layer][k]
		if row then
			table.insert(out, { key = k, name = row.name })
		end
	end
	return out
end
local function unrich(s)
	return (string.gsub(s, "<[^>]+>", ""))
end

function PAGES.main(L)
	local row = L.wear and Rolls.BY[layer][L.wear]
	local n = left(L)
	local can = n > 0 and view.why == nil and Ledger.loaded
	local doSpin = gated(function()
		if L.free > 0 or view.choice > 0 then
			spin(false)
		else -- (a bought one: its exact numbers first)
			pack = "use"
			go("exact")
		end
	end)
	spaceFn = if can then doSpin else nil
	act = Bloodline.close
	local o = { kind = "rest", layer = layer, head = "Your " .. (if layer == "trait" then MANY else ONE)[layer], key = if layer == "race" and row then row.key else nil, name = if row then row.name else `No {ONE[layer]} yet`,
		tier = if row and layer ~= "mark" then TIER_WORD[row.tier] .. (if layer == "race" and L.lustrous then "  (silver look)" else "") else "",
		count = if not Ledger.loaded then "Loading..." elseif n == 0 then "No spins left" else count(n, "spin") .. " left", canSpin = can, spin = doSpin,
		notes = { { at = "spins", text = "Get spins", fn = gated(function()
			go("spins")
		end) }, { at = "chances", text = "Chances", fn = gated(function()
			go("chances")
		end) }, { at = "races", text = "My " .. MANY[layer], fn = gated(function()
			go("list")
		end) } },
		close = gated(Bloodline.close), tabs = tabs(), lost = lostNames(L) }
	if layer == "trait" then
		o.perks = {}
		for k = 1, #Rolls.TRAIT_SLOTS do
			local t = L.traits[k] and Rolls.BY.trait[L.traits[k]]
			local open = k <= L.open
			o.perks[k] = if t then { name = t.name, tier = TIER_WORD[t.tier], text = if open then PERK[t.key] or t.desc else "Opens later", dim = not open }
				else { name = if open then "Empty" else "Opens later", tier = "", text = "", dim = true }
		end
	elseif row and layer == "race" then
		o.line = RACE[row.key][1]
	elseif row and layer == "echo" then
		o.line = unrich(`Now: {(skillWords(row))} Cooldown: {row.cooldown} seconds.`)
	elseif row then
		o.swatch, o.line = { row.vine, row.thorn }, "Vine and thorn colors."
	end
	if view.why then
		o.promise, o.bad = { sayWhy(view.why, "Spin") }, true
	elseif n == 0 then
		o.promise = { "No spins left.", `Next free spin: play {Rolls.FREE_SEEDS.daily.minutes} minutes {if view.daily then "tomorrow" else "today"}.` }
	elseif layer == "trait" then
		o.promise = { "Each spin shows 3 perks. You pick 1." }
	elseif layer == "mark" then
		o.promise = { "Changes your look only." }
	elseif row then
		o.promise = { `You keep {row.name} unless you use`, `the new {ONE[layer]}. Then {row.name} is gone.` }
	else
		o.promise = { `Each spin gives 1 {ONE[layer]}.` }
	end
	Ledger.show(o)
end

-- the three perks of a Perks spin (an exchanged perk is one)
local function handPage(L, p, o)
	if #p.hand == 1 then
		card = 1
	end
	local key = card and p.hand[card]
	local slot, ask = target(L, key)
	local old = key and slot and Rolls.BY.trait[L.traits[slot]]
	o.heading = if #p.hand > 1 then "Pick 1 perk" else "Your perk"
	o.picks = {}
	for i, k in p.hand do
		local t = Rolls.BY.trait[k]
		o.picks[i] = { name = t.name, tier = TIER_WORD[t.tier], text = PERK[k] or t.desc, new = p.new and p.new[i], picked = card == i, fn = gated(function()
			card, slotSel, armed = i, nil, nil
			draw()
		end) }
	end
	local lost = {}
	if old then
		table.insert(lost, old.name)
	end
	for i, k in p.hand do
		if key and i ~= card then
			table.insert(lost, Rolls.BY.trait[k].name)
		end
	end
	local points = (if old then Rolls.SHARDS.letGo else 0) + (#p.hand - 1) * Rolls.SHARDS.unpickedCard
	o.loss = if not key or ask or #lost == 0 then {}
		else { `{if L.slots > 0 then "If you use it, you lose" else "You lose"} {if #lost > 1 then table.concat(lost, ", ", 1, #lost - 1) .. " and " .. lost[#lost] else lost[1]} for good.`, `You get {count(points, "point")}.` }
	local full = #L.bed >= L.slots
	o.sure = armed == "use"
	o.replaces = if o.sure then `Sure? You lose {old.name}` elseif not key then "Pick a perk first" elseif ask then "Your perks are full: pick one to replace" elseif old then "Replaces " .. old.name else nil
	local function use()
		if apply("Keep", { choice = "wear", card = card, slot = slot }) then
			go("main")
		else
			slotSel = nil
		end
	end
	o.use = gated(if ask then function()
		backTo = "result"
		go("replace")
	end elseif old and isRare(old.key) then twice("use", use) else use)
	o.useOff = not key
	if L.slots > 0 and key and not full then
		o.save = { text = "Save it", fn = gated(function()
			if apply("Keep", { choice = "store", card = card }) then
				go("main")
			end
		end) }
	end
	o.throw = { text = if armed == "throw" then `Sure? You get {count(#p.hand * Rolls.SHARDS.unpickedCard, "point")}` elseif #p.hand > 1 then "Throw all away" else "Throw away", fn = gated(twice("throw", throw)) }
	Ledger.show(o)
end

function PAGES.result(L)
	local p = L.pending
	if not p then
		page = "main" -- (chosen already)
		return PAGES.main(L)
	end
	act = function()
		later[layer] = true
		Bloodline.close()
	end
	spaceFn = nil
	local o = { kind = "result", layer = layer, later = gated(act), tabs = tabs(), lost = lostNames(L), fresh = fresh }
	fresh = false
	if layer == "trait" then
		return handPage(L, p, o)
	end
	local old = L.wear and Rolls.BY[layer][L.wear] -- (a race never chosen is Ashgraft: worn, and worth no points)
	if old then
		o.old = { head = "Your " .. ONE[layer], key = if layer == "race" then old.key else nil, name = old.name, tier = if layer == "mark" then "" else TIER_WORD[old.tier], line = if layer == "race" then RACE[old.key][1] else nil }
	end
	local row = Rolls.BY[layer][p.key]
	o.key, o.name, o.rank, o.new, o.silver = if layer == "race" then p.key else nil, row.name, row.tier, p.new, p.lustrous
	o.tier = if layer == "mark" then "" else TIER_WORD[row.tier]
	if layer == "race" then
		local _, _, plus, minus = leans(row)
		o.sentence = RACE[p.key][2]
		o.pairs = { { word = "Good", up = true, lines = plus }, { word = "Bad", up = false, lines = minus } } -- (one line each, as the still)
	elseif layer == "echo" then
		local now, soon = skillWords(row)
		o.sentence, o.small = `Cooldown: {row.cooldown} seconds`, 24
		o.pairs = { { word = "Now", up = true, lines = { unrich(now) } } }
		if soon ~= "" then
			table.insert(o.pairs, { word = "Later", lines = { unrich(soon) } })
		end
		if row.pvp ~= "same" then
			table.insert(o.pairs, { word = "In PvP", up = false, lines = { plain(row.pvp) } })
		end
	else
		o.sentence = "Vine and thorn colors. Your look only."
	end
	o.sure = armed == "use"
	if old then
		o.loss = { `{if L.slots > 0 then "If you use it, you lose" else "You lose"} {old.name} for good.` }
		if L.chosen then
			table.insert(o.loss, `You get {Rolls.SHARDS.letGo} points.`)
		end
		o.replaces = if o.sure then `Sure? You lose {old.name}` else "Replaces " .. old.name
	end
	local function use()
		if apply("Keep", { choice = "wear", pick = "letgo" }) then
			go("main")
		end
	end
	if L.locked then
		o.replaces = `Your {ONE[layer]} is locked. Use it unlocks it`
		o.use = gated(function()
			if apply("Lock", { on = false }) then
				draw()
			end
		end)
	else
		o.use = gated(if old and isRare(old.key) then twice("use", use) else use)
	end
	if L.slots > 0 then
		local room = L.slots - #L.bed
		o.save = { text = "Save it: " .. (if room > 0 then count(room, "empty slot") else "no empty slot"), fn = gated(function()
			if room <= 0 then
				go("full")
			elseif apply("Keep", { choice = "store" }) then
				go("main")
			end
		end) }
	end
	o.throw = { text = if armed == "throw" then `Sure? You get {Rolls.SHARDS.letGo} points` else "Throw away", fn = gated(twice("throw", throw)) }
	Ledger.show(o)
end

-- every bought slot is used: one goes, the new one takes its slot
function PAGES.full(L)
	head("Pick one to throw away", "result")
	stage = { tint = COOL }
	if not L.pending then
		page = "main"
		return PAGES.main(L)
	end
	mid(canvas, P(960, 422), P(190, 60), P(1400, 780), P(44, 24), `{Rolls.BY[layer][L.pending.key].name} takes its save slot. You get {Rolls.SHARDS.letGo} points.`, BODY, P(28, 17), TEXT)
	focus = "Bed1"
	local w, h, gap = P(282, 151), P(360, 135), P(22, 10)
	local cols = math.min(5, #L.bed)
	local f = scroller(P(960, 422) - (cols * (w + gap) - gap) / 2 - 4, P(260, 92), cols * (w + gap) - gap + 18, P(770, 290))
	for i, e in L.bed do
		local row = Rolls.BY[layer][e.key]
		local sure = armed == "full" .. i
		cardOf(f, 4 + (i - 1) % cols * (w + gap), 4 + (i - 1) // cols * (h + gap), w, h, { name = "Bed" .. i, emblem = layer == "race" and e.key, swatch = layer == "mark" and row, title = row.name, tier = if layer ~= "mark" and not sure then row.tier else nil,
			text = if sure then `Sure? You get {Rolls.SHARDS.letGo} points` else nil, color = BAD, pad = P(80, 20), on = sure, fn = twice("full" .. i, function()
				if apply("Keep", { choice = "store", pick = i }) then
					go("main")
				end
			end) })
	end
end

-- every open perk place is full: which one goes
function PAGES.replace(L)
	head("Pick one to replace", backTo)
	stage = { tint = COOL }
	focus = "Slot1"
	local w, gap = P(1500, 796), P(26, 12)
	local cw = (w - gap * 2) / 3
	local n = math.min(L.open, #L.traits)
	for k = 1, n do
		local t = Rolls.BY.trait[L.traits[k]]
		cardOf(canvas, P(960, 422) - (n * (cw + gap) - gap) / 2 + (k - 1) * (cw + gap), P(380, 110), cw, P(290, 140), { name = "Slot" .. k, title = t.name, tier = t.tier, text = PERK[t.key] or t.desc, fn = function()
			slotSel = k
			go(backTo)
		end })
	end
end

----- My races, My skills, My perks, My colors -----
function PAGES.list(L)
	head("My " .. MANY[layer], "main")
	stage = { tint = COOL }
	local entries, held = {}, {}
	for k, key in (if layer == "trait" then L.traits elseif L.wear then { L.wear } else {}) do
		held[key] = true
		table.insert(entries, { key = key, using = true, tag = if layer == "trait" and k > L.open then "Opens later" else "Using" })
	end
	for i, e in L.bed do
		held[e.key] = true
		table.insert(entries, { key = e.key, index = i, silver = e.lustrous, tag = if L.swapLoses then "Old free slot" else "Saved" })
	end
	for _, row in Rolls.ROWS[layer] do
		if row.live ~= false and not held[row.key] then
			table.insert(entries, { key = row.key })
		end
	end
	if layer == "trait" then
		button(corner, "Grafts", -P(40, 24) - P(138, 86) - P(20, 10) - P(160, 92), P(16, 4), P(160, 92), P(72, 46), "Grafts", function()
			go("grafts")
		end)
	end
	local cx, w = P(960, 422), P(1500, 796)
	mid(canvas, cx, P(150, 56), w, P(50, 26), `You have <font color="#ffd496"><b>{count(L.shards, ONE[layer] .. " point")}</b></font>. {if L.slots > 0 then `Save slots: <font color="#ffd496"><b>{#L.bed} of {L.slots}</b></font> used.`
		elseif layer == "trait" then "A new perk can replace one you use." else `A new {ONE[layer]} replaces the one you use.`}`, BODY, P(28, 16), TEXT, { RichText = true, Name = "Lead" })
	local race = layer == "race"
	local cols = if race or layer == "mark" then 5 else 3
	local gap = P(22, 10)
	local cw, ch = (w - gap * (cols - 1)) / cols, if race then P(360, 135) elseif layer == "mark" then P(190, 96) elseif layer == "echo" then P(292, 160) else P(236, 124)
	local f = scroller(cx - w / 2 - 4, P(214, 84), w + 18, P(830, 300))
	focus = "Item1"
	for i, e in entries do
		local row = Rolls.BY[layer][e.key]
		local text = if layer == "echo" then plain((string.gsub(row.stir, "; magic,.*$", "."))) elseif layer == "trait" then PERK[e.key] or row.desc else nil
		cardOf(f, 4 + (i - 1) % cols * (cw + gap), 4 + (i - 1) // cols * (ch + gap), cw, ch, { name = "Item" .. i, emblem = race and e.key, swatch = layer == "mark" and row, title = row.name .. (if e.silver then " (silver)" else ""),
			tier = if layer ~= "mark" then row.tier else nil, text = text, dim = e.tag == nil, tag = e.tag, pad = P(34, 20), fn = function()
				item, slotSel = e, nil
				go("item")
			end })
	end
end

function PAGES.item(L)
	head("My " .. MANY[layer], "list")
	local key = item.key
	column(key, { tint = COOL, silver = item.silver })
	local x, y = P(930, 335), P(687, 253)
	if item.using then
		return
	end
	focus = "Use"
	if not item.index then
		local cost = Rolls.SHARDS.exchange[Rolls.BY[layer][key].tier]
		if L.pending then
			button(canvas, "Use", x, y, P(440, 280), P(90, 60), "Choose your result first", function()
				go("result")
			end)
			return
		end
		local sub = if armed == "get" then `You pay {cost} points` else `{cost} points. You have {L.shards}`
		big(canvas, "Use", x, y, wideFor(P(345, 200), sub), P(127, 69), if armed == "get" then "SURE?" else "GET IT", sub, twice("get", function()
			if apply("Exchange", { key = key }) then
				go("result")
			end
		end), { gold = true, off = L.shards < cost })
		return
	end
	local slot, ask = nil, false
	if layer == "trait" then
		slot, ask = target(L, key)
	end
	local oldKey = if layer == "trait" then slot and L.traits[slot] else (if L.chosen then L.wear else nil)
	local old = oldKey and Rolls.BY[layer][oldKey]
	local loses = L.swapLoses and old ~= nil
	local sure = armed == "use"
	if loses then
		lossLine(`You lose {old.name} for good. You get {Rolls.SHARDS.letGo} points.`)
	end
	local sub = if sure then `You lose {old.name}` elseif ask then "Pick one to replace" elseif loses then "Replaces " .. old.name elseif old then old.name .. " takes this slot" else nil
	local function use()
		if apply("Swap", { index = item.index, slot = slot, drop = loses }) then
			go("main")
		end
	end
	if L.locked then
		unlock(L, x, y)
	else
		big(canvas, "Use", x, y, wideFor(P(345, 200), sub), P(127, 69), if sure then "SURE?" else "USE IT", sub, if ask then function()
			backTo = "item"
			go("replace")
		end elseif loses and isRare(oldKey) then twice("use", use) else use, { gold = true })
	end
	button(canvas, "Throw", x, P(838, 330), P(420, 260), P(58, 46), if armed == "throw" then `Sure? You get {Rolls.SHARDS.letGo} points` else "Throw away", twice("throw", function()
		if apply("Release", { index = item.index }) then
			go("list")
		end
	end), { bare = true, text = BAD })
end

----- Chances -----
-- can this player still get one of this tier (live, not worn, not slotted)
local function canGet(L, tier)
	for _, row in Rolls.ROWS[layer] do
		if row.tier == tier and row.live ~= false and row.key ~= L.wear and not (L.traits and table.find(L.traits, row.key)) then
			return true
		end
	end
	return false
end
local function orBetter(tier)
	return TIER_WORD[tier] .. (if tier == "heart" then "" else " or better")
end
-- what the guarantee does on the next spin, when it is not the plain chances
local function guardNotes(L)
	local g, out = L.guard or {}, {}
	if g.moved and g.need then
		table.insert(out, `Your guarantee is due, but nothing of that rarity is left for you. So it moves down: this spin gives {TIER_WORD[Rolls.TIERS[g.need].key]}.`)
	elseif g.need then
		table.insert(out, `Your guarantee is due: this spin gives {TIER_WORD[Rolls.TIERS[g.need].key]}.`)
	end
	if g.lapsed then
		table.insert(out, "Your guarantee is due, but nothing of that rarity or the one below is left for you. This spin uses the normal chances.")
	end
	return out
end
function PAGES.chances(L)
	head("Chances on your next spin", "main")
	stage = { tint = COOL }
	local rows, at = {}, {}
	for _, o in L.odds do
		if not at[o.key] then
			at[o.key] = { row = Rolls.BY[layer][o.key], p = 0 }
			table.insert(rows, at[o.key])
		end
		at[o.key].p += o.p
	end
	if layer == "trait" then -- (the chance to be one of the three cards; a guaranteed first card still leaves the others open)
		rows = {}
		for _, row in Rolls.TRAITS do
			if (L.chance[row.key] or 0) > 0 then
				table.insert(rows, { row = row, p = L.chance[row.key] })
			end
		end
	end
	local notes = guardNotes(L)
	for _, r in Rolls.PITY[layer] do
		if canGet(L, r.tier) then
			table.insert(notes, `You get a <font color="#ffd496"><b>{TIER_WORD[r.tier]}</b></font>{if r.tier == "heart" then "" else " or better"} within <font color="#ffd496"><b>{count(r.by - (L.pity[r.counter] or 0), "spin")}</b></font>.`)
		end
	end
	if layer == "mark" then
		table.insert(notes, "Every color has the same chance. It changes your look only.")
	else
		table.insert(notes, `Rare {MANY[layer]} are not stronger.`)
	end
	if layer == "trait" then
		table.insert(notes, if #L.traits > 0 then "You can't get a perk you use." else "Each spin shows 3 different perks.")
	elseif L.wear then
		table.insert(notes, `You can't get {Rolls.BY[layer][L.wear].name} while you use it.`)
	end
	local w, gap, rh, nh = P(1240, 780), P(70, 40), P(91, 41), P(52, 26)
	local cw, cx = (w - gap) / 2, P(960, 422)
	local per = math.ceil(#rows / 2)
	local y0 = if layer == "trait" then P(40, 22) else 0
	-- (a note too long for its column takes the whole width)
	local ny, col, spots = y0 + per * rh + P(20, 4), 0, {}
	for _, t in notes do
		local long = #(string.gsub(t, "<[^>]+>", "")) > 62
		if long and col == 1 then
			ny, col = ny + nh, 0
		end
		table.insert(spots, { t, if col == 1 then cw + gap else 0, ny, if long then w else cw, if long then nh * 1.8 else nh })
		if long then
			ny += nh * 1.8
		else
			col = 1 - col
			ny += if col == 0 then nh else 0
		end
	end
	ny += if col == 1 then nh else 0
	local y, room = P(130, 58), P(770, 266)
	if ny < room and not small then
		y += (room - ny) / 2
	end
	local h = math.min(ny + 4, room)
	local f = scroller(cx - w / 2, y, w + 14, h)
	if layer == "trait" then
		label(f, 0, 0, w, y0, "Chance to be one of your 3 cards", BODY, P(26, 16), QUIET, { TextXAlignment = Enum.TextXAlignment.Left })
	end
	for i, e in rows do
		local x, ry = (i - 1) // per * (cw + gap), y0 + (i - 1) % per * rh
		local pw = P(120, 64)
		label(f, x + P(4, 2), ry, cw - pw, rh, e.row.name, BOLD, P(30, 17), HI, { TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false })
		if layer ~= "mark" then
			label(f, x, ry, cw - pw - P(14, 8), rh, TIER_WORD[e.row.tier], BODY, P(30, 17), TIERS[e.row.tier].hi, { TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false })
		end
		label(f, x + cw - pw, ry, pw - P(4, 2), rh, string.format("%.1f%%", e.p * 100), BOLD, P(36, 20), GOLD, { TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false })
		new("Frame", { Position = UDim2.fromOffset(x, ry + rh - 1), Size = UDim2.fromOffset(cw, 1), BackgroundColor3 = LINE, BackgroundTransparency = 0.73 }, f)
	end
	for _, s in spots do
		label(f, s[2], s[3], s[4], s[5], s[1], BODY, P(28, 16), TEXT, { TextXAlignment = Enum.TextXAlignment.Left, RichText = true })
	end
	local bw = P(270, 166)
	button(canvas, "Exact", cx - bw / 2, if small then 332 else y + h + 34, bw, P(72, 46), "Exact numbers", function()
		pack = nil
		go("exact")
	end)
	focus = "Corner"
end

-- what a row costs this player: Roblox's own price once its product is filled in, else the draft
local prices = {}
local function cost(row)
	if row.product <= 0 then
		return `{row.robux} Robux`
	end
	if prices[row.key] == nil then
		prices[row.key] = false
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfoAsync(row.product, Enum.InfoType.Product)
			end)
			if ok and info.PriceInRobux then
				prices[row.key] = `{info.PriceInRobux} Robux`
				if isOpen and not spinning then
					draw()
				end
			else
				prices[row.key] = nil -- (asked again on the next draw)
			end
		end)
	end
	return prices[row.key] or "See the price"
end

-- every result to 5 places (policy: shown before any spin for Robux, with the Buy button only here)
function PAGES.exact(L)
	local buying = type(pack) == "table"
	head(if buying then `Buy {count(pack.seeds, TAB[layer] .. " spin")}` elseif pack then `Use a bought {TAB[layer]} spin` else "Exact numbers", if buying then "spins" elseif pack then "main" else "chances")
	stage = { tint = COOL }
	local cx, w = P(960, 422), P(1500, 796)
	local y = P(130, 56)
	if pack then
		local bw = P(400, 210)
		local what = if layer == "trait" then (if buying and pack.seeds > 1 then `Each of the {pack.seeds} spins shows 3 random perks and you pick 1.` else "The spin shows 3 random perks and you pick 1.")
			elseif buying and pack.seeds > 1 then `You get {pack.seeds} random {MANY[layer]}.` else `You get 1 random {ONE[layer]}.`
		label(canvas, cx - w / 2, y, w - bw - 20, P(80, 52), `{what} These are your chances now.{if buying and pack.seeds > 1 then " Chances can change after each spin (guarantee)." else ""}`, BODY, P(27, 16), TEXT, { TextXAlignment = Enum.TextXAlignment.Left })
		local can = if buying then view.shop.on and view.shop.policy == "open" and pack.seeds <= view.shop.buys else usable(L) > 0 and view.why == nil
		button(canvas, "Buy", cx + w / 2 - bw, y + P(4, 2), bw, P(72, 46), if buying then `Buy for {cost(pack)}` else "Spin", function()
			if not buying then
				spin(true)
			elseif apply("Buy", { key = pack.key }) then
				draw()
			end
		end, { color = hex("f0b45e"), line = hex("fff0cf"), text = DARK, off = not can })
		y += P(96, 56)
	end
	focus = "Corner" -- (never the Buy button first)
	local f = scroller(cx - w / 2, y, w + 14, P(1060, 384) - y)
	local race, hand = layer == "race", layer == "trait"
	local heads = if race then { "Race", "Your chance", "Your chance, silver look", "Usual chance, both looks" }
		elseif hand then { "Perk", "One of your 3 cards", "First card", "Usual chance, first card" } else { TAB[layer], "Your chance", "Usual chance" }
	local nw = P(380, 200)
	local cw = (w - nw) / (#heads - 1)
	local ty = 0
	local function row(cells, font, size, color, h)
		for i, t in cells do
			label(f, if i == 1 then P(18, 4) else nw + (i - 2) * cw, ty, (if i == 1 then nw else cw) - P(18, 8), h, t, if i == 1 or (i < #cells and font == BODY) then BOLD else font, size, if i == 1 and font == BODY then HI else color, { TextXAlignment = if i == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right })
		end
		ty += h
		new("Frame", { Position = UDim2.fromOffset(0, ty - 1), Size = UDim2.fromOffset(w, 1), BackgroundColor3 = LINE, BackgroundTransparency = 0.8 }, f)
	end
	row(heads, BOLD, P(25, 16), GOLD, P(52, 42))
	local yours, silver = {}, {}
	local sum, shiny, usual = 0, 0, 0
	for _, o in L.odds do
		if o.lustrous then
			silver[o.key] = o.p
			shiny += o.p
		else
			yours[o.key] = o.p
			sum += o.p
		end
	end
	local asleep = 0
	for _, r in Rolls.ROWS[layer] do
		if r.live == false then
			asleep += 1
			continue
		end
		local b = base(layer, r.key)
		usual += b
		local mine = r.key == L.wear or (hand and table.find(L.traits, r.key) ~= nil)
		local p = if yours[r.key] then pct(yours[r.key]) else "0%"
		local cells = if race then { r.name, p, if silver[r.key] then pct(silver[r.key]) else "0%", pct(b) } elseif hand then { r.name, pct(L.chance[r.key] or 0), p, pct(b) } else { r.name, p, pct(b) }
		if mine then
			cells[2] = "You use this one"
		end
		row(cells, BODY, P(27, 17), TEXT, P(50, 30))
	end
	row(if race then { "Total", pct(sum), pct(shiny), pct(usual) } elseif hand then { "Total", "3 cards", pct(sum), pct(usual) } else { "Total", pct(sum), pct(usual) }, BODY, P(27, 17), GOLD, P(50, 30))
	local fine = guardNotes(L)
	for _, r in Rolls.PITY[layer] do
		local left = r.by - (L.pity[r.counter] or 0)
		table.insert(fine, if canGet(L, r.tier) then `{orBetter(r.tier)} within {count(left, "spin")} (always by spin {r.by}).` else `No {TIER_WORD[r.tier]} is left for you now, so that guarantee gives {TIER_WORD[Rolls.TIERS[Rolls.TIER[r.tier] - 1].key]} instead, in {count(left, "spin")}.`)
	end
	table.insert(fine, "Free and bought spins have the same chances and the same guarantees.")
	if race then
		table.insert(fine, "Silver changes only how you look.")
	elseif hand then
		table.insert(fine, `The 3 cards are always different. The guarantee works on the first card. {asleep} more perks come later and can't be found yet.`)
	end
	if L.wear then
		table.insert(fine, `You can't get the {ONE[layer]} you use, so the others are a little more likely.`)
	end
	table.insert(fine, `Death does not take your {MANY[layer]} or spins. {Rolls.ROUNDING_NOTE}`)
	label(f, 0, ty + P(12, 8), w, 0, table.concat(fine, " "), BODY, P(22, 16), QUIET, { AutomaticSize = Enum.AutomaticSize.Y, TextXAlignment = Enum.TextXAlignment.Left, Name = "Fine" })
end

----- Spins and save slots -----
function PAGES.spins(L)
	head("Spins and save slots", "main")
	stage = { tint = WARM }
	focus = "Corner"
	local shop = view.shop
	local function box(x, y, w, h, title)
		local b = new("Frame", { Name = title, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = PANEL }, canvas)
		round(b, P(16, 12))
		edge(b, LINE, 2, 0.6)
		label(b, P(42, 20), P(30, 6), w - P(84, 40), P(66, 38), title, TITLE, P(50, 30), HI, { TextXAlignment = Enum.TextXAlignment.Left })
		return b
	end
	local xl, xr, w, y, h = P(210, 24), P(980, 431), P(730, 389), P(220, 58), P(450, 214)
	if not shop.on then
		xl = P(960, 422) - w / 2
	end
	local lw, rh = w - P(84, 40), P(94, 52)
	local function line(b, i, text, value)
		label(b, P(42, 20), P(100, 46) + (i - 1) * rh, lw, rh, text, BODY, P(31, 18), TEXT, { TextXAlignment = Enum.TextXAlignment.Left })
		if value then
			label(b, P(42, 20), P(100, 46) + (i - 1) * rh, lw, rh, value, BOLD, P(31, 18), GOLD, { TextXAlignment = Enum.TextXAlignment.Right })
		end
	end
	local free = box(xl, y, w, h, "Free")
	line(free, 1, `Play {Rolls.FREE_SEEDS.daily.minutes} minutes each day`, count(Rolls.FREE_SEEDS.daily.seeds, "spin"))
	line(free, 2, "Pass a new Wall", count(Rolls.FREE_SEEDS.wallFirstClear + (Rolls.FREE_SEEDS.eachEye[layer] or 0), "spin"))
	-- (bought spins an account may not use wait, or turn into points)
	if L.paid > 0 and shop.policy == "restricted" then
		line(free, 3, if small then `You have {count(L.paid, "bought spin")}` else `You have {count(L.paid, "bought spin")} waiting`)
		button(free, "Convert", w - P(42, 16) - P(330, 178), P(100, 46) + 2 * rh + P(11, 3), P(330, 178), P(72, 46), `1 for {Rolls.SHARDS.paidSeed} points`, function()
			if apply("Convert", {}) then
				draw()
			end
		end)
	end
	if not shop.on then
		return
	end
	local robux = box(xr, y, w, h, "Robux")
	if shop.policy ~= "open" then
		label(robux, P(42, 20), P(110, 50), lw, P(220, 130), `Spins for Robux are not available {if shop.policy == "restricted" then "for your account" else "right now"}. You can earn every spin by playing.`, BODY, P(31, 18), TEXT, { TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
	else
		local i = 0
		for _, row in Rolls.PRICES.random do
			if row.layer == layer then
				i += 1
				line(robux, i, count(row.seeds, "spin"))
				local bw = P(230, 140)
				button(robux, "Price_" .. row.key, w - P(42, 16) - bw, P(100, 46) + (i - 1) * rh + P(11, 3), bw, P(72, 46), cost(row), function()
					pack = row
					go("exact")
				end, { off = row.seeds > shop.buys })
			end
		end
		line(robux, i + 1, "Daily limit", if shop.buys >= Rolls.PRICES.dayCap then count(Rolls.PRICES.dayCap, "spin") else `{shop.buys} of {Rolls.PRICES.dayCap} spins left`)
	end
	-- a save slot: a fixed price, not random, so no chances page. The limits come before the price
	for _, row in Rolls.PRICES.fixed do
		if row.slots and row.layer == layer then
			local max = Rolls.SEEDBED.max[layer]
			local bx, bw = P(210, 24), P(1500, 796)
			local s = box(bx, y + h + P(42, 8), bw, P(192, 100), "Save slot")
			s:FindFirstChildOfClass("TextLabel").Position = UDim2.fromOffset(P(42, 20), P(10, 2))
			local pw = P(230, 140)
			label(s, P(42, 20), P(80, 38), bw - pw - P(110, 60), P(96, 56), if L.slots >= max then `You have all {max} slots.` else `Keeps 1 {ONE[layer]} for later. Use it only at the hall or a brazier. You have {L.slots} of {max}. Not random.`, BODY, P(28, 16), TEXT,
				{ Name = "SlotWords", TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
			if L.slots < max then
				button(s, "BuySlot", bw - P(42, 16) - pw, P(94, 44), pw, P(72, 46), cost(row), function()
					if apply("Buy", { key = row.key }) then
						draw()
					end
				end)
			end
		end
	end
end

----- Grafts (chosen, not rolled) -----
function PAGES.grafts(L)
	head("Grafts", "list")
	stage = { tint = COOL }
	focus = "Corner"
	local worn = 0
	for _ in view.grafts do
		worn += 1
	end
	local w = P(1240, 796)
	local f = scroller(P(960, 422) - w / 2, P(130, 58), w + 14, P(920, 326))
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, P(10, 6)) }, f)
	local n = 0
	local function line(text, font, size, color)
		n += 1
		label(f, 0, 0, w, 0, text, font, size, color, { AutomaticSize = Enum.AutomaticSize.Y, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = n })
	end
	line(`You use {worn} of {view.graftSlots}. A graft adds a small thorn effect to one move. You choose it and it costs no spin. Slots open at Eyes II, IV, VI and VIII. A second death takes your grafts. They do not work in a Wall.`, BODY, P(26, 16), TEXT)
	for _, h in Rolls.GRAFT_HOSTS do
		if not Rolls.hostOpen(h, Players.LocalPlayer:GetAttribute("Path"), Players.LocalPlayer:GetAttribute("Star")) then
			continue -- (a spell host shows only on the magic path, from its realm: p5_spec 1.3)
		end
		line(h.name, TITLE, P(40, 24), HI)
		for _, row in Rolls.GRAFTS do
			if not Rolls.graftFits(row.key, h.key) then
				continue
			end
			local on = view.grafts[h.key] == row.key
			local pays = {}
			for k, v in row.cost do
				table.insert(pays, if k == "ember" then `{v} Ember` elseif k == "windup" then `{count(v, "second")} more windup` elseif k == "reach" then `{-v} studs less reach` elseif k == "damage" then `{math.floor((1 - v) * 100 + 0.5)}% less damage` else `{count(v, "second")} more rest`)
			end
			n += 1
			local r = new("Frame", { Size = UDim2.fromOffset(w, P(92, 52)), BackgroundColor3 = PANEL, LayoutOrder = n }, f)
			round(r, P(12, 8))
			local bw = P(190, 110)
			label(r, P(20, 10), 0, w - bw - P(60, 28), P(92, 52), `<b>{row.name}</b>: {plain(row.effect)}. Costs {table.concat(pays, ", ")}.{if row.pvp ~= "same" then ` In PvP: {plain(row.pvp)}.` else ""}`, BODY, P(25, 16), if on then GOLD else TEXT, { RichText = true, TextXAlignment = Enum.TextXAlignment.Left })
			button(r, `Graft_{h.key}_{row.key}`, w - bw - P(12, 4), P(12, 3), bw, P(68, 46), if on then "Take off" else "Use", function()
				if apply("Graft", { host = h.key, key = if on then "" else row.key }) then
					draw()
				end
			end, { off = not on and view.graftSlots == 0 })
		end
	end
	line("Bark comes later.", BODY, P(24, 16), QUIET)
end

----- drawing -----
local function fit()
	local v = gui.AbsoluteSize
	small = v.Y < 500 or v.X < v.Y
	local w, h = P(1920, 844), P(1080, 390)
	local s = math.min(v.X / w, v.Y / h)
	if small then
		s = math.max(s, 0.95)
	end
	canvas.Size = UDim2.fromOffset(w, h)
	scale.Scale, cornerScale.Scale = s, s
	local full = Vector2.new(math.max(v.X, w * s), math.max(v.Y, h * s))
	pan.CanvasSize = UDim2.fromOffset(full.X, full.Y)
	pan.ScrollingEnabled = w * s > v.X + 1 or h * s > v.Y + 1
	pan.ScrollBarThickness = if pan.ScrollingEnabled then 6 else 0
	middle = UDim2.fromOffset(full.X / 2, full.Y / 2)
	canvas.Position = middle
end
function draw()
	if not view or not isOpen then
		return
	end
	local was = GuiService.SelectedObject
	local sel = if was and was:IsDescendantOf(root) then was.Name else nil
	local kept = if scroll and scroll.Parent then scroll.CanvasPosition else Vector2.zero
	local from = page
	for _, top in { canvas, corner } do
		for _, c in top:GetChildren() do
			if not c:IsA("UIScale") then
				c:Destroy()
			end
		end
	end
	act, focus, scroll, stage = nil, nil, nil, nil
	fit()
	PAGES[page](view.layers[layer])
	if scroll and page == from then
		scroll.CanvasPosition = kept
	end
	collect()
	local book = page == "main" or page == "result" -- (drawn by the Ledger)
	pan.Visible = not book
	if not book then
		spaceFn = nil
		Ledger.show({ kind = "other" })
	end
	if sel and os.clock() >= readyAt then -- (a pad's selection: the same button of the new page, else the page's first)
		GuiService.SelectedObject = root:FindFirstChild(sel, true) or (focus and root:FindFirstChild(focus, true))
	end
end
function go(to)
	page, armed = to, nil
	scroll = nil
	if (to == "result" and view.layers[layer].pending) or to == "spins" or to == "exact" then
		guard() -- (nor can a double tap reach a Robux button of the next page)
	end
	if to ~= "replace" and to ~= "result" and to ~= "item" then
		card, slotSel = nil, nil
	end
	if to == "main" then
		later[layer] = nil
	end
	GuiService.SelectedObject = nil
	draw()
	pan.CanvasPosition = Vector2.new(1e4, 0) -- (a screen narrower than the canvas: the words and buttons first)
	fade(to)
	if pad() and focus and os.clock() >= readyAt then
		GuiService.SelectedObject = root:FindFirstChild(focus, true)
	end
end
pan:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(function() -- (the first opening: it is laid out only after go's scroll)
	pan.CanvasPosition = Vector2.new(1e4, 0)
end)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	if isOpen and not spinning then
		draw()
	end
end)

----- opening and closing -----
function Bloodline.close()
	if not isOpen then
		return
	end
	isOpen = false
	visit += 1
	busy, spinning, armed = false, false, nil
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
	gui.Enabled = false
	toast.Visible = false
	Ledger.close()
	spaceFn, fresh = nil, false
	State.pop("Bloodline")
	Bloodline.closed:Fire()
end

function Bloodline.open(atLayer)
	if isOpen then
		return
	end
	refresh()
	if not view then
		Cloth.note("Your spins are still loading. Try again in a moment.")
		return
	elseif isOpen then
		return -- (pressed twice while it loaded)
	end
	isOpen = true
	visit += 1
	readyAt = 0
	-- a waiting result first, but one left with Choose later only when its tab is picked
	local L = view.layers
	if atLayer then
		layer = atLayer
	else
		local free = nil
		for _, lay in Rolls.LAYERS do
			if L[lay].pending and not later[lay] then
				layer, free = lay, nil
				break
			end
			free = free or (if not L[lay].pending then lay else nil)
		end
		if L[layer].pending and later[layer] and free then
			layer = free
		end
	end
	reduced = false
	pcall(function()
		reduced = GuiService.ReducedMotionEnabled == true
	end)
	if RunService:IsStudio() and player:GetAttribute("DevReduced") then -- (a script cannot turn the setting on: tests)
		reduced = true
	end
	Ledger.open(reduced)
	canvas.Visible, corner.Visible = true, true
	gui.Enabled = true
	State.push("Bloodline")
	go(if L[layer].pending then "result" else "main")
end
function Bloodline.isOpen()
	return isOpen
end
-- does a result wait on any layer (the hall opens on it)
function Bloodline.waiting(): boolean
	local v = State.request("BloodView")
	if type(v) ~= "table" then
		return false
	end
	for _, lay in Rolls.LAYERS do
		if v.layers[lay].pending then
			return true
		end
	end
	return false
end

----- input: when a press began, the skip, and a pad (B = the corner button, LB and RB = the tabs, right stick = scroll) -----
local PRESS = { [Enum.UserInputType.MouseButton1] = true, [Enum.UserInputType.Touch] = true, [Enum.UserInputType.Keyboard] = true }
UserInputService.InputBegan:Connect(function(input)
	if not isOpen then
		return
	end
	local key = input.KeyCode
	if PRESS[input.UserInputType] or string.find(input.UserInputType.Name, "Gamepad") then
		pressAt = os.clock()
		if spinning then
			if Ledger.skip() then
				readyAt = math.huge -- (until that press is let go, below)
			end
			return
		end
	end
	if busy or pressAt < readyAt then
		return
	end
	if key == Enum.KeyCode.Space and spaceFn then
		spaceFn()
	elseif key == Enum.KeyCode.Escape and act then -- (Close, Choose later, Back)
		Ui.play("click", 0.25)
		act()
	elseif key == Enum.KeyCode.ButtonB and act then
		act()
	elseif page == "main" and (key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1) then
		local i = table.find(Rolls.LAYERS, layer) + (if key == Enum.KeyCode.ButtonR1 then 1 else -1)
		if Rolls.LAYERS[i] then
			layer = Rolls.LAYERS[i]
			go(if view.layers[layer].pending then "result" else "main")
		end
	end
end)
-- any release, or the window left, lets go of the press that skipped
local function released()
	if readyAt == math.huge then
		readyAt = math.max(landedAt + 0.6, os.clock())
		task.delay(readyAt - os.clock() + 0.02, ready, readyAt)
	end
end
UserInputService.InputEnded:Connect(function(input)
	if PRESS[input.UserInputType] or string.find(input.UserInputType.Name, "Gamepad") then
		released()
	end
end)
UserInputService.WindowFocusReleased:Connect(released)
local stick = 0
UserInputService.InputChanged:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Thumbstick2 then
		stick = if math.abs(input.Position.Y) > 0.2 then input.Position.Y else 0
	end
end)
function Ledger.onFrame(dt)
	if scroll and stick ~= 0 then
		scroll.CanvasPosition -= Vector2.new(0, stick * dt * 900)
	end
end
function Ledger.onLoad()
	if isOpen and not spinning and not busy then
		draw()
	end
end
-- (a pad picked up while the screen is open)
UserInputService.LastInputTypeChanged:Connect(function()
	if isOpen and not spinning and pad() and not GuiService.SelectedObject and focus and os.clock() >= readyAt then
		GuiService.SelectedObject = root:FindFirstChild(focus, true)
	end
end)

-- a free spin came (a Wall, an Eye, the day), or a purchase
State.fxHandlers.Seeds = function(text: string)
	Cloth.note(text, Color3.fromRGB(255, 214, 140), 5)
	if isOpen and not spinning and not busy then
		local mine = visit
		say(text)
		refresh()
		if visit == mine and not spinning and not busy then
			draw()
		end
	end
end

-- Studio only: the spin of a chosen result. Set the player's DevSpin to its key on the open main page of its tab
if RunService:IsStudio() then
	player:GetAttributeChangedSignal("DevSpin"):Connect(function()
		local key = player:GetAttribute("DevSpin")
		if key and isOpen and not busy and not spinning then
			local v = State.request("Dev", { to = "rolls", layer = layer, pend = key })
			if type(v) == "table" and v.layers[layer].pending then
				view = v
				reveal(v.layers[layer].pending)
			end
		end
	end)
end

-- a result left waiting (a disconnect mid-choice): said once on arrival, outside the hall (the hall opens on it)
task.delay(8, function()
	if not player:GetAttribute("InHall") and Bloodline.waiting() then
		Cloth.note("You have a spin result to choose: Menu, then Spins.", Color3.fromRGB(255, 214, 140), 7)
	end
end)

-- a hit or a fight closes the screen; a result waits (as Choose later)
local function hurt()
	if isOpen then
		if spinning or busy or (view and view.layers[layer].pending) then -- (busy: a Spin may be in flight, its result already written)
			later[layer] = true
		end
		Bloodline.close()
	end
end
local function watch(char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then
		return
	end
	local hp, top = hum.Health, hum.MaxHealth
	hum.HealthChanged:Connect(function(h)
		if h < hp - 0.01 and hum.MaxHealth >= top then -- (a race with less health lowers the top, and that is no hit)
			hurt()
		end
		hp, top = h, hum.MaxHealth
	end)
	char:GetAttributeChangedSignal("BlowAt"):Connect(function() -- (a blow given or taken; a Wall clearing it is not one)
		if char:GetAttribute("BlowAt") then
			hurt()
		end
	end)
end
if player.Character then
	task.spawn(watch, player.Character)
end
player.CharacterAdded:Connect(watch)

return Bloodline
