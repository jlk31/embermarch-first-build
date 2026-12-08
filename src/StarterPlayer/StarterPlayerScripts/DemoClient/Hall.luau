--!nonstrict
-- Hall
-- The customisation hall's screen. A character not made yet (the player's InHall, DemoServer) stands held on the
-- hall's dais while this makes it, in five tabs: Look, Outfit, Weapon & Stance, Spins (its own screen,
-- DemoClient.Bloodline), Powers (the loadout's nine slots, and every power or Art for the chosen slot as a technique
-- card, DemoClient.Card). Every change goes to the
-- server at once (Hall: it checks each piece and puts it on your own body), and the camera turns round you (drag, or
-- swipe). Confirm (HallDone) saves the character and sends you out to the TestingGrounds.
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local modules = script.Parent
local Kit = require(modules.Kit)
local Ui = Kit.Ui
local Cloth = require(modules.Cloth)
local State = require(modules.State)
local Hud = require(modules.Hud)
local Card = require(modules.Card)
local Bloodline = require(modules.Bloodline)
local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo.DemoConfig)
local Outfit = require(Demo.Outfit)
local Thorn = require(Demo.Thorn)
local Anim = require(Demo.Anim)
local Rolls = require(Demo.Rolls)

local Hall = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local LOOKS = DemoConfig.LOOKS

-- the four clothes sets, by the names a player sees (the key is the internal Origin: it picks only the clothes)
local SETS = { { "blade", "Soldier's kit" }, { "noble", "Fine clothes" }, { "runaway", "Patched clothes" }, { "upstart", "Sellsword's gear" } }
-- the capes a player may wear (the server holds you to the same list)
local CAPES = DemoConfig.PLAYER_CAPES
local NATURES = { "noble", "runaway", "blade", "upstart" }
local HAIRS = {}
for i, h in LOOKS.hairs do
	if h.hero then
		table.insert(HAIRS, i)
	end
end
local TABS = { "Look", "Outfit", "Weapon & Stance", "Spins", "Powers" }

----- The draft: what the screen has made so far -----
local draft = nil
local function begin()
	local hello = State.request("Hello")
	local raw = hello and hello.choice
	local choice = Outfit.validate(raw) or Outfit.default(player:GetAttribute("Origin"))
	if not table.find(DemoConfig.WEAPON_IDS, choice.weapon) then
		choice.weapon = DemoConfig.WEAPON_IDS[1]
	end
	local slots = {}
	for _, bank in Thorn.BANKS do
		for k = 1, #Thorn.KEYS do
			local attr = Thorn.slotAttr(bank, k)
			slots[attr] = player:GetAttribute(attr)
		end
	end
	draft = {
		choice = choice,
		style = DemoConfig.styleOf(player),
		nature = Thorn.natureKey(nil, player),
		arts = { player:GetAttribute("Art1") },
		slots = slots,
	}
end

----- The screen -----
local gui = Ui.screen("DemoHall", 30)
gui.Enabled = false
local panel = Cloth.panel(gui, { Size = UDim2.fromOffset(420, 600), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Active = true })
local scale = Ui.make("UIScale", { Parent = panel })
Cloth.title(panel, { Size = UDim2.new(1, -40, 0, 30), Position = UDim2.fromOffset(20, 16), Text = "Make your character", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center })
local tabRow = Ui.make("Frame", { Size = UDim2.new(1, -32, 0, 40), Position = UDim2.fromOffset(16, 52), BackgroundTransparency = 1, Parent = panel })
Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), Parent = tabRow })
local list = Ui.make("ScrollingFrame", { Size = UDim2.new(1, -28, 1, -164), Position = UDim2.fromOffset(16, 100), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = Cloth.BRASS_DIM, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = panel })
Ui.make("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
local confirm = Cloth.button(panel, "Confirm and begin", { Size = UDim2.new(1, -32, 0, 46), Position = UDim2.new(0, 16, 1, -14), AnchorPoint = Vector2.new(0, 1) })

-- fitted to the screen: a phone gets the same panel a little smaller, the full height
local function fit()
	local v = camera.ViewportSize
	local s = math.clamp(v.X / 1100, 0.7, 1.15)
	scale.Scale = s
	panel.Size = UDim2.fromOffset(420, math.max(320, (v.Y - 24) / s))
end
fit()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

local tab = 1
local dirty = false
local render -- (below)
local function changed()
	dirty = true
	Ui.play("click", 0.25)
	render()
end

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

-- a row: its name, then < value > (wrapping round), then what the value is, when it has words of its own
local function stepper(label: string, n: number, at: number, name: (number) -> string, desc: ((number) -> string?)?, set: (number) -> ())
	local row = Ui.make("Frame", { Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder(), Parent = list })
	Ui.make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
	Cloth.body(row, { Size = UDim2.new(1, 0, 0, 18), Text = label, TextSize = 14, TextColor3 = Cloth.BRASS, LayoutOrder = 1 })
	local line = Ui.make("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = 2, Parent = row })
	local prev = Cloth.button(line, "<", { Size = UDim2.fromOffset(44, 40) })
	local nxt = Cloth.button(line, ">", { Size = UDim2.fromOffset(44, 40), Position = UDim2.fromScale(1, 0), AnchorPoint = Vector2.new(1, 0) })
	prev.Name, nxt.Name = "Prev", "Next"
	Cloth.title(line, { Size = UDim2.new(1, -100, 1, 0), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0), Text = name(at), TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center })
	local words = desc and desc(at)
	if words then
		Cloth.body(row, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = words, TextSize = 13, TextColor3 = Cloth.ASH, LayoutOrder = 3 })
	end
	prev.Activated:Connect(function()
		set((at - 2) % n + 1)
		changed()
	end)
	nxt.Activated:Connect(function()
		set(at % n + 1)
		changed()
	end)
	row.Name = label
	return row
end

local function heading(text: string)
	Cloth.title(list, { Size = UDim2.new(1, -8, 0, 24), Text = text, TextSize = 18, LayoutOrder = nextOrder() })
end

local function onOff(v: boolean): string
	return if v then "On" else "Off"
end

----- The draw and the stance, played on your own body (own tracks: the controller's are left alone) -----
local preview = { tracks = {} :: { AnimationTrack }, token = 0 }
local function stopPreview()
	for _, t in preview.tracks do
		t:Stop(0.2)
		t:Destroy()
	end
	preview.tracks = {}
end
local function track(animator: Animator, name: string, priority: Enum.AnimationPriority): AnimationTrack?
	local id = Anim.id(name)
	if not id then
		return nil
	end
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, t = pcall(animator.LoadAnimation, animator, a)
	if not ok then
		return nil
	end
	t.Priority = priority
	table.insert(preview.tracks, t)
	return t
end
-- the draw and the stance exactly as the fight plays them (Controller carriage/toggleSheathe): every style draws over
-- the shoulder, a one-handed blade stands in the gait's stance, a shield or a greatsword keeps its own
local function showDraw()
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	preview.token += 1
	local token = preview.token
	stopPreview()
	local s = DemoConfig.STYLES[draft.style] or DemoConfig.STYLES.blade
	local w = DemoConfig.WEAPONS[draft.choice.weapon]
	local drawn = DemoConfig.STYLES.blade
	State.request("Sheathe", true)
	task.wait(0.35)
	if token ~= preview.token then
		return
	end
	local Sets = require(ReplicatedStorage.Demo.SwordSets) -- (sword rework: the sword's own draw and stance, as the fight plays them)
	local draw = track(animator, Sets.move(draft.choice.weapon, "Draw") or drawn.draw, Enum.AnimationPriority.Action2)
	if draw then
		draw:Play(0.1)
	end
	task.wait(drawn.grab or 0.25)
	if token ~= preview.token then
		return -- (closed meanwhile: never draw on the new body)
	end
	State.request("Sheathe", false)
	task.wait(math.max(0, (drawn.time or 1) - (drawn.grab or 0.25) - 0.15))
	if token ~= preview.token then
		return
	end
	local stance = track(animator, Sets.move(draft.choice.weapon, "Stance") or (if w.stance ~= "StanceL" then w.stance elseif DemoConfig.PLAYER.gait == "bruiser" then "BruiserStance" else s.stance), Enum.AnimationPriority.Action)
	if stance then
		stance.Looped = true
		stance:Play(0.25)
	end
	if draw then
		draw:Stop(0.25)
	end
end

----- The Powers tab's loadout and its cards -----
-- the slots: one Art (the Echo key is the ancestor Echo's, worn in the Basin), nine thorn powers, nine bloom powers. One is picked; a card tapped goes into it
local Keybinds = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("Keybinds"))
local SLOTS = { { kind = "art", k = 1, label = "Art 1" } }
for _, bank in Thorn.BANKS do
	for k = 1, #Thorn.KEYS do
		table.insert(SLOTS, { kind = bank, k = k, attr = Thorn.slotAttr(bank, k), label = "" })
	end
end
local function slotLabels() -- (each slot named by its key: the binds may move it)
	for _, s in SLOTS do
		if s.attr then
			s.label = (if s.kind == "offense" then "Thorn " else "Bloom ") .. Keybinds.label("Slot" .. s.k)
		end
	end
end
slotLabels()
Keybinds.changed.Event:Connect(slotLabels)
local pick = 1
local CARD_SCALE = 1.1 -- (inside the panel's own UIScale: a phone's 0.7 still reads at 0.77, the card doc's floor is 0.75)

local function slotted(s): string?
	return if s.kind == "art" then draft.arts[s.k] else draft.slots[s.attr]
end
-- the slots this body may fill: all nine for the Rootfather's Line, else Art 1 and the first slot of the race power's
-- bank (race_lineage_plan 4.1: the race's whole thorn bank)
local function shown(s): boolean
	if s.kind ~= "art" and not Thorn.banksOpen(player) then
		return false -- (owner 12-08: no thorn slots on the magic path)
	end
	local race = Thorn.raceOf(player)
	if not race then
		return true
	end
	local own = Rolls.BY.race[race]
	return s.k == 1 and (s.kind == "art" or (own ~= nil and s.kind == Thorn.ABILITIES[own.power].kind))
end
local function nameIn(s, id: string?): string
	local raw = id and (if s.kind == "art" then DemoConfig.ARTS[id] else Thorn.ABILITIES[id])
	return if raw then raw.name else "Empty"
end

-- put a power or Art in a slot; one already in another slot of the same kind swaps with it (as the server does)
local function put(s, id: string)
	if s.kind == "art" then
		draft.arts[s.k] = id
	else
		for j = 1, #Thorn.KEYS do
			local there = Thorn.slotAttr(s.kind, j)
			if there ~= s.attr and draft.slots[there] == id then
				draft.slots[there] = draft.slots[s.attr]
			end
		end
		draft.slots[s.attr] = id
	end
	changed()
end

-- one holder per card, kept while the hall is open (a card is about 200 instances); the card itself is built one a
-- frame behind it, so the first look at a long list does not hitch
local holders: { [string]: Frame } = {}
local toBuild = {}
local building = false
local function buildCards()
	if building then
		return
	end
	building = true
	while #toBuild > 0 do
		local job = table.remove(toBuild, 1)
		if holders[job.key] == job.holder then -- (not dropped by a close meanwhile)
			local def = if job.kind == "art" then Card.fromArt(job.id) else Card.fromThorn(job.id, { star = player:GetAttribute("Star") or 0 })
			if def then
				local c = Card.new(def, { scale = CARD_SCALE, onActivate = function()
					put(SLOTS[pick], job.id)
				end })
				c.AnchorPoint = Vector2.new(0.5, 0.5)
				c.Position = UDim2.new(0.5, 0, 0.5, 35)
				c.ZIndex = 2
				c.Parent = job.holder
				Card.reveal(c)
			end
			task.wait()
		end
	end
	building = false
end
local function holderFor(kind: string, id: string): Frame
	local key = kind .. ":" .. id
	local h = holders[key]
	if h then
		return h
	end
	local w, ht = Card.SIZE.X * CARD_SCALE, Card.SIZE.Y * CARD_SCALE
	-- (the crest's rays reach about 36 design px above the card's top: the tag sits clear of them)
	h = Ui.make("Frame", { Name = "Pick_" .. id, Size = UDim2.fromOffset(w, ht + 70), BackgroundTransparency = 1 })
	h:SetAttribute("Kept", true)
	Ui.make("TextLabel", { Name = "Tag", Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Font = Enum.Font.Merriweather, TextSize = 15, Text = "", TextColor3 = Cloth.ASH, Parent = h })
	-- the ring round the card in the picked slot (the card frame spans 30..550 of its 580 design height)
	local ring = Ui.make("Frame", { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 35), Size = UDim2.fromOffset(w + 16, 520 * CARD_SCALE + 16), BackgroundColor3 = Cloth.BRASS, BackgroundTransparency = 0.8, ZIndex = 1, Visible = false, Parent = h })
	Ui.make("UICorner", { CornerRadius = UDim.new(0, 18), Parent = ring })
	Ui.make("UIStroke", { Color = Color3.fromRGB(255, 214, 140), Thickness = 4, Parent = ring })
	holders[key] = h
	table.insert(toBuild, { key = key, kind = kind, id = id, holder = h })
	task.spawn(buildCards)
	return h
end
local function dropCards()
	for _, h in holders do
		h:Destroy()
	end
	holders, toBuild = {}, {}
end

----- The tabs -----
local BUILD = {}

BUILD[1] = function() -- Look
	local look = draft.choice.look
	stepper("Skin", #LOOKS.skins, look.skin, function(i)
		return LOOKS.skins[i].name
	end, nil, function(i)
		look.skin = i
	end)
	-- the face: drawn (the house's own), or made of parts
	stepper("Face", #LOOKS.eyes + 1, (look.eyes or 0) + 1, function(i)
		return if i == 1 then "Drawn" else LOOKS.eyes[i - 1].name .. " eyes"
	end, nil, function(i)
		if i == 1 then
			look.eyes, look.eyeColor, look.nose, look.mouth = nil, nil, nil, nil
		else
			look.eyes = i - 1
			look.eyeColor, look.nose, look.mouth = look.eyeColor or 1, look.nose or 1, look.mouth or 1
		end
	end)
	if look.eyes then
		stepper("Eye colour", #LOOKS.eyeColors, look.eyeColor or 1, function(i)
			return LOOKS.eyeColors[i].name
		end, nil, function(i)
			look.eyeColor = i
		end)
		stepper("Nose", #LOOKS.noses, look.nose or 1, function(i)
			return LOOKS.noses[i].name
		end, nil, function(i)
			look.nose = i
		end)
		stepper("Mouth", #LOOKS.mouths, look.mouth or 1, function(i)
			return LOOKS.mouths[i].name
		end, nil, function(i)
			look.mouth = i
		end)
	end
	stepper("Hair", #HAIRS, table.find(HAIRS, look.hair) or 1, function(i)
		return LOOKS.hairs[HAIRS[i]].name
	end, nil, function(i)
		look.hair = HAIRS[i]
	end)
	stepper("Hair colour", #LOOKS.hairColors, look.hairColor, function(i)
		return LOOKS.hairColors[i].name
	end, nil, function(i)
		look.hairColor = i
	end)
end

BUILD[2] = function() -- Outfit
	local c = draft.choice
	local set = DemoConfig.ORIGINS[c.origin]
	local at = 1
	for i, s in SETS do
		if s[1] == c.origin then
			at = i
		end
	end
	stepper("Clothes", #SETS, at, function(i)
		return SETS[i][2]
	end, nil, function(i)
		c.origin, c.palette, c.toggles = SETS[i][1], 1, {}
		local fresh = DemoConfig.ORIGINS[c.origin]
		for _, t in fresh.toggles do
			c.toggles[t.key] = t.default
		end
	end)
	stepper("Colours", #set.palettes, c.palette, function(i)
		return set.palettes[i].name
	end, nil, function(i)
		c.palette = i
	end)
	for _, t in set.toggles do
		local on = c.toggles[t.key]
		if on == nil then
			on = t.default
		end
		stepper(t.label, 2, if on then 1 else 2, function(i)
			return onOff(i == 1)
		end, nil, function(i)
			c.toggles[t.key] = i == 1
		end)
	end
	local garments = DemoConfig.GARMENTS.player
	local g = 1
	for i, opt in garments do
		if opt[2] == (c.garment or "None") then
			g = i
		end
	end
	stepper("Over it", #garments, g, function(i)
		return garments[i][1]
	end, nil, function(i)
		c.garment = if garments[i][2] == "None" then nil else garments[i][2]
		c.hood = c.garment ~= nil and c.hood == true
	end)
	if c.garment then
		stepper("Hood", 2, if c.hood then 1 else 2, function(i)
			return if i == 1 then "Up" else "Down"
		end, nil, function(i)
			c.hood = i == 1
		end)
	end
	local cape = 1
	for i, opt in CAPES do
		if opt[1] == c.cloak then
			cape = i
		end
	end
	stepper("Cape", #CAPES, cape, function(i)
		return CAPES[i][2]
	end, nil, function(i)
		c.cloak = CAPES[i][1]
	end)
end

BUILD[3] = function() -- Weapon & Stance
	local ids = DemoConfig.WEAPON_IDS
	heading("Weapon")
	stepper("Weapon", #ids, table.find(ids, draft.choice.weapon) or 1, function(i)
		return DemoConfig.WEAPONS[ids[i]].name
	end, function(i)
		return DemoConfig.WEAPONS[ids[i]].blurb
	end, function(i)
		draft.choice.weapon = ids[i]
		task.delay(0.3, showDraw)
	end)
	heading("Sword style")
	local styles = DemoConfig.STYLE_IDS
	stepper("Style", #styles, table.find(styles, draft.style) or 1, function(i)
		return DemoConfig.STYLE_TEXT[styles[i]].title
	end, function(i)
		return DemoConfig.STYLE_TEXT[styles[i]].blurb
	end, function(i)
		draft.style = styles[i]
		task.delay(0.3, showDraw)
	end)
	local again = Cloth.button(list, "Show the draw again", { Size = UDim2.new(1, -8, 0, 40), LayoutOrder = nextOrder() })
	again.Activated:Connect(function()
		task.spawn(showDraw)
	end)
end

BUILD[4] = function() -- Spins (its own full screen; this tab only opens it)
	heading("Spins")
	Cloth.body(list, { Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = "Use free spins to get a race, a skill, perks and a color. Death does not take them.", TextSize = 13, TextColor3 = Cloth.ASH, LayoutOrder = nextOrder() })
	local go = Cloth.button(list, "Open spins", { Name = "OpenBasin", Size = UDim2.new(1, -8, 0, 46), LayoutOrder = nextOrder() })
	go.Activated:Connect(function()
		Bloodline.open()
	end)
end

BUILD[5] = function() -- Powers
	heading("The thorn")
	stepper("Thorn's Nature", #NATURES, table.find(NATURES, draft.nature) or 1, function(i)
		return Thorn.NATURE[NATURES[i]].name
	end, function(i)
		return Thorn.NATURE[NATURES[i]].desc
	end, function(i)
		draft.nature = NATURES[i]
	end)
	heading("Your loadout")
	local echo = Rolls.BY.echo[player:GetAttribute("Echo") or ""]
	local keys = if not Thorn.banksOpen(player) then "" elseif UserInputService.KeyboardEnabled then `Thorn powers on your slot keys (Menu, Controls), Bloom powers after {Keybinds.label("Bank")}. ` else ""
	local own = Rolls.BY.race[Thorn.raceOf(player) or ""]
	local blood = if own and not Thorn.banksOpen(player) then own.name .. " blood: one Art (the thorn power sleeps on the magic path). " elseif own then own.name .. " blood: one thorn power and one Art. " else "" -- (owner 12-08)
	Cloth.body(list, { Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = blood .. keys .. `Choose a slot, then a card to put in it. Key {Keybinds.label("Echo")} is your skill: ` .. (echo and echo.name or "none yet. Get one in the Spins tab") .. ".", TextSize = 13, TextColor3 = Cloth.ASH, LayoutOrder = nextOrder() })
	local grid = Ui.make("Frame", { Name = "Loadout", Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder(), Parent = list })
	Ui.make("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 0, 52), CellPadding = UDim2.fromOffset(8, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	if not shown(SLOTS[pick]) then
		pick = 1 -- (Art 1: every body has it)
	end
	for i, s in SLOTS do
		if not shown(s) then
			continue
		end
		local b = Cloth.button(grid, "", { Name = "Slot" .. i, LayoutOrder = i })
		local label = b:FindFirstChildOfClass("TextLabel")
		if label then
			label.RichText = true
			label.TextWrapped = true
			label.Text = `<font size="12" color="#{(if i == pick then Cloth.BRASS else Cloth.ASH):ToHex()}">{s.label}</font>\n{nameIn(s, slotted(s))}`
		end
		if i == pick then
			Ui.make("UIStroke", { Color = Cloth.BRASS, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b })
		end
		b.Activated:Connect(function()
			if pick ~= i then
				pick = i -- (the list stays where it is: its cards follow the slots, and a phone's scroll is long)
				Ui.play("click", 0.25)
				render()
			end
		end)
	end
	local s = SLOTS[pick]
	heading("Choose for " .. s.label)
	local origin = player:GetAttribute("Origin")
	local race = Thorn.raceOf(player)
	for _, id in (if s.kind == "art" then DemoConfig.knownArts(origin, race) else Thorn.knownIn(s.kind, 8, origin, race)) do
		local h = holderFor(if s.kind == "art" then "art" else "thorn", id)
		-- where this card sits now: this slot (ringed), another slot of the same kind, or nowhere
		local here = slotted(s) == id
		local elsewhere = nil
		for _, o in SLOTS do
			if o ~= s and (o.kind == s.kind) and slotted(o) == id then
				elsewhere = o.label
			end
		end
		h.Ring.Visible = here
		h.Tag.Text = if here then "◆  In " .. s.label .. "  ◆" elseif elsewhere then "In " .. elsewhere .. " (picking it swaps)" else ""
		h.Tag.TextColor3 = if here then Cloth.BRASS else Cloth.ASH
		h.LayoutOrder = nextOrder()
		h.Parent = list
	end
end

-- the gamepad's selection by names under the list, so a rebuilt row gets it back
local function pathIn(obj: Instance?): { string }?
	if not obj or not obj:IsDescendantOf(list) then
		return nil
	end
	local names = {}
	while obj ~= list do
		table.insert(names, 1, obj.Name)
		obj = obj.Parent
	end
	return names
end

local tabButtons = {}
function render()
	local keep = list.CanvasPosition
	local sel = pathIn(GuiService.SelectedObject)
	for _, child in list:GetChildren() do
		if child:GetAttribute("Kept") then
			child.Parent = nil -- (a cached card: built once)
		elseif not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	order = 0
	BUILD[tab]()
	list.CanvasPosition = keep
	if sel then
		local at: Instance? = list
		for _, n in sel do
			at = at and at:FindFirstChild(n)
		end
		if at and at:IsA("GuiObject") and at.Selectable then
			GuiService.SelectedObject = at
		end
	end
	for i, b in tabButtons do
		b.underline.Visible = i == tab
	end
end

for i, name in TABS do
	local b = Cloth.button(tabRow, name, { Size = UDim2.new(0.2, -4, 1, 0), LayoutOrder = i })
	b.Name = "Tab" .. i
	local label = b:FindFirstChildOfClass("TextLabel")
	if label then
		label.TextSize = 14
		label.TextWrapped = true -- (a phone's narrow tab: two lines, not clipped)
	end
	local underline = Ui.make("Frame", { Size = UDim2.new(1, -12, 0, 2), Position = UDim2.new(0, 6, 1, 1), BackgroundColor3 = Cloth.BRASS, BorderSizePixel = 0, Visible = false, Parent = b })
	tabButtons[i] = { button = b, underline = underline }
	b.Activated:Connect(function()
		if tab ~= i then
			tab = i
			list.CanvasPosition = Vector2.zero
			Ui.play("click", 0.25)
			render()
			if i == 3 then
				task.spawn(showDraw)
			elseif i == 4 then
				Bloodline.open()
			end
		end
	end)
end
-- a race worn in the Basin changes the Arts and the powers (the server's applyRace): the draft takes them back
Bloodline.closed.Event:Connect(function()
	if not draft then
		return
	end
	draft.arts = { player:GetAttribute("Art1") }
	for _, s in SLOTS do
		if s.attr then
			draft.slots[s.attr] = player:GetAttribute(s.attr)
		end
	end
	if gui.Enabled then
		render()
	end
end)

----- The camera: round your body, turned by a drag; close on the face for the Look tab -----
local yaw = 0
local dragging: InputObject? = nil
local lastX = 0
UserInputService.InputBegan:Connect(function(input, processed)
	if gui.Enabled and not processed and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		dragging = input
		lastX = input.Position.X
	end
end)
-- (by position, not Delta: one sum for a mouse and a finger)
UserInputService.InputChanged:Connect(function(input)
	if not dragging or not gui.Enabled then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement or (input.UserInputType == Enum.UserInputType.Touch and input == dragging) then
		yaw -= (input.Position.X - lastX) * 0.012
		lastX = input.Position.X
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = nil
	end
end)

local function frame(dt: number)
	Hud.setVisible(false) -- (arriving in the body shows it; not here)
	local body = player.Character
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local close = tab == 1
	local dist = if close then 7 else 10.5
	local focus = root.Position + Vector3.new(0, if close then 1.5 else 0.2, 0)
	local eye = focus + CFrame.Angles(0, yaw, 0) * Vector3.new(0, if close then 0.2 else 1.2, -dist)
	-- the body stands in the middle of the screen left of the panel
	local v = camera.ViewportSize
	local p = panel.AbsoluteSize.X / math.max(1, v.X)
	local shift = p * dist * math.tan(math.rad(camera.FieldOfView / 2)) * (v.X / math.max(1, v.Y))
	local want = CFrame.lookAt(eye, focus) * CFrame.new(shift, 0, 0)
	camera.CFrame = camera.CFrame:Lerp(want, math.min(1, dt * 8))
end

----- Opening and closing -----
local isOpen = false
local armedAt = 0
local busy = false

local function open()
	if isOpen then
		return
	end
	isOpen = true
	begin()
	tab = 1
	pick = 1
	yaw = 0
	confirm.Text = "Confirm and begin"
	render()
	gui.Enabled = true
	State.push("Hall")
	pcall(function()
		GuiService.TouchControlsEnabled = false
	end)
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = tabButtons[1].button -- (a pad drives the screen from the first tab)
	end
	RunService:BindToRenderStep("DemoHall", Enum.RenderPriority.Camera.Value + 1, frame)
	-- a result left waiting (a disconnect mid-choice) opens the Basin on it
	task.spawn(function()
		if Bloodline.waiting() and isOpen then
			tab = 4
			render()
			Bloodline.open()
		end
	end)
	-- every change sent at once, the latest one again when the server found it too quick
	task.spawn(function()
		local sentAt = 0
		while isOpen do
			if dirty and not busy and os.clock() - sentAt > 0.15 then
				dirty = false
				sentAt = os.clock()
				if not State.request("Hall", draft) then
					dirty = true
				end
			end
			task.wait(0.05)
		end
	end)
end

local function close()
	if not isOpen then
		return
	end
	isOpen = false
	Bloodline.close() -- (opened from the Spins tab: it leaves with the hall)
	preview.token += 1
	stopPreview()
	dropCards()
	RunService:UnbindFromRenderStep("DemoHall")
	gui.Enabled = false
	State.pop("Hall")
	pcall(function()
		GuiService.TouchControlsEnabled = true
	end)
	camera.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum
	end
	-- (the hall looks you in the face; out here you look the way the spawn does, at the pads)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local look = root.CFrame.LookVector
		camera.CFrame = CFrame.lookAlong(root.Position - look * 10 + Vector3.new(0, 3, 0), look - Vector3.new(0, 0.2, 0))
	end
	Hud.setVisible(true)
end

-- pressed twice within 6 s: the character is made once
confirm.Activated:Connect(function()
	if busy or not draft then
		return
	end
	if armedAt == 0 then
		local at = os.clock()
		armedAt = at
		confirm.Text = "Sure? Press again to begin"
		task.delay(6, function()
			if armedAt == at and not busy then
				armedAt = 0
				confirm.Text = "Confirm and begin"
			end
		end)
		Ui.play("click", 0.3)
		return
	end
	busy = true
	dirty = false
	confirm.Text = "Saving..."
	local ok = State.request("HallDone", draft)
	busy = false
	armedAt = 0
	if not ok and isOpen then
		confirm.Text = "That didn't take. Try again"
	end
end)

local function check()
	if player:GetAttribute("InHall") then
		open()
	else
		close()
	end
end
player:GetAttributeChangedSignal("InHall"):Connect(check)
task.defer(check)

Hall.open, Hall.close = open, close
return Hall
