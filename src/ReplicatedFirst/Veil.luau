--!nonstrict
-- Veil
-- The loading screen: raised from the first frame while the testing grounds load.
-- Nothing behind it but the fabric of reality, and the fabric is being woven while you watch: threads of
-- bone and brass draw themselves across the dark, slip, and are spun again elsewhere; nebulae of old
-- pigment (ash, ember, thorn green, bone, dried blood) drift and breathe, parallaxed under the mouse; drops
-- of paint fall and bloom where they land; two brass rings turn against each other round the words, four
-- diamonds riding the outer one, and the whole aperture wanders slowly, never quite still. The title is
-- painted on with a brush stroke; a bone thread beneath it fills as the world loads; "Press any key"
-- breathes; on the press the rings spin out, the weave unravels outward in a bloom, and it is black.
-- Lives in ReplicatedFirst so the loading screen can raise it from the first frame.
--   local veil = Veil.raise({ kicker, title, sub, lore = { ... } })
--   veil:progress(k, status)   0..1 and a word for what's happening
--   veil:ready()               shows the prompt and waits for a key / click / tap; returns when pressed
--   veil:iris(seconds)         the rings close to the middle and kindle gold (the dark stays)
--   veil:dissolve(seconds)     from black: the field alone fades, for a world already there under it
--   veil.gui                   the ScreenGui

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")

local Veil = {}

local INK = Color3.fromRGB(8, 7, 10)
local BONE = Color3.fromRGB(216, 208, 192)
local BRASS = Color3.fromRGB(168, 146, 96)
local ASH = Color3.fromRGB(140, 134, 124)
local KINDLE = Color3.fromRGB(255, 212, 150) -- (the light in the iris)
local PIGMENT = { Color3.fromRGB(96, 92, 90), Color3.fromRGB(150, 70, 36), Color3.fromRGB(60, 92, 60), Color3.fromRGB(150, 142, 126), Color3.fromRGB(110, 34, 34), Color3.fromRGB(70, 64, 90) }
local GLOW = "rbxassetid://109937142716352" -- a soft round light
local GOLD = Color3.fromRGB(255, 200, 70)
local TITLE_FONT = Font.fromEnum(Enum.Font.Fondamento)
local BODY_FONT = Font.fromEnum(Enum.Font.Merriweather)
local ITALIC = Font.new(BODY_FONT.Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic)
local SOUNDS = { wind = "rbxassetid://9125742262", bell = "rbxassetid://9113804436", whoosh = "rbxassetid://9113840530", drip = "rbxassetid://9126190654" }

local function make(class: string, props: { [string]: any }): Instance
	local inst = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	inst.Parent = props.Parent
	return inst
end
local function tween(inst: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(inst, TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, dir or Enum.EasingDirection.InOut), goal)
	t:Play()
	return t
end
local function sound(id: string, volume: number, pitch: number?, looped: boolean?): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = pitch or 1
	s.Looped = looped == true
	s.Parent = SoundService
	s:Play()
	if not looped then
		s.Ended:Once(function()
			s:Destroy()
		end)
	end
	return s
end
local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local serial = 0

function Veil.raise(opts)
	opts = opts or {}
	serial += 1
	local player = Players.LocalPlayer
	local rng = Random.new(serial * 7919 + os.clock() * 1000)
	local gui = make("ScreenGui", { Name = "Veil" .. serial, IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 950 + serial, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") }) :: ScreenGui
	local field = make("Frame", { Name = "Field", Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BorderSizePixel = 0, Parent = gui }) :: Frame
	local self = { gui = gui, field = field, alive = true, begun = false, k = 0 }
	local camera = workspace.CurrentCamera

	-- three depths of nebulae, parallaxed under the mouse
	local nebulae = {}
	for i = 1, 10 do
		local depth = (i % 3) + 1 -- 1 far, 3 near
		local s = rng:NextNumber(420, 900) * (0.7 + depth * 0.15)
		local n = make("ImageLabel", { Image = GLOW, Size = UDim2.fromOffset(s, s), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(rng:NextNumber(0.1, 0.9), rng:NextNumber(0.1, 0.9)), ImageColor3 = PIGMENT[(i - 1) % #PIGMENT + 1], ImageTransparency = 1, BackgroundTransparency = 1, ZIndex = 2, Parent = field })
		local rec = { frame = n, x = n.Position.X.Scale, y = n.Position.Y.Scale, s = s, depth = depth, phase = rng:NextNumber(0, 6.28), rate = rng:NextNumber(0.05, 0.14), fade = rng:NextNumber(0.78, 0.9) }
		table.insert(nebulae, rec)
		tween(n, rng:NextNumber(2, 4), { ImageTransparency = rec.fade })
	end
	-- the weave: each thread spins itself out from one end, holds, slips away and is spun again
	local threads = {}
	local function spin(th, fresh: boolean)
		th.long = rng:NextNumber(260, 1000)
		th.x, th.y = rng:NextNumber(-0.05, 1.05), rng:NextNumber(-0.05, 1.05)
		th.rot = rng:NextNumber(-50, 50)
		th.brass = rng:NextNumber() < 0.22
		th.frame.BackgroundColor3 = if th.brass then BRASS else BONE
		th.frame.Rotation = th.rot
		th.frame.Position = UDim2.fromScale(th.x, th.y)
		th.frame.AnchorPoint = Vector2.new(if rng:NextNumber() < 0.5 then 0 else 1, 0.5)
		th.fade = rng:NextNumber(0.6, 0.85)
		th.life = rng:NextNumber(7, 15)
		th.born = os.clock() - (if fresh then rng:NextNumber(0, 8) else 0)
		th.rate = rng:NextNumber(0.02, 0.06)
		th.phase = rng:NextNumber(0, 6.28)
	end
	for i = 1, 34 do
		local f = make("Frame", { Size = UDim2.fromOffset(0, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3, Parent = field })
		make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.6) }), Parent = f })
		local th = { frame = f }
		spin(th, true)
		table.insert(threads, th)
	end
	local knots = {}
	for i = 1, 16 do
		local k = make("Frame", { Size = UDim2.fromOffset(3, 3), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(rng:NextNumber(0.05, 0.95), rng:NextNumber(0.05, 0.95)), BackgroundColor3 = BONE, BackgroundTransparency = 1, BorderSizePixel = 0, Rotation = 45, ZIndex = 4, Parent = field })
		table.insert(knots, { frame = k, phase = rng:NextNumber(0, 6.28), rate = rng:NextNumber(0.6, 1.4) })
	end
	-- drops of paint that fall and bloom
	local drops = {}
	local blooms = {}
	local function drip()
		local color = PIGMENT[rng:NextInteger(1, #PIGMENT)]
		local d = make("ImageLabel", { Image = GLOW, Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(rng:NextNumber(0.08, 0.92), -0.03), ImageColor3 = color:Lerp(Color3.new(1, 1, 1), 0.3), BackgroundTransparency = 1, ImageTransparency = 0.15, ZIndex = 5, Parent = field })
		table.insert(drops, { frame = d, color = color, x = d.Position.X.Scale, y = -0.03, vy = 0, land = rng:NextNumber(0.55, 0.95) })
	end
	-- the vignette
	local vignette = {}
	for _, e in { { UDim2.new(1, 0, 0.3, 0), UDim2.fromScale(0, 0), 90, false }, { UDim2.new(1, 0, 0.3, 0), UDim2.fromScale(0, 0.7), 90, true }, { UDim2.new(0.22, 0, 1, 0), UDim2.fromScale(0, 0), 0, false }, { UDim2.new(0.22, 0, 1, 0), UDim2.fromScale(0.78, 0), 0, true } } do
		local f = make("Frame", { Size = e[1], Position = e[2], BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 6, Parent = field })
		make("UIGradient", { Rotation = e[3], Transparency = NumberSequence.new(if e[4] then 1 else 0.1, if e[4] then 0.1 else 1), Parent = f })
		table.insert(vignette, f)
	end

	-- the aperture: two brass rings turning against each other, wandering a little
	local centre = make("Frame", { Name = "Aperture", Size = UDim2.fromOffset(560, 560), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), BackgroundTransparency = 1, ZIndex = 7, Parent = field }) :: Frame
	local apertureScale = make("UIScale", { Scale = 0.9, Parent = centre }) :: UIScale
	local ringA = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 7, Parent = centre }) :: Frame
	make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = ringA })
	local strokeA = make("UIStroke", { Color = BRASS, Thickness = 1.2, Transparency = 1, Parent = ringA }) :: UIStroke
	-- (the outer ring is dashed: a gradient leaves gaps in it, so its turning can be seen)
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.12, 0), NumberSequenceKeypoint.new(0.13, 1), NumberSequenceKeypoint.new(0.2, 1), NumberSequenceKeypoint.new(0.21, 0), NumberSequenceKeypoint.new(0.6, 0), NumberSequenceKeypoint.new(0.61, 1), NumberSequenceKeypoint.new(0.66, 1), NumberSequenceKeypoint.new(0.67, 0), NumberSequenceKeypoint.new(1, 0) }), Parent = strokeA })
	local ringB = make("Frame", { Size = UDim2.new(1, -40, 1, -40), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 7, Parent = centre }) :: Frame
	make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = ringB })
	local strokeB = make("UIStroke", { Color = BRASS, Thickness = 0.8, Transparency = 1, Parent = ringB }) :: UIStroke
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.3, 0.2), NumberSequenceKeypoint.new(0.31, 1), NumberSequenceKeypoint.new(0.36, 1), NumberSequenceKeypoint.new(0.37, 0.2), NumberSequenceKeypoint.new(1, 0.2) }), Parent = strokeB })
	local ringC = make("Frame", { Size = UDim2.new(1, 60, 1, 60), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 7, Parent = centre }) :: Frame
	make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = ringC })
	local strokeC = make("UIStroke", { Color = BRASS, Thickness = 0.6, Transparency = 1, Parent = ringC }) :: UIStroke
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.08, 0.3), NumberSequenceKeypoint.new(0.09, 1), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(0.51, 0.3), NumberSequenceKeypoint.new(1, 0.3) }), Parent = strokeC })
	local marks = {}
	for i = 0, 3 do
		local m = make("Frame", { Size = UDim2.fromOffset(7, 7), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = 45, BackgroundColor3 = BRASS, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 8, Parent = centre })
		table.insert(marks, { frame = m, a = i * 90 + 45 })
	end
	local function words(props)
		props.BackgroundTransparency = 1
		props.ZIndex = props.ZIndex or 9
		props.TextXAlignment = Enum.TextXAlignment.Center
		props.TextTransparency = 1
		props.Parent = props.Parent or centre
		return make("TextLabel", props) :: TextLabel
	end
	local kicker = words({ Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 150), FontFace = BODY_FONT, TextSize = 14, TextColor3 = BRASS, Text = opts.kicker or "E M B E R M A R C H" })
	local title = words({ Size = UDim2.new(1, 0, 0, 120), Position = UDim2.fromOffset(0, 176), FontFace = TITLE_FONT, TextSize = if #(opts.title or "") > 14 then 64 else 92, TextColor3 = BONE, Text = opts.title or "Embermarch", TextWrapped = true })
	-- (the title is painted on with a stroke: a gradient wipes across it)
	local stroke = make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.001, 1), NumberSequenceKeypoint.new(1, 1) }), Offset = Vector2.new(-1, 0), Parent = title }) :: UIGradient
	local sub = words({ Size = UDim2.new(1, -80, 0, 44), Position = UDim2.fromOffset(40, 300), FontFace = ITALIC, TextSize = 17, TextColor3 = ASH, Text = opts.sub or "", TextWrapped = true })
	local trackBack = make("Frame", { Size = UDim2.fromOffset(300, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 362), BackgroundColor3 = BRASS, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 8, Parent = centre }) :: Frame
	local track = make("Frame", { Size = UDim2.fromOffset(0, 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 362), BackgroundColor3 = BONE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 9, Parent = centre }) :: Frame
	local shuttle = make("Frame", { Size = UDim2.fromOffset(5, 5), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 362), Rotation = 45, BackgroundColor3 = BONE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 10, Parent = centre }) :: Frame
	local status = words({ Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 374), FontFace = ITALIC, TextSize = 14, TextColor3 = ASH, Text = "" })
	local prompt = words({ Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 404), FontFace = BODY_FONT, TextSize = 17, TextColor3 = BONE, Text = "Press any key" })
	local lore = words({ Size = UDim2.new(0.7, 0, 0, 40), Position = UDim2.new(0.5, 0, 0.93, 0), AnchorPoint = Vector2.new(0.5, 0.5), FontFace = ITALIC, TextSize = 14, TextColor3 = ASH, TextWrapped = true, Text = "", Parent = field, ZIndex = 9 })

	-- coming in
	task.delay(0.2, function()
		tween(strokeA, 2.4, { Transparency = 0.3 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		tween(strokeB, 2.8, { Transparency = 0.5 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		tween(strokeC, 3.2, { Transparency = 0.65 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		tween(apertureScale, 2.6, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		for _, m in marks do
			tween(m.frame, 2.4, { BackgroundTransparency = 0.2 })
		end
	end)
	task.delay(0.6, function()
		tween(kicker, 1.6, { TextTransparency = 0.1 })
	end)
	task.delay(0.9, function()
		title.TextTransparency = 0
		tween(stroke, 1.8, { Offset = Vector2.new(1, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	end)
	task.delay(1.5, function()
		tween(sub, 1.6, { TextTransparency = 0 })
		tween(trackBack, 1.2, { BackgroundTransparency = 0.6 })
		tween(track, 1.2, { BackgroundTransparency = 0 })
		tween(shuttle, 1.2, { BackgroundTransparency = 0 })
		tween(status, 1, { TextTransparency = 0.1 })
	end)
	local loreLines = opts.lore or {}
	local loreIndex = 0
	local function nextLore()
		if #loreLines == 0 or not self.alive then
			return
		end
		loreIndex = loreIndex % #loreLines + 1
		lore.Text = loreLines[loreIndex]
		tween(lore, 1.2, { TextTransparency = 0.15 })
	end
	task.delay(1.8, nextLore)
	task.spawn(function()
		while self.alive and #loreLines > 1 do
			task.wait(7)
			if not self.alive or self.begun then
				break
			end
			tween(lore, 0.8, { TextTransparency = 1 }).Completed:Wait()
			if self.alive and not self.begun then
				nextLore()
			end
		end
	end)
	local windLoop = sound(SOUNDS.wind, 0, 0.7, true)
	tween(windLoop, 3, { Volume = 0.18 })

	-- the field lives
	local shownK = 0
	local pulse = false
	local t0 = os.clock()
	local nextDrip = t0 + 1.5
	local mouse = Vector2.new(0.5, 0.5)
	local whirl = 0 -- (the rings spin up as they close into an iris)
	local step = RunService.RenderStepped:Connect(function(dt)
		local now = os.clock() - t0
		local vp = camera.ViewportSize
		local m = UserInputService:GetMouseLocation()
		if vp.X > 0 and vp.Y > 0 then
			local target = Vector2.new(m.X / vp.X, m.Y / vp.Y)
			mouse = mouse:Lerp(target, math.min(1, dt * 2))
		end
		local px, py = (mouse.X - 0.5), (mouse.Y - 0.5)
		for _, n in nebulae do
			local x = n.x + math.sin(now * n.rate + n.phase) * 0.06 - px * 0.03 * n.depth
			local y = n.y + math.cos(now * n.rate * 0.8 + n.phase) * 0.05 - py * 0.03 * n.depth
			n.frame.Position = UDim2.fromScale(x, y)
			local s = n.s * (1 + 0.07 * math.sin(now * n.rate * 2 + n.phase))
			n.frame.Size = UDim2.fromOffset(s, s)
		end
		for _, th in threads do
			local age = os.clock() - th.born
			local k
			if age < 2.2 then
				k = smooth(age / 2.2) -- spinning out
			elseif age < th.life - 1.6 then
				k = 1
			elseif age < th.life then
				k = 1 - smooth((age - (th.life - 1.6)) / 1.6) -- slipping away
			else
				spin(th, false)
				k = 0
			end
			th.frame.Size = UDim2.fromOffset(th.long * k, 1)
			th.frame.BackgroundTransparency = 1 - (1 - th.fade) * math.min(1, k * 1.5)
			th.frame.Rotation = th.rot + math.sin(now * th.rate + th.phase) * 4
			th.frame.Position = UDim2.fromScale(th.x + math.sin(now * th.rate * 0.7 + th.phase) * 0.02 - px * 0.015, th.y + math.cos(now * th.rate * 0.5 + th.phase) * 0.02 - py * 0.015)
		end
		for _, k in knots do
			k.frame.BackgroundTransparency = 0.35 + 0.6 * (0.5 + 0.5 * math.sin(now * k.rate + k.phase))
		end
		-- drops fall, and bloom where they land
		if os.clock() > nextDrip and self.alive and not self.begun then
			nextDrip = os.clock() + rng:NextNumber(1.6, 3.4)
			drip()
		end
		for i = #drops, 1, -1 do
			local d = drops[i]
			d.vy += dt * 0.25
			d.y += d.vy * dt
			d.frame.Position = UDim2.fromScale(d.x, d.y)
			if d.y >= d.land then
				table.remove(drops, i)
				d.frame:Destroy()
				local b = make("ImageLabel", { Image = GLOW, Size = UDim2.fromOffset(40, 40), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(d.x, d.land), ImageColor3 = d.color, ImageTransparency = 0.3, BackgroundTransparency = 1, ZIndex = 2, Parent = field })
				tween(b, 2.4, { Size = UDim2.fromOffset(520, 520), ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				table.insert(blooms, b)
				task.delay(2.5, function()
					b:Destroy()
				end)
				sound(SOUNDS.drip, 0.08, rng:NextNumber(0.8, 1.3))
			end
		end
		-- the aperture turns, and wanders
		if self.closing then
			whirl += dt * (self.whirlRate or 260)
		end
		ringA.Rotation = now * 4 + whirl
		ringB.Rotation = -now * 7 - whirl * 1.4
		ringC.Rotation = now * 2.5 + whirl * 0.6
		for _, mk in marks do
			local a = math.rad(mk.a + now * 4)
			mk.frame.Position = UDim2.new(0.5, math.cos(a) * 280, 0.5, math.sin(a) * 280)
		end
		if not self.closing then
			centre.Position = UDim2.fromScale(0.5 + math.sin(now * 0.11) * 0.05 + math.sin(now * 0.07 + 1) * 0.03 - px * 0.02, 0.47 + math.cos(now * 0.09) * 0.04 - py * 0.02)
			centre.Rotation = math.sin(now * 0.13) * 1.2
		end
		shownK += (self.k - shownK) * math.min(1, dt * 3)
		track.Size = UDim2.fromOffset(300 * shownK, 2)
		shuttle.Position = UDim2.new(0.5, 150 * shownK * (if math.floor(now * 1.3) % 2 == 0 then 1 else -1), 0, 362)
		if pulse then
			local a = 0.5 + 0.5 * math.sin(now * 2.4)
			prompt.TextTransparency = 0.05 + 0.55 * a
		end
	end)

	function self:progress(k: number, text: string?)
		self.k = math.clamp(k, 0, 1)
		if text then
			status.Text = text
		end
	end

	function self:ready()
		if not self.alive then
			return
		end
		self.k = 1
		tween(status, 0.6, { TextTransparency = 1 })
		tween(trackBack, 0.8, { BackgroundTransparency = 1 })
		tween(track, 0.8, { BackgroundTransparency = 0.4 })
		tween(shuttle, 0.8, { BackgroundTransparency = 1 })
		sound(SOUNDS.bell, 0.25, 0.5)
		task.wait(0.5)
		pulse = true
		local begun = Instance.new("BindableEvent")
		local fired = false
		local function begin()
			if fired then
				return
			end
			fired = true
			begun:Fire()
		end
		local conn = UserInputService.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.Keyboard or kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch or kind.Name:find("Gamepad") then
				if (input.KeyCode ~= Enum.KeyCode.Unknown or kind ~= Enum.UserInputType.Keyboard) and input.KeyCode ~= Enum.KeyCode.Escape then
					begin()
				end
			end
		end)
		begun.Event:Wait()
		conn:Disconnect()
		pulse = false
		self.begun = true
		tween(prompt, 0.3, { TextTransparency = 1 })
	end

	local function unravel(hold: number)
		for _, th in threads do
			tween(th.frame, hold * 0.8, { BackgroundTransparency = 1, Size = UDim2.fromOffset(th.long * 1.6, 1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
		for _, k in knots do
			tween(k.frame, hold * 0.5, { BackgroundTransparency = 1 })
		end
		for _, d in drops do
			tween(d.frame, hold * 0.5, { ImageTransparency = 1 })
		end
	end

	-- to the eye: the words go, the weave unravels, and the rings close in to the middle of the screen,
	-- spinning up and kindling gold. The dark stays; :dissolve opens it
	function self:iris(seconds: number?)
		local hold = seconds or 1.6
		self.begun = true
		self.closing = true
		sound(SOUNDS.whoosh, 0.35, 0.8)
		for _, label in { kicker, title, sub, status, prompt, lore } do
			tween(label, hold * 0.3, { TextTransparency = 1 })
		end
		for _, f in { track, trackBack, shuttle } do
			tween(f, hold * 0.3, { BackgroundTransparency = 1 })
		end
		for _, n in nebulae do
			tween(n.frame, hold, { ImageTransparency = 1 })
		end
		unravel(hold)
		tween(centre, hold * 0.75, { Position = UDim2.fromScale(0.5, 0.5), Rotation = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
		tween(apertureScale, hold * 0.75, { Scale = 0.36 }, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
		for _, st in { strokeA, strokeB, strokeC } do
			tween(st, hold * 0.5, { Transparency = 0, Thickness = 3 })
		end
		task.wait(hold * 0.75)
		sound(SOUNDS.bell, 0.2, 1.9)
		for _, st in { strokeA, strokeB, strokeC } do
			st.Color = GOLD
			tween(st, hold * 0.4, { Thickness = 2 })
		end
		for _, mk in marks do
			mk.frame.BackgroundColor3 = GOLD
		end
		task.wait(hold * 0.25)
	end

	-- from black: the field alone fades, for a world already there under it
	function self:dissolve(seconds: number?)
		if not self.alive then
			return
		end
		self.alive = false
		local hold = seconds or 2
		tween(windLoop, hold, { Volume = 0 })
		tween(field, hold, { BackgroundTransparency = 1 })
		task.delay(hold + 0.2, function()
			step:Disconnect()
			windLoop:Destroy()
			gui:Destroy()
		end)
	end

	return self
end

return Veil
