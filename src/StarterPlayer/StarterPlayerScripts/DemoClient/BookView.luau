--!nonstrict
-- BookView (progression/build/grimoire_3d_redesign.md, over grimoire_3d_view_design.md 2, 3): reading the grimoire (L)
-- in 3D. The camera eases in to the book; the 7 live spells peel off the book as its own floating leaves (the same mesh
-- and look as Leaf_1..8) and float on an arch over it, Ember left, the mixed spell on top, Sun right, each spell inked on
-- its page. Nine bookmarks, one per slot key (leaf strips with a wax-red ribbon), hang under it; the held page at the right
-- carries the picked spell (side A) or Study and the Codex (side B), and the server's word as a margin note. Click a page
-- to pick it, then a bookmark (or press its slot key, Demo.Keybinds) to mark it; right-click a bookmark to clear it. Every slot goes through
-- Weave.setSlot (the server's SetWeave, as checked as ever), Study through Weave.studyNow. Nothing here is seen by anyone
-- else: the parts live under this client's camera and the body's see-through is LocalTransparencyModifier. Menu opens
-- and closes it.
-- v3 (owner + critic 12-07): the book is the hero, held open before the chest (Grimoire.READ) and framed over the right
-- shoulder; each spell page starts as a page of the book's own page block (its place, facing and size) and peels off on
-- a curve, 0.04 s after the one before, to a hand-placed slot (no even rainbow); L folds them back the same way. The
-- bookmarks are silk ribbons out of the top of the spine, each ending in a small leaf tab with its key. Every page has
-- the same small lantern in front of it, so a known spell reads as parchment at any tier.
-- (12-07 keybinds) every page and bookmark leaves the book straight out of its face and crosses in front of it, and
-- each ribbon bends out of the spine clear of it (DemoClient.BookPath): 0 box overlaps with the book's parts over a whole
-- open and fold, measured in Edit at 16:9, 16:10, 21:9 and a square window.
-- Clearance (owner 12-07): nothing ever cuts into the book. Every frame each page, bookmark and the held page is held
-- outside the book's sphere (the centre and farthest corner of every book part's box, leaves included) by its own
-- half-diagonal + MARGIN; the self-check at the end projects all 12 at 16:9, 16:10 and 21:9: none overlap.
-- One palette (redesign 2): parchment, iron ink, gold leaf and wax from the leaf PNG and the book atlas. No boxes,
-- strokes or rounded corners anywhere in the view.
-- Container: StarterPlayer.StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local G = require(Demo:WaitForChild("Grimoire"))
local Shared = require(Demo:WaitForChild("Weave"))
local TEMPLATE = Demo:WaitForChild("Assets"):WaitForChild("Grimoire")
local LEAF = TEMPLATE:WaitForChild("Leaf_1") -- (the floating leaf: every page, bookmark and the held page is one)
local LOOKS = TEMPLATE:WaitForChild("Looks")

local modules = script.Parent
local Kit = require(modules.Kit)
local Ui = Kit.Ui
local Cloth = require(modules.Cloth)
local Card = require(modules.Card)
local Weave = require(modules.Weave)
local WeaveFx = require(modules.WeaveFx)
local Grimoire = require(modules.Grimoire)
local Perf = require(modules.Perf)
local Hud = require(modules.Hud)
local CameraRig = require(modules.CameraRig)
local BookPath = require(modules.BookPath)
local Keybinds = require(Demo:WaitForChild("Keybinds"))

local BookView = {}
local player = Players.LocalPlayer

----- the palette (redesign 2): the only colours in the view -----
local rgb = Color3.fromRGB
local PARCH_LIGHT, PARCH_MID, PARCH_EDGE = rgb(174, 142, 95), rgb(160, 128, 80), rgb(112, 80, 48)
local INK_IRON, INK_FADED = rgb(34, 24, 16), rgb(74, 54, 34)
local GOLD_LEAF, WAX, BONE_INK = rgb(208, 176, 112), rgb(104, 36, 30), rgb(214, 196, 160)
local LANTERN = rgb(255, 206, 140) -- (the leaves' EmissiveTint and every light in the view)
local LOCKED = rgb(120, 112, 100) -- (a page not yours yet: the leaf greyed)
local SEAL_TINT = rgb(196, 72, 60) -- (the seal art is dark: this tint reads as WAX on it, seen 12-07)
local ROOT_INK = { ember = rgb(122, 40, 20), sun = rgb(128, 92, 24), thorn = rgb(64, 58, 32) }
local TITLE = Font.fromEnum(Enum.Font.Fondamento)
local SERIF = Font.fromEnum(Enum.Font.Merriweather)
local ITALIC = Font.new(SERIF.Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic)
local WASH = "rbxassetid://109937142716352" -- (the soft disc: a scraped-clean oval of vellum under the ink)
local SIGILS = "rbxassetid://" .. WeaveFx.ART.sigils -- (2x2 cells of 256; 4 is the starlit one)
local RUNE = "rbxassetid://" .. WeaveFx.ART.rune_circle -- (2x2 cells of 512)
local SIGIL_CELL = { ember = 1, sun = 2, mixed = 3, thorn = 3 }
BookView.PALETTE = { PARCH_LIGHT = PARCH_LIGHT, PARCH_MID = PARCH_MID, PARCH_EDGE = PARCH_EDGE, INK_IRON = INK_IRON, INK_FADED = INK_FADED,
	GOLD_LEAF = GOLD_LEAF, WAX = WAX, BONE_INK = BONE_INK, LANTERN = LANTERN }

local function keyOf(i: number): string -- (slot i's key as bound now)
	return Keybinds.label("Slot" .. i)
end
local CARD, CARD_PX = Vector3.new(1.2, 1.6, 0.06), Vector2.new(240, 320) -- (the leaf's 0.75 aspect: its torn edge does not stretch)
local PAGE = Vector3.new(0.88, 1.17, 0.04) -- (one page of the block: the two Flip halves; every spell page starts as one)
local TAG, TAG_PX = Vector3.new(0.5, 0.8, 0.05), Vector2.new(120, 192) -- (keybinds final 12-08: two rows of 0.5 x 0.8; was 0.38 x 0.62 in one row)
local HELD, HELD_PX = Vector3.new(1.8, 2.4, 0.06), Vector2.new(360, 480)
local MARGIN = 0.15 -- studs between a page's sphere and the book's
local EASE, DELAY = 0.5, 0.04 -- (each page peels off the block DELAY after the one before)
local FOLD = 0.32 -- s: L folds the pages back into the block (reversed) before the camera goes home
local FOV = 50
local DIST = 9 -- studs from the book along its pages' facing (a narrow window backs off)
local BOOK_X, BOOK_Y = -0.3, -0.12 -- where the book sits on screen (-1..1): low left of centre, the held page right
-- the slots, hand-placed (critic 12-07: no even rainbow, checked in scratchpad bv3/layout.py and the self-check below):
-- in the plane facing the camera through the book's centre, studs right / up / toward you, roll (degrees), size, bob
-- (studs) and its phase. Ember left, the mixed spell on top, Sun right
local SLOTS = {
	{ -4.4, -0.85, -0.3, -5, 0.94, 0.2, 0.0 },
	{ -3.4, 1.45, 0.2, 4, 1.0, 0.15, 2.1 },
	{ -1.9, 2.85, -0.4, -3, 0.96, 0.22, 4.4 },
	{ 0.35, 3.0, 0.4, 6, 1.04, 0.18, 1.2 },
	{ 2.25, 2.45, -0.2, -4, 0.97, 0.24, 3.3 },
	{ 3.9, 1.2, 0.3, 3, 1.0, 0.16, 5.2 },
	{ 4.05, -1.2, -0.5, -6, 0.93, 0.2, 0.7 },
}
-- the bookmarks, one per slot: hung under the book on their ribbons (studs right / up of its centre, roll), held in
-- front of the book's front (BookPath.outFront) so the silk falls over the pages, never through them. Nine in a row
-- (keybinds 12-07; searched in Edit: the self-check below passes, and in 3D they sit inside the frame at every aspect)
-- (keybinds final 12-08: two staggered rows, odd keys up, even keys down a row; searched in scratchpad bv4/tabs.py, the
-- self-check below's own math: 0 overlaps at 16:9, 16:10, 21:9 and 545x561)
local TABS = { { -2.24, -1.3, -3 }, { -1.68, -2.35, 2 }, { -1.12, -1.3, -1 }, { -0.56, -2.35, 3 }, { 0, -1.3, -2 }, { 0.56, -2.35, 2 }, { 1.12, -1.3, -1 }, { 1.68, -2.35, 3 }, { 2.24, -1.3, -3 } }
local RIB_W, RIB_UP = 0.16, 0.25 -- (a ribbon's width at the spine; how much it rises as it leaves the spine)
local FLAT = CFrame.Angles(math.rad(90), 0, 0)
local RIB_SAG = 1.35 -- (the silk's slack: its curve sizes past the straight bends)
local RIB_SPREAD = 0.07 -- studs down the spine between one ribbon's start and the next
local RIB_TEX = "rbxassetid://122562755144540" -- (emb_assets/textures/ribbon_silk.png: woven silk, hemmed edges)
-- one dye a ribbon (slot 1..9): wax red, woad, moss, ochre, murex, verdigris, madder, indigo, saffron
local DYES = { Color3.fromRGB(150, 38, 34), Color3.fromRGB(46, 70, 128), Color3.fromRGB(70, 104, 52), Color3.fromRGB(176, 128, 46), Color3.fromRGB(104, 46, 110),
	Color3.fromRGB(48, 120, 112), Color3.fromRGB(170, 72, 52), Color3.fromRGB(40, 40, 92), Color3.fromRGB(206, 156, 40) }
local TAB_OUT = 0.5
local HELD_DEPTH, HELD_X, HELD_Y, HELD_YAW, HELD_ROLL = 5.5, 0.6, 0.06, -5, -2 -- (yawed toward the book)
local BOB, BOB_HZ = 0.18, 0.9
-- (critic 12-07: the book is the hero, 1.3x its old share of the screen) everything but the book comes in by 1/1.3 and
-- the camera with it: on screen the pages, bookmarks and held page are where layout.py put them, the book 1.3x (p3 moved
-- up-left to clear it, bv3/scale_test2.py: 0 overlaps at 16:9, 16:10, 21:9 and 545x561)
local HERO = 1 / 1.3
for _, s in SLOTS do
	s[1], s[2], s[3], s[6] = s[1] * HERO, s[2] * HERO, s[3] * HERO, s[6] * HERO
end
for _, s in TABS do
	s[1], s[2] = s[1] * HERO, s[2] * HERO
end
TAB_OUT, HELD_DEPTH, DIST, BOB = TAB_OUT * HERO, HELD_DEPTH * HERO, DIST * HERO, BOB * HERO
CARD, TAG, HELD = Vector3.new(CARD.X * HERO, CARD.Y * HERO, CARD.Z), Vector3.new(TAG.X * HERO, TAG.Y * HERO, TAG.Z), Vector3.new(HELD.X * HERO, HELD.Y * HERO, HELD.Z)
local ROLL, ROLL_HZ = math.rad(3), 0.35
local FLUTTER = math.rad(1.5) -- (each page about its top edge)
local SWING = 6 -- degrees: a hovered bookmark's swing (and the self-check's worst case)
local HOVER_SCALE = 1.12 -- (and the hovered page turns square to you)
local LIGHT = { { 0.6, 6 }, { 1.0, 7 }, { 1.4, 8 }, { 1.8, 9 } } -- book PointLight (Brightness, Range) by tier; Star 8: 2.2 / 10
local GLOW = { 1.1, 1.3, 1.5, 1.7 } -- the spell's flipbook behind its page (T3+), by tier (owner "blurry": was 2.2-3.4)
local GLOW_TINT = rgb(232, 170, 96) -- (gold-ember: the T4 sheets are starlit blue-white, critic F5)
local IMPACT = { ember_mote = "i_ember_mote", sun_mote = "i_sun_mote", cinder_slug = "i_cinder_slug", kiln_needle = "i_kiln_needle", dawnlance = "i_dawnlance",
	glintstep = "i_glint_land", halo_shackle = "i_halo_clasp" }
BookView.MARGIN, BookView.CARD, BookView.TAG, BookView.HELD = MARGIN, CARD, TAG, HELD

-- the palette's own check: iron ink reads on the leaf, and no surface is brighter than the lightest parchment (gold leaf
-- is gilding, the lantern and the seal's letter are light; contrast with black grows with luminance)
assert(Weave.contrast(INK_IRON, PARCH_MID) >= 4.5, "[BookView] iron ink on parchment is under 4.5")
for _, col in { PARCH_MID, PARCH_EDGE, INK_IRON, INK_FADED, WAX, LOCKED, ROOT_INK.ember, ROOT_INK.sun, ROOT_INK.thorn } do
	assert(Weave.contrast(col, Color3.new()) <= Weave.contrast(PARCH_LIGHT, Color3.new()), "[BookView] a colour brighter than the parchment")
end
-- (SurfaceAppearance's Color and Emissive* are written at run time; if this build refuses, the leaves keep the template's look)
local SA_LIVE = pcall(function()
	local s = Instance.new("SurfaceAppearance")
	s.Color, s.EmissiveStrength, s.EmissiveTint = Color3.new(1, 1, 1), 0.5, LANTERN
end)

local reading = false
local folder: Folder? = nil
local cards: { [string]: any } = {}
local tags: { any } = {}
local held: any = nil -- (the held page: its part, its SurfaceGui in PlayerGui, both sides)
local glow: any = nil -- (the book's light and Star 8's halo)
local view: any = nil
local picked: string? = nil
local hover: Instance? = nil
local saved: CFrame? = nil
local savedFov: number? = nil
local t0, from = 0, CFrame.identity
local hook: RBXScriptConnection? = nil
local busy = false
local aimEye: Vector3?, aimLook: Vector3? = nil, nil
local lastStep: number? = nil
local hoverThing: any = nil
local hoverSoundAt = 0
local heldSide = "B" -- "A": the picked spell, "B": Study and the Codex
local heldTurn: any = nil -- { t, side, swapped }: the page turning over
local noteAt = -math.huge
local leafWas: { [BasePart]: number } = {} -- (each leaf's own Transparency, put back on close)
local seeThrough: { [Instance]: boolean } = {} -- (the reader's body parts made see-through, put back on close)
BookView.sphere = { c = Vector3.zero, r = 0 } -- (the last frame's book sphere: the clearance test reads it)

local function reduced(): boolean
	return GuiService.ReducedMotionEnabled
end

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
local function fit(label: TextLabel, max: number, min: number)
	label.TextScaled = true
	Ui.make("UITextSizeConstraint", { MaxTextSize = max, MinTextSize = min, Parent = label })
end
local MID = Vector2.new(0.5, 0.5)

local function ensureFolder(): Folder
	if folder then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "DemoBookView"
	f.Destroying:Connect(function() -- (the camera went: start over on the next open)
		if folder == f then
			if held then
				held.gui:Destroy()
			end
			folder, cards, tags, glow, held = nil, {}, {}, nil, nil
		end
	end)
	folder = f
	return f
end

-- a leaf of the book: the same mesh, at this size (its look: look())
local function leafPart(name: string, size: Vector3): MeshPart
	local p = LEAF:Clone()
	p:ClearAllChildren()
	for key in p:GetAttributes() do
		p:SetAttribute(key, nil)
	end
	p.Name, p.Size, p.Transparency = name, size, 0
	p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow, p.CanQuery, p.Massless = true, false, false, false, true, true -- (CanQuery: the mouse picks it; world rays skip the camera)
	p.Parent = ensureFolder()
	return p
end

-- the tier's leaf look (Looks.Leaf_T1..4, as Grimoire's setLook): greyed when locked
local function look(p: BasePart, t: number, locked: boolean): SurfaceAppearance
	local sa = p:FindFirstChildOfClass("SurfaceAppearance")
	if not sa or p:GetAttribute("Tier") ~= t then
		local new = LOOKS["Leaf_T" .. t]:Clone()
		new.Name = "SurfaceAppearance"
		if SA_LIVE then
			new.EmissiveTint = LANTERN
		end
		new.Parent = p
		if sa then
			sa:Destroy()
		end
		sa = new
		p:SetAttribute("Tier", t)
	end
	if SA_LIVE then
		sa.Color = if locked then LOCKED else Color3.new(1, 1, 1)
	end
	return sa
end

-- the ink on a page: no frame, only a vellum wash and what is drawn on it (FixedSize: it scales with its part)
local function ink(p: BasePart, px: Vector2, parent: Instance?): SurfaceGui
	local gui = Ui.make("SurfaceGui", { Name = "Ink", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = px,
		LightInfluence = 0, Brightness = 1, AlwaysOnTop = false, Adornee = p, Parent = parent or p })
	-- (critic 12-07: the leaf's gold vines fought the ink; a wider vellum wash quiets them, the torn edge still shows)
	image(gui, { Name = "Wash", Image = WASH, ImageColor3 = PARCH_LIGHT, ImageTransparency = 0.22, AnchorPoint = MID, Position = UDim2.fromScale(0.54, 0.53), Size = UDim2.fromScale(1.3, 1.2) })
	return gui
end

-- a name with its first letter rubricated (the only place a root's colour touches text)
local function rubric(name: string, col: Color3, size: number): string
	return `<font color="#{col:ToHex()}" size="{size}">{string.sub(name, 1, 1)}</font>{string.sub(name, 2)}`
end
local function cellOf(n: number): Vector2
	return Vector2.new((n - 1) % 2 * 256, (n - 1) // 2 * 256)
end

----- the spell's root, form and tier -----
local function rootOf(id: string): string
	local row = Shared.BY[id]
	return if row and #row.roots > 1 then "mixed" elseif row then row.roots[1] else "ember"
end
local function rawTier(): number
	local c = player.Character
	return if c then WeaveFx.tierFor(c) else 0
end
local function tier(): number
	return math.clamp(rawTier(), 1, 4)
end
local function star8(): boolean
	return (Shared.realm(player) or 0) >= 8
end
local function inkOf(id: string): (Color3, Color3)
	local row = Shared.BY[id]
	local a = ROOT_INK[row.roots[1]] or INK_IRON
	return a, ROOT_INK[row.roots[#row.roots]] or a
end

----- a page: one live spell -----
local SIGIL_REST = 6 -- (the flipbook's cell shown at rest: 0 is its empty first frame)
local function makeCard(id: string): any
	local p = leafPart("Card_" .. id, CARD)
	local g = ink(p, CARD_PX)
	local c = { id = id, part = p, gui = g, root = rootOf(id), emit = 0.5 }
	-- the page's own lantern (critic 12-07: at T0 the night left the pages near black): the same on every page, every tier
	local la = Instance.new("Attachment")
	la.Position = Vector3.new(0, 0.1, -0.9) -- (in front of the inked face)
	la.Parent = p
	c.light = Instance.new("PointLight")
	c.light.Color, c.light.Range, c.light.Brightness, c.light.Shadows = LANTERN, 2.6, 1.1, false
	c.light.Parent = la
	local at = UDim2.fromScale(0.55, 0.34)
	c.ring = image(g, { Image = RUNE, ImageRectSize = Vector2.new(512, 512), AnchorPoint = MID, Position = at, Size = UDim2.fromOffset(150, 150) })
	c.clip = Ui.make("Frame", { Size = UDim2.fromOffset(92, 92), AnchorPoint = MID, Position = at, BackgroundTransparency = 1, ClipsDescendants = true, Parent = g })
	c.flip = image(c.clip, { Size = UDim2.fromScale(4, 4), ScaleType = Enum.ScaleType.Stretch, ImageTransparency = 0.45 }) -- (the spell's own flipbook, one cell: T4, or hovered / picked)
	c.cell = -1
	c.sigil = image(g, { Image = SIGILS, ImageRectSize = Vector2.new(256, 256), AnchorPoint = MID, Position = at, Size = UDim2.fromOffset(128, 128) }) -- (half its 256 cell: never drawn past 1:1)
	c.title = text(g, { RichText = true, FontFace = TITLE, TextSize = 44, TextColor3 = INK_IRON, AnchorPoint = MID, Position = UDim2.fromScale(0.54, 0.655), Size = UDim2.new(0.9, 0, 0, 96) }) -- (critic: 10-11 px on the arch; 44 here is ~28 px at 1080p)
	c.rule = image(g, { Image = Cloth.ART.rule, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(160, 0, 352, 24), ImageColor3 = GOLD_LEAF, ImageTransparency = 0.4,
		AnchorPoint = MID, Position = UDim2.fromScale(0.54, 0.715), Size = UDim2.new(0.6, 0, 0, 8) })
	c.form = text(g, { FontFace = ITALIC, TextSize = 22, TextColor3 = INK_IRON, AnchorPoint = MID, Position = UDim2.fromScale(0.54, 0.79), Size = UDim2.new(0.84, 0, 0, 28) })
	fit(c.form, 22, 15)
	c.seal = image(g, { Image = Cloth.ART.seal, ImageColor3 = SEAL_TINT, AnchorPoint = MID, Position = UDim2.fromScale(0.8, 0.88), Size = UDim2.fromOffset(54, 54), Visible = false })
	c.sealScale = Ui.make("UIScale", { Parent = c.seal })
	c.sealKey = text(c.seal, { Size = UDim2.fromScale(1, 1), FontFace = TITLE, TextSize = 30, TextColor3 = BONE_INK })
	cards[id] = c
	return c
end

local function lockedLine(row): string
	local held_ = true
	for _, r in row.roots do
		held_ = held_ and view ~= nil and table.find(view.roots or {}, r) ~= nil
	end
	return if row.opens >= 4 then "Opens at Eye IV" elseif not held_ or row.opens == 3 then "Opens at Wall III" else "Opens at Eye II"
end

local function known(id: string): boolean
	return view ~= nil and table.find(view.known or {}, id) ~= nil
end

local function setCell(c, n: number)
	if c.cell ~= n then
		c.cell = n
		c.flip.Position = UDim2.fromScale(-(n % 4), -(n // 4))
	end
end

local function formLine(id: string): string
	local def = Card.fromSpell(id, Weave.stateOf(id))
	return if def then `{def.attribute} \u{00B7} {def.type}` else ""
end

local function drawCard(c)
	local row, on = Shared.BY[c.id], known(c.id)
	local t, s8 = tier(), star8()
	local slot = table.find(Shared.slotsOf(player), c.id)
	local ink1, ink2 = inkOf(c.id)
	c.sa = look(c.part, t, not on)
	c.sigil.ImageRectOffset = cellOf(if s8 then 4 else SIGIL_CELL[c.root] or 1)
	c.sigil.ImageColor3, c.sigil.ImageTransparency = ink1, if on then 0 else 0.7
	c.light.Brightness = if on then 1.1 else 0.45 -- (a locked page: greyed, and dimmer)
	c.ring.Visible = t >= 2 or s8
	c.ring.ImageColor3 = if t >= 3 or s8 then GOLD_LEAF elseif c.root == "mixed" then ink2 else INK_FADED -- (mixed: the ring in sun ink)
	c.ring.ImageTransparency = if s8 then 0.35 else 0.55
	c.title.Text = rubric(row.name, ink1, 54)
	c.title.TextTransparency = if on then 0 else 0.55
	c.rule.Visible = on and t >= 4
	c.form.Text = if on then formLine(c.id) else lockedLine(row)
	c.form.TextColor3, c.form.TextTransparency = INK_IRON, if on then 0 else 0.25 -- (critic: "? · ?" in iron ink, not faded)
	c.seal.Visible = on and slot ~= nil -- (not on a key: nothing; absence is the state)
	c.sealKey.Text = if slot then keyOf(slot) else ""
	local sheet = G.VFX[G.VFX_NAME[c.id]]
	c.flip.Image = if sheet then "rbxassetid://" .. sheet[t] else ""
	-- the spell at work behind its page (its own flipbook): T3+, never under ReducedMotion or a full particle budget
	local want = on and t >= 3 and not reduced() and not (WeaveFx.live and WeaveFx.live.p > 400) and sheet
	if want and not c.fx then
		local e = Instance.new("ParticleEmitter")
		e.Name = "SpellFx"
		e.FlipbookLayout, e.FlipbookMode, e.FlipbookFramerate = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.Loop, NumberRange.new(30)
		e.Lifetime, e.Rate, e.Speed = NumberRange.new(2.1), 0.4, NumberRange.new(0)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.55), NumberSequenceKeypoint.new(0.8, 0.55), NumberSequenceKeypoint.new(1, 1) })
		e.LightEmission, e.LightInfluence, e.ZOffset = 0.25, 0, -0.3
		e.Color = ColorSequence.new(GLOW_TINT)
		e.LockedToPart = true
		e.Parent = c.part
		c.fx = e
	elseif not want and c.fx then
		c.fx:Destroy()
		c.fx = nil
	end
	if c.fx then
		c.fx.Texture = "rbxassetid://" .. want[t]
		c.fx.Size = NumberSequence.new(GLOW[t])
	end
end

----- a bookmark: one per slot key -----
local function makeTag(i: number): any
	local p = leafPart("Tag_" .. i, TAG)
	local g = ink(p, TAG_PX)
	local s = { i = i, part = p, gui = g }
	s.key = text(g, { FontFace = TITLE, TextSize = 84, TextColor3 = INK_IRON, Text = keyOf(i), AnchorPoint = MID, Position = UDim2.fromScale(0.55, 0.27), Size = UDim2.new(1, 0, 0, 90) })
	-- (a wax seal on a filled tab, under its sigil, in the ribbon's dye)
	s.seal = Instance.new("Frame")
	s.seal.Name, s.seal.AnchorPoint, s.seal.Position, s.seal.Size = "Seal", MID, UDim2.fromScale(0.55, 0.84), UDim2.fromOffset(52, 52)
	s.seal.BackgroundColor3, s.seal.BorderSizePixel, s.seal.ZIndex = DYES[i] or WAX, 0, 0
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = s.seal
	local rim = Instance.new("UIStroke")
	rim.Color, rim.Thickness, rim.Transparency = Color3.new(0, 0, 0), 2, 0.55
	rim.Parent = s.seal
	s.seal.Parent = g
	s.name = text(g, { FontFace = TITLE, TextSize = 22, TextColor3 = INK_IRON, AnchorPoint = MID, Position = UDim2.fromScale(0.55, 0.62), Size = UDim2.new(0.84, 0, 0, 54) })
	s.sigil = image(g, { Image = SIGILS, ImageRectSize = Vector2.new(256, 256), AnchorPoint = MID, Position = UDim2.fromScale(0.55, 0.84), Size = UDim2.fromOffset(40, 40) })
	-- the ribbon (critic 12-07): thin wax-red silk from the top of the book's spine down over the pages to this tab's head
	-- (both ends are placed each frame from the book's GrimSpineHead, BookPath.ribbon: the book is rebuilt with each body)
	local a0 = Instance.new("Attachment")
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, TAG.Y / 2 - 0.04, 0)
	a1.Parent = p
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	-- (keybinds final 12-08: flat silk, not a camera-facing line; its own dye; woven texture down its length)
	b.Width0, b.Width1, b.Segments, b.FaceCamera = 0.16, 0.12, 16, false
	b.CurveSize0, b.CurveSize1 = 0, 0
	b.Texture, b.TextureMode, b.TextureLength, b.TextureSpeed = RIB_TEX, Enum.TextureMode.Wrap, 0.6, 0
	b.Color, b.LightInfluence, b.LightEmission = ColorSequence.new(DYES[i] or WAX), 0.8, 0
	b.Parent = p
	s.a0, s.a1, s.ribbon = a0, a1, b
	local e = Instance.new("ParticleEmitter") -- (one burst when a spell lands on it)
	e.Name = "Pop"
	e.FlipbookLayout, e.FlipbookMode, e.FlipbookFramerate = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot, NumberRange.new(30)
	e.Lifetime, e.Rate, e.Speed = NumberRange.new(0.533), 0, NumberRange.new(0)
	e.Size = NumberSequence.new(0.9) -- (was 1.6: blurry)
	e.Color = ColorSequence.new(GLOW_TINT)
	e.LightEmission, e.LightInfluence, e.ZOffset = 0.25, 0, 0.6
	e.Enabled = false
	e.Parent = p
	s.pop = e
	tags[i] = s
	return s
end

local function drawTag(s)
	local id = Shared.slotsOf(player)[s.i]
	local row = id and id ~= "" and Shared.BY[id] -- ("" is an empty slot)
	look(s.part, tier(), false)
	s.key.Text = keyOf(s.i)
	s.key.TextColor3, s.key.TextTransparency = if row then INK_IRON else INK_FADED, if row then 0 else 0.4
	-- (a slot past the realm's cap: greyed, and the server refuses a spell on it, Weave.slotCap)
	local locked = not row and not player:GetAttribute("InTrial") and s.i > Shared.slotCap(Shared.realm(player))
	if locked then
		s.key.TextTransparency = 0.7
	end
	s.name.Text = if row then row.name elseif locked then `realm {s.i}` else "empty"
	s.name.FontFace, s.name.TextSize = if row then TITLE else ITALIC, if row then 22 else 18
	s.name.TextColor3 = if row then INK_IRON else INK_FADED
	s.name.TextTransparency = if locked then 0.5 else 0
	s.sigil.Visible = row and true or false
	s.seal.Visible = row and true or false
	if row then
		s.sigil.ImageRectOffset = cellOf(if star8() then 4 else SIGIL_CELL[rootOf(id)] or 1)
		s.sigil.ImageColor3 = (inkOf(id))
	end
	s.ribbon.Transparency = NumberSequence.new(if row then 0 elseif locked then 0.7 else 0.35)
end
----- the held page: the spell (side A), Study and the Codex (side B), the server's word -----
local drawHeld: () -> ()
local function turnTo(side: string)
	if not held or (heldSide == side and not heldTurn) then
		return
	end
	Kit.sound("bk_gutter", nil, if side == "A" then 0.6 else 0.5, if side == "A" then 1 else 0.9)
	if reduced() then
		heldSide, heldTurn = side, nil
		held.A.Visible, held.B.Visible = side == "A", side == "B"
	else
		heldTurn = { t = os.clock(), side = side }
	end
end

local function link(parent: Instance, label: string, props, on: () -> ()): TextButton
	props.BackgroundTransparency, props.AutoButtonColor, props.Text = 1, false, label
	props.FontFace, props.TextSize, props.TextColor3 = props.FontFace or ITALIC, props.TextSize or 20, INK_FADED
	props.Parent = parent
	local b = Ui.make("TextButton", props)
	b.MouseEnter:Connect(function()
		b.TextColor3 = INK_IRON
	end)
	b.MouseLeave:Connect(function()
		b.TextColor3 = INK_FADED
	end)
	b.Activated:Connect(on)
	return b
end

local function makeHeld(): any
	local p = leafPart("Held", HELD)
	local light = Instance.new("PointLight") -- (the parchment reads at night with no bright box)
	light.Color, light.Brightness, light.Range, light.Shadows = LANTERN, 0.8, 7, false
	light.Parent = p
	-- (in PlayerGui, adorned: a SurfaceGui in the world takes no clicks)
	local g = ink(p, HELD_PX, player:WaitForChild("PlayerGui"))
	g.Name, g.ResetOnSpawn, g.Enabled, g.ZIndexBehavior = "DemoHeldPage", false, false, Enum.ZIndexBehavior.Sibling
	local h = { part = p, gui = g, words = {}, codex = {} }
	-- Star 8: the page's border gilded on all four sides
	h.gilt = {}
	for _, r in { { 0.5, 0.06, 0.8, 0 }, { 0.5, 0.95, 0.8, 0 }, { 0.12, 0.5, 0.8, 90 }, { 0.95, 0.5, 0.8, 90 } } do
		local w = if r[4] == 0 then UDim2.new(r[3], 0, 0, 10) else UDim2.new(0, HELD_PX.Y * r[3], 0, 10)
		table.insert(h.gilt, image(g, { Image = Cloth.ART.rule, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(160, 0, 352, 24), ImageColor3 = GOLD_LEAF, ImageTransparency = 0.5,
			AnchorPoint = MID, Position = UDim2.fromScale(r[1], r[2]), Size = w, Rotation = r[4], Visible = false }))
	end
	-- side A: the picked spell
	local A = Ui.make("Frame", { Name = "SideA", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = g })
	h.A = A
	h.title = text(A, { RichText = true, FontFace = TITLE, TextSize = 50, TextColor3 = INK_IRON, AnchorPoint = MID, Position = UDim2.fromScale(0.54, 0.2), Size = UDim2.new(0.78, 0, 0, 62) })
	h.form = text(A, { FontFace = ITALIC, TextSize = 22, TextColor3 = INK_FADED, AnchorPoint = MID, Position = UDim2.fromScale(0.54, 0.275), Size = UDim2.new(0.78, 0, 0, 28) })
	fit(h.form, 22, 14)
	local at = UDim2.fromScale(0.54, 0.43)
	h.ring = image(A, { Image = RUNE, ImageRectSize = Vector2.new(512, 512), ImageColor3 = GOLD_LEAF, AnchorPoint = MID, Position = at, Size = UDim2.fromOffset(170, 170) })
	local clip = Ui.make("Frame", { Size = UDim2.fromOffset(124, 124), AnchorPoint = MID, Position = at, BackgroundTransparency = 1, ClipsDescendants = true, Parent = A })
	h.flip = image(clip, { Size = UDim2.fromScale(4, 4), ScaleType = Enum.ScaleType.Stretch, ImageTransparency = 0.3 })
	h.cell = -1
	h.sigil = image(A, { Image = SIGILS, ImageRectSize = Vector2.new(256, 256), ImageTransparency = 0.35, AnchorPoint = MID, Position = at, Size = UDim2.fromOffset(96, 96) })
	image(A, { Image = Cloth.ART.rule, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(160, 0, 352, 24), ImageColor3 = GOLD_LEAF, ImageTransparency = 0.4,
		AnchorPoint = MID, Position = UDim2.fromScale(0.54, 0.6), Size = UDim2.new(0.7, 0, 0, 10) })
	h.effect = text(A, { FontFace = SERIF, TextSize = 24, LineHeight = 1.15, TextColor3 = INK_IRON, AnchorPoint = MID, Position = UDim2.fromScale(0.54, 0.705), Size = UDim2.new(0.76, 0, 0, 84) })
	fit(h.effect, 24, 15)
	h.slotLine = text(A, { RichText = true, FontFace = ITALIC, TextSize = 22, TextColor3 = INK_FADED, AnchorPoint = MID, Position = UDim2.fromScale(0.54, 0.82), Size = UDim2.new(0.78, 0, 0, 28) })
	fit(h.slotLine, 22, 13)
	link(A, "Study it \u{203A}", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.9, 0.11), Size = UDim2.fromOffset(120, 28), TextXAlignment = Enum.TextXAlignment.Right }, function()
		turnTo("B")
	end)
	-- side B: Study (root, form, truths as inked words) and the Codex
	local B = Ui.make("Frame", { Name = "SideB", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = g })
	h.B = B
	text(B, { FontFace = TITLE, TextSize = 44, TextColor3 = INK_IRON, Text = "Study", AnchorPoint = MID, Position = UDim2.fromScale(0.54, 0.165), Size = UDim2.new(0.78, 0, 0, 52) })
	h.studying = text(B, { FontFace = ITALIC, TextSize = 20, TextColor3 = INK_FADED, AnchorPoint = MID, Position = UDim2.fromScale(0.54, 0.24), Size = UDim2.new(0.78, 0, 0, 26) })
	fit(h.studying, 20, 13)
	h.toSpell = link(B, "\u{2039} the spell", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.16, 0.11), Size = UDim2.fromOffset(110, 28), TextXAlignment = Enum.TextXAlignment.Left }, function()
		turnTo("A")
	end)
	local function cap(s: string): string
		return string.upper(string.sub(s, 1, 1)) .. string.sub(s, 2)
	end
	local rows = { { "root", { "ember", "sun", "thorn" } }, { "form", Shared.FORMS }, { "truth", Shared.TRUTHS } }
	for r, spec in rows do
		local line = Ui.make("Frame", { BackgroundTransparency = 1, AnchorPoint = MID, Position = UDim2.fromScale(0.54, 0.31 + (r - 1) * 0.075), Size = UDim2.new(0.8, 0, 0, 32), Parent = B })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder, Parent = line })
		for k, v in spec[2] do
			local w = { kind = spec[1], v = v }
			w.b = Ui.make("TextButton", { BackgroundTransparency = 1, AutoButtonColor = false, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), LayoutOrder = k,
				FontFace = SERIF, TextSize = 22, TextColor3 = INK_FADED, Text = if spec[1] == "root" then Shared.ROOT_NAME[v] or cap(v) else cap(v), Parent = line })
			w.line = image(w.b, { Image = Cloth.ART.rule, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(160, 0, 352, 24), ImageColor3 = WAX, AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, 4, 0, 4), Visible = false })
			w.b.MouseEnter:Connect(function()
				w.hover = true
				w.b.TextColor3 = INK_IRON
			end)
			w.b.MouseLeave:Connect(function()
				w.hover = false
				w.b.TextColor3 = if w.on then INK_IRON else INK_FADED
			end)
			w.b.Activated:Connect(function()
				if Weave.studyToggle then
					Weave.studyToggle(w.kind, w.v)
				end
				Kit.sound("paper", nil, 0.25, 1.1)
				drawHeld()
			end)
			table.insert(h.words, w)
		end
	end
	local function study()
		Kit.sound("bk_cut", nil, 0.4, 1)
		task.spawn(function()
			if Weave.studyNow then
				Weave.studyNow()
			end
			drawHeld()
		end)
	end
	local seal = Ui.make("ImageButton", { BackgroundTransparency = 1, AutoButtonColor = false, Image = Cloth.ART.seal, ImageColor3 = SEAL_TINT, AnchorPoint = MID,
		Position = UDim2.fromScale(0.42, 0.585), Size = UDim2.fromOffset(64, 64), Parent = B })
	seal.Activated:Connect(study)
	link(B, "Study", { FontFace = TITLE, TextSize = 28, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.52, 0.585), Size = UDim2.fromOffset(90, 34), TextXAlignment = Enum.TextXAlignment.Left }, study)
	for i = 1, 8 do -- (the Codex: two columns of four)
		local col, row = (i - 1) // 4, (i - 1) % 4
		h.codex[i] = text(B, { FontFace = SERIF, TextSize = 19, TextColor3 = INK_FADED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.16 + col * 0.39, 0.655 + row * 0.05),
			Size = UDim2.new(0.37, 0, 0, 22) })
		fit(h.codex[i], 19, 11)
	end
	-- the margin note: the server's word (refusals in wax), inked in and fading after 4 s
	h.note = text(g, { FontFace = ITALIC, TextSize = 21, TextColor3 = INK_FADED, TextTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.16, 0.905), Size = UDim2.new(0.76, 0, 0, 26) })
	fit(h.note, 21, 13)
	held = h
	return h
end

drawHeld = function()
	if not held then
		return
	end
	local t, s8 = tier(), star8()
	look(held.part, t, false)
	for _, r in held.gilt do
		r.Visible = s8
	end
	local row = picked and Shared.BY[picked]
	held.toSpell.Visible = row and true or false
	if row then
		local ink1 = inkOf(picked)
		held.title.Text = rubric(row.name, ROOT_INK.ember, 62) -- (critic: the initial in ember root ink 122,40,20; the sun ink vanished on the leaf, seen 12-07)
		held.form.Text = formLine(picked)
		local def = Card.fromSpell(picked, Weave.stateOf(picked))
		held.effect.Text = def and def.effect or ""
		held.ring.Visible = t >= 3 or s8
		held.ring.ImageTransparency = if s8 then 0.35 else 0.55
		local sheet = G.VFX[G.VFX_NAME[picked]]
		held.flip.Image = if sheet then "rbxassetid://" .. sheet[t] else ""
		held.sigil.ImageRectOffset = cellOf(if s8 then 4 else SIGIL_CELL[rootOf(picked)] or 1)
		held.sigil.ImageColor3 = ink1
		local slot = table.find(Shared.slotsOf(player), picked)
		held.slotLine.Text = if slot then `Marked on <font color="#{WAX:ToHex()}">{keyOf(slot)}</font>` else "Not marked \u{00B7} a slot key, or click a ribbon"
	end
	local st = Weave.study
	for _, w in held.words do
		w.on = st ~= nil and (table.find(st.roots, w.v) ~= nil or st.form == w.v or table.find(st.truths, w.v) ~= nil)
		w.b.TextColor3 = if w.on or w.hover then INK_IRON else INK_FADED
		w.line.Visible = w.on
	end
	held.studying.Text = if row then `{row.name}: root \u{00B7} form \u{00B7} truth` else "Pick a page to study it"
	for i, l in held.codex do
		local r = Weave.codexRows and Weave.codexRows[i]
		l.Text = if r then r.text else ""
		l.TextColor3 = if r and r.found then INK_IRON else INK_FADED
	end
end

-- the server's word (Weave: a slot, a Study, a refusal): a margin note on the held page
Weave.onStatus = function(said: string, refused: boolean?)
	if held then
		held.note.Text = said
		held.note.TextColor3 = if refused then WAX else INK_FADED
		noteAt = os.clock()
	end
end

----- the book's light (root colour toward the lantern, by tier) and Star 8's slow halo under the book -----
local function makeGlow(): any
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = "BookGlow", Vector3.one * 0.2, 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow, p.CanQuery = true, false, false, false, false
	p.Parent = ensureFolder()
	local light = Instance.new("PointLight")
	light.Shadows = false
	light.Parent = p
	local at = Instance.new("Attachment")
	at.Name = "HaloAt"
	at.Parent = p
	local e = Instance.new("ParticleEmitter") -- (one ring at a time, flat under the book: 16 frames over its 4 s life, no pulse)
	e.Name = "Halo"
	e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
	-- (owner "blurry": was the soft HaloShackle sheet at Size 5; now the rune circle's crisp line art, its 4 cells in turn)
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
	e.Texture = RUNE
	e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	e.EmissionDirection = Enum.NormalId.Top
	e.Lifetime, e.Rate, e.Speed = NumberRange.new(4), 0.25, NumberRange.new(0.01)
	e.Size = NumberSequence.new(3.2)
	e.RotSpeed = NumberRange.new(6)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.55), NumberSequenceKeypoint.new(0.75, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(GOLD_LEAF) -- (gold, never the cold blue)
	e.LightEmission, e.LightInfluence = 0.3, 0 -- (was 0.6)
	e.Enabled = false
	e.Parent = at
	glow = { part = p, light = light, halo = e, at = at }
	return glow
end

local function drawGlow()
	if not glow then
		return
	end
	local root = view and view.roots and view.roots[1] or "ember"
	local s8 = star8()
	local l = if s8 then { 2.2, 10 } else LIGHT[tier()]
	glow.light.Color = (WeaveFx.ROOT_COLOR[root] or WeaveFx.ROOT_COLOR.ember):Lerp(LANTERN, 0.6) -- (a warm wash, not an orange cast)
	glow.light.Brightness, glow.light.Range = l[1], l[2]
	local want = s8 and not reduced() and not (WeaveFx.live and WeaveFx.live.p > 400)
	if glow.halo.Enabled ~= want then
		glow.halo.Enabled = want
		if want then
			glow.halo:Emit(1) -- (the first ring now, not in 4 s)
		end
	end
end

local function drawAll()
	for _, c in cards do
		drawCard(c)
	end
	for _, s in tags do
		drawTag(s)
	end
	drawGlow()
	drawHeld()
end

-- the server's word (Weave's Grimoire refresh): pages by id, made once, then updated in place
function BookView.onView(v: any)
	view = v
	for _, row in Shared.SPELLS do
		if row.live and not cards[row.id] then
			makeCard(row.id)
		end
	end
	for i = 1, #TABS do
		if not tags[i] then
			makeTag(i)
		end
	end
	if not held then
		makeHeld()
		held.gui.Enabled = reading
	end
	if not glow then
		makeGlow()
	end
	if picked and not known(picked) then
		picked = nil
	end
	drawAll()
end
Weave.onView = BookView.onView
player:GetAttributeChangedSignal("Weave"):Connect(function() -- (the mirror the server sets: pages and bookmarks follow it)
	if reading then
		drawAll()
	end
end)
Keybinds.changed.Event:Connect(function() -- (the keys inked on the bookmarks and seals follow the binds)
	if reading then
		drawAll()
	end
end)
----- placing it all, every frame -----
-- the book's sphere: the centre of every shown book part's box corners, and the farthest corner from it (a hidden leaf
-- or the hidden chain is not there to cut into)
local SIGNS = { Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) }
local function bookSphere(book: Model): (Vector3, number)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local corners = {}
	for _, p in book:GetChildren() do
		if p:IsA("BasePart") and p.LocalTransparencyModifier < 1 and p.Transparency < 1 then
			local h = p.Size / 2
			for _, s in SIGNS do
				local w = p.CFrame:PointToWorldSpace(h * s)
				lo, hi = lo:Min(w), hi:Max(w)
				table.insert(corners, w)
			end
		end
	end
	local c = (lo + hi) / 2
	local r = 0
	for _, w in corners do
		r = math.max(r, (w - c).Magnitude)
	end
	return c, r
end

-- a point held out of the book's sphere by a body of this half-diagonal
local function clear(at: Vector3, c: Vector3, rb: number, half: number): Vector3
	local d = at - c
	local need = rb + half + MARGIN
	if d.Magnitude >= need then
		return at
	end
	return c + (if d.Magnitude > 1e-3 then d.Unit else Vector3.yAxis) * need
end
BookView.clear = clear

local function quadOut(a: number): number
	return 1 - (1 - a) * (1 - a)
end
local function quadIn(a: number): number
	return a * a
end
local function inOut(a: number): number
	return if a < 0.5 then 2 * a * a else 1 - 2 * (1 - a) * (1 - a)
end
local function backOut(a: number): number
	local s = 1.70158
	a -= 1
	return a * a * ((s + 1) * a + s) + 1
end

-- a slot (SLOTS[k]) in the camera's plane through the book: offset (right, up, toward you), roll, size; hovered: no bob
local function slotPoint(k: number, now: number, still: boolean, hovered: boolean): (Vector3, number, number)
	local s = SLOTS[k]
	local bob = if still or hovered then 0 else s[6] * math.sin(2 * math.pi * BOB_HZ * now + s[7])
	local roll = if hovered then 0 else math.rad(s[4]) + (if still then 0 else ROLL * math.sin(2 * math.pi * ROLL_HZ * now + k))
	return Vector3.new(s[1], s[2] + bob, s[3]), roll, s[5]
end
BookView.slotPoint = slotPoint

-- pages by element: Ember on the left, the mixed spell on top, Sun on the right
local ORDER = {}
do
	local rank = { ember = 1, mixed = 2, sun = 3 }
	local i = 0
	local by = {}
	for _, row in Shared.SPELLS do
		if row.live then
			i += 1
			table.insert(ORDER, row.id)
			by[row.id] = i
		end
	end
	table.sort(ORDER, function(a, b)
		local ra, rb = rank[rootOf(a)] or 2, rank[rootOf(b)] or 2
		return if ra ~= rb then ra < rb else by[a] < by[b]
	end)
end
BookView.ORDER = ORDER

-- the camera for a book of centre c whose pages face n: out along n (over the right shoulder, Grimoire.READ), the look
-- shifted so the book sits at (BOOK_X, BOOK_Y); a window narrower than 16:9 backs off (k)
local function aim(c: Vector3, n: Vector3, aspect: number): (Vector3, Vector3, number)
	local tanv = math.tan(math.rad(FOV / 2))
	local k = math.max(1, (16 / 9) / aspect)
	local d = DIST * k
	local eye = c + n * d
	local cf = CFrame.lookAt(eye, c)
	return eye, c - cf.RightVector * (BOOK_X * d * tanv * aspect) - cf.UpVector * (BOOK_Y * d * tanv), k
end
-- a camera-relative point: screen (-1..1) at this depth
local function onScreen(cam: CFrame, x: number, y: number, depth: number, tanv: number, aspect: number): Vector3
	return cam:PointToWorldSpace(Vector3.new(x * tanv * aspect * depth, y * tanv * depth, -depth))
end

-- one side's whole page of the book's block (its Flip half at the spine, out a page's width), upright, a hair off its
-- face, its face out: where a spell page starts (critic 12-07: within 0.05 studs of the block, the block's size)
local function pageBlock(entry, name: string): CFrame?
	local p, book = entry.parts and entry.parts[name], entry.parts and entry.parts.Grimoire
	if not p or not book then
		return nil
	end
	local cf = p.CFrame
	local hinge = cf * Vector3.new(-0.225, 0, 0)
	local up = cf.UpVector * (if cf.UpVector:Dot(book.CFrame.UpVector) < 0 then -1 else 1)
	local d = (cf.Position - hinge).Unit
	local nrm = d:Cross(up)
	nrm = if nrm:Dot(book.CFrame.ZVector) < 0 then -nrm else nrm
	local z = -nrm -- (the inked face is Front, -Z)
	return CFrame.fromMatrix(hinge + d * (PAGE.X / 2) + nrm * 0.045, up:Cross(z), up, z)
end
BookView.pageBlock = pageBlock

local function seeThroughBody(character: Model, book: Instance?, on: boolean)
	if on then
		for _, d in character:GetDescendants() do
			if (d:IsA("BasePart") or d:IsA("Decal")) and not (book and d:IsDescendantOf(book)) then
				d.LocalTransparencyModifier = 0.7
				seeThrough[d] = true
			end
		end
	else
		for d in seeThrough do
			if d.Parent then
				d.LocalTransparencyModifier = 0
			end
		end
		table.clear(seeThrough)
	end
end

local function setEmit(c, target: number, dt: number)
	c.emit += (target - c.emit) * math.min(1, dt / 0.12)
	if SA_LIVE and c.sa then
		c.sa.EmissiveStrength = c.emit
	end
end
local foldT: number? = nil -- (L: the pages fold back into the block, then foldDone)
local foldDone: (() -> ())? = nil
local function folded(now: number, k: number): number -- 1 out, 0 back in the block
	if not foldT then
		return 1
	end
	return 1 - inOut(math.clamp((now - foldT - (#ORDER - k) * DELAY) / FOLD, 0, 1))
end
local FOLD_ALL = FOLD + (#ORDER - 1) * DELAY
local function step()
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local entry = Grimoire.myBook()
	local page = entry and entry.book:FindFirstChild("GrimPage", true) :: Attachment?
	local bookPart = entry and entry.parts and entry.parts.Grimoire
	if not root or not head or not page or not bookPart or camera.CameraType ~= Enum.CameraType.Scriptable then
		return
	end
	local now = os.clock()
	local dt = math.min(now - (lastStep or now), 0.1)
	lastStep = now
	if foldT and now - foldT >= FOLD_ALL + 0.02 then
		local cb = foldDone
		foldT, foldDone = nil, nil
		if cb then
			task.defer(cb)
		end
	end
	local c, rb = bookSphere(entry.book)
	-- the book's front: how far its shown parts reach the way its pages face (BookPath: a peel crosses in front of it)
	local bn = bookPart.CFrame.ZVector
	local shown = {}
	for _, bp in entry.book:GetChildren() do
		if bp:IsA("BasePart") and bp.LocalTransparencyModifier < 1 and bp.Transparency < 1 then
			table.insert(shown, bp)
		end
	end
	local front = BookPath.front(shown, bn)
	BookView.front = front
	BookView.sphere.c, BookView.sphere.r = c, rb
	-- the camera: out along the way the open pages face (Grimoire.READ holds them toward the right shoulder), smoothed
	local n = bookPart.CFrame.ZVector
	if math.abs(n.Y) > 0.8 or n:Dot(-root.CFrame.LookVector) < -0.2 then -- (not yet turned to you: behind the body, a little up)
		n = (-root.CFrame.LookVector + root.CFrame.RightVector * 0.6 + Vector3.yAxis * 0.5).Unit
	end
	local vp = camera.ViewportSize
	local aspect = vp.X / math.max(1, vp.Y)
	local eyeT, lookT, back = aim(c, n, aspect)
	local k = if aimEye and not reduced() then 1 - math.exp(-dt * 6) else 1
	aimEye = if aimEye then aimEye:Lerp(eyeT, k) else eyeT
	aimLook = if aimLook then aimLook:Lerp(lookT, k) else lookT
	local eye = aimEye
	local ray = RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { character, camera }
	local dir = eye - head.Position
	local hit = workspace:Raycast(head.Position, dir, ray)
	if hit then -- (no Popper in Scriptable: a wall behind the reader would swallow the camera)
		eye = hit.Position - dir.Unit * 0.6
	end
	local want = CFrame.lookAt(eye, aimLook)
	local still = reduced()
	local a = if still then 1 else math.clamp((now - t0) / EASE, 0, 1)
	camera.CFrame = from:Lerp(want, quadOut(a))
	camera.FieldOfView = (savedFov or FOV) + (FOV - (savedFov or FOV)) * quadOut(a)
	local cam = camera.CFrame
	local look = cam.LookVector
	local s, up, f = cam.RightVector, cam.UpVector, -look -- (the plane facing you through the book)
	local tanv = math.tan(math.rad(camera.FieldOfView / 2))
	local heldD = HELD_DEPTH * back
	local s8 = star8()
	local t = tier()
	seeThroughBody(character, entry.book, true)
	local blocks = { pageBlock(entry, "Flip_A1"), pageBlock(entry, "Flip_B1") }
	BookView.blocks = blocks

	-- the pages: each peels off its side's page block on a curve, DELAY after the one before, to its slot
	for kk, id in ORDER do
		local card = cards[id]
		if card then
			local isHover = hover == card.part and not foldT
			local p, roll, size = slotPoint(kk, now, still, isHover)
			local lift = if isHover then 0.35 elseif picked == id then 0.15 else 0
			local at = c + s * p.X + up * p.Y + f * (p.Z + lift) -- (lift: toward you, never toward the book)
			local scale = size * (if isHover and not still then HOVER_SCALE else 1)
			local ak = if still then 1 else math.clamp((now - t0 - (kk - 1) * DELAY) / EASE, 0, 1)
			ak = math.min(ak, folded(now, kk))
			if ak > 0 and not card.out then -- (it peels: a page's whisper on the first, the middle and the last)
				card.out = true
				if kk == 1 or kk == 4 or kk == 7 then
					Kit.sound("paper", nil, 0.15, 1.2)
				end
			end
			if card.fly and ak >= 1 then -- (to its bookmark in 0.22 s, shrinking to 0.35x, then back to its slot in 0.3 s)
				local tag = tags[card.fly.i]
				local u = now - card.fly.t
				if not tag or u >= 0.52 then
					card.fly = nil
				else
					local tagAt = tag.part.Position
					if u < 0.22 then
						local e = quadIn(u / 0.22)
						at = at:Lerp(tagAt, e)
						scale *= 1 - 0.65 * e
					else
						if not card.fly.landed then
							card.fly.landed = true
							BookView.land(tag, id)
						end
						local e = backOut((u - 0.22) / 0.3)
						at = tagAt:Lerp(at, e)
						scale *= 0.35 + 0.65 * e
					end
				end
			end
			local top = CARD.Y / 2 * scale
			local flutter = if still or isHover then 0 else FLUTTER * math.sin(2 * math.pi * (0.5 + 0.03 * kk) * now + kk)
			local block = blocks[(kk - 1) % 2 + 1]
			if ak >= 1 or not block then
				at = clear(at, c, rb, CARD.Magnitude / 2 * scale)
				card.part.Size = CARD * scale
				card.part.CFrame = CFrame.lookAt(at, at - look) * CFrame.Angles(0, 0, roll) -- (square to the camera's plane: no stretch at the frame's edge)
					* CFrame.new(0, top, 0) * CFrame.Angles(flutter, 0, 0) * CFrame.new(0, -top, 0)
			else -- (off the block: straight out of the book's face, over in front of it turning and growing, then to its slot)
				at = clear(at, c, rb, CARD.Magnitude / 2 * scale)
				local goal = CFrame.lookAt(at, at - look) * CFrame.Angles(0, 0, roll)
				local cf, size = BookPath.peel(block, goal, PAGE, CARD * scale, ak, bn, front, up * 0.35)
				card.part.Size = size
				card.part.CFrame = cf
			end
			card.part.LocalTransparencyModifier = if ak <= 0 then 1 else 0 -- (in the block: only the book's own page shows)
			card.gui.Enabled = ak > 0
			setEmit(card, if isHover or picked == id then 0.75 elseif s8 then 0.9 else 0.5, dt)
			-- its sigil's flipbook steps at 12 fps while hovered or picked (shown at T4 always)
			local lively = (isHover or picked == id) and not still
			card.clip.Visible = known(id) and (t >= 4 or isHover or picked == id)
			setCell(card, if lively then 2 + math.floor(now * 12) % 11 else SIGIL_REST) -- (cells 2-12: a sheet's first and last cells are its empty fade in/out)
			card.ring.Rotation = if t >= 3 and not still then (now * 2) % 360 else 0
			if card.stampT then -- (the wax seal stamps in: 1.4 -> 1 in 0.12 s)
				local u = (now - card.stampT) / 0.12
				card.sealScale.Scale = if u < 1 then 1.4 - 0.4 * u else 1
				if u >= 1 then
					card.stampT = nil
				end
			end
		end
	end
	-- the bookmarks: silk out of the top of the spine, each to its small leaf tab hung under the book
	local spine = bookPart:FindFirstChild("GrimSpineHead") :: Attachment?
	local out = if still then 1 else quadOut(math.clamp((now - t0) / 0.35, 0, 1))
	if foldT then
		out = math.min(out, 1 - quadOut(math.clamp((now - foldT) / FOLD_ALL, 0, 1)))
	end
	-- (each ribbon starts where the spine's box meets the gutter and leaves it up and toward you)
	local root0 = spine and spine.WorldPosition
	if root0 then
		root0 += bn * math.max(0, BookPath.front({ bookPart }, bn) - root0:Dot(bn) + 0.04)
	end
	local outDir = (bn + bookPart.CFrame.UpVector * RIB_UP).Unit
	for i, tag in tags do
		local spec = TABS[i]
		local at = BookPath.outFront(c + s * spec[1] + up * spec[2] + f * TAB_OUT, bn, front, TAG.Magnitude / 2)
		local roll = math.rad(spec[3])
		if not still then
			roll += math.rad(2) * math.sin(2 * math.pi * BOB_HZ * 1.3 * now + i * 1.3) -- (a little sway on its silk)
			if tag.kickT then -- (a spell lands: a 10-degree kick, sprung out in 0.35 s)
				local u = (now - tag.kickT) / 0.35
				roll += if u < 1 then math.rad(10) * math.sin(u * 2 * math.pi) * (1 - u) else 0
			end
			if tag.swingT then -- (hovered: a 6-degree swing)
				local u = (now - tag.swingT) / 0.5
				roll += if u < 1 then math.rad(SWING) * math.sin(u * 2 * math.pi) * (1 - u) else 0
			end
			if tag.shakeT then -- (refused: 3 shakes of 0.05 studs in 0.15 s, position only)
				local u = (now - tag.shakeT) / 0.15
				if u < 1 then
					at += s * (0.05 * math.sin(u * 6 * math.pi))
				end
			end
		end
		local hang = TAG.Y / 2
		local rest = CFrame.lookAt(at, at - look) * CFrame.new(0, hang, 0) * CFrame.Angles(0, 0, roll) * CFrame.new(0, -hang, 0) -- (swung about its head, where the silk holds it)
		local cf, size = rest, TAG
		local head = root0 and root0 - bookPart.CFrame.UpVector * (RIB_SPREAD * (i - 1)) -- (each ribbon its own place down the spine)
		if head and out < 1 then -- (it comes out where its ribbon bends clear of the spine, small, and crosses in front)
			local _, _, _, _, bend = BookPath.ribbon(head, outDir, rest * Vector3.new(0, hang - 0.04, 0), up, bn, front, RIB_W)
			cf, size = BookPath.peel(rest - rest.Position + bend, rest, TAG * 0.2, TAG, out, bn, front, Vector3.zero)
		end
		tag.part.Size = size
		tag.part.CFrame = cf
		tag.part.LocalTransparencyModifier = if out <= 0.02 then 1 else 0
		tag.gui.Enabled = out > 0.02
		tag.ribbon.Enabled = root0 ~= nil and out > 0.02
		if head then
			local A0, c0, A1, c1 = BookPath.ribbon(head, outDir, cf * Vector3.new(0, size.Y / 2 - 0.04, 0), up, bn, front, RIB_W)
			-- (a flat Beam spreads along its attachments' Y: turned a quarter about the curve, so the silk shows its face)
			tag.a0.WorldCFrame, tag.a1.WorldCFrame = A0 * FLAT, A1 * FLAT
			tag.ribbon.CurveSize0, tag.ribbon.CurveSize1 = c0 * RIB_SAG, c1 * RIB_SAG
		end
	end
	-- the held page: right of the book, risen from the book's pages, turning over when it changes side
	if held then
		local at = onScreen(cam, HELD_X, HELD_Y, heldD, tanv, aspect)
		if not still then
			at += Vector3.yAxis * (BOB / 2 * math.sin(2 * math.pi * BOB_HZ * now))
			local rise = math.clamp((now - t0) / 0.5, 0, 1)
			if foldT then
				rise = math.min(rise, 1 - inOut(math.clamp((now - foldT) / FOLD_ALL, 0, 1)))
			end
			if rise < 1 then
				at = page.WorldPosition:Lerp(at, quadOut(rise))
			end
		end
		at = clear(at, c, rb, HELD.Magnitude / 2)
		local cf = CFrame.lookAt(at, at - look) * CFrame.Angles(0, math.rad(HELD_YAW), math.rad(HELD_ROLL))
		if heldTurn then -- (about its spine edge, the book's side: 0 -> 90 degrees in 0.12 s, the other side, 90 -> 0)
			local u = (now - heldTurn.t) / 0.12
			local ang = 0
			if u < 1 then
				ang = 90 * (1 - math.cos(u * math.pi / 2))
			else
				if not heldTurn.swapped then
					heldTurn.swapped = true
					heldSide = heldTurn.side
					held.A.Visible, held.B.Visible = heldSide == "A", heldSide == "B"
				end
				local v = u - 1
				if v >= 1 then
					heldTurn = nil
				else
					ang = 90 * (1 - math.sin(v * math.pi / 2))
				end
			end
			cf = cf * CFrame.new(HELD.X / 2, 0, 0) * CFrame.Angles(0, math.rad(ang), 0) * CFrame.new(-HELD.X / 2, 0, 0)
		end
		held.part.CFrame = cf
		if picked and not still then -- (the picked spell's own flipbook, live in its sigil: cells 1-14 at 30 fps)
			local n2 = 1 + math.floor(now * 30) % 14
			if held.cell ~= n2 then
				held.cell = n2
				held.flip.Position = UDim2.fromScale(-(n2 % 4), -(n2 // 4))
			end
		end
		held.ring.Rotation = if t >= 3 and not still then (now * 2) % 360 else 0
		local u = now - noteAt -- (the margin note: inked in over 0.25 s, gone after 4 s)
		held.note.TextTransparency = if u < 0.25 then 1 - u / 0.25 elseif u < 4 then 0 elseif u < 4.5 then (u - 4) / 0.5 else 1
	end
	if glow then
		glow.part.CFrame = CFrame.new(c)
		glow.at.WorldPosition = c - Vector3.yAxis * (rb * 0.6)
	end
	-- what the mouse is over (nothing while folding)
	local m = UserInputService:GetMouseLocation()
	local mray = camera:ViewportPointToRay(m.X, m.Y)
	local pick = RaycastParams.new()
	pick.FilterType, pick.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { folder }
	local over = if foldT then nil else workspace:Raycast(mray.Origin, mray.Direction * 40, pick)
	hover = over and over.Instance
	local thing = nil
	for _, cd in cards do
		if cd.part == hover then
			thing = cd
		end
	end
	for _, tg in tags do
		if tg.part == hover then
			thing = tg
		end
	end
	if thing ~= hoverThing then
		hoverThing = thing
		if thing and now - hoverSoundAt >= 0.08 then -- (critic: never stacked, 0.08 s apart at least)
			hoverSoundAt = now
			if thing.i then
				thing.swingT = now
				Kit.sound("cloth", nil, 0.2, 1)
			else
				Kit.sound("paper", nil, 0.25, 1.05 + math.random() * 0.15)
			end
		end
	end
end
----- picking and slotting -----
local function cardOf(part: Instance?): any
	for _, c in cards do
		if c.part == part then
			return c
		end
	end
	return nil
end
local function tagOf(part: Instance?): any
	for _, s in tags do
		if s.part == part then
			return s
		end
	end
	return nil
end

-- a spell lands on its bookmark: the strip's kick and burst, the page's wax stamp, the spell's own impact take
function BookView.land(tag, id: string?)
	tag.kickT = os.clock()
	Kit.sound("bk_cut", nil, 0.6, 1)
	Kit.sound("paper", nil, 0.3, 0.8)
	if id and IMPACT[id] then
		Kit.sound(IMPACT[id], nil, 0.3, 1)
	end
	if id and cards[id] then
		cards[id].stampT = os.clock()
	end
	local tex = id and G.VFX[G.VFX_NAME[id]]
	if tex and not reduced() then
		tag.pop.Texture = "rbxassetid://" .. tex[tier()]
		tag.pop:Emit(1)
	end
end

local function setPicked(id: string?)
	local was = picked
	picked = id
	if Weave.setPicked then
		Weave.setPicked(id)
	end
	if id then
		turnTo("A")
	elseif was then
		turnTo("B")
	end
	drawAll()
end

-- slot i: the picked spell (empty: clear it). The server decides (fight, Wall, down, rate): its word is the margin note
local function slot(i: number, empty: boolean)
	if busy or not reading or not Weave.setSlot then
		return
	end
	local id = if empty then nil else picked
	if not empty and not id then
		Hud.note("Click a page first.")
		return
	end
	busy = true
	local ok = Weave.setSlot(i, id)
	busy = false
	if not reading then
		return
	end
	local tag = tags[i]
	if ok then
		if id then
			if cards[id] and not reduced() then
				cards[id].fly = { t = os.clock(), i = i }
			elseif tag then
				BookView.land(tag, id)
			end
		else
			Kit.sound("paper", nil, 0.3, 0.7)
		end
		drawAll()
	else -- (refused: the server's word is in the margin; the strip shakes and the spell fizzles)
		Kit.sound("x_fizzle", nil, 0.4, 1)
		if tag then
			tag.shakeT = os.clock()
		end
	end
end
function BookView.slotKey(i: number)
	task.spawn(slot, i, false)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not reading or processed or UserInputService:GetFocusedTextBox() then
		return
	end
	local k = Keybinds.slotOf(input.KeyCode)
	if k then
		BookView.slotKey(k)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		local c, s = cardOf(hover), tagOf(hover)
		if c and known(c.id) then
			setPicked(if picked == c.id then nil else c.id)
		elseif s then
			task.spawn(slot, s.i, false)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		local s = tagOf(hover)
		if s then
			task.spawn(slot, s.i, true)
		elseif held and hover == held.part and picked then
			setPicked(nil)
		end
	end
end)

----- open and close (Menu) -----
-- (critic F5) the 2D chrome in other colours steps aside while you read: Menu and DevPanel add theirs here
BookView.chrome = {} :: { GuiObject }
local chromeWas: { [GuiObject]: boolean } = {}
local bloomWas: number? = nil
local BLOOM_CAP = 0.15 -- (critic A3: the bloom smeared the lit pages; put back on close)
-- false when the camera is not the player's own (a dev panel or a cut scene holds it): the book does not open
function BookView.open(): boolean
	local camera = workspace.CurrentCamera
	if reading or camera.CameraType ~= Enum.CameraType.Custom then
		return false
	end
	reading = true
	foldT, foldDone = nil, nil
	local list = table.clone(BookView.chrome)
	table.insert(list, Hud.gui:FindFirstChild("Rood")) -- (the key bar: the bookmarks say what is on each slot key)
	local dev = player:FindFirstChildOfClass("PlayerGui") and player.PlayerGui:FindFirstChild("DemoDev")
	for _, b in if dev then dev:GetChildren() else {} do
		if b:IsA("TextButton") and string.sub(b.Text, 1, 3) == "DEV" then
			table.insert(list, b)
		end
	end
	for _, g in list do
		if g.Parent and chromeWas[g] == nil then
			chromeWas[g] = g.Visible
			g.Visible = false
		end
	end
	local bloom = game:GetService("Lighting"):FindFirstChildOfClass("BloomEffect")
	if bloom and bloom.Intensity > BLOOM_CAP then
		bloomWas = bloom.Intensity
		bloom.Intensity = BLOOM_CAP
	end
	picked, hover, hoverThing, heldTurn, heldSide = nil, nil, nil, nil, "B"
	-- (saved without CameraRig's toe-in/shake turn: put back with it, every read swung the view 4 degrees)
	saved, from, t0 = camera.CFrame * CameraRig.addedTurn():Inverse(), camera.CFrame, os.clock()
	savedFov = camera.FieldOfView
	aimEye, aimLook, lastStep = nil, nil, nil
	camera.CameraType = Enum.CameraType.Scriptable
	ensureFolder().Parent = camera
	for _, c in cards do
		c.out, c.fly, c.stampT = nil, nil, nil
	end
	for _, s in tags do
		s.kickT, s.shakeT, s.swingT = nil, nil, nil
	end
	if view then
		BookView.onView(view) -- (the last word until the refresh Menu starts comes back)
	end
	if held then
		held.A.Visible, held.B.Visible = false, true
		held.gui.Enabled = true
		held.note.TextTransparency, noteAt = 1, -math.huge
	end
	local standard = Hud.gui:FindFirstChild("Standard") -- (the health standard sits where the held page is: off while reading; any hurt closes the book)
	if standard then
		standard.Visible = false
	end
	Kit.sound("bk_summon", nil, 0.7, 1)
	Kit.sound("paper", nil, 0.4, 0.9)
	if star8() then
		Kit.sound("bk_flourish_t4", nil, 0.5, 1)
	end
	-- (run right after the book is posed, in GrimGuard: on RenderStepped the pages started from where the book was a
	-- frame before, 0.35-0.41 studs off the block while it rose to the chest, measured 12-07)
	Grimoire.afterPose = step
	hook = { Disconnect = function()
		if Grimoire.afterPose == step then
			Grimoire.afterPose = nil
		end
	end }
	step()
	return true
end

-- at once, in the same call (a death, a new body, the hall or a Wall may set their own camera the next frame)
function BookView.close()
	if not reading then
		return
	end
	reading = false
	foldT, foldDone = nil, nil
	if hook then
		hook:Disconnect()
		hook = nil
	end
	for g, was in chromeWas do
		if g.Parent then
			g.Visible = was
		end
	end
	table.clear(chromeWas)
	local bloom = game:GetService("Lighting"):FindFirstChildOfClass("BloomEffect")
	if bloom and bloomWas then
		bloom.Intensity = bloomWas
	end
	bloomWas = nil
	if folder then
		folder.Parent = nil
	end
	if held then
		held.gui.Enabled = false
	end
	heldTurn = nil
	if glow then
		glow.halo.Enabled = false
		glow.halo:Clear()
	end
	for _, c in cards do
		c.fly, c.out = nil, nil
	end
	for leaf, was in leafWas do
		leaf.Transparency = was
	end
	table.clear(leafWas)
	seeThroughBody(player.Character, nil, false)
	picked, hover, hoverThing = nil, nil, nil
	if Weave.setPicked then
		Weave.setPicked(nil)
	end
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
	saved, savedFov = nil, nil
	local standard = Hud.gui:FindFirstChild("Standard")
	if standard then
		standard.Visible = true
	end
	Kit.sound("bk_stow", nil, 0.7, 1)
	assert(camera.CameraType ~= Enum.CameraType.Scriptable, "[BookView] the camera is the player's again")
end

-- L (or Esc): the pages fold back into the block on their own path, reversed, then done() (Menu's close). Any other
-- close (a blow, a death, M, a Wall) is close() at once; a fold in flight is dropped with it
function BookView.fold(done: () -> ())
	if not reading then
		return
	end
	if foldT or reduced() then
		if not foldT then
			done()
		end
		return
	end
	foldT, foldDone = os.clock(), done
	picked, hover, hoverThing = nil, nil, nil
	Kit.sound("paper", nil, 0.35, 0.8)
end

function BookView.isOpen(): boolean
	return reading
end
-- (tests) the parts out now: 7 pages, 9 bookmarks, the held page
function BookView.parts(): { BasePart }
	local out = {}
	for _, c in cards do
		table.insert(out, c.part)
	end
	for _, s in tags do
		table.insert(out, s.part)
	end
	if held then
		table.insert(out, held.part)
	end
	return out
end
-- (tests) the held page's side and its gui
function BookView.heldState(): any
	return held and { side = heldSide, gui = held.gui, note = held.note.Text } or nil
end

do -- self-check: clear() puts a page on the sphere's skin, and leaves a far one where it is
	local at = clear(Vector3.new(0.1, 0, 0), Vector3.zero, 2, 1)
	assert(math.abs(at.Magnitude - (3 + MARGIN)) < 1e-6 and clear(Vector3.new(9, 0, 0), Vector3.zero, 2, 1) == Vector3.new(9, 0, 0), "[BookView] clear")
end
do -- self-check (v3, as scratchpad bv3/layout.py): at 16:9, 16:10, 21:9 and a square test window, FOV 50, over 10 s of bob
	-- and roll, every page at hover size, every bookmark at its worst swing, the held page with its bob and the book: all
	-- in the frame, no two overlapping (a bookmark may hang over the book: its ribbon does)
	local tanv = math.tan(math.rad(FOV / 2))
	local function box(w: number, h: number, r: number): (number, number)
		return w * math.cos(r) + h * math.sin(r), h * math.cos(r) + w * math.sin(r)
	end
	local function apart(a, b): boolean
		return math.max(a[1] - b[3], b[1] - a[3], a[2] - b[4], b[2] - a[4]) > 0
	end
	local function inside(r): boolean
		return r[1] >= -0.98 and r[3] <= 0.98 and r[2] >= -0.98 and r[4] <= 0.98
	end
	for _, aspect in { 16 / 9, 16 / 10, 21 / 9, 545 / 561 } do
		local k = math.max(1, (16 / 9) / aspect)
		local d = DIST * k
		local bx, by = BOOK_X * d * tanv * aspect, BOOK_Y * d * tanv
		local function proj(x: number, y: number, z: number, hw: number, hh: number)
			local dep = d - z
			local sx, sy = (bx + x) / (dep * tanv * aspect), (by + y) / (dep * tanv)
			return { sx - hw / (dep * tanv * aspect), sy - hh / (dep * tanv), sx + hw / (dep * tanv * aspect), sy + hh / (dep * tanv) }
		end
		local hd = HELD_DEPTH * k
		local hw, hh = box(HELD.X / 2, HELD.Y / 2, math.rad(math.abs(HELD_ROLL)))
		local fixed = { { HELD_X - hw / (hd * tanv * aspect), HELD_Y - (hh + BOB / 2) / (hd * tanv), HELD_X + hw / (hd * tanv * aspect), HELD_Y + (hh + BOB / 2) / (hd * tanv) } }
		local book = proj(0, 0.1, 0, 0.7, 1.25)
		assert(inside(fixed[1]) and inside(book) and apart(fixed[1], book), "[BookView] the held page or the book leaves its place at " .. aspect)
		for i, spec in TABS do
			local w, h = box(TAG.X / 2 * HOVER_SCALE, TAG.Y / 2 * HOVER_SCALE, math.rad(math.abs(spec[3]) + SWING + 12))
			local r = proj(spec[1], spec[2], TAB_OUT, w, h)
			assert(inside(r), "[BookView] a bookmark leaves the frame at " .. aspect)
			for _, o in fixed do
				assert(apart(r, o), "[BookView] two bookmarks (or one and the held page) overlap at " .. aspect)
			end
			table.insert(fixed, r)
		end
		table.insert(fixed, book)
		for t = 0, 10, 1 / 30 do
			local rects = {}
			for n = 1, #SLOTS do
				local p, _, size = slotPoint(n, t, false, false)
				local w, h = box(CARD.X / 2 * size * HOVER_SCALE, CARD.Y / 2 * size * HOVER_SCALE, math.rad(math.abs(SLOTS[n][4])) + ROLL)
				local r = proj(p.X, p.Y, p.Z, w, h)
				assert(inside(r), "[BookView] a page leaves the frame at " .. aspect)
				for _, o in rects do
					assert(apart(r, o), "[BookView] two pages overlap at " .. aspect)
				end
				for _, o in fixed do
					assert(apart(r, o), "[BookView] a page meets a bookmark, the held page or the book at " .. aspect)
				end
				table.insert(rects, r)
			end
		end
	end
	assert(#ORDER == #SLOTS and rootOf(ORDER[1]) == "ember" and rootOf(ORDER[4]) == "mixed" and rootOf(ORDER[7]) == "sun", "[BookView] Ember left, mixed top, Sun right")
end

return BookView
