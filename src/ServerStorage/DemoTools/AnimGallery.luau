-- AnimGallery (edit-time): every animation on a body of its own, twenty at a time, for checking by eye.
-- AnimGallery.show(batch, frac, source) lays out bodies 5 x 4 on tiers at workspace.AnimCheck, plays each
-- animation (source "published" = DemoConfig's ids, "local" = the baked KeyframeSequence) and steps it to
-- frac of its length. Each body stands on a plate with its name. Look from AnimGallery.CAMERA.
local KSP = game:GetService("KeyframeSequenceProvider")
local AnimGallery = {}
local BASE = CFrame.new(7000, 300, 3200)
AnimGallery.CAMERA = { BASE.Position + Vector3.new(0, 22.5, 33), BASE.Position + Vector3.new(0, 22.5, 0) }

function AnimGallery.names(): { string }
	local t = {}
	for _, s in game.ReplicatedStorage.Demo.Animations:GetChildren() do
		if s:IsA("KeyframeSequence") then
			table.insert(t, s.Name)
		end
	end
	table.sort(t)
	return t
end

local function ids(src: string)
	local t = {}
	for k, v in src:gmatch('([%w_]+)%s*=%s*"rbxassetid://(%d+)"') do
		t[k] = v
	end
	return t
end

function AnimGallery.show(batch: number, frac: number?, source: string?, list: { string }?)
	local names = list or AnimGallery.names()
	local published = ids(game.ReplicatedStorage.Demo.DemoConfig.Source)
	local folder = workspace:FindFirstChild("AnimCheck") or Instance.new("Model")
	folder.Name = "AnimCheck"
	folder.Parent = workspace
	folder:ClearAllChildren()
	local shown, tracks = {}, {}
	for k = 1, 20 do
		local name = names[(batch - 1) * 20 + k]
		if not name then
			break
		end
		-- (a wall of 3 x 7 facing the camera, read left to right from the top)
		local col, row = (k - 1) % 3, (k - 1) // 3
		local at = BASE * CFrame.new((col - 1) * 4.6, (6 - row) * 6.5, 0) * CFrame.Angles(0, math.pi, 0)
		local plate = Instance.new("Part")
		plate.Anchored = true
		plate.Size = Vector3.new(3, 0.3, 2)
		plate.CFrame = at * CFrame.new(0, -0.2, 0)
		plate.Color = Color3.fromRGB(40, 40, 44)
		plate.Parent = folder
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.PixelsPerStud = 40
		sg.Parent = plate
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 0.6)
		label.Text = k .. " " .. name
		label.Parent = sg
		local r = game.StarterPlayer.StarterCharacter:Clone()
		r.Name = name
		for _, d in r:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		r.PrimaryPart = r:FindFirstChild("HumanoidRootPart")
		r:PivotTo(at * CFrame.new(0, 3, 0))
		r.PrimaryPart.Anchored = true
		r.Parent = folder
		local hum = r:FindFirstChildOfClass("Humanoid")
		local an = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
		local id
		if source == "local" then
			id = KSP:RegisterKeyframeSequence(game.ReplicatedStorage.Demo.Animations[name])
		else
			id = published[name] and ("rbxassetid://" .. published[name])
		end
		if id then
			local a = Instance.new("Animation")
			a.AnimationId = id
			local tr = an:LoadAnimation(a)
			tr:Play(0)
			tracks[k] = { an = an, tr = tr }
		end
		table.insert(shown, k .. "=" .. name)
	end
	-- (published tracks load on their own time: wait for every length, then step all to the moment)
	local t0 = os.clock()
	while os.clock() - t0 < 6 do
		local ready = true
		for _, x in tracks do
			if x.tr.Length == 0 then
				ready = false
			end
		end
		if ready then
			break
		end
		task.wait(0.1)
	end
	for _, x in tracks do
		x.tr.TimePosition = math.max(0, x.tr.Length * (frac or 0.5))
		x.an:StepAnimations(0)
	end
	return table.concat(shown, "  ")
end

-- how far each animation moved from its earlier published take (the Backup_Pass9.DemoConfig_beforeHuman ids):
-- both played on two bodies, stepped to eight moments, the worst joint angle apart (degrees) and where
function AnimGallery.compare(batch: number, list: { string }?)
	local names = list or AnimGallery.names()
	local new = ids(game.ReplicatedStorage.Demo.DemoConfig.Source)
	local old = ids(game.ServerStorage.Backup_Pass9.DemoConfig_beforeHuman.Source)
	local folder = workspace:FindFirstChild("AnimCompare") or Instance.new("Model")
	folder.Name = "AnimCompare"
	folder.Parent = workspace
	folder:ClearAllChildren()
	local function body(i)
		local r = game.StarterPlayer.StarterCharacter:Clone()
		for _, d in r:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		r.PrimaryPart = r:FindFirstChild("HumanoidRootPart")
		r:PivotTo(CFrame.new(7000 + i * 4, 260, 3300))
		r.PrimaryPart.Anchored = true
		r.Parent = folder
		local hum = r:FindFirstChildOfClass("Humanoid")
		return r, hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	end
	local function load(an, id)
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. id
		local tr = an:LoadAnimation(a)
		tr:Play(0)
		return tr
	end
	local jobs = {}
	for k = 1, 20 do
		local name = names[(batch - 1) * 20 + k]
		if not name then
			break
		end
		if new[name] and old[name] then
			local ra, aa = body(k * 2)
			local rb, ab = body(k * 2 + 1)
			table.insert(jobs, { name = name, ra = ra, rb = rb, aa = aa, ab = ab, ta = load(aa, new[name]), tb = load(ab, old[name]), same = new[name] == old[name] })
		else
			table.insert(jobs, { name = name, skip = if new[name] then "no old" else "no id" })
		end
	end
	local t0 = os.clock()
	while os.clock() - t0 < 8 do
		local ready = true
		for _, j in jobs do
			if not j.skip and (j.ta.Length == 0 or j.tb.Length == 0) then
				ready = false
			end
		end
		if ready then
			break
		end
		task.wait(0.1)
	end
	local JOINTS = { { "Torso", "Neck" }, { "Torso", "Right Shoulder" }, { "Torso", "Left Shoulder" }, { "Torso", "Right Hip" }, { "Torso", "Left Hip" }, { "HumanoidRootPart", "RootJoint" } }
	local out = {}
	for _, j in jobs do
		if j.skip then
			table.insert(out, j.name .. ": " .. j.skip)
		else
			local worst, at, joint = 0, 0, ""
			for s = 0, 7 do
				local f = s / 8
				j.ta.TimePosition = j.ta.Length * f
				j.tb.TimePosition = j.tb.Length * f
				j.aa:StepAnimations(0)
				j.ab:StepAnimations(0)
				for _, jt in JOINTS do
					local ma = j.ra[jt[1]]:FindFirstChild(jt[2])
					local mb = j.rb[jt[1]]:FindFirstChild(jt[2])
					if ma and mb then
						local d = ma.Transform:ToObjectSpace(mb.Transform)
						local _, ang = d:ToAxisAngle()
						local deg = math.deg(math.abs(ang)) + d.Position.Magnitude * 30
						if deg > worst then
							worst, at, joint = deg, f, jt[2]
						end
					end
				end
			end
			table.insert(out, string.format("%s: %.0f deg (%s at %.2f) len %.2f/%.2f%s", j.name, worst, joint, at, j.ta.Length, j.tb.Length, if j.same then " SAME" else ""))
		end
	end
	folder:Destroy()
	return table.concat(out, "\n")
end

-- steps every body's animation on to another moment (no reload)
function AnimGallery.at(frac: number)
	for _, r in workspace.AnimCheck:GetChildren() do
		local hum = r:FindFirstChildOfClass("Humanoid")
		if hum then
			local an = hum:FindFirstChildOfClass("Animator")
			for _, tr in an:GetPlayingAnimationTracks() do
				tr.TimePosition = tr.Length * frac
			end
			an:StepAnimations(0)
		end
	end
end

return AnimGallery
