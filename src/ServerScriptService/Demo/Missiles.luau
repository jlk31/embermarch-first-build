--!strict
-- Missiles (server, pass 9b): stones and apples thrown at players. The server decides each throw (where from, at whom,
-- how long it flies) and, when it gets there, how it lands: Combat.strikePlayer with a `missile` blow (rolled
-- through, parried, blocked, or taken). Every screen draws it ("Missile", then "MissileEnd" with the outcome).
-- Aimed where you stood when it was thrown: step out of its line and it flies past.
-- The Slingpell (a Model tagged "Slingpell", Assets.Props.Slingpell: a training pell with a counterweighted throwing
-- arm; its +X looks down its lane): hold E at it to wind it, and it lobs a volley at you (DemoConfig.SLINGPELL) and
-- tells you at the end how many you turned aside (a parry trainer).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local DemoConfig = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("DemoConfig"))
local clock = DemoConfig.clock -- (SA 2.1: time() on SA, os.clock on the old path)

local Missiles = {}
Missiles.fx = nil :: RemoteEvent? -- wired by DemoServer
Missiles.combat = nil :: any

local SP = (DemoConfig :: any).SLINGPELL
local nextId = 0

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- (nor at a body fresh from death: RespawnGrace is an os.clock deadline DemoServer sets)
	if not character or not humanoid or humanoid.Health <= 0 or character:GetAttribute("Downed") or clock() < (character:GetAttribute("RespawnGrace") or 0) then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- one throw at a player: `wind` seconds for the arm, then the flight. Yields until it lands; returns the outcome.
-- `still`: asked as the wind ends. False (the thrower fell or was staggered): it drops from the hand and nobody is struck
function Missiles.throw(thrower: Model, player: Player, from: Vector3, kind: string, damage: number, speed: number, wind: number, still: (() -> boolean)?): string?
	local root = rootOf(player)
	local fx = Missiles.fx
	if not root or not fx then
		return nil
	end
	local body = root.Parent
	local to = root.Position + Vector3.new(0, 0.7, 0)
	local flight = (to - from).Magnitude / speed
	nextId += 1
	local id = nextId
	fx:FireAllClients("Missile", id, thrower, from, to, wind, flight, kind)
	task.wait(wind)
	if still and not still() then
		fx:FireAllClients("MissileEnd", id, "cut")
		return nil
	end
	task.wait(flight)
	local result = "miss"
	local now = rootOf(player)
	if now and now.Parent == body and (now.Position + Vector3.new(0, 0.7, 0) - to).Magnitude < 3.4 then -- (a throw at the dead never lands on the respawned)
		result = Missiles.combat.strikePlayer(player, thrower, { damage = damage, missile = true, label = kind }) or "miss"
	end
	fx:FireAllClients("MissileEnd", id, result, player.Character)
	return result
end

----- The Slingpell -----
local busy: { [Model]: boolean } = {}

local function armAt(pell: Model, deg: number): Vector3
	local axle = pell:GetPivot() * (pell:GetAttribute("Axle") :: CFrame)
	local turn = axle * CFrame.Angles(0, 0, math.rad(deg))
	for _, p in pell:GetChildren() do
		local from = p:GetAttribute("FromAxle")
		if p:IsA("BasePart") and typeof(from) == "CFrame" then
			p.CFrame = turn * from
		end
	end
	return (turn * CFrame.new(pell:GetAttribute("Cup") :: Vector3)).Position
end

-- whether a body stands in the pell's lane: before it (its +X), not too close, not too far, not off to the side
local function inLane(pell: Model, at: Vector3): boolean
	local rel = pell:GetPivot():PointToObjectSpace(at)
	return rel.X > 5 and rel.X < SP.range and math.abs(rel.Z) < rel.X * 0.9
end

local function volley(pell: Model, player: Player, prompt: ProximityPrompt)
	local fx = Missiles.fx
	if busy[pell] or not fx then
		return
	end
	busy[pell] = true
	prompt.Enabled = false
	fx:FireClient(player, "Slingpell", "start")
	task.wait(2.5) -- (time to walk out into the lane)
	local punched, total, strays = 0, 0, 0
	while total < SP.volley and player.Parent do
		local root = rootOf(player)
		if not root then
			break
		end
		if not inLane(pell, root.Position) then
			strays += 1
			if strays == 1 or strays % 4 == 0 then
				fx:FireClient(player, "Slingpell", "lane")
			end
			if strays > 10 then
				break
			end
			task.wait(0.8)
			continue
		end
		total += 1
		local from = armAt(pell, SP.release) -- (where the cup lets go; every screen swings the arm to it)
		armAt(pell, SP.rest)
		local t0 = clock()
		local result = Missiles.throw(pell, player, from, if math.random() < SP.apples then "apple" else "stone", SP.damage, SP.speed, SP.wind)
		if result == "parried" then
			punched += 1
		end
		task.wait(math.max(0.3, SP.every - (clock() - t0)))
	end
	if total > 0 and player.Parent then
		fx:FireClient(player, "Slingpell", "done", punched, total)
	end
	task.wait(1)
	busy[pell] = nil
	prompt.Enabled = true
end

local function setUp(pell: Instance)
	if not pell:IsA("Model") or not pell:GetAttribute("Axle") or pell:FindFirstChild("Wind", true) then
		return
	end
	armAt(pell, SP.rest)
	local frame = pell.PrimaryPart or pell:FindFirstChildWhichIsA("BasePart")
	if not frame then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Wind"
	prompt.ActionText = "Wind the pell"
	prompt.ObjectText = "Slingpell"
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = frame
	prompt.Triggered:Connect(function(player)
		task.spawn(volley, pell, player, prompt)
	end)
end

function Missiles.init()
	for _, pell in CollectionService:GetTagged("Slingpell") do
		setUp(pell)
	end
	CollectionService:GetInstanceAddedSignal("Slingpell"):Connect(setUp)
end

return Missiles
