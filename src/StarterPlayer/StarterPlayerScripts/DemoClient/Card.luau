--!nonstrict
-- Card
-- The technique card (progression_plan 2.9, 7.6): one card style for every ability in the game. Built from Frames,
-- gradients and strokes only (no uploaded art), in the loading screen's hand: Fondamento titles, Merriweather body,
-- brass and bone on ink.
--   local frame = Card.new(def, opts)      a Frame, 340x580 design px (Card.SIZE), scaled by opts.scale
--   Card.update(frame, patch)              merge into def; insight alone tweens the bar, anything else rebuilds
--   Card.hover(frame, on)                  lift and glow (wired to the card's own button already)
--   Card.reveal(frame, delay?)             the "new card" moment: out of the dark, a flash, settle
--   Card.fromThorn(id, { star, nature })   a def from ReplicatedStorage.Demo.Thorn
--   Card.fromArt(id)                       a def from DemoConfig.ARTS
--   Card.fromTech(id) / fromLink(link, timing, name, i) / fromGraft(key, host) / fromEcho(key) / fromWall(key, room)
--                                          sword techniques, Form Ledger links, grafts, the Echo, a Wall's tells: each
--                                          from the table the server plays (SwordPath.N, Rolls), words from CardText
-- def: { id, path = "thorn"|"sword"|"magic", name, kicker, attribute, type, effect, counter? (false: no band), pvp?, tier? (0-8),
--        key? (the keyboard key: a chip on the art window),
--        insight? (0-100: shows the Insight bar), state? ("grasped"|"unsteady"), caption?, form?, stats? { string },
--        motif? (a shape name: what the art window draws), accent? (Color3: a tier's colour on the glow and gems),
--        labels? { string, string } (the two boxes' names, else Attribute and Type) }
-- opts: { scale?, onActivate?(def), selectable? }
-- Container: StarterPlayer.StarterPlayerScripts.DemoClient

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local Thorn = require(Demo:WaitForChild("Thorn"))
local DemoConfig = require(Demo:WaitForChild("DemoConfig"))
local CardText = require(Demo:WaitForChild("CardText"))
local SwordPath = require(Demo:WaitForChild("SwordPath"))
local Rolls = require(Demo:WaitForChild("Rolls"))
local Weave = require(Demo:WaitForChild("Weave"))
local Players = game:GetService("Players")

local Card = {}

local W, H = 340, 580
local FY, FB = 30, 550 -- the frame's top and bottom (the crest and the plaque hang over them)
Card.SIZE = Vector2.new(W, H)

local TITLE = Font.fromEnum(Enum.Font.Fondamento)
local BODY = Font.fromEnum(Enum.Font.Merriweather)
local BOLD = Font.new(BODY.Family, Enum.FontWeight.Bold)
local ITALIC = Font.new(BODY.Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic)
local GLOW = "rbxassetid://109937142716352" -- the Veil's soft round light
local INK = Color3.fromRGB(8, 7, 10)
local GREY = Color3.fromRGB(150, 148, 144)

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- progression_plan 7.6: sword steel and ember, magic pale page and sun gold, thorn bark and red
Card.THEMES = {
	thorn = {
		hi = rgb(176, 128, 96), mid = rgb(104, 70, 54), lo = rgb(40, 27, 23), accent = Thorn.PALETTE.vein, gem = Thorn.PALETTE.bloom,
		panel = rgb(22, 15, 14), panel2 = rgb(40, 26, 23), text = rgb(232, 218, 202), label = rgb(206, 146, 112),
		titleA = rgb(255, 214, 178), titleB = rgb(222, 112, 70), sky = { rgb(26, 12, 12), rgb(70, 22, 18), rgb(170, 62, 30) },
		band = rgb(96, 20, 22), glyph = "thorn",
	},
	sword = {
		hi = rgb(222, 226, 234), mid = rgb(130, 136, 148), lo = rgb(46, 50, 58), accent = rgb(255, 140, 60), gem = rgb(232, 96, 36),
		panel = rgb(16, 17, 21), panel2 = rgb(30, 32, 38), text = rgb(228, 230, 234), label = rgb(176, 182, 196),
		titleA = rgb(255, 255, 255), titleB = rgb(176, 186, 204), sky = { rgb(16, 20, 30), rgb(40, 34, 40), rgb(176, 84, 36) },
		band = rgb(92, 34, 18), glyph = "sword",
	},
	magic = {
		hi = rgb(255, 228, 156), mid = rgb(198, 152, 72), lo = rgb(98, 66, 26), accent = rgb(255, 196, 70), gem = rgb(214, 84, 40),
		panel = rgb(226, 214, 186), panel2 = rgb(238, 228, 204), text = rgb(56, 40, 26), label = rgb(140, 96, 36),
		titleA = rgb(150, 98, 24), titleB = rgb(84, 52, 16), sky = { rgb(48, 34, 56), rgb(150, 92, 80), rgb(250, 190, 96) },
		band = rgb(118, 30, 24), glyph = "sun",
	},
}

local NUMERAL = { [0] = "0", "I", "II", "III", "IV", "V", "VI", "VII", "VIII" }
local cards = setmetatable({}, { __mode = "k" }) -- frame -> { def, opts, refs }

----- building blocks -----
local z = 0
local function make(class, props)
	local inst = Instance.new(class)
	if inst:IsA("GuiObject") then
		z += 1
		inst.ZIndex = z -- later is on top: under Sibling, ZIndex only orders siblings, so one counter serves all
		inst.BorderSizePixel = 0
	end
	for k, v in props do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	inst.Parent = props.Parent
	return inst
end
local function box(parent, x, y, w, h, color, alpha, props)
	local p = props or {}
	p.Position = UDim2.fromOffset(x, y)
	p.Size = UDim2.fromOffset(w, h)
	p.BackgroundColor3 = color
	p.BackgroundTransparency = alpha or 0
	p.Parent = parent
	return make("Frame", p)
end
-- a frame centred on x, y
local function at(parent, x, y, w, h, color, alpha, rot)
	return box(parent, x, y, w, h, color, alpha, { AnchorPoint = Vector2.new(0.5, 0.5), Rotation = rot or 0 })
end
local function corner(f, r)
	make("UICorner", { CornerRadius = if r and r < 0 then UDim.new(1, 0) else UDim.new(0, r or 4), Parent = f })
	return f
end
local function stroke(f, color, thick, alpha)
	return make("UIStroke", { Color = color, Thickness = thick or 1, Transparency = alpha or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = f })
end
local function seq(...)
	local pts = { ... }
	local keys = {}
	for i = 1, #pts, 2 do
		table.insert(keys, ColorSequenceKeypoint.new(pts[i], pts[i + 1]))
	end
	return ColorSequence.new(keys)
end
local function nseq(...)
	local pts = { ... }
	local keys = {}
	for i = 1, #pts, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(pts[i], pts[i + 1]))
	end
	return NumberSequence.new(keys)
end
local function gradient(f, color, rot, alpha)
	return make("UIGradient", { Color = color or seq(0, Color3.new(1, 1, 1), 1, Color3.new(1, 1, 1)), Rotation = rot or 90, Transparency = alpha, Parent = f })
end
-- brushed metal: light, dark, a glint, dark
local function metal(f, t, rot)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	gradient(f, seq(0, t.hi, 0.22, t.mid, 0.45, t.lo, 0.62, t.hi, 0.8, t.mid, 1, t.lo), rot or 80)
	return f
end
local function text(parent, x, y, w, h, str, font, size, color, props)
	local p = props or {}
	p.Position = UDim2.fromOffset(x, y)
	p.Size = UDim2.fromOffset(w, h)
	p.BackgroundTransparency = 1
	p.Text = str
	p.FontFace = font
	p.TextColor3 = color
	p.Parent = parent
	p.TextSize = size
	local label = make("TextLabel", p)
	if p.TextScaled then
		-- (the floor is low: a card shown small, at opts.scale under 1, must shrink its words, not spill them out of the box)
		make("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = math.max(5, math.floor(size * 0.4)), Parent = label })
	end
	return label
end
local function spaced(s)
	local out = {}
	for _, c in utf8.codes(string.upper(s)) do -- (by codepoint: a · is two bytes)
		table.insert(out, utf8.char(c))
	end
	return table.concat(out, " ")
end
local function glow(parent, x, y, s, color, alpha)
	return make("ImageLabel", { Image = GLOW, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(s, s), ImageColor3 = color, ImageTransparency = alpha, BackgroundTransparency = 1, Parent = parent })
end
-- a soft streak from x0,y0 to x1,y1, bright at the head
local function streak(parent, x0, y0, x1, y1, thick, color, alpha)
	local dx, dy = x1 - x0, y1 - y0
	local f = at(parent, (x0 + x1) / 2, (y0 + y1) / 2, math.sqrt(dx * dx + dy * dy), thick, color, alpha or 0, math.deg(math.atan2(dy, dx)))
	gradient(f, nil, 0, nseq(0, 1, 0.7, 0.35, 1, 0))
	corner(f, -1)
	return f
end
local function diamond(parent, x, y, s, color, alpha)
	return at(parent, x, y, s, s, color, alpha, 45)
end
local function ring(parent, x, y, w, h, color, thick, alpha)
	local f = at(parent, x, y, w, h, color, 1)
	corner(f, -1)
	stroke(f, color, thick or 1, alpha or 0)
	return f
end

----- the crest's glyph (one per path) -----
local function glyph(parent, cx, cy, t)
	if t.glyph == "thorn" then
		local stem = at(parent, cx, cy + 2, 4, 30, t.hi, 0, 14)
		corner(stem, 2)
		for i, k in { { -7, -6 }, { 6, 2 }, { -5, 10 } } do
			diamond(parent, cx + k[1] + (if i == 2 then 1 else 0), cy + k[2], 7, t.hi)
		end
		local bud = at(parent, cx + 4, cy - 13, 10, 10, t.gem)
		corner(bud, -1)
		stroke(bud, t.hi, 1)
	elseif t.glyph == "sword" then
		local blade = at(parent, cx, cy - 3, 5, 26, t.hi)
		gradient(blade, seq(0, Color3.new(1, 1, 1), 1, t.mid), 0)
		diamond(parent, cx, cy - 16, 5, t.hi)
		at(parent, cx, cy + 10, 20, 3, t.accent)
		at(parent, cx, cy + 14, 3, 6, t.mid)
		corner(at(parent, cx, cy + 18, 6, 6, t.accent), -1)
	else
		for i = 0, 3 do
			at(parent, cx, cy, 2, 32, t.accent, 0.1, i * 45)
		end
		local sun = at(parent, cx, cy, 16, 16, t.accent)
		corner(sun, -1)
		stroke(sun, t.hi, 1.5)
	end
end

----- the art window: a little scene drawn from the power's shape -----
local MOTIF = {
	lash = "line", coil = "line", strangle = "line", crescent = "arc", wave = "arc", cone = "arc", beam = "line",
	volley = "fan", spear = "rise", snare = "rise", quake = "rise", mine = "rise", grab = "rise",
	nova = "ring", storm = "storm", ring = "ring", ward = "ring", sigil = "ring",
	mend = "heal", bloom = "heal", graft = "heal", tether = "heal",
	guard = "wall", mantle = "veil", buff = "edge", dash = "move", agility = "move",
}
local function scene(art, def, t, rng)
	local AW, AH = 288, 134
	local hz = 102 -- the horizon
	local a, hot = t.accent, t.accent:Lerp(Color3.new(1, 1, 1), 0.55)
	glow(art, AW * 0.72, hz - 6, 260, t.sky[3], 0.35)
	glow(art, AW * 0.2, 30, 200, t.sky[2], 0.55)
	-- far hills
	local h1 = box(art, -40, hz - 6, 220, 90, t.lo:Lerp(INK, 0.55), 0)
	corner(h1, -1)
	local h2 = box(art, 140, hz - 2, 220, 90, t.lo:Lerp(INK, 0.7), 0)
	corner(h2, -1)
	box(art, 0, hz + 10, AW, AH - hz - 10, INK, 0.1)
	local m = MOTIF[def.motif or ""] or "line"
	if m == "line" then
		local x0, y0, x1, y1 = 34, hz + 8, 250, 30
		streak(art, x0, y0, x1, y1, 7, a, 0.1)
		streak(art, x0, y0, x1, y1, 2, Color3.new(1, 1, 1), 0)
		for i = 1, 5 do
			local k = i / 6
			ring(art, x0 + (x1 - x0) * k, y0 + (y1 - y0) * k, 8 + i, 22 + i * 3, hot, 1, 0.15 + (5 - i) * 0.1).Rotation = -22
		end
		for i = 1, 7 do
			local k = i / 8
			diamond(art, x0 + (x1 - x0) * k + rng:NextInteger(-4, 4), y0 + (y1 - y0) * k + (if i % 2 == 0 then 7 else -7), 5, t.hi, 0.2)
		end
		glow(art, x1, y1, 70, hot, 0)
		glow(art, x0, y0, 40, Color3.new(1, 1, 1), 0.2)
	elseif m == "arc" then
		for i = 0, 2 do
			local r = 120 - i * 26
			local f = ring(art, AW / 2, hz + 10, r * 2, r, if i == 0 then Color3.new(1, 1, 1) else hot, 5 - i * 1.5, i * 0.2)
			gradient(f:FindFirstChildOfClass("UIStroke"), nil, 0, nseq(0, 1, 0.12, 0.5, 0.5, 0, 0.88, 0.5, 1, 1))
			glow(art, AW / 2 + (i - 1) * 70, hz + 10 - r / 2 + 6, 46, hot, 0.3)
		end
		glow(art, AW / 2, hz - 50, 90, hot, 0.1)
	elseif m == "fan" then
		for i = -2, 2 do
			local ang = math.rad(-18 + i * 9)
			streak(art, 30, hz - 10, 30 + math.cos(ang) * 240, hz - 10 + math.sin(ang) * 240, 3, hot, 0.05)
			glow(art, 30 + math.cos(ang) * 240, hz - 10 + math.sin(ang) * 240, 22, hot, 0.1)
		end
		glow(art, 30, hz - 10, 60, Color3.new(1, 1, 1), 0.3)
	elseif m == "rise" then
		ring(art, AW / 2, hz + 8, 200, 26, a, 1.5, 0.2)
		for i = 1, 9 do
			local x = 60 + (i - 1) * 21 + rng:NextInteger(-5, 5)
			local h = 30 + (5 - math.abs(5 - i)) * 14 + rng:NextInteger(-6, 6)
			local s = at(art, x, hz + 6 - h / 2, 6, h, t.hi:Lerp(a, 0.4), 0, rng:NextNumber(-14, 14))
			gradient(s, seq(0, hot, 1, t.lo), 90, nseq(0, 0, 1, 0.2))
			diamond(art, x, hz + 6 - h, 6, hot, 0.1).Rotation = 45 + s.Rotation
		end
		glow(art, AW / 2, hz, 160, a, 0.35)
	elseif m == "ring" or m == "storm" then
		for i = 0, 3 do
			ring(art, AW / 2, hz + 6 - i * (if m == "storm" then 22 else 0), 240 - i * 50, 34 - i * 6, if i == 0 then hot else a, 2, 0.1 + i * 0.15)
		end
		if m == "storm" then
			for i = 1, 6 do
				streak(art, AW / 2 + rng:NextInteger(-60, 60), hz, AW / 2 + rng:NextInteger(-30, 30), 20, 2, hot, 0.3)
			end
		end
		glow(art, AW / 2, hz - 10, 120, hot, 0.15)
		glow(art, AW / 2, hz - 4, 40, Color3.new(1, 1, 1), 0.1)
	elseif m == "heal" then
		glow(art, AW / 2, hz - 30, 180, hot, 0.25)
		for i = 1, 6 do
			local p = at(art, AW / 2 + math.cos(i) * 40, hz - 30 + math.sin(i) * 26, 14, 22, Color3.new(1, 1, 1), 0.15, i * 60)
			corner(p, -1)
			gradient(p, seq(0, Color3.new(1, 1, 1), 1, a), 90)
		end
		for i = 1, 14 do
			corner(at(art, rng:NextInteger(30, AW - 30), rng:NextInteger(14, hz), 4, 4, hot, rng:NextNumber(0, 0.5)), -1)
		end
	elseif m == "wall" then
		for i = 1, 11 do
			local x = 50 + i * 17
			local h = 66 + rng:NextInteger(-10, 14)
			local b = at(art, x, hz + 6 - h / 2, 9, h, t.mid, 0, rng:NextNumber(-6, 6))
			gradient(b, seq(0, t.hi, 1, t.lo), 0)
			corner(b, 3)
			diamond(art, x + 5, hz - h / 2, 5, a, 0.1)
		end
		glow(art, AW / 2, hz - 30, 200, a, 0.6)
	elseif m == "veil" then
		for i = 1, 16 do
			local l = at(art, rng:NextInteger(40, AW - 40), rng:NextInteger(20, hz), 14, 24, t.hi:Lerp(a, 0.3), rng:NextNumber(0.1, 0.6), rng:NextInteger(0, 180))
			corner(l, -1)
		end
		glow(art, AW / 2, hz - 30, 160, INK, 0.2)
	elseif m == "edge" then
		local b = at(art, AW / 2, hz - 44, 12, 110, Color3.new(1, 1, 1), 0, 8)
		gradient(b, seq(0, Color3.new(1, 1, 1), 0.6, hot, 1, t.mid), 90)
		for i = 1, 6 do
			streak(art, AW / 2, hz - 10 - i * 12, AW / 2 + (if i % 2 == 0 then 50 else -50), hz - 30 - i * 14, 2, a, 0.2)
		end
		glow(art, AW / 2, hz - 50, 150, a, 0.35)
	else -- move
		for i = 1, 6 do
			local y = 30 + i * 13
			streak(art, 30 + i * 8, y, 190 + i * 10, y - 10, 2 + (i % 2), if i % 2 == 0 then hot else a, 0.1 + i * 0.05)
		end
		ring(art, 236, 34, 22, 22, hot, 2, 0)
		glow(art, 236, 34, 70, hot, 0.15)
	end
	-- the window's own vignette
	gradient(box(art, 0, 0, AW, 40, INK, 0), nil, 90, nseq(0, 0.35, 1, 1))
	for _, side in { 0, 1 } do
		local f = box(art, if side == 0 then 0 else AW - 36, 0, 36, AH, INK, 0)
		gradient(f, nil, 0, if side == 0 then nseq(0, 0.3, 1, 1) else nseq(0, 1, 1, 0.3))
	end
end

----- cracks for an Unsteady frame -----
local function crack(face, x, y, rot, rng)
	local dark, lit = rgb(14, 9, 8), rgb(255, 240, 220)
	local px, py, a = x, y, rot
	for _ = 1, rng:NextInteger(3, 5) do
		local len = rng:NextInteger(5, 10)
		a += rng:NextNumber(-35, 35)
		local nx, ny = px + math.cos(math.rad(a)) * len, py + math.sin(math.rad(a)) * len
		at(face, (px + nx) / 2 + 0.8, (py + ny) / 2 + 0.8, len + 1, 1, lit, 0.55, a)
		at(face, (px + nx) / 2, (py + ny) / 2, len + 1, 1.5, dark, 0, a)
		if rng:NextNumber() < 0.4 then
			local ba = a + rng:NextNumber(-70, 70)
			at(face, nx + math.cos(math.rad(ba)) * 3.5, ny + math.sin(math.rad(ba)) * 3.5, 7, 1, dark, 0.1, ba)
		end
		px, py = nx, ny
	end
end

local function hash(s)
	local h = 5381
	for i = 1, #s do
		h = (h * 33 + string.byte(s, i)) % 2147483647
	end
	return h
end

----- the card -----
local function build(root, def, opts)
	local refs = {}
	z = 0
	local base = Card.THEMES[def.path or "thorn"] or Card.THEMES.thorn
	local unsteady = def.state == "unsteady"
	local t = table.clone(base)
	if def.accent then
		t.accent, t.gem = def.accent, def.accent
	end
	if unsteady then -- the metal goes cold and grey until it is Grasped
		for _, k in { "hi", "mid", "lo", "titleA", "titleB" } do
			t[k] = base[k]:Lerp(GREY:Lerp(base[k], 0.35), 0.6)
		end
	end
	local rng = Random.new(hash(def.id or def.name or "card"))
	local dark = t.panel.R + t.panel.G + t.panel.B < 1.2 -- a dark page (thorn, sword) or a pale one (magic)

	local face = make("Frame", { Name = "Face", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = root })
	refs.face = face
	refs.pop = make("UIScale", { Scale = 1, Parent = face })

	-- the aura behind: full when Grasped, a faint chill when Unsteady
	refs.aura = glow(face, W / 2, H / 2, 560, if unsteady then GREY else t.accent, if unsteady then 0.9 else 0.8)
	local shadow = box(face, 6, FY + 10, W - 12, FB - FY, INK, 0.45)
	corner(shadow, 14)

	-- the frame: brushed metal, a groove, a bevel, then the page
	local rim = box(face, 0, FY, W, FB - FY, t.mid)
	corner(rim, 12)
	metal(rim, t, 72)
	stroke(rim, rgb(8, 6, 6), 2)
	local groove = box(face, 6, FY + 6, W - 12, FB - FY - 12, t.lo, 1)
	corner(groove, 9)
	stroke(groove, t.lo, 2)
	local bevel = box(face, 9, FY + 9, W - 18, FB - FY - 18, t.lo, 1)
	corner(bevel, 8)
	stroke(bevel, t.hi, 1, 0.25)
	local page = box(face, 12, FY + 12, W - 24, FB - FY - 24, t.panel)
	corner(page, 6)
	stroke(page, rgb(6, 5, 5), 1.5, if dark then 0 else 0.4)
	gradient(page, seq(0, t.panel2, 0.35, t.panel, 0.75, t.panel, 1, t.panel2), 90)
	-- smoke in the page
	for i = 1, 4 do
		glow(face, rng:NextInteger(60, W - 60), FY + 60 + i * 110, rng:NextInteger(160, 240), if dark then t.accent else t.hi, if dark then 0.93 else 0.75)
	end
	local rail = box(face, 18, FY + 18, W - 36, FB - FY - 36, t.mid, 1)
	corner(rail, 4)
	stroke(rail, t.mid, 1, 0.55)

	-- studs down the rails, gems in the corners, a bracket on each corner
	for y = FY + 70, FB - 70, 46 do
		diamond(face, 4.5, y, 5, t.hi, 0.1)
		diamond(face, W - 4.5, y, 5, t.hi, 0.1)
	end
	for _, c in { { 12, FY + 12 }, { W - 12, FY + 12 }, { 12, FB - 12 }, { W - 12, FB - 12 } } do
		stroke(metal(diamond(face, c[1], c[2], 22, t.mid), t, 30), rgb(8, 6, 6), 1.5)
		local gem = at(face, c[1], c[2], 11, 11, t.gem)
		corner(gem, -1)
		stroke(gem, t.hi, 1)
		gradient(gem, seq(0, Color3.new(1, 1, 1), 0.4, t.gem, 1, t.gem:Lerp(INK, 0.6)), 45)
	end
	-- a flourish in each inner corner: a curl and two leaves (thorn: two thorns)
	for _, c in { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
		local ox, oy = if c[1] > 0 then 12 else W - 12, if c[2] > 0 then FY + 12 else FB - 12
		ring(face, ox + c[1] * 26, oy + c[2] * 12, 13, 13, t.hi, 1.5, 0.15)
		ring(face, ox + c[1] * 12, oy + c[2] * 26, 13, 13, t.hi, 1.5, 0.15)
		for i, p in { { 44, 9, 0 }, { 9, 44, 90 } } do
			local leaf = at(face, ox + c[1] * p[1], oy + c[2] * p[2], if t.glyph == "thorn" then 8 else 16, if t.glyph == "thorn" then 8 else 7, t.hi, 0.1, if t.glyph == "thorn" then 45 else p[3] + c[1] * c[2] * (if i == 1 then 18 else -18))
			if t.glyph ~= "thorn" then
				corner(leaf, -1)
			end
			gradient(leaf, seq(0, Color3.new(1, 1, 1), 1, t.mid), 90)
		end
	end
	-- the side scrolls (a ring and a bar at mid-height, after the concept's side ornaments)
	for _, x in { 6, W - 6 } do
		local s = ring(face, x, FY + (FB - FY) / 2, 16, 30, t.hi, 2, 0)
		s.BackgroundColor3 = t.lo
		s.BackgroundTransparency = 0
	end

	-- the crest: sunburst rays, a medallion, the path's glyph
	local cx, cy = W / 2, FY - 2
	for i = 0, 15 do
		local long = i % 2 == 0
		local L = if i == 0 then 64 elseif long then 50 else 36
		local r = at(face, cx, cy, if long then 3 else 2, L * 2, if long then t.hi else t.accent, 0, i * 22.5)
		gradient(r, nil, 90, nseq(0, 0, 0.42, 0.6, 0.5, 1, 1, 1))
	end
	-- wings along the top rail
	for _, s in { -1, 1 } do
		local wing = at(face, cx + s * 70, FY + 1, 84, 3, t.hi)
		gradient(wing, nil, 0, if s < 0 then nseq(0, 1, 1, 0) else nseq(0, 0, 1, 1))
		corner(at(face, cx + s * 112, FY + 1, 7, 7, t.hi, 0.2), -1)
	end
	local medal = at(face, cx, cy, 64, 64, t.mid)
	corner(medal, -1)
	metal(medal, t, 45)
	stroke(medal, rgb(8, 6, 6), 2)
	local inner = at(face, cx, cy, 48, 48, if dark then t.panel else t.lo:Lerp(INK, 0.5))
	corner(inner, -1)
	stroke(inner, t.hi, 1.2)
	gradient(inner, seq(0, t.panel2:Lerp(INK, 0.3), 1, INK), 90)
	glyph(face, cx, cy, t)
	refs.crest = medal

	-- Unsteady: the red tag
	if unsteady then
		local tag = at(face, cx, FY + 44, 104, 16, rgb(132, 26, 24))
		gradient(tag, seq(0, rgb(170, 40, 34), 1, rgb(96, 16, 16)), 90)
		stroke(tag, rgb(230, 150, 120), 1, 0.3)
		for _, s in { -1, 1 } do
			diamond(face, cx + s * 52, FY + 44, 11, rgb(110, 20, 20))
		end
		text(face, cx - 52, FY + 36, 104, 16, spaced("Unsteady"), BOLD, 9, rgb(255, 226, 210), { TextXAlignment = Enum.TextXAlignment.Center })
	end

	-- the kicker and the name
	local top = FY + (if unsteady then 56 else 46)
	text(face, 20, top, W - 40, 14, spaced(def.kicker or ""), BOLD, 9, t.label, { TextXAlignment = Enum.TextXAlignment.Center })
	local name = text(face, 24, top + 14, W - 48, 42, def.name or "", TITLE, 34, Color3.new(1, 1, 1), { TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center })
	gradient(name, seq(0, t.titleA, 1, t.titleB), 90)
	make("UIStroke", { Color = if dark then rgb(10, 6, 4) else rgb(255, 246, 226), Thickness = 1.2, Transparency = 0.35, Parent = name })
	local dy = top + 60
	for _, s in { -1, 1 } do
		local l = at(face, cx + s * 66, dy, 116, 1, t.hi)
		gradient(l, nil, 0, if s < 0 then nseq(0, 1, 1, 0.1) else nseq(0, 0.1, 1, 1))
	end
	diamond(face, cx, dy, 7, t.hi)
	diamond(face, cx, dy, 3, t.accent)

	-- the art window
	local ay = dy + 8
	local artBack = box(face, 24, ay - 2, W - 48, 138, rgb(8, 6, 6))
	corner(artBack, 14)
	metal(artBack, t, 100)
	local art = box(face, 26, ay, W - 52, 134, t.sky[1], 0, { ClipsDescendants = true })
	corner(art, 12)
	gradient(art, seq(0, t.sky[1], 0.55, t.sky[2], 1, t.sky[3]), 90)
	scene(art, def, t, rng)
	stroke(art, rgb(8, 6, 6), 1.5)
	-- the key, a chip in the window's top left (keyboard only: the game is PC)
	if def.key then
		local chip = text(face, 34, ay + 8, 0, 18, `  {def.key}  `, BOLD, 11, t.text, { AutomaticSize = Enum.AutomaticSize.X })
		chip.Name = "Key"
		chip.BackgroundColor3, chip.BackgroundTransparency = INK, 0.25
		corner(chip, 4)
		stroke(chip, t.hi, 1, 0.35)
	end

	-- Attribute and Type
	local by = ay + 142
	local names = def.labels or { "Attribute", "Type" }
	for i, pair in { { names[1], def.attribute or "\u{2014}" }, { names[2], def.type or "\u{2014}" } } do
		local x = if i == 1 then 22 else W / 2 + 4
		local b = box(face, x, by, W / 2 - 26, 44, t.panel2, if dark then 0.25 else 0.1)
		corner(b, 4)
		stroke(b, t.mid, 1, 0.3)
		text(face, x, by + 4, W / 2 - 26, 12, spaced(pair[1]), BOLD, 8, t.label, { TextXAlignment = Enum.TextXAlignment.Center })
		diamond(face, x + 14, by + 28, 6, t.accent)
		text(face, x + 24, by + 18, W / 2 - 56, 20, pair[2], BODY, 13, t.text, { TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left })
	end

	-- Effect
	local ey = by + 54
	local eff = box(face, 22, ey, W - 44, 88, t.panel2, if dark then 0.3 else 0.15)
	corner(eff, 4)
	stroke(eff, t.mid, 1, 0.3)
	local tab = box(face, 32, ey - 8, 62, 15, if dark then t.panel else t.panel2)
	corner(tab, 3)
	stroke(tab, t.mid, 1, 0.1)
	text(face, 32, ey - 8, 62, 15, spaced("Effect"), BOLD, 8, t.label, { TextXAlignment = Enum.TextXAlignment.Center })
	text(face, 32, ey + 10, W - 64, 74, def.effect or "", BODY, 13, t.text, { TextScaled = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, LineHeight = 1.05, RichText = true })

	-- Counter: a red band with pointed ends (counter = false: none, as on a path's altar card)
	local cy2 = ey + 112
	if def.counter ~= false then
		for _, x in { 32, W - 32 } do
			local d = diamond(face, x, cy2, 25, t.band)
			stroke(d, rgb(220, 110, 90), 1, 0.55)
		end
		local band = box(face, 32, cy2 - 18, W - 64, 36, t.band)
		gradient(band, seq(0, t.band:Lerp(INK, 0.4), 0.5, t.band, 1, t.band:Lerp(INK, 0.4)), 0)
		stroke(band, rgb(220, 110, 90), 1, 0.55)
		-- an eye, struck through (the concept's counter mark)
		ring(face, 46, cy2, 18, 10, rgb(255, 170, 140), 1.4, 0)
		corner(at(face, 46, cy2, 5, 5, rgb(255, 170, 140)), -1)
		at(face, 46, cy2, 22, 1.5, rgb(255, 170, 140), 0, -30)
		text(face, 58, cy2 - 7, 56, 14, spaced("Counter"), BOLD, 7, rgb(255, 170, 140), { TextXAlignment = Enum.TextXAlignment.Left })
		local counter = def.counter or "\u{2014}"
		text(face, 116, cy2 - 16, W - 116 - 34, 32, counter, BODY, 13, rgb(244, 230, 220), { TextScaled = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, RichText = true })
	end

	-- Insight (spells) or Form and the numbers (thorn, arts)
	local iy = cy2 + 26
	if type(def.insight) == "number" then
		local k = math.clamp(def.insight, 0, 100) / 100
		refs.insightLabel = text(face, 20, iy, W - 40, 12, "", BOLD, 9, t.label, { TextXAlignment = Enum.TextXAlignment.Center, RichText = true })
		local back = box(face, 70, iy + 16, 200, 7, INK)
		corner(back, 3)
		stroke(back, t.mid, 1, 0.2)
		local fill = box(face, 70, iy + 16, 200 * k, 7, Color3.new(1, 1, 1))
		corner(fill, 3)
		if unsteady then
			gradient(fill, seq(0, rgb(110, 20, 18), 1, rgb(230, 70, 50)), 0)
		else
			gradient(fill, seq(0, t.mid, 0.7, t.hi, 1, Color3.new(1, 1, 1)), 0)
		end
		for i = 1, 9 do
			box(face, 70 + i * 20, iy + 16, 1, 7, INK, 0.45)
		end
		refs.tip = diamond(face, 70 + 200 * k, iy + 19.5, 9, if unsteady then rgb(240, 90, 60) else Color3.new(1, 1, 1))
		refs.fill = fill
		local caption = (def.caption or (if unsteady then "Costs more Ember. May fizzle." else "Grasped: steady and cheap.")) .. (if def.pvp then `   PvP: {def.pvp}` else "")
		text(face, 20, iy + 26, W - 40, 14, caption, ITALIC, 10, if unsteady then (if dark then rgb(222, 120, 100) else rgb(150, 36, 28)) else t.label, { TextXAlignment = Enum.TextXAlignment.Center })
		refs.insightLabel.Text = `{spaced("Insight")}  <font color="#{t.text:ToHex()}">{math.floor(def.insight + 0.5)}</font> / 100`
	else
		-- the PvP line takes the Form row (the frame's corners crowd the row under the numbers); Form then leads the numbers
		local stats = def.stats
		if def.pvp then
			text(face, 24, iy, W - 48, 16, `PvP: {def.pvp}`, ITALIC, 13, rgb(232, 176, 160), { TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center }).Name = "Pvp"
			if def.form then
				stats = { `Form {def.form}`, table.unpack(stats or {}) }
			end
		elseif def.form then
			text(face, 20, iy + 2, W - 40, 12, spaced("Form") .. "   " .. string.upper(def.form), BOLD, 9, t.label, { TextXAlignment = Enum.TextXAlignment.Center })
		end
		if stats then
			text(face, 24, iy + 18, W - 48, 16, table.concat(stats, "   \u{00B7}   "), ITALIC, 11, t.text, { TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center })
		end
	end

	-- the tier plaque
	local px, py = W / 2, FB
	for _, s in { -1, 1 } do
		local wing = at(face, px + s * 82, py - 1, 90, 3, t.hi)
		gradient(wing, nil, 0, if s < 0 then nseq(0, 1, 1, 0) else nseq(0, 0, 1, 1))
	end
	for _, s in { -1, 1 } do
		stroke(metal(diamond(face, px + s * 34, py, 26, t.mid), t, 30), rgb(8, 6, 6), 1.5)
	end
	local plaque = at(face, px, py, 72, 36, t.mid)
	metal(plaque, t, 90)
	stroke(plaque, rgb(8, 6, 6), 1.5)
	local slot = at(face, px, py, 58, 26, INK)
	stroke(slot, t.hi, 1, 0.1)
	gradient(slot, seq(0, t.panel2:Lerp(INK, 0.4), 1, INK), 90)
	if type(def.tier) == "number" then
		local num = text(face, px - 29, py - 14, 58, 28, NUMERAL[math.clamp(math.floor(def.tier), 0, 8)], TITLE, 24, Color3.new(1, 1, 1), { TextXAlignment = Enum.TextXAlignment.Center })
		gradient(num, seq(0, base.titleA:Lerp(Color3.new(1, 1, 1), 0.3), 1, base.hi), 90)
	else
		diamond(face, px, py, 9, t.hi)
	end

	-- Unsteady: cracks across the frame, one into the window
	if unsteady then
		for _, c in { { 3, FY + 150, 0 }, { W - 3, FY + 330, 180 }, { W - 60, FY + 3, 90 }, { 70, FB - 3, -90 }, { 30, ay + 16, 30 }, { W - 3, FB - 140, 180 } } do
			crack(face, c[1], c[2], c[3], rng)
		end
	end

	-- the shroud (for reveal) and the button over everything
	refs.shroud = box(face, 0, FY, W, FB - FY, INK, 1)
	corner(refs.shroud, 12)
	refs.flash = glow(face, W / 2, H / 2, 40, t.accent:Lerp(Color3.new(1, 1, 1), 0.5), 1)
	local hit = make("TextButton", { Name = "Hit", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = opts.selectable ~= false, Parent = face })
	refs.hit = hit
	return refs
end

local function wire(root, st)
	local hit = st.refs.hit
	hit.MouseEnter:Connect(function()
		Card.hover(root, true)
	end)
	hit.MouseLeave:Connect(function()
		Card.hover(root, false)
	end)
	hit.SelectionGained:Connect(function()
		Card.hover(root, true)
	end)
	hit.SelectionLost:Connect(function()
		Card.hover(root, false)
	end)
	hit.Activated:Connect(function()
		if st.opts.onActivate then
			st.opts.onActivate(st.def)
		end
	end)
end

function Card.new(def, opts)
	opts = opts or {}
	local root = Instance.new("Frame")
	root.Name = "Card_" .. tostring(def.id or def.name or "card")
	root.Size = UDim2.fromOffset(W, H)
	root.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	scale.Name = "Size"
	scale.Scale = opts.scale or 1
	scale.Parent = root
	local st = { def = table.clone(def), opts = opts }
	st.refs = build(root, st.def, opts)
	cards[root] = st
	wire(root, st)
	return root
end

function Card.update(root, patch)
	local st = cards[root]
	if not st then
		return
	end
	local onlyInsight = true
	for k, v in patch do
		if k ~= "insight" then
			onlyInsight = false
		end
		st.def[k] = v
	end
	if onlyInsight and st.refs.fill and type(patch.insight) == "number" then
		local k = math.clamp(patch.insight, 0, 100) / 100
		local info = TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		TweenService:Create(st.refs.fill, info, { Size = UDim2.fromOffset(200 * k, 7) }):Play()
		TweenService:Create(st.refs.tip, info, { Position = UDim2.fromOffset(70 + 200 * k, st.refs.tip.Position.Y.Offset) }):Play()
		st.refs.insightLabel.Text = string.gsub(st.refs.insightLabel.Text, ">%d+<", ">" .. math.floor(patch.insight + 0.5) .. "<")
		return
	end
	st.refs.face:Destroy()
	st.refs = build(root, st.def, st.opts)
	wire(root, st)
end

function Card.hover(root, on)
	local st = cards[root]
	if not st then
		return
	end
	local info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(st.refs.pop, info, { Scale = if on then 1.035 else 1 }):Play()
	TweenService:Create(st.refs.face, info, { Position = UDim2.new(0.5, 0, 0.5, if on then -6 else 0) }):Play()
	local still = if st.def.state == "unsteady" then 0.9 else 0.8
	TweenService:Create(st.refs.aura, info, { ImageTransparency = if on then still - 0.25 else still }):Play()
end

function Card.reveal(root, delay)
	local st = cards[root]
	if not st then
		return
	end
	local r = st.refs
	r.pop.Scale = 0.82
	r.shroud.BackgroundTransparency = 0
	r.flash.ImageTransparency = 1
	task.delay(delay or 0, function()
		if not r.face.Parent then
			return
		end
		TweenService:Create(r.pop, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		TweenService:Create(r.shroud, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		r.flash.Size = UDim2.fromOffset(40, 40)
		r.flash.ImageTransparency = 0
		TweenService:Create(r.flash, TweenInfo.new(1.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(900, 900), ImageTransparency = 1 }):Play()
		r.crest.Rotation = -90
		TweenService:Create(r.crest, TweenInfo.new(0.9, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
	end)
end

----- defs from the game's own tables -----
local KICK = { offense = "Thorn \u{00B7} Strike", support = "Thorn \u{00B7} Bloom", agility = "Thorn \u{00B7} Stride" }
local function num(n)
	return (string.format("%.2f", n):gsub("0+$", ""):gsub("%.$", ""))
end
local function secs(n)
	return num(n) .. " s"
end
local function sentence(s)
	return ((string.upper(string.sub(s, 1, 1)) .. string.sub(s, 2)):gsub("[^%.]$", "%0."))
end
-- a thorn power's key: its own (agility), else the slot it sits in on this player, else the four slot keys
local function thornKey(id, raw)
	if raw.key then
		return raw.key
	end
	local me = Players.LocalPlayer
	for _, bank in Thorn.BANKS do
		for k = 1, #Thorn.KEYS do
			if me and me:GetAttribute(Thorn.slotAttr(bank, k)) == id then
				local Keybinds = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("Keybinds"))
				return if bank == "support" then `{Keybinds.label("Bank")}, then {Keybinds.label("Slot" .. k)}` else Keybinds.label("Slot" .. k)
			end
		end
	end
	return "Your slot keys"
end

function Card.fromThorn(id, o)
	o = o or {}
	local raw = Thorn.ABILITIES[id]
	if not raw then
		return nil
	end
	local nature = Thorn.NATURE[raw.origin or o.nature or ""]
	local stats = {}
	if raw.blood then
		-- what the server charges and rests this player now (ThornServer.cast: Thorn.cost, the Nature's cool, Thorn.rest)
		local me = Players.LocalPlayer
		local blood, rest = raw.blood, raw.cooldown or 0
		if me then
			blood, rest = Thorn.cost(me, raw), (Thorn.rest(me, rest * ((Thorn.natureOf(me.Character, me) or {}).cool or 1)))
		end
		table.insert(stats, `Blood {math.floor(blood + 0.5)}`)
		table.insert(stats, `Cooldown {secs(rest)}`)
		table.insert(stats, `Windup {secs(raw.windup or 0)}`)
	elseif raw.key then
		table.insert(stats, raw.key)
	end
	return {
		id = id, path = "thorn", name = raw.name, kicker = KICK[raw.kind] or "Thorn",
		attribute = if nature then nature.name else "Every Nature",
		type = CardText.TYPE[raw.shape or raw.kind] or CardText.TYPE.agility,
		effect = raw.desc, counter = CardText.COUNTER[id], pvp = CardText.PVP[id],
		tier = raw.star, form = if raw.kind ~= "agility" then Thorn.form(o.star).name else nil,
		stats = stats, motif = raw.shape or raw.kind, key = thornKey(id, raw),
	}
end

function Card.fromArt(id)
	local raw = DemoConfig.ARTS and DemoConfig.ARTS[id]
	if not raw then
		return nil
	end
	local nature = Thorn.NATURE[raw.origin or ""]
	local stats = { `Cooldown {secs(raw.cooldown or 0)}` }
	if raw.cost then
		table.insert(stats, 1, `Ember {raw.cost}`)
	end
	if raw.damage and raw.damage > 0 then
		table.insert(stats, `Damage {raw.damage}`)
	end
	return {
		id = id, path = "sword", name = raw.name, kicker = "Sword \u{00B7} Art",
		attribute = if nature then nature.name else "Every Nature", type = CardText.TYPE[raw.shape] or "Art",
		effect = raw.desc, counter = CardText.COUNTER[id], pvp = CardText.PVP[id],
		stats = stats, motif = raw.shape, key = CardText.KEY.art,
	}
end

-- a sword technique (II to IV): its numbers and PvP line from SwordPath.N, the same table the server plays, for the
-- weapon in hand (Breath's PvP floor and the crescent's trigger depend on it)
function Card.fromTech(id)
	local t, N = CardText.TECH[id], SwordPath.N
	if not t then
		return nil
	end
	local me = Players.LocalPlayer
	local body = me and me.Character
	local w = DemoConfig.WEAPONS[body and body:GetAttribute("Weapon") or ""] or DemoConfig.WEAPONS.longsword
	local stats, pvp = {}, nil
	if id == "tempered" then
		stats = { `Step-cut x{num(N.step.damage)}`, `Check x{num(N.check.damage)} cut, x{num(N.check.posture)} posture` }
	elseif id == "breath" then
		stats = { `Beat {num(N.breath.from)}-{num(N.breath.to)} s`, `Guard eases {N.breath.ease}`, `Next cut {secs(N.breath.sooner)} sooner` }
		pvp = `Next cut {secs(SwordPath.sooner(w.lights[1], true))} sooner, guard eases {N.breath.pvpEase}`
	elseif id == "kindled" then
		stats = { `Guard strain x{num(N.kindled.guard)}`, `Riposte x{num(N.kindled.riposte)}` }
		pvp = `Strain x{num(N.kindled.pvpGuard)}. Riposte unchanged`
	elseif id == "flare" then
		if w.heavy.charged then -- (SwordPath.swung: a share of the charged heavy, else a flat blow)
			stats = { `Charge F {math.round(N.flare.held * 100)}%`, `Crescent {math.round(N.flare.share * 100)}% of the heavy`, `Reach +{num(N.flare.reach)}` }
			pvp = `Crescent {math.round(N.flare.pvpShare * 100)}% of the heavy`
		else
			stats = { `Hold F {secs(N.flare.hold)} past the windup`, `Crescent {N.flare.flat[1]} damage, {N.flare.flat[2]} posture`, `Reach +{num(N.flare.reach)}` }
			pvp = `Crescent {N.flare.pvpFlat[1]} damage, {N.flare.pvpFlat[2]} posture`
		end
	elseif id == "barbs" then -- (ServerScriptService SwordPath: the mark at III, the line at IV, with a graft on)
		stats = { `Mark {secs(N.barb.mark)}`, `Flash {secs(N.barb.tell)} early` }
		if SwordPath.realm(me) >= 4 then
			table.insert(stats, `Line {num(N.barb.long)} x {num(N.barb.wide)}, bites {N.barb.bite}`)
			pvp = `Line bites {N.barb.pvpBite}`
		end
	end
	return { id = id, path = "sword", kicker = "Sword \u{00B7} Technique", name = t.name, type = "Technique", attribute = "Sword", effect = t.effect,
		counter = CardText.COUNTER[id], pvp = pvp, tier = t.tier, stats = stats, key = CardText.KEY[id],
		motif = if id == "tempered" then "crescent" elseif id == "kindled" then "buff" elseif id == "flare" then "wave" elseif id == "barbs" then "edge" else "dash" }
end

-- a Rolls row's PvP value with its subject (CardText.PVP_LEAD): "0.25 s" -> "Root 0.25 s"; "same" -> none
local function pvpLine(id, v)
	if not v or v == "same" then
		return nil
	end
	local lead = CardText.PVP_LEAD[id]
	return if lead then `{lead} {v}` else string.upper(string.sub(v, 1, 1)) .. string.sub(v, 2)
end

-- one link of your Form Ledger chain (slot i, its timing); the window from SwordPath
function Card.fromLink(link, timing, name, i)
	local span, N = SwordPath.SPAN[timing], SwordPath.N
	return { id = "link_" .. link .. i, path = "sword", kicker = `Form Ledger \u{00B7} Link {i}`, name = name, labels = { "Timing", "Type" }, attribute = if i == 1 then "Opens" else string.upper(string.sub(timing, 1, 1)) .. string.sub(timing, 2), type = "Ledger \u{00B7} Link",
		effect = `Land all three links on one foe, in order, inside {secs(N.ledger.within)}.`, counter = CardText.COUNTER["link_" .. link],
		stats = { if span and i > 1 then `{num(span[1])}-{num(span[2])} s after the last` else "Opens the chain", `Once a foe per {secs(N.ledger.again)}` },
		key = CardText.KEY["link_" .. link], motif = if link == "heavy" then "edge" elseif link == "guard" then "wall" else "arc" }
end

-- a graft on one of today's hosts (Rolls.GRAFTS: the row ServerScriptService.Demo.Grafts plays)
function Card.fromGraft(key, host)
	local row = Rolls.BY.graft[key]
	if not row then
		return nil
	end
	local hostName = host
	for _, h in Rolls.GRAFT_HOSTS do
		hostName = if h.key == host then h.name else hostName
	end
	local c, stats = row.cost, {}
	for _, k in { "ember", "windup", "reach", "damage", "cooldown" } do
		local v = c[k]
		if v then
			table.insert(stats, if k == "ember" then `Ember {v}` elseif k == "windup" then `Windup +{secs(v)}` elseif k == "reach" then `Reach {num(v)}`
				elseif k == "damage" then `Damage x{num(v)}` else `Cooldown +{secs(v)}`)
		end
	end
	return { id = "graft_" .. key, path = "thorn", kicker = "Thorn \u{00B7} Graft", name = row.name, labels = { "Host", "Type" }, attribute = hostName, type = "Graft \u{00B7} Rider",
		effect = sentence(row.effect) .. " A red barb flashes just before.", counter = CardText.COUNTER["graft_" .. key], pvp = pvpLine("graft_" .. key, row.pvp),
		stats = stats, key = CardText.KEY["host_" .. host], motif = "edge" }
end

-- your Ancestor Echo (Rolls.ECHOES): its parts open with your Eyes; tell, counter and PvP from the same row
function Card.fromEcho(key)
	local row = Rolls.BY.echo[key]
	if not row then
		return nil
	end
	local eyes = Players.LocalPlayer and Players.LocalPlayer:GetAttribute("Eyes") or 0
	local lines = { row.stir }
	for _, part in { "wake", "speak" } do
		if type(eyes) == "number" and eyes >= Rolls.ECHO_EYES[part] then
			table.insert(lines, row[part])
		end
	end
	table.insert(lines, "Tell: " .. sentence(row.tell))
	local tier = Rolls.TIERS[Rolls.TIER[row.tier]] -- (the name the Bloodline screen shows: Seed, Bud, Thorn, Bloom, Heartwood)
	return { id = "echo_" .. key, path = "thorn", kicker = "Ancestor Echo", name = row.name, labels = { "Tier", "Type" }, attribute = if tier then tier.name else row.tier, type = "Echo \u{00B7} Active",
		effect = table.concat(lines, " "), counter = sentence(row.counter), pvp = pvpLine("echo_" .. key, row.pvp),
		stats = { `Cooldown {secs(row.cooldown)}` }, key = CardText.KEY.echo, motif = "ring" }
end

-- a spell of the Weave (ReplicatedStorage.Demo.Weave's row, p5_spec 3.3). o: { insight, studied } (DemoClient.Weave's
-- last word). An Unsteady card hides its root and form ("?") until the spell is Studied or Grasped: it is not the answer sheet
local SPELL_MOTIF = { mote = "beam", ray = "line", step = "dash", bond = "ring" }
function Card.fromSpell(id, o)
	local row = Weave.BY[id]
	if not row then
		return nil
	end
	o = o or {}
	local insight = o.insight or 0
	local open = insight >= 100 or o.studied == true
	local roots, kinds = {}, { string.upper(string.sub(row.form, 1, 1)) .. string.sub(row.form, 2) }
	for _, r in row.roots do
		table.insert(roots, Weave.ROOT_NAME[r] or r)
	end
	for _, t in row.truths do
		table.insert(kinds, string.upper(string.sub(t, 1, 1)) .. string.sub(t, 2))
	end
	local stats = { `Ember {row.ember}`, `Windup {secs(row.windup)}`, if row.rest then `Rest {secs(row.rest)}` else "Rest: the roll's" }
	if row.damage and row.damage > 0 then
		table.insert(stats, `Damage {row.damage}, posture {row.posture}`)
	end
	local p, pvp = row.pvp, nil
	if p then
		pvp = if p.bind then `Bind {secs(p.bind)}, then {secs(p.immune)} immune` else `Damage {p.damage}, posture {p.posture}` .. (if p.dazzle then `, dazzle {secs(p.dazzle)}` else "")
	end
	local key = nil
	for i, slotted in Weave.slotsOf(Players.LocalPlayer) do
		key = if slotted ~= id then key elseif Thorn.banksOpen(Players.LocalPlayer) then `{require(ReplicatedStorage.Demo.Keybinds).label("Bank")} Weave, then {require(ReplicatedStorage.Demo.Keybinds).label("Slot" .. i)}` else require(ReplicatedStorage.Demo.Keybinds).label("Slot" .. i) -- (owner 12-08: the Weave is a magician's only bank)
	end
	return { id = "spell_" .. id, path = "magic", kicker = "Lantern \u{00B7} Spell", name = row.name, labels = { "Root", "Type" },
		attribute = if open then table.concat(roots, " + ") else "?", type = if open then table.concat(kinds, " \u{00B7} ") else "?",
		effect = (if open then CardText.SPELL[id] else CardText.SPELL_HIDDEN[id]) or "", counter = row.counter, pvp = pvp, tier = row.opens, stats = stats, key = key or CardText.KEY.weave,
		motif = SPELL_MOTIF[row.form] or "ring", insight = insight, state = if insight >= 100 then "grasped" else "unsteady" }
end

-- a Wall and its tells: room = DemoClient.Walls ROOMS[key] (the words its entry banner shows)
function Card.fromWall(key, room)
	local path, tier = string.match(key, "^(%a+)%.t(%d)$")
	if not room then
		return nil -- (a Wall whose room is not built yet)
	end
	local theme = if path == "sword" or path == "magic" then path else "thorn"
	return { id = key, path = theme, kicker = "Wall \u{00B7} Tells", name = room.name, attribute = if path == "sword" then "Sword" elseif path == "magic" then "Lantern" else "Thorn",
		type = "Wall \u{00B7} Trial", effect = room.sub, counter = CardText.COUNTER[key], tier = tonumber(tier), key = CardText.KEY[key], motif = "ring" }
end

return Card
