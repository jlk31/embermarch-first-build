--!nonstrict
-- Cloth
-- The game's GUI kit, in a grim manner: near-black panels, faded brass hairlines with small ornaments,
-- bone-white serif words, nothing bright and nothing that bounces. Everything on the screen is cut from it:
--   Cloth.panel    a dark panel with a double brass hairline and ornamented corners (nine-sliced)
--   Cloth.plate    a dark strip with a hairline (a key, a name, a button's face)
--   Cloth.rule     a brass line fading at both ends, an ornament at its middle
--   Cloth.band     a soft dark band behind words (subtitles)
--   Cloth.mark     a small brass diamond (a bullet, a marker)
--   Cloth.bar      a thin bar: dark backing, a tinted fill, a pale trail of what was just lost
--   Cloth.title / Cloth.body / Cloth.button   words in bone, in grey, on a dark strip
--   Cloth.note     a passing word at the top of the screen: words over a brass rule, in and out
-- Container: StarterPlayerScripts.DemoClient (painted by scratchpad/ui/gui/paint_grim.py)

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local Kit = require(script.Parent.Kit)
local Ui = Kit.Ui

local Cloth = {}

Cloth.ART = {
	panel = "rbxassetid://138127314261280", -- 256, sliced at 48
	button = "rbxassetid://103601492909466", -- 128x40, sliced at 14
	rule = "rbxassetid://86985165109257", -- 512x24, sliced 160..352
	cap = "rbxassetid://130811608751675", -- 64x24
	bar = "rbxassetid://86887943223629", -- 256x14, sliced 8..248
	fill = "rbxassetid://116899754693154", -- 256x10, tiles
	mark = "rbxassetid://98339012033816",
	seal = "rbxassetid://85261521416602",
}
Cloth.BRASS = Color3.fromRGB(168, 146, 96)
Cloth.BRASS_DIM = Color3.fromRGB(112, 98, 66)
Cloth.BONE = Color3.fromRGB(216, 208, 192)
Cloth.ASH = Color3.fromRGB(140, 134, 124)
Cloth.SHADOW = Color3.fromRGB(0, 0, 0)
-- (the old names, kept for anything that still says them)
Cloth.THREAD, Cloth.THREAD_DIM, Cloth.CREAM = Cloth.BRASS, Cloth.BRASS_DIM, Cloth.BONE
Cloth.OX, Cloth.WAX, Cloth.IRON_INK = Color3.fromRGB(40, 36, 36), Color3.fromRGB(130, 40, 40), Color3.fromRGB(14, 13, 14)

local function merge(a, b)
	local out = table.clone(a)
	for k, v in b or {} do
		out[k] = v
	end
	return out
end

function Cloth.panel(parent: Instance, props: { [string]: any }?): ImageLabel
	return Ui.make("ImageLabel", merge({ Image = Cloth.ART.panel, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(48, 48, 208, 208), SliceScale = 0.6, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = parent }, props))
end

function Cloth.plate(parent: Instance, props: { [string]: any }?): ImageLabel
	return Ui.make("ImageLabel", merge({ Image = Cloth.ART.button, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(14, 14, 114, 26), SliceScale = 0.6, BackgroundTransparency = 1, Parent = parent }, props))
end

function Cloth.rule(parent: Instance, props: { [string]: any }?): ImageLabel
	return Ui.make("ImageLabel", merge({ Image = Cloth.ART.rule, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(160, 0, 352, 24), SliceScale = 0.7, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), Parent = parent }, props))
end

-- a soft dark band behind words, fading out at both ends
function Cloth.band(parent: Instance, props: { [string]: any }?): Frame
	local f = Ui.make("Frame", merge({ BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.42, BorderSizePixel = 0, Parent = parent }, props))
	Ui.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.18, 0), NumberSequenceKeypoint.new(0.82, 0), NumberSequenceKeypoint.new(1, 1) }), Parent = f })
	return f
end

function Cloth.mark(parent: Instance, size: number, props: { [string]: any }?): ImageLabel
	return Ui.make("ImageLabel", merge({ Image = Cloth.ART.mark, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent }, props))
end
Cloth.thorn = Cloth.mark

function Cloth.title(parent: Instance, props: { [string]: any }): TextLabel
	return Ui.text(merge({ Font = Ui.SERIF_BOLD, TextSize = 20, TextColor3 = Cloth.BONE, TextStrokeColor3 = Cloth.SHADOW, TextStrokeTransparency = 0.6, Parent = parent }, props))
end
function Cloth.body(parent: Instance, props: { [string]: any }): TextLabel
	return Ui.text(merge({ Font = Ui.SERIF, TextSize = 15, TextColor3 = Cloth.BONE, TextStrokeColor3 = Cloth.SHADOW, TextStrokeTransparency = 0.7, Parent = parent }, props))
end

-- a button: words on a dark strip; the hairline brightens under the mouse
function Cloth.button(parent: Instance, text: string, props: { [string]: any }?): TextButton
	local b = Ui.make("TextButton", merge({ Size = UDim2.fromOffset(150, 32), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = parent }, props))
	local plate = Cloth.plate(b, { Size = UDim2.fromScale(1, 1), ZIndex = b.ZIndex })
	local label = Ui.text({ Size = UDim2.fromScale(1, 1), Font = Ui.SERIF_BOLD, TextSize = 15, TextColor3 = (props and props.TextColor3) or Cloth.BONE, Text = text, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = b.ZIndex + 1, Parent = b })
	b.MouseEnter:Connect(function()
		Kit.tween(plate, 0.12, { ImageColor3 = Color3.fromRGB(255, 240, 210) })
		Kit.tween(label, 0.12, { TextColor3 = Color3.new(1, 1, 1) })
	end)
	b.MouseLeave:Connect(function()
		Kit.tween(plate, 0.25, { ImageColor3 = Color3.new(1, 1, 1) })
		Kit.tween(label, 0.25, { TextColor3 = (props and props.TextColor3) or Cloth.BONE })
	end)
	b.Changed:Connect(function(prop)
		if prop == "Text" and b.Text ~= "" then
			label.Text = b.Text
			b.Text = ""
		end
	end)
	return b
end

-- a thin bar: dark backing with a hairline, the fill tinted, and a pale trail that lingers a moment where
-- the fill was (what was just lost)
function Cloth.bar(parent: Instance, width: number, color: Color3, props: { [string]: any }?)
	local back = Ui.make("ImageLabel", merge({ Image = Cloth.ART.bar, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(8, 0, 248, 14), SliceScale = 0.7, Size = UDim2.fromOffset(width, 10), BackgroundTransparency = 1, Parent = parent }, props))
	local trail = Ui.make("ImageLabel", { Image = Cloth.ART.fill, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(256, 6), Size = UDim2.new(1, -4, 0, 6), Position = UDim2.fromOffset(2, 2), ImageColor3 = Color3.fromRGB(196, 180, 140), ImageTransparency = 0.35, BackgroundTransparency = 1, ZIndex = back.ZIndex + 1, Parent = back })
	local fill = Ui.make("ImageLabel", { Image = Cloth.ART.fill, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(256, 6), Size = UDim2.new(1, -4, 0, 6), Position = UDim2.fromOffset(2, 2), ImageColor3 = color, BackgroundTransparency = 1, ZIndex = back.ZIndex + 2, Parent = back })
	local bar = { back = back, fill = fill, trail = trail, shown = 1, trailShown = 1, color = color }
	-- set(frac, dt): the fill follows at once when losing, slowly when gaining; the trail follows late
	function bar.set(frac: number, dt: number)
		frac = math.clamp(frac, 0, 1)
		if frac < bar.shown then
			bar.shown = frac
		else
			bar.shown += (frac - bar.shown) * math.min(1, dt * 6)
		end
		if bar.trailShown > bar.shown then
			bar.trailShown = math.max(bar.shown, bar.trailShown - dt * 0.45)
		else
			bar.trailShown = bar.shown
		end
		fill.Size = UDim2.new(bar.shown, -4 * bar.shown, 0, 6)
		trail.Size = UDim2.new(bar.trailShown, -4 * bar.trailShown, 0, 6)
	end
	return bar
end

function Cloth.sway(_obj: GuiObject, _amp: number?, _speed: number?) -- (nothing here moves in a draught)
end

----- a passing word -----
-- Words appear at the top of the screen over a brass rule, hold, and fade. A note that comes while one
-- is up takes its place in place (no blink). Below the boss banner while it is up; none while you are down.
local player = Players.LocalPlayer
local noteGui = Ui.screen("DemoNotes", 29)
local noteGroup = Ui.make("CanvasGroup", { Size = UDim2.fromOffset(720, 60), Position = UDim2.new(0.5, 0, 0, 84), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, GroupTransparency = 1, Parent = noteGui })
-- (a soft dark backing: pale words over a Wall's fire or ivory arches could not be read)
local noteBack = Ui.make("Frame", { Size = UDim2.new(0, 300, 0, 34), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.fromRGB(10, 10, 14), BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 0, Parent = noteGroup })
Ui.make("UICorner", { CornerRadius = UDim.new(0, 6), Parent = noteBack })
local noteText = Cloth.body(noteGroup, { Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 0), Font = Ui.SERIF, TextSize = 18, TextColor3 = Cloth.BONE, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, TextWrapped = true, TextStrokeTransparency = 0.5, Text = "" })
local noteRule = Cloth.rule(noteGroup, { Size = UDim2.new(0, 360, 0, 14), Position = UDim2.new(0.5, 0, 0, 38), AnchorPoint = Vector2.new(0.5, 0) })
local noteScale = Ui.make("UIScale", { Parent = noteGroup })
local function refitNote()
	local v = workspace.CurrentCamera.ViewportSize
	noteScale.Scale = math.min(math.clamp(v.Y / 820, 0.85, 1.2), (v.X - 16) / 720) -- (720: the group, whole in a narrow window)
end
refitNote()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refitNote)
local noteToken = 0
function Cloth.note(text: string, color: Color3?, seconds: number?)
	local me = player.Character
	if me and me:GetAttribute("Downed") then
		return
	end
	noteToken += 1
	local token = noteToken
	noteText.Text = text
	noteText.TextColor3 = color or Cloth.BONE
	local measured = TextService:GetTextSize(text, 18, Ui.SERIF, Vector2.new(700, 200))
	noteRule.Size = UDim2.new(0, math.clamp(measured.X + 120, 260, 720), 0, 14)
	local tall = math.max(34, measured.Y + 8) -- (a long note wraps: the words, the rule under them and the group grow with it)
	noteBack.Size = UDim2.new(0, math.clamp(measured.X + 40, 120, 720), 0, tall)
	noteText.Size = UDim2.new(1, 0, 0, tall)
	noteRule.Position = UDim2.new(0.5, 0, 0, tall + 4)
	noteGroup.Size = UDim2.fromOffset(720, tall + 26)
	noteGroup.Position = UDim2.new(0.5, 0, 0, if player:GetAttribute("BossUp") then 150 else 84)
	if noteGroup.GroupTransparency > 0.5 then
		noteGroup.GroupTransparency = 1
	end
	Kit.tween(noteGroup, 0.6, { GroupTransparency = 0 }) -- (also stops a fade-out under the new words)
	task.delay(seconds or (4.5 + #text * 0.03), function()
		if token == noteToken then
			Kit.tween(noteGroup, 0.9, { GroupTransparency = 1 })
		end
	end)
end

task.spawn(function()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("DemoHud", 30)
	if hud then
		hud:GetPropertyChangedSignal("Enabled"):Connect(function()
			noteGui.Enabled = hud.Enabled
		end)
		noteGui.Enabled = hud.Enabled
	end
end)

return Cloth
