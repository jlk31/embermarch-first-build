--!nonstrict
-- Line
-- The Rootfather's Line (race_lineage_plan 3): the Founder's own kit, everything the place has today.
--   Server only, granted by UserId at each spawn (the isDev pattern). Never a save key (data.line.race holds a
--   normal race underneath), never a roll result, an odds line, a Rolls row, a Seedbed entry or a shop item.
--   Rolls never requires this module; RollsTest checks the Line is in none of its tables.

local Line = {}

Line.USER_ID = 398326308
Line.KEY = "rootfathersline" -- (for logs and the test only; never written to a save)
Line.NAME = "The Rootfather's Line"
Line.PLATE = "Founder's line, not obtainable"

function Line.isLine(player: Player): boolean
	return player ~= nil and player.UserId == Line.USER_ID
end

-- Mortal Guise (section 3): the owner wears his underlying player race to test fairness. Memory only, default off
Line.guise = setmetatable({}, { __mode = "k" }) :: { [Player]: boolean }
-- the path the Guise climbs with for a test ("sword" or "magic"; none: unchosen). While the Guise is on, the save holds
-- the test path (Progress.devPath); Progress keeps the Line's own prog in memory and puts it back when the Guise ends
Line.guisePath = setmetatable({}, { __mode = "k" }) :: { [Player]: string }
-- the path every path rule reads (the Path mirror, a twin Echo's sleep, Iron Wrists): the Guise's test path while the
-- Line wears it, else the save's. Never written back
function Line.path(player: Player): string
	if Line.isLine(player) and Line.guise[player] then
		return Line.guisePath[player] or ""
	end
	local data = require(script.Parent.Profile).get(player)
	return if data then data.prog.path else ""
end
Line.DEFAULT_RACE = "ashgraft" -- (no race yet, or one since removed: plan 12.1)

-- whose kit this player's body carries, for every server gate: nil = the Line's whole kit, else a race key (from the
-- save's data.line.race, never from an attribute), or inside a Wall the one kit everyone has there (Thorn.WALL)
function Line.gate(player: Player): string?
	return if player:GetAttribute("InTrial") then require(game:GetService("ReplicatedStorage").Demo.Thorn).WALL else Line.worn(player)
end
-- the same, Wall or no Wall: what the player wears and wakes to
function Line.worn(player: Player): string?
	if Line.isLine(player) and not Line.guise[player] then
		return nil
	end
	local data = require(script.Parent.Profile).get(player) -- (lazy: RollsTest requires this module in Edit)
	local race = data and data.line.race
	return if race and require(game:GetService("ReplicatedStorage").Demo.Rolls).BY.race[race] then race else Line.DEFAULT_RACE
end

-- what the Line carries (section 3). Players get a slice of this through their race; the Line gets it all
Line.KIT = {
	powers = "all", -- every thorn power slottable: 4 offense + 4 support, from realm 0 to its own star
	signatures = "all", -- all eight origin signatures
	forms = "full", -- Thorn.FORMS 0 to 8: x2.5 power, x1.62 reach, extra strands, the crown at VIII
	growth = "all", -- every GROWTH step (players stop at realm IV)
	arts = "all", -- all 9 Arts
	nature = "any",
	agility = "all", -- Rootdash, Petalstep, Rooted Drop and the rest
	grafts = { all = true, perMove = 2, budget = 0.20 }, -- players: one per move, 10%
	thornShare = false, -- the 20% thorn share rule does not apply
	rolls = "testing only", -- may use every layer; never a result
}
-- what still binds the Line: DemoConfig.PLAYER blowCap 0.55, riposteCap 0.45, strainCap 0.7, Lineage.PVP_CAP
Line.CAPS_APPLY = true
-- public PvP (question 1, recommended answer): a player the Line downs never bleeds out
Line.PVP = { noBleed = true, standAfter = 10, standHealth = 0.2, unfinishable = true, banner = false, wipe = false }
-- left out of the duel test, the R9 win-rate logs, the counter ring and every "best in layer" check
Line.BALANCE = { duelTest = false, logged = false, ring = false, bestInLayer = false }
Line.ARENAS = "mortalGuise" -- Even Ground arenas and duels: only in Mortal Guise
Line.MORTAL_GUISE = { default = false } -- dev-panel toggle: the owner wears his underlying player race
Line.LOOK = { thorns = "gold-threaded", hearth = "gold ring", crown = 8 } -- gold is his line's alone
Line.SHOWN = { basinNiche = true, spinButton = false, odds = false, shop = false, seedbed = false }

return Line
