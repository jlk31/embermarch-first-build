--!nonstrict
-- Footfall
-- The walking sound under your feet, from the NewFootstep set (SoundService.FootstepSounds: one walking
-- loop per ground). Built into the Controller in place of the old standalone script, which only knew
-- "walking or not" and WalkSpeed: here the loop for the ground you are actually on plays at the pace
-- your feet actually go (sneaking soft, sprinting hard), fades in and out rather than cutting, crosses
-- over when the ground changes, and falls silent in the air, in water, when you are held for a scene,
-- or when the ground has no loop of its own (the Controller's own step sounds take those: snow, and
-- whatever else this set doesn't cover). Roblox's own plastic footsteps are gone: Roblox's stock
-- RbxCharacterSounds still gives the jump, fall and splash, but bind() mutes the walking and climbing
-- loops it hangs on the root.
-- Container: StarterPlayerScripts.DemoClient

local SoundService = game:GetService("SoundService")

local Footfall = {}

-- the ground -> the loop that sounds like it (names in FootstepSounds)
local LOOP: { [Enum.Material]: string } = {
	[Enum.Material.Grass] = "Grass", [Enum.Material.LeafyGrass] = "Grass", [Enum.Material.Ground] = "Grass", [Enum.Material.Mud] = "Sand",
	[Enum.Material.Sand] = "Sand", [Enum.Material.Salt] = "Sand",
	[Enum.Material.Wood] = "Wood", [Enum.Material.WoodPlanks] = "WoodPlanks",
	[Enum.Material.Brick] = "Brick", [Enum.Material.Cobblestone] = "Cobblestone", [Enum.Material.Concrete] = "Concrete",
	[Enum.Material.Pavement] = "Concrete", [Enum.Material.Asphalt] = "Concrete", [Enum.Material.Granite] = "Granite",
	[Enum.Material.Slate] = "Slate", [Enum.Material.Rock] = "Granite", [Enum.Material.Basalt] = "Granite",
	[Enum.Material.Limestone] = "Slate", [Enum.Material.Sandstone] = "Slate", [Enum.Material.CrackedLava] = "Granite",
	[Enum.Material.Marble] = "Marble", [Enum.Material.Pebble] = "Pebble",
	[Enum.Material.Metal] = "Metal", [Enum.Material.DiamondPlate] = "DiamondPlate", [Enum.Material.CorrodedMetal] = "CorrodedMetal",
	[Enum.Material.Foil] = "Foil",
	[Enum.Material.Fabric] = "Fabric", [Enum.Material.Carpet] = "Fabric",
	[Enum.Material.Ice] = "Ice", [Enum.Material.Glacier] = "Ice", [Enum.Material.Glass] = "Glass",
	[Enum.Material.Plastic] = "Plastic", [Enum.Material.SmoothPlastic] = "SmoothPlastic", [Enum.Material.Neon] = "Neon",
}
local BROKEN = { Snow = true, Air = true, ForceField = true, Climb = true } -- (no usable loop: Snow's asset is gone)

local group: SoundGroup? = nil
local sounds: { [string]: Sound } = {}
local levels: { [string]: number } = {}
local host: BasePart? = nil
local hush: RBXScriptConnection? = nil

-- Roblox's stock character sounds: its plastic walking and climbing loops never play under ours
local STOCK = { Running = true, Climbing = true }
local function muteStock(child: Instance)
	if STOCK[child.Name] and (child:IsA("Sound") or child:IsA("AudioPlayer")) then
		(child :: any).Volume = 0
	end
end

local function source(): SoundGroup?
	if group and group.Parent then
		return group
	end
	group = SoundService:FindFirstChild("FootstepSounds") :: SoundGroup?
	return group
end

-- does a loop cover this ground (then the Controller's per-foot step sound stays quiet on it)
function Footfall.covers(material: Enum.Material): boolean
	local name = LOOP[material]
	local g = source()
	return name ~= nil and not BROKEN[name] and g ~= nil and g:FindFirstChild(name) ~= nil
end

-- a new body: its own copies of the loops, in its root, so the steps come from where you are
function Footfall.bind(character: Model)
	for _, s in sounds do
		s:Destroy()
	end
	sounds, levels = {}, {}
	host = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if hush then
		hush:Disconnect()
		hush = nil
	end
	if host then
		for _, child in host:GetChildren() do
			muteStock(child)
		end
		hush = host.ChildAdded:Connect(muteStock)
	end
	local g = source()
	if not host or not g then
		return
	end
	for _, template in g:GetChildren() do
		if template:IsA("Sound") and not BROKEN[template.Name] then
			local s = template:Clone()
			s.Name = "Footfall" .. template.Name
			s.Looped = true
			s.Volume = 0
			s.SoundGroup = g
			s.RollOffMaxDistance = 60
			s:SetAttribute("Base", template.Volume)
			s:SetAttribute("Pace", template.PlaybackSpeed)
			s.Parent = host
			sounds[template.Name] = s
			levels[template.Name] = 0
		end
	end
end

-- every frame: which ground (nil: none, or not walking), how fast the feet go, how loud (0..1.4)
function Footfall.update(dt: number, material: Enum.Material?, speed: number, loud: number)
	local want = material and LOOP[material]
	if want and not sounds[want] then
		want = nil
	end
	for name, s in sounds do
		local goal = if name == want then loud else 0
		local k = math.min(1, dt * (if goal > levels[name] then 9 else 6))
		levels[name] += (goal - levels[name]) * k
		local level = levels[name]
		if level > 0.01 then
			-- the loops were recorded at a walk of 12 studs a second
			s.PlaybackSpeed = math.clamp(speed / 12, 0.55, 1.9) * (s:GetAttribute("Pace") or 1)
			s.Volume = (s:GetAttribute("Base") or 0.3) * level
			if not s.IsPlaying then
				s.TimePosition = math.random() * math.max(0.1, s.TimeLength - 0.5)
				s:Play()
			end
		elseif s.IsPlaying then
			s.Volume = 0
			s:Pause()
		end
	end
end

function Footfall.silence()
	for name, s in sounds do
		levels[name] = 0
		s.Volume = 0
		if s.IsPlaying then
			s:Pause()
		end
	end
end

return Footfall
