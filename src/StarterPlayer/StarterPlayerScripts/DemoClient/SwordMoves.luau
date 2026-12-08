--!strict
-- SwordMoves (client; sword rework 2026-12-07, bible emb_notes/progression/build/sword_moveset_bible.md)
-- The local body's side of ReplicatedStorage.Demo.SwordSets:
-- - alias(): each sword's own moveset over the old names (Controller.applyStance), with its markers wired to VFX and
--   sound: EyeGlow (Oathcut tell), Glint and Drop (Falling Star), Plant (Cinder Court, Rootbreaker's draw), Flourish
--   (Kindled finisher), Grab (the draw), Footstep (the runs: a dust kick; Footfall already sounds the stride)
-- - the 4th link (Oathcut, Star 5+) and the dodge-cut anim for Controller.light
-- - Cinder Court and Falling Star on the first two slots no thorn power holds (Keybinds' 9 slots; Controller.swordArt)
-- Every gate here is a mirror for feel only: ServerScriptService.Demo.SwordRules decides.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")
local Demo = game:GetService("ReplicatedStorage"):WaitForChild("Demo")
local Anim = require(Demo.Anim)
local SwordSets = require(Demo.SwordSets)
local SwordPath = require(Demo.SwordPath)
local Keybinds = require(Demo.Keybinds)
local Kit = require(script.Parent.Kit)

local player = Players.LocalPlayer
local SwordMoves = {}

local function weaponId(character: Model?): string?
	return character and character:GetAttribute("Weapon") :: string?
end

function SwordMoves.magic(): boolean
	return SwordSets.magic(player)
end

----- markers -----
local function part(character: Model, name: string): BasePart?
	return character:FindFirstChild(name) :: BasePart?
end
local function hand(character: Model): Vector3?
	local arm = part(character, "Right Arm")
	return arm and (arm.CFrame * CFrame.new(0, -1, 0)).Position
end
local function eyes(character: Model)
	local head = part(character, "Head")
	if not head then
		return
	end
	for _, x in { -0.2, 0.2 } do
		local p = Instance.new("Part")
		p.Name = "OathEye"
		p.Size = Vector3.new(0.14, 0.08, 0.05)
		p.Material = Enum.Material.Neon
		p.Color = Kit.C.EMBER
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = false, false, false, false, true
		p.CFrame = head.CFrame * CFrame.new(x, 0.12, -0.6)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = head, p
		weld.Parent = p
		p.Parent = character
		Debris:AddItem(p, 0.55)
	end
	Kit.flash(head.Position, Kit.C.EMBER, 1.5, 6, 0.4)
	Kit.sound("flame", head, 0.3, 1.6)
end
local MARKS: { [string]: (Model, string) -> () } = {
	EyeGlow = eyes,
	Glint = function(c)
		local h = hand(c)
		if h then
			Kit.flash(h + Vector3.new(0, 2, 0), Kit.C.GOLD, 3, 10, 0.35)
			Kit.spark(h + Vector3.new(0, 2, 0), Kit.C.GOLD, 10, 8, 0.12)
			Kit.sound("ring", part(c, "HumanoidRootPart"), 0.45, 1.7)
		end
	end,
	Drop = function(c)
		Kit.sound("whoosh", part(c, "HumanoidRootPart"), 0.55, 0.6)
	end,
	Plant = function(c)
		local root = part(c, "HumanoidRootPart")
		if root then
			local at = root.Position + root.CFrame.LookVector * 1.5 - Vector3.new(0, 2.8, 0)
			Kit.puff(at, Kit.C.EMBER_DIM, 8, 1.2)
			Kit.spark(at, Kit.C.EMBER, 12, 14, 0.12)
			Kit.sound("thud", root, 0.6, 0.8)
		end
	end,
	Flourish = function(c)
		local h = hand(c)
		if h then
			Kit.spark(h, Kit.C.EMBER, 6, 10, 0.1)
			Kit.sound("swing2", part(c, "HumanoidRootPart"), 0.3, 1.35)
		end
	end,
	Grab = function(c)
		local h = hand(c)
		if h then
			Kit.spark(h, Kit.C.BONE, 3, 6, 0.08) -- (the steel catching the light as it leaves the sheath)
		end
	end,
	Footstep = function(c, side)
		local leg = part(c, if side == "L" then "Left Leg" else "Right Leg")
		if leg then
			Kit.puff((leg.CFrame * CFrame.new(0, -1, 0)).Position, Kit.C.ASH, 2, 0.5)
		end
	end,
}
local hooked: { [AnimationTrack]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- (sword final pass) a track's markers on its body's effects; AnimMirror calls this for every other body's sword
-- track too, so the one being struck sees the Oathcut's eyes, the Star's glint, the plant and the flourish
function SwordMoves.mark(track: AnimationTrack, character: Model)
	if hooked[track] then
		return
	end
	hooked[track] = true
	for mark, fn in MARKS do
		track:GetMarkerReachedSignal(mark):Connect(function(value)
			if character.Parent then
				fn(character, value)
			end
		end)
	end
	-- (and the blade's trail lights round the contact: the owner's Controller lights it for the whole swing)
	if character ~= player.Character then
		track:GetMarkerReachedSignal("Hit"):Connect(function()
			local fx = script.Parent:FindFirstChild("SwordFx")
			if fx and character.Parent then
				(require(fx) :: any).flick(character)
			end
		end)
	end
end
-- the published ids of the sword sets (a mirrored track is known by its id)
SwordMoves.IDS = {} :: { [string]: boolean }
for _, id in SwordSets.IDS do
	SwordMoves.IDS[id] = true
end
local function hook(animator: Animator, character: Model, name: string)
	local track = Anim.track(animator, name)
	if track then
		SwordMoves.mark(track, character)
	end
end

-- the held sword's alias map for this body (nil: a blade with no set of its own), its tracks hooked
local bound = false
function SwordMoves.alias(ctl: any, animator: Animator, character: Model?, w: any, stance: string?, run: string?, draw: string?): { [string]: string }?
	SwordMoves.bind(ctl)
	local id = weaponId(character)
	local map = SwordSets.alias(id, w, stance, run, draw, SwordPath.realm(player))
	if map and character then
		task.spawn(function()
			for _, name in SwordSets.names(id) do
				hook(animator, character, name)
			end
		end)
	end
	return map
end

----- the chain's 4th link and the dodge-cut -----
local oathT = -math.huge
local OATH_REST = 8 -- (SwordRules' floor under the posture cycle)
-- links past the light chain this body may swing now: 1 (the Oathcut) at Star 5+ when it is ready
function SwordMoves.links(character: Model?): number
	if SwordSets.magic(player) or SwordPath.realm(player) < 5 or not character then
		return 0
	end
	local ready = oathT == -math.huge or ((character:GetAttribute("Posture") or 0) <= 0 and os.clock() - oathT > OATH_REST)
	return if ready then 1 else 0
end
-- the Oathcut's def, its anim the sword's own (spends it on this client)
function SwordMoves.oath(character: Model?, w: any): any
	oathT = os.clock()
	local def = SwordSets.oath(w)
	def.anim = SwordSets.move(weaponId(character), "Oath") or w.lights[#w.lights].anim
	return def
end
-- the anim a first light plays when it comes out of a roll (nil: the usual one)
function SwordMoves.dodgeCut(character: Model?, index: number, sinceDodge: number, dodgeTime: number): string?
	if index ~= 1 or SwordSets.magic(player) or sinceDodge > dodgeTime + SwordSets.DODGE_CUT.after then
		return nil
	end
	return SwordSets.move(weaponId(character), "DodgeCut")
end

----- Cinder Court and Falling Star -----
local courtT, starT = -math.huge, -math.huge
local function thornIn(k: number): boolean
	local ok, held = pcall(function()
		local Thorn = require(Demo.Thorn) :: any
		local Rood = require(script.Parent.Rood) :: any
		return player:GetAttribute(Thorn.slotAttr(Rood.bank, k))
	end)
	return ok and held ~= nil
end
-- the slots the two techniques sit on: the first two no thorn power holds
function SwordMoves.slots(): (number?, number?)
	local free = {}
	for k = 1, Keybinds.SLOTS do
		if not thornIn(k) then
			table.insert(free, k)
		end
		if #free == 2 then
			break
		end
	end
	return free[1], free[2]
end
-- the def for a technique, or nil when this body can't have it now
function SwordMoves.art(character: Model?, w: any, which: string): any
	if SwordSets.magic(player) or not character or not w then
		return nil
	end
	local r, now = SwordPath.realm(player), os.clock()
	local def
	if which == "court" and r >= 7 and now - courtT >= SwordSets.COURT.cooldown then
		courtT = now
		def = SwordSets.court()
		def.anim, def.link = "SW_CourtRaise", SwordSets.LINK.court
	elseif which == "star" and r >= 8 and now - starT > 60 then -- (the server's once-per-fight is the word; 60 s here only spares a wasted swing)
		starT = now
		def = SwordSets.star(w)
		def.anim, def.link = SwordSets.move(weaponId(character), "FallStar") or w.heavy.anim, SwordSets.LINK.star
	end
	return def
end

-- the HUD's word on a slot (Rood): "Cinder Court" / "Falling Star" and its seconds left, nil if not on slot k
local function artOn(k: number): (string?, number)
	if SwordSets.magic(player) then
		return nil, 0
	end
	local r = SwordPath.realm(player)
	if r < 7 then
		return nil, 0
	end
	local court, star = SwordMoves.slots()
	local now = os.clock()
	if k == court then
		return "Cinder Court", math.max(0, SwordSets.COURT.cooldown - (now - courtT))
	elseif k == star and r >= 8 then
		return "Falling Star", math.max(0, 60 - (now - starT))
	end
	return nil, 0
end

function SwordMoves.bind(ctl: any)
	if bound or not ctl then
		return
	end
	bound = true
	pcall(function()
		(require(script.Parent.Rood) :: any).swordArt = artOn
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		local k = Keybinds.slotOf(input.KeyCode)
		if not k or processed or UserInputService:GetFocusedTextBox() or Keybinds.down("Signs") or SwordPath.realm(player) < 7 then
			return
		end
		local court, star = SwordMoves.slots()
		local which = if k == court then "court" elseif k == star then "star" else nil
		if which and ctl.swordArt and ctl.free and ctl.free() then
			ctl.swordArt(which) -- (it asks SwordMoves.art for the def once the body is free to swing)
		end
	end)
end

return SwordMoves
