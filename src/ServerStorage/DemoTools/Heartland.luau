-- Heartland (edit-time tool, pass 10c)
-- Writes the heartland round Midroa into Terrain from the tiles the PC serves (work/terrain, made by
-- work/world/heartland.py: 4-stud columns, 64 x 64 to a tile, a row of tiles to a file). Plan (0, 0) is
-- Bellsquare = world (3200, *, -3200). Inside the town's slab rect the voxels already there are kept (the canal).
--   require(clone).rows(first, last)   -- a few rows a call: Studio stays responsive

local HttpService = game:GetService("HttpService")
local Terrain = workspace.Terrain

local Heartland = {}
Heartland.URL = "http://127.0.0.1:8801/"
Heartland.ORIGIN = Vector3.new(3200, 0, -3200)
Heartland.ROW = "row_" -- the row files' prefix (a re-made row goes up under a new name: the PC copy can lag)

local ALPH = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VAL = {}
for i = 1, 64 do
	VAL[string.byte(ALPH, i)] = i - 1
end

local index
local function getIndex()
	if not index then
		index = HttpService:JSONDecode(HttpService:GetAsync(Heartland.URL .. "index.json"))
	end
	return index
end

local M = Enum.Material
-- Roblox draws the surface at a voxel's bottom + 2 + 4 x its fill (measured: fill 0.5 -> +4.0, 0.04 -> +2.08,
-- 0.98 -> +5.92), so a height h needs fill (h - bottom - 2) / 4
local function fill(h: number, yb: number): number
	return math.clamp((h - yb - 2) / 4, 0, 1)
end

local function writeTile(text: string, R: number, cell: number, water: number, mats)
	local nl = string.find(text, "\n", 1, true)
	local head = string.split(string.sub(text, 1, nl - 1), ",")
	local nx, nz, x0, z0 = tonumber(head[1]), tonumber(head[2]), tonumber(head[3]), tonumber(head[4])
	local body = string.sub(text, nl + 1)
	-- decode the columns
	local H, C = table.create(nx * nz), table.create(nx * nz)
	local hmin, hmax, town = 1e9, -1e9, false
	for k = 0, nx * nz - 1 do
		local b1, b2, b3 = string.byte(body, k * 3 + 1, k * 3 + 3)
		local h = 260 + (VAL[b1] * 64 + VAL[b2]) / 20
		local c = VAL[b3]
		H[k + 1], C[k + 1] = h, c
		hmin = math.min(hmin, h); hmax = math.max(hmax, h)
		town = town or c >= 32
		if bit32.band(c, 16) ~= 0 then
			hmax = math.max(hmax, water)
		end
	end
	if hmin > hmax then
		return 0
	end
	local floor = math.floor((hmin - 12) / 4) * 4
	local top = math.ceil((hmax + 4) / 4) * 4
	local ny = (top - floor) / 4
	local wx0 = Heartland.ORIGIN.X - R + x0 * cell
	local wz0 = Heartland.ORIGIN.Z - R + z0 * cell
	local region = Region3.new(Vector3.new(wx0, floor, wz0), Vector3.new(wx0 + nx * cell, top, wz0 + nz * cell))
	local oldM, oldO
	if town then
		oldM, oldO = Terrain:ReadVoxels(region, 4)
	end
	local mat, occ = table.create(nx), table.create(nx)
	for x = 1, nx do
		local mx, ox = table.create(ny), table.create(ny)
		for y = 1, ny do
			mx[y] = table.create(nz, M.Air); ox[y] = table.create(nz, 0)
		end
		mat[x], occ[x] = mx, ox
	end
	for z = 1, nz do
		for x = 1, nx do
			local k = (z - 1) * nx + x
			local h, c = H[k], C[k]
			if c >= 32 then
				-- under the town's slabs: ground just beneath them (or the sky shows through the seams at their
				-- edges), the canal's water kept
				for y = 1, ny do
					local yb = floor + (y - 1) * 4
					if oldM[x][y][z] == M.Water then
						mat[x][y][z] = M.Water; occ[x][y][z] = oldO[x][y][z]
					else
						local o = fill(h, yb)
						if o > 0 then
							mat[x][y][z] = M.Ground; occ[x][y][z] = o
						end
					end
				end
			else
				local surface = mats[bit32.band(c, 15) + 1]
				local wet = bit32.band(c, 16) ~= 0
				for y = 1, ny do
					local yb = floor + (y - 1) * 4
					local o = fill(h, yb)
					if o > 0 then
						local depth = h - yb
						mat[x][y][z] = if depth <= 4.5 then surface elseif depth <= 9 then (if surface == M.Grass or surface == M.LeafyGrass then M.Ground else surface) else M.Rock
						occ[x][y][z] = o
					elseif wet and yb < water then
						mat[x][y][z] = M.Water
						occ[x][y][z] = fill(water, yb)
					end
				end
			end
		end
	end
	Terrain:WriteVoxels(region, 4, mat, occ)
	return nx * ny * nz
end

-- writes tile rows first..last (0-based); returns the voxels written
function Heartland.rows(first: number, last: number): number
	local idx = getIndex()
	local mats = {}
	for i, name in idx.mats do
		mats[i] = M[if name == "Pebble" then "Slate" else name] -- (Pebble isn't a terrain material: the banks' stones are slate)
	end
	local total = 0
	for tz = first, last do
		local text = HttpService:GetAsync(string.format("%s%s%02d.txt", Heartland.URL, Heartland.ROW, tz))
		local start = 1
		while true do
			local sep = string.find(text, "\n#\n", start, true)
			local tile = string.sub(text, start, if sep then sep - 1 else #text)
			total += writeTile(tile, idx.R, idx.cell, idx.water, mats)
			if not sep then
				break
			end
			start = sep + 3
		end
		task.wait()
	end
	return total
end

return Heartland
