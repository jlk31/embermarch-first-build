--!nonstrict
-- Perf
-- The client's frame budget: the optimization system (README "Performance"). It times every frame, keeps a tier from
-- the last seconds (3 at 55 fps and over, 1 under 32: down after 4 slow seconds, up after 6 quick ones) and spends the
-- heavy work by it:
--   cloth that swings (SmartBone, the costliest thing the client ran: over a core of parallel Luau for 76 skirts and
--   capes at Bellsquare): only the nearest bodies' pieces are tagged "SmartBone", within the tier's reach; the rest
--   hang still. Garment and Cloak hand theirs over: Perf.sway(owner, model, pieces) / Perf.unsway(owner).
--   per-frame work: Perf.hook(name, signal, fn) connects it and keeps its cost (Perf.cost[name], ms a frame, smoothed).
--   shadows: at tier 1 this client draws no sun shadows (Lighting.GlobalShadows, its own copy; once a session, never in Studio); the
--   shadow pass was over half of every scene's triangles (work/perf/shadows.lua keeps what casts lean in Edit).
-- Perf.report() is the line the dev panel shows (PERF). The standing rule: a pass that adds per-frame work or anything
-- heavy wires it through here, gives it a budget by tier, and runs the FPS test again (work/perf).
-- Container: StarterPlayerScripts.DemoClient

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Perf = {}
Perf.cost = {} :: { [string]: number }
Perf.tier = 3

-- per tier: how many bodies' cloth may swing, how near (studs from the camera), and at what rate (Hz); in a crowd only
-- the nearest `full` swing at that rate, the rest at half (pass 29: the Lanternfall gathers a town in one square)
local SWAY = {
	{ n = 3, reach = 24, rate = 30, full = 3 },
	{ n = 6, reach = 34, rate = 40, full = 3 },
	{ n = 10, reach = 45, rate = 60, full = 4 },
}
local player = Players.LocalPlayer
local forced: number? = nil
local Lighting = game:GetService("Lighting")
local placeShadows = Lighting.GlobalShadows -- (as the place was lit: Perf only ever takes them away)

-- sun shadows as the tier allows. Each flip is a visible pop and a frame's cost, and a Studio playtest
-- sits near the line: never in Studio, and at most once a session anywhere else.
local shadowsChanged = false
function Perf.shade()
	local want = placeShadows and Perf.tier > 1
	if Lighting.GlobalShadows ~= want and not shadowsChanged and not RunService:IsStudio() then
		shadowsChanged = true
		Lighting.GlobalShadows = want
	end
end

----- the frame -----
local avg, worst, frames, slow, quick = 16.7, 0, 0, 0, 0
local windowStart = os.clock()
RunService.RenderStepped:Connect(function(dt)
	local ms = dt * 1000
	avg += (ms - avg) * 0.05
	worst = math.max(worst, ms)
	frames += 1
	local now = os.clock()
	if now - windowStart < 1 then
		return
	end
	local fps = frames / (now - windowStart)
	windowStart, frames = now, 0
	slow = if fps < 32 then slow + 1 else 0
	quick = if fps >= 55 then quick + 1 else 0
	local tier = Perf.tier
	if forced then
		tier = forced
	elseif slow >= 4 and tier > 1 then -- (a teleport's or a load's few slow seconds aren't the machine)
		tier, slow = tier - 1, 0
	elseif quick >= 6 and tier < 3 then
		tier, quick = tier + 1, 0
	end
	if tier ~= Perf.tier then
		Perf.tier = tier
		player:SetAttribute("PerfTier", tier)
	end
	Perf.shade()
	player:SetAttribute("PerfFps", math.floor(fps + 0.5))
	worst = 0
end)

-- the dev panel's hand: a tier held (1-3), or nil to let the frame decide
function Perf.force(tier: number?)
	forced = tier
	if tier then
		Perf.tier = tier
		player:SetAttribute("PerfTier", tier)
		Perf.shade()
	end
end

----- per-frame work, timed -----
function Perf.hook(name: string, signal: RBXScriptSignal, fn: (...any) -> ()): RBXScriptConnection
	local cost = Perf.cost
	cost[name] = 0
	return signal:Connect(function(...)
		local t = os.clock()
		fn(...)
		cost[name] += ((os.clock() - t) * 1000 - cost[name]) * 0.05
	end)
end

----- cloth that swings -----
type Sway = { model: Model, pieces: { BasePart }, live: boolean }
local swayers: { [any]: Sway } = {}

function Perf.sway(owner: any, model: Model, pieces: { BasePart })
	swayers[owner] = { model = model, pieces = pieces, live = false }
end
function Perf.unsway(owner: any)
	swayers[owner] = nil -- (its pieces go with their owner; a destroyed part leaves the tag behind with it)
end
function Perf.swaying(owner: any): boolean
	local s = swayers[owner]
	return s ~= nil and s.live
end

local function setLive(s: Sway, live: boolean, rate: number)
	s.live = live
	for _, p in s.pieces do
		if p.Parent then
			if live then
				p:SetAttribute("UpdateRate", rate)
				p:SetAttribute("ActivationDistance", SWAY[3].reach + 10)
				CollectionService:AddTag(p, "SmartBone")
			else
				CollectionService:RemoveTag(p, "SmartBone")
			end
		end
	end
end

local function spend()
	local budget = SWAY[Perf.tier]
	local camPos = workspace.CurrentCamera.CFrame.Position
	local mine = player.Character
	local ranked = {}
	for owner, s in swayers do
		local torso = s.model.Parent and (s.model:FindFirstChild("Torso") or s.model.PrimaryPart) :: BasePart?
		if torso then
			local d = if s.model == mine then 0 else (torso.Position - camPos).Magnitude
			table.insert(ranked, { s = s, d = d })
		elseif s.live then
			setLive(s, false, budget.rate)
		end
	end
	table.sort(ranked, function(a, b)
		return a.d < b.d
	end)
	-- (the nearest n within reach swing; one already swinging keeps on a little past either edge, so the line
	-- between them doesn't flicker as people walk about)
	local bodies = 0
	local seen: { [Model]: number } = {}
	for _, r in ranked do
		local s = r.s
		local rank = seen[s.model]
		if not rank then
			bodies += 1
			rank = bodies
			seen[s.model] = rank
		end
		local want = if s.live then rank <= budget.n + 1 and r.d <= budget.reach + 8 else rank <= budget.n and r.d <= budget.reach
		local rate = if rank <= budget.full then budget.rate else budget.rate // 2
		if want ~= s.live then
			setLive(s, want, rate)
		elseif want and s.pieces[1] and s.pieces[1]:GetAttribute("UpdateRate") ~= rate then
			for _, p in s.pieces do
				p:SetAttribute("UpdateRate", rate)
			end
		end
	end
end
task.spawn(function()
	while true do
		task.wait(0.25)
		local ok, err = pcall(spend)
		if not ok then
			warn("[Perf] " .. tostring(err))
		end
	end
end)

----- the line the dev panel shows -----
function Perf.report(): string
	local live, total = 0, 0
	for _, s in swayers do
		total += 1
		if s.live then
			live += 1
		end
	end
	local costs = {}
	for name, ms in Perf.cost do
		table.insert(costs, { name = name, ms = ms })
	end
	table.sort(costs, function(a, b)
		return a.ms > b.ms
	end)
	local top = {}
	for i = 1, math.min(6, #costs) do
		table.insert(top, string.format("%s %.2f", costs[i].name, costs[i].ms))
	end
	local line = string.format("%d fps (%.1f ms) · tier %d%s · cloth swinging %d of %d · ms a frame: %s", player:GetAttribute("PerfFps") or 0, avg, Perf.tier, if forced then " (held)" else "", live, total, table.concat(top, ", "))
	if player:GetAttribute("SaMispredict") ~= nil then
		-- (SA7, DemoClient.Duel) Server Authority: mispredictions and resimulation, the foes predicted, the server's region
		line ..= if player:GetAttribute("SaMisCounted") == false then string.format(" · SA mispredict n/a (no access) · predicting %d · region %s", player:GetAttribute("SaPredicted") or 0, tostring(player:GetAttribute("SaRegion") or "?")) else string.format(" · SA mispredict %.1f/min (last min %d, %.1f ms resim) · predicting %d · region %s", player:GetAttribute("SaMisRate") or 0, player:GetAttribute("SaMisMin") or 0, player:GetAttribute("SaResimMs") or 0, player:GetAttribute("SaPredicted") or 0, tostring(player:GetAttribute("SaRegion") or "?"))
	end
	return line
end

return Perf
