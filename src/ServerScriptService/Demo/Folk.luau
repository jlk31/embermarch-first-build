--!nonstrict
-- Folk (server)
-- What is left of the folk: the hand-signs a player gives the squad that walks with them (AI.order).
-- Allies join a player's squad from the TestingGrounds ally pads (AI.join). The wayfarers' camps,
-- watch-posts and quests are in ServerStorage.Dropped.Server.Folk.

local CollectionService = game:GetService("CollectionService")

local AI = require(script.Parent.AI)

local Folk = {}

-- a hand-sign: { order, point?, target? }
function Folk.sign(player: Player, payload: any): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if typeof(payload) ~= "table" or typeof(payload.order) ~= "string" or not root then
		return false
	end
	local point = payload.point
	if typeof(point) ~= "Vector3" or point ~= point or (point - root.Position).Magnitude > 160 then
		point = nil
	end
	local target = payload.target
	if typeof(target) ~= "Instance" or not target:IsA("Model") or not CollectionService:HasTag(target, "DemoEnemy") then
		target = nil
	end
	if payload.order == "go" and not point then
		return false
	end
	return AI.order(player, payload.order, point, target)
end

AI.onOrder = function(player: Player, order: string)
	player:SetAttribute("SquadOrder", order)
end

return Folk
