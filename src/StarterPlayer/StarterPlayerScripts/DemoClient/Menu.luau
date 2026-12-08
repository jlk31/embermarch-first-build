--!nonstrict
-- Menu
-- The player's menu: the Menu button (top left, or M) opens a small panel. Reset there, pressed and then confirmed,
-- wipes your character and loadout (DemoServer Reset: checked and rate-limited there) and sends you back to the hall
-- to make a new one. Controls lists the keys. Cards shows a technique card for everything you can do now (DemoClient.Card). Spins opens the spin screen (DemoClient.Bloodline: changes there need the hall or a
-- brazier). Hidden while you are in the hall.
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local modules = script.Parent
local Kit = require(modules.Kit)
local Ui = Kit.Ui
local Cloth = require(modules.Cloth)
local State = require(modules.State)
local Realm = require(modules.Realm)
local Walls = require(modules.Walls)
local Bloodline = require(modules.Bloodline)
local SwordPath = require(modules.SwordPath)
local Card = require(modules.Card)
local Weave = require(modules.Weave)
local Demo = ReplicatedStorage:WaitForChild("Demo")
local Thorn = require(Demo:WaitForChild("Thorn"))
local Rolls = require(Demo:WaitForChild("Rolls"))
local SwordShared = require(Demo:WaitForChild("SwordPath"))
local CardText = require(Demo:WaitForChild("CardText"))
local Keybinds = require(Demo:WaitForChild("Keybinds"))
local EmberCoreFx = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("EmberCoreFx"))

local Menu = {}

local player = Players.LocalPlayer

local gui = Ui.screen("DemoMenu", 20)
-- (on a keyboard the fight locks the mouse, so the button wears its key)
local openButton = Cloth.button(gui, if UserInputService.KeyboardEnabled then "Menu  " .. Keybinds.label("Menu") else "Menu", { Name = "Open", Size = UDim2.fromOffset(96, 40), Position = UDim2.fromOffset(16, 64) })
local panel = Cloth.panel(gui, { Name = "Panel", Size = UDim2.fromOffset(380, 456), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Active = true, Visible = false })
Cloth.title(panel, { Size = UDim2.new(1, -40, 0, 30), Position = UDim2.fromOffset(20, 18), Text = "Menu", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center })
local words = Cloth.body(panel, { Size = UDim2.new(1, -48, 0, 70), Position = UDim2.fromOffset(24, 58), TextSize = 14, TextColor3 = Cloth.ASH, TextXAlignment = Enum.TextXAlignment.Center })
local bloodButton = Cloth.button(panel, "Spins", { Name = "Bloodline", Size = UDim2.new(1, -48, 0, 44), Position = UDim2.fromOffset(24, 136) })
local coreButton = Cloth.button(panel, "Ember Core", { Name = "EmberCore", Size = UDim2.new(1, -48, 0, 44), Position = UDim2.fromOffset(24, 188) })
local cardsButton = Cloth.button(panel, "Cards", { Name = "Cards", Size = UDim2.new(1, -48, 0, 44), Position = UDim2.fromOffset(24, 240) })
local keysButton = Cloth.button(panel, "Controls", { Name = "Controls", Size = UDim2.new(1, -48, 0, 44), Position = UDim2.fromOffset(24, 292) })
local reset = Cloth.button(panel, "Reset character", { Name = "Reset", Size = UDim2.new(1, -48, 0, 44), Position = UDim2.fromOffset(24, 344) })
local back = Cloth.button(panel, "Close", { Name = "Close", Size = UDim2.new(1, -48, 0, 40), Position = UDim2.new(0, 24, 1, -16), AnchorPoint = Vector2.new(0, 1) })

----- The Controls page: every key, each rebindable one on a plate you click (DemoClient.KeysPage) -----
local keys = Cloth.panel(gui, { Name = "Keys", Size = UDim2.fromOffset(500, 540), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Active = true, Visible = false })
local keysScale = Ui.make("UIScale", { Parent = keys })
Cloth.title(keys, { Size = UDim2.new(1, -40, 0, 30), Position = UDim2.fromOffset(20, 16), Text = "Controls", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center })
require(modules.KeysPage).build(keys)
Cloth.body(keys, { Size = UDim2.new(1, -48, 0, 22), Position = UDim2.fromOffset(24, 458), TextColor3 = Color3.fromRGB(196, 52, 48), TextXAlignment = Enum.TextXAlignment.Center, Text = "You can still be struck while you read this." })
local keysBack = Cloth.button(keys, "Back", { Name = "Back", Size = UDim2.fromOffset(160, 36), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16) })

----- The Cards page: a technique card for everything you can do now, each with its counter and its key -----
-- Built on open, one card a frame (each is about 200 instances), and dropped on close.
local CARD_SCALE = 0.75 -- (the card doc's floor for reading)
-- a dark scrim under the page: 21 cards over moving world text read busy (P8: cold world, one warm thing)
local cardsScrim = Ui.make("Frame", { Name = "CardsScrim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 7, 10), BackgroundTransparency = 0.15, BorderSizePixel = 0, Active = true, Visible = false, Parent = gui })
local cards = Cloth.panel(gui, { Name = "Cards", Size = UDim2.fromScale(0.92, 0.88), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Active = true, Visible = false })
Cloth.title(cards, { Size = UDim2.new(1, -40, 0, 30), Position = UDim2.fromOffset(20, 14), Text = "Cards", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center })
Cloth.body(cards, { Size = UDim2.new(1, -48, 0, 20), Position = UDim2.fromOffset(24, 44), TextSize = 14, TextColor3 = Color3.fromRGB(196, 52, 48), TextXAlignment = Enum.TextXAlignment.Center, Text = "Each card says how to answer it. You can still be struck while you read this." })
local shelf = Ui.make("ScrollingFrame", { Name = "Shelf", Size = UDim2.new(1, -32, 1, -128), Position = UDim2.fromOffset(16, 70), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, ScrollBarImageColor3 = Cloth.BRASS, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = cards })
Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(Card.SIZE.X * CARD_SCALE, Card.SIZE.Y * CARD_SCALE), CellPadding = UDim2.fromOffset(14, 14), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = shelf })
Ui.make("UIPadding", { PaddingTop = UDim.new(0, 40), PaddingBottom = UDim.new(0, 16), Parent = shelf }) -- (room for the crest's rays)
cards:GetPropertyChangedSignal("Visible"):Connect(function()
	cardsScrim.Visible = cards.Visible
	local top = GuiService:GetGuiInset().Y -- (kept below the top bar; read on open: it is 0 while the core GUI loads)
	cards.Size, cards.Position = UDim2.new(0.92, 0, 0.88, -top), UDim2.new(0.5, 0, 0.5, top / 2)
end)
local cardsBack = Cloth.button(cards, "Back", { Name = "Back", Size = UDim2.fromOffset(160, 36), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12) })

-- everything this body can do now: the path, its techniques and Ledger links, grafts, thorn powers (the race's among
-- them), agility, the Art, the Echo, and the Walls on your ladder with their tells. Read from the same mirrors the server sets
local function kit(): { any }
	local out = {}
	local function add(def)
		if def then
			table.insert(out, def)
		end
	end
	local path = player:GetAttribute("Path")
	local star = player:GetAttribute("Star") or 0
	if path and path ~= "" then
		local altar = Walls.altarCard(path)
		altar.key = "Chosen" -- (yours for this life: the altar's "Hold E" is for the Crossing only)
		add(altar)
	end
	local grafted = false
	for _, h in Rolls.GRAFT_HOSTS do
		grafted = grafted or player:GetAttribute("Graft_" .. h.key) ~= nil
	end
	for _, id in { "tempered", "breath", "kindled", "flare", "barbs" } do
		if SwordPath.realm() >= CardText.TECH[id].tier and (id ~= "barbs" or grafted) then -- (the barbs ride a graft)
			add(Card.fromTech(id))
		end
	end
	if SwordPath.realm() >= 3 then
		local chain = {}
		for w in string.gmatch(player:GetAttribute("Ledger") or "", "%S+") do
			table.insert(chain, w)
		end
		for i, s in if SwordShared.legal(chain) then chain else SwordShared.DEFAULT do
			local link, timing = SwordShared.parse(s)
			add(Card.fromLink(link, timing, SwordPath.LINK_NAME[link], i))
		end
	end
	for _, h in Rolls.GRAFT_HOSTS do
		local g = player:GetAttribute("Graft_" .. h.key)
		if g then
			add(Card.fromGraft(g, h.key))
		end
	end
	if path == "magic" then -- (the Weave's slotted spells, p5_spec 3.3)
		for _, id in Weave.slots() do
			add(id ~= "" and Card.fromSpell(id, Weave.stateOf(id)))
		end
	end
	for _, bank in Thorn.BANKS do
		for k = 1, #Thorn.KEYS do
			local id = player:GetAttribute(Thorn.slotAttr(bank, k))
			if id then
				add(Card.fromThorn(id, { star = star }))
			end
		end
	end
	local agile = {}
	for id, raw in Thorn.ABILITIES do
		if raw.kind == "agility" and Thorn.known(id, star, player:GetAttribute("Origin"), Thorn.raceOf(player)) then
			table.insert(agile, id)
		end
	end
	table.sort(agile)
	for _, id in agile do
		add(Card.fromThorn(id, { star = star }))
	end
	add(player:GetAttribute("Art1") and Card.fromArt(player:GetAttribute("Art1")))
	add(player:GetAttribute("Echo") and Card.fromEcho(player:GetAttribute("Echo")))
	for _, ladder in { Walls.LADDER.thorn, Walls.LADDER[path or ""] or {} } do
		for _, key in ladder do
			add(Card.fromWall(key, Walls.ROOMS[key]))
		end
	end
	return out
end

local shelfGen = 0
local function dropShelf()
	shelfGen += 1
	for _, c in shelf:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end
local function fillShelf()
	dropShelf()
	local gen = shelfGen
	task.spawn(function()
		for i, def in kit() do
			if gen ~= shelfGen then
				return
			end
			local c = Card.new(def, { scale = CARD_SCALE, selectable = false })
			c.LayoutOrder = i
			c.Parent = shelf
			Card.reveal(c)
			task.wait()
		end
	end)
end

----- The Ember Core page (progression_plan 4.2, 7.6) -----
-- The core in a ViewportFrame with your eyes open, the thorn ladder with its stages, the counters toward the next
-- Wall, its Scars and rest, and a hint. In the loading screen's hand (ink, two brass rings turning, Fondamento and
-- Merriweather) with the technique card's thorn colours. Reads only the attributes Progress mirrors.
local INK = Color3.fromRGB(8, 7, 10)
local GOLD = Realm.GOLD
local BARK = Color3.fromRGB(206, 146, 112) -- (the thorn card's label colour)
local THORN_RED = Color3.fromRGB(200, 40, 30)
local GLOW = "rbxassetid://109937142716352" -- the Veil's soft round light
local TITLE_FONT = Font.fromEnum(Enum.Font.Fondamento)
local BODY_FONT = Font.fromEnum(Enum.Font.Merriweather)
local ITALIC = Font.new(BODY_FONT.Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic)
local ROMAN = { [0] = "0", "I", "II", "III", "IV", "V", "VI", "VII", "VIII" }

local page = Ui.make("Frame", { Name = "Core", Size = UDim2.fromOffset(680, 500), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = INK, BorderSizePixel = 0, Active = true, Visible = false, Parent = gui }, { Ui.corner(10), Ui.stroke(Cloth.BRASS, 1.5, 0.2) })
local pageScale = Ui.make("UIScale", { Parent = page })
local function label(props)
	props.BackgroundTransparency = 1
	props.Parent = props.Parent or page
	return Ui.make("TextLabel", props)
end
label({ Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 16), FontFace = BODY_FONT, TextSize = 14, TextColor3 = Cloth.BRASS, Text = "E M B E R   C O R E" })
local title = label({ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 34), FontFace = TITLE_FONT, TextSize = 32, TextColor3 = GOLD })
Cloth.rule(page, { Size = UDim2.new(1, -120, 0, 14), Position = UDim2.fromOffset(60, 78) })

-- the core in its rings
local well = Ui.make("Frame", { Size = UDim2.fromOffset(280, 280), Position = UDim2.fromOffset(24, 100), BackgroundTransparency = 1, Parent = page })
Ui.make("ImageLabel", { Image = GLOW, ImageColor3 = Color3.fromRGB(170, 62, 30), ImageTransparency = 0.5, Size = UDim2.fromScale(1.1, 1.1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Parent = well })
local rings = {}
for i, size in { 270, 232 } do
	local ring = Ui.make("Frame", { Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Parent = well }, { Ui.corner(size), Ui.stroke(Cloth.BRASS, if i == 1 then 1.5 else 1, if i == 1 then 0.35 else 0.55) })
	if i == 1 then -- (four diamonds ride the outer ring, as on the loading screen)
		for k = 0, 3 do
			local a = k * math.pi / 2
			Ui.make("Frame", { Size = UDim2.fromOffset(9, 9), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)), Rotation = 45, BackgroundColor3 = Cloth.BRASS, BorderSizePixel = 0, Parent = ring })
		end
	end
	rings[i] = ring
end
local view = Ui.make("ViewportFrame", { Size = UDim2.fromOffset(240, 280), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Ambient = Color3.fromRGB(190, 140, 130), LightColor = Color3.fromRGB(255, 190, 150), Parent = well })
local viewCam = Ui.make("Camera", { FieldOfView = 40, CFrame = CFrame.lookAt(Vector3.new(0, 0, -9), Vector3.zero), Parent = view })
view.CurrentCamera = viewCam
local coreModel = ReplicatedStorage.Demo:WaitForChild("ProgressionAssets"):WaitForChild("EmberCore"):Clone()
coreModel:PivotTo(CFrame.new())
coreModel.Parent = view
local eyesLine = label({ Size = UDim2.fromOffset(280, 20), Position = UDim2.fromOffset(24, 384), FontFace = BODY_FONT, TextSize = 14, TextColor3 = Cloth.ASH })
-- the Stained Banner (permadeath: one more death and the save goes back to zero)
local stainLine = label({ Size = UDim2.fromOffset(330, 30), Position = UDim2.fromOffset(326, 378), FontFace = ITALIC, TextSize = 14, TextColor3 = Color3.fromRGB(196, 52, 48), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left })

-- the one ladder, named by your path (pc_p3_spec 3.2)
local LADDER = { sword = "T H E   S W O R D   P A T H", magic = "T H E   L A N T E R N   P A T H" }
local ladder = label({ Size = UDim2.fromOffset(330, 18), Position = UDim2.fromOffset(326, 100), FontFace = BODY_FONT, TextSize = 14, TextColor3 = BARK, Text = "T H E   T H O R N   P A T H", TextXAlignment = Enum.TextXAlignment.Left })
local rows = {}
for r = 0, 8 do
	local y = 122 + r * 19
	rows[r] = {
		num = label({ Size = UDim2.fromOffset(40, 19), Position = UDim2.fromOffset(326, y), FontFace = TITLE_FONT, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, Text = ROMAN[r] }),
		name = label({ Size = UDim2.fromOffset(150, 19), Position = UDim2.fromOffset(366, y), FontFace = BODY_FONT, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Text = Realm.REALM[r] }),
		stage = label({ Size = UDim2.fromOffset(140, 19), Position = UDim2.fromOffset(516, y), FontFace = BODY_FONT, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, RichText = true }),
	}
end

-- the counters toward the next Wall
local function counter(y)
	local text = label({ Size = UDim2.fromOffset(330, 16), Position = UDim2.fromOffset(326, y), FontFace = BODY_FONT, TextSize = 14, TextColor3 = Cloth.BONE, TextXAlignment = Enum.TextXAlignment.Left })
	local bar = Cloth.bar(page, 330, THORN_RED, { Position = UDim2.fromOffset(326, y + 18) })
	return text, bar
end
local landedText, landedBar = counter(296)
local banksText, banksBar = counter(323)
local thirdText, thirdBar = counter(350) -- (the sword's rows have three keys)
-- (magic IV has four: the third and fourth share a line, half width each)
local fourthText, fourthBar = counter(350)
local function halves(four: boolean)
	local w = if four then 160 else 330
	thirdText.Size, thirdBar.back.Size = UDim2.fromOffset(w, 16), UDim2.fromOffset(w, 10)
	fourthText.Size, fourthBar.back.Size = UDim2.fromOffset(160, 16), UDim2.fromOffset(160, 10)
	fourthText.Position, fourthBar.back.Position = UDim2.fromOffset(496, 350), UDim2.fromOffset(496, 368)
	fourthText.Visible = four
end
halves(false)
local status = label({ Size = UDim2.new(1, -48, 0, 20), Position = UDim2.fromOffset(24, 410), FontFace = BODY_FONT, TextSize = 14, TextColor3 = Cloth.BONE })
local hint = label({ Size = UDim2.new(1, -48, 0, 20), Position = UDim2.fromOffset(24, 432), FontFace = ITALIC, TextSize = 14, TextColor3 = GOLD })
local pageBack = Cloth.button(page, "Back", { Name = "Back", Size = UDim2.fromOffset(160, 36), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10) })
-- the Form Ledger's tab (pc_p3_spec 5.6): the sword from Eye III
local ledgerPage, ledgerRefresh = SwordPath.ledgerPage(page)
local ledgerButton = Cloth.button(page, "Form Ledger", { Name = "Ledger", Size = UDim2.fromOffset(130, 32), Position = UDim2.new(1, -146, 0, 14), ZIndex = 7 })
ledgerButton.Activated:Connect(function()
	Ui.play("click", 0.3)
	ledgerPage.Visible = not ledgerPage.Visible
	ledgerButton.Text = if ledgerPage.Visible then "Ember Core" else "Form Ledger"
	if ledgerPage.Visible then
		ledgerRefresh()
	end
end)
-- the Grimoire's tab (p5_spec 3.2): magic only, in the Ledger's place
local grimoirePage, grimoireRefresh = Weave.grimoirePage(page)
local grimoireButton = Cloth.button(page, "Grimoire", { Name = "Grimoire", Size = UDim2.fromOffset(130, 32), Position = UDim2.new(1, -146, 0, 14), ZIndex = 7, Visible = false })
local reading = false -- (the book is open: L, below; grimoirePage stays hidden as the data's owner)
-- (critic r5 4) the grimoire's way in has no black panel and no boxed buttons: on the lantern path the Ember Core page is
-- bare Fondamento on the dimmed, blurred world, and Grimoire and Back are bare words (the sword path keeps its panel)
-- (critic r6 4) the world dimmed to 0.2 and blurred to 20 behind it: no sign or banner reads through the Core
local coreDim = Ui.make("Frame", { Name = "CoreDim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BackgroundTransparency = 0.2, BorderSizePixel = 0, Visible = false, ZIndex = 0, Parent = gui })
local coreBlur: BlurEffect? = nil
-- (critic r6 4) an ink wash under the Core's words, its edges burnt away into the dim, a faint leaf in it
local coreWash = Ui.make("ImageLabel", { Name = "CoreWash", BackgroundTransparency = 1, Image = "rbxassetid://109937142716352", ImageColor3 = Color3.fromRGB(34, 24, 16),
	ImageTransparency = 0.05, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 220, 1, 180), ZIndex = 0, Visible = false, Parent = page })
Ui.make("ImageLabel", { Name = "Leaf", BackgroundTransparency = 1, Image = "rbxassetid://76583995047883", ImageRectOffset = Vector2.new(286, 2), ImageRectSize = Vector2.new(196, 252),
	ScaleType = Enum.ScaleType.Stretch, ImageColor3 = Color3.fromRGB(120, 86, 52), ImageTransparency = 0.88, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.7, 0.72), ZIndex = 0, Parent = coreWash })
local coreHidden = false
local function bareCore()
	local magic = player:GetAttribute("Path") == "magic"
	local on = magic and page.Visible
	page.BackgroundTransparency = if magic then 1 else 0
	local stroke = page:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Enabled = not magic
	end
	title.TextSize = if magic then 44 else 32
	for _, b in { grimoireButton, pageBack } do
		local plate = b:FindFirstChildOfClass("ImageLabel")
		if plate then
			plate.Visible = not magic
		end
		local l = b:FindFirstChildOfClass("TextLabel")
		if l then
			if magic then
				l.FontFace, l.TextSize = TITLE_FONT, 26
			else
				l.Font, l.TextSize = Ui.SERIF_BOLD, 15
			end
		end
	end
	coreDim.Visible = on
	coreWash.Visible = on
	if on ~= coreHidden then -- (the key bar, the standard and the world's signs step aside while it is up)
		coreHidden = on
		require(modules.BookView).hideChrome(on, "core")
	end
	if on and not coreBlur then
		local bl = Instance.new("BlurEffect")
		bl.Name, bl.Size = "CoreBlur", 20
		bl.Parent = workspace.CurrentCamera
		coreBlur = bl
	elseif not on and coreBlur then
		coreBlur:Destroy()
		coreBlur = nil
	end
end
page:GetPropertyChangedSignal("Visible"):Connect(bareCore)
player:GetAttributeChangedSignal("Path"):Connect(bareCore)
bareCore()
-- (grimoire_hybrid_spec 12) the Grimoire is the codex: the book drawn flat over the dimmed world (DemoClient.Codex)
local Codex = require(modules.Codex)
Codex.refresh = grimoireRefresh
grimoireButton.Activated:Connect(function()
	if reading then
		return
	end
	Ui.play("click", 0.3)
	page.Visible = false
	Codex.open()
end)

----- Reading the grimoire (L): the book in 3D (BookView: the spells inked on its own leaves round it, bookmarks Z X C V,
----- and the held page for the spell, Study, the Codex and the server's word). No 2D panel: one hint line
local Grimoire = require(modules.Grimoire)
local Hud = require(modules.Hud)
local BookView = require(modules.BookView)
table.insert(BookView.chrome, openButton) -- (critic F5: the black-and-gold "Menu M" steps aside while you read)
local READ_KEY = require(Demo:WaitForChild("Grimoire")).READ_KEY
assert(READ_KEY ~= Enum.KeyCode.M and not require(modules.Controller).FIGHT_INPUT[READ_KEY], "[Menu] READ_KEY is M or a fight input")
local function hintText() -- (the reading hint is BookView's own now)
	if UserInputService.KeyboardEnabled then
		openButton.Text = "Menu  " .. Keybinds.label("Menu")
	end
end
hintText()
Keybinds.changed.Event:Connect(hintText)
local function closeBook()
	if not reading then
		return
	end
	reading = false
	BookView.close() -- (the camera is the player's again in this same call)
	grimoirePage.Visible = false
	grimoireButton.Text = "Grimoire" -- (the tab reopens on the Core, so its button must say Grimoire)
	Weave.reading = false
	State.pop("Book")
	Grimoire.read(false)
	assert(grimoirePage.Parent == page, "[Menu] the grimoire page stays in the Ember Core")
end
local function openBook()
	if reading or player:GetAttribute("Path") ~= "magic" then
		return
	elseif not Grimoire.equipped() then
		Hud.note("Take the grimoire out first (J).")
		return
	end
	local body = player.Character
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	if State.screenOpen() or player:GetAttribute("InTrial") or player:GetAttribute("InHall") or not hum or hum.Health <= 0 or body:GetAttribute("Downed") then
		return
	end
	if not BookView.open() then -- (the camera is not yours now: a dev panel or a scene holds it)
		return
	end
	reading = true
	Weave.reading = true -- (the page itself stays hidden: its data goes to the book's pages)
	State.push("Book") -- (a screen: you stand still, no blows, casts or rolls, a free cursor)
	Grimoire.read(true)
	task.spawn(grimoireRefresh)
end
BookView.requestClose = closeBook -- (the book shuts itself when its shot is lost)
-- it shuts on a blow, a fall, a death, a new body, the book put away, a Wall or the hall
local function hookReader(character: Model)
	closeBook()
	character:GetAttributeChangedSignal("BlowAt"):Connect(closeBook)
	character:GetAttributeChangedSignal("Downed"):Connect(closeBook)
	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if hum then
		local hp = hum.Health
		hum.HealthChanged:Connect(function(h)
			if h < hp - 0.5 then
				closeBook()
			end
			hp = h
		end)
		hum.Died:Connect(closeBook)
	end
end
player.CharacterAdded:Connect(hookReader)
if player.Character then
	task.spawn(hookReader, player.Character)
end
for _, a in { "Grimoire", "Path", "InTrial", "InHall" } do
	player:GetAttributeChangedSignal(a):Connect(closeBook)
end

local function clock(s: number): string
	return string.format("%d:%02d", s // 60, s % 60)
end
-- the page from the mirrors (and the rest's clock, once a second while it is open)
local wall = { scars = 0, next = 0 } -- (the next Wall's Scars and rest: asked for as the page opens, nobody else is told)
local function refresh()
	local star = player:GetAttribute("Star") or 0
	local stage = player:GetAttribute("Stage") or 0
	local eyes, early = Realm.eyes()
	EmberCoreFx.setEyes(coreModel, eyes, early, player:GetAttribute("Path"))
	title.Text = if #eyes > 0 then `Eye {ROMAN[#eyes]}: {Realm.name(star)}` else "No eye open yet"
	ladder.Text = LADDER[player:GetAttribute("Path") or ""] or (if player:GetAttribute("WallNext") == "choice" then "T H E   P A T H   C H O I C E" else "T H E   T H O R N   P A T H")
	eyesLine.Text = `{#eyes} of 8 eyes open`
	stainLine.Visible = State.stained
	for r, row in rows do
		local done, here = r < star, r == star
		local color = if here then GOLD elseif done then BARK else Cloth.ASH
		row.num.TextColor3, row.name.TextColor3 = color, color
		row.name.Text = Realm.name(r)
		row.num.TextTransparency = if r > star then 0.45 else 0
		row.name.TextTransparency = row.num.TextTransparency
		if here then
			local bits = {}
			for s = 0, 2 do
				local word = Realm.STAGE[s]
				table.insert(bits, if s == stage then `<font color="#FFC846">{word}</font>` elseif s < stage then `<font color="#8C867C">{word}</font>` else `<font transparency="0.5">{word}</font>`)
			end
			row.stage.Text = table.concat(bits, "  ·  ")
			row.stage.TextColor3 = BARK
		else
			row.stage.Text = if done then "broken" else ""
			row.stage.TextColor3 = Cloth.ASH
		end
	end
	ledgerButton.Visible = SwordPath.realm() >= 3
	if not ledgerButton.Visible then
		ledgerPage.Visible = false
	end
	grimoireButton.Visible = player:GetAttribute("Path") == "magic"
	if not grimoireButton.Visible then
		grimoirePage.Visible = false
	end
	-- the goal row's counters (Count_ and Goal_), one per slot
	local keys = Realm.keys()
	local counting = #keys > 0
	halves(#keys > 3)
	for i, slot in { { landedText, landedBar }, { banksText, banksBar }, { thirdText, thirdBar }, { fourthText, fourthBar } } do
		local k = keys[i]
		slot[2].back.Visible = k ~= nil
		if k then
			local n, goal = player:GetAttribute("Count_" .. k) or 0, player:GetAttribute("Goal_" .. k)
			slot[1].Text = `{Realm.counter(k)}  {n} / {goal}`
			slot[2].set(n / goal, 1)
		else
			slot[1].Text = ""
		end
	end
	if not counting then
		landedText.Text = if player:GetAttribute("WallNext") == "choice" then "Your counters wait until you choose." else "Nothing counts toward a Wall yet." -- (the hint says how)
	end
	stainLine.Text = "Stained: die again and you begin from nothing." .. (if counting then " Break your next Wall to clear it." else "")
	local scars = wall.scars
	local rest = wall.next - workspace:GetServerTimeNow()
	local bits = { if scars > 0 and State.stained then `Scars on this Wall: {scars}. They sleep while you are Stained.` elseif scars > 0 then `Scars on this Wall: {scars}. Each one eases the next try.` else "No Scars on this Wall." }
	if rest > 0 then
		table.insert(bits, `It rests for {clock(math.ceil(rest))}.`)
	end
	status.Text = if counting then table.concat(bits, "  ") else ""
	local wallKey = player:GetAttribute("WallNext")
	local room = wallKey and Walls.ROOMS[wallKey]
	hint.Text = if wallKey == "choice" then "Choose your path. Meditate at a brazier."
		elseif not room then (if State.stained then "The next Wall is not open yet. The stain stays." elseif player:GetAttribute("Path") == "sword" then "The sword's first Wall is not open yet." elseif player:GetAttribute("Path") == "magic" then "The lantern's first Wall is not open yet." else "No Wall past II yet.")
		elseif rest > 0 then `Next Wall: {room.name}. Come back when it has rested.`
		elseif player:GetAttribute("WallOpen") then `Next Wall: {room.name}. It is open: meditate at a brazier.`
		else `Next Wall: {room.name}. Fill {if #keys > 2 then "every counter" else "both counters"} to open it.`
end

local scale = Ui.make("UIScale", { Parent = panel })
local function fit()
	scale.Scale = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 700, 0.7, 1.1)
	keysScale.Scale = scale.Scale
	-- (the page is wide: on a portrait phone the width decides)
	pageScale.Scale = math.min(scale.Scale, (workspace.CurrentCamera.ViewportSize.X - 32) / 680)
end
fit()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

local armed, busy = false, false
local function calm()
	armed = false
	words.Text = "Reset wipes your character, sword style and powers. You make a new one in the hall."
	reset.Text = "Reset character"
	back.Text = "Close"
end

local function close()
	Codex.close()
	panel.Visible = false
	page.Visible = false
	keys.Visible = false
	cards.Visible = false
	dropShelf()
	State.pop("Menu")
end
local function open()
	closeBook() -- (M while reading: the book shuts, the menu opens)
	if player:GetAttribute("InHall") or player:GetAttribute("InTrial") then
		return
	end
	calm()
	panel.Visible = true
	State.push("Menu")
end
local function toggle()
	if panel.Visible or page.Visible or keys.Visible or cards.Visible or Codex.isOpen() then
		close()
	else
		open()
	end
end

openButton.Activated:Connect(toggle)
-- the Ember Core page, and back to the menu
-- (a gamepad's selection follows: the button it was on is hidden)
coreButton.Activated:Connect(function()
	local pad = GuiService.SelectedObject ~= nil
	Ui.play("click", 0.3)
	refresh()
	panel.Visible = false
	page.Visible = true
	task.spawn(function()
		wall = State.request("WallRest") or wall
		refresh()
	end)
	if pad then
		GuiService.SelectedObject = pageBack
	end
end)
bloodButton.Activated:Connect(function()
	Ui.play("click", 0.3)
	close()
	Bloodline.open()
end)
local function toMenu()
	local pad = GuiService.SelectedObject ~= nil
	page.Visible = false
	ledgerPage.Visible = false
	ledgerButton.Text = "Form Ledger"
	grimoirePage.Visible = false
	grimoireButton.Text = "Grimoire"
	keys.Visible = false
	cards.Visible = false
	dropShelf()
	calm()
	panel.Visible = true
	if pad then
		GuiService.SelectedObject = coreButton
	end
end
pageBack.Activated:Connect(toMenu)
keysBack.Activated:Connect(toMenu)
cardsBack.Activated:Connect(toMenu)
cardsButton.Activated:Connect(function()
	Ui.play("click", 0.3)
	panel.Visible = false
	cards.Visible = true
	fillShelf()
end)
keysButton.Activated:Connect(function()
	Ui.play("click", 0.3)
	panel.Visible = false
	keys.Visible = true
end)
local shown = 0
RunService.RenderStepped:Connect(function()
	if not page.Visible then
		return
	end
	local k = os.clock()
	coreModel:PivotTo(CFrame.Angles(0, math.sin(k * 0.6) * 0.45, 0))
	rings[1].Rotation = k * 6 % 360
	rings[2].Rotation = -k * 9 % 360
	if k - shown > 1 then
		shown = k
		refresh()
	end
end)
back.Activated:Connect(function()
	if armed then
		calm() -- (Cancel: back to the menu)
	else
		close()
	end
end)
-- pressed once it asks, pressed again it resets
reset.Activated:Connect(function()
	if busy then
		return
	end
	Ui.play("click", 0.3)
	if not armed then
		armed = true
		words.Text = "Are you sure? Your character and loadout are gone for good." .. (if State.stained then " Your stained banner stays." else "")
		reset.Text = "Yes, reset"
		back.Text = "Cancel"
		return
	end
	busy = true
	reset.Text = "Resetting..."
	local ok = State.request("Reset")
	busy = false
	if ok == true then
		close()
	else
		calm()
		words.Text = if ok and ok ~= "" then ok else "Not now. Try again in a minute, standing and unhurt." -- (the server's reason)
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and Keybinds.is(input.KeyCode, "Menu") and not UserInputService:GetFocusedTextBox() then
		toggle()
	elseif reading and Keybinds.is(input.KeyCode, "Grimoire") and not UserInputService:GetFocusedTextBox() then
		closeBook() -- (critic r7 6: J puts the grimoire away mid-read: the hard cut, as a hit; the reader is gone this frame)
	elseif Keybinds.is(input.KeyCode, "Read") and not processed and not UserInputService:GetFocusedTextBox() then
		if reading then
			BookView.fold(closeBook) -- (the pages fold back into the block, then it shuts; any other close is at once)
		else
			openBook()
		end
	elseif input.KeyCode == Enum.KeyCode.ButtonB and page.Visible then
		toMenu() -- (B backs out: the page, then the menu)
	elseif input.KeyCode == Enum.KeyCode.ButtonB and panel.Visible then
		close()
	end
end)

-- not in the hall (it has its own screen), nor in a Wall (its Wake prompt is the way out)
local function check()
	local away = player:GetAttribute("InHall") == true or player:GetAttribute("InTrial") ~= nil
	openButton.Visible = not away
	if away then
		close()
	end
end
player:GetAttributeChangedSignal("InHall"):Connect(check)
player:GetAttributeChangedSignal("InTrial"):Connect(check)
check()

-- the codex's nav: Ember Core, Cards, Controls (the handlers of the menu's own buttons); Esc out of it shuts the menu
Codex.nav = {
	core = function()
		refresh()
		page.Visible = true
		task.spawn(function()
			wall = State.request("WallRest") or wall
			refresh()
		end)
	end,
	cards = function()
		cards.Visible = true
		fillShelf()
	end,
	controls = function()
		keys.Visible = true
	end,
}
Codex.onClose = function()
	if not (panel.Visible or page.Visible or keys.Visible or cards.Visible) then
		close()
	end
end

Menu.open, Menu.close = open, close
return Menu
