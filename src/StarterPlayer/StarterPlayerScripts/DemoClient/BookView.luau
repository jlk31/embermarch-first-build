--!nonstrict
-- BookView (progression/build/grimoire_hybrid_spec.md): reading the grimoire (L). A front three-quarter two-shot
-- (DemoClient.ReaderRig): the reader whole in the left third, never faded, and beside them a real book, about twice
-- the body book's size, floating on a lectern of light. One spread per spell: the spread you are on
-- is the pick. Its verso is the spell's live miniature, its recto the title, effect, tie line and seal; the first
-- spread is Contents and Study (DemoClient.PageInk, shared with the M codex). Nine silk ribbons fall from the gutter's
-- foot to nine key tabs under the book; a spell's own ribbon lies in its gutter, never over ink. A slot key, a tab or
-- a right-click ties and unties; every slot goes through Weave.setSlot (the server's SetWeave, as checked as ever),
-- Study through Weave.studyNow. Everything here lives under this client's camera or in its PlayerGui: nobody else sees
-- it. Others see the body book (a reading track once GrimRead is uploaded). Menu opens and closes it.
-- Container: StarterPlayer.StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local G = require(Demo:WaitForChild("Grimoire"))
local Shared = require(Demo:WaitForChild("Weave"))
local TEMPLATE = Demo:WaitForChild("Assets"):WaitForChild("Grimoire")
local LEAF = TEMPLATE:WaitForChild("Leaf_1") -- (every page and tab is the book's own leaf)
local LOOKS = TEMPLATE:WaitForChild("Looks")
local Keybinds = require(Demo:WaitForChild("Keybinds"))

local modules = script.Parent
local Kit = require(modules.Kit)
local Ui = Kit.Ui
local Weave = require(modules.Weave)
local WeaveFx = require(modules.WeaveFx)
local Grimoire = require(modules.Grimoire)
local Perf = require(modules.Perf)
local Hud = require(modules.Hud)
local CameraRig = require(modules.CameraRig)
local ReaderRig = require(modules.ReaderRig)
local PageInk = require(modules.PageInk)

local BookView = {}
local player = Players.LocalPlayer

----- the palette (spec 1): the only colours in the view -----
local P = PageInk.P
local PARCH_LIGHT, PARCH_MID, PARCH_EDGE = P.PARCH_LIGHT, P.PARCH_MID, P.PARCH_EDGE
local INK_IRON, INK_FADED, GOLD_LEAF, WAX = P.INK_IRON, P.INK_FADED, P.GOLD_LEAF, P.WAX
local BONE_INK, LANTERN, LOCKED = P.BONE_INK, P.LANTERN, P.LOCKED
local ROOT_INK = P.ROOT_INK
local DYES = P.DYES
-- (critic r2 6) silk at 0.8 of the dye's saturation, each ribbon hanging its own way (within the band: ReaderRig asserts)
local function soft(c: Color3): Color3
	local h, sat, v = c:ToHSV()
	return Color3.fromHSV(h, sat * 0.8, v)
end
local JIT = { 0.05, -0.06, 0.02, 0.08, -0.03, 0.06, -0.08, 0.01, -0.05 }
local ITALIC, TITLE = PageInk.ITALIC, PageInk.TITLE
local WASH, RUNE = PageInk.WASH, PageInk.RUNE
local RIB_TEX = "rbxassetid://122562755144540" -- (emb_assets/textures/ribbon_silk.png: woven silk, hemmed edges)
local IMPACT = { ember_mote = "i_ember_mote", sun_mote = "i_sun_mote", cinder_slug = "i_cinder_slug", kiln_needle = "i_kiln_needle", dawnlance = "i_dawnlance",
	glintstep = "i_glint_land", halo_shackle = "i_halo_clasp" }
BookView.PALETTE = { PARCH_LIGHT = PARCH_LIGHT, PARCH_MID = PARCH_MID, PARCH_EDGE = PARCH_EDGE, INK_IRON = INK_IRON, INK_FADED = INK_FADED,
	GOLD_LEAF = GOLD_LEAF, WAX = WAX, BONE_INK = BONE_INK, LANTERN = LANTERN }

-- the palette's own check: iron ink reads on the leaf, the sun's rubric is on par with the ember's, and no surface is
-- brighter than the lightest parchment (gold leaf is gilding; the lantern and the seal's letter are light)
assert(Weave.contrast(INK_IRON, PARCH_MID) >= 4.5, "[BookView] iron ink on parchment is under 4.5")
assert(Weave.contrast(ROOT_INK.sun, PARCH_MID) >= 2.6, "[BookView] the sun's rubric is under 2.6")
for _, col in { PARCH_MID, PARCH_EDGE, INK_IRON, INK_FADED, WAX, LOCKED, ROOT_INK.ember, ROOT_INK.sun } do
	assert(Weave.contrast(col, Color3.new()) <= Weave.contrast(PARCH_LIGHT, Color3.new()), "[BookView] a colour brighter than the parchment")
end
-- (SurfaceAppearance's Color and Emissive* are written at run time; if this build refuses, the leaves keep the template's look)
local SA_LIVE = pcall(function()
	local s = Instance.new("SurfaceAppearance")
	s.Color, s.EmissiveStrength, s.EmissiveTint = Color3.new(1, 1, 1), 0.5, LANTERN
end)

local W, H = ReaderRig.W, ReaderRig.H
local PAGE = Vector3.new(2.5, 3.04, 0.03)
local FORE = Vector3.new(0.34, 0.62, 0.03)
local TAB = ReaderRig.TAB
local FLIP = CFrame.Angles(0, math.pi, 0) -- (a leaf's inked Front toward the camera)
local V = math.rad(4) -- the pages' slight V
local ZC = -0.36 -- the covers' hinge line, behind the page plane
local CHAPTERS = { "Index", "Ember", "Sun", "Woven" }
local LIGHT = { { 0.6, 8 }, { 1.0, 9 }, { 1.4, 10 }, { 1.0, 11 }, { 1.2, 12 } } -- (Brightness, Range): T1..T4, Star 8 (critic r2: 1.8 / 2.2 washed the leaves)
local STEMS = { 2, 2, 3, 3, 3 }
local FLOURISH = { nil, "bk_flourish_t2", "bk_flourish_t3", "bk_flourish_t4", "bk_flourish_t4" }

local function reduced(): boolean
	return GuiService.ReducedMotionEnabled
end
local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function quadOut(a: number): number
	return 1 - (1 - a) * (1 - a)
end
local function quadIn(a: number): number
	return a * a
end
local function backOut(a: number): number
	local s = 1.70158
	a -= 1
	return a * a * ((s + 1) * a + s) + 1
end
local function sineInOut(a: number): number
	return -(math.cos(math.pi * a) - 1) / 2
end

----- the spell, the tier -----
local function tier(): number
	local c = player.Character
	return math.clamp(if c then WeaveFx.tierFor(c) else 1, 1, 4)
end
local function star8(): boolean
	return (Shared.realm(player) or 0) >= 8
end
local function level(): number -- 1..4 the tier, 5 Star 8
	return if star8() then 5 else tier()
end
local function keyOf(i: number): string
	return Keybinds.label("Slot" .. i)
end

-- the spreads: 1 Contents | Study, then one per live spell, ember, sun, then the woven (Shared.SPELLS order within)
local ORDER = {}
do
	local rank = { ember = 1, sun = 2, woven = 3 }
	local by = {}
	for i, row in Shared.SPELLS do
		if row.live then
			table.insert(ORDER, row.id)
			by[row.id] = i
		end
	end
	table.sort(ORDER, function(a, b)
		local ra, rb = rank[PageInk.rootOf(a)], rank[PageInk.rootOf(b)]
		return if ra ~= rb then ra < rb else by[a] < by[b]
	end)
end
BookView.ORDER = ORDER
local SPREADS = #ORDER + 1
local function spellAt(n: number): string?
	return if n >= 2 then ORDER[n - 1] else nil
end
local function spreadOf(id: string?): number?
	local k = id and table.find(ORDER, id)
	return k and k + 1
end
local CHAPTER_AT = { 1 }
for _, root in { "ember", "sun", "woven" } do
	for k, id in ORDER do
		if PageInk.rootOf(id) == root then
			table.insert(CHAPTER_AT, k + 1)
			break
		end
	end
end

----- state -----
local reading = false
local view: any = nil
local picked: string? = nil
local n = 1 -- the spread open
local lastRead: string? = nil -- (the spell last read this life)
local rig: any = nil -- { aspect, mirrored, cam, fov, book, S }
local saved: CFrame? = nil
local from = CFrame.identity
local savedFov: number? = nil
local t0 = 0
local closing: { t: number, done: () -> () }? = nil
local folder: Folder? = nil
local guis: { Instance } = {}
local parts: any = nil
local startCF = CFrame.identity
local cache: { [string]: any } = {} -- "s{n}L" / "s{n}R" -> { frame, h }
local turn: any = nil -- { t, dir, from, to, dur }
local queue: { number } = {}
local busy = false
local pendingSlot: any = nil
local laid: { [number]: any } = {} -- key -> { a (0 foot .. 1 gutter top), from, to, t, dur, ease, delay }
local laidSpread = -1
local hover: Instance? = nil
local hoverAt = 0
local lastInput = 0
local note = { text = "", refused = false, at = -math.huge }
local tabFx: { [number]: any } = {} -- key -> { swing, shake, ink }
local lastSlots: { string } = {}
local warned: { [string]: boolean } = {}
local report: any = { overlaps = {} }
local nextCheck = 0
local nextProbe = 0
local jolted = false
local hookConn: RBXScriptConnection? = nil
local choosing = false

----- the ink, built once per word from the server and reused on every turn -----
local function ctx()
	return { view = view, tier = tier(), s8 = star8(), slots = Shared.slotsOf(player), order = ORDER, picked = picked }
end
local turnTo: (number, boolean?) -> ()
local show: (SurfaceGui, any) -> ()
local inkFor: (number, string) -> any
local function invalidate(key: string?)
	for k, e in cache do
		if key == nil or k == key then
			e.frame:Destroy()
			cache[k] = nil
		end
	end
end
local function studyWord(kind: string, k: number, dir: number)
	if not Weave.study then
		return
	end
	PageInk.cycle(Weave.study, kind, k, dir)
	if Weave.redrawStudy then
		Weave.redrawStudy()
	end
	Kit.sound("paper", nil, 0.2, 1.1)
	invalidate("s1R")
	if parts and n == 1 and not turn then
		show(parts.gR, inkFor(1, "R"))
	end
end
local function studySeal()
	Kit.sound("bk_cut", nil, 0.4, 1)
	local found = 0
	for _, r in Weave.codexRows or {} do
		found += if r.found then 1 else 0
	end
	task.spawn(function()
		if Weave.studyNow then
			Weave.studyNow()
		end
		local now = 0
		for _, r in Weave.codexRows or {} do
			now += if r.found then 1 else 0
		end
		if now > found then
			Kit.sound("bell", nil, 0.25, 1)
		end
	end)
end
BookView.studyHandlers = { word = studyWord, seal = studySeal }
inkFor = function(k: number, side: string): any
	local key = `s{k}{side}`
	local e = cache[key]
	if e then
		return e
	end
	local c = ctx()
	local f, h
	if k == 1 then
		if side == "L" then
			f, h = PageInk.contents(c, function(id)
				local to = spreadOf(id)
				if to and reading then
					turnTo(to)
				end
			end)
		else
			f, h = PageInk.study(c, BookView.studyHandlers)
		end
	else
		local id = spellAt(k) :: string
		if side == "L" then
			f, h = PageInk.spellVerso(id, c, k)
		else
			f, h = PageInk.spellRecto(id, c, k)
		end
	end
	e = { frame = f, h = h }
	cache[key] = e
	return e
end

----- the parts (built on open, gone on close) -----
local function leafPart(name: string, size: Vector3): MeshPart
	local p = LEAF:Clone()
	p:ClearAllChildren()
	for key in p:GetAttributes() do
		p:SetAttribute(key, nil)
	end
	p.Name, p.Size, p.Transparency = name, size, 0
	p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow, p.CanQuery, p.Massless = true, false, false, false, true, true
	p.Parent = folder
	return p
end
-- the tier's leaf look (Looks.Leaf_T1..4, as Grimoire's setLook): greyed when locked, lit brighter at Star 8
local function look(p: BasePart, kind: string, locked: boolean?)
	local t = tier()
	local sa = p:FindFirstChildOfClass("SurfaceAppearance")
	if not sa or p:GetAttribute("Tier") ~= t then
		local new = LOOKS[kind .. t]:Clone()
		new.Name = "SurfaceAppearance"
		if SA_LIVE and kind == "Leaf_T" then
			new.EmissiveTint = LANTERN
		end
		new.Parent = p
		if sa then
			sa:Destroy()
		end
		p:SetAttribute("Tier", t)
		sa = new
	end
	if SA_LIVE and kind == "Leaf_T" then
		sa.Color = if locked then P.LOCK_TINT else Color3.new(1, 1, 1) -- (reduced, never a solid dark block)
		sa.EmissiveStrength = if star8() then 0.35 else 0.3 -- (critic r2 1: 0.9 bloomed the leaves to cream; the aim is PARCH_MID)
	end
end
local function surface(p: BasePart, name: string, px: Vector2, face: Enum.NormalId?): SurfaceGui
	local g = Ui.make("SurfaceGui", { Name = "DemoReader_" .. name, Face = face or Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = px,
		LightInfluence = 0, Brightness = 1, AlwaysOnTop = false, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Adornee = p,
		Parent = player:WaitForChild("PlayerGui") }) -- (in PlayerGui, adorned: a SurfaceGui in the world takes no clicks)
	table.insert(guis, g)
	return g
end
-- (critic r3 1) the leaf map's vine runs through the title band: the plain leaf's own top band lies over it, unlit, at
-- the lit leaf's measured value (r3 capture: about 0.8 of the map), fading out below the vine's lowest curl (0.30)
local BAND = 0.36
assert(BAND * 0.8 >= 0.28, "[BookView] the band's opaque part stops above the vine")
local function pageGui(p: BasePart, name: string, face: Enum.NormalId?): SurfaceGui
	local g = surface(p, name, Vector2.new(600, 730), face)
	local band = Ui.make("ImageLabel", { Name = "Band", Image = PageInk.LEAF, ImageRectOffset = PageInk.LEAF_RECT[1], ImageRectSize = Vector2.new(PageInk.LEAF_RECT[2].X, PageInk.LEAF_RECT[2].Y * BAND),
		ScaleType = Enum.ScaleType.Stretch, ImageColor3 = Color3.fromRGB(205, 205, 205), BackgroundTransparency = 1, Size = UDim2.fromScale(1, BAND), Parent = g })
	Ui.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1) }), Parent = band })
	Ui.make("ImageLabel", { Name = "Wash", Image = WASH, ImageColor3 = PARCH_LIGHT, ImageTransparency = 0.25, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.55, 0.55), Size = UDim2.fromScale(1.3, 1.05), Parent = g })
	Ui.make("Frame", { Name = "Slot", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = g })
	return g
end
show = function(g: SurfaceGui, e: any)
	local slot = g:FindFirstChild("Slot")
	for _, c in slot:GetChildren() do
		if not e or c ~= e.frame then
			c.Parent = nil
		end
	end
	if e then
		e.frame.Parent = slot
	end
end
local function attach(name: string): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = parts.anchor
	return a
end
local function beam(a0: Attachment, a1: Attachment, props): Beam
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	for k, v in props do
		b[k] = v
	end
	b.Parent = parts.anchor
	return b
end
local function ribbonBeam(a0, a1, i: number, w0: number, w1: number): Beam
	return beam(a0, a1, { Width0 = w0, Width1 = w1, Segments = 12, FaceCamera = true, LightInfluence = 0.6, LightEmission = 0, Texture = RIB_TEX,
		TextureMode = Enum.TextureMode.Wrap, TextureLength = 0.6, TextureSpeed = 0, Color = ColorSequence.new(soft(DYES[i])), Enabled = false })
end

-- (critic r7 3) the floor rune in lantern gold, under the book in value: a warm core and a darker edge, never white
local RUNE_GOLD, RUNE_EDGE, RUNE_STROKE = Color3.new(0.85, 0.62, 0.30), Color3.new(0.55, 0.36, 0.16), Color3.new(0.30, 0.18, 0.08)
local function build()
	local camera = workspace.CurrentCamera
	local f = Instance.new("Folder")
	f.Name = "Reader"
	folder = f
	parts = { tabs = {}, fore = {}, hang = {}, stem = {}, laid = {} }
	local anchor = Instance.new("Part")
	anchor.Name, anchor.Size, anchor.Transparency, anchor.CFrame = "Anchor", Vector3.one * 0.1, 1, CFrame.new()
	anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery, anchor.CastShadow = true, false, false, false, false
	anchor.Parent = f
	parts.anchor = anchor
	-- the covers (no spine, rings, lantern, clasp or chain: the rings broke the top silhouette)
	for _, name in { "Cover_F", "Cover_B" } do
		local c = TEMPLATE:WaitForChild(name):Clone()
		for _, k in c:GetChildren() do
			if not k:IsA("SurfaceAppearance") then
				k:Destroy()
			end
		end
		c.Anchored, c.CanCollide, c.CanTouch, c.CanQuery, c.CastShadow, c.Massless = true, false, false, false, false, true
		c.Parent = f
		look(c, "SA_T")
		parts[name] = c
		parts[name .. "_size"] = c.Size
	end
	-- (critic r3 2) the spine between the covers, behind the gutter: no sky between the pages
	local sp = Instance.new("Part")
	sp.Name, sp.Material, sp.Color = "Spine", Enum.Material.Leather, Color3.fromRGB(58, 44, 35)
	sp.Anchored, sp.CanCollide, sp.CanTouch, sp.CanQuery, sp.CastShadow = true, false, false, false, false
	sp.Parent = f
	parts.spine = sp
	-- the reading scale: the open covers 5.4 studs across
	local open = 2 * (0.17 + parts.Cover_F_size.X)
	parts.s = math.clamp(W / open, 1.8, 2.6)
	parts.L, parts.R, parts.T = leafPart("PageL", PAGE), leafPart("PageR", PAGE), leafPart("Turn", PAGE)
	parts.gL, parts.gR = pageGui(parts.L, "PageL"), pageGui(parts.R, "PageR")
	parts.gTF, parts.gTB = pageGui(parts.T, "TurnFront"), pageGui(parts.T, "TurnBack", Enum.NormalId.Back)
	for k, label in CHAPTERS do
		local p = leafPart("Fore_" .. label, FORE)
		local g = surface(p, "Fore_" .. label, Vector2.new(82, 149))
		local t = Ui.make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(149, 82),
			Rotation = 90, FontFace = TITLE, TextSize = 30, TextColor3 = INK_FADED, Text = label, Parent = g })
		parts.fore[k] = { part = p, label = t }
	end
	for i = 1, 9 do
		local p = leafPart("Tab_" .. i, TAB)
		local g = surface(p, "Tab_" .. i, Vector2.new(134, 192))
		Ui.make("ImageLabel", { Name = "Wash", Image = WASH, ImageColor3 = PARCH_LIGHT, ImageTransparency = 0.45, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.2, 1.1), Parent = g }) -- (the leaf's parchment, as the pages: no dark blank block)
		local a0, a1 = attach("Foot" .. i), attach("TabTop" .. i)
		parts.tabs[i] = { part = p, gui = g, a0 = a0, a1 = a1, beam = ribbonBeam(a0, a1, i, 0.08, 0.14) }
		parts.tabs[i].beam.CurveSize0, parts.tabs[i].beam.CurveSize1 = 0.25, 0.18
	end
	local gut = Instance.new("Part")
	gut.Name, gut.Size, gut.Transparency = "Gutter", Vector3.new(0.2, H, 0.05), 1
	gut.Anchored, gut.CanCollide, gut.CanTouch, gut.CanQuery, gut.CastShadow = true, false, false, true, false
	gut.Parent = f
	parts.gutter = gut
	-- the lantern on the spine
	local la = attach("Lantern")
	parts.light = Instance.new("PointLight")
	parts.light.Color, parts.light.Shadows = LANTERN, false
	parts.light.Parent = la
	parts.lightAt = la
	-- (critic r5 7) the lectern of light: one soft gold column of light from the gutter's foot down to the floor (no thin
	-- strings), behind the tab row, and under it an inscribed floor rune: a ring of words turning round the root's glyph
	do
		local a0, a1 = attach("StemFoot1"), attach("StemTop1")
		parts.stem[1] = { a0 = a0, a1 = a1, beam = beam(a0, a1, { Width0 = 0.75, Width1 = 0.5, Segments = 2, FaceCamera = true, LightEmission = 0.6, LightInfluence = 0,
			Color = ColorSequence.new(GOLD_LEAF, LANTERN), Texture = WASH, TextureMode = Enum.TextureMode.Stretch, CurveSize0 = 0, CurveSize1 = 0,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.5, 0.4), NumberSequenceKeypoint.new(1, 0.3) }), Enabled = false }) }
		-- (critic r6 3) the floor rune, redrawn: 6 studs across (twice the old), warm ember-gold strokes, the root's glyph lit
		-- from inside, and the three verbs in big Fondamento round it, legible from the lens. It ignites outward on the open
		local rp = Instance.new("Part")
		rp.Name, rp.Size, rp.Transparency = "Rune", Vector3.new(4, 0.02, 4), 1 -- (critic r7 3: it frames the lectern's foot)
		rp.Anchored, rp.CanCollide, rp.CanTouch, rp.CanQuery, rp.CastShadow = true, false, false, false, false
		rp.Parent = f
		local rg = Ui.make("SurfaceGui", { Face = Enum.NormalId.Top, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(1024, 1024), LightInfluence = 0,
			Brightness = 0.6, ZOffset = 1, Parent = rp })
		local bloom = Ui.make("Frame", { Name = "Bloom", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Parent = rg })
		local scale = Ui.make("UIScale", { Parent = bloom })
		local glow = Ui.make("ImageLabel", { Name = "Glow", BackgroundTransparency = 1, Image = WASH, ImageColor3 = RUNE_EDGE, ImageTransparency = 0.75, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62), Parent = bloom })
		local glyph = Ui.make("ImageLabel", { Name = "Glyph", BackgroundTransparency = 1, Image = RUNE, ImageRectSize = Vector2.new(512, 512), ImageColor3 = RUNE_GOLD,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.44, 0.44), ZIndex = 2, Parent = bloom })
		local ring = Ui.make("Frame", { Name = "Ring", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = bloom })
		local words = "TAKE IT \u{00B7} SHAPE IT \u{00B7} ASK IT \u{00B7} "
		local chars = {}
		for _, cp in utf8.codes(words) do
			table.insert(chars, utf8.char(cp))
		end
		for k, ch in chars do -- (each letter on the circle, its foot toward the glyph: 64 px on a 6-stud disc, 0.37 studs tall)
			local a = (k - 1) / #chars * 2 * math.pi
			Ui.make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 408 * math.sin(a), 0.5, -408 * math.cos(a)), Size = UDim2.fromOffset(70, 80),
				Rotation = math.deg(a), FontFace = TITLE, TextSize = 64, TextColor3 = RUNE_GOLD, TextStrokeColor3 = RUNE_STROKE, TextStrokeTransparency = 0.35, Text = ch, ZIndex = 3, Parent = ring })
		end
		for _, rr in { { 0.97, 7, RUNE_GOLD }, { 0.66, 5, RUNE_EDGE }, { 0.6, 2, RUNE_EDGE } } do -- (the stroke rings either side of the words, and the glyph's own)
			local c = Ui.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(rr[1], rr[1]), ZIndex = 3, Parent = ring })
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = c })
			Ui.make("UIStroke", { Color = rr[3], Thickness = rr[2], Transparency = 0.1, Parent = c })
		end
		for k = 0, 11 do -- (twelve ember ticks between the rings, like the Ember Core's dial)
			local a = k / 12 * 2 * math.pi
			Ui.make("Frame", { BackgroundColor3 = RUNE_GOLD, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 325 * math.sin(a), 0.5, -325 * math.cos(a)),
				Size = UDim2.fromOffset(6, 26), Rotation = math.deg(a), ZIndex = 3, Parent = ring })
		end
		parts.rune = { part = rp, gui = rg, glow = glow, glyph = glyph, ring = ring, scale = scale }
		-- (critic r6 2) a solid lectern under the book: a slanted board behind the covers, a post to the floor the ray
		-- finds, a foot on it. It rises with the open; no light stem, the book never hovers
		local lec = {}
		for _, nm in { "Board", "Post", "Foot" } do
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = "Lectern" .. nm, true, false, false, false
			p.Material, p.Color = Enum.Material.Wood, Color3.fromRGB(78, 48, 28)
			p.Shape = if nm == "Board" then Enum.PartType.Block else Enum.PartType.Cylinder
			p.Size, p.Transparency = Vector3.new(0.2, 0.2, 0.2), 1
			p.Parent = f
			lec[nm] = p
		end
		lec.Foot.Color = Color3.fromRGB(150, 112, 60)
		parts.lectern = lec
	end
	-- the hand under the board: a gold thread from the reach palm to the book's near-bottom corner
	local pa, pc = attach("Palm"), attach("Corner")
	parts.palm, parts.corner = pa, pc
	parts.thread = beam(pa, pc, { Width0 = 0.03, -- (r7: unused; the hand holds the book)
		 Width1 = 0.03, Segments = 8, FaceCamera = true, LightEmission = 0.15, LightInfluence = 0, Color = ColorSequence.new(GOLD_LEAF),
		Transparency = NumberSequence.new(0.3), CurveSize0 = -0.2, CurveSize1 = 0.12, Enabled = false })
	-- Star 8: a slow gold halo and the spells' constellation, behind the book only
	if star8() then
		local halo = Instance.new("Part")
		halo.Name, halo.Size, halo.Transparency = "Halo", Vector3.new(ReaderRig.HALO, ReaderRig.HALO, 0.02), 1
		halo.Anchored, halo.CanCollide, halo.CanTouch, halo.CanQuery, halo.CastShadow = true, false, false, false, false
		halo.Parent = f
		local hg = Ui.make("SurfaceGui", { Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(246, 246), LightInfluence = 0, Parent = halo })
		parts.halo = halo
		parts.haloImg = Ui.make("ImageLabel", { BackgroundTransparency = 1, Image = RUNE, ImageRectSize = Vector2.new(512, 512), ImageRectOffset = Vector2.new(512, 512), ImageColor3 = GOLD_LEAF,
			ImageTransparency = 0.35, Size = UDim2.fromScale(1, 1), Parent = hg })
		-- (7 stars on an arc above the book's top edge, inside the halo; gold threads between them)
		local pts = {}
		for k, id in ORDER do
			local a = math.rad(150 - (k - 1) * (120 / math.max(1, #ORDER - 1)))
			local x, y = 123 + 92 * math.cos(a), 150 - 92 * math.sin(a) - 30
			pts[k] = Vector2.new(x, y)
			Ui.make("ImageLabel", { BackgroundTransparency = 1, Image = WASH, ImageColor3 = LANTERN, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(20, 20),
				ImageTransparency = if PageInk.known({ view = view }, id) then 0.2 else 0.8, ZIndex = 3, Parent = hg })
		end
		for k = 2, #pts do
			local a, b = pts[k - 1], pts[k]
			local d = b - a
			PageInk.rule(hg, GOLD_LEAF, 0.5, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2), Size = UDim2.fromOffset(d.Magnitude, 2),
				Rotation = math.deg(math.atan2(d.Y, d.X)), ZIndex = 2 })
		end
	end
	-- light depth of field on the world (this client only), skipped on low graphics
	local low = false
	pcall(function()
		local q = settings().Rendering.QualityLevel
		low = q ~= Enum.QualityLevel.Automatic and q.Value <= 3
	end)
	local ugs = UserSettings():GetService("UserGameSettings")
	low = low or (ugs.SavedQualityLevel.Value > 0 and ugs.SavedQualityLevel.Value <= 3)
	if not low then
		local dof = Instance.new("DepthOfFieldEffect")
		dof.Name, dof.FocusDistance, dof.InFocusRadius, dof.FarIntensity, dof.NearIntensity = "ReadDof", 9.1, 2.2, 0.3, 0
		dof.Parent = camera
		parts.dof = dof
	end
	-- the hint line: the one 2D thing in the view
	local hg = Ui.screen("DemoBookHint", 21)
	table.insert(guis, hg)
	parts.hint = Ui.make("TextLabel", { Name = "BookHint", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(ReaderRig.HINT_W, 0, 0, ReaderRig.HINT_PX),
		FontFace = ITALIC, TextSize = 20, TextColor3 = BONE_INK, TextTransparency = 1, TextStrokeColor3 = Color3.fromRGB(14, 13, 14), TextStrokeTransparency = 1, TextWrapped = false,
		TextScaled = true, TextTruncate = Enum.TextTruncate.None, Text = "", Parent = hg })
	Ui.make("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 1, Parent = parts.hint }) -- (no ellipsis, ever: a narrow window shrinks the line)
	look(parts.L, "Leaf_T")
	look(parts.R, "Leaf_T")
	look(parts.T, "Leaf_T")
	for _, fo in parts.fore do
		look(fo.part, "Leaf_T")
	end
	f.Parent = camera
end

local function teardown()
	for _, g in guis do
		g:Destroy()
	end
	table.clear(guis)
	invalidate()
	if parts and parts.dof then
		parts.dof:Destroy()
	end
	if folder then
		folder:Destroy()
	end
	folder, parts = nil, nil
end

----- the shot -----
local function solve(aspect: number, mirrored: boolean)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local S = if rig then rig.S else ReaderRig.stage(root.CFrame)
	local cam, fov, book = ReaderRig.solve(S, aspect, mirrored)
	rig = { aspect = aspect, mirrored = mirrored, cam = cam, fov = fov, book = book, S = S }
	Grimoire.readMirror = mirrored
end
-- (critic r3 9) the shot probes look through your own body only: another player in the way blocks it like a wall
local function exclude(): { Instance }
	return { workspace.CurrentCamera, player.Character :: any }
end
local function excludeAll(): { Instance } -- (the eye-inside check: a player walking through the eye is no wall)
	local out: { Instance } = { workspace.CurrentCamera }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(out, p.Character)
		end
	end
	return out
end
-- spec 3: the plain shot, else its mirror, else no shot (nil)
local function choose(root: BasePart, head: BasePart, aspect: number): boolean?
	local S = ReaderRig.stage(root.CFrame)
	for _, m in { false, true } do
		if ReaderRig.probe(S, aspect, m, head.Position, exclude()) then
			return m
		end
	end
	return nil
end

----- the hint (spec 7): first match wins -----
local function nameOf(id: string?): string
	local row = id and Shared.BY[id]
	return row and row.name or ""
end
local function keysHere(id: string?): { number }
	return if id then PageInk.keysOf({ slots = Shared.slotsOf(player) }, id) else {}
end
local function hintText(): string
	local id = spellAt(n)
	local read = Keybinds.label("Read")
	local tabI = nil
	for i, tb in parts.tabs do
		if hover == tb.part then
			tabI = i
		end
	end
	local slots = Shared.slotsOf(player)
	if tabI and id then
		local held = slots[tabI]
		local k = keyOf(tabI)
		if (held == nil or held == "") and PageInk.capped(tabI) then
			local r = PageInk.capRealm(tabI)
			return if r then `{k} opens at Star {r}` else `{k} is sealed`
		elseif held == nil or held == "" then
			return `{k} is empty \u{00B7} click to mark {nameOf(id)} on {k}`
		elseif held == id then
			return `{k} holds {nameOf(id)} \u{00B7} right-click to untie it`
		else
			return `{k} holds {nameOf(held)} \u{00B7} click to put {nameOf(id)} there instead`
		end
	end
	if id and hover == parts.gutter and #keysHere(id) > 0 then -- (the untie lives on the ribbon's own hover)
		return `Right-click the ribbon to untie {nameOf(id)}`
	end
	if id and not PageInk.known({ view = view }, id) then
		return `{nameOf(id)} opens at Star {Shared.BY[id].opens} \u{00B7} A / D turns the page`
	elseif id then
		local keys = keysHere(id)
		if #keys > 0 then
			return `{nameOf(id)} is on {keyOf(keys[1])} \u{00B7} another key moves it`
		end
		return `Press a slot key to mark {nameOf(id)} \u{00B7} A / D turns the page`
	end
	return `Click a line to turn to it \u{00B7} click a word to change it \u{00B7} {read} closes`
end

----- turning -----
local function setPicked(id: string?)
	picked = id
	if Weave.setPicked then
		Weave.setPicked(id)
	end
end
local function land(k: number)
	if k ~= n then
		laidSpread = -1 -- (a new spread's ribbons are laid at once, no rise)
	end
	n = k
	local id = spellAt(k)
	if id and PageInk.known({ view = view }, id) then
		setPicked(id)
		lastRead = id
	end
	if parts then
		show(parts.gL, inkFor(k, "L"))
		show(parts.gR, inkFor(k, "R"))
		show(parts.gTF, nil)
		show(parts.gTB, nil)
		look(parts.L, "Leaf_T", id ~= nil and not PageInk.known({ view = view }, id))
		look(parts.R, "Leaf_T", id ~= nil and not PageInk.known({ view = view }, id))
	end
	if k == 1 then
		invalidate("s1R") -- (Study names the spell you came from)
		if parts then
			show(parts.gR, inkFor(1, "R"))
		end
	end
end
local function beginTurn()
	local to = table.remove(queue, 1)
	if not to or to == n or not parts then
		return
	end
	local dir = if to > n then 1 else -1
	Kit.sound("paper", nil, 0.45, 0.95 + math.random() * 0.15)
	if reduced() then
		land(to)
		Kit.sound("bk_gutter", nil, 0.35, 1)
		return
	end
	turn = { t = os.clock(), dir = dir, from = n, to = to, dur = if #queue > 0 then 0.2 else 0.32 }
	-- (the far page shows the new spread at once; the near page swaps when the leaf lands)
	if dir > 0 then
		show(parts.gR, inkFor(to, "R"))
		show(parts.gTF, inkFor(n, "R"))
		show(parts.gTB, inkFor(to, "L"))
	else
		show(parts.gL, inkFor(to, "L"))
		show(parts.gTB, inkFor(n, "L"))
		show(parts.gTF, inkFor(to, "R"))
	end
end
turnTo = function(k: number, jump: boolean?)
	k = math.clamp(k, 1, SPREADS)
	if not reading or closing then
		return
	end
	if jump and turn then
		table.clear(queue)
	end
	if #queue >= 2 then
		return
	end
	table.insert(queue, k)
	if not turn then
		beginTurn()
	end
end
local function page(dir: number)
	local last = queue[#queue] or (turn and turn.to) or n
	turnTo(last + dir)
end

----- tying (spec 6): the server's write first, the ribbon after -----
local function slot(i: number, empty: boolean)
	if not reading or not Weave.setSlot then
		return
	end
	if busy then -- (one deep)
		pendingSlot = { i, empty }
		return
	end
	local id = spellAt(n)
	if not empty then
		if not id then
			Hud.note("Turn to a spell first.")
			return
		elseif not PageInk.known({ view = view }, id) then
			Hud.note(`{nameOf(id)} opens at Star {Shared.BY[id].opens}.`)
			return
		end
	end
	if empty then
		local held = Shared.slotsOf(player)[i]
		if held == nil or held == "" then
			return
		end
	end
	busy = true
	local ok = Weave.setSlot(i, if empty then nil else id)
	busy = false
	if reading then
		if ok then
			if empty then
				Kit.sound("paper", nil, 0.3, 0.7)
			end
		else
			Kit.sound("x_fizzle", nil, 0.4, 1)
			tabFx[i] = tabFx[i] or {}
			tabFx[i].shake = os.clock()
		end
	end
	local p = pendingSlot
	pendingSlot = nil
	if p then
		slot(p[1], p[2])
	end
end
function BookView.slotKey(i: number)
	task.spawn(slot, i, false)
end

-- the laid ribbons follow the slots on this spread: a key that left drops first, then a new one rises and stamps
local function stamp(i: number, id: string)
	Kit.sound("bk_cut", nil, 0.6, 1)
	Kit.sound("paper", nil, 0.3, 0.8)
	if IMPACT[id] then
		Kit.sound(IMPACT[id], nil, 0.3, 1)
	end
	local e = cache[`s{n}R`]
	local s = e and e.h.seals and e.h.seals[i]
	if s and not reduced() then
		local sc = s:FindFirstChildOfClass("UIScale")
		if sc then
			sc.Scale = 1.4
			Kit.tween(sc, 0.12, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end
		local b = e.h.burst
		b.Position, b.ImageTransparency, b.Size = s.Position, 0.2, UDim2.fromOffset(58, 58)
		Kit.tween(b, 0.35, { ImageTransparency = 1, Size = UDim2.fromOffset(154, 154) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end
end
local function laidStep(now: number)
	local id = spellAt(n)
	local want = if id and not turn then keysHere(id) else {}
	if laidSpread ~= n or turn then -- (a new spread: laid at once)
		table.clear(laid)
		if not turn then
			for _, i in want do
				laid[i] = { a = 1, to = 1 }
			end
			laidSpread = n
		end
		return
	end
	local dropping = false
	for i, l in laid do
		if l.to == 1 and not table.find(want, i) then
			l.from, l.to, l.t, l.dur, l.ease, l.delay = l.a, 0, now, 0.18, quadIn, 0
			dropping = true
		end
	end
	for _, i in want do
		local l = laid[i]
		if not l or l.to == 0 then
			laid[i] = { a = 0, from = 0, to = 1, t = now, dur = 0.28, ease = backOut, delay = if dropping then 0.18 else 0, id = id }
			Kit.sound("cloth", nil, 0.25, 1)
		end
	end
	for i, l in laid do
		if l.t then
			local u = clamp01((now - l.t - l.delay) / l.dur)
			if reduced() then
				u = 1
			end
			l.a = l.from + (l.to - l.from) * l.ease(u)
			if u >= 1 then
				l.t = nil
				if l.to == 1 and l.id then
					stamp(i, l.id)
				elseif l.to == 0 then
					laid[i] = nil
				end
			end
		end
	end
end

----- placing it all, every frame -----
local function frameOf(axisDown: Vector3, right: Vector3, pos: Vector3): CFrame
	return CFrame.fromMatrix(pos, axisDown, right)
end
-- the arms' own C0s, put back. The reading pose bends C0, not Transform: the Animator rewrites Transform inside the
-- simulation step (after PreSimulation too), so a Transform pose never reached the screen (r3, measured)
local function restoreJoints()
	if parts and parts.c0 then
		for j, c0 in parts.c0 do
			if j.Parent then
				j.C0 = c0
			end
		end
		table.clear(parts.c0)
	end
end
local function step()
	if not reading or not rig or not parts then
		return
	end
	local camera = workspace.CurrentCamera
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		return
	end
	local now = os.clock()
	local still = reduced()
	local vp = camera.ViewportSize
	local aspect = vp.X / math.max(1, vp.Y)
	if math.abs(aspect - rig.aspect) > 1e-3 then
		solve(aspect, rig.mirrored)
	end
	local t = now - t0
	local tau = if closing then now - closing.t else -1
	-- the camera: eased in from the gameplay view, home again on the fold
	local a = if still then 1 else quadOut(clamp01(t / 0.5))
	if closing then
		a = if still then 0 else 1 - quadOut(clamp01(tau / 0.45))
	end
	-- (critic r5 5) the move swings ROUND the head, never through it: the eye orbits the head at >= 2.2 studs (yaw and
	-- radius eased from the gameplay view to the shot), aimed at a point eased from the old look to the shot's, and a
	-- wall between the head and the eye pulls it in front of the wall on every frame of the move, not only at its end
	local camCF = rig.cam
	local hd = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
	if a < 1 and hd then
		local hp = hd.Position
		local v0, v1 = from.Position - hp, rig.cam.Position - hp
		local f0, f1 = Vector3.new(v0.X, 0, v0.Z), Vector3.new(v1.X, 0, v1.Z)
		local y0, y1 = math.atan2(f0.X, f0.Z), math.atan2(f1.X, f1.Z)
		local dy = (y1 - y0 + math.pi) % (2 * math.pi) - math.pi
		local yaw = y0 + dy * a
		local rFlat = f0.Magnitude + (f1.Magnitude - f0.Magnitude) * a
		local h = v0.Y + (v1.Y - v0.Y) * a
		local dist = math.sqrt(rFlat * rFlat + h * h)
		if dist < 2.2 then -- (a close gameplay camera: pushed out to 2.2 from the first frame)
			local k = 2.2 / math.max(dist, 1e-3)
			rFlat, h = math.max(rFlat * k, 1.2), h * k
		end
		local pos = hp + Vector3.new(math.sin(yaw) * rFlat, h, math.cos(yaw) * rFlat)
		local aim0 = from.Position + from.LookVector * math.max(v0.Magnitude, 4)
		local aim1 = rig.cam.Position + rig.cam.LookVector * 9
		local ray = RaycastParams.new()
		ray.FilterType, ray.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, excludeAll()
		local d = pos - hp
		local hit = workspace:Raycast(hp, d, ray)
		if hit and hit.Instance.Transparency < 0.9 then
			pos = hp + d.Unit * math.max(0.6, (hit.Position - hp).Magnitude - 0.3)
		end
		camCF = CFrame.lookAt(pos, aim0:Lerp(aim1, a))
		BookView.camHeadDist = math.min(BookView.camHeadDist or math.huge, (pos - hp).Magnitude) -- (tests: the closest the move came)
	end
	camera.CFrame = camCF
	camera.FieldOfView = (savedFov or rig.fov) + (rig.fov - (savedFov or rig.fov)) * a
	-- the book: grown from the body book to its reading place, covers opening
	local g = if still then 1 else quadOut(clamp01(t / 0.45))
	-- (critic r5 5) the book never shows shut or flat: it rises off the palm already half open and opens on the way
	local c = if still then 1 else 0.5 + 0.5 * clamp01((t - 0.05) / 0.35)
	local r = 1
	if closing then
		r = if still then 0 else 1 - clamp01(tau / 0.15)
		c = if still then 0 else 1 - clamp01((tau - 0.1) / 0.2)
		g = if still then 0 else 1 - quadOut(clamp01((tau - 0.2) / 0.25))
	end
	local s = parts.s
	local K = ReaderRig.k() -- (critic r6 1: held at the chest, K of the old reading size)
	local u = 1 / s + (K - 1 / s) * g
	local bob = if still then CFrame.identity else CFrame.new(0, 0.02 * math.sin(2 * math.pi * 0.6 * now), 0) * CFrame.Angles(0, 0, math.rad(0.6) * math.sin(2 * math.pi * 0.35 * now))
	local bookCF = startCF:Lerp(rig.book, g) * bob
	BookView.bookCF = bookCF
	local function put(p: BasePart, lc: CFrame, size: Vector3)
		p.CFrame = bookCF * (CFrame.new(lc.Position * u) * lc.Rotation)
		p.Size = size * u
	end
	local function world(v: Vector3): Vector3
		return bookCF * (v * u)
	end
	local up, right = bookCF.UpVector, bookCF.RightVector
	-- (critic r2 3) the hand under the board. Until GrimRead is uploaded the Wake/Idle hold swung the arm at the camera:
	-- here the reach arm is posed on this client only (its shoulder's Transform, after the Animator), palm up toward the
	-- book's near-bottom corner, out at the side and never across the torso; a gold thread runs from the palm to the corner
	do
		local ch = player.Character
		local torso = ch and ch:FindFirstChild("Torso") :: BasePart?
		local m = if rig.mirrored then -1 else 1
		local jn = torso and torso:FindFirstChild(if rig.mirrored then "Right Shoulder" else "Left Shoulder") :: Motor6D?
		if parts.armJoint and parts.armJoint ~= jn then
			restoreJoints()
		end
		parts.armJoint = jn
		local cA, cB = world(Vector3.new(-W / 2, -H / 2, 0)), world(Vector3.new(W / 2, -H / 2, 0))
		if torso and jn and jn:IsA("Motor6D") then
			local pivot = torso.CFrame * Vector3.new(-1.5 * m, 0.5, 0)
			local near = if (cA - pivot).Magnitude < (cB - pivot).Magnitude then cA else cB
			-- (r3) out at the side and under the book, not at the corner itself (that hand swept into the tab row on screen).
			-- The whole arm part clears the book and the tabs by >= 0.012 of the frame at 16:9, 16:10, 21:9, 4:3, both ways
			-- (critic r3 7) lowered: palm up at the side, the forearm angled down and a little forward, not at the camera
			-- (r5) the arm breathes with GrimRead (0.42 Hz): the palm lifts 0.06 and eases out 0.05, so it is never a frozen box
			local sw = if still then 0 else math.sin(2 * math.pi * 0.42 * now)
			-- (r7) the book rests on its lectern: the arm hangs easy at the side, a little forward and out, so it never
			-- crosses the page from the lens over that shoulder (a reach to the board did, in every tuned shot)
			local d = torso.CFrame:VectorToWorldSpace(Vector3.new(0.05 * m, -1, 0.12 - 0.03 * sw)).Unit -- (r8: straight down a touch behind the shoulder, never out toward the lectern's fore-edge)
			local palmUp = (Vector3.yAxis - d * d:Dot(Vector3.yAxis)).Unit
			local armCF = CFrame.fromMatrix(pivot + d * 0.5, palmUp * m, -d) -- (an R6 palm faces the arm's inner side: +X left, -X right)
			-- (r5) kept when GrimRead plays: the track gives the others the book-on-palm pose, and on this client the head,
			-- torso and free arm; the reach arm still goes to the big book here, under the board
			do
				parts.c0 = parts.c0 or {}
				parts.c0[jn] = parts.c0[jn] or jn.C0
				-- C0 over the Animator's own Transform of this frame: the arm lands on armCF whatever the hold track does
				jn.C0 = parts.c0[jn]:Lerp(torso.CFrame:Inverse() * armCF * jn.C1 * jn.Transform:Inverse(), g)
				local hold = if rig.mirrored then torso:FindFirstChild("Left Shoulder") :: Motor6D? else nil
				if hold then -- mirrored: the hold arm lets the body book go too, or the Wake/Idle hold thrusts it at the camera
					parts.c0[hold] = parts.c0[hold] or hold.C0
					hold.C0 = parts.c0[hold]:Lerp(parts.c0[hold] * hold.Transform:Inverse(), g)
				end
			end
			parts.palm.WorldPosition = pivot + d * 1.5 + palmUp * 0.5
			parts.corner.WorldPosition = near
			parts.thread.Enabled = false
			parts.thread.Width0, parts.thread.Width1 = 0.03, 0.03
		else
			parts.thread.Enabled = false
		end
	end
	-- (critic r5 6) the reader looks at the book: the head turns toward its centre (yaw up to 35) and dips 12 degrees,
	-- over whatever the tracks give the neck this frame (as the arm above)
	do
		local ch = player.Character
		local torso = ch and ch:FindFirstChild("Torso") :: BasePart?
		local neck = torso and torso:FindFirstChild("Neck") :: Motor6D?
		if neck and neck:IsA("Motor6D") then
			local q = torso.CFrame:PointToObjectSpace(bookCF.Position) - Vector3.new(0, 1.5, 0)
			local yaw = math.clamp(math.atan2(-q.X, -q.Z), -math.rad(50), math.rad(50))
			-- (critic r6 1) it bows to the page too: the pitch down to the book's centre, up to 45 degrees
			local pitch = math.clamp(math.atan2(q.Y, Vector2.new(q.X, q.Z).Magnitude) * 0.6, -math.rad(28), math.rad(5)) -- (r7: 0.6 of the way, so the hair stays off the page)
			local headCF = torso.CFrame * CFrame.new(0, 1, 0) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, 0.5, 0)
			BookView.headPitch = math.deg(pitch)
			parts.c0 = parts.c0 or {}
			parts.c0[neck] = parts.c0[neck] or neck.C0
			neck.C0 = parts.c0[neck]:Lerp(torso.CFrame:Inverse() * headCF * neck.C1 * neck.Transform:Inverse(), g)
			BookView.headYaw = math.deg(yaw)
		end
	end
	-- (critic r2 1) the depth of field never softens the book or the reader: the in-focus band spans both
	if parts.dof then
		local eye = camera.CFrame.Position
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local db = (bookCF.Position - eye).Magnitude
		local dr = if root then (root.Position - eye).Magnitude else db
		parts.dof.FocusDistance = (db + dr) / 2
		parts.dof.InFocusRadius = math.abs(db - dr) / 2 + W * u / 2
	end
	-- the covers: hinged at the gutter, 90 degrees shut to a 4-degree V
	local th = math.rad(90 + (4 - 90) * c)
	local cs, sn = math.cos(th), math.sin(th)
	local coverHide = if g < 0.1 and not closing then 1 else 0 -- (its first frames: too small to read, so not shown at all)
	parts.Cover_F.LocalTransparencyModifier, parts.Cover_B.LocalTransparencyModifier = coverHide, coverHide
	put(parts.Cover_F, CFrame.new(0.17 * s, 0, ZC) * CFrame.fromMatrix(Vector3.zero, Vector3.new(cs, 0, sn), Vector3.yAxis) * CFrame.new(0.636 * s, 0, 0.026 * s), parts.Cover_F_size * s)
	put(parts.Cover_B, CFrame.new(-0.17 * s, 0, ZC) * CFrame.fromMatrix(Vector3.zero, Vector3.new(-cs, 0, sn), -Vector3.yAxis) * CFrame.new(0.647 * s, 0, 0.031 * s), parts.Cover_B_size * s)
	-- the pages (shown once the covers are most of the way open)
	local pagesOn = c > 0.6
	put(parts.spine, CFrame.new(0, 0, -0.2), Vector3.new(0.8, PAGE.Y + 0.06, 0.1))
	parts.spine.LocalTransparencyModifier = if pagesOn then 0 else 1
	put(parts.L, CFrame.Angles(0, V, 0) * CFrame.new(-1.35, 0, 0.03) * FLIP, PAGE)
	put(parts.R, CFrame.Angles(0, -V, 0) * CFrame.new(1.35, 0, 0.03) * FLIP, PAGE)
	parts.L.LocalTransparencyModifier, parts.R.LocalTransparencyModifier = if pagesOn then 0 else 1, if pagesOn then 0 else 1
	parts.gL.Enabled, parts.gR.Enabled = pagesOn, pagesOn
	-- the turning leaf
	if turn then
		local uu = clamp01((now - turn.t) / turn.dur)
		local phi = math.pi * sineInOut(if turn.dir > 0 then uu else 1 - uu)
		local lift = 0.12 * math.sin(math.pi * uu)
		put(parts.T, CFrame.new(0, 0, 0.045 + lift) * CFrame.Angles(0, -phi, 0) * CFrame.new(1.35, 0, 0) * FLIP, PAGE)
		parts.T.LocalTransparencyModifier = 0
		parts.gTF.Enabled, parts.gTB.Enabled = true, true
		if uu >= 1 then
			local to = turn.to
			turn = nil
			land(to)
			Kit.sound("bk_gutter", nil, 0.35, 1)
			beginTurn()
		end
	else
		parts.T.LocalTransparencyModifier = 1
		parts.gTF.Enabled, parts.gTB.Enabled = false, false
	end
	-- the fore-edge chapter tabs: Index, Ember, Sun, Woven
	local chapter = 1
	for k, at in CHAPTER_AT do
		if n >= at then
			chapter = k
		end
	end
	for k, fo in parts.fore do
		local pop = if k == chapter then 0.06 else 0
		put(fo.part, CFrame.Angles(0, -V, 0) * CFrame.new(W / 2 + 0.14 + pop, H / 2 - 0.55 - (k - 1) * 0.68, -0.01) * FLIP, FORE)
		fo.part.LocalTransparencyModifier = if pagesOn then 0 else 1
		fo.label.TextColor3 = if k == chapter then (if star8() then GOLD_LEAF else INK_IRON) else INK_FADED
	end
	-- the key tabs on their ribbons (falling 0.45-0.75 s, 0.025 s apart in key order)
	local id = spellAt(n)
	local expecting = id ~= nil and PageInk.known({ view = view }, id) and #keysHere(id) == 0 and now - lastInput > 1.5 and not still
	local breathe = if expecting then 1 + 0.02 * (1 + math.sin(2 * math.pi * 0.8 * now)) else 1
	for i, tb in parts.tabs do
		local e = if still then 1 else quadOut(clamp01((t - 0.45 - (i - 1) * 0.025) / 0.1))
		e = math.min(e, r)
		local T, roll = ReaderRig.tabAt(bookCF, camera.CFrame.Position, i, u) -- (r7: plumb under the held book, turned to the lens)
		local fx = tabFx[i]
		local hov = hover == tb.part
		local lift = if hov then 0.08 else 0
		if fx and fx.swing and not still then
			local v = (now - fx.swing) / 0.5
			roll += if v < 1 then 4 * math.sin(v * 2 * math.pi) * (1 - v) else 0
		end
		if fx and fx.shake and not still then
			local v = (now - fx.shake) / 0.3
			roll += if v < 1 then 4 * math.sin(v * 6 * math.pi) else 0
		end
		local foot = Vector3.new((i - 5) * 0.012, -H / 2 + 0.04, 0.04) -- (close at the gutter's foot: the silks overlap there)
		local pos = world(foot):Lerp(T.Position, e) + T.ZVector * lift * u
		tb.part.CFrame = CFrame.fromMatrix(pos, T.XVector, T.YVector, T.ZVector) * CFrame.Angles(0, 0, math.rad(roll)) * FLIP
		tb.part.Size = TAB * u * (breathe * math.max(e, 0.05))
		local on = e > 0.02
		tb.part.LocalTransparencyModifier = if on then 0 else 1
		tb.gui.Enabled = on
		tb.a0.WorldCFrame = frameOf(-Vector3.yAxis, T.XVector, world(foot))
		tb.a1.WorldCFrame = frameOf(-Vector3.yAxis, T.XVector, tb.part.CFrame * Vector3.new(0, tb.part.Size.Y / 2, 0))
		tb.beam.Enabled = on
		tb.beam.Width0, tb.beam.Width1 = 0.08 * u, 0.14 * u
		tb.beam.CurveSize0, tb.beam.CurveSize1 = (0.25 + JIT[i]) * u * e, (0.18 - 0.5 * JIT[i]) * u * e
		local held = Shared.slotsOf(player)[i]
		tb.beam.Transparency = NumberSequence.new(if held and held ~= "" then 0 elseif PageInk.capped(i) then 0.7 else 0.35)
		-- (the tab's name inks in when its key changes)
		if fx and fx.ink then
			local v = clamp01((now - fx.ink) / 0.2)
			local nm = tb.gui:FindFirstChild("Ink") and tb.gui.Ink:FindFirstChild("Name")
			if nm then
				nm.TextTransparency = 1 - v
			end
			if v >= 1 then
				fx.ink = nil
			end
		end
	end
	-- the laid ribbons: from the gutter's top to its foot, in the gutter only
	laidStep(now)
	local keys = {}
	for i in laid do
		table.insert(keys, i)
	end
	table.sort(keys)
	for i = 1, 9 do
		local l = laid[i]
		local b = parts.laid[i]
		if l and l.a > 0.01 and r > 0.02 then
			if not b then
				local top, ft = attach("LaidTop" .. i), attach("LaidFoot" .. i)
				b = ribbonBeam(ft, top, i, 0.11, 0.11)
				b.Segments = 2
				parts.laid[i] = b
			end
			local k = table.find(keys, i) or 1
			local x = if #keys >= 2 then (k == 1 and -0.055 or 0.055) else 0
			local w = if #keys >= 2 then 0.10 else 0.11
			local foot = Vector3.new(x, -H / 2 + 0.04, 0.045)
			local top = Vector3.new(x, PAGE.Y / 2 - 0.15, 0.045) -- (critic r3 2: never past the page's top)
			b.Attachment0.WorldCFrame = frameOf(up, right, world(foot))
			b.Attachment1.WorldCFrame = frameOf(up, right, world(foot:Lerp(top, l.a)))
			b.Width0, b.Width1 = w * u, w * u
			b.Enabled = true
		elseif b then
			b.Enabled = false
		end
	end
	put(parts.gutter, CFrame.new(0, 0, 0.06), Vector3.new(0.2, H, 0.05))
	parts.gutter.CanQuery = next(laid) ~= nil
	-- the lantern and the lectern of light (critic r3 3: no floor rune, the owner finds ground circles boring; the stem
	-- hangs from the book and fades out just above the hint line, so it never crosses the hint's ink)
	local lv = level()
	parts.lightAt.WorldPosition = world(Vector3.new(0, 0, 1.2))
	parts.light.Brightness, parts.light.Range = LIGHT[lv][1] * g, LIGHT[lv][2]
	-- (critic r5 7) the column runs from the gutter's foot to the real floor (the hint line sits over the book now)
	local base = world(Vector3.new(0, -H / 2 - 0.05, -0.25))
	if not parts.floorAt or (parts.floorFrom - base).Magnitude > 0.05 then -- (cast once per placement, not every frame)
		local fray = RaycastParams.new()
		fray.FilterType, fray.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, excludeAll()
		local hitF = workspace:Raycast(base, Vector3.new(0, -8, 0), fray)
		parts.floorFrom, parts.floorAt, parts.floorHit = base, if hitF then hitF.Position else base - Vector3.new(0, 2, 0), hitF ~= nil
	end
	local floor = parts.floorAt
	parts.stemPts = { base, floor }
	local grow = if still then 1 else clamp01((t - 0.2) / 0.3)
	if closing then
		grow = math.min(grow, 1 - clamp01(tau / 0.2))
	end
	local st = parts.stem[1]
	st.beam.Enabled = false -- (critic r6 2: the book is held, so no stand under it)
	if st.beam.Enabled then
		st.a0.WorldCFrame = CFrame.lookAt(floor, floor + Vector3.yAxis)
		st.a1.WorldCFrame = CFrame.lookAt(floor:Lerp(base, grow), floor:Lerp(base, grow) + Vector3.yAxis)
		st.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, if parts.floorHit then 0.55 else 1), NumberSequenceKeypoint.new(0.5, 0.4), NumberSequenceKeypoint.new(1, 0.3) })
	end
	do -- the lectern: the board behind the covers, the post from its back down to the floor, rising with the open
		local lec = parts.lectern
		local on = parts.floorHit and grow > 0.01
		local top = world(Vector3.new(0, -H * 0.15, -0.3))
		local foot = Vector3.new(top.X, floor.Y, top.Z)
		local tip = foot:Lerp(top, grow)
		lec.Board.CFrame = bookCF * CFrame.new(0, 0, -0.1 * u)
		-- (critic r7 7) T4 and Star 8: the board is gilt and stands proud of the covers, a gold edge round the spread
		local gilt = lv >= 4
		lec.Board.Size = (if gilt then Vector3.new(W * 1.08, H * 1.12, 0.12) else Vector3.new(W * 1.02, H * 1.04, 0.12)) * u
		lec.Board.Color, lec.Board.Material = if gilt then GOLD_LEAF else Color3.fromRGB(78, 48, 28), if gilt then Enum.Material.Foil else Enum.Material.Wood
		parts.lecFoot = foot
		lec.Post.CFrame = CFrame.new((foot + tip) / 2) * CFrame.Angles(0, 0, math.pi / 2)
		lec.Post.Size = Vector3.new(math.max(0.05, (tip - foot).Magnitude), 0.26, 0.26)
		lec.Foot.CFrame = CFrame.new(foot + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		lec.Foot.Size = Vector3.new(0.12, 1.2, 1.2)
		lec.Board.Transparency = if on then 1 - grow elseif gilt then 1 - g else 1
		lec.Post.Transparency = if on and grow > 0.02 then 0 else 1
		lec.Foot.Transparency = if on then 0 else 1
	end
	local rn = parts.rune
	local ra = if still then 1 else clamp01((t - 0.25) / 0.45)
	if closing then
		ra = math.min(ra, 1 - clamp01(tau / 0.2))
	end
	rn.gui.Enabled = parts.floorHit and ra > 0.01
	if rn.gui.Enabled then
		local fwd = rig.S.LookVector
		local lf = parts.lecFoot or bookCF.Position
		local at = Vector3.new(lf.X, floor.Y + 0.03, lf.Z) -- (critic r7 3: round the lectern's foot, under the book)
		rn.part.CFrame = CFrame.lookAt(at, at - fwd)
		rn.scale.Scale = if still then 1 else 0.3 + 0.7 * backOut(ra) -- (it ignites outward from the glyph)
		local root = PageInk.rootOf(spellAt(n) or "ember_mote") or "ember"
		local cell = if star8() then 4 elseif root == "sun" then 2 elseif root == "woven" then 3 else 1
		rn.glyph.ImageRectOffset = Vector2.new((cell - 1) % 2 * 512, (cell - 1) // 2 * 512)
		rn.glyph.ImageColor3 = ROOT_INK[root] or ROOT_INK.ember
		rn.ring.Rotation = if still then 0 else (now * (if star8() then 14 else 6)) % 360
		rn.gui.Brightness = if star8() then 1 else 0.6
		rn.glyph.Rotation = if still then 0 else -(now * 3) % 360
		local pulse = if still then 0 else 0.06 * math.sin(2 * math.pi * 0.5 * now)
		rn.glow.ImageTransparency = 1 - ((if star8() then 0.5 else 0.25) + pulse) * ra
		rn.glyph.ImageTransparency = 1 - 0.95 * ra
		rn.glyph.ImageColor3 = if star8() then GOLD_LEAF else RUNE_GOLD -- (lit from inside, whatever the root; Star 8 the starlit cell, gilt)
		for _, k in rn.ring:GetChildren() do
			if k:IsA("TextLabel") then
				k.TextTransparency = 1 - 0.95 * ra
			end
		end
	end
	if parts.halo then
		put(parts.halo, CFrame.new(ReaderRig.HALO_X * (if rig.mirrored then -1 else 1), H * 0.10, -0.6) * FLIP, Vector3.new(ReaderRig.HALO, ReaderRig.HALO, 0.02))
		parts.haloImg.Rotation = if still then 0 else (now * 3) % 360
		parts.haloImg.ImageTransparency = 1 - 0.85 * g -- (critic r7 7: rich enough to tell from T1 at a glance)
	end
	-- the live miniature on the open verso (30 fps, cells 1-14), its ring turning from T3
	local verso = cache[`s{n}L`]
	if verso and not turn then
		local h = verso.h
		if h.flip and not still then
			local cell = math.floor(now * 30) % ((h.last or 13) + 1) -- (critic r2 2: only the frames with ink; past them the cells are empty)
			h.flip.Position = UDim2.fromScale(-(cell % 4), -(cell // 4))
		end
		if h.ring then
			h.ring.Rotation = if lv >= 3 and not still then (now * 2) % 360 else 0
		end
	end
	-- the margin note: the server's word, inked in over 0.25 s, gone after 4 s
	local recto = cache[`s{n}R`]
	if recto and recto.h.note then
		local v = now - note.at
		recto.h.note.Text = note.text
		recto.h.note.TextColor3 = if note.refused then WAX else INK_FADED
		recto.h.note.TextTransparency = if v < 0.25 then 1 - v / 0.25 elseif v < 4 then 0 elseif v < 4.5 then (v - 4) / 0.5 else 1
		if recto.h.noteWash then
			recto.h.noteWash.ImageTransparency = if note.text == "" then 1 else 1 - (1 - PageInk.WASH_T) * (1 - recto.h.note.TextTransparency)
		end
	end
	-- the hint, 0.6 s in
	local hx = if rig.mirrored then 1 - ReaderRig.HINT_X else ReaderRig.HINT_X
	parts.hint.Position = UDim2.fromScale(hx, ReaderRig.HINT_Y)
	local ha = if still then 1 else clamp01((t - 0.6) / 0.2)
	if closing then
		ha = 0
	end
	parts.hint.TextTransparency = 1 - 0.9 * ha
	parts.hint.TextStrokeTransparency = 1 - 0.45 * ha
	local ht = hintText()
	if parts.hint.Text ~= ht then
		parts.hint.Text = ht
	end
	-- what the mouse is over
	local m = UserInputService:GetMouseLocation()
	local mray = camera:ViewportPointToRay(m.X, m.Y)
	local pick = RaycastParams.new()
	pick.FilterType, pick.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { folder }
	local over = if closing then nil else workspace:Raycast(mray.Origin, mray.Direction * 60, pick)
	local was = hover
	hover = over and over.Instance
	BookView.hoverPoint = over and over.Position
	if hover ~= was and hover then
		for i, tb in parts.tabs do
			if tb.part == hover and now - hoverAt >= 0.08 then
				hoverAt = now
				tabFx[i] = tabFx[i] or {}
				tabFx[i].swing = now
				Kit.sound("cloth", nil, 0.2, 1)
			end
		end
	end
	-- the fold: done when the camera is home
	if closing and tau >= 0.45 then
		local done = closing.done
		closing = nil
		jolted = true -- (a fold is no hit: no jolt)
		task.defer(done)
	end
end

----- the reader stays whole, and nothing overlaps (spec 2, 10B): every half second -----
local LIMBS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local LEAF_LUM = 121.6 -- (the leaf ColorMap's mean, 149,118,76, emb_assets .../grim_leaf_color.png)
local warnedBody = false
local function rectOf(camera: Camera, pts: { Vector3 }): { number }?
	if #pts == 0 then
		return nil
	end
	local vp = camera.ViewportSize
	local r = { math.huge, math.huge, -math.huge, -math.huge }
	for _, p in pts do
		local s = camera:WorldToViewportPoint(p)
		local x, y = s.X / vp.X, s.Y / vp.Y
		r[1], r[2], r[3], r[4] = math.min(r[1], x), math.min(r[2], y), math.max(r[3], x), math.max(r[4], y)
	end
	return r
end
local function corners(p: BasePart, out: { Vector3 })
	ReaderRig.box(p.CFrame, Vector3.zero, p.Size / 2, out)
end
local function audit()
	local camera = workspace.CurrentCamera
	local c = player.Character
	if not c or not parts then
		return
	end
	local body, arm = {}, {}
	local reach = if rig and rig.mirrored then "Right Arm" else "Left Arm" -- (checked on its own, as ReaderRig.check does)
	for _, name in LIMBS do
		local p = c:FindFirstChild(name) :: BasePart?
		if p then
			if p.LocalTransparencyModifier > 0 then
				p.LocalTransparencyModifier = 0
				if not warnedBody then
					warnedBody = true
					warn("[BookView] a limb was see-through while reading: put back")
				end
			end
			corners(p, if name == reach then arm else body)
		end
	end
	if closing or turn or os.clock() - t0 < 0.8 then
		return -- (the layout is measured at rest)
	end
	local book, tabs, rib = {}, {}, {}
	for _, p in { parts.Cover_F, parts.Cover_B, parts.L, parts.R } do
		corners(p, book)
	end
	for _, fo in parts.fore do
		corners(fo.part, book)
	end
	for _, tb in parts.tabs do
		corners(tb.part, tabs)
		local a0, a1 = tb.a0.WorldPosition, tb.a1.WorldPosition
		local ax = -Vector3.yAxis
		table.insert(rib, a0)
		table.insert(rib, a0 + ax * tb.beam.CurveSize0)
		table.insert(rib, a1 - ax * tb.beam.CurveSize1)
		table.insert(rib, a1)
	end
	local vp = camera.ViewportSize
	-- (screen pixels: a gui's AbsolutePosition starts under the top bar inset; its ScreenGui's own sits at -inset)
	local hp = parts.hint.AbsolutePosition - (parts.hint.Parent :: ScreenGui).AbsolutePosition
	local hint = { hp.X / vp.X, hp.Y / vp.Y, (hp.X + parts.hint.AbsoluteSize.X) / vp.X, (hp.Y + parts.hint.AbsoluteSize.Y) / vp.Y }
	-- (critic r3 2, 3) the stem's beams and the laid ribbons' ends are measured too
	local stem = {}
	if parts.stemPts and parts.stem[1].beam.Enabled then
		for _, p in parts.stemPts do
			for _, dx in { -0.2, 0.2 } do
				table.insert(stem, p + BookView.bookCF.RightVector * dx)
			end
		end
	end
	local laidPts, pages = {}, {}
	for _, b in parts.laid do
		if b.Enabled then
			table.insert(laidPts, b.Attachment0.WorldPosition)
			table.insert(laidPts, b.Attachment1.WorldPosition)
		end
	end
	corners(parts.L, pages)
	corners(parts.R, pages)
	local rects = { body = rectOf(camera, body), book = rectOf(camera, book), tabs = rectOf(camera, tabs), rib = rectOf(camera, rib), hint = hint,
		arm = if #arm > 0 then rectOf(camera, arm) else nil, stem = rectOf(camera, stem), laid = rectOf(camera, laidPts), pages = rectOf(camera, pages) }
	local overlaps = {}
	for _, pr in { { "body", "hint" }, { "tabs", "hint" }, { "book", "hint" }, { "arm", "hint" } } do
		local a, b = rects[pr[1]], rects[pr[2]]
		if a and b and not ReaderRig.apart(a, b, 0) then
			table.insert(overlaps, pr[1] .. "-" .. pr[2])
		end
	end
	for _, pr in { { "stem", "hint" }, { "stem", "body" } } do
		local a, b = rects[pr[1]], rects[pr[2]]
		if a and b and not ReaderRig.apart(a, b, 0) then
			table.insert(overlaps, pr[1] .. "-" .. pr[2])
		end
	end
	-- (critic r6 1) the ink the reader's own body hides from the lens: rays to a 5 x 5 grid inside each page's margins
	local hidden = 0
	do
		local ray = RaycastParams.new()
		ray.FilterType, ray.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { c }
		local eye = camera.CFrame.Position
		for _, pg in { parts.L, parts.R } do
			for gx = -2, 2 do
				for gy = -2, 2 do
					local p = pg.CFrame * Vector3.new(gx / 2 * pg.Size.X * 0.39, gy / 2 * pg.Size.Y * 0.4, 0)
					if workspace:Raycast(eye, p - eye, ray) then
						hidden += 1
					end
				end
			end
		end
		if hidden > 0 then
			table.insert(overlaps, "body-ink")
		end
	end
	if rects.laid and rects.pages and rects.laid[2] < rects.pages[2] then -- (a laid ribbon's top above the page's top edge)
		table.insert(overlaps, "laid-page")
	end
	-- (critic r2 1) the parchment stays near PARCH_MID, well under cream. shortcut: an estimate from the wash, the leaf's
	-- emissive and the lantern, not a screen read (the engine gives none); the r3 capture measures the real pixels
	local sa = parts.R:FindFirstChildOfClass("SurfaceAppearance")
	local em = if sa and SA_LIVE then sa.EmissiveStrength else 0.3
	local wash = parts.gR:FindFirstChild("Wash")
	local wa = if wash then 1 - wash.ImageTransparency else 0
	local lum = function(c: Color3): number
		return 255 * (0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B)
	end
	local pageLum = wa * lum(PARCH_LIGHT) + (1 - wa) * LEAF_LUM * (0.45 + 0.6 * em + 0.12 * parts.light.Brightness)
	if pageLum > 1.1 * lum(PARCH_MID) and not warned.bright then
		warned.bright = true
		warn("[BookView] the pages read near cream", math.floor(pageLum), "vs PARCH_MID", math.floor(lum(PARCH_MID)))
	end
	report = { aspect = rig.aspect, mirrored = rig.mirrored, rects = rects, overlaps = overlaps, pageLum = pageLum }
	if folder then -- (the MP harness reads these: execute_luau gets its own copy of this module)
		folder:SetAttribute("Overlaps", table.concat(overlaps, ","))
		folder:SetAttribute("Mirrored", rig.mirrored)
		folder:SetAttribute("Aspect", rig.aspect)
		folder:SetAttribute("Rects", game:GetService("HttpService"):JSONEncode(rects))
		folder:SetAttribute("Spread", n)
		folder:SetAttribute("Picked", picked or "")
		folder:SetAttribute("PageLum", pageLum)
		folder:SetAttribute("HiddenInk", hidden)
		folder:SetAttribute("HeadYaw", BookView.headYaw or 0)
		folder:SetAttribute("HeadPitch", BookView.headPitch or 0)
		folder:SetAttribute("Facing", BookView.bookCF.ZVector:Dot(((c:FindFirstChild("Head") and c.Head.Position or BookView.bookCF.Position) - BookView.bookCF.Position).Unit))
		folder:SetAttribute("ChestDist", (BookView.bookCF.Position - (c:FindFirstChild("Torso") and c.Torso.CFrame * Vector3.new(0, 0.5, -0.5) or BookView.bookCF.Position)).Magnitude)
	end
	if #overlaps > 0 then
		local key = table.concat(overlaps, ",") .. tostring(rig.mirrored)
		if not warned[key] then
			warned[key] = true
			warn("[BookView] overlap", key, rig.aspect)
		end
		-- (critic r7 2) one layout per open: plain or mirrored is chosen by the probes before the first frame, never
		-- flipped mid-read (the old flip here read as a jump cut)
	end
end
function BookView.layoutReport(): any
	return report
end

----- input -----
local function tabOf(part: Instance?): number?
	if not parts then
		return nil
	end
	for i, tb in parts.tabs do
		if tb.part == part then
			return i
		end
	end
	return nil
end
local function foreOf(part: Instance?): number?
	if not parts then
		return nil
	end
	for k, fo in parts.fore do
		if fo.part == part then
			return k
		end
	end
	return nil
end
local function corner(): number? -- the page corner under the mouse: 1 forward, -1 back
	if not hover or not parts or not BookView.hoverPoint then
		return nil
	end
	local u = parts.L.Size.X / PAGE.X
	local lp = BookView.bookCF:PointToObjectSpace(BookView.hoverPoint) / u
	if lp.Y > -H / 2 + 0.18 * PAGE.Y - (PAGE.Y - H) / 2 then
		return nil
	end
	if hover == parts.R and lp.X > 2.1 then
		return 1
	elseif hover == parts.L and lp.X < -2.1 then
		return -1
	end
	return nil
end
UserInputService.InputBegan:Connect(function(input, processed)
	if not reading or closing or processed or UserInputService:GetFocusedTextBox() then
		return
	end
	lastInput = os.clock()
	local kc = input.KeyCode
	local k = Keybinds.slotOf(kc)
	if k then
		BookView.slotKey(k)
	elseif kc == Enum.KeyCode.A or kc == Enum.KeyCode.Left then
		page(-1)
	elseif kc == Enum.KeyCode.D or kc == Enum.KeyCode.Right then
		page(1)
	elseif kc == Enum.KeyCode.Tab then
		turnTo(if n == 1 then (spreadOf(lastRead or picked) or 2) else 1, true)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		local ti, fi, cn = tabOf(hover), foreOf(hover), corner()
		if ti then
			task.spawn(slot, ti, false)
		elseif fi then
			turnTo(CHAPTER_AT[fi] or 1, true)
		elseif cn then
			page(cn)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		local ti = tabOf(hover)
		if ti then
			task.spawn(slot, ti, true)
		elseif parts and hover == parts.gutter then
			local keys = keysHere(spellAt(n))
			if keys[1] then
				task.spawn(slot, keys[1], true)
			end
		end
	end
end)
UserInputService.InputChanged:Connect(function(input, processed)
	if reading and not closing and not processed and input.UserInputType == Enum.UserInputType.MouseWheel then
		lastInput = os.clock()
		page(if input.Position.Z < 0 then 1 else -1) -- (wheel down: forward)
	end
end)

----- the server's word -----
-- (a slot, a Study, a refusal): the margin note on the open recto
Weave.onStatus = function(said: string, refused: boolean?)
	note.text, note.refused, note.at = said, refused == true, os.clock()
end
local function redrawTabs()
	if not parts then
		return
	end
	local c = ctx()
	for i, tb in parts.tabs do
		local now = c.slots[i] or ""
		if now ~= (lastSlots[i] or "") then
			tabFx[i] = tabFx[i] or {}
			tabFx[i].ink = os.clock()
		end
		lastSlots[i] = now
		local old = tb.gui:FindFirstChild("Ink")
		if old then
			old:Destroy()
		end
		local f = PageInk.tab(i, c)
		f.Parent = tb.gui
		local capped = PageInk.capped(i) and now == ""
		look(tb.part, "Leaf_T", capped)
		local w = tb.gui:FindFirstChild("Wash")
		if w then
			w.ImageTransparency = if capped then 0.7 else 0.45
		end
	end
end
-- everything inked again (the slots, the keys, a Study, the server's view changed)
function BookView.redraw()
	if not reading or not parts then
		return
	end
	invalidate()
	redrawTabs()
	if not turn then
		land(n)
	end
end
function BookView.onView(v: any)
	view = v
	if choosing and reading and not turn then
		choosing = false
		local s1 = Shared.slotsOf(player)[1]
		local first = nil
		for _, id in ORDER do
			if PageInk.known({ view = view }, id) then
				first = first or id
			end
		end
		local k = spreadOf(lastRead) or spreadOf(s1 ~= "" and s1 or nil) or spreadOf(first)
		if k and n == 1 then
			n = k
			laidSpread = -1
		end
	end
	if picked and not PageInk.known({ view = view }, picked) then
		picked = nil
	end
	BookView.redraw()
end
Weave.onView = BookView.onView
player:GetAttributeChangedSignal("Weave"):Connect(BookView.redraw) -- (the slots' mirror the server sets)
Keybinds.changed.Event:Connect(BookView.redraw)
-- (r5) a realm change mid-read (a Wall, a dev command) asks the server again, so page locks and slot caps never go stale;
-- the redraw also covers the caps alone (they come from the Star attribute, not the view)
for _, a in { "Star", "Path", "InTrial" } do
	player:GetAttributeChangedSignal(a):Connect(function()
		if Weave.onChange then
			Weave.onChange()
		end
		BookView.redraw()
	end)
end
player.CharacterAdded:Connect(function()
	lastRead = nil -- (one life)
end)

----- open and close (Menu) -----
-- (critic F5) the 2D chrome in other colours steps aside while you read: Menu and DevPanel add theirs here
BookView.chrome = {} :: { GuiObject }
local chromeWas: { [GuiObject]: boolean } = {}
local bloomWas: number? = nil
local bloomThrWas: number? = nil
-- the 2D chrome steps aside for the book and for the M codex alike (critic r2 8): Menu's own (its M button), the key
-- bar (Weave), the standard, the DEV badge. on = false puts back what was shown
local holders: { [string]: boolean } = {} -- (who wants the chrome away: "book", "codex", "core")
local worldWas: { [Instance]: boolean } = {}
function BookView.hideChrome(on: boolean, who: string?)
	holders[who or "book"] = if on then true else nil
	-- (critic r6 4) over the Ember Core and the codex the world's signs and banners go too (the book's rune stays: it is the book's)
	local world = holders.codex or holders.core
	if not world then
		for gg, was in worldWas do
			if gg.Parent then
				gg.Enabled = was
			end
		end
		table.clear(worldWas)
	elseif next(worldWas) == nil then
		for _, gg in workspace:GetDescendants() do
			if (gg:IsA("SurfaceGui") or gg:IsA("BillboardGui")) and gg.Enabled and not gg:IsDescendantOf(workspace.CurrentCamera) and gg.Parent and gg.Parent.Name ~= "Rune" then
				worldWas[gg] = true
				gg.Enabled = false
			end
		end
	end
	if next(holders) == nil then
		for gg, was in chromeWas do
			if gg.Parent then
				gg.Visible = was
			end
		end
		table.clear(chromeWas)
		return
	end
	local list = table.clone(BookView.chrome)
	table.insert(list, Hud.gui:FindFirstChild("Rood")) -- (the key bar: the tabs say what is on each slot key)
	table.insert(list, Hud.gui:FindFirstChild("Standard")) -- (the health standard; any hurt closes the book)
	local dev = player:FindFirstChildOfClass("PlayerGui") and player.PlayerGui:FindFirstChild("DemoDev")
	for _, b in if dev then dev:GetChildren() else {} do
		if b:IsA("TextButton") and string.sub(b.Text, 1, 3) == "DEV" then
			table.insert(list, b)
		end
	end
	for _, gg in list do
		if gg.Parent and chromeWas[gg] == nil then
			chromeWas[gg] = gg.Visible
			gg.Visible = false
		end
	end
end
local BLOOM_CAP = 0.15 -- (critic A3: the bloom smeared the lit pages; put back on close)
BookView.requestClose = nil :: (() -> ())? -- (Menu's close: the book shuts on its own when the shot is lost)
-- false when the camera is not the player's own (a dev panel or a cut scene holds it), or no shot is clear here
function BookView.open(): boolean
	local camera = workspace.CurrentCamera
	if reading or camera.CameraType ~= Enum.CameraType.Custom then
		return false
	end
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = c and c:FindFirstChild("Head") :: BasePart?
	if not root or not head then
		return false
	end
	local vp = camera.ViewportSize
	local aspect = vp.X / math.max(1, vp.Y)
	local mirrored = choose(root, head, aspect) -- (the probes run before anything moves)
	if mirrored == nil then
		Hud.note("Find open ground to read.")
		Kit.sound("paper", nil, 0.3, 0.7)
		return false
	end
	reading, closing, jolted = true, nil, false
	view = view or Weave.lastView
	rig = nil
	solve(aspect, mirrored)
	BookView.hideChrome(true)
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom and bloom.Intensity > BLOOM_CAP then
		bloomWas = bloom.Intensity
		bloom.Intensity = BLOOM_CAP
	end
	if bloom and bloom.Threshold < 1.5 then -- (critic r2 1: no bloom on the leaves; the world behind is soft anyway)
		bloomThrWas = bloom.Threshold
		bloom.Threshold = 1.5
	end
	-- (saved without CameraRig's toe-in/shake turn: put back with it, every read swung the view 4 degrees)
	saved, from, t0 = camera.CFrame * CameraRig.addedTurn():Inverse(), camera.CFrame, os.clock()
	savedFov = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	build()
	local entry = Grimoire.myBook()
	local gp = entry and entry.book:FindFirstChild("GrimPage", true) :: Attachment?
	-- (critic r5 5) the book rises off the reading palm (the body book is hidden from this frame), never from the hip
	local palmArm = c:FindFirstChild(if rig.mirrored then "Right Arm" else "Left Arm") :: BasePart?
	local from0 = if palmArm then palmArm.CFrame * Vector3.new(0, -0.6, 0) elseif gp then gp.WorldPosition else root.Position
	startCF = CFrame.new(from0) * rig.book.Rotation
	BookView.camHeadDist = nil
	table.clear(laid)
	table.clear(tabFx)
	table.clear(queue)
	turn, hover, laidSpread, busy, pendingSlot = nil, nil, -1, false, nil
	note.at = -math.huge
	lastSlots = table.clone(Shared.slotsOf(player))
	-- the spread to open on: the last read this life, the spell on slot 1, the first you know, else Contents
	local first = nil
	for _, id in ORDER do
		if PageInk.known({ view = view }, id) then
			first = first or id
		end
	end
	local s1 = Shared.slotsOf(player)[1]
	n = spreadOf(lastRead) or spreadOf(s1 ~= "" and s1 or nil) or spreadOf(first) or 1
	choosing = view == nil -- (no word from the server yet: choose again when it comes)
	picked = nil
	redrawTabs()
	land(n)
	Kit.sound("bk_summon", nil, 0.7, 1)
	task.delay(0.3, function()
		if reading and not closing then
			Kit.sound("paper", nil, 0.4, 0.9)
		end
	end)
	local fl = FLOURISH[level()]
	if fl then
		task.delay(0.45, function()
			if reading and not closing then
				Kit.sound(fl, nil, if star8() then 0.5 else 0.4, 1)
			end
		end)
	end
	hookConn = Perf.hook("BookView", RunService.RenderStepped, function()
		step()
		local now = os.clock()
		if now >= nextCheck then
			nextCheck = now + 0.5
			audit()
		end
		if now >= nextProbe and rig then -- (the eye inside a part, a door swung shut: close; never flip mid-read)
			nextProbe = now + 1
			local op = OverlapParams.new()
			op.FilterType, op.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, excludeAll()
			local inside = workspace:GetPartBoundsInRadius(rig.cam.Position, 0.3, op)
			for _, p in inside do
				if p.Transparency < 0.9 and p.CanCollide then
					task.defer(BookView.requestClose or BookView.close)
					break
				end
			end
		end
	end)
	step()
	return true
end

-- at once, in the same call (a hit, a death, a new body, the hall, a Wall, M may set their own camera the next frame):
-- the hard cut. After a fold (L) it only tidies up
function BookView.close()
	if not reading then
		return
	end
	reading = false
	local cut = not jolted
	closing, turn = nil, nil
	if hookConn then
		hookConn:Disconnect()
		hookConn = nil
	end
	BookView.hideChrome(false)
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom and bloomWas then
		bloom.Intensity = bloomWas
	end
	if bloom and bloomThrWas then
		bloom.Threshold = bloomThrWas
	end
	bloomWas, bloomThrWas = nil, nil
	restoreJoints() -- (the arms' own C0s)
	teardown()
	setPicked(nil)
	hover = nil
	local camera = workspace.CurrentCamera
	if camera.CameraType == Enum.CameraType.Scriptable then
		if saved then
			camera.CFrame = saved
		end
		camera.CameraType = Enum.CameraType.Custom
	end
	if savedFov then
		camera.FieldOfView = savedFov
	end
	saved, savedFov, rig = nil, nil, nil
	if cut then -- (a 0.15 s jolt: the world loses its colour for a beat)
		Kit.sound("bk_cut", nil, 0.5, 0.8)
		if not reduced() then
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name, cc.Saturation, cc.Brightness = "ReadCut", -0.4, -0.08
			cc.Parent = camera
			Kit.tween(cc, 0.15, { Saturation = 0, Brightness = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			task.delay(0.2, function()
				cc:Destroy()
			end)
		end
	else
		Kit.sound("bk_stow", nil, 0.7, 1)
	end
	assert(camera.CameraType ~= Enum.CameraType.Scriptable, "[BookView] the camera is the player's again")
end

-- L: ribbons in, covers shut, the book back to the body, the camera home; then done() (Menu's close). Any
-- other close is close() at once; a fold in flight is dropped with it
function BookView.fold(done: () -> ())
	if not reading then
		return
	end
	if closing then
		return
	end
	if reduced() then
		jolted = true
		done()
		return
	end
	turn = nil
	table.clear(queue)
	closing = { t = os.clock(), done = done }
	Kit.sound("paper", nil, 0.35, 0.8)
end

function BookView.isOpen(): boolean
	return reading
end
-- (tests) the open spread, the pick, the laid keys, the hint
function BookView.spreadState(): any
	local keys = {}
	for i, l in laid do
		if l.to == 1 then
			table.insert(keys, i)
		end
	end
	table.sort(keys)
	return { n = n, picked = picked, laid = keys, hint = parts and parts.hint.Text or "", mirrored = rig and rig.mirrored, turning = turn ~= nil, closing = closing ~= nil }
end
BookView.turnTo = function(k: number)
	turnTo(k, true)
end

do -- self-check: the spreads (Contents first, then ember, sun, woven), the chapters, the tab and ribbon geometry
	assert(SPREADS == #ORDER + 1 and PageInk.rootOf(ORDER[1]) == "ember" and PageInk.rootOf(ORDER[#ORDER]) == "woven", "[BookView] spreads: ember first, woven last")
	assert(CHAPTER_AT[1] == 1 and #CHAPTER_AT == 4 and CHAPTER_AT[2] == 2, "[BookView] chapters")
	for i = 1, 9 do -- (the hanging curves' jitter stays inside the ribbon band ReaderRig asserts for 0.25 + 0.08)
		assert(math.abs(JIT[i]) <= 0.08 + 1e-9, "[BookView] a ribbon's jitter leaves the band")
	end
	-- the leaves never brighter than this: Star 8's emissive and lantern (critic r2 1)
	assert(LIGHT[5][1] <= 1.2 and LIGHT[4][1] <= 1.0, "[BookView] the lantern washes the leaves")
	for i = 1, 9 do -- (r7: the tabs hang plumb from the gutter's foot, their tops TAB_GAP under it at least)
		local T = ReaderRig.tabAt(CFrame.identity, Vector3.new(0, 0, 10), i, 1)
		assert(T.Position.Y + TAB.Y / 2 <= -H / 2 - ReaderRig.TAB_GAP + 1e-6, "[BookView] a tab rises into the ribbon band")
	end
	-- the pages' ink stays clear of the gutter: the 64 px margin of a 600 px page 2.5 studs wide, from its inner edge
	assert(0.10 + 64 / 600 * PAGE.X >= 0.367 - 1e-3, "[BookView] the ink reaches the gutter")
end

return BookView
