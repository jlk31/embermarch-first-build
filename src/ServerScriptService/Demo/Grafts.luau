--!nonstrict
-- Grafts (R6, race_lineage_plan 8.3)
-- The thorn riders a player wears on today's sword hosts (light chain, finisher, heavy, riposte), and the traits that
-- answer a perfect parry (Sap Thief, Mirror Thorn, Thorn Memory). Words and numbers: ReplicatedStorage.Demo.Rolls.
-- Combat calls in where a swing begins, lands and is turned. Which graft is on a host: Rolls.graftOn (DemoServer's
-- mirror of the save, open slots only, never in a Wall). A graft fires once a swing, on the first body, and pays then:
-- no Ember, no graft. Its windup, reach or damage cost is already in the move (Rolls.grafted).
-- Everyone is told (Fx "Graft": character, key, "tell" | "hit", foe): the red barb flash comes 0.1 s before.
-- shortcut: the Line has all four hosts and the 20% budget, but one graft a move, not two, until the Ledger (P3)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Demo = ReplicatedStorage:WaitForChild("Demo")
local DemoConfig = require(Demo.DemoConfig)
local Rolls = require(Demo:WaitForChild("Rolls"))
local Echoes = require(script.Parent:WaitForChild("Echoes"))
local Line = require(script.Parent:WaitForChild("Line"))
local Sword = require(script.Parent:WaitForChild("SwordPath"))

local Lineage = DemoConfig.LINE
local FLAT = Vector3.new(1, 0, 1)
local TELL = 0.1

local Grafts = {}
local K = nil -- (Combat's helpers, the Echoes' kit)

function Grafts.init(kit)
	K = kit
end

local function num(row, k: string, foe: Model): number
	return if Players:GetPlayerFromCharacter(foe) and row.p and row.p[k] then row.p[k] else row.n[k]
end

-- a rolled trait's number against this body (a player's: the PvP one); 0 without the trait
local function rolled(player: Player, key: string, foe: Model): number
	local v = Lineage.mod(player, key)
	return if v ~= 0 and Players:GetPlayerFromCharacter(foe) then Rolls.PVP_MODS[key] or v else v
end

local function priceOf(player: Player, row): number
	return (row.cost.ember or 0) * Lineage.mod(player, "emberCost") * Lineage.mod(player, "thornCost")
end
-- (in Ember alone: no overdraw and no debt)
local function affords(player: Player, row, share: number): boolean
	local cost = priceOf(player, row) * share
	return cost == 0 or (player:GetAttribute("Ember") or 0) >= cost
end

-- a little thorn damage: no flinch, no cut swing, never the blow that puts a player down
local function sting(player: Player, foe: Model, amount: number)
	if not Players:GetPlayerFromCharacter(foe) then
		K.enemies.damage(foe, amount, 0, player, { sting = true })
		return
	end
	local h = foe:FindFirstChildOfClass("Humanoid")
	if h and h.Health > 1 and not foe:GetAttribute("Downed") and K.hostile(player, foe) then
		amount = math.min(amount, h.Health - 1)
		h.Health -= amount
		K.tally(player, "thorn", amount)
	end
end

-- [graft](player, character, root, foe, swing, k, damage, row): k scales what it does (an after-image's share, Thorn Memory)
local EFFECT = {}

function EFFECT.barb(player, _character, _root, foe, _swing, k, damage, row)
	local h = Players:GetPlayerFromCharacter(foe) and foe:FindFirstChildOfClass("Humanoid")
	damage = if h then math.min(damage, h.MaxHealth * DemoConfig.PLAYER.blowCap) else damage
	for i = 1, row.n.ticks do
		task.delay(i * 2 / row.n.ticks, sting, player, foe, damage * row.n.share * k / row.n.ticks)
	end
end

function EFFECT.snag(player, _character, _root, foe, _swing, k, _damage, row)
	if K.hostile(player, foe) then
		Echoes.slow(foe, row.n.slow, num(row, "slowFor", foe) * k)
		Echoes.guarded(foe)
	end
end

function EFFECT.hook(player, _character, root, foe, _swing, k, _damage, row)
	if not K.heavyFoe(foe) and K.hostile(player, foe) then
		Echoes.pull(root, foe, row.n.pull * k)
	end
end

function EFFECT.sap(player, _character, _root, foe, _swing, k, _damage, row)
	K.ember(player, num(row, "ember", foe) * k)
end

function EFFECT.bloom(_player, character, _root, foe, _swing, k, _damage, row)
	local h = character:FindFirstChildOfClass("Humanoid")
	if h and h.Health > 0 then
		h.Health = math.min(h.MaxHealth, h.Health + h.MaxHealth * num(row, "heal", foe) * k)
	end
end

-- a shard 20 degrees off the blow, to the first body on its line: posture only, inside the graft's budget
function EFFECT.splinter(player, character, root, _foe, swing, k, _damage, row)
	local n, def = row.n, swing.def
	local scale = 1 + ((def.charged or 1) - 1) * swing.charge
	local budget = if Line.gate(player) == nil then Line.KIT.grafts.budget else Rolls.graftAt(Rolls.GRAFT_BUDGET, player:GetAttribute("Eyes"))
	local amount = math.min(def.posture * n.share, (def.damage + def.posture) * budget) * scale * k
	local look = (root.CFrame * CFrame.Angles(0, math.rad(-n.angle), 0)).LookVector * FLAT
	local found = {}
	for _, foe in K.foesAround(root.Position, n.reach, player) do
		local er = K.enemyRoot(foe)
		local off = (er.Position - root.Position) * FLAT
		local ahead = off:Dot(look.Unit)
		if ahead > 0 and (off - look.Unit * ahead).Magnitude <= n.width / 2 + (foe:GetAttribute("Radius") or 1.5) * 0.5 and K.clear(root.Position, foe) then
			table.insert(found, { foe = foe, d = ahead })
		end
	end
	local best, bd = Echoes.nearest(player, found)
	K.fireAll("Graft", character, "splinter", "shard", root.Position, look.Unit * (if best then bd else n.reach))
	if best then
		Echoes.chip(player, best, amount)
	end
end

function EFFECT.rootgrip(player, _character, _root, foe, _swing, k, _damage, row)
	local secs = num(row, "root", foe) * k
	if not K.heavyFoe(foe) and K.hostile(player, foe) and Echoes.held(foe, secs) then
		Echoes.slow(foe, 0, secs)
	end
end

-- the red barb flash, TELL before a blow that lands `at` from now (not when the graft can't be paid, or the move can't fire it)
function Grafts.tell(player: Player, character: Model, host: string?, charge: number, at: number)
	local row = host and Rolls.graftOn(player, host)
	if not row or not affords(player, row, 1) or (row.key == "splinter" and charge <= 0) then
		return
	end
	task.delay(math.max(0, at - (Sword.lead(player, character) or TELL)), function() -- (the barb mark: longer while a marked body is near)
		if character.Parent then
			K.fireAll("Graft", character, row.key, "tell")
		end
	end)
end

-- a grafted move's blow: damage = what it dealt; broke = it broke their guard or posture (or is the riposte on it);
-- onGuard = a guard met it (only Bloom asks for that, when it broke); share = Lark's after-image
function Grafts.landed(player: Player, character: Model, root: BasePart, foe: Model, swing: any, damage: number, broke: boolean, onGuard: boolean, share: number?)
	local row = swing.host and Rolls.graftOn(player, swing.host)
	if not row or swing.grafted or (row.key == "bloom" and not broke) or (onGuard and row.key ~= "bloom") or (row.key == "splinter" and swing.charge <= 0) then
		return
	end
	local k = share or 1
	if not affords(player, row, k) then
		return
	end
	swing.grafted = true
	K.ember(player, -priceOf(player, row) * k)
	-- Thorn Memory: fired twice at a share each. shortcut: the two are played as one, so a root or slow is never doubled
	-- and the control guard can't eat the second
	local s = K.states[player]
	if s.thornMemory then
		s.thornMemory = nil
		k *= 2 * rolled(player, "graftTwice", foe)
		K.fireAll("Graft", character, row.key, "twice", foe)
	end
	EFFECT[row.key](player, character, root, foe, swing, k, damage, row)
	K.fireAll("Graft", character, row.key, "hit", foe)
	if Grafts.onLanded then
		Grafts.onLanded(player, foe, swing) -- (the Weave: a Thorn mark, and a spell host's bloom)
	end
end
Grafts.onLanded = nil :: ((Player, Model, any) -> ())? -- (set by the server Weave)

-- a perfect parry: Sap Thief, Mirror Thorn, Thorn Memory
function Grafts.parried(player: Player, s: any, attacker: Model)
	local steal = rolled(player, "parrySteal", attacker)
	if steal > 0 then
		local victim = Players:GetPlayerFromCharacter(attacker)
		if victim then
			steal = math.clamp(victim:GetAttribute("Ember") or 0, 0, steal)
			K.ember(victim, -steal)
		end
		K.ember(player, steal)
	end
	local barb = rolled(player, "parryBarb", attacker)
	if barb > 0 then
		sting(player, attacker, barb)
		K.fireAll("Graft", player.Character, "mirrorthorn", "hit", attacker)
	end
	s.thornMemory = if Lineage.mod(player, "graftTwice") > 0 then true else nil
end

return Grafts
