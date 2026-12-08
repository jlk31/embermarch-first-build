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
-- (polish 12-08: the techniques' marks are SwordFx's; no neon bricks, no borrowed sounds)
local function fx(): any
	return require(script.Parent:WaitForChild("SwordFx")) :: any
end
local MARKS: { [string]: (Model, string) -> () } = {
	EyeGlow = function(c)
		fx().oathTell(c)
	end,
	Glint = function(c)
		fx().starGlint(c)
	end,
	Drop = function(c)
		fx().starDrop(c)
	end,
	Plant = function(c, _value, key: string?)
		if key == "SW_CourtRaise" then
			fx().courtPlant(c)
		else -- (Rootbreaker's draw: the point set down, a little dust)
			local root = part(c, "HumanoidRootPart")
			if root then
				Kit.puff(root.Position + root.CFrame.LookVector * 1.5 - Vector3.new(0, 2.8, 0), Kit.C.ASH, 4, 0.8)
			end
		end
	end,
	Flourish = function(c)
		fx().flourish(c)
	end,
	Grab = function(c, value)
		local h = hand(c)
		if h then
			Kit.spark(h, Kit.C.BONE, 3, 6, 0.08) -- (the steel catching the light as it leaves the sheath)
		end
		if c ~= player.Character then -- (your own: the Controller sounds it)
			(require(script.Parent.SwordSfx) :: any).others(c, if value == "Sheathe" then "sheathe" else "draw", part(c, "HumanoidRootPart"), 0.8)
		end
	end,
	Footstep = function(c, side)
		local leg = part(c, if side == "L" then "Left Leg" else "Right Leg")
		if leg then
			Kit.puff((leg.CFrame * CFrame.new(0, -1, 0)).Position, Kit.C.ASH, 2, 0.5)
		end
	end,
}
-- a sword track's key in SwordSets.IDS, by its id's digits (nil: not a sword set's)
local KEY: { [string]: string } = {}
for key, id in SwordSets.IDS do
	KEY[id] = key
end
local function keyOf(track: AnimationTrack): string?
	local anim = track.Animation
	return anim and KEY[anim.AnimationId:match("%d+") or ""]
end
local hooked: { [AnimationTrack]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- (polish 12-08) a published track's marker signal fires on EVERY frame of the track (measured: LS_L1's one Hit, 49
-- times from t=0), so each mark is gated to its keyframe's time, read once per anim id from the uploaded sequence
local KSP = game:GetService("KeyframeSequenceProvider")
local TIMES: { [string]: any } = {} -- id -> { [mark]: { {time, value} } }, false while loading
local function timesOf(id: string): any
	if TIMES[id] == nil then
		TIMES[id] = false
		task.spawn(function()
			local ok, seq = pcall(KSP.GetKeyframeSequenceAsync, KSP, "rbxassetid://" .. id)
			local m = {}
			if ok and seq then
				for _, d in seq:GetDescendants() do
					if d:IsA("KeyframeMarker") and d.Parent and d.Parent:IsA("Keyframe") then
						m[d.Name] = m[d.Name] or {}
						table.insert(m[d.Name], { (d.Parent :: Keyframe).Time, d.Value })
					end
				end
				seq:Destroy()
			end
			TIMES[id] = m
		end)
	end
	return TIMES[id]
end
-- (polish 2) each sword anim's marker times, read from the uploaded sources (emb_assets/anims/swords/*.rbxmx, sha1 =
-- uploaded_ids.json): the published copies of the re-made anims come back from KeyframeSequenceProvider with no markers,
-- so the cache read alone fell back to once per play (Kindled twice on a finisher). Regenerate if an anim is re-uploaded.
local MARKS_AT: { [string]: { [string]: { { any } } } } = {
	BF_Draw = { Grab = { { 0.2333, "" } } },
	BF_L3 = { Hit = { { 0.2667, "" } } },
	BF_L3K = { Flourish = { { 0.5667, "" } }, Hit = { { 0.2667, "" } } },
	FW_DodgeCut = { Hit = { { 0.2, "" } } },
	FW_Draw = { Grab = { { 0.2333, "" } } },
	FW_FallStar = { Drop = { { 0.8667, "" } }, Glint = { { 0.6667, "" } }, Hit = { { 1.2, "" } } },
	FW_Heavy = { ChargeLoopEnd = { { 0.2667, "" } }, ChargeLoopStart = { { 0.2, "" } }, Hit = { { 0.3, "" } } },
	FW_L1 = { Hit = { { 0.2, "" } } },
	FW_L2 = { Hit = { { 0.2, "" } } },
	FW_L3 = { Hit = { { 0.2667, "" } } },
	FW_L3K = { Flourish = { { 0.5667, "" } }, Hit = { { 0.2667, "" } } },
	FW_Oath = { EyeGlow = { { 0.2333, "" } }, Hit = { { 0.3667, "" } } },
	FW_Riposte = { Hit = { { 0.3667, "" } } },
	FW_Run = { Footstep = { { 0.0, "R" }, { 0.3333, "L" } } },
	GS_DodgeCut = { Hit = { { 0.4667, "" } } },
	GS_Draw = { Grab = { { 0.2333, "" } } },
	GS_FallStar = { Drop = { { 0.8667, "" } }, Glint = { { 0.6667, "" } }, Hit = { { 1.2, "" } } },
	GS_Heavy = { ChargeLoopEnd = { { 0.7667, "" } }, ChargeLoopStart = { { 0.7, "" } }, Hit = { { 0.9, "" } } },
	GS_L1 = { Hit = { { 0.4667, "" } } },
	GS_L2 = { Hit = { { 0.4667, "" } } },
	GS_L3 = { Hit = { { 0.6, "" } } },
	GS_L3K = { Flourish = { { 1.2, "" } }, Hit = { { 0.6, "" } } },
	GS_Oath = { EyeGlow = { { 0.5667, "" } }, Hit = { { 0.7333, "" } } },
	GS_Riposte = { Hit = { { 0.5333, "" } } },
	GS_Run = { Footstep = { { 0.0, "R" }, { 0.3333, "L" } } },
	LS_DodgeCut = { Hit = { { 0.3333, "" } } },
	LS_Draw = { Grab = { { 0.2333, "" } } },
	LS_FallStar = { Drop = { { 0.8667, "" } }, Glint = { { 0.6667, "" } }, Hit = { { 1.2, "" } } },
	LS_Heavy = { ChargeLoopEnd = { { 0.5, "" } }, ChargeLoopStart = { { 0.4333, "" } }, Hit = { { 0.6, "" } } },
	LS_L1 = { Hit = { { 0.3333, "" } } },
	LS_L2 = { Hit = { { 0.3333, "" } } },
	LS_L3 = { Hit = { { 0.4333, "" } } },
	LS_L3K = { Flourish = { { 0.8667, "" } }, Hit = { { 0.4333, "" } } },
	LS_Oath = { EyeGlow = { { 0.3667, "" } }, Hit = { { 0.5, "" } } },
	LS_Riposte = { Hit = { { 0.4667, "" } } },
	LS_Run = { Footstep = { { 0.0, "R" }, { 0.3333, "L" } } },
	MW_DodgeCut = { Hit = { { 0.3333, "" } } },
	MW_Draw = { Grab = { { 0.2333, "" } } },
	MW_FallStar = { Drop = { { 0.8667, "" } }, Glint = { { 0.6667, "" } }, Hit = { { 1.2, "" } } },
	MW_Heavy = { ChargeLoopEnd = { { 0.5, "" } }, ChargeLoopStart = { { 0.4333, "" } }, Hit = { { 0.6, "" } } },
	MW_L1 = { Hit = { { 0.3333, "" } } },
	MW_L2 = { Hit = { { 0.3333, "" } } },
	MW_L3 = { Hit = { { 0.4333, "" } } },
	MW_L3K = { Flourish = { { 0.8667, "" } }, Hit = { { 0.4333, "" } } },
	MW_Oath = { EyeGlow = { { 0.3667, "" } }, Hit = { { 0.5, "" } } },
	MW_Riposte = { Hit = { { 0.4667, "" } } },
	MW_Run = { Footstep = { { 0.0, "R" }, { 0.3333, "L" } } },
	RB_Draw = { Grab = { { 0.2333, "" } }, Plant = { { 0.6667, "" } } },
	RB_L3 = { Hit = { { 0.6, "" } } },
	RB_L3K = { Flourish = { { 1.2, "" } }, Hit = { { 0.6, "" } } },
	RF_DodgeCut = { Hit = { { 0.4667, "" } } },
	RF_Draw = { Grab = { { 0.2333, "" } } },
	RF_FallStar = { Drop = { { 0.8667, "" } }, Glint = { { 0.6667, "" } }, Hit = { { 1.2, "" } } },
	RF_Heavy = { ChargeLoopEnd = { { 0.7667, "" } }, ChargeLoopStart = { { 0.7, "" } }, Hit = { { 0.9, "" } } },
	RF_L1 = { Hit = { { 0.4667, "" } } },
	RF_L2 = { Hit = { { 0.4667, "" } } },
	RF_L3 = { Hit = { { 0.6, "" } } },
	RF_L3K = { Flourish = { { 1.2, "" } }, Hit = { { 0.6, "" } } },
	RF_Oath = { EyeGlow = { { 0.6, "" } }, Hit = { { 0.7333, "" } } },
	RF_Riposte = { Hit = { { 0.5333, "" } } },
	RF_Run = { Footstep = { { 0.0, "R" }, { 0.3333, "L" } } },
	SR_Counter = { Hit = { { 0.1667, "" } } },
	SR_DodgeCut = { Hit = { { 0.2667, "" } } },
	SR_Draw = { Grab = { { 0.2333, "" } } },
	SR_FallStar = { Drop = { { 0.8667, "" } }, Glint = { { 0.6667, "" } }, Hit = { { 1.2, "" } } },
	SR_L1 = { Hit = { { 0.2667, "" } } },
	SR_L2 = { Hit = { { 0.2333, "" } } },
	SR_L3 = { Hit = { { 0.3333, "" } } },
	SR_L3K = { Flourish = { { 0.7333, "" } }, Hit = { { 0.3333, "" } } },
	SR_Lunge = { ChargeLoopEnd = { { 0.4333, "" } }, ChargeLoopStart = { { 0.3667, "" } }, Hit = { { 0.5, "" } } },
	SR_Oath = { EyeGlow = { { 0.3, "" } }, Hit = { { 0.4333, "" } } },
	SR_Riposte = { Hit = { { 0.4667, "" } } },
	SR_Run = { Footstep = { { 0.0, "R" }, { 0.3333, "L" } } },
	SS_Bash = { Hit = { { 0.4667, "" } } },
	SS_DodgeCut = { Hit = { { 0.3333, "" } } },
	SS_Draw = { Grab = { { 0.2333, "" } } },
	SS_FallStar = { Drop = { { 0.8667, "" } }, Glint = { { 0.6667, "" } }, Hit = { { 1.2, "" } } },
	SS_L1 = { Hit = { { 0.3333, "" } } },
	SS_L2 = { Hit = { { 0.3333, "" } } },
	SS_L3 = { Hit = { { 0.4333, "" } } },
	SS_L3K = { Flourish = { { 0.8667, "" } }, Hit = { { 0.4333, "" } } },
	SS_Oath = { EyeGlow = { { 0.3667, "" } }, Hit = { { 0.5, "" } } },
	SS_Riposte = { Hit = { { 0.4667, "" } } },
	SS_Run = { Footstep = { { 0.0, "R" }, { 0.3333, "L" } } },
	SW_CourtRaise = { Plant = { { 0.8, "" } } },
	TW_Draw = { Grab = { { 0.2333, "" } } },
	TW_L3 = { Hit = { { 0.4333, "" } } },
	TW_L3K = { Flourish = { { 0.8667, "" } }, Hit = { { 0.4333, "" } } },
}
local MARKS_BY_ID: { [string]: any } = {}
for key, id in SwordSets.IDS do
	local m = MARKS_AT[key]
	if m then
		MARKS_BY_ID[id] = m
	end
end
-- calls fn(value) once each time the track passes one of its `mark` keyframes (loops and replays included; a track
-- played backwards, the sheathe, fires as its time comes down past the mark). `strict`: never the fallback (the caller
-- has its own timer). Returns a handle whose Disconnect drops both connections.
local function onMark(track: AnimationTrack, mark: string, fn: (string?) -> (), strict: boolean?)
	local id = track.Animation and track.Animation.AnimationId:match("%d+") or ""
	local prev = -1
	local stopped = track.Stopped:Connect(function() -- (a cut-short swing replayed is a fresh pass, not a loop)
		prev = -1
	end)
	local reached = track:GetMarkerReachedSignal(mark):Connect(function(value)
		local at = track.TimePosition
		local fixed = MARKS_BY_ID[id]
		if fixed and not fixed[mark] then
			return -- (this anim has no such mark)
		end
		local list = if fixed then fixed[mark] else (timesOf(id) or {})[mark]
		if not list then -- shortcut: sequence not loaded yet (or unreadable): once per play; fine once the cache warms
			if not strict and (at < prev or prev < 0) then
				fn(value)
			end
		elseif track.Speed < 0 then
			for _, tv in list do
				if prev >= 0 and at < prev and at <= tv[1] + 0.02 and tv[1] + 0.02 < prev then
					fn(if tv[2] ~= "" then tv[2] else value)
				end
			end
		else
			for _, tv in list do
				local t = tv[1] - 0.02 -- (a fixed engine firing on the frame itself still lands)
				if (prev < t and t <= at) or (at < prev and (t > prev or t <= at)) then
					fn(if tv[2] ~= "" then tv[2] else value)
				end
			end
		end
		prev = at
	end)
	return {
		Disconnect = function()
			stopped:Disconnect()
			reached:Disconnect()
		end,
	}
end
SwordMoves.onMark = onMark
-- (sword final pass) a track's markers on its body's effects; AnimMirror calls this for every other body's sword
-- track too, so the one being struck sees the Oathcut's tell, the Star's glint, the plant and the flourish
function SwordMoves.mark(track: AnimationTrack, character: Model)
	if hooked[track] then
		return
	end
	hooked[track] = true
	local key = keyOf(track)
	local name = track.Animation and track.Animation.Name
	for mark, fn in MARKS do
		onMark(track, mark, function(value)
			if character.Parent then
				fn(character, value, if name == "SW_CourtRaise" or (key and key:find("CourtRaise")) then "SW_CourtRaise" else key)
			end
		end)
	end
	-- the techniques' contacts, on every body: the Kindled finisher (Star 3+), the Oathcut, the Falling Star
	local blow = if key == nil then nil
		elseif key:match("_L3K$") then "kindled"
		elseif key:match("_Oath$") then "oathHit"
		elseif key:match("_FallStar$") then "starHit"
		else nil
	local other = character ~= player.Character
	if blow or other then
		onMark(track, "Hit", function()
			if not character.Parent then
				return
			end
			local owner = Players:GetPlayerFromCharacter(character)
			if blow and not (blow == "kindled" and (not owner or SwordPath.realm(owner) < 3)) then
				fx()[blow](character)
			end
			if other then -- (the blade's trail lights round the contact, the swing sounds: its owner's Controller does both for the whole swing)
				fx().flick(character, blow ~= nil or (key ~= nil and key:match("Heavy") ~= nil));
				(require(script.Parent.SwordSfx) :: any).others(character, if blow then "swing_finisher" elseif key and key:match("Heavy") then "swing_heavy" else "swing_light", part(character, "HumanoidRootPart"), 0.8)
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
