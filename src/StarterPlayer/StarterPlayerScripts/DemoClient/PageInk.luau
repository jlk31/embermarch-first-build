--!nonstrict
-- PageInk (progression/build/grimoire_hybrid_spec.md 5): the ink of the grimoire's pages, one layout for both the L
-- reading view (BookView: on SurfaceGuis at 240 px a stud) and the M codex (Codex: on a ScreenGui). Each builder fills
-- a 600 x 730 canvas (a key tab: 134 x 192) with ink only: no boxes, strokes, corners or fills. Iron ink for text, faded
-- ink for the second voice, gold leaf only as rules, wax for seals and refusals; a root's ink only in a drop cap.
-- ctx (the caller's view of the server's word): { view, tier, s8, slots, order, picked }
-- Container: StarterPlayer.StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local G = require(Demo:WaitForChild("Grimoire"))
local Shared = require(Demo:WaitForChild("Weave"))
local Keybinds = require(Demo:WaitForChild("Keybinds"))

local modules = script.Parent
local Kit = require(modules.Kit)
local Ui = Kit.Ui
local Cloth = require(modules.Cloth)
local Card = require(modules.Card)
local Weave = require(modules.Weave)
local WeaveFx = require(modules.WeaveFx)

local PageInk = {}
local player = Players.LocalPlayer

----- the palette (spec 1): the only colours on a page -----
local rgb = Color3.fromRGB
local P = {
	PARCH_LIGHT = rgb(174, 142, 95), PARCH_MID = rgb(160, 128, 80), PARCH_EDGE = rgb(112, 80, 48),
	INK_IRON = rgb(34, 24, 16), INK_FADED = rgb(74, 54, 34), GOLD_LEAF = rgb(208, 176, 112), WAX = rgb(104, 36, 30),
	SEAL_TINT = rgb(196, 72, 60), BONE_INK = rgb(214, 196, 160), LANTERN = rgb(255, 206, 140), LOCKED = rgb(120, 112, 100),
}
P.ROOT_INK = { ember = rgb(122, 40, 20), sun = rgb(92, 60, 12) } -- (sun: was 128,92,24, 1.65:1 on the leaf; spec 1 fix)
P.LOCK_TINT = P.LOCKED:Lerp(Color3.new(1, 1, 1), 0.6) -- (critic r2 5: a leaf past the cap at reduced value, never a dark block)
P.DYES = { rgb(150, 38, 34), rgb(46, 70, 128), rgb(70, 104, 52), rgb(176, 128, 46), rgb(104, 46, 110), rgb(48, 120, 112), rgb(170, 72, 52), rgb(40, 40, 92), rgb(206, 156, 40) }
PageInk.P = P
local TITLE = Font.fromEnum(Enum.Font.Fondamento)
local SERIF = Font.fromEnum(Enum.Font.Merriweather)
local ITALIC = Font.new(SERIF.Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic)
PageInk.TITLE, PageInk.SERIF, PageInk.ITALIC = TITLE, SERIF, ITALIC
PageInk.W, PageInk.H = 600, 730
PageInk.WASH = "rbxassetid://109937142716352"
PageInk.RUNE = "rbxassetid://" .. WeaveFx.ART.rune_circle -- (2x2 cells of 512)
PageInk.ATLAS = "rbxassetid://134334127089540" -- (the book's colour atlas, 1024)
PageInk.LEAF = "rbxassetid://76583995047883" -- (the leaf's colour map, 512)
local RULE_SLICE = Rect.new(160, 0, 352, 24)
PageInk.LEAF_RECT = { Vector2.new(286, 2), Vector2.new(196, 252) } -- (the plain leaf, glyph-scattered: the board's LEAF_PLAIN)
-- the last flipbook cell with ink, per sheet and tier (alpha >= 32 on 2%+ of the cell, measured on the 4x4 PNGs in
-- emb_assets/models/progression/Grimoire/vfx/blender); past it the cells are empty, and the miniature read as a void
PageInk.LAST_CELL = {
	EmberMote = { 14, 14, 14, 14 }, SunMote = { 11, 12, 13, 13 }, CinderSlug = { 14, 14, 14, 14 }, KilnNeedle = { 8, 10, 11, 13 },
	Glintstep = { 6, 8, 12, 13 }, HaloShackle = { 8, 10, 11, 13 }, Dawnlance = { 11, 12, 12, 12 },
}
local ROMAN = { "i", "ii", "iii", "iv", "v", "vi", "vii", "viii", "ix", "x" }
PageInk.ROMAN = ROMAN
-- (owner may replace) one line under each miniature
PageInk.EPIGRAPH = {
	ember_mote = "A spark that knows its way home.", sun_mote = "Small light, honest aim.", cinder_slug = "It remembers the forge.",
	kiln_needle = "Drawn white from the spine.", glintstep = "Step where the light already is.", halo_shackle = "A ring that will not let go.",
	dawnlance = "Ember and sun, one line.",
}

----- small makers -----
local function text(parent: Instance, props): TextLabel
	props.BackgroundTransparency = 1
	if props.TextWrapped == nil then
		props.TextWrapped = true
	end
	props.Parent = parent
	return Ui.make("TextLabel", props)
end
local function image(parent: Instance, props): ImageLabel
	props.BackgroundTransparency = 1
	props.Parent = parent
	return Ui.make("ImageLabel", props)
end
-- (critic r6 6) the largest size from hi down to lo at which s wraps into w x h
local function fit(s: string, hi: number, lo: number, font: Enum.Font, w: number, h: number): number
	local size = hi
	while size > lo and TextService:GetTextSize(s, size, font, Vector2.new(w, 1e4)).Y > h do
		size -= 2
	end
	return size
end
PageInk.fit = fit
local function rule(parent: Instance, color: Color3, transparency: number, props): ImageLabel
	props.Image, props.ScaleType, props.SliceCenter = Cloth.ART.rule, Enum.ScaleType.Slice, RULE_SLICE
	props.ImageColor3, props.ImageTransparency = color, transparency
	return image(parent, props)
end
PageInk.rule = rule
-- (critic r3 1) clean vellum under a block of ink: the soft wash 9-sliced, so its core is flat and only the rim fades.
-- (r5) softer: @0.2 with a wider fading rim (SliceScale 1.3), so it reads as vellum, not a light bar
PageInk.WASH_T = 0.2
local function wash(parent: Instance, x: number, y: number, w: number, h: number, name: string?): ImageLabel
	return image(parent, { Name = name or "Under", Image = PageInk.WASH, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(30, 30, 34, 34), SliceScale = 1.3,
		ImageColor3 = P.PARCH_LIGHT, ImageTransparency = PageInk.WASH_T, Position = UDim2.fromOffset(x - 24, y - 20), Size = UDim2.fromOffset(w + 48, h + 40), ZIndex = 0 })
end
PageInk.wash = wash
local function inkW(s: string, size: number, font: Enum.Font): number
	return TextService:GetTextSize(s, size, font, Vector2.new(2000, 400)).X
end
-- (critic r3 4) the seal art is a brass ring round a near-black core: the wax is its own disc inside the ring
local function wax(s: ImageLabel, col: Color3)
	local d = Ui.make("Frame", { Name = "Wax", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.66, 0.66), BackgroundColor3 = col,
		BorderSizePixel = 0, ZIndex = 1, Parent = s })
	Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = d })
	Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0.72, 0.72, 0.72)), Parent = d })
end
local function canvas(w: number?, h: number?): Frame
	return Ui.make("Frame", { Name = "Ink", Size = UDim2.fromOffset(w or 600, h or 730), BackgroundTransparency = 1 })
end
local function cap(s: string): string
	return string.upper(string.sub(s, 1, 1)) .. string.sub(s, 2)
end
local function hex(c: Color3): string
	return "#" .. c:ToHex()
end

----- what a spell is to you now -----
function PageInk.rootOf(id: string): string
	local row = Shared.BY[id]
	return if row and #row.roots > 1 then "woven" elseif row then row.roots[1] else "ember"
end
function PageInk.capInk(id: string): Color3
	local r = PageInk.rootOf(id)
	return P.ROOT_INK[r] or P.ROOT_INK.ember -- (woven: the cap in ember ink)
end
function PageInk.known(ctx, id: string): boolean
	return ctx.view ~= nil and table.find(ctx.view.known or {}, id) ~= nil
end
function PageInk.keysOf(ctx, id: string): { number }
	local out = {}
	for i, s in ctx.slots do
		if s == id then
			table.insert(out, i)
		end
	end
	return out
end
-- the least realm whose slot cap opens key i (nil: past Star 8)
function PageInk.capRealm(i: number): number?
	for r = 0, 8 do
		if Shared.slotCap(r) >= i then
			return r
		end
	end
	return nil
end
function PageInk.capped(i: number): boolean
	return not player:GetAttribute("InTrial") and i > Shared.slotCap(Shared.realm(player))
end
local function seal(parent: Instance, i: number, size: number, at: UDim2, letter: number): ImageLabel
	local s = image(parent, { Name = "Seal" .. i, Image = Cloth.ART.seal, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size) })
	Ui.make("UIScale", { Parent = s })
	-- (r5) the wax keeps its ribbon's hue (lerping green or yellow toward red made olive and brown): only saturation and
	-- value are pulled into a wax range; a light (gold) wax takes iron letters
	local hh, ss, vv = P.DYES[i]:ToHSV()
	local col = Color3.fromHSV(hh, math.clamp(ss * 1.1, 0.55, 0.85), math.clamp(vv, 0.5, 0.78))
	wax(s, col)
	local light = vv > 0.7
	-- (Merriweather bold: Fondamento's 1 read as an L at 1080p, and L is the read key)
	text(s, { Size = UDim2.fromScale(1, 1), FontFace = Font.new(SERIF.Family, Enum.FontWeight.Bold), TextSize = letter, TextColor3 = if light then P.INK_IRON else P.BONE_INK, TextStrokeColor3 = if light then P.BONE_INK else P.INK_IRON, TextStrokeTransparency = 0.4, ZIndex = 2, Text = Keybinds.label("Slot" .. i) })
	return s
end
PageInk.seal = seal
-- "C" / "C and 3": a spell's keys, the letters in wax
local function keyWords(keys: { number }): string
	local w = {}
	for _, i in keys do
		table.insert(w, `<font color="{hex(P.WAX)}">{Keybinds.label("Slot" .. i)}</font>`)
	end
	return table.concat(w, " and ")
end

----- a spell's verso: the live miniature (spec 5.1) -----
function PageInk.spellVerso(id: string, ctx, n: number)
	local f = canvas()
	local row = Shared.BY[id]
	local on = PageInk.known(ctx, id)
	local t, s8 = ctx.tier, ctx.s8
	local root = PageInk.rootOf(id)
	text(f, { Name = "Head", Position = UDim2.fromOffset(56, 36), Size = UDim2.fromOffset(488, 48), FontFace = TITLE, TextSize = 40, TextColor3 = P.INK_FADED,
		Text = `{string.upper(if root == "woven" then "Woven" else Shared.ROOT_NAME[root] or root)} \u{2009}\u{00B7}\u{2009} {ROMAN[n] or n}` })
	local headW = inkW(string.upper(Shared.ROOT_NAME[root] or root) .. " . iii", 40, Enum.Font.Fondamento)
	wash(f, 300 - headW / 2, 36, headW, 48)
	local mini = Ui.make("Frame", { Name = "Mini", Position = UDim2.fromOffset(100, 104), Size = UDim2.fromOffset(400, 400), BackgroundTransparency = 1, ClipsDescendants = true, Parent = f })
	-- (critic r2 2) a warm ground under the flipbook: the leaf at PARCH_EDGE's value (the cover crop at 90,70,50 was near black)
	image(mini, { Name = "Ground", Image = PageInk.LEAF, ImageRectOffset = PageInk.LEAF_RECT[1], ImageRectSize = PageInk.LEAF_RECT[2], ImageColor3 = rgb(190, 172, 158),
		ScaleType = Enum.ScaleType.Stretch, Size = UDim2.fromScale(1, 1), ImageTransparency = if on then 0 else 0.3 })
	image(mini, { Name = "Vignette", Image = PageInk.WASH, ImageColor3 = P.PARCH_EDGE, ImageTransparency = 0.5, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.9) })
	local h = {}
	if t >= 2 or s8 then -- (a rune ring behind the spell: faded ink at T2, gold and turning from T3)
		h.ring = image(mini, { Name = "Ring", Image = PageInk.RUNE, ImageRectSize = Vector2.new(512, 512), ImageRectOffset = if s8 then Vector2.new(512, 512) else Vector2.zero,
			ImageColor3 = if t >= 3 or s8 then P.GOLD_LEAF else P.INK_FADED, ImageTransparency = 0.55, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 360) })
	end
	local sheet = G.VFX[G.VFX_NAME[id]]
	if on and sheet then
		h.flip = image(mini, { Name = "Flip", Image = "rbxassetid://" .. sheet[math.clamp(t, 1, 4)], Size = UDim2.fromScale(4, 4), Position = UDim2.fromScale(-2, -1), ImageTransparency = 0.15 })
		local last = PageInk.LAST_CELL[G.VFX_NAME[id]]
		h.last = if last then last[math.clamp(t, 1, 4)] else 13
	end
	local frameInk = if t >= 3 or s8 then P.GOLD_LEAF else P.INK_FADED
	for _, r in { { 0.5, 0, 1, 0 }, { 0.5, 1, 1, 0 }, { 0, 0.5, 1, 90 }, { 1, 0.5, 1, 90 } } do
		rule(mini, frameInk, if on then 0 else 0.4, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(r[1], r[2]), Size = UDim2.fromOffset(400, 6), Rotation = r[4] })
	end
	local epi = if on then `\u{201C}{PageInk.EPIGRAPH[id] or ""}\u{201D}` else `Opens at Star {row.opens}`
	wash(f, 56, 530, 488, 124)
	text(f, { Name = "Epigraph", Position = UDim2.fromOffset(56, 522), Size = UDim2.fromOffset(488, 136), FontFace = ITALIC, TextSize = fit(epi, 40, 30, Enum.Font.Merriweather, 488, 130), TextColor3 = P.INK_FADED,
		Text = epi, TextTransparency = if on then 0 else 0.3 })
	text(f, { Name = "Folio", Position = UDim2.fromOffset(56, 676), Size = UDim2.fromOffset(120, 34), FontFace = SERIF, TextSize = 28, TextColor3 = P.INK_FADED, Text = ROMAN[n] or tostring(n), TextXAlignment = Enum.TextXAlignment.Left })
	return f, h
end

----- a spell's recto: title, form, effect, tie line, seal, the margin note (spec 5.2) -----
function PageInk.spellRecto(id: string, ctx, n: number)
	local f = canvas()
	local row = Shared.BY[id]
	local on = PageInk.known(ctx, id)
	local t, s8 = ctx.tier, ctx.s8
	local fade = if on then 0 else 0.45
	local sg = ctx.sigil == true -- (the codex: no miniature there, so the recto carries the root's sigil in a gold ring)
	local root = PageInk.rootOf(id)
	-- the drop cap is one label with its word: it can never come loose of it
	local first, rest = string.sub(row.name, 1, 1), string.sub(row.name, 2)
	-- (critic r6 6) in the held book the title is as large as the line allows (to 110), its cap 1.45 of it
	local ts = if sg then 64 else math.min(110, math.floor(64 * 488 / math.max(1, inkW(row.name, 64, Enum.Font.Fondamento) * 1.12)))
	local ty = if sg then 40 else 28
	wash(f, 56, ty + 30, math.min(488, inkW(row.name, ts * 1.12, Enum.Font.Fondamento)), if sg then 90 else 120)
	text(f, { Name = "Title", RichText = true, Position = UDim2.fromOffset(56, ty), Size = UDim2.fromOffset(488, if sg then 120 else 150), FontFace = TITLE, TextSize = ts, TextColor3 = P.INK_IRON,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom, TextWrapped = false, TextTransparency = fade,
		Text = `<font size="{math.floor(ts * (if sg then 1.5 else 1.45))}" color="{hex(PageInk.capInk(id))}">{first}</font>{rest}` })
	if t >= 3 or s8 then
		rule(f, P.GOLD_LEAF, 0.2, { Position = UDim2.fromOffset(56, ty + 122 + (if sg then 0 else 30)), Size = UDim2.fromOffset(288, 3) })
	end
	local FY, FS, RY = if sg then 172 else 186, if sg then 30 else 42, if sg then 218 else 240 -- (the form line, its size, the gold rule under it)
	local def = Card.fromSpell(id, Weave.stateOf(id)) or { attribute = "?", type = "?", effect = "" }
	-- (critic r3 5) the form line only when it is known: never a "?" on the page
	local form = if on and def.attribute ~= "?" and def.type ~= "?" then `{def.attribute} \u{00B7} {def.type}` else ""
	if form ~= "" then
		wash(f, 56, FY, math.min(488, inkW(form, FS, Enum.Font.Merriweather)), FS + 6)
	end
	local eff = if on then def.effect or "" else ""
	local EY, EH = if sg then 396 else 254, if sg then 132 else 290
	local ES = if sg then 28 else fit(eff, 64, 40, Enum.Font.Merriweather, 488, math.floor(EH / 1.15))
	if eff ~= "" then
		local fx = TextService:GetTextSize(eff, ES, Enum.Font.Merriweather, Vector2.new(488, 1000))
		wash(f, 56, EY, fx.X, math.min(fx.Y * 1.15, EH))
	end
	-- (Card hides the root and form until Studied or Grasped: the page is no answer sheet)
	text(f, { Name = "Form", Position = UDim2.fromOffset(56, FY), Size = UDim2.fromOffset(488, FS + 6), FontFace = ITALIC, TextSize = FS, TextColor3 = P.INK_FADED,
		TextXAlignment = Enum.TextXAlignment.Left, Text = form, TextTransparency = fade })
	rule(f, P.GOLD_LEAF, 0.4, { Position = UDim2.fromOffset(56, RY), Size = UDim2.fromOffset(336, 8) })
	if sg then
		local cell = if root == "sun" then 2 elseif root == "woven" then 3 else 1
		image(f, { Name = "SigilRing", Image = PageInk.RUNE, ImageRectSize = Vector2.new(512, 512), ImageRectOffset = Vector2.new(512, 512), ImageColor3 = P.GOLD_LEAF,
			ImageTransparency = if on then 0.3 else 0.7, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(300, 308), Size = UDim2.fromOffset(156, 156) })
		image(f, { Name = "Sigil", Image = PageInk.RUNE, ImageRectSize = Vector2.new(512, 512), ImageRectOffset = Vector2.new((cell - 1) % 2 * 512, (cell - 1) // 2 * 512),
			ImageColor3 = PageInk.capInk(id), ImageTransparency = if on then 0.05 else 0.6, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(300, 308), Size = UDim2.fromOffset(112, 112) })
	end
	text(f, { Name = "Effect", Position = UDim2.fromOffset(56, EY), Size = UDim2.fromOffset(488, EH), FontFace = SERIF, TextSize = ES, LineHeight = 1.15, TextColor3 = P.INK_IRON,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = if on then def.effect or "" else "", TextTransparency = fade })
	local keys = PageInk.keysOf(ctx, id)
	local tieText = if not on then `Opens at Star {row.opens}` elseif #keys > 0 then `Tied to ribbon {keyWords(keys)}` else "Not tied \u{00B7} press a slot key"
	-- (r5) the tie's wash fits its words (a fixed 420 px read as a light bar)
	local TS = if sg then 30 else math.min(38, math.floor(38 * 480 / math.max(1, inkW((string.gsub(tieText, "<[^>]+>", "")), 38, Enum.Font.Merriweather) + 8)))
	local TY = if sg then 538 else 552
	wash(f, 56, TY, math.min(488, inkW((string.gsub(tieText, "<[^>]+>", "")), TS, Enum.Font.Merriweather) + 8), TS + 6)
	text(f, { Name = "Tie", RichText = true, Position = UDim2.fromOffset(56, TY), Size = UDim2.fromOffset(488, TS + 6), FontFace = ITALIC, TextSize = TS, TextColor3 = P.INK_FADED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tieText })
	local h = { seals = {} }
	for k, i in keys do
		h.seals[i] = seal(f, i, 96, UDim2.fromOffset(470 - (#keys - k) * 60, 630), 44)
	end
	h.burst = image(f, { Name = "Burst", Image = PageInk.RUNE, ImageRectSize = Vector2.new(512, 512), ImageColor3 = P.GOLD_LEAF, ImageTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(470, 630), Size = UDim2.fromOffset(96, 96), ZIndex = 0 })
	h.noteWash = wash(f, 64, 604, 336, 64, "NoteWash")
	h.noteWash.ImageTransparency = 1
	h.note = text(f, { Name = "Note", Position = UDim2.fromOffset(64, 604), Size = UDim2.fromOffset(336, 64), FontFace = ITALIC, TextSize = if sg then 24 else 28, TextColor3 = P.INK_FADED,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 1, TextTruncate = Enum.TextTruncate.AtEnd, TextTransparency = 1, Text = "" })
	text(f, { Name = "Folio", Position = UDim2.fromOffset(424, 676), Size = UDim2.fromOffset(120, 34), FontFace = SERIF, TextSize = if sg then 22 else 28, TextColor3 = P.INK_FADED, Text = ROMAN[n] or tostring(n), TextXAlignment = Enum.TextXAlignment.Right })
	return f, h
end

----- Contents (spec 5.3): the keys where page numbers go -----
-- onLine(id): a line was clicked
function PageInk.contents(ctx, onLine: (string) -> ())
	local f = canvas()
	wash(f, 300 - inkW("Contents", 60, Enum.Font.Fondamento) / 2, 46, inkW("Contents", 60, Enum.Font.Fondamento), 60)
	text(f, { Name = "Title", Position = UDim2.fromOffset(56, 40), Size = UDim2.fromOffset(488, 70), FontFace = TITLE, TextSize = 60, TextColor3 = P.INK_IRON, Text = "Contents" })
	local y = 130
	local chapters = { { "ember", "Of Ember" }, { "sun", "Of Sun" }, { "woven", "Woven" } }
	for _, ch in chapters do
		local ids = {}
		for k, id in ctx.order do
			if PageInk.rootOf(id) == ch[1] then
				table.insert(ids, { id = id, n = k + 1 })
			end
		end
		if #ids == 0 then
			continue
		end
		y += 14
		wash(f, 56, y + 4, 488, 52 + 44 * #ids)
		local ink = P.ROOT_INK[ch[1]] or P.ROOT_INK.ember
		text(f, { Name = "Chapter", RichText = true, Position = UDim2.fromOffset(56, y), Size = UDim2.fromOffset(488, 56), FontFace = TITLE, TextSize = 40, TextColor3 = P.INK_IRON,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom, TextWrapped = false,
			Text = `<font size="56" color="{hex(ink)}">{string.sub(ch[2], 1, 1)}</font>{string.sub(ch[2], 2)}` })
		y += 56
		for _, e in ids do
			local row = Shared.BY[e.id]
			local on = PageInk.known(ctx, e.id)
			local line = Ui.make("TextButton", { Name = "Line_" .. e.id, Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Position = UDim2.fromOffset(56, y), Size = UDim2.fromOffset(500, 44), Parent = f })
			text(line, { Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(34, 44), FontFace = ITALIC, TextSize = 22, TextColor3 = P.INK_FADED, Text = ROMAN[e.n] or "", TextXAlignment = Enum.TextXAlignment.Left })
			local name = text(line, { Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(300, 44), FontFace = SERIF, TextSize = 32, TextColor3 = if on then P.INK_IRON else P.INK_FADED,
				TextTransparency = if on then 0 else 0.35, Text = row.name, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, AutomaticSize = Enum.AutomaticSize.X })
			local keys = if on then PageInk.keysOf(ctx, e.id) else {}
			local leadEnd = if not on then 300 elseif #keys >= 2 then 394 else 414
			local x0 = 40 + TextService:GetTextSize(row.name, 32, Enum.Font.Merriweather, Vector2.new(1000, 100)).X + 10 -- (the leader starts after the name)
			local lead = Ui.make("Frame", { Name = "Leader", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromOffset(x0, 0), Size = UDim2.fromOffset(math.max(0, leadEnd - x0), 44), Parent = line })
			text(lead, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(1200, 44), FontFace = SERIF, TextSize = 24, TextColor3 = P.INK_FADED,
				Text = string.rep(" .", 120), TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false })
			if not on then
				text(line, { Position = UDim2.fromOffset(300, 0), Size = UDim2.fromOffset(200, 44), FontFace = ITALIC, TextSize = 22, TextColor3 = P.INK_FADED, Text = `opens at Star {row.opens}`, TextXAlignment = Enum.TextXAlignment.Right })
			elseif #keys == 0 then
				text(line, { Position = UDim2.fromOffset(424, 0), Size = UDim2.fromOffset(40, 44), FontFace = SERIF, TextSize = 28, TextColor3 = P.INK_FADED, Text = "\u{2013}" })
			else
				for k, i in keys do
					if k <= 2 then
						seal(line, i, 44, UDim2.fromOffset(if #keys == 1 then 444 else 424 + (k - 1) * 50, 22), 22)
					end
				end
			end
			line.MouseEnter:Connect(function()
				name.TextColor3 = P.WAX
			end)
			line.MouseLeave:Connect(function()
				name.TextColor3 = if on then P.INK_IRON else P.INK_FADED
			end)
			line.Activated:Connect(function()
				onLine(e.id)
			end)
			y += 44
		end
	end
	text(f, { Name = "Folio", Position = UDim2.fromOffset(56, 680), Size = UDim2.fromOffset(120, 28), FontFace = SERIF, TextSize = 22, TextColor3 = P.INK_FADED, Text = "i", TextXAlignment = Enum.TextXAlignment.Left })
	return f, {}
end

----- Study (spec 5.4): a sentence with blanks; click a word to change it, then press the seal -----
local CHOICES = { root = { "ember", "sun" }, form = Shared.FORMS, truth = Shared.TRUTHS } -- (no Thorn: magicians hold no thorn bank)
local function listOf(st, kind: string): { string }
	return if kind == "root" then st.roots elseif kind == "truth" then st.truths else nil
end
-- the blank's word after a click (dir 1: the next word; 0: cleared), skipping a word the other blank holds
function PageInk.cycle(st, kind: string, k: number, dir: number)
	local opts = CHOICES[kind]
	if kind == "form" then
		if dir == 0 then
			st.form = nil
		else
			local at = st.form and table.find(opts, st.form) or 0
			st.form = opts[at + 1] -- (past the last: empty)
		end
		return
	end
	local list = listOf(st, kind)
	local cur = list[k]
	local other = list[if k == 1 then 2 else 1]
	local nxt = nil
	if dir ~= 0 then
		local at = cur and table.find(opts, cur) or 0
		for j = at + 1, #opts do
			if opts[j] ~= other then
				nxt = opts[j]
				break
			end
		end
	end
	local keep = {}
	for j = 1, 2 do
		local v = if j == k then nxt else list[j]
		if v then
			table.insert(keep, v)
		end
	end
	table.clear(list)
	for _, v in keep do
		table.insert(list, v)
	end
end
-- on.word(kind, k, dir), on.seal()
function PageInk.study(ctx, on)
	local f = canvas()
	local st = Weave.study or { roots = {}, truths = {} }
	wash(f, 56, 46, 488, 132)
	text(f, { Name = "Title", Position = UDim2.fromOffset(56, 40), Size = UDim2.fromOffset(488, 70), FontFace = TITLE, TextSize = 60, TextColor3 = P.INK_IRON, Text = "Study" })
	text(f, { Position = UDim2.fromOffset(56, 110), Size = UDim2.fromOffset(488, 28), FontFace = ITALIC, TextSize = 22, TextColor3 = P.INK_FADED, Text = "click a word to change it, then press the seal" })
	local row = ctx.picked and Shared.BY[ctx.picked]
	text(f, { Name = "Subject", Position = UDim2.fromOffset(56, 146), Size = UDim2.fromOffset(488, 32), FontFace = ITALIC, TextSize = 26, TextColor3 = P.INK_FADED,
		Text = if row then `Studying: {row.name}` else "Turn to a spell first" })
	-- (critic r5 2, as tactile_codex) each blank shows its word in iron ink on a wax underline, the word before it faded
	-- above and the word after it faded below: a line is 76 tall, the words on its middle
	-- (critic r6 5) a line is 104: the word's box (about 41) on its middle, the faded words (18) at its edges, 13+ px clear
	local SY, LINE, GAP, ALT = 172, 104, 12, 18
	local sentence = Ui.make("Frame", { Name = "Sentence", BackgroundTransparency = 1, Position = UDim2.fromOffset(56, SY), Size = UDim2.fromOffset(488, LINE * 4), Parent = f })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 0), SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Top, Parent = sentence })
	local order = 0
	local lineX, lines = 0, 1 -- (the wrap, counted as the layout will do it, to place what follows)
	local function lay(w: number)
		if lineX > 0 and lineX + w + GAP > 487 then -- (each unit carries its GAP as right padding; the layout wraps on that)
			lines += 1
			lineX = 0
		end
		lineX += w + GAP
	end
	local function inkOf(s: string): number
		return TextService:GetTextSize(s, 34, Enum.Font.Merriweather, Vector2.new(1e4, 1e4)).X
	end
	local function word(s: string)
		order += 1
		lay(inkOf(s))
		local l = text(sentence, { Text = s, FontFace = SERIF, TextSize = 34, TextColor3 = P.INK_IRON, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, LINE), TextWrapped = false, LayoutOrder = order })
		-- (the word space as padding: a layout Padding would also open GAP between the lines)
		Ui.make("UIPadding", { PaddingRight = UDim.new(0, GAP), Parent = l })
	end
	local function nameOf(kind: string, v: string): string
		return if kind == "root" then Shared.ROOT_NAME[v] or cap(v) else cap(v)
	end
	-- the words either side of v in its list (round), skipping the word the other blank of that kind holds
	local function around(kind: string, k: number, v: string?): (string?, string?)
		local opts = CHOICES[kind]
		local list = listOf(st, kind)
		local other = list and list[if k == 1 then 2 else 1]
		local free = {}
		for _, o in opts do
			if o ~= other then
				table.insert(free, o)
			end
		end
		local at = v and table.find(free, v)
		if not at then
			return free[#free], if #free > 1 then free[1] else nil
		end
		local prev, nxt = free[(at - 2) % #free + 1], free[at % #free + 1]
		return if prev ~= v then prev else nil, if nxt ~= v and nxt ~= prev then nxt else nil
	end
	-- (critic r2 8) a blank and the comma or stop after it are one unit: the wrap can never start a line with punctuation
	local function blank(kind: string, k: number, v: string?, punct: string?)
		order += 1
		local label = if v then nameOf(kind, v) else "\u{00B7} \u{00B7} \u{00B7}"
		local unit = Ui.make("Frame", { Name = `Unit_{kind}{k}`, BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, LINE), LayoutOrder = order, Parent = sentence })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Parent = unit })
		Ui.make("UIPadding", { PaddingRight = UDim.new(0, GAP), Parent = unit })
		local b = Ui.make("TextButton", { Name = `Blank_{kind}{k}`, Text = label, FontFace = SERIF, TextSize = 34, TextColor3 = if v then P.INK_IRON else P.INK_FADED, BackgroundTransparency = 1,
			AutoButtonColor = false, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, LINE), LayoutOrder = 1, Parent = unit })
		Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, if punct then 0 else 4), Parent = b }) -- (no space before the comma)
		lay(inkOf(label) + 4 + (if punct then inkOf(punct) else 4))
		if punct then
			text(unit, { Name = "Punct", Text = punct, FontFace = SERIF, TextSize = 34, TextColor3 = P.INK_IRON, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, LINE), TextWrapped = false, LayoutOrder = 2 })
		end
		if v then -- (critic r3 8) a filled blank is underlined in wax: the words you can click
			Ui.make("Frame", { Name = "Under", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 17), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = P.WAX, BorderSizePixel = 0, Parent = b })
		end
		local prev, nxt = around(kind, k, v)
		for side, w in { { 0, prev }, { 1, nxt } } do -- (the faded words either side: the cycle you are on)
			if w[2] then
				text(b, { Name = if w[1] == 0 then "Above" else "Below", AnchorPoint = Vector2.new(0.5, w[1]), Position = UDim2.fromScale(0.5, w[1]), Size = UDim2.new(1, 40, 0, ALT),
					FontFace = ITALIC, TextSize = ALT, TextColor3 = P.INK_FADED, TextTransparency = 0.25, Text = nameOf(kind, w[2]), TextWrapped = false })
			end
		end
		b.MouseButton1Click:Connect(function()
			on.word(kind, k, 1)
		end)
		b.MouseButton2Click:Connect(function()
			on.word(kind, k, 0)
		end)
	end
	word("Take")
	blank("root", 1, st.roots[1], if st.roots[1] then nil else ",")
	if st.roots[1] then
		word("and")
		blank("root", 2, st.roots[2], ",")
	end
	word("shape it as a")
	blank("form", 1, st.form, ",")
	word("and ask it for")
	blank("truth", 1, st.truths[1], if st.truths[1] then nil else ".")
	if st.truths[1] then
		word("and")
		blank("truth", 2, st.truths[2], ".")
	end
	local PY = SY + lines * LINE + 4 -- (the seal under the last line: 484 for three lines, 588 for four)
	wash(f, 56, SY, 488, lines * LINE)
	local press = Ui.make("TextButton", { Name = "Seal", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Position = UDim2.fromOffset(56, PY), Size = UDim2.fromOffset(300, 68), Parent = f })
	wax(image(press, { Image = Cloth.ART.seal, Position = UDim2.fromOffset(0, 2), Size = UDim2.fromOffset(64, 64) }), P.SEAL_TINT)
	text(press, { Position = UDim2.fromOffset(80, 0), Size = UDim2.fromOffset(220, 68), FontFace = TITLE, TextSize = 38, TextColor3 = P.INK_IRON, Text = "Study it", TextXAlignment = Enum.TextXAlignment.Left })
	press.Activated:Connect(on.seal)
	local FY = PY + 72 -- (the findings: a heading and its rule when there is room, the rows alone with four lines)
	if lines <= 3 then
		text(f, { Position = UDim2.fromOffset(56, FY), Size = UDim2.fromOffset(300, 36), FontFace = TITLE, TextSize = 32, TextColor3 = P.INK_FADED, Text = "Findings", TextXAlignment = Enum.TextXAlignment.Left })
		rule(f, P.GOLD_LEAF, 0.4, { Position = UDim2.fromOffset(56, FY + 36), Size = UDim2.fromOffset(240, 4) })
		FY += 44
	end
	wash(f, 56, FY, 488, 66)
	local shown = 0
	for i, key in Shared.CODEX do
		local r = Weave.codexRows and Weave.codexRows[i]
		if string.find(key, "thorn") or not r then -- (Thorn rows are not drawn on the magic path: the data is unchanged)
			continue
		end
		local col, line = shown // 2, shown % 2
		shown += 1
		text(f, { Position = UDim2.fromOffset(56 + col * 244, FY + line * 32), Size = UDim2.fromOffset(236, 30), FontFace = SERIF, TextSize = 24, RichText = true,
			TextColor3 = if r.found then P.INK_IRON else P.INK_FADED, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false,
			Text = if r.found then `<font color="{hex(P.WAX)}">\u{2022}</font> {r.text}` else string.gsub(r.text, "%s+%?$", "") .. " ?" })
	end
	-- (the server's word on a Study: beside the seal, as the spell recto's margin note)
	local note = text(f, { Name = "Note", Position = UDim2.fromOffset(364, PY - 2), Size = UDim2.fromOffset(180, 72), FontFace = ITALIC, TextSize = 24, TextColor3 = P.INK_FADED,
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, TextTransparency = 1, Text = "" })
	return f, { note = note }
end

----- a key tab's ink (spec 5.5): 134 x 192 -----
function PageInk.tab(i: number, ctx)
	local f = canvas(134, 192)
	local id = ctx.slots[i]
	local row = id and id ~= "" and Shared.BY[id]
	local capped = not row and PageInk.capped(i)
	local letter = Keybinds.label("Slot" .. i)
	text(f, { Name = "Key", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(134, 80), FontFace = TITLE, TextSize = 72,
		-- (r3: Star 8's gold key letter read about 1.5:1 on the leaf; iron ink at every tier)
		TextColor3 = if row then P.INK_IRON else P.INK_FADED, TextTransparency = if row then 0 elseif capped then 0.6 else 0.4, Text = letter })
	local r = PageInk.capRealm(i)
	wash(f, 8, 102, 118, 80)
	text(f, { Name = "Name", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.745), Size = UDim2.fromOffset(134, 90), FontFace = if row then TITLE else ITALIC,
		TextSize = if row then 36 else 34, LineHeight = 0.9, TextColor3 = if row then P.INK_IRON else P.INK_FADED,
		Text = if row then row.name elseif capped then (if r then `Star {r}` else "sealed") else "empty" })
	return f, {}
end

do -- self-check: the drop cap is in the title's own label; the sun ink reads; Study cycles skip the other blank
	assert(Weave.contrast(P.ROOT_INK.sun, P.PARCH_MID) >= 2.6, "[PageInk] sun root ink under 2.6 on the leaf")
	local st = { roots = { "ember" }, truths = {}, form = nil }
	PageInk.cycle(st, "root", 2, 1)
	assert(st.roots[2] == "sun", "[PageInk] root2 skips root1's word")
	PageInk.cycle(st, "root", 1, 0)
	assert(#st.roots == 1 and st.roots[1] == "sun", "[PageInk] clearing root1 moves root2 up")
	PageInk.cycle(st, "form", 1, 1)
	PageInk.cycle(st, "form", 1, 1)
	assert(st.form == Shared.FORMS[2], "[PageInk] form cycles")
	for _ = 1, 4 do
		PageInk.cycle(st, "truth", 1, 1)
	end
	assert(#st.truths == 0, "[PageInk] past the last truth: empty")
	assert(PageInk.capRealm(1) ~= nil and (PageInk.capRealm(9) == nil or PageInk.capRealm(9) <= 8), "[PageInk] capRealm")
	assert(not table.find(CHOICES.root, "thorn"), "[PageInk] no Thorn in Study")
end

return PageInk
