--!nonstrict
-- Codex (progression/build/grimoire_hybrid_spec.md 12): the grimoire in the M menu. The same book as the L view,
-- drawn flat over the world (blurred, dimmed to 0.38): Contents on the verso with the keys where page numbers go, the
-- picked spell or Study on the recto (DemoClient.PageInk, one layout for both), the nine ribbons and key tabs under it.
-- Bare-text nav: Ember Core, Grimoire, Cards, Controls. No panel, box, stroke or bright fill. Slots go through
-- Weave.setSlot (the server's SetWeave, as checked as ever), Study through Weave.studyNow.
-- Container: StarterPlayer.StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local Shared = require(Demo:WaitForChild("Weave"))
local Keybinds = require(Demo:WaitForChild("Keybinds"))

local modules = script.Parent
local Kit = require(modules.Kit)
local Ui = Kit.Ui
local Weave = require(modules.Weave)
local Realm = require(modules.Realm)
local PageInk = require(modules.PageInk)
local BookView = require(modules.BookView)

local Codex = {}
local player = Players.LocalPlayer
local P = PageInk.P
local rgb = Color3.fromRGB
local INK, BONE, ASH, BRASS, LAMP = rgb(8, 7, 10), rgb(216, 208, 192), rgb(140, 134, 124), rgb(168, 146, 96), rgb(60, 44, 30)
local TITLE, ITALIC = PageInk.TITLE, PageInk.ITALIC
local ROMAN = { [0] = "0", "I", "II", "III", "IV", "V", "VI", "VII", "VIII" }
local RIB_TEX = "rbxassetid://122562755144540"
local MID = Vector2.new(0.5, 0.5)

Codex.nav = {} :: { core: (() -> ())?, cards: (() -> ())?, controls: (() -> ())? }
Codex.refresh = nil :: (() -> ())? -- (Menu's: asks the server for the Grimoire view; the answer comes to onView)
Codex.lastSpell = nil :: string?
Codex.onClose = nil :: (() -> ())? -- (Menu's: nothing else open, the menu shuts too)

local gui = Ui.screen("Codex", 21)
gui.Enabled = false
local function image(parent: Instance, props): ImageLabel
	props.BackgroundTransparency = 1
	props.Parent = parent
	return Ui.make("ImageLabel", props)
end
local function text(parent: Instance, props): TextLabel
	props.BackgroundTransparency = 1
	props.Parent = parent
	return Ui.make("TextLabel", props)
end
Ui.make("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BackgroundTransparency = 0.5, BorderSizePixel = 0, Active = true, Parent = gui }) -- (critic r5 3: the blurred world shows, not a black void)
image(gui, { Name = "Lamp", Image = PageInk.WASH, ImageColor3 = LAMP, ImageTransparency = 0.2, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1700 / 1920, 1100 / 1080) })
local canvas = Ui.make("Frame", { Name = "Canvas", Size = UDim2.fromOffset(1920, 1080), AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Parent = gui })
local scale = Ui.make("UIScale", { Parent = canvas })

-- the nav: bare words, the active one bone with a brass underline
local nav = Ui.make("Frame", { Name = "Nav", Position = UDim2.fromOffset(0, 6), Size = UDim2.fromOffset(1920, 48), BackgroundTransparency = 1, Parent = canvas })
Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 18), SortOrder = Enum.SortOrder.LayoutOrder, Parent = nav })
local NAV = { { "Ember Core", "core" }, { "Grimoire", nil }, { "Cards", "cards" }, { "Controls", "controls" } }
for k, item in NAV do
	if k > 1 then
		text(nav, { LayoutOrder = k * 2 - 1, Size = UDim2.fromOffset(16, 48), FontFace = TITLE, TextSize = 34, TextColor3 = ASH, TextTransparency = 0.4, Text = "\u{00B7}" })
	end
	local b = Ui.make("TextButton", { Name = "Nav_" .. item[1], LayoutOrder = k * 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 48), BackgroundTransparency = 1,
		AutoButtonColor = false, FontFace = TITLE, TextSize = 34, TextColor3 = if item[2] then ASH else BONE, Text = item[1], Parent = nav })
	if not item[2] then
		Ui.make("Frame", { Name = "Under", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = BRASS, BorderSizePixel = 0, Parent = b })
	else
		b.MouseEnter:Connect(function()
			b.TextColor3, b.TextTransparency = BONE, 0.2
		end)
		b.MouseLeave:Connect(function()
			b.TextColor3, b.TextTransparency = ASH, 0
		end)
		b.Activated:Connect(function()
			local go = Codex.nav[item[2]]
			if go then
				go() -- (first: the menu stays up behind it)
			end
			Codex.close()
		end)
	end
end
local sub = text(canvas, { Name = "Sub", Position = UDim2.fromOffset(0, 58), Size = UDim2.fromOffset(1920, 32), FontFace = ITALIC, TextSize = 28, TextColor3 = P.GOLD_LEAF })

-- the book, flat (critic r2 8, as cinematic_codex.png): one oak cover with its gold filigree under both leaves, a drop
-- shadow, leaves of the glyph-scattered leaf map dimmed to 0.86 with a vellum wash that leaves the edges burnt, and a
-- dark gutter down the spine
-- (critic r5 3) 1460 x 793 on the canvas: 76% of a 16:9 screen's width (the design is 1400 x 760, scaled from its top centre)
local BOOK_K = 1460 / 1400
local book = Ui.make("Frame", { Name = "Book", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(960, 94), Size = UDim2.fromOffset(1400, 760), BackgroundTransparency = 1, Parent = canvas })
Ui.make("UIScale", { Scale = BOOK_K, Parent = book })
local FOOT_Y = math.floor(94 + 754 * BOOK_K) -- (the gutter's foot: the design's 866 - 112)
image(book, { Name = "Shadow", Image = PageInk.WASH, ImageColor3 = Color3.new(), ImageTransparency = 0.2, AnchorPoint = MID, Position = UDim2.new(0.5, 14, 0.5, 26), Size = UDim2.new(1, 120, 1, 120) })
-- (critic r3 8) the crop starts at the gold border (atlas 16..369 x 16..497): no flat brown slab round the book
image(book, { Name = "Cover", Image = PageInk.ATLAS, ImageRectOffset = Vector2.new(15, 15), ImageRectSize = Vector2.new(356, 484), ScaleType = Enum.ScaleType.Stretch, Size = UDim2.fromOffset(1400, 760) })
local function leaf(name: string, x: number, mirrored: boolean): (ImageLabel, Frame)
	local p = image(book, { Name = name, Image = PageInk.LEAF, ImageRectOffset = PageInk.LEAF_RECT[1], ImageRectSize = PageInk.LEAF_RECT[2], ScaleType = Enum.ScaleType.Stretch,
		ImageColor3 = Color3.fromRGB(219, 219, 219), Position = UDim2.fromOffset(x, 30), Size = UDim2.fromOffset(640, 700), ClipsDescendants = true })
	image(p, { Name = "Wash", Image = PageInk.WASH, ImageColor3 = P.PARCH_LIGHT, ImageTransparency = 0.3, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.95, 0.95) })
	-- (critic r3 8: the corner vine crops showed as lighter squares; gone)
	image(p, { Name = "Gutter", Image = PageInk.WASH, ImageColor3 = P.PARCH_EDGE, ImageTransparency = 0.45, AnchorPoint = Vector2.new(if mirrored then 0 else 1, 0),
		Position = UDim2.fromScale(if mirrored then 0 else 1, 0), Size = UDim2.fromOffset(80, 700) })
	local slot = Ui.make("Frame", { Name = "Slot", Size = UDim2.fromOffset(600, 730), Position = UDim2.fromOffset(20, 0), BackgroundTransparency = 1, Parent = p })
	Ui.make("UIScale", { Scale = 700 / 730, Parent = slot })
	return p, slot
end
local _, slotL = leaf("PageL", 40, false)
local _, slotR = leaf("PageR", 720, true)
image(book, { Name = "Spine", Image = PageInk.WASH, ImageColor3 = Color3.fromRGB(40, 24, 12), ImageTransparency = 0.3, AnchorPoint = MID, Position = UDim2.fromOffset(700, 380),
	Size = UDim2.fromOffset(110, 800), ZIndex = 2 })
local function soft(c: Color3): Color3 -- (critic r2 6: the silks at 0.8 of the dye's saturation)
	local h, sat, v = c:ToHSV()
	return Color3.fromHSV(h, sat * 0.8, v)
end
-- (r5) a laid silk is clamped like the 3D one: from 8 px under the leaves' top (y 142) down to the gutter foot (866)
local LAID_TOP = math.floor(94 + 38 * BOOK_K)
local laidL = {}
for k = 1, 2 do
	laidL[k] = image(canvas, { Name = "Laid" .. k, Image = RIB_TEX, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(10, 60), AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(960, LAID_TOP), Size = UDim2.fromOffset(10, FOOT_Y - LAID_TOP), Visible = false })
end
-- the rail: nine key tabs, each on its own silk from the gutter's foot
local tabs = {}
for i = 1, 9 do
	local x = 490 + (i - 1) * 106
	local b = Ui.make("ImageButton", { Name = "Tab" .. i, Image = PageInk.LEAF, ImageRectOffset = Vector2.new(286, 2), ImageRectSize = Vector2.new(196, 252), BackgroundTransparency = 1,
		AutoButtonColor = false, Position = UDim2.fromOffset(x, FOOT_Y + 36), Size = UDim2.fromOffset(92, 128), ZIndex = 3, Parent = canvas })
	local holder = Ui.make("Frame", { Name = "Holder", AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(134, 192), BackgroundTransparency = 1, Parent = b })
	Ui.make("UIScale", { Scale = 128 / 192, Parent = holder })
	local foot = Vector2.new(960 + (i - 5) * 2, FOOT_Y) -- (close at the foot: the silks overlap there)
	local top = Vector2.new(x + 46, FOOT_Y + 36)
	local d = top - foot
	local rib = image(canvas, { Name = "Ribbon" .. i, Image = RIB_TEX, ImageColor3 = soft(P.DYES[i]), ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(10, 60), AnchorPoint = MID,
		Position = UDim2.fromOffset((foot.X + top.X) / 2, (foot.Y + top.Y) / 2), Size = UDim2.fromOffset(10, d.Magnitude), Rotation = -math.deg(math.atan2(d.X, d.Y)), ZIndex = 2 })
	tabs[i] = { b = b, holder = holder, rib = rib }
end
local hint = text(canvas, { Name = "Hint", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(960, FOOT_Y + 166), Size = UDim2.fromOffset(1400, 30), FontFace = ITALIC, TextSize = 24,
	TextColor3 = P.BONE_INK, Text = "" })

----- state and drawing -----
local open = false
local view: any = Weave.lastView
local recto: string? = nil -- the spell on the recto; nil: Study
local busy = false
local handles: any = {}
local note = { text = "", refused = false, at = -math.huge }
local blur: BlurEffect? = nil

local function ctx()
	return { view = view, tier = math.clamp(if player.Character then require(modules.WeaveFx).tierFor(player.Character) else 1, 1, 4), s8 = (Shared.realm(player) or 0) >= 8,
		slots = Shared.slotsOf(player), order = BookView.ORDER, picked = recto }
end
local function hintText(): string
	return `Click a line to open it \u{00B7} a slot key or a ribbon marks it \u{00B7} Tab: {if recto then "Study" else "the spell"} \u{00B7} {Keybinds.label("Menu")} closes`
end
local draw: () -> ()
local function setRecto(id: string?)
	recto = id
	if Weave.setPicked then
		Weave.setPicked(id or Codex.lastSpell) -- (Study studies the spell you came from)
	end
	draw()
end
draw = function()
	if not open then
		return
	end
	local c = ctx()
	for _, s in { slotL, slotR } do
		for _, k in s:GetChildren() do
			if k:IsA("GuiObject") then
				k:Destroy()
			end
		end
	end
	local f = PageInk.contents(c, function(id)
		Kit.sound("paper", nil, 0.3, 1.05)
		setRecto(id)
	end)
	f.Parent = slotL
	local h
	if recto then
		local rc = table.clone(c)
		rc.sigil = true
		f, h = PageInk.spellRecto(recto, rc, (table.find(BookView.ORDER, recto) or 0) + 1)
	else
		local sc = table.clone(c)
		sc.picked = Codex.lastSpell
		f, h = PageInk.study(sc, { word = function(kind, k, dir)
			if Weave.study then
				PageInk.cycle(Weave.study, kind, k, dir)
				if Weave.redrawStudy then
					Weave.redrawStudy()
				end
			end
			Kit.sound("paper", nil, 0.2, 1.1)
			draw()
		end, seal = BookView.studyHandlers.seal })
	end
	f.Parent = slotR
	handles = h or {}
	for i, tb in tabs do
		for _, k in tb.holder:GetChildren() do
			if k:IsA("GuiObject") then
				k:Destroy()
			end
		end
		PageInk.tab(i, c).Parent = tb.holder
		local held = c.slots[i]
		local capped = (held == nil or held == "") and PageInk.capped(i)
		tb.b.ImageColor3 = if capped then P.LOCK_TINT else Color3.new(1, 1, 1)
		tb.rib.ImageTransparency = if held and held ~= "" then 0 elseif capped then 0.7 else 0.35
	end
	local keys = if recto then PageInk.keysOf(c, recto) else {}
	for k, l in laidL do
		local i = keys[k]
		l.Visible = i ~= nil
		if i then
			l.ImageColor3 = soft(P.DYES[i])
			l.Position = UDim2.fromOffset(960 + (if #keys >= 2 then (k == 1 and -6 or 6) else 0), LAID_TOP)
		end
	end
	local star = player:GetAttribute("Star") or 0
	local eyes = Realm.eyes()
	sub.Text = if #eyes > 0 then `Eye {ROMAN[#eyes]} \u{00B7} {Realm.name(star)}` else Realm.name(star)
	hint.Text = hintText()
end

-- the seal stamps in, a gold ring bursts behind it (the L view's beat)
local function stamp(i: number)
	local s = handles.seals and handles.seals[i]
	if not s or GuiService.ReducedMotionEnabled then
		return
	end
	local sc = s:FindFirstChildOfClass("UIScale")
	if sc then
		sc.Scale = 1.4
		Kit.tween(sc, 0.12, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	local b = handles.burst
	if b then
		b.Position, b.ImageTransparency, b.Size = s.Position, 0.2, UDim2.fromOffset(58, 58)
		Kit.tween(b, 0.35, { ImageTransparency = 1, Size = UDim2.fromOffset(154, 154) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end
end
local function slot(i: number, empty: boolean)
	if busy or not open or not Weave.setSlot then
		return
	end
	local id = recto
	if not empty and not (id and PageInk.known(ctx(), id)) then
		Kit.sound("x_fizzle", nil, 0.3, 1)
		return
	end
	busy = true
	local ok = Weave.setSlot(i, if empty then nil else id)
	busy = false
	if not open then
		return
	end
	if ok then
		draw()
		if not empty then
			Kit.sound("bk_cut", nil, 0.6, 1)
			Kit.sound("paper", nil, 0.3, 0.8)
			task.delay(0.15, function() -- (the slots' mirror lands a beat after the reply)
				draw()
				stamp(i)
			end)
		else
			Kit.sound("paper", nil, 0.3, 0.7)
		end
	else
		Kit.sound("x_fizzle", nil, 0.4, 1)
		local tb = tabs[i]
		if tb then
			for k = 1, 6 do
				task.delay(k * 0.05, function()
					tb.b.Rotation = if k == 6 then 0 elseif k % 2 == 0 then 4 else -4
				end)
			end
		end
	end
end
for i, tb in tabs do
	tb.b.MouseButton1Click:Connect(function()
		task.spawn(slot, i, false)
	end)
	tb.b.MouseButton2Click:Connect(function()
		task.spawn(slot, i, true)
	end)
	tb.b.MouseEnter:Connect(function()
		Kit.sound("cloth", nil, 0.2, 1)
	end)
end

----- the server's word -----
local prevView = Weave.onView
Weave.onView = function(v)
	if prevView then
		prevView(v)
	end
	view = v
	draw()
end
local prevStatus = Weave.onStatus
Weave.onStatus = function(said: string, refused: boolean?)
	if prevStatus then
		prevStatus(said, refused)
	end
	note.text, note.refused, note.at = said, refused == true, os.clock()
end
player:GetAttributeChangedSignal("Weave"):Connect(draw)
Keybinds.changed.Event:Connect(draw)
game:GetService("RunService").RenderStepped:Connect(function()
	if not open or not handles.note then
		return
	end
	local v = os.clock() - note.at
	handles.note.Text = note.text
	handles.note.TextColor3 = if note.refused then P.WAX else P.INK_FADED
	handles.note.TextTransparency = if v < 0.25 then 1 - v / 0.25 elseif v < 4 then 0 elseif v < 4.5 then (v - 4) / 0.5 else 1
end)

----- open and close -----
local function fit()
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.min(vp.X / 1920, vp.Y / 1080)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
function Codex.open()
	if open then
		return
	end
	open = true
	view = view or Weave.lastView
	-- (the spell on slot 1, else the first you know, else Study)
	local s1 = Shared.slotsOf(player)[1]
	recto = if s1 and s1 ~= "" then s1 else nil
	for _, id in BookView.ORDER do
		if not recto and PageInk.known(ctx(), id) then
			recto = id
		end
	end
	Codex.lastSpell = recto
	setRecto(recto)
	Weave.codexOpen = true
	fit()
	gui.DisplayOrder = 21
	gui.Enabled = true
	BookView.hideChrome(true, "codex") -- (critic r2 8: the DEV badge, Menu M and the Weave bar step aside)
	blur = Instance.new("BlurEffect")
	blur.Name, blur.Size = "CodexBlur", 12
	blur.Parent = workspace.CurrentCamera
	Kit.sound("paper", nil, 0.4, 0.95)
	draw()
	if Codex.refresh then
		task.spawn(Codex.refresh)
	end
end
function Codex.close()
	if not open then
		return
	end
	open = false
	Weave.codexOpen = false
	gui.Enabled = false
	BookView.hideChrome(false, "codex")
	if blur then
		blur:Destroy()
		blur = nil
	end
	if Weave.setPicked then
		Weave.setPicked(nil)
	end
	if Codex.onClose then
		Codex.onClose()
	end
end
function Codex.isOpen(): boolean
	return open
end
-- (tests) what the codex shows
function Codex.state(): any
	return { open = open, recto = recto, hint = hint.Text, sub = sub.Text, blurred = blur ~= nil and blur.Parent ~= nil }
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not open or processed or UserInputService:GetFocusedTextBox() then
		return
	end
	local k = Keybinds.slotOf(input.KeyCode)
	if k then
		task.spawn(slot, k, false)
	elseif input.KeyCode == Enum.KeyCode.Tab then
		if recto then
			Codex.lastSpell = recto
			setRecto(nil)
		else
			setRecto(Codex.lastSpell)
		end
	end -- (critic r2 9: no Esc here; Roblox's own menu takes Esc, so M alone closes)
end)

return Codex
