--!strict
-- HitHistory (SA 5): where each body's targetable root was, for the server's own hit test on Server Authority.
-- Roots only (the hit test is reach and arc on roots; no blade or limb pose). One second kept per body.
-- One interface, so a native Roblox rewind can replace it later. Used only when DemoConfig.SA (Combat.post).
local HitHistory = {}

HitHistory.SPAN = 1
local frames: { [Model]: { { t: number, cf: CFrame } } } = setmetatable({} :: any, { __mode = "k" })

-- one frame for one body at time t (time(), the step's clock)
function HitHistory.record(model: Model, t: number, cf: CFrame)
	local b = frames[model]
	if not b then
		b = {}
		frames[model] = b
	end
	table.insert(b, { t = t, cf = cf })
	while #b > 1 and t - b[1].t > HitHistory.SPAN do
		table.remove(b, 1)
	end
end

-- the root's CFrame at time t, between the two frames around it (nil: nothing kept for the body)
function HitHistory.at(model: Model, t: number): CFrame?
	local b = frames[model]
	if not b or #b == 0 then
		return nil
	end
	if t >= b[#b].t then
		return b[#b].cf
	end
	if t <= b[1].t then
		return b[1].cf
	end
	for i = #b - 1, 1, -1 do
		local a = b[i]
		if a.t <= t then
			local c = b[i + 1]
			return a.cf:Lerp(c.cf, (t - a.t) / math.max(1e-6, c.t - a.t))
		end
	end
	return b[1].cf
end

-- drop what is kept for bodies no longer in the world
function HitHistory.prune()
	for model in frames do
		if not model.Parent then
			frames[model] = nil
		end
	end
end

return HitHistory
