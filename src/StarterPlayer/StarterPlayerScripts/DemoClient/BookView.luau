--!nonstrict
-- BookView (progression/build/grimoire_3d_view_design.md 2, 3): reading the grimoire (L) in 3D. The camera eases in to
-- the book; the 7 live spells leave the leaves as spell cards (name, sigil and colour, slot state) and float on an arc
-- over the book; four sockets Z X C V sit below. Click a card to pick it, then a socket (or press Z X C V) to slot it;
-- right-click a socket to empty it. Every slot goes through Weave.setSlot (the server's SetWeave, as checked as ever).
-- Nothing here is seen by anyone else: the parts live under this client's camera. Menu opens and closes it.
-- Clearance (owner 12-07): no card or socket ever cuts into the book. Every frame each one is held outside the book's
-- sphere (the centre and farthest corner of every book part's box, leaves included) by its own half-diagonal + MARGIN.
-- Container: StarterPlayer.StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local G = require(Demo:WaitForChild("Grimoire"))
local Shared = require(Demo:WaitForChild("Weave"))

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

local BookView = {}
local player = Players.LocalPlayer

local INK = Color3.fromRGB(8, 7, 10)
local GOLD = Color3.fromRGB(255, 200, 70)
local KEYS = { "Z", "X", "C", "V" }
local KEY_OF = { [Enum.KeyCode.Z] = 1, [Enum.KeyCode.X] = 2, [Enum.KeyCode.C] = 3, [Enum.KeyCode.V] = 4 }
local PPS = 200 -- (px a stud: a card face is 240 x 360)
local CARD = Vector3.new(1.2, 1.8, 0.04)
local SOCKET = Vector3.new(0.9, 0.9, 0.04)
local MARGIN = 0.15 -- studs between a card's sphere and the book's
local REACH = 3.2 -- studs: the fan's least side radius (it grows with the book: Clearance above)
local TALL = 1.1 -- (the fan is this much taller than wide)
local FAN_FROM, FAN_STEP = -20, 25 -- degrees from the side away from your body, up over the book (7 cards: -20 to 130)
local STAGGER = 0.4 -- studs every other card sits nearer you (neighbours overlap a little, never fight)
local EASE = 0.45
local DIST, HEIGHT, LOOK_UP, FRONT = 6.4, 1.4, 1.4, 0.9 -- the camera: studs from the book, over it, the look point over it, how far toward your front
local FLAT = Vector3.new(1, 0, 1)
local SOCKET_DEPTH = 5 -- studs in front of the camera
BookView.MARGIN, BookView.CARD, BookView.SOCKET = MARGIN, CARD, SOCKET
assert(Weave.contrast(Cloth.BONE, INK) >= 4.5 and Weave.contrast(Cloth.ASH, INK) >= 4.5, "[BookView] card text on ink is under 4.5")

local reading = false
local folder: Folder? = nil
local cards: { [string]: any } = {}
local sockets: { any } = {}
local view: any = nil
local picked: string? = nil
local hover: Instance? = nil
local saved: CFrame? = nil
local t0, from = 0, CFrame.identity
local hook: RBXScriptConnection? = nil
local busy = false
local aimEye: Vector3?, aimLook: Vector3? = nil, nil
local lastStep: number? = nil
BookView.sphere = { c = Vector3.zero, r = 0 } -- (the last frame's book sphere: the clearance test reads it)

local function reduced(): boolean
	return GuiService.ReducedMotionEnabled
end

local function text(parent: Instance, props): TextLabel
	props.BackgroundTransparency = 1
	props.TextWrapped = true
	props.Parent = parent
	return Ui.make("TextLabel", props)
end

local function ensureFolder(): Folder
	if folder then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "DemoBookView"
	f.Destroying:Connect(function() -- (the camera went: start over on the next open)
		if folder == f then
			folder, cards, sockets = nil, {}, {}
		end
	end)
	folder = f
	return f
end

local function cosmetic(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = name, size, 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow, p.CanQuery = true, false, false, false, true -- (CanQuery: the mouse picks it; world rays skip the camera)
	p.Parent = ensureFolder()
	return p
end

local function face(p: Part, px: Vector2): Frame
	local gui = Ui.make("SurfaceGui", { Name = "Face", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = PPS,
		LightInfluence = 0, Brightness = 1.5, AlwaysOnTop = false, Adornee = p, Parent = p })
	return Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BackgroundTransparency = 0.06, BorderSizePixel = 0, Parent = gui }, { Ui.corner(math.floor(px.X / 12)) })
end

----- a card: one live spell -----
local FORM_MARK = { mote = "M", ray = "R", step = "S", bond = "B" }
local function makeCard(id: string): any
	local row = Shared.BY[id]
	local p = cosmetic("Card_" .. id, CARD)
	local back = face(p, Vector2.new(240, 360))
	local c = { id = id, part = p, back = back }
	c.stroke = Ui.make("UIStroke", { Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = back })
	c.kicker = text(back, { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 12), Font = Enum.Font.Merriweather, TextSize = 19, Text = "LANTERN SPELL" })
	-- the sigil: a ring, a diamond in the spell's colour, the form's letter
	c.ring = Ui.make("Frame", { Size = UDim2.fromOffset(118, 118), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 46), BackgroundTransparency = 1, Parent = back }, { Ui.corner(59) })
	c.ringStroke = Ui.make("UIStroke", { Thickness = 4, Parent = c.ring })
	c.diamond = Ui.make("Frame", { Size = UDim2.fromOffset(58, 58), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = 45, BorderSizePixel = 0, BackgroundTransparency = 0.15, Parent = c.ring })
	text(c.ring, { Size = UDim2.fromScale(1, 1), Font = Enum.Font.Fondamento, TextSize = 40, TextColor3 = INK, Text = FORM_MARK[row.form] or "?", ZIndex = 2 })
	c.name = text(back, { Size = UDim2.new(1, -20, 0, 92), Position = UDim2.fromOffset(10, 170), Font = Enum.Font.Fondamento, TextSize = 44, TextColor3 = Cloth.BONE, Text = row.name })
	c.kind = text(back, { Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 260), Font = Enum.Font.Merriweather, TextSize = 25, TextScaled = true, TextColor3 = Cloth.ASH }) -- ("Ember + Sun \u{00B7} Ray \u{00B7} Focus" shrinks to fit)
	Ui.make("UITextSizeConstraint", { MaxTextSize = 25, MinTextSize = 16, Parent = c.kind })
	c.chip = Ui.make("Frame", { Size = UDim2.new(1, -28, 0, 48), Position = UDim2.new(0, 14, 1, -60), BackgroundColor3 = INK, BorderSizePixel = 0, Parent = back }, { Ui.corner(10) })
	c.chipStroke = Ui.make("UIStroke", { Thickness = 2, Parent = c.chip })
	c.chipText = text(c.chip, { Size = UDim2.fromScale(1, 1), Font = Enum.Font.Merriweather, TextSize = 25 })
	cards[id] = c
	return c
end

local function lockedLine(row): string
	local held = true
	for _, r in row.roots do
		held = held and view ~= nil and table.find(view.roots or {}, r) ~= nil
	end
	return if row.opens >= 4 then "Opens at Eye IV" elseif not held or row.opens == 3 then "Opens at Wall III" else "Opens at Eye II"
end

local function known(id: string): boolean
	return view ~= nil and table.find(view.known or {}, id) ~= nil
end

local function tier(): number
	local c = player.Character
	return math.clamp(if c then WeaveFx.tierFor(c) else 1, 1, 4)
end

local function drawCard(c)
	local row, on = Shared.BY[c.id], known(c.id)
	local accent = WeaveFx.colorOf(c.id)
	local slot = table.find(Shared.slotsOf(player), c.id)
	local def = Card.fromSpell(c.id, Weave.stateOf(c.id))
	local isPicked = picked == c.id
	c.stroke.Color = if isPicked then GOLD else accent
	c.stroke.Thickness = if isPicked then 8 else 4
	c.kicker.TextColor3 = accent
	c.ringStroke.Color, c.diamond.BackgroundColor3 = accent, accent
	c.kind.Text = if on and def then `{def.attribute} \u{00B7} {def.type}` else "Not yours yet"
	c.chipStroke.Color = if isPicked then GOLD elseif slot then accent else Cloth.ASH
	c.chipText.TextColor3 = if isPicked then GOLD elseif slot then Cloth.BONE else Cloth.ASH
	c.chipText.Text = if not on then lockedLine(row) elseif isPicked then "Picked: Z X C V" elseif slot then `On {KEYS[slot]}` else "Not on a key"
	c.back.Parent.Brightness = if on then 1.5 else 0.45
	-- the spell at work behind its card (its own flipbook, at your tier), never under ReducedMotion or a full particle budget
	local want = on and not reduced() and not (WeaveFx.live and WeaveFx.live.p > 400) and G.VFX[G.VFX_NAME[c.id]]
	if want and not c.fx then
		local e = Instance.new("ParticleEmitter")
		e.Name = "SpellFx"
		e.FlipbookLayout, e.FlipbookMode, e.FlipbookFramerate = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.Loop, NumberRange.new(30)
		e.Lifetime, e.Rate, e.Speed = NumberRange.new(2.1), 0.6, NumberRange.new(0)
		e.Size = NumberSequence.new(1.2)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.3), NumberSequenceKeypoint.new(0.8, 0.3), NumberSequenceKeypoint.new(1, 1) })
		e.LightEmission, e.LightInfluence, e.ZOffset = 1, 0, -0.6
		e.LockedToPart = true
		e.Parent = c.part
		c.fx = e
	elseif not want and c.fx then
		c.fx:Destroy()
		c.fx = nil
	end
	if c.fx then
		c.fx.Texture = "rbxassetid://" .. want[tier()]
	end
end

----- a socket: Z X C V -----
local function makeSocket(i: number): any
	local p = cosmetic("Socket_" .. KEYS[i], SOCKET)
	local back = face(p, Vector2.new(180, 180))
	back.BackgroundTransparency = 0.12
	local s = { i = i, part = p, back = back }
	back:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.5, 0)
	s.stroke = Ui.make("UIStroke", { Thickness = 5, Parent = back })
	s.key = text(back, { Size = UDim2.new(1, 0, 0, 80), Position = UDim2.fromOffset(0, 18), Font = Enum.Font.Fondamento, TextSize = 72, TextColor3 = GOLD, Text = KEYS[i] })
	s.name = text(back, { Size = UDim2.new(1, -36, 0, 56), Position = UDim2.fromOffset(18, 98), Font = Enum.Font.Merriweather, TextSize = 22 })
	local e = Instance.new("ParticleEmitter") -- (one 1-frame burst when a spell lands on it)
	e.Name = "Pop"
	e.FlipbookLayout, e.FlipbookMode, e.FlipbookFramerate = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot, NumberRange.new(30)
	e.Lifetime, e.Rate, e.Speed = NumberRange.new(0.533), 0, NumberRange.new(0)
	e.Size = NumberSequence.new(1.6)
	e.LightEmission, e.LightInfluence, e.ZOffset = 1, 0, 0.3
	e.Enabled = false
	e.Parent = p
	s.pop = e
	sockets[i] = s
	return s
end

local function drawSocket(s)
	local id = Shared.slotsOf(player)[s.i]
	local row = id and id ~= "" and Shared.BY[id] -- ("" is an empty slot)
	s.stroke.Color = if row then WeaveFx.colorOf(id) else Cloth.ASH
	s.name.Text = if row then row.name else "empty"
	s.name.TextColor3 = if row then Cloth.BONE else Cloth.ASH
end

local function drawAll()
	for _, c in cards do
		drawCard(c)
	end
	for _, s in sockets do
		drawSocket(s)
	end
end

-- the server's word (Weave's Grimoire refresh): cards by id, made once, then updated in place
function BookView.onView(v: any)
	view = v
	for _, row in Shared.SPELLS do
		if row.live and not cards[row.id] then
			makeCard(row.id)
		end
	end
	for i = 1, 4 do
		if not sockets[i] then
			makeSocket(i)
		end
	end
	if picked and not known(picked) then
		picked = nil
	end
	drawAll()
end
Weave.onView = BookView.onView
player:GetAttributeChangedSignal("Weave"):Connect(function() -- (the mirror the server sets: chips and sockets follow it)
	if reading then
		drawAll()
	end
end)

----- placing it all, every frame -----
-- the book's sphere: the centre of every book part's box corners, and the farthest corner from it
local function bookSphere(book: Model): (Vector3, number)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local corners = {}
	for _, p in book:GetChildren() do
		if p:IsA("BasePart") then
			local h = p.Size / 2
			for _, s in { Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) } do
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

local ORDER = {}
for _, row in Shared.SPELLS do
	if row.live then
		table.insert(ORDER, row.id)
	end
end

local function step()
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local entry = Grimoire.myBook()
	local page = entry and entry.book:FindFirstChild("GrimPage", true) :: Attachment?
	if not root or not head or not page or camera.CameraType ~= Enum.CameraType.Scriptable then
		return
	end
	local now = os.clock()
	local dt = math.min(now - (lastStep or now), 0.1)
	lastStep = now
	local c, rb = bookSphere(entry.book)
	BookView.sphere.c, BookView.sphere.r = c, rb
	-- the camera: out past the book from your body and toward your front, a little above, looking just over the book
	-- (smoothed: the book bobs in its idle and moves in its wake)
	local front = -root.CFrame.LookVector * FLAT
	local out = (c - root.Position) * FLAT
	out = if out.Magnitude > 0.3 then out.Unit else front.Unit
	local eyeT = c + (out + front.Unit * FRONT).Unit * DIST + Vector3.yAxis * HEIGHT
	local lookT = c + Vector3.yAxis * LOOK_UP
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
	local a = if reduced() then 1 else math.clamp((now - t0) / EASE, 0, 1)
	camera.CFrame = from:Lerp(want, quadOut(a))
	local eyeAt = camera.CFrame.Position

	-- the cards: a fan in the plane facing you, from just under the book's far side, over its top, toward your head
	local f = (eyeAt - c) * FLAT
	f = if f.Magnitude > 1e-3 then f.Unit else front.Unit
	local s = Vector3.yAxis:Cross(f)
	local away = if s:Dot(root.Position - c) > 0 then -1 else 1
	local half = CARD.Magnitude / 2
	local need = rb + half + MARGIN
	local rx = math.max(REACH, need)
	local still = reduced()
	local ease = quadOut(a)
	for k, id in ORDER do
		local card = cards[id]
		if card then
			local ang = math.rad(FAN_FROM + FAN_STEP * (k - 1)) + (if still then 0 else 0.03 * math.sin(now * 0.5 + k))
			local at = c + s * (away * math.cos(ang) * rx) + Vector3.yAxis * (math.sin(ang) * rx * TALL + (if still then 0 else 0.12 * math.sin(now * 1.3 + k * 0.9)))
				+ f * (if k % 2 == 0 then STAGGER else 0)
			local lift = if picked == id then 0.7 elseif hover == card.part then 0.4 else 0
			at += (at - c).Unit * lift -- (lifted outward: never toward the book)
			if card.fly then -- (to its socket and back, 0.35 s)
				local u = (now - card.fly.t) / 0.35
				local sock = sockets[card.fly.i]
				if u >= 1 or not sock then
					card.fly = nil
				else
					at = at:Lerp(sock.part.Position, math.sin(u * math.pi) * 0.85)
				end
			end
			local leaf = entry.parts and entry.parts["Leaf_" .. k]
			if leaf and ease < 1 then -- (out of its leaf as the camera comes in)
				at = leaf.Position:Lerp(at, ease)
			end
			at = clear(at, c, rb, half)
			card.part.CFrame = CFrame.lookAt(at, eyeAt) -- (Front, -Z, to the eye)
		end
	end
	-- the sockets: a column at the view's left edge (the fan opens left of the book, your body and the page are right),
	-- held out of the book too
	local cam = camera.CFrame
	local vp = camera.ViewportSize
	local halfW = math.tan(math.rad(camera.FieldOfView / 2)) * SOCKET_DEPTH * vp.X / math.max(1, vp.Y)
	for i, sock in sockets do
		local at = cam:PointToWorldSpace(Vector3.new(-halfW + 0.75, 1.55 - (i - 1) * 1.05, -SOCKET_DEPTH))
		at = clear(at, c, rb, SOCKET.Magnitude / 2)
		sock.part.CFrame = CFrame.lookAt(at, eyeAt)
	end
	-- what the mouse is over
	local m = UserInputService:GetMouseLocation()
	local mray = camera:ViewportPointToRay(m.X, m.Y)
	local pick = RaycastParams.new()
	pick.FilterType, pick.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { folder }
	local over = workspace:Raycast(mray.Origin, mray.Direction * 40, pick)
	hover = over and over.Instance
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
local function socketOf(part: Instance?): any
	for _, s in sockets do
		if s.part == part then
			return s
		end
	end
	return nil
end

-- slot i: the picked spell (id false: empty it). The server decides (fight, Wall, down, rate): its word shows in the page
local function slot(i: number, empty: boolean)
	if busy or not reading or not Weave.setSlot then
		return
	end
	local id = if empty then nil else picked
	if not empty and not id then
		Hud.note("Click a spell card first.")
		return
	end
	busy = true
	local ok = Weave.setSlot(i, id)
	busy = false
	if ok and reading then
		Kit.sound("u_click", nil, 0.6, 1)
		local sock = sockets[i]
		if id and cards[id] then
			cards[id].fly = { t = os.clock(), i = i }
			local tex = G.VFX[G.VFX_NAME[id]]
			if sock and tex and not reduced() then
				sock.pop.Texture = "rbxassetid://" .. tex[tier()]
				sock.pop:Emit(1)
			end
		end
		drawAll()
	end
end
function BookView.slotKey(i: number)
	task.spawn(slot, i, false)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not reading or processed or UserInputService:GetFocusedTextBox() then
		return
	end
	local k = KEY_OF[input.KeyCode]
	if k then
		BookView.slotKey(k)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		local c, s = cardOf(hover), socketOf(hover)
		if c and known(c.id) then
			picked = if picked == c.id then nil else c.id
			Weave.setPicked(picked)
			Kit.sound("u_click", nil, 0.5, 1.1)
			drawAll()
		elseif s then
			task.spawn(slot, s.i, false)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		local s = socketOf(hover)
		if s then
			task.spawn(slot, s.i, true)
		end
	end
end)

----- open and close (Menu) -----
-- false when the camera is not the player's own (a dev panel or a cut scene holds it): the book does not open
function BookView.open(): boolean
	local camera = workspace.CurrentCamera
	if reading or camera.CameraType ~= Enum.CameraType.Custom then
		return false
	end
	reading = true
	picked, hover = nil, nil
	-- (saved without CameraRig's toe-in/shake turn: put back with it, every read swung the view 4 degrees)
	saved, from, t0 = camera.CFrame * CameraRig.addedTurn():Inverse(), camera.CFrame, os.clock()
	aimEye, aimLook, lastStep = nil, nil, nil
	camera.CameraType = Enum.CameraType.Scriptable
	ensureFolder().Parent = camera
	if view then
		BookView.onView(view) -- (the last word until the refresh Menu starts comes back)
	end
	hook = Perf.hook("BookView", RunService.RenderStepped, step)
	step()
	return true
end

-- at once, in the same call (a death, a new body, the hall or a Wall may set their own camera the next frame)
function BookView.close()
	if not reading then
		return
	end
	reading = false
	if hook then
		hook:Disconnect()
		hook = nil
	end
	if folder then
		folder.Parent = nil
	end
	for _, c in cards do
		c.fly = nil
	end
	picked, hover = nil, nil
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
	saved = nil
	assert(camera.CameraType ~= Enum.CameraType.Scriptable, "[BookView] the camera is the player's again")
end

function BookView.isOpen(): boolean
	return reading
end
-- (tests) the parts out now
function BookView.parts(): { BasePart }
	local out = {}
	for _, c in cards do
		table.insert(out, c.part)
	end
	for _, s in sockets do
		table.insert(out, s.part)
	end
	return out
end

do -- self-check: clear() puts a card on the sphere's skin, and leaves a far one where it is
	local at = clear(Vector3.new(0.1, 0, 0), Vector3.zero, 2, 1)
	assert(math.abs(at.Magnitude - (3 + MARGIN)) < 1e-6 and clear(Vector3.new(9, 0, 0), Vector3.zero, 2, 1) == Vector3.new(9, 0, 0), "[BookView] clear")
end

return BookView
