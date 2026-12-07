--!nonstrict
-- CapeKit
-- The ten dynamic capes (ReplicatedStorage.Demo.Assets.Capes: rigged MeshParts simulated by SmartBone),
-- registered into DemoConfig. A character wears one through the same attributes as before:
--   Cloak       = a key of DemoConfig.CAPES (old names - Long, Short, Tattered, Hooded, Half-cape,
--                 Champion - map onto the new capes, so nothing that already sets them breaks)
--   CloakColor  = tint for the plain capes (the three named capes keep their own colours)
-- DemoConfig requires this at its end:  require(script.Parent:WaitForChild("CapeKit"))(DemoConfig)
-- The client side lives in StarterPlayerScripts.DemoClient.Cloak (the SmartBone runtime).
-- Container: ReplicatedStorage.Demo

return function(DemoConfig)
	-- asset: the MeshPart in Assets.Capes; fixed: keeps its own texture colours (ignores CloakColor).
	-- The Caldrell standard (thorn wreath round the lantern flame) is painted into the royal texture and
	-- Varek's (the same roundel: he wears the house's colours until the night he throws them down), so it
	-- bends with the cloth. Each player cape keeps a worn look (Worn.WornLook) for every life after the first.
	local royal = { asset = "CaldrellRoyal", fixed = true }
	local varek = { asset = "Varek", fixed = true }
	local wayfarer = { asset = "Wayfarer" }
	local marcher = { asset = "Marcher" }
	local roadcloak = { asset = "Roadcloak" }
	local pilgrim = { asset = "Pilgrim" }
	local courtier = { asset = "Courtier" }
	DemoConfig.CAPES = {
		-- the named capes
		Royal = royal, -- House Caldrell: floor-length blue velvet lined crimson, ermine capelet, gold chain clasp, embroidered gold border, scalloped hem, the standard in a gold roundel
		Varek = varek, -- Captain Varek: grey wool lined rust, stiff collar, leather strap, a stitched-up slash, the standard painted upside down
		Tusk = { asset = "Tusk", fixed = true }, -- Brannoc the Tusk: shredded, blood-stained red cut into three tails, fur mantle with four boar tusks, claw-slash war mark
		-- bandits
		Roadcloak = roadcloak, -- hood thrown back, patched with stolen cloth, torn dirt-stained hem
		Ditchrunner = { asset = "Ditchrunner" }, -- short burlap, ragged, slit up the back, rope cords knotted at the chest
		-- common folk
		Wayfarer = wayfarer, -- long travelling cloak, pale stitched yoke, leather straps and a bronze clasp
		Marcher = marcher, -- short twill field cape, leather shoulder band with brass buttons
		Pilgrim = pilgrim, -- long homespun, hood with a scallop-shell badge, grey hem band, cord tie
		Courtier = courtier, -- damask half-cape over the left shoulder, gold-embroidered edge, big gold brooch and chain
		Swallowtail = { asset = "Swallowtail" }, -- flared, split into two pointed tails, dark piping and a gold braid
		-- old names (anything that still sets them gets the closest new cape)
		CaldrellRoyal = royal,
		Long = wayfarer,
		Short = marcher,
		Tattered = roadcloak,
		Hooded = pilgrim,
		["Half-cape"] = courtier,
		Champion = { asset = "Swallowtail" }, -- the Varrish champion: tinted by his red CloakColor
	}

	-- what each origin may choose in the crypt (first is the default)
	local choices = {
		runaway = { "Ditchrunner", "Roadcloak", "None" },
		upstart = { "Wayfarer", "Marcher", "Swallowtail", "None" },
		blade = { "Marcher", "Wayfarer", "Pilgrim", "None" },
		noble = { "Royal", "Courtier", "Wayfarer", "Pilgrim", "Swallowtail", "None" },
	}
	for origin, list in choices do
		if DemoConfig.ORIGINS[origin] then
			DemoConfig.ORIGINS[origin].cloaks = list
		end
	end

	-- who wears what (Enemies.dressRaider reads def.cape)
	local E = DemoConfig.ENEMIES
	for key, cape in { TraitorCaptain = "Varek", Castellan = "Varek", RaidChampion = "Tusk", Slaver = "Ditchrunner", SlaverLieutenant = "Roadcloak" } do
		if E[key] then
			E[key].cape = cape
		end
	end
	if E.Slaver and not E.Slaver.cloak then
		E.Slaver.cloak = Color3.fromRGB(86, 72, 56) -- road-dirt brown
	end
end
