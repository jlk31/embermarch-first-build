--!strict
-- SwordPath (shared; pc_p3_spec 4 to 6): the sword path's numbers, its one move function, the Form Ledger's menu and
-- rule, and the style leans. Client and server both swing SwordPath.move, so gaps and reach agree. The server's
-- SwordPath runs Breath, the crescent, the barbs and the Ledger; DemoClient.SwordPath draws them. Cards: CardText.TECH.
-- Reads the Path and Star mirrors (Progress) for moves; writes check the profile (server).
-- Container: ReplicatedStorage.Demo

local DemoConfig = require(script.Parent:WaitForChild("DemoConfig"))

local SwordPath = {}

local N = {
	recover = 0.95, -- every light's recovery from realm II (never under OPENINGS.minOpen)
	step = { damage = 0.85, posture = 0.85, move = 5 }, -- Tempered 1: the step-cut
	check = { damage = 0.4, posture = 1.35, reach = 5, move = 3, knockback = 6, pvpKnock = 3 }, -- Tempered 2: the shoulder check
	-- Ember Breath: the beat after a parry or roll; the server's window (from, to + 2 LATENCY); the reward; its rests
	breath = { beat = 0.45, from = 0.28, to = 0.57, ease = 12, pvpEase = 6, sooner = 0.08, floor = 0.25, within = 1.5, rest = 3, miss = 1 },
	kindled = { guard = 1.15, pvpGuard = 1.08, riposte = 1.15 },
	clamp = 1.12, -- PvP: rolled x kindled x lean, then held to this (5.0)
	-- Flare Edge: the crescent (a heavy held to `held`, or a charge-less one held `hold` s past its windup)
	flare = { reach = 1, held = 0.5, hold = 0.5, past = 6, speed = 46, arc = 40, height = 6, share = 0.25, pvpShare = 0.15, flat = { 12, 10 }, pvpFlat = { 7, 6 } },
	-- the barbs: the mark (III) and the line (IV), only with a graft on and outside the Inner Hall
	barb = { mark = 6, near = 12, tell = 0.2, long = 6, wide = 1.5, life = 2, arm = 0.4, bite = 3, pvpBite = 4 },
	ledger = { within = 8, again = 10 }, -- one foe, in order, inside 8 s; landed once per foe per 10 s
}
SwordPath.N = N

-- the style leans (realm III): free, they follow your stance (DemoConfig.styleOf)
SwordPath.LEANS = {
	blade = { guard = 0.96, text = "Soldier's Guard: your guard takes 4% less strain." },
	noble = { heavy = 1.04, text = "High Guard: your heavies strain 4% more." },
	runaway = { recover = 0.94, text = "Low Guard: your first light after a parry recovers sooner." },
	upstart = { step = 6, text = "Flourish: your step-cut goes 6 studs." },
}

-- the realm a player's sword techniques have reached: the realm on the sword path, else 0
function SwordPath.realm(player: Player?): number
	return if player and player:GetAttribute("Path") == "sword" then player:GetAttribute("Star") or 0 else 0
end

-- this player's lean (realm III up), and its key
function SwordPath.lean(player: Player): (any, string?)
	if SwordPath.realm(player) < 3 then
		return nil, nil
	end
	local key = DemoConfig.styleOf(player.Character or player)
	return SwordPath.LEANS[key], key
end

-- the move a player swings: a clone of def (its graft already in it) with Tempered's form, the lean and Flare Edge's
-- reach. host "light" | "finisher" | "heavy" (nil: a counter); variant 0 finisher, 1 step-cut, 2 shoulder check (the
-- finisher only); sinceParry: s since the parry a first light answers (Low Guard), nil once spent
function SwordPath.move(player: Player, def: any, host: string?, variant: number?, sinceParry: number?): any
	local out = table.clone(def)
	local r = SwordPath.realm(player)
	if r < 2 or not host then
		return out
	end
	local lean = SwordPath.lean(player)
	local light = host == "light" or host == "finisher"
	if light then
		local k = N.recover * (if lean and lean.recover and sinceParry and sinceParry <= N.breath.within then lean.recover else 1)
		out.recover = math.max(def.recover * k, DemoConfig.OPENINGS.minOpen)
	end
	if host == "finisher" and variant == 1 then
		out.damage, out.posture = def.damage * N.step.damage, def.posture * N.step.posture
		out.lunge = if lean and lean.step then lean.step else N.step.move
		out.form = "step"
	elseif host == "finisher" and variant == 2 then
		out.damage, out.posture, out.reach = def.damage * N.check.damage, def.posture * N.check.posture, N.check.reach
		out.lunge, out.knockback, out.anim, out.alts = N.check.move, N.check.knockback, "Bash", nil -- (live onHit reads Bash as heavy)
		out.form = "check"
	end
	if r >= 4 and out.form ~= "check" and (light or host == "heavy") then
		out.reach = def.reach + N.flare.reach
	end
	return out
end

-- how much sooner a light comes after an on-beat Breath: 0.08 s, but in PvP never a windup under 0.25 s
function SwordPath.sooner(def: any, pvp: boolean): number
	return if pvp then math.clamp(def.windup - N.breath.floor, 0, N.breath.sooner) else N.breath.sooner
end

----- The Form Ledger (5.6) -----
SwordPath.LINKS = { "cut", "finish", "step", "check", "heavy", "guard" }
SwordPath.TIMINGS = { "early", "held", "late" }
SwordPath.SPAN = { early = { 0, 0.8 }, held = { 0.8, 1.6 }, late = { 1.6, 2.4 } } -- s since the last link (tune)
SwordPath.DEFAULT = { "cut.early", "check.held", "heavy.late" } -- (a finisher is nearly always turned)
local AFTER_CUT = { finish = true, step = true, check = true }

-- "cut.early" -> "cut", "early" (nil for anything else)
function SwordPath.parse(s: any): (string?, string?)
	if typeof(s) ~= "string" then
		return nil, nil
	end
	local link, timing = string.match(s, "^(%a+)%.(%a+)$")
	if link and table.find(SwordPath.LINKS, link) and SwordPath.SPAN[timing :: string] then
		return link, timing
	end
	return nil, nil
end

-- the timing a gap falls in, or nil (too slow)
function SwordPath.timing(gap: number): string?
	for _, k in SwordPath.TIMINGS do
		local span = SwordPath.SPAN[k]
		if gap >= span[1] and gap < span[2] then
			return k
		end
	end
	return nil
end

-- the link a landed swing makes: a light that is not last, one of the three last lights, or the heavy
function SwordPath.link(host: string?, form: string?): string?
	return if host == "light" then "cut" elseif host == "finisher" then (form or "finish") elseif host == "heavy" then "heavy" else nil
end

-- ok, or false and why: exactly three known links, two different at least, a finisher, step-cut or check right after a
-- cut, and no guard last
function SwordPath.legal(links: any): (boolean, string?)
	if typeof(links) ~= "table" or #links ~= 3 then
		return false, "A chain has three links."
	end
	local seen, kinds, prev = {}, 0, nil
	for i = 1, 3 do
		local link = SwordPath.parse(links[i])
		if not link then
			return false, "Unknown link."
		end
		if AFTER_CUT[link] and prev ~= "cut" then
			return false, "A finisher, step-cut or check needs a cut right before it."
		end
		if not seen[link] then
			seen[link], kinds = true, kinds + 1
		end
		prev = link
	end
	if kinds < 2 then
		return false, "Use two different links at least."
	elseif prev == "guard" then
		return false, "A guard cannot end the chain."
	end
	return true, nil
end

do -- self-check (8.1.1)
	for id, w in DemoConfig.WEAPONS do
		local fin = w.lights and w.lights[#w.lights]
		if fin then -- (damage plus posture never tops the finisher's)
			local whole = fin.damage + fin.posture
			assert(fin.damage * N.step.damage + fin.posture * N.step.posture <= whole + 1e-6, "[SwordPath] step-cut tops the finisher: " .. id)
			assert(fin.damage * N.check.damage + fin.posture * N.check.posture <= whole + 1e-6, "[SwordPath] check tops the finisher: " .. id)
		end
	end
	assert(SwordPath.legal(SwordPath.DEFAULT), "[SwordPath] the default chain is legal")
	assert(not SwordPath.legal({ "cut.early", "cut.held", "cut.late" }) and not SwordPath.legal({ "heavy.early", "check.held", "cut.late" })
		and not SwordPath.legal({ "cut.early", "heavy.held", "guard.late" }) and not SwordPath.legal({ "cut.soon", "heavy.held", "cut.late" })
		and not SwordPath.legal({ "cut.early", "heavy.held" }) and not SwordPath.legal("x"), "[SwordPath] illegal chains refused")
	assert(SwordPath.timing(0.3) == "early" and SwordPath.timing(1) == "held" and SwordPath.timing(2) == "late" and SwordPath.timing(3) == nil, "[SwordPath] timings")
	assert(SwordPath.sooner({ windup = 0.34 }, true) == 0.08 and math.abs(SwordPath.sooner({ windup = 0.26 }, true) - 0.01) < 1e-6 and SwordPath.sooner({ windup = 0.2 }, true) == 0, "[SwordPath] Breath's PvP floor")
	assert(SwordPath.realm(nil) == 0 and SwordPath.link("finisher", "check") == "check" and SwordPath.link(nil) == nil, "[SwordPath] realm and links")
end

return SwordPath
