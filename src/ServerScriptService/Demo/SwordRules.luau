--!strict
-- SwordRules (server; sword rework 2026-12-07, bible emb_notes/progression/build/sword_moveset_bible.md 3-5)
-- The referee's word on who may swing what, so none of it rests on the client:
-- - a magician's sword is self-defence only: the light chain, guard and parry. No heavy, counter, riposte, Oathcut,
--   Falling Star or Court; a parry rest x1.5 and no flurry re-raise (SwordSets.MAGIC)
-- - a swordsman's Star moves: the Oathcut (Star 5+, the 4th link, once per posture cycle), Cinder Court (Star 7, 60 s)
--   and Falling Star (Star 8, once per fight). Star is the realm on the sword path only (SwordPath.realm), never a roll
-- Combat calls in; every number is SwordSets' (shared with the client).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo.DemoConfig)
local SwordSets = require(Demo:WaitForChild("SwordSets"))
local SwordPath = require(Demo:WaitForChild("SwordPath"))
local clock = DemoConfig.clock

local SwordRules = {}
local LINK = SwordSets.LINK
local OATH_REST = 8 -- s (shortcut: a fixed floor under the posture cycle; tune in the Test/Critique pass)

-- the Court's zone marker (invisible; clients draw it from its Lasts; no collision, no touch)
local function ring(at: Vector3, lasts: number)
	local p = Instance.new("Part")
	p.Name = "CinderCourt"
	p.Shape = Enum.PartType.Cylinder
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(232, 92, 46)
	p.Transparency = 1 -- (polish 12-08: no disc on the ground; each client's SwordFx.court draws the cracks and the ember wall)
	p:SetAttribute("Lasts", lasts)
	p:SetAttribute("At", workspace:GetServerTimeNow()) -- (a client it streams in to late draws only what is left)
	p.Size = Vector3.new(0.12, SwordSets.COURT.radius * 2, SwordSets.COURT.radius * 2)
	p.CFrame = CFrame.new(at - Vector3.new(0, 2.9, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Parent = workspace
	Debris:AddItem(p, lasts)
end

-- nil: an ordinary swing, Combat's own rules; false: refused; else the move's def and a commit to call once it is taken
function SwordRules.swing(player: Player, s: any, character: Model, weapon: any, kind: any, index: any): (any, (() -> ())?)
	local magic = SwordSets.magic(player)
	if magic and (kind == "heavy" or kind == "counter") then
		return false
	end
	if kind ~= "light" or typeof(index) ~= "number" or index <= #weapon.lights then
		return nil
	end
	if magic then
		return false
	end
	local realm = SwordPath.realm(player)
	local now = clock()
	if index == LINK.oath then
		-- once per posture cycle: spent, it comes back when the posture has eased all the way out again, and never sooner
		-- than OATH_REST (an unpressed swordsman's posture never leaves full; without the rest every chain would end on one)
		if realm < 5 or (s.oathT and not (s.posture <= 0 and now - s.oathT > OATH_REST)) then
			return false
		end
		return SwordSets.oath(weapon), function()
			s.oathT = now
		end
	elseif index == LINK.star then
		-- once per fight: a fight ends after STAR.fight s with no blow landed (Combat's FIRST_GAP)
		local fight = SwordSets.STAR.fight
		if realm < 8 or (s.starT and not (now - (s.landT or -math.huge) > fight and now - s.starT > fight)) then
			return false
		end
		return SwordSets.star(weapon), function()
			s.starT = now
		end
	elseif index == LINK.court then
		local N = SwordSets.COURT
		if realm < 7 or now - (s.courtT or -math.huge) < N.cooldown then
			return false
		end
		return SwordSets.court(), function()
			s.courtT = now
			task.delay(N.windup, function()
				local root = character.Parent and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and not character:GetAttribute("Downed") then
					s.courtAt, s.courtUntil = root.Position, clock() + N.lasts
					ring(root.Position, N.lasts)
				end
			end)
		end
	end
	return false
end

-- the rest before a fresh parry window (Combat "Block"): a magician's is x1.5
function SwordRules.rest(player: Player, rest: number): number
	return if SwordSets.magic(player) then rest * SwordSets.MAGIC.rest else rest
end

-- may a parry earn the next raise its window at once (the flurry): not on a magician
function SwordRules.flurry(player: Player): boolean
	return not SwordSets.magic(player)
end

-- the parry window's scale: x2 inside your own Cinder Court
function SwordRules.window(s: any, root: BasePart): number
	if s.courtUntil and clock() < s.courtUntil and s.courtAt and (root.Position - s.courtAt).Magnitude <= SwordSets.COURT.radius then
		return SwordSets.COURT.parry
	end
	return 1
end

-- may this player riposte (a magician's parry earns an opening to cast, not a sword riposte)
function SwordRules.riposte(player: Player): boolean
	return SwordSets.MAGIC.riposte or not SwordSets.magic(player)
end

-- Star 8's perfect parry: the star-glint cut's damage on this foe (nil below Star 8)
function SwordRules.glint(player: Player, onPlayer: boolean): number?
	if SwordPath.realm(player) < SwordSets.GLINT.from then
		return nil
	end
	return if onPlayer then SwordSets.GLINT.pvp else SwordSets.GLINT.damage
end

return SwordRules
