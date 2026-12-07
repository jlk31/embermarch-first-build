--!nonstrict
-- TestingGrounds (server): the pads in workspace.TestingGrounds. [E] on an enemy pad spawns that kind
-- on its Spot (a Dummy pad a training dummy, its Spot's Dummy attribute "Striking" or "Parry"), on an
-- ally pad an ally of that role who joins your squad (hand-signs, N) while there's room in it, and the
-- Clear pad takes away everything the pads made. The OPEN pads are everyone's, the rest Studio and devs only.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Enemies = require(script.Parent.Enemies)
local AI = require(script.Parent.AI)
local DemoConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Demo"):WaitForChild("DemoConfig"))
local clock = DemoConfig.clock -- (SA 2.1: time() on SA, os.clock on the old path)

-- the kinds a pad may spawn (the rest of DemoConfig.ENEMIES is not part of the testing roster)
local ROSTER = { Skeleton = true, Raider = true, GorranSergeant = true, MercyBlade = true, GreyKnight = true, TownGuard = true, Champion = true, Warden = true }

-- the kinds any player may call: the Walls' counters are filled on foes
local OPEN = { Skeleton = true, Raider = true, GreyKnight = true }
-- their foes keep to their own pad: they hunt no one, and let go of anyone this far from the Spot, so nobody calls a foe
-- onto the spawn (59 studs off) or the brazier (41 at its nearest)
local LEASH = 35

local grounds = workspace:WaitForChild("TestingGrounds", 30)
if not grounds then
	return
end

local function isDev(player: Player): boolean
	-- (the one list, DV2; DevGateTest drops the Studio pass, as DemoServer's studio() does)
	return (RunService:IsStudio() and game:GetService("ReplicatedStorage").Demo:GetAttribute("DevGateTest") ~= true) or DemoConfig.isDevId(player.UserId)
end

local made = {} -- { e } from the pads
local MAX_FOES = 6 -- live foes from every pad together
local lastPress = {} -- [pad] = clock() (one press a second)
local ROOM = 16 -- (studs: a foe never rises closer than this to the one who called it; the prompt reaches the Spot)

local function alive(e): boolean
	return e.model ~= nil and e.model.Parent ~= nil and not e.model:GetAttribute("Dead")
end

local function clear(player: Player)
	for _, e in made do
		if e.model and e.model.Parent then
			if e.kind == "Ally" then
				Enemies.removeFriend(e)
			elseif e.kind == "Dummy" then
				Enemies.remove(e.model)
			else
				Enemies.damage(e.model, 1e6, 0, player, {})
			end
		end
	end
	table.clear(made)
end

local function spawn(player: Player, pad: Instance, spot: BasePart)
	local kind = pad:GetAttribute("SpawnKind")
	local role = pad:GetAttribute("AllyRole")
	-- the cap: a pad's Cap attribute (one foe at a time by default, three allies) and MAX_FOES in all; the dead make room
	for i = #made, 1, -1 do
		if not alive(made[i]) then
			table.remove(made, i)
		end
	end
	local mine, foes = 0, 0
	for _, e in made do
		mine += if e.pad == pad then 1 else 0
		foes += if e.kind ~= "Ally" then 1 else 0
	end
	if mine >= (pad:GetAttribute("Cap") or if role then 3 else 1) or (not role and foes >= MAX_FOES) then
		return
	end
	local ok, e
	if kind == "Dummy" then
		ok, e = pcall(Enemies.spawnDummy, spot)
	elseif ROSTER[kind] then
		local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local at = nil
		if body then
			local flat = Vector3.new(1, 0, 1)
			local away = (spot.Position - body.Position) * flat
			if away.Magnitude < ROOM then
				local dir = if away.Magnitude > 0.5 then away.Unit else ((spot.Position - pad.Position) * flat).Unit
				local pos = body.Position * flat + Vector3.new(0, spot.Position.Y, 0) + dir * ROOM
				at = CFrame.lookAt(pos, Vector3.new(body.Position.X, pos.Y, body.Position.Z))
			end
		end
		ok, e = pcall(Enemies.spawnKind, kind, spot, at)
		if ok and e and OPEN[kind] then
			e.def = table.clone(e.def) -- (its own row: the Walls and the rest share ENEMIES')
			e.def.hunter, e.def.leash = nil, LEASH
			e.home = e.home.Rotation + Vector3.new(spot.Position.X, e.home.Y, spot.Position.Z)
		end
	elseif role then
		ok, e = pcall(Enemies.spawnAlly, spot, role)
		if ok and e and AI.join(e, player) then
			player:SetAttribute("SquadOrder", AI.squad(player).order)
		end
	else
		return
	end
	if ok and e then
		e.pad = pad
		table.insert(made, e)
		-- a boss rises on the pad you're standing on: it holds a few breaths before it fights, so you can step off
		local def = DemoConfig.ENEMIES[kind]
		if def and (def.boss or kind == "Champion") then
			e.busy = true
			local epoch = e.epoch
			task.delay(3, function()
				if e.epoch == epoch and e.state == "Active" then
					e.busy = false
				end
			end)
		end
	else
		warn("[TestingGrounds] couldn't spawn " .. tostring(kind or role) .. ": " .. tostring(e))
	end
end

for _, p in grounds:GetDescendants() do
	if p:IsA("ProximityPrompt") and string.sub(p.Parent.Name, 1, 4) == "Pad_" then
		p:SetAttribute("DevOnly", if OPEN[p.Parent:GetAttribute("SpawnKind")] then nil else true) -- (DevPanel hides it from everyone else)
		p.Triggered:Connect(function(player)
			local pad = p.Parent
			if not (isDev(player) or OPEN[pad:GetAttribute("SpawnKind")]) then
				return
			end
			if clock() - (lastPress[pad] or -math.huge) < 1 then
				return
			end
			lastPress[pad] = clock()
			local spot = pad:FindFirstChild("Spot")
			if pad:GetAttribute("Clear") then
				clear(player)
			elseif spot then
				spawn(player, pad, spot)
			end
		end)
	end
end
