--!nonstrict
-- SpinStage
-- The pictures behind the spin screen (DemoClient.Bloodline draws the words and buttons): the dark, the room light, the
-- hedges, the thorn wreath and its symbol, the spin itself and its five finales. Full screen, its own gui under the page.
-- A port of ui_simple/src/motion.js (spec.md 4), and the same numbers: one RenderStepped loop, only while the screen is
-- open, on a fixed pool of ImageLabels. Each frame draws every picture again back to front with D(); a label is written
-- only where it changed.
--   open(reduced) / close()
--   page(o)    what the page shows: { tint = the room's colour, art = the page's empty Frame the wreath fills (nil: none),
--              key = the race's symbol (nil: an empty disc), tier, result = a rolled result, side = the words' Frame, vines = the hedges
--              stay on a page with no wreath }
--   words()    how much of the page's words may show yet (0..1)
--   press(on)  SPIN is held down
--   spin(o)    yields until the spin is over or skipped: { key, tier, word = what the spin says, "" for none, pool = { race key = true },
--              the symbols that fly past }. The server has answered before it starts
--   skip()     a press during the spin (only counts from SKIP s on). true: it skipped
--   loaded / onLoad  every picture is here / called then;  onFrame  called by the loop, so the page needs none of its own
-- Studio: the player's attribute SpinHold = n stops a spin at that second; the gui's Most and WorstMs measure the last one.
-- Container: StarterPlayerScripts.DemoClient

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local modules = script.Parent
local Kit = require(modules.Kit)
local Ui = Kit.Ui

local SpinStage = {}

-- every picture of ui_simple/layers (uploaded_ids.json)
local IDS = {
	crown = 85186261091455, disc = 136063932376174, dot = 85044309220383, eye = 96478364779660, fan = 97161599771190, flake = 103049002013996,
	flower = 122559685161106, glow = 118036165752694, hedge = 130429561390099, hedgelight = 78668681724811, leaf = 94387131791000,
	pane0 = 136522344740093, pane1 = 139828516007508, petal = 70651294878397, plate = 115348287169231, ray = 79879349416997,
	ring = 127564329591787, ring2 = 77255694601205, ring2_fast = 120716075912777, ring3 = 84526679836718, ring3_fast = 101170753866398,
	ring_fast = 113395072315904, ring_lit = 94586447619912, root = 83478178777178, rootlight = 127518722892103, shard = 79707048317414,
	shock = 89301592454360, smoke = 128891877595124, spike = 126062510507861, streak = 101409540672710, vignette = 140490405426804,
	whip = 87632397389012, whip_fast = 106683602095630, window1 = 104776954085370, window2 = 102513785118920,
	em_ashgraft = 106922950168430, em_giltsap = 115682941644665, em_glasswood = 74468539653908, em_hedgekin = 113876660203813,
	em_ironbark = 137900535577282, em_roseheir = 76145712257411, em_scion = 120644379123057, em_sloeborn = 84508819484877, em_veinwarden = 136299117058335,
	sp_ashgraft = 125339167259773, sp_giltsap = 84773513237328, sp_glasswood = 104782157105307, sp_hedgekin = 102453551684532,
	sp_ironbark = 113941635323957, sp_roseheir = 101015310944787, sp_scion = 112046178031403, sp_sloeborn = 74668122677029, sp_veinwarden = 76045366561679,
}
function SpinStage.image(name: string): string
	return "rbxassetid://" .. IDS[name]
end

-- this screen's tier colours (not Rolls.TIERS: Epic is blue here, so it does not look like Legendary)
local hex = Color3.fromHex
SpinStage.TIERS = {
	seed = { col = hex("a8a296"), hi = hex("d8d2c4"), glow = hex("8c867c"), room = hex("4e463c") },
	bud = { col = hex("8fae68"), hi = hex("c4dca0"), glow = hex("6e9a4a"), room = hex("2f4a1c") },
	thorn = { col = hex("d0423a"), hi = hex("ff9a84"), glow = hex("c2281e"), room = hex("6a1a1a") },
	bloom = { col = hex("6fa6e6"), hi = hex("a6d0ff"), glow = hex("4a86c8"), room = hex("173a68") },
	heart = { col = hex("a47ae0"), hi = hex("cfa6ff"), glow = hex("7a44c8"), room = hex("46286e") },
}
local TIERS = SpinStage.TIERS
local STUDIO = RunService:IsStudio()
local player = Players.LocalPlayer

----- numbers and curves -----
local sin, cos, min, max, abs, floor, exp, rad, deg = math.sin, math.cos, math.min, math.max, math.abs, math.floor, math.exp, math.rad, math.deg
local PI, TAU = math.pi, math.pi * 2
local WHITE = Color3.new(1, 1, 1)
local HOT, EMBER, GOLD, PLATE = hex("ff9a3c"), hex("ffb45e"), hex("ffe2a0"), hex("0a0709")
-- s: H the ring stops and the breath is held, B the burst, E the result page slides in. top: degrees a second
local TL = { seed = { H = 1.35, B = 1.62, E = 2.8, top = 1000 }, bud = { H = 1.55, B = 1.87, E = 3.5, top = 1100 }, thorn = { H = 1.75, B = 2.15, E = 4, top = 1200 },
	bloom = { H = 2, B = 2.5, E = 5, top = 1300 }, heart = { H = 2.25, B = 4.35, E = 7.3, top = 1400 } }
local WIND, SKIP, BREATH = 0.5, 1, 5.5
local OFF = 1e9 -- (q: no burst)
local function cl(x, a, b)
	return max(a or 0, min(b or 1, x))
end
local function lerp(a, b, t)
	return a + (b - a) * t
end
local function seg(t, a, b)
	return cl((t - a) / (b - a))
end
local function out3(t)
	return 1 - (1 - t) ^ 3
end
local function io(t)
	return t * t * (3 - 2 * t)
end
local function backOut(t, k)
	return 1 + (k + 1) * (t - 1) ^ 3 + k * (t - 1) ^ 2
end
local function spring(t, f, d)
	return if t <= 0 then 0 else exp(-t * d) * cos(t * f)
end
local function hash(i, k)
	local x = sin(i * 127.1 + (k or 0) * 311.7 + 0.5) * 43758.5453
	return x - floor(x)
end
-- 0, 1, 0 again: one kick that starts at a and lasts d seconds
local function bump(q, a, d)
	return sin(seg(q, a, a + d) * PI)
end
-- one breath, p = 0..1: 40% in, 10% hold, 50% out
local function wave(p)
	p %= 1
	return if p < 0.4 then io(p / 0.4) elseif p < 0.5 then 1 else 1 - io((p - 0.5) / 0.5)
end

----- the screen and its fixed pool -----
local gui = Ui.screen("DemoSpinStage", 31)
gui.ScreenInsets = Enum.ScreenInsets.None
gui.Enabled = false
Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex("120d10"), BorderSizePixel = 0, Active = true, Parent = gui })

-- every picture that can move, back to front: { its name here, the picture, how many at once, side = -1: mirrored, edge = a soft
-- moving edge }. Made once, on the first opening. Nothing is made, and no Image or ZIndex changes, during a spin
local PLAN = {
	{ "room1", "glow", 1 }, { "room2", "glow", 1 }, { "coals", "glow", 1 }, { "haze", "smoke", 2 }, { "embers", "dot", 26 }, { "ash", "flake", 9 },
	{ "farL", "hedge", 1 }, { "farR", "hedge", 1, side = -1 }, { "nearL", "hedge", 1 }, { "nearR", "hedge", 1, side = -1 }, { "lightL", "hedgelight", 1, edge = "up" }, { "lightR", "hedgelight", 1, side = -1, edge = "up" },
	{ "vignette", "vignette", 1 }, { "rootsA", "root", 8, edge = "out" }, { "rootlightA", "rootlight", 8, edge = "out" }, { "eyeglow", "glow", 8 }, { "eyes", "eye", 8 },
	{ "aura", "glow", 2 }, { "burst", "glow", 2 }, { "wave", "shock", 1 }, { "fan", "fan", 1 },
	{ "sun", "glow", 2 }, { "rootsB", "root", 8 }, { "rootlightB", "rootlight", 8, edge = "in" }, { "rays", "ray", 10 }, { "fan2", "fan", 1 }, { "spikes", "spike", 18 },
	{ "pane0", "pane0", 8 }, { "pane1", "pane1", 8 }, { "window2", "window2", 1 }, { "window1", "window1", 1 }, { "glassglow", "glow", 1 }, { "crown1", "crown", 1 }, { "crown2", "crown", 1 },
	{ "disc", "disc", 1 }, { "fire", "glow", 3 }, { "ring3", "ring3", 1 }, { "ring3_fast", "ring3_fast", 1 }, { "ring2", "ring2", 1 }, { "ring2_fast", "ring2_fast", 1 },
	{ "shown", "em_ashgraft", 1 }, { "ring", "ring", 1 }, { "ring_lit", "ring_lit", 1 }, { "ring_fast", "ring_fast", 1 }, { "friction", "shock", 1 },
	{ "puff", "smoke", 3 }, { "sparks", "dot", 24 }, { "flakes", "flake", 14 }, { "leaves", "leaf", 44 }, { "shards", "shard", 32 }, { "lands", "dot", 16 }, { "flowers", "flower", 20 },
	{ "leaves2", "leaf", 23 }, { "bigpetals", "petal", 6 }, { "petals", "petal", 39 }, { "shards2", "shard", 32 },
	{ "symbol", "em_ashgraft", 1 }, { "core", "glow", 1 }, { "whip", "whip", 3 }, { "whipM", "whip", 3, side = -1 }, { "whip_fast", "whip_fast", 3 }, { "whip_fastM", "whip_fast", 3, side = -1 },
	{ "streaks", "streak", 16 }, { "sp" }, { "drain", "streak", 10 }, { "pull", "dot", 18 }, { "plate", "plate", 1 },
} :: { any }
local SIZE = { hedge = Vector2.new(512, 1024), hedgelight = Vector2.new(512, 1024), whip = Vector2.new(1024, 1024), whip_fast = Vector2.new(512, 512) } -- (to mirror a picture)
local RACES = {} -- the races' keys, in one fixed shuffled order
for name in IDS do
	if string.sub(name, 1, 3) == "sp_" then
		table.insert(RACES, string.sub(name, 4))
	end
end
table.sort(RACES, function(a, b)
	return hash(#a, string.byte(a, 2) + string.byte(a, 1) / 97) < hash(#b, string.byte(b, 2) + string.byte(b, 1) / 97)
end)

local S: { [string]: any } = {} -- name -> its labels; n = drawn this frame, was = drawn last frame
local function soft(a0, s0, s1, a1)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a0), NumberSequenceKeypoint.new(s0, a0), NumberSequenceKeypoint.new(s1, a1), NumberSequenceKeypoint.new(1, a1) })
end
local EDGES: any = { up = { 90, soft(0.7, 0.3, 0.71, 0) }, out = { 0, soft(0, 0.4, 0.58, 1) }, ["in"] = { 0, soft(1, 0.42, 0.6, 0) } }
local function build()
	local z = 1
	local function set(name, image, n, o)
		z += 1
		local s: any = { n = 0, was = 0, min = if image == "whip" or image == "whip_fast" then 0.05 else 0.004 }
		for i = 1, n do
			local l = Ui.make("ImageLabel", { Name = name, Image = SpinStage.image(image), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ImageTransparency = 1, Visible = false, ZIndex = z, Parent = gui })
			if o.side then
				l.ImageRectOffset, l.ImageRectSize = Vector2.new(SIZE[image].X, 0), SIZE[image] * Vector2.new(-1, 1)
			end
			s[i] = { l = l, edge = if o.edge then Ui.make("UIGradient", { Rotation = EDGES[o.edge][1], Transparency = EDGES[o.edge][2], Parent = l }) else nil }
		end
		S[name] = s
	end
	for _, p in PLAN do
		if p[1] == "sp" then
			for _, key in RACES do -- shortcut: 6 of one symbol at once; with fewer than 3 races to give, some are not drawn
				set("sp_" .. key, "sp_" .. key, 6, p)
			end
		else
			set(p[1], p[2], p[3], p)
		end
	end
end

local words = Ui.make("Frame", { Name = "Words", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 100, Visible = false, Parent = gui })
local wordsScale = Ui.make("UIScale", { Parent = words })
local word = Ui.make("TextLabel", { Name = "Word", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundTransparency = 1, FontFace = Font.fromEnum(Enum.Font.Fondamento), Text = "", TextSize = 100, Parent = words })
local wordScale = Ui.make("UIScale", { Parent = word }) -- (a TextSize stops at 100)
local wordEdge = Ui.make("UIStroke", { Color = hex("8a5cd0"), Thickness = 2, Parent = word })
local tap = Ui.make("TextLabel", { Name = "Tap", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), BackgroundTransparency = 1, FontFace = Font.fromEnum(Enum.Font.Merriweather), TextColor3 = hex("eae3d4"), Text = "Tap to see it", Parent = words })
local skipTag = Ui.make("TextLabel", { Name = "Skip", AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = hex("171214"), TextColor3 = hex("fbf5e8"), FontFace = Font.new(Font.fromEnum(Enum.Font.Merriweather).Family, Enum.FontWeight.Bold), Text = "Skip", ZIndex = 100, Visible = false, Parent = gui },
	{ Ui.corner(10), Ui.stroke(hex("a89260"), 2) }) -- (only a sign: any press anywhere skips)

local W, H, U, small, lite, low = 1, 1, 1, false, false, false
local drawn, most, worst = 0, 0, 0
local SX, SY = 0, 0 -- shake, added to every picture
-- one picture: centre x, y, size w, h, turn in degrees, opacity
local function D(s, x, y, w, h, rot, a, col, at)
	local e = s[s.n + 1]
	if a < s.min or w < 0.5 or h < 0.5 or not e then
		return
	end
	s.n += 1
	drawn += 1
	local l = e.l
	x, y, w, h, a, col = (x + SX) / W, (y + SY) / H, w / W, h / H, min(1, a), col or WHITE
	if e.x ~= x or e.y ~= y then
		e.x, e.y = x, y
		l.Position = UDim2.fromScale(x, y)
	end
	if e.w ~= w or e.h ~= h then
		e.w, e.h = w, h
		l.Size = UDim2.fromScale(w, h)
	end
	if e.rot ~= rot then
		e.rot = rot
		l.Rotation = rot
	end
	if e.a ~= a then
		e.a = a
		l.ImageTransparency = 1 - a
	end
	if e.col ~= col then
		e.col = col
		l.ImageColor3 = col
	end
	if at and e.at ~= at then
		e.at = at
		e.edge.Offset = if e.edge.Rotation == 90 then Vector2.new(0, at) else Vector2.new(at, 0)
	end
	if not e.on then
		e.on = true
		l.Visible = true
	end
end
-- the same, but the turn and size work from a point px, py inside the picture (0..1). flip -1: a mirrored one. at: its soft edge
local function DP(s, x, y, w, h, px, py, rot, a, col, flip, at)
	local r = rad(rot)
	local ox, oy = (0.5 - px) * w * (flip or 1), (0.5 - py) * h
	D(s, x + ox * cos(r) - oy * sin(r), y + ox * sin(r) + oy * cos(r), w, h, rot, a, col, at)
end
local function sweep() -- hides what this frame did not draw
	for _, s in S do
		for i = s.n + 1, s.was do
			s[i].on = false
			s[i].l.Visible = false
		end
		s.was, s.n = s.n, 0
	end
end
-- loose pieces fade to 0 where words are: { x0, y0, x1, y1, strength }
local KEEP: any = nil
local function DK(s, x, y, w, h, rot, a, col)
	if KEEP then
		local dx, dy = max(KEEP[1] - x, 0, x - KEEP[3]), max(KEEP[2] - y, 0, y - KEEP[4])
		a *= 1 - KEEP[5] * (1 - seg(math.sqrt(dx * dx + dy * dy), 30 * U, 110 * U))
	end
	D(s, x, y, w, h, rot, a, col)
end

----- state. flow is the time of the air (embers, ash): it runs with the breath and stops when the breath is held -----
local ST: any = nil
local shown: any = nil -- the page's own table (page)
local waiting: thread? = nil -- whoever called spin
local reduced = false
local loop: RBXScriptConnection? = nil
local air: Sound? = nil
local function reset()
	ST = { spin = false, t = 0, key = nil, tier = "seed", q = OFF, flow = 20, rate = 1, phase = 0, hold = 0, breath = 0, coal = 0, swell = 0, edge = 0, lit = 0, out = 0, press = 0, skipped = false, quiet = 1, roots = 0, aside = 0, plate = 0, bare = 0,
		px = 0, py = 0, ring = { x = 0, y = 0, s = 1, a = 0 }, from = nil, move = 1, bloom = 0, thin = 0, shown = nil, shownTier = "seed", amb = { WHITE, WHITE, 1 }, dark = 0, now = 0, pool = {}, first = true, landing = false }
	shown = nil
end
reset()

local function ambient(col)
	if ST.amb[2] ~= col then
		ST.amb = { ST.amb[2], col, 0 }
	end
end
-- after the burst the camera pushes in: 10% in 0.25 s, then 8% more as a slow creep. Epic and Legendary also sink a little to fit the window and the crown
local PUSH, SINK = { seed = 1, bud = 1, thorn = 1, bloom = 1, heart = 0.3 }, { bloom = 0.015, heart = 0.07 }
-- where the page wants the wreath
local function home()
	if ST.spin and not reduced then
		local q, T = if ST.q < OFF then ST.q else 0, TL[ST.tier]
		local p = (0.1 * out3(seg(q, 0, 0.25)) + 0.08 * seg(q, 0.25, T.E - T.B)) * PUSH[ST.tier] * (if small then 0.45 else 1)
		return { x = W / 2, y = H * (0.405 + (SINK[ST.tier] or 0) * (if small then 0.5 else 1) * io(seg(q, 0, 0.5))), s = H * 0.56 / 600 * (1 + p), a = 1 }
	end
	local f = shown and shown.art
	if not f or not f.Parent then
		return { x = ST.ring.x, y = ST.ring.y, s = ST.ring.s, a = 0 }
	end
	local c = f.AbsolutePosition + f.AbsoluteSize / 2 - gui.AbsolutePosition
	return { x = c.X, y = c.Y, s = f.AbsoluteSize.Y / 600, a = 1 }
end
local function moveRing()
	ST.from, ST.move = ST.ring, 0
	if ST.ring.a < 0.01 then
		ST.from = home()
		ST.from.a = 0
	end
end

----- the spin: how far and how fast each ring has turned. k: its own speed and direction -----
-- the burst snaps it the last 6 degrees, so the wreath always ends the right way up. The top speed is bent a little so that it stops there
local function topSpeed(T, k, step)
	local s = math.sign(k)
	local K = (T.H - WIND) / 3 + 0.075 * (1 - exp(-(T.B - T.H) / 0.075))
	local c = -26 * s + s * 14 * (T.B - T.H)
	return (floor((T.top * k * K + c + 6 * s) / step + 0.5) * step - 6 * s - c) / K
end
local function turn(t, T, k, step)
	local s = math.sign(k)
	if t < WIND then
		return -26 * s * io(t / WIND)
	elseif t >= T.B then
		return -6 * s * (1 - backOut(seg(t, T.B, T.B + 0.25), 1.5))
	end
	local D0, w = T.H - WIND, topSpeed(T, k, step)
	return -26 * s + w * min(t - WIND, D0) ^ 3 / (3 * D0 * D0) + (if t < T.H then 0 else w * 0.075 * (1 - exp(-(t - T.H) / 0.075)) + s * 14 * (t - T.H))
end
local function speed(t, T)
	return if t < WIND then 0 elseif t < T.H then ((t - WIND) / (T.H - WIND)) ^ 2 else exp(-(t - T.H) / 0.075)
end
-- a sharp ring is swapped for its smeared copy before it turns a quarter of its pattern in a 30 fps frame: no strobing
local function blurOf(t, T, k, step)
	return if t < WIND or t >= T.B then 0 else seg(abs(topSpeed(T, k, step)) * speed(t, T), 45, 95)
end
if STUDIO then
	for tier, T in TL do
		for _, r in { { 1, 30, 15 }, { -1.3, 30, 15 }, { 1.85, 40, 40 } } do -- speed, the turn it stops on, its pattern
			for f = 1, floor(T.B * 30 - 1e-6) do
				local a, b = (f - 1) / 30, f / 30
				assert(max(blurOf(a, T, r[1], r[2]), blurOf(b, T, r[1], r[2])) > 0.9 or abs(turn(b, T, r[1], r[2]) - turn(a, T, r[1], r[2])) < r[3] / 4, `[SpinStage] a sharp ring strobes: {tier} {r[1]} {b}`)
			end
			local rest = (turn(T.B - 1e-6, T, r[1], r[2]) + 6 * math.sign(r[1]) + r[2] / 2) % r[2] - r[2] / 2
			assert(abs(rest) < 0.05, `[SpinStage] the ring ends crooked: {tier} {r[1]} {rest}`)
		end
	end
end
-- wood, orange, yellow-white, by speed
local HEAT = {}
for i, c in { "7a5c48", "a06a40", "cc7434", "ee842c", "ff9c3c", "ffb858", "ffd68a", "fff0c4" } do
	HEAT[i] = hex(c)
end
local function heat(v)
	local x = cl(v) * 7
	local i = min(floor(x), 6)
	return HEAT[i + 1]:Lerp(HEAT[i + 2], x - i)
end

----- the room -----
local HAZE, COALS, FAR, NEAR, ASH = { hex("7a5040"), hex("6a4a44") }, hex("c8501c"), hex("4a3430"), hex("9a7c6c"), hex("b8aca0")
local function backdrop(b, v)
	local o, n, m = ST.amb[1], ST.amb[2], ST.amb[3]
	local s, A, c = 0.88 + 0.26 * b, (0.7 + 0.45 * b) * (1 - ST.dark * 0.92), max(ST.coal, v)
	local x, y, w, h = W / 2 - ST.px * 20 * U, H * 0.47, W * (if lite then 1.3 else 1.8) * s, H * (if lite then 1.5 else 2) * s
	if m >= 1 or lite then
		D(S.room1, x, y, w, h, 0, A, if m >= 1 then n else o:Lerp(n, m))
	else
		D(S.room1, x, y, w, h, 0, A * (1 - m), o)
		D(S.room2, x, y, w, h, 0, A * m, n)
	end
	if not (lite and ST.roots > 0.5) then -- coals under the floor, the lungs of the place: they breathe first
		D(S.coals, W / 2, H * (1.12 - 0.03 * c), W * 1.25, H * (0.55 + 0.2 * c), 0, (0.2 + 0.36 * c + 0.2 * v) * (1 - ST.dark), COALS)
	end
	if not reduced and not lite then
		for i = 0, 1 do
			D(S.haze, W * (if i == 1 then 0.74 else 0.24) + sin(ST.flow * 0.11 + i * 3) * W * 0.09 - ST.px * 30 * U, H * (0.6 + 0.12 * cos(ST.flow * 0.09 + i)), H * (1.25 + 0.12 * b), H * (0.95 + 0.1 * b), ST.flow * (if i == 1 then -2.4 else 2), 0.1 + 0.06 * b, HAZE[i + 1])
		end
	end
end
-- rising embers, pushed away from the wreath on the out-breath. Then ash that falls
local function loose(b)
	local R, o = ST.ring, ST.out * 34 * U
	for i = 0, (if lite then 15 else 25) do
		local thin, z = if i < 9 then 1 else 1 - ST.thin, 0.5 + hash(i, 3) * 1.1
		local p = (hash(i) + ST.flow * (0.045 + 0.05 * hash(i, 1))) % 1
		local x, y = (hash(i, 2) + sin(ST.flow * 0.5 + i) * 0.02 + p * 0.05) % 1 * W - ST.px * 60 * z * U, H * 1.04 - p * H * 1.1 - ST.py * 30 * z * U
		local r, dx, dy = (9 + 13 * hash(i, 4)) * z * U, x - R.x, y - R.y
		local d = max(math.sqrt(dx * dx + dy * dy), 1)
		DK(S.embers, x + dx / d * o * z, y + dy / d * o * z, r * 2, r * 2, 0, thin * sin(p * PI) * (0.45 + 0.5 * abs(sin(ST.flow * 1.7 + i * 2))) * (0.6 + 0.4 * b) * (1 - ST.dark * 0.7), if i % 3 ~= 0 then EMBER else HOT)
	end
	for i = 0, (if lite then 6 else 8) do
		local p, z = (hash(i, 9) + ST.flow * (0.02 + 0.02 * hash(i, 8))) % 1, 0.6 + hash(i, 7)
		DK(S.ash, (hash(i, 6) + sin(ST.flow * 0.35 + i * 2) * 0.04) * W - ST.px * 80 * z * U, p * H * 1.1 - H * 0.05, 15 * z * U, 15 * z * U, ST.flow * 40 + i * 70, (if i < 3 then 1 else 1 - ST.thin) * 0.34 * sin(p * PI), ASH)
	end
end
local function hedges(v, pull)
	local h = H * 1.2
	local w, base, b = h / 2, if small then -0.36 else -0.2, ST.swell
	local col = if ST.bloom > 0.02 and ST.q < OFF then TIERS[ST.tier].hi else HOT
	local deep = lite and (ST.dark > 0.9 or ST.roots > 0.5)
	for s = -1, 1, 2 do
		local f, side = -s, if s < 0 then "L" else "R"
		for L = 0, 1 do -- far, near
			local near = L == 1
			if deep and not near then
				continue
			end
			-- at speed they lean in to the ring as if sucked in, and tremble half a degree
			local k, sw = if near then 1 else 1.35, 1 + (if near then 0.07 else 0.05) * b
			local lean = (if near then 1.6 else -1.1) * b + pull * (if near then 5 else 3) + v * (if near then 6 else 4) + sin(ST.now * 47 + s + L) * 0.5 * v + sin(ST.now * 0.5 + L * 2 + s) * 0.5
			local x = (if s < 0 then 0 else W) + f * (base * w * k * (if near then 1 else 0.72) + (pull * 0.2 - ST.aside * (if near then 0.2 else 0.34)) * w) - ST.px * (if near then 46 else 18) * U
			local y = H * (if near then 1.06 else 1.02) - ST.py * (if near then 30 else 12) * U
			DP(S[(if near then "near" else "far") .. side], x, y, w * k * sw, h * k * sw, 0.1, 1, lean * f, (if near then 1 else 0.85) * (1 - ST.bare), if near then NEAR else FAR, f)
			if near and not deep then -- the light climbs behind a soft edge: 0 root .. 1 tip
				DP(S["light" .. side], x, y, w * k * sw, h * k * sw, 0.1, 1, lean * f, ST.lit * (1 - ST.bare), col, f, 0.757 - 1.5 * ST.edge)
			end
		end
	end
end
-- Legendary only: the room goes dark, roots crawl in, eight eyes open. s = seconds since it began
local ROOTS = { { 0, 0.16, 14 }, { 0, 0.8, -20 }, { 1, 0.12, 160 }, { 1, 0.84, 202 }, { 0.3, 1, -64 }, { 0.71, 1, -117 }, { 0.27, 0, 66 }, { 0.75, 0, 113 } }
local EYES = { { -0.31, -0.2, 10 }, { 0.31, -0.2, -10 }, { -0.39, 0.06, 0 }, { 0.39, 0.06, 0 }, { -0.29, 0.3, -12 }, { 0.29, 0.3, 12 }, { -0.2, -0.36, 20 }, { 0.2, -0.36, -20 } }
local ROOT, ROOT_LIT, ROOT_GLOW, EYE_GLOW = hex("8a7266"), hex("4a3a30"), hex("fff0c0"), hex("e8761c")
local function roots(s, q)
	local after, m, L = ST.q < OFF, ST.roots, math.sqrt(W * W + H * H) * (if lite then 0.42 else 0.49)
	if m < 0.01 then
		return
	end
	for n, r in ROOTS do
		local i = n - 1
		local g = io(seg(s, 0.12 + i * 0.07, 1.45 + i * 0.07))
		if g > 0 then
			local w, a = L * (if i < 4 then 1 else 0.82), rad(r[3])
			local x, y, at = r[1] * W - cos(a) * w * 0.2, r[2] * H - sin(a) * w * 0.2, r[3] + sin(ST.now * 0.8 + i) * 0.8
			if after then -- light floods out of the wreath to the edge of the screen
				DP(S.rootsB, x, y, w, w * 0.375, 0, 0.5, at, m, ROOT_LIT)
				DP(S.rootlightB, x, y, w, w * 0.375, 0, 0.5, at, m * (1 - 0.4 * seg(q, 2.2, 3.2)), ROOT_GLOW, 1, 0.58 - 1.18 * out3(seg(q, 0.02, 0.52)))
			else
				DP(S.rootsA, x, y, w, w * 0.375, 0, 0.5, at, m, ROOT, 1, 1.18 * g - 0.58)
				DP(S.rootlightA, x, y, w, w * 0.375, 0, 0.5, at, m * (0.22 + 0.2 * abs(sin(s * 3 + i))), HOT, 1, 1.18 * g - 0.58)
			end
		end
	end
end
local function darkRoom(s, q, d)
	if d > 0 and not (lite and ST.q < OFF) then
		D(S.vignette, W / 2, H / 2, W * 1.25, H * 1.25, 0, d * 0.95)
	end
	if not ST.spin then
		return
	end
	if ST.q >= OFF then
		roots(s, q)
	end
	for n, e in EYES do -- all eight blink once, together, then look away into the light
		local i = n - 1
		local at = 0.5 + floor(i / 2) * 0.24 + (i % 2) * 0.06
		local o = backOut(seg(s, at, at + 0.3), 1.3) * (1 - 0.94 * (seg(s, 1.72, 1.8) - seg(s, 1.82, 1.92))) * (1 - io(seg(q, 0.04 + 0.04 * i, 0.4 + 0.04 * i)))
		if o > 0.02 then
			local w, x, y = H * (0.2 - 0.018 * floor(i / 2)), W / 2 + e[1] * W, H * 0.42 + e[2] * H
			if not lite then
				D(S.eyeglow, x, y, w * 1.7, w * 1.1, 0, 0.28 * o, EYE_GLOW)
			end
			D(S.eyes, x, y, w, w * 0.5 * cl(o, 0.03, 1.1), e[3], min(1, o * 3))
		end
	end
end

----- finales. q = seconds since the burst, m = 0..1 how open it still is. They keep living on the result page -----
local function storm(s, R, q, n, col, col2, life, spread, far, swirl, fall, tumble, size)
	for i = 0, n - 1 do
		local u = (q - hash(i, 5) * spread) / (life * (0.7 + 0.6 * hash(i, 1)))
		if u >= 0 and u <= 1 then
			local a, d, z = hash(i) * TAU + u * swirl, (250 + far * out3(u) * (0.4 + 0.8 * hash(i, 2))) * R.s, size * (0.6 + 0.8 * hash(i, 3)) * R.s
			DK(s, R.x + cos(a) * d, R.y + sin(a) * d + fall * u * u * R.s, z, z, hash(i, 4) * 360 + u * tumble * (if i % 2 == 1 then 1 else -1), R.a * min(1, u * 8) * (1 - u ^ 3), if i % 3 ~= 0 then col else col2)
		end
	end
end
local function drift(s, R, q, n, c1, c2, m)
	for i = 0, n - 1 do
		local p = (hash(i, 11) + q * 0.07 * (0.6 + hash(i, 12))) % 1
		local a, d = hash(i, 13) * TAU + q * 0.06, (250 + 110 * p) * R.s
		DK(s, R.x + cos(a) * d, R.y + sin(a) * d + 60 * p * p * R.s, 24 * R.s, 24 * R.s, q * 30 + i * 80, m * R.a * 0.85 * sin(p * PI), if i % 2 == 1 then c1 else c2)
	end
end
local function flowers(R, q, m, n, at, gap, r, size, off, col, flare)
	for i = 0, n - 1 do
		local g = m * backOut(seg(q, at + i * gap, at + i * gap + 0.42), 2.6)
		if g > 0 then
			local a, z = rad(i / n * 360 + off - 90), size * R.s * g * (1 + 0.03 * ST.breath + (if flare then 0.12 * bump(q, flare + i * 0.045, 0.3) else 0))
			D(S.flowers, R.x + cos(a) * r * R.s, R.y + sin(a) * r * R.s, z, z, (1 - g) * -160 + i * 47, R.a, col)
		end
	end
end
local GLASS = { at = 0.38, step = 0.028, snap = 0.88, on = 1, size = 780 }
local C: { [string]: Color3 } = {} -- (the finales' colours)
for _, c in { "d8d2c4", "a39a8c", "b4aa9a", "7c7468", "c4dca0", "e4f4c0", "8fae68", "eef6d8", "d8ecb4", "ff9a84", "f07064", "e8483e", "d0423a", "ff8a78", "5c6c88", "8cc4ff", "a6d0ff", "b4dcff", "7cc0ff", "e4f4ff", "6fa6e6",
	"e4f2ff", "d8efff", "ffab30", "ffe6a4", "ffe09a", "b888ff", "ffd56a", "b47cff", "ffe6b0", "c090ff", "cfa6ff", "ffb43c", "c8986a", "fff0c0", "ffe9b8", "fff0d0", "e0c0a0", "ff7a24", "fffaf0", "d8b8a0", "ffdca0", "8a5a1c" } do
	C[c] = hex(c)
end
local function ray(R, a, n, w, alpha, col)
	local r, d = rad(a - 90), (180 + n / 2) * R.s
	D(S.rays, R.x + cos(r) * d, R.y + sin(r) * d, w * R.s, n * R.s, a, alpha, col)
end
local BACK: any, FRONT: any = {}, {} -- behind the disc and the ring, and in front of them
-- Common: the ring shuts, a puff of ash, a few embers fall. Short and honest
function BACK.seed(R, q, m)
	D(S.fan2, R.x, R.y, 700 * R.s, 700 * R.s, q * 3, R.a * m * (0.16 + 0.3 * (1 - seg(q, 0, 0.8))), C.d8d2c4)
end
function FRONT.seed(R, q, m)
	for i = 0, 2 do
		local u = seg(q, 0, 1.1 + i * 0.2)
		if u < 1 then
			D(S.puff, R.x, R.y + 30 * u * R.s, (420 + 560 * out3(u)) * R.s, (420 + 420 * out3(u)) * R.s, i * 120 + u * 30, 0.55 * (1 - u) * R.a, C.a39a8c)
		end
	end
	storm(S.sparks, R, q, 16, EMBER, C.d8d2c4, 1.3, 0.1, 170, 0.3, 230, 0, 30)
	storm(S.sparks, R, q - 0.7, 8, EMBER, C.d8d2c4, 1, 0.05, 120, 0.4, -160, 0, 24)
	storm(S.flakes, R, q, 14, C.b4aa9a, C["7c7468"], 1.7, 0.15, 210, 0.2, 140, 200, 24)
end
-- Uncommon: the dead wood turns green. Leaves open round the ring in one sweep
function BACK.bud(R, q, m)
	D(S.fan2, R.x, R.y, 800 * R.s, 800 * R.s, q * 4, R.a * m * (0.22 + 0.3 * (1 - seg(q, 0, 1))), C.c4dca0)
end
function FRONT.bud(R, q, m)
	if q < 0.75 then -- the wave: a ring of leaves thrown out
		for i = 0, 13 do
			local u, a = seg(q, 0, 0.5 + 0.25 * hash(i, 7)), i / 14 * TAU + 0.2
			local d, z = (230 + 560 * out3(u)) * R.s, (64 + 30 * hash(i, 8)) * R.s
			DK(S.leaves, R.x + cos(a) * d, R.y + sin(a) * d, z, z, deg(a) + 20 + u * 120, R.a * min(1, u * 12) * (1 - u * u), if i % 2 == 1 then C.c4dca0 else C.e4f4c0)
		end
	end
	for i = 0, 29 do -- (w: one gust of wind that runs once round the wreath)
		local at = 0.05 + i * 0.026
		local g, w = m * backOut(seg(q, at, at + 0.5), 2.2), bump(q, 1 + i * 0.014, 0.3)
		if g > 0 then
			local a, sd = i / 30 * 360 - 90, if i % 2 == 1 then 1 else -1
			local r, d, z = rad(a), (246 + sd * 8) * R.s, (if i % 3 ~= 0 then 76 else 96) * R.s * g * (1 + 0.16 * w)
			DP(S.leaves, R.x + cos(r) * d, R.y + sin(r) * d, z, z, 0.06, 0.6, a + 20 + sd * 34 + (1 - g) * -90 + sin(ST.now * 1.1 + i) * 3 + w * 34, R.a, if i % 3 ~= 0 then C["8fae68"] else C.c4dca0)
		end
	end
	flowers(R, q, m, 5, 0.75, 0.07, 246, 54, 0, C.eef6d8)
	storm(S.leaves2, R, q - 0.15, 16, C["8fae68"], C.d8ecb4, 2, 0.5, 260, 1.1, -90, 260, 38)
	drift(S.leaves2, R, q, 7, C["8fae68"], C.c4dca0, m * seg(q, 1, 2))
end
-- Rare: the crown draws its thorns, then the roses open and the petals storm
function BACK.thorn(R, q, m)
	local z = (760 + 90 * out3(seg(q, 0, 0.5))) * R.s
	D(S.fan2, R.x, R.y, z, z, -q * 4, R.a * m * (0.34 + 0.4 * (1 - seg(q, 0, 1.2))), C.ff9a84)
	-- the wave: all 18 thorns shoot out to 1.6 times their length in 0.08 s, then pull back. They draw in on the result page
	local g = m * (if q < 0.08 then 1.6 * q / 0.08 else 1 + 0.6 * (1 - seg(q, 0.08, 0.42)) ^ 2) * (1 - 0.25 * ST.aside)
	for i = 0, 17 do
		local a, L = i * 20 + 10, (if i % 3 ~= 0 then 200 else 280) * g * R.s
		local r = rad(a - 90)
		D(S.spikes, R.x + cos(r) * (215 * R.s + L / 2), R.y + sin(r) * (215 * R.s + L / 2), 48 * R.s * (if i % 3 ~= 0 then 1 else 1.3), L, a, R.a, C.f07064)
	end
end
function FRONT.thorn(R, q, m)
	flowers(R, q, m, 9, 0.22, 0.05, 250, 104, 10, C.e8483e, 1.1)
	if q > 1.1 and q < 2.4 then -- the second wave: six big petals cross in front of the camera
		for i = 0, 5 do
			local u = seg(q, 1.1 + i * 0.07, 1.75 + i * 0.09 + 0.2 * hash(i, 31))
			if u > 0 and u < 1 then
				local z = (160 + 60 * hash(i, 32)) * U
				DK(S.bigpetals, lerp(-0.1, 1.1, u) * W, H * (0.08 + 0.62 * hash(i, 33) + 0.16 * sin(u * PI + i)), z, z, u * 300 + i * 70, 0.95 * min(1, u * 8, (1 - u) * 8), if i % 2 == 1 then C.d0423a else C.ff8a78)
			end
		end
	end
	storm(S.petals, R, q - 0.12, 30, C.d0423a, C.ff9a84, 2.6, 0.8, 470, 1.5, 190, 420, 66)
	drift(S.petals, R, q, 9, C.d0423a, C.ff9a84, m * seg(q, 1, 2.4))
end
-- Epic. The wave is a ring of shards thrown out. They turn round, fly to the real panes, two to a pane, and land in order round the circle. The
-- window stands dark for 0.12 s. Then the rays, the fan and the symbol light up together. 0.6 of the way in, the two rings turn 30 degrees and lock
function BACK.bloom(R, q, m)
	local l, F = m * seg(q, GLASS.on, GLASS.on + 0.09), GLASS.size * R.s * (1 + 0.012 * ST.breath) * (1 - 0.08 * ST.aside)
	local f, c, w, sw = F / 600, if l > 0.5 then WHITE else C["5c6c88"], 30 * backOut(seg(q, 1.55, 1.95), 1.6), io(seg(q, 1.55, 2.2)) * 45
	for i = 0, 7 do
		ray(R, i * 45 + min(q, 9) * 3 + sw, 840 * (0.5 + 0.5 * l), 190 + 50 * (i % 2), R.a * l * ST.quiet * (0.6 - 0.22 * seg(q, 1.8, 3)), C["8cc4ff"])
	end
	D(S.fan2, R.x, R.y, 1180 * R.s, 1180 * R.s, -q * 5, R.a * l * 0.9 * (0.3 + 0.7 * ST.quiet), C.a6d0ff)
	if q < GLASS.snap then
		for i = 0, 15 do
			local at = GLASS.at + i * GLASS.step
			local u = seg(q, at, at + 0.07)
			if u > 0 then
				local r, z = rad(i * 22.5 - 90), f * (1.35 - 0.35 * u)
				D(if i % 2 == 0 then S.pane0 else S.pane1, R.x + cos(r) * 267 * f, R.y + sin(r) * 267 * f, 114 * z, 76 * z, i * 22.5, R.a * m * u, c)
			end
		end
	else
		D(S.window2, R.x, R.y, F, F, -w, R.a * m * 0.97, c)
	end
	local hit = (1 + 0.06 * (1 - seg(q, GLASS.snap, GLASS.snap + 0.1)) + 0.03 * bump(q, 1.9, 0.16)) * F * 0.915
	D(S.window1, R.x, R.y, hit, hit, w, R.a * m * seg(q, GLASS.snap, GLASS.snap + 0.05), c)
	D(S.glassglow, R.x, R.y, 1000 * R.s, 1000 * R.s, 0, R.a * l * (0.26 + 0.12 * ST.breath + 0.5 * (1 - seg(q, 1.05, 2.1))), C.b4dcff)
end
function FRONT.bloom(R, q, m)
	local f = GLASS.size * R.s / 600
	if q < 0.95 then
		for i = 0, 31 do
			local p = floor(i / 2)
			local at, a1 = GLASS.at + p * GLASS.step, rad(p * 22.5 - 90)
			if q < at then
				local u, a0 = seg(q, max(0.22, at - 0.2), at) ^ 2, i / 32 * TAU
				local a = a0 + ((a1 - a0 + PI * 5) % TAU - PI) * u
				local d, z = lerp((235 + 430 * out3(seg(q, 0, 0.24)) + 40 * hash(i, 2)) * R.s, 267 * f, u), (50 + 34 * hash(i, 3)) * R.s
				D(S.shards, R.x + cos(a) * d, R.y + sin(a) * d, z, z, q * 260 + i * 50, R.a * min(1, q * 14), if i % 3 ~= 0 then C["7cc0ff"] else C.e4f4ff)
			elseif i % 2 == 0 and q < at + 0.16 then
				local z = 120 * R.s * (1 - seg(q, at, at + 0.16))
				D(S.lands, R.x + cos(a1) * 267 * f, R.y + sin(a1) * 267 * f, z, z, 0, R.a)
			end
		end
	end
	flowers(R, q, m, 12, 1.12, 0.03, 248, 62, 0, C.a6d0ff)
	storm(S.shards2, R, q - 1.02, 24, C["6fa6e6"], C.e4f2ff, 2.4, 0.5, 520, -1.2, 60, 200, 40)
	drift(S.shards2, R, q, 8, C["6fa6e6"], C.d8efff, m * seg(q, 1.5, 2.5))
end
-- Legendary: after the dark, gold-white light. The Rootfather's crown rises behind the ring
function BACK.heart(R, q, m)
	local l, full = m * io(seg(q, 0, 0.3)), 1 - 0.5 * seg(q, 2.2, 3.2) -- full gold until 2.2 s, then it settles
	local z = 1900 * R.s * (0.5 + 0.5 * l)
	D(S.sun, R.x, R.y, z, z, 0, R.a * l * 0.9 * full, C.ffab30)
	if not lite then
		D(S.sun, R.x, R.y, 1250 * R.s, 1250 * R.s, 0, R.a * l * 0.7 * full, C.ffe6a4)
	end
	roots(99, q) -- the roots stand dark in front of the light
	for i = 0, 9 do
		local odd = i % 2 == 1
		ray(R, i * 36 + q * 4, 980 * (0.25 + 0.75 * l), if odd then 240 else 150, R.a * l * ST.quiet * (if odd then 0.6 else 0.32) * full, if odd then C.ffe09a else C.b888ff)
	end
	D(S.fan2, R.x, R.y, 1240 * R.s, 1240 * R.s, -q * 4, R.a * l * 0.95 * (0.3 + 0.7 * ST.quiet), GOLD)
	-- the crown rises in two beats, gold and then violet, each with a kick
	local g, v, y, k = seg(q, 0.25, 0.6), seg(q, 0.6, 0.95), R.y + 26 * R.s, R.s * (1 + 0.025 * ST.breath) * (1 - 0.3 * ST.aside)
	local z1, z2 = (700 + 550 * backOut(g, 1.7) + 60 * bump(q, 0.6, 0.22) + 40 * bump(q, 1.77, 0.3)) * k, (640 + 330 * backOut(v, 2.2) + 50 * bump(q, 1.77, 0.3)) * k * (1 - 0.2 * ST.aside)
	D(S.crown1, R.x, y, z1, z1, 0, R.a * m * cl(g * 3), C.ffd56a)
	D(S.crown2, R.x, y, z2, z2, 10, R.a * m * cl(v * 3) * 0.9, C.b47cff)
end
function FRONT.heart(R, q, m)
	flowers(R, q, m, 12, 0.55, 0.06, 250, 96, 0, C.ffe6b0, 1.77)
	flowers(R, q, m, 8, 1.3, 0.05, 218, 56, 22, C.c090ff)
	storm(S.petals, R, q - 0.2, 20, GOLD, C.cfa6ff, 2.4, 0.9, 620, 1.2, -150, 300, 60)
	drift(S.petals, R, q, 9, GOLD, C.cfa6ff, m * seg(q, 1.5, 3))
end

----- the wreath with everything that spins round it -----
-- vines that tear loose from the crown and whip round it, half of them each way
local function whips(r, t, T, v, hold)
	for i = 0, 5, (if lite then 2 else 1) do
		local at = WIND - 0.12 + i * 0.035
		local o = seg(t, at, at + 0.1) * (1 - seg(t, T.B, T.B + 0.14))
		if o > 0 then
			local dir = if (if lite then i / 2 else i) % 2 == 1 then -1 else 1
			local k, free = dir * (0.55 + 0.14 * i), backOut(seg(t, at, at + 0.35), 3)
			local s = 680 * r.s * (0.93 + 0.07 * free + (0.05 + 0.15 * (i % 3)) * free * (0.35 + 0.65 * v) * (1 - hold) + 0.05 * sin(t * 17 + i * 2) * v) * (1 - 0.03 * hold)
			local bl, a, m = seg(T.top * v * abs(k), 90, 260), turn(min(t, T.B - 0.001), T, k, 1) + i * 60, if dir < 0 then "M" else ""
			D(S["whip" .. m], r.x, r.y, s, s, a, o * (1 - bl), C.d8b8a0)
			D(S["whip_fast" .. m], r.x, r.y, s, s, a, o * bl, heat(v * 0.85 + (i % 3) * 0.12))
		end
	end
end
-- the symbols the server can give now (never the worn one) fly past in turn, the same gold, size and speed, in one fixed order: no rarity shows
-- and none lingers. The result is already fixed
local function symbols(R, t, T, v, hold)
	local n, life, pool = 16, 0.5, ST.pool
	for i = 0, n - 1 do
		local first = WIND + 0.1 + i * life / n
		local c = floor((t - first) / life)
		local born = first + c * life
		if t >= first and born <= T.H - 0.14 then
			local u, id = min((t - born) / life, 1), i + c * n
			local a, d = id * 2.4 + u * 1.5, (235 + 560 * u ^ 1.25) * R.s
			local x, y, al, s = R.x + cos(a) * d, R.y + sin(a) * d, sin(min(1, u * 1.15) * PI) * (0.45 + 0.55 * v) * (1 - hold), (64 + 96 * u) * R.s
			D(S.streaks, x - cos(a + 0.8) * s * 1.35, y - sin(a + 0.8) * s * 1.35, s * 3, s * 0.75, deg(a + 0.8), al, HOT)
			if pool[1] then
				D(S["sp_" .. pool[id % #pool + 1]], x, y, s, s, (a * 57 + 90) % 360 * 0.12, al, C.ffdca0)
			end
		end
	end
	for i = 0, 9 do -- the drain: as the ring stops, light leaves the hedges and runs into the middle
		local u = seg(t, T.H - 0.06 + i * 0.012, T.H + 0.16 + i * 0.012)
		if u > 0 and u < 1 then
			local x0, y0, w = if i % 2 == 1 then W * 0.94 else W * 0.06, H * (0.1 + 0.17 * floor(i / 2)), 240 * U * (0.6 + u)
			D(S.drain, lerp(x0, R.x, u * u), lerp(y0, R.y, u * u), w, w * 0.25, deg(math.atan2(R.y - y0, R.x - x0)), sin(u * PI), HOT)
		end
	end
	local w = if t < T.H then seg(t, 0.1, T.H) ^ 2 * T.H * 1.5 + t * 0.4 else T.H * 1.9 + (t - T.H) * 0.03
	for i = 0, 17 do -- sparks pulled inwards. When the breath is held they hang still
		local p = (hash(i, 21) + w) % 1
		local a, d, z = hash(i, 22) * TAU + p * 3.2, lerp(780, 215, p ^ 0.7) * R.s, (22 + 30 * hash(i, 23)) * R.s
		D(S.pull, R.x + cos(a) * d, R.y + sin(a) * d, z, z, 0, seg(t, 0.1, 0.4) * sin(p * PI) * 0.95, if i % 2 == 1 then EMBER else C.fff0d0)
	end
end
local BURST = { seed = 1.1, bud = 1.2, thorn = 1.5, bloom = 1.5, heart = 2.5 }
local function wreathAt(R, b)
	local spin, T, t, q, m = ST.spin and not reduced, TL[ST.tier], ST.t, ST.q, ST.bloom
	local mine, big, lit = TIERS[ST.tier], ST.tier == "heart", m > 0.5
	local bg, hi = (if lit then mine else TIERS[ST.shownTier]).glow, (if lit then mine else TIERS[ST.shownTier]).hi
	local v, pre = if spin then speed(t, T) else 0, spin and t < T.B
	local hold = if pre then io(seg(t, T.H, T.H + 0.16)) else 0
	local wind = if spin then out3(seg(t, 0, WIND)) * (1 - seg(t, WIND, WIND + 0.1)) else 0
	-- squeeze: pulled in for the wind-up, swells with speed, drawn tight for the held breath, snaps shut with a bounce
	local sq = if q < 3 and lit then 1 + 0.13 * spring(q, 21, 6.5) - 0.2 * (1 - seg(q, 0, 0.07)) elseif spin then 1 - 0.07 * wind + 0.1 * v * (1 - hold) - 0.2 * hold else 1 + 0.03 * b + 0.008 * ST.press * sin(ST.now * 20) - 0.03 * ST.press
	local r = { x = R.x, y = R.y, s = R.s * sq, a = R.a }
	local x, y, z, fz, hot = r.x, r.y, 600 * r.s, R.s * 600, if pre then 0.25 + 0.75 * v else 0
	local a1, b1 = if spin then turn(t, T, 1, 30) else sin(ST.now * 0.45) * 1.4, if spin then blurOf(t, T, 1, 30) else 0
	local a2, b2 = if spin then turn(t, T, -1.3, 30) else 0, if spin then blurOf(t, T, -1.3, 30) else 0
	local a3, b3 = if spin then turn(t, T, 1.85, 40) else 0, if spin then blurOf(t, T, 1.85, 40) else 0
	if not (lite and big and lit) then
		D(S.aura, x, y, z * 1.75 * (0.88 + 0.27 * b), z * 1.75 * (0.88 + 0.27 * b), 0, R.a * (0.3 + 0.26 * b) * (1 - hot * 0.5), bg)
	end
	D(S.aura, x, y, z * (1.5 + 1.1 * v), z * (1.5 + 1.1 * v), 0, R.a * hot * 0.8, HOT)
	-- burst light: one swell, all of it behind the disc and ring, so they stay a sharp black shape in front of it
	if q < 1.6 and m > 0.01 then
		local k, f = fz * BURST[ST.tier] * (1 + q), seg(q, 0, 0.07) * (1 - out3(seg(q, 0.09, if big then 1.6 elseif ST.tier == "bloom" then 0.5 else 0.75)))
		D(S.burst, R.x, R.y, k * 1.7, k * 1.7, 0, f, if big then C.ffb43c elseif ST.tier == "seed" then C.c8986a else mine.col)
		local u = seg(q, 0, 0.8)
		if not lite then
			D(S.burst, R.x, R.y, k, k, 0, f, if big then C.fff0c0 else mine.hi)
			if big then
				D(S.wave, R.x, R.y, fz * (0.8 + 1.9 * out3(u)), fz * (0.8 + 1.9 * out3(u)), 0, 0.35 * (1 - u) ^ 1.5, C.ffe9b8)
			end
		end
	end
	if not spin or m < 0.02 then
		D(S.fan, x, y, z * 1.1, z * 1.1, ST.now * 3, R.a * (0.1 + 0.08 * b) * (if lit then ST.quiet else 1), if spin then EMBER else hi)
	end
	if m > 0.01 then
		BACK[ST.tier](R, q, m)
	end
	D(S.disc, x, y, z * 0.79, z * 0.79, 0, R.a)
	D(S.fire, x, y, z * 0.8, z * 0.8, 0, R.a * (0.34 + 0.16 * b) * (1 - hot) * (if not lit then 1 elseif big then 0.35 else seg(q, 0.3, 1.2)), bg)
	if pre then -- the fire in the middle: hotter with speed, one bright point while the breath is held
		local c = z * lerp(0.22 + 0.6 * v, 0.13 + 0.02 * sin(t * 9), hold)
		D(S.fire, x, y, c * 1.5, c * 1.5, 0, R.a * (0.4 + 0.6 * max(v, hold)), HOT)
		D(S.fire, x, y, c * 0.7, c * 0.7, 0, R.a * max(v, hold), C.fff0d0)
	end
	D(S.ring3, x, y, z, z, a3, R.a * (0.4 + 0.2 * b) * (1 - b3), if pre then EMBER else hi)
	D(S.ring3_fast, x, y, z, z, 0, R.a * b3 * (0.6 + 0.4 * v), EMBER)
	if pre then
		local i, k = R.a * seg(t, 0.12, 0.5), z * (1 + 0.04 * v)
		D(S.ring2, x, y, k, k, a2, i * (1 - b2), C.e0c0a0)
		D(S.ring2_fast, x, y, k, k, a2, i * b2, heat(v * 0.8))
	end
	local same = not spin and not (shown and shown.result) and ST.shown == ST.key -- (the result is worn now: its symbol stays)
	if ST.shown then
		local s, a = 1 + 0.02 * b, 1
		if pre then
			s, a = 1 + 0.9 * seg(t, 0.1, 0.6) ^ 2, 1 - seg(t, 0.15, 0.55)
		elseif m > 0.02 then
			s, a = lerp(0.8, 1, 1 - m), if spin or same then 0 else 1 - m
		end
		D(S.shown, x, y, z * 0.72 * s, z * 0.72 * s, 0, R.a * a)
	end
	-- the thorn crown itself. It catches fire as it speeds up
	if m > 0.02 and big then
		D(S.ring_lit, x, y, z, z, a1, R.a * (1 - b1), C.ffd56a)
	else
		D(S.ring, x, y, z, z, a1, R.a * (1 - b1))
	end
	D(S.ring_fast, x, y, z * (1 + 0.03 * v), z * (1 + 0.03 * v), a1, R.a * b1, heat(v * 0.95))
	if pre then -- friction fire
		local k = z * (1.05 + 0.02 * sin(t * 31))
		D(S.friction, x, y, k, k, 0, v * v * 0.8 * (1 - hold), C.ff7a24)
	end
	if m > 0.01 then
		FRONT[ST.tier](R, q, m)
		if ST.key then
			local a, e = 0.06, 0.36
			if ST.tier == "bloom" then
				a, e = GLASS.on, GLASS.on + 0.16
			elseif big then
				a, e = 0.1, 0.35
			end
			local g, k = backOut(seg(q, a, e), 2.2), if same then 1 else m
			local s = z * 0.72 * g * (1.06 + 0.02 * b) * lerp(0.8, 1, k)
			D(S.symbol, x, y, s, s, 0, R.a * k * cl(g * 3))
		end
	end
	-- on top of it all only a small white-hot core, gone by 0.18 s
	if m > 0.01 then
		D(S.core, x, y, z * 0.85, z * 0.85, 0, R.a * (1 - seg(q, 0.03, 0.18)), C.fffaf0)
	end
	if spin then
		whips(r, t, T, v, hold)
		if pre then
			symbols(R, t, T, v, hold)
		end
	end
end

----- sound: existing Kit sounds as stand-ins (spec 4.5). { seconds, name, volume, pitch, how long it rings } -----
-- not there: a soft tick per symbol, a low choir, the wet click of the eyes, real glass ticks
local CUES: any = {
	start = { { 0.02, "stepWood", 0.4, 0.55 }, { 0.3, "stepWood", 0.35, 0.45 } },
	stop = { { 0.05, "heartbeat", 0.8, 0.9, 0.6 } }, -- from H
	dark = { { 0.1, "rumble", 0.7, 0.7, 1.6 }, { 1, "heartbeat", 0.8, 0.85, 0.6 } }, -- Legendary, from H
	seed = { { 0, "clang", 0.3, 0.6 }, { 0.05, "fade", 0.4, 0.8, 1 } }, -- from B
	bud = { { 0, "clang", 0.3, 0.6 }, { 0.08, "stepGrass", 0.5, 0.8 }, { 0.35, "stepGrass", 0.4, 0.95 }, { 1, "whoosh", 0.4, 0.8 } },
	thorn = { { 0, "clang", 0.35, 0.6 }, { 0, "thornCrack", 0.8, 0.8 }, { 0.22, "stepGrass", 0.3, 0.8 }, { 1.1, "whoosh", 0.5, 0.7 } },
	bloom = { { 0, "clang", 0.35, 0.6 }, { 1, "bell", 0.6, 1 }, { 1.95, "clang", 0.2, 0.9 } },
	heart = { { 0, "clang", 0.4, 0.5 }, { 0, "bell", 0.9, 0.6 }, { 0.25, "drum", 0.6, 0.8, 1.2 }, { 0.6, "drum", 0.7, 0.7, 1.4 } },
}
for i = 0, 5 do -- the vines tear loose
	table.insert(CUES.start, { 0.38 + i * 0.035, "thornCrack", 0.4, 1.4 + i % 3 * 0.15, 0.2 })
end
for i = 0, 15 do -- the panes land
	table.insert(CUES.bloom, { GLASS.at + i * GLASS.step, "stepIce", 0.25, 1.7, 0.08 })
end
local function cues(list, from, to)
	for _, c in list do
		if from < c[1] and to >= c[1] then
			local s = Kit.sound(c[2], nil, c[3], c[4])
			if c[5] then
				Kit.tail(s, c[5], 0.25)
			end
		end
	end
end

----- the words of the spin: their top and height -----
local function layWords()
	local big = ST.tier == "heart"
	local fs, ts, top = (if small then 46 else 124 * U) * (if big then 1.25 else 1), if small then 17 else 28 * U, H * (if small then 0.74 else 0.79)
	local h = fs * 1.1 + ts * 1.5
	words.Position, words.Size = UDim2.fromScale(0.5, (top + h / 2) / H), UDim2.fromOffset(W, h)
	-- (the mock's sizes are letter heights, a TextSize is the line's: 1.35 times for Fondamento, 1.23 for Merriweather)
	wordScale.Scale = fs * 0.0135
	word.Size = UDim2.fromOffset(W / wordScale.Scale, fs * 1.1 / wordScale.Scale)
	tap.TextSize, tap.Size = ts * 1.23, UDim2.new(1, 0, 0, ts * 1.4)
	word.TextColor3, wordEdge.Enabled = if big then hex("fff3d0") else TIERS[ST.tier].hi, big
	skipTag.Position, skipTag.Size, skipTag.TextSize = if small then UDim2.new(1, -24, 0, 4) else UDim2.new(1, -40 * U, 0, 16 * U), if small then UDim2.fromOffset(84, 46) else UDim2.fromOffset(122 * U, 72 * U), if small then 21 else 34 * U
	return top, h
end

----- one frame -----
local function size()
	local v = gui.AbsoluteSize
	W, H = max(v.X, 1), max(v.Y, 1)
	small = H < 500 or W < H
	lite = small or low -- (the phone set of effects)
	U = min(W / 1920, H / 1080) * (if small then 1.15 else 1)
end
-- the spin is over, or skipped. Skipped before the burst: the result page at once, and the finale plays there from its start. The light is one swell either way
local function finish()
	local early = ST.q >= OFF and not reduced
	ST.spin, ST.skipped = false, ST.t < TL[ST.tier].E
	if reduced then
		ST.q = 20
	elseif early then
		ST.q, ST.phase, ST.aside, ST.plate, ST.quiet = 0, 0.5, 1, 1, 0.45
		cues(CUES[ST.tier], -1, 0)
	end
	ST.bloom, ST.thin = 1, 1
	words.Visible, skipTag.Visible = false, false
	Ui.play("bell", 0.25)
	local co = waiting :: thread
	waiting, ST.landing = nil, true
	task.spawn(co) -- (the caller draws its result page now)
	ST.landing = false
	if early then
		ST.move = 1
	end
	if reduced then
		ST.ring = home()
		ST.ring.a = 0
	end
end
local function frame(dt)
	drawn = 0
	local spin, T, rm = ST.spin, TL[ST.tier], reduced
	local still = if STUDIO and spin then player:GetAttribute("SpinHold") else nil -- (tests: the spin stands still at this second)
	if still then
		dt = cl(still - ST.t, 0, dt)
	end
	if not rm then
		ST.now += dt
	end
	if spin then
		local was = ST.t
		ST.t += dt
		if not rm then
			cues(CUES.start, was, ST.t)
			cues(if ST.tier == "heart" then CUES.dark else CUES.stop, was - T.H, ST.t - T.H)
			if ST.t >= T.B and ST.q >= OFF then
				ST.q, ST.phase = 0, 0.5
				cues(CUES[ST.tier], -1, 0)
				ambient(if ST.tier == "heart" then C["8a5a1c"] else TIERS[ST.tier].room)
			end
			if ST.tier == "heart" and ST.q > 2.2 and ST.q < OFF then -- gold room until 2.2 s, then violet
				ambient(TIERS.heart.room)
			end
		end
	end
	if ST.q < OFF and not rm then
		local was = ST.q
		ST.q += dt * (if ST.skipped and not spin and ST.q < T.E - T.B then 2.5 else 1) -- skipped: the finale plays 2.5 times as fast on the result page
		cues(CUES[ST.tier], was, ST.q)
	end
	local t, p = ST.t, ST.phase
	local pre = spin and not rm and t < T.B
	local held = if pre then io(seg(t, T.H - 0.1, T.H + 0.12)) else 0
	local V = if pre then speed(t, T) else 0
	-- the breath. It travels: coals first, the hedge light climbs from 1.5 to 2.7 s, then the middle and the wreath, 0.9 s after the coals
	ST.rate += ((if pre then 2.2 + 3.2 * V elseif ST.press > 0 then 2.8 else 1) - ST.rate) * min(1, dt * 6)
	ST.hold += (held - ST.hold) * min(1, dt * 14)
	if rm then
		ST.coal, ST.breath, ST.swell = 0.5, 0.5, 0.5
	else
		ST.phase = (p + dt / BREATH * ST.rate * (1 - held)) % 1
		ST.coal, ST.breath, ST.swell = lerp(wave(p), 0.3, ST.hold), lerp(wave(p - 0.9 / BREATH), 1, ST.hold), lerp(wave(p - 0.45 / BREATH), 1, ST.hold)
	end
	ST.edge = if rm or pre or ST.q < 1 or p > 0.5 then 1 else seg(p * BREATH, 1.5, 2.7)
	local calm = if rm then 0.6 elseif p < 0.5 then 1 else 1 - 0.7 * io((p - 0.5) / 0.5)
	-- at speed the hedges burn with the ring. While the breath is held their light drains to 30%
	ST.lit = (if pre then max(calm * (1 - seg(t, 0, 0.4)), 0.25 + 0.75 * V * (1 - held)) * lerp(1, 0.3, ST.hold) elseif ST.q < 1 then 1 else calm) * (1 - ST.dark * 0.8)
	if not rm then -- embers rise on the in-breath
		ST.out += ((if p > 0.5 then sin((p - 0.5) / 0.5 * PI) else 0) - ST.out) * min(1, dt * 4)
		ST.flow += dt * (0.45 + (if p < 0.4 then 1.5 * sin(p / 0.4 * PI) else 0) + 0.9 * ST.press + 3 * V + (if ST.q < 0.6 then 5 * (1 - ST.q / 0.6) else 0)) * (1 - 0.97 * held)
		local mouse, k = UserInputService:GetMouseLocation(), min(1, dt * 3)
		ST.px += ((if small then sin(ST.now * 0.31) * 0.16 else cl(mouse.X / W) - 0.5) - ST.px) * k
		ST.py += ((if small then 0 else cl(mouse.Y / H) - 0.5) - ST.py) * k
	end
	ST.amb[3] = min(1, ST.amb[3] + dt * (if rm then 5 else 2.6))
	local page: any = shown or {}
	local res, b, q = page.result == true, ST.breath, ST.q
	local q0 = if q < OFF then q else 0
	local dark = if ST.tier ~= "heart" or rm then 0 elseif spin then (if t < T.H then 0 else io(seg(t, T.H, T.H + 0.5)) * (1 - 0.9 * seg(q0, 0, 0.2) + 0.3 * seg(q0, 2.2, 3))) elseif res then 0.36 else 0
	ST.dark += (dark - ST.dark) * min(1, dt * (if spin then 20 else 5))
	if ST.dark < 0.003 then
		ST.dark = 0
	end
	ST.thin = cl(ST.thin + (if ST.bloom > 0 or ST.dark > 0.1 then dt * 6 else -dt))
	-- shake: at most 5 px on a 1080 screen, smooth, never in reduced motion
	local amp = U * (if rm or not spin then 0 elseif t < T.H then 3 * speed(t, T) + (if t > 0.15 and t < WIND then 1.2 else 0) elseif t < T.B then (if ST.tier == "heart" then 1.3 * seg(t, T.H + 0.2, T.B) else 0) else 5 * exp(-(t - T.B) * 4.5))
	SX, SY = (sin(t * 61) * 0.8 + sin(t * 37) * 0.2) * amp, cos(t * 53) * amp * 0.7
	-- the wreath glides to where the page wants it
	ST.move = min(1, ST.move + dt / (if rm then 0.01 elseif spin then 0.42 else 0.5))
	local h = home()
	local f, e = ST.from or h, io(ST.move)
	ST.ring = { x = lerp(f.x, h.x, e), y = lerp(f.y, h.y, e), s = lerp(f.s, h.s, e), a = if rm then ST.ring.a + (h.a - ST.ring.a) * min(1, dt * 9) else lerp(f.a, h.a, e) }
	-- on the result page the rays and roots fall back to 25%, the hedges stand aside and a dark plate comes up behind the words
	local pane = if not spin and page.side and page.side.Parent then page.side else nil
	local ease = if ST.first then 1 else min(1, dt * 6)
	ST.quiet += ((if not res or spin then 1 elseif q > T.E - T.B - 0.4 then 0.25 else 0.45) - ST.quiet) * ease
	ST.aside += ((if not spin and (pane or not page.art) then 1 else 0) - ST.aside) * ease
	ST.plate += ((if pane then 1 else 0) - ST.plate) * ease
	ST.bare += ((if not spin and not page.art and not page.vines then 1 else 0) - ST.bare) * ease -- (a page of words only: no hedges)
	ST.roots += ((if ST.tier ~= "heart" or rm then 0 elseif spin then (if t >= T.H then 1 else 0) elseif res then ST.quiet else 0) - ST.roots) * min(1, dt * (if spin then 20 else 6))
	ST.bloom = if (if spin then not rm and t >= T.B else res) then 1 else max(0, ST.bloom - dt * 2.2)
	if not spin and ST.bloom <= 0 then
		ST.q = OFF
	end
	local pull = if rm then 0 elseif pre then 0.55 * out3(seg(t, 0, WIND)) * (1 - seg(t, WIND, WIND + 0.14)) - 0.2 * V * (1 - held) + held * 0.8 elseif q < 3 then -0.55 * spring(q, 9, 3.4) + 0.8 * (1 - seg(q, 0, 0.1)) else 0
	local top, high, px, py, pw, ph = 0, 0, 0, 0, 0, 0
	KEEP = nil
	if pane then -- (the words, and the red line and buttons under them)
		local c = pane.AbsolutePosition - gui.AbsolutePosition
		px, py, pw, ph = c.X, c.Y, pane.AbsoluteSize.X, pane.AbsoluteSize.Y * (if small then 1.92 else 1.58)
		KEEP = { px, py, px + pw, py + ph, ST.plate }
	elseif spin and not rm and t >= T.B and word.Text ~= "" then
		top, high = layWords()
		KEEP = { W * 0.33, top, W * 0.67, H, 1 }
	end
	backdrop(b, V)
	loose(b)
	hedges(V * (1 - held), pull)
	if ST.tier == "heart" then
		darkRoom(if spin then t - T.H else 99, q0, ST.dark)
	end
	if ST.ring.a > 0.004 or q < 1.6 then -- (skipped onto a page with no wreath: the swell of light still comes)
		wreathAt(ST.ring, b)
	end
	if pane then
		D(S.plate, px + pw / 2, py + ph / 2, pw * 1.62, ph * 1.75, 0, 0.6 * ST.plate, PLATE)
	elseif high > 0 then
		local w0 = if ST.tier == "heart" then 0.7 elseif ST.tier == "bloom" then 1.08 else 0.2
		local w = backOut(seg(q, w0, w0 + (if ST.tier == "heart" then 0.45 else 0.3)), 2)
		local a = 1 - cl(w)
		words.Visible, wordsScale.Scale = a < 1, 0.6 + 0.4 * w
		word.TextTransparency, tap.TextTransparency, wordEdge.Transparency = a, a, a
		D(S.plate, W / 2, top + high / 2, word.TextBounds.X * wordScale.Scale * 1.9, high * 2, 0, 0.55 * (1 - a), PLATE)
	end
	skipTag.Visible = spin and not rm and t >= SKIP
	sweep()
	ST.first = false
	if air then -- the slow breath of the place, and the rush of the ring: one sound
		air.Volume, air.PlaybackSpeed = if rm then 0 else (0.02 + 0.05 * ST.coal + 0.4 * V) * (1 - held), 0.8 + 1.3 * V
	end
	if spin and t >= (if rm then 0.2 else T.E) then
		finish()
	end
end

local slow, count = 0, -60
local function step(dt)
	if SpinStage.onFrame then
		SpinStage.onFrame(dt)
	end
	local t0 = os.clock()
	dt = min(dt, 0.1)
	frame(dt)
	-- over 20 ms a frame for a whole second (not the first one): the phone set of effects, until the screen closes
	count += 1
	if count > 0 then
		slow += dt
		if slow >= 1 then
			if slow / count > 0.02 and not low then
				low = true
				size()
			end
			slow, count = 0, 0
		end
	end
	if STUDIO and (drawn > most or os.clock() - t0 > worst) then -- (tests: since the last spin began)
		most, worst = max(most, drawn), max(worst, os.clock() - t0)
		gui:SetAttribute("Most", most)
		gui:SetAttribute("WorstMs", worst * 1000)
		if most > 120 then
			warn(`[SpinStage] more than 120 pictures at once: {most} in {ST.tier} at {ST.t}`)
		end
	end
end

----- the calls -----
SpinStage.loaded = false -- every picture is here: SPIN may be pressed
SpinStage.onLoad = nil :: (() -> ())?
SpinStage.onFrame = nil :: ((number) -> ())?

function SpinStage.page(o: any)
	local was = shown
	shown = o
	if o.result then
		if not ST.landing and not (was and was.result) then -- (a result that waited: its finale settled long ago)
			ST.q, ST.bloom, ST.thin, ST.tier, ST.key, ST.skipped = 20, 1, 1, o.tier, o.key, false
			if o.key then
				S.symbol[1].l.Image = SpinStage.image("em_" .. o.key)
			end
		end
	elseif o.art then
		ST.shown, ST.shownTier = o.key, o.tier
		if o.key then
			S.shown[1].l.Image = SpinStage.image("em_" .. o.key)
		end
	end
	if ST.first then
		ST.amb = { o.tint, o.tint, 1 }
		return
	end
	ambient(o.tint)
	if ST.landing or not was or (was.art == nil) ~= (o.art == nil) or (was.side == nil) ~= (o.side == nil) then -- (not for the same page drawn again)
		moveRing()
	end
end
-- how much of the page's words may show: a result's wait until the wreath is nearly there
function SpinStage.words(): number
	return if shown and shown.result and not reduced then seg(ST.move, 0.5, 0.95) else 1
end
function SpinStage.press(on: boolean)
	ST.press = if on and not reduced then 1 else 0
end

function SpinStage.spin(o: any)
	ST.spin, ST.t, ST.q, ST.key, ST.tier, ST.bloom, ST.press, ST.dark, ST.skipped = true, 0, OFF, o.key, o.tier, 0, 0, 0, false
	if not (shown and shown.art) then
		ST.shown, ST.shownTier = nil, "seed"
	end
	if o.key then
		S.symbol[1].l.Image = SpinStage.image("em_" .. o.key)
	end
	ST.pool = {}
	for _, key in RACES do
		if o.pool[key] then
			table.insert(ST.pool, key)
		end
	end
	word.Text = o.word
	layWords()
	most, worst = 0, 0
	moveRing()
	waiting = coroutine.running()
	coroutine.yield()
end
function SpinStage.skip(): boolean
	if not ST.spin or ST.t < SKIP then
		return false
	end
	finish()
	return true
end

-- first what the pages and the wind-up show, then the rest, before SPIN can be pressed
local FIRST = { "ring", "ring_fast", "ring2", "ring2_fast", "ring3", "ring3_fast", "disc", "glow", "shock", "dot", "streak", "flake", "fan", "smoke", "hedge", "hedgelight", "whip", "whip_fast", "plate" }
local function ready()
	if not SpinStage.loaded then
		SpinStage.loaded = true
		if SpinStage.onLoad then
			SpinStage.onLoad()
		end
	end
end
local function load()
	local first, rest = {}, {}
	for name in IDS do
		table.insert(if table.find(FIRST, name) or string.sub(name, 1, 3) == "sp_" then first else rest, SpinStage.image(name))
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, first)
	pcall(ContentProvider.PreloadAsync, ContentProvider, rest)
	-- a fetched picture still comes up to 0.3 s late the first time it is drawn: each is drawn once, under the dark
	local warm = Ui.make("Frame", { Name = "Warm", Size = UDim2.fromOffset(8, 8), BackgroundTransparency = 1, ZIndex = 0, Parent = gui })
	for _, list in { first, rest } do
		for _, image in list do
			Ui.make("ImageLabel", { Image = image, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = warm })
		end
	end
	task.wait(0.5)
	for _, l in warm:GetChildren() do
		while not l.IsLoaded and not SpinStage.loaded do
			task.wait()
		end
	end
	warm.Visible = false -- (kept: it holds the pictures)
	ready()
end
function SpinStage.open(isReduced: boolean)
	reduced, low, slow, count = isReduced, false, 0, -60
	reset()
	if not S.disc then
		build()
		task.spawn(load)
		task.delay(10, ready) -- (a picture that never comes must not lock SPIN)
	end
	gui.Enabled = true
	size()
	air = Ui.sound("wind", 0, true)
	air:Play()
	loop = loop or RunService.RenderStepped:Connect(step)
end
function SpinStage.close()
	if loop then
		loop:Disconnect()
		loop = nil
	end
	if air then
		air:Stop()
		air = nil
	end
	gui.Enabled = false
	words.Visible, skipTag.Visible = false, false
	sweep() -- (nothing was drawn since the last frame: all of them hide)
	shown, ST.spin = nil, false
	local co = waiting
	waiting = nil
	if co then
		task.spawn(co)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	if gui.Enabled then
		size()
		ST.from, ST.move = nil, 1
	end
end)

return SpinStage
