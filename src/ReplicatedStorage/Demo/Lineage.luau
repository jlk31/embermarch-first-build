--!nonstrict
-- Lineage
-- What a body's numbers come to, shared by client and server (trimmed for emb: no patriarchs, levels,
-- Paths, Marrows, hunger or items):
--   vitals      what a body's attributes set (the Stat_ attributes; unwritten, everyone is the same)
--   mods        Mod_<key> attributes on the player (Lineage.mod reads one, defaulting to "no change")
--   afford/spend  a thorn cast's Ember cost, and the overdraw from the body

local Lineage = {}

----- Attributes -----
Lineage.ORDER = { "strength", "agility", "vitality", "thorn", "mind", "will", "presence" }
Lineage.UNBLOODED = { strength = 5, agility = 5, vitality = 5, thorn = 5, mind = 5, will = 5, presence = 5 }

----- The Stars (the thorn's forms, set from the dev panel) -----
Lineage.STAR_NAMES = { [0] = "The Seed", "Sprout", "Briar", "Bramble", "Thicket", "Grove", "Canopy", "Hallow", "Rootfather's Star" }

----- The realms (progression_plan 4.1, 6.4) -----
-- a thorn realm's edge on the blood pool: x1.5 from realm I. In a PvP fight the realms' whole edge over realm 0
-- (health, damage, Ember max) is held to +20%; today only the blood pool has one
Lineage.PVP_CAP = 1.2
-- a race's thorn power or Art on a player does this share of its blow (R6 duel test: thorn under 20% of a player's
-- output; never the Line's). Foes take it whole
Lineage.PVP_THORN = 0.25
function Lineage.emberScale(star: number, pvp: boolean?): number
	local k = if star >= 1 then 1.5 else 1
	return if pvp then math.min(k, Lineage.PVP_CAP) else k
end
-- in a PvP fight: a player's blow given or taken lately (DemoServer sets PvpEnd)
function Lineage.inPvp(player: Player): boolean
	return (player:GetAttribute("PvpEnd") or 0) > workspace:GetServerTimeNow()
end

----- What the numbers become -----
-- (everything a body's attributes set; the HUD, the controller and the server all use these. The Star
-- adds what the bible gives it: a deeper blood pool from Sprout, faster blood from Grove)
function Lineage.vitals(s: { [string]: number }, star: number?, pvp: boolean?): any
	local st, a, v, t = (s.strength or 5) - 5, (s.agility or 5) - 5, (s.vitality or 5) - 5, (s.thorn or 5) - 5
	local m, w, p = (s.mind or 5) - 5, (s.will or 5) - 5, (s.presence or 5) - 5
	star = star or 0
	return {
		maxHealth = 120 + 6 * v,
		maxPosture = 100 + 3 * v,
		postureRegen = 1 + 0.03 * w,
		speed = 1 + 0.0035 * a,
		attackSpeed = 1 + 0.004 * a,
		dodgeDistance = 1 + 0.007 * a,
		lightDamage = 1 + 0.01 * st,
		heavyDamage = 1 + 0.014 * st,
		postureDamage = 1 + 0.015 * st,
		emberMax = math.floor((90 + 4 * t) * Lineage.emberScale(star, pvp)),
		emberRegen = if star >= 5 then 2 else 1,
		thornDamage = 1 + 0.02 * t,
		thornReach = 1 + 0.01 * t + (if star >= 5 then 0.5 else 0),
		artCooldown = 1 - 0.008 * t,
		spellPower = 1 + 0.025 * m,
		fearResist = 0.04 * w,
		notice = 1 + 0.03 * p, -- (bigger is slower to be seen)
	}
end

-- a player's attributes (from the Stat_ attributes the server writes), and what they come to
function Lineage.statsOf(player: Player): { [string]: number }
	local out = {}
	for _, name in Lineage.ORDER do
		local v = player:GetAttribute("Stat_" .. name)
		out[name] = if typeof(v) == "number" then v else Lineage.UNBLOODED[name]
	end
	return out
end
function Lineage.vitalsOf(player: Player): any
	return Lineage.vitals(Lineage.statsOf(player), player:GetAttribute("Star") or 0, Lineage.inPvp(player))
end

----- Mods -----
-- every key and its neutral value (what Lineage.mod gives when no Mod_<key> is on the player). The race and trait
-- rolls (Demo.Rolls.mods) write them: maxHealth, emberMax and rallyShare multiply, like Rolls' rows. The set-case keys
-- (staggerPosture, firstFlame, wardGuard, stillGuard, thornCost) multiply their plain key (Rolls.ON), never stand alone
Lineage.MODS = {
	dodgeDistance = 1, iframes = 0, postureDamage = 1, heavyPosture = 1, guard = 1,
	flaskHeal = 1, flasks = 0, flaskEmber = 0,
	emberFloor = 0, emberRegen = 1, emberCost = 1, emberOnHit = 1, emberMax = 1, lowHealthRegen = 1,
	notice = 1, backstab = 1, sneakSpeed = 1, guardWound = 1,
	rallyShare = 1, hpRegen = 0, firstFlame = 1, maxHealth = 1, thornhide = 0, burnTicks = 0, unarmed = 1,
	staggerPosture = 1, wardGuard = 1, stillGuard = 1, thornCost = 1,
	thornCool = 1, thornCharges = 0, parrySteal = 0, parryBarb = 0, graftTwice = 0, emberDebt = 0,
}

-- a mod as it stands on this player (written by the server). Inside a Wall every one sleeps (progression_plan 5.1)
function Lineage.mod(player: Player, key: string): number
	local v = not player:GetAttribute("InTrial") and player:GetAttribute("Mod_" .. key)
	return if typeof(v) == "number" then v else Lineage.MODS[key]
end

-- what an ancestor Echo leaves of a body's pace (ServerScriptService.Demo.Echoes writes it; a player's own client and the
-- foes' movement keep it), and whether it may not roll
function Lineage.slow(body: Model): number
	return if (body:GetAttribute("EchoSlowUntil") or 0) > workspace:GetServerTimeNow() then body:GetAttribute("EchoSlow") or 1 else 1
end
function Lineage.rollStopped(body: Model): boolean
	return (body:GetAttribute("EchoStopUntil") or 0) > workspace:GetServerTimeNow()
end

-- is this body held by a Rootward (RootedUntil: ThornServer's ward, and what grows into one): nothing throws it or drags
-- it off its feet. Asked where a player is pushed: Combat's fire, Enemies' kick, Echoes.pull
function Lineage.rooted(body: Model?): boolean
	return body ~= nil and (body:GetAttribute("RootedUntil") or 0) > workspace:GetServerTimeNow()
end

-- (pass 26) OVERDRAW: a power the blood pool can't pay for draws the rest from the body, a point and a half of
-- health for each point of blood short (F3: dearer than the blood, so the body isn't a second pool), but never
-- below a tenth of the body's health (a cast that would is refused). A heal (noOverdraw) is paid in blood only,
-- or it would heal for nothing
-- Ember Debt (a trait): the pool may go that far under 0 first, never for a noOverdraw cost. Combat drains the debt
Lineage.OVERDRAW, Lineage.BLEED_FLOOR = 1.5, 0.1
function Lineage.afford(player: Player, cost: number, noOverdraw: boolean?): (boolean, number)
	local have = player:GetAttribute("Ember")
	if typeof(have) ~= "number" then
		return false, 0
	end
	if have >= cost - 0.01 then
		return true, 0
	end
	if noOverdraw then
		return false, 0
	end
	have += Lineage.mod(player, "emberDebt")
	if have >= cost - 0.01 then
		return true, 0
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or character:GetAttribute("Downed") then
		return false, 0
	end
	local take = (cost - have) * Lineage.OVERDRAW
	return humanoid.Health - take >= humanoid.MaxHealth * Lineage.BLEED_FLOOR, take
end
-- (the server) pays it: the blood first, then the body; every screen sees the blood drawn
function Lineage.spend(player: Player, cost: number, noOverdraw: boolean?): boolean
	local ok, take = Lineage.afford(player, cost, noOverdraw)
	if not ok then
		return false
	end
	player:SetAttribute("Ember", math.max(if noOverdraw then 0 else -Lineage.mod(player, "emberDebt"), player:GetAttribute("Ember") - cost))
	if take > 0 then
		local character = player.Character
		character:FindFirstChildOfClass("Humanoid").Health -= take
		game:GetService("ReplicatedStorage").Demo.Remotes.Fx:FireAllClients("Overdraw", character, take)
	end
	return true
end

return Lineage
