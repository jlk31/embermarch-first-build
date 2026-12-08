--!nonstrict
-- Boot
-- Starts the testing grounds on the client: loads the kept client modules, asks the server Hello, and on every
-- body the server spawns (the TestingGrounds spawn; the server spawns on join and on respawn) hands you the controls.
-- The loading screen (ReplicatedFirst.LoadingScreen) holds until you press to begin; once the body is in, SceneReady
-- lifts it.
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ContentProvider = game:GetService("ContentProvider")

local modules = script.Parent
local Kit = require(modules.Kit)
local State = require(modules.State)
local CameraRig = require(modules.CameraRig)
require(modules.Cloak)
local Hud = require(modules.Hud)
require(modules.Standard) -- health and posture
require(modules.Rood) -- the hotbar: Z X C V, Tab, the Arts on 1 2, the flasks
local Controller = require(modules.Controller)
require(modules.Thornwork) -- the thorn in your hands: Z X C V, and the vine in how you move
require(modules.Weave) -- the lantern's spells: Z X C V in the Weave bank, their flight and the Hearth
local Vines = require(modules.Vines)
if Vines.prewarm then
	Vines.prewarm()
end
require(modules.Fx)
require(modules.AnimMirror) -- (SA only) others' bodies move here: their tracks never replicate on Server Authority
require(modules.FaceRig) -- faces blink and breathe
require(modules.Thornsight) -- the guards' sight on the ground: K toggles while crouched
require(modules.FolkLook) -- heads turn: to you, to each other, a glance
require(modules.Wind) -- the westerly and its gusts: GlobalWind for the grass, clouds, smoke and particles
require(modules.Garment) -- the moving skirt of each body's Blender garment (after Cloak, which starts SmartBone)
local DevPanel = require(modules.DevPanel)
require(modules.Folk) -- your squad and its signs (N)
require(modules.SwordFx) -- the sword kit's blades: draw flare, swing glints, thorn bursts on hit
require(modules.MissileFx) -- the Slingpells' stones and the MercyBlades' knives in flight
require(modules.Hall) -- the customisation hall: a character not made yet is made there
require(modules.Menu) -- the player's menu (M): Reset sends you back to the hall
require(modules.EchoFx) -- the ancestor Echoes' tells
require(modules.Realm) -- your thorn's climb: counter ticks, stages, the Wall opening
require(modules.Walls) -- the Inner Hall: the room's light, its beats, the moment a Wall breaks

local player = Players.LocalPlayer
local _ = CameraRig

-- every animation (the NPCs' too) and every sound fetched up front: a first play that has to load
-- its asset is a T-pose blink or a stutter mid-fight
task.spawn(function()
	-- (in chunks of 10 across frames: hundreds of ids in one PreloadAsync hitched the boot)
	local anims, seen = {}, {}
	-- (sword final pass: SwordSets joins its 111 ids to ANIM_IDS when required, as bare numbers; unprefixed they never
	-- preloaded, and a sword swapped mid-life played its stance at length 0 first)
	require(game:GetService("ReplicatedStorage").Demo:WaitForChild("SwordSets"))
	for _, id in require(game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("DemoConfig")).ANIM_IDS or {} do
		if typeof(id) == "string" and id ~= "" and not seen[id] then
			seen[id] = true
			local a = Instance.new("Animation")
			a.AnimationId = if string.find(id, "rbxassetid://", 1, true) then id else "rbxassetid://" .. id
			table.insert(anims, a)
		end
	end
	for i = 1, #anims, 10 do
		pcall(ContentProvider.PreloadAsync, ContentProvider, table.move(anims, i, math.min(i + 9, #anims), 1, {}))
		task.wait()
	end
end)
task.spawn(Kit.preload)
-- and the meshes and textures a cast or a boss's arrival clones in the moment (the thorn kit and its debris, the
-- capes, the Champion's armour, the bark): fetched on its first clone, it was part of that frame's hitch
task.spawn(function()
	local assets = game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("Assets")
	local list = {}
	for _, name in { "Thorn", "Capes", "Boss", "VFX", "VineBark" } do
		local f = assets:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	for _, id in Kit.ART do
		table.insert(list, id)
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, list)
end)

task.spawn(function()
	-- SetCoreGuiEnabled can fail while the core scripts are still loading
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) -- (Tab turns the rood screen's rose)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false)
		end)
		if ok then
			break
		end
		task.wait(0.5)
	end
end)

-- candles in the world burn with the lantern's flame
local CollectionService = game:GetService("CollectionService")
local function light(flame: Instance)
	if flame:IsA("BasePart") then
		Kit.flame(flame, 0.07, { noLight = true, rate = 0.8 })
	end
end
CollectionService:GetInstanceAddedSignal("EmberCandle"):Connect(light)
for _, flame in CollectionService:GetTagged("EmberCandle") do
	light(flame)
end
-- and bigger fires (a FlameScale, a Smoke rate, and a Light range if it lights its surroundings)
local function burn(host: Instance)
	if host:IsA("BasePart") then
		local range = host:GetAttribute("Light") or 0
		Kit.flame(host, host:GetAttribute("FlameScale") or 1, { noLight = range <= 0, smoke = host:GetAttribute("Smoke") })
		local glow = host:FindFirstChildOfClass("PointLight")
		if glow and range > 0 then
			glow.Range = range
			local set = host:GetAttribute("Brightness")
			if set then
				glow.Brightness = set * 0.6 * math.clamp(host:GetAttribute("FlameScale") or 1, 0.35, 1) -- (a fire indoors burns softer)
			end
		end
	end
end
CollectionService:GetInstanceAddedSignal("EmberFire"):Connect(burn)
for _, host in CollectionService:GetTagged("EmberFire") do
	burn(host)
end

player.CameraMinZoomDistance = 7
player.CameraMaxZoomDistance = 16

-- shrine prompts only when your hands are free
RunService.Heartbeat:Connect(function()
	local free = State.inControl and not State.screenOpen()
	if ProximityPromptService.Enabled ~= free then
		ProximityPromptService.Enabled = free
	end
end)

local hello = State.request("Hello")
while not hello do
	task.wait(1)
	hello = State.request("Hello")
end
State.settings = hello.settings or State.settings
require(game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("Keybinds")).apply(State.settings.binds) -- (saved binds; none: the defaults)

----- Arriving in a body -----
local function arriving(character: Model)
	-- (a frame on: the body's own arrival, its Animate, face and cloth, already fill the frame it lands in)
	task.spawn(function()
		task.wait()
		if player.Character == character then
			Controller.bind(character)
			Controller.downed(false)
		end
	end)
	-- the camera can stay pinned to the body we just lost; point it at this one
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 10)
		local camera = workspace.CurrentCamera
		if humanoid then
			camera.CameraSubject = humanoid
			camera.CameraType = Enum.CameraType.Custom
		end
	end)
	Hud.revived() -- (whichever way you come back, the death screen is done with)
	Hud.downed(nil) -- (and so is being down: this body isn't the one that fell)
	State.request("Awake")
	State.inControl = true
	Hud.setVisible(true)
end

local function arrive(character: Model)
	local ok, err = xpcall(arriving, debug.traceback, character)
	if not ok then
		-- (whatever broke, the body is yours)
		warn("[Demo] arriving broke; handing the body over anyway:\n" .. tostring(err))
		State.request("Awake")
		State.inControl = true
		Hud.setVisible(true)
	end
end

player.CharacterAdded:Connect(arrive)

----- The way in -----
-- The loading screen stands in front of everything until the player presses to begin; once that's done and the
-- body is in, SceneReady lifts it. Without a loading screen nothing waits.
local function awaitBegin()
	local t0 = os.clock()
	while player:GetAttribute("LoadingState") == nil and os.clock() - t0 < 3 do
		task.wait(0.1)
	end
	if player:GetAttribute("LoadingState") == nil then
		return
	end
	while not player:GetAttribute("LoadingBegun") do
		task.wait(0.05)
	end
end
task.spawn(DevPanel.start)

if player.Character then
	arrive(player.Character)
end
awaitBegin()
while not player.Character do
	player.CharacterAdded:Wait()
end
player:SetAttribute("SceneReady", true)
-- the server held the body out of harm behind the title (DemoServer): it is let go now
while not State.request("Begun") do
	task.wait(1)
end
