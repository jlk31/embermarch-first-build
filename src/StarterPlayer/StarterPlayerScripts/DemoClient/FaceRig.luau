--!nonstrict
-- FaceRig
-- Faces that live: every head tagged LivingFace (Outfit gives it the drawing and its layers: closed
-- lids and the mouth parted; the heir's has two more, a worried look and blank white eyes) blinks
-- every few seconds, now and then twice. A parted mouth means something: winded, it pants; in the
-- cold (workspace attribute Cold, or inside a part tagged ColdZone) its breath mists. Otherwise the
-- mouth stays shut. Downed or dead, the eyes stay shut.
-- Cinematics can hold the eyes shut, draw a breath on cue, set the worried look, or leave a face
-- dead: eyes white, mouth open, nothing moving.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local FaceRig = {}

local faces: { [BasePart]: any } = {}
local WHITE = Color3.fromRGB(236, 234, 228)

-- Lids and breath come and go every few seconds. Flipping a decal's Transparency on a body makes the
-- engine rebuild that body's whole render cluster (a 35-60 ms hitch at every blink and every breath),
-- so these two ride on a clear copy of the head welded over it, kept outside the body: showing one
-- slides its card out of the head, hiding it slides it back in (moving a part costs nothing)
local HIDDEN = CFrame.new(0, 0, 0.45)
local cardsOf: { [BasePart]: { [string]: Decal } } = {}
local cardFolder: Folder? = nil

local function card(head: BasePart, name: string): Decal?
	local decal = head:FindFirstChild(name)
	if not decal or not decal:IsA("Decal") or not head:IsDescendantOf(workspace) then
		return decal -- (a face in a viewport keeps the plain decal)
	end
	local known = cardsOf[head] or {}
	if known[name] and known[name].Parent then
		return known[name]
	end
	if not cardFolder or not cardFolder.Parent then
		cardFolder = Instance.new("Folder")
		cardFolder.Name = "FaceCards"
		cardFolder.Parent = workspace
	end
	local c = Instance.new("Part")
	c.Name = name
	c.Size = head.Size
	c.Transparency = 1
	c.CanCollide = false
	c.CanQuery = false
	c.CanTouch = false
	c.Massless = true
	c.CastShadow = false
	local mesh = head:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		local m = mesh:Clone()
		m.Scale *= 1.02
		m.Parent = c
	else
		c.Size *= 1.02
	end
	local copy = decal:Clone()
	copy.Transparency = 0
	copy.Parent = c
	decal:GetPropertyChangedSignal("Texture"):Connect(function()
		copy.Texture = decal.Texture
	end)
	c.CFrame = head.CFrame * HIDDEN
	local w = Instance.new("Weld")
	w.Name = "CardWeld"
	w.Part0 = head
	w.Part1 = c
	w.C0 = HIDDEN
	w.Parent = c
	c.Parent = cardFolder
	known[name] = copy
	cardsOf[head] = known
	return copy
end

-- The face's own drawing (iris, eyes, nose, mouth) goes on a card as well: on the body a character's
-- decals are baked into its texture at a fraction of their size (blocky up close, the eyes worst of all);
-- on a card they're drawn at their own. The body's copies are hidden (once), the card sits a hair under
-- the lids' card, and it follows the body's layers as a look is tried on.
local FACE_LAYERS = { FaceIris = true, FaceEyes = true, FaceNose = true, FaceMouth = true }
local function faceCard(head: BasePart)
	local known = cardsOf[head] or {}
	cardsOf[head] = known
	local holder: BasePart? = nil
	local function sync(decal: Instance)
		if not decal:IsA("Decal") or not FACE_LAYERS[decal.Name] then
			return
		end
		if not holder or not holder.Parent then
			if not cardFolder or not cardFolder.Parent then
				cardFolder = Instance.new("Folder")
				cardFolder.Name = "FaceCards"
				cardFolder.Parent = workspace
			end
			local c = Instance.new("Part")
			c.Name = "FaceDrawing"
			c.Size = head.Size
			c.Transparency = 1
			c.CanCollide = false
			c.CanQuery = false
			c.CanTouch = false
			c.Massless = true
			c.CastShadow = false
			local mesh = head:FindFirstChildOfClass("SpecialMesh")
			if mesh then
				local m = mesh:Clone()
				m.Scale *= 1.01
				m.Parent = c
			else
				c.Size *= 1.01
			end
			c.CFrame = head.CFrame
			local w = Instance.new("Weld")
			w.Part0 = head
			w.Part1 = c
			w.Parent = c
			c.Parent = cardFolder
			holder = c
		end
		local old = known[decal.Name]
		if old and old.Parent then
			old:Destroy()
		end
		local copy = decal:Clone()
		copy.Transparency = 0
		copy.Parent = holder
		known[decal.Name] = copy
		decal.Transparency = 1
		for _, prop in { "Texture", "Color3", "ZIndex" } do
			decal:GetPropertyChangedSignal(prop):Connect(function()
				(copy :: any)[prop] = (decal :: any)[prop]
			end)
		end
		decal.Destroying:Connect(function()
			copy:Destroy()
		end)
	end
	for _, d in head:GetChildren() do
		sync(d)
	end
	head.ChildAdded:Connect(sync)
end

local function isCold(head: BasePart): boolean
	if workspace:GetAttribute("Cold") then
		return true
	end
	for _, zone in CollectionService:GetTagged("ColdZone") do
		if zone:IsA("BasePart") then
			local p = zone.CFrame:PointToObjectSpace(head.Position)
			local h = zone.Size / 2
			if math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z then
				return true
			end
		end
	end
	return false
end

-- a layer shown or hidden; its patches are skin (whatever skin this head has now) unless `plain`
local function show(decal: Decal?, on: boolean, head: BasePart, plain: boolean?)
	if decal and decal.Parent then
		decal.Color3 = if plain then WHITE else head.Color
		local weld = decal.Parent:FindFirstChild("CardWeld") :: Weld?
		if weld then
			weld.C0 = if on then CFrame.identity else HIDDEN
		else
			decal.Transparency = if on then 0 else 1
		end
	end
end

-- the breath made visible: a puff of mist from the mouth
local function mist(head: BasePart, strength: number)
	local at = Instance.new("Attachment")
	at.Position = Vector3.new(0, -0.36, -0.75)
	at.Parent = head
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(235, 240, 248))
	e.LightInfluence = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.9) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.68), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(0.8, 1.6)
	e.SpreadAngle = Vector2.new(18, 18)
	e.Acceleration = Vector3.new(0, 0.3, 0)
	e.Drag = 1.5
	e.EmissionDirection = Enum.NormalId.Front
	e.Rate = 0
	e.Parent = at
	e:Emit(math.floor(6 * strength))
	task.delay(0.15, function()
		if e.Parent then
			e:Emit(math.floor(4 * strength))
		end
	end)
	Debris:AddItem(at, 2)
end

-- how this body is doing: dead (left so by a scene), shut (downed, dead, or held shut), winded, or fine
local function state(head: BasePart, f): string
	if f.dead then
		return "dead"
	end
	local model = head.Parent
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if f.shut or (humanoid and humanoid.Health <= 0) or (model and model:GetAttribute("Downed")) then
		return "shut"
	end
	local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and root.AssemblyLinearVelocity.Magnitude > 22 then
		f.windedUntil = os.clock() + 5
	end
	return if os.clock() < (f.windedUntil or 0) then "winded" else "fine"
end

local function breathe(head: BasePart, f, seconds: number, misty: boolean)
	show(f.breath, true, head)
	if misty then
		task.delay(seconds * 0.35, mist, head, 1)
	end
	task.delay(seconds, function()
		if faces[head] == f and not f.dead then
			show(f.breath, false, head)
		end
	end)
end

local function layersOf(head: BasePart)
	return { lids = card(head, "FaceLids"), breath = card(head, "FaceBreath"), blank = head:FindFirstChild("FaceBlank"), worry = head:FindFirstChild("FaceWorry") }
end

local function track(head: BasePart)
	-- (only faces out in the world live: in a viewport, any change at all redraws the whole picture, a
	-- 50 ms hitch at every blink, so a painted window's figure holds still, as a painting does)
	if faces[head] or not head:IsA("BasePart") or not head:IsDescendantOf(workspace) then
		return
	end
	-- (the lids' and breath's cards a frame on: a body's arrival, a boss's above all, already fills its frame;
	-- the drawing's card can't wait, it hides the body's own decals in the frame the body is built)
	local f = { blank = head:FindFirstChild("FaceBlank"), worry = head:FindFirstChild("FaceWorry") } :: any
	f.shut = false
	faces[head] = f
	faceCard(head)
	-- blinking
	task.spawn(function()
		task.wait()
		if faces[head] ~= f or not head.Parent then
			return
		end
		f.lids, f.breath = card(head, "FaceLids"), card(head, "FaceBreath")
		if f.dead and not f.blank then
			show(f.lids, true, head)
		end
		if f.dead then
			show(f.breath, true, head)
		end
		local wasShut = false
		while faces[head] == f and head.Parent do
			local s = state(head, f)
			if s == "dead" then
				wasShut = false
				task.wait(0.5)
			elseif s == "shut" then
				if not wasShut then
					show(f.lids, true, head)
					wasShut = true
				end
				task.wait(0.25)
			else
				if wasShut then
					show(f.lids, false, head)
					wasShut = false
				end
				task.wait(if s == "winded" then 1.4 + math.random() * 2 else 2.2 + math.random() * 4)
				if faces[head] ~= f or state(head, f) ~= s then
					continue
				end
				local twice = math.random() < 0.15
				for n = 1, if twice then 2 else 1 do
					show(f.lids, true, head)
					task.wait(0.09 + math.random() * 0.05)
					if not f.dead then
						show(f.lids, false, head)
					end
					if n == 1 and twice then
						task.wait(0.12)
					end
				end
			end
		end
	end)
	-- breathing: only where it would show (out of breath, or in the cold)
	task.spawn(function()
		task.wait(math.random() * 3)
		while faces[head] == f and head.Parent do
			local s = state(head, f)
			if s == "winded" then
				breathe(head, f, 0.45, isCold(head))
				task.wait(0.9 + math.random() * 0.6)
			elseif s == "fine" and isCold(head) then
				breathe(head, f, 0.7, true)
				task.wait(3.2 + math.random() * 2.2)
			else
				task.wait(1)
			end
		end
	end)
end

local function untrack(head: Instance)
	faces[head :: BasePart] = nil
	for _, copy in cardsOf[head :: BasePart] or {} do
		if copy.Parent then
			copy.Parent:Destroy()
		end
	end
	cardsOf[head :: BasePart] = nil
end

-- held shut (sleeping, lying still, dead in a coffin) until opened again: eyes and mouth both
function FaceRig.setShut(head: BasePart?, shut: boolean)
	if not head then
		return
	end
	local f = faces[head] or layersOf(head)
	f.shut = shut
	show(f.lids, shut, head)
	if shut then
		show(f.breath, false, head)
	end
end

-- the eyes of the dead: white, open, the mouth fallen open, and nothing moving (off puts it back)
function FaceRig.setDead(head: BasePart?, dead: boolean)
	if not head then
		return
	end
	local f = faces[head] or layersOf(head)
	f.dead = dead
	show(f.worry, false, head)
	show(f.breath, dead, head)
	if f.blank then
		show(f.lids, false, head)
		show(f.blank, dead, head, true)
	else
		show(f.lids, dead, head) -- (a face with no blank eyes drawn: shut is the best it can do)
	end
end

-- the worried look (brows lifted at the middle, the mouth tight), where the face has one drawn
function FaceRig.setWorried(head: BasePart?, worried: boolean)
	if head then
		local f = faces[head] or layersOf(head)
		show(f.worry, worried, head)
	end
end

-- a look worn over the drawing for a scene (one of DemoConfig.MOODS: a closed mouth, a scream, a
-- smile). Each was drawn for one face, so it only goes on where that face is; nil takes it off
function FaceRig.setMood(head: BasePart?, mood: any?)
	if not head then
		return
	end
	local d = head:FindFirstChild("FaceMood") :: Decal?
	local base = head:FindFirstChild("face") :: Decal?
	if not mood or not base or base.Texture ~= mood.face then
		if d then
			d.Transparency = 1
		end
		return
	end
	if not d then
		d = Instance.new("Decal")
		d.Name = "FaceMood"
		d.Face = Enum.NormalId.Front
		d.ZIndex = 3
		d.Parent = head
	end
	d.Texture = mood.texture
	d.Color3 = head.Color
	d.Transparency = 0
end

-- a breath on cue: a gasp, a shout
function FaceRig.breathe(head: BasePart?, seconds: number, misty: boolean?)
	local f = head and faces[head]
	if f and not f.dead then
		breathe(head :: BasePart, f, seconds, misty == true or isCold(head :: BasePart))
	end
end

-- The heir's eyes kindle the way a vampire's go red, but gold: the irises flash past white (a decal's
-- colour over 1 blooms), burn down to a hot yellow, smoulder a while with a living flicker and go out,
-- sparks lifting off them as they catch. The glow is its own card welded over the head, outside the body
-- as the lids are (nothing on the body changes), and a blink still closes over it.
-- smoulder: how long it burns after the flash (default 2.5 s); only: the one eye that burns (its point in the
-- head), when the glow is a single eye's. Returns quench(seconds): put it out early.
local FLASH = Vector3.new(9, 7.4, 2.6)
local BURN = Vector3.new(3.6, 2.5, 0.5)
local EMBER = Vector3.new(2.4, 1.65, 0.3) -- (still reads as a glow from across a room)
local EYES = { Vector3.new(0.2, 0.12, -0.62), Vector3.new(-0.2, 0.12, -0.62) }
function FaceRig.flare(head: BasePart?, smoulder: number?, only: Vector3?)
	if not head or not head:IsDescendantOf(workspace) then
		return
	end
	local iris = head:FindFirstChild("FaceIris")
	local texture = head:GetAttribute("EyeGlow") or (iris and iris:IsA("Decal") and iris.Texture)
	if typeof(texture) ~= "string" or texture == "" then
		return
	end
	if not cardFolder or not cardFolder.Parent then
		cardFolder = Instance.new("Folder")
		cardFolder.Name = "FaceCards"
		cardFolder.Parent = workspace
	end
	local c = Instance.new("Part")
	c.Name = "EyeFlare"
	c.Size = head.Size
	c.Transparency = 1
	c.CanCollide = false
	c.CanQuery = false
	c.CanTouch = false
	c.Massless = true
	c.CastShadow = false
	local mesh = head:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		local m = mesh:Clone()
		m.Scale *= 1.035
		m.Parent = c
	else
		c.Size *= 1.035
	end
	local glow = Instance.new("Decal")
	glow.Texture = texture
	glow.Face = Enum.NormalId.Front
	glow.Transparency = 1
	glow.Parent = c
	local sparks = {}
	for _, p in if only then { only } else EYES do -- (only: one eye burning, at that point in the head)
		local at = Instance.new("Attachment")
		at.Position = p
		at.Parent = c
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 232, 130), Color3.fromRGB(255, 132, 24))
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new(0, 1)
		e.Lifetime = NumberRange.new(0.45, 1.1)
		e.Speed = NumberRange.new(0.5, 1.6)
		e.SpreadAngle = Vector2.new(40, 40)
		e.EmissionDirection = Enum.NormalId.Front
		e.Acceleration = Vector3.new(0, 1.4, 0)
		e.Drag = 2.5
		e.Rate = 0
		e.Parent = at
		table.insert(sparks, e)
	end
	local lampAt = Instance.new("Attachment")
	lampAt.Position = Vector3.new(0, 0.12, -0.8)
	lampAt.Parent = c
	local lamp = Instance.new("PointLight")
	lamp.Color = Color3.fromRGB(255, 196, 64)
	lamp.Range = 5
	lamp.Brightness = 0
	lamp.Shadows = false
	lamp.Parent = lampAt
	c.CFrame = head.CFrame
	local w = Instance.new("Weld")
	w.Part0 = head
	w.Part1 = c
	w.Parent = c
	c.Parent = cardFolder
	-- (a blink: the lids' card slid out over the face)
	local lids = cardsOf[head] and cardsOf[head].FaceLids
	local lidWeld = lids and lids.Parent and lids.Parent:FindFirstChild("CardWeld") :: Weld?
	local hold = smoulder or 2.5
	local total = 0.7 + hold + 1.4
	for _, e in sparks do
		e:Emit(8)
	end
	task.delay(0.3, function()
		for _, e in sparks do
			if e.Parent then
				e:Emit(4)
			end
		end
	end)
	local t0 = os.clock()
	local quenchAt, quenchFor = nil, 0.1
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local q = if quenchAt then (os.clock() - quenchAt) / quenchFor else 0
		if t >= total or q >= 1 or not c.Parent or not head.Parent then
			conn:Disconnect()
			c:Destroy()
			return
		end
		local col, clear = EMBER, 0
		if t < 0.06 then
			col, clear = FLASH, 1 - t / 0.06 -- (the snap open)
		elseif t < 0.7 then
			local k = (t - 0.06) / 0.64
			col = FLASH:Lerp(BURN, k * k * (3 - 2 * k))
		elseif t < 0.7 + hold then
			local k = math.min(1, (t - 0.7) / math.max(hold * 0.6, 0.1))
			col = BURN:Lerp(EMBER, k) * (1 + 0.09 * math.sin(t * 17) + 0.06 * math.sin(t * 6.3 + 1))
		else
			clear = (t - 0.7 - hold) / 1.4
		end
		clear = math.max(clear, q)
		glow.Color3 = Color3.new(col.X, col.Y, col.Z)
		glow.Transparency = if lidWeld and lidWeld.C0 == CFrame.identity then 1 else clear
		lamp.Brightness = col.X * 0.25 * (1 - clear)
	end)
	return function(seconds: number?)
		quenchAt, quenchFor = os.clock(), math.max(seconds or 0.1, 0.02)
	end
end

for _, head in CollectionService:GetTagged("LivingFace") do
	task.spawn(track, head)
end
CollectionService:GetInstanceAddedSignal("LivingFace"):Connect(track)
CollectionService:GetInstanceRemovedSignal("LivingFace"):Connect(untrack)

return FaceRig
