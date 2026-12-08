--!nonstrict
-- Weave (client; p5_spec 3, 5.4): the magic path's hands and eyes. Z X C V cast the Weave bank's spells (Rood shows it,
-- Tab turns to it; Thornwork forwards the keys here), the windup and flight are drawn on every screen (Fx "Weave"), the
-- Hearth ring flares under you on each cast, a Glintstep moves your own body, a dazzle veils your screen. The Grimoire
-- (a tab on the Ember Core page): your spells, Z X C V slots, Study and the Codex. The server decides everything
-- (ServerScriptService.Demo.Weave); Insight comes by event and by Request "Grimoire", never by attribute.
-- Container: StarterPlayer.StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local Shared = require(Demo:WaitForChild("Weave"))
local DemoConfig = require(Demo:WaitForChild("DemoConfig"))

local modules = script.Parent
local Kit = require(modules.Kit)
local Ui = Kit.Ui
local State = require(modules.State)
local Hud = require(modules.Hud)
local Controller = require(modules.Controller)
local CameraRig = require(modules.CameraRig)
local Rood = require(modules.Rood)
local Thornwork = require(modules.Thornwork)
local Card = require(modules.Card)
local Cloth = require(modules.Cloth)

local Weave = {}
local player = Players.LocalPlayer
local N = Shared.N
local FLAT = Vector3.new(1, 0, 1)

local ICON = "rbxassetid://95825501615687" -- (the empty bloom lancet, tinted gold: spell glass is not drawn yet)

-- the server's last word on each spell: Insight and Studied (Request "Grimoire", then the events)
local insight: { [string]: number } = {}
local studied: { [string]: boolean } = {}
local ready: { [string]: number } = {} -- (the client's own rest clock: the server checks again)

function Weave.slots(): { string }
	local kit = player:GetAttribute("InTrial") and player:GetAttribute("WallKit") -- (a magic Wall's kit, p5_spec 7.1, 7.2)
	return if typeof(kit) == "string" then string.split(kit, " ") else Shared.slotsOf(player)
end

-- the spell in slot k of the Weave bar, or nil
function Weave.slotDef(k: number): any
	local id = Weave.slots()[k]
	return id and Shared.BY[id]
end

local function costOf(row: any): number
	return row.ember * (if Shared.steady(insight[row.id], player:GetAttribute("InTrial")) then 1 else N.unsteady)
end

Rood.weaveSlot = function(k: number)
	local row = Weave.slotDef(k)
	if not row then
		return nil, nil, 0, 0, 0
	end
	return row.name, ICON, math.max(0, (ready[row.id] or 0) - os.clock()), player:GetAttribute("Ember") or 0, costOf(row)
end

----- drawing: DemoClient.WeaveFx (vfx_spec 3.1: the tells, the tiered flourish, the sounds) -----
local WeaveFx = require(modules.WeaveFx)
local Grimoire = require(modules.Grimoire) -- (the book: its tracks, flourish and foley; the server refuses a cast without it)

-- your screen goes white for a moment (a dazzle that found your eyes)
local veilGui = Ui.screen("DemoWeaveVeil", 30)
local veil = Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Parent = veilGui })
local function veilFor(secs: number)
	veil.BackgroundTransparency = 0.15
	Kit.tween(veil, secs, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
end

-- (SA6) a ray's live aim on every screen: a line from the caster along Fight.AimDir each frame, faint while it can still
-- turn, solid for the commit beat (the last AIM_COMMIT s before Fight.CastUntil, on the synced time()). The same line at
-- every tier: a higher tier is a cooler look, never a clearer or vaguer tell
local AIM_COMMIT = 0.25 -- (the server's Weave.AIM_COMMIT, owner call SA-A; SA-J (b) 2026-12-06)
local aimLines: { [Instance]: BasePart } = setmetatable({}, { __mode = "k" }) :: any
local function aimLine(character: Model, id: string, windup: number)
	local row = Shared.BY[id]
	local fight = character:FindFirstChild("Fight")
	if not row or row.form ~= "ray" or not fight then
		return
	end
	if aimLines[character] then
		aimLines[character]:Destroy()
	end
	local line = Instance.new("Part")
	line.Name = "DemoAimLine"
	line.Anchored, line.CanCollide, line.CanQuery, line.CanTouch, line.CastShadow = true, false, false, false, false
	line.Material = Enum.Material.Neon
	line.Color = WeaveFx.colorOf and WeaveFx.colorOf(id) or Color3.fromRGB(255, 200, 120)
	line.Transparency = 1
	line.Parent = workspace.CurrentCamera
	aimLines[character] = line
	local untilT = time() + windup -- (till Fight.CastUntil arrives)
	local conn
	conn = game:GetService("RunService").RenderStepped:Connect(function()
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local dir = fight:GetAttribute("AimDir")
		local ends = fight:GetAttribute("CastUntil")
		local t = time()
		local stop = if typeof(ends) == "number" and ends > untilT - windup then ends else untilT
		if not root or not line.Parent or t > stop or aimLines[character] ~= line then
			conn:Disconnect()
			line:Destroy()
			return
		end
		if typeof(dir) ~= "Vector3" or dir.Magnitude < 0.5 then
			line.Transparency = 1
			return
		end
		local solid = t >= stop - AIM_COMMIT
		local from = root.Position + Vector3.new(0, 1.1, 0)
		local w = if solid then 0.35 else 0.15
		line.Size = Vector3.new(w, w, row.reach)
		line.CFrame = CFrame.lookAlong(from + dir.Unit * row.reach / 2, dir.Unit)
		line.Transparency = if solid then 0.05 else 0.6
	end)
end

-- (SA6) your lock-on goes to the server on the timeline (Cmd 9): it aims your spells at it
if DemoConfig.SA then
	local sentLock: Model? = nil
	game:GetService("RunService").PreSimulation:Connect(function()
		if CameraRig.lockTarget ~= sentLock then
			sentLock = CameraRig.lockTarget
			State.combat("Lock", sentLock ~= nil)
		end
	end)
end

-- Fx "Weave": (character, id, what, ...) for everyone; (character, "blink", to) and (character, "veil", secs) for you
State.fxHandlers.Weave = function(character, id, what, a, b, c)
	if typeof(character) ~= "Instance" then
		return
	end
	if id == "blink" and character == player.Character and typeof(what) == "Vector3" then
		Grimoire.onBlink()
		local _, _, root = Controller.body()
		if root and not DemoConfig.SA then -- (SA: Glintstep is moved by the server, Weave FORM.step; a write here is rolled back)
			local look = root.CFrame.LookVector * FLAT
			root.CFrame = CFrame.lookAt(what, what + (if look.Magnitude > 0.1 then look else Vector3.zAxis))
			root.AssemblyLinearVelocity = Vector3.zero
		end
		return
	elseif id == "veil" then
		if character == player.Character and typeof(what) == "number" then
			veilFor(what)
		end
		return
	end
	if typeof(id) == "string" and typeof(what) == "string" then
		Grimoire.onWeave(character, id, what, a, b, c)
	end
	if what == "tell" then
		WeaveFx.tell(character, id, if typeof(b) == "number" then b else nil, character == player.Character)
		-- (owner 12-07 A2) the top of the ladder round the caster; Grasped (Insight 100) is known only for your own spells
		WeaveFx.aura(character, id, character == player.Character and (insight[id] or 0) >= 100)
		if DemoConfig.SA and typeof(b) == "number" then
			aimLine(character, id, b)
		end
	elseif what == "release" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		WeaveFx.release(character, id, a, b, tonumber(c) or 0)
	elseif what == "react" and typeof(a) == "string" and typeof(b) == "Vector3" then
		WeaveFx.react(character, id, a, b)
	elseif what == "lost" then
		WeaveFx.lost(character) -- (a misfire looks and sounds the same)
		if aimLines[character] then
			aimLines[character]:Destroy() -- (SA6: the aim line goes with the spell)
		end
	elseif what == "bind" and typeof(a) == "Instance" and typeof(b) == "number" then
		WeaveFx.bind(character, id, a, b)
	elseif what == "cut" and typeof(a) == "Instance" then
		WeaveFx.cut(a)
	end
end

State.fxHandlers.Insight = function(id: string, n: number)
	if Shared.BY[id] and typeof(n) == "number" then
		insight[id] = n
		if Weave.onChange then
			Weave.onChange()
		end
	end
end
State.fxHandlers.Grasped = function(id: string)
	local row = Shared.BY[id]
	if row then
		insight[id] = 100
		Kit.sound("u_grasped", nil, 0.6, 1) -- (a warm bell, yours only)
		Hud.note(row.name .. " is Grasped.")
	end
end
State.fxHandlers.Codex = function(key: string)
	local a, b = string.match(key, "^(%a+)_(%a+)$")
	local name = a and Shared.REACT[a] and Shared.REACT[a][b]
	if name then
		Hud.note("New in your Codex: " .. Shared.REACT_NAME[name] .. ".")
	end
end

----- casting (Z X C V with the Weave bank up) -----
local castN = 0 -- (this client's cast number: a ray's release aim names it)
Thornwork.weaveCast = function(k: number)
	local character, _, root = Controller.body()
	local row = Weave.slotDef(k)
	if not character or not root or not row or character:GetAttribute("Sheathed") then
		Kit.sound("u_click", nil, 0.6, 1)
		return
	end
	if not Grimoire.equipped() then -- (the server refuses it too: Weave.cast)
		Kit.sound("u_click", nil, 0.6, 1)
		Hud.note(`Your grimoire is put away. {require(Demo:WaitForChild("Keybinds")).label("Grimoire")} to take it out.`)
		return
	end
	if not Controller.canAct() or os.clock() < (ready[row.id] or 0) then
		Kit.sound("u_click", nil, 0.6, 1)
		return
	end
	if not DemoConfig.LINE.afford(player, costOf(row)) then
		Kit.sound("u_click", nil, 0.6, 1)
		if Hud.emberShort then
			Hud.emberShort()
		end
		return
	end
	ready[row.id] = os.clock() + (row.rest or 0)
	local aim = Controller.aimPoint()
	Controller.stopBlock()
	castN += 1
	local n = castN
	State.combat("Weave", row.id, aim, n)
	if row.form == "ray" then
		-- a ray re-aims at its release (owner call H): your cursor, or your locked target, sent just before it (the server
		-- fires on time with whatever aim came in, and keeps it within Shared.N.aimCone of this press)
		task.delay(math.max(0, row.windup - Shared.N.aimEarly), function()
			if n == castN and character.Parent and not character:GetAttribute("Downed") then
				State.combat("WeaveAim", n, Controller.aimPoint())
			end
		end)
	end
	local length = math.max(0.4, row.windup + 0.25)
	Controller.begin("spell", length, row.windup + 0.04, nil)
	local facing = (aim - root.Position) * FLAT
	if facing.Magnitude > 0.1 then
		CameraRig.faceOverride = facing
	end
	WeaveFx.hearth(character, row.id, row.windup)
	Rood.used(k)
end

----- The Grimoire (3.2): a tab on the Ember Core page -----
-- (owner 12-07: no bright white UI) a dark parchment page in the grimoire's palette (BookView), bone ink on it
local PAGE = Color3.fromRGB(58, 46, 32) -- dark parchment
local INK = Color3.fromRGB(214, 196, 160) -- bone ink
local FAINT = Color3.fromRGB(176, 156, 120)
Weave.INK = INK
-- (owner 12-07 v3) the M page's spells are leaves of the book, not cards: BookView's palette (it requires this module)
local GOLD_LEAF, WAX = Color3.fromRGB(208, 176, 112), Color3.fromRGB(104, 36, 30)
local PARCH_LIGHT, PARCH_MID, IRON = Color3.fromRGB(174, 142, 95), Color3.fromRGB(160, 128, 80), Color3.fromRGB(34, 24, 16)
local LOCKED_LEAF = Color3.fromRGB(70, 60, 48) -- (a leaf not yours yet: dark, bone ink on it)
local LEAF_INK = { ember = Color3.fromRGB(122, 40, 20), sun = Color3.fromRGB(128, 92, 24), thorn = Color3.fromRGB(64, 58, 32) }

-- WCAG 2 contrast ratio of two colours (0.1: Color3 has no contrast method here)
local function lum(c: Color3): number
	local function ch(v: number): number
		return if v <= 0.03928 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * ch(c.R) + 0.7152 * ch(c.G) + 0.0722 * ch(c.B)
end
function Weave.contrast(a: Color3, b: Color3): number
	local la, lb = lum(a), lum(b)
	return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
end
assert(Weave.contrast(INK, PAGE) >= 4.5 and Weave.contrast(FAINT, PAGE) >= 4.5, "[Weave] Grimoire ink on the page is under 4.5")
assert(Weave.contrast(IRON, PARCH_MID) >= 4.5 and Weave.contrast(INK, LOCKED_LEAF) >= 4.5, "[Weave] iron ink on a leaf is under 4.5")

function Weave.grimoirePage(parent: GuiObject)
	local page = Ui.make("Frame", { Name = "Grimoire", Size = UDim2.new(1, -48, 0, 410), Position = UDim2.fromOffset(24, 92), BackgroundColor3 = PAGE, BorderSizePixel = 0, Visible = false, ZIndex = 5, Parent = parent }, { Ui.corner(6) })
	local function words(props)
		props.BackgroundTransparency, props.ZIndex, props.Parent = 1, 6, props.Parent or page
		props.Font = props.Font or Enum.Font.Merriweather
		props.TextColor3 = props.TextColor3 or INK
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		return Ui.make("TextLabel", props)
	end
	words({ Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 4), Text = "Grimoire", Font = Enum.Font.Fondamento, TextSize = 22, TextColor3 = GOLD_LEAF, TextXAlignment = Enum.TextXAlignment.Center })
	-- an inked word you can press: no box, a gold underline when it is the chosen one
	local function inked(parentTo: GuiObject, text: string, props)
		props.Text, props.BackgroundTransparency, props.AutoButtonColor, props.Parent = text, 1, false, parentTo
		props.Font, props.TextColor3, props.TextSize = Enum.Font.Merriweather, INK, props.TextSize or 16
		local b = Ui.make("TextButton", props)
		Ui.make("Frame", { Name = "Rule", Size = UDim2.new(0.7, 0, 0, 2), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), BackgroundColor3 = GOLD_LEAF, BorderSizePixel = 0, Visible = false, ZIndex = (props.ZIndex or 7) + 1, Parent = b })
		return b
	end
	local shelf = Ui.make("ScrollingFrame", { Name = "Shelf", Size = UDim2.new(1, -264, 0, 330), Position = UDim2.fromOffset(8, 34), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 5, ScrollBarImageColor3 = INK,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 6, Parent = page })
	local LEAF_W, LEAF_H = 112, 150 -- (the leaf's 0.75)
	Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(LEAF_W, LEAF_H), CellPadding = UDim2.fromOffset(10, 14), SortOrder = Enum.SortOrder.LayoutOrder, Parent = shelf })
	Ui.make("UIPadding", { PaddingTop = UDim.new(0, 16), Parent = shelf })
	local side = Ui.make("Frame", { Size = UDim2.fromOffset(240, 346), Position = UDim2.new(1, -248, 0, 34), BackgroundTransparency = 1, ZIndex = 6, Parent = page })
	local status = words({ Size = UDim2.new(1, -16, 0, 20), Position = UDim2.new(0, 8, 1, -24), TextSize = 16, Text = "", TextXAlignment = Enum.TextXAlignment.Center })
	-- the server's word: this page's line, and the 3D book's margin note (BookView: refusals in wax)
	local function say(text: string, refused: boolean?)
		status.Text = text
		if Weave.onStatus then
			Weave.onStatus(text, refused)
		end
	end
	local pickedLine = words({ Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 0), TextSize = 16, TextScaled = true, Text = "Pick a spell.", Parent = side })
	local picked: string? = nil
	local view: any = nil
	local showPicked: (() -> ())? = nil

	-- the 9 slots: put a spell there (nil: empty it). The one way to the server's SetWeave (the 3D book, BookView, too)
	local Keybinds = require(Demo:WaitForChild("Keybinds"))
	local KEYS = {}
	for i = 1, Keybinds.SLOTS do
		KEYS[i] = Keybinds.label("Slot" .. i)
	end
	local keyButtons = {}
	Weave.setSlot = function(i: number, id: string?): boolean
		local r = State.request("SetWeave", { slot = i, id = id })
		local key = Keybinds.label("Slot" .. i)
		local ok = r ~= nil and r.ok == true
		say(if ok then (if id and Shared.BY[id] then `{Shared.BY[id].name} on {key}.` else `{key} is empty.`) else (r and r.why or "Not now."), not ok)
		return ok
	end
	Weave.setPicked = function(id: string?)
		picked = id
		if showPicked then
			showPicked()
		end
	end
	for i, key in KEYS do
		local b = inked(side, key, { Name = "Slot_" .. i, Size = UDim2.fromOffset(24, 30), Position = UDim2.fromOffset((i - 1) * 26 + 3, 20), TextSize = 17, ZIndex = 7 })
		keyButtons[i] = b
		b.Activated:Connect(function()
			Weave.setSlot(i, picked)
		end)
	end
	Keybinds.changed.Event:Connect(function()
		for i, b in keyButtons do
			b.Text = Keybinds.label("Slot" .. i)
		end
	end)
	-- Study: a root, a form, up to two truths
	-- (critic r5 2) the sentence starts filled, Sun / Mote / Focus, so its blanks are words you change, never empty lines
	local study = { roots = { "sun" }, form = "mote" :: string?, truths = { "focus" } }
	local choice = {}
	local function chip(text: string, x: number, y: number, on: () -> ())
		local b = inked(side, text, { Size = UDim2.fromOffset(74, 26), Position = UDim2.fromOffset(x, y), ZIndex = 7 })
		b.Activated:Connect(on)
		table.insert(choice, { b = b, text = text })
		return b
	end
	words({ Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 58), Text = "Study it: root, form, truths", TextSize = 16, Parent = side })
	local function toggle(list: { string }, v: string)
		local at = table.find(list, v)
		if at then
			table.remove(list, at)
		elseif #list < 2 then
			table.insert(list, v)
		end
	end
	local redrawStudy
	for i, r in { "ember", "sun" } do -- (no Thorn: magicians hold no thorn bank)
		chip(Shared.ROOT_NAME[r], (i - 1) * 80, 78, function()
			toggle(study.roots, r)
			redrawStudy()
		end)
	end
	for i, f in Shared.FORMS do
		chip(string.upper(string.sub(f, 1, 1)) .. string.sub(f, 2), ((i - 1) % 3) * 80, 108 + (i - 1) // 3 * 30, function()
			study.form = if study.form == f then nil else f
			redrawStudy()
		end)
	end
	for i, t in Shared.TRUTHS do
		chip(string.upper(string.sub(t, 1, 1)) .. string.sub(t, 2), (i - 1) * 80, 168, function()
			toggle(study.truths, t)
			redrawStudy()
		end)
	end
	redrawStudy = function()
		for _, c in choice do
			local k = string.lower(c.text)
			local on = table.find(study.roots, k) or study.form == k or table.find(study.truths, k)
			c.b.TextTransparency = if on then 0 else 0.45
			c.b.Rule.Visible = on ~= nil and on ~= false
		end
	end
	-- (the 3D book's held page studies through these: the same choice, the same request)
	Weave.study = study
	Weave.redrawStudy = function() -- (the book's Study sentence writes Weave.study, then this)
		redrawStudy()
	end
	Weave.studyToggle = function(kind: string, v: string)
		if kind == "root" then
			toggle(study.roots, v)
		elseif kind == "form" then
			study.form = if study.form == v then nil else v
		else
			toggle(study.truths, v)
		end
		redrawStudy()
	end
	local studyButton = inked(side, "Study", { Size = UDim2.fromOffset(120, 30), Position = UDim2.fromOffset(60, 200), Font = Enum.Font.Fondamento, TextSize = 20, ZIndex = 7 })
	studyButton.Font, studyButton.TextColor3 = Enum.Font.Fondamento, GOLD_LEAF
	Weave.studyNow = function()
		if not picked then
			say("Pick a spell first.", true)
			return
		end
		local r = State.request("Study", { id = picked, roots = study.roots, form = study.form, truths = study.truths })
		if r and r.ok then
			studied[picked] = true
			insight[picked] = r.insight or insight[picked]
		end
		local said = if r and r.ok then "Right. You see how it is woven." elseif r and r.why == "Not quite. Study it again later." then "Not quite. Study it again in 5 minutes." else (r and r.why or "Not now.")
		if Weave.onChange then
			Weave.onChange()
		end
		say(said, not (r and r.ok)) -- (after the refresh: the reply is what you read)
	end
	studyButton.Activated:Connect(Weave.studyNow)
	-- the Codex: 8 rows in two columns of 4 (owner 12-07: one column ran off the page), a found one with its date, an
	-- unfound one its two roots and "?"
	local codexLines = {}
	for i, key in Shared.CODEX do
		codexLines[key] = words({ Size = UDim2.fromOffset(116, 18), Position = UDim2.fromOffset(((i - 1) // 4) * 122, 240 + ((i - 1) % 4) * 20), TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = FAINT, Parent = side })
	end

	local function refresh()
		-- (ask first, then clear and fill with no yield between: two refreshes at once, a Study reply and its Insight event, doubled the cards)
		view = State.request("Grimoire") or { ok = false }
		for _, c in shelf:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		if not view.ok then
			say("The Weave is the lantern's.")
			return
		end
		Weave.lastView = view
		for id, n in view.insight do
			insight[id] = n
		end
		for id in view.studied do
			studied[id] = true
		end
		local realm = Shared.realm(player)
		showPicked = function()
			local row = picked and Shared.BY[picked]
			pickedLine.Text = if row then `Picked: {row.name}` .. (if view.seen[row.id] then "" else " (not seen at work yet)") else "Pick a spell."
			local slots = Weave.slots()
			for i, b in keyButtons do
				b.Rule.Visible = picked ~= nil and slots[i] == picked
			end
			for _, leaf in shelf:GetChildren() do
				local ribbon = leaf:FindFirstChild("Ribbon")
				if ribbon then
					ribbon.Visible = leaf.Name == picked
				end
			end
		end
		for i, row in Shared.SPELLS do
			if not row.live then
				continue
			end
			local known = table.find(view.known, row.id) ~= nil
			local def = Card.fromSpell(row.id, { insight = insight[row.id], studied = studied[row.id] })
			if not known then -- (locked: only the name and when it opens; a root you do not hold comes with Wall III)
				local held = true
				for _, r in row.roots do
					held = held and table.find(view.roots, r) ~= nil
				end
				def = { id = "spell_" .. row.id, path = "magic", kicker = "Lantern \u{00B7} Spell", name = row.name, attribute = "?", type = "?", counter = false, motif = "ring",
					effect = if row.opens >= 4 then "Opens at Eye IV." elseif not held or row.opens == 3 then "Opens at Wall III, Sela's Lesson." else "Opens at Eye II." }
			end
			-- (owner 12-07 v3) a leaf of the book: parchment, the name in its root's ink, the form in iron ink; a wax ribbon
			-- marks the picked one. No box, no stroke, no corner
			local root = if #row.roots > 1 then "ember" else row.roots[1]
			local leaf = Ui.make("TextButton", { Name = row.id, Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i, ZIndex = 6,
				BackgroundColor3 = if known then PARCH_MID else LOCKED_LEAF }, {
				Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(if known then PARCH_LIGHT else LOCKED_LEAF, if known then PARCH_MID else LOCKED_LEAF) }),
			})
			local function ink(props)
				props.BackgroundTransparency, props.ZIndex, props.Parent, props.TextWrapped = 1, 7, leaf, true
				return Ui.make("TextLabel", props)
			end
			-- (the name in iron ink, 20 px: root ink on the leaf read under 4.5, seen 12-07; the root shows as a short rule)
			ink({ Size = UDim2.new(1, -12, 0, 44), Position = UDim2.fromOffset(6, 10), Text = row.name, Font = Enum.Font.Fondamento, TextSize = 20, TextColor3 = if known then IRON else INK })
			Ui.make("Frame", { Size = UDim2.fromOffset(40, 2), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 56), BackgroundColor3 = if known then LEAF_INK[root] or IRON else IRON,
				BorderSizePixel = 0, ZIndex = 7, Parent = leaf })
			ink({ Size = UDim2.new(1, -12, 0, 76), Position = UDim2.fromOffset(6, 60), Font = Enum.Font.Merriweather, TextSize = 13, TextColor3 = if known then IRON else INK,
				Text = if known then `{def.attribute or ""} \u{00B7} {def.type or ""}` .. (if studied[row.id] then "\nStudied" else "") else def.effect })
			Ui.make("Frame", { Name = "Ribbon", Size = UDim2.fromOffset(8, 30), Position = UDim2.new(1, -18, 0, -6), BackgroundColor3 = WAX, BorderSizePixel = 0, Visible = row.id == picked, ZIndex = 8, Parent = leaf })
			leaf.Activated:Connect(function()
				Weave.setPicked(if known then row.id else nil)
			end)
			leaf.Parent = shelf
		end
		showPicked()
		local rows = {}
		for _, key in Shared.CODEX do
			local a, b = string.match(key, "^(%a+)_(%a+)$")
			local t = view.codex[key]
			codexLines[key].Text = if t then `{Shared.REACT_NAME[Shared.REACT[a][b]]}  {os.date("%d %b", t)}` else `{Shared.ROOT_NAME[a]} on {Shared.ROOT_NAME[b]}  ?`
			table.insert(rows, { text = codexLines[key].Text, found = t ~= nil })
		end
		Weave.codexRows = rows
		if status.Text == "" and realm > 0 then -- (a reply to Study or a slot stays up; this is only the first word)
			say("Out of a fight, set a spell on a slot key.")
		end
		redrawStudy()
		if Weave.onView then -- (the 3D book: BookView, after the Codex so its held page has it)
			Weave.onView(view)
		end
	end
	Weave.onChange = function()
		if page.Visible or Weave.reading or Weave.codexOpen then
			refresh()
		end
	end
	return page, refresh
end
Weave.onChange = nil :: (() -> ())?
Weave.onView = nil :: ((any) -> ())?
Weave.lastView = nil :: any
Weave.setSlot = nil :: any
Weave.setPicked = nil :: any
Weave.onStatus = nil :: ((string, boolean?) -> ())?
Weave.study = nil :: any
Weave.studyToggle = nil :: any
Weave.studyNow = nil :: any
Weave.codexRows = nil :: any
Weave.reading = false -- (Menu: the 3D book is open; its pages show this page's data)
Weave.codexOpen = false -- (Menu: the M codex is open, the same)
Weave.redrawStudy = nil :: (() -> ())?

-- a spell's last known Insight and Study (the Cards page builds its cards with them)
function Weave.stateOf(id: string): any
	return { insight = insight[id], studied = studied[id] }
end
-- the server's word once a magic life is in (the Cards page may open before the Grimoire ever has)
local function load()
	if player:GetAttribute("Path") ~= "magic" then
		return
	end
	local view = State.request("Grimoire")
	if view and view.ok then
		for id, n in view.insight do
			insight[id] = n
		end
		for id in view.studied do
			studied[id] = true
		end
	end
end
player:GetAttributeChangedSignal("Path"):Connect(function()
	table.clear(insight)
	table.clear(studied)
	task.spawn(load)
end)
task.spawn(load)

return Weave
