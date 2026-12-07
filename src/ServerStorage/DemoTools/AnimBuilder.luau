--!nonstrict
-- AnimBuilder (edit-time tool)
-- Writes the demo's R6 animations as KeyframeSequences into ReplicatedStorage.Demo.Animations.
-- Poses are written in torso space so they read like stage directions:
--   arms: { a = where the arm points, b = where the blade (or the back of the hand) points, push = studs slid out
--         along the arm (pass 13c) }
--         or { x, y, z } degrees about the shoulder
--   T (torso, relative to the root): lean (forward +), yaw (left +), roll, y / z offsets in studs
--   H (head) and legs: { x, y, z } degrees (x + is forward / up)
-- Run from the command bar:  require(game.ServerStorage.DemoTools.AnimBuilder).build()
-- Preview a pose:           require(game.ServerStorage.DemoTools.AnimBuilder).preview({ "Light1" }, Vector3.new(...))

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimBuilder = {}

local function V(x, y, z)
	return Vector3.new(x, y, z)
end

----- Joint frames (standard R6) -----
local ROOT_ROT = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local RIGHT_ROT = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
local LEFT_ROT = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
local JOINT_ROT = {
	Torso = ROOT_ROT,
	Head = ROOT_ROT,
	["Right Arm"] = RIGHT_ROT,
	["Left Arm"] = LEFT_ROT,
	["Right Leg"] = RIGHT_ROT,
	["Left Leg"] = LEFT_ROT,
}
local KEY_TO_PART = { T = "Torso", H = "Head", RA = "Right Arm", LA = "Left Arm", RL = "Right Leg", LL = "Left Leg" }
local LIMB_ORDER = { "T", "H", "RA", "LA", "RL", "LL" }

-- rotation taking the hanging arm (down, blade forward) to point along a with the blade along b
local function aim(a: Vector3, b: Vector3): CFrame
	a = a.Unit
	b = (b - a * a:Dot(b))
	if b.Magnitude < 1e-3 then
		b = Vector3.new(0, 0, -1) - a * a.Z * -1
	end
	b = b.Unit
	local c = a:Cross(b)
	return CFrame.fromMatrix(Vector3.zero, c, -a, -b)
end

local function euler(p): CFrame
	return CFrame.Angles(math.rad(p.x or 0), math.rad(p.y or 0), math.rad(p.z or 0))
end

-- desired offset (in the parent part's space, about the joint) for one limb entry
-- R6 shoulders sit on the arm's inner edge; turning an arm about that edge sweeps it into the chest
-- whenever the wrist twists. Arms turn about their own centre line instead (half a stud out).
local ARM_AXIS = { RA = Vector3.new(0.5, 0, 0), LA = Vector3.new(-0.5, 0, 0) }

local function desired(key: string, p): CFrame
	if key == "T" then
		return CFrame.new(0, p.y or 0, p.z or 0) * CFrame.Angles(math.rad(-(p.lean or 0)), math.rad(p.yaw or 0), math.rad(p.roll or 0))
	elseif key == "RA" or key == "LA" then
		local turn = if p.a then aim(p.a, p.b or V(0, 0, -1)) else euler(p)
		local axis = ARM_AXIS[key]
		-- (pass 13c) `push`: the arm slid out along its own length, in studs (an R6 arm has no elbow: a fist driven
		-- home reaches, and one drawn in sits back)
		local reach = if p.push and p.a then p.a.Unit * p.push else Vector3.zero
		return CFrame.new(axis - turn:VectorToWorldSpace(axis) + reach) * turn
	end
	return euler(p)
end

function AnimBuilder.transform(key: string, p): CFrame
	local r = JOINT_ROT[KEY_TO_PART[key]]
	return r:Inverse() * desired(key, p) * r
end

----- Shared poses -----
local P = {}
P.stanceL = { RA = { a = V(0.15, -0.8, -0.55), b = V(-0.2, 0.6, -0.75) }, LA = { a = V(-0.15, -0.95, -0.2) } }
P.stanceS = { RA = { a = V(0.25, -0.85, -0.4), b = V(0, 0.55, -0.85) }, LA = { a = V(0.75, -0.35, -0.55), b = V(0.2, 0.95, 0) } }
P.stanceG = { RA = { a = V(-0.45, -0.55, -0.7), b = V(0.2, 0.8, -0.55) }, LA = { a = V(0.45, -0.55, -0.7), b = V(0, 0.8, -0.6) } }
P.champ = { T = { yaw = -30 }, RA = { a = V(0.3, -0.45, -0.85), b = V(0, 0.88, -0.45) }, LA = { a = V(-0.2, -0.6, 0.75) }, RL = { x = 12 }, LL = { x = -10 } }
P.neutral = { T = {}, H = {}, RA = { x = 0 }, LA = { x = 0 }, RL = { x = 0 }, LL = { x = 0 } }

local function merge(...)
	local out = {}
	for _, t in { ... } do
		for k, v in t do
			out[k] = v
		end
	end
	return out
end

----- The animations -----
-- each: { priority, loop, keys = { { t, ease = {style, dir}, T/H/RA/LA/RL/LL } } }
local A = {}
AnimBuilder.A = A -- the sword kit adds its shortsword set here (AnimBuilderSwords)

A.StanceL = { priority = "Idle", loop = true, keys = {
	merge(P.stanceL, { t = 0 }),
	{ t = 1, RA = { a = V(0.15, -0.76, -0.6), b = V(-0.2, 0.6, -0.75) }, LA = { a = V(-0.15, -0.93, -0.24) } },
	merge(P.stanceL, { t = 2 }),
} }
A.StanceS = { priority = "Idle", loop = true, keys = {
	merge(P.stanceS, { t = 0 }),
	{ t = 1, RA = P.stanceS.RA, LA = { a = V(0.75, -0.32, -0.57), b = V(0.2, 0.95, 0) } },
	merge(P.stanceS, { t = 2 }),
} }
A.StanceG = { priority = "Idle", loop = true, keys = {
	merge(P.stanceG, { t = 0 }),
	{ t = 1, RA = { a = V(-0.45, -0.52, -0.72), b = V(0.2, 0.8, -0.55) }, LA = { a = V(0.45, -0.52, -0.72), b = V(0, 0.8, -0.6) } },
	merge(P.stanceG, { t = 2 }),
} }
A.ChampStance = { priority = "Idle", loop = true, keys = {
	merge(P.champ, { t = 0 }),
	merge(P.champ, { t = 1, RA = { a = V(0.3, -0.42, -0.86), b = V(0, 0.88, -0.45) } }),
	merge(P.champ, { t = 2 }),
} }

-- one-handed lights (longsword, sword and shield, and the Champion's sabre)
A.Light1 = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
	{ t = 0.16, ease = { "Cubic", "Out" }, T = { yaw = -28, lean = 4 }, RA = { a = V(0.55, 0.75, 0.25), b = V(-0.35, 0.1, 0.93) }, LA = { a = V(-0.35, -0.75, -0.55) } },
	{ t = 0.3, ease = { "Quad", "InOut" }, T = { yaw = 30, lean = 12, y = -0.2 }, RA = { a = V(-0.35, -0.75, -0.55), b = V(-0.75, -0.1, 0.6) }, LA = { a = V(-0.55, -0.75, 0.35) }, RL = { x = 18 }, LL = { x = -12 } },
	{ t = 0.56, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }
A.Light2 = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
	{ t = 0.14, ease = { "Cubic", "Out" }, T = { yaw = 30, lean = 6 }, RA = { a = V(-0.45, -0.7, -0.55), b = V(-0.8, -0.2, 0.55) }, LA = { a = V(-0.6, -0.7, 0.3) } },
	{ t = 0.28, ease = { "Quad", "InOut" }, T = { yaw = -32, lean = 8, y = -0.15 }, RA = { a = V(0.75, 0.35, -0.55), b = V(0.3, 0.6, 0.75) }, LA = { a = V(-0.3, -0.8, -0.5) }, LL = { x = 15 }, RL = { x = -10 } },
	{ t = 0.54, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }
A.Light3 = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
	{ t = 0.24, ease = { "Cubic", "Out" }, T = { lean = -12, yaw = -10 }, RA = { a = V(0.15, 0.95, 0.2), b = V(0, -0.2, 0.98) }, LA = { a = V(-0.2, 0.7, -0.6) }, RL = { x = -10 }, LL = { x = 25 } },
	{ t = 0.4, ease = { "Quad", "InOut" }, T = { lean = 22, y = -0.35 }, RA = { a = V(0.05, -0.6, -0.8), b = V(0, 0.8, -0.6) }, LA = { a = V(-0.3, -0.9, 0.2) }, LL = { x = 30 }, RL = { x = -25 } },
	{ t = 0.82, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }
-- alternates the client picks at random, so a chain never looks the same twice
A.Light1B = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
	{ t = 0.16, ease = { "Cubic", "Out" }, T = { yaw = -42, lean = 6, y = -0.1 }, RA = { a = V(0.9, -0.35, 0.25), b = V(0.35, 0, 0.95) }, LA = { a = V(-0.4, -0.7, -0.55) }, LL = { x = 10 } },
	{ t = 0.3, ease = { "Quad", "InOut" }, T = { yaw = 36, lean = 10, y = -0.2 }, RA = { a = V(-0.6, -0.3, -0.75), b = V(-0.9, 0, 0.4) }, LA = { a = V(-0.5, -0.8, 0.3) }, RL = { x = 16 }, LL = { x = -10 } },
	{ t = 0.56, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }
A.Light2B = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
	{ t = 0.14, ease = { "Cubic", "Out" }, T = { yaw = -18, lean = -4 }, RA = { a = V(0.3, -0.75, 0.6), b = V(0, 0.3, -0.95) }, LA = { a = V(-0.3, -0.5, -0.8) }, LL = { x = -8 } },
	{ t = 0.28, ease = { "Quad", "InOut" }, T = { yaw = 12, lean = 18, y = -0.25 }, RA = { a = V(0.1, -0.12, -0.99), b = V(0, 0.99, -0.1) }, LA = { a = V(-0.4, -0.75, 0.5) }, RL = { x = 26 }, LL = { x = -18 } },
	{ t = 0.54, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }
A.GLight1B = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA, RL = {}, LL = {} },
	{ t = 0.28, ease = { "Cubic", "Out" }, T = { yaw = -60, lean = 4, y = -0.15 }, RA = { a = V(0.8, -0.45, 0.4), b = V(0.4, 0, 0.9) }, LA = { a = V(0.85, -0.4, 0.2), b = V(0.4, 0, 0.9) }, LL = { x = 14 } },
	{ t = 0.46, ease = { "Quad", "InOut" }, T = { yaw = 48, lean = 12, y = -0.3 }, RA = { a = V(-0.65, -0.4, -0.65), b = V(-0.85, 0, 0.5) }, LA = { a = V(-0.25, -0.5, -0.8) }, RL = { x = 22 }, LL = { x = -14 } },
	{ t = 0.84, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA, RL = {}, LL = {} },
} }
A.HitB = { priority = "Action2", keys = {
	{ t = 0, ease = { "Cubic", "Out" }, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA },
	{ t = 0.08, ease = { "Quad", "InOut" }, T = { lean = -8, yaw = -16, roll = 8 }, H = { x = 10, y = 20 }, RA = { a = V(0.7, -0.5, 0.3) }, LA = { a = V(-0.2, -0.4, -0.85) } },
	{ t = 0.42, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA },
} }

A.Heavy = { priority = "Action", keys = {
	{ t = 0, ease = { "Sine", "Out" }, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
	{ t = 0.42, ease = { "Cubic", "Out" }, T = { yaw = -55, lean = 6, y = -0.2 }, RA = { a = V(0.85, -0.3, 0.4), b = V(0.45, 0, 0.9) }, LA = { a = V(-0.45, -0.6, -0.65) }, LL = { x = 20 }, RL = { x = -20 } },
	{ t = 0.6, ease = { "Quad", "InOut" }, T = { yaw = 50, lean = 10, y = -0.3 }, RA = { a = V(-0.55, -0.45, -0.7), b = V(-0.85, 0, 0.5) }, LA = { a = V(-0.5, -0.6, 0.6) }, RL = { x = 25 }, LL = { x = -15 } },
	{ t = 1.1, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }
A.Bash = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceS.RA, LA = P.stanceS.LA, RL = {} },
	{ t = 0.3, ease = { "Back", "Out" }, T = { yaw = 25, lean = -5 }, LA = { a = V(0.6, -0.6, 0.5), b = V(0.2, 0.95, 0) } },
	{ t = 0.46, ease = { "Quad", "InOut" }, T = { yaw = -30, lean = 15, y = -0.2 }, LA = { a = V(0.25, -0.1, -0.97), b = V(0.9, 0.3, 0) }, RL = { x = 20 } },
	{ t = 0.96, T = {}, RA = P.stanceS.RA, LA = P.stanceS.LA, RL = {} },
} }
A.Riposte = { priority = "Action2", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
	{ t = 0.3, ease = { "Back", "In" }, T = { yaw = -20, lean = -5 }, RA = { a = V(0.3, -0.7, 0.65), b = V(0, 0.3, -0.95) }, LA = { a = V(-0.5, -0.4, -0.75) } },
	{ t = 0.45, ease = { "Linear", "In" }, T = { yaw = 15, lean = 18, y = -0.3 }, RA = { a = V(0.1, -0.75, -0.65), b = V(0, 0.65, -0.75) }, LA = { a = V(-0.4, -0.7, 0.5) }, LL = { x = 30 }, RL = { x = -20 } },
	{ t = 0.8, ease = { "Quad", "InOut" }, T = { yaw = 15, lean = 18, y = -0.3 }, RA = { a = V(0.1, -0.75, -0.65), b = V(0, 0.65, -0.75) }, LA = { a = V(-0.4, -0.7, 0.5) }, LL = { x = 30 }, RL = { x = -20 } },
	{ t = 1.1, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }

-- greatsword
A.GLight1 = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA, RL = {}, LL = {} },
	{ t = 0.28, ease = { "Cubic", "Out" }, T = { yaw = -40, lean = -5 }, RA = { a = V(0.5, 0.7, 0.5), b = V(-0.2, 0.5, 0.85) }, LA = { a = V(0.6, 0.6, 0.5), b = V(-0.2, 0.5, 0.85) } },
	{ t = 0.46, ease = { "Quad", "InOut" }, T = { yaw = 40, lean = 18, y = -0.3 }, RA = { a = V(-0.6, -0.6, -0.5), b = V(-0.6, 0, 0.8) }, LA = { a = V(-0.3, -0.6, -0.75) }, RL = { x = 25 }, LL = { x = -15 } },
	{ t = 0.84, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA, RL = {}, LL = {} },
} }
A.GLight2 = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA, RL = {}, LL = {} },
	{ t = 0.3, ease = { "Cubic", "Out" }, T = { yaw = 45, lean = 10 }, RA = { a = V(-0.7, -0.6, 0.3), b = V(-0.6, 0.3, 0.75) }, LA = { a = V(-0.5, -0.7, 0.4) } },
	{ t = 0.48, ease = { "Quad", "InOut" }, T = { yaw = -40, lean = -6 }, RA = { a = V(0.6, 0.5, -0.6), b = V(0.5, 0.5, 0.7) }, LA = { a = V(0.75, 0.4, -0.5) }, LL = { x = 18 } },
	{ t = 0.86, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA, RL = {}, LL = {} },
} }
A.GLight3 = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA, RL = {}, LL = {} },
	{ t = 0.4, ease = { "Cubic", "In" }, T = { lean = -15 }, RA = { a = V(-0.2, 0.95, 0.2), b = V(0, -0.2, 0.98) }, LA = { a = V(0.2, 0.95, 0.2), b = V(0, -0.2, 0.98) }, RL = { x = -10 }, LL = { x = 30 } },
	{ t = 0.6, ease = { "Quad", "InOut" }, T = { lean = 35, y = -0.7 }, RA = { a = V(-0.25, -0.5, -0.83), b = V(0, 0.85, -0.5) }, LA = { a = V(0.25, -0.5, -0.83) }, LL = { x = 40 }, RL = { x = -30 } },
	{ t = 1.2, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA, RL = {}, LL = {} },
} }
A.GHeavy = { priority = "Action", keys = {
	{ t = 0, ease = { "Sine", "Out" }, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA, RL = {}, LL = {} },
	{ t = 0.7, ease = { "Cubic", "Out" }, T = { yaw = -80, lean = 5, y = -0.3 }, RA = { a = V(0.7, -0.4, 0.6), b = V(0.6, 0, 0.8) }, LA = { a = V(0.9, -0.3, 0.3) }, LL = { x = 22 }, RL = { x = -18 } },
	{ t = 0.9, ease = { "Quad", "InOut" }, T = { yaw = 70, lean = 12, y = -0.4 }, RA = { a = V(-0.6, -0.4, -0.7), b = V(-0.8, 0, 0.5) }, LA = { a = V(-0.2, -0.5, -0.85) }, RL = { x = 25 }, LL = { x = -18 } },
	{ t = 1.6, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA, RL = {}, LL = {} },
} }
A.GRiposte = { priority = "Action2", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA, RL = {}, LL = {} },
	{ t = 0.4, ease = { "Back", "In" }, T = { lean = -10 }, RA = { a = V(-0.1, 0.95, -0.3), b = V(0, -0.35, -0.94) }, LA = { a = V(0.1, 0.95, -0.3), b = V(0, -0.35, -0.94) } },
	{ t = 0.6, ease = { "Linear", "In" }, T = { lean = 35, y = -0.9 }, RA = { a = V(-0.1, -0.3, -0.95), b = V(0, -0.95, 0.3) }, LA = { a = V(0.1, -0.3, -0.95), b = V(0, -0.95, 0.3) }, LL = { x = 45 }, RL = { x = -30 } },
	{ t = 0.95, ease = { "Quad", "InOut" }, T = { lean = 35, y = -0.9 }, RA = { a = V(-0.1, -0.3, -0.95), b = V(0, -0.95, 0.3) }, LA = { a = V(0.1, -0.3, -0.95), b = V(0, -0.95, 0.3) }, LL = { x = 45 }, RL = { x = -30 } },
	{ t = 1.3, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA, RL = {}, LL = {} },
} }

-- guarding
A.Block = { priority = "Action", loop = true, keys = {
	{ t = 0, T = { lean = 4 }, RA = { a = V(0.3, -0.25, -0.92), b = V(-0.95, 0.25, 0) }, LA = { a = V(0.5, -0.3, -0.8) } },
	{ t = 1, T = { lean = 4 }, RA = { a = V(0.3, -0.25, -0.92), b = V(-0.95, 0.25, 0) }, LA = { a = V(0.5, -0.3, -0.8) } },
} }
A.BlockShield = { priority = "Action", loop = true, keys = {
	{ t = 0, T = { lean = 6, yaw = 10 }, RA = { a = V(0.35, -0.85, -0.3), b = V(0, 0.5, -0.85) }, LA = { a = V(0.7, -0.05, -0.7), b = V(0.1, 0.99, 0) } },
	{ t = 1, T = { lean = 6, yaw = 10 }, RA = { a = V(0.35, -0.85, -0.3), b = V(0, 0.5, -0.85) }, LA = { a = V(0.7, -0.05, -0.7), b = V(0.1, 0.99, 0) } },
} }
A.GBlock = { priority = "Action", loop = true, keys = {
	{ t = 0, T = { lean = 6 }, RA = { a = V(-0.4, -0.2, -0.9), b = V(-0.95, 0.3, 0) }, LA = { a = V(0.4, -0.2, -0.9), b = V(-0.95, 0.3, 0) } },
	{ t = 1, T = { lean = 6 }, RA = { a = V(-0.4, -0.2, -0.9), b = V(-0.95, 0.3, 0) }, LA = { a = V(0.4, -0.2, -0.9), b = V(-0.95, 0.3, 0) } },
} }
A.Parry = { priority = "Action2", keys = {
	{ t = 0, ease = { "Cubic", "Out" }, T = { lean = 4 }, RA = { a = V(0.3, -0.25, -0.92), b = V(-0.95, 0.25, 0) }, LA = { a = V(0.5, -0.3, -0.8) } },
	{ t = 0.1, ease = { "Quad", "InOut" }, T = { yaw = -20 }, RA = { a = V(0.7, 0.2, -0.68), b = V(0.2, 0.95, 0.2) }, LA = { a = V(-0.3, -0.8, -0.4) } },
	{ t = 0.45, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA },
} }
A.GParry = { priority = "Action2", keys = {
	{ t = 0, ease = { "Cubic", "Out" }, T = { lean = 6 }, RA = { a = V(-0.4, -0.2, -0.9), b = V(-0.95, 0.3, 0) }, LA = { a = V(0.4, -0.2, -0.9), b = V(-0.95, 0.3, 0) } },
	{ t = 0.12, ease = { "Quad", "InOut" }, T = { yaw = -25 }, RA = { a = V(0.2, 0.1, -0.97), b = V(0.3, 0.95, 0) }, LA = { a = V(0.6, 0.1, -0.8), b = V(0.3, 0.95, 0) } },
	{ t = 0.5, T = {}, RA = P.stanceG.RA, LA = P.stanceG.LA },
} }

-- body
A.Dodge = { priority = "Action3", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = { a = V(0.3, -0.4, -0.85), b = V(0, 0.9, -0.4) }, LA = { a = V(-0.3, -0.4, -0.85) }, RL = {}, LL = {}, H = {} },
	{ t = 0.08, ease = { "Linear", "In" }, T = { lean = 40, y = -0.8 }, H = { x = -30 }, RL = { x = 60 }, LL = { x = 40 } },
	{ t = 0.2, ease = { "Linear", "In" }, T = { lean = 150, y = -1.6 }, RL = { x = 100 }, LL = { x = 100 } },
	{ t = 0.32, ease = { "Linear", "In" }, T = { lean = 270, y = -1.4 }, RL = { x = 90 }, LL = { x = 90 } },
	{ t = 0.42, ease = { "Quad", "Out" }, T = { lean = 345, y = -0.4 }, RL = { x = 30 }, LL = { x = 20 }, H = {} },
	{ t = 0.5, T = {}, RA = { a = V(0.3, -0.4, -0.85), b = V(0, 0.9, -0.4) }, LA = { a = V(-0.3, -0.4, -0.85) }, RL = {}, LL = {} },
} }
A.Hit = { priority = "Action2", keys = {
	{ t = 0, ease = { "Cubic", "Out" }, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA },
	{ t = 0.08, ease = { "Quad", "InOut" }, T = { lean = -14, yaw = 8 }, H = { x = 15 }, RA = { a = V(0.4, -0.6, 0.5) }, LA = { a = V(-0.4, -0.6, 0.5) } },
	{ t = 0.4, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA },
} }
A.Stagger = { priority = "Action3", keys = {
	{ t = 0, ease = { "Cubic", "Out" }, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
	{ t = 0.15, ease = { "Quad", "InOut" }, T = { lean = -20, y = -0.2 }, H = { x = 20 }, RA = { a = V(0.8, -0.5, 0.3) }, LA = { a = V(-0.8, -0.5, 0.3) } },
	{ t = 0.6, ease = { "Sine", "InOut" }, T = { lean = 25, y = -0.9 }, H = { x = -25 }, RA = { a = V(0.3, -0.9, -0.2) }, LA = { a = V(-0.3, -0.9, -0.2) }, RL = { x = 25 }, LL = { x = -10 } },
	{ t = 1.3, ease = { "Quad", "InOut" }, T = { lean = 22, y = -0.8 }, H = { x = -20 }, RA = { a = V(0.3, -0.9, -0.2) }, LA = { a = V(-0.3, -0.9, -0.2) }, RL = { x = 25 }, LL = { x = -10 } },
	{ t = 1.6, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }
A.Death = { priority = "Action4", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, H = {}, RA = {}, LA = {}, RL = {}, LL = {} },
	{ t = 0.4, ease = { "Quad", "In" }, T = { lean = 20, y = -1.2 }, H = { x = -30 }, RA = { a = V(0.2, -0.95, -0.1) }, LA = { a = V(-0.2, -0.95, -0.1) }, RL = { x = 90 }, LL = { x = -20 } },
	{ t = 1.0, ease = { "Bounce", "Out" }, T = { lean = 80, y = -2.2 }, H = { x = -10 }, RA = { a = V(0.5, -0.3, -0.8) }, LA = { a = V(-0.5, -0.3, -0.8) }, RL = { x = 90 }, LL = { x = 10 } },
	{ t = 1.8, T = { lean = 80, y = -2.2 }, H = { x = -10 }, RA = { a = V(0.5, -0.3, -0.8) }, LA = { a = V(-0.5, -0.3, -0.8) }, RL = { x = 90 }, LL = { x = 10 } },
} }
A.Drink = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, H = {}, LA = P.stanceL.LA },
	{ t = 0.25, ease = { "Linear", "In" }, H = { x = 25 }, LA = { a = V(0.35, 0.5, -0.8), b = V(0.5, 0.6, 0.6) } },
	{ t = 0.8, ease = { "Quad", "InOut" }, H = { x = 28 }, LA = { a = V(0.35, 0.55, -0.76), b = V(0.5, 0.6, 0.6) } },
	{ t = 1.1, H = {}, LA = P.stanceL.LA },
} }
A.Awaken = { priority = "Action4", keys = {
	{ t = 0, ease = { "Sine", "InOut" }, T = { lean = 35, y = -0.3 }, H = { x = -35 }, RA = { a = V(0.1, -0.9, -0.4) }, LA = { a = V(-0.1, -0.9, -0.4) } },
	{ t = 1.0, ease = { "Sine", "InOut" }, T = { lean = 20, y = -0.15 }, H = { x = -10 }, RA = { a = V(0.1, -0.95, -0.25) }, LA = { a = V(-0.1, -0.95, -0.25) } },
	{ t = 1.6, ease = { "Sine", "InOut" }, T = { lean = -8 }, H = { x = 12 }, RA = { a = V(0.35, -0.9, 0.05) }, LA = { a = V(-0.35, -0.9, 0.05) } },
	{ t = 2.4, T = {}, H = {}, RA = { x = 0 }, LA = { x = 0 } },
} }

-- The awakening, in the coffin and out of it. The cinematic lays the body on its back, hinges it up
-- at the hips, lifts it out and sets it down (all on the root joint); these are what the body does
-- meanwhile. Keys marked ground have the torso lowered (or raised) until the lower foot just meets
-- the floor, so a crouch never sinks into it.
-- lying in the coffin: arms loose at the sides, the legs a little apart, the head fallen to one side
local lie = { T = {}, H = { x = -8, y = 9 }, RA = { a = V(0.07, -1, 0.04), b = V(0, 0, -1) }, LA = { a = V(-0.06, -1, 0.05), b = V(0, 0, -1) }, RL = { x = 0, z = 3 }, LL = { x = 1, z = -4 } }
A.RiseLie = { priority = "Action4", loop = true, keys = {
	merge(lie, { t = 0, ease = { "Sine", "InOut" } }),
	merge(lie, { t = 2, ease = { "Sine", "InOut" }, T = { lean = 1 }, H = { x = -9, y = 7 } }),
	merge(lie, { t = 4 }),
} }
-- the first breath: the chest heaves, the head lifts off the stone and falls back, the hands twitch
A.RiseGasp = { priority = "Action4", keys = {
	merge(lie, { t = 0, ease = { "Quad", "Out" } }),
	merge(lie, { t = 0.32, ease = { "Sine", "InOut" }, T = { lean = 5 }, H = { x = -24, y = 4 }, RA = { a = V(0.08, -0.92, -0.38), b = V(0, 0.38, -0.92) }, LA = { a = V(-0.07, -0.93, -0.34), b = V(0, 0.34, -0.93) }, RL = { x = 7, z = 3 }, LL = { x = 3, z = -4 } }),
	merge(lie, { t = 0.75, ease = { "Sine", "InOut" }, T = { lean = 3 }, H = { x = -18, y = -6 }, RA = { a = V(0.08, -0.96, -0.25), b = V(0, 0.25, -0.96) } }),
	merge(lie, { t = 1.5, ease = { "Sine", "InOut" }, H = { x = -6, y = 8 } }),
	merge(lie, { t = 2.0 }),
} }
-- sitting up as the vines draw the wrists (the cinematic hinges the body at the hips and keeps the
-- legs flat in the coffin): the head lags, tipping back, then rolls forward onto the chest, groggy
A.RiseSit = { priority = "Action4", keys = {
	merge(lie, { t = 0, ease = { "Sine", "In" } }),
	{ t = 0.5, ease = { "Sine", "InOut" }, T = { roll = -2 }, H = { x = 26, y = 6 }, RA = { x = 0 }, LA = { x = 0 }, RL = { x = 0, z = 2 }, LL = { x = 0, z = -2 } },
	{ t = 1.0, ease = { "Quad", "Out" }, T = { roll = 2 }, H = { x = 4, y = 2 } },
	{ t = 1.5, T = { roll = 1 }, H = { x = -24, y = -5 } },
} }
-- lifted out upright (the short wake): the legs swing a little, the head hangs
A.RiseCarry = { priority = "Action4", loop = true, keys = {
	{ t = 0, ease = { "Sine", "InOut" }, T = { lean = 10 }, H = { x = -32, y = 5 }, RA = { x = 0 }, LA = { x = 0 }, RL = { x = 16 }, LL = { x = 6 } },
	{ t = 1.3, ease = { "Sine", "InOut" }, T = { lean = 12, roll = 2 }, H = { x = -36, y = -4 }, RL = { x = 6 }, LL = { x = 16 } },
	{ t = 2.6, T = { lean = 10 }, H = { x = -32, y = 5 }, RL = { x = 16 }, LL = { x = 6 } },
} }
-- Leg and arm angles here are in the world
-- (they're turned into torso terms against the lean), so a limb hangs where it's told to.
local function lean(deg: number, x: number, y: number, z: number): Vector3
	return CFrame.Angles(math.rad(deg), 0, 0) * Vector3.new(x, y, z).Unit
end
local function crouch(tilt: number, front: number, back: number, extra)
	return merge({ T = { lean = tilt }, RL = { x = tilt + front, z = 2 }, LL = { x = tilt - back, z = -2 }, ground = true }, extra or {})
end
-- off the slab and onto your feet: down into a deep crouch, a hand out to the
-- side for balance, a beat, and up
A.RiseLand = { priority = "Action4", keys = {
	crouch(8, 6, 4, { t = 0, ease = { "Quad", "Out" }, H = { x = 6 }, RA = { a = lean(8, 0.6, -0.8, -0.2) }, LA = { a = lean(8, -0.6, -0.8, -0.2) } }),
	crouch(30, 58, 52, { t = 0.14, ease = { "Sine", "InOut" }, H = { x = -8 }, RA = { a = lean(30, 0.12, -1, -0.25) }, LA = { a = lean(30, -0.9, -0.4, -0.1) } }),
	crouch(26, 56, 50, { t = 0.5, ease = { "Quad", "InOut" }, H = { x = 4 }, RA = { a = lean(26, 0.15, -1, -0.2) }, LA = { a = lean(26, -0.85, -0.45, -0.1) } }),
	crouch(6, 8, 2, { t = 0.85, ease = { "Sine", "Out" }, H = { x = 0 }, RA = { a = V(0.3, -0.95, 0) }, LA = { a = V(-0.3, -0.95, 0) } }),
	{ t = 1.1, T = {}, H = {}, RA = { x = 0 }, LA = { x = 0 }, RL = {}, LL = {} },
} }
-- enemies
A.Walk = { priority = "Movement", loop = true, keys = {
	{ t = 0, T = { y = 0 }, RL = { x = 30 }, LL = { x = -30 }, LA = { x = -25 } },
	{ t = 0.2, T = { y = 0.12 }, RL = { x = 0 }, LL = { x = 0 }, LA = { x = 0 } },
	{ t = 0.4, T = { y = 0 }, RL = { x = -30 }, LL = { x = 30 }, LA = { x = 25 } },
	{ t = 0.6, T = { y = 0.12 }, RL = { x = 0 }, LL = { x = 0 }, LA = { x = 0 } },
	{ t = 0.8, T = { y = 0 }, RL = { x = 30 }, LL = { x = -30 }, LA = { x = -25 } },
} }
A.SkelAttack1 = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA },
	{ t = 0.55, ease = { "Cubic", "In" }, T = { lean = -10 }, H = { x = 10 }, RA = { a = V(0.1, 0.98, 0.15), b = V(0, -0.1, 1) }, LA = { a = V(-0.3, 0.4, -0.85) } },
	{ t = 0.71, ease = { "Quad", "InOut" }, T = { lean = 20, y = -0.3 }, H = {}, RA = { a = V(0.05, -0.55, -0.83), b = V(0, 0.83, -0.55) }, LA = { a = V(-0.3, -0.9, 0.2) } },
	{ t = 1.31, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA },
} }
A.SkelAttack2 = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
	{ t = 0.45, ease = { "Cubic", "In" }, T = { yaw = -25, lean = -5 }, RA = { a = V(0.4, -0.6, 0.7), b = V(0, 0.3, -0.95) }, LA = { a = V(-0.4, -0.3, -0.85) }, LL = { x = 15 } },
	{ t = 0.65, ease = { "Quad", "InOut" }, T = { yaw = 15, lean = 25, y = -0.4 }, RA = { a = V(0.1, -0.35, -0.93), b = V(0, 0.93, -0.35) }, LA = { a = V(-0.4, -0.6, 0.6) }, LL = { x = 40 }, RL = { x = -30 } },
	{ t = 1.4, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }
A.Thrust = { priority = "Action", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = P.champ.T, RA = P.champ.RA, LA = P.champ.LA, RL = P.champ.RL, LL = P.champ.LL },
	{ t = 0.62, ease = { "Cubic", "In" }, T = { yaw = -35, lean = -8, y = -0.2 }, RA = { a = V(0.5, -0.4, 0.75), b = V(0, 0.2, -0.98) }, LA = { a = V(-0.5, 0.1, -0.85) }, LL = { x = 25 }, RL = { x = -20 } },
	{ t = 0.84, ease = { "Quad", "InOut" }, T = { yaw = 25, lean = 28, y = -0.6 }, RA = { a = V(0.15, -0.2, -0.97), b = V(0, 0.97, -0.2) }, LA = { a = V(-0.6, -0.5, 0.6) }, LL = { x = 55 }, RL = { x = -35 } },
	{ t = 1.54, T = P.champ.T, RA = P.champ.RA, LA = P.champ.LA, RL = P.champ.RL, LL = P.champ.LL },
} }

-- moving through the world
-- a knee-slide out of a run: drop onto the right hip with the lead leg out, lean back with the
-- blade trailing and the free hand skimming the ground, then push up off the planted knee
local slideLow = { T = { lean = -24, yaw = 16, roll = -8, y = -1.55 }, H = { x = 20, y = -14 }, RA = { a = V(0.8, -0.2, 0.55), b = V(0.25, 0.5, 0.85) }, LA = { a = V(-0.6, -0.8, 0.1) }, RL = { x = 84, z = 4 }, LL = { x = 52, z = -12 } }
A.Slide = { priority = "Action3", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = { lean = 14, y = -0.3 }, H = {}, RA = P.stanceL.RA, LA = { a = V(-0.2, -0.9, -0.3) }, RL = { x = 30 }, LL = { x = -20 } },
	merge(slideLow, { t = 0.16, ease = { "Sine", "InOut" } }),
	merge(slideLow, { t = 0.7, ease = { "Quad", "InOut" }, T = { lean = -27, yaw = 14, roll = -9, y = -1.6 }, RL = { x = 86, z = 4 } }),
	{ t = 0.86, ease = { "Quad", "Out" }, T = { lean = 22, y = -0.95 }, H = { x = 8 }, RA = { a = V(0.4, -0.6, -0.7), b = V(0, 0.5, -0.85) }, LA = { a = V(-0.4, -0.5, -0.75) }, RL = { x = 26 }, LL = { x = 84 } },
	{ t = 1.05, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }
-- one hand planted, legs swept sideways over the obstacle
A.Vault = { priority = "Action3", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = { lean = 8 }, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
	{ t = 0.14, ease = { "Quad", "InOut" }, T = { lean = 32, y = 0.2 }, H = { x = -15 }, RA = { a = V(0.7, 0.1, 0.7), b = V(0.2, 0.9, 0.3) }, LA = { a = V(-0.15, -0.95, -0.25) }, RL = { x = 62 }, LL = { x = 44 } },
	{ t = 0.3, ease = { "Quad", "InOut" }, T = { lean = 18, roll = 24, yaw = -12 }, H = { x = -10, z = -12 }, RA = { a = V(0.85, 0.3, 0.4), b = V(0.2, 0.9, 0.3) }, LA = { a = V(-0.1, -0.98, -0.1) }, RL = { x = 88, z = 18 }, LL = { x = 76, z = 18 } },
	{ t = 0.44, ease = { "Quad", "Out" }, T = { lean = 10, y = -0.3 }, H = {}, RA = { a = V(0.5, -0.4, 0.4), b = V(0, 0.8, -0.6) }, LA = { a = V(-0.5, -0.6, -0.4) }, RL = { x = 26 }, LL = { x = -12 } },
	{ t = 0.56, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }
-- reach up, haul, knee over the lip, stand
A.Climb = { priority = "Action3", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = { lean = 6 }, H = { x = 20 }, RA = { a = V(0.3, 0.95, -0.1) }, LA = { a = V(-0.3, 0.95, -0.1) }, RL = { x = 18 }, LL = { x = -8 } },
	{ t = 0.24, ease = { "Quad", "InOut" }, T = { lean = 30 }, H = { x = 10 }, RA = { a = V(0.35, -0.2, -0.9) }, LA = { a = V(-0.35, -0.2, -0.9) }, RL = { x = 72 }, LL = { x = 8 } },
	{ t = 0.46, ease = { "Quad", "InOut" }, T = { lean = 42, y = -0.2 }, H = { x = -12 }, RA = { a = V(0.3, -0.95, -0.15) }, LA = { a = V(-0.3, -0.95, -0.15) }, RL = { x = 92 }, LL = { x = 58 } },
	{ t = 0.72, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }
-- prone breaststroke with a flutter kick
A.Swim = { priority = "Action", loop = true, keys = {
	{ t = 0, ease = { "Sine", "InOut" }, T = { lean = 78, y = -0.4 }, H = { x = 62 }, RA = { a = V(0.15, 0.15, -1), b = V(0, 0.9, 0.2) }, LA = { a = V(-0.15, 0.15, -1), b = V(0, 0.9, 0.2) }, RL = { x = 8 }, LL = { x = -8 } },
	{ t = 0.4, ease = { "Sine", "InOut" }, T = { lean = 74, y = -0.3 }, H = { x = 58 }, RA = { a = V(0.95, 0, -0.2), b = V(0, 0.9, 0.3) }, LA = { a = V(-0.95, 0, -0.2), b = V(0, 0.9, 0.3) }, RL = { x = -8 }, LL = { x = 8 } },
	{ t = 0.8, ease = { "Sine", "InOut" }, T = { lean = 80, y = -0.4 }, H = { x = 64 }, RA = { a = V(0.35, -0.5, 0.75) }, LA = { a = V(-0.35, -0.5, 0.75) }, RL = { x = 8 }, LL = { x = -8 } },
	{ t = 1.2, T = { lean = 78, y = -0.4 }, H = { x = 62 }, RA = { a = V(0.15, 0.15, -1), b = V(0, 0.9, 0.2) }, LA = { a = V(-0.15, 0.15, -1), b = V(0, 0.9, 0.2) }, RL = { x = 8 }, LL = { x = -8 } },
} }
-- treading water: upright, hands sculling, a slow kick
A.SwimIdle = { priority = "Action", loop = true, keys = {
	{ t = 0, ease = { "Sine", "InOut" }, T = { lean = 10, y = -0.2 }, H = { x = 6 }, RA = { a = V(0.85, -0.35, -0.4) }, LA = { a = V(-0.85, -0.35, -0.4) }, RL = { x = 18 }, LL = { x = -14 } },
	{ t = 0.7, ease = { "Sine", "InOut" }, T = { lean = 12, y = -0.05 }, H = { x = 4 }, RA = { a = V(0.85, -0.35, 0.35) }, LA = { a = V(-0.85, -0.35, 0.35) }, RL = { x = -14 }, LL = { x = 18 } },
	{ t = 1.4, T = { lean = 10, y = -0.2 }, H = { x = 6 }, RA = { a = V(0.85, -0.35, -0.4) }, LA = { a = V(-0.85, -0.35, -0.4) }, RL = { x = 18 }, LL = { x = -14 } },
} }

-- bearing a downed body over the left shoulder: arm wrapped round its legs, leaning into the weight
A.Carry = { priority = "Action", loop = true, keys = {
	{ t = 0, ease = { "Sine", "InOut" }, T = { lean = 9, roll = 5 }, LA = { a = V(-0.2, 0.55, -0.81), b = V(0.95, 0, -0.2) } },
	{ t = 0.6, ease = { "Sine", "InOut" }, T = { lean = 11, roll = 6, y = -0.05 }, LA = { a = V(-0.2, 0.5, -0.84), b = V(0.95, 0, -0.2) } },
	{ t = 1.2, T = { lean = 9, roll = 5 }, LA = { a = V(-0.2, 0.55, -0.81), b = V(0.95, 0, -0.2) } },
} }

----- How each origin carries a blade -----
-- stances: what the arms and shoulders do standing with the blade out (a slow breath in them)
local function breathe(base, mid, length)
	return { priority = "Idle", loop = true, keys = { merge(base, { t = 0, ease = { "Sine", "InOut" } }), merge(base, mid, { t = length / 2, ease = { "Sine", "InOut" } }), merge(base, { t = length }) } }
end
-- noble: upright and proud, blade raised before the face, the free hand at the small of the back
local nobleStance = { T = { lean = -3 }, H = { x = 4 }, RA = { a = V(0.2, -0.55, -0.8), b = V(-0.05, 0.95, -0.3) }, LA = { a = V(-0.35, -0.75, 0.55) } }
A.StanceNoble = breathe(nobleStance, { T = { lean = -4 }, RA = { a = V(0.2, -0.52, -0.82), b = V(-0.05, 0.95, -0.3) } }, 2.2)
-- blade: a soldier's guard, point at the throat, free hand out, weight on the back foot
local bladeStance = { T = { lean = 5, y = -0.08 }, H = { x = 5 }, RA = { a = V(0.22, -0.6, -0.77), b = V(-0.15, 0.45, -0.88) }, LA = { a = V(-0.28, -0.55, -0.78) }, RL = { x = -6 }, LL = { x = 12 } }
A.StanceBlade = breathe(bladeStance, { T = { lean = 6, y = -0.1 }, RA = { a = V(0.22, -0.58, -0.78), b = V(-0.15, 0.45, -0.88) } }, 2)
-- runaway: hunched and wary, blade low, the free forearm across the chest, eyes everywhere
local runawayStance = { T = { lean = 9, y = -0.12, roll = 2 }, H = { x = 10, y = 8 }, RA = { a = V(0.35, -0.85, -0.38), b = V(0.05, -0.15, -0.99) }, LA = { a = V(0.25, -0.35, -0.9), b = V(0.95, 0.2, 0) }, RL = { x = 8 }, LL = { x = -4 } }
A.StanceRunaway = breathe(runawayStance, { T = { lean = 10, y = -0.14, roll = 3 }, H = { x = 10, y = -8 } }, 1.4)
-- upstart: the blade resting on the shoulder, a hand on the hip, the head cocked
local upstartStance = { T = { lean = -2, yaw = 8, roll = -3 }, H = { x = 2, z = 5 }, RA = { a = V(0.3, -0.35, -0.88), b = V(0, 0.55, 0.83) }, LA = { a = V(-0.55, -0.83, 0.05) }, RL = { x = 4 }, LL = { x = -3 } }
A.StanceUpstart = breathe(upstartStance, { T = { lean = -2, yaw = 8, roll = -4 }, H = { x = 2, z = 7 } }, 2.4)

-- runs: a 0.6s cycle (a step every 0.3s, played faster as you speed up). The legs swing, the
-- torso bobs and turns against the hips, the head stays on the road; arms(s) gives the arms for
-- leg phase s (+1 right leg forward, -1 left leg forward, 0 passing)
local function swing(side: number, s: number, deg: number, out: number?)
	local th = math.rad(deg) * -side * s -- an arm swings against the leg on its side
	return { a = V(side * (out or 0.12), -math.cos(th), -math.sin(th)) }
end
local function gait(o, arms)
	local keys = {}
	for i, s in { 1, 0, -1, 0, 1 } do
		local up = s == 0
		local ra, la = arms(s)
		table.insert(keys, {
			t = (i - 1) * 0.15,
			ease = { "Sine", "InOut" },
			T = { lean = o.lean, y = if up then o.bob else -o.bob * 0.5, yaw = -s * o.twist, roll = s * (o.roll or 0) },
			H = { x = (o.head or 0) + o.lean, y = s * o.twist * 0.8 },
			RA = ra,
			LA = la,
			-- legs hang from the torso, so they swing about its lean
			RL = { x = o.lean + s * o.stride },
			LL = { x = o.lean - s * o.stride },
		})
	end
	return { priority = "Movement", loop = true, keys = keys }
end
local function trailing(arm)
	arm.b = V(0.05, -0.4, 0.92)
	return arm
end
A.RunNoble = gait({ lean = 6, bob = 0.1, twist = 4, stride = 36, head = -2 }, function(s)
	return { a = V(0.25, -0.62 - 0.04 * s, -0.75 + 0.12 * s), b = V(-0.05, 0.92, -0.35) }, { a = V(-0.35, -0.75, 0.55) }
end)
A.RunBlade = gait({ lean = 13, bob = 0.12, twist = 7, stride = 44 }, function(s)
	return trailing(swing(1, s, 26)), swing(-1, s, 40)
end)
A.RunRunaway = gait({ lean = 18, bob = 0.08, twist = 6, stride = 46, head = 4 }, function(s)
	return { a = V(0.32, -0.85, -0.42 + 0.1 * s), b = V(0.05, -0.15, -0.99) }, swing(-1, s, 48, 0.18)
end)
A.RunUpstart = gait({ lean = 9, bob = 0.13, twist = 9, stride = 40, roll = 3 }, function(s)
	return { a = V(0.3, -0.35 - 0.04 * s, -0.88), b = V(0, 0.55, 0.83) }, swing(-1, s, 34, 0.22)
end)
A.RunG = gait({ lean = 10, bob = 0.1, twist = 3, stride = 38 }, function(s)
	return { a = V(-0.2, -0.6 - 0.03 * s, -0.77), b = V(-0.45, 0.75, 0.48) }, { a = V(0.25, -0.65 - 0.03 * s, -0.72), b = V(-0.45, 0.75, 0.48) }
end)
A.RunS = gait({ lean = 10, bob = 0.1, twist = 4, stride = 42 }, function(s)
	return trailing(swing(1, s, 22)), { a = V(0.35, -0.45 - 0.03 * s, -0.82), b = V(0.1, 0.99, 0) }
end)
A.RunFree = gait({ lean = 10, bob = 0.12, twist = 7, stride = 44 }, function(s)
	return swing(1, s, 44), swing(-1, s, 44)
end)

-- draws: the hand finds the hilt at DemoConfig.STYLES[origin].grab, and the sheathe is the same
-- animation played backwards. They leave the legs to whatever you're doing.
local DRAW_START = { T = {}, H = {}, RA = { a = V(0.15, -0.97, -0.1) }, LA = { a = V(-0.15, -0.97, -0.1) } }
-- noble: across the body from the left hip, a sweep, and a salute with the blade before the face
local nobleSalute = { T = { lean = -4 }, H = { x = 6 }, RA = { a = V(-0.28, 0.05, -0.96), b = V(0, 1, 0) }, LA = nobleStance.LA }
A.DrawNoble = { priority = "Action", keys = {
	merge(DRAW_START, { t = 0, ease = { "Quad", "Out" } }),
	{ t = 0.3, ease = { "Quad", "InOut" }, T = { yaw = 42, lean = 8 }, H = { x = -8, y = -16 }, RA = { a = V(-0.28, -0.46, -0.84), b = V(-0.15, -0.62, 0.77) }, LA = { a = V(-0.35, -0.85, -0.1) } },
	{ t = 0.58, ease = { "Cubic", "Out" }, T = { yaw = -12 }, H = { x = 2 }, RA = { a = V(0.75, 0.2, -0.62), b = V(0.45, 0.6, -0.65) }, LA = { a = V(-0.3, -0.9, 0.2) } },
	merge(nobleSalute, { t = 0.86, ease = { "Sine", "InOut" } }),
	merge(nobleSalute, { t = 1.08, ease = { "Quad", "InOut" }, H = { x = 4 } }),
	merge(nobleStance, { t = 1.35 }),
} }
-- blade: up over the shoulder from the back, round overhead, and cut down into guard
A.DrawBlade = { priority = "Action", keys = {
	merge(DRAW_START, { t = 0, ease = { "Quad", "Out" } }),
	{ t = 0.25, ease = { "Quad", "InOut" }, T = { lean = -6, yaw = -10 }, H = { y = 14 }, RA = { a = V(-0.12, 0.72, 0.68), b = V(-0.55, -0.83, 0) }, LA = { a = V(-0.2, -0.9, -0.3) } },
	{ t = 0.48, ease = { "Cubic", "Out" }, T = { lean = -2, yaw = 4 }, H = {}, RA = { a = V(0.3, 0.85, -0.42), b = V(0, 0.4, 0.92) }, LA = { a = V(-0.25, -0.8, -0.5) } },
	{ t = 0.68, ease = { "Quad", "Out" }, T = { lean = 10, yaw = 8 }, H = { x = 8 }, RA = { a = V(0.22, -0.55, -0.8), b = V(-0.1, 0.35, -0.93) }, LA = bladeStance.LA },
	{ t = 0.95, T = bladeStance.T, H = bladeStance.H, RA = bladeStance.RA, LA = bladeStance.LA },
} }
-- runaway: a nervous yank from the belt, and a look over each shoulder
A.DrawRunaway = { priority = "Action", keys = {
	merge(DRAW_START, { t = 0, ease = { "Quad", "Out" } }),
	{ t = 0.18, ease = { "Quad", "Out" }, T = { lean = 14, yaw = -8 }, H = { x = -10 }, RA = { a = V(-0.18, -0.8, -0.58), b = V(0.12, -0.9, 0.42) }, LA = { a = V(-0.2, -0.85, -0.45) } },
	{ t = 0.36, ease = { "Quad", "Out" }, T = { lean = 3, yaw = 8 }, H = { x = 6 }, RA = { a = V(0.5, -0.2, -0.85), b = V(0.2, 0.7, -0.7) }, LA = runawayStance.LA },
	{ t = 0.55, ease = { "Sine", "InOut" }, T = runawayStance.T, H = { x = 10, y = -22 }, RA = runawayStance.RA, LA = runawayStance.LA },
	{ t = 0.78, ease = { "Sine", "InOut" }, T = runawayStance.T, H = { x = 10, y = 18 }, RA = runawayStance.RA, LA = runawayStance.LA },
	{ t = 1.0, T = runawayStance.T, H = runawayStance.H, RA = runawayStance.RA, LA = runawayStance.LA },
} }
-- upstart: whipped out from low on the hip, spun once round the wrist, and laid on the shoulder
local twirlArm = V(0.92, 0.05, -0.38)
A.DrawUpstart = { priority = "Action", keys = {
	merge(DRAW_START, { t = 0, ease = { "Quad", "Out" } }),
	{ t = 0.28, ease = { "Quad", "InOut" }, T = { yaw = 44, lean = 14, y = -0.1 }, H = { x = -6, y = -14 }, RA = { a = V(-0.26, -0.5, -0.83), b = V(-0.1, -0.4, 0.91) }, LA = { a = V(-0.4, -0.9, 0) } },
	{ t = 0.48, ease = { "Cubic", "Out" }, T = { yaw = -12 }, H = { x = 4 }, RA = { a = twirlArm, b = V(0, 0, -1) }, LA = upstartStance.LA },
	{ t = 0.57, ease = { "Linear", "In" }, RA = { a = twirlArm, b = V(0, 1, 0) } },
	{ t = 0.66, ease = { "Linear", "In" }, RA = { a = twirlArm, b = V(0, 0, 1) } },
	{ t = 0.75, ease = { "Linear", "In" }, RA = { a = twirlArm, b = V(0, -1, 0) } },
	{ t = 0.84, ease = { "Sine", "InOut" }, RA = { a = twirlArm, b = V(0, 0, -1) } },
	{ t = 1.0, ease = { "Sine", "InOut" }, T = upstartStance.T, H = { x = 2, z = 9 }, RA = upstartStance.RA, LA = upstartStance.LA },
	{ t = 1.25, T = upstartStance.T, H = upstartStance.H, RA = upstartStance.RA, LA = upstartStance.LA },
} }

-- grips: the finishing rite of each origin over a body lying at the gripper's feet
local GRIP_START = { T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} }
-- noble: Gilded Mercy, the blade raised point-down in both hands and driven home
local nobleRaise = { T = { lean = -7 }, H = { x = -14 }, RA = { a = V(0.12, 0.8, -0.58), b = V(0, -0.58, -0.8) }, LA = { a = V(-0.12, 0.8, -0.58), b = V(0, -0.58, -0.8) }, RL = {}, LL = {} }
local noblePlunge = { T = { lean = 44, y = -1.05 }, H = { x = 18 }, RA = { a = V(0.1, -0.55, -0.83), b = V(0, -0.83, 0.55) }, LA = { a = V(-0.08, -0.52, -0.85), b = V(0, -0.85, 0.52) }, RL = { x = 38 }, LL = { x = -22 } }
A.GripNoble = { priority = "Action2", keys = {
	merge(GRIP_START, { t = 0, ease = { "Quad", "Out" } }),
	merge(nobleRaise, { t = 0.55, ease = { "Sine", "InOut" } }),
	merge(nobleRaise, { t = 1.15, ease = { "Cubic", "In" }, T = { lean = -9 } }),
	merge(noblePlunge, { t = 1.45, ease = { "Linear", "In" } }),
	merge(noblePlunge, { t = 2.15, ease = { "Quad", "InOut" } }),
	merge(GRIP_START, { t = 2.6 }),
} }
-- runaway: The Chain's End, kneeling at the head, the shackle chain looped and yanked
local runKneel = { T = { lean = 30, y = -1.3 }, H = { x = 10 }, RA = { a = V(0.35, -0.75, -0.56) }, LA = { a = V(-0.35, -0.75, -0.56) }, RL = { x = 86 }, LL = { x = -18 } }
local runCross = { T = { lean = 26, y = -1.3 }, H = { x = 8 }, RA = { a = V(-0.1, -0.6, -0.79) }, LA = { a = V(0.1, -0.6, -0.79) }, RL = { x = 86 }, LL = { x = -18 } }
local runYank = { T = { lean = -6, y = -1.0 }, H = { x = -16 }, RA = { a = V(0.5, -0.25, 0.83) }, LA = { a = V(-0.5, -0.25, 0.83) }, RL = { x = 70 }, LL = { x = -26 } }
A.GripRunaway = { priority = "Action2", keys = {
	merge(GRIP_START, { t = 0, ease = { "Quad", "Out" } }),
	merge(runKneel, { t = 0.55, ease = { "Sine", "InOut" } }),
	merge(runCross, { t = 1.3, ease = { "Quad", "InOut" } }),
	merge(runCross, { t = 1.62, ease = { "Back", "In" } }),
	merge(runYank, { t = 1.9, ease = { "Quad", "Out" } }),
	merge(runYank, { t = 2.35, ease = { "Quad", "InOut" } }),
	merge(GRIP_START, { t = 2.8 }),
} }
-- blade: Soldier's Mercy, a boot on the chest and one stroke down
local bladeFoot = { T = { lean = 8 }, H = { x = 14 }, RA = { a = V(0.25, 0.92, 0.3), b = V(0, -0.3, 0.95) }, LA = { a = V(-0.3, -0.7, -0.6) }, RL = { x = 52 }, LL = { x = -8 } }
local bladeStab = { T = { lean = 38, y = -0.6 }, H = { x = 22 }, RA = { a = V(0.15, -0.7, -0.7), b = V(0, -0.7, 0.71) }, LA = { a = V(-0.45, -0.65, -0.6) }, RL = { x = 42 }, LL = { x = -12 } }
A.GripBlade = { priority = "Action2", keys = {
	merge(GRIP_START, { t = 0, ease = { "Quad", "Out" } }),
	merge(bladeFoot, { t = 0.4, ease = { "Sine", "InOut" } }),
	merge(bladeFoot, { t = 0.78, ease = { "Cubic", "In" }, T = { lean = -6 } }),
	merge(bladeStab, { t = 1.0, ease = { "Quad", "InOut" } }),
	merge(bladeStab, { t = 1.45, ease = { "Quad", "InOut" } }),
	merge(GRIP_START, { t = 1.9 }),
} }
-- upstart: Cutpurse's Farewell, a crouch, a hand in the collar, a swipe, and a coin flipped after
local upCrouch = { T = { lean = 34, y = -1.35 }, H = { x = 12 }, RA = { a = V(0.62, -0.4, -0.67), b = V(-0.8, 0, -0.55) }, LA = { a = V(-0.1, -0.8, -0.59) }, RL = { x = 80 }, LL = { x = 20 } }
local upWind = { T = { lean = 30, y = -1.35, yaw = -18 }, H = { x = 10 }, RA = { a = V(0.86, -0.2, -0.46), b = V(0.4, 0, -0.9) }, LA = { a = V(-0.1, -0.8, -0.59) }, RL = { x = 80 }, LL = { x = 20 } }
local upSwipe = { T = { lean = 32, y = -1.35, yaw = 22 }, H = { x = 12 }, RA = { a = V(-0.56, -0.65, -0.52), b = V(-0.8, -0.1, 0.56) }, LA = { a = V(-0.2, -0.75, -0.62) }, RL = { x = 80 }, LL = { x = 20 } }
local upCoin = { T = { lean = 8, y = -0.3 }, H = { x = -20 }, RA = { a = V(0.3, 0.5, -0.81), b = V(0, 0.86, 0.5) }, LA = { a = V(-0.2, -0.95, -0.1) }, RL = { x = 20 }, LL = { x = -6 } }
A.GripUpstart = { priority = "Action2", keys = {
	merge(GRIP_START, { t = 0, ease = { "Quad", "Out" } }),
	merge(upCrouch, { t = 0.45, ease = { "Sine", "InOut" } }),
	merge(upWind, { t = 0.98, ease = { "Cubic", "In" } }),
	merge(upSwipe, { t = 1.15, ease = { "Quad", "Out" } }),
	merge(upSwipe, { t = 1.45, ease = { "Quad", "InOut" } }),
	merge(upCoin, { t = 1.85, ease = { "Quad", "InOut" } }),
	merge(upCoin, { t = 2.05, ease = { "Quad", "InOut" } }),
	merge(GRIP_START, { t = 2.4 }),
} }


----- AI: what fighters do besides swinging -----
local S = { "Sine", "InOut" }
local Q = { "Quad", "InOut" }
local QO = { "Quad", "Out" }
-- a quick step to one side (waiting a turn, or out of a blow's way)
A.AISideL = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, RL = {}, LL = {} },
	{ t = 0.12, ease = Q, T = { roll = 10, y = -0.25, lean = 6 }, LL = { z = -24 }, RL = { z = -8 } },
	{ t = 0.3, ease = Q, T = { roll = -6, y = -0.1 }, LL = { z = -6 }, RL = { z = 14 } },
	{ t = 0.45, T = {}, RL = {}, LL = {} },
} }
A.AISideR = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, RL = {}, LL = {} },
	{ t = 0.12, ease = Q, T = { roll = -10, y = -0.25, lean = 6 }, RL = { z = 24 }, LL = { z = 8 } },
	{ t = 0.3, ease = Q, T = { roll = 6, y = -0.1 }, RL = { z = 6 }, LL = { z = -14 } },
	{ t = 0.45, T = {}, RL = {}, LL = {} },
} }
A.AIBackstep = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, RL = {}, LL = {} },
	{ t = 0.12, ease = Q, T = { lean = -10, y = -0.3 }, RL = { x = -28 }, LL = { x = 16 } },
	{ t = 0.3, ease = Q, T = { lean = 8, y = -0.15 }, RL = { x = 10 }, LL = { x = -18 } },
	{ t = 0.45, T = {}, RL = {}, LL = {} },
} }
-- a boot at a raised guard (it lands at 0.24)
A.AIKick = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, RL = {}, LL = {}, LA = P.stanceL.LA },
	{ t = 0.14, ease = { "Cubic", "In" }, T = { lean = 10, y = -0.2, yaw = 12 }, RL = { x = -30 }, LL = { x = 8 }, LA = { a = V(-0.5, -0.6, -0.6) } },
	{ t = 0.24, ease = QO, T = { lean = -16, yaw = -8 }, RL = { x = 84 }, LL = { x = -10 }, LA = { a = V(-0.7, -0.5, 0.5) } },
	{ t = 0.4, ease = Q, T = { lean = -10 }, RL = { x = 70 } },
	{ t = 0.62, T = {}, RL = {}, LL = {}, LA = P.stanceL.LA },
} }
-- from a few strides out: a crouch, the blade over the head, and down (it lands at 0.7)
A.AILeap = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
	{ t = 0.28, ease = { "Cubic", "Out" }, T = { lean = 24, y = -0.7 }, RA = { a = V(0.3, -0.5, 0.8), b = V(0, 0.9, 0.4) }, LA = { a = V(-0.4, -0.6, 0.7) }, RL = { x = 40 }, LL = { x = -30 } },
	{ t = 0.5, ease = Q, T = { lean = -14, y = 0.3 }, RA = { a = V(0.1, 0.98, 0.15), b = V(0, -0.1, 1) }, LA = { a = V(-0.2, 0.9, -0.3) }, RL = { x = -20 }, LL = { x = 30 } },
	{ t = 0.72, ease = { "Cubic", "In" }, T = { lean = 30, y = -0.5 }, RA = { a = V(0.05, -0.55, -0.83), b = V(0, 0.83, -0.55) }, LA = { a = V(-0.3, -0.8, -0.4) }, RL = { x = 35 }, LL = { x = -25 } },
	{ t = 1.15, T = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = {}, LL = {} },
} }
-- crowing: the blade held out and shaken, the free hand beckoning you on
A.AITaunt = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA },
	{ t = 0.22, ease = S, T = { lean = -8, yaw = 8 }, H = { x = 10 }, RA = { a = V(0.85, 0.25, -0.45), b = V(0, 1, 0) }, LA = { a = V(-0.3, -0.05, -0.95) } },
	{ t = 0.42, ease = S, RA = { a = V(0.8, 0.4, -0.45), b = V(-0.2, 1, 0) }, LA = { a = V(-0.3, 0.55, -0.78) } },
	{ t = 0.62, ease = S, RA = { a = V(0.85, 0.25, -0.45), b = V(0.15, 1, 0) }, LA = { a = V(-0.3, -0.05, -0.95) } },
	{ t = 0.82, ease = S, RA = { a = V(0.8, 0.4, -0.45), b = V(-0.2, 1, 0) }, LA = { a = V(-0.3, 0.55, -0.78) } },
	{ t = 1.1, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA },
} }
-- a shout for help (or the alarm): the free hand to the mouth, the head back
A.AIShout = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, H = {}, LA = P.stanceL.LA },
	{ t = 0.2, ease = S, T = { lean = -10 }, H = { x = 18 }, LA = { a = V(0.8, 0.3, -0.5) } },
	{ t = 0.7, ease = S, T = { lean = -12 }, H = { x = 22 }, LA = { a = V(0.8, 0.34, -0.48) } },
	{ t = 0.95, T = {}, H = {}, LA = P.stanceL.LA },
} }
-- "round the back!": the free arm thrown out to point the way
A.AIPoint = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, H = {}, LA = P.stanceL.LA },
	{ t = 0.16, ease = Q, T = { yaw = -14 }, H = { y = 16 }, LA = { a = V(-0.5, 0.15, -0.85) } },
	{ t = 0.5, ease = Q, T = { yaw = -14 }, H = { y = 16 }, LA = { a = V(-0.55, 0.1, -0.83) } },
	{ t = 0.7, T = {}, H = {}, LA = P.stanceL.LA },
} }
-- "halt": the free hand out, flat, and held there
A.AIWarn = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, H = {}, LA = P.stanceL.LA },
	{ t = 0.18, ease = S, T = { lean = 4, yaw = -8 }, H = { x = 2, y = 8 }, LA = { a = V(-0.12, 0.14, -0.98) } },
	{ t = 1.5, ease = S, T = { lean = 5, yaw = -8 }, H = { x = 2, y = 8 }, LA = { a = V(-0.12, 0.2, -0.97) } },
	{ t = 1.8, T = {}, H = {}, LA = P.stanceL.LA },
} }
-- an order heard: the fist to the chest and a short nod
A.AISalute = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, H = {}, LA = P.stanceL.LA },
	{ t = 0.16, ease = Q, T = { lean = 6 }, H = { x = -14 }, LA = { a = V(0.85, -0.4, -0.35) } },
	{ t = 0.55, ease = Q, T = { lean = 4 }, H = { x = -8 }, LA = { a = V(0.85, -0.4, -0.35) } },
	{ t = 0.8, T = {}, H = {}, LA = P.stanceL.LA },
} }
-- a greeting: the free arm up, waving
A.AIWave = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, H = {}, LA = P.stanceL.LA },
	{ t = 0.25, ease = S, H = { x = 4 }, LA = { a = V(-0.55, 0.8, -0.2) } },
	{ t = 0.5, ease = S, LA = { a = V(-0.2, 0.95, -0.2) } },
	{ t = 0.75, ease = S, LA = { a = V(-0.6, 0.78, -0.2) } },
	{ t = 1.0, ease = S, LA = { a = V(-0.2, 0.95, -0.2) } },
	{ t = 1.25, ease = S, LA = { a = V(-0.55, 0.8, -0.2) } },
	{ t = 1.6, T = {}, H = {}, LA = P.stanceL.LA },
} }
-- a cheer when the fight's won: the blade pumped at the sky
A.AICheer = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA },
	{ t = 0.2, ease = S, T = { lean = -6 }, H = { x = 14 }, RA = { a = V(0.5, 0.45, -0.74), b = V(0, 1, 0.1) }, LA = { a = V(-0.5, 0.7, -0.4) } },
	{ t = 0.4, ease = S, RA = { a = V(0.5, 0.75, -0.43), b = V(0, 0.9, 0.5) }, LA = { a = V(-0.4, 0.9, -0.2) } },
	{ t = 0.6, ease = S, RA = { a = V(0.5, 0.45, -0.74), b = V(0, 1, 0.1) }, LA = { a = V(-0.5, 0.7, -0.4) } },
	{ t = 0.8, ease = S, RA = { a = V(0.5, 0.75, -0.43), b = V(0, 0.9, 0.5) }, LA = { a = V(-0.4, 0.9, -0.2) } },
	{ t = 1.1, T = {}, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA },
} }

-- at rest --
-- a slow look about, a hand shading the eyes
A.AILook = { priority = "Action", keys = {
	{ t = 0, ease = S, T = {}, H = {}, LA = P.stanceL.LA },
	{ t = 0.6, ease = S, T = { yaw = 18 }, H = { y = 38, x = 4 }, LA = { a = V(0.7, 0.6, -0.4) } },
	{ t = 1.6, ease = S, T = { yaw = 14 }, H = { y = 30, x = 6 } },
	{ t = 2.4, ease = S, T = { yaw = -18 }, H = { y = -38, x = 4 } },
	{ t = 3.3, ease = S, T = { yaw = -12 }, H = { y = -28 } },
	{ t = 4.0, T = {}, H = {}, LA = P.stanceL.LA },
} }
-- seeing to the blade: held across the body, the free hand drawn along it
local sharpen = { T = { lean = 8 }, H = { x = -22, y = -8 }, RA = { a = V(-0.1, -0.55, -0.83), b = V(-0.95, 0.3, 0) }, LA = { a = V(0.35, -0.5, -0.8) } }
A.AISharpen = { priority = "Action", loop = true, keys = {
	merge(sharpen, { t = 0, ease = S }),
	{ t = 0.5, ease = S, LA = { a = V(-0.15, -0.45, -0.88) } },
	{ t = 0.9, ease = S, LA = { a = V(0.35, -0.5, -0.8) } },
	{ t = 1.4, ease = S, LA = { a = V(-0.15, -0.45, -0.88) } },
	merge(sharpen, { t = 1.8 }),
} }
-- a word with a friend: the free hand talking, a nod now and then
A.AITalk = { priority = "Action", loop = true, keys = {
	{ t = 0, ease = S, T = {}, H = {}, LA = { a = V(-0.35, -0.55, -0.75) } },
	{ t = 0.5, ease = S, T = { yaw = 4 }, H = { x = -8 }, LA = { a = V(-0.5, -0.2, -0.85) } },
	{ t = 1.0, ease = S, H = { x = 4, y = 6 }, LA = { a = V(-0.25, -0.4, -0.88) } },
	{ t = 1.6, ease = S, T = { yaw = -3 }, H = { x = -6 }, LA = { a = V(-0.6, -0.3, -0.75) } },
	{ t = 2.2, T = {}, H = {}, LA = { a = V(-0.35, -0.55, -0.75) } },
} }
-- searching: low, the blade ready, the head sweeping
local search = { T = { lean = 14, y = -0.35, yaw = 16 }, H = { y = 30, x = -4 }, LA = { a = V(-0.5, -0.5, -0.7) } }
A.AISearch = { priority = "Action", loop = true, keys = {
	merge(search, { t = 0, ease = S }),
	{ t = 1.1, ease = S, T = { lean = 14, y = -0.35, yaw = -16 }, H = { y = -30, x = -4 }, LA = { a = V(-0.6, -0.4, -0.7) } },
	merge(search, { t = 2.2 }),
} }
-- bored on a post: the blade's point on the ground, both hands on the pommel, the weight on one leg
local lean = { T = { roll = 4, lean = 5 }, H = { x = -8, y = 12 }, RA = { a = V(-0.3, -0.5, -0.8), b = V(0, -0.85, 0.5) }, LA = { a = V(0.3, -0.5, -0.8) }, RL = { z = 5 }, LL = { z = -3, x = 6 } }
A.AILean = { priority = "Action", loop = true, keys = {
	merge(lean, { t = 0, ease = S }),
	{ t = 1.6, ease = S, T = { roll = 5, lean = 7 }, H = { x = -12, y = -6 } },
	merge(lean, { t = 3.2 }),
} }
-- sat by the fire
local sit = { ground = true, T = { lean = 6 }, H = { x = -6 }, RA = { a = V(0.25, -0.7, -0.65) }, LA = { a = V(-0.25, -0.7, -0.65) }, RL = { x = 82, z = 8 }, LL = { x = 82, z = -8 } }
A.AISit = { priority = "Action", loop = true, keys = {
	merge(sit, { t = 0, ease = S }),
	merge(sit, { t = 1.5, ease = S, T = { lean = 10 }, H = { x = -10, y = 5 } }),
	merge(sit, { t = 3 }),
} }
-- down on a knee (hurt badly, or held there)
local kneel = { ground = true, T = { lean = 20 }, H = { x = -22 }, RA = { a = V(0.35, -0.9, -0.2), b = V(0, 0, -1) }, LA = { a = V(-0.2, -0.6, -0.75) }, RL = { x = 85 }, LL = { x = -75 } }
A.AIKneel = { priority = "Action3", loop = true, keys = {
	merge(kneel, { t = 0, ease = S }),
	merge(kneel, { t = 1.2, ease = S, T = { lean = 24 }, H = { x = -28 } }),
	merge(kneel, { t = 2.4 }),
} }
-- hands to the fire
local warm = { T = { lean = 8 }, H = { x = -10 }, RA = { a = V(0.2, -0.35, -0.9) }, LA = { a = V(-0.2, -0.35, -0.9) } }
A.AIWarm = { priority = "Action", loop = true, keys = {
	merge(warm, { t = 0, ease = S }),
	{ t = 0.9, ease = S, RA = { a = V(0.1, -0.28, -0.95) }, LA = { a = V(-0.1, -0.28, -0.95) } },
	merge(warm, { t = 1.8 }),
} }
-- a stretch: the arms up and back
A.AIStretch = { priority = "Action", keys = {
	{ t = 0, ease = S, T = {}, H = {}, RA = { x = 0 }, LA = { x = 0 } },
	{ t = 0.7, ease = S, T = { lean = -12, y = 0.1 }, H = { x = 24 }, RA = { a = V(0.45, 0.85, 0.25), b = V(0.8, -0.35, 0.3) }, LA = { a = V(-0.45, 0.85, 0.25) } },
	{ t = 1.5, ease = S, T = { lean = -14, y = 0.1, roll = 4 }, H = { x = 26 }, RA = { a = V(0.5, 0.8, 0.3), b = V(0.78, -0.4, 0.3) }, LA = { a = V(-0.4, 0.88, 0.2) } },
	{ t = 2.2, T = {}, H = {}, RA = { x = 0 }, LA = { x = 0 } },
} }

-- squad signs (your free hand; the others answer with AISalute) --
-- follow me: the arm raised, the hand swept back over the shoulder, twice
A.GestFollow = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, LA = P.stanceL.LA },
	{ t = 0.15, ease = Q, T = { yaw = -8 }, LA = { a = V(-0.35, 0.35, -0.87) } },
	{ t = 0.35, ease = Q, LA = { a = V(-0.3, 0.9, 0.2) } },
	{ t = 0.5, ease = Q, LA = { a = V(-0.35, 0.35, -0.87) } },
	{ t = 0.7, ease = Q, LA = { a = V(-0.3, 0.9, 0.2) } },
	{ t = 0.95, T = {}, LA = P.stanceL.LA },
} }
-- hold: the open hand raised, and held
A.GestHold = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, LA = P.stanceL.LA },
	{ t = 0.15, ease = S, T = { lean = -3 }, LA = { a = V(-0.35, 0.93, -0.1) } },
	{ t = 0.75, ease = S, T = { lean = -3 }, LA = { a = V(-0.3, 0.95, -0.1) } },
	{ t = 0.95, T = {}, LA = P.stanceL.LA },
} }
-- attack: the arm thrown forward, pointing
A.GestAttack = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, LA = P.stanceL.LA },
	{ t = 0.1, ease = { "Cubic", "In" }, T = { yaw = 12, lean = -4 }, LA = { a = V(-0.5, 0.5, 0.6) } },
	{ t = 0.24, ease = QO, T = { yaw = -16, lean = 10 }, LA = { a = V(-0.1, 0.05, -1) } },
	{ t = 0.7, ease = Q, T = { yaw = -14, lean = 8 }, LA = { a = V(-0.1, 0.08, -1) } },
	{ t = 0.9, T = {}, LA = P.stanceL.LA },
} }
-- go there: two chops forward
A.GestGo = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, LA = P.stanceL.LA },
	{ t = 0.12, ease = Q, LA = { a = V(-0.3, 0.75, -0.55) } },
	{ t = 0.26, ease = Q, T = { lean = 6 }, LA = { a = V(-0.2, -0.1, -0.97) } },
	{ t = 0.4, ease = Q, T = { lean = 2 }, LA = { a = V(-0.3, 0.75, -0.55) } },
	{ t = 0.54, ease = Q, T = { lean = 6 }, LA = { a = V(-0.2, -0.1, -0.97) } },
	{ t = 0.85, T = {}, LA = P.stanceL.LA },
} }
-- on me: the fist to the chest, twice
A.GestGuard = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, LA = P.stanceL.LA },
	{ t = 0.14, ease = Q, T = { lean = 3 }, LA = { a = V(0.85, -0.4, -0.35) } },
	{ t = 0.3, ease = Q, LA = { a = V(0.5, -0.5, -0.7) } },
	{ t = 0.44, ease = Q, LA = { a = V(0.85, -0.4, -0.35) } },
	{ t = 0.7, ease = Q, LA = { a = V(0.85, -0.4, -0.35) } },
	{ t = 0.9, T = {}, LA = P.stanceL.LA },
} }
-- stand down: the flat hand pressed down, twice
A.GestStand = { priority = "Action", keys = {
	{ t = 0, ease = QO, T = {}, LA = P.stanceL.LA },
	{ t = 0.15, ease = Q, LA = { a = V(-0.4, 0.05, -0.9) } },
	{ t = 0.35, ease = Q, LA = { a = V(-0.4, -0.5, -0.75) } },
	{ t = 0.5, ease = Q, LA = { a = V(-0.4, 0, -0.9) } },
	{ t = 0.7, ease = Q, LA = { a = V(-0.4, -0.5, -0.75) } },
	{ t = 0.95, T = {}, LA = P.stanceL.LA },
} }



----- Brannoc the Tusk: a great maul in both hands -----
-- (the head of the maul is where the blade would be: b points along the haft toward it)
-- (a brute's carry: hunched, the maul hanging from his right fist with its head dragging on the
-- ground behind him, the free fist hanging heavy. Measured on the rig: the haft lies along b squared to
-- the arm, the head 4..6.3 out from the fist; every path to and from this pose was checked clear of his
-- body with scratchpad tuskdrag*.py)
P.tusk = {
	T = { lean = 14, yaw = -10, y = -0.15 },
	H = { x = -12, y = 8 },
	RA = { a = V(0.27, -0.87, -0.4), b = V(0.12, -0.38, 0.92) },
	LA = { a = V(-0.3, -0.9, -0.3) },
	RL = { x = -10, z = 10 },
	LL = { x = 16, z = -10 },
}
-- (after a blow into the ground: the maul hauled out to his right and let trail back)
local TUSK_HAUL = { a = V(0.9, -0.3, -0.23), b = V(0.29, 0.08, 0.95) }
local TQ, TS, TIN, TOUT = { "Quad", "InOut" }, { "Sine", "InOut" }, { "Cubic", "In" }, { "Quad", "Out" }
-- the maul dragging behind him; a slow heave of breath that sinks him lower, his head turning to watch
A.TuskStance = { priority = "Idle", loop = true, keys = {
	merge(P.tusk, { t = 0, ease = TS }),
	merge(P.tusk, { t = 1.7, ease = TS, T = { lean = 14, yaw = -11, y = -0.2 }, H = { x = -9, y = 16 }, LA = { a = V(-0.33, -0.88, -0.34) } }),
	merge(P.tusk, { t = 3.4 }),
} }
-- a heavy tread: the legs and the roll of his weight, nothing of the arms
A.TuskWalk = { priority = "Movement", loop = true, keys = {
	{ t = 0, ease = TS, T = { lean = 14, yaw = -10, roll = 3 }, RL = { x = 26 }, LL = { x = -26 } },
	{ t = 0.25, ease = TS, T = { lean = 14, yaw = -10, y = 0.16 }, RL = { x = 0 }, LL = { x = 0 } },
	{ t = 0.5, ease = TS, T = { lean = 14, yaw = -10, roll = -3 }, RL = { x = -26 }, LL = { x = 26 } },
	{ t = 0.75, ease = TS, T = { lean = 14, yaw = -10, y = 0.16 }, RL = { x = 0 }, LL = { x = 0 } },
	{ t = 1.0, T = { lean = 14, yaw = -10, roll = 3 }, RL = { x = 26 }, LL = { x = -26 } },
} }
-- the crushing overhead: up and back until his spine bows, a held breath, and down into the stones
-- (it lands at 1.11; the maul stays buried a moment after)
local overUp = { T = { lean = -22, y = 0.15 }, H = { x = 22 }, RA = { a = V(0.25, 0.96, 0.15), b = V(0, -0.15, 0.99) }, LA = { a = V(-0.25, 0.96, 0.15) }, RL = { x = -14 }, LL = { x = 14 } }
-- (arms straight down from a bent back, the haft level along the ground ahead, the head in the stones)
local overDown = { T = { lean = 34, y = -0.8 }, H = { x = -10 }, RA = { a = V(0.12, -0.8, -0.59), b = V(0, 0.36, -0.93) }, LA = { a = V(-0.12, -0.8, -0.59) }, RL = { x = 34 }, LL = { x = -28 } }
A.TuskOverhead = { priority = "Action", keys = {
	merge(P.tusk, { t = 0, ease = TOUT }),
	{ t = 0.45, ease = TS, T = { lean = -10, y = 0.05 }, H = { x = 14 }, RA = { a = V(0.3, 0.6, -0.74), b = V(0, 0.75, 0.66) }, LA = { a = V(-0.25, 0.6, -0.76) }, RL = { x = -14 }, LL = { x = 14 } },
	merge(overUp, { t = 1.0, ease = TIN }),
	merge(overDown, { t = 1.11, ease = TS }),
	merge(overDown, { t = 1.55, ease = TQ, T = { lean = 31, y = -0.75 } }),
	merge(P.tusk, { t = 1.86, ease = TS, T = { lean = 20, y = -0.35 }, H = { x = -10 }, RA = TUSK_HAUL }),
	merge(P.tusk, { t = 2.17 }),
} }
-- the sweep: wound round to his left, then all the way through, level with your ribs (it lands at 1.0)
A.TuskSweep = { priority = "Action", keys = {
	merge(P.tusk, { t = 0, ease = TOUT }),
	{ t = 0.25, ease = TS, T = { yaw = 18, lean = 10, y = -0.1 }, H = { y = -14 }, RA = { a = V(0.3, -0.51, -0.81), b = V(0, 0.86, -0.51) }, LA = { a = V(-0.35, -0.6, -0.72) } },
	{ t = 0.5, ease = TS, T = { yaw = 55, lean = 8, y = -0.25 }, H = { y = -40 }, RA = { a = V(-0.35, -0.3, -0.86), b = V(-0.8, 0.2, 0.55) }, LA = { a = V(-0.75, -0.3, -0.59) }, RL = { x = 10, z = 8 }, LL = { x = -6, z = -9 } },
	{ t = 0.85, ease = TIN, T = { yaw = 78, lean = 10, y = -0.35 }, H = { y = -55 }, RA = { a = V(-0.45, -0.25, -0.81), b = V(-0.7, 0.2, 0.65) }, LA = { a = V(-0.8, -0.25, -0.55) } },
	{ t = 0.95, ease = { "Linear", "In" }, T = { yaw = 0, lean = 16, y = -0.4 }, H = { y = 0 }, RA = { a = V(0.75, -0.3, -0.58), b = V(-0.6, 0, -0.8) }, LA = { a = V(0.2, -0.35, -0.92) } },
	{ t = 1.08, ease = TOUT, T = { yaw = -85, lean = 12, y = -0.3 }, H = { y = 40 }, RA = { a = V(0.9, -0.25, -0.35), b = V(0.75, 0.1, 0.65) }, LA = { a = V(0.55, -0.3, -0.78) }, RL = { x = -10, z = 8 }, LL = { x = 18, z = -9 } },
	{ t = 1.4, ease = TQ, T = { yaw = -96, lean = 10, y = -0.25 }, H = { y = 46 } },
	merge(P.tusk, { t = 2.05 }),
} }
-- the gore: head down behind the tusks and a short charge, the maul trailing (it lands at 0.6)
A.TuskGore = { priority = "Action", keys = {
	merge(P.tusk, { t = 0, ease = TOUT }),
	{ t = 0.35, ease = TS, T = { lean = 26, y = -0.7 }, H = { x = 24 }, RA = { a = V(0.5, -0.6, 0.62), b = V(-0.6, 0.25, 0.76) }, LA = { a = V(-0.5, -0.6, 0.62) }, RL = { x = 30 }, LL = { x = -30 } },
	{ t = 0.5, ease = TIN, T = { lean = 30, y = -0.8 }, H = { x = 28 }, RL = { x = 38 }, LL = { x = -34 } },
	{ t = 0.62, ease = TOUT, T = { lean = 44, y = -0.55 }, H = { x = 36 }, RL = { x = -40 }, LL = { x = 44 } },
	{ t = 0.95, ease = TQ, T = { lean = 30, y = -0.4 }, H = { x = 20 }, RL = { x = -14 }, LL = { x = 18 } },
	merge(P.tusk, { t = 1.45 }),
} }
-- the rising blow: the head dragged low behind him and ripped up through the ground (it lands at 0.8)
A.TuskUpper = { priority = "Action", keys = {
	merge(P.tusk, { t = 0, ease = TOUT }),
	{ t = 0.45, ease = TS, T = { lean = 28, yaw = 34, y = -0.65 }, H = { y = -20 }, RA = { a = V(0.3, -0.2, 0.93), b = V(0, -0.97, -0.2) }, LA = { a = V(0.1, -0.85, 0.5) }, RL = { x = 22 }, LL = { x = -18 } },
	{ t = 0.7, ease = TIN, T = { lean = 32, yaw = 38, y = -0.75 }, H = { y = -24 } },
	{ t = 0.8, ease = TOUT, T = { lean = -16, yaw = -22, y = 0.25 }, H = { y = 10, x = 10 }, RA = { a = V(0.2, 0.3, -0.93), b = V(0, 0.95, 0.3) }, LA = { a = V(-0.15, 0.3, -0.94) }, RL = { x = -12 }, LL = { x = 16 } },
	{ t = 1.0, ease = TQ, T = { lean = -22, yaw = -26, y = 0.2 }, RA = { a = V(0.2, 0.95, -0.2), b = V(0, 0.2, 0.98) }, LA = { a = V(-0.2, 0.9, -0.3) } },
	merge(P.tusk, { t = 1.7 }),
} }
-- the blood crescent: the maul drawn back level over his shoulder, a hand out to sight along, and
-- the moon-blade cut loose across the ground (it leaves at 1.02)
A.TuskCrescent = { priority = "Action", keys = {
	merge(P.tusk, { t = 0, ease = TOUT }),
	{ t = 0.5, ease = TS, T = { yaw = 48, lean = -6 }, H = { y = -30 }, RA = { a = V(0.9, 0.35, 0.2), b = V(0, 0.1, 0.99) }, LA = { a = V(-0.35, 0.15, -0.92) }, RL = { x = -10, z = 8 }, LL = { x = 12, z = -9 } },
	{ t = 0.9, ease = TIN, T = { yaw = 58, lean = -8 }, H = { y = -36 }, RA = { a = V(0.9, 0.3, 0.15), b = V(0.1, 0.05, 0.99) } },
	{ t = 1.02, ease = TOUT, T = { yaw = -46, lean = 14, y = -0.3 }, H = { y = 30 }, RA = { a = V(-0.35, -0.35, -0.92), b = V(-0.93, 0.1, 0.05) }, LA = { a = V(-0.75, -0.45, 0.48) }, RL = { x = 16, z = 8 }, LL = { x = -12, z = -9 } },
	{ t = 1.35, ease = TQ, T = { yaw = -52, lean = 12, y = -0.25 } },
	merge(P.tusk, { t = 1.66, ease = TS, T = { yaw = -30, lean = 12, y = -0.2 }, RA = { a = V(0.46, -0.6, -0.66), b = V(0.89, 0.24, 0.39) } }),
	merge(P.tusk, { t = 1.95 }),
} }
-- moonfall: the maul planted upright, a hand raised to the sky, held, and dragged down (it falls at 1.45)
A.TuskMoonCall = { priority = "Action", keys = {
	merge(P.tusk, { t = 0, ease = TOUT }),
	{ t = 0.5, ease = TS, T = { lean = -8, yaw = 0 }, H = { x = 28, y = 0 }, RA = { a = V(0.3, -0.25, -0.92), b = V(0, 1, 0) }, LA = { a = V(-0.4, 0.9, -0.15) }, RL = { x = -4, z = 10 }, LL = { x = -4, z = -10 } },
	{ t = 0.9, ease = TS, T = { lean = -12 }, H = { x = 34 }, LA = { a = V(-0.3, 0.95, 0.05) } },
	{ t = 1.3, ease = TIN, T = { lean = -13 }, H = { x = 36 }, LA = { a = V(-0.45, 0.88, -0.1) } },
	{ t = 1.45, ease = TOUT, T = { lean = 12, y = -0.3 }, H = { x = -6 }, LA = { a = V(-0.25, -0.4, -0.88) } },
	{ t = 1.9, ease = TQ, T = { lean = 10, y = -0.25 } },
	merge(P.tusk, { t = 2.6 }),
} }
-- the blood moon rises: arms thrown wide, chest to the sky, a roar that goes on, then the maul
-- driven into the ground (the ground answers at 1.8)
local roar = { T = { lean = -20, y = 0.1 }, H = { x = 34 }, RA = { a = V(0.85, 0.15, 0.5), b = V(0.45, 0.85, 0.25) }, LA = { a = V(-0.85, 0.15, 0.5) }, RL = { x = -6, z = 14 }, LL = { x = -6, z = -14 } }
A.TuskBloodMoon = { priority = "Action", keys = {
	merge(P.tusk, { t = 0, ease = TOUT }),
	merge(roar, { t = 0.45, ease = TS }),
	merge(roar, { t = 0.8, ease = TS, T = { lean = -24, y = 0.1, roll = 3 }, H = { x = 38, y = 6 } }),
	merge(roar, { t = 1.2, ease = TS, T = { lean = -22, y = 0.1, roll = -3 }, H = { x = 36, y = -6 } }),
	merge(roar, { t = 1.6, ease = TIN, T = { lean = -26, y = 0.12 }, H = { x = 40 } }),
	merge(overDown, { t = 1.8, ease = TS }),
	merge(overDown, { t = 2.2, ease = TQ, T = { lean = 31, y = -0.75 } }),
	merge(P.tusk, { t = 2.5, ease = TS, T = { lean = 20, y = -0.35 }, H = { x = -10 }, RA = TUSK_HAUL }),
	merge(P.tusk, { t = 2.8 }),
} }
-- a roar on its own (he's come through the gate; a blow has landed)
A.TuskRoar = { priority = "Action", keys = {
	merge(P.tusk, { t = 0, ease = TOUT }),
	merge(roar, { t = 0.35, ease = TS }),
	merge(roar, { t = 0.7, ease = TS, T = { lean = -24, y = 0.1, roll = 3 }, H = { x = 38, y = 6 } }),
	merge(roar, { t = 1.0, ease = TQ, T = { lean = -22, y = 0.1, roll = -3 }, H = { x = 36, y = -6 } }),
	merge(P.tusk, { t = 1.4 }),
} }
-- a leap: a crouch, the maul over his head at the top of it, and down (it lands at 0.72)
A.TuskLeap = { priority = "Action", keys = {
	merge(P.tusk, { t = 0, ease = TOUT }),
	{ t = 0.28, ease = { "Cubic", "Out" }, T = { lean = 26, y = -0.8 }, RA = { a = V(0.3, -0.2, 0.93), b = V(0, -0.97, -0.2) }, LA = { a = V(-0.35, -0.6, 0.7) }, RL = { x = 42 }, LL = { x = -32 } },
	merge(overUp, { t = 0.5, ease = TIN, T = { lean = -16, y = 0.3 }, RL = { x = -22 }, LL = { x = 30 } }),
	merge(overDown, { t = 0.72, ease = TQ }),
	merge(P.tusk, { t = 0.95, ease = TS, T = { lean = 20, y = -0.35 }, H = { x = -10 }, RA = TUSK_HAUL }),
	merge(P.tusk, { t = 1.15 }),
} }



-- held upright over the black water by the roots: the skull bowed to it, the arms drawn a little out
local hang = { T = { lean = 10 }, H = { x = -34 }, RA = { a = V(0.42, -0.86, 0.28), b = V(0, 0, -1) }, LA = { a = V(-0.42, -0.86, 0.28), b = V(0, 0, -1) }, RL = { x = -6, z = 5 }, LL = { x = 4, z = -5 } }
A.RiseHang = { priority = "Action4", loop = true, keys = {
	merge(hang, { t = 0, ease = { "Sine", "InOut" } }),
	merge(hang, { t = 2, ease = { "Sine", "InOut" }, T = { lean = 12, roll = 2 }, H = { x = -37, y = 4 } }),
	merge(hang, { t = 4 }),
} }


----- Walking, sneaking, and the blade in the back -----
-- A walk of its own (until now a walk was the run's four-pose stride played slowly, which read as a
-- stiff march). Eight poses a cycle: the weight drops just after each foot lands and rises over the
-- standing leg, the hips sway toward the leg that swings, the shoulders turn against the hips, the
-- head stays level and on the road, and the arms swing wide of the body. Heavy, unhurried, set.
-- arms(s) gives the arms for leg phase s (+1 right leg forward, -1 left), as the runs do.
local function stride(o, arms)
	local keys = {}
	local n = 8
	for i = 0, n do
		local p = i / n
		local s = math.cos(p * math.pi * 2) -- +1 right leg forward, -1 left leg forward
		local q = math.sin(p * math.pi * 2) -- +1 as the left leg swings through, -1 the right
		local drop = math.cos((p - 0.09) * math.pi * 4) -- +1 just after a foot lands, -1 over the standing leg
		local ra, la = arms(s)
		table.insert(keys, {
			t = p * (o.cycle or 0.78),
			ease = { "Sine", "InOut" },
			T = { lean = o.lean + drop * 0.8, y = -o.bob * 0.5 - drop * o.bob, yaw = -s * o.twist, roll = q * o.sway },
			H = { x = (o.head or 0) + o.lean, y = s * o.twist * 0.8, z = -q * o.sway * 0.7 },
			RA = ra,
			LA = la,
			-- legs hang from the torso, so they swing about its lean (and half against its sway)
			RL = { x = o.lean + s * o.stride, z = -q * o.sway * 0.5 },
			LL = { x = o.lean - s * o.stride, z = -q * o.sway * 0.5 },
		})
	end
	return { priority = "Movement", loop = true, keys = keys }
end
-- (heavier, with a swagger: a slow cadence, the shoulders rolling, the hips swaying, the chin down)
local TOUGH = { lean = 7, bob = 0.11, twist = 11, sway = 5, stride = 30, head = -4, cycle = 0.86 }
local function tough(more)
	return merge(TOUGH, more or {})
end
-- blade put away: both arms swing, wide of the body
A.WalkFree = stride(tough(), function(s)
	return swing(1, s, 32, 0.3), swing(-1, s, 32, 0.3)
end)
-- each origin's carriage of the blade, at a walk (the runs' arms, quieter)
A.WalkNoble = stride(tough({ lean = 3, twist = 5, head = -2 }), function(s)
	return { a = V(0.24, -0.7 - 0.03 * s, -0.67 + 0.08 * s), b = V(-0.05, 0.92, -0.35) }, swing(-1, s, 22, 0.2)
end)
A.WalkBlade = stride(tough({ lean = 7 }), function(s)
	return trailing(swing(1, s, 16)), swing(-1, s, 28, 0.2)
end)
A.WalkRunaway = stride(tough({ lean = 10, bob = 0.07, head = 3 }), function(s)
	return { a = V(0.32, -0.85, -0.42 + 0.07 * s), b = V(0.05, -0.15, -0.99) }, swing(-1, s, 30, 0.2)
end)
A.WalkUpstart = stride(tough({ lean = 4, twist = 9, sway = 4 }), function(s)
	return { a = V(0.3, -0.35 - 0.03 * s, -0.88), b = V(0, 0.55, 0.83) }, swing(-1, s, 26, 0.24)
end)
A.WalkG = stride(tough({ lean = 6, twist = 3 }), function(s)
	return { a = V(-0.2, -0.6 - 0.02 * s, -0.77), b = V(-0.45, 0.75, 0.48) }, { a = V(0.25, -0.65 - 0.02 * s, -0.72), b = V(-0.45, 0.75, 0.48) }
end)
A.WalkS = stride(tough({ lean = 6, twist = 4 }), function(s)
	return trailing(swing(1, s, 16)), { a = V(0.35, -0.45 - 0.02 * s, -0.82), b = V(0.1, 0.99, 0) }
end)

-- everyone else's walk gets the same legs and hips (their arms stay with whatever they carry).
-- The old one is kept as WalkOld.
A.WalkOld = A.Walk
do
	local walk = stride({ lean = 3, bob = 0.07, twist = 4, sway = 2.5, stride = 28, cycle = 0.8 }, function(s)
		return nil, swing(-1, s, 22, 0.16)
	end)
	for _, k in walk.keys do
		k.H = nil
	end
	A.Walk = walk
end

-- sneaking: low on a long stride, turned a little side-on, the free hand feeling the way and the
-- blade held back and low. (Legs are given in the world, forward +; the contact poses stand on the ground.)
local SI = { "Sine", "InOut" }
local prowlArms = { RA = { a = V(0.42, -0.86, 0.28), b = V(0.1, 0.2, -0.97) }, LA = { a = V(-0.35, -0.6, -0.72) } }
local function prowl(right: number, left: number, extra)
	return merge({ T = { lean = 26, yaw = -10 }, H = { x = -18, y = 8 }, RA = prowlArms.RA, LA = prowlArms.LA, RL = { x = 26 + right, z = 2 }, LL = { x = 26 + left, z = -2 } }, extra)
end
A.SneakIdle = { priority = "Movement", loop = true, keys = {
	prowl(46, -42, { t = 0, ease = SI, ground = true }),
	prowl(46, -42, { t = 1.6, ease = SI, ground = true, T = { lean = 28, yaw = -6 }, H = { x = -20, y = -10 } }),
	prowl(46, -42, { t = 3.2, ground = true }),
} }
A.Sneak = { priority = "Movement", loop = true, keys = {
	prowl(48, -40, { t = 0, ease = SI, ground = true }),
	prowl(6, 2, { t = 0.275, ease = SI, T = { lean = 27, yaw = -4, y = -0.22 }, LA = { a = V(-0.3, -0.72, -0.62) } }),
	prowl(-40, 48, { t = 0.55, ease = SI, ground = true, T = { lean = 26, yaw = 2 } }),
	prowl(2, 6, { t = 0.825, ease = SI, T = { lean = 27, yaw = -4, y = -0.22 }, LA = { a = V(-0.38, -0.5, -0.78) } }),
	prowl(48, -40, { t = 1.1, ground = true }),
} }

-- the blade in the back: up out of the crouch behind him, the free hand round to his mouth, the
-- blade driven up under the ribs (it goes in at 0.42), held, and let down
A.Backstab = { priority = "Action3", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = { lean = 20, y = -0.45 }, H = { x = -10 }, RA = { a = V(0.3, -0.9, 0.3), b = V(0, 0.15, -0.99) }, LA = { a = V(-0.3, -0.5, -0.8) }, RL = { x = 46 }, LL = { x = -22 } },
	{ t = 0.22, ease = { "Cubic", "In" }, T = { lean = 6, y = -0.12, yaw = -20 }, H = { x = 4, y = 10 }, RA = { a = V(0.34, -0.9, 0.26), b = V(0, 0.2, -0.98) }, LA = { a = V(-0.2, 0.3, -0.93), b = V(0.9, 0.3, -0.3) }, RL = { x = 30 }, LL = { x = -18 } },
	{ t = 0.42, ease = { "Quad", "Out" }, T = { lean = 16, y = -0.1, yaw = 18 }, H = { x = -6, y = -8 }, RA = { a = V(0.12, -0.3, -0.95), b = V(0, 0.95, -0.3) }, LA = { a = V(0.25, 0.4, -0.88), b = V(0.9, 0.3, -0.3) }, RL = { x = 34 }, LL = { x = -26 } },
	{ t = 0.8, ease = SI, T = { lean = 18, y = -0.16, yaw = 14 }, H = { x = -10, y = -6 }, RA = { a = V(0.12, -0.36, -0.93), b = V(0, 0.93, -0.36) }, LA = { a = V(0.25, 0.3, -0.92), b = V(0.9, 0.3, -0.3) }, RL = { x = 34 }, LL = { x = -26 } },
	{ t = 1.1, T = { lean = 12, y = -0.3 }, H = {}, RA = P.stanceL.RA, LA = P.stanceL.LA, RL = { x = 24 }, LL = { x = -16 } },
} }
-- and the one it's in: the back arches, the hands fly open, and he folds
A.Stabbed = { priority = "Action4", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, H = {}, RL = {}, LL = {} },
	{ t = 0.2, ease = { "Quad", "Out" }, T = { lean = -6, y = 0.05 }, H = { x = 14 }, LA = { a = V(-0.5, -0.6, -0.6) }, RL = { x = 4 }, LL = { x = -4 } },
	{ t = 0.5, ease = SI, T = { lean = -16, y = 0.12 }, H = { x = 30, y = 8 }, RA = { a = V(0.75, -0.5, -0.4) }, LA = { a = V(-0.75, -0.45, -0.45) }, RL = { x = -6 }, LL = { x = 8 } },
	{ t = 0.95, T = { lean = 10, y = -0.5 }, H = { x = -20 }, RA = { a = V(0.4, -0.9, 0.1) }, LA = { a = V(-0.4, -0.9, 0.1) }, RL = { x = 30 }, LL = { x = -10 } },
} }

----- The deathbed: the heirloom takes hold; the bells -----
-- gripped: the thorns close on him. He is pulled up taut and shakes, folds over it, and comes up
-- changed, looking at his own hand. (Legs hang from the torso, so they are given about its lean.)
A.HeirGripped = { priority = "Action4", keys = {
	{ t = 0, ease = { "Quad", "Out" }, T = {}, H = {}, RA = { x = 0 }, LA = { x = 0 }, RL = {}, LL = {} },
	{ t = 0.22, ease = { "Quad", "Out" }, T = { lean = -12, y = 0.1 }, H = { x = 26 }, RA = { a = V(0.7, -0.6, 0.3) }, LA = { a = V(-0.7, -0.6, 0.3) }, RL = { x = -17 }, LL = { x = -7 } },
	{ t = 0.6, ease = SI, T = { lean = -15, y = 0.14, roll = 2 }, H = { x = 32, y = 6 }, RA = { a = V(0.78, -0.5, 0.36) }, LA = { a = V(-0.74, -0.56, 0.3) }, RL = { x = -20 }, LL = { x = -10 } },
	{ t = 0.95, ease = SI, T = { lean = -13, y = 0.1, roll = -2 }, H = { x = 28, y = -6 }, RA = { a = V(0.72, -0.58, 0.3) }, LA = { a = V(-0.8, -0.48, 0.36) }, RL = { x = -18 }, LL = { x = -8 } },
	{ t = 1.3, ease = SI, T = { lean = -15, y = 0.14, roll = 2 }, H = { x = 32, y = 5 }, RA = { a = V(0.78, -0.5, 0.36) }, LA = { a = V(-0.74, -0.56, 0.3) }, RL = { x = -20 }, LL = { x = -10 } },
	{ t = 1.9, ease = SI, ground = true, T = { lean = 22 }, H = { x = -24 }, RA = { a = V(-0.3, -0.55, -0.78) }, LA = { a = V(0.3, -0.55, -0.78) }, RL = { x = 34 }, LL = { x = 8 } },
	{ t = 2.5, ease = SI, ground = true, T = { lean = 18 }, H = { x = -20 }, RA = { a = V(-0.3, -0.5, -0.8) }, LA = { a = V(0.3, -0.5, -0.8) }, RL = { x = 30 }, LL = { x = 6 } },
	{ t = 3.2, ease = SI, T = { lean = 2 }, H = { x = -16, y = -10 }, RA = { a = V(-0.1, -0.3, -0.95), b = V(0, 0.95, -0.3) }, LA = { a = V(-0.2, -0.95, -0.1) }, RL = { x = 5 }, LL = { x = -1 } },
	{ t = 4.1, ease = SI, T = { lean = 2 }, H = { x = -18, y = -10 }, RA = { a = V(-0.1, -0.26, -0.96), b = V(0, 0.96, -0.26) }, LA = { a = V(-0.2, -0.95, -0.1) }, RL = { x = 5 }, LL = { x = -1 } },
	{ t = 4.7, T = {}, H = {}, RA = { x = 0 }, LA = { x = 0 }, RL = {}, LL = {} },
} }
-- the bells: he starts, and looks round at the door (s = 1 it's on his left, -1 on his right), the
-- far hand coming up to the stone at his chest; held until the scene runs him out
local function alarm(s: number)
	local function pose(t: number, ease, lean: number, yaw: number, look: number, out: number, up: number, legs: number)
		local near = { a = V(-0.6 * s, -0.75, out) }
		local far = { a = V(-0.35 * s, up, -0.88), b = V(0, 0.9, -0.4) }
		return { t = t, ease = ease, T = { lean = lean, yaw = yaw * s }, H = { x = 6, y = look * s }, LA = if s > 0 then near else far, RA = if s > 0 then far else near, RL = { x = lean + legs * s }, LL = { x = lean - legs * s } }
	end
	return { priority = "Action4", keys = {
		{ t = 0, ease = { "Quad", "Out" }, T = {}, H = {}, RA = { x = 0 }, LA = { x = 0 }, RL = {}, LL = {} },
		pose(0.14, { "Quad", "Out" }, -8, 6, 40, 0.1, -0.7, 3),
		pose(0.5, SI, -4, 28, 58, 0.25, -0.3, 8),
		pose(1.6, SI, -3, 30, 60, 0.28, -0.26, 8),
		pose(4, nil, -4, 28, 58, 0.25, -0.3, 8),
	} }
end
A.HeirAlarmL = alarm(1)
A.HeirAlarmR = alarm(-1)

-- the man in the black water, laid out as on a tomb: the hands folded on the hilt at his belt, the
-- blade down the length of him, the head straight, the feet together; he breathes
local effigy = { T = {}, H = {}, RA = { a = V(-0.72, -0.62, -0.42), b = V(0, 0.4, -0.9) }, LA = { a = V(0.72, -0.62, -0.42), b = V(0, 0.4, -0.9) }, RL = { x = 0, z = 1 }, LL = { x = 0, z = -1 } }
A.EffigyLie = { priority = "Action4", loop = true, keys = {
	merge(effigy, { t = 0, ease = SI }),
	merge(effigy, { t = 2.2, ease = SI, T = { lean = 1 }, RA = { a = V(-0.72, -0.6, -0.44), b = V(0, 0.4, -0.9) }, LA = { a = V(0.72, -0.6, -0.44), b = V(0, 0.4, -0.9) } }),
	merge(effigy, { t = 4.4 }),
} }

-- taking it: both hands come up cupped before the chest, the head bowed to them (held until it is his)
local cup = { T = { lean = 5 }, H = { x = -16 }, RA = { a = V(-0.75, -0.3, -0.58) }, LA = { a = V(0.75, -0.3, -0.58) }, RL = { x = 5 }, LL = { x = 5 } }
A.HeirTake = { priority = "Action4", keys = {
	{ t = 0, ease = SI, T = {}, H = {}, RA = { x = 0 }, LA = { x = 0 }, RL = {}, LL = {} },
	merge(cup, { t = 0.7, ease = SI }),
	merge(cup, { t = 8 }),
} }
-- and putting it on: he looks at it lying in his hands, lifts it to his throat, and lets his arms fall
A.HeirWear = { priority = "Action4", keys = {
	merge(cup, { t = 0, ease = SI }),
	merge(cup, { t = 0.55, ease = SI, H = { x = -24 } }),
	{ t = 1.25, ease = SI, T = { lean = 1 }, H = { x = -8 }, RA = { a = V(-0.62, 0.32, -0.72) }, LA = { a = V(0.62, 0.32, -0.72) }, RL = { x = 1 }, LL = { x = 1 } },
	{ t = 1.6, ease = SI, T = { lean = 1 }, H = { x = -4 }, RA = { a = V(-0.6, 0.36, -0.7) }, LA = { a = V(0.6, 0.36, -0.7) }, RL = { x = 1 }, LL = { x = 1 } },
	{ t = 2.4, T = {}, H = {}, RA = { x = 0 }, LA = { x = 0 }, RL = {}, LL = {} },
} }

----- The fall: what was done to you, played out (the stages in workspace.Memories) -----
-- Each actor's part in a stage is one long animation on that stage's own clock, its last pose held
-- (a key far past the end), so a stage can be frozen at any second for the awakening's flashes.
local QO = { "Quad", "Out" }
local HOLD = 40
-- 1. the swords. You, face down in the yard where you fell. You stir, drag an arm under you and lift
-- your head to the captain. The two standing over you put their blades down through your back (5.4,
-- 6.4): each one jerks your chest off the ground. You sag; his boots stop before your face and you
-- look up once more (7.45); his own blade comes down between your shoulders (7.75); and that is all.
-- lift: the chest raised off the ground, degrees. head: lifted (+ looks up). turn: to the side.
local function prone(lift: number, head: number, turn: number, more)
	return merge({ T = { lean = 90 - lift, y = -2.5 + lift * 0.015 }, H = { x = head, y = turn }, RA = { a = V(0.3, 0.94, -0.06) }, LA = { a = V(-0.78, 0.6, -0.08) }, RL = { x = -3, z = 5 }, LL = { x = 5, z = -7 } }, more or {})
end
local propped = { a = V(-0.6, 0.62, -0.5) } -- (the left arm under him, pushing up)
local clawing = { a = V(0.5, 0.86, 0.06) }
A.FallHero = { priority = "Action4", keys = {
	prone(0, 6, 50, { t = 0, ease = SI }),
	prone(2, 9, 46, { t = 0.9, ease = SI }),
	prone(5, 20, 22, { t = 1.7, ease = SI, RA = { a = V(0.22, 0.97, -0.04) } }),
	prone(12, 42, 4, { t = 2.6, ease = SI, LA = propped }),
	prone(13, 45, 0, { t = 3.6, ease = SI, LA = propped }),
	prone(11, 40, -2, { t = 4.6, ease = SI, LA = propped }),
	prone(10, 38, 0, { t = 5.25, ease = QO, LA = propped }),
	prone(17, 60, -8, { t = 5.42, ease = SI, RA = clawing, LA = propped }),
	prone(7, 26, 8, { t = 6.0, ease = SI, LA = propped }),
	prone(5, 20, 12, { t = 6.25, ease = QO, LA = propped }),
	prone(15, 56, 6, { t = 6.42, ease = SI, RA = clawing, LA = propped }),
	prone(3, 12, 32, { t = 7.05, ease = SI }),
	prone(8, 38, 6, { t = 7.5, ease = SI, LA = propped }),
	prone(9, 42, 0, { t = 7.7, ease = QO, LA = propped }),
	prone(11, 28, 0, { t = 7.84, ease = SI, RA = clawing }),
	prone(2, 6, 38, { t = 8.4, ease = SI }),
	prone(0, 0, 55, { t = 9.1, ease = SI, RA = { a = V(0.45, 0.88, -0.03) }, LA = { a = V(-0.82, 0.4, -0.03) } }),
	prone(0, 0, 55, { t = HOLD, RA = { a = V(0.45, 0.88, -0.03) }, LA = { a = V(-0.82, 0.4, -0.03) } }),
} }
-- the men standing over you. The sword's point rests by his boot; then up before his face in both
-- hands, and straight down (a blade stands square to the arm, so the arms go out level and the lean
-- of the body drives it): home at +0.5, left in you at +0.75, the hands let go, and he straightens.
local ready = { T = { lean = 5 }, H = { x = -34 }, RA = { a = V(0.15, -0.55, -0.82), b = V(0, -0.83, 0.56) }, LA = { a = V(-0.15, -0.97, -0.1) }, RL = { x = 5 }, LL = { x = 5 } }
local emptied = { T = { lean = 4 }, H = { x = -30 }, RA = { a = V(0.2, -0.95, -0.2) }, LA = { a = V(-0.15, -0.97, -0.1) }, RL = { x = 4 }, LL = { x = 4 } }
local function plunge(at: number, before)
	local keys = before or { merge(ready, { t = 0, ease = SI }), merge(ready, { t = at, ease = SI }) }
	for _, k in {
		{ t = at + 0.14, ease = SI, T = { lean = 2, y = -0.12 }, H = { x = -36 }, RA = { a = V(0.1, -0.2, -0.97), b = V(0, -0.97, 0.2) }, LA = { a = V(0.2, -0.3, -0.93) }, RL = { x = 8 }, LL = { x = -2 } },
		{ t = at + 0.32, ease = { "Cubic", "In" }, T = { lean = -5, y = 0.06 }, H = { x = -40 }, RA = { a = V(0.05, 0.5, -0.86), b = V(0, -0.86, -0.5) }, LA = { a = V(0.36, 0.46, -0.81) }, RL = { x = -3 }, LL = { x = -7 } },
		{ t = at + 0.5, ease = QO, T = { lean = 20, y = -0.35, z = -0.3 }, H = { x = -44 }, RA = { a = V(0.05, 0.34, -0.94), b = V(0, -0.94, -0.34) }, LA = { a = V(0.38, 0.3, -0.88) }, RL = { x = 38 }, LL = { x = 4 } },
		{ t = at + 0.75, ease = SI, T = { lean = 26, y = -0.52, z = -0.3 }, H = { x = -44 }, RA = { a = V(0.05, 0.44, -0.9), b = V(0, -0.9, -0.44) }, LA = { a = V(0.38, 0.4, -0.84) }, RL = { x = 48 }, LL = { x = 8 } },
		{ t = at + 1.3, ease = SI, T = { lean = 24, y = -0.48, z = -0.3 }, H = { x = -42 }, RA = { a = V(0.05, 0.42, -0.91) }, LA = { a = V(0.38, 0.38, -0.85) }, RL = { x = 44 }, LL = { x = 8 } },
		merge(emptied, { t = at + 2.0, ease = SI, T = { lean = 8, y = -0.1 } }),
		merge(emptied, { t = at + 2.7, ease = SI }),
	} do
		table.insert(keys, k)
	end
	return keys
end
local function stands(keys)
	table.insert(keys, merge(emptied, { t = HOLD }))
	return { priority = "Action4", keys = keys }
end
A.FallGuardA = stands(plunge(4.9))
A.FallGuardB = stands(plunge(5.9))
-- the captain: his sword low, the other hand behind him, looking down at you; the nod that sets them
-- on; then he comes himself (the stage walks him in from 6.7), stands over your head, and puts his own
-- blade down between your shoulders at 7.75; and he turns away from what is left
local watch = { T = { lean = -3 }, H = { x = -14 }, RA = { a = V(0.15, -0.55, -0.82), b = V(0, -0.83, 0.56) }, LA = { a = V(-0.28, -0.72, 0.6) }, RL = { x = 4 }, LL = { x = -4 } }
local done = { T = { lean = -2, yaw = -70 }, H = { x = -2, y = -20 }, RA = { a = V(0.2, -0.95, -0.2) }, LA = { a = V(-0.28, -0.72, 0.6) }, RL = { x = 4 }, LL = { x = -4 } }
do
	local keys = plunge(7.25, {
		merge(watch, { t = 0, ease = SI }),
		merge(watch, { t = 4.3, ease = SI }),
		merge(watch, { t = 4.55, ease = SI, H = { x = -30 } }),
		merge(watch, { t = 4.95, ease = SI }),
		merge(watch, { t = 6.7, ease = SI }),
		merge(watch, { t = 6.87, ease = SI, T = { lean = 4 }, RL = { x = 30 }, LL = { x = -22 } }),
		merge(watch, { t = 7.04, ease = SI, T = { lean = 4 }, RL = { x = -18 }, LL = { x = 30 } }),
		merge(watch, { t = 7.25, ease = SI, T = { lean = 3 }, H = { x = -38 } }),
	})
	table.insert(keys, merge(done, { t = 10.4, ease = SI }))
	table.insert(keys, merge(done, { t = HOLD }))
	A.FallCaptain = { priority = "Action4", keys = keys }
end

-- 2. the ditch. Your body, limp (the stage rolls it); the man who puts his boot to it; the one with
-- the torch held up to see it done
local limp = { T = {}, H = { x = -20, y = 30 }, RA = { a = V(0.45, -0.25, 0.86) }, LA = { a = V(-0.8, 0.4, 0.2) }, RL = { x = 10 }, LL = { x = -8 } }
A.DitchLimp = { priority = "Action4", loop = true, keys = { merge(limp, { t = 0 }), merge(limp, { t = 2 }) } }
local over = { T = { lean = 4 }, H = { x = -30 }, RA = { a = V(0.2, -0.95, -0.2) }, LA = { a = V(-0.2, -0.95, -0.2) }, RL = { x = 4 }, LL = { x = 4 } }
A.DitchShove = { priority = "Action4", keys = {
	merge(over, { t = 0, ease = SI }),
	merge(over, { t = 0.7, ease = SI }),
	merge(over, { t = 1.0, ease = { "Cubic", "In" }, T = { lean = 2, yaw = -8 }, RL = { x = -32 }, LL = { x = 6 }, RA = { a = V(0.35, -0.8, -0.45) }, LA = { a = V(-0.35, -0.8, 0.45) } }),
	merge(over, { t = 1.22, ease = QO, T = { lean = -8, yaw = 6 }, RL = { x = 52 }, LL = { x = -6 }, RA = { a = V(0.3, -0.85, 0.4) }, LA = { a = V(-0.3, -0.8, -0.5) } }),
	merge(over, { t = 1.7, ease = SI, T = { lean = 6 } }),
	merge(over, { t = HOLD, T = { lean = 6 } }),
} }
-- (only the arm and the head: his legs are the walk's when he goes)
local torch = { H = { x = -26 }, RA = { a = V(0.12, 0.62, -0.78), b = V(0, 0.78, 0.62) } }
A.DitchTorch = { priority = "Action3", loop = true, keys = { merge(torch, { t = 0, ease = SI }), merge(torch, { t = 1.6, ease = SI, RA = { a = V(0.14, 0.58, -0.8), b = V(0, 0.8, 0.58) }, H = { x = -24 } }), merge(torch, { t = 3.2 }) } }

-- 3. the hood. It stands over the ditch and looks down; then it bends, and its hand comes down for you
local stood = { T = { lean = 4 }, H = { x = -22 }, RA = { a = V(0.12, -0.98, -0.1) }, LA = { a = V(-0.12, -0.98, -0.1) }, RL = { x = 4 }, LL = { x = 4 } }
A.HoodReach = { priority = "Action4", keys = {
	merge(stood, { t = 0, ease = SI }),
	merge(stood, { t = 1.1, ease = SI, H = { x = -30 } }),
	{ t = 2.3, ease = SI, T = { lean = 30 }, H = { x = -30 }, RA = { a = V(0.25, -0.5, -0.83) }, LA = { a = V(-0.2, -0.95, 0.1) }, RL = { x = 34 }, LL = { x = 26 } },
	{ t = 3.6, ease = SI, T = { lean = 40, y = -0.35 }, H = { x = -24 }, RA = { a = V(0.12, -0.78, -0.62) }, LA = { a = V(-0.2, -0.95, 0.1) }, RL = { x = 46 }, LL = { x = 30 } },
	{ t = HOLD, T = { lean = 40, y = -0.35 }, H = { x = -24 }, RA = { a = V(0.12, -0.78, -0.62) }, LA = { a = V(-0.2, -0.95, 0.1) }, RL = { x = 46 }, LL = { x = 30 } },
} }

-- THE GATE (the prologue's end). You come home through the gate; Varek turns with your father's head in
-- his fist; you scream his name and run at him; the man in the line takes your head off as you pass;
-- what is left of you runs two more steps and goes down. The stage (DemoClient.Memories) moves
-- everyone over the ground (your walk and run, Varek's turn and his steps); these are the bodies.
-- Times are the stage's clock: the blade crosses the road at 11.0.
do
	local carry = { a = V(0.18, -0.9, -0.38), b = V(0, -0.45, -0.89) } -- (your sword, low at your side)
	local slack = { a = V(-0.15, -0.97, -0.1) }
	local raised = { a = V(0.42, 0.62, 0.66), b = V(0.1, 0.75, 0.65) } -- (the sword back over the shoulder, for the blow)
	-- a walking step (s: +1 right leg forward, -1 left, 0 passing); legs hang from the torso's lean
	local function pace(s: number, lean: number, more)
		return merge({ T = { lean = lean, y = if s == 0 then 0.1 else 0 }, RL = { x = lean + s * 24 }, LL = { x = lean - s * 24 }, RA = carry, LA = { a = V(-0.15, -0.95, -0.15 + 0.2 * s) } }, more or {})
	end
	-- the charge: the body thrown forward, the sword up for the blow, the free arm driving
	local function charge(s: number, more)
		return merge({ T = { lean = 28, y = -0.05, yaw = -6 * s }, H = { x = 18 }, RL = { x = 28 + s * 58 }, LL = { x = 28 - s * 58 }, RA = raised, LA = { a = V(-0.25, -0.55, -0.8 * s) } }, more or {})
	end
	local keys = {
		pace(1, 3, { t = 0, ease = SI, H = { x = -4 } }),
		pace(0, 3, { t = 0.32, ease = SI }),
		pace(-1, 3, { t = 0.65, ease = SI }),
		pace(0, 3, { t = 0.97, ease = SI }),
		pace(1, 3, { t = 1.3, ease = SI, H = { x = 2 } }),
		pace(0, 2, { t = 1.62, ease = SI }),
		pace(-1, 1, { t = 1.95, ease = SI, H = { x = 6 } }), -- (slowing: he has seen the yard)
		pace(0, 0, { t = 2.3, ease = SI }),
		-- stopped, the sword forgotten in his hand
		{ t = 2.7, ease = SI, T = { lean = -1 }, H = { x = 6 }, RA = carry, LA = slack, RL = { x = 3 }, LL = { x = -4 } },
		{ t = 4.3, ease = SI, T = { lean = -1 }, H = { x = 6 }, RA = carry, LA = slack, RL = { x = 3 }, LL = { x = -4 } },
		-- the head held up to him: it goes through him like a blow (half a step back, the breath gone)
		{ t = 4.75, ease = QO, T = { lean = -9, y = -0.08, z = 0.35 }, H = { x = 12 }, RA = { a = V(0.25, -0.95, -0.15), b = V(0, -0.8, -0.6) }, LA = { a = V(-0.35, -0.8, -0.48) }, RL = { x = -14 }, LL = { x = 6 } },
		{ t = 5.4, ease = SI, T = { lean = -6, y = -0.05, z = 0.35 }, H = { x = 8, y = 4 }, RA = { a = V(0.25, -0.95, -0.15), b = V(0, -0.8, -0.6) }, LA = { a = V(-0.3, -0.9, -0.3) }, RL = { x = -12 }, LL = { x = 4 } },
		-- it comes back in pieces: he shakes
		{ t = 5.9, ease = SI, T = { lean = -4, y = -0.05, z = 0.35 }, H = { x = 4, y = -3 }, RA = { a = V(0.25, -0.95, -0.15), b = V(0, -0.8, -0.6) }, LA = { a = V(-0.3, -0.92, -0.25) }, RL = { x = -10 }, LL = { x = 4 } },
		{ t = 6.4, ease = SI, T = { lean = -6, y = -0.07, z = 0.35 }, H = { x = 9, y = 2 }, RA = { a = V(0.27, -0.95, -0.13), b = V(0, -0.8, -0.6) }, LA = { a = V(-0.32, -0.9, -0.28) }, RL = { x = -12 }, LL = { x = 4 } },
		{ t = 6.9, ease = SI, T = { lean = -3, y = -0.05, z = 0.35 }, H = { x = 2, y = 3 }, RA = { a = V(0.25, -0.95, -0.15), b = V(0, -0.8, -0.6) }, LA = { a = V(-0.3, -0.92, -0.25) }, RL = { x = -9 }, LL = { x = 4 } },
		-- and gathers: head down, shoulders up, the hilt crushed in his fist
		{ t = 7.6, ease = SI, T = { lean = 14, y = -0.25, z = 0.2 }, H = { x = -26 }, RA = { a = V(0.35, -0.85, -0.38), b = V(0, -0.3, -0.95) }, LA = { a = V(-0.4, -0.85, -0.33) }, RL = { x = 24 }, LL = { x = 4 } },
		{ t = 8.08, ease = { "Cubic", "In" }, T = { lean = 17, y = -0.3, z = 0.2 }, H = { x = -30 }, RA = { a = V(0.37, -0.83, -0.4), b = V(0, -0.3, -0.95) }, LA = { a = V(-0.42, -0.83, -0.35) }, RL = { x = 28 }, LL = { x = 6 } },
		-- and out of him: the back arched, the arms flung wide, the head thrown back
		{ t = 8.26, ease = QO, T = { lean = -16, y = 0.05, z = 0.1 }, H = { x = 30 }, RA = { a = V(0.72, -0.55, 0.42), b = V(0.75, -0.6, 0.27) }, LA = { a = V(-0.72, -0.55, 0.42) }, RL = { x = -10, z = 6 }, LL = { x = -24, z = -6 } },
		{ t = 8.7, ease = SI, T = { lean = -19, y = 0.05, z = 0.1 }, H = { x = 34 }, RA = { a = V(0.74, -0.5, 0.45), b = V(0.75, -0.6, 0.27) }, LA = { a = V(-0.74, -0.5, 0.45) }, RL = { x = -12, z = 6 }, LL = { x = -27, z = -6 } },
		{ t = 9.2, ease = SI, T = { lean = -14, y = 0, z = 0.1 }, H = { x = 26 }, RA = { a = V(0.7, -0.6, 0.4), b = V(0.75, -0.6, 0.27) }, LA = { a = V(-0.7, -0.6, 0.4) }, RL = { x = -9, z = 6 }, LL = { x = -22, z = -6 } },
		-- he throws himself at Varek
		{ t = 9.5, ease = SI, T = { lean = 22, y = -0.3 }, H = { x = 14 }, RA = raised, LA = { a = V(-0.25, -0.6, -0.76) }, RL = { x = 62 }, LL = { x = -8 } },
	}
	local s = -1
	for i = 0, 8 do
		table.insert(keys, charge(s, { t = 9.66 + i * 0.16, ease = SI }))
		s = -s
	end
	for _, k in {
		-- the blade (11.0). The arm falls; two more steps on legs that don't know yet; the knees; the ground
		charge(s, { t = 11.1, ease = SI, H = { x = 0 }, RA = { a = V(0.35, -0.25, 0.9), b = V(0.2, -0.6, 0.77) } }),
		{ t = 11.3, ease = SI, T = { lean = 34, y = -0.3 }, H = { x = 0 }, RA = { a = V(0.25, -0.9, 0.3) }, LA = slack, RL = { x = 76 }, LL = { x = 2 } },
		{ t = 11.52, ease = SI, T = { lean = 42, y = -0.8 }, H = { x = 0 }, RA = { a = V(0.25, -0.95, 0.1) }, LA = slack, RL = { x = 22 }, LL = { x = 88 } },
		{ t = 11.76, ease = { "Quad", "In" }, T = { lean = 62, y = -1.7 }, H = { x = 0 }, RA = { a = V(0.3, -0.3, -0.9) }, LA = { a = V(-0.3, -0.3, -0.9) }, RL = { x = 40 }, LL = { x = 30 } },
		{ t = 12.05, ease = QO, T = { lean = 90, y = -2.5 }, H = { x = 0 }, RA = { a = V(0.35, 0.9, -0.1) }, LA = { a = V(-0.7, 0.55, -0.1) }, RL = { x = -4, z = 6 }, LL = { x = 6, z = -8 } },
		{ t = 12.2, ease = SI, T = { lean = 90, y = -2.42 }, H = { x = 0 }, RA = { a = V(0.35, 0.9, -0.06) }, LA = { a = V(-0.7, 0.55, -0.06) }, RL = { x = -2, z = 6 }, LL = { x = 4, z = -8 } },
		{ t = 12.45, ease = SI, T = { lean = 90, y = -2.5 }, H = { x = 0 }, RA = { a = V(0.35, 0.9, -0.1) }, LA = { a = V(-0.7, 0.55, -0.1) }, RL = { x = -4, z = 6 }, LL = { x = 6, z = -8 } },
		{ t = HOLD, T = { lean = 90, y = -2.5 }, H = { x = 0 }, RA = { a = V(0.35, 0.9, -0.1) }, LA = { a = V(-0.7, 0.55, -0.1) }, RL = { x = -4, z = 6 }, LL = { x = 6, z = -8 } },
	} do
		table.insert(keys, k)
	end
	A.GateHero = { priority = "Action4", keys = keys }

	-- Captain Varek. His back to the gate, looking at what he holds; he turns (the stage turns him,
	-- 3.0 to 4.0), and lifts it for you to see. He doesn't move when you run. When it has rolled to
	-- him he walks to it, lets your father fall beside you, looks down, and it is his left boot.
	local point = { a = V(0.15, -0.55, -0.82), b = V(0, -0.83, 0.56) } -- (his sword's point by his boot)
	local function varek(t: number, lean: number, head, left: Vector3, more)
		return merge({ t = t, ease = SI, T = { lean = lean }, H = head, RA = point, LA = { a = left }, RL = { x = lean + 3 }, LL = { x = lean - 3 } }, more or {})
	end
	local down, out, half = V(-0.28, -0.95, -0.12), V(-0.3, 0.18, -0.94), V(-0.3, -0.55, -0.78)
	A.GateVarek = { priority = "Action4", keys = {
		varek(0, 2, { x = -20 }, V(-0.12, -0.8, -0.58)),
		varek(2.9, 2, { x = -20 }, V(-0.12, -0.8, -0.58)),
		varek(3.3, 1, { x = -8 }, down, { RL = { x = 20 }, LL = { x = -14 } }),
		varek(3.65, 0, { x = -2 }, down, { RL = { x = -12 }, LL = { x = 16 } }),
		varek(4.0, -2, { x = 0 }, down),
		varek(4.3, -2, { x = 0 }, down),
		varek(5.2, -3, { x = 2, z = -7 }, out, { T = { lean = -3, yaw = 6 } }),
		varek(6.6, -3, { x = 3, z = -9 }, V(-0.3, 0.22, -0.93), { T = { lean = -3, yaw = 7 } }),
		varek(8.0, -3, { x = 2, z = -7 }, out, { T = { lean = -3, yaw = 6 } }),
		-- you scream: he only tilts his head the other way
		varek(8.6, -3, { x = 3, z = 8, y = -4 }, out, { T = { lean = -3, yaw = 6 } }),
		varek(9.7, -3, { x = 3, z = 8, y = -4 }, out, { T = { lean = -3, yaw = 6 } }),
		-- you run: the arm comes down, unhurried
		varek(10.8, -2, { x = -2, z = 4 }, half),
		varek(11.3, -2, { x = -6 }, half),
		-- his eyes follow it along the ground to his feet
		varek(12.6, 3, { x = -30, y = 8 }, V(-0.28, -0.9, -0.33)),
		varek(13.0, 3, { x = -30, y = 8 }, V(-0.28, -0.9, -0.33)),
		varek(13.35, 4, { x = -32, y = 6 }, V(-0.28, -0.9, -0.33), { RL = { x = 30 }, LL = { x = -14 } }),
		varek(13.7, 4, { x = -34, y = 4 }, V(-0.28, -0.9, -0.33), { RL = { x = -10 }, LL = { x = 28 } }),
		varek(14.05, 4, { x = -36, y = 2 }, V(-0.28, -0.9, -0.33), { RL = { x = 24 }, LL = { x = -8 } }),
		varek(14.4, 6, { x = -40 }, V(-0.28, -0.9, -0.33)),
		-- he holds your father out over you, and opens his hand
		varek(14.9, 6, { x = -42 }, V(-0.35, -0.6, -0.72)),
		varek(15.15, 7, { x = -44 }, V(-0.3, -0.93, -0.2)),
		varek(15.6, 12, { x = -52 }, down),
		varek(16.8, 12, { x = -52 }, down),
		-- the boot: back, and through
		varek(17.04, 6, { x = -50 }, down, { T = { lean = 6, yaw = 12, y = -0.05 }, RL = { x = 12 }, LL = { x = -46 } }),
		varek(17.24, -12, { x = -46 }, down, { ease = { "Cubic", "In" }, T = { lean = -12, yaw = -10 }, RL = { x = -14 }, LL = { x = 76 } }),
		varek(17.6, -10, { x = -46 }, down, { T = { lean = -10, yaw = -8 }, RL = { x = -12 }, LL = { x = 60 } }),
		varek(HOLD, -10, { x = -46 }, down, { T = { lean = -10, yaw = -8 }, RL = { x = -12 }, LL = { x = 60 } }),
	} }

	-- the men in the line: at ease, the blade's point grounded, both hands on the pommel. One of them
	-- (you cut him free of three raiders in this yard) watches you come, brings his blade up across
	-- himself to the far shoulder, and sweeps it back flat at the height of your neck as you pass.
	local post = { T = { roll = 3, lean = 4 }, H = { x = -4 }, RA = { a = V(-0.3, -0.5, -0.8), b = V(0, -0.85, 0.5) }, LA = { a = V(0.3, -0.5, -0.8) }, RL = { z = 4 }, LL = { z = -3, x = 5 } }
	A.GateStand = { priority = "Action4", keys = { merge(post, { t = 0 }), merge(post, { t = HOLD }) } }
	-- (a blade stands square to the arm: so the arm reaches across him, level, and the blade lies ahead of it)
	local wound = { T = { lean = 4, yaw = 40, y = -0.15 }, H = { y = -40 }, RA = { a = V(-0.75, 0.15, -0.64), b = V(-0.62, 0.25, 0.74) }, LA = { a = V(0.75, 0.15, -0.64) }, RL = { x = 10, z = 4 }, LL = { x = -8, z = -4 } }
	local through = { T = { lean = 12, yaw = -50, y = -0.15 }, H = { y = 20 }, RA = { a = V(-0.55, 0, -0.83), b = V(0.83, 0, -0.55) }, LA = { a = V(0.75, 0, -0.66) }, RL = { x = 28 }, LL = { x = -8 } }
	A.GateHeadsman = { priority = "Action4", keys = {
		merge(post, { t = 0, ease = SI }),
		merge(post, { t = 9.6, ease = SI }),
		merge(post, { t = 10.3, ease = SI, H = { x = -2, y = -28 } }),
		merge(wound, { t = 10.78, ease = SI }),
		merge(wound, { t = 10.93, ease = { "Cubic", "In" }, T = { lean = 6, yaw = 44, y = -0.2 } }),
		{ t = 11.01, ease = { "Linear", "Out" }, T = { lean = 10, yaw = -5, y = -0.15 }, H = { y = -10 }, RA = { a = V(-0.9, 0.05, -0.43), b = V(0.43, 0, -0.9) }, LA = { a = V(0.81, 0.07, -0.58) }, RL = { x = 26 }, LL = { x = -6 } },
		merge(through, { t = 11.1, ease = QO }),
		merge(through, { t = 11.6, ease = SI, T = { lean = 9, yaw = -40, y = -0.1 } }),
		merge(post, { t = 12.6, ease = SI, H = { x = -10, y = 34 } }),
		merge(post, { t = HOLD, H = { x = -10, y = 34 } }),
	} }
end
-- THE BRUISER: the player's carriage at every pace, whatever his origin (DemoConfig.PLAYER.gait =
-- "bruiser"). Nothing proud in it: the weight low, the shoulders up and forward, the chin down, the
-- blade hanging from a heavy arm with its point trailing behind him. He doesn't bounce and he doesn't
-- sway. The walk's cadence is set to the pace it is walked at (a step each 0.33s at 14 studs a second),
-- so the feet keep the ground instead of sliding over it; walked slowly (Z) it is the same stride, slower.
do
	local function heavy(side: number, s: number, deg: number) -- (an arm hanging out from the body, a short swing)
		return swing(side, s, deg, 0.26)
	end
	-- (fluid pass: the same carriage, sampled densely on Linear so nothing eases to a stop at a key. The legs are
	-- fastest at passing, the arms trail the legs a hair, the bob is lowest just after each footfall, and frame
	-- 0 and the last frame are the same pose, so the loop joins with no hitch)
	local function fluid(o, arms, run)
		local keys, n = {}, 24
		for i = 0, n do
			local p = i / n
			local s = math.cos(p * math.pi * 2) -- +1 right leg forward, -1 left leg forward
			local q = math.sin(p * math.pi * 2)
			local ra, la = arms(math.cos((p - 0.035) * math.pi * 2))
			local key = { t = p * (o.cycle or 0.6), ease = { "Linear", "In" }, RA = ra, LA = la }
			if run then
				local c = math.cos(p * math.pi * 4) -- +1 at full stride, -1 passing
				key.T = { lean = o.lean, y = o.bob * 0.25 - o.bob * 0.75 * c, yaw = -s * o.twist, roll = s * (o.roll or 0) }
				key.H = { x = (o.head or 0) + o.lean, y = s * o.twist * 0.8 }
				key.RL = { x = o.lean + s * o.stride }
				key.LL = { x = o.lean - s * o.stride }
			else
				local drop = math.cos((p - 0.09) * math.pi * 4)
				key.T = { lean = o.lean + drop * 0.8, y = -o.bob * 0.5 - drop * o.bob, yaw = -s * o.twist, roll = q * o.sway }
				key.H = { x = (o.head or 0) + o.lean, y = s * o.twist * 0.8, z = -q * o.sway * 0.7 }
				key.RL = { x = o.lean + s * o.stride, z = -q * o.sway * 0.5 }
				key.LL = { x = o.lean - s * o.stride, z = -q * o.sway * 0.5 }
			end
			table.insert(keys, key)
		end
		return { priority = "Movement", loop = true, keys = keys }
	end
	local function fluidWalk(o, arms) return fluid(o, arms, false) end
	local function fluidRun(o, arms) return fluid(o, arms, true) end
	local WALK = { lean = 9, bob = 0.07, twist = 7, sway = 1.5, stride = 33, head = -12, cycle = 0.66 }
	A.BruiserWalk = fluidWalk(WALK, function(s)
		return trailing(heavy(1, s, 9)), heavy(-1, s, 18)
	end)
	A.BruiserWalkFree = fluidWalk(WALK, function(s)
		return heavy(1, s, 18), heavy(-1, s, 18)
	end)
	A.BruiserWalkG = fluidWalk(merge(WALK, { twist = 4 }), function(s)
		return { a = V(-0.2, -0.6 - 0.02 * s, -0.77), b = V(-0.45, 0.75, 0.48) }, { a = V(0.25, -0.65 - 0.02 * s, -0.72), b = V(-0.45, 0.75, 0.48) }
	end)
	A.BruiserWalkS = fluidWalk(merge(WALK, { twist = 4 }), function(s)
		return trailing(heavy(1, s, 9)), { a = V(0.35, -0.45 - 0.02 * s, -0.82), b = V(0.1, 0.99, 0) }
	end)
	-- the run: driven low, the head down between the shoulders, the blade arm held back and still
	local RUN = { lean = 18, bob = 0.07, twist = 5, stride = 48, head = -10 }
	A.BruiserRun = fluidRun(RUN, function(s)
		return trailing(heavy(1, s, 12)), heavy(-1, s, 36)
	end)
	A.BruiserRunFree = fluidRun(RUN, function(s)
		return heavy(1, s, 36), heavy(-1, s, 36)
	end)
	A.BruiserRunG = fluidRun(merge(RUN, { twist = 3 }), function(s)
		return { a = V(-0.2, -0.6 - 0.03 * s, -0.77), b = V(-0.45, 0.75, 0.48) }, { a = V(0.25, -0.65 - 0.03 * s, -0.72), b = V(-0.45, 0.75, 0.48) }
	end)
	A.BruiserRunS = fluidRun(merge(RUN, { twist = 4 }), function(s)
		return trailing(heavy(1, s, 12)), { a = V(0.35, -0.45 - 0.03 * s, -0.82), b = V(0.1, 0.99, 0) }
	end)
	-- standing: the weight on the back foot, the shoulders round, the blade hanging, the chin down
	local stand = { T = { lean = 7, y = -0.06, roll = -2, yaw = -6 }, H = { x = -6, y = 6 }, RA = { a = V(0.24, -0.96, -0.1), b = V(0.05, -0.4, 0.92) }, LA = { a = V(-0.26, -0.96, -0.06) }, RL = { x = -2, z = 4 }, LL = { x = 15, z = -4 } }
	A.BruiserStance = breathe(stand, { T = { lean = 8, y = -0.08, roll = -2, yaw = -6 }, RA = { a = V(0.25, -0.96, -0.09), b = V(0.05, -0.4, 0.92) } }, 2.6)
end

-- THE FOLK (ServerScriptService.Demo.Townsfolk): how the common folk walk, work, take their ease,
-- talk with their hands, and what fear does to them. Work loops hold a tool in the right hand (its
-- axis is the blade's: square to the arm); two-handed work brings the left hand to the haft.
do
	local function mirror(v) return V(-v.X, v.Y, v.Z) end
	-- walks: an ordinary one, the old with their hands behind their backs, the drunk's
	A.FolkWalk = stride({ lean = 3, bob = 0.08, twist = 6, sway = 2.5, stride = 26, head = 0, cycle = 0.95 }, function(s)
		return swing(1, s, 18, 0.13), swing(-1, s, 18, 0.13)
	end)
	A.FolkWalkOld = stride({ lean = 14, bob = 0.05, twist = 4, sway = 3.5, stride = 16, head = -6, cycle = 1.15 }, function(s)
		return { a = V(0.22, -0.74, 0.63) }, { a = V(-0.22, -0.74, 0.63) }
	end)
	A.FolkWalkDrunk = stride({ lean = 7, bob = 0.11, twist = 11, sway = 9, stride = 22, head = 5, cycle = 1.05 }, function(s)
		return swing(1, s, 30, 0.32), swing(-1, s, 26, 0.36)
	end)
	-- fear: running for it, the arms pumping high and wide
	A.FolkRun = gait({ lean = 15, bob = 0.13, twist = 9, stride = 54, head = 6 }, function(s)
		return swing(1, s, 64, 0.34), swing(-1, s, 64, 0.34)
	end)

	-- burdens, over whatever the legs are doing (arms only)
	A.FolkCarry = { priority = "Action", loop = true, keys = {
		{ t = 0, ease = SI, RA = { a = V(-0.28, 0.9, 0.33) }, LA = { a = V(-0.18, -0.97, -0.15) } },
		{ t = 0.48, ease = SI, RA = { a = V(-0.3, 0.89, 0.34) }, LA = { a = V(-0.18, -0.97, 0.15) } },
		{ t = 0.96, ease = SI, RA = { a = V(-0.28, 0.9, 0.33) }, LA = { a = V(-0.18, -0.97, -0.15) } },
	} }
	A.FolkBucket = { priority = "Action", loop = true, keys = {
		{ t = 0, ease = SI, RA = { a = V(0.3, -0.95, 0.02), b = V(0, 0.02, -1) }, LA = { a = V(-0.62, -0.78, 0.05) } },
		{ t = 0.48, ease = SI, RA = { a = V(0.3, -0.95, -0.04), b = V(0, -0.04, -1) }, LA = { a = V(-0.6, -0.8, -0.05) } },
		{ t = 0.96, ease = SI, RA = { a = V(0.3, -0.95, 0.02), b = V(0, 0.02, -1) }, LA = { a = V(-0.62, -0.78, 0.05) } },
	} }

	-- the hoe: up over the shoulder, down into the furrow, drawn back toward the feet
	local hoeDrawn = { ground = true, T = { lean = 16, y = -0.2 }, H = { x = -18 }, RA = { a = V(0.12, -0.45, -0.88), b = V(0, -0.88, 0.45) }, LA = { a = V(-0.04, -0.46, -0.89) }, RL = { x = 22 }, LL = { x = -4 } }
	A.FolkHoe = { priority = "Action", loop = true, keys = {
		merge(hoeDrawn, { t = 0, ease = SI }),
		merge(hoeDrawn, { t = 0.62, ease = SI, T = { lean = -2, y = 0 }, H = { x = 2 }, RA = { a = V(0.15, 0.6, -0.78), b = V(0, 0.79, 0.61) }, LA = { a = V(0.03, 0.52, -0.85) } }),
		merge(hoeDrawn, { t = 0.86, ease = { "Cubic", "In" }, T = { lean = 24, y = -0.3 }, H = { x = -24 }, RA = { a = V(0.1, -0.2, -0.97), b = V(0, -0.97, 0.2) }, LA = { a = V(-0.05, -0.22, -0.97) } }),
		merge(hoeDrawn, { t = 1.02, ease = QO, T = { lean = 25, y = -0.32 }, H = { x = -25 }, RA = { a = V(0.1, -0.22, -0.97), b = V(0, -0.97, 0.22) }, LA = { a = V(-0.05, -0.24, -0.97) } }),
		merge(hoeDrawn, { t = 1.62, ease = SI }),
	} }
	-- the axe: high over the head, and down onto the block
	local axeLow = { T = { lean = 10, y = -0.1 }, H = { x = -16 }, RA = { a = V(0.08, -0.55, -0.83), b = V(0, -0.83, 0.55) }, LA = { a = V(-0.03, -0.56, -0.83) }, RL = { x = 14 }, LL = { x = -8 } }
	A.FolkChop = { priority = "Action", loop = true, keys = {
		merge(axeLow, { t = 0, ease = SI }),
		merge(axeLow, { t = 0.6, ease = SI, T = { lean = -8, y = 0.05 }, H = { x = 8 }, RA = { a = V(0.1, 0.92, -0.38), b = V(0, 0.38, 0.92) }, LA = { a = V(0.04, 0.9, -0.43) } }),
		merge(axeLow, { t = 0.8, ease = { "Cubic", "In" }, T = { lean = 22, y = -0.3 }, H = { x = -26 }, RA = { a = V(0.08, -0.3, -0.95), b = V(0, -0.95, 0.3) }, LA = { a = V(-0.03, -0.32, -0.95) } }),
		merge(axeLow, { t = 0.95, ease = QO, T = { lean = 23, y = -0.32 }, H = { x = -27 }, RA = { a = V(0.08, -0.32, -0.94), b = V(0, -0.94, 0.32) }, LA = { a = V(-0.03, -0.34, -0.94) } }),
		merge(axeLow, { t = 1.5, ease = SI }),
	} }
	-- the hammer: two quick blows, then the work turned in the tongs
	local hammerUp = { T = { lean = 8 }, H = { x = -22 }, RA = { a = V(0.3, 0.35, -0.89), b = V(0, 0.93, 0.36) }, LA = { a = V(-0.15, -0.4, -0.9), b = V(0.4, -0.9, 0) }, RL = { x = 10 }, LL = { x = -6 } }
	local hammerDown = { T = { lean = 13, y = -0.08 }, H = { x = -26 }, RA = { a = V(0.25, -0.45, -0.86), b = V(0, -0.886, 0.464) } }
	A.FolkHammer = { priority = "Action", loop = true, keys = {
		merge(hammerUp, hammerDown, { t = 0, ease = SI }),
		merge(hammerUp, { t = 0.24, ease = SI }),
		merge(hammerUp, hammerDown, { t = 0.36, ease = { "Cubic", "In" } }),
		merge(hammerUp, { t = 0.6, ease = SI }),
		merge(hammerUp, hammerDown, { t = 0.72, ease = { "Cubic", "In" } }),
		merge(hammerUp, hammerDown, { t = 1.0, ease = SI, LA = { a = V(-0.1, -0.35, -0.93), b = V(-0.2, -0.9, 0.38) } }),
		merge(hammerUp, hammerDown, { t = 1.5, ease = SI }),
	} }
	-- the broom: straight down from the hands, swept side to side
	local swept = { T = { lean = 12 }, H = { x = -24 }, RA = { a = V(0.15, 0.05, -0.99), b = V(0, -0.99, 0.05) }, LA = { a = V(0.12, -0.12, -0.99) }, RL = { x = 8 }, LL = { x = -6 } }
	A.FolkSweep = { priority = "Action", loop = true, keys = {
		merge(swept, { t = 0, ease = SI, T = { yaw = 14 }, RA = { a = V(0.42, 0.02, -0.9), b = V(0, -0.99, 0.02) }, LA = { a = V(0.4, -0.15, -0.9) } }),
		merge(swept, { t = 0.65, ease = SI, T = { yaw = -12 }, RA = { a = V(-0.2, 0.02, -0.98), b = V(0, -0.99, 0.02) }, LA = { a = V(-0.22, -0.15, -0.96) } }),
		merge(swept, { t = 1.3, ease = SI, T = { yaw = 14 }, RA = { a = V(0.42, 0.02, -0.9), b = V(0, -0.99, 0.02) }, LA = { a = V(0.4, -0.15, -0.9) } }),
	} }
	-- on the knees: the washing scrubbed on the board, the prayer, the plea
	local knees = { ground = true, RL = { x = -82, z = 4 }, LL = { x = -82, z = -4 } }
	A.FolkScrub = { priority = "Action", loop = true, keys = {
		merge(knees, { t = 0, ease = SI, T = { lean = 30 }, H = { x = -30 }, RA = { a = V(-0.1, -0.55, -0.83) }, LA = { a = V(0.1, -0.55, -0.83) } }),
		merge(knees, { t = 0.4, ease = SI, T = { lean = 38 }, H = { x = -34 }, RA = { a = V(-0.08, -0.3, -0.95) }, LA = { a = V(0.08, -0.3, -0.95) } }),
		merge(knees, { t = 0.8, ease = SI, T = { lean = 30 }, H = { x = -30 }, RA = { a = V(-0.1, -0.55, -0.83) }, LA = { a = V(0.1, -0.55, -0.83) } }),
	} }
	local hands = { RA = { a = V(-0.78, 0.05, -0.62) }, LA = { a = V(0.78, 0.05, -0.62) } }
	A.FolkPray = { priority = "Action", loop = true, keys = {
		merge(knees, hands, { t = 0, ease = SI, T = { lean = 8 }, H = { x = -26 } }),
		merge(knees, hands, { t = 2, ease = SI, T = { lean = 11 }, H = { x = -32 } }),
		merge(knees, hands, { t = 4, ease = SI, T = { lean = 8 }, H = { x = -26 } }),
	} }
	A.FolkPlead = { priority = "Action3", loop = true, keys = {
		merge(knees, { t = 0, ease = SI, T = { lean = 6 }, H = { x = 18 }, RA = { a = V(-0.5, 0.45, -0.74) }, LA = { a = V(0.5, 0.45, -0.74) } }),
		merge(knees, { t = 0.5, ease = SI, T = { lean = 16 }, H = { x = 6 }, RA = { a = V(-0.52, 0.3, -0.8) }, LA = { a = V(0.52, 0.3, -0.8) } }),
		merge(knees, { t = 1, ease = SI, T = { lean = 6 }, H = { x = 18 }, RA = { a = V(-0.5, 0.45, -0.74) }, LA = { a = V(0.5, 0.45, -0.74) } }),
	} }
	-- crouched with the arms over the head, shaking
	local crouch = { ground = true, T = { lean = 38, y = -0.6 }, H = { x = -36 }, RA = { a = V(-0.42, 0.72, -0.55) }, LA = { a = V(0.42, 0.72, -0.55) }, RL = { x = 72, z = 6 }, LL = { x = 30, z = -6 } }
	A.FolkCower = { priority = "Action3", loop = true, keys = {
		merge(crouch, { t = 0, ease = SI, T = { roll = 2 } }),
		merge(crouch, { t = 0.13, ease = SI, T = { roll = -2, lean = 40 } }),
		merge(crouch, { t = 0.26, ease = SI, T = { roll = 2 } }),
	} }
	-- by a body on the ground: down on a knee, a hand over the face
	A.FolkMourn = { priority = "Action3", loop = true, keys = {
		{ t = 0, ease = SI, ground = true, T = { lean = 24 }, H = { x = -36 }, RA = { a = V(-0.82, 0.49, -0.27) }, LA = { a = V(-0.12, -0.8, -0.58) }, RL = { x = 86 }, LL = { x = -30 } },
		{ t = 0.9, ease = SI, ground = true, T = { lean = 28 }, H = { x = -40 }, RA = { a = V(-0.8, 0.52, -0.28) }, LA = { a = V(-0.12, -0.82, -0.56) }, RL = { x = 86 }, LL = { x = -30 } },
		{ t = 1.8, ease = SI, ground = true, T = { lean = 24 }, H = { x = -36 }, RA = { a = V(-0.82, 0.49, -0.27) }, LA = { a = V(-0.12, -0.8, -0.58) }, RL = { x = 86 }, LL = { x = -30 } },
	} }
	-- a start of fright: back a step, the hands up
	A.FolkStartle = { priority = "Action3", keys = {
		{ t = 0, ease = QO, T = {}, H = {}, RA = {}, LA = {}, RL = {}, LL = {} },
		{ t = 0.13, ease = QO, T = { lean = -12, y = 0.12, z = 0.45 }, H = { x = 12 }, RA = { a = V(0.32, 0.38, -0.87) }, LA = { a = V(-0.32, 0.38, -0.87) }, RL = { x = -12 }, LL = { x = 14 } },
		{ t = 0.5, ease = SI, T = { lean = -6, z = 0.4 }, H = { x = 6 }, RA = { a = V(0.25, 0.1, -0.96) }, LA = { a = V(-0.25, 0.1, -0.96) }, RL = { x = -6 }, LL = { x = 8 } },
		{ t = 1.1, ease = SI, T = { z = 0.3 }, H = {}, RA = { a = V(0.15, -0.6, -0.78) }, LA = { a = V(-0.15, -0.6, -0.78) }, RL = {}, LL = {} },
	} }
	A.FolkFlinch = { priority = "Action3", keys = {
		{ t = 0, ease = QO, T = {}, H = {}, RA = {}, LA = {} },
		{ t = 0.1, ease = QO, T = { lean = 20, y = -0.2 }, H = { x = -22 }, RA = { a = V(-0.32, 0.5, -0.8) }, LA = { a = V(0.32, 0.5, -0.8) } },
		{ t = 0.6, ease = SI, T = { lean = 8 }, H = { x = -8 }, RA = { a = V(0.1, -0.8, -0.6) }, LA = { a = V(-0.1, -0.8, -0.6) } },
	} }
	-- waving down the watch: both arms over the head, crossing
	A.FolkAlarm = { priority = "Action3", loop = true, keys = {
		{ t = 0, ease = SI, T = { lean = -6, y = 0.05 }, H = { x = 14 }, RA = { a = V(0.55, 0.82, -0.12) }, LA = { a = V(-0.12, 0.95, -0.28) } },
		{ t = 0.22, ease = SI, T = { lean = -6, y = 0.12 }, H = { x = 16 }, RA = { a = V(0.12, 0.95, -0.28) }, LA = { a = V(-0.55, 0.82, -0.12) } },
		{ t = 0.44, ease = SI, T = { lean = -6, y = 0.05 }, H = { x = 14 }, RA = { a = V(0.55, 0.82, -0.12) }, LA = { a = V(-0.12, 0.95, -0.28) } },
	} }

	-- the hawker: a hand to the mouth to call, then the other swept over the goods
	A.FolkHawk = { priority = "Action", loop = true, keys = {
		{ t = 0, ease = SI, T = { lean = -4 }, H = { x = 10 }, RA = { a = V(0.12, -0.9, -0.42) }, LA = { a = V(0.82, 0.49, -0.27) } },
		{ t = 1.2, ease = SI, T = { lean = -6 }, H = { x = 14, y = -10 }, RA = { a = V(0.12, -0.9, -0.42) }, LA = { a = V(0.8, 0.52, -0.28) } },
		{ t = 1.7, ease = SI, T = { lean = 4, yaw = -10 }, H = { x = -4, y = 8 }, RA = { a = V(0.82, -0.1, -0.56) }, LA = { a = V(-0.15, -0.95, -0.25) } },
		{ t = 2.6, ease = SI, T = { lean = 4, yaw = 8 }, H = { x = -2, y = -8 }, RA = { a = V(0.35, -0.2, -0.92) }, LA = { a = V(-0.15, -0.95, -0.25) } },
		{ t = 3.4, ease = SI, T = { lean = -4 }, H = { x = 10 }, RA = { a = V(0.12, -0.9, -0.42) }, LA = { a = V(0.82, 0.49, -0.27) } },
	} }
	-- sat on the ground, a hand held out
	local onGround = { ground = true, T = { lean = 12 }, H = { x = -24 }, RA = { a = V(0.22, -0.32, -0.92) }, LA = { a = V(-0.22, -0.72, -0.66) }, RL = { x = 84, z = 10 }, LL = { x = 80, z = -12 } }
	A.FolkBeg = { priority = "Action", loop = true, keys = {
		merge(onGround, { t = 0, ease = SI }),
		merge(onGround, { t = 1.6, ease = SI, H = { x = -8, y = 10 }, RA = { a = V(0.2, -0.12, -0.97) } }),
		merge(onGround, { t = 3.2, ease = SI }),
	} }
	-- sat on a bench (the seat at a bench's height), and the drunk's version, mug in hand
	local benched = { T = { lean = 4, y = 0.35 }, H = { x = -8 }, RA = { a = V(0.22, -0.7, -0.68) }, LA = { a = V(-0.22, -0.7, -0.68) }, RL = { x = 88, z = 6 }, LL = { x = 88, z = -6 } }
	A.FolkSit = { priority = "Action", loop = true, keys = {
		merge(benched, { t = 0, ease = SI }),
		merge(benched, { t = 2.2, ease = SI, T = { lean = 7 }, H = { x = -14, y = 8 } }),
		merge(benched, { t = 4.4, ease = SI }),
	} }
	A.FolkSitDrink = { priority = "Action", loop = true, keys = {
		merge(benched, { t = 0, ease = SI, T = { roll = 6 }, H = { z = 10 }, RA = { a = V(0.25, -0.5, -0.83), b = V(0, 0.83, -0.5) } }),
		merge(benched, { t = 1.4, ease = SI, T = { roll = -5 }, H = { z = -8, x = -14 }, RA = { a = V(0.25, -0.5, -0.83), b = V(0, 0.83, -0.5) } }),
		merge(benched, { t = 2.2, ease = SI, T = { roll = 0, lean = -4 }, H = { x = 22 }, RA = { a = V(-0.82, 0.49, -0.27), b = V(0, 0.5, 0.86) } }),
		merge(benched, { t = 2.9, ease = SI, T = { roll = 3, lean = -4 }, H = { x = 24 }, RA = { a = V(-0.82, 0.49, -0.27), b = V(0, 0.5, 0.86) } }),
		merge(benched, { t = 3.6, ease = SI, T = { roll = 6 }, H = { z = 10 }, RA = { a = V(0.25, -0.5, -0.83), b = V(0, 0.83, -0.5) } }),
	} }
	-- the crier: the bell rung over the head, then a read from the scroll
	local crier = { T = { lean = -4 }, H = { x = 8 }, LA = { a = V(-0.2, -0.3, -0.93) } }
	local rung = {}
	for k = 0, 7 do
		table.insert(rung, merge(crier, { t = k * 0.12, ease = SI, RA = { a = V(0.32 + (k % 2) * 0.16, 0.92, -0.18) } }))
	end
	for _, k in {
		merge(crier, { t = 1.2, ease = SI, H = { x = -16 }, RA = { a = V(0.25, -0.6, -0.76) }, LA = { a = V(-0.25, -0.25, -0.93) } }),
		merge(crier, { t = 3.2, ease = SI, H = { x = -16, y = 6 }, RA = { a = V(0.25, -0.6, -0.76) }, LA = { a = V(-0.25, -0.25, -0.93) } }),
		merge(crier, { t = 3.6, ease = SI, RA = { a = V(0.32, 0.92, -0.18) } }),
	} do
		table.insert(rung, k)
	end
	A.FolkCrier = { priority = "Action", loop = true, keys = rung }

	-- standing at ease: arms folded, or hands behind the back (the weight shifting)
	local folded = { T = { lean = -2, roll = 2 }, H = { x = -4 }, RA = { a = V(-0.6, -0.35, -0.72) }, LA = { a = V(0.62, -0.3, -0.73) }, RL = { z = 4 }, LL = { x = 6, z = -3 } }
	A.FolkFolded = { priority = "Action", loop = true, keys = {
		merge(folded, { t = 0, ease = SI }),
		merge(folded, { t = 2.6, ease = SI, T = { roll = -2 }, H = { x = -2, y = 14 } }),
		merge(folded, { t = 5.2, ease = SI }),
	} }
	local behind = { T = { lean = 4 }, H = { x = 2 }, RA = { a = V(0.2, -0.75, 0.63) }, LA = { a = V(-0.2, -0.75, 0.63) } }
	A.FolkBehind = { priority = "Action", loop = true, keys = {
		merge(behind, { t = 0, ease = SI, H = { y = -12 } }),
		merge(behind, { t = 3, ease = SI, H = { y = 14 } }),
		merge(behind, { t = 6, ease = SI, H = { y = -12 } }),
	} }

	-- talk with the hands, and the things a body does between words (one-shots over anything)
		-- the Painter at her easel: the brush arm works the canvas in small strokes, the palette hand steady,
	-- the head tilted to the work; she never looks up
	A.PainterPaint = { priority = "Idle", loop = true, keys = {
		{ t = 0, ease = SI, T = { lean = 5 }, H = { x = -10, z = 6 }, RA = { a = V(0.3, 0.55, -0.78), b = V(0, 0.8, 0.6) }, LA = { a = V(-0.6, -0.25, -0.76), b = V(-0.3, 0.9, 0.3) }, RL = {}, LL = {} },
		{ t = 0.6, ease = SI, T = { lean = 5, roll = 1 }, H = { x = -11, z = 5 }, RA = { a = V(0.42, 0.62, -0.66), b = V(0, 0.75, 0.65) } },
		{ t = 1.1, ease = SI, T = { lean = 6, roll = -1 }, H = { x = -9, z = 7 }, RA = { a = V(0.22, 0.48, -0.85), b = V(0, 0.85, 0.5) } },
		{ t = 1.7, ease = SI, T = { lean = 5 }, H = { x = -12, z = 4 }, RA = { a = V(0.5, 0.5, -0.71), b = V(0, 0.8, 0.6) } },
		{ t = 2.3, ease = SI, T = { lean = 4, yaw = 2 }, H = { x = -10, z = 8 }, RA = { a = V(0.1, 0.66, -0.74), b = V(0, 0.75, 0.66) }, LA = { a = V(-0.58, -0.3, -0.76), b = V(-0.3, 0.9, 0.3) } },
		{ t = 2.9, ease = SI, T = { lean = 5, yaw = -1 }, H = { x = -8, z = 6 }, RA = { a = V(0.36, 0.42, -0.83), b = V(0, 0.9, 0.44) } },
		{ t = 3.5, ease = SI, T = { lean = 6, roll = 1 }, H = { x = -13, z = 3 }, RA = { a = V(0.28, 0.7, -0.66), b = V(0, 0.7, 0.71) }, LA = { a = V(-0.62, -0.22, -0.75), b = V(-0.3, 0.9, 0.3) } },
		{ t = 4.2, ease = SI, T = { lean = 5 }, H = { x = -10, z = 6 }, RA = { a = V(0.3, 0.55, -0.78), b = V(0, 0.8, 0.6) }, LA = { a = V(-0.6, -0.25, -0.76), b = V(-0.3, 0.9, 0.3) } },
	} }
	-- the one moment she reacts to anyone: the brush stops mid-stroke, held off the canvas, a breath, and on
	A.PainterPause = { priority = "Action", keys = {
		{ t = 0, ease = SI, T = { lean = 5 }, H = { x = -10, z = 6 }, RA = { a = V(0.3, 0.55, -0.78), b = V(0, 0.8, 0.6) }, LA = { a = V(-0.6, -0.25, -0.76), b = V(-0.3, 0.9, 0.3) } },
		{ t = 0.25, ease = SI, T = { lean = 3 }, H = { x = -6, z = 2 }, RA = { a = V(0.34, 0.5, -0.8), b = V(0, 0.85, 0.5) } },
		{ t = 2.2, ease = SI, T = { lean = 3 }, H = { x = -5, z = 1 }, RA = { a = V(0.34, 0.5, -0.8), b = V(0, 0.85, 0.5) } },
		{ t = 2.8, ease = SI, T = { lean = 5 }, H = { x = -10, z = 6 }, RA = { a = V(0.3, 0.55, -0.78), b = V(0, 0.8, 0.6) }, LA = { a = V(-0.6, -0.25, -0.76), b = V(-0.3, 0.9, 0.3) } },
	} }

	A.FolkGesture = { priority = "Action2", keys = {
		{ t = 0, ease = SI, RA = {}, LA = {} },
		{ t = 0.35, ease = SI, RA = { a = V(0.42, -0.38, -0.82) }, H = { x = 4 } },
		{ t = 0.75, ease = SI, RA = { a = V(0.55, -0.18, -0.82) }, LA = { a = V(-0.3, -0.55, -0.78) }, H = { y = 6 } },
		{ t = 1.2, ease = SI, RA = { a = V(0.3, -0.5, -0.81) }, LA = { a = V(-0.2, -0.8, -0.56) }, H = {} },
		{ t = 1.6, ease = SI, RA = {}, LA = {}, H = {} },
	} }
	A.FolkNod = { priority = "Action2", keys = {
		{ t = 0, ease = SI, H = {} },
		{ t = 0.18, ease = SI, H = { x = -14 } },
		{ t = 0.36, ease = SI, H = { x = 2 } },
		{ t = 0.54, ease = SI, H = { x = -10 } },
		{ t = 0.8, ease = SI, H = {} },
	} }
	A.FolkShake = { priority = "Action2", keys = {
		{ t = 0, ease = SI, H = {} },
		{ t = 0.18, ease = SI, H = { y = 16 } },
		{ t = 0.36, ease = SI, H = { y = -16 } },
		{ t = 0.54, ease = SI, H = { y = 12 } },
		{ t = 0.8, ease = SI, H = {} },
	} }
	A.FolkShrug = { priority = "Action2", keys = {
		{ t = 0, ease = SI, T = {}, H = {}, RA = {}, LA = {} },
		{ t = 0.3, ease = SI, T = { y = 0.1 }, H = { z = 10 }, RA = { a = V(0.62, -0.56, -0.55) }, LA = { a = V(-0.62, -0.56, -0.55) } },
		{ t = 0.75, ease = SI, T = { y = 0.1 }, H = { z = 10 }, RA = { a = V(0.62, -0.56, -0.55) }, LA = { a = V(-0.62, -0.56, -0.55) } },
		{ t = 1.1, ease = SI, T = {}, H = {}, RA = {}, LA = {} },
	} }
	local laughing = {}
	for k = 0, 6 do
		table.insert(laughing, { t = k * 0.15, ease = SI, T = { lean = -8, y = if k % 2 == 0 then 0.02 else 0.08 }, H = { x = 14 }, LA = { a = V(0.42, -0.62, -0.66) } })
	end
	table.insert(laughing, 1, { t = 0, ease = SI, T = {}, H = {}, LA = {} })
	for i, k in laughing do
		if i > 1 then k.t += 0.15 end
	end
	table.insert(laughing, { t = 1.35, ease = SI, T = {}, H = {}, LA = {} })
	A.FolkLaugh = { priority = "Action2", keys = laughing }
	A.FolkScratch = { priority = "Action2", keys = {
		{ t = 0, ease = SI, H = {}, RA = {} },
		{ t = 0.35, ease = SI, H = { z = -10, x = -6 }, RA = { a = V(-0.15, 0.88, 0.45) } },
		{ t = 0.6, ease = SI, H = { z = -12, x = -6 }, RA = { a = V(-0.1, 0.9, 0.42) } },
		{ t = 0.85, ease = SI, H = { z = -10, x = -6 }, RA = { a = V(-0.15, 0.88, 0.45) } },
		{ t = 1.3, ease = SI, H = {}, RA = {} },
	} }
	A.FolkDrink = { priority = "Action2", keys = {
		{ t = 0, ease = SI, H = {}, RA = { b = V(0, 0.83, -0.5) } },
		{ t = 0.45, ease = SI, H = { x = 8 }, RA = { a = V(-0.82, 0.49, -0.27), b = V(0, 0.5, 0.86) } },
		{ t = 1.2, ease = SI, H = { x = 24 }, RA = { a = V(-0.8, 0.55, -0.24), b = V(0, 0.4, 0.9) } },
		{ t = 1.8, ease = SI, H = {}, RA = { b = V(0, 0.83, -0.5) } },
	} }
	A.FolkWipe = { priority = "Action2", keys = {
		{ t = 0, ease = SI, H = {}, RA = {} },
		{ t = 0.35, ease = SI, H = { x = -14 }, RA = { a = V(-0.62, 0.72, -0.31) } },
		{ t = 0.75, ease = SI, H = { x = -10, y = -10 }, RA = { a = V(-0.42, 0.86, -0.3) } },
		{ t = 1.3, ease = SI, H = {}, RA = {} },
	} }
	A.FolkStretchBack = { priority = "Action2", keys = {
		{ t = 0, ease = SI, T = {}, H = {}, RA = {}, LA = {} },
		{ t = 0.5, ease = SI, T = { lean = -14 }, H = { x = 22 }, RA = { a = V(0.25, -0.7, 0.67) }, LA = { a = V(-0.25, -0.7, 0.67) } },
		{ t = 1.3, ease = SI, T = { lean = -16 }, H = { x = 26 }, RA = { a = V(0.25, -0.7, 0.67) }, LA = { a = V(-0.25, -0.7, 0.67) } },
		{ t = 1.9, ease = SI, T = {}, H = {}, RA = {}, LA = {} },
	} }
	A.FolkBow = { priority = "Action2", keys = {
		{ t = 0, ease = SI, T = {}, H = {}, RA = {}, LA = {} },
		{ t = 0.4, ease = SI, T = { lean = 28 }, H = { x = -14 }, RA = { a = V(-0.6, -0.15, -0.79) }, LA = { a = V(-0.2, -0.72, 0.66) } },
		{ t = 0.9, ease = SI, T = { lean = 28 }, H = { x = -14 }, RA = { a = V(-0.6, -0.15, -0.79) }, LA = { a = V(-0.2, -0.72, 0.66) } },
		{ t = 1.4, ease = SI, T = {}, H = {}, RA = {}, LA = {} },
	} }
	A.FolkPoint = { priority = "Action3", keys = {
		{ t = 0, ease = QO, T = {}, H = {}, RA = {} },
		{ t = 0.2, ease = QO, T = { yaw = -12 }, H = { y = -10 }, RA = { a = V(0.35, 0.3, -0.89) } },
		{ t = 1.3, ease = SI, T = { yaw = -12 }, H = { y = -10 }, RA = { a = V(0.35, 0.32, -0.88) } },
		{ t = 1.7, ease = SI, T = {}, H = {}, RA = {} },
	} }
end

-- THE BRUISER'S CUTS (one-handed blades, DemoConfig.PLAYER.gait = "bruiser"). His stance carries the
-- point low and trailing behind him; the old cuts began and ended in the forward guard, so every swing
-- flung the blade round through his body to get there and back. These begin and end in his own stance,
-- and every path between keys was checked to keep the blade out of the body (scratchpad bladecheck.py).
-- The client plays them in place of the plain names for the player's own body (Anim.alias).
do
	local SIo, QOo, CI = { "Sine", "InOut" }, { "Quad", "Out" }, { "Cubic", "In" }
	local QIo, COo = { "Quad", "InOut" }, { "Cubic", "Out" }
	local restT = { lean = 7, y = -0.06, roll = -2, yaw = -6 }
	local restRA = { a = V(0.24, -0.96, -0.1), b = V(0.05, -0.4, 0.92) }
	local restLA = { a = V(-0.26, -0.96, -0.06) }
	local function rest(t: number, ease)
		return { t = t, ease = ease, T = restT, H = { x = -6, y = 6 }, RA = restRA, LA = restLA, RL = { x = -2, z = 4 }, LL = { x = 15, z = -4 } }
	end
	local LOW = { a = V(0.45, -0.8, -0.4), b = V(0.25, 0.3, -0.92) } -- (the blade brought round in front, low)
	local TURN = { a = V(0.75, -0.65, 0.1), b = V(0.05, -0.1, 0.99) } -- (out at the side, the point turning back)
	local GUARD = { a = V(0.12, -0.6, -0.8), b = V(0, 0.8, -0.6) }
	local BLOCK = { a = V(0.3, -0.25, -0.92), b = V(-0.95, 0.25, 0) }

	-- 1: rising from the trailing point: forward along the right side and up across to the left
	A.BLight1 = { priority = "Action", keys = {
		rest(0, QOo),
		{ t = 0.08, ease = SIo, T = { lean = 10, yaw = -14, y = -0.1 }, RA = { a = V(0.4, -0.82, 0.42), b = V(0.2, -0.25, 0.95) }, LA = { a = V(-0.35, -0.8, -0.45) }, RL = { x = -6 }, LL = { x = 12 } },
		{ t = 0.16, ease = CI, T = { lean = 12, yaw = -20, y = -0.14 }, RA = { a = V(0.62, -0.62, -0.48), b = V(0.55, -0.55, -0.62) }, LA = { a = V(-0.4, -0.75, -0.5) }, RL = { x = 10 }, LL = { x = -4 } },
		{ t = 0.3, ease = COo, T = { lean = 4, yaw = 26, y = -0.12 }, RA = { a = V(-0.15, 0.55, -0.82), b = V(-0.65, 0.7, 0.3) }, LA = { a = V(-0.55, -0.7, 0.4) }, RL = { x = 20 }, LL = { x = -12 } },
		{ t = 0.38, ease = SIo, T = { lean = 6, yaw = 18, y = -0.1 }, RA = { a = V(0.55, 0.45, -0.7), b = V(0.45, 0.85, 0.25) }, LA = { a = V(-0.45, -0.75, 0.3) }, RL = { x = 12 }, LL = { x = -6 } },
		{ t = 0.47, ease = SIo, T = { lean = 7, yaw = 4, y = -0.08 }, RA = { a = V(0.7, -0.55, -0.45), b = V(0.45, 0.1, 0.89) }, LA = restLA, RL = { x = 4 }, LL = { x = 6 } },
		rest(0.56),
	} }
	-- 1 (alternate): a flat cut from the right, round in front at the waist
	A.BLight1B = { priority = "Action", keys = {
		rest(0, QOo),
		{ t = 0.08, ease = SIo, T = { lean = 8, yaw = -30, y = -0.1 }, RA = { a = V(0.85, -0.4, 0.5), b = V(0.3, -0.05, 0.95) }, LA = { a = V(-0.4, -0.7, -0.55) }, LL = { x = 10 } },
		{ t = 0.16, ease = CI, T = { lean = 8, yaw = -20, y = -0.14 }, RA = { a = V(0.75, 0, -0.84), b = V(-0.85, 0, -0.5) }, LA = { a = V(-0.45, -0.7, -0.4) }, LL = { x = 12 } },
		{ t = 0.3, ease = COo, T = { lean = 10, yaw = 34, y = -0.2 }, RA = { a = V(-0.3, -0.25, -0.92), b = V(-0.95, 0, 0.3) }, LA = { a = V(-0.5, -0.8, 0.3) }, RL = { x = 16 }, LL = { x = -10 } },
		{ t = 0.38, ease = SIo, T = { lean = 9, yaw = 20, y = -0.14 }, RA = GUARD, LA = { a = V(-0.4, -0.8, 0.2) }, RL = { x = 10 }, LL = { x = -4 } },
		{ t = 0.44, ease = SIo, T = { lean = 8, yaw = 6, y = -0.1 }, RA = LOW, LA = restLA },
		{ t = 0.5, ease = SIo, T = restT, RA = TURN, LA = restLA },
		rest(0.56),
	} }
	-- 2: up over the right shoulder, and a falling diagonal down across to the left
	A.BLight2 = { priority = "Action", keys = {
		rest(0, QOo),
		{ t = 0.06, ease = SIo, T = { lean = 6, yaw = -12 }, RA = { a = V(0.75, -0.3, 0.6), b = V(0.3, 0.2, 0.93) }, LA = { a = V(-0.35, -0.8, -0.4) } },
		{ t = 0.14, ease = CI, T = { lean = -4, yaw = -26, y = 0.02 }, RA = { a = V(0.6, 0.75, 0.25), b = V(0.05, 0.25, 0.97) }, LA = { a = V(-0.4, -0.7, -0.55) }, RL = { x = -8 }, LL = { x = 14 } },
		{ t = 0.28, ease = COo, T = { lean = 16, yaw = 28, y = -0.24 }, RA = { a = V(-0.35, -0.5, -0.8), b = V(-0.35, 0.55, -0.76) }, LA = { a = V(-0.5, -0.75, 0.4) }, RL = { x = 22 }, LL = { x = -14 } },
		{ t = 0.38, ease = SIo, T = { lean = 12, yaw = 14, y = -0.18 }, RA = LOW, LA = { a = V(-0.4, -0.8, 0.2) }, RL = { x = 12 }, LL = { x = -4 } },
		{ t = 0.46, ease = SIo, T = restT, RA = TURN, LA = restLA },
		rest(0.54),
	} }
	-- 2 (alternate): brought round in front, then a backhand rising out to the right
	A.BLight2B = { priority = "Action", keys = {
		rest(0, QOo),
		{ t = 0.04, ease = SIo, T = { lean = 8, yaw = -4 }, RA = LOW, LA = restLA },
		{ t = 0.08, ease = SIo, T = { lean = 9, yaw = 6 }, RA = GUARD, LA = restLA },
		{ t = 0.14, ease = CI, T = { lean = 8, yaw = 24, y = -0.1 }, RA = { a = V(-0.35, -0.7, -0.6), b = V(-0.7, 0.3, -0.65) }, LA = { a = V(-0.45, -0.75, 0.35) }, RL = { x = 12 }, LL = { x = -6 } },
		{ t = 0.28, ease = COo, T = { lean = 4, yaw = -30, y = -0.12 }, RA = { a = V(0.75, 0.35, -0.55), b = V(0.35, 0.8, 0.45) }, LA = { a = V(-0.35, -0.8, -0.5) }, LL = { x = 16 }, RL = { x = -10 } },
		{ t = 0.42, ease = SIo, T = { lean = 6, yaw = -12, y = -0.08 }, RA = { a = V(0.8, -0.55, -0.25), b = V(0.3, 0.1, 0.95) }, LA = restLA },
		rest(0.54),
	} }
	-- 3: the heavy one of the chain: up over the shoulder, point behind the head, down hard in front
	A.BLight3 = { priority = "Action", keys = {
		rest(0, QOo),
		{ t = 0.1, ease = SIo, T = { lean = 4, yaw = -8 }, RA = { a = V(0.5, -0.2, 0.84), b = V(0.1, -0.95, 0.3) }, LA = { a = V(-0.3, -0.6, -0.7) } },
		{ t = 0.24, ease = CI, T = { lean = -12, yaw = -10, y = 0.05 }, RA = { a = V(0.2, 0.95, 0.25), b = V(0, -0.25, 0.97) }, LA = { a = V(-0.2, 0.7, -0.6) }, RL = { x = -10 }, LL = { x = 25 } },
		{ t = 0.4, ease = COo, T = { lean = 22, y = -0.35 }, RA = { a = V(0.12, -0.55, -0.83), b = V(0, 0.83, -0.55) }, LA = { a = V(-0.3, -0.9, 0.2) }, LL = { x = 30 }, RL = { x = -25 } },
		{ t = 0.56, ease = SIo, T = { lean = 16, y = -0.25 }, RA = LOW, LA = { a = V(-0.3, -0.9, 0.1) }, LL = { x = 20 }, RL = { x = -14 } },
		{ t = 0.7, ease = SIo, T = restT, RA = TURN, LA = restLA, LL = { x = 10 }, RL = { x = -2 } },
		rest(0.82),
	} }
	-- the charged blow: the same road as the third cut, wound further back and held at the top
	A.BHeavy = { priority = "Action", keys = {
		rest(0, { "Sine", "Out" }),
		{ t = 0.16, ease = SIo, T = { lean = 4, yaw = -12 }, RA = { a = V(0.5, -0.2, 0.84), b = V(0.1, -0.95, 0.3) }, LA = { a = V(-0.35, -0.6, -0.7) }, LL = { x = 8 } },
		{ t = 0.42, ease = CI, T = { lean = -16, yaw = -18, y = 0.06 }, RA = { a = V(0.25, 0.94, 0.3), b = V(0, -0.3, 0.95) }, LA = { a = V(-0.25, 0.75, -0.6) }, RL = { x = -14 }, LL = { x = 28 } },
		{ t = 0.6, ease = COo, T = { lean = 28, y = -0.45 }, RA = { a = V(0.1, -0.5, -0.86), b = V(0, 0.86, -0.5) }, LA = { a = V(-0.3, -0.9, 0.25) }, LL = { x = 34 }, RL = { x = -28 } },
		{ t = 0.8, ease = SIo, T = { lean = 18, y = -0.3 }, RA = LOW, LA = { a = V(-0.3, -0.9, 0.1) }, LL = { x = 22 }, RL = { x = -16 } },
		{ t = 0.95, ease = SIo, T = restT, RA = TURN, LA = restLA, LL = { x = 10 } },
		rest(1.1),
	} }
	-- the guard: the blade brought round in front, then across; held (to 60s) until let go
	A.BBlock = { priority = "Action", keys = {
		{ t = 0, ease = SIo, T = restT, RA = restRA, LA = restLA },
		{ t = 0.04, ease = SIo, T = { lean = 6 }, RA = LOW, LA = { a = V(0.2, -0.6, -0.75) } },
		{ t = 0.1, T = { lean = 4 }, RA = BLOCK, LA = { a = V(0.5, -0.3, -0.8) } },
		{ t = 60, T = { lean = 4 }, RA = BLOCK, LA = { a = V(0.5, -0.3, -0.8) } },
	} }
	-- and let go: round in front and back to the trailing point
	A.BBlockOut = { priority = "Action", keys = {
		{ t = 0, ease = SIo, T = { lean = 4 }, RA = BLOCK, LA = { a = V(0.5, -0.3, -0.8) } },
		{ t = 0.08, ease = SIo, T = { lean = 6 }, RA = LOW, LA = restLA },
		{ t = 0.18, T = restT, RA = restRA, LA = restLA },
	} }
	-- the parry: from the guard, the blade beaten up and out to the right, then home
	A.BParry = { priority = "Action2", keys = {
		{ t = 0, ease = COo, T = { lean = 4 }, RA = BLOCK, LA = { a = V(0.5, -0.3, -0.8) } },
		{ t = 0.1, ease = QIo, T = { yaw = -20 }, RA = { a = V(0.7, 0.2, -0.68), b = V(0.2, 0.95, 0.2) }, LA = { a = V(-0.3, -0.8, -0.4) } },
		{ t = 0.3, ease = SIo, T = { yaw = -8, lean = 4 }, RA = { a = V(0.75, -0.3, -0.55), b = V(0.3, 0.3, 0.9) }, LA = restLA },
		{ t = 0.45, T = restT, RA = restRA, LA = restLA },
	} }
	-- the riposte: drawn back low at the side, then driven in, and home round the side
	A.BRiposte = { priority = "Action2", keys = {
		rest(0, QOo),
		{ t = 0.18, ease = SIo, T = { yaw = -16, lean = -2 }, RA = { a = V(0.45, -0.75, 0.45), b = V(0.15, -0.3, 0.94) }, LA = { a = V(-0.5, -0.4, -0.75) } },
		{ t = 0.3, ease = { "Back", "In" }, T = { yaw = -20, lean = -5 }, RA = { a = V(0.55, -0.55, 0.6), b = V(0.3, 0.75, -0.6) }, LA = { a = V(-0.5, -0.4, -0.75) } },
		{ t = 0.45, ease = { "Linear", "In" }, T = { yaw = 15, lean = 18, y = -0.3 }, RA = { a = V(0.1, -0.75, -0.65), b = V(0, 0.65, -0.75) }, LA = { a = V(-0.4, -0.7, 0.5) }, LL = { x = 30 }, RL = { x = -20 } },
		{ t = 0.8, ease = QIo, T = { yaw = 15, lean = 18, y = -0.3 }, RA = { a = V(0.1, -0.75, -0.65), b = V(0, 0.65, -0.75) }, LA = { a = V(-0.4, -0.7, 0.5) }, LL = { x = 30 }, RL = { x = -20 } },
		{ t = 0.92, ease = SIo, T = { lean = 12, y = -0.2 }, RA = LOW, LA = restLA, LL = { x = 16 }, RL = { x = -8 } },
		{ t = 1.0, ease = SIo, T = restT, RA = TURN, LA = restLA },
		rest(1.1),
	} }
	-- struck: the head goes back, the blade arm flies out but the point stays behind
	A.BHit = { priority = "Action2", keys = {
		{ t = 0, ease = COo, T = restT, H = { x = -6 }, RA = restRA, LA = restLA },
		{ t = 0.08, ease = QIo, T = { lean = -14, yaw = 8 }, H = { x = 15 }, RA = { a = V(0.4, -0.6, 0.5), b = V(0.1, -0.3, 0.95) }, LA = { a = V(-0.4, -0.6, 0.5) } },
		{ t = 0.4, T = restT, H = { x = -6 }, RA = restRA, LA = restLA },
	} }
	A.BHitB = { priority = "Action2", keys = {
		{ t = 0, ease = COo, T = restT, H = { x = -6 }, RA = restRA, LA = restLA },
		{ t = 0.08, ease = QIo, T = { lean = -8, yaw = -16, roll = 8 }, H = { x = 10, y = 20 }, RA = { a = V(0.7, -0.5, 0.3), b = V(0.25, -0.2, 0.95) }, LA = { a = V(-0.2, -0.4, -0.85) } },
		{ t = 0.42, T = restT, H = { x = -6 }, RA = restRA, LA = restLA },
	} }
	-- staggered (a guard broken): flung back, the arms wide, the point still trailing
	A.BStagger = { priority = "Action3", keys = {
		{ t = 0, ease = COo, T = restT, H = {}, RA = restRA, LA = restLA, RL = {}, LL = {} },
		{ t = 0.15, ease = QIo, T = { lean = -20, y = -0.2 }, H = { x = 20 }, RA = { a = V(0.8, -0.5, 0.3), b = V(0.25, -0.1, 0.96) }, LA = { a = V(-0.8, -0.5, 0.3) }, RL = { x = -12 }, LL = { x = 16 } },
		{ t = 0.6, ease = { "Sine", "In" }, T = { lean = -10, y = -0.1 }, H = { x = 10 }, RA = { a = V(0.6, -0.7, 0.3), b = V(0.15, -0.2, 0.97) }, LA = { a = V(-0.5, -0.8, 0.2) }, RL = { x = -6 }, LL = { x = 8 } },
		{ t = 1.0, T = restT, H = { x = -6, y = 6 }, RA = restRA, LA = restLA, RL = { x = -2, z = 4 }, LL = { x = 15, z = -4 } },
	} }
end


-- THE ENEMIES' OWN CARRIAGES. Every fighter of the living used to stand in the player's old guard and
-- cut with the player's old cuts (two of which pass through the body). Each kind now stands its own
-- way and cuts with clean ones (every path checked with scratchpad bladecheck.py): the cuts begin and
-- end in the old guard (StanceL), and every stance goes to and from it cleanly.
--   AIStanceGuard  the watch and the traitors: point at your throat, the free hand by the pommel
--   AIStanceLow    raiders: crouched, the point low at your knees, the free hand out for balance
--   AIStanceHigh   Gorran's soldiers and sergeants: the blade up by the right shoulder, ready to fall
--   AIStanceSkel   the dead: hunched, the arm hanging, the point dragging
--   AICut1 (falling diagonal), AICut2 (backhand rising), AIHeavy (overhead), AIThrust
do
	local SIo, QOo, CI, COo = { "Sine", "InOut" }, { "Quad", "Out" }, { "Cubic", "In" }, { "Cubic", "Out" }
	local SLRA, SLLA = P.stanceL.RA, P.stanceL.LA
	local LOW = { a = V(0.45, -0.8, -0.4), b = V(0.25, 0.3, -0.92) }
	local GUARD = { a = V(0.12, -0.6, -0.8), b = V(0, 0.8, -0.6) }
	local function stand(base, mid, length)
		return breathe(base, mid, length)
	end
	local guard = { T = { lean = 4, yaw = -8 }, H = { x = -2 }, RA = { a = V(0.3, -0.55, -0.78), b = V(-0.15, 0.45, -0.88) }, LA = { a = V(0.25, -0.75, -0.6) }, RL = { x = -4, z = 6 }, LL = { x = 10, z = -6 } }
	A.AIStanceGuard = stand(guard, { T = { lean = 5, yaw = -9, y = -0.04 }, RA = { a = V(0.3, -0.53, -0.79), b = V(-0.15, 0.45, -0.88) } }, 2.4)
	local low = { T = { lean = 16, yaw = -12, y = -0.35 }, H = { x = -14 }, RA = { a = V(0.25, -0.92, -0.3), b = V(0.05, 0.3, -0.95) }, LA = { a = V(-0.75, -0.55, -0.35) }, RL = { x = -14, z = 10 }, LL = { x = 26, z = -10 } }
	A.AIStanceLow = stand(low, { T = { lean = 18, yaw = -14, y = -0.4 }, LA = { a = V(-0.78, -0.5, -0.38) } }, 1.8)
	local high = { T = { lean = 6, yaw = -16 }, H = { x = -4, y = 10 }, RA = { a = V(0.6, 0.25, -0.75), b = V(0.15, 0.85, 0.5) }, LA = { a = V(-0.2, -0.85, -0.45) }, RL = { x = -10, z = 8 }, LL = { x = 14, z = -8 } }
	A.AIStanceHigh = stand(high, { T = { lean = 7, yaw = -17, y = -0.05 }, RA = { a = V(0.6, 0.27, -0.75), b = V(0.15, 0.85, 0.5) } }, 2.8)
	local skel = { T = { lean = 22, roll = 6, y = -0.2 }, H = { x = -20, y = -12, z = 8 }, RA = { a = V(0.2, -0.97, 0.1), b = V(0.1, -0.5, -0.85) }, LA = { a = V(-0.15, -0.95, -0.2) }, RL = { x = -6, z = 4 }, LL = { x = 10, z = -6 } }
	A.AIStanceSkel = stand(skel, { T = { lean = 24, roll = 4, y = -0.25 }, H = { x = -24, y = -6, z = 10 } }, 3.2)

	A.AICut1 = { priority = "Action", keys = {
		{ t = 0, ease = QOo, T = {}, RA = SLRA, LA = SLLA, RL = {}, LL = {} },
		{ t = 0.16, ease = CI, T = { yaw = -26, lean = -4 }, RA = { a = V(0.6, 0.75, 0.25), b = V(0.05, 0.25, 0.97) }, LA = { a = V(-0.4, -0.7, -0.55) }, RL = { x = -8 }, LL = { x = 14 } },
		{ t = 0.3, ease = COo, T = { yaw = 28, lean = 16, y = -0.24 }, RA = { a = V(-0.35, -0.5, -0.8), b = V(-0.35, 0.55, -0.76) }, LA = { a = V(-0.5, -0.75, 0.4) }, RL = { x = 22 }, LL = { x = -14 } },
		{ t = 0.42, ease = SIo, T = { yaw = 12, lean = 10, y = -0.12 }, RA = LOW, LA = { a = V(-0.4, -0.8, 0.2) }, RL = { x = 10 }, LL = { x = -4 } },
		{ t = 0.56, T = {}, RA = SLRA, LA = SLLA, RL = {}, LL = {} },
	} }
	A.AICut2 = { priority = "Action", keys = {
		{ t = 0, ease = QOo, T = {}, RA = SLRA, LA = SLLA, RL = {}, LL = {} },
		{ t = 0.06, ease = SIo, T = { yaw = 6 }, RA = GUARD, LA = SLLA },
		{ t = 0.15, ease = CI, T = { yaw = 26, lean = 8, y = -0.1 }, RA = { a = V(-0.35, -0.7, -0.6), b = V(-0.7, 0.3, -0.65) }, LA = { a = V(-0.45, -0.75, 0.35) }, RL = { x = 12 }, LL = { x = -6 } },
		{ t = 0.29, ease = COo, T = { yaw = -30, lean = 4, y = -0.12 }, RA = { a = V(0.75, 0.35, -0.55), b = V(0.35, 0.8, 0.45) }, LA = { a = V(-0.35, -0.8, -0.5) }, LL = { x = 16 }, RL = { x = -10 } },
		{ t = 0.42, ease = SIo, T = { yaw = -12 }, RA = { a = V(0.6, -0.55, -0.55), b = V(0.2, 0.55, -0.8) }, LA = SLLA },
		{ t = 0.56, T = {}, RA = SLRA, LA = SLLA, RL = {}, LL = {} },
	} }
	A.AIHeavy = { priority = "Action", keys = {
		{ t = 0, ease = { "Sine", "Out" }, T = {}, RA = SLRA, LA = SLLA, RL = {}, LL = {} },
		{ t = 0.18, ease = SIo, T = { lean = 4, yaw = -12 }, RA = { a = V(0.55, -0.1, 0.83), b = V(0.1, -0.95, 0.2) }, LA = { a = V(-0.35, -0.6, -0.7) }, LL = { x = 8 } },
		{ t = 0.42, ease = CI, T = { lean = -16, yaw = -16, y = 0.06 }, RA = { a = V(0.2, 0.95, 0.25), b = V(0, -0.25, 0.97) }, LA = { a = V(-0.25, 0.75, -0.6) }, RL = { x = -14 }, LL = { x = 28 } },
		{ t = 0.6, ease = COo, T = { lean = 28, y = -0.45 }, RA = { a = V(0.12, -0.55, -0.83), b = V(0, 0.83, -0.55) }, LA = { a = V(-0.3, -0.9, 0.25) }, LL = { x = 34 }, RL = { x = -28 } },
		{ t = 0.82, ease = SIo, T = { lean = 16, y = -0.25 }, RA = LOW, LA = { a = V(-0.3, -0.9, 0.1) }, LL = { x = 20 }, RL = { x = -14 } },
		{ t = 1.1, T = {}, RA = SLRA, LA = SLLA, RL = {}, LL = {} },
	} }
	A.AIThrust = { priority = "Action", keys = {
		{ t = 0, ease = QOo, T = {}, RA = SLRA, LA = SLLA, RL = {}, LL = {} },
		{ t = 0.22, ease = CI, T = { yaw = -20, lean = -4 }, RA = { a = V(0.5, -0.55, 0.65), b = V(0.1, 0.75, -0.65) }, LA = { a = V(-0.5, -0.4, -0.75) }, RL = { x = -10 }, LL = { x = 12 } },
		{ t = 0.34, ease = COo, T = { yaw = 12, lean = 20, y = -0.3 }, RA = { a = V(0.15, -0.2, -0.97), b = V(0, 0.97, -0.2) }, LA = { a = V(-0.45, -0.6, 0.6) }, LL = { x = 32 }, RL = { x = -22 } },
		{ t = 0.6, ease = SIo, T = { yaw = 6, lean = 10, y = -0.12 }, RA = GUARD, LA = SLLA, LL = { x = 12 }, RL = { x = -6 } },
		{ t = 0.8, T = {}, RA = SLRA, LA = SLLA, RL = {}, LL = {} },
	} }
end


-- THE JEWEL-BEARER'S DRAW (DemoClient.VineBlade grows the blade out of the arm while these play). The
-- arm comes up and out to the side, unlooked-at (no head key: the eyes stay where they were), the
-- thorns make the blade in the raised hand, and it comes down round in front to the trailing point
-- of the bruiser's stance. The put-away lifts it out in front while the thorns take it back. Paths
-- checked clear of the body (scratchpad vinedraw.py).
do
	local QOo, SIo, COo = { "Quad", "Out" }, { "Sine", "InOut" }, { "Cubic", "Out" }
	local restT = { lean = 7, y = -0.06, roll = -2, yaw = -6 }
	local HANG = { a = V(0, -1, 0), b = V(0, 0, -1) }
	local REST = { a = V(0.24, -0.96, -0.1), b = V(0.05, -0.4, 0.92) }
	A.VineDraw = { priority = "Action", keys = {
		{ t = 0, ease = COo, T = {}, RA = HANG },
		{ t = 0.18, ease = SIo, T = { yaw = -8, lean = -2 }, RA = { a = V(0.9, 0.25, -0.35), b = V(-0.35, 0.8, -0.5) } },
		{ t = 0.46, ease = SIo, T = { yaw = -10, lean = -2 }, RA = { a = V(0.88, 0.3, -0.37), b = V(-0.35, 0.8, -0.5) } },
		{ t = 0.6, ease = SIo, T = { lean = 6, yaw = -4 }, RA = { a = V(0.45, -0.8, -0.4), b = V(0.25, 0.3, -0.92) } },
		{ t = 0.7, ease = QOo, T = restT, RA = { a = V(0.75, -0.65, 0.1), b = V(0.05, -0.1, 0.99) } },
		{ t = 0.8, T = restT, RA = REST },
	} }
	A.VineSheathe = { priority = "Action", keys = {
		{ t = 0, ease = SIo, T = restT, RA = REST },
		{ t = 0.1, ease = SIo, T = restT, RA = { a = V(0.75, -0.65, 0.1), b = V(0.05, -0.1, 0.99) } },
		{ t = 0.28, ease = SIo, T = { lean = 2, yaw = -6 }, RA = { a = V(0.75, -0.2, -0.6), b = V(0.2, 0.75, -0.6) } },
		{ t = 0.45, ease = SIo, T = { lean = 2, yaw = -6 }, RA = { a = V(0.74, -0.22, -0.6), b = V(0.2, 0.75, -0.6) } },
		{ t = 0.7, T = {}, RA = HANG },
	} }
end


-- THE CHAMBER'S CUT, AS IT IS NOW (Memories SCRIPTS.Annex). The man in the line is across the room;
-- he sinks onto his heels with the blade low behind him, and is past you before you see him move
-- (the stage moves him; the pose snaps from the crouch to the finish at 10.68): turned away, lunged
-- deep, the arm out and the blade level behind him. He holds it while you walk on, then rises, flicks
-- the blood off, and looks back. Your body doesn't know: it walks on slowly, a hand going up to where
-- your head was, until the knees go (HeadlessStagger, from 10.7 on the stage's clock).
do
	local SIo, QOo, CI = { "Sine", "InOut" }, { "Quad", "Out" }, { "Cubic", "In" }
	local post = { T = { roll = 3, lean = 4 }, H = { x = -4 }, RA = { a = V(-0.3, -0.5, -0.8), b = V(0, -0.85, 0.5) }, LA = { a = V(0.3, -0.5, -0.8) }, RL = { z = 4 }, LL = { z = -3, x = 5 } }
	local ready = { T = { lean = 24, yaw = 30, y = -0.75 }, H = { y = -25, x = -6 }, RA = { a = V(0.45, -0.8, 0.4), b = V(0.1, -0.35, 0.93) }, LA = { a = V(-0.25, -0.45, -0.86) }, RL = { x = -32, z = 6 }, LL = { x = 42, z = -6 } }
	local finish = { T = { lean = 20, yaw = -30, y = -0.95 }, H = { y = 12, x = 4 }, RA = { a = V(0.95, 0.05, -0.3), b = V(0.3, 0, 0.95) }, LA = { a = V(-0.65, -0.45, -0.6) }, RL = { x = -40, z = 6 }, LL = { x = 50, z = -6 } }
	local stand = { T = { lean = 3 }, H = { y = -50, x = -8 }, RA = { a = V(0.3, -0.92, -0.25), b = V(0.05, -0.4, 0.92) }, LA = { a = V(-0.1, -0.98, -0.1) }, RL = {}, LL = {} }
	A.AnnexHeadsman = { priority = "Action4", keys = {
		merge(post, { t = 0, ease = SIo }),
		merge(post, { t = 9.6, ease = SIo }),
		merge(post, { t = 10.2, ease = SIo, H = { x = -2, y = -40 } }),
		merge(ready, { t = 10.5, ease = SIo }),
		merge(ready, { t = 10.66, ease = { "Linear", "In" }, T = { lean = 26, yaw = 32, y = -0.8 } }),
		merge(finish, { t = 10.68, ease = SIo }),
		merge(finish, { t = 11.4, ease = SIo, T = { lean = 19, yaw = -30, y = -0.92 } }),
		merge(finish, { t = 12.2, ease = SIo, T = { lean = 19, yaw = -30, y = -0.92 } }),
		{ t = 12.55, ease = QOo, T = { lean = 6, yaw = -10, y = -0.2 }, H = { y = -30, x = -5 }, RA = { a = V(0.55, -0.75, -0.35), b = V(0.15, -0.45, 0.88) }, LA = { a = V(-0.2, -0.95, -0.2) }, RL = { x = -8 }, LL = { x = 10 } },
		merge(stand, { t = 13.0, ease = SIo }),
		merge(stand, { t = 30 }),
	} }

	local down = { T = { lean = 90, y = -2.5 }, RA = { a = V(0.35, 0.9, -0.1) }, LA = { a = V(-0.7, 0.55, -0.1) }, RL = { x = -4, z = 6 }, LL = { x = 6, z = -8 } }
	local neck = V(0.75, 0.35, -0.56) -- (the left hand, up at the front of the neck)
	A.HeadlessStagger = { priority = "Action4", keys = {
		{ t = 0, ease = SIo, T = { lean = 10, y = -0.05 }, RA = { a = V(0.25, -0.85, -0.45) }, LA = { a = V(-0.25, -0.85, 0.45) }, RL = { x = 28 }, LL = { x = -26 } },
		{ t = 0.35, ease = SIo, T = { lean = 4, roll = 3 }, RA = { a = V(0.3, -0.9, -0.3) }, LA = { a = V(-0.35, -0.85, -0.3) }, RL = { x = -16 }, LL = { x = 18 } },
		{ t = 0.85, ease = SIo, T = { lean = 2, roll = -4, yaw = 6 }, RA = { a = V(0.35, -0.88, -0.3) }, LA = { a = V(0.2, 0.1, -0.97) }, RL = { x = 14 }, LL = { x = -12 } },
		{ t = 1.4, ease = SIo, T = { lean = 3, roll = 4, yaw = -8 }, RA = { a = V(0.55, -0.7, -0.45) }, LA = { a = neck }, RL = { x = -12 }, LL = { x = 12 } },
		{ t = 1.9, ease = SIo, T = { lean = 5, roll = -3, yaw = 10 }, RA = { a = V(0.65, -0.55, -0.52) }, LA = { a = V(0.72, 0.38, -0.58) }, RL = { x = 12 }, LL = { x = -10 } },
		{ t = 2.3, ease = SIo, T = { lean = 8, roll = 2, yaw = 4, y = -0.15 }, RA = { a = V(0.55, -0.7, -0.45) }, LA = { a = V(0.5, 0.2, -0.84) }, RL = { x = -6 }, LL = { x = 8 } },
		{ t = 2.6, ease = CI, T = { lean = 18, y = -1.0 }, RA = { a = V(0.3, -0.6, -0.74) }, LA = { a = V(-0.2, -0.5, -0.84) }, RL = { x = 35 }, LL = { x = 30 } },
		merge(down, { t = 2.95, ease = QOo }),
		merge(down, { t = 3.1, ease = SIo, T = { lean = 90, y = -2.42 } }),
		merge(down, { t = 3.3, ease = SIo }),
		merge(down, { t = 12 }),
	} }
end

AnimBuilder.ANIMS = A

----- Building -----
-- poses only know Linear, Constant, Elastic, Bounce and cubic curves; the softer names all map to CubicV2
local STYLE_MAP = { Quad = "CubicV2", Sine = "CubicV2", Cubic = "CubicV2", Back = "CubicV2" }

local function easing(styleName: string?, dirName: string?): (Enum.PoseEasingStyle, Enum.PoseEasingDirection)
	local style = Enum.PoseEasingStyle.Linear
	local dir = Enum.PoseEasingDirection.In
	if styleName then
		style = (Enum.PoseEasingStyle :: any)[STYLE_MAP[styleName] or styleName]
	end
	if dirName then
		dir = (Enum.PoseEasingDirection :: any)[dirName]
	end
	return style, dir
end

-- fills each key so every limb the animation touches has a value at every key
local groundKey -- (set below, once the joints are known) lowers a key's torso until a foot meets the floor

local function resolve(def)
	local used = {}
	for _, key in def.keys do
		for _, limb in LIMB_ORDER do
			if key[limb] then
				used[limb] = true
			end
		end
		if key.ground then
			used.T = true
		end
	end
	local last = {}
	local out = {}
	for _, key in def.keys do
		local k = { t = key.t, ease = key.ease }
		for limb in used do
			k[limb] = key[limb] or last[limb] or {}
			last[limb] = k[limb]
		end
		table.insert(out, k)
	end
	for n, key in def.keys do
		if key.ground then
			groundKey(out[n], used)
		end
	end
	return out, used
end

local function makePose(name: string, cf: CFrame, style, dir): Pose
	local pose = Instance.new("Pose")
	pose.Name = name
	pose.CFrame = cf
	pose.EasingStyle = style
	pose.EasingDirection = dir
	return pose
end

function AnimBuilder.sequence(name: string): KeyframeSequence
	local def = A[name]
	local seq = Instance.new("KeyframeSequence")
	seq.Name = name
	seq.Loop = def.loop == true
	seq.Priority = (Enum.AnimationPriority :: any)[def.priority or "Action"]
	local keys, used = resolve(def)
	for _, key in keys do
		local style, dir = easing(key.ease and key.ease[1], key.ease and key.ease[2])
		local frame = Instance.new("Keyframe")
		frame.Time = key.t
		local root = makePose("HumanoidRootPart", CFrame.identity, style, dir)
		root.Weight = 0
		root.Parent = frame
		local torso = makePose("Torso", if used.T then AnimBuilder.transform("T", key.T) else CFrame.identity, style, dir)
		if not used.T then
			torso.Weight = 0
		end
		torso.Parent = root
		for _, limb in LIMB_ORDER do
			if limb ~= "T" and used[limb] then
				makePose(KEY_TO_PART[limb], AnimBuilder.transform(limb, key[limb]), style, dir).Parent = torso
			end
		end
		frame.Parent = seq
	end
	return seq
end

function AnimBuilder.build()
	local demo = ReplicatedStorage:WaitForChild("Demo")
	local folder = demo:FindFirstChild("Animations") or Instance.new("Folder")
	folder.Name = "Animations"
	folder.Parent = demo
	local names = {}
	for name in A do
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		AnimBuilder.sequence(name).Parent = folder
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

----- Previewing (anchored statues of a pose, for screenshots) -----
local C0 = {
	Torso = { p = "HumanoidRootPart", c0 = CFrame.new(0, 0, 0) * ROOT_ROT, c1 = CFrame.new(0, 0, 0) * ROOT_ROT },
	Head = { p = "Torso", c0 = CFrame.new(0, 1, 0) * ROOT_ROT, c1 = CFrame.new(0, -0.5, 0) * ROOT_ROT },
	["Right Arm"] = { p = "Torso", c0 = CFrame.new(1, 0.5, 0) * RIGHT_ROT, c1 = CFrame.new(-0.5, 0.5, 0) * RIGHT_ROT },
	["Left Arm"] = { p = "Torso", c0 = CFrame.new(-1, 0.5, 0) * LEFT_ROT, c1 = CFrame.new(0.5, 0.5, 0) * LEFT_ROT },
	["Right Leg"] = { p = "Torso", c0 = CFrame.new(1, -1, 0) * RIGHT_ROT, c1 = CFrame.new(0.5, 1, 0) * RIGHT_ROT },
	["Left Leg"] = { p = "Torso", c0 = CFrame.new(-1, -1, 0) * LEFT_ROT, c1 = CFrame.new(-0.5, 1, 0) * LEFT_ROT },
}
AnimBuilder.JOINTS = C0

-- a resolved key -> part CFrames relative to the root
local function framesOf(key, used): { [string]: CFrame }
	local frames = { HumanoidRootPart = CFrame.identity }
	local function place(part: string, limb: string?)
		local j = C0[part]
		local t = if limb and used[limb] then AnimBuilder.transform(limb, key[limb]) else CFrame.identity
		frames[part] = frames[j.p] * j.c0 * t * j.c1:Inverse()
	end
	place("Torso", "T")
	place("Head", "H")
	place("Right Arm", "RA")
	place("Left Arm", "LA")
	place("Right Leg", "RL")
	place("Left Leg", "LL")
	return frames
end

-- the floor is 3 studs under the root; the torso's height is whatever puts the lower foot on it
groundKey = function(key, used)
	local T = table.clone(key.T or {})
	T.y = 0
	key.T = T
	local frames = framesOf(key, used)
	local lowest = math.huge
	for _, leg in { "Left Leg", "Right Leg" } do
		for _, x in { -0.5, 0.5 } do
			for _, y in { -1, 1 } do
				for _, z in { -0.5, 0.5 } do
					lowest = math.min(lowest, (frames[leg] * Vector3.new(x, y, z)).Y)
				end
			end
		end
	end
	T.y = -3 - lowest
end

-- pose at a keyframe index of an animation -> part CFrames relative to the root
function AnimBuilder.partFrames(name: string, index: number): { [string]: CFrame }
	local keys, used = resolve(A[name])
	return framesOf(keys[index], used)
end

function AnimBuilder.keyCount(name: string): number
	return #A[name].keys
end

return AnimBuilder