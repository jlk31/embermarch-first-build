--!nonstrict
-- Thornsight (server; pass 9g-6): bible 12.8 #1. The client draws it (DemoClient.Thornsight); here, who has it on (the
-- player attribute Thornsight) and what it costs: nothing standing still, DemoConfig.THORNSIGHT.drain Ember a second on
-- the move (Combat's Ember floor doesn't top it up while it's on); at none, it closes. A toggle that opens only while
-- crouched (the character's Sneaking) and closes when you stand (DemoServer's Sneak calls Thornsight.off).
-- Requests (DemoServer "Thornsight"): { on = boolean }.
-- Container: ServerScriptService.Demo

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DemoConfig = require(ReplicatedStorage:WaitForChild("Demo"):WaitForChild("DemoConfig"))

local T = DemoConfig.THORNSIGHT
local Thornsight = {}

local function set(player: Player, on: boolean)
	player:SetAttribute("Thornsight", on or nil)
end

function Thornsight.request(player: Player, payload: any): any
	if typeof(payload) ~= "table" then
		return nil
	end
	local want = payload.on == true
	if want and ((player:GetAttribute("Ember") or 0) <= 0 or not (player.Character and player.Character:GetAttribute("Sneaking"))) then
		return { ok = false }
	end
	set(player, want)
	return { ok = true }
end

function Thornsight.off(player: Player)
	set(player, false)
end

task.spawn(function()
	while true do
		local dt = task.wait(0.25)
		for _, player in Players:GetPlayers() do
			if not player:GetAttribute("Thornsight") then
				continue
			end
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or not player.Character:GetAttribute("Sneaking") then
				set(player, false)
				continue
			end
			if (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 2 then
				local had = player:GetAttribute("Ember") or 0
				local e = had - T.drain * dt
				player:SetAttribute("Ember", math.max(math.min(0, had), e)) -- (a debt, Ember Debt, stays owed)
				if e <= 0 then
					set(player, false)
				end
			end
		end
	end
end)

return Thornsight
