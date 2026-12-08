--!nonstrict
-- Rood (the hotbar): one flat row at the foot of the screen.
--   [bank, Tab] [1 2 3 4 5 Z X C V] | [6 7] | [R flasks] [blood]   (default keys: each label follows Demo.Keybinds)
-- the nine slots are the bank in hand, THORN or BLOOM (Tab turns it); 1 your Art, 2 your ancestor Echo; R a flask.
-- A slot recovering darkens from the top with its seconds on it; not enough blood tints it dull red.
-- Thornwork fills Hud.thorn and reads Rood.bank.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DemoConfig = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("DemoConfig"))
local Thorn = require(ReplicatedStorage.Demo:WaitForChild("Thorn"))
local Rolls = require(ReplicatedStorage.Demo:WaitForChild("Rolls"))
local Keybinds = require(ReplicatedStorage.Demo:WaitForChild("Keybinds"))
local WeaveShared = require(ReplicatedStorage.Demo:WaitForChild("Weave"))
local Kit = require(script.Parent.Kit)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)

local Ui = Kit.Ui
local C = Kit.C
local player = Players.LocalPlayer
local gui = Hud.gui

local Rood = {}
Rood.bank = "offense"
Rood.changed = Instance.new("BindableEvent")

local GLASS = {
	barbedcoil = "118551724149468", bloodtether = "94868023194186", bloom = "116536227927075", bramblesnare = "104177368255555",
	briarvolley = "95957700706258", empty_offense = "138872327151972", empty_support = "95825501615687", greenmantle = "119889830414710",
	heraldicward = "130050316033740", lifegraft = "111367968049628", mend = "108272306672492", rootquake = "136085383851172",
	rootward = "108428599962382", rosemine = "132270869569367", rosewindcut = "137536090014492", spearroot = "80147995819629",
	stranglerbind = "115035930531431", thornguard = "96866356754131", thornlash = "75072818841586", thornnova = "139916457638831",
	thornstorm = "118148450898714",
}
for k, v in GLASS do
	GLASS[k] = "rbxassetid://" .. v
end

local BRASS = Color3.fromRGB(168, 146, 96)
local GLASS_MUTE = Color3.fromRGB(196, 186, 176)
local STARVED = Color3.fromRGB(130, 84, 84)
local BANK_TINT = { offense = Color3.fromRGB(200, 120, 120), support = Color3.fromRGB(120, 160, 110), weave = Color3.fromRGB(214, 196, 140) }
-- (set by DemoClient.Weave: slot k of the Weave bar -> name, icon, seconds left, Ember, cost; nil: empty. Rood can't require it)
Rood.weaveSlot = nil :: ((number) -> (string?, string?, number, number, number))?
-- (set by DemoClient.SwordMoves: slot k -> "Cinder Court" / "Falling Star" and its seconds left, nil if not there)
Rood.swordArt = nil :: ((number) -> (string?, number))?

-- (a property is written only when it changes: most frames nothing on the bar does)
local function put(o: Instance, prop: string, v: any)
	if (o :: any)[prop] ~= v then
		(o :: any)[prop] = v
	end
end

local bar = Ui.make("Frame", { Name = "Rood", Size = UDim2.fromOffset(0, 58), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), BackgroundTransparency = 1, Parent = gui })
Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Top, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = bar })
do
	local scale = Ui.make("UIScale", { Parent = bar })
	-- (keybinds final pass: nine slots made the bar wider than a narrow window, and its ends went off the screen,
	-- "THORN" read "HORN" at 545 px: the bar now also shrinks to the window's width)
	local function refit()
		local vp = workspace.CurrentCamera.ViewportSize
		local wide = if scale.Scale > 0 then bar.AbsoluteSize.X / scale.Scale else 0
		local s = math.clamp(vp.Y / 820, 0.85, 1.2)
		scale.Scale = if wide > 0 then math.min(s, (vp.X - 16) / wide) else s
	end
	refit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
	bar:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local wide = bar.AbsoluteSize.X / math.max(scale.Scale, 0.01)
		if bar.AbsoluteSize.X > workspace.CurrentCamera.ViewportSize.X - 16 or (scale.Scale < 0.85 and wide * 0.85 < workspace.CurrentCamera.ViewportSize.X - 16) then
			refit()
		end
	end)
end
local order = 0
local function place(f: GuiObject): GuiObject
	order += 1
	f.LayoutOrder = order
	f.Parent = bar
	return f
end
local function keyLabel(parent: Instance, key: string, color: Color3?): TextLabel
	return Ui.text({ Size = UDim2.new(1, 0, 0, 12), Position = UDim2.fromOffset(0, 46), Font = Ui.SERIF_BOLD, TextSize = 11, TextColor3 = color or C.ASH, Text = key, TextXAlignment = Enum.TextXAlignment.Center, Parent = parent })
end
local function divider()
	place(Ui.make("Frame", { Size = UDim2.fromOffset(1, 44), BackgroundColor3 = BRASS, BackgroundTransparency = 0.6, BorderSizePixel = 0 }))
end

-- one 44px slot with its key below; returns the parts the frame loop drives
local function slot(key: string): any
	local f = place(Ui.make("Frame", { Size = UDim2.fromOffset(44, 58), BackgroundTransparency = 1 }))
	local box = Ui.make("Frame", { Size = UDim2.fromOffset(44, 44), BackgroundColor3 = C.VOID, BackgroundTransparency = 0.25, ClipsDescendants = true, Parent = f }, { Ui.corner(4) })
	local stroke = Ui.stroke(BRASS, 1, 0.4)
	stroke.Parent = box
	local icon = Ui.make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, ImageColor3 = GLASS_MUTE, Parent = box })
	local darkClip = Ui.make("Frame", { Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 2, Parent = box })
	local timer = Ui.text({ Size = UDim2.fromScale(1, 1), Font = Ui.TITLE, TextSize = 20, TextColor3 = C.BONE, TextStrokeTransparency = 0.3, Text = "", TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 3, Parent = box })
	return { key = keyLabel(f, key), frame = f, stroke = stroke, icon = icon, darkClip = darkClip, timer = timer, most = 0, ready = true, starved = false }
end

-- the slot's hairline lights up for a moment, then settles
local function flash(ui, color: Color3)
	ui.stroke.Color, ui.stroke.Transparency = color, 0
	Kit.tween(ui.stroke, 0.15, { Color = BRASS, Transparency = 0.4 })
end

-- the darkening from the top while it recovers, its seconds on it
local function cool(ui, left: number)
	local cooling = left > 0
	if cooling and (left > ui.most or ui.ready) then
		ui.most = left
	end
	ui.ready = not cooling
	put(ui.darkClip, "Size", UDim2.fromScale(1, if cooling then math.clamp(left / math.max(ui.most, 0.01), 0, 1) else 0))
	put(ui.timer, "Text", if left >= 1 then tostring(math.ceil(left)) else "")
end

----- the bank (Tab) -----
local bankTag = place(Ui.make("Frame", { Size = UDim2.fromOffset(52, 58), BackgroundTransparency = 1 }))
local bankName = Ui.text({ Size = UDim2.fromOffset(52, 44), Font = Ui.TITLE, TextSize = 15, TextScaled = true, TextColor3 = BANK_TINT.offense, TextStrokeColor3 = C.VOID, TextStrokeTransparency = 0.2, Text = Thorn.BANK_NAME.offense or "THORN", TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, Parent = bankTag })
Ui.make("UITextSizeConstraint", { MaxTextSize = 15, MinTextSize = 8, Parent = bankName }) -- (the whole word always: never clipped)
local bankKey = keyLabel(bankTag, "Tab")

----- the nine of the bank -----
local slots = {}
for k, key in Thorn.KEYS do
	slots[k] = slot(key)
	-- (a spell's name on its Weave slot: every spell shares one placeholder icon till spell glass is drawn)
	slots[k].name = Ui.text({ Size = UDim2.new(1, -4, 1, 0), Position = UDim2.fromOffset(2, 0), Font = Ui.SERIF_BOLD, TextSize = 10, TextScaled = true, TextWrapped = true, TextColor3 = C.BONE, TextStrokeTransparency = 0.3, Text = "", Visible = false, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 3, Parent = slots[k].icon })
	Ui.make("UITextSizeConstraint", { MaxTextSize = 10, MinTextSize = 6, Parent = slots[k].name })
end
divider()

----- your Art and your ancestor Echo: 1 2 -----
local arts = {}
for i = 1, 2 do
	local ui = slot(tostring(i))
	ui.name = Ui.text({ Size = UDim2.new(1, -4, 1, 0), Position = UDim2.fromOffset(2, 0), Font = Ui.SERIF_BOLD, TextSize = 10, TextScaled = true, TextColor3 = C.BONE, TextStrokeTransparency = 0.3, Text = "", TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 3, Parent = ui.icon })
	-- (scaled down to fit a long name whole in the slot, never past the old size: a wrap split 'Forgebrand')
	Ui.make("UITextSizeConstraint", { MaxTextSize = 10, MinTextSize = 6, Parent = ui.name })
	arts[i] = ui
end
divider()

----- the flasks (R) and the blood you carry -----
local flask = slot("R")
-- every key under the bar names its bind
local function relabel()
	bankKey.Text = Keybinds.label("Bank")
	for k, ui in slots do
		ui.key.Text = Keybinds.label("Slot" .. k)
	end
	arts[1].key.Text, arts[2].key.Text = Keybinds.label("Art"), Keybinds.label("Echo")
	flask.key.Text = Keybinds.label("Flask")
end
relabel()
Keybinds.changed.Event:Connect(relabel)
local ember = place(Ui.make("Frame", { Size = UDim2.fromOffset(40, 58), BackgroundTransparency = 1 }))
local emberText = Ui.text({ Size = UDim2.fromOffset(40, 44), Font = Ui.TITLE, TextSize = 20, TextColor3 = C.EMBER, TextStrokeTransparency = 0.4, Text = "", TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, Parent = ember })
keyLabel(ember, "blood")

----- the banks -----
-- the hook Thornwork fills: the power in a slot of a bank, its seconds to recover, the blood you have and its cost
Hud.thorn = Hud.thorn or function(bank: string, k: number): (string?, number, number, number)
	local id = player:GetAttribute(Thorn.slotAttr(bank, k))
	local def = id and Thorn.ABILITIES[id]
	return id, 0, player:GetAttribute("Ember") or 0, if def then def.blood else 0
end

function Rood.setBank(bank: string)
	if bank == Rood.bank or not Thorn.BANK_NAME[bank] then
		return
	end
	Rood.bank = bank
	bankName.Text = Thorn.BANK_NAME[bank]
	bankName.TextColor3 = BANK_TINT[bank]
	Kit.sound("cloth", nil, 0.3, 1.5)
	Rood.changed:Fire(bank)
end

-- a race has one power, in one bank: when the slots change and the bank up is empty, the bar turns to the one that isn't.
-- The Weave (magic only) reads its own mirror: the spell ids, "-" an empty slot
local function filled(bank: string): boolean
	if bank == "weave" then
		local kit = player:GetAttribute("InTrial") and player:GetAttribute("WallKit") -- (a magic Wall's kit: p5_spec 3.1)
		return typeof(kit) == "string" or player:GetAttribute("Path") == "magic" and string.find(player:GetAttribute("Weave") or "", "[%w_]") ~= nil
	end
	if not Thorn.banksOpen(player) then
		return false -- (owner 12-08: the magic path has the Weave alone)
	end
	for k in Thorn.KEYS do
		if player:GetAttribute(Thorn.slotAttr(bank, k)) then
			return true
		end
	end
	return false
end

-- Tab: the next filled bank (offense, support, weave), the one in hand if none other is
function Rood.toggleBank()
	local ring = { "offense", "support", "weave" }
	local at = table.find(ring, Rood.bank) or 1
	for i = 1, #ring - 1 do
		local bank = ring[(at + i - 1) % #ring + 1]
		if filled(bank) then
			Rood.setBank(bank)
			return
		end
	end
	-- (nothing filled: the old flip, so the bar still answers Tab)
	if Rood.bank ~= "weave" and Thorn.banksOpen(player) then
		Rood.setBank(if Rood.bank == "offense" then "support" else "offense")
	end
end

local function turnToPower()
	bankKey.Visible = Thorn.banksOpen(player) -- (owner 12-08: no Tab hint where Tab turns nothing)
	if not Thorn.banksOpen(player) then
		Rood.setBank("weave") -- (owner 12-08: a magician's bar is the Weave, with nothing to turn to)
		return
	end
	if Rood.bank == "weave" then
		if not filled("weave") then
			Rood.setBank(if filled("support") and not filled("offense") then "support" else "offense")
		end
		return -- (a Weave with a spell in it stays put whatever the thorn slots do)
	end
	local other = if Rood.bank == "offense" then "support" else "offense"
	if not filled(Rood.bank) and filled(other) then
		Rood.setBank(other)
	end
end
-- a magic Wall's kit: the bar turns to the Weave on entry, and back to the bank you had on leave (p5_spec 3.1)
local beforeWall: string? = nil
local function wallKit()
	local kit = player:GetAttribute("InTrial") and player:GetAttribute("WallKit")
	if typeof(kit) == "string" then
		beforeWall = beforeWall or Rood.bank
		Rood.setBank("weave")
	elseif beforeWall then
		local back = beforeWall
		beforeWall = nil
		Rood.setBank(back)
		turnToPower()
	end
end
player.AttributeChanged:Connect(function(name: string)
	if name == "InTrial" or name == "WallKit" then
		wallKit()
	elseif string.sub(name, 1, 6) == "Thorn_" or name == "Weave" or name == "Path" or name == "Line" then
		turnToPower()
	end
end)
wallKit()
turnToPower()

-- a slot was used
function Rood.used(k: number)
	local ui = slots[k]
	if ui then
		flash(ui, C.BONE)
	end
end

-- (Hud.emberShort: a power asked for more blood than you have)
Hud.starved = function()
	for _, ui in slots do
		if ui.starved then
			flash(ui, Color3.fromRGB(220, 60, 50))
		end
	end
end

----- every frame -----
RunService.RenderStepped:Connect(function()
	if not gui.Enabled then
		return
	end
	for k, ui in slots do
		if Rood.bank == "weave" then
			-- the Weave's slot: its spell's icon from DemoClient.Weave, not Thorn.ABILITIES
			local name, image, left, have, cost
			if Rood.weaveSlot then
				name, image, left, have, cost = Rood.weaveSlot(k)
			end
			-- (keybinds final pass: an empty slot stays on the bar, dim, with its key, in every bank)
			put(ui.frame, "Visible", true)
			local locked = not player:GetAttribute("InTrial") and k > WeaveShared.slotCap(WeaveShared.realm(player)) -- (a slot the realm has not opened: greyed)
			put(ui.key, "TextTransparency", if locked then 0.6 else 0)
			put(ui.icon, "ImageTransparency", if name then 0 elseif locked then 0.88 else 0.65)
			if name then
				put(ui.icon, "Image", image or GLASS.empty_support)
				cool(ui, left)
				put(ui.name, "Text", name)
				put(ui.name, "Visible", ui.timer.Text == "")
				ui.starved = have < cost
				put(ui.icon, "ImageColor3", if ui.starved then STARVED else BANK_TINT.weave)
			else
				put(ui.icon, "Image", GLASS.empty_support)
				put(ui.icon, "ImageColor3", GLASS_MUTE)
				put(ui.name, "Visible", false)
				cool(ui, 0)
			end
			continue
		end
		put(ui.name, "Visible", false)
		put(ui.key, "TextTransparency", 0)
		local id, left, have, cost = Hud.thorn(Rood.bank, k)
		local def = id and Thorn.ABILITIES[id]
		put(ui.frame, "Visible", true)
		put(ui.icon, "ImageTransparency", if def then 0 else 0.65)
		if not def then
			put(ui.icon, "Image", GLASS["empty_" .. Rood.bank] or GLASS.empty_offense)
			put(ui.icon, "ImageColor3", GLASS_MUTE)
			-- (sword final pass: a swordsman's Cinder Court / Falling Star on the first two free slots, SwordMoves)
			local art, artLeft = nil, 0
			if Rood.swordArt and Rood.bank == "offense" then
				art, artLeft = Rood.swordArt(k)
			end
			if art then
				put(ui.icon, "ImageTransparency", 0)
				put(ui.icon, "ImageColor3", if art == "Falling Star" then C.GOLD else C.EMBER)
				put(ui.name, "Text", art)
				cool(ui, artLeft)
				put(ui.name, "Visible", ui.timer.Text == "")
			else
				cool(ui, 0)
			end
			continue
		end
		put(ui.icon, "Image", GLASS[def.glass] or GLASS["empty_" .. Rood.bank])
		cool(ui, left)
		ui.starved = have < cost
		put(ui.icon, "ImageColor3", if ui.starved then STARVED else GLASS_MUTE)
	end

	for i, ui in arts do
		local id, left = Hud.arts(i)
		local art = id and (if i == 2 then Rolls.BY.echo[id] else DemoConfig.ARTS[id])
		put(ui.frame, "Visible", art ~= nil)
		if art then
			put(ui.name, "Text", art.name)
			cool(ui, left)
			put(ui.name, "Visible", ui.timer.Text == "") -- (the seconds stand in for the name while it recovers)
		end
	end

	put(flask.timer, "Text", `x{player:GetAttribute("Flasks") or 0}`)
	put(emberText, "Text", tostring(math.floor(player:GetAttribute("Ember") or 0)))
end)

-- Tab turns the bank (only while the controls are yours)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then
		return
	end
	if Keybinds.is(input.KeyCode, "Bank") or input.KeyCode == Enum.KeyCode.ButtonL3 then
		if State.inControl and not State.screenOpen() then
			Rood.toggleBank()
		end
	end
end)

return Rood
