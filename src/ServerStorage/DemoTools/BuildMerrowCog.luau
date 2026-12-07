-- pass 9g-8: Captain Gaunt Merrow's cog, tied up at a jetty on the Wend below the Saltgrave bridge (workspace.MerrowCog:
-- the ship, its jetty and gangplank, the cargo on the stage, invisible collision for the deck and the walk, the watch's
-- markers for Folk). Run in emb and again in Embermarch-Main (same terrain): require(clone)(). Source: work/edits/build_merrow_a.lua
return function()
	local IS = game:GetService("InsertService")
	local CS = game:GetService("CollectionService")
	local YAW = CFrame.Angles(0, math.pi, 0)
	local kit = game.ReplicatedStorage.Demo.Assets.Mercy
	-- id, Offset (mercy/merrow/meta.json centre), material, colour
	local KIT = {
		CogHull = { 117747349789545, Vector3.new(0.0, 4.249, -1.3121), Enum.Material.Wood, Color3.fromRGB(66, 50, 38) },
		CogDeck = { 78760923897634, Vector3.new(0.0, 3.6, -0.5809), Enum.Material.WoodPlanks, Color3.fromRGB(128, 100, 72) },
		CogCastle = { 115649169616349, Vector3.new(0.0, 9.3885, -16.348), Enum.Material.Wood, Color3.fromRGB(84, 62, 44) },
		CogMast = { 86506199525580, Vector3.new(0.0, 20.15, 15.7348), Enum.Material.Wood, Color3.fromRGB(96, 72, 50) },
		CogSail = { 133438922160302, Vector3.new(0, 32.3, 2.0), Enum.Material.Fabric, Color3.fromRGB(196, 184, 156) },
		CogRigging = { 114787999676689, Vector3.new(0.0, 21.973, 2.9013), Enum.Material.Fabric, Color3.fromRGB(112, 96, 70) },
		CogJetty = { 78418418605123, Vector3.new(0.0005, -4.2012, -10.3769), Enum.Material.Wood, Color3.fromRGB(104, 84, 62) },
		Gangplank = { 124259073360215, Vector3.new(0.0, 0.095, -6.0), Enum.Material.Wood, Color3.fromRGB(112, 90, 64) },
		ParrotBody = { 76312380971399, Vector3.new(0.0, 0.1497, -0.0993), Enum.Material.SmoothPlastic, Color3.fromRGB(196, 36, 32) },
		ParrotWing = { 127752703473740, Vector3.new(0.0, -0.0435, -0.2096), Enum.Material.SmoothPlastic, Color3.fromRGB(34, 86, 168) },
		ParrotBeak = { 134510687813193, Vector3.new(0.0, 0.9653, 0.416), Enum.Material.SmoothPlastic, Color3.fromRGB(226, 220, 204) },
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
		mp.Anchored, mp.CanCollide, mp.CanQuery, mp.CanTouch = true, false, false, false -- (the walking is on blocks)
		mp.Parent = kit
		m:Destroy()
	end
	local function put(name: string, at: CFrame, parent: Instance): MeshPart
		local p = kit[name]:Clone()
		p.CFrame = at * CFrame.new(p:GetAttribute("Offset")) * YAW
		p.Parent = parent
		return p
	end
	local function block(name: string, size: Vector3, cf: CFrame, parent: Instance, solid: boolean?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size, p.CFrame = size, cf
		p.Anchored, p.Transparency, p.CanTouch, p.CastShadow = true, 1, false, false
		p.CanCollide, p.CanQuery = solid == true, solid == true
		p.Parent = parent
		return p
	end

	----- the frame: the Wend's centre line at z -2340 (heartland.py's WEND, chaikin'd), D downstream, W to the west bank
	local WATER = 297.6
	local C = Vector3.new(3742.2, WATER, -2340)
	local D = Vector3.new(0.305, 0, 0.952).Unit
	local W = Vector3.new(-0.952, 0, 0.305).Unit
	local was = workspace:FindFirstChild("MerrowCog")
	if was then was:Destroy() end
	local site = Instance.new("Model")
	site.Name = "MerrowCog"
	local H = workspace.Heartland
	-- (meshes' Blender front faces away from the CFrame's look: the bow upstream, so the look is downstream)
	local O = C + W * 3
	local shipAt = CFrame.lookAt(O, O + D)
	local function ship(x: number, y: number, z: number): CFrame -- (a point in the kit's Blender frame: y aft, z up)
		return shipAt * CFrame.new(x, z, -y)
	end
	-- (the stage lies against the hull: a gap of water there is where the crew went overboard, vaulting the bulwark
	-- after you, and nobody climbs out of the Wend)
	local JO = C + W * 10.3 + D * 4
	local jettyAt = CFrame.lookAt(JO, JO + W) -- (the walk runs west to the bank; the stage's +x upstream)
	local function jetty(x: number, y: number, z: number): CFrame
		return jettyAt * CFrame.new(x, z, -y)
	end
	-- the reeds and bushes where the walk comes ashore
	local cleared = 0
	for _, f in { H.Riverside, H.Undergrowth, H.Trees, H.Stones } do
		for _, d in f:GetChildren() do
			local pos = if d:IsA("Model") then d:GetPivot().Position elseif d:IsA("BasePart") then d.Position else nil
			if pos then
				local l = pos - C
				local along, across = l:Dot(D), l:Dot(W)
				if along > -30 and along < 34 and across > -10 and across < 42 then
					d:Destroy()
					cleared += 1
				end
			end
		end
	end
	for _, n in { "CogHull", "CogDeck", "CogCastle", "CogMast", "CogSail", "CogRigging" } do
		put(n, shipAt, site)
	end
	put("CogJetty", jettyAt, site)
	-- the deck you walk on and the bulwarks round it: blocks fitted to the hull (merrow_kit's sections at ZD = 3.8)
	local ZD = 3.8
	-- { y0, y1, deck half-width, bottom z, gunwale z }
	local DECK = {
		{ -16.6, -13.2, 4.03, -0.65, 7.99 },
		{ -13.2, -9.8, 5.03, -3.20, 7.64 },
		{ -9.8, -6.4, 5.55, -3.20, 7.39 },
		{ -6.4, -3.0, 5.86, -3.20, 7.24 },
		{ -3.0, 0.4, 6.01, -3.20, 7.22 },
		{ 0.4, 3.8, 5.98, -3.20, 7.22 },
		{ 3.8, 7.2, 5.80, -3.20, 7.41 },
		{ 7.2, 10.6, 5.44, -3.20, 7.72 },
		{ 10.6, 14.0, 4.73, -3.20, 8.12 },
		{ 14.0, 17.4, 3.82, -3.20, 8.64 },
		{ 17.4, 20.8, 1.97, 2.86, 9.25 },
	}
	for i, r in DECK do
		local y0, y1, hw, zb, zg = r[1], r[2], r[3], r[4], r[5]
		local my = (y0 + y1) / 2
		block("Deck" .. i, Vector3.new(2 * hw + 0.6, ZD - zb, y1 - y0 + 0.05), ship(0, my, (ZD + zb) / 2), site, true)
		-- (the bulwarks at the gunwale: over the jetty side and down onto the stage is fair; AI never vaults into water,
		-- and a watchman who ends up in it climbs out at his post - Folk)
		for _, sx in { -1, 1 } do
			block("Bulwark" .. i, Vector3.new(0.6, zg - ZD, y1 - y0 + 0.05), ship(sx * (hw + 0.6), my, (ZD + zg) / 2), site, true)
		end
		if i == 1 then
			block("BowWall", Vector3.new(2 * hw + 1.8, zg - ZD, 0.6), ship(0, y0, (ZD + zg) / 2), site, true)
		elseif i == #DECK then
			block("SternWall", Vector3.new(2 * hw + 1.8, zg - ZD, 0.6), ship(0, y1, (ZD + zg) / 2), site, true)
		end
	end
	-- the cabin's front under the aftercastle, its doorway; the castle's floor over it; the mast; the windlass
	local CZ = ZD + 7.2
	for _, sx in { -1, 1 } do
		block("CabinFront", Vector3.new(4.8, CZ - ZD, 0.5), ship(sx * 3.7, 11.2, (ZD + CZ) / 2), site, true)
	end
	block("CabinLintel", Vector3.new(2.6, CZ - ZD - 5.6, 0.5), ship(0, 11.2, (ZD + 5.6 + CZ) / 2), site, true)
	block("CastleFloor", Vector3.new(13.4, 0.6, 12.6), ship(0, 17.3, CZ), site, true)
	-- (and its panelled rail, as the mesh has it: a body that climbs up there doesn't walk off into the Wend)
	for _, r in { { 6.5, 17.3, 0.4, 12.6 }, { -6.5, 17.3, 0.4, 12.6 }, { 0, 11.0, 13.4, 0.4 }, { 0, 23.6, 13.4, 0.4 } } do
		block("CastleRail", Vector3.new(r[3], 3, r[4]), ship(r[1], r[2], CZ + 1.8), site, true)
	end
	block("Mast", Vector3.new(1.3, 36, 1.3), ship(0, -3, ZD + 18), site, true)
	block("Windlass", Vector3.new(6.6, 1.6, 1.2), ship(0, -14, ZD + 1.1), site, true)
	-- the jetty: the stage and the walk ashore
	block("Stage", Vector3.new(34, 1, 7), jetty(0, 3.5, 1.7), site, true)
	block("Walk", Vector3.new(4.8, 1, 14.4), jetty(6, 14, 1.7), site, true)
	-- (the walk ends over the dip at the bank's foot: a second plank from its end up onto the grass)
	local tp = RaycastParams.new()
	tp.FilterType = Enum.RaycastFilterType.Include
	tp.FilterDescendantsInstances = { workspace.Terrain }
	local landX = jetty(6, 32.4, 0).Position
	local land = workspace:Raycast(Vector3.new(landX.X, 400, landX.Z), Vector3.new(0, -200, 0), tp)
	local shoreFoot = jetty(6, 20.6, 2.35).Position
	local shoreTop = Vector3.new(landX.X, (if land then land.Position.Y else WATER + 2.4) + 0.15, landX.Z)
	local shoreAt = CFrame.lookAt(shoreFoot, shoreTop)
	put("Gangplank", shoreAt, site).Name = "ShorePlank"
	block("ShoreCollide", Vector3.new(3, 0.4, (shoreTop - shoreFoot).Magnitude), shoreAt * CFrame.new(0, -0.05, -(shoreTop - shoreFoot).Magnitude / 2), site, true)
	-- the gangplank from the stage up onto the gunwale, laid along the hull, and a step down inside it to the deck
	local top = ship(6.6, 5.5, 7.75).Position
	local foot = ship(8.8, -4.5, 2.35).Position
	local plankAt = CFrame.lookAt(foot, top)
	put("Gangplank", plankAt, site)
	block("PlankCollide", Vector3.new(3, 0.4, (top - foot).Magnitude), plankAt * CFrame.new(0, -0.05, -(top - foot).Magnitude / 2), site, true)
	local inner = ship(1.2, 5.5, ZD).Position
	local over = ship(6.4, 5.5, 7.75).Position
	local stepAt = CFrame.lookAt(over, inner)
	block("StepDown", Vector3.new(3, 0.4, (inner - over).Magnitude), stepAt * CFrame.new(0, -0.2, -(inner - over).Magnitude / 2), site, true)
	-- the cargo waiting on the stage (Masquerade can become any of it)
	for _, c in { { "CoinBarrel", -9, 1.6 }, { "CoinBarrel", -10.8, 2.9 }, { "LedgerCrate", -13, 1.8 }, { "LedgerCrate", 12, 1.8 }, { "CoinBarrel", 14, 1.6 } } do
		local p = put(c[1], jetty(c[2], c[3], 2.2) * CFrame.Angles(0, math.rad((c[2] * 37) % 360), 0), site)
		CS:AddTag(p, "MaskProp")
	end
	-- the watch (Folk: markers tagged Marker with a Kind, owned by this model)
	local function mark(name: string, kind: string, cf: CFrame, size: Vector3?, attrs: { [string]: any }?): Part
		local p = block(name, size or Vector3.new(2, 1, 2), cf, site)
		p:SetAttribute("Kind", kind)
		for k, v in attrs or {} do
			p:SetAttribute(k, v)
		end
		CS:AddTag(p, "Marker")
		return p
	end
	local zc = C + W * 14 + D * 2 + Vector3.new(0, 8, 0)
	mark("Zone", "RestrictedZone", CFrame.lookAt(zc, zc + D), Vector3.new(40, 30, 58), { Title = "Merrow's Cog" })
	mark("Core", "ZoneCore", ship(0, 17, 7.4), Vector3.new(13, 8, 12))
	local function onDeck(x: number, y: number, look: Vector3): CFrame
		local p = ship(x, y, ZD + 3).Position
		return CFrame.lookAt(p, p + look)
	end
	local function onJetty(x: number, y: number, look: Vector3): CFrame
		local p = jetty(x, y, 2.2 + 3).Position
		return CFrame.lookAt(p, p + look)
	end
	mark("Guard1", "SaltHand", onJetty(6, 19.5, W), nil, { Idle = "post" })
	mark("Guard2", "SaltHand", onDeck(3.2, 2.5, W), nil, { Idle = "post" })
	mark("Guard3", "SaltHand", onJetty(-15, 5, -D), nil, { Idle = "patrol", Route = 1 })
	mark("Merrow", "Merrow", onDeck(0, 15, -D), nil, { Idle = "patrol", Route = 2 })
	mark("ShipBoy", "ShipBoy", onDeck(0, -11.5, D), nil, { Idle = "post" })
	for i, at in { { -15, 5 }, { 0, 5 }, { 15, 5 }, { 0, 5 } } do
		mark("Patrol1_" .. i, "Patrol", onJetty(at[1], at[2], W) * CFrame.new(0, -2, 0), nil, { Route = 1, Order = i })
	end
	for i, at in { { 0, 15 }, { 0, 1 }, { 0, -9 }, { 2.4, 4 } } do
		mark("Patrol2_" .. i, "Patrol", onDeck(at[1], at[2], W) * CFrame.new(0, -2, 0), nil, { Route = 2, Order = i })
	end
	-- where the dev panel sets you down: on the west bank, the jetty and the ship before you
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { workspace.Terrain }
	local ax = C + W * 52 - D * 6
	local hit = workspace:Raycast(Vector3.new(ax.X, 400, ax.Z), Vector3.new(0, -200, 0), rp)
	local ap = Vector3.new(ax.X, if hit then hit.Position.Y else 300, ax.Z)
	block("MerrowApproach", Vector3.new(2, 1, 2), CFrame.lookAt(ap, ap - W), site)
	site.Parent = workspace
	return "MerrowCog " .. #site:GetDescendants() .. " · cleared " .. cleared .. " · approach y " .. string.format("%.1f", ap.Y)
end
