-- pass 9g-8: Reeve Odo Pell's house on the east road (workspace.PellHouse: the Wealden hall house, its yard of wattle
-- hurdles, the Salt & Sail cage-wagon, his table, and the watch's markers for Folk). Run in emb and again in
-- Embermarch-Main (same terrain, same Heartland): require(clone)(). Source: work/edits/build_pell_a.lua
return function()
	local IS = game:GetService("InsertService")
	local CS = game:GetService("CollectionService")
	local YAW = CFrame.Angles(0, math.pi, 0)
	local kit = game.ReplicatedStorage.Demo.Assets.Mercy
	-- id, Offset (mercy/pell/meta.json centre), material, colour, collides
	local KIT = {
		PellHouse = { 114081915149040, Vector3.new(0.0, 8.3, 0.8), Enum.Material.Plaster, Color3.fromRGB(214, 204, 182), false },
		PellFrame = { 73264068561328, Vector3.new(0.009, 8.2481, 0.8002), Enum.Material.Wood, Color3.fromRGB(70, 52, 38), false },
		PellPlinth = { 86210331284318, Vector3.new(-0.0026, -0.2042, 0.745), Enum.Material.Cobblestone, Color3.fromRGB(112, 106, 96), false },
		PellRoof = { 108307378993806, Vector3.new(0.0, 24.2, 0.875), Enum.Material.ClayRoofTiles, Color3.fromRGB(146, 82, 60), false },
		Hurdle = { 99329236906342, Vector3.new(0, 1.9, 0), Enum.Material.Wood, Color3.fromRGB(118, 94, 64), true },
		BondWagon = { 99597835127537, Vector3.new(3.058, 4.0888, 0), Enum.Material.Wood, Color3.fromRGB(84, 62, 44), false },
		WagonIron = { 137587481127369, Vector3.new(0.0, 3.4834, 0), Enum.Material.Metal, Color3.fromRGB(48, 46, 44), false },
	}
	for name, d in KIT do
		local have = kit:FindFirstChild(name)
		if have and have:GetAttribute("AssetId") == d[1] then
			have.Material, have.Color = d[3], d[4]
			continue
		end
		if have then have:Destroy() end
		local m = IS:LoadAsset(d[1])
		local mp = m:FindFirstChildWhichIsA("MeshPart", true)
		mp.Name = name
		mp:SetAttribute("Offset", d[2])
		mp:SetAttribute("AssetId", d[1])
		mp.Material, mp.Color = d[3], d[4]
		mp.Anchored, mp.CanCollide, mp.CanQuery, mp.CanTouch = true, d[5], d[5], false
		mp.Parent = kit
		m:Destroy()
	end
	local function put(name: string, at: CFrame, parent: Instance): MeshPart
		local p = kit[name]:Clone()
		p.CFrame = at * CFrame.new(p:GetAttribute("Offset")) * YAW
		p.Parent = parent
		return p
	end
	local function block(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size, p.CFrame = size, cf
		p.Anchored, p.Transparency, p.CanTouch, p.CastShadow = true, 1, false, false
		p.Parent = parent
		return p
	end

	----- the frame: the east road at its 520th stud (heartland.py's "TheCross", chaikin'd), E along it, S away (south)
	local R = Vector3.new(3720, 0, -3100.8)
	local E = Vector3.new(0.962, 0, 0.274).Unit
	local S = Vector3.new(-0.274, 0, 0.962).Unit
	local was = workspace:FindFirstChild("PellHouse")
	if was then was:Destroy() end
	local site = Instance.new("Model")
	site.Name = "PellHouse"
	local H = workspace.Heartland
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { site, H.Trees, H.Undergrowth, H.Hedges, H.Stones, H.Riverside }
	local function P(along: number, across: number): Vector3
		local x = R + E * along + S * across
		local hit = workspace:Raycast(Vector3.new(x.X, 400, x.Z), Vector3.new(0, -200, 0), rp)
		return Vector3.new(x.X, if hit then hit.Position.Y else 296, x.Z)
	end
	-- (a mesh's Blender front faces away from the CFrame's look: so `F(..., d)` turns the front to face -d)
	local function F(along: number, across: number, look: Vector3): CFrame
		local p = P(along, across)
		return CFrame.lookAt(p, p + look)
	end
	-- the yard and the house's ground cleared of the trees, hedges and stones that stood there
	local cleared = 0
	for _, f in { H.Trees, H.Undergrowth, H.Hedges, H.Stones } do
		for _, d in f:GetChildren() do
			local pos = if d:IsA("Model") then d:GetPivot().Position elseif d:IsA("BasePart") then d.Position else nil
			if pos then
				local l = pos - R
				local along, across = l:Dot(E), l:Dot(S)
				if along > -42 and along < 42 and across > 8 and across < 64 then
					d:Destroy()
					cleared += 1
				end
			end
		end
	end
	-- the house: its front (the jetties, the hall's door) to the road; set on the highest ground under it
	local hc = P(0, 40)
	local top = hc.Y
	for _, c in { { -22, 30 }, { 22, 30 }, { -22, 50 }, { 22, 50 } } do
		top = math.max(top, P(c[1], c[2]).Y)
	end
	local houseAt = CFrame.lookAt(Vector3.new(hc.X, top - 0.3, hc.Z), Vector3.new(hc.X, top - 0.3, hc.Z) + S)
	for _, n in { "PellPlinth", "PellHouse", "PellFrame", "PellRoof" } do
		put(n, houseAt, site)
	end
	local hb = block("HouseCollide", Vector3.new(44, 16, 20), houseAt * CFrame.new(0, 7, 0), site)
	hb.CanCollide, hb.CanQuery = true, true
	-- the yard's wattle hurdles: along the road with a gateway in the middle, and down both sides with a gap or two
	for _, al in { -24, -16, -8, 8, 16, 24 } do
		put("Hurdle", F(al, 11, -S), site)
	end
	for _, ac in { 15, 23 } do
		put("Hurdle", F(-28, ac, E), site)
	end
	put("Hurdle", F(28, 15, E), site)
	-- the Salt & Sail wagon, its pole to the gateway, its barred back to the west; his table and strongbox by the door
	local wagonAt = F(-14, 19, -S)
	put("BondWagon", wagonAt, site)
	put("WagonIron", wagonAt, site)
	local wb = block("WagonCollide", Vector3.new(10.6, 6, 5.4), wagonAt * CFrame.new(0, 4.6, 0), site)
	wb.CanCollide, wb.CanQuery = true, true
	local tableAt = F(15, 22, S)
	put("TollTable", tableAt, site)
	put("TollCoins", tableAt, site)
	put("Strongbox", F(19, 25.5, -E), site)
	-- the watch (Folk: markers tagged Marker with a Kind, owned by this model)
	local function mark(name: string, kind: string, cf: CFrame, size: Vector3?, attrs: { [string]: any }?): Part
		local p = block(name, size or Vector3.new(2, 1, 2), cf, site)
		p.CanCollide, p.CanQuery = false, false
		p:SetAttribute("Kind", kind)
		for k, v in attrs or {} do
			p:SetAttribute(k, v)
		end
		CS:AddTag(p, "Marker")
		return p
	end
	mark("Zone", "RestrictedZone", F(0, 33, S) * CFrame.new(0, 10, 0), Vector3.new(64, 24, 48), { Title = "Pell's House" })
	mark("Core", "ZoneCore", F(12, 25, S) * CFrame.new(0, 6, 0), Vector3.new(16, 14, 12))
	mark("Guard1", "Bailiff", F(0, 13, -S) * CFrame.new(0, 3, 0), nil, { Idle = "post" })
	mark("Guard2", "Bailiff", F(-11, 14.5, -S) * CFrame.new(0, 3, 0), nil, { Idle = "post" })
	mark("Guard3", "Bailiff", F(-32, 12, S) * CFrame.new(0, 3, 0), nil, { Idle = "patrol", Route = 1 })
	mark("Pell", "Pell", F(15, 24.5, -S) * CFrame.new(0, 3, 0), nil, { Idle = "patrol", Route = 2 })
	mark("Foundling1", "Foundling", F(-22.5, 18, E) * CFrame.new(0, 3, 0), nil, { Idle = "post" })
	mark("Foundling2", "Foundling", F(-22.5, 21.5, E) * CFrame.new(0, 3, 0), nil, { Idle = "post" })
	for i, at in { { -32, 12 }, { -32, 56 }, { 32, 56 }, { 32, 12 } } do
		mark("Patrol1_" .. i, "Patrol", F(at[1], at[2], S) * CFrame.new(0, 1, 0), nil, { Route = 1, Order = i })
	end
	for i, at in { { 15, 24.5 }, { 8.7, 27.5 }, { -6, 23 }, { 1, 15 } } do
		mark("Patrol2_" .. i, "Patrol", F(at[1], at[2], S) * CFrame.new(0, 1, 0), nil, { Route = 2, Order = i })
	end
	-- where the dev panel sets you down: on the road west of the house, the yard in view
	local ap = P(-64, -1)
	block("PellApproach", Vector3.new(2, 1, 2), CFrame.lookAt(ap, ap + E + S * 0.4), site).CanCollide = false
	site.Parent = workspace
	return "PellHouse " .. #site:GetDescendants() .. " · cleared " .. cleared .. " · base y " .. string.format("%.1f", top - 0.3)
end
