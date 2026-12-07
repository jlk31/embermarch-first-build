-- HeartlandScatter (edit-time tool, pass 10c)
-- Places the heartland's nature from work/terrain/scatter2.json (made with the terrain by heartland.py): each item
-- [kind, planX, h, planZ, yaw, scale] is a clone of ServerStorage.WorldKit.Nature.<kind>, set on the terrain where
-- a ray finds it, turned and scaled; the bridges where the roads cross the Wend. Into workspace.Heartland.
--   local S = require(clone); S.bridges(); S.place(1, 2000); S.place(2001, 4000) ...

local HttpService = game:GetService("HttpService")

local S = {}
S.URL = "http://127.0.0.1:8801/scatter2.json"
S.ORIGIN = Vector3.new(3200, 0, -3200)

local FOLDER = { OakA = "Trees", OakB = "Trees", Ash = "Trees", Willow = "Trees", DeadTree = "Trees", Hedge = "Hedges",
	Bush = "Undergrowth", Bramble = "Undergrowth", Reeds = "Riverside", BoulderA = "Stones", BoulderB = "Stones",
	BoulderC = "Stones", WaysideCross = "Crosses", Bridge = "Bridges" }
local SINK = { Hedge = 0.6, Reeds = 0.3, BoulderA = 0.2, BoulderB = 0.3, BoulderC = 0.2 }

local data
local function get()
	if not data then
		data = HttpService:JSONDecode(HttpService:GetAsync(S.URL))
	end
	return data
end

local function root(): Folder
	local h = workspace:FindFirstChild("Heartland")
	if not h then
		h = Instance.new("Folder"); h.Name = "Heartland"; h.Parent = workspace
	end
	return h
end

local function folder(name: string): Folder
	local f = root():FindFirstChild(name)
	if not f then
		f = Instance.new("Folder"); f.Name = name; f.Parent = root()
	end
	return f
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
params.IgnoreWater = true

-- the ground under (x, z); reeds may stand in the shallows, nothing else in the river
local function ground(x: number, z: number, hint: number, kind: string): number?
	local hit = workspace:Raycast(Vector3.new(x, hint + 60, z), Vector3.new(0, -140, 0), params)
	local y = hit and hit.Position.Y
	if y and y < (if kind == "Reeds" then 295 else 297.8) then
		return nil
	end
	return y
end

local function clear(at: Vector3): boolean
	for _, b in get().bridges do
		if (Vector2.new(at.X, at.Z) - Vector2.new(S.ORIGIN.X + b[2], S.ORIGIN.Z + b[4])).Magnitude < 42 then
			return false
		end
	end
	return true
end

local kit = game:GetService("ServerStorage").WorldKit.Nature
local rng = Random.new(1066)

-- items first..last; returns how many were placed
function S.place(first: number, last: number, only: string?): number
	local items = get().items
	local n = 0
	for i = first, math.min(last, #items) do
		local it = items[i]
		local kind = it[1]
		if only and kind ~= only then
			continue
		end
		local src = kit:FindFirstChild(kind)
		local x, z = S.ORIGIN.X + it[2], S.ORIGIN.Z + it[4]
		local y = src and ground(x, z, it[3], kind)
		if not y or not clear(Vector3.new(x, y, z)) then
			continue
		end
		local m = src:Clone()
		m:PivotTo(CFrame.new(x, y - (SINK[kind] or 0.35), z) * CFrame.Angles(0, math.rad(it[5]), 0))
		if math.abs(it[6] - 1) > 0.01 then
			m:ScaleTo(it[6])
		end
		-- no two trees quite the same green
		local leaf = m:FindFirstChild("Leaf")
		if leaf then
			local hh, ss, vv = leaf.Color:ToHSV()
			leaf.Color = Color3.fromHSV((hh + rng:NextNumber(-0.025, 0.025)) % 1, math.clamp(ss * rng:NextNumber(0.85, 1.12), 0, 1), math.clamp(vv * rng:NextNumber(0.86, 1.1), 0, 1))
		end
		m.Parent = folder(FOLDER[kind] or "Other")
		n += 1
		if n % 400 == 0 then
			task.wait()
		end
	end
	return n
end

-- the bridges, each on its road's heading, the deck's ends at the road (y 299.4)
function S.bridges(): number
	local f = folder("Bridges")
	f:ClearAllChildren()
	for _, b in get().bridges do
		local m = kit.Bridge:Clone()
		m.Name = "Bridge_" .. b[1]
		m:PivotTo(CFrame.new(S.ORIGIN.X + b[2], 300, S.ORIGIN.Z + b[4]) * CFrame.Angles(0, math.rad(b[5]), 0))
		m.Parent = f
	end
	return #get().bridges
end

return S
