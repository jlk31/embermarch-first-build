--!strict
-- Outfit
-- Dresses an R6 body for its origin: the look (skin, face, hair and its colour), the origin's
-- painted 2D shirt and trousers for the chosen palette, the 3D accessories, the cloak, and the
-- weapon in hand.
-- Shared so the server dresses the real character and the client dresses previews and ghosts.
-- Assets live in ReplicatedStorage.Demo.Assets; each piece carries a Limb (part name) and an
-- Offset (CFrame from that limb) attribute, and each weapon a Grip (the hand's frame in the
-- weapon's space).

local CollectionService = game:GetService("CollectionService")
local DemoConfig = require(script.Parent.DemoConfig)

local Outfit = {}

export type Look = { skin: number, face: number, hair: number, hairColor: number, eyes: number?, eyeColor: number?, nose: number?, mouth: number? }
export type Choice = {
	origin: string,
	palette: number,
	toggles: { [string]: boolean },
	cloak: string,
	weapon: string,
	look: Look,
	garment: string?, -- a Blender garment over the house's cloth (DemoConfig.GARMENTS.player), or nil
	hood: boolean?, -- its hood up
}

local function pick(value: any, count: number, fallback: number): number
	local n = if typeof(value) == "number" and value == value then math.floor(value) else fallback
	return if n >= 1 and n <= count then n else fallback
end

-- the hand: R6's right grip, blade pointing out along the arm's forward axis
Outfit.HAND = CFrame.new(0, -1, 0) * CFrame.Angles(-math.pi / 2, 0, 0)

local function assets(): Instance
	return script.Parent:WaitForChild("Assets")
end

-- Returns a clean copy of an untrusted choice, or nil when it doesn't describe a real outfit (only a
-- real origin passes; every origin is playable here)
function Outfit.validate(raw: any, trusted: boolean?): Choice?
	if typeof(raw) ~= "table" then
		return nil
	end
	local origin = DemoConfig.ORIGINS[raw.origin]
	if typeof(raw.origin) ~= "string" or not origin then
		return nil
	end
	if typeof(raw.weapon) ~= "string" or not DemoConfig.WEAPONS[raw.weapon] then
		return nil
	end
	local palette = if typeof(raw.palette) == "number" then math.floor(raw.palette) else 1
	if palette < 1 or palette > #origin.palettes then
		palette = 1
	end
	-- (a cloak is any of the capes, or the origin's own)
	local cloak = if raw.cloak == "None" or table.find(origin.cloaks, raw.cloak) or (DemoConfig.CAPES :: any)[raw.cloak] then raw.cloak else origin.cloaks[1]
	local toggles = {}
	for _, toggle in origin.toggles do
		local value = if typeof(raw.toggles) == "table" then raw.toggles[toggle.key] else nil
		toggles[toggle.key] = if typeof(value) == "boolean" then value else toggle.default
	end
	local looks = DemoConfig.LOOKS
	local rawLook = if typeof(raw.look) == "table" then raw.look else {}
	-- the heir's own hair is one of the styles marked hero (the rest are for the people you meet)
	local heroHair = 1
	for i, style in looks.hairs do
		if (style :: any).hero then
			heroHair = i
			break
		end
	end
	local look = {
		skin = pick(rawLook.skin, #looks.skins, 2),
		face = 1, -- the heir's own face (the others belong to people you'll meet)
		hair = pick(rawLook.hair, #looks.hairs, heroHair),
		hairColor = pick(rawLook.hairColor, #looks.hairColors, 1),
		-- a face made of parts (nil: the drawn face above)
		eyes = if rawLook.eyes ~= nil then pick(rawLook.eyes, #looks.eyes, 1) else nil,
		eyeColor = if rawLook.eyes ~= nil then pick(rawLook.eyeColor, #looks.eyeColors, 1) else nil,
		nose = if rawLook.eyes ~= nil then pick(rawLook.nose, #looks.noses, 1) else nil,
		mouth = if rawLook.eyes ~= nil then pick(rawLook.mouth, #looks.mouths, 1) else nil,
	}

	if not trusted and not (looks.hairs[look.hair] :: any).hero then
		look.hair = heroHair
	end
	local garment = nil
	for _, opt in DemoConfig.GARMENTS.player do
		if raw.garment == opt[2] and opt[2] ~= "None" then
			garment = opt[2]
		end
	end
	return { origin = raw.origin, palette = palette, toggles = toggles, cloak = cloak, weapon = raw.weapon, look = look, garment = garment, hood = garment ~= nil and raw.hood == true }
end

function Outfit.default(origin: string?): Choice
	-- (a fresh life wears no cape: one comes from the Portrait's cloak draw)
	return Outfit.validate({ origin = origin or "blade", weapon = "marchwarden", cloak = "None" }, true) :: Choice
end

-- Welds a loose part onto a limb so it rides along with every animation
function Outfit.weld(part: BasePart, limb: BasePart, offset: CFrame)
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = limb.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = part
	weld.Parent = part
end

-- (pass 9h-1) Captain Varek's left hand: grey steel, from the wrist to the elbow (bible 8: the thorn took the real one
-- when he tried to pull his sister from the Root cart). Assets.Varek.VarekGauntlet was modelled round the arm's middle.
function Outfit.varekHand(m: Model)
	local arm = m:FindFirstChild("Left Arm") :: BasePart?
	local kit = assets():FindFirstChild("Varek")
	local g = kit and kit:FindFirstChild("VarekGauntlet") :: BasePart?
	if not arm or not g or m:FindFirstChild("VarekGauntlet") then
		return
	end
	local p = g:Clone()
	Outfit.weld(p, arm, CFrame.new(g:GetAttribute("Center") or Vector3.zero))
	p.Parent = m
end

function Outfit.folder(character: Model, name: string): Folder
	local f = character:FindFirstChild(name) :: Folder?
	if f then
		f:ClearAllChildren()
		return f
	end
	local made = Instance.new("Folder")
	made.Name = name
	made.Parent = character
	return made
end

-- Puts one piece from Assets.<group> on the body; returns it, or nil if the asset is missing
function Outfit.attach(character: Model, group: string, name: string, parent: Instance): BasePart?
	local source = assets():FindFirstChild(group) and assets()[group]:FindFirstChild(name)
	if not source or not source:IsA("BasePart") then
		warn(`[Demo] missing asset {group}.{name}`)
		return nil
	end
	local limbName = source:GetAttribute("Limb")
	local limb = character:FindFirstChild(if typeof(limbName) == "string" then limbName else "Torso") :: BasePart?
	if not limb then
		return nil
	end
	local part = source:Clone()
	local offset = source:GetAttribute("Offset")
	Outfit.weld(part, limb, if typeof(offset) == "CFrame" then offset else CFrame.identity)
	part.Parent = parent
	-- a full garment replaces the blocky limb under it (R6 boxes poke through round cloth)
	if source:GetAttribute("HideLimb") then
		limb.Transparency = 1
		limb:SetAttribute("HiddenBy", part.Name)
	end
	return part
end

-- A Blender garment, Assets.Garments.<name>: rigid pieces welded to the limbs they were modelled round
-- (each a shell boxy enough to hold the R6 limb's corners, so nothing pokes through), and its Moving
-- pieces (the skirt; an apron; a cord's tail) that DemoClient.Garment hangs on each client and SmartBone
-- swings: only they sway. A piece's Wear says when it's worn: "hood" (the hood up, or a coif: the hair
-- goes under it), "down" (the hood lying on the shoulders when it isn't up), "apron".
-- wear: { hood: boolean?, apron: boolean? } (a plain true means the hood up). dye: the wool's colour (its
-- Dye pieces; "trim" pieces take it darkened); nil keeps the colour it was made in. nil name takes it off.
function Outfit.wears(source: Instance, wear: any): boolean
	local w = source:GetAttribute("Wear")
	return w == nil or (w == "hood" and wear.hood == true) or (w == "down" and not wear.hood) or (w == "apron" and wear.apron == true)
end

-- (pass 25d) a colour on a piece: its SurfaceAppearance's tint too (the outfit maps are pale cloth, about 0.8, so the
-- tint is lifted to land on the colour asked for)
function Outfit.paint(part: BasePart, colour: Color3)
	part.Color = colour
	local sa = part:FindFirstChildOfClass("SurfaceAppearance")
	if sa then
		local k = 1.0 -- (the cloth maps are pale: a dye lands a fifth darker, as wool takes it)
		sa.Color = Color3.new(math.min(1, colour.R * k), math.min(1, colour.G * k), math.min(1, colour.B * k))
	end
end

function Outfit.dyed(part: BasePart, dye: Color3?)
	local d = part:GetAttribute("Dye")
	if dye and d == true then
		Outfit.paint(part, dye)
	elseif dye and d == "trim" then
		Outfit.paint(part, dye:Lerp(Color3.new(0.06, 0.03, 0.02), 0.5))
	end
end

function Outfit.garment(character: Model, name: string?, wear: any?, dye: Color3?)
	if typeof(wear) ~= "table" then
		wear = { hood = wear == true }
	end
	local parent = Outfit.folder(character, "Garment")
	local sets = assets():FindFirstChild("Garments")
	local set = name and sets and sets:FindFirstChild(name)
	local headwear = false
	if set and wear.hood then
		for _, source in set:GetChildren() do
			headwear = headwear or source:GetAttribute("Wear") == "hood"
		end
	end
	character:SetAttribute("Garment", if set then name else nil)
	character:SetAttribute("GarmentHood", if headwear then true else nil)
	character:SetAttribute("GarmentApron", if set and wear.apron then true else nil)
	character:SetAttribute("GarmentDye", if set then dye else nil)
	for _, acc in character:GetChildren() do
		local handle = acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hair and acc:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			handle.Transparency = if headwear then 1 else 0
		end
	end
	-- (a blade already put away moves out over the cloth, or back in under none)
	if character:GetAttribute("Sheathed") then
		task.defer(Outfit.sheathe, character, true)
	end
	if not set then
		return
	end
	for _, source in set:GetChildren() do
		if not source:IsA("BasePart") or source:GetAttribute("Moving") or not Outfit.wears(source, wear) then
			continue
		end
		local limb = character:FindFirstChild(source:GetAttribute("Limb") or "Torso") :: BasePart?
		local offset = source:GetAttribute("Offset")
		if limb and typeof(offset) == "CFrame" then
			local part = source:Clone()
			Outfit.dyed(part, dye)
			Outfit.weld(part, limb, offset)
			part.Parent = parent
		end
	end
end

-- (pass 25d) THE ARMOUR KIT (Assets.Outfit25.Armour): each named piece's every part welded to its limb, in layers that
-- never show through each other. A piece that Covers the body puts the garment's own body away (worn instead of it); one
-- that HidesHair puts the hair under it; the origin's painted-on pieces (and a livery's straps) come off unless keep.
-- loadout: { pieces, wool, quilt, trim, keep } (DemoConfig.ARMOUR); colour: the kind's own, for wool = "colour".
-- nil takes it all off.
function Outfit.armour(character: Model, loadout: any?, colour: Color3?)
	local parent = Outfit.folder(character, "Armour25")
	local kit = assets():FindFirstChild("Outfit25")
	local armour = kit and kit:FindFirstChild("Armour")
	if not loadout or not armour then
		character:SetAttribute("ArmourCovers", nil)
		return
	end
	local wool = if loadout.wool == "colour" then colour else loadout.wool
	local want = {}
	for _, n in loadout.pieces or {} do
		want[n] = true
	end
	local covers, hides = false, false
	for _, src in armour:GetChildren() do
		if src:IsA("BasePart") and want[src:GetAttribute("Piece")] then
			local limb = character:FindFirstChild(src:GetAttribute("Limb") or "Torso") :: BasePart?
			local offset = src:GetAttribute("Offset")
			if limb and typeof(offset) == "CFrame" then
				local p = src:Clone()
				local set = p:GetAttribute("Set")
				if set == "Trim" then
					Outfit.paint(p, loadout.trim or (if wool then wool:Lerp(Color3.new(0.05, 0.04, 0.03), 0.65) else Color3.fromRGB(46, 40, 34)))
				elseif set == "Quilt" and loadout.quilt then
					Outfit.paint(p, loadout.quilt)
				elseif p:GetAttribute("Dye") and set ~= "Quilt" and wool then
					Outfit.paint(p, wool)
				end
				Outfit.weld(p, limb, offset)
				p.Parent = parent
				covers = covers or p:GetAttribute("Covers") == "body"
				hides = hides or p:GetAttribute("HidesHair") == true
			end
		end
	end
	character:SetAttribute("ArmourCovers", if covers then true else nil)
	-- the tabard's roundel bears the kind's charge (DemoConfig.ARMOUR_CHARGES), painted on it
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local charge = loadout.charge and DemoConfig.ARMOUR_CHARGES and DemoConfig.ARMOUR_CHARGES[loadout.charge]
	if charge and want.Tabard and torso then
		local disc = Instance.new("Part")
		disc.Name = "Charge"
		disc.Size = Vector3.new(0.6, 0.6, 0.02)
		disc.Transparency = 1
		Outfit.weld(disc, torso, CFrame.new(0, 0.25, -0.9))
		local decal = Instance.new("Decal")
		decal.Texture = charge
		decal.Face = Enum.NormalId.Front
		decal.Color3 = loadout.chargeColour or (if loadout.wool == "colour" then colour else loadout.wool) or Color3.fromRGB(214, 176, 96)
		decal.Parent = disc
		disc.Parent = parent
	end
	-- the painted clothes under it all, where the kit leaves the body showing (the forearms, the shins, the hips)
	for _, kind in { "Shirt", "Pants" } do
		local template = loadout[string.lower(kind)]
		if template then
			local c = character:FindFirstChildOfClass(kind) or Instance.new(kind)
			if kind == "Shirt" then
				(c :: Shirt).ShirtTemplate = template
			else
				(c :: Pants).PantsTemplate = template
			end
			c.Parent = character
		end
	end
	if not loadout.keep then
		for _, name in { "Outfit", "Straps" } do
			local f = character:FindFirstChild(name)
			if f then
				f:ClearAllChildren()
			end
		end
		for _, limb in character:GetChildren() do
			if limb:IsA("BasePart") and limb:GetAttribute("HiddenBy") then
				limb.Transparency = 0
				limb:SetAttribute("HiddenBy", nil)
			end
		end
	end
	-- (armour over the body: the garment's own body, its cowl and hood, put away under it)
	local g = character:FindFirstChild("Garment")
	for _, p in if covers and g then g:GetChildren() else {} do
		if p:IsA("BasePart") and (string.match(p.Name, "^Body") or string.match(p.Name, "^Cowl") or p.Name == "Hood") then
			p.Transparency = 1
		end
	end
	if hides then
		for _, acc in character:GetChildren() do
			local handle = acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hair and acc:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				handle.Transparency = 1
			end
		end
		local look = character:FindFirstChild("Look")
		for _, p in if look then look:GetDescendants() else {} do
			if p:IsA("BasePart") then
				p.Transparency = 1
			end
		end
	end
end

-- a soldier's pair of knight's pauldrons, over his painted clothes; the old single pauldron comes off
function Outfit.pauldrons(character: Model, parent: Instance)
	for _, d in character:GetDescendants() do
		if d.Name == "Pauldron" and d:IsA("BasePart") then
			d:Destroy()
		end
	end
	for _, name in { "PauldronKnightR", "PauldronKnightL" } do
		if not character:FindFirstChild(name, true) then
			Outfit.attach(character, "Clothes", name, parent)
		end
	end
end

function Outfit.strip(character: Model)
	for _, child in character:GetChildren() do
		if child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic") then
			child:Destroy()
		elseif child:IsA("Accessory") then
			local kind = child.AccessoryType
			if kind ~= Enum.AccessoryType.Hair and kind ~= Enum.AccessoryType.Face then
				child:Destroy()
			end
		end
	end
end

-- Hair is an Accessory (AccessoryType Hair) from Assets.HairStyles. Each was modelled round the R6
-- head at its own size (the Head mesh at 1.25 on a 2x1x1 part: 1.2 across), so it is fitted to the
-- head it goes on: scaled with that head (some bodies have smaller or bigger heads), set on the top
-- of it, and welded. Its colour is the SurfaceAppearance's tint over pale strands.
local function headScale(head: BasePart): number
	local mesh = head:FindFirstChildOfClass("SpecialMesh")
	local k = if mesh and mesh.MeshType == Enum.MeshType.Head then mesh.Scale.Y / 1.25 else 1
	return head.Size.Y * k
end

function Outfit.tintHair(character: Model, colour: Color3)
	for _, acc in character:GetChildren() do
		if acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hair then
			local handle = acc:FindFirstChild("Handle")
			local sa = handle and handle:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				pcall(function()
					(sa :: any).Color = colour
				end)
			elseif handle and handle:IsA("BasePart") then
				handle.Color = colour
			end
			acc:SetAttribute("HairColor", colour)
		end
	end
	character:SetAttribute("HairColor", colour)
end

-- takes off any hair the body wears and puts on the named style (nil: bare-headed)
function Outfit.wearHair(character: Model, style: string?, colour: Color3?): Accessory?
	for _, child in character:GetChildren() do
		if child:IsA("Accessory") and child.AccessoryType == Enum.AccessoryType.Hair then
			child:Destroy()
		end
	end
	character:SetAttribute("HairStyle", style)
	local head = character:FindFirstChild("Head") :: BasePart?
	local styles = assets():FindFirstChild("HairStyles")
	local source = style and styles and styles:FindFirstChild(style)
	if not head or not source then
		return nil
	end
	local acc = source:Clone() :: Accessory
	local handle = acc:FindFirstChild("Handle") :: BasePart
	local att = handle:FindFirstChild("HairAttachment") :: Attachment
	local s = headScale(head)
	if math.abs(s - 1) > 0.01 then
		local cf = att.CFrame
		handle.Size *= s
		att.CFrame = CFrame.new(cf.Position * s) * cf.Rotation
	end
	handle.Anchored = false
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	-- the top of this head (its own HairAttachment when it sits where the standard one does)
	handle.CFrame = head.CFrame * CFrame.new(0, 0.6 * s, 0) * att.CFrame:Inverse()
	local weld = Instance.new("Weld")
	weld.Name = "AccessoryWeld"
	weld.Part0 = handle
	weld.Part1 = head
	weld.C0 = att.CFrame
	weld.C1 = CFrame.new(0, 0.6 * s, 0)
	weld.Parent = handle
	acc.Parent = character
	if colour then
		Outfit.tintHair(character, colour)
	end
	return acc
end

-- skin, face and hair
function Outfit.applyLook(character: Model, look: Look)
	local looks = DemoConfig.LOOKS
	local skin = (looks.skins[look.skin] or looks.skins[1]).color
	local colors = character:FindFirstChildOfClass("BodyColors")
	if not colors then
		colors = Instance.new("BodyColors")
		colors.Parent = character
	end
	colors.HeadColor3 = skin
	colors.TorsoColor3 = skin
	colors.LeftArmColor3 = skin
	colors.RightArmColor3 = skin
	colors.LeftLegColor3 = skin
	colors.RightLegColor3 = skin
	-- BodyColors only applies while loading; set the parts too so it shows at once
	for _, name in { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Color = skin
		end
	end
	local head = character:FindFirstChild("Head")
	if head then
		local chosen = looks.faces[look.face] or looks.faces[1]
		local function layer(name: string, texture: string?, z: number): Decal?
			local d = head:FindFirstChild(name) :: Decal?
			if not texture then
				if d then
					d:Destroy()
				end
				return nil
			end
			if not d then
				d = Instance.new("Decal")
				d.Name = name
				d.Face = Enum.NormalId.Front
				d.Parent = head
			end
			d.Texture = texture
			d.ZIndex = z
			return d
		end
		local eyes = look.eyes and looks.eyes[look.eyes]
		if eyes then
			-- a face made of parts: the iris (in its colour) under the whites and lines, the nose, the mouth;
			-- the closed lids and the parted mouth wait hidden for FaceRig, as a drawn face's do
			local mouth = looks.mouths[look.mouth or 1] or looks.mouths[1]
			layer("face", nil, 1)
			layer("FaceBlank", nil, 2)
			layer("FaceWorry", nil, 3)
			local iris = layer("FaceIris", eyes.iris, 1)
			if iris then
				iris.Color3 = (looks.eyeColors[look.eyeColor or 1] or looks.eyeColors[1]).color
			end
			layer("FaceEyes", eyes.eyes, 2)
			layer("FaceNose", (looks.noses[look.nose or 1] or looks.noses[1]).id, 2)
			layer("FaceMouth", mouth.id, 2)
			for _, extra in { layer("FaceLids", eyes.lids, 4) or false, layer("FaceBreath", mouth.breath, 5) or false } do
				if extra then
					extra.Transparency = 1
					extra.Color3 = skin
				end
			end
			CollectionService:AddTag(head, "LivingFace")
		else
			for _, name in { "FaceIris", "FaceEyes", "FaceNose", "FaceMouth" } do
				layer(name, nil, 1)
			end
			layer("face", chosen.id, 1)
			-- its other layers wait hidden until FaceRig shows them: blank eyes and the worried look, under
			-- the lids and the parted mouth (all tinted to the skin; FaceRig whitens the blank eyes)
			for _, extra in { layer("FaceBlank", chosen.blank, 2) or false, layer("FaceWorry", chosen.worry, 3) or false, layer("FaceLids", chosen.lids, 4) or false, layer("FaceBreath", chosen.breath, 5) or false } do
				if extra then
					extra.Transparency = 1
					extra.Color3 = skin
				end
			end
			if chosen.lids then
				CollectionService:AddTag(head, "LivingFace")
			end
		end
	end
	-- the chosen hair replaces whatever hair the template wore
	local hairStyle = looks.hairs[look.hair] or looks.hairs[1]
	for _, child in character:GetChildren() do
		if child:IsA("Accessory") and child.AccessoryType == Enum.AccessoryType.Hair then
			child:Destroy()
		end
	end
	local holder = Outfit.folder(character, "Look")
	local colour = (looks.hairColors[look.hairColor] or looks.hairColors[1]).color
	if hairStyle.style then
		-- an accessory, fitted to this head
		Outfit.wearHair(character, hairStyle.style, colour)
	elseif hairStyle.asset then
		character:SetAttribute("HairStyle", nil)
		local hair = Outfit.attach(character, "Hair", hairStyle.asset, holder)
		if hair and not hair:GetAttribute("Painted") then
			-- (a plain mesh takes the house's colour; a painted one keeps its own)
			if hair:IsA("MeshPart") then
				hair.TextureID = ""
			end
			hair.Color = colour
			hair.Material = Enum.Material.SmoothPlastic
		end
	else
		character:SetAttribute("HairStyle", nil)
	end
end

local function wear(character: Model, className: string, template: string)
	local item = Instance.new(className)
	if className == "Shirt" then
		(item :: Shirt).ShirtTemplate = template
	else
		(item :: Pants).PantsTemplate = template
	end
	item.Name = className
	item.Parent = character
end

function Outfit.dress(character: Model, choice: Choice)
	local origin = DemoConfig.ORIGINS[choice.origin]
	local palette = origin.palettes[choice.palette] or origin.palettes[1]
	Outfit.strip(character)
	Outfit.applyLook(character, choice.look or Outfit.default(choice.origin).look)
	wear(character, "Shirt", palette.shirt)
	wear(character, "Pants", palette.pants)

	for _, part in character:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute("HiddenBy") then
			part.Transparency = 0
			part:SetAttribute("HiddenBy", nil)
		end
	end
	local clothes = Outfit.folder(character, "Outfit")
	for _, name in origin.pieces do
		Outfit.attach(character, "Clothes", name, clothes)
	end
	-- a Blender garment over the house's cloth, dyed the palette's colour (the dark ones keep theirs)
	local garment = choice.garment
	local set = garment and assets():FindFirstChild("Garments") and assets().Garments:FindFirstChild(garment)
	Outfit.garment(character, if set then garment else nil, { hood = choice.hood == true },
		if set and not DemoConfig.GARMENTS.dark[garment] and typeof(palette.cloak) == "Color3" then palette.cloak:Lerp(Color3.new(1, 1, 1), 0.18) else nil)
	for _, toggle in origin.toggles do
		if choice.toggles[toggle.key] then
			for _, name in toggle.pieces do
				local part = Outfit.attach(character, "Clothes", name, clothes)
				-- (a pendant on the chest hangs in front of the garment, not inside it)
				local front = set and set:GetAttribute("Front")
				local offset = part and part:GetAttribute("Offset")
				if part and front and typeof(offset) == "CFrame" and part:GetAttribute("Limb") == "Torso" and offset.Position.Z < -0.3 then
					local limb = character:FindFirstChild("Torso") :: BasePart
					local pushed = CFrame.new(0, 0, -(front + part.Size.Z / 2 + 0.02) - offset.Position.Z) * offset
					for _, w in part:GetChildren() do
						if w:IsA("WeldConstraint") then
							w:Destroy()
						end
					end
					Outfit.weld(part, limb, pushed)
				end
			end
		end
	end

	character:SetAttribute("Origin", choice.origin)
	character:SetAttribute("Cloak", if choice.cloak ~= "None" then choice.cloak else nil)
	character:SetAttribute("CloakColor", palette.cloak)
end

-- One of the household's men, DemoConfig.HOUSEHOLD[index] (wrapping round): his own painted armour
-- and legs, his skin, face and hair, and what he straps on. For a body already dressed; returns his
-- entry.
function Outfit.household(character: Model, index: number)
	local list = DemoConfig.HOUSEHOLD
	local h = list[(index - 1) % #list + 1]
	for _, child in character:GetChildren() do
		if child:IsA("Shirt") or child:IsA("Pants") then
			child:Destroy()
		end
	end
	wear(character, "Shirt", h.shirt)
	wear(character, "Pants", h.pants)
	-- his own skin, face and hair (one of the plain styles, in his own colour)
	local style = 4
	for i, hair in DemoConfig.LOOKS.hairs do
		if hair.asset == h.hair and not (hair :: any).hero then
			style = i
		end
	end
	Outfit.applyLook(character, { skin = h.skin, face = h.face or 1, hair = style, hairColor = 1 })
	local look = character:FindFirstChild("Look")
	for _, p in if look then look:GetDescendants() else {} do
		if p:IsA("BasePart") then
			p.Color = h.hairColor
		end
	end
	Outfit.tintHair(character, h.hairColor)
	local straps = Outfit.folder(character, "Straps")
	for _, name in h.pieces do
		Outfit.attach(character, "Clothes", name, straps)
	end
	return h
end

-- What a blade is in this body: in a jewel-bearer's hand (the Thorned attribute) a steel blade with a
-- thorn form grows into it; in anyone else's a thorn blade is its plain steel again
function Outfit.form(character: Model, weaponId: string): string
	local forms = DemoConfig.THORN_FORMS or {}
	if character:GetAttribute("Thorned") then
		return forms[weaponId] or weaponId
	end
	for steel, thorn in forms do
		if thorn == weaponId then
			return steel
		end
	end
	return weaponId
end

local function gripOf(blade: BasePart): CFrame
	local g = blade:GetAttribute("Grip")
	return if typeof(g) == "CFrame" then g else CFrame.new(0, -blade.Size.Y / 2 + 0.4, 0)
end

-- the blade's seat on the back: across it, hilt over the right shoulder (a BackSeat on the model tunes it),
-- pushed out over a shield or a Blender garment
local function backSeat(character: Model, blade: BasePart): CFrame
	local own = blade:GetAttribute("BackSeat")
	local spot = if typeof(own) == "CFrame" then own else Outfit.SHEATHS.blade
	if blade.Parent and blade.Parent:FindFirstChild("Shield") then
		spot += Vector3.new(0, 0, 0.3)
	end
	if character:GetAttribute("Garment") then
		spot = CFrame.new(0, 0, 0.16) * spot
	end
	return spot * gripOf(blade):Inverse()
end

local function seatWeld(name: string, blade: BasePart, limb: BasePart, c0: CFrame, on: boolean)
	local w = Instance.new("Weld")
	w.Name = name
	w.Part0 = limb
	w.Part1 = blade
	w.C0 = c0
	w.Enabled = on
	w.Parent = blade
end

-- Puts Assets.Weapons.<assetName> in the right hand; returns the blade. It carries two welds, HandWeld and
-- BackWeld, and Outfit.sheathe only flips which is on, so a client can predict the swap with no pop
function Outfit.hold(character: Model, assetName: string, held: Instance): BasePart?
	local arm = character:FindFirstChild("Right Arm") :: BasePart?
	local source = assets():FindFirstChild("Weapons") and assets().Weapons:FindFirstChild(assetName)
	if source and source:GetAttribute("Thorn") == true and not character:GetAttribute("Thorned") then
		-- (only the jewel's bearer holds thorns: anyone else is handed the steel it grew from)
		for steel, thorn in DemoConfig.THORN_FORMS or {} do
			if DemoConfig.WEAPONS[thorn].models.right == assetName then
				return Outfit.hold(character, DemoConfig.WEAPONS[steel].models.right, held)
			end
		end
		return nil
	end
	if arm and source and source:IsA("BasePart") then
		local blade = source:Clone()
		blade.Name = "Blade"
		local offset = Outfit.HAND * gripOf(blade):Inverse()
		blade.Anchored = false
		blade.CanCollide = false
		blade.CanQuery = false
		blade.CanTouch = false
		blade.Massless = true
		blade.CFrame = arm.CFrame * offset
		seatWeld("HandWeld", blade, arm, offset, true)
		local torso = character:FindFirstChild("Torso") :: BasePart?
		if torso then
			seatWeld("BackWeld", blade, torso, backSeat(character, blade), false)
		end
		-- trail anchors along the edge; the client lights the trail during swings
		local tip = blade:GetAttribute("Tip")
		local base = blade:GetAttribute("Base")
		local top = Instance.new("Attachment")
		top.Name = "TrailTop"
		top.Position = if typeof(tip) == "Vector3" then tip else Vector3.new(0, blade.Size.Y / 2 - 0.15, 0)
		top.Parent = blade
		local bottom = Instance.new("Attachment")
		bottom.Name = "TrailBottom"
		bottom.Position = if typeof(base) == "Vector3" then base else Vector3.new(0, -blade.Size.Y / 2 + blade.Size.Y * 0.35, 0)
		bottom.Parent = blade
		blade.Parent = held
		return blade
	elseif not source then
		warn(`[Demo] missing weapon asset {assetName}`)
	end
	return nil
end

-- Puts the weapon in hand (and a shield on the left arm for sword and shield)
-- an origin's own make of a common weapon (Longsword_noble...), if one exists; unique blades are themselves
local function made(weapon, name: string, character: Model): string
	local origin = character:GetAttribute("Origin")
	local folder = assets():FindFirstChild("Weapons")
	if weapon.unique or type(origin) ~= "string" or not folder then
		return name
	end
	return if folder:FindFirstChild(name .. "_" .. origin) then name .. "_" .. origin else name
end

function Outfit.arm(character: Model, weaponId: string)
	weaponId = Outfit.form(character, weaponId)
	local weapon = DemoConfig.WEAPONS[weaponId]
	local held = Outfit.folder(character, "Weapon")
	character:SetAttribute("Weapon", weaponId)
	local blade = Outfit.hold(character, made(weapon, weapon.models.right, character), held)
	-- a unique blade carries its own light: a glow and motes drifting off the steel
	if blade and weapon.aura then
		local light = Instance.new("PointLight")
		light.Color = weapon.aura
		light.Range = 5
		light.Brightness = 1.1
		light.Parent = blade
		local motes = Instance.new("ParticleEmitter")
		motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		motes.Color = ColorSequence.new(weapon.aura)
		motes.LightEmission = 1
		motes.LightInfluence = 0
		motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0) })
		motes.Transparency = NumberSequence.new(0.2, 1)
		motes.Lifetime = NumberRange.new(0.6, 1.2)
		motes.Speed = NumberRange.new(0.3, 1)
		motes.SpreadAngle = Vector2.new(180, 180)
		motes.Acceleration = Vector3.new(0, 1.5, 0)
		motes.Rate = 10
		motes.Parent = blade
	end
	if weapon.models.left then
		local shield = Outfit.attach(character, "Weapons", made(weapon, weapon.models.left, character), held)
		if shield then
			-- (a shield, or a dagger for the off hand: one with its own Sheath rides there, put away)
			shield.Name = if shield:GetAttribute("Sheath") then "Offhand" else "Shield"
		end
	end
	-- a new blade taken up while sheathed goes straight to the sheath
	if character:GetAttribute("Sheathed") then
		Outfit.sheathe(character, true)
	end
end

----- Sheathing -----
-- Where each origin wears a sheathed blade, written as the hand's frame on the hilt (the same grip
-- the hand uses) in torso space: from the hilt, toward the tip, with the blade's flat facing out.
local function seat(hilt: Vector3, tip: Vector3, out: Vector3): CFrame
	local y = tip.Unit
	local z = (out - y * out:Dot(y)).Unit
	return CFrame.fromMatrix(hilt, y:Cross(z), y, z)
end
Outfit.SHEATHS = {
	noble = seat(Vector3.new(-0.85, -0.75, -0.45), Vector3.new(-0.15, -0.62, 0.77), Vector3.new(-1, 0, 0)), -- a long scabbard on the left hip
	blade = seat(Vector3.new(0.75, 1.15, 0.72), Vector3.new(-0.55, -0.83, 0), Vector3.new(0, 0, 1)), -- across the back, hilt over the right shoulder
	runaway = seat(Vector3.new(0.78, -0.6, -0.5), Vector3.new(0.12, -0.9, 0.42), Vector3.new(1, 0, 0)), -- shoved through the belt at the right hip
	upstart = seat(Vector3.new(-0.95, -1.05, -0.5), Vector3.new(-0.1, -0.4, 0.91), Vector3.new(-1, 0, 0)), -- slung low on the left hip
}
Outfit.SHIELD_BACK = CFrame.new(0, 0.1, 0.72) * CFrame.Angles(0, math.pi, 0)

local function reweld(part: BasePart, limb: BasePart, offset: CFrame)
	for _, w in part:GetChildren() do
		if w:IsA("WeldConstraint") then
			w:Destroy()
		end
	end
	Outfit.weld(part, limb, offset)
end

-- puts the weapon away (on) or back in hand: the blade always rides on the back, a shield too.
-- Safe on a client (it predicts the swap; the server's replicated values agree)
function Outfit.sheathe(character: Model, on: boolean)
	local held = character:FindFirstChild("Weapon")
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local arm = character:FindFirstChild("Right Arm") :: BasePart?
	if not held or not torso or not arm then
		return
	end
	character:SetAttribute("Sheathed", if on then true else nil)
	local shield = held:FindFirstChild("Shield") :: BasePart?
	local offhand = held:FindFirstChild("Offhand") :: BasePart?
	local blade = held:FindFirstChild("Blade") :: BasePart?
	local hand = blade and blade:FindFirstChild("HandWeld") :: Weld?
	local back = blade and blade:FindFirstChild("BackWeld") :: Weld?
	if blade and hand and back then
		if on then
			back.C0 = backSeat(character, blade) -- (a shield or garment may have come since it was made)
		end
		back.Enabled = on
		hand.Enabled = not on
	end
	for _, piece in { shield or false, offhand or false } do
		if not piece then
			continue
		end
		if on then
			local sheath = piece:GetAttribute("Sheath")
			local off = if character:GetAttribute("Garment") then CFrame.new(0, 0, 0.16) else CFrame.identity
			reweld(piece, torso, off * (if typeof(sheath) == "CFrame" then sheath else Outfit.SHIELD_BACK))
		else
			local limb = character:FindFirstChild(piece:GetAttribute("Limb") or "Left Arm") :: BasePart?
			local offset = piece:GetAttribute("Offset")
			if limb then
				reweld(piece, limb, if typeof(offset) == "CFrame" then offset else CFrame.identity)
			end
		end
	end
end

return Outfit
