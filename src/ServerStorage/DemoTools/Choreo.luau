--!nonstrict
-- Choreo (edit-time tool, pass 8d): the animation script every animation in Embermarch is now made with.
-- It takes poses written as stage directions (AnimBuilder's: arms by where they point, the torso by lean / yaw /
-- roll) or an existing KeyframeSequence, and bakes them frame by frame into a plain KeyframeSequence, so all of
-- this plays in plain Roblox with no runtime (Apex Animator's ideas, by script):
--   curves   every easing (Linear Sine Quad Cubic Quart Quint Expo Circ Back Elastic Bounce Constant; In, Out,
--            InOut) or a cubic bezier { bezier = { x1, y1, x2, y2 } }, per key (Roblox poses only know a few)
--   overlap  joints trail the torso by a few hundredths of a second (head, arms), so a turn carries through
--   settle   the final move overshoots and settles (a Back curve on the last segment)
--   noise    a tremble or a breath on chosen joints (layered sines, seeded by the name; seamless on loops)
--   steps    on twos or threes: held frames, a stop-motion snap
--   layers   additive or override layers over the base: weighted, limited to some joints
--   mirror   left for right: one animation made from another's mirror image
--   plant    every frame the torso rises or sinks so the lower foot stays on the floor
--   markers  named moments { t, "Hit" } and windows { from, to, "Active" } (sent as Active_Begin / _End)
-- HUMAN (pass 9c+, after the user found the folk robotic): what every animation gets unless it says
-- `human = false` (the cinematics timed to a clock: the fall of the house, the gate, the deathbed):
--   breath   a loop's torso rises and falls and leans a hair at about sixteen breaths a minute, the head
--            drifting slowly, the hips shifting their weight over a long loop (seeded by the name; whole
--            cycles over the loop, so it joins up). Only on the joints the animation moves.
--   stagger  the head and the arms reach every key a few hundredths after the torso (H 0.06, LA 0.04,
--            RA 0.02): nothing lands all at once. A one-shot catches up over its last fifth of a second.
--   noise    a loop with none of its own gets a little: the head's wander, the arms' unrest.
--   settle   a one-shot that doesn't say otherwise overshoots its last move and settles.
-- Where the defs live: AnimBuilder.A (the old set: re-baked through Choreo with OLD_OVERLAP), ChoreoSet (the new
-- set: the thorn's casts, agility, the body's own idle / jump / fall / land / climb / sit), and any old
-- KeyframeSequence without a def (imported as it is, then given the same overlap).
--   Choreo.bake(name) -> KeyframeSequence        Choreo.bakeAll() -> names (into ReplicatedStorage.Demo.Animations)
--   Choreo.import(kfs) -> def                     Choreo.fromJSON(text) -> def (the R6 Lazy Animator's answer)
--   Choreo.preview(def or name, rig, seconds)     plays it on a rig in Edit mode (Motor6D.Transform)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local AnimBuilder = require(script.Parent.AnimBuilder)
local Choreo = {}

local LIMBS = { "T", "H", "RA", "LA", "RL", "LL" }
local PART = { T = "Torso", H = "Head", RA = "Right Arm", LA = "Left Arm", RL = "Right Leg", LL = "Left Leg" }
local LIMB_OF = { Torso = "T", Head = "H", ["Right Arm"] = "RA", ["Left Arm"] = "LA", ["Right Leg"] = "RL", ["Left Leg"] = "LL" }
local SWAP = { RA = "LA", LA = "RA", RL = "LL", LL = "RL", T = "T", H = "H" }
local J = AnimBuilder.JOINTS -- { part = { p = parent, c0, c1 } }, the standard R6 joints

-- the old set's follow-through: the head and the free arm trail the torso a little
Choreo.OLD_OVERLAP = { H = { lag = 0.05, w = 0.55 }, LA = { lag = 0.04, w = 0.35 }, RA = { lag = 0.03, w = 0.2 } }

----- Curves -----
local pi = math.pi
local function power(n)
	return {
		In = function(a)
			return a ^ n
		end,
		Out = function(a)
			return 1 - (1 - a) ^ n
		end,
		InOut = function(a)
			return if a < 0.5 then 2 ^ (n - 1) * a ^ n else 1 - (-2 * a + 2) ^ n / 2
		end,
	}
end
local function bounceOut(a)
	local n, d = 7.5625, 2.75
	if a < 1 / d then
		return n * a * a
	elseif a < 2 / d then
		a -= 1.5 / d
		return n * a * a + 0.75
	elseif a < 2.5 / d then
		a -= 2.25 / d
		return n * a * a + 0.9375
	end
	a -= 2.625 / d
	return n * a * a + 0.984375
end
local C1, C2, C3, C4 = 1.70158, 1.70158 * 1.525, 2.70158, (2 * pi) / 3
local CURVES = {
	Linear = { In = function(a) return a end, Out = function(a) return a end, InOut = function(a) return a end },
	Constant = { In = function(a) return if a >= 1 then 1 else 0 end, Out = function(a) return if a >= 1 then 1 else 0 end, InOut = function(a) return if a >= 1 then 1 else 0 end },
	Sine = {
		In = function(a) return 1 - math.cos(a * pi / 2) end,
		Out = function(a) return math.sin(a * pi / 2) end,
		InOut = function(a) return -(math.cos(pi * a) - 1) / 2 end,
	},
	Quad = power(2), Cubic = power(3), Quart = power(4), Quint = power(5),
	Expo = {
		In = function(a) return if a <= 0 then 0 else 2 ^ (10 * a - 10) end,
		Out = function(a) return if a >= 1 then 1 else 1 - 2 ^ (-10 * a) end,
		InOut = function(a)
			if a <= 0 or a >= 1 then
				return a
			end
			return if a < 0.5 then 2 ^ (20 * a - 10) / 2 else (2 - 2 ^ (-20 * a + 10)) / 2
		end,
	},
	Circ = {
		In = function(a) return 1 - math.sqrt(1 - a * a) end,
		Out = function(a) return math.sqrt(1 - (a - 1) ^ 2) end,
		InOut = function(a)
			return if a < 0.5 then (1 - math.sqrt(1 - (2 * a) ^ 2)) / 2 else (math.sqrt(1 - (-2 * a + 2) ^ 2) + 1) / 2
		end,
	},
	Back = {
		In = function(a) return C3 * a ^ 3 - C1 * a * a end,
		Out = function(a) return 1 + C3 * (a - 1) ^ 3 + C1 * (a - 1) ^ 2 end,
		InOut = function(a)
			return if a < 0.5 then ((2 * a) ^ 2 * ((C2 + 1) * 2 * a - C2)) / 2 else ((2 * a - 2) ^ 2 * ((C2 + 1) * (a * 2 - 2) + C2) + 2) / 2
		end,
	},
	Elastic = {
		In = function(a)
			if a <= 0 or a >= 1 then
				return a
			end
			return -(2 ^ (10 * a - 10)) * math.sin((a * 10 - 10.75) * C4)
		end,
		Out = function(a)
			if a <= 0 or a >= 1 then
				return a
			end
			return 2 ^ (-10 * a) * math.sin((a * 10 - 0.75) * C4) + 1
		end,
		InOut = function(a)
			if a <= 0 or a >= 1 then
				return a
			end
			local c5 = (2 * pi) / 4.5
			return if a < 0.5 then -(2 ^ (20 * a - 10) * math.sin((20 * a - 11.125) * c5)) / 2 else (2 ^ (-20 * a + 10) * math.sin((20 * a - 11.125) * c5)) / 2 + 1
		end,
	},
	Bounce = {
		In = function(a) return 1 - bounceOut(1 - a) end,
		Out = bounceOut,
		InOut = function(a) return if a < 0.5 then (1 - bounceOut(1 - 2 * a)) / 2 else (1 + bounceOut(2 * a - 1)) / 2 end,
	},
}
CURVES.CubicV2 = CURVES.Cubic
Choreo.CURVES = CURVES

local function bezier(x1, y1, x2, y2)
	-- (solve x(s) = a by Newton, then y(s): the usual CSS cubic-bezier)
	return function(a)
		local s = a
		for _ = 1, 8 do
			local x = 3 * (1 - s) ^ 2 * s * x1 + 3 * (1 - s) * s * s * x2 + s ^ 3 - a
			local dx = 3 * (1 - s) ^ 2 * x1 + 6 * (1 - s) * s * (x2 - x1) + 3 * s * s * (1 - x2)
			if math.abs(dx) < 1e-6 then
				break
			end
			s = math.clamp(s - x / dx, 0, 1)
		end
		return 3 * (1 - s) ^ 2 * s * y1 + 3 * (1 - s) * s * s * y2 + s ^ 3
	end
end

-- ease as AnimBuilder writes it ({ "Quad", "Out" }), a name, or { bezier = {...} } -> f(0..1)
function Choreo.curve(ease): (number) -> number
	if ease == nil then
		return CURVES.Linear.In
	end
	if type(ease) == "string" then
		ease = { ease, "InOut" }
	end
	if ease.bezier then
		return bezier(table.unpack(ease.bezier))
	end
	local set = CURVES[ease[1] or "Linear"] or CURVES.Linear
	return set[ease[2] or "In"] or set.In
end

----- Rotations: slerp that also carries on past 1 (a Back or Elastic overshoot) -----
local function blend(a: CFrame, b: CFrame, k: number): CFrame
	if k == 0 then
		return a
	elseif k == 1 then
		return b
	end
	local rel = a:ToObjectSpace(b)
	local axis, angle = rel:ToAxisAngle()
	local turn = if math.abs(angle) > 1e-6 and axis.Magnitude > 0.5 then CFrame.fromAxisAngle(axis, angle * k) else CFrame.identity
	return CFrame.new(a.Position:Lerp(b.Position, k)) * a.Rotation * turn
end
Choreo.blend = blend

----- From stage directions to joint transforms -----
-- part frames relative to the root, from joint transforms (for planting, mirroring, overlap)
local function partFrames(tf: { [string]: CFrame }): { [string]: CFrame }
	local frames = { HumanoidRootPart = CFrame.identity }
	for _, limb in LIMBS do
		local part = PART[limb]
		local j = J[part]
		frames[part] = frames[j.p] * j.c0 * (tf[limb] or CFrame.identity) * j.c1:Inverse()
	end
	return frames
end
-- and back: a joint's transform that puts its part at `frame` under its parent at `parent`
local function transformFor(limb: string, parent: CFrame, frame: CFrame): CFrame
	local j = J[PART[limb]]
	return j.c0:Inverse() * parent:Inverse() * frame * j.c1
end

-- how far the torso must drop (or rise) for the lower foot to stand on the floor 3 studs under the root
local function footDrop(tf): number
	local frames = partFrames(tf)
	local lowest = math.huge
	for _, leg in { "Left Leg", "Right Leg" } do
		for _, x in { -0.5, 0.5 } do
			for _, z in { -0.5, 0.5 } do
				lowest = math.min(lowest, (frames[leg] * Vector3.new(x, -1, z)).Y)
			end
		end
	end
	return -3 - lowest
end
local function shiftTorso(tf, dy: number)
	local j = J.Torso
	tf.T = j.c0:Inverse() * CFrame.new(0, dy, 0) * j.c0 * (tf.T or CFrame.identity)
end

-- a def's keys (stage directions, AnimBuilder's way: a limb left out of a key holds where it was) -> per-joint
-- tracks of { t, cf, curve }; `used` = the joints it moves
local function tracksOfKeys(keys)
	local used = {}
	for _, key in keys do
		for _, limb in LIMBS do
			if key[limb] then
				used[limb] = true
			end
		end
		if key.ground then
			used.T = true
		end
	end
	local tracks = {}
	for limb in used do
		tracks[limb] = {}
	end
	local last = {}
	for _, key in keys do
		local tf = {}
		for limb in used do
			local p = key[limb] or last[limb] or {}
			last[limb] = p
			if limb == "T" and key.ground then
				p = table.clone(p)
				p.y = 0
			end
			tf[limb] = AnimBuilder.transform(limb, p)
		end
		if key.ground then
			shiftTorso(tf, footDrop(tf))
		end
		local curve = key.curve or key.ease
		for limb in used do
			table.insert(tracks[limb], { t = key.t, cf = tf[limb], curve = Choreo.curve(curve) })
		end
	end
	return tracks, used
end

-- sample one joint's track at time t
local function sample(track, t: number): CFrame
	local n = #track
	if t <= track[1].t then
		return track[1].cf
	end
	if t >= track[n].t then
		return track[n].cf
	end
	for i = 1, n - 1 do
		local a, b = track[i], track[i + 1]
		if t < b.t then
			local span = b.t - a.t
			if span <= 1e-6 then
				return b.cf
			end
			return blend(a.cf, b.cf, a.curve((t - a.t) / span))
		end
	end
	return track[n].cf
end

----- Mirror -----
local function mirrorFrame(f: CFrame): CFrame
	local p = f.Position
	local rx, ry, rz = f.RightVector, f.UpVector, -f.LookVector
	return CFrame.fromMatrix(Vector3.new(-p.X, p.Y, p.Z), Vector3.new(rx.X, -rx.Y, -rx.Z), Vector3.new(-ry.X, ry.Y, ry.Z), Vector3.new(-rz.X, rz.Y, rz.Z))
end
local function mirrorPose(tf)
	local frames = partFrames(tf)
	local m = { HumanoidRootPart = CFrame.identity }
	for _, limb in LIMBS do
		m[PART[SWAP[limb]]] = mirrorFrame(frames[PART[limb]])
	end
	local out = {}
	for _, limb in LIMBS do
		local part = PART[limb]
		out[limb] = transformFor(limb, m[J[part].p], m[part])
	end
	return out
end

----- A def -> its tracks, ready to bake -----
local DEFS = {} -- name -> def (the old set, the new set, imports)
Choreo.DEFS = DEFS

local function tracksOf(def)
	if def.tracks then
		return def.tracks, def.used
	end
	if def.mirror then
		local src = DEFS[def.mirror]
		assert(src, "mirror of an unknown animation: " .. tostring(def.mirror))
		local tracks, used = tracksOf(src)
		local out, outUsed = {}, {}
		for limb in used do
			outUsed[SWAP[limb]] = true
		end
		-- (mirror every key time of every joint together)
		local times = {}
		for _, tr in tracks do
			for _, k in tr do
				times[k.t] = k.curve
			end
		end
		local list = {}
		for t, curve in times do
			table.insert(list, { t = t, curve = curve })
		end
		table.sort(list, function(a, b)
			return a.t < b.t
		end)
		for limb in outUsed do
			out[limb] = {}
		end
		for _, k in list do
			local tf = {}
			for limb, tr in tracks do
				tf[limb] = sample(tr, k.t)
			end
			local m = mirrorPose(tf)
			for limb in outUsed do
				table.insert(out[limb], { t = k.t, cf = m[limb], curve = k.curve })
			end
		end
		return out, outUsed
	end
	return tracksOfKeys(def.keys)
end

local function lengthOf(tracks): number
	local L = 0
	for _, tr in tracks do
		L = math.max(L, tr[#tr].t)
	end
	return L
end

-- layered sines, the same every bake of a name; whole cycles over a loop so it joins up
local function noiseOf(name: string, limb: string, spec, L: number, loop: boolean)
	local rng = Random.new(#name * 131 + string.byte(limb, 1) * 17 + (string.byte(limb, 2) or 0))
	local f = spec.freq or 0.5
	local parts = {}
	for axis = 1, 3 do
		parts[axis] = {}
		for k = 1, 2 do
			local freq = f * (if k == 1 then 1 else 2.3)
			if loop and L > 0 then
				freq = math.max(1, math.floor(freq * L + 0.5)) / L
			end
			parts[axis][k] = { freq = freq, phase = rng:NextNumber(0, 2 * pi), amp = if k == 1 then 1 else 0.45 }
		end
	end
	local amp = spec.amp or 1
	local axes = spec.axes or { 1, 1, 1 }
	return function(t: number): CFrame
		local r = {}
		for axis = 1, 3 do
			local s = 0
			for _, p in parts[axis] do
				s += p.amp * math.sin(2 * pi * p.freq * t + p.phase)
			end
			r[axis] = math.rad(amp * axes[axis] * s / 1.45)
		end
		return CFrame.Angles(r[1], r[2], r[3])
	end
end

-- the breath of a loop (or a long one-shot): seeded by the name; whole cycles over a loop
local function breathOf(name: string, L: number, loop: boolean)
	local rng = Random.new(#name * 977 + (string.byte(name, 1) or 0) * 31 + (string.byte(name, -1) or 0))
	local function cycles(freq: number): number
		if loop and L > 0 then
			return math.max(1, math.floor(freq * L + 0.5)) / L
		end
		return freq
	end
	local breath = { freq = cycles(0.27), phase = rng:NextNumber(0, 2 * pi) }
	local shift = { freq = cycles(0.07), phase = rng:NextNumber(0, 2 * pi) }
	local look = { freq = cycles(0.11), phase = rng:NextNumber(0, 2 * pi), freq2 = cycles(0.045), phase2 = rng:NextNumber(0, 2 * pi) }
	-- (a short loop, a walk's cycle, can't hold a slow breath or a weight shift: they're faded by its length)
	local quick = if loop then math.clamp(L / 2.2, 0, 1) else 1
	local slow = if loop then math.clamp(L / 8, 0, 1) else 1
	return function(t: number)
		local b = math.sin(2 * pi * breath.freq * t + breath.phase)
		local s = math.sin(2 * pi * shift.freq * t + shift.phase)
		local ly = math.sin(2 * pi * look.freq * t + look.phase) * 0.7 + math.sin(2 * pi * look.freq2 * t + look.phase2) * 0.5
		local lx = math.sin(2 * pi * look.freq * 0.8 * t + look.phase2) * 0.6
		return {
			dy = 0.028 * b * quick, -- (the chest rises)
			lean = -0.55 * b * quick, -- (and the back straightens a hair with it)
			roll = 1.3 * s * slow, -- (the weight goes from one hip to the other)
			headX = (1.6 * lx + 0.5 * b) * quick,
			headY = 3.5 * ly * slow,
			arm = 0.8 * b * quick, -- (the shoulders ride the breath: the arms swing out a hair)
		}
	end
end

-- the pose of every used joint at time t, with every modifier applied
local function poseAt(name: string, def, tracks, used, L: number, t: number, extras)
	local loop = def.loop == true
	local function wrap(x)
		if loop and L > 0 then
			return x % L
		end
		return math.clamp(x, 0, L)
	end
	local tf = {}
	for limb in used do
		-- (stagger: this joint is a little behind the torso; a one-shot's limbs catch up over its last 0.2 s)
		local lag = extras.stagger and extras.stagger[limb] or 0
		if lag > 0 and not loop then
			lag *= math.clamp((L - t) / 0.2, 0, 1)
		end
		tf[limb] = sample(tracks[limb], if lag > 0 then wrap(t - lag) else t)
	end
	-- layers: added to (or laid over) the base, weighted, on their own joints
	for _, layer in extras.layers do
		for limb, tr in layer.tracks do
			if tf[limb] and (not layer.mask or layer.mask[limb]) then
				local v = sample(tr, wrap(t))
				if layer.mode == "over" then
					tf[limb] = blend(tf[limb], v, layer.weight)
				else
					tf[limb] = tf[limb] * blend(CFrame.identity, v, layer.weight)
				end
			end
		end
	end
	-- noise
	for limb, fn in extras.noise do
		if tf[limb] then
			tf[limb] = tf[limb] * fn(t)
		end
	end
	-- overlap: the joint keeps the turn the torso had `lag` seconds ago, by w
	if used.T and extras.overlap then
		local tc0 = J.Torso.c0
		local now = (tc0 * tf.T).Rotation
		for limb, o in extras.overlap do
			if tf[limb] and limb ~= "T" then
				local before = (tc0 * sample(tracks.T, wrap(t - o.lag))).Rotation
				local delta = blend(CFrame.identity, now:Inverse() * before, o.w)
				local c0 = J[PART[limb]].c0.Rotation
				tf[limb] = (c0:Inverse() * delta * c0) * tf[limb]
			end
		end
	end
	-- breath: the body is never still
	if extras.breath then
		local b = extras.breath(t)
		local k = extras.breathWeight or 1
		if tf.T then
			tf.T = tf.T * AnimBuilder.transform("T", { lean = b.lean * k, roll = b.roll * k })
			shiftTorso(tf, b.dy * k)
		end
		if tf.H then
			tf.H = tf.H * AnimBuilder.transform("H", { x = b.headX * k, y = b.headY * k })
		end
		if tf.RA then
			tf.RA = tf.RA * AnimBuilder.transform("RA", { z = -b.arm * k })
		end
		if tf.LA then
			tf.LA = tf.LA * AnimBuilder.transform("LA", { z = b.arm * k })
		end
	end
	-- plant the lower foot
	if def.plant and used.T then
		local full = table.clone(tf)
		shiftTorso(full, footDrop(full))
		tf.T = full.T
	end
	return tf
end

----- HUMAN: the defaults every animation gets -----
-- (the cinematics on a clock, and anything that says `human = false`, are left as written)
local CLOCKED = { "Fall", "Gate", "Heir", "Effigy", "Ditch", "Annex", "Painter", "Awaken", "Rise", "Hood", "Blink", "Death", "Stabbed", "Headless" }
Choreo.STAGGER = { H = 0.06, LA = 0.04, RA = 0.02 }
Choreo.LOOP_NOISE = { H = { amp = 1.1, freq = 0.13 }, RA = { amp = 0.7, freq = 0.21 }, LA = { amp = 0.7, freq = 0.19 }, T = { amp = 0.3, freq = 0.17, axes = { 1, 0.5, 1 } } }
function Choreo.isClocked(name: string): boolean
	for _, p in CLOCKED do
		if string.sub(name, 1, #p) == p then
			return true
		end
	end
	return false
end
function Choreo.humanize(name: string, def)
	if def.human == false or Choreo.isClocked(name) then
		return def
	end
	local d = table.clone(def)
	d.human = true
	if d.stagger == nil then
		d.stagger = Choreo.STAGGER
	end
	if d.loop then
		if d.breath == nil then
			d.breath = true
		end
		local noise = table.clone(d.noise or {})
		for limb, spec in Choreo.LOOP_NOISE do
			if noise[limb] == nil then
				noise[limb] = spec
			end
		end
		d.noise = noise
	elseif d.settle == nil then
		d.settle = true
	end
	return d
end

----- Baking -----
local function makePose(name: string, cf: CFrame, weight: number?): Pose
	local pose = Instance.new("Pose")
	pose.Name = name
	pose.CFrame = cf
	pose.EasingStyle = Enum.PoseEasingStyle.Linear
	pose.EasingDirection = Enum.PoseEasingDirection.In
	if weight then
		pose.Weight = weight
	end
	return pose
end

function Choreo.bakeDef(name: string, def): KeyframeSequence
	local tracks, used = tracksOf(def)
	local L = lengthOf(tracks)
	local extras = { layers = {}, noise = {}, overlap = def.overlap, stagger = def.stagger }
	if def.breath then
		extras.breath = breathOf(name, L, def.loop == true)
		extras.breathWeight = if type(def.breath) == "number" then def.breath else 1
	end
	for _, layer in def.layers or {} do
		local lt = tracksOfKeys(layer.keys)
		local mask = nil
		if layer.mask then
			mask = {}
			for _, limb in layer.mask do
				mask[limb] = true
			end
		end
		table.insert(extras.layers, { tracks = lt, mode = layer.mode or "add", weight = layer.weight or 1, mask = mask })
	end
	for limb, spec in def.noise or {} do
		if used[limb] then
			extras.noise[limb] = noiseOf(name, limb, spec, L, def.loop == true)
		end
	end
	-- (settle: the last segment of every joint overshoots and comes back)
	if def.settle then
		for _, tr in tracks do
			if #tr >= 2 then
				tr[#tr - 1].curve = CURVES.Back.Out
			end
		end
	end
	local fps = def.fps or (if L <= 1.5 then 60 else 30)
	local steps = def.steps or 1
	local seq = Instance.new("KeyframeSequence")
	seq.Name = name
	seq.Loop = def.loop == true
	seq.Priority = (Enum.AnimationPriority :: any)[def.priority or "Action"]
	local n = math.max(1, math.floor(L * fps + 0.5))
	local frames = {}
	for i = 0, n do
		local t = if i == n then L else i / fps
		local at = t
		if steps > 1 and i < n then
			at = math.floor(i / steps) * steps / fps
		end
		local tf = poseAt(name, def, tracks, used, L, at, extras)
		local frame = Instance.new("Keyframe")
		frame.Time = t
		local root = makePose("HumanoidRootPart", CFrame.identity, 0)
		root.Parent = frame
		local torso = makePose("Torso", tf.T or CFrame.identity, if used.T then nil else 0)
		torso.Parent = root
		for _, limb in LIMBS do
			if limb ~= "T" and used[limb] then
				makePose(PART[limb], tf[limb], nil).Parent = torso
			end
		end
		frame.Parent = seq
		frames[i] = frame
	end
	-- markers on the frame nearest their moment
	local function mark(t: number, markerName: string, value: string?)
		local i = math.clamp(math.floor(t * fps + 0.5), 0, n)
		local m = Instance.new("KeyframeMarker")
		m.Name = markerName
		m.Value = value or ""
		frames[i]:AddMarker(m)
	end
	for _, m in def.markers or {} do
		mark(m[1] or m.t, m[2] or m.name, m[3] or m.value)
	end
	for _, w in def.windows or {} do
		mark(w[1], w[3] .. "_Begin", w[4])
		mark(w[2], w[3] .. "_End", w[4])
	end
	return seq
end

----- Old KeyframeSequences as defs -----
local STYLE = {
	[Enum.PoseEasingStyle.Linear] = "Linear", [Enum.PoseEasingStyle.Constant] = "Constant", [Enum.PoseEasingStyle.Cubic] = "Cubic",
	[Enum.PoseEasingStyle.CubicV2] = "Cubic", [Enum.PoseEasingStyle.Elastic] = "Elastic", [Enum.PoseEasingStyle.Bounce] = "Bounce",
}
function Choreo.import(kfs: KeyframeSequence)
	local frames = kfs:GetKeyframes()
	table.sort(frames, function(a, b)
		return a.Time < b.Time
	end)
	local tracks, used = {}, {}
	local markers = {}
	for _, frame in frames do
		for _, pose in frame:GetDescendants() do
			if pose:IsA("Pose") then
				local limb = LIMB_OF[pose.Name]
				if limb and pose.Weight > 0 then
					used[limb] = true
					tracks[limb] = tracks[limb] or {}
					local style = STYLE[pose.EasingStyle] or "Linear"
					local dir = pose.EasingDirection.Name
					if pose.EasingStyle == Enum.PoseEasingStyle.Cubic then
						dir = if dir == "In" then "Out" elseif dir == "Out" then "In" else dir -- (the old Cubic ran backwards)
					end
					table.insert(tracks[limb], { t = frame.Time, cf = pose.CFrame, curve = Choreo.curve({ style, dir }) })
				end
			end
		end
		for _, m in frame:GetMarkers() do
			table.insert(markers, { frame.Time, m.Name, m.Value })
		end
	end
	return { tracks = tracks, used = used, loop = kfs.Loop, priority = kfs.Priority.Name, markers = markers, imported = true }
end

----- Every animation -----
function Choreo.collect()
	table.clear(DEFS)
	for name, def in AnimBuilder.A do
		local d = table.clone(def)
		d.overlap = d.overlap or Choreo.OLD_OVERLAP
		DEFS[name] = d
	end
	-- (the ones with no def left: taken from the sequences that were baked before Choreo, kept in the backup)
	local backup = ServerStorage:FindFirstChild("Backup_Pass8")
	local before = backup and backup:FindFirstChild("Animations_before8d") or ReplicatedStorage.Demo:FindFirstChild("Animations")
	if before then
		for _, kfs in before:GetChildren() do
			if kfs:IsA("KeyframeSequence") and not DEFS[kfs.Name] then
				local d = Choreo.import(kfs)
				d.overlap = Choreo.OLD_OVERLAP
				DEFS[kfs.Name] = d
			end
		end
	end
	for _, setName in { "ChoreoSet", "ChoreoFolk" } do
		local set = script.Parent:FindFirstChild(setName)
		if set then
			-- (a fresh copy each time: Studio keeps the first require of a module, edits and all)
			local fresh = set:Clone()
			fresh.Parent = set.Parent
			local ok, defs = pcall(require, fresh)
			fresh:Destroy()
			assert(ok, defs)
			for name, def in defs do
				DEFS[name] = def
			end
		end
	end
	-- (and what the R6 Lazy Animator plugin imported: its JSON kept as StringValues)
	local imports = script.Parent:FindFirstChild("ChoreoImports")
	for _, v in if imports then imports:GetChildren() else {} do
		if v:IsA("StringValue") then
			local ok, def = pcall(Choreo.fromJSON, v.Value)
			if ok then
				DEFS[v.Name] = def
			else
				warn("[Choreo] import " .. v.Name .. ": " .. tostring(def))
			end
		end
	end
	-- (and every one of them breathes, staggers and settles, unless it says not to)
	for name, def in DEFS do
		DEFS[name] = Choreo.humanize(name, def)
	end
	return DEFS
end

function Choreo.bake(name: string): KeyframeSequence
	if not DEFS[name] then
		Choreo.collect()
	end
	return Choreo.bakeDef(name, DEFS[name])
end

-- every animation into ReplicatedStorage.Demo.Animations (`only` = a list of names, or every one)
function Choreo.bakeAll(only: { string }?): { string }
	local demo = ReplicatedStorage.Demo
	local folder = demo:FindFirstChild("Animations")
	local backup = ServerStorage:FindFirstChild("Backup_Pass8") or Instance.new("Folder", ServerStorage)
	backup.Name = "Backup_Pass8"
	if folder and not backup:FindFirstChild("Animations_before8d") then
		local copy = folder:Clone()
		copy.Name = "Animations_before8d"
		copy.Parent = backup
	end
	Choreo.collect()
	local names = {}
	if only then
		names = table.clone(only)
	else
		for name in DEFS do
			table.insert(names, name)
		end
	end
	table.sort(names)
	local failed = {}
	for i, name in names do
		local ok, seq = pcall(Choreo.bakeDef, name, DEFS[name])
		if ok then
			local old = folder:FindFirstChild(name)
			if old then
				old:Destroy()
			end
			seq.Parent = folder
		else
			table.insert(failed, name .. ": " .. tostring(seq))
		end
		if i % 20 == 0 then
			task.wait()
		end
	end
	if #failed > 0 then
		warn("[Choreo] failed:\n" .. table.concat(failed, "\n"))
	end
	return names, failed
end

----- The R6 Lazy Animator's answer (Choreo.PROMPT asks for this JSON) -----
-- { "name", "priority", "loop", "overlap": {...}, "settle", "noise": {...}, "plant", "markers": [[t, name]],
--   "keys": [ { "t", "ease": [style, dir], "T": {...}, "H": {...}, "RA": { "a": [x,y,z], "b": [x,y,z] } | {"x","y","z"} } ] }
function Choreo.fromJSON(text: string)
	local raw = HttpService:JSONDecode(text)
	local function vec(v)
		return if type(v) == "table" and #v == 3 then Vector3.new(v[1], v[2], v[3]) else nil
	end
	local keys = {}
	for _, k in raw.keys or {} do
		local key = { t = tonumber(k.t) or 0, ease = k.ease, ground = k.ground }
		for _, limb in LIMBS do
			local p = k[limb]
			if type(p) == "table" then
				local q = table.clone(p)
				q.a, q.b = vec(p.a), vec(p.b)
				key[limb] = q
			end
		end
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		return a.t < b.t
	end)
	assert(#keys >= 2, "an animation needs two keys at least")
	return {
		name = raw.name, priority = raw.priority or "Action", loop = raw.loop == true, keys = keys, overlap = raw.overlap,
		settle = raw.settle, noise = raw.noise, plant = raw.plant, markers = raw.markers, windows = raw.windows, steps = raw.steps,
	}
end

----- Preview in Edit mode: a plain figure of six blocks, posed frame by frame where `at` stands -----
-- (Edit mode doesn't run joints, so the blocks are placed by hand from the same joint frames the game uses)
function Choreo.preview(what, at: CFrame?, seconds: number?, speed: number?)
	local def = if type(what) == "string" then (DEFS[what] or Choreo.collect()[what]) else what
	assert(def, "no such animation: " .. tostring(what))
	local name = if type(what) == "string" then what else (def.name or "preview")
	local tracks, used = tracksOf(def)
	local L = lengthOf(tracks)
	local extras = { layers = {}, noise = {}, overlap = def.overlap, stagger = def.stagger }
	if def.breath then
		extras.breath = breathOf(name, L, def.loop == true)
		extras.breathWeight = if type(def.breath) == "number" then def.breath else 1
	end
	for limb, spec in def.noise or {} do
		if used[limb] then
			extras.noise[limb] = noiseOf(name, limb, spec, L, def.loop == true)
		end
	end
	local cam = workspace.CurrentCamera
	local root = at or (CFrame.lookAt(cam.CFrame.Position + cam.CFrame.LookVector * 12, cam.CFrame.Position) * CFrame.new(0, 0, 0))
	root = CFrame.new(root.Position) * CFrame.fromOrientation(0, select(2, root:ToOrientation()), 0)
	local old = workspace:FindFirstChild("ChoreoPreview")
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "ChoreoPreview"
	local SIZE = { Torso = Vector3.new(2, 2, 1), Head = Vector3.new(1.2, 1, 1) }
	local COLOR = { Torso = Color3.fromRGB(70, 66, 80), Head = Color3.fromRGB(206, 178, 148), ["Right Arm"] = Color3.fromRGB(176, 40, 40), ["Left Arm"] = Color3.fromRGB(60, 84, 150), ["Right Leg"] = Color3.fromRGB(110, 54, 54), ["Left Leg"] = Color3.fromRGB(56, 64, 104) }
	local parts = {}
	for _, limb in LIMBS do
		local p = Instance.new("Part")
		p.Name = PART[limb]
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Size = SIZE[PART[limb]] or Vector3.new(1, 2, 1)
		p.Color = COLOR[PART[limb]]
		p.Parent = model
		parts[limb] = p
	end
	local floor = Instance.new("Part")
	floor.Anchored, floor.CanCollide = true, false
	floor.Size = Vector3.new(6, 0.2, 6)
	floor.CFrame = root * CFrame.new(0, -3.1, 0)
	floor.Color = Color3.fromRGB(30, 28, 28)
	floor.Parent = model
	model.Parent = workspace
	local t0 = os.clock()
	local total = seconds or math.max(L, 0.1) * (if def.loop then 3 else 1) / (speed or 1)
	while os.clock() - t0 < total and model.Parent do
		local t = (os.clock() - t0) * (speed or 1)
		if def.loop then
			t %= math.max(L, 1e-3)
		end
		local tf = poseAt(name, def, tracks, used, L, math.min(t, L), extras)
		local frames = partFrames(tf)
		for limb, p in parts do
			p.CFrame = root * frames[PART[limb]]
		end
		task.wait()
	end
	model:Destroy()
end

return Choreo
