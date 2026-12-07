--!nonstrict
-- CardPreview
-- Dev only (Studio): a grid of every technique card (thorn powers, Arts, and the Dawnlance spell sample in both
-- states, to hold against emb_notes/progression/visuals/technique_card_dawnlance.png). F7, or the player attribute
-- CardPreview = true, opens it; F7 or the X closes it. Click a Dawnlance card to step its Insight (Card.update).
-- Lives only on this client: nothing is sent to the server.

local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Thorn = require(game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("Thorn"))
local DemoConfig = require(game:GetService("ReplicatedStorage").Demo:WaitForChild("DemoConfig"))
local Card = require(script.Parent:WaitForChild("Card"))

local player = Players.LocalPlayer
local gui

local DAWNLANCE = {
	id = "dawnlance", path = "magic", name = "Dawnlance", kicker = "Magic \u{00B7} The Weave", attribute = "Ember + Sun",
	type = "Ray \u{00B7} Focus", effect = "A thin white-gold beam with a burning core. Hold to aim. On hit it <b><i>Sears</i></b>: light through fire, for more damage.",
	counter = "It turns a little as it fires. Break line of sight.", tier = 3, insight = 100, state = "grasped", motif = "beam",
}

local function defs()
	local out = { DAWNLANCE, table.clone(DAWNLANCE) }
	out[2].id, out[2].insight, out[2].state = "dawnlance_u", 42, "unsteady"
	local star = player.Character and player.Character:GetAttribute("Star") or player:GetAttribute("Star") or 0
	for _, bank in { "offense", "support", "agility" } do
		for _, id in Thorn.ORDER[bank] do
			table.insert(out, Card.fromThorn(id, { star = star }))
		end
	end
	for _, id in DemoConfig.ART_ORDER or {} do
		table.insert(out, Card.fromArt(id))
	end
	return out
end

local function close()
	if gui then
		gui:Destroy()
		gui = nil
	end
end

local function open()
	close()
	local vp = workspace.CurrentCamera.ViewportSize
	local phone = vp.X < 900
	-- (phone: one a row; two a row puts the body text near 6 px)
	local s = if phone then math.clamp((vp.X - 32) / Card.SIZE.X, 0.75, 1.2) else 0.8
	gui = Instance.new("ScreenGui")
	gui.Name = "CardPreview"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 900
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(14, 11, 12)
	back.Parent = gui
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.fromRGB(30, 22, 22), Color3.fromRGB(10, 8, 10))
	g.Rotation = 90
	g.Parent = back
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 56)
	title.Position = UDim2.fromOffset(0, 8)
	title.FontFace = Font.fromEnum(Enum.Font.Fondamento)
	title.TextSize = 44
	title.TextColor3 = Color3.fromRGB(216, 208, 192)
	title.Text = "Technique Cards"
	title.ZIndex = 2
	title.Parent = back
	local x = Instance.new("TextButton")
	x.Size = UDim2.fromOffset(48, 48)
	x.Position = UDim2.new(1, -60, 0, 12)
	x.BackgroundColor3 = Color3.fromRGB(40, 30, 28)
	x.TextColor3 = Color3.fromRGB(216, 208, 192)
	x.FontFace = Font.fromEnum(Enum.Font.Merriweather)
	x.TextSize = 22
	x.Text = "X"
	x.ZIndex = 3
	x.Parent = back
	Instance.new("UICorner").Parent = x
	x.Activated:Connect(close)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(0, 72)
	scroll.Size = UDim2.new(1, 0, 1, -72)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ZIndex = 2
	scroll.Parent = back
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 40)
	pad.Parent = scroll
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(Card.SIZE.X * s, Card.SIZE.Y * s)
	grid.CellPadding = UDim2.fromOffset(16, 18)
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll
	gui.Parent = player:WaitForChild("PlayerGui")
	local mine = gui
	for i, def in defs() do
		if gui ~= mine then
			return
		end
		local frame
		frame = Card.new(def, {
			scale = s,
			onActivate = function(d)
				if type(d.insight) == "number" then
					local nextInsight = math.min((d.insight + 29) % 129, 100)
					if (nextInsight >= 100) ~= (d.state == "grasped") then
						Card.update(frame, { insight = nextInsight, state = if nextInsight >= 100 then "grasped" else "unsteady" })
					else
						Card.update(frame, { insight = nextInsight })
					end
				end
			end,
		})
		frame.LayoutOrder = i
		frame.Parent = scroll
		Card.reveal(frame, 0.05)
		task.wait() -- (one card a frame: forty cards at once is a hitch)
	end
end

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.F7 and not UserInputService:GetFocusedTextBox() then
		if gui then
			close()
		else
			open()
		end
	end
end)
player:GetAttributeChangedSignal("CardPreview"):Connect(function()
	if player:GetAttribute("CardPreview") then
		open()
	else
		close()
	end
end)
if player:GetAttribute("CardPreview") then
	open()
end
