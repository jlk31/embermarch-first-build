--!nonstrict
-- Ui
-- Shared look and helpers: palette, fonts, instance builder, sounds.
-- Two looks: the parchment-and-ink of the world UI, and the amber Lantern hologram.
-- (Copied from oldwork's StarterPlayerScripts.ThornmarchClient.Ui, the only piece of that folder Kit needs.)

local SoundService = game:GetService("SoundService")
local Players = game:GetService("Players")

local Ui = {}

Ui.AMBER = Color3.fromRGB(255, 184, 96)
Ui.AMBER_SOFT = Color3.fromRGB(255, 214, 150)
Ui.AMBER_DIM = Color3.fromRGB(176, 112, 48)
Ui.EMBER = Color3.fromRGB(24, 13, 4)
Ui.INK = Color3.fromRGB(18, 14, 10)
Ui.PARCHMENT = Color3.fromRGB(234, 220, 190)
Ui.PARCHMENT_DIM = Color3.fromRGB(176, 162, 134)
Ui.BLOOD = Color3.fromRGB(196, 58, 46)

Ui.TITLE = Enum.Font.Fondamento
Ui.SERIF = Enum.Font.Merriweather
Ui.SERIF_BOLD = Enum.Font.Garamond

-- Pro Sound Effects (free in any experience) and Studio built-ins
Ui.SOUNDS = {
	rain = "rbxassetid://9112854469",
	storm = "rbxassetid://9120018695",
	thunder = "rbxassetid://4961240438",
	bell = "rbxassetid://9113804436",
	wind = "rbxassetid://9125742262",
	birds = "rbxassetid://9112835068",
	crickets = "rbxassetid://9112764040",
	holoOpen = "rbxassetid://9125646918",
	holoClose = "rbxassetid://9125646705",
	click = "rbxasset://sounds/clickfast.wav",
}

function Ui.make(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className)
	local parent = nil
	for key, value in props or {} do
		if key == "Parent" then
			parent = value
		else
			(inst :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Ui.corner(radius: number?): UICorner
	return Ui.make("UICorner", { CornerRadius = UDim.new(0, radius or 6) })
end

function Ui.stroke(color: Color3, thickness: number?, transparency: number?): UIStroke
	return Ui.make("UIStroke", { Color = color, Thickness = thickness or 1, Transparency = transparency or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function Ui.padding(px: number): UIPadding
	local u = UDim.new(0, px)
	return Ui.make("UIPadding", { PaddingLeft = u, PaddingRight = u, PaddingTop = u, PaddingBottom = u })
end

function Ui.text(props: { [string]: any }): TextLabel
	local defaults = {
		BackgroundTransparency = 1,
		Font = Ui.SERIF,
		TextColor3 = Ui.PARCHMENT,
		TextSize = 18,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	}
	for key, value in props do
		defaults[key] = value
	end
	local className = defaults.ClassName or "TextLabel"
	defaults.ClassName = nil
	return Ui.make(className, defaults)
end

function Ui.screen(name: string, order: number?): ScreenGui
	return Ui.make("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = order or 0,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
end

local cache: { [string]: Sound } = {}
function Ui.sound(name: string, volume: number?, looped: boolean?): Sound
	local key = name .. (if looped then ":loop" else "")
	local s = cache[key]
	if not s then
		s = Instance.new("Sound")
		s.SoundId = Ui.SOUNDS[name] or name
		s.Volume = volume or 0.5
		s.Looped = looped == true
		s.Parent = SoundService
		cache[key] = s
	end
	return s
end

function Ui.play(name: string, volume: number?)
	local s = Ui.sound(name, volume)
	if volume then
		s.Volume = volume
	end
	s:Play()
end

-- Thin decorative rule with diamond ends, used on title cards
function Ui.rule(parent: Instance, position: UDim2, width: number, color: Color3?): Frame
	local holder = Ui.make("Frame", { Size = UDim2.fromOffset(width, 9), Position = position, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Parent = parent })
	Ui.make("Frame", { Size = UDim2.new(1, -18, 0, 1), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = color or Ui.PARCHMENT, BorderSizePixel = 0, Parent = holder })
	for _, x in { 0, 1 } do
		Ui.make("Frame", { Size = UDim2.fromOffset(7, 7), Position = UDim2.fromScale(x, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, BackgroundColor3 = color or Ui.PARCHMENT, BorderSizePixel = 0, Parent = holder })
	end
	return holder
end

return Ui
