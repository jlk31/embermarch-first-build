--!nonstrict
-- SwordPath (client; pc_p3_spec 4, 5): the sword path on your screen. Tempered's direction, Ember Breath's key (B, bound
-- only once you have it) and its ring, the Kindled aura on every sword-path blade, the crescent, barbs and barb mark drawn
-- from the server's Fx, the Ledger's ring, and the Form Ledger page (a tab of the Ember Core page, DemoClient.Menu).
-- The Controller reaches it as Controller.SWORD (it is at Luau's 200 locals); this never requires the Controller.
-- Numbers and the move: ReplicatedStorage.Demo.SwordPath. The server judges everything; this only draws and asks.
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local Shared = require(Demo:WaitForChild("SwordPath"))
local Lineage = require(Demo:WaitForChild("Lineage"))
local State = require(script.Parent.State)
local Kit = require(script.Parent.Kit)
local Cloth = require(script.Parent.Cloth)
local Ui = Kit.Ui

local Sword = {}
local player = Players.LocalPlayer
local N = Shared.N
local FLAT = Vector3.new(1, 0, 1)
local GOLD = Color3.fromRGB(255, 200, 96)
local DANGER = Color3.fromRGB(200, 40, 30) -- (red only for what can hurt you)

local folder = Instance.new("Folder")
folder.Name = "SwordPathFx"
folder.Parent = workspace

local parryAt: number? = nil -- your last parry (Low Guard's lean, spent by the next light)
local breathAt: number? = nil -- an on-beat Breath the server took

local function rootOf(model: Instance?): BasePart?
	return model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function bladeOf(model: Instance?): BasePart?
	local held = model and model:FindFirstChild("Weapon")
	return held and held:FindFirstChild("Blade") :: BasePart?
end
local function part(props): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	for k, v in props do
		p[k] = v
	end
	p.Parent = folder
	return p
end

-- your sword realm (0 off the sword path)
function Sword.realm(): number
	return Shared.realm(player)
end

----- Your hands (the Controller calls these) -----
-- Tempered: the last light the held keys ask for, in the camera's frame: forward the check (2), a side the step-cut (1,
-- with -1 left or 1 right), nothing or back the finisher (0)
function Sword.variant(humanoid: Humanoid?): (number, number?)
	local move = humanoid and humanoid.MoveDirection * FLAT
	if Shared.realm(player) < 2 or not move or move.Magnitude < 0.3 then
		return 0, nil
	end
	local cam = workspace.CurrentCamera.CFrame
	local f, r = move.Unit:Dot((cam.LookVector * FLAT).Unit), move.Unit:Dot((cam.RightVector * FLAT).Unit)
	if f > 0.7 then
		return 2, nil
	elseif math.abs(r) > 0.7 then
		return 1, if r > 0 then 1 else -1
	end
	return 0, nil
end

-- the move as the server swings it (Shared.move), and the step-cut's side for the push
function Sword.move(def, host: string, variant: number?, side: number?)
	local since = nil
	if host == "light" or host == "finisher" then
		since = if parryAt then os.clock() - parryAt else nil
		parryAt = nil
	end
	local out = Shared.move(player, def, host, variant, since)
	if out.form == "step" then
		out.side = side
	end
	return out
end

-- how much sooner this light comes after an on-beat Breath (once, inside 1.5 s), as the server counts it
function Sword.sooner(def): number
	local t = breathAt
	breathAt = nil
	return if t and os.clock() - t <= N.breath.within then Shared.sooner(def, Lineage.inPvp(player)) else 0
end

-- Flare Edge on a heavy with no charge: how long it may be held past its release point (0 below IV)
function Sword.holdFor(def): number
	return if not def.charged and Shared.realm(player) >= 4 then def.windup * 0.15 + N.flare.hold + 0.05 else 0
end

-- Ember Breath's beat: a parry or a roll. A small ring closes on your feet on the beat, with a soft breath (yours alone)
function Sword.beat(kind: string)
	if kind == "parry" then
		parryAt = os.clock()
	end
	local root = rootOf(player.Character)
	if Shared.realm(player) < 2 or not root then
		return
	end
	local ring = Instance.new("CylinderHandleAdornment")
	ring.Adornee, ring.CFrame = root, CFrame.new(0, -2.9, 0) * CFrame.Angles(math.rad(90), 0, 0)
	ring.Height, ring.Radius, ring.InnerRadius = 0.05, 3.2, 3.05
	ring.Color3, ring.Transparency, ring.AlwaysOnTop = GOLD, 0.55, false
	ring.Parent = folder
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - t0) / N.breath.beat
		if k >= 1.35 or not ring.Parent then
			conn:Disconnect()
			ring:Destroy()
			return
		end
		local r = 3.2 - 2.2 * math.min(k, 1)
		ring.Radius, ring.InnerRadius = r, r - (if k >= 1 then 0.35 else 0.15)
		ring.Transparency = if k >= 1 then 0.3 + (k - 1) * 2 else 0.55
	end)
	task.delay(N.breath.beat, function()
		Kit.sound("fade", root, 0.25, 1.4)
	end)
end

-- B: Ember Breath, bound only while you have it (sword, Eye II up)
local bound = false
local function bindBreath()
	local want = Shared.realm(player) >= 2
	if want == bound then
		return
	end
	bound = want
	if require(Demo:WaitForChild("DemoConfig")).SA then
		return -- (SA3: B is the Fight context's Breath action, read below while `bound`)
	end
	if want then
		ContextActionService:BindAction("DemoBreath", function(_, inputState)
			if inputState == Enum.UserInputState.Begin and not UserInputService:GetFocusedTextBox() and State.inControl and not State.screenOpen() then
				State.combat("Breath")
			end
			return Enum.ContextActionResult.Pass
		end, false, Enum.KeyCode.B)
	else
		ContextActionService:UnbindAction("DemoBreath")
	end
end
if require(Demo:WaitForChild("DemoConfig")).SA then
	task.spawn(function()
		(player:WaitForChild("Fight"):WaitForChild("Breath") :: InputAction).Pressed:Connect(function()
			if bound and not UserInputService:GetFocusedTextBox() and State.inControl and not State.screenOpen() then
				State.combat("Breath")
			end
		end)
	end)
end
player:GetAttributeChangedSignal("Path"):Connect(bindBreath)
player:GetAttributeChangedSignal("Star"):Connect(bindBreath)
bindBreath()

----- What the server says -----
State.fxHandlers.Breath = function(onBeat: boolean)
	local root = rootOf(player.Character)
	if onBeat then
		breathAt = os.clock()
		if root then
			Kit.spark(root.Position - Vector3.new(0, 2.6, 0), GOLD, 8, 6, 0.15)
			Kit.sound("flame", root, 0.3, 1.5)
		end
	end
end

-- the Ledger landed: a gold ring and a chime, yours alone
State.fxHandlers.Ledger = function()
	local root = rootOf(player.Character)
	if not root then
		return
	end
	local ring = Instance.new("CylinderHandleAdornment")
	ring.Adornee, ring.CFrame = root, CFrame.new(0, -2.9, 0) * CFrame.Angles(math.rad(90), 0, 0)
	ring.Height, ring.Radius, ring.InnerRadius, ring.Color3, ring.Transparency = 0.05, 1, 0.8, GOLD, 0.2
	ring.Parent = folder
	Kit.tween(ring, 0.6, { Radius = 6, InnerRadius = 5.8, Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	Debris:AddItem(ring, 0.7)
	Kit.sound("ring2", root, 0.45, 1.5)
end

-- Flare Edge: the edge gathers on the blade (the tell, `wait` s), then a crescent runs from the reach to 6 past it.
-- With only the character: the server stopped it (its thrower was hurt, broken or downed first), so nothing flies
local flares: { [Model]: { off: boolean } } = {}
State.fxHandlers.Flare = function(character: Model, from: Vector3?, dir: Vector3, reach: number, wait: number, _barbed: boolean)
	if not character then
		return
	elseif not from then
		if flares[character] then
			flares[character].off = true
		end
		return
	end
	local flare = { off = false }
	flares[character] = flare
	task.delay(wait + 1, function()
		if flares[character] == flare then
			flares[character] = nil
		end
	end)
	local blade = bladeOf(character)
	if blade then
		local h = Instance.new("Highlight")
		h.Adornee, h.FillColor, h.OutlineColor, h.FillTransparency, h.OutlineTransparency = blade, GOLD, GOLD, 1, 0.8
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = folder
		Kit.tween(h, wait, { FillTransparency = 0.35, OutlineTransparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Debris:AddItem(h, wait + 0.1)
		Kit.sound("grind", blade, 0.35, 1.6)
	end
	task.delay(wait, function()
		if flare.off then
			return
		end
		local right = dir:Cross(Vector3.yAxis)
		local bits = {}
		for i = -2, 2 do -- (five plates on a 40 degree arc)
			local a = math.rad(i * 8)
			table.insert(bits, { a = a, p = part({ Size = Vector3.new(reach * 0.15, 4.5 - math.abs(i) * 0.7, 0.25), Color = GOLD, Transparency = 0.35 }) })
		end
		local t0 = os.clock()
		local life = N.flare.past / N.flare.speed
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local k = (os.clock() - t0) / life
			local d = reach + N.flare.past * math.min(k, 1)
			for _, b in bits do
				local way = dir * math.cos(b.a) + right * math.sin(b.a)
				b.p.CFrame = CFrame.lookAt(from + way * d, from + way * (d + 1))
				b.p.Transparency = 0.35 + math.max(0, k - 1) * 3
			end
			if k >= 1.25 or flare.off then -- (the stop can come a moment after it is drawn)
				conn:Disconnect()
				for _, b in bits do
					b.p:Destroy()
				end
			end
		end)
		Kit.sound("whoosh", blade, 0.45, 1.2)
	end)
end

-- the barbs the crescent leaves: dark until they can bite (`arm`), red while they can (`life`)
State.fxHandlers.BarbLine = function(_character: Model, a: Vector3, b: Vector3, arm: number, life: number)
	local p = part({ Size = Vector3.new(N.barb.wide, 0.2, (b - a).Magnitude), CFrame = CFrame.lookAt((a + b) / 2 - Vector3.new(0, 2.8, 0), (b - Vector3.new(0, 2.8, 0))),
		Color = Color3.fromRGB(70, 20, 18), Transparency = 0.5, Material = Enum.Material.SmoothPlastic })
	Kit.tween(p, arm, { Color = DANGER, Transparency = 0.25 })
	task.delay(arm, function()
		p.Material = Enum.Material.Neon
	end)
	task.delay(life, function()
		Kit.tween(p, 0.3, { Transparency = 1 })
	end)
	Debris:AddItem(p, life + 0.35)
end

-- the barb mark: a small red thorn over a body a barbed heavy met on its guard (both of you see it)
State.fxHandlers.BarbMark = function(model: Model, seconds: number)
	local root = rootOf(model)
	if not root then
		return
	end
	local old = root:FindFirstChild("BarbMark")
	if old then
		old:Destroy()
	end
	local gui = Ui.make("BillboardGui", { Name = "BarbMark", Size = UDim2.fromOffset(14, 14), StudsOffset = Vector3.new(0, 3.6, 0), AlwaysOnTop = true, LightInfluence = 0, Parent = root })
	Ui.make("Frame", { Size = UDim2.fromScale(0.7, 0.7), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = 45, BackgroundColor3 = DANGER, BorderSizePixel = 0, Parent = gui })
	Debris:AddItem(gui, seconds)
end

----- The aura: Kindled Blade (III) and Flare Edge (IV) on every sword-path blade. One Trail, one emitter, no light; off
-- when sheathed, and for others past 60 studs -----
local auras: { [Player]: any } = {}
local function unaura(p: Player)
	local a = auras[p]
	if a then
		for _, x in a.parts do
			x:Destroy()
		end
		auras[p] = nil
	end
end
local function aura(p: Player, blade: BasePart, big: boolean)
	local s = blade.Size
	local axis = if s.X >= s.Y and s.X >= s.Z then Vector3.xAxis elseif s.Y >= s.Z then Vector3.yAxis else Vector3.zAxis
	local half = math.max(s.X, s.Y, s.Z) / 2
	local a0 = Ui.make("Attachment", { Name = "SwordAura0", Position = axis * half * 0.9, Parent = blade })
	local a1 = Ui.make("Attachment", { Name = "SwordAura1", Position = -axis * half * 0.2, Parent = blade })
	local trail = Ui.make("Trail", { Name = "SwordAura", Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(GOLD), LightEmission = 0.4, LightInfluence = 0,
		Transparency = NumberSequence.new(if big then 0.35 else 0.55, 1), Lifetime = if big then 0.2 else 0.12, MinLength = 0.2, FaceCamera = true, Parent = blade })
	local motes = Ui.make("ParticleEmitter", { Name = "SwordMotes", Texture = Kit.ART.ember, Color = ColorSequence.new(Color3.fromRGB(255, 170, 80)), LightEmission = 0.5, LightInfluence = 0,
		Rate = if big then 6 else 3, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, 2, 0),
		Size = NumberSequence.new(0.12, 0), Transparency = NumberSequence.new(0.2, 1), Parent = a0 })
	auras[p] = { blade = blade, big = big, parts = { a0, a1, trail, motes } }
end
local auraAt = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - auraAt < 0.5 then
		return
	end
	auraAt = now
	local me = rootOf(player.Character)
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local blade, root = bladeOf(c), rootOf(c)
		local r = Shared.realm(p)
		local want = blade and root and r >= 3 and not c:GetAttribute("Sheathed") and (p == player or (me ~= nil and (root.Position - me.Position).Magnitude <= 60))
		local a = auras[p]
		if a and (not want or a.blade ~= blade or a.big ~= (r >= 4) or not a.parts[3].Parent) then
			unaura(p)
		end
		if want and not auras[p] then
			aura(p, blade :: BasePart, r >= 4)
		end
	end
	for p in auras do
		if not p.Parent then
			unaura(p)
		end
	end
end)

----- The Form Ledger page (5.6): three slots, a row of links, a row of timings, the lean line -----
local LINK_NAME = { cut = "Cut", finish = "Finisher", step = "Step-cut", check = "Check", heavy = "Heavy", guard = "Parry" }
local TIMING_NAME = { early = "Early", held = "Held", late = "Late" }
Sword.LINK_NAME = LINK_NAME -- (the Cards page names your chain's links the same way)

-- the page, built into `parent` (the Ember Core page) and hidden; refresh() redraws it from the Ledger mirror
function Sword.ledgerPage(parent: GuiObject)
	local page = Ui.make("Frame", { Name = "Ledger", Size = UDim2.new(1, -48, 0, 340), Position = UDim2.fromOffset(24, 96), BackgroundColor3 = Color3.fromRGB(8, 7, 10), BorderSizePixel = 0, Visible = false, ZIndex = 5, Parent = parent })
	local function words(props)
		props.ZIndex = 6
		return Cloth.body(page, props)
	end
	words({ Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 0), Text = "Form Ledger", TextSize = 20, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Center })
	words({ Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(0, 26), TextSize = 13, TextColor3 = Cloth.ASH, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
		Text = "Land three links on one foe, in order, inside 8 s. A foe reads your third light: land it in an opening." })
	local draft = table.clone(Shared.DEFAULT)
	local slot = 1
	local slots, links, timings = {}, {}, {}
	local status = words({ Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 252), TextSize = 14, TextColor3 = Cloth.BONE, TextXAlignment = Enum.TextXAlignment.Center })
	local leanLine = words({ Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 228), TextSize = 14, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Center })
	local function labelOf(b)
		return b:FindFirstChildOfClass("TextLabel")
	end
	local function with(i, link, timing)
		local d = table.clone(draft)
		local l, t = Shared.parse(d[i])
		d[i] = (link or l) .. "." .. (timing or t)
		return d
	end
	local function redraw()
		for i, b in slots do
			local l, t = Shared.parse(draft[i])
			b.Text = `{i}. {LINK_NAME[l]}  {if i == 1 then "opens" else TIMING_NAME[t]}`
			labelOf(b).TextColor3 = if i == slot then GOLD else Cloth.BONE
		end
		local why = nil
		for key, b in links do
			local ok, reason = Shared.legal(with(slot, key, nil))
			labelOf(b).TextTransparency = if ok then 0 else 0.6 -- (dimmed: the reason shows when pressed)
			b:SetAttribute("Why", reason)
		end
		for key, b in timings do
			labelOf(b).TextTransparency = if slot == 1 then 0.6 else 0
			b:SetAttribute("Why", if slot == 1 then "The first link opens the chain: its timing is not read." else nil)
		end
		local ok, reason = Shared.legal(draft)
		why = if ok then nil else reason
		status.Text = why or (if table.concat(draft, " ") == player:GetAttribute("Ledger") then "This is your chain." else "Write it at a brazier or in the hall.")
		status.TextColor3 = if why then Color3.fromRGB(196, 120, 110) else Cloth.BONE
		local lean = Shared.lean(player)
		leanLine.Text = if lean then lean.text else ""
	end
	for i = 1, 3 do
		local b = Cloth.button(page, "", { Size = UDim2.fromOffset(190, 40), Position = UDim2.fromOffset(12 + (i - 1) * 204, 70), ZIndex = 6 })
		b.Activated:Connect(function()
			slot = i
			redraw()
		end)
		slots[i] = b
	end
	for i, key in Shared.LINKS do
		local b = Cloth.button(page, LINK_NAME[key], { Size = UDim2.fromOffset(96, 40), Position = UDim2.fromOffset(8 + (i - 1) * 102, 124), ZIndex = 6 })
		b.Activated:Connect(function()
			draft = with(slot, key, nil)
			redraw()
			if b:GetAttribute("Why") then
				status.Text = b:GetAttribute("Why")
			end
		end)
		links[key] = b
	end
	for i, key in Shared.TIMINGS do
		local span = Shared.SPAN[key]
		local b = Cloth.button(page, `{TIMING_NAME[key]}  {span[1]}-{span[2]} s`, { Size = UDim2.fromOffset(190, 40), Position = UDim2.fromOffset(12 + (i - 1) * 204, 176), ZIndex = 6 })
		b.Activated:Connect(function()
			if slot == 1 then
				status.Text = b:GetAttribute("Why")
				return
			end
			draft = with(slot, nil, key)
			redraw()
		end)
		timings[key] = b
	end
	local save = Cloth.button(page, "Write the chain", { Name = "Write", Size = UDim2.fromOffset(200, 40), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 286), ZIndex = 6 })
	save.Activated:Connect(function()
		local ok = Shared.legal(draft)
		if not ok then
			return
		end
		local reply = State.request("SetLedger", table.clone(draft))
		redraw()
		status.Text = if reply and reply.ok then "Written. This is your chain." else (reply and reply.why or "Not now.")
	end)
	local function refresh()
		local list = {}
		for w in string.gmatch(player:GetAttribute("Ledger") or "", "%S+") do
			table.insert(list, w)
		end
		draft = if Shared.legal(list) then list else table.clone(Shared.DEFAULT)
		slot = 1
		redraw()
	end
	return page, refresh
end

return Sword
