--!nonstrict
-- Kit
-- Small shared helpers for the demo client: the sound library, one-shot and looping sounds,
-- tweens, and the parchment-and-ember UI look from the Ui module beside it (once Thornmarch's own).

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")

local Kit = {}
Kit.Ui = require(script.Parent.Ui)
local LIGHT = require(game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("DemoConfig")).FX.light -- (P8b: the effect light limits)

-- the demo's darker look: obsidian, bone and a dying ember
Kit.C = {
	VOID = Color3.fromRGB(9, 7, 9),
	GLASS = Color3.fromRGB(16, 10, 11),
	BONE = Color3.fromRGB(232, 222, 200),
	ASH = Color3.fromRGB(146, 134, 124),
	EMBER = Color3.fromRGB(232, 92, 46),
	EMBER_DIM = Color3.fromRGB(124, 44, 28),
	SOUL = Color3.fromRGB(255, 160, 96),
	BLOOD = Color3.fromRGB(150, 22, 26),
	GOLD = Color3.fromRGB(226, 182, 92),
	STAMINA = Color3.fromRGB(214, 200, 160),
}

-- Pro Sound Effects and APM Music are licensed for every experience
Kit.SOUNDS = {
	swing = "rbxassetid://9119710806",
	swingHeavy = "rbxassetid://5789211405",
	clang = "rbxassetid://9119072660",
	clangBig = "rbxassetid://9119072674",
	steel = "rbxassetid://9119747138",
	bone = "rbxassetid://9113542363",
	boneBig = "rbxassetid://9113542694",
	thud = "rbxassetid://9119330368",
	grind = "rbxassetid://9113807062",
	heartbeat = "rbxassetid://176554627",
	drips = "rbxassetid://9126190654",
	boom = "rbxassetid://9038129641",
	drum = "rbxassetid://1842312348",
	flame = "rbxassetid://9125646918",
	fade = "rbxassetid://9125646705",
	cloth = "rbxassetid://101062571499292",
	wind = "rbxassetid://9125742262",
	bell = "rbxassetid://9113804436",
	warcry = "rbxassetid://9114360647", -- a crowd of men shouting (Pro Sound Effects)
	yell = "rbxassetid://9125652666", -- one man's short yell (Pro Sound Effects); slowed, it is a scream
	rain = "rbxassetid://9112854469", -- rain on water, a minute's loop (Pro Sound Effects)
	click = "rbxasset://sounds/clickfast.wav",
	thornCrack = "rbxassetid://9126239755",
	rumble = "rbxassetid://9118666800",
	step = "rbxassetid://140594308250996",
	step2 = "rbxassetid://87061775498714",
	bossMusic = "rbxassetid://1836104000",
	slide = "rbxassetid://6429226498", -- from Workspace.SlideNEW
	paper = "rbxassetid://125259363733255",
	splash = "rbxassetid://9125703162",
	bubbles = "rbxassetid://9125409816",
	bubbleBurst = "rbxassetid://9120310416",
	whoosh = "rbxassetid://9113840530", -- cloth through air: a note onto its pin, a dodge
	-- steel and what it does (all Pro Sound Effects; swap any id here and the whole game follows)
	swing2 = "rbxassetid://9119710804", -- Swish Thin 2
	swing3 = "rbxassetid://9119710834", -- Swish Thin 3
	slice = "rbxassetid://9119746598", -- Sword Hit 1: a slice, a hit, the blade's shing
	slice2 = "rbxassetid://9119746592", -- Sword Hit 2
	clash = "rbxassetid://9119747120", -- Sword Impact 102: metal on metal
	ring = "rbxassetid://9119747485", -- Sword Long Metallic Ring Decay 3: a blade left ringing (cut short with Kit.tail)
	ring2 = "rbxassetid://9119747724", -- ...Decay 4
	ring3 = "rbxassetid://9119747736", -- ...Decay 5
	bodyFall = "rbxassetid://9113472000", -- Body Fall Master 7
	weight = "rbxassetid://9119330368", -- (the thud again, under its own name: asked for low, it is the weight under a blow)
}

----- Sound: the mix -----
-- Every sound belongs to a group and sits in it at its own level (a scale on whatever volume it is
-- asked for). Steel pushes the world and the music down under it for as long as it rings (a
-- side-chained compressor on each), so a fight is heard clean. Anything not named is World, at 1.
local MIX: { [string]: { [string]: number } } = {
	Combat = { swing = 0.8, swingHeavy = 0.9, slice = 0.85, clash = 0.85, steel = 0.85, ring = 0.5, clang = 0.6, clangBig = 0.55, bone = 0.55, boneBig = 0.55, thud = 0.8, bodyFall = 0.8, weight = 0.9, gore = 0.7, parry = 0.9, guard = 0.7, dash = 0.7, flick = 0.6, lance = 0.7, draw = 0.6, sheathe = 0.6 },
	Scene = { boom = 0.35, drum = 0.5, bell = 0.55, warcry = 0.5, yell = 1, heartbeat = 0.6, flame = 0.45, fade = 0.45, rumble = 0.55, thornCrack = 0.6, grind = 0.6 },
	Ui = { click = 0.7, paper = 0.8 },
	Music = { bossMusic = 0.7 },
	World = { wind = 0.45, rain = 0.7 },
	MagicFlourish = {}, -- (WeaveFx's tier takes: ducked under Combat, heard no farther than it)
}
-- one name, several takes: never the same one twice running
Kit.SETS = {
	swing = { "swing", "swing2", "swing3" },
	swingHeavy = { "swing", "swing2", "swing3" }, -- (the same swishes, lower and slower)
	slice = { "slice", "slice2" },
	clash = { "clash", "steel" },
	ring = { "ring", "ring2", "ring3" },
}
local PITCH = { swingHeavy = 0.8 }

-- The sound pack (ReplicatedStorage.Demo.Sounds): every take of a kind of sound, so nothing is heard
-- twice running (five slashes, five clashes, three steps for each ground...). A name here plays one
-- of its takes; the ids come from the pack's own Sounds, so swap one there and the game follows. A
-- take the pack turned down (its Volume under 1) is played that much softer.
local PACK = {
	swing = { "SwordSlash1", "SwordSlash2", "SwordSlash3", "SwordSlash4", "SwordSlash5", "SwordSlash6", "SwordSlash7" },
	swingHeavy = { "BigSlash1", "BigSlash2", "BigSlash3", "BigSlash4" },
	slice = { "SwordHit1", "SwordHit2", "SwordHit3", "SwordHit4" },
	clash = { "SwordClash1", "SwordClash2", "SwordClash3", "SwordClash4", "SwordClash5" },
	thud = { "Punch1", "Punch2", "Punch3", "Punch4", "Punch5" },
	weight = { "HeavyPunch1", "HeavyPunch2", "HeavyPunch3", "HeavyPunch4", "HeavyPunch5" },
	gore = { "BloodyHit1", "BloodyHit2", "BloodyHit3" },
	whoosh = { "WooshLong1", "WooshLong2", "WooshLong3", "WooshLong4" },
	flick = { "Woosh1", "Woosh2", "Woosh3", "Woosh4" },
	dash = { "Dash", "FastShunpo" },
	cloth = { "StepFabric1", "StepFabric2", "StepFabric3" },
	parry = { "Parry" },
	guard = { "BlockPunch1", "BlockPunch2", "BlockPunch3", "BlockPunch4" },
	draw = { "KatanaUnshealth" },
	sheathe = { "KatanaShealth" },
	drink = { "Drink" },
	spell = { "GenericSpell", "EnergyPush", "Impulse" },
	lance = { "BulletWoosh1", "BulletWoosh2", "BulletWoosh3" },
	alarm = { "KatanaUnshealth" }, -- (the watch's blades coming out: you're hunted)
	stoneDoor = { "StoneDoor" },
	campfire = { "Campfire" },
	flame = { "FlameMagic", "FlameBurst" },
	-- what the feet meet
	stepStone = { "StepStone1", "StepStone2", "StepStone3" },
	stepGrass = { "StepGrass1", "StepGrass2", "StepGrass3", "GrassStep" },
	stepWood = { "StepWood1", "StepWood2", "StepWood3" },
	stepIron = { "StepIron1", "StepIron2", "StepIron3" },
	stepSnow = { "StepSnow1", "StepSnow2", "StepSnow3" },
	stepIce = { "StepIce1", "StepIce2", "StepIce3" },
	stepFabric = { "StepFabric1", "StepFabric2", "StepFabric3" },
}
local GAIN: { [string]: number } = {}
do
	local pack = game:GetService("ReplicatedStorage"):WaitForChild("Demo"):FindFirstChild("Sounds")
	for name, takes in if pack then PACK else {} do
		local have = {}
		for _, take in takes do
			local s = pack:FindFirstChild(take)
			if s and s:IsA("Sound") and s.SoundId ~= "" then
				Kit.SOUNDS[take] = s.SoundId
				GAIN[take] = math.min(1, s.Volume) ^ 0.5
				table.insert(have, take)
			end
		end
		if #have > 0 then
			Kit.SETS[name] = have
		end
	end
	-- (fire keeps its old take among the pack's)
	if Kit.SETS.flame then
		table.insert(Kit.SETS.flame, "flame")
	end
	-- (the pack's stone steps are one sound three times: the old stone takes join them)
	if Kit.SETS.stepStone then
		table.insert(Kit.SETS.stepStone, "step")
		table.insert(Kit.SETS.stepStone, "step2")
	end
end

local groups: { [string]: SoundGroup } = {}
local mixOf: { [string]: { any } } = {} -- name -> { its group, its level }
for groupName, names in MIX do
	local g = SoundService:FindFirstChild("Demo" .. groupName) :: SoundGroup?
	if not g then
		g = Instance.new("SoundGroup")
		g.Name = "Demo" .. groupName
		g.Parent = SoundService
	end
	groups[groupName] = g :: SoundGroup
	for name, level in names do
		mixOf[name] = { g, level }
	end
end
for _, under in { "World", "Music", "MagicFlourish" } do
	if not groups[under]:FindFirstChildOfClass("CompressorSoundEffect") then
		local c = Instance.new("CompressorSoundEffect")
		c.Threshold, c.Ratio, c.Attack, c.Release, c.GainMakeup = -30, 4, 0.01, 0.45, 0
		c.SideChain = groups.Combat
		c.Parent = groups[under]
	end
end

-- a name played from part of an atlas (WeaveFx): name -> its PlaybackRegion (and LoopRegion, when looped)
Kit.REGION = {} :: { [string]: NumberRange }
-- a name joins a mix group at a level (WeaveFx's atlas takes)
function Kit.mix(name: string, group: string, level: number)
	mixOf[name] = { groups[group], level }
end

local lastAt: { [string]: number } = {}
local lastTake: { [string]: string } = {}
-- (protocol v2) takes that are a PvP tell keep their level when two casters overlap (no crowd damping), and an atlas id
-- that many takes share keeps more pooled Sounds than 4. Filled by their owners (WeaveFx)
Kit.NOCROWD = {} :: { [string]: boolean }
Kit.RANGE = {} :: { [string]: { number } } -- (SwordSfx) set -> { volume lo, hi, pitch lo, hi }
Kit.POOL = {} :: { [string]: number }

-- (a few Sounds kept per id and replayed: a fresh Sound per blow was a hitch in a busy fight)
local soundPool: { [string]: { Sound } } = {}
local soundUse: { [Sound]: number } = setmetatable({}, { __mode = "k" }) :: any
local function freeSound(id: string): Sound
	local list = soundPool[id]
	if not list then
		list = {}
		soundPool[id] = list
	end
	for i = #list, 1, -1 do
		local s = list[i]
		if s.Parent == nil then
			table.remove(list, i) -- (the part it sat in was destroyed)
		elseif not s.IsPlaying then
			return s
		end
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	if #list < (Kit.POOL[id] or 4) then
		table.insert(list, s)
	else
		Debris:AddItem(s, 8)
	end
	return s
end

-- every sound id the kit knows, fetched before the first fight needs it (Boot calls this once)
function Kit.preload()
	local ids, seen = {}, {}
	for _, id in Kit.SOUNDS do
		if not seen[id] then
			seen[id] = true
			-- (as Sounds: a bare id string is fetched as an image, and every one logs a type mismatch)
			local s = Instance.new("Sound")
			s.SoundId = id
			table.insert(ids, s)
		end
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, ids)
end

-- One-shot. at: a BasePart or Attachment for a 3D sound, nil for a flat one
function Kit.sound(name: string, at: Instance?, volume: number?, pitch: number?): Sound
	local take = name
	local set = Kit.SETS[name]
	if set then
		repeat
			take = set[math.random(#set)]
		until #set < 2 or take ~= lastTake[name]
		lastTake[name] = take
	end
	local mix = mixOf[name] or mixOf[take]
	local now = os.clock()
	-- (the same sound again in the same breath sits under the first, not on top of it)
	local crowd = if not Kit.NOCROWD[name] and now - (lastAt[name] or 0) < 0.07 then 0.3 else 1
	lastAt[name] = now
	local s = freeSound(Kit.SOUNDS[take] or take)
	soundUse[s] = (soundUse[s] or 0) + 1
	s.Looped = false
	local region = Kit.REGION[take]
	s.PlaybackRegionsEnabled = region ~= nil
	if region then
		s.PlaybackRegion, s.LoopRegion = region, region
	end
	s.TimePosition = if region then region.Min else 0
	local range = Kit.RANGE[name] -- (SwordSfx: a set's own volume and pitch range, drawn fresh each play)
	s.Volume = (volume or 0.6) * (if mix then mix[2] else 1) * crowd * (GAIN[take] or 1) * (if range then range[1] + math.random() * (range[2] - range[1]) else 1)
	s.PlaybackSpeed = (pitch or 1) * (PITCH[name] or 1) * (if range then range[3] + math.random() * (range[4] - range[3]) else 0.94 + math.random() * 0.12)
	s.SoundGroup = if mix then mix[1] else groups.World
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 8
	s.RollOffMaxDistance = if mix and (mix[1] == groups.Combat or mix[1] == groups.MagicFlourish) then 80 else 120
	s.Parent = at or SoundService
	s:Play()
	if Kit.LOG then -- (tests: a table here logs every take played; nil in play)
		table.insert(Kit.LOG, { os.clock(), name, s.SoundId, math.floor(s.Volume * 1000) / 1000 })
	end
	return s
end
Kit.LOG = nil :: { any }?

-- Somebody else's fight, heard from where you stand: only if it is near, and never a clatter of
-- them (one such sound each third of a second at most, however many blows are landing).
local othersAt = 0
function Kit.others(name: string, at: Instance?, volume: number?, pitch: number?)
	local now = os.clock()
	local where = if at and at:IsA("BasePart") then at.Position elseif at and at:IsA("Attachment") then at.WorldPosition else nil
	if now - othersAt < 0.33 or (where and (where - workspace.CurrentCamera.CFrame.Position).Magnitude > 60) then
		return
	end
	othersAt = now
	Kit.sound(name, at, volume, pitch)
end

-- lets a long sound ring for `hold` seconds, then fades it out over `fade`
function Kit.tail(s: Sound, hold: number, fade: number)
	local use = soundUse[s]
	task.delay(hold, function()
		-- (pooled: stop it rather than destroy it, unless it has since been handed to another call)
		if s.Parent and soundUse[s] == use then
			local t = TweenService:Create(s, TweenInfo.new(fade), { Volume = 0 })
			t:Play()
			t.Completed:Connect(function()
				if soundUse[s] == use then
					s:Stop()
				end
			end)
		end
	end)
end

local loops: { [string]: Sound } = {}

-- A flat looping sound (music, ambience), faded to volume; returns the Sound
function Kit.loop(name: string, volume: number, fade: number?): Sound
	local mix = mixOf[name]
	local s = loops[name]
	if not s then
		s = Instance.new("Sound")
		s.SoundId = Kit.SOUNDS[name] or name
		s.Looped = true
		s.Volume = 0
		s.SoundGroup = if mix then mix[1] else groups.World
		s.Parent = SoundService
		loops[name] = s
	end
	if not s.IsPlaying then
		s:Play()
	end
	TweenService:Create(s, TweenInfo.new(fade or 1.5), { Volume = volume * (if mix then mix[2] else 1) }):Play()
	return s
end

function Kit.stopLoop(name: string, fade: number?)
	local s = loops[name]
	if not s then
		return
	end
	local t = TweenService:Create(s, TweenInfo.new(fade or 1.5), { Volume = 0 })
	t:Play()
	t.Completed:Connect(function()
		if s.Volume == 0 then
			s:Stop()
		end
	end)
end

function Kit.tween(inst: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

-- every visible part of a model (body, clothes, weapon, accessories)
function Kit.parts(model: Instance): { BasePart }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			table.insert(out, d)
		end
	end
	return out
end

----- Pooled effects -----
-- One anchored holder per preset under the camera, its emitters and light made once: an effect moves
-- it and Emits. (A Part, emitter and light made and destroyed per blow was a hitch in every busy fight.)
-- Thrown particles stay where they were thrown when the holder moves on, but Color/Size/Transparency
-- act on live particles too, so each look gets an emitter of its own.
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
-- the Blender sprites (emb_assets/textures, texgen.py): white, shape in alpha, so an emitter's Color tints them
Kit.ART = {
	flare = "rbxassetid://92760930869104", -- fx_spark_flare: glints, the parry shine, clashes
	ember = "rbxassetid://117356506915667", -- fx_ember_mote
	dust = "rbxassetid://94461668774183", -- fx_dust_puff
}
local fxFolder: Folder? = nil
local function folder(): Folder
	if not fxFolder or not fxFolder.Parent then
		local f = Instance.new("Folder")
		f.Name = "KitFx"
		f.Parent = workspace.CurrentCamera
		fxFolder = f
	end
	return fxFolder :: Folder
end

local holders: { [string]: BasePart } = {}
local function holder(name: string): BasePart
	local h = holders[name]
	if not h or not h.Parent then
		h = Instance.new("Part")
		h.Name = name
		h.Anchored, h.CanCollide, h.CanQuery, h.CanTouch = true, false, false, false
		h.Transparency = 1
		h.Size = Vector3.new(0.2, 0.2, 0.2)
		local l = Instance.new("PointLight")
		l.Enabled = false
		l.Shadows = false
		l.Parent = h
		h.Parent = folder()
		holders[name] = h
	end
	return h :: BasePart
end

local emitters: { [string]: ParticleEmitter } = {}
local function emitterFor(preset: string, key: string, at: CFrame, build: (ParticleEmitter) -> ()): ParticleEmitter
	local h = holder(preset)
	h.CFrame = at
	local id = preset .. "/" .. key
	local e = emitters[id]
	if not e or e.Parent ~= h then
		e = Instance.new("ParticleEmitter")
		e.Rate = 0
		build(e)
		e.Parent = h
		emitters[id] = e
	end
	return e :: ParticleEmitter
end
Kit.emitterFor = emitterFor -- (WeaveFx's flourish particles share the pool)

local glowToken: { [PointLight]: number } = {}
local function glow(h: BasePart, color: Color3, brightness: number, range: number, time: number, cap: number?)
	local l = h:FindFirstChildOfClass("PointLight") :: PointLight
	local token = (glowToken[l] or 0) + 1
	glowToken[l] = token
	time = math.min(time, LIGHT.life)
	l.Color, l.Range, l.Brightness, l.Enabled = color, math.min(range, LIGHT.range), math.min(brightness, cap or LIGHT.brightness), true
	Kit.tween(l, time, { Brightness = 0 })
	task.delay(time + 0.05, function()
		if glowToken[l] == token then
			l.Enabled = false
		end
	end)
end

-- a short flash of light at a point (four pooled lights, taken in turn); cap: a PvP read's higher limit (LIGHT.tell)
local flashTurn = 0
function Kit.flash(at: Vector3, color: Color3, brightness: number, range: number, time: number, cap: number?)
	flashTurn = flashTurn % 4 + 1
	local h = holder("Flash" .. flashTurn)
	h.CFrame = CFrame.new(at)
	glow(h, color, brightness, range, time, cap)
end

-- a short-lived spray of sparks
function Kit.spark(at: Vector3, color: Color3, count: number, speed: number?, size: number?)
	local e = emitterFor("Spark", color:ToHex() .. (size or 0.35), CFrame.new(at), function(e)
		e.Color = ColorSequence.new(color)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Texture = Kit.ART.ember
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size or 0.35), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new(0, 1)
		e.Lifetime = NumberRange.new(0.15, 0.4)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Drag = 6
	end)
	e.Speed = NumberRange.new((speed or 22) * 0.5, speed or 22)
	e:Emit(count)
	glow(holders.Spark, color, 3, 10, 0.25)
end

-- Fire, wherever it burns, is the lantern's: its layers of flame, glow, sparks, embers and smoke
-- (Assets.VFX.LanternFlame, copied from the lantern in the demo map), set on a part and scaled to it.
-- They burn from the whole part, so a blade burns along its length. opts: tint (recolour the
-- bright layers), rate (more or fewer), smoke (the dark smoke's rate on its own), noLight, seconds (burn that
-- long, then let the last particles die out). Returns what it made.
local flameTemplate: BasePart? = nil
local function scaleSeq(seq: NumberSequence, s: number): NumberSequence
	local keys = {}
	for _, kp in seq.Keypoints do
		table.insert(keys, NumberSequenceKeypoint.new(kp.Time, kp.Value * s, kp.Envelope * s))
	end
	return NumberSequence.new(keys)
end
local function tintSeq(seq: ColorSequence, tint: Color3): ColorSequence
	local keys = {}
	for _, kp in seq.Keypoints do
		local c = kp.Value
		-- the smoke stays dark; anything lit takes the tint, keeping its brightness
		local bright = math.max(c.R, c.G, c.B)
		table.insert(keys, ColorSequenceKeypoint.new(kp.Time, if bright < 0.15 then c else Color3.new(tint.R * bright, tint.G * bright, tint.B * bright)))
	end
	return ColorSequence.new(keys)
end
function Kit.flame(host: BasePart, scale: number, opts: { [string]: any }?): { Instance }
	local o = opts or {}
	if not flameTemplate then
		local demo = game:GetService("ReplicatedStorage"):WaitForChild("Demo")
		flameTemplate = demo:WaitForChild("Assets"):WaitForChild("VFX"):WaitForChild("LanternFlame") :: BasePart
	end
	local made = {}
	-- (the template is a campfire: a smaller flame is dimmer and thinner as well as smaller, and its
	-- light shorter and softer, or a torch burns like a bonfire squeezed into a point)
	local k = math.clamp(scale, 0.15, 1.6)
	for _, src in (flameTemplate :: BasePart):GetChildren() do
		if src:IsA("ParticleEmitter") then
			local e = src:Clone()
			e.Size = scaleSeq(src.Size, scale)
			e.Speed = NumberRange.new(src.Speed.Min * scale ^ 0.6, src.Speed.Max * scale ^ 0.6)
			e.Acceleration = src.Acceleration * scale
			e.Rate = src.Rate * (o.rate or 1) * math.clamp(k ^ 0.5, 0.45, 1.2)
			if o.smoke and src.LightEmission == 0 and math.max(src.Color.Keypoints[1].Value.R, src.Color.Keypoints[1].Value.G, src.Color.Keypoints[1].Value.B) < 0.15 then
				e.Rate *= o.smoke -- (P8: a small fire, not a smoke puff)
			end
			e.Brightness = src.Brightness * 0.45 * math.min(1, k) ^ 0.6
			e.LightEmission = math.min(src.LightEmission * 0.7, LIGHT.emission)
			if o.tint then
				e.Color = tintSeq(src.Color, o.tint)
			end
			e.Parent = host
			table.insert(made, e)
		elseif src:IsA("PointLight") and not o.noLight then
			local l = src:Clone()
			l.Range = src.Range * math.clamp(scale, 0.3, 2)
			l.Brightness = math.min(src.Brightness * 0.5 * math.clamp(k, 0.35, 1), LIGHT.brightness)
			if o.tint then
				l.Color = o.tint
			end
			l.Parent = host
			table.insert(made, l)
		end
	end
	if o.seconds then
		task.delay(o.seconds, function()
			for _, inst in made do
				if inst:IsA("ParticleEmitter") then
					inst.Enabled = false
				elseif inst:IsA("PointLight") then
					Kit.tween(inst, 0.6, { Brightness = 0 })
				end
				Debris:AddItem(inst, 6)
			end
		end)
	end
	return made
end

-- steel on steel: sparks that fly as streaks, and fall
function Kit.steel(at: Vector3, count: number, speed: number?)
	local e = emitterFor("Steel", "", CFrame.new(at), function(e)
		e.Texture = "rbxassetid://121042910547963" -- (tx_spark_streak; sword polish 12-08: streaks under the bloom, not sparkle fans)
		e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 160)), ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 176, 100)), ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 70, 20)) })
		e.LightEmission, e.LightInfluence = 0.5, 0
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 0.6) })
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0.04) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.2, 0.55)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0, -80, 0)
		e.Drag = 2.5
	end)
	e.Speed = NumberRange.new((speed or 40) * 0.45, speed or 40)
	e:Emit(count)
end

-- blood: dark drops thrown along `dir` (up, if none is given), stretched as they fly, that fall
function Kit.blood(at: Vector3, dir: Vector3?, count: number)
	local e = emitterFor("Blood", "", CFrame.lookAlong(at, dir or Vector3.yAxis), function(e)
		e.Texture = SPARKLE
		e.Color = ColorSequence.new(Color3.fromRGB(160, 12, 16), Color3.fromRGB(86, 4, 8))
		e.LightEmission, e.LightInfluence = 0, 0.4
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.4) })
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.17), NumberSequenceKeypoint.new(1, 0.07) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.1), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.35, 0.7)
		e.Speed = NumberRange.new(8, 22)
		e.SpreadAngle = Vector2.new(38, 38)
		e.Acceleration = Vector3.new(0, -60, 0)
		e.EmissionDirection = Enum.NormalId.Front
	end)
	e:Emit(count)
end

-- the instant two blades meet and one is turned: a small hot flash where they met, its light on
-- whatever is near, sparks flung out and a few that fall, and the colour knocked out of the world
-- for a blink. (No rings or glows: steel throws sparks, and that is all it throws.)
-- (one blink kept in Lighting and tweened: adding or removing a post effect costs a frame)
local blink = Lighting:FindFirstChild("ClashBlink") :: ColorCorrectionEffect?
if not blink then
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "ClashBlink"
	cc.Parent = Lighting
	blink = cc
end
local starPart: BasePart? = nil
function Kit.clashBurst(at: Vector3)
	local star = starPart
	if not star or not star.Parent then
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(255, 244, 222)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.CastShadow = false
		p.Transparency = 1
		p.Parent = folder()
		starPart, star = p, p
	end
	local s = star :: BasePart
	s.Size = Vector3.new(0.3, 0.3, 0.3)
	s.Transparency = 0.15
	s.CFrame = CFrame.new(at)
	Kit.tween(s, 0.1, { Size = Vector3.new(0.9, 0.9, 0.9), Transparency = 1 })
	Kit.flash(at, Color3.fromRGB(255, 236, 200), 1.5, 8, 0.1, LIGHT.tell) -- (polish 12-08: a spark of light, not a lamp)
	Kit.steel(at, 16, 50)
	-- (the few that hang in the air a moment, and drop)
	local slow = emitterFor("Clash", "", CFrame.new(at), function(e)
		e.Texture = Kit.ART.flare
		e.Color = ColorSequence.new(Color3.fromRGB(255, 214, 140), Color3.fromRGB(200, 80, 24))
		e.LightEmission, e.LightInfluence = 1, 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.13), NumberSequenceKeypoint.new(1, 0.03) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.3), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.6, 1.1)
		e.Speed = NumberRange.new(6, 15)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0, -42, 0)
		e.Drag = 1.5
	end)
	slow:Emit(10)
	local cc = blink :: ColorCorrectionEffect
	cc.Contrast, cc.Saturation, cc.Brightness = 0.22, -0.6, 0.02
	Kit.tween(cc, 0.16, { Contrast = 0, Saturation = 0, Brightness = 0 })
end

-- a guard beaten in: an orange-white flash and a double burst of steel, so it never reads as a late block
function Kit.guardBreak(pos: Vector3)
	Kit.flash(pos, Color3.fromRGB(255, 200, 140), 6, 14, 0.35, LIGHT.tell)
	Kit.steel(pos, 20, 44)
	Kit.steel(pos, 20, 66)
end

-- One Highlight per model, made once and reused (a new Highlight per hit was costly, and they cap at 31)
local lit: { [Instance]: { h: Highlight, token: number } } = setmetatable({}, { __mode = "k" }) :: any
function Kit.highlight(model: Instance, color: Color3, duration: number)
	local rec = lit[model]
	if not rec or rec.h.Parent ~= model then
		local h = Instance.new("Highlight")
		h.OutlineTransparency = 1
		h.FillTransparency = 1
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Enabled = false
		h.Parent = model
		rec = { h = h, token = 0 }
		lit[model] = rec
	end
	local r = rec :: { h: Highlight, token: number }
	r.token += 1
	local token = r.token
	r.h.FillColor = color
	r.h.FillTransparency = 0.6
	r.h.Enabled = true
	Kit.tween(r.h, duration, { FillTransparency = 1 })
	task.delay(duration + 0.05, function()
		if r.token == token then
			r.h.Enabled = false
		end
	end)
end

-- The parry's sparks (Assets.VFX.ParryParticle; ParryParticleRed for a parry that failed): a few
-- glowing shards flung out from where the blades met, each drawing its trail, and one burst.
-- (seven of each kept and flung again; a late fade checks the shard hasn't been flung since)
local parrySrc: { [string]: BasePart } = {}
local shards: { [string]: { BasePart } } = {}
local shardGen: { [BasePart]: number } = {}
local function shardsOf(name: string): { BasePart }?
	local list = shards[name]
	if list and list[1].Parent then
		return list
	end
	local src = parrySrc[name]
	if not src then
		local vfx = game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("Assets"):WaitForChild("VFX")
		src = vfx:FindFirstChild(name) :: BasePart
		if not src then
			return nil
		end
		parrySrc[name] = src
	end
	list = {}
	for i = 1, 7 do
		local shard = src:Clone()
		shard.Anchored, shard.CanCollide, shard.CanQuery, shard.CanTouch = true, false, false, false
		shard.Transparency = 1
		for _, d in shard:GetDescendants() do
			if d:IsA("Trail") or d:IsA("PointLight") then
				d.Enabled = false
			end
		end
		shard.Parent = folder()
		list[i] = shard
	end
	shards[name] = list
	return list
end
function Kit.parryFx(at: Vector3, failed: boolean?)
	local name = if failed then "ParryParticleRed" else "ParryParticle"
	local list = shardsOf(name)
	if not list then
		return
	end
	local src = parrySrc[name]
	local srcLight = src:FindFirstChildWhichIsA("PointLight", true)
	for i = 1, (if failed then 5 else 7) do
		local shard = list[i]
		local gen = (shardGen[shard] or 0) + 1
		shardGen[shard] = gen
		local trail = shard:FindFirstChildWhichIsA("Trail", true)
		if trail then
			trail.Enabled = false
		end
		local dir = Vector3.new(math.random() - 0.5, math.random() * 0.9 - 0.15, math.random() - 0.5).Unit
		-- (its length is its Y: laid along the way it flies)
		shard.CFrame = CFrame.lookAlong(at, dir) * CFrame.Angles(-math.pi / 2, 0, 0)
		shard.Transparency = src.Transparency
		if trail then
			trail:Clear()
			trail.Enabled = true
		end
		if i == 1 then
			local burst = shard:FindFirstChildWhichIsA("ParticleEmitter", true)
			if burst then
				burst:Emit(if failed then 10 else 16)
			end
			local light = shard:FindFirstChildWhichIsA("PointLight", true)
			if light and srcLight then
				light.Brightness = math.min(srcLight.Brightness, LIGHT.tell)
				light.Enabled = true
				Kit.tween(light, 0.3, { Brightness = 0 })
			end
		end
		Kit.tween(shard, 0.26 + math.random() * 0.1, { CFrame = shard.CFrame + dir * (2.4 + math.random() * 3.2) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(0.22, function()
			if shardGen[shard] == gen then
				Kit.tween(shard, 0.2, { Transparency = 1 })
			end
		end)
		task.delay(1.3, function()
			if shardGen[shard] == gen then
				for _, d in shard:GetDescendants() do
					if d:IsA("Trail") or d:IsA("PointLight") then
						d.Enabled = false
					end
				end
			end
		end)
	end
end

-- a soft dust or mist puff
function Kit.puff(at: Vector3, color: Color3, count: number, size: number?)
	local s = size or 1
	local e = emitterFor("Puff", color:ToHex() .. s, CFrame.new(at), function(e)
		e.Color = ColorSequence.new(color)
		e.LightInfluence = 0.6
		e.Texture = Kit.ART.dust
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, s * 0.6), NumberSequenceKeypoint.new(1, s * 2) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.6, 1.2)
		e.Speed = NumberRange.new(2, 6)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Drag = 3
	end)
	e:Emit(count)
end

return Kit
