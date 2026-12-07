-- Dev-only preview of the Ember Core + winged-eye sigil. Runs only in Studio with workspace attribute EmberCorePreview = true.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() or workspace:GetAttribute("EmberCorePreview") ~= true then
	return
end

local RS = game:GetService("ReplicatedStorage")
local Fx = require(RS:WaitForChild("Demo"):WaitForChild("EmberCoreFx"))
local Assets = RS.Demo.ProgressionAssets
local player = game:GetService("Players").LocalPlayer
local cam = workspace.CurrentCamera

task.wait(4)
local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, -1)
local eyePos = cam.CFrame.Position
local corePos = eyePos + look * 12
local folder = Instance.new("Folder")
folder.Name = "EmberCorePreview"
folder.Parent = workspace
local core = Assets.EmberCore:Clone()
core:PivotTo(CFrame.lookAt(corePos, eyePos))
core.Parent = folder

local gui = Instance.new("ScreenGui")
gui.Name = "EmberCorePreview"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local vf = Instance.new("ViewportFrame")
vf.Size = UDim2.fromOffset(240, 280)
vf.Position = UDim2.new(1, -260, 1, -300)
vf.BackgroundColor3 = Color3.fromRGB(22, 8, 14)
vf.BackgroundTransparency = 0.1
vf.Ambient = Color3.fromRGB(190, 140, 130)
vf.LightColor = Color3.fromRGB(255, 190, 150)
vf.Parent = gui
local vcam = Instance.new("Camera")
vcam.FieldOfView = 40
vcam.CFrame = CFrame.lookAt(Vector3.new(0, 0, -9), Vector3.zero)
vcam.Parent = vf
vf.CurrentCamera = vcam
local vcore = Assets.EmberCore:Clone()
vcore:PivotTo(CFrame.new())
vcore.Parent = vf
RunService.RenderStepped:Connect(function()
	vcore:PivotTo(CFrame.Angles(0, math.sin(os.clock() * 0.6) * 0.45, 0))
end)

local seq = { "thorn", "thorn", "sword", "magic", "thorn", "sword", "magic", "thorn" }
while folder.Parent do
	Fx.setEyes(core, {})
	Fx.setEyes(vcore, {})
	Fx.playSigil(CFrame.lookAt(corePos + look * 6 + Vector3.new(0, 0.5, 0), eyePos), folder)
	task.wait(0.8)
	for i = 1, 8 do
		Fx.openEye(core, i, seq[i], i == 3)
		Fx.openEye(vcore, i, seq[i], i == 3)
		task.wait(0.7)
	end
	task.wait(2.5)
end
