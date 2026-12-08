--!nonstrict
-- Folk (client)
-- Your squad, on your screen: who walks with you, how they fare, and the sign they last took;
--   hand-signs: hold N and a wheel of six opens (follow, hold, go there, attack, on me, stand
--     down). Let go on one and your free hand gives it; what you were looking at when you raised
--     the hand is where, or who, it means.
-- (The NPCs' fx handlers that lived here, Bark/Kick/Shove/..., are in DemoClient.Fx now.)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Anim = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("Anim"))
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Hud = require(script.Parent.Hud)
local CameraRig = require(script.Parent.CameraRig)

local Ui = Kit.Ui
local C = Kit.C

local Folk = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local gui = Ui.screen("DemoFolk", 6)
local top = Ui.screen("DemoFolkTalk", 28)

local function myRoot(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

----- Your squad -----
local ORDERS = {
	{ id = "attack", name = "Attack", hint = "Whoever you were looking at. No one? Then anyone near.", anim = "GestAttack" },
	{ id = "go", name = "Go there", hint = "To where you were looking, and hold it.", anim = "GestGo" },
	{ id = "hold", name = "Hold", hint = "Stay where you stand and keep it.", anim = "GestHold" },
	{ id = "stand", name = "Stand down", hint = "Blades away. Fight only if struck.", anim = "GestStand" },
	{ id = "guard", name = "On me", hint = "Close round you, backs to you.", anim = "GestGuard" },
	{ id = "follow", name = "Follow", hint = "Behind you, and into whatever you get into.", anim = "GestFollow" },
}
local ORDER_NAME = {}
for _, o in ORDERS do
	ORDER_NAME[o.id] = o.name
end

local squadFrame = Ui.make("Frame", { Size = UDim2.fromOffset(200, 150), Position = UDim2.new(0, 22, 0.42, 0), BackgroundTransparency = 1, Visible = false, Parent = gui })
local squadTitle = Ui.text({ Size = UDim2.new(1, 0, 0, 20), Font = Ui.SERIF_BOLD, TextSize = 15, TextColor3 = C.EMBER, TextStrokeTransparency = 0.5, Text = "", Parent = squadFrame })
local squadRows = {}
for i = 1, 3 do
	local row = Ui.make("Frame", { Size = UDim2.fromOffset(190, 30), Position = UDim2.fromOffset(0, 22 + (i - 1) * 34), BackgroundTransparency = 1, Visible = false, Parent = squadFrame })
	local name = Ui.text({ Size = UDim2.new(1, 0, 0, 18), Font = Ui.SERIF_BOLD, TextSize = 16, TextColor3 = C.BONE, TextStrokeTransparency = 0.5, Text = "", Parent = row })
	local back = Ui.make("Frame", { Size = UDim2.fromOffset(150, 5), Position = UDim2.fromOffset(0, 21), BackgroundColor3 = C.VOID, BackgroundTransparency = 0.3, BorderSizePixel = 0, Parent = row })
	local fill = Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.BONE, BorderSizePixel = 0, Parent = back })
	squadRows[i] = { row = row, name = name, fill = fill }
end

local function squad(): { Model }
	local out = {}
	for _, model in CollectionService:GetTagged("DemoAlly") do
		if model:GetAttribute("Squad") == player.UserId and model.Parent then
			table.insert(out, model)
		end
	end
	table.sort(out, function(a, b)
		return a.Name < b.Name
	end)
	return out
end

----- Hand-signs -----
local wheel = Ui.make("CanvasGroup", { Size = UDim2.fromOffset(460, 460), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, GroupTransparency = 1, Visible = false, Parent = top })
local wheelHint = Ui.text({ Size = UDim2.fromOffset(220, 60), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), TextSize = 15, TextColor3 = C.BONE, TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, Text = "", Parent = wheel })
local plaques = {}
for i, o in ORDERS do
	local angle = math.rad(-90 + (i - 1) * 60)
	local plaque = Ui.make("Frame", { Size = UDim2.fromOffset(132, 40), Position = UDim2.new(0.5, math.cos(angle) * 165, 0.5, math.sin(angle) * 165), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = C.VOID, BackgroundTransparency = 0.25, Parent = wheel }, { Ui.corner(5) })
	local stroke = Ui.stroke(C.EMBER_DIM, 1, 0.3)
	stroke.Parent = plaque
	local label = Ui.text({ Size = UDim2.fromScale(1, 1), Font = Ui.TITLE, TextSize = 21, TextColor3 = C.BONE, Text = o.name, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, Parent = plaque })
	Ui.text({ Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(5, 2), Font = Ui.SERIF_BOLD, TextSize = 13, TextColor3 = C.ASH, Text = tostring(i), Parent = plaque })
	plaques[i] = { frame = plaque, stroke = stroke, label = label, scale = Ui.make("UIScale", { Parent = plaque }) }
end

local wheelOpen = false
local picked = nil :: number?
local aim = nil -- { point, target } as they were when the hand went up

-- what the middle of the view was on: a foe near the line of sight, and the ground past it
local function readAim()
	local origin, dir = camera.CFrame.Position, camera.CFrame.LookVector
	local target = CameraRig.lockTarget
	if not target then
		local best = 4.5
		for _, model in CollectionService:GetTagged("DemoEnemy") do
			local r = model:FindFirstChild("HumanoidRootPart")
			if r and not model:GetAttribute("Dead") and not model:GetAttribute("Dormant") then
				local rel = r.Position - origin
				local along = rel:Dot(dir)
				local off = (rel - dir * along).Magnitude
				if along > 0 and along < 110 and off < best then
					best, target = off, model
				end
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { workspace:FindFirstChild("DemoRuntime"), player.Character }
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	local hit = workspace:Raycast(origin, dir * 160, params)
	local point = if hit then hit.Position else nil
	if target then
		local r = target:FindFirstChild("HumanoidRootPart")
		point = r and r.Position or point
	end
	return { point = point, target = target }
end

local function ping(at: Vector3, color: Color3)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.25
	ring.Size = Vector3.new(0.15, 1.5, 1.5)
	ring.CFrame = CFrame.new(at + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = camera
	Kit.tween(ring, 1.1, { Size = Vector3.new(0.15, 9, 9), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	Debris:AddItem(ring, 1.2)
end

local function give(index: number)
	local order = ORDERS[index]
	local character = player.Character
	local animator = character and character:FindFirstChildOfClass("Humanoid") and character.Humanoid:FindFirstChildOfClass("Animator")
	if animator then
		Anim.play(animator, order.anim, 0.08)
	end
	Kit.sound("cloth", myRoot(), 0.4, 1.3)
	local payload = { order = order.id, point = aim and aim.point, target = aim and aim.target }
	if order.id == "attack" and not payload.target then
		payload.point = nil
	end
	task.spawn(function()
		if State.request("Sign", payload) then
			if payload.point and (order.id == "go" or order.id == "attack") then
				ping(payload.point, if order.id == "attack" then C.BLOOD else C.GOLD)
			end
		elseif #squad() == 0 then
			Hud.note("No one walks with you. Call allies from the pads in the testing grounds.", C.ASH)
		end
	end)
end

local function openWheel()
	if wheelOpen or not State.inControl or State.screenOpen() then
		return
	end
	aim = readAim()
	wheelOpen = true
	picked = nil
	State.push("Signs")
	wheel.Visible = true
	wheelHint.Text = "Move to a sign and let go"
	Kit.tween(wheel, 0.12, { GroupTransparency = 0 })
end

local function closeWheel(giveIt: boolean)
	if not wheelOpen then
		return
	end
	wheelOpen = false
	State.pop("Signs")
	Kit.tween(wheel, 0.12, { GroupTransparency = 1 }).Completed:Connect(function()
		if not wheelOpen then
			wheel.Visible = false
		end
	end)
	if giveIt and picked then
		give(picked)
	end
end

local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("Keybinds"))
local NUMBER = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4, [Enum.KeyCode.Five] = 5, [Enum.KeyCode.Six] = 6 }
UserInputService.InputBegan:Connect(function(input, processed)
	if UserInputService:GetFocusedTextBox() then
		return
	end
	if Keybinds.is(input.KeyCode, "Signs") then
		openWheel()
	elseif wheelOpen and NUMBER[input.KeyCode] then
		picked = NUMBER[input.KeyCode]
		closeWheel(true)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if Keybinds.is(input.KeyCode, "Signs") then
		closeWheel(true)
	end
end)
-- (leave the window with N held and the key-up never comes: don't leave the wheel holding the mouse)
UserInputService.WindowFocusReleased:Connect(function()
	closeWheel(false)
end)

----- Every frame -----
RunService.RenderStepped:Connect(function(dt)
	local on = State.inControl
	gui.Enabled = on
	if not on then
		if wheelOpen then
			closeWheel(false)
		end
		return
	end

	-- the wheel: which sign the hand is over
	if wheelOpen then
		local centre = camera.ViewportSize / 2
		local m = UserInputService:GetMouseLocation() - centre
		local now = nil
		if m.Magnitude > 46 then
			local a = math.deg(math.atan2(m.Y, m.X)) + 90 -- (0 at the top, clockwise)
			now = math.floor(((a % 360) + 30) / 60) % 6 + 1
		end
		if now ~= picked then
			picked = now
			if now then
				Kit.sound("click", nil, 0.2, 1.4)
			end
		end
		for i, p in plaques do
			local sel = i == picked
			p.stroke.Color = if sel then C.EMBER else C.EMBER_DIM
			p.stroke.Thickness = if sel then 2 else 1
			p.stroke.Transparency = 0.3
			p.label.TextColor3 = if sel then C.SOUL else C.BONE
			p.label.TextTransparency = 0
			p.scale.Scale += ((if sel then 1.12 else 1) - p.scale.Scale) * math.min(1, dt * 18)
		end
		wheelHint.Text = if picked then ORDERS[picked].hint else "Move to a sign and let go"
	end

	-- the squad
	local members = squad()
	squadFrame.Visible = #members > 0
	if #members > 0 then
		squadTitle.Text = string.upper(ORDER_NAME[player:GetAttribute("SquadOrder") or "follow"] or "Follow") .. "   ·   N"
		for i, row in squadRows do
			local model = members[i]
			row.row.Visible = model ~= nil
			if model then
				local hum = model:FindFirstChildOfClass("Humanoid")
				local frac = if hum then math.clamp(hum.Health / hum.MaxHealth, 0, 1) else 0
				local down = model:GetAttribute("Down") == true
				row.name.Text = (model:GetAttribute("Display") or model.Name) .. (if down then "  (down)" else "")
				row.name.TextColor3 = if down then C.BLOOD:Lerp(C.BONE, 0.3) else C.BONE
				row.fill.Size = UDim2.fromScale(frac, 1)
				row.fill.BackgroundColor3 = if frac < 0.3 then C.BLOOD:Lerp(C.EMBER, 0.4) else C.BONE
			end
		end
	end

end)

return Folk
