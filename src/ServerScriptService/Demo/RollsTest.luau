--!nonstrict
-- RollsTest
-- Assert checks for Demo.Rolls and Demo.Line (race_lineage_plan 12.5, R0). Pure: nothing is granted or saved.
--   require(ServerScriptService.Demo.RollsTest).run() -> the report lines (errors on the first failed check)
--   Odds sum to 1 per player in many states; pity never passes its number over 100k spins a layer; roll()
--   matches oddsFor over 200k samples a layer; the Line is in no table; race budgets, trait points, key caps hold.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Rolls = require(ReplicatedStorage.Demo.Rolls)
local Thorn = require(ReplicatedStorage.Demo.Thorn)
local DemoConfig = require(ReplicatedStorage.Demo.DemoConfig)
local Line = require(ServerScriptService.Demo.Line)

local RollsTest = {}

local EPS = 1e-9

local function keys(t)
	local out = {}
	for k in t do
		table.insert(out, k)
	end
	table.sort(out)
	return out
end

local function sum(odds)
	local s = 0
	for _, o in odds do
		s += o.p
	end
	return s
end

-- a random player state for a layer
local function randomState(layer, rng)
	local rows = Rolls.ROWS[layer]
	local state = { pity = {}, allTraits = rng:NextNumber() < 0.5 }
	if layer == "trait" then
		state.owned = {}
		for _ = 1, rng:NextInteger(0, 12) do
			state.owned[rows[rng:NextInteger(1, #rows)].key] = true
		end
	elseif rng:NextNumber() < 0.8 then
		state.wear = rows[rng:NextInteger(1, #rows)].key
	end
	for _, rule in Rolls.PITY[layer] do
		state.pity[rule.counter] = if rng:NextNumber() < 0.3 then rule.by - 1 else rng:NextInteger(0, rule.by - 1)
	end
	return state
end

local function rolls(layer, rng)
	return if layer == "trait" then { rng:NextNumber(), rng:NextNumber(), rng:NextNumber() } else rng:NextNumber()
end

function RollsTest.run()
	local report = {}
	local function say(s)
		table.insert(report, s)
	end

	----- 1. The tables -----
	assert(#Rolls.RACES == 9 and #Rolls.ECHOES == 12 and #Rolls.TRAITS == 28 and #Rolls.MARKS == 16 and #Rolls.GRAFTS == 8, "row counts")
	local want = { race = { 2, 2, 2, 2, 1 }, echo = { 3, 3, 3, 2, 1 }, trait = { 8, 7, 6, 4, 3 } }
	for layer, counts in want do
		local got = { 0, 0, 0, 0, 0 }
		for _, row in Rolls.ROWS[layer] do
			got[Rolls.TIER[row.tier]] += 1
		end
		for i = 1, 5 do
			assert(got[i] == counts[i], layer .. " tier " .. i .. " count " .. got[i])
		end
	end
	for _, layer in Rolls.LAYERS do
		local seen, base = {}, 0
		for _, row in Rolls.ROWS[layer] do
			assert(not seen[row.key], layer .. " repeats " .. row.key)
			seen[row.key] = true
			assert(Rolls.TIER[row.tier], layer .. " " .. row.key .. " has no tier")
			base += Rolls.ODDS[layer][row.tier]
		end
		assert(math.abs(base - 1) < EPS, layer .. " base odds sum " .. base)
	end
	for _, r in Rolls.RACES do
		assert(r.power and r.art and r.counter and r.look and r.fights and r.nature, r.key .. " is missing a field")
	end
	for _, e in Rolls.ECHOES do
		assert(e.stir and e.wake and e.speak and e.counter and e.tell and e.cooldown and e.pvp, e.key .. " is missing a field")
	end
	local arts = {}
	for _, r in Rolls.RACES do
		assert(not arts[r.art], "two races share the Art " .. r.art)
		arts[r.art] = true
	end
	say("tables: 9 races, 12 Echoes, 28 traits, 16 marks, 8 grafts; base odds sum to 1 on every layer")

	-- sprout spots (4.1, 7.1): a race's spot is a way of its own power where Thorn.VARIANTS lists one
	local anyWay, unchecked = {}, {}
	for _, ways in Thorn.VARIANTS do
		for _, w in ways do
			anyWay[w] = true
		end
	end
	for _, r in Rolls.RACES do
		local ways = Thorn.VARIANTS[r.power]
		if ways then
			assert(table.find(ways, r.look.sprout), r.key .. " sprouts from " .. r.look.sprout .. ", not a way of " .. r.power)
		else
			assert(anyWay[r.look.sprout], r.key .. " sprout " .. r.look.sprout)
			table.insert(unchecked, r.power)
		end
		for _, m in Rolls.MARKS do
			assert(anyWay[m.sprout], m.key .. " sprout " .. m.sprout)
			local s = Rolls.sprout(r.key, m.key)
			assert(s == (if ways and table.find(ways, m.sprout) then m.sprout else r.look.sprout), "sprout " .. r.key .. " + " .. m.key)
		end
	end
	say("sprouts: every race spot is a Thorn.VARIANTS way of its power; a Bloodmark's spot shows only where the race power allows it; no VARIANTS row (race spot unchecked) for " .. table.concat(unchecked, ", "))

	-- Echoes (5): never stronger on a player than on a foe, chips stay small, and each twin names both clauses
	for _, e in Rolls.ECHOES do
		for k, v in e.p or {} do
			assert(v < e.n[k], e.key .. " " .. k .. " is not smaller in PvP")
		end
		assert((e.n.chip or 0) <= 4, e.key .. " chip")
		assert(not e.n.share or e.n.share <= 0.5, e.key .. " share")
		-- (5: at most 10% of the host move on a player. Vey sends the foe's own blow back, so its share is not yours)
		assert(e.key == "vey" or ((e.p and e.p.share) or e.n.share or 0) <= 0.1, e.key .. " PvP share")
		local words = e.stir .. e.wake .. e.speak
		assert((e.twin == true) == (string.find(words, "magic", 1, true) ~= nil and string.find(words, "sword", 1, true) ~= nil), e.key .. " twin clauses")
	end
	say("echoes: 12, five twins, PvP numbers never above the PvE ones, no repeated blow above 10% on a player")

	-- Spare Flask: n + 1 flasks at n / (n + 1) each keep total healing the same
	local flask = Rolls.BY.trait.spareflask.mods
	local n = DemoConfig.PLAYER.flasks
	assert(flask.flasks == 1 and math.abs(flask.flaskHeal * (n + 1) - n) < EPS, "Spare Flask heal split")
	say(("Spare Flask: flasks +1, flaskHeal %d/%d; total flask healing unchanged"):format(n, n + 1))

	-- race budgets: +4 / -4 points (4.1)
	for _, r in Rolls.RACES do
		local plus, minus = 0, 0
		for k, v in r.mods do
			local good = if Rolls.LESS_IS_MORE[k] then v < 1 else v > 1
			local pts = Rolls.SITUATIONAL[k] or math.round(math.abs(v - 1) * 100)
			if good then
				plus += pts
			else
				minus += pts
			end
		end
		assert(plus == 4 and minus == 4, r.key .. " budget +" .. plus .. " / -" .. minus)
	end
	say("race budgets: every race is exactly +4 / -4")

	-- Grafts (8.3): every one names its hosts, pays a cost, is never stronger on a player, and stays inside the budget
	for _, g in Rolls.GRAFTS do
		assert(next(g.cost) and #g.hosts > 0 and g.pvp, g.key .. " is missing a field")
		for k, v in g.p or {} do
			assert(v < g.n[k], g.key .. " " .. k .. " is not smaller in PvP")
		end
	end
	local fit, spell = {}, {} -- (the sword hosts, then the magic path's spell hosts: p5_spec 5.8)
	for _, h in Rolls.GRAFT_HOSTS do
		for _, g in Rolls.GRAFTS do
			if Rolls.graftFits(g.key, h.key) then
				table.insert(if h.path == nil then fit else spell, h.key .. ":" .. g.key)
			end
		end
	end
	assert(table.concat(fit, " ") == "light:barb light:sap finisher:barb finisher:snag finisher:bloom heavy:barb heavy:hook heavy:splinter riposte:barb riposte:bloom riposte:rootgrip", "graft hosts: " .. table.concat(fit, " "))
	assert(table.concat(spell, " ") == "mote:snag mote:sap mote:splinter ray:hook ray:bloom ray:splinter", "spell hosts: " .. table.concat(spell, " "))
	local mote = Rolls.GRAFT_HOSTS[#Rolls.GRAFT_HOSTS - 1]
	assert(Rolls.hostOpen(Rolls.GRAFT_HOSTS[1], "sword", 0) and not Rolls.hostOpen(mote, "sword", 8) and not Rolls.hostOpen(mote, "magic", 2) and Rolls.hostOpen(mote, "magic", 3), "hostOpen")
	assert(not Rolls.graftFits("bark", "light") and not Rolls.graftFits("x", "light") and not Rolls.graftFits("barb", "x"), "graft misfits")
	for eye, slots in { [0] = 0, 0, 1, 1, 2, 2, 3, 3, 4 } do
		assert(Rolls.graftAt(Rolls.GRAFT_SLOTS, eye) == slots, "graft slots at Eye " .. eye)
		assert(Rolls.graftAt(Rolls.GRAFT_BUDGET, eye) == (if eye >= 6 then 0.1 elseif eye >= 4 then 0.08 elseif eye >= 2 then 0.06 else 0), "graft budget at Eye " .. eye)
	end
	assert(Rolls.BY.graft.barb.n.share <= Rolls.GRAFT_BUDGET[2], "Barb over the smallest budget")
	local awake = Rolls.graftsAwake({ riposte = "barb", light = "sap" }, 1)
	assert(awake.light == "sap" and not awake.riposte, "grafts past the open slots sleep")
	local host = { windup = 0.5, reach = 8, damage = 100, posture = 40 }
	assert(Rolls.grafted(host, Rolls.BY.graft.barb) == host and Rolls.grafted(host, nil) == host, "an Ember graft leaves the move alone")
	assert(math.abs(Rolls.grafted(host, Rolls.BY.graft.snag).windup - 0.53) < EPS and Rolls.grafted(host, Rolls.BY.graft.hook).reach == 7.5 and math.abs(Rolls.grafted(host, Rolls.BY.graft.sap).damage - 97) < EPS and host.windup == 0.5, "graft costs")
	say("grafts: hosts " .. table.concat(fit, " ") .. "; slots 1/2/3/4 at Eyes II/IV/VI/VIII, budget 6/8/10%; a cost on each; PvP never stronger")

	-- the live pool: the six with nothing to act on yet are out
	local off = { lightsleeper = true, hardknuckles = true, secondwind = true, scorchhabit = true, barkhide = true, bottledember = true }
	for _, t in Rolls.TRAITS do
		assert(t.live == not off[t.key], t.key .. " live flag")
		assert(t.pts >= 2 and t.pts <= 4, t.key .. " points " .. t.pts)
	end
	say("traits: points 2 to 4 each; live = false exactly for " .. table.concat(keys(off), ", "))

	----- 2. Per-player odds in many states -----
	local rng = Random.new(20261202)
	local states = 0
	for _, layer in Rolls.LAYERS do
		for _ = 1, 4000 do
			local state = randomState(layer, rng)
			local odds, g = Rolls.oddsFor(layer, state)
			if #odds > 0 then
				assert(math.abs(sum(odds) - 1) < EPS, layer .. " odds sum " .. sum(odds))
			end
			for _, o in odds do
				assert(o.p > 0, layer .. " zero row " .. o.key)
				assert(o.key ~= state.wear, layer .. " lands on what you wear")
				assert(not (state.owned and state.owned[o.key]), "trait you own in the pool")
				assert(Rolls.BY[layer][o.key].live ~= false or state.allTraits, "a new-key trait in the live pool")
				assert(not g.need or Rolls.TIER[o.tier] == g.need, layer .. " guarantee broken")
			end
			-- a guaranteed spin: 100% that tier, split evenly inside it (race: each race's plain + Lustrous lines)
			if g.need and #odds > 0 then
				local per = {}
				for _, o in odds do
					per[o.key] = (per[o.key] or 0) + o.p
				end
				local first
				for _, p in per do
					first = first or p
					assert(math.abs(p - first) < 1e-9, layer .. " guaranteed spin not split evenly")
				end
			end
			assert(not g.lapsed or (g.moved and not g.need), layer .. " lapse without a move")
			states += 1
		end
		task.wait()
	end
	-- the hand chance: three cards, so the in-hand chances add to 3 when 3 or more traits are left
	for _ = 1, 50 do
		local state = randomState("trait", rng)
		local s = 0
		for _, p in Rolls.handChance(state) do
			s += p
		end
		local left = #(Rolls.oddsFor("trait", { owned = state.owned, allTraits = state.allTraits, noPity = true }))
		assert(math.abs(s - math.min(3, left)) < 1e-6, "hand chance sums to " .. s)
	end
	-- the base odds every page shows (a state with nothing worn, owned or due) add to 1 over the live rows alone
	for _, layer in Rolls.LAYERS do
		local odds = Rolls.oddsFor(layer, {})
		local shown = {}
		for _, o in odds do
			shown[o.key] = true
		end
		for _, row in Rolls.ROWS[layer] do
			assert((shown[row.key] == true) == (row.live ~= false), layer .. " base odds list " .. row.key)
		end
		assert(math.abs(sum(odds) - 1) < EPS, layer .. " live base odds")
	end
	-- one exchange price, so free play reaches every result
	for _, t in Rolls.TIERS do
		assert(Rolls.SHARDS.exchange[t.key] == Rolls.SHARDS.exchange.seed, t.key .. " exchange price")
	end
	-- no free save slots: the slots are sold at a fixed price, never in a random row, and a replaced result is 2 Shards at every tier
	assert(next(Rolls.SEEDBED) == "max" and next(Rolls.SEEDBED, "max") == nil and Rolls.SHARDS.letGo == 2, "free save slots, or the let-go price")
	for _, row in Rolls.PRICES.random do
		assert(not row.slots, row.key .. " sells a slot in a random row")
	end
	-- worked case from 9.2: Ashgraft 17.28% plain, 0.72% Lustrous
	for _, o in Rolls.oddsFor("race", {}) do
		if o.key == "ashgraft" then
			assert(math.abs(o.p - (if o.lustrous then 0.0072 else 0.1728)) < EPS, "Ashgraft lines")
		end
	end
	say(("odds: %d random player states (worn, owned, live pool, pity due) all sum to 1 within 1e-9; no worn, owned or new-key row; a guaranteed spin is 100%% one tier, split evenly; hand chance sums to 3; Ashgraft 17.28%% + 0.72%% Lustrous"):format(states))

	----- 3. Pity over 100k spins a layer -----
	local SPINS = 100000
	for _, layer in { "race", "echo", "trait" } do
		for _, mode in { "open", "heartless" } do
			-- open: the top tier is always there, so the tier itself must land by its number.
			-- heartless: the top tier is empty for this player (worn, or all owned), so the guarantee moves down
			local state = { pity = {}, owned = {}, allTraits = mode == "open" }
			local top = Rolls.ROWS[layer][#Rolls.ROWS[layer]]
			if layer == "trait" and mode == "heartless" then
				for _, row in Rolls.TRAITS do
					state.owned[row.key] = if row.tier == "heart" then true else nil
				end
			end
			local gap, most, moved = {}, {}, 0
			for i = 1, SPINS do
				if layer ~= "trait" then
					state.wear = if mode == "heartless" then top.key else nil
				end
				local _, g = Rolls.oddsFor(layer, state)
				if g.moved then
					moved += 1
				end
				local before = state.pity
				local got = Rolls.roll(layer, state, rolls(layer, rng))
				local rank = Rolls.TIER[got.tier]
				if g.need then -- (a trait hand: the first card carries the guarantee)
					local first = if layer == "trait" then Rolls.TIER[Rolls.BY.trait[got.hand[1]].tier] else rank
					assert(first == g.need, layer .. " guaranteed " .. g.need .. ", landed " .. first)
				end
				state.pity = Rolls.pityStep(layer, state.pity, got.tier)
				for _, rule in Rolls.PITY[layer] do
					local c = state.pity[rule.counter]
					assert(c >= 0 and c < rule.by, layer .. " counter " .. rule.counter .. " = " .. c)
					-- 9.4: a counter resets only when its tier (or better) lands
					assert(c > 0 or rank >= Rolls.TIER[rule.tier], layer .. " counter " .. rule.counter .. " reset with no " .. rule.tier)
					assert(c == 0 or c >= math.min((before[rule.counter] or 0) + 1, rule.by - 1), layer .. " counter " .. rule.counter .. " went down")
					gap[rule.counter] = if rank >= Rolls.TIER[rule.tier] then 0 else (gap[rule.counter] or 0) + 1
					most[rule.counter] = math.max(most[rule.counter] or 0, gap[rule.counter])
					if mode == "open" then
						assert(gap[rule.counter] < rule.by, layer .. " went " .. gap[rule.counter] .. " spins without " .. rule.tier)
					end
				end
				if i % 10000 == 0 then
					task.wait()
				end
			end
			local parts = {}
			for _, rule in Rolls.PITY[layer] do
				table.insert(parts, ("%s by %d: longest dry run %d"):format(rule.tier, rule.by, most[rule.counter]))
			end
			if mode == "heartless" then
				assert(moved > 0, layer .. " guarantee never moved down")
			end
			say(("pity %s (%s, %dk spins): %s%s"):format(layer, mode, SPINS / 1000, table.concat(parts, "; "),
				if mode == "heartless" then (", top tier empty: its counter holds at due and the guarantee moved down one tier on %d spins; no counter reset without its tier"):format(moved) else ""))
		end
	end

	----- 4. roll() against oddsFor over 200k samples a layer -----
	local N = 200000
	local fixed = {
		race = { wear = "hedgekin", pity = {} },
		echo = { wear = "maud", pity = {} },
		mark = { wear = "ashrose" },
		trait = { owned = { deeplungs = true, backbiter = true }, pity = {} },
	}
	for _, layer in Rolls.LAYERS do
		local state = fixed[layer]
		local expect = {}
		if layer == "trait" then
			expect = Rolls.handChance(state)
		else
			for _, o in (Rolls.oddsFor(layer, state)) do
				expect[o.key .. (if o.lustrous then "*" else "")] = o.p
			end
		end
		local seen = {}
		for i = 1, N do
			local got = Rolls.roll(layer, state, rolls(layer, rng))
			if layer == "trait" then
				for _, k in got.hand do
					seen[k] = (seen[k] or 0) + 1
				end
			else
				local k = got.key .. (if got.lustrous then "*" else "")
				seen[k] = (seen[k] or 0) + 1
			end
			if i % 20000 == 0 then
				task.wait()
			end
		end
		local worst = 0
		for k in seen do
			assert(expect[k], layer .. " rolled " .. k .. ", which is not in its odds")
		end
		for k, p in expect do
			local f = (seen[k] or 0) / N
			local tol = 5 * math.sqrt(p * (1 - p) / N) + 1e-4
			assert(math.abs(f - p) <= tol and math.abs(f - p) <= 0.005, ("%s %s: rolled %.4f, odds %.4f"):format(layer, k, f, p))
			worst = math.max(worst, math.abs(f - p))
		end
		say(("roll %s: %dk samples match the odds; worst gap %.4f (limit 0.005 and 5 sigma)"):format(layer, N / 1000, worst))
	end

	----- 5. The Line is in no table -----
	local visited = {}
	local function scan(v, path)
		if type(v) == "string" then
			local s = string.lower(v)
			assert(s ~= Line.KEY and not string.find(s, string.lower(Line.NAME), 1, true) and not string.find(s, "founder", 1, true), "the Line at " .. path)
		elseif type(v) == "number" then
			assert(v ~= Line.USER_ID, "the Line's UserId at " .. path)
		elseif type(v) == "table" and not visited[v] then
			visited[v] = true
			for k, x in v do
				scan(k, path .. "." .. tostring(k))
				scan(x, path .. "." .. tostring(k))
			end
		end
	end
	scan(Rolls, "Rolls")
	for _, layer in Rolls.LAYERS do
		assert(not Rolls.BY[layer][Line.KEY], "the Line is a " .. layer .. " row")
		for _, o in (Rolls.oddsFor(layer, { allTraits = true })) do
			assert(o.key ~= Line.KEY, "the Line in the " .. layer .. " odds")
		end
	end
	local ok, src = pcall(function()
		return ReplicatedStorage.Demo.Rolls.Source
	end)
	if ok then
		assert(not string.find(src, "Demo.Line", 1, true) and not string.find(src, tostring(Line.USER_ID), 1, true), "Rolls reaches for the Line")
	end
	assert(Line.isLine({ UserId = Line.USER_ID }) and not Line.isLine({ UserId = 1 }), "isLine")
	say("the Line: in no Rolls table, row, odds line or string; its UserId appears nowhere in Rolls" .. (if ok then "; Rolls source never names Demo.Line" else "") .. "; isLine checks the UserId")

	----- 6. Trait budget and key caps, brute force (every race x every legal 1 to 3 trait set) -----
	local T = Rolls.TRAITS
	local sets = { {} }
	for a = 1, #T do
		table.insert(sets, { T[a].key })
		for b = a + 1, #T do
			table.insert(sets, { T[a].key, T[b].key })
			for c = b + 1, #T do
				table.insert(sets, { T[a].key, T[b].key, T[c].key })
			end
		end
	end
	local legal, refused, clamped, maxPts, checked = 0, 0, 0, 0, 0
	for _, set in sets do
		local fine = Rolls.legal(set)
		local fam, pts = {}, 0
		local distinct = true
		for _, k in set do
			local t = Rolls.BY.trait[k]
			if fam[t.family] then
				distinct = false
			end
			fam[t.family] = true
			pts += t.pts
		end
		assert(fine == (distinct and pts <= Rolls.TRAIT_CAP), "legal() disagrees on " .. table.concat(set, "+"))
		if not fine then
			refused += 1
			continue
		end
		legal += 1
		maxPts = math.max(maxPts, pts)
		for _, race in Rolls.RACES do
			for _, pvp in { false, true } do
				local m = Rolls.mods(race.key, set, pvp)
				for k, cap in Rolls.KEY_CAPS do
					local v = m[k]
					if v then
						assert(v >= cap[1] - EPS and v <= cap[2] + EPS, ("%s + %s: %s = %s"):format(race.key, table.concat(set, "+"), k, v))
					end
				end
				-- set-case keys: the plain key times every subset of its set cases stays inside the plain cap
				local on = {}
				for k, base in Rolls.ON do
					if m[k] then
						on[base] = on[base] or {}
						table.insert(on[base], m[k])
					end
				end
				for base, vs in on do
					local cap = Rolls.KEY_CAPS[base]
					for mask = 1, 2 ^ #vs - 1 do
						local v = m[base] or 1
						for j, x in vs do
							if bit32.btest(mask, 2 ^ (j - 1)) then
								v *= x
							end
						end
						assert(v >= cap[1] - EPS and v <= cap[2] + EPS, ("%s + %s: %s with its set cases = %s"):format(race.key, table.concat(set, "+"), base, v))
					end
				end
				-- clamp count: how often the raw product would have passed a cap
				local raw = {}
				for k, v in race.mods do
					raw[k] = v
				end
				for _, key in set do
					for k, v in Rolls.BY.trait[key].mods do
						raw[k] = if Rolls.ADD[k] then (raw[k] or 0) + v else (raw[k] or 1) * v
					end
				end
				for k, cap in Rolls.KEY_CAPS do
					if raw[k] and (raw[k] < cap[1] - EPS or raw[k] > cap[2] + EPS) then
						clamped += 1
					end
				end
				for k, base in Rolls.ON do
					local cap = Rolls.KEY_CAPS[base]
					local v = raw[k] and raw[k] * (raw[base] or 1)
					if v and (v < cap[1] - EPS or v > cap[2] + EPS) then
						clamped += 1
					end
				end
				checked += 1
			end
		end
	end
	assert(maxPts <= Rolls.TRAIT_CAP, "a legal set has " .. maxPts .. " points")
	assert(not Rolls.legal({ "deeplungs", "longbreath" }), "two sustain traits allowed")
	assert(not Rolls.legal({ "deeplungs", "thickskin", "quickfeet", "steadygrip" }), "four traits allowed")
	assert(Rolls.slotsAt(0) == 1 and Rolls.slotsAt(3) == 2 and Rolls.slotsAt(6) == 3, "trait slots by Eye")
	-- the worked cases (plain x set case at its cap)
	local m1 = Rolls.mods("roseheir", { "brittlefury" })
	assert(math.abs(m1.postureDamage * m1.staggerPosture - 1.12) < EPS, "Roseheir + Brittle Fury on a staggered foe")
	local m2 = Rolls.mods("glasswood", { "rootboundwill" })
	assert(math.abs(m2.wardGuard * m2.stillGuard - 1.1) < EPS, "Glasswood + Rootbound Will, still in ward")
	local m3 = Rolls.mods("roseheir", { "firstflame" })
	assert(math.abs(m3.staggerPosture * m3.firstFlame - 1.12) < EPS, "Roseheir + First Flame, first hit on a staggered foe")
	assert(math.abs(Rolls.mods("ironbark", { "brittlefury" }).postureDamage - 1.12) < EPS, "Ironbark + Brittle Fury")
	say(("trait budget: %d legal sets (one per family, max %d points, cap %d), %d refused; %d race x set x PvE/PvP builds all inside the key caps, set-case keys (%s) checked with their plain key over every stacking subset (%d raw values clamped); Roseheir+Brittle Fury staggered 1.12, Glasswood+Rootbound still in ward 1.1, Roseheir+First Flame staggered 1.12, Ironbark+Brittle Fury 1.12"):format(
		legal, maxPts, Rolls.TRAIT_CAP, refused, checked, table.concat(keys(Rolls.ON), ", "), clamped))

	----- Asleep inside a Wall (progression_plan 5.1) -----
	local attrs = { InTrial = "thorn.t1", Line = true, Nature = "blade", Weapon = "thornwright" }
	for k in DemoConfig.LINE.MODS do
		attrs["Mod_" .. k] = 7
	end
	local body = { GetAttribute = function(_, k) return attrs[k] end } :: any
	for k, v in DemoConfig.LINE.MODS do
		assert(DemoConfig.LINE.mod(body, k) == v, k .. " is awake in a Wall")
	end
	assert(Thorn.natureOf(body, body).power == 1 and Thorn.raceOf(body) == Thorn.WALL and Line.gate(body) == Thorn.WALL, "Nature, race or Line awake in a Wall")
	local known = 0
	for id, def in Thorn.ABILITIES do
		known += if def.kind ~= "agility" and Thorn.known(id, "blade", Thorn.WALL) then 1 else 0
	end
	assert(known == 1 and Thorn.known(Thorn.WALL_POWER, "blade", Thorn.WALL) and #DemoConfig.knownArts("blade", Thorn.WALL) == 0, "the Wall kit is one power, no Art")
	assert(DemoConfig.weaponOf(body, body) == DemoConfig.WEAPONS.longsword, "a unique blade awake in a Wall")
	assert(Thorn.rowOf(body, Thorn.WALL_POWER).reach == 8, "the Wall's lash outranges its foes")
	attrs.InTrial = nil
	assert(Thorn.rowOf(body, Thorn.WALL_POWER) == Thorn.ABILITIES.thornlash, "the lash is short outside a Wall")
	assert(DemoConfig.LINE.mod(body, "maxHealth") == 7 and Thorn.natureOf(body, body).power == 1.12 and DemoConfig.weaponOf(body, body).damageScale == 1.15, "all awake again outside")
	say("Wall: every Mod_ key, Nature, race, Line, Art and unique blade sleeps under InTrial and wakes without it")

	return report
end

return RollsTest
