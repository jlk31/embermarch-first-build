--!nonstrict
-- LoadingScreen
-- The first thing a player sees: the Veil (ReplicatedFirst.Veil) with the game's name in its aperture and a
-- bone thread that fills as the world loads. When everything is here (or after PATIENCE), "Press any key"; on the press the
-- veil goes to black, and lifts once Boot has the body in (SceneReady).
-- Talks to the rest of the game through the player's attributes:
--   LoadingState  "loading" -> "ready" -> "begun" -> "done"
--   LoadingBegun  true once the player has pressed to begin (Boot waits for it)
--   SceneReady    set by Boot once the character is in
-- Studio: workspace LoadingHold (or the player's LoadingHold) keeps the veil up, to look at it.
-- Container: ReplicatedFirst

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")

local Veil = require(ReplicatedFirst:WaitForChild("Veil"))

local player = Players.LocalPlayer
pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)
-- AgentQuick (DemoConfig.agentQuick, the same rule): an agent's Studio test player gets no veil and no press; Boot
-- and Realm read these as a veil already passed
if RunService:IsStudio() and player.UserId < 0 and game:GetService("ReplicatedStorage"):WaitForChild("Demo"):GetAttribute("AgentQuick") == true then
	player:SetAttribute("LoadingBegun", true)
	player:SetAttribute("VeilOpen", true)
	player:SetAttribute("LoadingState", "done")
	return
end
player:SetAttribute("LoadingState", "loading")

local LORE = {
	"1 2 3 4 5 and Z X C V cast your thorn or your spells. Tab turns the bank.",
	"6 calls your Art, 7 your Skill. Rebind any key in Menu, Controls.",
	"LMB cuts. F is a heavy. Hold RMB to guard; press it on the blow to parry.",
	"Q rolls. T locks on. H draws or puts away the blade. R drinks.",
	"M opens the menu. Your goals are in Ember Core.",
}
local veil = Veil.raise({ kicker = "E M B E R M A R C H", title = "Embermarch", sub = "The Testing Grounds", lore = LORE })

local STAGE = { "Stretching the canvas", "Mixing the pigment", "Threading the loom", "Waiting on the Painter" }
local MIN = 4.5
local PATIENCE = 30 -- (a download that never ends doesn't hold you past this)
local t0 = os.clock()
local ready = false
local shown = 0
local steps = RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local queue = ContentProvider.RequestQueueSize
	local k = 0
	k += if game:IsLoaded() then 0.4 else 0.1
	k += 0.35 * math.clamp(1 - queue / 60, 0, 1)
	k += 0.25 * math.clamp((now - t0) / MIN, 0, 1)
	k = math.min(k, if ready then 1 else 0.97)
	local s = math.clamp(math.floor(k * #STAGE) + 1, 1, #STAGE)
	if s ~= shown then
		shown = s
	end
	veil:progress(k, STAGE[s] .. "\u{2026}")
	local hold = player:GetAttribute("LoadingHold") == true or (RunService:IsStudio() and workspace:GetAttribute("LoadingHold") == true)
	if not ready and game:IsLoaded() and (queue <= 2 or now - t0 > PATIENCE) and now - t0 > MIN and not hold then
		ready = true
	end
end)

while not ready do
	task.wait(0.1)
end
steps:Disconnect()
player:SetAttribute("LoadingState", "ready")
veil:ready()

----- begun: to black, then the scene lifts it -----
player:SetAttribute("LoadingState", "begun")
player:SetAttribute("LoadingBegun", true)
veil:iris(1.6)
local w0 = os.clock()
while not player:GetAttribute("SceneReady") and os.clock() - w0 < 60 do
	task.wait(0.05)
end
player:SetAttribute("VeilOpen", true)
veil:dissolve(0.9)
task.wait(0.9)
player:SetAttribute("LoadingState", "done")
