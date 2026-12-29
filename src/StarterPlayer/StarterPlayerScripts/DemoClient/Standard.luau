--!nonstrict
-- Standard
-- The body on the screen: health and posture, nothing else.
--   Health: the war standard (top right), a three-tailed gonfalon of old blue velvet with the thorn circlet, the
--     crown and the flame worked on it in silver, gold and ember thread (art: work/hud3/paint_banner2.py).
--     Wounds burn it up from the tails, an ember line eating in and burnt scraps falling; the tails'
--     tassels go first. Low, it smokes. What a wound took that can still be won back (rally) hangs below
--     the fire as charred cloth. Folds of light ripple across it; struck, it whips on its rod. Stained (permadeath:
--     your last life), it hangs bloodied, on your own screen only.
--   Posture: a rope stretched across the foot of the screen above the rood screen, read from the server's
--     character attributes (Posture, PostureMax, GuardBroken). Strain frays it and reddens it; a broken guard
--     snaps it, and it's tied again.
-- (The thorn's slots are the Rood module.) Hold Alt for the numbers.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")
local ContentProvider = game:GetService("ContentProvider")

local Kit = require(script.Parent.Kit)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)

local Ui = Kit.Ui
local C = Kit.C
local player = Players.LocalPlayer
local gui = Hud.gui

local Standard = {}

local ART = {
	cloth = "rbxassetid://94367417166687", -- 512x1024: 125x250 units, three tails (hem below)
	stained = "rbxassetid://131931700229315", -- (the same cloth, bloodied)
	tassel = "rbxassetid://77084388369939",
	crossbar = "rbxassetid://83892611796715", -- 1024x128
	knot = "rbxassetid://109015500613975",
	rope = "rbxassetid://71274897428550", -- 1024x64
	ropeFray = "rbxassetid://86592992337495", -- 1024x96
	ropeEnd = "rbxassetid://110576625718668", -- 128x64, the snapped end points right
	puff = "rbxassetid://72494237229329",
	burn = "rbxassetid://134996306024411", -- (the old banner's ember line: 256x80, the line at row 46)
	smoulder = "rbxassetid://82253723301669",
}

local GOLD = Color3.fromRGB(230, 190, 108)
local EMBER_HOT = Color3.fromRGB(255, 130, 60)
local CHAR = Color3.fromRGB(60, 34, 24)

local function image(parent: Instance, art: string, props: { [string]: any }): ImageLabel
	props.Image = art
	props.BackgroundTransparency = 1
	props.Parent = parent
	return Ui.make("ImageLabel", props)
end

local function fitToScreen(frame: GuiObject, most: number, size: number?)
	local scale = Ui.make("UIScale", { Parent = frame })
	local function refit()
		scale.Scale = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 820, 0.8, most) * (size or 1)
	end
	refit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
	return scale
end

----- Sparks (embers and ash, in screen pixels) -----
local sparkLayer = Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20, Parent = gui })
local sparks = {}
for i = 1, 64 do
	sparks[i] = { f = Ui.make("Frame", { Size = UDim2.fromOffset(3, 3), BorderSizePixel = 0, Rotation = 45, Visible = false, ZIndex = 20, Parent = sparkLayer }), alive = false }
end
local function spark(at: Vector2, color: Color3, speed: number?, size: number?)
	for _, e in sparks do
		if not e.alive then
			e.alive, e.x, e.y, e.life = true, at.X, at.Y, 0
			e.vx = (math.random() - 0.5) * 22
			e.vy = -(16 + math.random() * 30) * (speed or 1)
			e.max = 0.6 + math.random() * 0.9
			e.f.BackgroundColor3 = color
			e.f.Size = UDim2.fromOffset(size or 3, size or 3)
			e.f.Visible = true
			return
		end
	end
end
local function tickSparks(dt: number)
	for _, e in sparks do
		if e.alive then
			e.life += dt
			if e.life >= e.max then
				e.alive = false
				e.f.Visible = false
			else
				e.x += e.vx * dt
				e.y += e.vy * dt
				e.vx += (math.random() - 0.5) * 50 * dt
				e.f.Position = UDim2.fromOffset(e.x, e.y)
				e.f.BackgroundTransparency = e.life / e.max
			end
		end
	end
end

----- The standard (top right) -----
-- units: the canvas's own, scaled with the screen. The rod runs across the top; the cloth hangs from
-- BANNER_X, TOP; the phial hangs off the rod's left end, the cord off its right.
local CANVAS_W, CANVAS_H = 300, 360
local BANNER_W, BANNER_H = 125, 250
local TIP, NOTCH = 250, 222
local BANNER_X, TOP = 88, 64
local ROD_Y = 66
local canvas = Ui.make("CanvasGroup", { Name = "Standard", Size = UDim2.fromOffset(CANVAS_W, CANVAS_H), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 70), BackgroundTransparency = 1, Parent = gui })
local canvasScale = fitToScreen(canvas, 1.25, 0.86)

-- the cloth swings from the rod's middle
local pivot = Ui.make("Frame", { Size = UDim2.fromOffset(0, 0), Position = UDim2.fromOffset(BANNER_X + BANNER_W / 2, TOP), BackgroundTransparency = 1, ZIndex = 2, Parent = canvas })
local cloth = Ui.make("Frame", { Size = UDim2.fromOffset(BANNER_W, BANNER_H + 40), Position = UDim2.fromOffset(-BANNER_W / 2, -2), BackgroundTransparency = 1, ZIndex = 2, Parent = pivot })

local function hem(x: number): number
	local third = BANNER_W / 3
	local localX = (x % third) / third
	return TIP - (TIP - NOTCH) * math.abs(localX - 0.5) * 2
end

local STRIPS = 50
local STRIP_W = BANNER_W / STRIPS
local strips = {}
local function column(art: string, texW: number, texH: number, x: number, w: number, props): ImageLabel
	props.Size = UDim2.fromOffset(w + 0.6, 0)
	props.Position = UDim2.fromOffset(x, 0)
	props.ImageRectOffset = Vector2.new(texW * x / BANNER_W, 0)
	props.ImageRectSize = Vector2.new(texW * (w + 0.6) / BANNER_W, 0)
	return image(cloth, art, props)
end
for i = 1, STRIPS do
	local x = (i - 1) * STRIP_W
	strips[i] = {
		x = x,
		mid = x + STRIP_W / 2,
		bottom = hem(x + STRIP_W / 2),
		front = hem(x + STRIP_W / 2),
		live = column(ART.cloth, 512, 1024, x, STRIP_W, { ZIndex = 2 }),
		char = column(ART.cloth, 512, 1024, x, STRIP_W, { ImageColor3 = CHAR, Visible = false, ZIndex = 2 }),
		smoulder = column(ART.smoulder, 256, 512, x, STRIP_W, { ImageColor3 = EMBER_HOT, Visible = false, ZIndex = 3 }),
		edge = image(cloth, ART.burn, { Size = UDim2.fromOffset(STRIP_W * 2.4, 28), ImageRectOffset = Vector2.new(256 * math.clamp(x - STRIP_W * 0.7, 0, BANNER_W - STRIP_W * 2.4) / BANNER_W, 0), ImageRectSize = Vector2.new(256 * STRIP_W * 2.4 / BANNER_W, 80), Visible = false, ZIndex = 6 }),
	}
end
local EDGE_LINE = 16 -- (where the ember line runs in its image, in units)
task.spawn(pcall, ContentProvider.PreloadAsync, ContentProvider, { ART.cloth, ART.stained })

-- the cloth it hangs in: clean, or stained
local clothArt = ART.cloth
function Standard.stain(on: boolean)
	clothArt = if on then ART.stained else ART.cloth
	for _, s in strips do
		s.live.Image, s.char.Image = clothArt, clothArt
	end
end
local stainTold = false
function State.fxHandlers.Stain(on: boolean)
	stainTold = true
	State.stained = on
	Standard.stain(on)
end
-- (asked too: a push before Fx listens can be lost. nil until the save is in; a push wins over a late answer)
task.spawn(function()
	while not stainTold do
		local on = State.request("Stain")
		if on ~= nil and not stainTold then
			State.fxHandlers.Stain(on)
		end
		task.wait(1)
	end
end)

-- the tassels on the three tails' tips
local tassels = {}
for k = 1, 3 do
	local x = BANNER_W * (2 * k - 1) / 6
	local holder = Ui.make("Frame", { Size = UDim2.fromOffset(0, 0), Position = UDim2.fromOffset(x, TIP - 4), BackgroundTransparency = 1, ZIndex = 3, Parent = cloth })
	local t = image(holder, ART.tassel, { Size = UDim2.fromOffset(12, 28), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 3 })
	tassels[k] = { holder = holder, img = t, x = x, gone = false, phase = k * 1.7 }
end

-- your name, stitched in gold where the cloth was left plain for it
local nameFirst = Ui.text({ Size = UDim2.fromOffset(100, 15), Position = UDim2.fromOffset(12.5, 21), Font = Ui.TITLE, TextScaled = true, TextColor3 = GOLD, TextStrokeColor3 = Color3.fromRGB(8, 10, 26), TextStrokeTransparency = 0.35, Text = "", TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = cloth })

-- the rod
image(canvas, ART.crossbar, { Size = UDim2.fromOffset(292, 36), Position = UDim2.fromOffset(4, ROD_Y - 18), ZIndex = 8 })

-- hold Alt: the numbers
local numbers = Ui.text({ Size = UDim2.fromOffset(CANVAS_W, 64), Position = UDim2.fromOffset(0, CANVAS_H - 64), Font = Ui.SERIF_BOLD, TextSize = 12, TextColor3 = C.BONE, TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Visible = false, ZIndex = 12, Parent = canvas })

----- the posture rope (bottom centre, above the rood) -----
local ROPE_W, ROPE_H = 460, 20
local ropeFrame = Ui.make("CanvasGroup", { Name = "PostureRope", Size = UDim2.fromOffset(ROPE_W + 40, 60), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -78), BackgroundTransparency = 1, GroupTransparency = 1, Parent = gui })
fitToScreen(ropeFrame, 1.15, 1)
local ropeHalves = {}
for side = 1, 2 do
	local half = Ui.make("Frame", { Size = UDim2.fromOffset(ROPE_W / 2, 40), Position = UDim2.fromOffset(20 + (side - 1) * ROPE_W / 2, 10), BackgroundTransparency = 1, Parent = ropeFrame })
	local r = image(half, ART.rope, { Size = UDim2.fromOffset(ROPE_W / 2 + 1, ROPE_H), Position = UDim2.fromOffset(0, 10), ImageRectOffset = Vector2.new((side - 1) * 512, 0), ImageRectSize = Vector2.new(512, 64), ZIndex = 2 })
	local f = image(half, ART.ropeFray, { Size = UDim2.fromOffset(ROPE_W / 2 + 1, 30), Position = UDim2.fromOffset(0, 5), ImageRectOffset = Vector2.new((side - 1) * 512, 0), ImageRectSize = Vector2.new(512, 96), ImageTransparency = 1, ZIndex = 3 })
	local e = image(half, ART.ropeEnd, { Size = UDim2.fromOffset(40, ROPE_H), Position = UDim2.fromOffset(if side == 1 then ROPE_W / 2 - 30 else -10, 10), Rotation = if side == 1 then 0 else 180, Visible = false, ZIndex = 4 })
	ropeHalves[side] = { frame = half, rope = r, fray = f, cut = e, home = half.Position }
end
-- the knots it's tied off to at each end
for side = 0, 1 do
	image(ropeFrame, ART.knot, { Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(20 + side * ROPE_W, 30), ImageColor3 = Color3.fromRGB(110, 96, 80), ZIndex = 5 })
end
local ropeLabel = Ui.text({ Size = UDim2.fromOffset(120, 12), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(20 + ROPE_W / 2, 12), Font = Ui.SERIF_BOLD, TextSize = 10, TextColor3 = Color3.fromRGB(214, 188, 140), TextStrokeTransparency = 0.5, Text = "", TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6, Parent = ropeFrame })

----- what happens -----
local swing = { angle = 0, vel = 0 }
local shownLife, lastLife, lastBurnt = 1, 1, 0
local shownGuard = 0
local ropeSeen = 0
local snapped, wasBroken, fraying = false, false, false
local lastName = nil
local active, calm = 0, 0
local burning = false

-- a point on the canvas in screen pixels (for sparks)
local function at(x: number, y: number): Vector2
	local s = canvas.AbsoluteSize.X / CANVAS_W
	return canvas.AbsolutePosition + Vector2.new(x, y) * s - gui.AbsolutePosition
end
local function clothAt(x: number, y: number): Vector2
	local a = math.rad(pivot.Rotation)
	local dx, dy = x - BANNER_W / 2, y - 2
	return at(BANNER_X + BANNER_W / 2 + dx * math.cos(a) - dy * math.sin(a), TOP + dx * math.sin(a) + dy * math.cos(a))
end

local function rows(img: ImageLabel, from: number, len: number, texH: number, height: number)
	img.Size = UDim2.fromOffset(img.Size.X.Offset, len)
	img.ImageRectOffset = Vector2.new(img.ImageRectOffset.X, texH * from / height)
	img.ImageRectSize = Vector2.new(img.ImageRectSize.X, texH * len / height)
end

-- the cloth burnt up from its tails until `shift` units are gone, `burnt` more hanging charred below
local function layBanner(shift: number, burnt: number, t: number)
	local lit = false
	for i, strip in strips do
		local full = hem(strip.mid)
		local wave = if shift > 0.5 then math.noise(strip.mid * 0.11, t * 0.55) * 2.6 * math.min(1, shift / 6) else 0
		local front = math.clamp(full - shift + wave, 0, full)
		local bottom = math.min(full, front + burnt)
		rows(strip.live, 0, front, 1024, BANNER_H)
		local charred = bottom - front
		strip.char.Visible = charred > 0.3
		strip.smoulder.Visible = strip.char.Visible
		if strip.char.Visible then
			strip.char.Position = UDim2.fromOffset(strip.x, front)
			strip.smoulder.Position = strip.char.Position
			rows(strip.char, front, charred, 1024, BANNER_H)
			rows(strip.smoulder, front, charred, 512, BANNER_H)
		end
		local here = bottom < full - 0.5
		strip.edge.Visible = here
		if here then
			strip.edge.Position = UDim2.fromOffset(strip.x - STRIP_W * 0.7, bottom - EDGE_LINE)
			lit = true
		end
		strip.front, strip.bottom = front, bottom
	end
	burning = lit
	local middle = strips[STRIPS // 2].front
	nameFirst.Visible = middle > 36
	for _, ts in tassels do
		local gone = strips[math.clamp(math.floor(ts.x / STRIP_W) + 1, 1, STRIPS)].bottom < TIP - 1.5
		if gone and not ts.gone then
			-- the tassel burns off and falls
			local p = clothAt(ts.x, TIP)
			for _ = 1, 6 do
				spark(p, EMBER_HOT, 1.2)
			end
		end
		ts.gone = gone
		ts.img.Visible = not gone
	end
end

local function scrap(len: number, color: Color3)
	if len < 1 then
		return
	end
	for first = 1, STRIPS, 6 do
		local x = strips[first].x
		local from = strips[math.min(STRIPS, first + 3)].bottom
		local w = STRIP_W * 6
		local piece = image(cloth, clothArt, { Size = UDim2.fromOffset(w, len), Position = UDim2.fromOffset(x, from), ImageRectOffset = Vector2.new(512 * x / BANNER_W, 1024 * from / BANNER_H), ImageRectSize = Vector2.new(512 * w / BANNER_W, 1024 * len / BANNER_H), ImageColor3 = color, ZIndex = 1 })
		local drift = (math.random() - 0.5) * 40
		Kit.tween(piece, 0.8 + math.random() * 0.5, { Position = UDim2.fromOffset(x + drift, from + 46 + math.random() * 30), Rotation = drift * 1.4, ImageColor3 = Color3.fromRGB(28, 20, 16), ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Debris:AddItem(piece, 1.4)
	end
end

local function smoke(p: Vector2)
	local s = 10 + math.random() * 8
	local puff = image(sparkLayer, ART.puff, { Size = UDim2.fromOffset(s, s), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(p.X, p.Y), ImageColor3 = Color3.fromRGB(70, 64, 60), ImageTransparency = 0.45, ZIndex = 19 })
	Kit.tween(puff, 1.8, { Position = UDim2.fromOffset(p.X + (math.random() - 0.5) * 20, p.Y - 40 - math.random() * 20), Size = UDim2.fromOffset(s * 2.6, s * 2.6), ImageTransparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	Debris:AddItem(puff, 1.9)
end

-- the stain burns off (Walls: a new Wall broken): an ember line climbs from the tails, clean cloth behind it. Yields
local CLEANSE = 1.4 -- s (inside the shortest Wall moment's stay)
local ORDER = gui.DisplayOrder
function Standard.cleanse()
	gui.DisplayOrder = 31 -- (over Hud's overlay, whose word band lies across the standard)
	local grow = Ui.make("UIScale", { Parent = pivot })
	Kit.tween(grow, 0.3, { Scale = 1.12 })
	local parts = {}
	for i, s in strips do
		local line = s.edge:Clone()
		line.Visible, line.ZIndex, line.Parent = true, 7, cloth
		parts[i] = { clean = column(ART.cloth, 512, 1024, s.x, STRIP_W, { ZIndex = 4 }), line = line }
	end
	local t0, k = os.clock(), 0
	while k < 1 do
		k = math.min(1, (os.clock() - t0) / CLEANSE)
		active = os.clock() -- (bright while it burns)
		for i, s in strips do
			local p = parts[i]
			local from = math.clamp(TIP * (1 - k) + math.noise(s.mid * 0.09, k * 3) * 14 * (1 - k), 0, s.front)
			p.clean.Position = UDim2.fromOffset(s.x, from)
			p.clean.ImageColor3 = s.live.ImageColor3
			rows(p.clean, from, s.front - from, 1024, BANNER_H)
			p.line.Position = UDim2.fromOffset(s.x - STRIP_W * 0.7, from - EDGE_LINE)
			p.line.Visible = from < s.front
		end
		if math.random() < 0.6 then
			local x = math.random() * BANNER_W
			spark(clothAt(x, TIP * (1 - k)), if math.random() < 0.5 then EMBER_HOT else C.ASH, 0.9)
		end
		RunService.RenderStepped:Wait()
	end
	Standard.stain(State.stained)
	for _, p in parts do
		p.clean:Destroy()
		p.line:Destroy()
	end
	for _ = 1, 24 do
		spark(clothAt(math.random() * BANNER_W, math.random() * NOTCH), GOLD, 0.7)
	end
	swing.vel += 30
	Kit.tween(grow, 0.4, { Scale = 1 })
	Debris:AddItem(grow, 0.5)
	task.delay(0.5, function() -- (before the fade home)
		gui.DisplayOrder = ORDER
	end)
end

function Standard.snapRope()
	if snapped then
		return
	end
	snapped = true
	for side, h in ropeHalves do
		h.cut.Visible = true
		h.fray.ImageTransparency = 0
		local dir = if side == 1 then -1 else 1
		Kit.tween(h.frame, 0.35, { Position = h.home + UDim2.fromOffset(dir * 46, 6), Rotation = dir * 6 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end
	local mid = ropeFrame.AbsolutePosition + Vector2.new(ropeFrame.AbsoluteSize.X / 2, ropeFrame.AbsoluteSize.Y / 2) - gui.AbsolutePosition
	for _ = 1, 18 do
		spark(mid, Color3.fromRGB(230, 200, 150), 1.6, 2)
	end
	-- (no sound: GuardBroken always rings in Controller's guardBroken; a second clangBig here doubled it)
	task.delay(1.8, function()
		-- tied again
		for _, h in ropeHalves do
			Kit.tween(h.frame, 0.45, { Position = h.home, Rotation = 0 }, Enum.EasingStyle.Back)
			h.cut.Visible = false
		end
		snapped = false
	end)
end

----- every frame -----
local clothTint = Color3.new(1, 1, 1)
require(script.Parent.Perf).hook("Standard", RunService.RenderStepped, function(dt)
	if not gui.Enabled then
		return
	end
	local t = os.clock()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local downed = character ~= nil and character:GetAttribute("Downed") == true
	local life = if humanoid then math.clamp(humanoid.Health / math.max(1, humanoid.MaxHealth), 0, 1) else 1
	if downed then
		life = 0
	end

	-- the name
	local first = player.DisplayName
	if first ~= lastName then
		lastName = first
		nameFirst.Text = string.upper(string.sub(first, 1, 1)) .. string.sub(first, 2)
	end

	-- the cloth: life burns it up from the tails; rally hangs charred below the fire
	local rallyLeft = (player:GetAttribute("RallyEnd") or 0) - workspace:GetServerTimeNow()
	local rally = if rallyLeft > 0 and humanoid then math.clamp((player:GetAttribute("Rally") or 0) / humanoid.MaxHealth, 0, 1 - life) else 0
	local SPAN = TIP - 26 -- (the name stays until the very end)
	shownLife += (life - shownLife) * math.min(1, dt * (if life < shownLife then 14 else 4))
	local shift = SPAN * (1 - shownLife)
	local burnt = SPAN * rally
	if shift > 0.5 or burnt > 0 or math.abs((swing.laid or -1) - shift) > 0.01 then -- (pass 27b: a whole, still banner isn't re-laid)
		swing.laid = shift
		layBanner(shift, burnt, t)
	end
	-- folds of light moving across it in the draught
	local base = if downed then Color3.fromRGB(80, 76, 74) else clothTint
	for i, s in strips do
		local ripple = 0.86 + 0.14 * math.sin(t * 1.6 - s.mid * 0.13 + math.noise(s.mid * 0.05, t * 0.3) * 2)
		s.live.ImageColor3 = Color3.new(base.R * ripple, base.G * ripple, base.B * ripple)
	end
	for _, ts in tassels do
		ts.holder.Rotation = math.sin(t * 1.3 + ts.phase) * 5 - swing.angle * 0.6
	end
	if downed then
		-- (falling down burns it to nothing at once: no burst over the down screen)
	elseif life < lastLife - 0.004 then
		scrap(SPAN * (lastLife - life) - math.max(0, burnt - lastBurnt), base)
		swing.vel += (if math.random() < 0.5 then -1 else 1) * 30
		for _ = 1, 10 do
			local x = math.random() * BANNER_W
			spark(clothAt(x, strips[math.clamp(math.floor(x / STRIP_W) + 1, 1, STRIPS)].bottom), Color3.fromRGB(255, 140, 70), 1.4)
		end
		active = t
	elseif life > lastLife + 0.02 then
		for _ = 1, 10 do
			local x = math.random() * BANNER_W
			spark(clothAt(x, strips[math.clamp(math.floor(x / STRIP_W) + 1, 1, STRIPS)].bottom), Color3.fromRGB(255, 220, 150), 0.7)
		end
	end
	if burnt < lastBurnt - 2 and life <= lastLife + 0.004 then
		scrap(lastBurnt - burnt, CHAR)
	end
	lastLife, lastBurnt = life, burnt
	for _, s in strips do
		s.smoulder.ImageTransparency = 0.15 + 0.35 * (math.noise(t * 3, s.mid * 0.1) + 0.5)
	end
	if burning and math.random() < dt * (3 + (1 - life) * 12) then
		local x = math.random() * BANNER_W
		spark(clothAt(x, strips[math.clamp(math.floor(x / STRIP_W) + 1, 1, STRIPS)].bottom), Color3.fromRGB(255, 150, 70), 0.6)
	end
	if life < 0.35 and life > 0 and math.random() < dt * 4 then
		local x = math.random() * BANNER_W
		smoke(clothAt(x, strips[math.clamp(math.floor(x / STRIP_W) + 1, 1, STRIPS)].bottom))
	end
	swing.vel += (-swing.angle * 40 - swing.vel * 4.5) * dt
	swing.angle += swing.vel * dt
	pivot.Rotation = swing.angle + math.sin(t * 0.8) * 0.8

	-- posture: the rope at the foot of the screen (the server's numbers; GuardBroken snaps it)
	local guard = if character then character:GetAttribute("Posture") or 0 else 0
	local guardMax = if character then character:GetAttribute("PostureMax") or 100 else 100
	local broken = character ~= nil and character:GetAttribute("GuardBroken") == true
	local g = math.clamp(guard / math.max(1, guardMax), 0, 1)
	shownGuard += (g - shownGuard) * math.min(1, dt * 14)
	if broken and not wasBroken then
		Standard.snapRope()
	end
	wasBroken = broken

	if shownGuard > 0.01 or snapped then
		ropeSeen = t
	end
	ropeFrame.GroupTransparency += ((if t - ropeSeen < 1.6 then 0 else 1) - ropeFrame.GroupTransparency) * math.min(1, dt * 5)
	local strain = math.clamp((shownGuard - 0.25) / 0.75, 0, 1)
	for side, h in ropeHalves do
		if not snapped then
			h.fray.ImageTransparency = 1 - strain ^ 1.3
		end
		h.rope.ImageColor3 = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 120, 90), strain * (0.8 + 0.2 * math.sin(t * 2)))
	end
	-- (hysteresis: posture hovering at the line doesn't blink the word)
	fraying = if fraying then strain > 0.65 else strain > 0.75
	ropeLabel.Text = if snapped then "BROKEN" elseif fraying then "FRAYING" else ""

	-- Alt: the numbers
	local showNumbers = UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt)
	numbers.Visible = showNumbers
	if showNumbers and humanoid then
		-- (both rounded up: a race and a trait together make a maximum like 99.84)
		numbers.Text = `health {math.ceil(humanoid.Health)}/{math.ceil(humanoid.MaxHealth)}   posture {math.floor(guard)}/{math.floor(guardMax)}`
	end

	-- out of a fight it settles and dims
	if life < 0.999 or g > 0.01 or rally > 0 or showNumbers or downed then
		active = t
	end
	calm += ((if t - active > 4 then 1 else 0) - calm) * math.min(1, dt * (if t - active > 4 then 1.2 else 10))
	canvas.GroupTransparency = calm * 0.22
	tickSparks(dt)
end)

return Standard
