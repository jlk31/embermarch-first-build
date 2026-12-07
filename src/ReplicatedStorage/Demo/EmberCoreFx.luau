-- EmberCoreFx: client-side visuals for the Ember Core (eyed heart) and the winged-eye breakthrough sigil.
-- Assets: ReplicatedStorage.Demo.ProgressionAssets.EmberCore / WingedEyeSigil. See emb_notes/progression/build/ember_core_assets.md.
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Assets = script.Parent:WaitForChild("ProgressionAssets")

local EmberCoreFx = {}

EmberCoreFx.PATHS = {
	sword = { sclera = Color3.fromRGB(255, 196, 80), iris = Color3.fromRGB(150, 85, 10), pupil = Color3.fromRGB(40, 20, 0) },
	magic = { sclera = Color3.fromRGB(236, 222, 255), iris = Color3.fromRGB(150, 100, 255), pupil = Color3.fromRGB(40, 10, 70) },
	thorn = { sclera = Color3.fromRGB(255, 70, 55), iris = Color3.fromRGB(120, 0, 10), pupil = Color3.fromRGB(25, 0, 0) },
}
local CLOSED = Color3.fromRGB(150, 45, 25) -- a faint ember seam, so all 8 sockets read
local SLIT = 0.1 -- closed sclera height as a fraction of open

local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function eyeOf(model, index)
	local eyes = model:FindFirstChild("Eyes")
	return eyes and eyes:FindFirstChild("Eye" .. index)
end

local function setClosed(eye)
	local s = eye.Sclera
	local o = s:GetAttribute("OpenScale")
	s.Mesh.Scale = Vector3.new(o.X, o.Y * SLIT, o.Z)
	s.Color = CLOSED
	for _, n in { "Iris", "Pupil", "Ring" } do
		eye[n].Transparency = 1
	end
end

local function setOpen(eye, path, early)
	local c = EmberCoreFx.PATHS[path] or EmberCoreFx.PATHS.thorn
	eye.Sclera.Mesh.Scale = eye.Sclera:GetAttribute("OpenScale")
	eye.Sclera.Color = c.sclera
	for _, n in { "Iris", "Pupil" } do
		eye[n].Mesh.Scale = eye[n]:GetAttribute("OpenScale")
		eye[n].Transparency = 0
	end
	eye.Iris.Color = c.iris
	eye.Pupil.Color = c.pupil
	eye.Ring.Transparency = early and 0 or 1
end

-- eyes: dense array, eyes[i] = "sword" | "magic" | "thorn" (Profile prog.eyes).
-- early: optional dense array of tier numbers broken early (Profile prog.early); those eyes get the gold ring.
-- tint: the chosen path (pc_p3_spec 3.2): the thorn eyes' irises take its iris colour, the shut eyes' seam leans to it
-- (still a thin slit: the early Ring is full size, and on a shut eye it read as an open one).
-- nil, "" or "line" (not in PATHS) keeps the thorn look
function EmberCoreFx.setEyes(model, eyes, early, tint)
	local c = tint and tint ~= "thorn" and EmberCoreFx.PATHS[tint]
	for i = 1, 8 do
		local eye = eyeOf(model, i)
		if eye then
			if eyes[i] then
				setOpen(eye, eyes[i], early ~= nil and table.find(early, i) ~= nil)
				if c and eyes[i] == "thorn" then
					eye.Iris.Color = c.iris
				end
			else
				setClosed(eye)
				if c then
					eye.Sclera.Color = CLOSED:Lerp(c.sclera, 0.45)
				end
			end
		end
	end
end

-- one open eye's iris turns to the path's colour, with a flash (the Path Choice, eye by eye)
function EmberCoreFx.tintEye(model, index, tint)
	local eye = eyeOf(model, index)
	local c = EmberCoreFx.PATHS[tint]
	if not eye or not c then
		return
	end
	tween(eye.Iris, 0.5, { Color = c.iris })
	local f = eye.Sclera:Clone()
	f.Name = "Flash"
	f.Color = c.sclera
	f.Transparency = 0.2
	f.Parent = eye
	tween(f.Mesh, 0.5, { Scale = eye.Sclera:GetAttribute("OpenScale") * 2.2 })
	tween(f, 0.5, { Transparency = 1 })
	Debris:AddItem(f, 0.55)
end

-- Opens one eye with a flash. Returns the duration in seconds.
function EmberCoreFx.openEye(model, index, path, early)
	local eye = eyeOf(model, index)
	if not eye then
		return 0
	end
	setClosed(eye)
	local c = EmberCoreFx.PATHS[path] or EmberCoreFx.PATHS.thorn
	local s = eye.Sclera
	tween(s.Mesh, 0.45, { Scale = s:GetAttribute("OpenScale") }, Enum.EasingStyle.Back)
	tween(s, 0.3, { Color = c.sclera })
	eye.Iris.Color, eye.Pupil.Color = c.iris, c.pupil
	for _, n in { "Iris", "Pupil" } do
		local p = eye[n]
		p.Mesh.Scale = p:GetAttribute("OpenScale") * 0.2
		task.delay(0.15, function()
			p.Transparency = 0
			tween(p.Mesh, 0.35, { Scale = p:GetAttribute("OpenScale") }, Enum.EasingStyle.Back)
		end)
	end
	if early then
		task.delay(0.35, function()
			tween(eye.Ring, 0.4, { Transparency = 0 })
		end)
	end
	-- flash: an expanding, fading glow over the eye
	local f = s:Clone()
	f.Name = "Flash"
	f.Color = c.sclera
	f.Transparency = 0.1
	f.Mesh.Scale = s:GetAttribute("OpenScale")
	f.Parent = eye
	tween(f.Mesh, 0.5, { Scale = s:GetAttribute("OpenScale") * 2.6 })
	tween(f, 0.5, { Transparency = 1 })
	Debris:AddItem(f, 0.55)
	local root = model.PrimaryPart
	local light = root and root:FindFirstChild("Glow")
	if light then
		local base = light:GetAttribute("Base") or light.Brightness
		light:SetAttribute("Base", base)
		light.Brightness = base * 4
		tween(light, 0.6, { Brightness = base })
	end
	local embers = root and root:FindFirstChild("Embers", true)
	if embers then
		embers:Emit(8)
	end
	return 0.6
end

-- Plays the winged-eye breakthrough sigil at cframe (faces cframe.LookVector). Returns the clone; it removes itself.
-- color: the path's hue on every part, light and emitter, each keeping its own shade (nil: the red and gold)
function EmberCoreFx.playSigil(cframe, parent, scale, color)
	local sg = Assets.WingedEyeSigil:Clone()
	if scale and scale ~= 1 then
		sg:ScaleTo(scale)
	end
	if color then
		local h, s = color:ToHSV()
		local function hue(c: Color3): Color3
			local _, cs, v = c:ToHSV()
			return Color3.fromHSV(h, math.min(cs, s), v)
		end
		for _, d in sg:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Root" then
				d.Color = hue(d.Color)
			elseif d:IsA("Light") then
				d.Color = hue(d.Color)
			elseif d:IsA("ParticleEmitter") then
				d.Color = ColorSequence.new(hue(d.Color.Keypoints[1].Value))
			end
		end
	end
	sg:PivotTo(cframe)
	local pivot = sg:GetPivot()
	local k = sg:GetScale()
	local opened = {}
	for _, p in sg:GetDescendants() do
		if p:IsA("BasePart") then
			opened[p] = p.CFrame
		end
	end
	-- start state: eye a slit, wings folded up, burst hidden
	for _, p in sg.Eye:GetChildren() do
		local o = p.Mesh.Scale
		p.Mesh.Scale = Vector3.new(o.X * 0.04, o.Y, o.Z)
	end
	for _, p in sg.Wings:GetChildren() do
		local rootCF = pivot * CFrame.new(p:GetAttribute("Root") * k)
		p.CFrame = rootCF * CFrame.Angles(0, 0, -p:GetAttribute("Side") * math.rad(70)) * rootCF:Inverse() * opened[p]
		p.Transparency = 1
	end
	for _, p in sg.Burst:GetChildren() do
		p.Transparency = 1
		if p:FindFirstChild("Mesh") then
			p.Mesh.Scale = p.Mesh.Scale * 0.1
		else
			p.Size = Vector3.new(p.Size.X, 0.05, p.Size.Z)
		end
	end
	sg.Parent = parent or workspace

	local flash = sg.Root.Flash
	local stars = sg.Root.FxCenter.Stars
	local motes = sg.Root.FxCenter.Motes
	-- 0.0 burst
	flash.Brightness = 6
	tween(flash, 1.2, { Brightness = 1.5 })
	for _, p in sg.Burst:GetChildren() do
		tween(p, 0.25, { Transparency = p:GetAttribute("OpenTr") or 0 })
		if p:FindFirstChild("Mesh") then
			tween(p.Mesh, 0.5, { Scale = p:GetAttribute("OpenScale") * k }, Enum.EasingStyle.Back)
		else
			tween(p, 0.45, { Size = p:GetAttribute("OpenSize") * k }, Enum.EasingStyle.Quart)
		end
	end
	stars:Emit(36)
	motes.Enabled = true
	-- 0.15 wings spread
	task.delay(0.15, function()
		for _, p in sg.Wings:GetChildren() do
			tween(p, 0.25, { Transparency = p:GetAttribute("OpenTr") or 0 })
			tween(p, 0.55, { CFrame = opened[p] }, Enum.EasingStyle.Back)
		end
	end)
	-- 0.35 eye opens
	task.delay(0.35, function()
		for _, p in sg.Eye:GetChildren() do
			tween(p.Mesh, 0.4, { Scale = p:GetAttribute("OpenScale") * k }, Enum.EasingStyle.Back)
		end
		stars:Emit(16)
	end)
	-- 1.9 fade out
	task.delay(1.9, function()
		motes.Enabled = false
		for p in opened do
			if p.Parent and p.Name ~= "Root" then
				tween(p, 0.6, { Transparency = 1 })
			end
		end
		tween(flash, 0.6, { Brightness = 0 })
	end)
	Debris:AddItem(sg, 4)
	return sg
end

return EmberCoreFx
