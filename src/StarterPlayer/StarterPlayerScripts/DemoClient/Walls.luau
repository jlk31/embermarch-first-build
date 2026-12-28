--!nonstrict
-- Walls
-- The Inner Hall on your screen (P1, progression_plan 5): a dim and the room's own light while you are in a Wall
-- (the InTrial attribute), the room's beats from the server (Fx "Wall"), and the reward moment when a Wall breaks.
-- Meditate and Wake are server ProximityPrompts, so key, touch and gamepad already work (Hud draws and taps them).
-- The owner's rule: no two Walls alike, each one cooler than the last. ROOMS and MOMENT get a row per Wall. The
-- asserts below refuse a room that looks like the last one, and a moment that does not top the last one.
-- The Path Choice (pc_p3_spec 3) lives here too: the Crossing's room row, its altar cards, the grasp's feel (the Grasp
-- prompt's hold sends GraspStart and GraspEnd; the server times it), and the Choice moment.
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local modules = script.Parent
local Kit = require(modules.Kit)
local State = require(modules.State)
local Hud = require(modules.Hud)
local Cloth = require(modules.Cloth)
local CameraRig = require(modules.CameraRig)
local Realm = require(modules.Realm)
local Standard = require(modules.Standard)
local Card = require(modules.Card)
local EmberCoreFx = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("EmberCoreFx"))
local CardText = require(ReplicatedStorage.Demo:WaitForChild("CardText"))
local DemoConfig = require(ReplicatedStorage.Demo:WaitForChild("DemoConfig"))
local WeaveShared = require(ReplicatedStorage.Demo:WaitForChild("Weave")) -- (the lantern root's first spells)
local Rolls = require(ReplicatedStorage.Demo:WaitForChild("Rolls"))
local CORE = ReplicatedStorage.Demo:WaitForChild("ProgressionAssets"):WaitForChild("EmberCore")

local Ui = Kit.Ui
local player = Players.LocalPlayer

local Walls = {}

local GOLD = Realm.GOLD
local KINDLE = Color3.fromRGB(255, 212, 150) -- (the light in the Veil's iris)
local RED = Color3.fromRGB(200, 40, 30)
local INK = Color3.fromRGB(8, 7, 10)
local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII" }

-- (P8b moods: each place changes one thing. bed: the looped sounds heard there, name = { volume, pitch }; sky: the
-- Lighting ambients (and ClockTime) while you are in it; skybox: the Sky's faces there. The Thicket's pale shaft and petals, and the Hedge's post fires, are in the rooms)
local NOON_SIDE = "rbxassetid://130331182963193" -- (the glass hall's sky: apricot horizon, rose above, warm mauve zenith; ReflectionThatCasts/Sky*.png)
local NOON_SKY = { SkyboxBk = NOON_SIDE, SkyboxFt = NOON_SIDE, SkyboxLf = NOON_SIDE, SkyboxRt = NOON_SIDE, SkyboxUp = "rbxassetid://102932695855970", SkyboxDn = "rbxassetid://103061380687347", CelestialBodiesShown = false, StarCount = 0 }
local ROOMS = {
	["thorn.t1"] = { name = "The Thicket Test", sub = "No arts. Fell the three, then the knight. Keep off the ground that glows.", color = Color3.fromRGB(96, 90, 116), decay = Color3.fromRGB(140, 60, 30), density = 0.3, haze = 1, tint = Color3.fromRGB(220, 200, 255), sat = -0.25, contrast = 0.25, bed = { wind = { 0.12, 0.55 }, drips = { 0.1, 0.8 } } },
	["thorn.t2"] = { name = "Hold the Hedge", sub = "Stay in the gap: 3 s outside in all fails. The fires burn only while you block, parry or take blows. Your guard may break 2 times: the 3rd fails.", color = Color3.fromRGB(58, 64, 82), decay = Color3.fromRGB(34, 30, 48), density = 0.5, haze = 3, tint = Color3.fromRGB(226, 234, 250), sat = -0.2, contrast = 0.2, sky = { Ambient = Color3.fromRGB(34, 36, 50), OutdoorAmbient = Color3.fromRGB(62, 68, 90) }, bed = { wind = { 0.35, 0.7 }, rain = { 0.12, 0.85 } } },
	-- the Crossing: a cool dusk air; the rose window is the one warm thing (the Rootfather's echo, one line, no body)
	choice = { name = "I held both. You may hold one. Choose.", color = Color3.fromRGB(150, 146, 170), decay = Color3.fromRGB(96, 80, 110), density = 0.26, haze = 1.2, tint = Color3.fromRGB(236, 232, 250), sat = -0.2, contrast = 0.15, sky = { Ambient = Color3.fromRGB(60, 58, 72), OutdoorAmbient = Color3.fromRGB(104, 100, 122) }, bed = { wind = { 0.08, 0.45 } } },
	-- Kilnmouth: black stone and cold night air down the chimney; the forge (channel, mouth, lungs) is the one warm thing
	["sword.t3"] = { name = "First Kindled Blade", sub = "Seven parries fold the blade. Press B on the bellows' pulse to keep the forge hot. You fail if you fall, if the forge goes cold, if your guard breaks twice, if you leave the anvil, or after three minutes.", color = Color3.fromRGB(40, 40, 48), decay = Color3.fromRGB(70, 52, 40), density = 0.34, haze = 1.8, tint = Color3.fromRGB(236, 234, 242), sat = -0.12, contrast = 0.22, sky = { Ambient = Color3.fromRGB(26, 26, 34), OutdoorAmbient = Color3.fromRGB(46, 46, 58) }, bed = { wind = { 0.16, 0.32 } } },
	-- the mirror gallery: ivory and violet mist, silent; the Ember Core's light through the oval is the warm thing
	["sword.t4"] = { name = "Ashen Reflection", sub = "Your own ash, your own blade. It opens with your Form Ledger. At half, it walks through the mirrors: watch for the one that glows. You fail if you fall, if you leave the hall, or after four minutes.", color = Color3.fromRGB(176, 170, 198), decay = Color3.fromRGB(72, 64, 104), density = 0.2, haze = 2.4, tint = Color3.fromRGB(228, 228, 255), sat = -0.32, contrast = 0.18, sky = { Ambient = Color3.fromRGB(54, 52, 72), OutdoorAmbient = Color3.fromRGB(104, 100, 136) }, bed = { wind = { 0.05, 0.3 } } },
	-- the Noon Tower at the first dusk of the Ashfall: cold dusk blue-grey and ash; the four lamps are the one warm thing
	["magic.t3"] = { name = "Sela's Lesson", sub = "Be Sela. Strike a foe as each bell rings to keep her lamps lit. Twelve answered bells, and the last must be a Sear. You fail if you fall, if every lamp goes out, if you leave the tower, or after 200 seconds.", color = Color3.fromRGB(150, 172, 205), decay = Color3.fromRGB(70, 78, 98), density = 0.3, haze = 2, tint = Color3.fromRGB(205, 214, 230), sat = -0.28, contrast = 0.16, sky = { Ambient = Color3.fromRGB(44, 50, 66), OutdoorAmbient = Color3.fromRGB(86, 96, 122) }, bed = { wind = { 0.14, 0.4 } } },
	-- the hall of floating glass at noon: pearl and champagne under an apricot sky, its own noon (ClockTime 12) and skybox; the one cool thing is the pane that glows mint
	["magic.t4"] = { name = "The Reflection That Casts", sub = "Your own spells, cast back at you. It opens with your four slots in order. At half, it hides in the glass: hit the pane that glows and its spell turns on it. You fail if you fall, if you leave the hall, or after four minutes.", color = Color3.fromRGB(246, 200, 160), decay = Color3.fromRGB(150, 104, 118), density = 0.22, haze = 0.8, tint = Color3.fromRGB(255, 246, 238), sat = 0.08, contrast = 0.22, sky = { Ambient = Color3.fromRGB(100, 88, 86), OutdoorAmbient = Color3.fromRGB(136, 116, 110), ClockTime = 12 }, skybox = NOON_SKY, bed = { wind = { 0.04, 0.6 } } },
}
-- the Hall (InHall) and the field (no place) by the same way in and out
local HALL = { color = Color3.fromRGB(120, 110, 104), decay = Color3.fromRGB(50, 42, 40), density = 0.1, haze = 0, tint = Color3.fromRGB(255, 244, 232), sat = -0.15, contrast = 0.1, bed = { wind = { 0.12, 0.4 } } }
local FIELD = { bed = { wind = { 0.2, 0.8 } } }
local BEDS = { "wind", "rain", "drips" }
-- the moments in climbing order, by Wall key (the server sends it with "break"); P3 adds sword.t3 and sword.t4 after choice
local MOMENT = {
	{ key = "thorn.t1", sparks = 30, shake = 0.3, bright = 0.5, sounds = { "bell", "heartbeat" }, hold = 2.2, sigils = { 1 }, coreHold = 2.4, homeHold = 3 },
	{ key = "thorn.t2", sparks = 60, shake = 0.6, bright = 0.8, sounds = { "rumble", "bell", "boom", "heartbeat", "heartbeat" }, hold = 3, posts = true, blooms = true, sigils = { 1, 1.6 }, coreHold = 3.4, homeHold = 4, homeSound = "bell" },
	{ key = "choice", sparks = 80, shake = 0.65, bright = 0.9, sounds = { "rumble", "bell", "boom", "heartbeat", "bell", "heartbeat" }, hold = 3.2, sigils = { 1.2, 1.9, 2.2 }, coreHold = 3.7, homeHold = 4.3, homeSound = "bell" },
	{ key = "sword.t3", sparks = 110, shake = 0.9, bright = 1.1, sounds = { "clangBig", "rumble", "boom", "flame", "bell", "heartbeat", "heartbeat" }, hold = 3.6, sigils = { 1.3, 2, 2.5, 2.9 }, coreHold = 4.2, homeHold = 4.8, homeSound = "bell", forge = true, cards = { "kindled" }, after = "Form Ledger opened" },
	{ key = "sword.t4", sparks = 150, shake = 1.1, bright = 1.3, sounds = { "whoosh", "bell", "rumble", "boom", "bell", "flame", "heartbeat", "heartbeat" }, hold = 4.2, sigils = { 1.4, 2.1, 2.7, 3.1, 3.4 }, coreHold = 4.8, homeHold = 5.4, homeSound = "bell", mirror = true, cards = { "flare" }, after = "A second graft slot" },
	-- the lantern's Walls (p5_spec 7.4) climb past sword IV
	{ key = "magic.t3", sparks = 190, shake = 1.25, bright = 1.45, sounds = { "bell", "whoosh", "bell", "rumble", "boom", "bell", "flame", "heartbeat", "heartbeat" }, hold = 4.6, sigils = { 1.5, 2.2, 2.8, 3.2, 3.5, 3.8 }, coreHold = 5.2, homeHold = 5.8, homeSound = "bell", bells = true, cards = { "dawnlance" }, after = "Your second root" },
	{ key = "magic.t4", sparks = 230, shake = 1.4, bright = 1.6, sounds = { "whoosh", "bell", "rumble", "boom", "bell", "flame", "bell", "boom", "heartbeat", "heartbeat" }, hold = 5.0, sigils = { 1.6, 2.3, 2.9, 3.3, 3.6, 3.9, 4.2 }, coreHold = 5.6, homeHold = 6.2, homeSound = "bell", glass = true, cards = { "kiln_needle", "halo_shackle" }, after = "A second graft slot" },
}
local MOMENT_OF = {}
for _, m in MOMENT do
	MOMENT_OF[m.key] = m
end
-- a sigil's distance before the camera: each one a little further back (its size on screen is size / depth)
local function sigilDepth(i: number): number
	return 14 + 2 * (i - 1)
end
for i = 2, #MOMENT do -- the owner's rule: every Wall tops the last
	local a, b = MOMENT[i - 1], MOMENT[i]
	assert(b.sparks > a.sparks and b.shake > a.shake and b.bright > a.bright and #b.sounds > #a.sounds and b.hold > a.hold
		and #b.sigils > #a.sigils and b.sigils[#b.sigils] / sigilDepth(#b.sigils) > a.sigils[#a.sigils] / sigilDepth(#a.sigils)
		and b.coreHold > a.coreHold and b.homeHold > a.homeHold and (b.homeSound or not a.homeSound), `Wall {b.key}: its moment must top the last`)
	local r, q = ROOMS[a.key], ROOMS[b.key]
	assert(q and q.color ~= r.color and q.tint ~= r.tint, `Wall {b.key}: its room must not look like the last`) -- (rooms differ; only the moment climbs)
end
Walls.ROOMS, Walls.MOMENT = ROOMS, MOMENT
Walls.LADDER = { thorn = { "thorn.t1", "thorn.t2" }, sword = { "sword.t3", "sword.t4" }, magic = { "magic.t3", "magic.t4" } } -- (the Cards page: a path's Walls, in order; a room not built yet shows no card)

----- the dim and the room's light -----
local gui = Ui.screen("DemoInnerHall", 25) -- (under the banners, over the HUD)
local dim = Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BackgroundTransparency = 1, BorderSizePixel = 0, Parent = gui })
local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "InnerHall"
grade.Enabled = false
grade.Parent = Lighting

local kept = nil -- the Atmosphere and Lighting as they were before the room's light
local broke = nil -- { tier, m }: the Wall just broken; its Eye banner waits until you are home (the Choice says its own)

local function root(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function blink()
	Kit.tween(dim, 0.5, { BackgroundTransparency = 0 })
	task.delay(0.6, function() -- (the server moves the body at 0.6 s)
		Kit.tween(dim, 0.8, { BackgroundTransparency = 1 })
	end)
end

----- the Ember Core in the Inner Hall (plan 4.2) -----
-- it hangs over the room while you try, with the eyes you hold; on a break it comes to you and opens the new eye
local core: Model? = nil
local hold: RBXScriptConnection? = nil
local function dropCore()
	if hold then
		hold:Disconnect()
		hold = nil
	end
	if core then
		core:Destroy()
		core = nil
	end
end
local function raiseCore(entry: BasePart, spot: BasePart?)
	dropCore()
	local c = CORE:Clone()
	for _, d in c:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
		end
	end
	local eyes, early = Realm.eyes()
	EmberCoreFx.setEyes(c, eyes, early, player:GetAttribute("Path"))
	local at = if spot then spot.Position else entry.Position + entry.CFrame.LookVector * 16 + Vector3.new(0, 11, 0)
	local base = CFrame.lookAt(at, entry.Position + Vector3.new(0, 4, 0)) -- (its face, -Z, to you)
	c:PivotTo(base)
	c.Parent = workspace
	core = c
	hold = RunService.RenderStepped:Connect(function() -- (a slow breath and turn)
		local k = os.clock()
		c:PivotTo(base * CFrame.new(0, math.sin(k * 1.3) * 0.4, 0) * CFrame.Angles(0, math.sin(k * 0.5) * 0.35, 0))
	end)
end
-- the cut to the core: it glides to the front of your view and opens eye `eye` there
local function cutToCore(m, eye: number?, path: string?)
	local c = core
	if not c then
		return
	end
	if hold then
		hold:Disconnect()
	end
	local from, t0 = c:GetPivot(), os.clock()
	hold = RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera.CFrame
		local goal = CFrame.lookAt((cam * CFrame.new(0, -0.3, -9)).Position, cam.Position) * CFrame.Angles(0, math.sin(os.clock() * 0.8) * 0.2, 0)
		local k = math.min(1, (os.clock() - t0) / 0.5)
		c:PivotTo(from:Lerp(goal, k * k * (3 - 2 * k)))
	end)
	task.delay(0.6, function()
		if core == c and eye then
			EmberCoreFx.openEye(c, eye, path or "thorn")
			Kit.sound("heartbeat")
		end
	end)
	task.delay(0.6 + m.coreHold, function()
		if core == c then
			dropCore()
		end
	end)
end

local function place()
	local key = player:GetAttribute("InTrial")
	return if key then ROOMS[key] elseif player:GetAttribute("InHall") then HALL else nil
end

local function bed(row)
	local want = (row or FIELD).bed or {}
	for _, name in BEDS do
		local w = want[name]
		if w then
			Kit.loop(name, w[1] * State.settings.music, 2).PlaybackSpeed = w[2]
		else
			Kit.stopLoop(name, 2)
		end
	end
end

-- the one way in and out of a place's light: InTrial and InHall (set and cleared by the server on every death, fail,
-- win and leave; a rejoin starts with neither). The light as it was is kept once and always put back
-- the place's own sky faces, kept once at load (not per visit: a quick out and in must never keep a room's sky as home)
local skyHome = nil
do
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		skyHome = {}
		for k in NOON_SKY do
			skyHome[k] = sky[k]
		end
	end
end
local function setSky(faces)
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky and faces then
		task.delay(0.5, function() -- (while the blink is black)
			for k, v in faces do
				sky[k] = v
			end
		end)
	end
end
local function swap()
	local key = player:GetAttribute("InTrial")
	local room = place()
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	blink()
	bed(room)
	if room then
		if not kept then
			kept = { light = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, ClockTime = Lighting.ClockTime } }
			kept.air = air and { Color = air.Color, Decay = air.Decay, Density = air.Density, Haze = air.Haze }
		end
		if air then
			Kit.tween(air, 1, { Color = room.color, Decay = room.decay, Density = room.density, Haze = room.haze })
		end
		local light = table.clone(kept.light) -- (a row's sky over the light as it was, so a key one room sets never sticks in the next)
		for k, v in room.sky or {} do
			light[k] = v
		end
		Kit.tween(Lighting, 1, light)
		setSky(room.skybox or skyHome)
		grade.Enabled = true
		Kit.tween(grade, 1, { TintColor = room.tint, Saturation = room.sat, Contrast = room.contrast })
		return
	end
	if kept then
		if air and kept.air then
			Kit.tween(air, 1, kept.air)
		end
		Kit.tween(Lighting, 1, kept.light)
		setSky(skyHome)
	end
	kept = nil
	dropCore()
	Kit.tween(grade, 1, { TintColor = Color3.new(1, 1, 1), Saturation = 0, Contrast = 0, Brightness = 0 }).Completed:Once(function()
		grade.Enabled = place() ~= nil
	end)
	if broke and not key then
		local m = broke.m
		if broke.tier then
			Hud.banner("Eye " .. ROMAN[broke.tier], Realm.name(broke.tier), GOLD, m.homeHold)
		end
		if m.homeSound then
			Kit.sound(m.homeSound)
		end
		broke = nil
	end
end
player:GetAttributeChangedSignal("InTrial"):Connect(swap)
player:GetAttributeChangedSignal("InHall"):Connect(swap)
if place() then
	swap()
else
	bed(nil)
end

----- the room -----
-- your pocket: the Wall model nearest you (the server clones it far out past the map)
local function pocket(): Model?
	local r = root()
	local best, far = nil, math.huge
	for _, m in workspace:GetChildren() do
		if r and m:IsA("Model") and m:FindFirstChild("Entry") and m:FindFirstChild("Brazier") then
			local d = (m:GetPivot().Position - r.Position).Magnitude
			if d < far then
				best, far = m, d
			end
		end
	end
	return best
end

-- the Thicket's briars stand taller than you: one between the camera and your body fades, so a foe's tell stays seen
-- (the line from the camera to the body against the briar's box, in the briar's own space)
local function crosses(part: BasePart, a: Vector3, b: Vector3): boolean
	local p, q, half = part.CFrame:PointToObjectSpace(a), part.CFrame:PointToObjectSpace(b), part.Size / 2
	local t0, t1 = 0, 1
	for _, ax in { "X", "Y", "Z" } do
		local o, v, h = p[ax], q[ax] - p[ax], half[ax]
		if math.abs(v) < 1e-6 then
			if math.abs(o) > h then
				return false
			end
		else
			local u, w = (-h - o) / v, (h - o) / v
			t0, t1 = math.max(t0, math.min(u, w)), math.min(t1, math.max(u, w))
			if t0 > t1 then
				return false
			end
		end
	end
	return true
end
assert(crosses({ CFrame = CFrame.new(), Size = Vector3.one * 2 } :: any, Vector3.new(-5, 0, 0), Vector3.new(5, 0, 0))
	and not crosses({ CFrame = CFrame.new(), Size = Vector3.one * 2 } :: any, Vector3.new(-5, 3, 0), Vector3.new(5, 3, 0)), "Walls: crosses")
local faded: { [BasePart]: boolean } = {}
RunService.RenderStepped:Connect(function()
	local r = player:GetAttribute("InTrial") == "thorn.t1" and root()
	local ring = r and pocket()
	ring = ring and ring:FindFirstChild("Ring")
	local cam = workspace.CurrentCamera.CFrame.Position
	local seen = {}
	if ring and r then
		for _, b in ring:GetDescendants() do
			if b.Name == "Briar" and b:IsA("BasePart") and crosses(b, cam, r.Position) then
				seen[b] = true
			end
		end
	end
	for b in faded do
		if not seen[b] then
			b.LocalTransparencyModifier = 0
			faded[b] = nil
		end
	end
	for b in seen do
		b.LocalTransparencyModifier = 0.7
		faded[b] = true
	end
end)

local function post(i: number): Vector3?
	local p = pocket()
	local host = p and p:FindFirstChild("Post" .. i)
	local flame = host and (host:FindFirstChild("Flame", true) or host)
	if flame and flame:IsA("BasePart") then
		return flame.Position
	elseif flame and flame:IsA("Model") then
		return flame:GetPivot().Position
	end
	return nil
end

-- a moment's light, sound, sparks and shake (a break, or the Choice in its path's colour)
local function burst(m, color: Color3)
	local r = root()
	local at = if r then r.Position else workspace.CurrentCamera.Focus.Position
	-- the hall cracks into light
	Kit.flash(at, color, 8, 40, 0.8)
	-- (the ladder's bright still climbs, but its exposure is eased past 0.5: P8's "no strong bloom", the high Walls washed out)
	Kit.tween(grade, 0.25, { Brightness = math.min(m.bright, 0.5 + (m.bright - 0.5) * 0.4) }).Completed:Once(function()
		Kit.tween(grade, 0.55, { Brightness = 0 })
	end)
	task.spawn(function()
		for _, name in m.sounds do
			Kit.sound(name)
			task.wait(0.25)
		end
	end)
	Kit.spark(at, color, m.sparks)
	if not GuiService.ReducedMotionEnabled then
		CameraRig.shake(m.shake)
	end
end
-- the winged-eye sigils unfold before you, each a little further back (color nil: the red and gold); the time the last eye is open
local function sigils(m, color: Color3?): number
	local cam = workspace.CurrentCamera.CFrame
	for i, size in m.sigils do
		task.delay((i - 1) * 0.35, function()
			local sg = EmberCoreFx.playSigil(CFrame.lookAt((cam * CFrame.new(0, 1, -sigilDepth(i))).Position, cam.Position), nil, size, color)
			local flash = i > 1 and sg and sg:FindFirstChild("Flash", true)
			if flash and flash:IsA("Light") then -- (one flash light only: stacked, they washed the whole screen white; P8 no strong bloom)
				flash.Enabled = false
			end
		end)
	end
	return 0.9 + 0.35 * (#m.sigils - 1)
end

local swordMoment: (any) -> () -- (Walls III and IV: the room's own part of the moment, below)
local magicMoment: (any) -> ()
local function reward(tier: number, line: string?, eye: number?, path: string?, cleared: boolean?, key: string?)
	local m = MOMENT_OF[key or ""] or MOMENT[math.min(tier, 2)] -- (an older server sends no key: the thorn rows)
	broke = { tier = tier, m = m }
	if m.forge or m.mirror then
		swordMoment(m)
	elseif m.bells or m.glass then
		magicMoment(m)
	end
	burst(m, KINDLE)
	Hud.banner(line or "", nil, GOLD, m.hold)
	if m.posts then
		for i = 1, 4 do
			local p = post(i)
			if p then
				Kit.flash(p, GOLD, 6, 18, 0.6)
				Kit.spark(p, GOLD, 12)
			end
		end
	end
	local p = m.blooms and pocket()
	local blooms = p and p:FindFirstChild("Blooms")
	if blooms then
		for _, d in blooms:GetDescendants() do
			if d:IsA("BasePart") then
				Kit.tween(d, 1.2, { Transparency = 0 })
			end
		end
	end
	-- the winged-eye sigil unfolds before you (Eye II: a greater one behind it), then the cut to the Ember Core
	-- (the cut once the last sigil's eye has opened: the core would hide it)
	local cut = sigils(m, if m.forge or m.mirror or m.bells or m.glass then GOLD else nil) -- (the path Walls: a gold sigil)
	task.delay(cut, function()
		if (m.bells or m.glass) and not core then -- (the lantern's Walls: no red core over the cold room until its eye opens)
			local p = pocket()
			local e = p and p:FindFirstChild("Entry")
			if e and e:IsA("BasePart") then
				raiseCore(e, p:FindFirstChild("CoreSpot"))
			end
		end
		cutToCore(m, eye, path)
	end)
	-- you were Stained: once the line has been read and the eye is open, the stain burns off your own standard
	if cleared then
		State.stained = false
		task.delay(m.hold, function()
			Hud.banner("The stain burns away.", "Your banner is clean.", GOLD, 1.6)
			Kit.sound("flame")
			Standard.cleanse()
			Kit.sound("bell")
		end)
	end
end

----- The Path Choice (pc_p3_spec 3) -----
local PATH_COLOR = { sword = Color3.fromRGB(255, 190, 90), magic = Color3.fromRGB(206, 190, 255) }
-- the room's Tint parts -> the room builder's tint rows (manifest "tint"): glass takes SurfaceAppearance Color and
-- EmissiveTint, the neon veins Color, the rose light its Color
local TINT_KEY = { RoseGlass_Heart = "Heart", RoseGlass_Field = "Field", WallGlass = "Wall", PierVeins = "Veins" }
local TINT = {
	sword = { Heart = Color3.fromRGB(255, 226, 150), Field = Color3.fromRGB(255, 186, 72), Wall = Color3.fromRGB(255, 190, 84), Veins = Color3.fromRGB(255, 205, 96) },
	magic = { Heart = Color3.fromRGB(244, 238, 255), Field = Color3.fromRGB(186, 164, 255), Wall = Color3.fromRGB(176, 156, 250), Veins = Color3.fromRGB(214, 200, 255) },
}
local FOOTER = "This choice holds for this life. Only death frees it."
local crossing = { links = {}, cards = {}, holding = nil, chosen = nil, light = {} }

local function altarCard(path: string)
	local race = nil
	for _, r in Rolls.RACES do
		if r.key == player:GetAttribute("Race") then
			race = r
		end
	end
	if path == "sword" then
		return { id = "path_sword", path = "sword", kicker = "The Path Choice", name = "The Sword", labels = { "Path", "Type" }, attribute = "Sword",
			type = "Oskar Kiln's first blade", motif = "buff", counter = false, key = CardText.KEY.path, -- (a path has no counter)
			effect = "Your blade grows with you. At once: Tempered and Ember Breath. At Eye III: Kindled Blade, your Form Ledger and a style lean. At Eye IV: Flare Edge." },
			{ "Walls ahead: First Kindled Blade. Ashen Reflection. The third is still hidden.", if race and race.magic then "Your race's magic lean sleeps on this path." else nil }
	end
	return { id = "path_magic", path = "magic", kicker = "The Path Choice", name = "The Lantern", labels = { "Path", "Type" }, attribute = "Lantern",
		type = "Sela's lantern", motif = "ring", effect = "Spells, woven in light. Hold one root: Ember gives Ember Mote and Cinder Slug (hard hits). Sun gives Sun Mote and Glintstep (a dazzle, a blink). Wall III gives the other.", counter = false, key = CardText.KEY.path },
		{ "Walls ahead: Sela's Lesson. The Reflection That Casts.",
			if DemoConfig.PATHS_OPEN and DemoConfig.PATHS_OPEN.magic then nil else "Not lit yet. You may wait, or take the sword." }
end
Walls.altarCard = altarCard

-- an altar's card over its CardSpot: it fades in within 8 studs of the altar and out past them (the words under the
-- card: what lies ahead, then the footer, always shown and never small)
local crossGui = Ui.screen("DemoCrossing", 24)
local WORDS_H = 118 -- (px under the card: the lines and the footer keep their own size, the card scales with the screen)
local function cardScale(): number
	return math.clamp(workspace.CurrentCamera.ViewportSize.Y * 0.42 / Card.SIZE.Y, 0.4, 0.8)
end
local function cardFor(path: string, altar: BasePart)
	local def, lines = altarCard(path)
	local group = Ui.make("CanvasGroup", { Name = "Altar_" .. path, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, GroupTransparency = 1, Visible = false, Parent = crossGui })
	local card = Card.new(def, { selectable = false })
	card.Parent = group
	local words = {}
	for _, line in lines do
		table.insert(words, line)
	end
	local under = Ui.make("Frame", { Size = UDim2.new(1, 0, 0, WORDS_H), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), BackgroundTransparency = 1, Parent = group })
	Ui.text({ Size = UDim2.new(1, 0, 0, 60), Text = table.concat(words, "\n"), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Ui.PARCHMENT, TextStrokeTransparency = 0.4, Parent = under })
	Ui.text({ Size = UDim2.new(1, 0, 0, 54), Position = UDim2.fromOffset(0, 62), Text = FOOTER, Font = Ui.TITLE, TextSize = 21, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GOLD, TextStrokeTransparency = 0.3, Parent = under })
	return { group = group, size = card:FindFirstChildOfClass("UIScale"), altar = altar, spot = altar:FindFirstChild("CardSpot") }
end

local function lightOf(altar: Instance?): PointLight?
	local g = altar and altar:FindFirstChild("Glow")
	return g and g:FindFirstChildOfClass("PointLight")
end
-- the grasp's feel: light climbs the held altar over the hold, the other dims; letting go undoes it in 0.4 s
local function feel(room: Model, path: string?)
	for _, p in { "sword", "magic" } do
		local l = lightOf(room:FindFirstChild("Altar_" .. p))
		if l then
			local base = crossing.light[l] or { l.Brightness, l.Range }
			crossing.light[l] = base
			if not path then
				Kit.tween(l, 0.4, { Brightness = base[1], Range = base[2] })
			elseif p == path then
				Kit.tween(l, 3, { Brightness = base[1] * 2.6, Range = base[2] + 10 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			else
				Kit.tween(l, 0.4, { Brightness = base[1] * 0.15 })
			end
		end
	end
end

local function leaveCrossing()
	for _, c in crossing.links do
		c:Disconnect()
	end
	table.clear(crossing.links)
	for _, c in crossing.cards do
		c.group:Destroy()
	end
	table.clear(crossing.cards)
	table.clear(crossing.light)
	crossing.holding, crossing.chosen, crossing.room = nil, nil, nil
end

-- an altar's Grasp prompts: the sword's one, the lantern's two (HoldEmber, HoldSun: p5_spec 2.2)
local function graspsOf(altar: Instance?): { ProximityPrompt }
	local out = {}
	for _, d in if altar then altar:GetDescendants() else {} do
		if d.Name == "Grasp" and d:IsA("ProximityPrompt") then
			table.insert(out, d)
		end
	end
	return out
end

-- the room is in: the cards and the Grasp prompts. PromptButtonHoldBegan sends GraspStart (with the lantern's root),
-- PromptButtonHoldEnded GraspEnd unless the hold lasted 3 s (the server commits then). Triggered is ignored: the server times the hold
local function enterCrossing(room: Model)
	leaveCrossing()
	crossing.room = room
	for _, path in { "sword", "magic" } do
		local altar = room:FindFirstChild("Altar_" .. path)
		local prompts = graspsOf(altar)
		if not altar or #prompts == 0 then
			warn("Walls: the Crossing has no Altar_" .. path)
			continue
		end
		crossing.cards[path] = cardFor(path, altar)
		for _, prompt in prompts do
			local root = if path == "magic" then string.lower(string.match(prompt.Parent and prompt.Parent.Name or "", "^Hold(%a+)$") or "") else nil
			table.insert(crossing.links, prompt.PromptButtonHoldBegan:Connect(function()
				if crossing.chosen then
					return
				end
				local h = { path = path, t0 = os.clock() }
				crossing.holding = h
				feel(room, path)
				task.spawn(function() -- (a low heartbeat while you hold)
					while crossing.holding == h do
						Kit.sound("heartbeat", nil, 0.5, 0.8)
						task.wait(0.8)
					end
				end)
				local r = State.request("GraspStart", { path = path, root = root })
				if not (r and r.ok) and crossing.holding == h then
					crossing.holding = nil
					feel(room, nil)
					Hud.note(r and r.why or "The altar does not answer.")
				end
			end))
			table.insert(crossing.links, prompt.PromptButtonHoldEnded:Connect(function()
				local h = crossing.holding
				if not h or h.path ~= path or crossing.chosen then
					return
				end
				crossing.holding = nil
				if os.clock() - h.t0 < 2.9 then -- (a full hold ends at 3 s on this clock: the server, a little behind, must still commit)
					feel(room, nil)
					task.spawn(State.request, "GraspEnd", {})
				end
			end))
		end
	end
	table.insert(crossing.links, RunService.RenderStepped:Connect(function(dt)
		local r, cam = root(), workspace.CurrentCamera
		local k = cardScale()
		local w = math.max(Card.SIZE.X * k, 300)
		for _, c in crossing.cards do
			local near = r ~= nil and not crossing.chosen and (r.Position - c.altar.Position).Magnitude <= 8
			local at, front = cam:WorldToViewportPoint(if c.spot then c.spot.WorldPosition else c.altar.Position)
			local goal = if near and front then 0 else 1
			c.group.GroupTransparency += (goal - c.group.GroupTransparency) * math.min(1, dt * 6)
			c.group.Visible = c.group.GroupTransparency < 0.99
			c.size.Scale = k
			c.group.Size = UDim2.fromOffset(w, Card.SIZE.Y * k + WORDS_H)
			c.size.Parent.Position = UDim2.fromOffset((w - Card.SIZE.X * k) / 2, 0)
			local half = c.group.AbsoluteSize / 2
			c.group.Position = UDim2.fromOffset(math.clamp(at.X, half.X, cam.ViewportSize.X - half.X), math.clamp(at.Y, half.Y, cam.ViewportSize.Y - half.Y))
		end
	end))
end

-- the room takes the path's colour over 2 s (client side)
local function recolour(room: Model, path: string)
	local row = TINT[path]
	local tint = room:FindFirstChild("Tint")
	if not row or not tint then
		return
	end
	for _, d in tint:GetChildren() do
		local c = row[TINT_KEY[d.Name] or ""]
		local sa = c and d:FindFirstChildOfClass("SurfaceAppearance")
		if sa then
			Kit.tween(sa, 2, { Color = c })
			pcall(Kit.tween, sa, 2, { EmissiveTint = c }) -- (an engine without the emissive fields keeps the colour alone)
		elseif c and d:IsA("BasePart") then
			Kit.tween(d, 2, { Color = c })
		end
	end
	local rose = room:FindFirstChild("RoseLight", true)
	local l = rose and rose:FindFirstChildOfClass("PointLight")
	if l then
		Kit.tween(l, 2, { Color = row.Heart })
	end
end

-- the altar not taken falls to ash: its Crumble and Relic drop and fade over 1.6 s, its light and sparks go out
local function crumble(altar: Instance?)
	local rng = Random.new()
	for _, d in if altar then altar:GetDescendants() else {} do
		if d:IsA("BasePart") then
			local spin = CFrame.Angles(rng:NextNumber(-0.8, 0.8), rng:NextNumber(-1, 1), rng:NextNumber(-0.8, 0.8))
			Kit.tween(d, 1.6, { CFrame = CFrame.new(0, -rng:NextNumber(2, 4), 0) * d.CFrame * spin, Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		elseif d:IsA("Light") then
			Kit.tween(d, 1.6, { Brightness = 0 })
		elseif d:IsA("ParticleEmitter") or d:IsA("ProximityPrompt") then
			d.Enabled = false
		end
	end
end

-- the techniques the path gives at once flip in, side by side (sword: Tempered and Ember Breath; the lantern: its root's
-- two spells, after the lantern card)
local FIRST = { sword = { "tempered", "breath" } }
local function flipCards(path: string, hold: number, only: { string }?)
	local ids = only or FIRST[path]
	if not ids then
		return
	end
	local make = if path == "magic" then Card.fromSpell else Card.fromTech
	local k = cardScale()
	local group = Ui.make("CanvasGroup", { Name = "Learned", Size = UDim2.fromOffset(Card.SIZE.X * 2 + 40, Card.SIZE.Y), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), BackgroundTransparency = 1, Parent = crossGui })
	Ui.make("UIScale", { Scale = k, Parent = group })
	for i, id in ids do
		local c = Card.new(make(id), { selectable = false })
		c.Position = UDim2.fromOffset((i - 1) * (Card.SIZE.X + 40), 0)
		c.Parent = group
		Card.reveal(c, (i - 1) * 0.3)
		Kit.sound("flame", nil, 0.3, 1.2 + 0.1 * i)
	end
	task.delay(hold, function()
		Kit.tween(group, 0.6, { GroupTransparency = 1 })
		Debris:AddItem(group, 0.7)
	end)
end

-- the Choice (the server's word, after the save held): the altar not taken crumbles, the room takes the path's colour,
-- the sigils play in it, the core's two thorn irises turn one by one, the banner, the cards, then the graft line
State.fxHandlers.Choice = function(path: string, root: string?)
	local m = MOMENT_OF.choice
	local color = PATH_COLOR[path] or GOLD
	broke = { m = m } -- (the Hedge's plain Eye II banner would show it twice: home only rings the bell)
	crossing.chosen, crossing.holding = path, nil
	local room = crossing.room or pocket()
	if room then
		crumble(room:FindFirstChild("Altar_" .. (if path == "sword" then "magic" else "sword")))
		recolour(room, path)
		local own = room:FindFirstChild("Altar_" .. path)
		for _, prompt in graspsOf(own) do
			prompt.Enabled = false
		end
		local l = lightOf(own)
		if l and crossing.light[l] then -- (the held light settles, a little above where it stood)
			Kit.tween(l, 2, { Brightness = crossing.light[l][1] * 1.4, Range = crossing.light[l][2] })
		end
	end
	burst(m, color)
	local cut = sigils(m, color)
	task.delay(cut, function()
		cutToCore(m)
		local c = core
		for i = 1, 2 do
			task.delay(0.6 * i, function()
				if core == c and c then
					EmberCoreFx.tintEye(c, i, path)
					Kit.sound("heartbeat")
				end
			end)
		end
		task.delay(1.8, function()
			if core == c and c then
				local eyes, early = Realm.eyes()
				EmberCoreFx.setEyes(c, eyes, early, path)
			end
		end)
	end)
	local title = if path == "magic" then "The Weave." else "The Sword."
	task.delay(cut + 1.8, Hud.banner, "Eye II: " .. Realm.name(2), title, color, m.hold)
	local cards = cut + 0.6 + m.coreHold -- (once the core has gone)
	if path == "magic" and root then
		-- the lantern card, then the root's two spells (p5_spec 2.2)
		task.delay(cards, function()
			local group = Ui.make("CanvasGroup", { Name = "Lantern", Size = UDim2.fromOffset(Card.SIZE.X, Card.SIZE.Y), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), BackgroundTransparency = 1, Parent = crossGui })
			Ui.make("UIScale", { Scale = cardScale(), Parent = group })
			local c = Card.new((altarCard("magic")), { selectable = false })
			c.Parent = group
			Card.reveal(c)
			task.delay(2.4, function()
				Kit.tween(group, 0.5, { GroupTransparency = 1 })
				Debris:AddItem(group, 0.6)
			end)
		end)
		task.delay(cards + 3, flipCards, path, 4, WeaveShared.base(root))
	else
		task.delay(cards, flipCards, path, 4)
	end
	if path == "sword" then
		task.delay(cards + 1.6, Hud.banner, "Your blade can carry a graft now.", nil, GOLD, m.homeHold)
	end
end
player:GetAttributeChangedSignal("InTrial"):Connect(function()
	if player:GetAttribute("InTrial") ~= "choice" then
		leaveCrossing()
	end
end)

----- the sword's Walls (pc_p3_spec 7.1, 7.2): Wall III's HUD and bellows, and both rooms' own part of the moment -----
local FORGE_GOLD = Color3.fromRGB(255, 196, 96)
local hud: Frame? = nil
local marks, heatBar, beatDot, pips = {}, nil :: Frame?, nil :: Frame?, {}
local snaps = 0
local bellows: RBXScriptConnection? = nil
local lungs: { [BasePart]: Vector3 } = {}

local function dropForge()
	if bellows then
		bellows:Disconnect()
		bellows = nil
	end
	if hud then
		hud:Destroy()
		hud = nil
	end
	table.clear(lungs)
end

local function setHeat(v: number)
	if heatBar then
		Kit.tween(heatBar, 0.25, { Size = UDim2.fromScale(math.clamp(v / 100, 0, 1), 1) })
		heatBar.BackgroundColor3 = if v < 25 then Color3.fromRGB(150, 160, 190) else FORGE_GOLD -- (cold reads pale as well as short)
	end
end

-- 7 blade marks, the heat bar, a beat dot that grows into each pulse, 2 guard pips
local function forgeHud()
	dropForge()
	snaps = 0
	local f = Ui.make("Frame", { Name = "Forge", Size = UDim2.fromOffset(360, 64), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -118), BackgroundTransparency = 1, Parent = gui })
	for i = 1, 7 do
		marks[i] = Ui.make("Frame", { Size = UDim2.fromOffset(30, 10), Position = UDim2.fromOffset(60 + (i - 1) * 36, 0), BackgroundColor3 = Color3.fromRGB(70, 70, 80), BorderSizePixel = 0, Parent = f })
	end
	local track = Ui.make("Frame", { Size = UDim2.fromOffset(246, 10), Position = UDim2.fromOffset(60, 22), BackgroundColor3 = Color3.fromRGB(24, 24, 30), BorderSizePixel = 0, Parent = f })
	heatBar = Ui.make("Frame", { Size = UDim2.fromScale(0.7, 1), BackgroundColor3 = FORGE_GOLD, BorderSizePixel = 0, Parent = track })
	beatDot = Ui.make("Frame", { Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(26, 20), BackgroundColor3 = FORGE_GOLD, BorderSizePixel = 0, Parent = f })
	Ui.make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = beatDot })
	for i = 1, 2 do
		pips[i] = Ui.make("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(318 + (i - 1) * 18, 20), BackgroundColor3 = Color3.fromRGB(200, 200, 214), BorderSizePixel = 0, Parent = f })
	end
	hud = f
	local room = pocket()
	for _, side in { "BellowsL", "BellowsR" } do
		local lung = room and room:FindFirstChild(side) and room[side]:FindFirstChild("Lung")
		if lung and lung:IsA("BasePart") then
			lungs[lung] = lung.Size
		end
	end
	local fx = room and room:FindFirstChild("Fx")
	local lights = {}
	for _, name in { "LungLightL", "LungLightR" } do
		local l = fx and fx:FindFirstChild(name, true)
		if l and l:IsA("Light") then
			lights[l] = l.Brightness
		end
	end
	local lastK = nil
	bellows = RunService.RenderStepped:Connect(function()
		local t0, gap = room and room:GetAttribute("BeatT0"), room and room:GetAttribute("BeatGap")
		if typeof(t0) ~= "number" or typeof(gap) ~= "number" or not room.Parent then
			return
		end
		local x = (workspace:GetServerTimeNow() - t0) / gap
		local ph = x % 1 -- 0 at a pulse
		local near = math.max(0, 1 - math.min(ph, 1 - ph) * gap / 0.3) -- (1 at the pulse, 0 from 0.3 s off it)
		if beatDot then
			beatDot.Size = UDim2.fromOffset(12 + 16 * near, 12 + 16 * near)
		end
		-- the lungs fill towards the pulse and empty on it (0.9 to 1.12), their light with them
		local fill = 0.9 + 0.22 * (if ph < 0.15 then 1 - ph / 0.15 else (ph - 0.15) / 0.85)
		for lung, size in lungs do
			lung.Size = size * fill
		end
		for l, b in lights do
			l.Brightness = b * (0.6 + 0.8 * near)
		end
		local k = math.floor(x + 0.5)
		if k ~= lastK and ph < 0.5 then
			lastK = k
			Kit.sound("whoosh", nil, 0.35, 0.55) -- (the bellows' breath, heard on the pulse)
		end
	end)
end
player:GetAttributeChangedSignal("InTrial"):Connect(function()
	local key = player:GetAttribute("InTrial")
	if key ~= "sword.t3" and key ~= "magic.t3" then
		dropForge()
	end
end)

-- Sela's Lesson: 12 bell marks, 4 lamp pips, a beat dot that grows into each bell (the bells ring on the server's clock)
local function bellHud()
	dropForge()
	local f = Ui.make("Frame", { Name = "Bells", Size = UDim2.fromOffset(400, 64), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -118), BackgroundTransparency = 1, Parent = gui })
	table.clear(marks)
	table.clear(pips)
	for i = 1, 12 do
		marks[i] = Ui.make("Frame", { Size = UDim2.fromOffset(if i == 12 then 22 else 18, 10), Position = UDim2.fromOffset(52 + (i - 1) * 24, 0), BackgroundColor3 = Color3.fromRGB(70, 74, 88), BorderSizePixel = 0, Parent = f })
	end
	for i = 1, 4 do
		pips[i] = Ui.make("Frame", { Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(52 + (i - 1) * 22, 26), BackgroundColor3 = FORGE_GOLD, BorderSizePixel = 0, Parent = f })
		Ui.make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = pips[i] })
	end
	beatDot = Ui.make("Frame", { Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(24, 20), BackgroundColor3 = Color3.fromRGB(205, 214, 235), BorderSizePixel = 0, Parent = f })
	Ui.make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = beatDot })
	hud = f
	local room = pocket()
	local bellsOf = room and room:FindFirstChild("Bells")
	local lastK = nil
	bellows = RunService.RenderStepped:Connect(function()
		local t0, gap = room and room:GetAttribute("BeatT0"), room and room:GetAttribute("BeatGap")
		if typeof(t0) ~= "number" or typeof(gap) ~= "number" or not room.Parent then
			return
		end
		local x = (workspace:GetServerTimeNow() - t0) / gap
		local ph = x % 1
		local near = math.max(0, 1 - math.min(ph, 1 - ph) * gap / 0.3)
		if beatDot then
			beatDot.Size = UDim2.fromOffset(12 + 16 * near, 12 + 16 * near)
		end
		local k = math.floor(x + 0.5)
		if k ~= lastK and ph < 0.5 then -- a bell rings (the Great Bell once eleven are answered: deeper)
			lastK = k
			local great = (hud and hud:GetAttribute("Tolls") or 0) >= 11
			local bell = bellsOf and bellsOf:FindFirstChild(if great then "GreatBell" else "Bell" .. (k % 4 + 1))
			Kit.sound("bell", bell, if great then 0.9 else 0.5, if great then 0.55 else 1.1)
			if bell and bell:IsA("BasePart") and not GuiService.ReducedMotionEnabled then
				local at = bell.CFrame
				Kit.tween(bell, 0.25, { CFrame = at * CFrame.Angles(math.rad(10), 0, 0) }).Completed:Once(function()
					Kit.tween(bell, 0.6, { CFrame = at })
				end)
			end
		end
	end)
end

local function guardSnapped()
	-- (the forge's guard pips only: in Sela's Lesson the same pips are her lamps, and a broken guard costs nothing there)
	if hud and hud.Name == "Forge" and player.Character and player.Character:GetAttribute("GuardBroken") then
		snaps += 1
		local p = pips[snaps]
		if p then
			p.BackgroundColor3 = RED -- (danger, and the pip goes hollow too: not colour alone)
			p.BackgroundTransparency = 0.6
		end
	end
end
local function watchGuard(c: Model)
	c:GetAttributeChangedSignal("GuardBroken"):Connect(guardSnapped)
end
player.CharacterAdded:Connect(watchGuard)
if player.Character then
	watchGuard(player.Character)
end

local mirrorBody: Model? = nil
swordMoment = function(m)
	local room = pocket()
	if not room then
		return
	end
	local ids, after = m.cards, m.after
	local cards = 0.9 + 0.35 * (#m.sigils - 1) + 0.6 + m.coreHold -- (sigils' own time, then the core)
	task.delay(cards, flipCards, "sword", 4, ids)
	task.delay(cards + 1.6, Hud.banner, after, nil, GOLD, m.homeHold)
	if m.forge then
		dropForge()
		-- the great hammer falls once by itself; the blade rises; seven fold lines light one by one, then gold fire
		local hammer = room:FindFirstChild("Hammer")
		if hammer and hammer:IsA("BasePart") then
			local up = hammer.CFrame
			Kit.tween(hammer, 0.35, { CFrame = up - Vector3.new(0, 22, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Once(function()
				Kit.sound("clangBig", nil, 1, 0.7)
				Kit.spark(room.Anvil.Position + Vector3.new(0, 2, 0), FORGE_GOLD, 40)
				Kit.tween(hammer, 1.6, { CFrame = up })
			end)
		end
		local blade = room:FindFirstChild("AnvilBlade")
		if blade then
			local from = blade:GetPivot()
			local t0 = os.clock()
			local c: RBXScriptConnection
			c = RunService.RenderStepped:Connect(function()
				local k = math.min(1, (os.clock() - t0) / 2.4)
				if not blade.Parent or k >= 1 then
					c:Disconnect()
					return
				end
				blade:PivotTo(from * CFrame.new(0, 4 * k * k * (3 - 2 * k), 0) * CFrame.Angles(0, k * math.pi, 0))
			end)
			for i = 1, 7 do
				task.delay(0.4 + 0.22 * i, function() -- (about 4.5 lines a second, but one flash: no strobe)
					local seg = blade:FindFirstChild("Fold" .. i)
					if seg and seg:IsA("BasePart") then
						seg.Material, seg.Color = Enum.Material.Neon, FORGE_GOLD
						Kit.sound("steel", nil, 0.4, 0.9 + 0.06 * i)
					end
				end)
			end
		end
		-- the chimney bursts open; the ash snow turns to rising sparks; the straw post stands for the feel jump
		task.delay(2.4, function()
			local top = room:FindFirstChild("ChimneyFx")
			if top and top:IsA("BasePart") then
				Kit.flash(top.Position, FORGE_GOLD, 6, 120, 1.2)
				Kit.spark(top.Position, FORGE_GOLD, 60, 30)
			end
			Kit.sound("boom", nil, 0.8, 0.8)
			for _, d in room:GetDescendants() do
				if d:IsA("ParticleEmitter") and d.Parent and d.Parent.Name == "AshSnow" then
					d.Color = ColorSequence.new(FORGE_GOLD)
					d.LightEmission = 1
					d.Acceleration = Vector3.new(0, 14, 0)
				end
			end
			local post = room:FindFirstChild("StrawPost")
			local stand = post and post:FindFirstChild("Post")
			if stand and stand:IsA("BasePart") then
				Kit.tween(stand, 0.8, { Transparency = 0 })
			end
		end)
	else
		-- it lowers its blade, bows and rises as ash; every pane shatters upward in silence; the hall below lights gold;
		-- then the sound comes back all at once
		local body = mirrorBody
		mirrorBody = nil
		if body and body.Parent then
			local r = body:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r then
				Kit.tween(r, 0.9, { CFrame = r.CFrame * CFrame.Angles(math.rad(-25), 0, 0) })
			end
			task.delay(1, function()
				for _, p in body:GetDescendants() do
					if p:IsA("BasePart") then
						Kit.tween(p, 1.4, { Transparency = 1 })
					end
				end
				if r then
					Kit.puff(r.Position + Vector3.new(0, 2, 0), Kit.C.ASH, 50)
				end
			end)
		end
		local hushed = {} -- (every sound group to nothing for 2 s)
		for _, g in SoundService:GetDescendants() do
			if g:IsA("SoundGroup") then
				hushed[g] = g.Volume
				Kit.tween(g, 0.3, { Volume = 0 })
			end
		end
		task.delay(1.2, function()
			for i = 1, 8 do
				local pane = room:FindFirstChild("Pane" .. i)
				for _, p in if pane then pane:GetDescendants() else {} do
					if p:IsA("BasePart") and (p.Name == "Glass" or p.Name == "Crack") then
						Kit.tween(p, 2.2, { CFrame = p.CFrame + Vector3.new(0, 30 + 4 * i, 0), Transparency = 1 })
					end
				end
			end
			for _, d in room:GetDescendants() do
				local under = d:FindFirstAncestor("UnderLight")
				if under and d:IsA("BasePart") then
					Kit.tween(d, 1.6, { Color = FORGE_GOLD })
				elseif under and d:IsA("Light") then
					Kit.tween(d, 1.6, { Color = FORGE_GOLD })
				end
			end
		end)
		task.delay(3.2, function()
			for g, v in hushed do
				g.Volume = v
			end
			Kit.sound("bell", nil, 0.9, 1)
			Kit.sound("rumble", nil, 0.6, 1)
		end)
	end
end

local on = {}
on.heat = function(v: number)
	setHeat(v)
end
on.breath = function(good: boolean, v: number)
	setHeat(v)
	local r = root()
	if r and good then
		Kit.spark(r.Position, FORGE_GOLD, 6)
	end
	Kit.sound(if good then "flame" else "fade", nil, 0.35, if good then 1.2 else 0.8)
end
on.fold = function(n: number, v: number)
	setHeat(v)
	local mark = marks[n]
	if mark and hud then
		mark.BackgroundColor3 = FORGE_GOLD
		mark.Size = UDim2.fromOffset(30, 14) -- (and taller: not colour alone)
	end
	Kit.sound("clangBig", nil, 0.7, 0.85 + 0.04 * n)
	local p = pocket()
	local seg = p and p:FindFirstChild("AnvilBlade") and p.AnvilBlade:FindFirstChild("Fold" .. n)
	if seg and seg:IsA("BasePart") then
		Kit.spark(seg.Position, FORGE_GOLD, 18)
	end
end
on.gold = function(model: Model, startAt: number)
	if model and model.Parent then -- (the seventh fold's blow glows gold till it lands)
		Kit.highlight(model, FORGE_GOLD, math.max(0.6, startAt - workspace:GetServerTimeNow() + 0.9))
	end
end
on.forged = function()
	Kit.sound("bell", nil, 0.8, 1.2)
end
on.burn = function()
	local r = root()
	if r then
		Kit.spark(r.Position - Vector3.new(0, 2, 0), FORGE_GOLD, 10)
	end
	Kit.sound("flame", nil, 0.5, 0.7)
end
on.pane = function(n: number, at: Vector3)
	-- the glowing pane's rising chime, from its own side
	local p = pocket()
	local glass = p and ((p:FindFirstChild("Pane" .. n) and p["Pane" .. n]:FindFirstChild("Glass")) or (p:FindFirstChild("Glass" .. n) and p["Glass" .. n]:FindFirstChild("Pane")))
	for i = 0, 2 do
		task.delay(0.18 * i, function()
			Kit.sound("bell", glass, 0.55, 1.4 + 0.2 * i)
		end)
	end
	Kit.flash(at, FORGE_GOLD, 3, 16, 1)
end
on.crack = function(_frac: number)
	Kit.sound("steel", nil, 0.6, 1.6)
end
on.bow = function(model: Model)
	mirrorBody = model
end
-- Sela's Lesson: an answered bell, the lamps, the Lampbearer's Ash Arc, the Great Bell. Wall IV: a cast turned back
on.toll = function(n: number, lamps: number)
	if hud then
		hud:SetAttribute("Tolls", n)
	end
	for i, mark in marks do
		if hud and i <= n then
			mark.BackgroundColor3, mark.Size = FORGE_GOLD, UDim2.fromOffset(mark.Size.X.Offset, 14) -- (and taller: not colour alone)
		end
	end
	on.lamps(lamps)
	if n > 0 then
		local r = root()
		if r then
			Kit.spark(r.Position, FORGE_GOLD, 8)
		end
	end
end
on.lamps = function(lamps: number)
	for i, pip in pips do
		if hud then
			pip.BackgroundTransparency = if i <= lamps then 0 else 0.75 -- (a dark lamp goes hollow)
		end
	end
end
on.arc = function(model: Model, wind: number)
	if model and model.Parent then -- (its lantern dims: the Ash Arc comes)
		Kit.highlight(model, Color3.fromRGB(170, 185, 215), wind)
	end
	Kit.sound("whoosh", nil, 0.5, 0.6)
end
on.great = function()
	local p = pocket()
	local bell = p and p:FindFirstChild("Bells") and p.Bells:FindFirstChild("GreatBell")
	Kit.sound("bell", bell, 1, 0.45)
	if bell and bell:IsA("BasePart") then
		Kit.flash(bell.Position, FORGE_GOLD, 6, 60, 1)
	end
end
on.turned = function(n: number)
	local p = pocket()
	local pane = p and p:FindFirstChild("Glass" .. n) and p["Glass" .. n]:FindFirstChild("Pane")
	if pane and pane:IsA("BasePart") then
		Kit.flash(pane.Position, FORGE_GOLD, 4, 20, 0.6)
		Kit.spark(pane.Position, FORGE_GOLD, 16)
	end
	Kit.sound("steel", pane, 0.7, 1.3)
end

-- the lantern's Walls: the room's own part of the moment (p5_spec 7.1, 7.2)
magicMoment = function(m)
	local room = pocket()
	if not room then
		return
	end
	local cards = 0.9 + 0.35 * (#m.sigils - 1) + 0.6 + m.coreHold
	task.delay(cards, flipCards, "magic", 4, m.cards)
	task.delay(cards + 1.6, Hud.banner, m.after, nil, GOLD, m.homeHold)
	if m.bells then
		dropForge()
		-- the ash stops in the air; each flake lights; the city's wards light one after another
		for _, d in room:GetDescendants() do
			if d:IsA("ParticleEmitter") then
				d.TimeScale = 0
				d.LightEmission, d.Color = 0.8, ColorSequence.new(FORGE_GOLD)
			end
		end
		local wards = room:FindFirstChild("Wards")
		for i = 1, 6 do
			task.delay(0.5 + 0.35 * i, function() -- (about 3 a second at most: no strobe)
				local glow = wards and wards:FindFirstChild("Ward" .. i) and wards["Ward" .. i]:FindFirstChild("Glow")
				for _, w in if glow then glow:GetChildren() else {} do
					if w:IsA("BasePart") then
						Kit.tween(w, 0.8, { Color = FORGE_GOLD, Transparency = 0.2 })
					end
				end
				Kit.sound("bell", nil, 0.25, 1.2 + 0.05 * i)
			end)
		end
	else
		-- it lowers its hands and fades; every pane turns its light to the Lens; one warm point burns while the hall stays cold
		local body = mirrorBody
		mirrorBody = nil
		if body and body.Parent then
			task.delay(1, function()
				for _, p in body:GetDescendants() do
					if p:IsA("BasePart") then
						Kit.tween(p, 1.4, { Transparency = 1 })
					end
				end
			end)
		end
		for i = 1, 6 do
			task.delay(0.6 + 0.3 * i, function()
				local g = room:FindFirstChild("Glass" .. i)
				local l = g and g:FindFirstChild("Pane") and g.Pane:FindFirstChild("Light")
				if l and l:IsA("PointLight") and i % 2 == 0 then -- (three at once at most: the light budget; each keeps its pane's mint)
					l.Enabled = true
				end
				Kit.sound("bell", nil, 0.3, 1.3 + 0.05 * i)
			end)
		end
		task.delay(2.6, function()
			local lens = room:FindFirstChild("Lens")
			local focus = lens and lens:FindFirstChild("Focus")
			local l = focus and focus:FindFirstChildOfClass("PointLight")
			if l then
				Kit.tween(l, 1.2, { Brightness = l.Brightness * 2, Range = 60 })
			end
			if focus and focus:IsA("Attachment") then
				Kit.flash(focus.WorldPosition, FORGE_GOLD, 6, 80, 1.4)
			end
			Kit.sound("boom", nil, 0.6, 0.9)
		end)
	end
end

on.note = function(text: string)
	Hud.note((string.gsub(text, "{counts}", Realm.counts)))
end
on.opens = function() -- (the room is loading: up to 5 s, and you can still be struck)
	Cloth.note("The Inner Hall opens. Wait here.", nil, 6)
end
on.waits = function() -- (sent each second while the hold's clock stands; gone soon after it runs)
	Cloth.note("The hedge waits. Block, parry or take their blows.", nil, 1.2)
end
on.enter = function(key: string, scars: number?)
	local room = ROOMS[key]
	Cloth.note("", nil, 0) -- ("The Inner Hall opens" makes way)
	if room then
		Hud.banner(room.name, if room.sub then room.sub .. (if scars and scars > 0 then `  Scars: {scars}` else "") else nil, GOLD, 5) -- (the server's BRIEF, and a breath)
	end
	Kit.sound("heartbeat")
	-- the sigil opens as you go in (plan 5.1)
	local cam = workspace.CurrentCamera.CFrame
	EmberCoreFx.playSigil(CFrame.lookAt((cam * CFrame.new(0, 0, -12)).Position, cam.Position), nil, 0.6)
	-- face the room's way once the body is in (each room's Entry looks at what matters)
	task.spawn(function()
		for _ = 1, 30 do
			task.wait(0.1)
			local p, r = pocket(), root()
			local e = p and p:FindFirstChild("Entry")
			if e and r and (e.Position - r.Position).Magnitude < 15 then
				local look = e.CFrame.LookVector
				workspace.CurrentCamera.CFrame = CFrame.lookAlong(r.Position - look * 10 + Vector3.new(0, 3, 0), look + Vector3.new(0, -0.2, 0))
				if key == "choice" then
					raiseCore(e, p:FindFirstChild("CoreSpot"))
					enterCrossing(p)
				elseif key == "sword.t3" or key == "sword.t4" or key == "magic.t3" or key == "magic.t4" then
					if key == "sword.t3" or key == "sword.t4" then
						raiseCore(e, p:FindFirstChild("CoreSpot"))
					end
					if key == "sword.t3" then
						forgeHud()
					elseif key == "magic.t3" then
						bellHud()
					end
				else
					raiseCore(e)
				end
				return
			end
		end
	end)
end
on.phase = function(n: number, at: Vector3?)
	local key = player:GetAttribute("InTrial")
	if key == "sword.t3" then -- the shift: the channel floods bright, the bellows quicken
		local p = pocket()
		local fx = p and p:FindFirstChild("Fx")
		for _, name in { "ChannelLightE", "ChannelLightW", "ChannelLightS" } do
			local l = fx and fx:FindFirstChild(name, true)
			if l and l:IsA("Light") then
				Kit.tween(l, 0.6, { Brightness = l.Brightness * 1.8 })
			end
		end
		Kit.sound("boom", nil, 0.7, 0.9)
		Cloth.note("The forge roars. Two come now.", nil, 2)
		return
	elseif key == "sword.t4" then -- every pane rings; it steps back into a mirror (2: the shift; 3: the last quarter)
		for i = 0, 3 do
			task.delay(0.12 * i, function()
				Kit.sound("bell", nil, 0.4, 1.1 + 0.15 * i)
			end)
		end
		Cloth.note(if n == 2 then "It steps into the glass. Watch for the one that glows." else "It stays now.", nil, 2)
		return
	elseif key == "magic.t3" then -- the shift: a ward of the city lights far below; the bells quicken; the Lampbearer climbs
		local p = pocket()
		local glow = p and p:FindFirstChild("Wards") and p.Wards:FindFirstChild("Ward1") and p.Wards.Ward1:FindFirstChild("Glow")
		for _, w in if glow then glow:GetChildren() else {} do
			if w:IsA("BasePart") then
				Kit.tween(w, 1.2, { Color = FORGE_GOLD, Transparency = 0.35 })
			end
		end
		Kit.sound("bell", nil, 0.8, 0.6)
		Cloth.note("A ward lights below. The Grey Lampbearer climbs.", nil, 2)
		return
	elseif key == "magic.t4" then
		for i = 0, 3 do
			task.delay(0.12 * i, function()
				Kit.sound("bell", nil, 0.4, 1.3 + 0.15 * i)
			end)
		end
		Cloth.note(if n == 2 then "The glass turns to you. Hit the pane that glows." else "It stays now.", nil, 2)
		return
	end
	if at then
		Kit.puff(at, RED, 24)
	end
	Kit.sound("thornCrack")
	Kit.sound("rumble")
end
-- the third of the ring that will strike, from its tell to its lash: the ground it bites (radius 14 to 21, 120 degrees:
-- the server's inArc) glows, and it grinds
local ground: Folder? = nil
on.tell = function(centre: CFrame, mid: number)
	local f = Instance.new("Folder")
	f.Name = "LashGround"
	for k = 0, 7 do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material, p.Color, p.Transparency = Enum.Material.Neon, RED, 0.75
		p.Size = Vector3.new(5.4, 0.1, 7)
		p.CFrame = centre * CFrame.Angles(0, math.rad(mid - 52.5 + 15 * k), 0) * CFrame.new(0, 0.95 + 0.02 * (k % 2), -17.5)
		p.Parent = f
		Kit.tween(p, 1.2, { Transparency = 0.25 })
	end
	f.Parent = workspace
	Kit.sound("grind", f:GetChildren()[4], 1, 0.8).RollOffMinDistance = 30 -- (heard across the ring)
	ground = f
	Debris:AddItem(f, 2)
end
on.lash = function(at: Vector3)
	if ground then
		ground:Destroy()
		ground = nil
	end
	Kit.spark(at, RED, 20)
	Kit.sound("thornCrack")
end
on.post = function(i: number)
	Kit.sound("drum", nil, 0.4 + 0.15 * i)
	Hud.xp(`Fire {i} of 4`)
	local p = post(i)
	if p then
		Kit.spark(p, GOLD, 14)
	end
end
on.breach = function(at: Vector3)
	Kit.sound("boom")
	Kit.sound("rumble")
	Kit.puff(at, Kit.C.ASH, 40)
	CameraRig.shake(0.4)
end
on.push = function()
	local r = root()
	if r then
		Kit.spark(r.Position, GOLD, 8)
	end
end
on.fail = function(why: string?, scar: boolean?, _scars: number?)
	Hud.banner("The Wall holds.", (why or "") .. (if scar then " A Scar remains." else ""), RED, 2.4)
end
on["break"] = reward
on.seen = function(character: Model?)
	local head = character and character ~= player.Character and character:FindFirstChild("Head")
	if head then
		Kit.spark(head.Position + Vector3.new(0, 1.5, 0), GOLD, 12)
		EmberCoreFx.playSigil(CFrame.lookAt(head.Position + Vector3.new(0, 5, 0), workspace.CurrentCamera.CFrame.Position), nil, 0.35)
	end
end

State.fxHandlers.Wall = function(kind: string, ...)
	local f = on[kind]
	if f then
		f(...)
	end
end

return Walls
