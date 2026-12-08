--!nonstrict
-- Thornsight (client; pass 9g-6): bible 12.8 #1. K (gamepad: d-pad left) toggles it while crouched: vines creep over your eyes, the screen
-- turns grey-green, and every guard near casts its sight on the ground - red where it sees you, amber at the edges,
-- green in the blind spot (crouched: the quiet cone, half as far) - and their footsteps show as ripples. The Heir also
-- sees each one's name. The server says who has it on (the player attribute Thornsight), takes the Ember, and
-- closes it when you stand (ServerScriptService.Demo.Thornsight).
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DemoConfig = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("DemoConfig"))
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)

local Ui = Kit.Ui
local T = DemoConfig.THORNSIGHT
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Thornsight = {}

----- what it looks like -----
local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "Thornsight"
grade.Enabled = false
grade.TintColor = Color3.fromRGB(176, 206, 166)
grade.Saturation = -0.75
grade.Contrast = 0.15
grade.Parent = Lighting

-- the vines over the eyes: the screen's edges, dark green, closing in when it opens
local gui = Ui.screen("DemoThornsight", 5)
local edges = {}
for _, e in { { UDim2.new(1, 0, 0.22, 0), UDim2.fromScale(0, 0), 90 }, { UDim2.new(1, 0, 0.22, 0), UDim2.fromScale(0, 0.78), -90 }, { UDim2.new(0.16, 0, 1, 0), UDim2.fromScale(0, 0), 0 }, { UDim2.new(0.16, 0, 1, 0), UDim2.fromScale(0.84, 0), 180 } } do
	local f = Ui.make("Frame", { Size = e[1], Position = e[2], BackgroundColor3 = Color3.fromRGB(12, 26, 14), BorderSizePixel = 0, BackgroundTransparency = 1, Parent = gui }, {
		Ui.make("UIGradient", { Rotation = e[3], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) }) }),
	})
	table.insert(edges, f)
end
local folder = Instance.new("Folder") -- (cones and ripples: this screen's only, under the camera)
folder.Name = "Thornsight"
folder.Parent = camera

local cones: { [Model]: BasePart } = {}
local names: { [Model]: BillboardGui } = {}
local stepAt: { [Model]: number } = {}
local shown = 0

local function active(): boolean
	return player:GetAttribute("Thornsight") == true
end

local function coneFor(m: Model): BasePart
	local p = cones[m]
	if p then
		return p
	end
	p = Instance.new("Part")
	p.Name = "Sight"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(4, 0.05, 4)
	-- (unlit, so it shows in the dark too)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.LightInfluence = 0
	sg.Brightness = 1.6
	sg.ZOffset = 3 -- (drawn over the cobbles' bumps, not buried in them)
	sg.CanvasSize = Vector2.new(256, 256)
	sg.Adornee = p
	sg.Parent = p
	local img = Instance.new("ImageLabel")
	img.Name = "Cone"
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.Parent = sg
	p.Parent = folder
	cones[m] = p
	return p
end

local function drop(m: Model)
	if cones[m] then
		cones[m]:Destroy()
		cones[m] = nil
	end
	if names[m] then
		names[m]:Destroy()
		names[m] = nil
	end
	stepAt[m] = nil
end

local function ripple(at: Vector3)
	local r = Instance.new("Part")
	r.Shape = Enum.PartType.Cylinder
	r.Anchored, r.CanCollide, r.CanQuery, r.CanTouch, r.CastShadow = true, false, false, false, false
	r.Material = Enum.Material.Neon
	r.Color = Color3.fromRGB(196, 240, 200)
	r.Transparency = 0.35
	r.Size = Vector3.new(0.06, 1, 1)
	r.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	r.Parent = folder
	TweenService:Create(r, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.06, 7, 7), Transparency = 1 }):Play()
	task.delay(1, function()
		r:Destroy()
	end)
end

RunService.RenderStepped:Connect(function(dt)
	local on = active()
	if not on and shown == 0 then
		return -- (pass 19a: closed and faded out: nothing to set this frame)
	end
	shown += ((if on then 1 else 0) - shown) * math.min(1, dt * 7)
	if not on and shown < 0.002 then
		shown = 0
	end
	grade.Enabled = shown > 0.02
	grade.Saturation = -0.45 * shown -- (grey-green, but the sight's red and green still tell apart)
	grade.Brightness = 0.06 * shown
	for _, f in edges do
		f.BackgroundTransparency = 1 - shown * 0.9
	end
	local me = player.Character
	local myRoot = me and me:FindFirstChild("HumanoidRootPart") :: BasePart?
	local quiet = me ~= nil and me:GetAttribute("Sneaking") == true
	local heir = me ~= nil and (not DemoConfig.ORIGINS_ON or me:GetAttribute("Origin") == "noble") -- (origins parked: everyone's)
	local seen = {}
	for _, m in CollectionService:GetTagged("DemoEnemy") do
		if not m:IsA("Model") then
			continue
		end
		local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		local def = DemoConfig.ENEMIES[m:GetAttribute("Kind") or ""]
		if not on or not myRoot or not root or not def or m:GetAttribute("Dead") or (root.Position - myRoot.Position).Magnitude > T.range then
			continue
		end
		seen[m] = true
		-- the sight on the ground: as far as it sees, the way it faces
		local range = (def.aggro or 60) * (if quiet then 0.5 else 1)
		local p = coneFor(m)
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local at = root.Position - Vector3.new(0, 2.75, 0)
		p.Size = Vector3.new(range * 2, 0.05, range * 2)
		-- (a Top-face picture's top points along the part's -X: turned so it points where the guard looks)
		p.CFrame = CFrame.lookAt(at, at + (if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis)) * CFrame.Angles(0, -math.pi / 2, 0)
		local img = p.SurfaceGui.Cone :: ImageLabel
		img.Image = if quiet then T.coneQuiet else T.cone
		img.ImageTransparency = 1 - shown
		-- footsteps
		if (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 4 and os.clock() > (stepAt[m] or 0) then
			stepAt[m] = os.clock() + 0.45
			ripple(at + Vector3.new(0, 0.1, 0))
		end
		-- (the Heir knows them by name: bible 12.8)
		if heir and not names[m] then
			local head = m:FindFirstChild("Head")
			if head then
				local bb = Ui.make("BillboardGui", { Size = UDim2.fromOffset(200, 22), StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0), AlwaysOnTop = true, MaxDistance = T.range, LightInfluence = 0, Adornee = head, ResetOnSpawn = false, Parent = player:WaitForChild("PlayerGui") })
				Ui.text({ Size = UDim2.fromScale(1, 1), TextSize = 14, TextColor3 = Color3.fromRGB(214, 236, 206), TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Center, Text = m:GetAttribute("Display") or m.Name, Parent = bb })
				names[m] = bb
			end
		end
	end
	for m in cones do
		if not seen[m] then
			drop(m)
		end
	end
end)

----- K toggles it (the server attribute is the only state: it may close it on its own) -----
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not State.inControl or (not require(game:GetService("ReplicatedStorage").Demo.Keybinds).is(input.KeyCode, "Thornsight") and input.KeyCode ~= Enum.KeyCode.DPadLeft) then
		return
	end
	local me = player.Character
	if active() then
		State.request("Thornsight", { on = false })
	elseif me and me:GetAttribute("Sneaking") then
		Kit.sound("click", nil, 0.35, 0.6)
		State.request("Thornsight", { on = true })
	else
		Kit.sound("click", nil, 0.25, 1.5) -- (standing: refused)
	end
end)

return Thornsight
