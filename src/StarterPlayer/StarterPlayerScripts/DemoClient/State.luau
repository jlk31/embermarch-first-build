--!nonstrict
-- State
-- What the client needs to agree on: the remotes, which screens are open (any open screen frees
-- the mouse and drops shift-lock), the player's settings, and whether control is in their hands.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local State = {}

local Demo = ReplicatedStorage:WaitForChild("Demo")
local remotes = Demo:WaitForChild("Remotes")
State.requestRemote = remotes:WaitForChild("Request") :: RemoteFunction
State.combatRemote = remotes:WaitForChild("Combat") :: RemoteEvent
State.fxRemote = remotes:WaitForChild("Fx") :: RemoteEvent

function State.request(action: string, payload: any?): any
	local ok, result = pcall(function()
		return State.requestRemote:InvokeServer(action, payload)
	end)
	return if ok then result else nil
end

-- fx kinds handled outside Fx: State.fxHandlers[kind] = function(...)
State.fxHandlers = {} :: { [string]: (...any) -> () }

-- (SA5) on Server Authority the fight's own calls ride the timeline, not the remote: the Fight context's Cmd action
-- carries (seq, code, arg), one call per simulation frame in order. The server drops these on the remote (DemoServer),
-- and Hit is not sent at all: the server finds the hits itself (Combat, HitHistory).
local DemoConfig = require(Demo:WaitForChild("DemoConfig"))
local SA_CMD = { Swing = true, Block = true, Dodge = true, Breath = true, Hit = true, WeaveAim = true, Weave = true, Lock = true }
local cmds: { Vector3 } = {}
local cmdSeq = 0
local firedAt = -math.huge
local firedStep = -1
local Sim = if DemoConfig.SA then require(Demo:WaitForChild("FightSim")) else nil -- (Sim.steps: the live steps, shared with the pump)
-- (SA feel) fired at once when it can be: a call fired at the press is in this frame's step, one fired in
-- PreSimulation only in the next. One fire per simulation step and per frame: two before one step would be one
-- sample (the second overwrites the first). Counted by step, not by a frame's wall time, which held the next call
-- a frame too long. Replay steps are not counted
local function fireCmd()
	local v = cmds[1]
	if not v or not Sim or Sim.steps == firedStep or time() <= firedAt then
		return
	end
	local ctx = game:GetService("Players").LocalPlayer:FindFirstChild("Fight")
	local act = ctx and ctx:FindFirstChild("Cmd") :: InputAction?
	if act then
		table.remove(cmds, 1)
		firedAt, firedStep = time(), Sim.steps
		act:Fire(v)
	end
end
local function saCombat(action: string, a: any, b: any, c: any)
	local code, arg = nil, 0
	if action == "Swing" then
		if a == "light" then
			code, arg = 1, (tonumber(b) or 1) * 10 + (tonumber(c) or 0) -- (index, Tempered's variant)
		elseif a == "heavy" then
			code, arg = if c == -1 then 2 else 3, if c == -1 then 0 else math.round((tonumber(c) or 0) * 1000) -- (press; release, charge)
		elseif a == "counter" then
			code = 4
		end
	elseif action == "Dodge" and typeof(a) == "Vector3" then
		code, arg = 5, math.round(math.deg(math.atan2(a.X, a.Z))) -- (the roll's flat way, in whole degrees)
	elseif action == "Breath" then
		code = 6
	elseif action == "Block" then
		code = if a == true then 7 else 8
	elseif action == "Lock" then
		code, arg = 9, if a then 1 else 0 -- (SA6: the server picks the body as the CameraRig did, from its copy of the camera)
	elseif action == "Weave" then
		-- (SA6) a spell: its row number and a blink's flat way (+180 degrees); the server aims every other form itself
		local spells = require(Demo:WaitForChild("Weave")).SPELLS
		local root = game:GetService("Players").LocalPlayer.Character
		root = root and root:FindFirstChild("HumanoidRootPart")
		local ix = nil
		for i, row in spells do
			if row.id == a then
				ix = i
			end
		end
		local way = if root and typeof(b) == "Vector3" then (b - root.Position) * Vector3.new(1, 0, 1) else Vector3.zero
		if ix then
			code, arg = 10, ix * 1000 + (if way.Magnitude > 0.01 then math.round(math.deg(math.atan2(way.X, way.Z))) else 0) + 180
		end
	end
	if code then
		cmdSeq = cmdSeq % 999 + 1 -- (numbered in order now: State.cmdSeq says which call a prediction waits for)
		State.cmdSeq = cmdSeq
		table.insert(cmds, Vector3.new(cmdSeq, code, arg))
		fireCmd()
	end
end
if DemoConfig.SA then
	game:GetService("RunService").PreSimulation:Connect(fireCmd)
	Sim.add(function() end) -- (binds the step, which counts Sim.steps)
end

function State.combat(...)
	if DemoConfig.SA and SA_CMD[(...)] then
		saCombat(...)
		return
	end
	State.combatRemote:FireServer(...)
end

----- Open screens -----
local open: { [string]: boolean } = {}

function State.push(name: string)
	open[name] = true
end

function State.pop(name: string)
	open[name] = nil
end

function State.screenOpen(): boolean
	return next(open) ~= nil
end

function State.isOpen(name: string): boolean
	return open[name] == true
end

----- Control -----
-- false until the body is in, and during death; the combat controller and camera respect it
State.inControl = false

-- your banner is stained (Standard keeps it, from the server's Stain; nobody else is told)
State.stained = false

----- Settings -----
State.settings = { side = "Right", shake = true, music = 0.6 }
State.settingsChanged = Instance.new("BindableEvent")

function State.setSetting(key: string, value: any)
	State.settings[key] = value
	State.settingsChanged:Fire(key, value)
	task.spawn(State.request, "Settings", State.settings)
end

return State
