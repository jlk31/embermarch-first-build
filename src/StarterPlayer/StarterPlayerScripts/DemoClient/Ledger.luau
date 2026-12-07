--!nonstrict
-- Ledger
-- The Blood Ledger (emb_notes/races/blood_ledger/brief.md, owner approved 2026-12-03): the spin screen's look. A burnt
-- register on a table in the dark, one candle, and your blood is the ink. DemoClient.Bloodline asks the server and
-- decides; this only draws, and plays what the server has already answered.
--   open(reduced) / close()
--   show(o)   the page. o.kind: "rest", "result" (Bloodline lays the words in o; o.tier is the word, o.rank the tier), "other" (Bloodline's own pages, drawn
--             over the book under a dark wash)
--   spin(o)   yields until the new name is written, or skipped: { tier, key = a race (its baked name), name, again = not the
--             first spin of this session (only then does a skip count) }
--   skip()    a click or Space during the spin: true when it jumped to the written result (the same result)
--   tear()    yields while a thrown away name is torn and sinks into the paper
--   loaded / onLoad / onFrame
-- Art: blood_ledger/uploaded_ids.json. Every piece sits on one 1920x1080 page and is already turned 3.5 degrees with the
-- book; live words are TextLabels turned -3.5 round the same point (turn below).
-- Betas (Studio only, listed for the review before the public game): ParticleEmitter2D (UI particles) throws the wax crumbs
-- and the Common ash. Live and new: Path2D arc length (the drop's constant speed), StyleSheet :Hover rules (the one
-- hover), UIShadow Text, AudioPlayer + AudioFilter (the room tone dies), Color3:GetContrastRatio (Studio asserts).
-- Studio: the player's attribute SpinHold = s stops a spin at that second; the gui's WorstMs, Frames and Memory measure it.
-- Container: StarterPlayerScripts.DemoClient

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local TextService = game:GetService("TextService")
local Stats = game:GetService("Stats")

local modules = script.Parent
local Kit = require(modules.Kit)
local Ui = Kit.Ui

local Ledger = {}
Ledger.loaded = false -- every picture is here: Spin may be pressed
Ledger.onLoad = nil :: (() -> ())?
Ledger.onFrame = nil :: ((number) -> ())?

local STUDIO = RunService:IsStudio()
local player = Players.LocalPlayer
local hex = Color3.fromHex

----- the art (uploaded_ids.json: box = x, y, w, h on the page; rect = the sprite in its sheet) -----
local function id(n: number): string
	return "rbxassetid://" .. n
end
local PLATES = {
	high = { 73266926741076, 108197439165594, 83729688161693, 90383868016897 },
	low = { 96952766280593, 137127363888823, 117019514216449, 104346579228018 },
	out = { 110628170461968, 124556559287574, 90885131578640, 111982669593959 },
}
local TILE = { { 0, 0 }, { 958, 0 }, { 0, 538 }, { 958, 538 } } -- 962 x 542 each, 4 px shared: drawn cut to 960 x 540 so a half-seen plate shows no seam
local CURSOR = { plain = id(137058378879271), ink = id(110645641269070), wax = id(106456861018535) }
local PARTICLE = { ash = id(105012047342726), crumb = id(126607142529926) } -- (16 px sprites, 64 px files: ParticleEmitter2D takes no ImageRect)
local ART = {
	live = { id=99387802406175, box={681,177,489,869} },
	road = { id=104926020560474, box={746,408,432,607} },
	name_ashgraft = { id=77352642366338, box={1175,341,420,149} },
	name_giltsap = { id=85680070073298, box={1175,356,350,133} },
	name_glasswood = { id=85826180235986, box={1174,338,531,126} },
	name_hedgekin = { id=84475783151376, box={1175,342,462,152} },
	name_ironbark = { id=139579917712543, box={1175,342,435,125} },
	name_roseheir = { id=136350320954646, box={1174,345,431,121} },
	name_sloeborn = { id=130277995424576, box={1175,353,438,114} },
	name_veinwarden = { id=89473773943515, box={1170,337,589,126} },
	name_scion_burn = { id=87680686422906, box={1170,372,542,183} },
	name_scion_gilt = { id=83201679327849, box={1177,376,528,179} },
	seal_spin_H = { id=100370740188478, box={1237,662,235,232} },
	seal_use_H = { id=74390077985867, box={1222,878,201,197} },
	flame = { id=90629613407067, box={171,226,128,128}, cell=128, n=16 },
	seal_crumble = { id=103919410613446, box={1237,662,235,232}, cell=232, n=16 },
	thorn_grow = { id=96590284855870, cell=64, n=16 },
	sear = { id=123909644311886, rect={2,2,441,616}, box={741,404,441,616}, tint="723E1D" },
	grain = { id=123909644311886, rect={447,2,256,256} },
	drop_light = { id=123909644311886, rect={2,622,330,240}, tint="C9702D", show={660,480} },
	seal_spin_L = { id=123909644311886, rect={336,622,235,232}, box={1237,662,235,232} },
	seal_spin_Hw = { id=123909644311886, rect={575,622,235,232}, box={1237,662,235,232} },
	seal_spin_Lw = { id=136856625934374, rect={2,2,235,232}, box={1237,662,235,232} },
	seal_spin_rim = { id=136856625934374, rect={241,2,235,232}, box={1237,662,235,232}, tint="FFE2B8" },
	seal_spin_shade = { id=136856625934374, rect={480,2,235,232}, box={1237,662,235,232} },
	seal_use_L = { id=136856625934374, rect={719,2,201,197}, box={1222,878,201,197} },
	seal_use_Hw = { id=136856625934374, rect={2,238,201,197}, box={1222,878,201,197} },
	seal_use_Lw = { id=136856625934374, rect={207,238,201,197}, box={1222,878,201,197} },
	seal_use_rim = { id=136856625934374, rect={412,238,201,197}, box={1222,878,201,197}, tint="FFE2B8" },
	seal_use_shade = { id=136856625934374, rect={617,238,201,197}, box={1222,878,201,197} },
	ribbon_close_H = { id=136856625934374, rect={2,439,337,143}, box={1521,0,337,143} },
	ribbon_later_H = { id=136856625934374, rect={343,439,337,143}, box={1521,0,337,143} },
	ribbon_close_L = { id=136856625934374, rect={684,439,337,143}, box={1521,0,337,143} },
	ribbon_later_L = { id=136856625934374, rect={2,586,337,143}, box={1521,0,337,143} },
	stub_color_H = { id=136856625934374, rect={343,586,232,142}, box={371,789,232,142} },
	stub_color_L = { id=136856625934374, rect={579,586,232,142}, box={371,789,232,142} },
	stub_color_rim = { id=136856625934374, rect={2,733,232,142}, box={371,789,232,142}, tint="FFE2B8" },
	stub_color_shade = { id=136856625934374, rect={238,733,232,142}, box={371,789,232,142} },
	stub_race_H = { id=136856625934374, rect={474,733,240,128}, box={323,524,240,128} },
	stub_race_L = { id=136856625934374, rect={718,733,240,128}, box={323,524,240,128} },
	stub_race_rim = { id=136856625934374, rect={2,879,240,128}, box={323,524,240,128}, tint="FFE2B8" },
	stub_race_shade = { id=136856625934374, rect={246,879,240,128}, box={323,524,240,128} },
	coal = { id=136856625934374, rect={490,879,128,128} },
	stub_skill_H = { id=136856625934374, rect={622,879,170,123}, box={389,623,170,123} },
	stub_skill_L = { id=136856625934374, rect={796,879,170,123}, box={389,623,170,123} },
	stub_skill_rim = { id=96127054377342, rect={2,2,170,123}, box={389,623,170,123}, tint="FFE2B8" },
	stub_skill_shade = { id=96127054377342, rect={176,2,170,123}, box={389,623,170,123} },
	stub_perks_H = { id=96127054377342, rect={350,2,171,109}, box={371,715,171,109} },
	stub_perks_L = { id=96127054377342, rect={525,2,171,109}, box={371,715,171,109} },
	stub_perks_rim = { id=96127054377342, rect={700,2,171,109}, box={371,715,171,109}, tint="FFE2B8" },
	stub_perks_shade = { id=96127054377342, rect={2,129,171,109}, box={371,715,171,109} },
	smoke_0 = { id=96127054377342, rect={177,129,48,96}, tint="8C8C99" },
	smoke_1 = { id=96127054377342, rect={229,129,48,96}, tint="8C8C99" },
	ribbon_rim = { id=96127054377342, rect={281,129,282,95}, box={1536,33,282,95}, tint="FFE2B8" },
	ribbon_shade = { id=96127054377342, rect={567,129,282,95}, box={1536,33,282,95} },
	soot = { id=96127054377342, rect={2,242,256,64}, tint="3A3432" },
	bead = { id=96127054377342, rect={262,242,256,64}, box={203,298,64,64}, n=4 },
	stroke_tear = { id=96127054377342, rect={522,242,496,61}, box={1151,371,496,61}, tint="030202" },
	hint_skip = { id=96127054377342, rect={2,310,294,57}, box={1525,693,294,57}, tint="030202" },
	gline_burn = { id=96127054377342, rect={300,310,657,53}, box={1188,528,657,53}, tint="030101" },
	stroke_slash = { id=96127054377342, rect={961,310,54,50}, box={1441,704,54,50}, tint="030202" },
	hint_space = { id=96127054377342, rect={2,371,88,49}, box={1442,857,88,49}, tint="030202" },
	stroke_strike = { id=96127054377342, rect={94,371,201,48}, box={853,852,201,48}, tint="030202" },
	drop_hot = { id=96127054377342, rect={299,371,48,48} },
	drop_cold = { id=96127054377342, rect={351,371,48,48} },
	hint_esc = { id=96127054377342, rect={403,371,57,40}, box={1608,116,57,40}, tint="030202" },
	gline_gilt = { id=96127054377342, rect={2,424,633,39}, box={1194,535,633,39} },
	stroke_knife = { id=96127054377342, rect={639,424,257,32}, box={1409,987,257,32}, tint="030202" },
	vein = { id=96127054377342, rect={2,467,128,32}, tint="B03619" },
	stroke_scratch = { id=96127054377342, rect={134,467,261,28}, box={1151,156,261,28}, tint="030202" },
	stroke_under_myraces = { id=96127054377342, rect={399,467,184,28}, box={1660,788,184,28}, tint="030202" },
	stroke_under_chances = { id=96127054377342, rect={587,467,161,27}, box={1664,727,161,27}, tint="030202" },
	ash_flake = { id=96127054377342, rect={752,467,16,16}, tint="6E665C" },
	wax_crumb = { id=96127054377342, rect={772,467,16,16}, tint="1B1513" },
}

----- the palette (brief 4) -----
local DARK = hex("0b0a0d")
local INK, OLD, RED = hex("1c1512"), hex("2a1c12"), hex("5a0e09") -- fresh ink; the old race block in heavier brown (tweak 4); loss, Throw away, Sure?
local PAPER_LOW, PAPER_LIT = hex("a8936e"), hex("c9b48c")
local COLD = hex("8c8494") -- the skip note in the dark: the cold fill catches it like the ribbon's thread
local INK_TINT, OLD_TINT = hex("030202"), hex("210d02") -- (white ink images are alpha over, so their tints are darker than a TextLabel's ink)
local FON = Font.fromEnum(Enum.Font.Fondamento)
local MER = Font.fromEnum(Enum.Font.Merriweather)
if STUDIO then -- every word stays readable on the paper under it (brief 4: 4.5; 7 for the old race block and the notes)
	for _, c in { { INK, PAPER_LOW, 4.5, "fresh ink, low candle" }, { RED, PAPER_LOW, 4.5, "red ink, low candle" }, { OLD, PAPER_LIT, 7, "the old race block" }, { INK, PAPER_LIT, 7, "notes on lit paper" } } do
		local r = c[1]:GetContrastRatio(c[2])
		assert(r >= c[3], `[Ledger] {c[4]}: contrast {r} is under {c[3]}`)
	end
end

----- numbers and curves -----
local min, max, sin, floor = math.min, math.max, math.sin, math.floor
local function cl(x, a, b)
	return max(a or 0, min(b or 1, x))
end
local function lerp(a, b, t)
	return a + (b - a) * t
end
local function seg(t, a, b)
	return cl((t - a) / (b - a))
end
local function io(t)
	return t * t * (3 - 2 * t)
end
local function bump(t, a, d)
	return sin(seg(t, a, a + d) * math.pi)
end
local function hash(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 9973
	end
	return h / 9973
end
-- one breath of the candle, 5.5 s: 40% in, 10% held, 50% out
local function breath(t)
	local p = (t / 5.5) % 1
	return if p < 0.4 then io(p / 0.4) elseif p < 0.5 then 1 else 1 - io((p - 0.5) / 0.5)
end
-- the drop's run, u = 0..1 of its time to 0..1 of its length: speeds up over the first 10%, then one speed, sinks in over the last 8%
local V = 1 / 0.91
local function run(u)
	if u < 0.1 then
		return V * u * u * 5
	elseif u < 0.92 then
		return V * (u - 0.05)
	end
	local d = min(u, 1) - 0.92
	return V * (0.87 + d - d * d / 0.16)
end
assert(math.abs(run(1) - 1) < 1e-6 and math.abs(run(0.5) - run(0.4) - V * 0.1) < 1e-6, "[Ledger] the run's curve")
-- a soft edge for a UIGradient: seen (0) before f, gone (1) after f + soft; hide turns it round
local function edge(f, soft, hide)
	local xs = { 0 }
	for _, x in { f, f + soft } do
		if x > xs[#xs] + 1e-3 and x < 1 - 1e-3 then
			table.insert(xs, x)
		end
	end
	table.insert(xs, 1)
	local kp = {}
	for i, x in xs do
		local v = cl((x - f) / soft)
		kp[i] = NumberSequenceKeypoint.new(x, if hide then 1 - v else v)
	end
	return NumberSequence.new(kp)
end

-- the book is turned 3.5 degrees counter-clockwise round (1120, 560): a place on the book, before its turn, on the page
local CO, SI = math.cos(math.rad(3.5)), math.sin(math.rad(3.5))
local function turn(x, y)
	local dx, dy = x - 1120, y - 560
	return 1120 + dx * CO + dy * SI, 560 - dx * SI + dy * CO
end

----- times in s from the press. F the drop falls, L it lands, R it sinks into the twig end, N the name starts, W it is
----- written, E the result page; low = the candle at its lowest (brief 6: a dimmed candle always means that rarity) -----
local TL = {
	seed = { F = 0.3, L = 0.7, R = 1.6, N = 1.6, W = 2.6, E = 2.6, low = 1, road = { hex("3a3432"), 0.5 } },
	bud = { F = 0.35, L = 0.8, R = 1.9, N = 1.9, W = 3.2, E = 3.2, low = 1, road = { INK_TINT, 0.6 } },
	thorn = { F = 0.4, L = 0.9, R = 2.5, N = 2.8, W = 4.6, E = 4.6, low = 0.45, road = { hex("1c0501"), 0.9 } },
	bloom = { F = 0.6, L = 1.1, R = 3.6, N = 4, W = 6.5, E = 6.5, low = 0.25, road = { hex("1a2230"), 0.8 } },
	heart = { F = 1.3, L = 1.9, R = 5.4, N = 6.4, W = 8.8, E = 11.2, low = 0.04, road = { hex("1c0501"), 0.9 } },
}
Ledger.TIMES = TL
local PATH = { { 760, 985 }, { 742, 860 }, { 770, 720 }, { 850, 610 }, { 930, 520 }, { 1060, 460 }, { 1178, 440 } } -- brief 2: one path, every rarity
local TWIGS = { { 850, 840 }, { 555, 420 }, { 562, 690 }, { 780, 330 }, { 600, 560 }, { 960, 700 }, { 640, 900 } } -- old names, newest first
-- sounds (Kit stand-ins, brief 7): { s, name, volume, pitch, ring for }
local CUES = {
	seed = { { 0.72, "click", 0.3, 0.6 }, { 0.75, "fade", 0.3, 1.6, 0.9 }, { 1.62, "paper", 0.45, 1.3 }, { 2.3, "fade", 0.25, 0.6, 0.8 } },
	bud = { { 0.82, "click", 0.3, 0.6 }, { 1, "stepWood", 0.35, 0.5 }, { 1.95, "paper", 0.45, 1.3 }, { 2.6, "stepWood", 0.4, 0.45 } },
	thorn = { { 0.92, "click", 0.3, 0.6 }, { 0.95, "rumble", 0.35, 0.8, 1.6 }, { 2.85, "paper", 0.45, 1.2 } },
	bloom = { { 1.12, "click", 0.3, 0.6 }, { 1.2, "stepIce", 0.25, 1.7 }, { 4.05, "paper", 0.4, 1.1 }, { 5.4, "stepIce", 0.3, 1.5 } },
	heart = { { 1.92, "heartbeat", 0.8, 0.85, 0.7 }, { 1.95, "fade", 0.15, 0.7, 2 }, { 6.45, "flame", 0.12, 0.6, 1.5 }, { 8.8, "bell", 0.9, 0.6, 4 } },
}
for i = 0, 5 do -- Rare: the thorns click up one by one
	table.insert(CUES.thorn, { 3.3 + i * 0.22, "thornCrack", 0.3, 1.3 + (i % 3) * 0.1 })
end

----- the screen: the dark everywhere, and the 1920x1080 page scaled into the safe area -----
local back = Ui.screen("DemoLedgerDark", 30)
back.ScreenInsets = Enum.ScreenInsets.None
back.Enabled = false
Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = DARK, BorderSizePixel = 0, Active = true, Parent = back })
local gui = Ui.screen("DemoLedger", 31)
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.Enabled = false
local page = Ui.make("Frame", { Name = "Page", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1920, 1080), BackgroundTransparency = 1, Parent = gui })
local scale = Ui.make("UIScale", { Parent = page })
local function fit()
	local v = gui.AbsoluteSize
	scale.Scale = max(0.01, min(v.X / 1920, v.Y / 1080))
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

-- ZIndex: 1 plates, 2 the flame, 3 the drop's light (under the ink), 4 ink, 5 controls, 6 the drop, 7 the wash over other pages, 9 the opening dark
local function image(name, props)
	local a = ART[name]
	local l = Instance.new("ImageLabel")
	l.Name, l.BackgroundTransparency, l.Image, l.AutoLocalize = name, 1, id(a.id), false
	if a.rect then
		l.ImageRectOffset, l.ImageRectSize = Vector2.new(a.rect[1], a.rect[2]), Vector2.new(a.rect[3], a.rect[4])
	end
	if a.box then
		l.Position, l.Size = UDim2.fromOffset(a.box[1], a.box[2]), UDim2.fromOffset(a.box[3], a.box[4])
	end
	if a.tint then
		l.ImageColor3 = hex(a.tint)
	end
	local parent = page
	for k, v in props or {} do
		if k == "Parent" then
			parent = v
		else
			l[k] = v
		end
	end
	l.Parent = parent
	return l
end
local function grad(l, rotation)
	return Ui.make("UIGradient", { Rotation = rotation or 0, Transparency = NumberSequence.new(1), Parent = l })
end

----- the one hover (tweak 2), as StyleSheet rules: a control is a hit area tagged Hot (wax, ribbon, stubs) or Word (ink) -----
local sheet = Instance.new("StyleSheet")
sheet.Name = "LedgerStyle"
sheet.Parent = gui
Ui.make("StyleLink", { StyleSheet = sheet, Parent = gui })
local LIFT = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local function rule(selector, priority, props)
	local r = Instance.new("StyleRule")
	r.Selector, r.Priority = selector, priority
	r:SetProperties(props)
	for k in props do
		r:SetPropertyTransition(k, LIFT)
	end
	r.Parent = sheet
end
rule(".Hot > #Lift, .Word > #Lift", 1, { Position = UDim2.new() })
rule(".Hot:Hover > #Lift, .Word:Hover > #Lift", 2, { Position = UDim2.fromOffset(0, -3) })
rule(".Hot > #Lift > #Rim", 1, { ImageTransparency = 1 })
rule(".Hot:Hover > #Lift > #Rim", 2, { ImageTransparency = 0 })
rule(".Hot > #Shade", 1, { Position = UDim2.new() })
rule(".Hot:Hover > #Shade", 2, { Position = UDim2.fromOffset(2, 1) })
rule(".Hot > #Shade > ImageLabel", 1, { ImageTransparency = 1 })
rule(".Hot:Hover > #Shade > ImageLabel", 2, { ImageTransparency = 0 })
rule(".Word > #Lift > #Ink > UIShadow", 1, { Transparency = 1, Offset = UDim2.new() }) -- (no shadow on type at rest: brief 5)
rule(".Word:Hover > #Lift > #Ink > UIShadow", 2, { Transparency = 0.8, Offset = UDim2.fromOffset(2, 3) })

local hovered: Instance? = nil
local enter: { [Instance]: { any } } = setmetatable({}, { __mode = "k" }) :: any -- [hit] = { on enter, on leave }
local function point(b, kind)
	b.MouseEnter:Connect(function()
		if b:HasTag("Hot") or b:HasTag("Word") then
			hovered = b
			UserInputService.MouseIcon = CURSOR[kind]
			local e = enter[b]
			if e and e[1] then
				e[1]()
			end
		end
	end)
	b.MouseLeave:Connect(function()
		if hovered == b then
			hovered = nil
			UserInputService.MouseIcon = CURSOR.plain
			local e = enter[b]
			if e and e[2] then
				e[2]()
			end
		end
	end)
end
local function hot(b, on, tag)
	if on then
		b:AddTag(tag)
	else
		b:RemoveTag(tag)
		if hovered == b then
			hovered = nil
			UserInputService.MouseIcon = CURSOR.plain
		end
	end
end

-- a wax or vellum control: its picture lifts, its rim catches the candle, its shadow falls longer. hit = the part that
-- takes the mouse (x, y, w, h on the page, 60 px or taller); main, rim, shade = sprites
local controls = {}
local function control(name, hit, main, rim, shade, kind)
	local b = Ui.make("ImageButton", { Name = name, Image = "", BackgroundTransparency = 1, AutoButtonColor = false, Position = UDim2.fromOffset(hit[1], hit[2]), Size = UDim2.fromOffset(hit[3], hit[4]), ZIndex = 5, Visible = false, Parent = page })
	local function at(n, parent, props)
		local l = image(n, props)
		local box = ART[n].box
		l.Position, l.Parent = UDim2.fromOffset(box[1] - hit[1], box[2] - hit[2]), parent
		return l
	end
	local s = Ui.make("Frame", { Name = "Shade", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = b })
	at(shade, s) -- (no transparency set here: a property set in code would beat the StyleSheet)
	local lift = Ui.make("Frame", { Name = "Lift", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = b })
	local c = { b = b, main = at(main, lift, { Name = "Main" }), rim = at(rim, lift, { Name = "Rim" }), dim = 1, fn = nil }
	c.rimTint = c.rim.ImageColor3
	point(b, kind)
	b.Activated:Connect(function()
		if c.fn and b:HasTag("Hot") then
			c.fn()
		end
	end)
	controls[name] = c
	return c
end
local function centred(x, y, w, h) -- a hit area round a place on the book
	local cx, cy = turn(x, y)
	return { cx - w / 2, cy - h / 2, w, h }
end

----- the pieces that stay (made once) -----
local P: any = {}
local words: Frame
local path: Path2D
local function build()
	for _, state in { "out", "low", "high" } do
		P[state] = {}
		for i, n in PLATES[state] do
			local cx, cy = if TILE[i][1] > 0 then 2 else 0, if TILE[i][2] > 0 then 2 else 0
			P[state][i] = Ui.make("ImageLabel", { Name = "Plate_" .. state, Image = id(n), BackgroundTransparency = 1, AutoLocalize = false, ImageRectOffset = Vector2.new(cx, cy), ImageRectSize = Vector2.new(960, 540),
				Position = UDim2.fromOffset(TILE[i][1] + cx, TILE[i][2] + cy), Size = UDim2.fromOffset(960, 540), ZIndex = 1, Parent = page })
		end
	end
	-- the dark the candle leaves: over the plates, under the drop's light and the ink (the still of the Legendary spin is near black)
	P.night = Ui.make("Frame", { Name = "Night", BackgroundColor3 = DARK, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = page })
	P.flame = Ui.make("ImageLabel", { Name = "Flame", Image = id(ART.flame.id), BackgroundTransparency = 1, ImageRectSize = Vector2.new(128, 128), AnchorPoint = Vector2.new(0.5, 104 / 128), Position = UDim2.fromOffset(235, 330), Size = UDim2.fromOffset(128, 128), ZIndex = 2, Parent = page })
	P.bead = image("bead", { ImageRectSize = Vector2.new(64, 64), ZIndex = 2, Visible = false })
	P.light = image("drop_light", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(660, 480), ZIndex = 3, Visible = false })
	P.sear = image("sear", { ZIndex = 3, ImageTransparency = 0.45, Visible = false })
	P.live = image("live", { ZIndex = 4, ImageColor3 = INK_TINT })
	P.road = image("road", { ZIndex = 4, Visible = false })
	P.roadEdge = grad(P.road, -90)
	P.twigs = {}
	for i in TWIGS do
		P.twigs[i] = { img = Ui.make("ImageLabel", { Name = "Twig", BackgroundTransparency = 1, ImageColor3 = OLD_TINT, ZIndex = 4, Visible = false, Parent = page }), strike = image("stroke_strike", { ZIndex = 4, Visible = false }) }
	end
	P.worn = Ui.make("ImageLabel", { Name = "Worn", BackgroundTransparency = 1, ImageColor3 = INK_TINT, ZIndex = 4, Visible = false, Parent = page })
	P.new = Ui.make("ImageLabel", { Name = "New", BackgroundTransparency = 1, ImageColor3 = INK_TINT, ZIndex = 4, Visible = false, Parent = page })
	P.newEdge = grad(P.new)
	P.gilt = image("name_scion_gilt", { ZIndex = 5, Visible = false }) -- (over the burn, which shares ZIndex 4 with all ink; no control lies under the name)
	P.giltEdge = grad(P.gilt)
	P.soot = image("soot", { ZIndex = 4, ImageTransparency = 0.5, Visible = false })
	P.gburn = image("gline_burn", { ZIndex = 4, Visible = false })
	P.gburnEdge = grad(P.gburn)
	P.ggilt = image("gline_gilt", { ZIndex = 5, Visible = false })
	P.ggiltEdge = grad(P.ggilt)
	P.thorns = {}
	for i = 1, 6 do
		P.thorns[i] = Ui.make("ImageLabel", { Name = "Thorn", Image = id(ART.thorn_grow.id), BackgroundTransparency = 1, ImageRectSize = Vector2.new(64, 64), AnchorPoint = Vector2.new(0.5, 58 / 64), Size = UDim2.fromOffset(60, 60), ZIndex = 4, Visible = false, Parent = page })
	end
	P.tear = image("stroke_tear", { ZIndex = 4, Visible = false })
	P.tearEdge = grad(P.tear)
	P.scratch = image("stroke_scratch", { ZIndex = 4, ImageColor3 = hex("574f4a"), Visible = false })
	P.scratchEdge = grad(P.scratch)
	P.slash = image("stroke_slash", { ZIndex = 4, Visible = false })
	P.slashEdge = grad(P.slash)
	P.space = image("hint_space", { ZIndex = 4, Visible = false })
	P.esc = image("hint_esc", { ZIndex = 4, Visible = false })
	P.skipNote = image("hint_skip", { ZIndex = 4, Visible = false })
	P.coal = image("coal", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(64, 64), ZIndex = 4, Visible = false })
	P.cold = image("drop_cold", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(40, 40), ZIndex = 4, Visible = false })
	P.veins = {}
	for i = 1, 12 do
		P.veins[i] = image("vein", { AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(64, 16), ZIndex = 6, Visible = false })
	end
	P.drop = image("drop_hot", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(34, 34), ZIndex = 6, Visible = false })
	P.crumble = image("seal_crumble", { ImageRectSize = Vector2.new(232, 232), ZIndex = 5, Visible = false })
	words = Ui.make("Frame", { Name = "Words", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = page })
	P.wash = Ui.make("Frame", { Name = "Wash", BackgroundColor3 = DARK, BackgroundTransparency = 0.1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 7, Visible = false, Parent = page })
	P.curtain = Ui.make("Frame", { Name = "Curtain", BackgroundColor3 = DARK, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 9, Visible = false, Parent = page })
	P.curtainEdge = grad(P.curtain)
	-- the drop's road, laid as one Path2D: arc length gives the constant speed, so no fork can slow it (brief 9)
	path = Ui.make("Path2D", { Name = "Road", Visible = false, Parent = page })
	local pts = {}
	for i, p in PATH do
		local x, y = turn(p[1], p[2])
		local a, b = PATH[math.max(1, i - 1)], PATH[math.min(#PATH, i + 1)]
		local ax, ay = turn(a[1], a[2])
		local bx, by = turn(b[1], b[2])
		local tx, ty = (bx - ax) / 6, (by - ay) / 6 -- (Catmull-Rom tangents: a pen line, not corners)
		pts[i] = Path2DControlPoint.new(UDim2.fromOffset(x, y), UDim2.fromOffset(-tx, -ty), UDim2.fromOffset(tx, ty))
	end
	path:SetControlPoints(pts)
	-- the wax crumbs and the Common ash: UI particles (beta). A spawned emitter with no particles costs nothing
	P.crumbs = Ui.make("Frame", { Name = "Crumbs", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(120, 120), ZIndex = 6, Parent = page })
	P.ashes = Ui.make("Frame", { Name = "Ashes", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 16), ZIndex = 6, Parent = page })
	pcall(function()
		local function emitter(parent, tex, color, size, life, speed, rate, fall)
			local e = Instance.new("ParticleEmitter2D")
			e.TextureContent = Content.fromUri(tex)
			e.Color, e.Rate, e.Lifetime, e.Speed = ColorSequence.new(color), rate, NumberRange.new(life * 0.6, life), NumberRange.new(speed * 0.4, speed)
			e.SpreadAngle, e.Acceleration, e.RotSpeed, e.Rotation = 180, Vector2.new(0, fall), NumberRange.new(-180, 180), NumberRange.new(0, 360)
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 0.7) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.1), NumberSequenceKeypoint.new(1, 1) })
			e.ZIndex = 6
			e.Parent = parent
			return e
		end
		P.crumbE = emitter(P.crumbs, PARTICLE.crumb, hex("1b1513"), 12, 0.9, 260, 0, 900)
		P.ashE = emitter(P.ashes, PARTICLE.ash, hex("6e665c"), 9, 1.4, 30, 0, -20)
	end)
	-- the controls
	local seal = ART.seal_spin_H
	control("Spin", { seal.box[1] + 25, seal.box[2] + 25, 185, 180 }, "seal_spin_H", "seal_spin_rim", "seal_spin_shade", "wax")
	local use = ART.seal_use_H
	control("Use", { use.box[1] + 20, use.box[2] + 18, 160, 160 }, "seal_use_H", "seal_use_rim", "seal_use_shade", "wax")
	control("Ribbon", { 1536, 33, 282, 95 }, "ribbon_close_H", "ribbon_rim", "ribbon_shade", "wax")
	for _, e in { { "race", 545, 150 }, { "echo", 625, 130 }, { "trait", 700, 130 }, { "mark", 785, 130 } } do
		local n = ({ race = "race", echo = "skill", trait = "perks", mark = "color" })[e[1]]
		control("Stub_" .. e[1], centred(if e[1] == "race" then 430 else 445, e[2] + 16, e[3], 64), `stub_{n}_H`, `stub_{n}_rim`, `stub_{n}_shade`, "ink")
	end
	controls.Spin.wax, controls.Use.wax = image("seal_spin_Hw", { ImageTransparency = 1, Parent = controls.Spin.main.Parent }), image("seal_use_Hw", { ImageTransparency = 1, Parent = controls.Use.main.Parent })
	for _, n in { "Spin", "Use" } do
		local c = controls[n]
		c.wax.Position, c.wax.ZIndex, c.main.ZIndex, c.rim.ZIndex = c.main.Position, 1, 2, 3
	end
	local cx, cy = turn(1330, 800)
	P.crumbs.Position = UDim2.fromOffset(cx, cy)
end

----- words -----
local K = 1.15 -- TextSize per brief px (still_result: the old race's line is 575 px wide, 458 at K = 1; its lines step 39-44 px, 41 at 1.15)
local function bounds(text, font, size, wrap)
	return TextService:GetTextSize(text, size, if font == FON then Enum.Font.Fondamento else Enum.Font.Merriweather, Vector2.new(wrap or 4000, 4000))
end
local lines = {} -- every word drawn: { label, its y on the book } (the ink comes in by line)
-- a line of ink at (x, y) on the book: left, top, px as the brief's. Never level, never centred: each line is off by its own little angle
local function ink(text, font, px, x, y, color, o)
	o = o or {}
	local size = px * K
	local b = bounds(text, font, size, o.wrap)
	local w, h = (o.wrap or b.X) + 6, b.Y + 4
	local j = hash(text .. x)
	local cx, cy = turn(x + w / 2, y + h / 2 + (j - 0.5) * 3)
	local l = Ui.make("TextLabel", { Name = o.name or "Ink", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(w, h), Rotation = -3.5 + (j - 0.5) * 1.4,
		Text = text, FontFace = font, TextSize = size, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = o.wrap ~= nil, ZIndex = 4, Parent = o.parent or words })
	if not o.parent then
		table.insert(lines, { l, y, o.sink })
	end
	return l, x + b.X, y + b.Y
end
-- ink words that are a control (Chances, Throw away...): only the glyphs and their shadow lift, and the ink goes 1.1x heavier
local function word(name, text, font, px, x, y, color, fn, o)
	o = o or {}
	local size = px * K
	local b = bounds(text, font, size)
	local w, h = b.X + 6, b.Y + 4
	local cx, cy = turn(x + w / 2, y + h / 2)
	local hit = Ui.make("TextButton", { Name = name, Text = "", BackgroundTransparency = 1, AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(w + 20, max(h + 12, 60)), ZIndex = 4, Parent = words })
	local lift = Ui.make("Frame", { Name = "Lift", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = hit })
	local l = Ui.make("TextLabel", { Name = "Ink", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, h), Rotation = -3.5 + (hash(text) - 0.5) * 1.2,
		Text = text, FontFace = font, TextSize = size, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 4, Parent = lift })
	pcall(function()
		Ui.make("UIShadow", { Mode = Enum.ApplyShadowMode.Text, Color = INK, Parent = l })
	end)
	for _, n in o.under or {} do -- a pen line under it: it lifts with the word
		local a = ART[n]
		local dx, dy = (o.dx or 0) * CO + (o.dy or 0) * SI, (o.dy or 0) * CO - (o.dx or 0) * SI -- (moved along the turned page)
		image(n, { Position = UDim2.fromOffset(a.box[1] - (cx - (w + 20) / 2) + dx, a.box[2] - (cy - hit.Size.Y.Offset / 2) + dy), Size = UDim2.fromOffset(a.box[3] * (o.sx or 1), a.box[4]), ZIndex = 4, Parent = lift })
	end
	hit:AddTag("Word")
	point(hit, "ink")
	enter[hit] = { function()
		l.TextColor3 = color:Lerp(Color3.new(), 0.09)
		if o.enter then
			o.enter()
		end
	end, function()
		l.TextColor3 = color
		if o.leave then
			o.leave()
		end
	end }
	hit.Activated:Connect(function()
		if hit:HasTag("Word") then
			fn()
		end
	end)
	table.insert(lines, { lift, y, o.sink })
	return hit, x + b.X
end
-- a thorn on a short stem, point up (Good) or down (Bad): the last frame of the growing thorn
local function mark(x, y, up)
	local cx, cy = turn(x, y)
	local t = Ui.make("ImageLabel", { Name = "Mark", Image = id(ART.thorn_grow.id), BackgroundTransparency = 1, ImageRectSize = Vector2.new(64, 64), ImageRectOffset = Vector2.new(192, 192), ImageColor3 = INK_TINT,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(40, 40), Rotation = if up then -3.5 else 176.5, ZIndex = 4, Parent = words })
	table.insert(lines, { t, y })
end

-- a baked race name written at (x, y) on the book (left, top of the letters), s times its size. Returns its right end
local NX, NY = turn(1188, 386) -- (where the baked names were written)
local function placeName(l, key, x, y, s)
	local a = ART["name_" .. key] or ART.name_ashgraft
	local nx, ny = turn(x, y)
	l.Image = id(a.id)
	l.Position = UDim2.fromOffset(nx + (a.box[1] - NX) * s, ny + (a.box[2] - NY) * s)
	l.Size = UDim2.fromOffset(a.box[3] * s, a.box[4] * s)
	l.Visible = true
	return x + (a.box[3] - 26) * s
end
local function hasImage(key)
	return key ~= nil and ART["name_" .. (if key == "scion" then "scion_burn" else key)] ~= nil
end

----- state -----
local isOpen, reduced = false, false
local kind = nil -- the page shown: "rest", "result", "other"
local now, opening = 0, 9
local level, flame, lean = 1, 1, 0 -- the candle: its light 0..1, its flame's height 0..1, how far it leans
local sp: any = nil -- the spin playing
local waiting: thread? = nil
local loop: RBXScriptConnection? = nil
local room, roomFilter, roomVol, roomFreq = nil, nil, 1, 1
local ROOM = 0.12 -- the room tone (AudioPlayer plays at full volume since 2025-10-29)
local stats = { frames = 0, worst = 0, sum = 0 }
local newRight = 1600 -- where the new name ends on the book

local SPRITE_NAME = { scion = "scion_burn" }
local function nameKey(key)
	return SPRITE_NAME[key] or key
end
-- the new name as words (a skill, a perk, a color: no baked name): fitted to the page
local function placeText(text, tier)
	local l = P.newText
	local px = 96
	local w = bounds(text, FON, px).X
	if w > 640 then
		px = floor(px * 640 / w)
		w = bounds(text, FON, px).X
	end
	local h = px * 1.25
	local cx, cy = turn(1188 + (w + 10) / 2, 392 + h / 2)
	l.Text, l.TextSize, l.Size, l.Position, l.Visible = text, px, UDim2.fromOffset(w + 10, h), UDim2.fromOffset(cx, cy), true
	local gilt = tier == "heart" -- (gilt words are burnt-dark strokes with gilt inside: brief 4)
	l.TextColor3 = if gilt then hex("e2be72") elseif tier == "bloom" then hex("1a2230") else INK
	P.newStroke.Enabled = gilt
	return 1188 + w
end

local function hideMarks()
	for _, n in { "new", "newText", "gilt", "gburn", "ggilt", "road", "sear", "soot", "tear", "cold", "coal", "drop", "light", "slash", "skipNote", "crumble", "scratch" } do
		P[n].Visible = false
	end
	for _, t in P.thorns do
		t.Visible, t.ImageTransparency = false, 0
	end
	for _, v in P.veins do
		v.Visible = false
	end
	P.soot.ImageTransparency, P.tear.ImageTransparency = 0.5, 0
	P.new.ImageTransparency, P.newText.TextTransparency, P.gilt.ImageTransparency, P.gburn.ImageTransparency, P.ggilt.ImageTransparency, P.road.ImageTransparency = 0, 0, 0, 0, 0, 0
end

-- where the thorns grow: Uncommon, six small ones out of the name's ink; Rare, red-brown round the name. { x, y, turn }
local function thornPlaces(tier)
	local w = newRight - 1188
	local out = {}
	for i = 1, 6 do
		if tier == "thorn" then
			local p = ({ { -24, 456, -60 }, { 0.18, 374, -12 }, { 0.62, 370, 14 }, { 1, 440, 70 }, { 0.3, 512, 172 }, { 0.8, 506, 196 } })[i]
			out[i] = { if p[1] < 0 then 1188 + p[1] elseif p[1] == 1 then newRight + 22 else 1188 + w * p[1], p[2], p[3] }
		else
			out[i] = { 1188 + w * (i - 0.5) / 6, if i % 2 == 0 then 486 else 404, if i % 2 == 0 then 160 + i * 6 else -20 + i * 5 }
		end
	end
	return out
end
local function thornAt(i, x, y, r, f, tier)
	local t = P.thorns[i]
	local cx, cy = turn(x, y)
	t.Position, t.Rotation, t.Visible = UDim2.fromOffset(cx, cy), r - 3.5, true
	t.ImageRectOffset = Vector2.new((f % 4) * 64, floor(f / 4) * 64)
	t.ImageColor3 = if tier == "thorn" then hex("4a0f0a") else INK_TINT
	t.Size = if tier == "thorn" then UDim2.fromOffset(64, 64) else UDim2.fromOffset(40, 40)
end

-- a result's marks as they stay once written (after a spin, a skip, or a result that waited)
local function settle(o)
	local T = TL[o.tier] or TL.seed
	P.road.Visible, P.road.ImageColor3, P.road.ImageTransparency = true, T.road[1], 1 - T.road[2]
	P.roadEdge.Transparency = NumberSequence.new(0)
	P.newEdge.Transparency, P.newTextEdge.Transparency = NumberSequence.new(0), NumberSequence.new(0)
	P.gilt.Visible = o.key == "scion"
	P.giltEdge.Transparency = NumberSequence.new(0)
	P.gburn.Visible, P.ggilt.Visible = o.tier == "heart", o.tier == "heart"
	P.gburnEdge.Transparency, P.ggiltEdge.Transparency = NumberSequence.new(0), NumberSequence.new(0)
	P.sear.Visible, P.sear.ImageTransparency = o.tier == "heart", 0.45
	P.soot.Visible = o.tier == "seed"
	if P.soot.Visible then -- a smear of soot under a Common name
		local x, y = turn(1180, 470)
		P.soot.Position, P.soot.Size, P.soot.Rotation = UDim2.fromOffset(x, y), UDim2.fromOffset(newRight - 1160, 46), -3.5
	end
	for i, p in thornPlaces(o.tier) do
		if o.tier == "bud" or o.tier == "thorn" then
			thornAt(i, p[1], p[2], p[3], 15, o.tier)
		else
			P.thorns[i].Visible = false
		end
	end
end

-- the new name, unwritten (spin) or written (a result shown again)
local function placeNew(o)
	P.new.Visible, P.newText.Visible, P.gilt.Visible = false, false, false
	if hasImage(o.key) then
		newRight = placeName(P.new, nameKey(o.key), 1188, 386, 1)
		P.new.ImageColor3 = if o.tier == "heart" then hex("030101") elseif o.tier == "bloom" then hex("1a2230") else INK_TINT
		P.gilt.Visible = o.key == "scion"
	else
		newRight = placeText(o.name or "", o.tier)
	end
end

----- the ink: lines come in, and sink into the paper -----
local function each(root, fn)
	for _, d in { root, table.unpack(root:GetDescendants()) } do
		if d:IsA("TextLabel") or d:IsA("TextButton") and d.Text ~= "" then
			fn(d, "TextTransparency")
		elseif d:IsA("ImageLabel") then
			fn(d, "ImageTransparency")
		end
	end
end
local function inkIn(from, step)
	for _, e in lines do
		local delay = if step then max(0, (e[2] - from) / 600 * step) else 0
		each(e[1], function(d, prop)
			local to = d[prop]
			d[prop] = 1
			TweenService:Create(d, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay), { [prop] = to }):Play()
		end)
	end
end
local function sink(root, to, time)
	each(root, function(d, prop)
		TweenService:Create(d, TweenInfo.new(time or 0.3), { [prop] = max(d[prop], to or 0.95) }):Play()
	end)
end

----- the old names on their twigs (newest first, at most 7: the server's lost list), each struck by one line -----
local function twigs(o)
	for _, t in P.twigs do
		t.img.Visible, t.strike.Visible = false, false
	end
	for i, e in o.lost or {} do
		local at = TWIGS[i]
		if not at then
			break
		end
		local right
		if o.layer == "race" and hasImage(e.key) then
			right = placeName(P.twigs[i].img, nameKey(e.key), at[1], at[2] - 6, 0.35)
		else
			local _, r = ink(e.name, FON, 38, at[1], at[2], OLD)
			right = r
		end
		local s = P.twigs[i].strike
		local hx, hy = turn(850, 840)
		local x, y = turn(at[1], at[2])
		local box = ART.stroke_strike.box
		s.Position, s.Size, s.Visible = UDim2.fromOffset(x + box[1] - hx - 10, y + box[2] - hy), UDim2.fromOffset(right - at[1] + 28, box[4]), true
	end
end

local function ribbon(later)
	local c = controls.Ribbon
	local r = ART[if later then "ribbon_later_H" else "ribbon_close_H"].rect
	c.main.ImageRectOffset = Vector2.new(r[1], r[2])
end
-- fresh wax drips and takes the stamp: the wax first, then the seal
local function form(c)
	c.wax.ImageTransparency, c.main.ImageTransparency = 0, 1
	TweenService:Create(c.wax, TweenInfo.new(0.35), { ImageTransparency = 1 }):Play()
	TweenService:Create(c.main, TweenInfo.new(0.35, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0.3), { ImageTransparency = 0 }):Play()
	Kit.sound("drips", nil, 0.25, 0.9)
end
local function scratch(on, oldRight)
	if not on then
		P.scratch.Visible = false
		return
	end
	local box = ART.stroke_scratch.box
	P.scratch.Size = UDim2.fromOffset(max(120, oldRight - 1188 + 40), box[4])
	P.scratch.Visible = true
	local t0 = os.clock()
	task.spawn(function() -- a dry, inkless scratch draws itself through the race that dies (brief 7, 30 s)
		while P.scratch.Visible and os.clock() - t0 < 0.4 do
			P.scratchEdge.Transparency = edge(seg(os.clock() - t0, 0, 0.3) * 1.1 - 0.05, 0.05)
			task.wait()
		end
		P.scratchEdge.Transparency = NumberSequence.new(0)
	end)
	Kit.sound("slice", nil, 0.12, 1.4)
end

-- the night sits under the ink (the drop's light must stay over it), so the old ink goes into the dark with the paper:
-- d = the night's opacity, the ink's colour moves as far toward the dark. The new name, the drop and the skip note stay
local inkBase = setmetatable({}, { __mode = "k" })
local dimmed = 0
local function dimWords(d)
	d = if d < 0.02 then 0 else d
	if math.abs(d - dimmed) < 0.01 and (d > 0 or dimmed == 0) then
		return
	end
	dimmed = d
	local function dim(l, prop)
		local b = inkBase[l] or l[prop]
		inkBase[l] = if d > 0 then b else nil
		l[prop] = b:Lerp(DARK, d)
	end
	for _, l in words:GetDescendants() do
		if l:IsA("TextLabel") then
			dim(l, "TextColor3")
		elseif l:IsA("ImageLabel") then
			dim(l, "ImageColor3")
		end
	end
	for _, l in { P.worn, P.live, P.esc } do
		dim(l, "ImageColor3")
	end
	for _, t in P.twigs do
		dim(t.img, "ImageColor3")
		dim(t.strike, "ImageColor3")
	end
end

----- the page -----
local MY = bounds("My races", FON, 39).X
function Ledger.show(o: any)
	if not isOpen or not P.high then
		return
	end
	dimWords(0) -- (the inks' own colours back before this page sets them)
	local was = kind
	kind = o.kind
	words:ClearAllChildren()
	table.clear(lines)
	P.wash.Visible = o.kind == "other"
	for _, c in controls do
		c.b.Visible = false
		hot(c.b, false, "Hot")
	end
	P.space.Visible, P.esc.Visible = false, false
	if o.kind == "other" then
		return
	end
	twigs(o)
	for _, lay in { "race", "echo", "trait", "mark" } do -- the four stubs: the tab in use is in the light, the others a little in shade
		local c = controls["Stub_" .. lay]
		local fn = o.tabs and o.tabs[lay]
		c.b.Visible, c.fn, c.dim = true, fn or nil, if lay == o.layer then 1 else 0.86
		hot(c.b, (fn and lay ~= o.layer) == true, "Hot")
	end
	local rb = controls.Ribbon
	rb.b.Visible, rb.fn = true, o.close or o.later
	hot(rb.b, true, "Hot")
	ribbon(o.kind == "result")
	P.esc.Visible = true
	if o.kind == "rest" then
		hideMarks()
		P.live.ImageColor3 = INK_TINT
		ink(o.head, FON, 33, 1190, 124, INK) -- (head and name apart as in still_rest: the name's swash must not touch the label)
		if o.perks then -- Perks: the three places
			for k, e in o.perks do
				local y = 196 + (k - 1) * 96
				local _, x1 = ink(e.name, FON, 44, 1190, y, if e.dim then OLD else INK)
				if e.tier ~= "" then
					ink(e.tier, FON, 28, x1 + 18, y + 14, OLD)
				end
				ink(e.text, MER, 24, 1192, y + 52, if e.dim then OLD else INK, { wrap = 620 })
			end
			P.worn.Visible = false
		else
			local x1
			if hasImage(o.key) then
				x1 = placeName(P.worn, nameKey(o.key), 1186, 178, 1)
				P.worn.ImageColor3 = INK_TINT
			else
				P.worn.Visible = false
				local _, r = ink(o.name, FON, if #o.name > 14 then 72 else 96, 1186, 172, INK)
				x1 = r
			end
			if o.tier ~= "" then
				ink(o.tier, FON, 35, 1194, 287, INK)
			end
			if o.swatch then -- Color: the vine and the thorn
				for i, c in o.swatch do
					local cx, cy = turn(1400 + i * 52, 306)
					local s = Ui.make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = c, BorderSizePixel = 0, ZIndex = 4, Parent = words })
					Ui.make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = s })
					table.insert(lines, { s, 306 })
				end
			end
			if o.line and o.line ~= "" then
				ink(o.line, MER, 28, 1191, 334, INK, { wrap = 640 })
			end
		end
		ink(o.count, FON, 37, 1441, 736, INK, { name = "Count", sink = true }) -- (struck at the press: the skip note takes its place)
		for _, n in o.notes or {} do
			if n.at == "spins" then
				word("GetSpins", n.text, FON, 35, 1447, 800, INK, n.fn, { sink = true })
			elseif n.at == "chances" then
				word("Chances", n.text, FON, 39, 1660, 735, INK, n.fn, { sink = true, under = { "stroke_under_chances" } })
			else
				word("Races", n.text, FON, 39, 1652, 797, INK, n.fn, { sink = true, under = { "stroke_under_myraces" }, sx = bounds(n.text, FON, 39).X / MY })
			end
		end
		local a, b = o.promise[1], o.promise[2]
		ink(a, MER, 28, 1190, 932, if o.bad then RED else INK, { sink = true })
		if b then
			ink(b, MER, 28, 1196, 972, if o.bad then RED else INK, { sink = true })
		end
		local c = controls.Spin
		c.b.Visible, c.fn, c.dim = true, o.spin, if o.canSpin then 1 else 0.55
		c.main.ImageTransparency, c.wax.ImageTransparency = 0, 1
		hot(c.b, o.canSpin, "Hot")
		P.space.Visible = o.canSpin
		if was == "result" and not reduced then
			form(c)
		end
		if was ~= "rest" and not reduced then
			inkIn(0, nil)
		end
		return
	end
	-- a result (brief 7, shot 4): the old race small and brown above, the new name, its words, Use it and Throw away
	P.live.ImageColor3 = OLD_TINT
	local oldRight = 1400
	if o.old then
		ink(o.old.head, FON, 29, 1190, 122, OLD)
		local x1
		if hasImage(o.old.key) then
			local from, size = P.worn.Position, P.worn.Size
			local shown = P.worn.Visible
			x1 = placeName(P.worn, nameKey(o.old.key), 1188, 168, 62 / 110)
			P.worn.ImageColor3 = OLD_TINT
			if o.fresh and shown and not reduced then -- it steps back, small and brown, so the new name owns the page
				local to, tsize = P.worn.Position, P.worn.Size
				P.worn.Position, P.worn.Size = from, size
				TweenService:Create(P.worn, TweenInfo.new(0.5, Enum.EasingStyle.Sine), { Position = to, Size = tsize }):Play()
			end
		else
			P.worn.Visible = false
			local w = bounds(o.old.name, FON, 62 * K).X -- (a long name stops short of Esc, at x 1590)
			local _, r = ink(o.old.name, FON, if w > 400 then floor(62 * 400 / w) else 62, 1188, 160, OLD)
			x1 = r
		end
		oldRight = x1
		if o.old.tier ~= "" then
			ink(o.old.tier, FON, 30, x1 + 20, 186, OLD)
		end
		if o.old.line and o.old.line ~= "" then
			ink(o.old.line, MER, 28, 1192, 236, OLD, { wrap = 640 })
		end
	else
		P.worn.Visible = false
	end
	local y = 594
	if o.picks then -- Perks: pick 1 of the 3
		P.new.Visible, P.newText.Visible, P.gilt.Visible = false, false, false
		ink(o.heading, FON, 60, 1190, 372, INK)
		for i, e in o.picks do
			local py = 460 + (i - 1) * 112
			local _, x1 = word("Pick" .. i, e.name, FON, 40, 1190, py, INK, e.fn, { under = if e.picked then { "stroke_under_chances" } else nil, sx = bounds(e.name, FON, 40).X / bounds("Chances", FON, 39).X, dx = 1190 - 1660, dy = py - 735 })
			ink(e.tier .. (if e.new then "   New" else ""), FON, 28, x1 + 20, py + 12, OLD)
			ink(e.text, MER, 24, 1192, py + 50, INK, { wrap = 620 })
		end
		y = 790
	else
		if not o.fresh then -- a result that waited: written already
			local n = { key = o.key, name = o.name, tier = o.rank }
			placeNew(n)
			settle(n)
		end
		local top = if o.key == "scion" or o.rank == "heart" then 594 else 504 -- (one line of name and no gilt line under it: the room closes up by 90 px)
		local function body(big, small, lean) -- the words under the name; returns where the red lines start. lean: no Later pair
			local _, x1 = ink(o.tier, FON, 41, 1190, top, INK)
			if o.new then
				x1 = select(2, ink("New", FON, 31, x1 + 22, top + 8, INK))
			end
			if o.silver then
				ink("silver look", FON, 31, x1 + 22, top + 8, INK)
			end
			local py = top + 50
			if o.sentence and o.sentence ~= "" then
				local _, _, bottom = ink(o.sentence, MER, big, 1192, py, INK, { wrap = 620 })
				py = bottom + 4
			end
			for _, pair in o.pairs or {} do
				if lean and pair.up == nil then
					continue
				end
				ink(pair.word, FON, 36, 1189, py, INK)
				if pair.up ~= nil then
					mark(1304, py + (if pair.up then 18 else 28), pair.up) -- (the up thorn high, the down one low: one Good and one Bad line never touch)
				end
				local ly = py + 5
				for _, l in pair.lines do
					local _, _, bottom = ink(l, MER, small, 1328, ly, INK, { wrap = 500 })
					ly = bottom + 4
				end
				py = max(py + 44, ly + 4)
			end
			return max(py, top + 226)
		end
		-- everything ends above the Use it seal (its top at y 898): a long skill text is written smaller until it fits, and
		-- last its Later (the Eye upgrades, still on the skill's own page) is left out
		local first, red = #lines, #(o.loss or {}) * 38
		y = body(29, o.small or 29)
		for _, s in { { 26, 22 }, { 24, 20 }, { 26, 22, true }, { 24, 20, true } } do
			if y + red <= 898 then
				break
			end
			for i = #lines, first + 1, -1 do
				lines[i][1]:Destroy()
				lines[i] = nil
			end
			y = body(s[1], min(s[2], o.small or 29), s[3])
		end
	end
	for i, l in o.loss or {} do -- red: what dies
		ink(l, MER, 31, 1190 + (i - 1) * 3, y + (i - 1) * 38, RED, { wrap = 660 })
	end
	local c = controls.Use
	c.b.Visible, c.fn, c.dim = true, o.use, if o.useOff then 0.55 else 1
	c.main.ImageTransparency, c.wax.ImageTransparency = 0, 1
	hot(c.b, not o.useOff, "Hot")
	enter[c.b] = if o.old then { function()
		scratch(true, oldRight)
	end, function()
		scratch(false)
	end } else nil
	if o.replaces and o.replaces ~= "" then
		ink(o.replaces, FON, 34, 1392, 924, if o.sure then RED else INK)
	end
	if o.throw then
		word("Throw", o.throw.text, FON, 42, 1392, 982, RED, o.throw.fn, { under = { "stroke_knife" }, sx = bounds(o.throw.text, FON, 42).X / bounds("Throw away", FON, 42).X })
	end
	if o.save then
		word("Save", o.save.text, FON, 32, 1660, 930, INK, o.save.fn)
	end
	if o.fresh and not reduced then
		inkIn(o.picks and 372 or 560, 1.2)
		form(c)
		Kit.sound("paper", nil, 0.35, 0.9)
	end
end

----- the spin -----
local function tone(vol, freq)
	roomVol, roomFreq = vol, freq
end
local function finish()
	local s = sp
	if not s then
		return
	end
	sp = nil
	settle(s.o)
	for _, n in { "drop", "light", "cold", "coal", "crumble", "skipNote", "slash" } do
		P[n].Visible = false
	end
	for _, v in P.veins do
		v.Visible = false
	end
	if P.ashE then
		P.ashE.Rate = 0
	end
	tone(1, 1)
	if STUDIO then -- (tests: the spin just played)
		gui:SetAttribute("Frames", stats.frames)
		gui:SetAttribute("FrameMs", if stats.frames > 0 then stats.sum / stats.frames * 1000 else 0)
		gui:SetAttribute("WorstMs", stats.worst * 1000)
		gui:SetAttribute("MemoryMb", Stats:GetTotalMemoryUsageMb())
		gui:SetAttribute("Skipped", s.t < s.T.E)
	end
	local co = waiting
	waiting = nil
	if co then
		task.spawn(co)
	end
end
-- a place on the drop's road, s = 0..1 of its length, on the page (Path2D answers in scale of its parent's AbsoluteSize, which the UIScale has shrunk)
local function onRoad(s)
	local pos, a = path:GetPositionOnCurveArcLength(s), page.AbsoluteSize
	local tan = path:GetTangentOnCurveArcLength(s)
	return pos.X.Scale * a.X + pos.X.Offset, pos.Y.Scale * a.Y + pos.Y.Offset, math.deg(math.atan2(tan.Y, tan.X))
end
-- one frame of the spin, t s after the press: moves everything and returns the candle (light, flame, lean)
local function spinFrame(s, a, t)
	local T, o = s.T, s.o
	if reduced then -- 0.2 s fade to the written result
		if t >= 0.2 then
			finish()
		end
		return 1, 1, 0
	end
	for _, c in CUES[o.tier] or {} do
		if a < c[1] and t >= c[1] then
			local snd = Kit.sound(c[2], nil, c[3], c[4])
			if c[5] then
				Kit.tail(snd, c[5], 0.5)
			end
		end
	end
	-- the seal cracks in three and crumbles off; "4" is struck and the next written above it
	local cf = floor(seg(t, 0, 0.6) * 15.99)
	P.crumble.ImageRectOffset, P.crumble.Visible = Vector2.new((cf % 4) * 232, floor(cf / 4) * 232), t < 0.62
	if s.next then
		P.slash.Visible = true
		P.slashEdge.Transparency = edge(seg(t, 0.1, 0.25) * 1.1 - 0.05, 0.05)
		s.next.TextTransparency = 1 - seg(t, 0.25, 0.6)
	end
	-- the candle tells the truth from the press
	local lv, fl, ln = 1, 1, 0
	if o.tier == "bud" then
		local k = bump(t, T.L + 0.2, 0.5) -- one flicker
		lv, fl = 1 - 0.12 * k, 1 - 0.3 * k
	elseif o.tier == "thorn" or o.tier == "bloom" then
		local k = io(seg(t, 0, 0.6)) * (1 - io(seg(t, T.N, T.W)))
		lv, fl, ln = lerp(1, T.low, k), lerp(1, if o.tier == "thorn" then 0.6 else 0.45, k), if o.tier == "bloom" then 16 * k else 0
	elseif o.tier == "heart" then
		local k = io(seg(t, 0, 1)) * (1 - io(seg(t, 9.6, 11.2)))
		lv, fl = lerp(1, T.low, k), 1 - k
		tone(1 - seg(t, T.R - 0.6, T.R) * (1 - seg(t, 9.6, 11.2)), 1 - io(seg(t, 0, 1.5)) * (1 - seg(t, 9.6, 11.2)))
	end
	-- the drop: falls out of the dark onto the root, flattens, then runs the one path at one speed (arc length)
	local x, y, rot = s.rx, s.ry, 90
	local moving = t >= T.F and t < T.R
	local along = 0
	if t >= T.F and t < T.L then
		local p = seg(t, T.F, T.L)
		y = s.ry - 520 * (1 - p * p)
		P.drop.Size = UDim2.fromOffset(40, 26)
	elseif t >= T.L then
		along = run(seg(t, T.L, T.R))
		x, y, rot = onRoad(along)
		local squash = 1 - seg(t, T.L, T.L + 0.15)
		P.drop.Size = UDim2.fromOffset(34 + 18 * squash, 34 - 16 * squash)
	end
	P.drop.Visible = moving
	if moving then
		P.drop.Position, P.drop.Rotation = UDim2.fromOffset(x, y), rot
	end
	P.ashes.Position = UDim2.fromOffset(x, y)
	if P.ashE then
		P.ashE.Rate = if o.tier == "seed" and t >= T.L and t < T.R then 45 else 0
	end
	-- its light, uneven and longer along its road, under the ink; it tightens on the paper as the drop falls
	local on = if t < T.F then 0 elseif t < T.L then seg(t, T.F, T.L) elseif t < T.R then 1 else 1 - seg(t, T.R, T.R + 0.5)
	P.light.Visible = on > 0.01
	if P.light.Visible then
		local grow = 1 + 0.7 * (1 - seg(t, T.F, T.L))
		P.light.Position, P.light.Rotation = UDim2.fromOffset(x, y), rot
		local reach = grow * lerp(1.6, 0.75, lv) -- (in the Legendary dark its light is all the room has)
		P.light.Size = UDim2.fromOffset(660 * reach, 480 * reach)
		P.light.ImageTransparency = 1 - on * lerp(0.95, 0.4, lv)
	end
	-- a short hot trail behind it, then the road it leaves (ash, ink, scorch or blue-black)
	for i, v in P.veins do
		local at = along - i * 0.012
		local fade = 1 - seg(t, T.R, T.R + 0.5)
		v.Visible = t >= T.L and at > 0 and fade > 0
		if v.Visible then
			local vx, vy, vr = onRoad(at)
			v.Position, v.Rotation = UDim2.fromOffset(vx, vy), vr
			v.ImageTransparency = 1 - (1 - i / 13) * 0.8 * fade
		end
	end
	if t >= T.L then
		P.road.Visible, P.road.ImageColor3, P.road.ImageTransparency = true, T.road[1], 1 - T.road[2]
		P.roadEdge.Transparency = edge(if t < T.R then cl((1015 - y) / 607) else 1.1, 0.03)
	end
	if o.tier == "heart" then
		P.sear.Visible, P.sear.ImageTransparency = t >= T.L, 1 - 0.55 * seg(t, T.L, T.R)
	end
	-- at the twig end: a Common drop goes cold and dries; a Legendary one is a coal that breathes until the flame is back
	P.cold.Visible = o.tier == "seed" and t >= T.R
	if P.cold.Visible then
		P.cold.Position, P.cold.ImageTransparency = UDim2.fromOffset(s.ex, s.ey), seg(t, T.N, T.W) * 0.85
	end
	P.coal.Visible = o.tier == "heart" and t >= T.R and t < 10.4
	if P.coal.Visible then
		P.coal.Position = UDim2.fromOffset(s.ex, s.ey)
		P.coal.ImageTransparency = 0.25 + 0.3 * (0.5 + 0.5 * math.cos((t - T.R) * math.pi * 2 * 0.8)) + 0.45 * seg(t, 9.6, 10.4)
	end
	-- the name writes itself left to right (Legendary: it burns in, the gilt floods it 0.3 s behind, then the one gilt line)
	local dur = if o.tier == "heart" then 2.4 else T.W - T.N
	local f = seg(t, T.N, T.N + dur) * 1.1 - 0.05
	P.newEdge.Transparency, P.newTextEdge.Transparency = edge(f, 0.05), edge(f, 0.05)
	if o.key == "scion" then
		P.giltEdge.Transparency = edge(seg(t, T.N + 0.3, T.N + dur + 0.3) * 1.1 - 0.05, 0.05)
	end
	if o.tier == "heart" then
		P.gburn.Visible, P.ggilt.Visible = t >= 8.8, t >= 8.9
		P.gburnEdge.Transparency = edge(seg(t, 8.8, 9.6) * 1.1 - 0.05, 0.05)
		P.ggiltEdge.Transparency = edge(seg(t, 8.9, 9.7) * 1.1 - 0.05, 0.05)
	end
	if o.tier == "seed" then
		P.soot.Visible = t >= T.N
		P.soot.ImageTransparency = 1 - 0.5 * seg(t, T.N, T.W)
		if t >= T.N and not s.sooted then
			s.sooted = true
			settle({ tier = "seed" }) -- (places the soot)
			P.roadEdge.Transparency = NumberSequence.new(0)
			P.newEdge.Transparency, P.newTextEdge.Transparency = edge(f, 0.05), edge(f, 0.05)
		end
	end
	if o.tier == "bud" or o.tier == "thorn" then -- thorns: Uncommon sprouts six at the end, Rare pushes them up one by one
		for i, p in s.thorns do
			local st = if o.tier == "bud" then T.W - 0.7 + (i - 1) * 0.07 else T.N + 0.5 + (i - 1) * 0.22
			if t >= st then
				thornAt(i, p[1], p[2], p[3], floor(seg(t, st, st + 0.45) * 15.99), o.tier)
			end
		end
	end
	-- a repeat spin: "Click or Space to skip" fades in at 1.5 s; its ink catches the cold fill in the dark
	P.skipNote.Visible = o.again and t >= 1.5 and t < T.W + 0.3
	if P.skipNote.Visible then
		P.skipNote.ImageTransparency = 1 - seg(t, 1.5, 2) * (1 - seg(t, T.W, T.W + 0.3))
		P.skipNote.ImageColor3 = INK_TINT:Lerp(COLD, cl((0.2 - level) / 0.15)) -- (ink while the paper is lit, Epic too; cold only in the Legendary dark, where ink would vanish)
	end
	if t >= T.E then
		finish()
	end
	return lv, fl, ln
end

function Ledger.spin(o: any)
	if not isOpen or not P.high then
		return
	end
	local T = TL[o.tier] or TL.seed
	local rx, ry = turn(PATH[1][1], PATH[1][2])
	local ex, ey = turn(PATH[#PATH][1], PATH[#PATH][2])
	sp = { o = o, T = T, t = 0, rx = rx, ry = ry, ex = ex, ey = ey }
	stats.frames, stats.worst, stats.sum = 0, 0, 0
	hideMarks()
	if kind ~= "rest" then -- (Studio's DevSpin can start one over a result: its words go)
		words:ClearAllChildren()
		table.clear(lines)
	end
	-- the press: the seal breaks, the notes sink into the paper, Close becomes Choose later. Nothing can be pressed but a skip
	local c = controls.Spin
	c.b.Visible = false
	for _, x in controls do
		hot(x.b, false, "Hot")
	end
	ribbon(true)
	P.space.Visible = false
	if not reduced then
		P.crumble.Visible = true
		if P.crumbE then
			P.crumbE:Emit(18)
		end
		Kit.sound("thornCrack", nil, 0.55, 0.55)
	end
	for _, e in lines do
		if e[3] then
			sink(e[1])
		end
	end
	if o.next then -- the old count struck, the new one written above it
		sp.next = ink(o.next, FON, 30, 1447, 700, INK)
		sp.next.TextTransparency = 1
	end
	placeNew(o)
	P.newEdge.Transparency, P.newTextEdge.Transparency, P.giltEdge.Transparency = NumberSequence.new(1), NumberSequence.new(1), NumberSequence.new(1)
	sp.thorns = thornPlaces(o.tier)
	waiting = coroutine.running()
	coroutine.yield()
end
function Ledger.skip(): boolean
	if not sp or not sp.o.again or sp.t < sp.T.F then
		return false
	end
	finish()
	return true
end
-- Sure? was pressed on Throw away: one rough line tears through the name and the block sinks to a ghost
function Ledger.tear()
	if not isOpen or reduced then
		return
	end
	local box = ART.stroke_tear.box
	P.tear.Size = UDim2.fromOffset(max(200, newRight - 1188 + 70), box[4])
	P.tear.Visible = true
	Kit.sound("slice", nil, 0.35, 0.8)
	local t0 = os.clock()
	while os.clock() - t0 < 0.3 and isOpen do
		P.tearEdge.Transparency = edge(seg(os.clock() - t0, 0, 0.25) * 1.1 - 0.05, 0.05)
		task.wait()
	end
	P.tearEdge.Transparency = NumberSequence.new(0)
	for _, n in { "new", "newText", "gilt", "gburn", "ggilt", "tear", "soot" } do
		sink(P[n], 0.95, 0.5)
	end
	for _, t in P.thorns do
		sink(t, 0.95, 0.5)
	end
	for _, e in lines do
		if e[2] > 370 then
			sink(e[1], 0.95, 0.5)
		end
	end
	task.wait(0.6)
end

----- every frame while open -----
local function step(dt)
	if Ledger.onFrame then
		Ledger.onFrame(dt)
	end
	local t0 = os.clock()
	dt = min(dt, 0.1)
	now += dt
	local lv, fl, ln = 1, 1, 0
	if sp then
		local hold = STUDIO and player:GetAttribute("SpinHold")
		local d = if hold then cl(hold - sp.t, 0, dt) else dt
		local a = sp.t
		sp.t += d
		lv, fl, ln = spinFrame(sp, a, sp.t)
	end
	if opening < 1.6 then -- the opening: black, the flame stands up, the light crawls in from the left
		opening += dt
		fl *= seg(opening, 0, 0.5)
		local f = seg(opening, 0.2, 1.5)
		P.curtain.Visible = f < 1
		P.curtainEdge.Transparency = edge(f * 1.3 - 0.3, 0.3, true)
	end
	local k = min(1, dt * 7) -- (no light change faster than 3 a second)
	level, flame, lean = lerp(level, lv, k), lerp(flame, fl, k), lerp(lean, ln, k)
	local w = if reduced then 0.6 else breath(now)
	local hi = cl((level - 0.55) / 0.45) * (0.55 + 0.45 * w)
	local lo = cl(level / 0.55)
	for i = 1, 4 do
		P.high[i].ImageTransparency, P.low[i].ImageTransparency = 1 - hi, 1 - lo
	end
	P.night.BackgroundTransparency = 1 - 0.92 * (1 - level) ^ 1.5
	dimWords(0.92 * (1 - level) ^ 1.5)
	local light = (0.12 + 0.88 * level) * (0.94 + 0.06 * w)
	for _, c in controls do
		local m = min(1, light ^ 1.6 * c.dim * (if hovered == c.b then 1 else 0.91)) -- (the vellum and wax go out with the room: still_spin)
		c.main.ImageColor3 = Color3.new(m, m, m)
		if c.wax then
			c.wax.ImageColor3 = c.main.ImageColor3
		end
		c.rim.ImageColor3 = c.rimTint:Lerp(Color3.new(), 1 - light)
	end
	P.gilt.ImageColor3, P.ggilt.ImageColor3 = Color3.new(light, light, light), Color3.new(light, light, light)
	local f = floor(now * 12) % 16
	P.flame.ImageRectOffset = Vector2.new((f % 4) * 128, floor(f / 4) * 128)
	P.flame.Size, P.flame.Rotation, P.flame.Visible = UDim2.fromOffset(128 * (0.7 + 0.3 * flame), 128 * flame), lean, flame > 0.03
	P.bead.Visible = level < 0.3 and flame < 0.25
	if P.bead.Visible then
		P.bead.ImageRectOffset = Vector2.new(ART.bead.rect[1] + (floor(now * 6) % 4) * 64, ART.bead.rect[2])
	end
	if room then
		room.Volume = ROOM * roomVol
		roomFilter.Frequency = 300 + 19700 * roomFreq ^ 3
	end
	if sp then
		stats.frames += 1
		stats.sum += dt
		stats.worst = max(stats.worst, os.clock() - t0)
	end
end

----- loading, opening, closing -----
local function ready()
	if not Ledger.loaded then
		Ledger.loaded = true
		if Ledger.onLoad then
			Ledger.onLoad()
		end
	end
end
local function load()
	local list, seen = {}, {}
	for _, ids in PLATES do
		for _, n in ids do
			table.insert(list, id(n))
		end
	end
	for _, a in ART do
		if not seen[a.id] then
			seen[a.id] = true
			table.insert(list, id(a.id))
		end
	end
	for _, s in { CURSOR, PARTICLE } do
		for _, c in s do
			table.insert(list, c)
		end
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, list)
	ready()
end
function Ledger.open(isReduced: boolean)
	if isOpen then
		return
	end
	isOpen, reduced, kind = true, isReduced, nil
	if not P.high then
		build()
		P.newText = Ui.make("TextLabel", { Name = "NewText", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = -3.5, FontFace = FON, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Visible = false, Parent = page })
		P.newTextEdge = grad(P.newText)
		P.newStroke = Ui.make("UIStroke", { Color = hex("1c1210"), Thickness = 2.5, Enabled = false, Parent = P.newText })
		task.spawn(load)
		task.delay(10, ready) -- (a picture that never comes must not lock Spin)
	end
	fit()
	back.Enabled, gui.Enabled = true, true
	opening = if reduced then 9 else 0
	level, flame, lean = 1, if reduced then 1 else 0, 0
	UserInputService.MouseIcon = CURSOR.plain
	pcall(function() -- the room tone: wind far off, through a filter the Legendary dark closes
		if not room then
			room = Ui.make("AudioPlayer", { Name = "LedgerRoom", Asset = Kit.SOUNDS.wind, Looping = true, Volume = 0, Parent = gui })
			roomFilter = Ui.make("AudioFilter", { Name = "LedgerRoomFilter", FilterType = Enum.AudioFilterType.Lowpass12dB, Frequency = 20000, Parent = gui })
			local out = Ui.make("AudioDeviceOutput", { Name = "LedgerOut", Parent = gui })
			Ui.make("Wire", { SourceInstance = room, TargetInstance = roomFilter, Parent = room })
			Ui.make("Wire", { SourceInstance = roomFilter, TargetInstance = out, Parent = roomFilter })
		end
		room.TimePosition = 0
		room:Play()
	end)
	tone(1, 1)
	if not reduced then
		Kit.sound("flame", nil, 0.2, 0.8) -- the wick catches
	end
	loop = loop or RunService.RenderStepped:Connect(step)
end
function Ledger.close()
	if not isOpen then
		return
	end
	isOpen, kind = false, nil
	if loop then
		loop:Disconnect()
		loop = nil
	end
	if typeof(room) == "Instance" then
		room:Stop()
	end
	if sp then
		sp = nil
		hideMarks()
	end
	back.Enabled, gui.Enabled = false, false
	hovered = nil
	UserInputService.MouseIcon = ""
	local co = waiting
	waiting = nil
	if co then
		task.spawn(co)
	end
end

return Ledger
