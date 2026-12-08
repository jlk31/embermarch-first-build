--!nonstrict
-- KeysPage: the Controls page's rows (DemoClient.Menu builds the page, this fills it). Every rebindable action with
-- its key on a plate: click the plate, press a key. A key another action holds swaps with it; Esc cancels; a fixed or
-- Roblox key is refused (Demo.Keybinds.ALLOW). Reset puts every key back. A change applies at once and is saved a
-- moment later (Request "Binds", checked and rate-limited on the server; a few presses in a row are one write).
-- Container: StarterPlayerScripts.DemoClient

local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local modules = script.Parent
local Kit = require(modules.Kit)
local Ui = Kit.Ui
local Cloth = require(modules.Cloth)
local State = require(modules.State)
local Keybinds = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("Keybinds"))

local KeysPage = {}

-- shown, never rebound
local FIXED = {
	{ "LMB", "Light cut. A foe turns the third in a row." },
	{ "RMB", "Hold to guard. Press it on the blow to parry." },
	{ "W A S D", "Move. W twice: run." },
	{ "A D  W", "Sword, Eye II: hold on your third cut to step-cut or check" },
	{ "E", "Use: call a foe at a pad, rest or meditate at the brazier" },
	{ "Esc", "Back out, close the book" },
	{ "1 - 6", "With the sign key held: pick a sign" },
}

function KeysPage.build(page: GuiObject)
	local list = Ui.make("ScrollingFrame", { Name = "Rows", Size = UDim2.new(1, -40, 0, 350), Position = UDim2.fromOffset(20, 52), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 5, ScrollBarImageColor3 = Cloth.BRASS, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = page })
	Ui.make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local status = Cloth.body(page, { Name = "KeysStatus", Size = UDim2.new(1, -48, 0, 28), Position = UDim2.fromOffset(24, 408), TextSize = 14, TextColor3 = Cloth.ASH, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true,
		Text = "Click a key, then press the new one. Click away or press Backspace to cancel." })
	-- (a focused box while a key is awaited: every game key handler steps aside for a focused text box)
	local capture = Ui.make("TextBox", { Name = "Capture", Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, TextTransparency = 1, Text = "", ClearTextOnFocus = true, Parent = page })

	local plates = {}
	local waiting: string? = nil
	local EMBER = Color3.fromRGB(255, 150, 70)
	local pulse = 0
	local function refresh()
		pulse += 1
		for a, b in plates do
			local on = waiting == a
			b.Text = if on then "\u{2026}" else Keybinds.label(a)
			local stroke = b:FindFirstChild("Waiting")
			if on and not stroke then
				stroke = Ui.make("UIStroke", { Name = "Waiting", Color = Cloth.BRASS, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b })
			elseif not on and stroke then
				stroke:Destroy()
			end
			local label = b:FindFirstChildOfClass("TextLabel") -- (Cloth.button's visible text)
			if on and label then -- (the ember pulse on the waiting plate's text, until a key comes or it is cancelled)
				local mine = pulse
				task.spawn(function()
					local t = 0
					while pulse == mine and waiting == a and b.Parent do
						t += task.wait()
						label.TextColor3 = Cloth.BONE:Lerp(EMBER, 0.5 + 0.5 * math.sin(t * 5))
					end
					label.TextColor3 = Cloth.BONE
				end)
			end
		end
	end
	local saveToken = 0
	local function save()
		saveToken += 1
		local token = saveToken
		task.delay(2.2, function() -- (the server takes one write per 2 s)
			if token ~= saveToken then
				return
			end
			local saved = State.request("Binds", Keybinds.overrides())
			if not saved then -- (one retry past the server's 2 s window, if no newer change took over)
				task.wait(2.5)
				if token ~= saveToken then
					return
				end
				saved = State.request("Binds", Keybinds.overrides())
			end
			if saved then
				State.settings.binds = if next(saved) then saved else nil
			else
				status.Text = "Your keys did not save. They hold until you leave."
			end
		end)
	end
	local words = {}
	for i, row in Keybinds.ORDER do
		local a = row[1]
		words[a] = row[2]
		local f = Ui.make("Frame", { Name = a, Size = UDim2.new(1, -8, 0, 26), BackgroundTransparency = 1, LayoutOrder = i, Parent = list })
		local b = Cloth.button(f, Keybinds.label(a), { Name = "Key", Size = UDim2.fromOffset(84, 24), Position = UDim2.fromOffset(0, 1) })
		Cloth.body(f, { Size = UDim2.new(1, -96, 0, 26), Position = UDim2.fromOffset(96, 0), TextSize = 14, Text = row[2] })
		plates[a] = b
		b.Activated:Connect(function()
			Ui.play("click", 0.3)
			waiting = a
			refresh()
			status.Text = `Press a key for: {row[2]}. Click away or press Backspace to cancel.`
			capture:CaptureFocus()
		end)
	end
	for i, row in FIXED do
		local f = Ui.make("Frame", { Size = UDim2.new(1, -8, 0, 22), BackgroundTransparency = 1, LayoutOrder = 100 + i, Parent = list })
		Cloth.body(f, { Size = UDim2.fromOffset(84, 22), TextSize = 14, TextColor3 = Cloth.BRASS_DIM, TextXAlignment = Enum.TextXAlignment.Center, Text = row[1] })
		Cloth.body(f, { Size = UDim2.new(1, -96, 0, 22), Position = UDim2.fromOffset(96, 0), TextSize = 14, TextColor3 = Cloth.ASH, Text = row[2] .. "  (fixed)" })
	end

	UserInputService.InputBegan:Connect(function(input)
		local a = waiting
		if not a or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		waiting = nil
		capture:ReleaseFocus()
		capture.Text = ""
		local name = input.KeyCode.Name
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace then
			status.Text = "Unchanged."
		elseif not Keybinds.ALLOW[name] then
			status.Text = `{Keybinds.labelOf(name)} can't be bound: it is fixed, or Roblox's.`
		elseif Keybinds.binds[a] ~= name then
			local before = table.clone(Keybinds.binds)
			Keybinds.apply(Keybinds.with(a, name))
			status.Text = `{words[a]}: {Keybinds.label(a)}.`
			for x, v in before do
				if v == name and x ~= a then
					status.Text ..= ` Swapped: {words[x]} is now {Keybinds.label(x)}.`
				end
			end
			save()
		end
		refresh()
	end)
	capture.FocusLost:Connect(function()
		task.defer(function()
			if waiting then -- (clicked away, or Esc ate the key)
				waiting = nil
				status.Text = "Unchanged."
				refresh()
			end
		end)
	end)

	local reset = Cloth.button(page, "Reset to defaults", { Name = "ResetKeys", Size = UDim2.fromOffset(140, 36), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 24, 1, -16) })
	reset.Activated:Connect(function()
		Ui.play("click", 0.3)
		waiting = nil
		Keybinds.apply({})
		status.Text = "Every key is back to its default."
		save()
	end)
	Keybinds.changed.Event:Connect(refresh)
	page:GetPropertyChangedSignal("Visible"):Connect(function()
		if not page.Visible then
			waiting = nil
			capture:ReleaseFocus()
		end
		refresh()
	end)
end

return KeysPage
