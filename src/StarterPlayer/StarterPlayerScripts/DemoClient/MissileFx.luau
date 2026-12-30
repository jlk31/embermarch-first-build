--!nonstrict
-- MissileFx
-- Everything thrown at you, as the server's Missiles module decides it ("Missile" / "MissileEnd"): the Slingpells'
-- stones and arms, and the MercyBlades' knives. (Lifted from the dropped Martial client, which used to carry it.)
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo:WaitForChild("DemoConfig"))
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local CameraRig = require(script.Parent.CameraRig)
local Hud = require(script.Parent.Hud)

local MissileFx = {}

local player = Players.LocalPlayer
local KIT = Demo:WaitForChild("Assets"):WaitForChild("Martial")
local AIR = Color3.fromRGB(232, 234, 238)
local rng = Random.new()

local function piece(name: string): BasePart
	local p = (KIT:FindFirstChild(name) :: BasePart):Clone()
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	return p
end

----- What's thrown at you (Missiles) -----
local SP = DemoConfig.SLINGPELL
local debris = workspace:FindFirstChild("DemoDebris") or workspace

-- a Slingpell's throwing arm at an angle (degrees about its axle: 0 straight out toward the lane, 90 up)
local function armAt(pell: Model, deg: number)
	local axle = pell:GetPivot() * (pell:GetAttribute("Axle") or CFrame.identity)
	local turn = axle * CFrame.Angles(0, 0, math.rad(deg))
	for _, p in pell:GetChildren() do
		local from = p:GetAttribute("FromAxle")
		if p:IsA("BasePart") and typeof(from) == "CFrame" then
			p.CFrame = turn * from
		end
	end
	return turn * CFrame.new(pell:GetAttribute("Cup") or Vector3.zero)
end

local flying = {} -- id -> { part, from, to, t0, wind, flight, pell, ended }
local swinging = {} -- pell -> { t0, wind }

local function ease(a: number, style: string): number
	a = math.clamp(a, 0, 1)
	return if style == "in" then a * a elseif style == "out" then 1 - (1 - a) * (1 - a) else (1 - math.cos(a * math.pi)) / 2
end

-- the arm's angle `t` seconds into a throw that lets go at `wind`
local function armAngle(t: number, wind: number): number
	if t < wind then
		return SP.rest + (SP.release - SP.rest) * ease(t / wind, "in")
	elseif t < wind + 0.25 then
		return SP.release + (SP.follow - SP.release) * ease((t - wind) / 0.25, "out")
	end
	return SP.follow + (SP.rest - SP.follow) * ease((t - wind - 0.25) / 1.1, "sine")
end

local function settle(pell: Model)
	if pell:IsA("Model") and pell:GetAttribute("Axle") then
		armAt(pell, SP.rest)
	end
end
for _, pell in CollectionService:GetTagged("Slingpell") do
	settle(pell)
end
CollectionService:GetInstanceAddedSignal("Slingpell"):Connect(settle)

local function stoneTrail(p: BasePart)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.12, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.12, 0)
	a1.Parent = p
	local tr = Instance.new("Trail")
	tr.Attachment0, tr.Attachment1 = a0, a1
	tr.Lifetime = 0.14
	tr.Color = ColorSequence.new(AIR)
	tr.Transparency = NumberSequence.new(0.5, 1)
	tr.FaceCamera = true
	tr.Parent = p
end

State.fxHandlers.Missile = function(id: number, thrower: Instance?, from: Vector3, to: Vector3, wind: number, flight: number, kind: string)
	local p = piece(if kind == "apple" then "Apple" elseif kind == "knife" then "MercyKnife" else "SlingStone")
	for _, c in p:GetDescendants() do
		if c:IsA("BasePart") then
			c.CanCollide, c.CanQuery, c.CanTouch = false, false, false
		end
	end
	stoneTrail(p)
	p.CFrame = CFrame.new(from)
	p.Parent = debris
	local pell = if thrower and thrower:IsA("Model") and thrower:GetAttribute("Axle") then thrower else nil
	-- (a body that throws - Oswy with his apples - holds it in his hand until he lets go)
	local hand = if not pell and thrower and thrower:IsA("Model") then thrower:FindFirstChild("Right Arm") :: BasePart? else nil
	local t0 = os.clock()
	flying[id] = { part = p, from = from, to = to, t0 = t0, wind = wind, flight = flight, pell = pell, hand = hand, spin = rng:NextUnitVector() }
	if pell then
		swinging[pell] = { t0 = t0, wind = wind }
		Kit.sound("grind", pell.PrimaryPart, 0.35, 1.4) -- (the arm let go of its catch)
		task.delay(wind, Kit.sound, "whoosh", pell.PrimaryPart, 0.5, 0.8)
	end
	Debris:AddItem(p, wind + flight + 4)
end

-- where a stone is `t` seconds into its throw (in the cup until the arm lets go; then a lob along its line)
local function stoneAt(f, t: number): Vector3
	if t < f.wind then
		if f.hand then
			return (f.hand.CFrame * CFrame.new(0, -1.15, 0)).Position
		end
		return if f.pell then (armAt(f.pell, armAngle(t, f.wind))).Position else f.from
	end
	local s = math.clamp((t - f.wind) / f.flight, 0, 1)
	local h = (f.to - f.from).Magnitude * 0.05
	return f.from:Lerp(f.to, s) + Vector3.new(0, 4 * h * s * (1 - s), 0)
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for pell, sw in swinging do
		local t = now - sw.t0
		if not pell.Parent or t > sw.wind + 1.4 then
			swinging[pell] = nil
			if pell.Parent then
				armAt(pell, SP.rest)
			end
		else
			armAt(pell, armAngle(t, sw.wind))
		end
	end
	for id, f in flying do
		if f.ended or not f.part.Parent then
			flying[id] = nil
			continue
		end
		local t = now - f.t0
		if t > f.wind + f.flight + 0.5 then
			-- (the word never came: let it fall)
			flying[id] = nil
			f.part.Anchored = false
			continue
		end
		if f.hand and not f.released and t >= f.wind then
			f.released = true
			f.from = f.part.Position -- (it leaves from where his hand let go)
		end
		local at = stoneAt(f, math.min(t, f.wind + f.flight))
		f.part.CFrame = CFrame.new(at) * CFrame.fromAxisAngle(f.spin, t * 14)
	end
end)

-- let it go into the world on its own: thrown off along `velocity`, bouncing where it lands
local function loose(p: BasePart, velocity: Vector3)
	for _, c in p:GetDescendants() do
		if c:IsA("BasePart") then
			c.Massless = true
		end
	end
	p.Massless = false
	p.CanCollide = true
	p.Anchored = false
	p.AssemblyLinearVelocity = velocity
	p.AssemblyAngularVelocity = rng:NextUnitVector() * 20
end

State.fxHandlers.MissileEnd = function(id: number, result: string, character: Model?)
	local f = flying[id]
	if not f then
		return
	end
	f.ended = true
	flying[id] = nil
	local p = f.part
	local at = p.Position
	local dir = (f.to - f.from).Unit
	local mine = character ~= nil and character == player.Character
	if result == "deflected" or result == "parried" then
		-- punched out of the air: it goes off sideways and up, and the air rings where the knuckles met it
		local side = dir:Cross(Vector3.yAxis)
		side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
		local away = (-dir * 0.5 + side * rng:NextNumber(-1, 1) + Vector3.new(0, rng:NextNumber(0.5, 1.1), 0)).Unit
		loose(p, away * rng:NextNumber(38, 55))
		Kit.spark(at, AIR, 6, 18, 0.2)
		Kit.sound("thud", nil, 0.5, 1.6 + rng:NextNumber(0, 0.3))
		if mine then
			CameraRig.shake(0.12)
		end
	elseif result == "blocked" then
		loose(p, (-dir + Vector3.new(0, 0.4, 0)).Unit * 12)
		Kit.sound("thud", nil, 0.5, 1.1)
	elseif result == "hit" or result == "downed" then
		loose(p, (-dir * 0.4 + Vector3.new(0, 0.3, 0)) * 8)
		Kit.puff(at, Color3.fromRGB(150, 140, 128), 3, 0.4)
	elseif result == "cut" then
		loose(p, Vector3.new(0, -4, 0)) -- (never thrown: it falls from the hand)
	else
		-- rolled through, or stepped out of its line: it flies on past
		loose(p, dir * 40 + Vector3.new(0, -4, 0))
	end
	Debris:AddItem(p, 3)
end

-- the pell's tally, at the end of a winding
State.fxHandlers.Slingpell = function(stage: string, punched: number?, total: number?)
	if stage == "start" then
		Hud.note("The pell's arm creaks back. Stand before it, blade out: parry (RMB on the hit) to turn the stones aside.", Kit.C.BONE)
	elseif stage == "lane" then
		Hud.note("Stand before the pell, in its lane.", Kit.C.ASH)
	elseif stage == "done" then
		Hud.note(`The pell rests. {punched or 0} of {total or 0} turned aside.`, if (punched or 0) >= (total or 1) * 0.7 then Kit.C.GOLD else Kit.C.BONE)
	end
end

return MissileFx
