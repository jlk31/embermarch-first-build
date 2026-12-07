--!nonstrict
-- Duel (SA7, sa_spec 4; required by Fx on Server Authority only)
-- Opponent prediction: a PvP mark (Fx "Duel": the foe's body and the server time the mark lapses) puts that body in the
-- duel list. The PREDICT_MAX nearest live ones are predicted (RunService:SetPredictionMode On, owner call SA-B); a lapsed
-- mark, a dead or gone body, or one pushed out of the nearest set goes back to Automatic. The server keeps the same list
-- (Combat.predicted) and judges blows on those foes at now.
-- Mispredictions: RunService.Misprediction is counted with its stats.ResimulationTime, kept on LocalPlayer attributes
-- for the dev panel (Perf.report) and the tests: SaMispredict (total), SaMisMin and SaResimMs (the last full minute),
-- SaMisRate (per minute since the body came), SaPredicted (bodies predicted now).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local State = require(script.Parent.State)

local Duel = {}
Duel.PREDICT_MAX = 2
local player = Players.LocalPlayer
local marks: { [Model]: number } = {}
local on: { [Model]: boolean } = {}

local function setMode(m: Model, mode: Enum.PredictionMode)
	local ok, err = pcall(function()
		RunService:SetPredictionMode(m, mode)
	end)
	if not ok then
		warn("[Duel] " .. tostring(err))
	end
end

function Duel.refresh()
	local now = workspace:GetServerTimeNow()
	local me = player.Character
	local root = me and me:FindFirstChild("HumanoidRootPart")
	local list = {}
	for m, lapse in marks do
		local h = m:FindFirstChildOfClass("Humanoid")
		local r = m:FindFirstChild("HumanoidRootPart")
		if lapse < now or not m.Parent or not h or h.Health <= 0 or not r then
			marks[m] = nil
		elseif root then
			table.insert(list, { m = m, d = (r.Position - root.Position).Magnitude })
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local want, n = {}, 0
	for i = 1, math.min(Duel.PREDICT_MAX, #list) do
		want[list[i].m] = true
		n += 1
	end
	for m in on do
		if not want[m] then
			on[m] = nil
			if m.Parent then
				setMode(m, Enum.PredictionMode.Automatic)
			end
		end
	end
	for m in want do
		if not on[m] then
			on[m] = true
			setMode(m, Enum.PredictionMode.On)
		end
	end
	player:SetAttribute("SaPredicted", n)
end

function Duel.predicting(): { [Model]: boolean }
	return on
end

State.fxHandlers.Duel = function(model: Model, lapse: number)
	if typeof(model) == "Instance" and model:IsA("Model") and typeof(lapse) == "number" then
		marks[model] = math.max(marks[model] or 0, lapse)
		Duel.refresh()
	end
end

----- mispredictions, a minute at a time -----
local total, minuteN, minuteMs, minuteStart, since = 0, 0, 0, os.clock(), os.clock()
-- (game scripts lack the capability to connect Misprediction today: "lacking capability PluginOrOpenCloud", seen
-- 2026-12-06. Then the panel says so, and the tests count it from the plugin side instead; this starts working if
-- Roblox opens it to game scripts)
local canCount = pcall(function()
	RunService.Misprediction:Connect(function(_t, _instances, stats)
		total += 1
		minuteN += 1
		local ok, rt = pcall(function()
			return stats.ResimulationTime
		end)
		if ok and typeof(rt) == "number" then
			minuteMs += rt * 1000
		end
		player:SetAttribute("SaMispredict", total)
	end)
end)
player:SetAttribute("SaMisCounted", canCount)
player:SetAttribute("SaMispredict", 0)
player:SetAttribute("SaMisMin", 0)
player:SetAttribute("SaResimMs", 0)
player:SetAttribute("SaRegion", game.ServerRegion)
player.CharacterAdded:Connect(function()
	since = os.clock() -- (SaMisRate counts from the body, not the title screen)
	total = 0
	player:SetAttribute("SaMispredict", 0)
end)

task.spawn(function()
	while true do
		task.wait(0.25)
		local ok, err = pcall(Duel.refresh)
		if not ok then
			warn("[Duel] " .. tostring(err))
		end
		local now = os.clock()
		player:SetAttribute("SaMisRate", total / math.max(now - since, 1) * 60)
		if now - minuteStart >= 60 then
			player:SetAttribute("SaMisMin", minuteN)
			player:SetAttribute("SaResimMs", math.floor(minuteMs * 10 + 0.5) / 10)
			minuteN, minuteMs, minuteStart = 0, 0, now
		end
	end
end)

return Duel
