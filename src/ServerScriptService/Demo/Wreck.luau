--!nonstrict
-- Wreck (server)
-- Things that break. Anything tagged Breakable breaks when a heavy blow lands near it: it stops
-- being solid and seen here, and every client throws its pieces (their Debris does the flying).
-- Parts that share a BreakGroup attribute go together (a cart and its wheels, a brazier and the fire
-- in it). What's broken stays broken until Wreck.restore() puts it all back.

local CollectionService = game:GetService("CollectionService")

local Wreck = {}
Wreck.fire = nil :: ((...any) -> ())? -- to every client (set by Enemies)
Wreck.onBreak = nil :: (({ BasePart }, Vector3, Player?) -> ())? -- what broke, where, and whose doing (if a player's)

local broken: { [BasePart]: any } = {}

local function breakOne(part: BasePart, origin: Vector3, power: number)
	if broken[part] then
		return
	end
	local saved = { transparency = part.Transparency, collide = part.CanCollide, query = part.CanQuery, faces = {} }
	broken[part] = saved
	part:SetAttribute("Broken", true)
	if Wreck.fire then
		Wreck.fire("Wreck", part, origin, power)
	end
	part.CanCollide = false
	part.CanQuery = false
	task.delay(0.12, function()
		if broken[part] ~= saved then
			return
		end
		part.Transparency = 1
		for _, d in part:GetChildren() do
			if d:IsA("Decal") or d:IsA("Texture") then
				saved.faces[d] = d.Transparency
				d.Transparency = 1
			end
		end
	end)
end

local function near(part: BasePart, at: Vector3, radius: number): boolean
	local l = part.CFrame:PointToObjectSpace(at)
	local h = part.Size / 2
	local nearest = Vector3.new(math.clamp(l.X, -h.X, h.X), math.clamp(l.Y, -h.Y, h.Y), math.clamp(l.Z, -h.Z, h.Z))
	return (l - nearest).Magnitude <= radius
end

-- everything breakable within `radius` of `at` (and whatever's grouped with it). Returns how many
-- broke. `by`: the player whose blow it was. `fragileOnly`: only what any blow breaks (pots, crates)
function Wreck.smash(at: Vector3, radius: number, power: number?, by: Player?, fragileOnly: boolean?): number
	local hit = {}
	local groups = {}
	local all = CollectionService:GetTagged("Breakable")
	for _, part in all do
		if part:IsA("BasePart") and not broken[part] and part:IsDescendantOf(workspace) and near(part, at, radius) and (not fragileOnly or part:GetAttribute("Fragile")) then
			table.insert(hit, part)
			local g = part:GetAttribute("BreakGroup")
			if g and not fragileOnly then
				groups[g] = true -- (a light blow takes the pot off the counter, not the whole stall)
			end
		end
	end
	if next(groups) then
		for _, part in all do
			if part:IsA("BasePart") and not broken[part] and groups[part:GetAttribute("BreakGroup")] and not table.find(hit, part) then
				table.insert(hit, part)
			end
		end
	end
	for _, part in hit do
		breakOne(part, at, power or 40)
	end
	if #hit > 0 and Wreck.onBreak then
		task.spawn(Wreck.onBreak, hit, at, by)
	end
	return #hit
end

function Wreck.restore()
	for part, saved in broken do
		if part.Parent then
			part.Transparency = saved.transparency
			part.CanCollide = saved.collide
			part.CanQuery = saved.query
			for d, t in saved.faces do
				if d.Parent then
					d.Transparency = t
				end
			end
			part:SetAttribute("Broken", nil)
		end
	end
	local any = next(broken) ~= nil
	table.clear(broken)
	if any and Wreck.fire then
		Wreck.fire("WreckRestore")
	end
end

return Wreck
