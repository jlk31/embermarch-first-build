--!strict
-- SwordSets (sword rework, 2026-12-07; emb_notes/progression/build/sword_moveset_bible.md)
-- Every sword in the customisation menu plays its own moveset. The server's defs keep their anim names (Light1, GHeavy,
-- TwinCut1 ...), so Combat's name checks and every timing stay as they were (the PvP harness is exact by construction):
-- the client plays the sword's own anims in their place through Anim.alias, the same way the bruiser cuts were.
-- Also here: the published ids of the 108 rework anims (+ GrimEquip, the grimoire draw's arm), the new move numbers
-- (Oathcut, Falling Star, Cinder Court) and the magician's self-defence rules. Shared: client and server read it.
local DemoConfig = require(script.Parent.DemoConfig)

local SwordSets = {}

-- emb_assets/models/progression/swords/uploaded_ids.json (all Approved; 25 re-made in the final pass 12-08, "half": "final";
-- 55 re-made clear of the body in the polish pass 12-08, "half": "polish": no blade through the wielder on any frame)
SwordSets.IDS = {
	BF_Draw = "82036705054629", BF_L3 = "125308145653198", BF_Stance = "92610332850644", FW_Block = "109624264478888",
	FW_DodgeCut = "101488041613066", FW_Draw = "109939213703212", FW_FallStar = "78995109953614",
	FW_Heavy = "84957509169237", FW_L1 = "134294039847955", FW_L2 = "102415302677844", FW_L3 = "98015562773648",
	FW_L3K = "114728129359211", FW_Oath = "73407847079138", FW_Parry = "98301760810232", FW_Riposte = "92794612586197",
	FW_Run = "73764716856206", FW_Stance = "109665992284720", GS_Block = "78631252251188",
	GS_DodgeCut = "92776476503846", GS_Draw = "92564269438996", GS_FallStar = "91732560420048",
	GS_Heavy = "93416652019253", GS_L1 = "77300031095031", GS_L2 = "106216280332775", GS_L3 = "81908564743577",
	GS_L3K = "117398532976208", GS_Oath = "125840532377134", GS_Parry = "96210160646750", GS_Riposte = "126787751860855",
	GS_Run = "117917808167397", GS_Stance = "109866511546059", GrimEquip = "117127263413791",
	LS_Block = "81149746926069", LS_DodgeCut = "127261491618307", LS_Draw = "103240854054594",
	LS_FallStar = "73079985378057", LS_Heavy = "105994878941900", LS_L1 = "115790700624891", LS_L2 = "124406365627483",
	LS_L3 = "122709610719702", LS_L3K = "76407994668500", LS_Oath = "135246850734479", LS_Parry = "97805743424498",
	LS_Riposte = "136437180906135", LS_Run = "72555682514850", LS_Stance = "95238823180598",
	MW_Block = "86867195227794", MW_DodgeCut = "104887556542611", MW_Draw = "116668945400266",
	MW_FallStar = "106983614750809", MW_Heavy = "81378648549020", MW_L1 = "117089052119974", MW_L2 = "118043546325666",
	MW_L3 = "139982897118188", MW_L3K = "118483694142632", MW_Oath = "140442599781358", MW_Parry = "136113896820396",
	MW_Riposte = "125120489156794", MW_Run = "123301039247439", MW_Stance = "114222779581592",
	RB_Draw = "104450283489422", RB_L3 = "139450142635376", RB_Stance = "132767214996419", RF_Block = "122434995519847",
	RF_DodgeCut = "135238513135440", RF_Draw = "137232150391863", RF_FallStar = "87558613554394",
	RF_Heavy = "117371744049282", RF_L1 = "85732941732259", RF_L2 = "89167222090733", RF_L3 = "108887997421540",
	RF_L3K = "73212895256270", RF_Oath = "100613063746849", RF_Parry = "82760477991597", RF_Riposte = "102351812275108",
	RF_Run = "121521167453099", RF_Stance = "106033183403954", SR_Block = "87488845961618",
	SR_Counter = "140083398686497", SR_DodgeCut = "93763175494013", SR_Draw = "129034854277892",
	SR_FallStar = "77332264692939", SR_L1 = "127023026448115", SR_L2 = "78278218869032", SR_L3 = "111176675425045",
	SR_L3K = "129885386820692", SR_Lunge = "98253353608713", SR_Oath = "100491820866768", SR_Riposte = "74865817021784",
	SR_Run = "78154849278306", SR_Stance = "95109909460674", SS_Bash = "86829896684279", SS_Block = "115625431118197",
	SS_DodgeCut = "138174559151385", SS_Draw = "107635798828359", SS_FallStar = "134004464179535",
	SS_L1 = "130074395819878", SS_L2 = "78369512783277", SS_L3 = "126832493257154", SS_L3K = "129974156444636",
	SS_Oath = "124089518294178", SS_Parry = "97379705970273", SS_Riposte = "94030203084876", SS_Run = "70939125790773",
	SS_Stance = "140017927792553", SW_CourtRaise = "114608467720679", TW_Draw = "96116428041462",
	TW_L3 = "120209168403881", TW_Stance = "97039950754064",
	-- (final pass 12-08: the thorn forms' own Kindled finishers)
	BF_L3K = "80689609210129", TW_L3K = "111118518810606", RB_L3K = "116019181732670",
}
-- they join ANIM_IDS (never over a name already there), so Anim.id finds them on every client and in a live server
for name, id in SwordSets.IDS do
	if DemoConfig.ANIM_IDS[name] == nil then
		DemoConfig.ANIM_IDS[name] = id
	end
end

-- the blade (Weapon attribute) -> its set's prefix
SwordSets.PFX = {
	marchwarden = "MW", thornwright = "TW", longsword = "LS", fenwater = "FW", briarfang = "BF",
	redfield = "RF", rootbreaker = "RB", greatsword = "GS", swordshield = "SS", swordrondel = "SR",
}
-- thorn forms: their own Stance, Draw and L3; the rest is their steel twin's (owner call open: full own sets later)
SwordSets.TWIN = { TW = "MW", BF = "FW", RB = "RF" }
-- the moves whose names differ by sword
local HEAVY = { SS = "Bash", SR = "Lunge" }
local PARRY = { SR = "Counter" }

-- the anim key for a sword's move: its own, else its steel twin's; nil when neither was made
function SwordSets.key(pfx: string, move: string): string?
	local own = pfx .. "_" .. move
	if SwordSets.IDS[own] then
		return own
	end
	local twin = SwordSets.TWIN[pfx]
	return if twin and SwordSets.IDS[twin .. "_" .. move] then twin .. "_" .. move else nil
end

-- the sword's own move by the Weapon attribute: SwordSets.move("redfield", "Oath") -> "RF_Oath"
function SwordSets.move(weaponId: string?, move: string): string?
	local pfx = weaponId and SwordSets.PFX[weaponId]
	return pfx and SwordSets.key(pfx, move)
end

-- the alias map for a body holding this blade: old name -> the sword's own anim. stance/run/draw are the names the
-- carriage plays (they differ by style); realm is the sword path's (SwordPath.realm: 0 for a magician)
function SwordSets.alias(weaponId: string?, w: any, stance: string?, run: string?, draw: string?, realm: number): { [string]: string }?
	local pfx = weaponId and SwordSets.PFX[weaponId]
	if not pfx or not w then
		return nil
	end
	local map = {}
	local function put(name: string?, move: string)
		local k = name and SwordSets.key(pfx, move)
		if name and k then
			map[name] = k
		end
	end
	for i, def in w.lights or {} do
		-- (Star 3+: the Kindled finisher, same frames as the L3, a bigger flourish in its recovery)
		local move = if i == #w.lights then (if realm >= 3 then "L3K" else "L3") else "L" .. i
		put(def.anim, move)
		for _, alt in def.alts or {} do
			put(alt, move)
		end
	end
	put(w.heavy and w.heavy.anim, HEAVY[pfx] or "Heavy")
	put(w.riposte and w.riposte.anim, "Riposte")
	put(w.block and w.block.anim, "Block")
	put(w.parryAnim, PARRY[pfx] or "Parry")
	put(w.counter and w.counter.anim, PARRY[pfx] or "Parry")
	put(stance, "Stance")
	put(run, "Run")
	put(draw, "Draw")
	return map
end

-- the names to warm for a held set (Controller.warm: only the held sword's set, the Animator cap is 256)
function SwordSets.names(weaponId: string?): { string }
	local pfx = weaponId and SwordSets.PFX[weaponId]
	local out = {}
	if not pfx then
		return out
	end
	for _, move in { "Stance", "L1", "L2", "L3", "L3K", HEAVY[pfx] or "Heavy", "Riposte", "Block", PARRY[pfx] or "Parry", "DodgeCut", "Run", "Draw", "Oath", "FallStar" } do
		local k = SwordSets.key(pfx, move)
		if k and not table.find(out, k) then
			table.insert(out, k)
		end
	end
	table.insert(out, "SW_CourtRaise")
	return out
end

----- The new moves (bible 4; deliberate additions, owner approval open; the harness fixture is Star 0, so none run there) -----
-- class by the blade's stance
SwordSets.CLASS = { StanceL = "long", StanceSh = "short", StanceG = "great", StanceS = "shield", TwinStance = "rondel" }
-- Oathcut, the 4th chain link (Star 5+): windup, active, recover (s), damage, posture, reach, arc. Never past the finisher
SwordSets.OATH = {
	long = { 0.50, 0.15, 0.70, 30, 24, 8, 90 },
	short = { 0.36, 0.14, 0.50, 17, 14, 7, 80 },
	great = { 0.72, 0.20, 0.90, 50, 40, 10, 100 },
	shield = { 0.50, 0.15, 0.70, 27, 22, 8, 90 },
	rondel = { 0.44, 0.16, 0.60, 27, 18, 8, 120 },
}
-- the light-chain index each new move rides on (the Swing Cmd already carries an index: no new wire)
SwordSets.LINK = { oath = 4, star = 5, court = 6 }
-- Falling Star (Star 8, once per fight): heavy damage x1.2, x1.0 on a player, the heavy's posture; unblockable
SwordSets.STAR = { windup = 1.2, active = 0.2, recover = 1.0, damage = 1.2, pvp = 1 / 1.2, fight = 10 }
-- Cinder Court (Star 7): the blade planted at 0.8 s (f24 of 40), a 10-stud ring for 6 s, 60 s rest; parry window x2 inside
SwordSets.COURT = { windup = 0.8, recover = 0.53, radius = 10, lasts = 6, cooldown = 60, parry = 2 }
-- Star 8: a perfect parry throws back a star-glint cut (no posture)
SwordSets.GLINT = { damage = 6, pvp = 4, from = 8 }
-- the dodge-cut: the first light in the last 40% of a roll or 0.25 s after it plays the sword's DodgeCut (same numbers)
SwordSets.DODGE_CUT = { after = 0.25 }
-- a magician's sword: self-defence only. Parry rest x1.5 and no flurry (bible 5: a shortsword chain is parried every
-- other cut at most, a single parry still works). Riposte off (owner call open: x0.6)
SwordSets.MAGIC = { rest = 1.5, riposte = false }

function SwordSets.magic(player: Player?): boolean
	return player ~= nil and player:GetAttribute("Path") == "magic"
end

local function classOf(w: any): string
	return SwordSets.CLASS[w.stance] or "long"
end

-- the Oathcut's def for this blade (a clone of its finisher: lunge, knockback and look carry over)
function SwordSets.oath(w: any): any
	local n = SwordSets.OATH[classOf(w)]
	local def = table.clone(w.lights[#w.lights])
	def.anim, def.alts = "Oath", nil
	def.windup, def.active, def.recover, def.damage, def.posture, def.reach, def.arc = n[1], n[2], n[3], n[4], n[5], n[6], n[7]
	def.unblockable, def.oath = true, true -- (ignores block; a parry or a roll still answers it)
	return def
end

function SwordSets.star(w: any): any
	local N = SwordSets.STAR
	local def = table.clone(w.heavy)
	def.anim, def.alts, def.charged = "FallStar", nil, nil
	def.windup, def.active, def.recover = N.windup, N.active, N.recover
	def.damage = w.heavy.damage * N.damage
	def.pvpScale = N.pvp
	def.unblockable, def.alone = true, true
	return def
end

function SwordSets.court(): any
	local N = SwordSets.COURT
	-- (no blow: a reach no body is ever inside, so neither the server's step nor a client Hit can land it)
	return { anim = "CourtRaise", windup = N.windup, active = 0.01, recover = N.recover, damage = 0, posture = 0, reach = -10, arc = 0, alone = true, court = true }
end

-- self-check (Studio: require it and call it): every menu blade gets a full set, thorn forms fall back, magic stays plain
function SwordSets.selfCheck(): string
	local W = DemoConfig.WEAPONS
	for id, pfx in SwordSets.PFX do
		local w = W[id]
		assert(w, id)
		local map = SwordSets.alias(id, w, w.stance, w.run or "RunBlade", "DrawBlade", 0) :: any
		assert(map[w.lights[1].anim] == SwordSets.key(pfx, "L1") and map[w.lights[1].anim] ~= nil, id .. " L1")
		assert(map[w.lights[#w.lights].anim] == SwordSets.key(pfx, "L3"), id .. " L3")
		assert(map[w.heavy.anim] and map[w.block.anim] and map[w.riposte.anim] and map[w.parryAnim], id .. " core")
		assert(map[w.stance] and map.DrawBlade, id .. " carriage")
		local hi = SwordSets.alias(id, w, w.stance, nil, nil, 3) :: any
		assert(hi[w.lights[#w.lights].anim] == SwordSets.key(pfx, "L3K"), id .. " L3K")
		local oath = SwordSets.oath(w)
		local fin = w.lights[#w.lights]
		assert(oath.damage <= fin.damage + 1e-6 and oath.posture <= fin.posture + 1e-6, id .. " oath tops its finisher")
		assert(SwordSets.key(pfx, "Oath") and SwordSets.key(pfx, "FallStar"), id .. " tiers")
	end
	assert(SwordSets.key("TW", "L3") == "TW_L3" and SwordSets.key("TW", "Heavy") == "MW_Heavy", "twin fallback")
	assert(DemoConfig.ANIM_IDS.MW_L1 == SwordSets.IDS.MW_L1, "ids joined")
	return "ok"
end

return SwordSets
