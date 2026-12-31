--!nonstrict
-- Hud
-- The fighting overlay and the shared HUD API the rest of the client calls: notes and banners (ability-used
-- feedback), thorn marks round the crosshair for where a blow came from, floating damage, the low-health
-- vignette, enemies' tattered pennants, the Champion's/Warden's banner, lock-on, the riposte cue, every
-- interaction prompt, being down, and the death screen. The hotbar is the Rood and the health/posture bars
-- the Standard; both hang in Hud.gui.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local DemoConfig = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("DemoConfig"))
local Kit = require(script.Parent.Kit)
local CameraRig = require(script.Parent.CameraRig)
local Cloth = require(script.Parent.Cloth)

local Ui = Kit.Ui
local C = Kit.C

local Hud = {}
-- hooks the Controller fills in
Hud.arts = function(_slot: number): (string?, number) -- the readied art in a slot and its seconds left to recover
	return nil, 0
end
Hud.riposteTarget = nil :: Model?

local player = Players.LocalPlayer
local gui = Ui.screen("DemoHud", 5)
gui.Enabled = false
Hud.gui = gui -- (the Standard and the Rood hang in it too)
local overlay = Ui.screen("DemoOverlay", 30) -- banners and death sit above every other screen
-- labels in the world (pennants, prompts, numbers) live straight in PlayerGui: inside a ScreenGui
-- they wouldn't draw
local playerGui = player:WaitForChild("PlayerGui")

local ART = {
	rod = "rbxassetid://84635305149819", -- 512x64
	chain = "rbxassetid://90402269205966",
	burn = "rbxassetid://134996306024411", -- 256x80: the ember line runs at row 46
	pennant = "rbxassetid://104462154044299", -- 128x256
	bossBanner = "rbxassetid://91091381764643", -- 1024x128
	promptRing = "rbxassetid://137952436552409",
	promptArc = "rbxassetid://99928216045572",
	glow = "rbxassetid://125164497027035",
}
-- (fetched now: the boss banner's art decoded on its first showing was part of the boss-arrival hitch)
task.spawn(function()
	local ids = {}
	for _, id in ART do
		table.insert(ids, id)
	end
	pcall(game:GetService("ContentProvider").PreloadAsync, game:GetService("ContentProvider"), ids)
end)
local GUARD = Color3.fromRGB(255, 196, 86)
local EMBER_HOT = Color3.fromRGB(255, 130, 60)

local function image(parent: Instance, art: string, props: { [string]: any }): ImageLabel
	props.Image = art
	props.BackgroundTransparency = 1
	props.Parent = parent
	return Ui.make("ImageLabel", props)
end

-- the painted pieces grow and shrink with the screen so they read on anything from a laptop to a big monitor
local function fitToScreen(frame: GuiObject, most: number, size: number?)
	local scale = Ui.make("UIScale", { Parent = frame })
	local function refit()
		scale.Scale = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 820, 0.85, most) * (size or 1)
	end
	refit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
end

-- (half of a ring that sweeps round as something fills: rotate its gradient 0..180)
local function arcHalf(parent: Instance, right: boolean, color: Color3?, z: number?)
	local clip = Ui.make("Frame", { Size = UDim2.fromScale(0.5, 1), Position = UDim2.fromScale(if right then 0.5 else 0, 0), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = z or 3, Parent = parent })
	local arc = image(clip, ART.promptArc, { Size = UDim2.fromScale(2, 1), Position = UDim2.fromScale(if right then -1 else 0, 0), ImageColor3 = color or EMBER_HOT, ZIndex = z or 3 })
	return Ui.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.501, 1), NumberSequenceKeypoint.new(1, 1) }), Parent = arc })
end

----- Where blows come from -----
-- a thorn-red mark on a ring round the crosshair, on the side the blow came from
local marks = Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 9, Parent = gui })
-- the way `off` points on the screen's ring, by the view's right: 0 ahead, clockwise
local function bearing(off: Vector3, right: Vector3): number
	return math.atan2(off:Dot(right), off:Dot(Vector3.yAxis:Cross(right)))
end
assert(math.abs(bearing(Vector3.new(0, 0, -5), Vector3.xAxis)) < 1e-3 and math.abs(math.abs(bearing(Vector3.new(0, 0, 5), Vector3.xAxis)) - math.pi) < 1e-3
	and bearing(Vector3.new(5, 0, 0), Vector3.xAxis) > 1.5, "[Hud] hit marks: ahead, behind, right")
function Hud.hitFrom(source: Vector3, blocked: boolean?)
	local camera = workspace.CurrentCamera
	local you = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- (from you, not the lens: a foe at your back stands in front of the camera)
	local angle = bearing(source - (if you then you.Position else camera.CFrame.Position), camera.CFrame.RightVector)
	local mark = image(marks, ART.glow, { Size = UDim2.fromOffset(110, 34), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(angle) * 150, 0.5, -math.cos(angle) * 150), Rotation = math.deg(angle), ImageColor3 = if blocked then GUARD else Color3.fromRGB(220, 30, 30), ImageTransparency = 0.05, ZIndex = 9 })
	Kit.tween(mark, 1.1, { ImageTransparency = 1, Size = UDim2.fromOffset(140, 40) })
	Debris:AddItem(mark, 1.15)
end

local crosshair = Ui.make("Frame", { Size = UDim2.fromOffset(4, 4), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = C.BONE, BackgroundTransparency = 0.35, BorderSizePixel = 0, Rotation = 45, Parent = gui })

----- The Champion's banner -----
-- a long banner of its colours across the top, its name stitched in, hung from a rod on two chains:
-- its life burns away from the far end, its guard glows in the chains
local boss = Ui.make("Frame", { Size = UDim2.fromOffset(580, 96), Position = UDim2.new(0.5, 0, 0, 10), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Visible = false, Parent = gui })
fitToScreen(boss, 1.25)
for _, piece in { { 0, 44, 0, 128 }, { 44, 492, 128, 256 }, { 536, 44, 384, 128 } } do
	-- the painted rod's two finials, and its bar stretched between them
	image(boss, ART.rod, { Size = UDim2.fromOffset(piece[2], 22), Position = UDim2.fromOffset(piece[1], 0), ImageRectOffset = Vector2.new(piece[3], 0), ImageRectSize = Vector2.new(piece[4], 64), ZIndex = 5 })
end
local bossChains = {}
for i, x in { 44, 536 } do
	bossChains[i] = image(boss, ART.chain, { ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(6, 24), Size = UDim2.fromOffset(6, 16), Position = UDim2.fromOffset(x - 3, 11), ZIndex = 4 })
end
local BOSS_W, BOSS_H = 540, 68
local bossCloth = image(boss, ART.bossBanner, { Size = UDim2.fromOffset(BOSS_W, BOSS_H), Position = UDim2.fromOffset(20, 24), ImageColor3 = Color3.fromRGB(128, 28, 32), ZIndex = 2 })
local bossClip = Ui.make("Frame", { Size = UDim2.fromOffset(BOSS_W, BOSS_H), Position = UDim2.fromOffset(20, 24), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3, Parent = boss })
local bossName = Ui.text({ Size = UDim2.fromOffset(BOSS_W, BOSS_H), Font = Ui.TITLE, TextSize = 26, TextColor3 = C.GOLD, TextStrokeTransparency = 0.35, TextStrokeColor3 = Color3.fromRGB(40, 10, 10), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 3, Parent = bossClip })
-- the burning end, stood on its side
local bossEdge = image(boss, ART.burn, { Size = UDim2.fromOffset(BOSS_H, 21), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = -90, Visible = false, ZIndex = 4 })
local bossModel: Model? = nil
local bossShown = 1

function Hud.boss(model: Model?, name: string?, subtitle: string?)
	bossModel = model
	boss.Visible = model ~= nil
	player:SetAttribute("BossUp", if model then true else nil) -- (what else sits at the top makes room)
	if model then
		bossName.Text = name or ""
		bossShown = 1
	end
end

----- Enemies' pennants -----
-- a small torn pennant over each foe, hung from a short iron rod: its life burns away from the hem,
-- its guard heats the rod
local enemyBars: { [Model]: any } = {}
local lastHit: { [Model]: number } = {}

function Hud.enemyHit(model: Model)
	lastHit[model] = os.clock()
end

local function enemyBar(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local kind = model:GetAttribute("Kind")
	local bb = Ui.make("BillboardGui", { Size = UDim2.new(1.15, 0, 2.1, 0), StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0), AlwaysOnTop = true, MaxDistance = 80, LightInfluence = 0, Adornee = root, Enabled = false, ResetOnSpawn = false, Parent = playerGui })
	local def = DemoConfig.ENEMIES[kind]
	local name = Ui.text({ Size = UDim2.new(3.4, 0, 0.17, 0), Position = UDim2.new(-1.2, 0, -0.21, 0), Font = Ui.TITLE, TextScaled = true, TextColor3 = C.BONE, TextStrokeTransparency = 0.45, Text = def and def.display or model.Name, TextXAlignment = Enum.TextXAlignment.Center, Parent = bb })
	local pole = image(bb, ART.rod, { Size = UDim2.fromScale(1.3, 0.09), Position = UDim2.fromScale(-0.15, -0.02), ZIndex = 3 })
	local cloth_ = image(bb, ART.pennant, { Size = UDim2.fromScale(0.9, 0.92), Position = UDim2.fromScale(0.05, 0.03), ImageColor3 = if kind == "Dummy" then Color3.fromRGB(176, 146, 96) else Color3.fromRGB(112, 28, 28), ZIndex = 2 })
	local burn = image(bb, ART.burn, { Size = UDim2.fromScale(0.9, 0.11), Visible = false, ZIndex = 4 })
	local entry = { bb = bb, name = name, pole = pole, cloth = cloth_, burn = burn, shown = 1, hasHealth = model:FindFirstChildOfClass("Humanoid") ~= nil }
	enemyBars[model] = entry
	return entry
end

----- Lock-on mark and riposte cue -----
local lockMark = Ui.make("BillboardGui", { Size = UDim2.fromOffset(26, 26), AlwaysOnTop = true, LightInfluence = 0, Enabled = false, ResetOnSpawn = false, Parent = playerGui })
Ui.make("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, BackgroundColor3 = C.BONE, BackgroundTransparency = 0.15, BorderSizePixel = 0, Parent = lockMark }, { Ui.stroke(C.EMBER, 1.5, 0) })

local riposteCue = Ui.make("BillboardGui", { Size = UDim2.fromOffset(150, 34), StudsOffsetWorldSpace = Vector3.new(0, 1.2, 0), AlwaysOnTop = true, LightInfluence = 0, Enabled = false, ResetOnSpawn = false, Parent = playerGui })
do
	local key = Ui.make("Frame", { Size = UDim2.fromOffset(40, 24), Position = UDim2.fromOffset(4, 5), BackgroundColor3 = C.VOID, BackgroundTransparency = 0.2, Parent = riposteCue }, { Ui.corner(4), Ui.stroke(C.GOLD, 1.5, 0) })
	Ui.text({ Size = UDim2.fromScale(1, 1), Font = Ui.SERIF_BOLD, TextSize = 14, TextColor3 = C.GOLD, Text = "LMB", TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, Parent = key })
	Ui.text({ Size = UDim2.fromOffset(100, 34), Position = UDim2.fromOffset(50, 0), Font = Ui.TITLE, TextSize = 21, TextColor3 = C.GOLD, TextStrokeTransparency = 0.4, Text = "Riposte", TextYAlignment = Enum.TextYAlignment.Center, Parent = riposteCue })
end

----- Floating damage -----
function Hud.number(at: Vector3, amount: number, kind: string?)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.CFrame = CFrame.new(at + Vector3.new(math.random(-10, 10) / 10, 0, math.random(-10, 10) / 10))
	anchor.Parent = workspace.CurrentCamera
	local crit = kind == "crit"
	local bb = Ui.make("BillboardGui", { Size = UDim2.fromOffset(160, 50), AlwaysOnTop = true, LightInfluence = 0, Adornee = anchor, ResetOnSpawn = false, Parent = playerGui })
	local label = Ui.text({ Size = UDim2.fromScale(1, 1), Font = Ui.TITLE, TextSize = if crit then 40 else 26, TextColor3 = if crit then C.GOLD elseif kind == "block" then C.ASH else C.BONE, TextStrokeTransparency = 0.3, TextStrokeColor3 = C.VOID, Text = tostring(amount), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, Parent = bb })
	local scale = Ui.make("UIScale", { Scale = 1.6, Parent = label })
	Kit.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	Kit.tween(anchor, 0.9, { CFrame = anchor.CFrame + Vector3.new(0, 2.2, 0) })
	task.delay(0.45, function()
		Kit.tween(label, 0.45, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	Debris:AddItem(anchor, 1)
	Debris:AddItem(bb, 1)
end

----- Vignette -----
local vignette = {}
for _, side in { { 0, 0, 1, 0.22, 90 }, { 0, 0.78, 1, 0.22, -90 }, { 0, 0, 0.16, 1, 0 }, { 0.84, 0, 0.16, 1, 180 } } do
	local f = Ui.make("Frame", { Size = UDim2.fromScale(side[3], side[4]), Position = UDim2.fromScale(side[1], side[2]), BackgroundColor3 = C.BLOOD, BackgroundTransparency = 1, BorderSizePixel = 0, Parent = overlay }, {
		Ui.make("UIGradient", { Rotation = side[5], Transparency = NumberSequence.new(0, 1) }),
	})
	table.insert(vignette, f)
end
local bleed = 0
local shownRed = 0
-- a blow wound up at you from where you aren't looking: that edge alone breathes the cue's colour
-- (1 top, 2 bottom, 3 left, 4 right, as the vignette is built)
-- (0.08s in, 0.52s out; the colour holds for the whole breath, a new cue starts it over)
local edgeT = { -math.huge, -math.huge, -math.huge, -math.huge }
local edgeColor = { C.BLOOD, C.BLOOD, C.BLOOD, C.BLOOD }

function Hud.edge(side: number, color: Color3)
	edgeT[side] = os.clock()
	edgeColor[side] = color
end

function Hud.hurt(amount: number)
	-- (a blow deepens the red a little; it never flashes)
	bleed = math.min(0.55, bleed + 0.16 + amount / 160)
end

----- Banners -----
local bannerFrame = Ui.make("CanvasGroup", { Size = UDim2.new(1, 0, 0, 150), Position = UDim2.fromScale(0.5, 0.2), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, GroupTransparency = 1, Parent = overlay })
Cloth.band(bannerFrame, { Size = UDim2.new(1, 0, 0, 120), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 0.3 }) -- (0.3: a Wall's rules must read over white noon glass)
Cloth.rule(bannerFrame, { Size = UDim2.fromOffset(520, 16), Position = UDim2.new(0.5, 0, 0.5, -54), AnchorPoint = Vector2.new(0.5, 0.5) })
Cloth.rule(bannerFrame, { Size = UDim2.fromOffset(520, 16), Position = UDim2.new(0.5, 0, 0.5, 56), AnchorPoint = Vector2.new(0.5, 0.5) })
local bannerText = Ui.text({ Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromScale(0.5, 0.44), AnchorPoint = Vector2.new(0.5, 0.5), Font = Ui.SERIF_BOLD, TextSize = 44, TextColor3 = Cloth.BONE, TextStrokeTransparency = 0.6, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, Parent = bannerFrame })
local bannerSub = Ui.text({ Size = UDim2.new(1, -24, 0, 52), TextWrapped = true, TextScaled = true, Position = UDim2.fromScale(0.5, 0.69), AnchorPoint = Vector2.new(0.5, 0.5), Font = Ui.SERIF, TextSize = 17, TextColor3 = Cloth.ASH, TextStrokeTransparency = 0.35, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, Parent = bannerFrame })
-- (a Wall's long rules, or a long title, shrink to fit a small window rather than run off it)
bannerText.TextScaled = true
Ui.make("UITextSizeConstraint", { MaxTextSize = 44, Parent = bannerText })
Ui.make("UITextSizeConstraint", { MaxTextSize = 17, MinTextSize = 10, Parent = bannerSub })
local bannerToken = 0

function Hud.banner(text: string, sub: string?, color: Color3?, hold: number?)
	bannerToken += 1
	local token = bannerToken
	bannerText.Text = text
	bannerText.TextColor3 = color or Cloth.BONE
	bannerSub.Text = sub or ""
	local scale = bannerText:FindFirstChildOfClass("UIScale") or Ui.make("UIScale", { Parent = bannerText })
	scale.Scale = 1.12
	Kit.tween(scale, 2.4, { Scale = 1 }, Enum.EasingStyle.Sine)
	Kit.tween(bannerFrame, 0.7, { GroupTransparency = 0 })
	task.delay(hold or 2.6, function()
		if token == bannerToken then
			Kit.tween(bannerFrame, 1.4, { GroupTransparency = 1 })
		end
	end)
end

----- Notes (ability-used feedback and hints) -----
function Hud.note(text: string, color: Color3?)
	Cloth.note(text, color)
end

-- a power asked for more blood than you have: the Rood flashes the starved slots (a note here wiped hints mid-fight)
Hud.starved = function() end -- (the Rood fills it)
function Hud.emberShort()
	Hud.starved()
end

----- Death -----
local death = Ui.make("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, GroupTransparency = 1, Visible = false, Parent = overlay })
local deathText = Ui.text({ Size = UDim2.new(1, 0, 0, 80), Position = UDim2.fromScale(0.5, 0.45), AnchorPoint = Vector2.new(0.5, 0.5), Font = Ui.TITLE, TextSize = 64, TextColor3 = C.BLOOD:Lerp(C.EMBER, 0.2), TextXAlignment = Enum.TextXAlignment.Center, Text = "Your flame gutters", Parent = death })
local deathSub = Ui.text({ Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromScale(0.5, 0.55), AnchorPoint = Vector2.new(0.5, 0.5), Font = Ui.SERIF, TextSize = 20, TextColor3 = C.ASH, TextXAlignment = Enum.TextXAlignment.Center, Text = "You rise again at the testing grounds.", TextStrokeTransparency = 0.6, TextStrokeColor3 = C.VOID, Parent = death })
-- (permadeath, from DemoServer: nil a plain death, "stained" the first, "end" the line's last)
local DEATH_WORDS = {
	plain = { "Your flame gutters", "You rise again at the testing grounds." },
	stained = { "Your flame gutters", "Your banner is stained." },
	["end"] = { "Your line ends here.", "You begin from nothing." },
}

local deathTurn = 0 -- (each dying and each rising is a turn; only the latest one's timers act)

function Hud.died(kind: string?)
	local words = DEATH_WORDS[kind or "plain"] or DEATH_WORDS.plain
	deathText.Text, deathSub.Text = words[1], words[2]
	deathSub.TextColor3 = if kind == "stained" or kind == "end" then Color3.fromRGB(196, 52, 48) else C.ASH -- (the banner's red)
	bannerToken += 1 -- (no banner hangs over the death screen)
	bannerFrame.GroupTransparency = 1
	gui.Enabled = false -- (Fx calls downed(nil) first; Boot shows the HUD again on arrival)
	deathTurn += 1
	local turn = deathTurn
	death.Visible = true
	death.GroupTransparency = 1
	death.BackgroundTransparency = 0.6
	local scale = deathText:FindFirstChildOfClass("UIScale") or Ui.make("UIScale", { Parent = deathText })
	scale.Scale = 0.94
	Kit.tween(scale, 4, { Scale = 1.04 }, Enum.EasingStyle.Sine)
	Kit.tween(death, if kind == "end" then 2.4 else 1.2, { GroupTransparency = 0 }) -- (the line's end comes slower)
	task.delay(1.6, function()
		if turn == deathTurn then
			Kit.tween(death, 1.4, { BackgroundTransparency = 0 })
		end
	end)
end

function Hud.revived()
	if not death.Visible then
		return
	end
	deathTurn += 1
	local turn = deathTurn
	Kit.tween(death, 1.6, { GroupTransparency = 1 })
	task.delay(1.6, function()
		if turn == deathTurn then
			death.Visible = false
		end
	end)
end

----- Down -----
-- when you fall: the world reddens at its edges and one line at the centre says the time you have left
-- (or who grips you); the rest of the HUD hides
local downFrame = Ui.make("Frame", { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromScale(0.5, 0.4), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Visible = false, Parent = overlay })
local downClock = Ui.text({ Size = UDim2.new(1, 0, 0, 40), Font = Ui.TITLE, TextSize = 36, TextColor3 = C.BONE, TextStrokeTransparency = 0.5, TextXAlignment = Enum.TextXAlignment.Center, Parent = downFrame })
local downUntil: number? = nil

function Hud.downed(bleedEnd: number?)
	downUntil = bleedEnd
	downFrame.Visible = bleedEnd ~= nil
	gui.Enabled = bleedEnd == nil -- (DemoNotes follows it)
end

-- gripped while down: the clock no longer means anything; the same line says who finishes you
function Hud.gripped(text: string)
	downUntil = nil
	downClock.Text = text
	downFrame.Visible = true
end

----- Visibility -----
function Hud.setVisible(visible: boolean)
	gui.Enabled = visible
end

----- Counter ticks -----
-- a small line under the banner when a counter goes up (Realm): the note's words over its rule, in and out
local xpGroup = Ui.make("CanvasGroup", { Size = UDim2.fromOffset(420, 40), Position = UDim2.new(0.5, 0, 0.2, 84), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, GroupTransparency = 1, Parent = overlay })
local xpText = Cloth.body(xpGroup, { Size = UDim2.new(1, 0, 0, 22), Font = Ui.SERIF, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, TextStrokeTransparency = 0.5, Text = "" })
Cloth.rule(xpGroup, { Size = UDim2.fromOffset(220, 12), Position = UDim2.new(0.5, 0, 0, 24), AnchorPoint = Vector2.new(0.5, 0) })
fitToScreen(xpGroup, 1.2)
local xpToken = 0
function Hud.xp(text: string?)
	if not text then
		return
	end
	xpToken += 1
	local token = xpToken
	xpText.Text = text
	Kit.tween(xpGroup, 0.25, { GroupTransparency = 0 })
	task.delay(1.8, function()
		if token == xpToken then
			Kit.tween(xpGroup, 0.8, { GroupTransparency = 1 })
		end
	end)
end

-- (the old banner, belt, finds, tally and controls card are gone; no-ops until their last callers are cut)
function Hud.loot() end
function Hud.travel() end
function Hud.tally() end
function Hud.tallySplit() end
function Hud.toggleControls() end
function Hud.beltUsed() end

----- Interaction prompts -----
-- Every prompt in the world wears the same iron: a ring with its key inside, an ember line that runs
-- round the ring as you hold, and what it does written beside it. Click or tap it as well as press.
local function adopt(d: Instance)
	if d:IsA("ProximityPrompt") then
		d.Style = Enum.ProximityPromptStyle.Custom
	end
end
for _, d in workspace:GetDescendants() do
	adopt(d)
end
workspace.DescendantAdded:Connect(adopt)

local prompts: { [ProximityPrompt]: any } = {}

-- one half of the ember line: shows the sweep from `from` to `to` degrees (clockwise from the top)
local function keyText(prompt: ProximityPrompt): string
	local code = if UserInputService.KeyboardEnabled then prompt.KeyboardKeyCode else prompt.GamepadKeyCode
	local s = UserInputService:GetStringForKeyCode(code)
	return if s and s ~= "" then string.upper(s) else code.Name
end

local TOUCH_ONLY = game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").MouseEnabled
ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom or prompts[prompt] then
		return
	end
	-- prompts on the same thing stack upward rather than sitting on each other
	local stacked = 0
	for _, other in prompts do
		if other.bb.Adornee == prompt.Parent then
			stacked += 1
		end
	end
	local bb = Ui.make("BillboardGui", { Size = UDim2.fromOffset(260, 64), SizeOffset = Vector2.new(0.36, stacked * 1.05), AlwaysOnTop = true, LightInfluence = 0, Active = TOUCH_ONLY, ResetOnSpawn = false, Adornee = prompt.Parent, Parent = playerGui })
	-- (a CanvasGroup won't draw inside a BillboardGui, so the whole label pops in by scale instead)
	local group = Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = bb })
	local appear = Ui.make("UIScale", { Scale = 0.6, Parent = group })
	local ringHolder = Ui.make("Frame", { Size = UDim2.fromOffset(58, 58), Position = UDim2.fromOffset(2, 3), BackgroundTransparency = 1, Parent = group })
	local pop = Ui.make("UIScale", { Parent = ringHolder })
	local ring = image(ringHolder, ART.promptRing, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local right = arcHalf(ringHolder, true)
	local left = arcHalf(ringHolder, false)
	Ui.text({ Size = UDim2.fromScale(1, 1), Font = Ui.SERIF_BOLD, TextSize = 20, TextColor3 = C.BONE, TextStrokeTransparency = 0.5, Text = keyText(prompt), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 4, Parent = ringHolder })
	Ui.text({ Size = UDim2.fromOffset(190, 28), Position = UDim2.fromOffset(68, 6), Font = Ui.TITLE, TextSize = 23, TextColor3 = C.BONE, TextStrokeTransparency = 0.45, Text = prompt.ActionText, Parent = group })
	Ui.text({ Size = UDim2.fromOffset(190, 18), Position = UDim2.fromOffset(68, 34), Font = Ui.SERIF, TextSize = 15, TextColor3 = C.ASH, TextStrokeTransparency = 0.6, Text = prompt.ObjectText, TextTruncate = Enum.TextTruncate.AtEnd, Parent = group })
	-- (tapped on a touch screen only: with a mouse, a button under the locked cursor swallows the
	-- mouse's movement, and the view stops turning whenever you look straight at a prompt)
	local click = Ui.make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 5, Visible = TOUCH_ONLY, Active = TOUCH_ONLY, Parent = bb })
	click.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			prompt:InputHoldBegin()
		end
	end)
	click.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			prompt:InputHoldEnd()
		end
	end)
	local entry = { bb = bb, group = group, ring = ring, pop = pop, right = right, left = left, holding = false, start = 0, progress = 0, conns = {} }
	table.insert(entry.conns, prompt.PromptButtonHoldBegan:Connect(function()
		entry.holding = true
		entry.start = os.clock()
		Kit.sound("flame", nil, 0.12, 1.6)
	end))
	table.insert(entry.conns, prompt.PromptButtonHoldEnded:Connect(function()
		entry.holding = false
	end))
	table.insert(entry.conns, prompt.Triggered:Connect(function()
		entry.holding = false
		entry.progress = 1
		pop.Scale = 1.25
		Kit.tween(pop, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		ring.ImageColor3 = Color3.fromRGB(255, 220, 170)
		Kit.tween(ring, 0.5, { ImageColor3 = Color3.new(1, 1, 1) })
		Kit.sound("click", nil, 0.35, 0.8)
	end))
	prompts[prompt] = entry
	Kit.tween(appear, 0.22, { Scale = 0.78 }, Enum.EasingStyle.Back) -- (pass 19a: smaller, so passing through a street isn't a wall of labels)
end)

ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
	local entry = prompts[prompt]
	if not entry then
		return
	end
	prompts[prompt] = nil
	for _, c in entry.conns do
		c:Disconnect()
	end
	entry.bb:Destroy()
end)

local function tickPrompts(dt: number)
	for prompt, entry in prompts do
		local goal = 0
		if entry.holding and prompt.HoldDuration > 0 then
			goal = math.min(1, (os.clock() - entry.start) / prompt.HoldDuration)
			entry.progress = goal
		else
			entry.progress = math.max(0, entry.progress - dt * 3)
		end
		local a = entry.progress * 360
		entry.right.Rotation = math.clamp(a, 0, 180)
		entry.left.Rotation = math.clamp(a - 360, -180, 0)
	end
end

----- Every frame -----
local enemyScan = 0

require(script.Parent.Perf).hook("Hud", RunService.RenderStepped, function(dt)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local alive = humanoid ~= nil and humanoid.Health > 0
	local downed = character ~= nil and character:GetAttribute("Downed") == true
	local life = if humanoid then math.clamp(humanoid.Health / math.max(1, humanoid.MaxHealth), 0, 1) else 1
	if downed then
		life = 0
	end
	tickPrompts(dt)
	crosshair.Visible = CameraRig.engaged() and CameraRig.lockTarget == nil

	-- the vignette: a steady red that deepens as you near death, and holds while you're down (the user
	-- found the pulsing overwhelming); eased toward, so nothing in it blinks
	local low = if alive then 1 - life else 0
	local steady = if low > 0.6 then (low - 0.6) / 0.4 * 0.55 else 0
	if downUntil then
		local left = math.max(0, downUntil - workspace:GetServerTimeNow())
		downClock.Text = `Bleeding out  ·  {math.ceil(left)}`
		steady = math.max(steady, 0.7)
	end
	bleed = math.max(0, bleed - dt * 0.6)
	local strength = math.clamp(math.max(bleed, steady), 0, 1)
	shownRed += (strength - shownRed) * math.min(1, dt * 3)
	for i, f in vignette do
		local age = os.clock() - edgeT[i]
		local k = 0.6 * (if age < 0.08 then age / 0.08 elseif age < 0.6 then 1 - (age - 0.08) / 0.52 else 0)
		-- (the pulse's colour only as far as it drives the edge: over a deep red it blends in, it doesn't flip)
		local base = shownRed * 0.75
		f.BackgroundColor3 = C.BLOOD:Lerp(edgeColor[i], if k > 0 then k / math.max(k, base) else 0)
		f.BackgroundTransparency = 1 - math.max(base, k)
	end

	-- the Champion: its banner burns from the far end, its guard glows in the chains
	if bossModel then
		local bh = bossModel:FindFirstChildOfClass("Humanoid")
		local frac = if bossModel.Parent and bh then math.clamp(bh.Health / bh.MaxHealth, 0, 1) else 0
		bossShown += (frac - bossShown) * math.min(1, dt * 10)
		local w = BOSS_W * bossShown
		bossCloth.Size = UDim2.fromOffset(w, BOSS_H)
		bossCloth.ImageRectSize = Vector2.new(1024 * bossShown, 128)
		bossClip.Size = UDim2.fromOffset(w, BOSS_H)
		bossEdge.Visible = bossShown < 0.995
		bossEdge.Position = UDim2.fromOffset(20 + w - 1.6, 24 + BOSS_H / 2)
		local p = (bossModel:GetAttribute("Posture") or 0) / (bossModel:GetAttribute("MaxPosture") or 1)
		for _, ch in bossChains do
			ch.ImageColor3 = if bossModel:GetAttribute("Broken") then Color3.new(1, 1, 1) else Color3.new(1, 1, 1):Lerp(EMBER_HOT, math.clamp(p, 0, 1))
		end
	end

	-- enemies
	local now = os.clock()
	if now - enemyScan > 0.25 then
		enemyScan = now
		for _, model in CollectionService:GetTagged("DemoEnemy") do
			if not enemyBars[model] and not CollectionService:HasTag(model, "DemoBoss") then
				enemyBar(model)
			end
		end
	end
	for model, entry in enemyBars do
		if not model.Parent or model:GetAttribute("Dead") then
			entry.bb:Destroy()
			enemyBars[model] = nil
			continue
		end
		local posture = (model:GetAttribute("Posture") or 0) / (model:GetAttribute("MaxPosture") or 1)
		local hum = model:FindFirstChildOfClass("Humanoid")
		local hurt = hum and hum.Health < hum.MaxHealth
		local locked = CameraRig.lockTarget == model
		local show = not model:GetAttribute("Dormant") and not model:GetAttribute("Downed") and (locked or posture > 0.02 or (lastHit[model] and now - lastHit[model] < 6) or hurt)
		entry.bb.Enabled = show == true and gui.Enabled
		if show then
			local frac = if hum then math.clamp(hum.Health / hum.MaxHealth, 0, 1) else 1
			entry.shown += (frac - entry.shown) * math.min(1, dt * 12)
			entry.cloth.Size = UDim2.fromScale(0.9, 0.92 * entry.shown)
			entry.cloth.ImageRectSize = Vector2.new(128, 256 * entry.shown)
			entry.cloth.Visible = entry.hasHealth
			entry.burn.Visible = entry.hasHealth and entry.shown < 0.99
			entry.burn.Position = UDim2.fromScale(0.05, 0.03 + 0.92 * entry.shown - 0.063)
			entry.name.Visible = locked
			entry.pole.ImageColor3 = if model:GetAttribute("Broken") then Color3.new(1, 1, 1) else Color3.new(1, 1, 1):Lerp(EMBER_HOT, math.clamp(posture, 0, 1))
		end
	end

	local target = CameraRig.lockTarget
	lockMark.Adornee = target and target:FindFirstChild("HumanoidRootPart")
	lockMark.Enabled = lockMark.Adornee ~= nil and gui.Enabled
	local rip = Hud.riposteTarget
	riposteCue.Adornee = rip and rip:FindFirstChild("HumanoidRootPart")
	riposteCue.Enabled = riposteCue.Adornee ~= nil and gui.Enabled
end)

return Hud
