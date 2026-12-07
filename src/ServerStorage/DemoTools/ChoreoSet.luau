--!nonstrict
-- ChoreoSet (pass 8d): the new animations, written for Choreo. Poses are AnimBuilder's stage directions
-- (torso space: +X right, +Y up, -Z ahead; arms { a = where the arm points, b = where the back of the hand or
-- the blade points }; T = { lean (forward +), yaw (left +), roll, y }; H and legs in degrees, x + forward / up).
-- The thorn's casts have their release on a "Release" marker at the power's windup (Thornwork stretches each
-- to windup + 0.3 s); every one winds up the other way first, snaps through on a hard curve, follows through
-- past the mark, and settles.

local function V(x, y, z)
	return Vector3.new(x, y, z)
end
local function with(base, over)
	local p = table.clone(base)
	for k, v in over or {} do
		p[k] = v
	end
	return p
end
local function key(t, ease, pose, extra)
	local k = with(pose, extra)
	k.t, k.ease = t, ease
	return k
end

local SIO, QO, QI, CO = { "Sine", "InOut" }, { "Quad", "Out" }, { "Quad", "In" }, { "Cubic", "Out" }
local XI, XO, QUI, QUO = { "Expo", "In" }, { "Expo", "Out" }, { "Quart", "In" }, { "Quart", "Out" }
-- (the head trails the torso most, the free hand more than the casting one)
local OV = { H = { lag = 0.06, w = 0.65 }, RA = { lag = 0.035, w = 0.3 }, LA = { lag = 0.045, w = 0.45 } }
local REST = { T = {}, H = {}, RA = { a = V(0.12, -0.97, -0.18) }, LA = { a = V(-0.12, -0.97, -0.18) }, RL = {}, LL = {} }

local S = {}

----- The thorn: offense -----
-- (pass 11d: the four you keep, remade bigger: the whole body throws them)
local LIN = { "Linear", "In" }
-- the lash: wound right round the other way, then the whole body whips through and on past, the arm trailing the
-- crack, the back foot pivoting
S.CastLash = { priority = "Action2", overlap = OV, settle = true, markers = { { 0.12, "Release" } }, keys = {
	key(0, SIO, REST),
	key(0.07, QUI, { T = { yaw = -70, lean = -6, y = -0.15 }, H = { y = 32, x = 4 }, RA = { a = V(0.8, 0.45, 0.4), b = V(0, 1, 0) }, LA = { a = V(-0.2, -0.3, -0.93) }, RL = { x = -14 }, LL = { x = 18 } }),
	key(0.12, XO, { T = { yaw = 20, lean = 16, y = -0.3 }, H = { y = -10 }, RA = { a = V(0.1, 0.1, -0.99), b = V(0, -1, 0) }, LA = { a = V(-0.7, -0.4, 0.55) }, RL = { x = 24 }, LL = { x = -18 } }),
	key(0.22, QO, { T = { yaw = 95, lean = 20, y = -0.35, roll = -8 }, H = { y = -32 }, RA = { a = V(-0.75, -0.25, -0.6), b = V(0, -1, 0) }, LA = { a = V(-0.4, -0.6, 0.7) }, RL = { x = 28 }, LL = { x = -24 } }),
	key(0.42, nil, REST),
} }

-- the cut: dropped low and wound up, then a whole turn round on the planted feet, the arm out flat at shin height,
-- the crescent going round with it
S.CastCut = { priority = "Action2", overlap = OV, settle = true, plant = true, markers = { { 0.18, "Release" } }, keys = {
	key(0, SIO, REST),
	key(0.1, QUI, { T = { yaw = 80, lean = 12, y = -0.8 }, H = { y = -22 }, RA = { a = V(-0.8, 0, 0.6), b = V(0, 1, 0) }, LA = { a = V(-0.4, -0.6, 0.7) }, RL = { x = 48 }, LL = { x = -28 } }),
	key(0.18, LIN, { T = { yaw = 0, lean = 16, y = -1 }, H = {}, RA = { a = V(0.3, -0.05, -0.95), b = V(0, 1, 0) }, LA = { a = V(-0.75, -0.25, 0.6) }, RL = { x = 50 }, LL = { x = -30 } }),
	key(0.25, LIN, { T = { yaw = -90, lean = 16, y = -1 }, H = { y = 14 }, RA = { a = V(0.97, -0.05, 0.2), b = V(0, 1, 0) }, LA = { a = V(-0.6, -0.4, -0.68) }, RL = { x = 50 }, LL = { x = -30 } }),
	key(0.32, LIN, { T = { yaw = -180, lean = 14, y = -0.95 }, H = { y = 14 }, RA = { a = V(0.97, -0.05, 0.2), b = V(0, 1, 0) }, LA = { a = V(-0.6, -0.4, -0.68) }, RL = { x = 46 }, LL = { x = -26 } }),
	key(0.39, QO, { T = { yaw = -270, lean = 10, y = -0.8 }, H = { y = 10 }, RA = { a = V(0.9, -0.2, 0.38), b = V(0, 1, 0) }, LA = { a = V(-0.5, -0.5, -0.7) }, RL = { x = 36 }, LL = { x = -20 } }),
	key(0.48, nil, REST, { T = { yaw = -360 } }),
} }

-- the volley: crouched and twisted far round, the hand low behind; then everything unwinds, the hand flung across
-- like a discus, up on the toes, the other arm thrown back
S.CastFan = { priority = "Action2", overlap = OV, settle = true, markers = { { 0.18, "Release" } }, keys = {
	key(0, SIO, REST),
	key(0.12, QUI, { T = { yaw = -85, lean = 10, y = -0.45 }, H = { y = 42, x = 6 }, RA = { a = V(0.6, -0.2, 0.78), b = V(0, 1, 0) }, LA = { a = V(-0.1, 0.1, -0.99) }, RL = { x = 40 }, LL = { x = -6 } }),
	key(0.18, XO, { T = { yaw = 0, lean = 14, y = -0.1 }, H = { y = 0 }, RA = { a = V(0.25, 0.25, -0.94), b = V(0, 1, 0) }, LA = { a = V(-0.8, 0, 0.6) }, RL = { x = 22 }, LL = { x = -14 } }),
	key(0.3, SIO, { T = { yaw = 58, lean = 18, y = 0.1, roll = -6 }, H = { y = -26 }, RA = { a = V(-0.8, 0, -0.6), b = V(0, 1, 0) }, LA = { a = V(-0.7, -0.2, 0.68) }, RL = { x = -20 }, LL = { x = 30 } }),
	key(0.48, nil, REST),
} }

-- spearroot, the snare: up off the ground with both fists raised over the head, knees drawn up, and down: both
-- fists hammered into the earth, taken low on one knee
S.CastSlam = { priority = "Action2", overlap = OV, markers = { { 0.33, "Release" } }, keys = {
	key(0, SIO, REST),
	key(0.18, XI, { T = { lean = -16, y = 0.7 }, H = { x = 22 }, RA = { a = V(0.25, 0.96, 0.1), b = V(0, 0, 1) }, LA = { a = V(-0.25, 0.96, 0.1), b = V(0, 0, 1) }, RL = { x = 62 }, LL = { x = 42 } }),
	key(0.33, QO, { ground = true, T = { lean = 48, y = -1.4 }, H = { x = -24 }, RA = { a = V(0.22, -0.94, -0.26), b = V(0, 0, -1) }, LA = { a = V(-0.22, -0.94, -0.26), b = V(0, 0, -1) }, RL = { x = 92 }, LL = { x = -26 } }),
	key(0.48, SIO, { ground = true, T = { lean = 44, y = -1.3 }, H = { x = -14 }, RA = { a = V(0.22, -0.95, -0.22), b = V(0, 0, -1) }, LA = { a = V(-0.22, -0.95, -0.22), b = V(0, 0, -1) }, RL = { x = 90 }, LL = { x = -24 } }),
	key(0.62, nil, REST),
} }

-- the coil, the bind, the tether: thrown out, gripped, yanked home
S.CastPull = { priority = "Action2", overlap = OV, settle = true, markers = { { 0.14, "Release" } }, keys = {
	key(0, XI, REST),
	key(0.14, QO, { T = { yaw = -12, lean = 14, y = -0.1 }, H = {}, RA = { a = V(0.1, 0.12, -0.99), b = V(0, -1, 0) }, LA = { a = V(-0.45, -0.55, -0.7) }, RL = { x = 16 }, LL = { x = -10 } }),
	key(0.24, QUI, { T = { yaw = -10, lean = 12, y = -0.1 }, H = { x = -4 }, RA = { a = V(0.08, 0.1, -0.99), b = V(0, -1, 0) }, LA = { a = V(-0.45, -0.55, -0.7) }, RL = { x = 16 }, LL = { x = -10 } }),
	key(0.36, SIO, { T = { yaw = 28, lean = -14, y = -0.25 }, H = { x = 6, y = -10 }, RA = { a = V(0.55, -0.35, 0.76), b = V(0, 0, 1) }, LA = { a = V(-0.35, -0.25, -0.9) }, RL = { x = -22 }, LL = { x = 22 } }),
	key(0.5, nil, REST),
} }

-- the quake, the ward: a knee drawn high and the heel driven down
S.CastStomp = { priority = "Action2", overlap = OV, plant = true, markers = { { 0.4, "Release" } }, keys = {
	key(0, QO, REST),
	key(0.26, XI, { T = { lean = -8, y = 0.25, roll = -7 }, H = { x = 10 }, RA = { a = V(0.8, 0.25, 0.25) }, LA = { a = V(-0.8, 0.25, 0.25) }, RL = { x = 85 }, LL = { x = -4 } }),
	key(0.4, CO, { T = { lean = 16, y = -0.95, roll = 5 }, H = { x = -18 }, RA = { a = V(0.55, -0.7, -0.35) }, LA = { a = V(-0.6, -0.7, -0.2) }, RL = { x = 10 }, LL = { x = -24 } }),
	key(0.52, SIO, { T = { lean = 14, y = -0.85, roll = 4 }, H = { x = -14 }, RA = { a = V(0.5, -0.72, -0.4) }, LA = { a = V(-0.55, -0.72, -0.3) }, RL = { x = 10 }, LL = { x = -22 } }),
	key(0.72, nil, REST),
} }

-- the mine, the bloom: down on a knee, the palm pressed into the earth
S.CastPlant = { priority = "Action2", overlap = OV, markers = { { 0.27, "Release" } }, keys = {
	key(0, SIO, REST),
	key(0.15, QO, { T = { lean = 24, y = -0.5 }, H = { x = -18 }, RA = { a = V(0.25, -0.5, -0.83) }, LA = { a = V(-0.3, -0.7, -0.6) }, RL = { x = 40 }, LL = { x = -20 } }),
	key(0.27, CO, { ground = true, T = { lean = 34 }, H = { x = -30 }, RA = { a = V(0.18, -0.97, -0.15), b = V(0, 0, -1) }, LA = { a = V(-0.25, -0.65, -0.7) }, RL = { x = 82 }, LL = { x = -74 } }),
	key(0.42, SIO, { ground = true, T = { lean = 32 }, H = { x = -24 }, RA = { a = V(0.18, -0.97, -0.15), b = V(0, 0, -1) }, LA = { a = V(-0.25, -0.65, -0.7) }, RL = { x = 80 }, LL = { x = -72 } }),
	key(0.6, nil, REST),
} }

-- the nova: everything gathered in, trembling, then thrown out at once
S.CastNova = { priority = "Action2", overlap = OV, markers = { { 0.5, "Release" } }, noise = { RA = { amp = 1.6, freq = 9 }, LA = { amp = 1.6, freq = 9 }, H = { amp = 0.8, freq = 7 } }, keys = {
	key(0, QUO, REST),
	key(0.3, SIO, { ground = true, T = { lean = 26 }, H = { x = -28 }, RA = { a = V(-0.4, -0.45, -0.8), b = V(0, 1, 0) }, LA = { a = V(0.4, -0.45, -0.8), b = V(0, 1, 0) }, RL = { x = 34 }, LL = { x = 30 } }),
	key(0.44, XI, { ground = true, T = { lean = 31 }, H = { x = -34 }, RA = { a = V(-0.45, -0.5, -0.74), b = V(0, 1, 0) }, LA = { a = V(0.45, -0.5, -0.74), b = V(0, 1, 0) }, RL = { x = 40 }, LL = { x = 36 } }),
	key(0.5, XO, { T = { lean = -20, y = 0.35 }, H = { x = 28 }, RA = { a = V(0.88, 0.45, 0.15) }, LA = { a = V(-0.88, 0.45, 0.15) }, RL = { x = -8 }, LL = { x = -8 } }),
	key(0.62, SIO, { T = { lean = -16, y = 0.25 }, H = { x = 24 }, RA = { a = V(0.86, 0.48, 0.18) }, LA = { a = V(-0.86, 0.48, 0.18) }, RL = { x = -6 }, LL = { x = -6 } }),
	key(0.8, nil, REST),
} }

-- the storm: the arms raised and the body wrung round into it
S.CastStorm = { priority = "Action2", overlap = OV, markers = { { 0.6, "Release" } }, noise = { RA = { amp = 3, freq = 3 }, LA = { amp = 3, freq = 3 } }, keys = {
	key(0, SIO, REST),
	key(0.35, XI, { T = { yaw = -30, lean = -6 }, H = { x = 10, y = 15 }, RA = { a = V(0.45, 0.85, 0.25) }, LA = { a = V(-0.65, 0.55, -0.5) }, RL = { x = -6 }, LL = { x = 10 } }),
	key(0.6, SIO, { T = { yaw = 35, lean = -12, y = 0.15 }, H = { x = 32 }, RA = { a = V(0.2, 0.98, 0) }, LA = { a = V(-0.2, 0.98, 0) }, RL = { x = -4 }, LL = { x = -4 } }),
	key(0.9, nil, { T = { yaw = 30, lean = -10, y = 0.1 }, H = { x = 28 }, RA = { a = V(0.25, 0.96, 0.05) }, LA = { a = V(-0.25, 0.96, 0.05) }, RL = { x = -4 }, LL = { x = -4 } }),
} }

----- Pass 8g: the ways out of the body (Thorn.VARIANTS; Thornwork's WAY_ANIM picks these) -----
-- The vine runs down the limb while these wind up, so the limb that carries it leads: the leg chambers, the
-- blade goes up, the shoulders hunch round what is tearing out of the back.

-- kick (spearroot, the snare, the mine, the wall): the knee drawn high, the heel driven into the earth ahead
S.CastSlamKick = { priority = "Action2", overlap = OV, plant = true, markers = { { 0.34, "Release" } }, keys = {
	key(0, QO, REST),
	key(0.1, SIO, { T = { lean = 12, y = -0.4, roll = 4 }, H = { x = -8 }, RA = { a = V(0.35, -0.85, 0.35) }, LA = { a = V(-0.3, -0.85, -0.4) }, RL = { x = 20 }, LL = { x = -8 } }),
	key(0.24, XI, { T = { lean = -24, y = 0.6, roll = -6 }, H = { x = 16 }, RA = { a = V(0.82, 0.45, 0.35) }, LA = { a = V(-0.82, 0.45, 0.35) }, RL = { x = 135 }, LL = { x = -10 } }),
	key(0.34, XO, { ground = true, T = { lean = 28, y = -1.15, roll = 6 }, H = { x = -28 }, RA = { a = V(0.62, -0.45, 0.64) }, LA = { a = V(-0.55, -0.4, -0.73) }, RL = { x = 42 }, LL = { x = -44 } }),
	key(0.48, SIO, { ground = true, T = { lean = 24, y = -1.05, roll = 5 }, H = { x = -20 }, RA = { a = V(0.58, -0.55, 0.6) }, LA = { a = V(-0.5, -0.5, -0.71) }, RL = { x = 40 }, LL = { x = -42 } }),
	key(0.68, nil, REST),
} }

-- blade (the ground powers): the sword hauled up in both hands and driven point-first into the ground, on a knee
S.CastSlamBlade = { priority = "Action2", overlap = OV, plant = true, markers = { { 0.34, "Release" } }, keys = {
	key(0, SIO, REST),
	key(0.08, QO, { T = { lean = 14, y = -0.45 }, H = { x = -8 }, RA = { a = V(0.35, -0.6, -0.72), b = V(0, -0.77, 0.64) }, LA = { a = V(0.1, -0.55, -0.83) }, RL = { x = 24 }, LL = { x = -12 } }),
	key(0.22, XI, { T = { lean = -18, y = 0.9 }, H = { x = 22 }, RA = { a = V(0.12, 0.97, 0.2), b = V(0, -0.2, 0.98) }, LA = { a = V(0.05, 0.96, 0.27), b = V(0, -0.27, 0.96) }, RL = { x = 64 }, LL = { x = 40 } }),
	key(0.34, XO, { ground = true, T = { lean = 40, y = -1.3, yaw = -4 }, H = { x = -30 }, RA = { a = V(0.12, 0.59, -0.8), b = V(0, -0.81, -0.59) }, LA = { a = V(0.42, 0.5, -0.76) }, RL = { x = 86 }, LL = { x = -62 } }),
	key(0.5, SIO, { ground = true, T = { lean = 36, y = -1.22, yaw = -3 }, H = { x = -22 }, RA = { a = V(0.12, 0.54, -0.83), b = V(0, -0.84, -0.545) }, LA = { a = V(0.4, 0.47, -0.79) }, RL = { x = 84 }, LL = { x = -60 } }),
	key(0.68, nil, REST),
} }

-- palm with both hands (the quake, the ward, the nova): both fists hauled up overhead and hammered into the ground
S.CastStompPalm = { priority = "Action2", overlap = OV, plant = true, markers = { { 0.4, "Release" } }, keys = {
	key(0, QO, REST),
	key(0.12, SIO, { T = { lean = 18, y = -0.5 }, H = { x = -12 }, RA = { a = V(0.3, -0.8, 0.52) }, LA = { a = V(-0.3, -0.8, 0.52) }, RL = { x = 30 }, LL = { x = -14 } }),
	key(0.3, XI, { T = { lean = -14, y = 1 }, H = { x = 20 }, RA = { a = V(0.88, 0.4, 0.26) }, LA = { a = V(-0.88, 0.4, 0.26) }, RL = { x = 62 }, LL = { x = 44 } }),
	key(0.4, XO, { ground = true, T = { lean = 56, y = -1.4 }, H = { x = -26 }, RA = { a = V(0.5, -0.72, -0.48) }, LA = { a = V(-0.5, -0.72, -0.48) }, RL = { x = 92 }, LL = { x = -22 } }),
	key(0.56, SIO, { ground = true, T = { lean = 52, y = -1.3 }, H = { x = -20 }, RA = { a = V(0.52, -0.72, -0.46) }, LA = { a = V(-0.52, -0.72, -0.46) }, RL = { x = 90 }, LL = { x = -20 } }),
	key(0.74, nil, REST),
} }

-- back (the lash): hunched round what is tearing out between the shoulders, then wrenched up into the crack
S.CastLashBack = { priority = "Action2", overlap = OV, settle = true, markers = { { 0.12, "Release" } }, keys = {
	key(0, SIO, REST),
	key(0.07, QUI, { T = { lean = 44, y = -0.55, yaw = 24, roll = 10 }, H = { x = -22, y = 10 }, RA = { a = V(0.25, -0.9, -0.36) }, LA = { a = V(-0.3, -0.88, -0.36) }, RL = { x = 34 }, LL = { x = -20 } }),
	key(0.12, XO, { T = { lean = -22, y = 0.1, yaw = -38, roll = -12 }, H = { x = 20, y = -22 }, RA = { a = V(0.85, 0.35, 0.4) }, LA = { a = V(-0.55, -0.45, -0.7) }, RL = { x = -16 }, LL = { x = 22 } }),
	key(0.26, SIO, { T = { lean = -12, y = 0, yaw = -44, roll = -8 }, H = { x = 12, y = -24 }, RA = { a = V(0.8, 0.15, 0.58) }, LA = { a = V(-0.5, -0.6, -0.62) }, RL = { x = -12 }, LL = { x = 18 } }),
	key(0.44, nil, REST),
} }

-- blade (the lash): drawn back across the body and flung out flat, the vine running off the point
S.CastLashBlade = { priority = "Action2", overlap = OV, settle = true, markers = { { 0.12, "Release" } }, keys = {
	key(0, SIO, REST),
	key(0.08, QUI, { T = { yaw = 55, lean = -10, y = -0.1 }, H = { y = -40 }, RA = { a = V(0.5, 0.7, 0.5), b = V(0, -0.58, 0.81) }, LA = { a = V(-0.4, 0.05, -0.92) }, RL = { x = -12 }, LL = { x = 22 } }),
	key(0.12, XO, { T = { yaw = -30, lean = 28, y = -0.95 }, H = { y = 22, x = -8 }, RA = { a = V(0.15, 0.05, -0.99), b = V(-0.99, 0, -0.15) }, LA = { a = V(-0.6, 0.15, 0.78) }, RL = { x = 66 }, LL = { x = -44 } }),
	key(0.26, SIO, { T = { yaw = -34, lean = 24, y = -0.9 }, H = { y = 24, x = -6 }, RA = { a = V(0.2, 0, -0.98), b = V(-0.98, 0, -0.2) }, LA = { a = V(-0.62, 0.1, 0.78) }, RL = { x = 62 }, LL = { x = -40 } }),
	key(0.44, nil, REST),
} }

-- kick (the cut): wound round low on the left leg, the right swept round wide and shin-high
S.CastCutKick = { priority = "Action2", overlap = OV, settle = true, plant = true, markers = { { 0.18, "Release" } }, keys = {
	key(0, SIO, REST),
	key(0.1, QUI, { T = { yaw = 75, lean = 18, y = -0.9, roll = -6 }, H = { y = -24, x = -6 }, RA = { a = V(-0.5, -0.3, -0.81) }, LA = { a = V(-0.7, -0.5, 0.5) }, RL = { x = 30, z = 8 }, LL = { x = -34 } }),
	key(0.18, LIN, { T = { yaw = 0, lean = 22, y = -1.15, roll = 8 }, H = { y = 16 }, RA = { a = V(0.9, 0.3, 0.3) }, LA = { a = V(-0.9, 0.3, 0.3) }, RL = { x = 80, z = 30 }, LL = { x = -36 } }),
	key(0.25, LIN, { T = { yaw = -90, lean = 22, y = -1.15, roll = 8 }, H = { y = 16 }, RA = { a = V(0.9, 0.3, 0.3) }, LA = { a = V(-0.9, 0.3, 0.3) }, RL = { x = 80, z = 30 }, LL = { x = -36 } }),
	key(0.32, LIN, { T = { yaw = -180, lean = 20, y = -1.1, roll = 6 }, H = { y = 14 }, RA = { a = V(0.88, 0.25, 0.4) }, LA = { a = V(-0.88, 0.25, 0.4) }, RL = { x = 74, z = 26 }, LL = { x = -32 } }),
	key(0.4, QO, { T = { yaw = -270, lean = 14, y = -0.8 }, H = { y = 8 }, RA = { a = V(0.7, -0.2, 0.68) }, LA = { a = V(-0.6, -0.4, -0.7) }, RL = { x = 40, z = 12 }, LL = { x = -20 } }),
	key(0.5, nil, REST, { T = { yaw = -360 } }),
} }

-- blade (the cut): a wide flat sweep, both hands on the hilt for the start of it
S.CastCutBlade = { priority = "Action2", overlap = OV, settle = true, plant = true, markers = { { 0.18, "Release" } }, keys = {
	key(0, SIO, REST),
	key(0.1, QUI, { T = { yaw = 85, lean = 10, y = -0.6 }, H = { y = -26 }, RA = { a = V(-0.7, -0.35, -0.62), b = V(-0.6, 0, 0.8) }, LA = { a = V(-0.6, -0.45, -0.66) }, RL = { x = 34 }, LL = { x = -26 } }),
	key(0.18, LIN, { T = { yaw = 0, lean = 14, y = -0.75 }, H = {}, RA = { a = V(0.97, -0.05, 0.2), b = V(0.2, 0, -0.97) }, LA = { a = V(-0.8, 0.1, 0.58) }, RL = { x = 40 }, LL = { x = -28 } }),
	key(0.25, LIN, { T = { yaw = -90, lean = 14, y = -0.75 }, H = { y = 12 }, RA = { a = V(0.97, -0.05, 0.2), b = V(0.2, 0, -0.97) }, LA = { a = V(-0.8, 0.1, 0.58) }, RL = { x = 40 }, LL = { x = -28 } }),
	key(0.32, LIN, { T = { yaw = -180, lean = 12, y = -0.7 }, H = { y = 12 }, RA = { a = V(0.97, 0, 0.24), b = V(0.24, 0, -0.97) }, LA = { a = V(-0.8, 0.1, 0.58) }, RL = { x = 36 }, LL = { x = -24 } }),
	key(0.4, QO, { T = { yaw = -270, lean = 6, y = -0.45 }, H = { y = 8 }, RA = { a = V(0.5, 0.6, -0.62), b = V(0, 0.72, 0.69) }, LA = { a = V(-0.4, -0.6, -0.7) }, RL = { x = 22 }, LL = { x = -14 } }),
	key(0.5, nil, REST, { T = { yaw = -360 } }),
} }

-- back (the volley, the coil, the bind): curled in round it, then thrown open, chest out, the briars over the shoulders
S.CastFanBack = { priority = "Action2", overlap = OV, settle = true, markers = { { 0.18, "Release" } }, keys = {
	key(0, SIO, REST),
	key(0.12, QUI, { T = { lean = 40, y = -0.75, roll = 4 }, H = { x = -34 }, RA = { a = V(-0.62, -0.25, -0.74) }, LA = { a = V(0.62, -0.2, -0.76) }, RL = { x = 46 }, LL = { x = -18 } }),
	key(0.18, XO, { T = { lean = -30, y = 0.4 }, H = { x = 34 }, RA = { a = V(0.78, 0.55, 0.3) }, LA = { a = V(-0.78, 0.55, 0.3) }, RL = { x = -10 }, LL = { x = 16 } }),
	key(0.32, SIO, { T = { lean = -24, y = 0.25 }, H = { x = 26 }, RA = { a = V(0.82, 0.45, 0.35) }, LA = { a = V(-0.82, 0.45, 0.35) }, RL = { x = -8 }, LL = { x = 12 } }),
	key(0.5, nil, REST),
} }

----- Pass 8f: the chores (DemoClient.Chores) -----
-- The felling axe is held as a lever: the haft runs on out of the right fist along the arm, the left fist on the
-- knob beside it, so the arms swing it whole from overhead and down onto the log.
-- (the right arm swings in across the body, so the head comes down on the centre line, not off the right shoulder)
local axeUp = { T = { lean = -12, y = 0.05 }, H = { x = 14 }, RA = { a = V(-0.05, 0.97, 0.22) }, LA = { a = V(0.25, 0.94, 0.22) }, RL = { x = -6 }, LL = { x = 10 } }
S.AxeRaise = { priority = "Action", overlap = OV, settle = true, keys = {
	key(0, SIO, REST),
	-- (a dip and a gather, then hauled up over the head)
	key(0.14, QI, { T = { lean = 10, y = -0.15 }, H = { x = -6 }, RA = { a = V(0.15, -0.5, -0.85) }, LA = { a = V(0.2, -0.5, -0.84) }, RL = { x = 4 }, LL = { x = 4 } }),
	key(0.42, nil, axeUp),
} }
-- held up, trembling with the weight (looped while the swing is wound)
S.AxeHold = { priority = "Action", loop = true, noise = { RA = { amp = 1.4, freq = 6 }, LA = { amp = 1.4, freq = 6 }, H = { amp = 0.6, freq = 3 } }, keys = {
	key(0, SIO, axeUp),
	key(0.6, SIO, with(axeUp, { T = { lean = -14, y = 0.08 } })),
	key(1.2, nil, axeUp),
} }
-- brought down through the log: the body thrown after it, a beat bent over the block, then up
S.AxeChop = { priority = "Action2", overlap = OV, plant = true, markers = { { 0.13, "Hit" } }, keys = {
	key(0, XI, axeUp),
	key(0.13, XO, { T = { lean = 22, y = -0.45 }, H = { x = -22 }, RA = { a = V(-0.42, 0.25, -0.875) }, LA = { a = V(0.45, 0.2, -0.87) }, RL = { x = 16 }, LL = { x = -10 } }),
	key(0.26, SIO, { T = { lean = 25, y = -0.52 }, H = { x = -24 }, RA = { a = V(-0.43, 0.2, -0.88) }, LA = { a = V(0.45, 0.15, -0.88) }, RL = { x = 18 }, LL = { x = -10 } }),
	key(0.62, nil, REST),
} }

-- the crate stack: bent to the cart, gripped, heaved up against the chest
local carryArms = { H = { x = 6 }, RA = { a = V(-0.08, 0.02, -1) }, LA = { a = V(0.08, 0.02, -1) } }
S.CrateLift = { priority = "Action2", overlap = OV, plant = true, keys = {
	key(0, SIO, REST),
	key(0.22, QO, { T = { lean = 40, y = -0.6 }, H = { x = -20 }, RA = { a = V(-0.05, -0.55, -0.83) }, LA = { a = V(0.05, -0.55, -0.83) }, RL = { x = 30 }, LL = { x = 24 } }),
	key(0.32, QI, { T = { lean = 36, y = -0.62 }, H = { x = -14 }, RA = { a = V(-0.08, -0.5, -0.86) }, LA = { a = V(0.08, -0.5, -0.86) }, RL = { x = 30 }, LL = { x = 24 } }),
	key(0.58, nil, { T = { lean = -4 }, H = { x = 6 }, RA = carryArms.RA, LA = carryArms.LA, RL = {}, LL = {} }),
} }
-- carried (arms and head only: the legs walk on under it)
S.CrateCarry = { priority = "Action", loop = true, noise = { RA = { amp = 1, freq = 2.2 }, LA = { amp = 1, freq = 2.2 } }, keys = {
	key(0, SIO, carryArms),
	key(0.8, SIO, carryArms, { H = { x = 4 } }),
	key(1.6, nil, carryArms),
} }
-- set down on the pallet and let go
S.CrateSet = { priority = "Action2", overlap = OV, plant = true, keys = {
	key(0, QI, { T = { lean = -4 }, H = { x = 6 }, RA = carryArms.RA, LA = carryArms.LA, RL = {}, LL = {} }),
	key(0.26, QO, { T = { lean = 38, y = -0.5 }, H = { x = -18 }, RA = { a = V(-0.06, -0.45, -0.89) }, LA = { a = V(0.06, -0.45, -0.89) }, RL = { x = 28 }, LL = { x = 22 } }),
	key(0.36, SIO, { T = { lean = 34, y = -0.48 }, H = { x = -12 }, RA = { a = V(0.2, -0.75, -0.62) }, LA = { a = V(-0.2, -0.75, -0.62) }, RL = { x = 26 }, LL = { x = 20 } }),
	key(0.62, nil, REST),
} }

----- The thorn: support -----
-- the wall, the sigil: both hands sunk in the ground and heaved up
S.CastWall = { priority = "Action2", overlap = OV, settle = true, markers = { { 0.31, "Release" } }, keys = {
	key(0, SIO, REST),
	key(0.18, XO, { ground = true, T = { lean = 34 }, H = { x = -20 }, RA = { a = V(0.3, -0.82, -0.48) }, LA = { a = V(-0.3, -0.82, -0.48) }, RL = { x = 42 }, LL = { x = -12 } }),
	key(0.31, SIO, { T = { lean = -12, y = 0.1 }, H = { x = 16 }, RA = { a = V(0.28, 0.82, -0.5), b = V(0, 0, 1) }, LA = { a = V(-0.28, 0.82, -0.5), b = V(0, 0, 1) }, RL = { x = -6 }, LL = { x = 6 } }),
	key(0.45, SIO, { T = { lean = -10, y = 0.08 }, H = { x = 14 }, RA = { a = V(0.3, 0.8, -0.52), b = V(0, 0, 1) }, LA = { a = V(-0.3, 0.8, -0.52), b = V(0, 0, 1) }, RL = { x = -6 }, LL = { x = 6 } }),
	key(0.62, nil, REST),
} }

-- the mend, the graft: hands to the heart, then held out to the wound
S.CastMend = { priority = "Action2", overlap = OV, markers = { { 0.4, "Release" } }, noise = { RA = { amp = 1.2, freq = 5 }, LA = { amp = 1.2, freq = 5 } }, keys = {
	key(0, SIO, REST),
	key(0.25, QO, { T = { lean = 8 }, H = { x = -20 }, RA = { a = V(-0.55, -0.25, -0.8) }, LA = { a = V(0.5, -0.3, -0.81) } }),
	key(0.4, SIO, { T = { lean = 4 }, H = { x = -2 }, RA = { a = V(0.12, 0.02, -0.99), b = V(0, 1, 0) }, LA = { a = V(-0.12, 0.02, -0.99), b = V(0, 1, 0) } }),
	key(0.55, SIO, { T = { lean = 4 }, H = { x = -4 }, RA = { a = V(0.14, 0, -0.99), b = V(0, 1, 0) }, LA = { a = V(-0.14, 0, -0.99), b = V(0, 1, 0) } }),
	key(0.7, nil, { T = {}, H = {}, RA = REST.RA, LA = REST.LA }),
} }

-- the mantle: the arms flung up and wrapped over like a cloak
S.CastMantle = { priority = "Action2", overlap = OV, markers = { { 0.3, "Release" } }, keys = {
	key(0, QUO, REST),
	key(0.18, XI, { T = { lean = -6 }, H = { x = 12 }, RA = { a = V(0.72, 0.68, 0.1) }, LA = { a = V(-0.72, 0.68, 0.1) }, RL = {}, LL = {} }),
	key(0.3, SIO, { T = { lean = 18, y = -0.4 }, H = { x = -25 }, RA = { a = V(-0.62, 0.1, -0.77) }, LA = { a = V(0.62, 0.1, -0.77) }, RL = { x = 20 }, LL = { x = -6 } }),
	key(0.45, SIO, { T = { lean = 16, y = -0.35 }, H = { x = -22 }, RA = { a = V(-0.6, 0.08, -0.79) }, LA = { a = V(0.6, 0.08, -0.79) }, RL = { x = 18 }, LL = { x = -6 } }),
	key(0.6, nil, REST),
} }

----- Agility -----
-- Rootspring (pass 11d). Wound: down low on the right knee's edge, the right palm flat on the ground ahead of you,
-- the left arm thrown back, the head down and the eyes up, shivering while the briars torn out of your back bite
-- into the ground round you (looped while Space is held)
local wound = { ground = true, T = { lean = 40, yaw = -10, y = -0.6 }, H = { x = -26 }, RA = { a = V(0.18, -0.8, -0.58), b = V(0, 0, -1) }, LA = { a = V(-0.5, 0.22, 0.84), b = V(0, 1, 0) }, RL = { x = 72 }, LL = { x = 16 } }
S.SpringCharge = { priority = "Action", loop = true, overlap = OV, noise = { T = { amp = 1.3, freq = 11, axes = { 1, 0, 1 } }, RA = { amp = 1.2, freq = 9 }, LA = { amp = 2.4, freq = 7 }, H = { amp = 1, freq = 5 } }, keys = {
	key(0, SIO, wound),
	key(0.45, SIO, wound, { T = { lean = 44, yaw = -12, y = -0.72 }, LA = { a = V(-0.46, 0.3, 0.84), b = V(0, 1, 0) }, RL = { x = 76 }, LL = { x = 19 } }),
	key(0.9, nil, wound),
} }

-- fired: everything uncoils at once (arms flung up and back, the back arched, the legs driven straight), then gathers
S.SpringLaunch = { priority = "Action2", overlap = OV, keys = {
	key(0, XO, wound),
	key(0.07, QO, { T = { lean = -24, y = 0.3 }, H = { x = 24 }, RA = { a = V(0.32, 0.86, 0.4), b = V(0, 0, 1) }, LA = { a = V(-0.32, 0.86, 0.4), b = V(0, 0, 1) }, RL = { x = -16 }, LL = { x = -8 } }),
	key(0.3, SIO, { T = { lean = 6 }, H = { x = 4 }, RA = { a = V(0.55, 0.45, -0.7) }, LA = { a = V(-0.55, 0.45, -0.7) }, RL = { x = 44 }, LL = { x = 34 } }),
	key(0.5, nil, { T = { lean = 6 }, H = {}, RA = { a = V(0.6, 0.1, -0.78) }, LA = { a = V(-0.6, 0.1, -0.78) }, RL = { x = 26 }, LL = { x = 14 } }),
} }

-- the flip at the top of a full spring: balled up tight, one whole turn forward, opened out to fall
local tuck = { H = { x = 34 }, RA = { a = V(0.32, -0.45, -0.84), b = V(0, 0, -1) }, LA = { a = V(-0.32, -0.45, -0.84), b = V(0, 0, -1) }, RL = { x = 112 }, LL = { x = 106 } }
local LIN = { "Linear", "In" }
S.SpringFlip = { priority = "Action2", human = false, keys = {
	key(0, QI, tuck, { T = { lean = 0, y = 0.2 } }),
	key(0.12, LIN, tuck, { T = { lean = 100, y = 0.4 } }),
	key(0.24, LIN, tuck, { T = { lean = 200, y = 0.45 } }),
	key(0.36, LIN, tuck, { T = { lean = 300, y = 0.35 } }),
	key(0.5, QO, { T = { lean = 360, y = 0.1 }, H = { x = -8 }, RA = { a = V(0.78, 0.25, -0.58) }, LA = { a = V(-0.78, 0.25, -0.58) }, RL = { x = 34 }, LL = { x = 6 } }),
	key(0.8, nil, { T = { lean = 360 }, H = { x = -4 }, RA = { a = V(0.7, -0.1, -0.7) }, LA = { a = V(-0.7, -0.1, -0.7) }, RL = { x = 22 }, LL = { x = 4 } }),
} }

-- the landing: taken low on one knee's edge, a fist into the ground, the other arm flung back, head down; then up
local landed = { ground = true, T = { lean = 34, y = -1.2 }, H = { x = 36 }, RA = { a = V(0.22, -0.92, -0.32), b = V(0, 0, -1) }, LA = { a = V(-0.82, 0.12, 0.56), b = V(0, 1, 0) }, RL = { x = 94 }, LL = { x = -30 } }
S.SpringLand = { priority = "Action2", overlap = OV, keys = {
	key(0, XO, landed),
	key(0.1, SIO, landed, { T = { lean = 40, y = -1.5 }, H = { x = 44 }, RA = { a = V(0.18, -0.95, -0.24), b = V(0, 0, -1) }, LA = { a = V(-0.86, 0.18, 0.48), b = V(0, 1, 0) }, RL = { x = 100 }, LL = { x = -34 } }),
	key(0.5, QO, landed, { T = { lean = 30, y = -1.3 }, H = { x = -14 }, RL = { x = 96 }, LL = { x = -30 } }),
	key(0.9, nil, REST),
} }

-- Canopy Glide: the arms spread under the leaf-wings, rocking on the air
local spread = { T = { lean = 24, roll = -4 }, H = { x = 24 }, RA = { a = V(0.98, 0.08, 0.18), b = V(0, 0, -1) }, LA = { a = V(-0.98, 0.08, 0.18), b = V(0, 0, -1) }, RL = { x = -16 }, LL = { x = -6 } }
S.Glide = { priority = "Action2", loop = true, overlap = OV, noise = { RA = { amp = 2.5, freq = 1.5 }, LA = { amp = 2.5, freq = 1.5 } }, keys = {
	key(0, SIO, spread),
	key(1, SIO, spread, { T = { lean = 26, roll = 4 }, RA = { a = V(0.97, 0.15, 0.2), b = V(0, 0, -1) }, LA = { a = V(-0.97, 0.02, 0.2), b = V(0, 0, -1) }, RL = { x = -8 }, LL = { x = -14 } }),
	key(2, nil, spread),
} }

-- Rootdash, Petalstep: thrown forward, arms swept back, then caught
S.Blink = { priority = "Action2", overlap = OV, settle = true, keys = {
	key(0, XO, { T = { lean = 34, y = -0.3 }, H = { x = 20 }, RA = { a = V(0.45, -0.35, 0.82) }, LA = { a = V(-0.45, -0.35, 0.82) }, RL = { x = 52 }, LL = { x = -24 } }),
	key(0.18, SIO, { T = { lean = 26, y = -0.2 }, H = { x = 14 }, RA = { a = V(0.5, -0.5, 0.7) }, LA = { a = V(-0.5, -0.5, 0.7) }, RL = { x = 40 }, LL = { x = -20 } }),
	key(0.36, nil, { T = { lean = 6 }, H = {}, RA = { a = V(0.3, -0.8, -0.5) }, LA = { a = V(-0.3, -0.8, -0.5) }, RL = { x = 20 }, LL = { x = -10 } }),
} }

-- Rooted Drop: knees up, arms raised, plunging (looped), then the slam
local dive = { T = { lean = 16 }, H = { x = -20 }, RA = { a = V(0.35, 0.92, -0.15) }, LA = { a = V(-0.35, 0.92, -0.15) }, RL = { x = 62 }, LL = { x = 58 } }
S.DropDive = { priority = "Action2", loop = true, noise = { RA = { amp = 2, freq = 6 }, LA = { amp = 2, freq = 6 } }, keys = {
	key(0, SIO, dive),
	key(0.3, SIO, dive, { T = { lean = 19 }, RL = { x = 66 }, LL = { x = 60 } }),
	key(0.6, nil, dive),
} }
S.DropSlam = { priority = "Action2", overlap = OV, plant = true, keys = {
	key(0, XO, { ground = true, T = { lean = 38 }, H = { x = -25 }, RA = { a = V(0.25, -0.92, -0.3), b = V(0, 0, -1) }, LA = { a = V(-0.7, -0.2, 0.6) }, RL = { x = 72 }, LL = { x = -46 } }),
	key(0.3, SIO, { ground = true, T = { lean = 40 }, H = { x = -20 }, RA = { a = V(0.25, -0.93, -0.28), b = V(0, 0, -1) }, LA = { a = V(-0.68, -0.25, 0.6) }, RL = { x = 70 }, LL = { x = -44 } }),
	key(0.7, nil, REST),
} }

-- the grapple: the arm flung at the hook; then hanging from the vine, both hands on it
S.Grapple = { priority = "Action2", overlap = OV, keys = {
	key(0, XO, { T = { lean = -6, yaw = -10 }, H = { x = 12 }, RA = { a = V(0.15, 0.75, -0.65), b = V(0, 0, -1) }, LA = { a = V(-0.5, -0.5, 0.5) }, RL = { x = -10 }, LL = { x = 20 } }),
	key(0.35, nil, { T = { lean = -8, yaw = -6 }, H = { x = 14 }, RA = { a = V(0.12, 0.85, -0.5), b = V(0, 0, -1) }, LA = { a = V(-0.1, 0.8, -0.55) }, RL = { x = -4 }, LL = { x = 16 } }),
} }
local hang = { T = { lean = -10 }, H = { x = 10 }, RA = { a = V(0.1, 0.98, -0.15) }, LA = { a = V(0.05, 0.9, -0.4) }, RL = { x = 20 }, LL = { x = -10 } }
S.GrappleHold = { priority = "Action2", loop = true, noise = { RL = { amp = 3, freq = 1 }, LL = { amp = 3, freq = 1 } }, keys = {
	key(0, SIO, hang),
	key(0.6, SIO, hang, { RL = { x = -6 }, LL = { x = 18 } }),
	key(1.2, nil, hang),
} }

-- Ledge Snatch: a hand up on the edge, and pulled over it
S.Snatch = { priority = "Action2", overlap = OV, keys = {
	key(0, XO, { T = { lean = -5 }, H = { x = 14 }, RA = { a = V(0.1, 0.98, -0.1) }, LA = { a = V(-0.3, 0.6, -0.7) }, RL = { x = 10 }, LL = { x = -15 } }),
	key(0.4, nil, { T = { lean = 10 }, H = {}, RA = { a = V(0.2, 0.3, -0.9) }, LA = { a = V(-0.2, 0.3, -0.9) }, RL = { x = 60 }, LL = { x = 10 } }),
} }

-- Thornstride: running straight up a wall, leaning back off it, arms pumping
S.Stride = { priority = "Action2", loop = true, overlap = OV, keys = {
	key(0, SIO, { T = { lean = -18 }, H = { x = 10 }, RA = { a = V(0.3, -0.7, 0.6) }, LA = { a = V(-0.3, -0.5, -0.8) }, RL = { x = 55 }, LL = { x = -25 } }),
	key(0.25, SIO, { T = { lean = -18 }, H = { x = 10 }, RA = { a = V(0.3, -0.5, -0.8) }, LA = { a = V(-0.3, -0.7, 0.6) }, RL = { x = -25 }, LL = { x = 55 } }),
	key(0.5, nil, { T = { lean = -18 }, H = { x = 10 }, RA = { a = V(0.3, -0.7, 0.6) }, LA = { a = V(-0.3, -0.5, -0.8) }, RL = { x = 55 }, LL = { x = -25 } }),
} }

----- The body's own (the new Animate's base layer) -----
S.Idle = { priority = "Core", loop = true, noise = { H = { amp = 1.2, freq = 0.25 }, T = { amp = 0.4, freq = 0.3, axes = { 1, 1, 0 } } }, keys = {
	key(0, SIO, { T = {}, H = { x = -2 }, RA = { a = V(0.1, -0.98, -0.12) }, LA = { a = V(-0.1, -0.98, -0.12) } }),
	key(2, SIO, { T = { y = 0.04, lean = -1.2 }, H = { x = 0 }, RA = { a = V(0.11, -0.97, -0.14) }, LA = { a = V(-0.11, -0.97, -0.14) } }),
	key(4, nil, { T = {}, H = { x = -2 }, RA = { a = V(0.1, -0.98, -0.12) }, LA = { a = V(-0.1, -0.98, -0.12) } }),
} }
S.Jump = { priority = "Movement", overlap = OV, keys = {
	key(0, XO, { T = { lean = -6, y = 0.1 }, H = { x = 8 }, RA = { a = V(0.35, 0.55, -0.75) }, LA = { a = V(-0.35, 0.55, -0.75) }, RL = { x = -14 }, LL = { x = 24 } }),
	key(0.45, nil, { T = { lean = 2 }, H = {}, RA = { a = V(0.45, 0.2, -0.85) }, LA = { a = V(-0.45, 0.2, -0.85) }, RL = { x = 30 }, LL = { x = 10 } }),
} }
local falling = { T = { lean = 4 }, H = { x = 6 }, RA = { a = V(0.7, 0.55, -0.35) }, LA = { a = V(-0.7, 0.6, -0.3) }, RL = { x = 18 }, LL = { x = -8 } }
S.Fall = { priority = "Movement", loop = true, noise = { RA = { amp = 3, freq = 1.6 }, LA = { amp = 3, freq = 1.6 } }, keys = {
	key(0, SIO, falling),
	key(0.6, SIO, falling, { RA = { a = V(0.75, 0.45, -0.4) }, LA = { a = V(-0.72, 0.5, -0.4) }, RL = { x = 8 }, LL = { x = 4 } }),
	key(1.2, nil, falling),
} }
S.Land = { priority = "Action", overlap = OV, settle = true, keys = {
	key(0, XO, { ground = true, T = { lean = 22 }, H = { x = -14 }, RA = { a = V(0.45, -0.6, -0.65) }, LA = { a = V(-0.45, -0.6, -0.65) }, RL = { x = 46 }, LL = { x = -24 } }),
	key(0.4, nil, { T = {}, H = {}, RA = REST.RA, LA = REST.LA, RL = {}, LL = {} }),
} }
S.LadderClimb = { priority = "Movement", loop = true, keys = { -- ("Climb" is the Controller's own, older)
	key(0, SIO, { T = { lean = 6 }, H = { x = 10 }, RA = { a = V(0.25, 0.95, -0.2) }, LA = { a = V(-0.25, 0.45, -0.85) }, RL = { x = 45 }, LL = { x = -5 } }),
	key(0.5, SIO, { T = { lean = 6 }, H = { x = 10 }, RA = { a = V(0.25, 0.45, -0.85) }, LA = { a = V(-0.25, 0.95, -0.2) }, RL = { x = -5 }, LL = { x = 45 } }),
	key(1, nil, { T = { lean = 6 }, H = { x = 10 }, RA = { a = V(0.25, 0.95, -0.2) }, LA = { a = V(-0.25, 0.45, -0.85) }, RL = { x = 45 }, LL = { x = -5 } }),
} }
local seated = { T = { lean = -4 }, H = { x = -4 }, RA = { a = V(0.15, -0.7, -0.7) }, LA = { a = V(-0.15, -0.7, -0.7) }, RL = { x = 90 }, LL = { x = 90 } }
S.Sit = { priority = "Movement", loop = true, noise = { H = { amp = 2, freq = 0.2 } }, keys = {
	key(0, SIO, seated),
	key(2, SIO, seated, { T = { lean = -2 } }),
	key(4, nil, seated),
} }

----- Pass 9b: the user's moves -----
-- Rootfist, the Bent Reed's carriage (Master Oswy's one-handed form, Story Bible Part 21): the free hand folded behind
-- the back, the other open before you, and every blow that one hand. `ahead(yaw, dy)` is the way the body faces, in
-- the space of a torso turned `yaw` degrees left (a turned torso has to aim its arm back to the foe).
local function ahead(yaw, dy)
	local r = math.rad(yaw)
	return V(math.sin(r), dy or 0, -math.cos(r)).Unit
end
local UP = V(0, 1, 0)
local HID = { a = V(0.52, -0.78, 0.35), b = V(0.2, 0.4, 0.9) } -- (the hidden hand: across the small of the back)
local REED = { T = { yaw = 22, lean = 6, y = -0.2 }, H = { y = -18, x = -2 }, RA = { a = ahead(22, -0.62), b = UP }, LA = HID, RL = { x = 16 }, LL = { x = -14 } }
local OVF = { H = { lag = 0.05, w = 0.6 }, RA = { lag = 0.025, w = 0.2 } } -- (the hidden hand never trails: it is held)

S.StillStance = { priority = "Idle", loop = true, noise = { RA = { amp = 1.4, freq = 0.4 }, H = { amp = 0.8, freq = 0.3 } }, keys = {
	key(0, SIO, REED),
	key(1.3, SIO, REED, { T = { yaw = 20, lean = 7, y = -0.27 }, RA = { a = ahead(21, -0.56), b = UP } }),
	key(2.6, nil, REED),
} }
-- the same two hands over a walk or a run (the shoulders only: the legs are the walk's)
S.StillArms = { priority = "Action", loop = true, keys = {
	key(0, SIO, { RA = { a = V(-0.05, -0.6, -0.8), b = UP }, LA = HID }),
	key(1.3, SIO, { RA = { a = V(-0.05, -0.55, -0.83), b = UP }, LA = HID }),
	key(2.6, nil, { RA = { a = V(-0.05, -0.6, -0.8), b = UP }, LA = HID }),
} }

-- the string, the straight, the counter and the riposte: remade in pass 13c (below, after the Rain and the guard)

-- the Hundred-Thorn Rain (held): the one hand in and out faster than the eye, two blows a loop
local RUSH = { T = { yaw = 30, lean = 13, y = -0.32 }, H = { y = -26, x = -2 }, LA = HID, RL = { x = 22 }, LL = { x = -19 } }
S.RushLoop = { priority = "Action2", loop = true, keys = {
	key(0, XO, RUSH, { RA = { a = ahead(30, -0.5), b = UP } }),
	key(0.045, QI, RUSH, { T = { yaw = 36, lean = 14, y = -0.33 }, RA = { a = ahead(37, 0.12), b = UP } }),
	key(0.12, XO, RUSH, { RA = { a = ahead(30, -0.45), b = UP } }),
	key(0.165, QI, RUSH, { T = { yaw = 37, lean = 16, y = -0.36 }, RA = { a = ahead(38, -0.16), b = UP } }),
	key(0.24, nil, RUSH, { RA = { a = ahead(30, -0.5), b = UP } }),
} }

-- the open hand raised: Palm Deflect
local GUARD = { T = { yaw = 26, lean = 4, y = -0.25 }, H = { y = -22, x = -4 }, RA = { a = ahead(26, 0.34), b = V(-1, 0, 0) }, LA = HID, RL = { x = 16 }, LL = { x = -16 } }
S.PalmGuard = { priority = "Action", loop = true, keys = {
	key(0, SIO, GUARD),
	key(1, SIO, GUARD, { RA = { a = ahead(26, 0.3), b = V(-1, 0, 0) } }),
	key(2, nil, GUARD),
} }

----- Pass 13c: weight -----
-- The user: "too stiff, too basic: every punch should have weight". The Bent Reed's blows remade on what makes a
-- blow land: each one LOADS first (the shoulder drawn back, the weight sunk onto the back foot, the fist pulled in),
-- then the HIPS go first and the fist last, accelerating INTO the target (the curve into the contact is fastest AT
-- the contact, so the hit-stop catches it at full speed), DRIVES a hair past it with the arm slid out along its own
-- length (`push`: an R6 arm has no elbow, so a fist driven home reaches), SNAPS BACK along the same line while the
-- body is still turned, and settles. Only the head trails (and only a little); the striking arm arrives exactly on
-- its moment, the swing's windup in MartialKit (Jab1/2 0.09, Jab3 0.16, Straight 0.3, PalmParry 0.15, the riposte
-- 0.42). Every one is planted (the lower foot stays on the floor; the crouch comes from the legs spreading).
-- And the other end of the blow: four reactions the struck body plays on your screen at the moment of contact
-- (DemoClient.Martial: held in their impact pose through the hit-stop, then let go): HitJab (the head snapped
-- back), HitBody (doubled over the fist), HitChin (rocked up and back off the palm), HitHeavy (thrown back).
do
	local W = {}
	W.HEAD = { H = { lag = 0.045, w = 0.5 } }
	W.STAG = { H = 0.03 }
	W.CI = { "Cubic", "In" }
	-- the fist thrown at the foe from a torso turned `yaw` (its height `dy`), slid out `push` studs
	W.fist = function(yaw, dy, push)
		return { a = ahead(yaw, dy), b = UP, push = push }
	end
	W.blow = function(keys)
		return { priority = "Action2", overlap = W.HEAD, stagger = W.STAG, settle = true, plant = true, keys = keys }
	end

	-- the lead jab: a short load, the hips round, the fist straight down the line and back
	S.Jab1 = W.blow({
		key(0, QO, REED),
		key(0.05, QI, REED, { T = { yaw = 12, lean = 7, y = -0.3, z = 0.08 }, H = { y = -10, x = -4 }, RA = { a = V(0.42, -0.8, -0.42), b = UP, push = -0.05 }, RL = { x = 19 }, LL = { x = -17 } }),
		key(0.072, QI, REED, { T = { yaw = 34, lean = 11, y = -0.3, z = -0.1 }, H = { y = -30, x = -4 }, RA = { a = V(0.3, -0.5, -0.81), b = UP, push = 0.05 }, RL = { x = 23 }, LL = { x = -20 } }),
		key(0.092, QO, REED, { T = { yaw = 46, lean = 13, y = -0.32, z = -0.3 }, H = { y = -42, x = -6 }, RA = W.fist(48, 0.04, 0.27), RL = { x = 27 }, LL = { x = -23 } }),
		key(0.13, QO, REED, { T = { yaw = 49, lean = 14, y = -0.33, z = -0.33 }, H = { y = -44, x = -6 }, RA = W.fist(50, 0.06, 0.32), RL = { x = 27 }, LL = { x = -23 } }),
		key(0.2, SIO, REED, { T = { yaw = 36, lean = 10, y = -0.28, z = -0.14 }, H = { y = -30, x = -3 }, RA = { a = V(0.25, -0.6, -0.76), b = UP }, RL = { x = 22 }, LL = { x = -19 } }),
		key(0.36, nil, REED),
	})
	-- the jab to the body: the same load, then the level drops and the fist goes in under the ribs
	S.Jab2 = W.blow({
		key(0, QO, REED),
		key(0.045, QI, REED, { T = { yaw = 12, lean = 4, y = -0.2, z = 0.06 }, H = { y = -10, x = -2 }, RA = { a = V(0.45, -0.72, -0.53), b = UP, push = -0.05 }, RL = { x = 18 }, LL = { x = -16 } }),
		key(0.07, QI, REED, { T = { yaw = 32, lean = 17, y = -0.45, z = -0.12 }, H = { y = -28, x = 4 }, RA = { a = V(0.32, -0.72, -0.62), b = UP, push = 0.05 }, RL = { x = 26 }, LL = { x = -22 } }),
		key(0.092, QO, REED, { T = { yaw = 46, lean = 25, y = -0.62, z = -0.32 }, H = { y = -40, x = 8 }, RA = W.fist(48, -0.3, 0.27), RL = { x = 32 }, LL = { x = -27 } }),
		key(0.13, QO, REED, { T = { yaw = 49, lean = 26, y = -0.64, z = -0.35 }, H = { y = -42, x = 8 }, RA = W.fist(50, -0.28, 0.32), RL = { x = 32 }, LL = { x = -27 } }),
		key(0.2, SIO, REED, { T = { yaw = 36, lean = 17, y = -0.45, z = -0.14 }, H = { y = -30, x = 3 }, RA = { a = V(0.28, -0.72, -0.63), b = UP }, RL = { x = 25 }, LL = { x = -21 } }),
		key(0.36, nil, REED),
	})
	-- the rising palm-heel: sunk deep, the hand low by the hip, then up off the legs, the palm under the chin
	S.Jab3 = W.blow({
		key(0, SIO, REED),
		key(0.1, QI, REED, { T = { yaw = 4, lean = 20, y = -0.82, z = 0.12 }, H = { y = -4, x = -8 }, RA = { a = V(0.5, -0.84, -0.2), b = UP }, RL = { x = 34 }, LL = { x = -28 } }),
		key(0.135, QI, REED, { T = { yaw = 28, lean = 6, y = -0.42, z = -0.12 }, H = { y = -26, x = 0 }, RA = { a = V(0.32, -0.25, -0.91), b = UP, push = 0.08 }, RL = { x = 30 }, LL = { x = -26 } }),
		key(0.16, QO, REED, { T = { yaw = 40, lean = -10, y = 0.04, z = -0.3 }, H = { y = -36, x = 10 }, RA = W.fist(40, 0.75, 0.29), RL = { x = 26 }, LL = { x = -24 } }),
		key(0.21, QO, REED, { T = { yaw = 42, lean = -13, y = 0.1, z = -0.32 }, H = { y = -38, x = 12 }, RA = W.fist(42, 0.85, 0.34), RL = { x = 24 }, LL = { x = -24 } }),
		key(0.32, SIO, REED, { T = { yaw = 34, lean = -2, y = -0.12, z = -0.12 }, H = { y = -30, x = 4 }, RA = { a = V(0.28, -0.45, -0.85), b = UP }, RL = { x = 20 }, LL = { x = -18 } }),
		key(0.58, nil, REED),
	})
	-- the straight (F): the shoulder coiled right back and the weight on the back foot, a tremble of held tension,
	-- then the whole body unwinds behind one fist and drives through
	S.Straight = W.blow({
		key(0, QO, REED),
		key(0.18, SIO, REED, { T = { yaw = -8, lean = 3, y = -0.6, z = 0.2 }, H = { y = 6, x = -6 }, RA = { a = V(0.62, -0.62, 0.45), b = UP, push = -0.05 }, RL = { x = 30 }, LL = { x = -28 } }),
		key(0.245, QI, REED, { T = { yaw = -13, lean = 4, y = -0.65, z = 0.24 }, H = { y = 10, x = -7 }, RA = { a = V(0.6, -0.58, 0.55), b = UP, push = -0.08 }, RL = { x = 32 }, LL = { x = -30 } }),
		key(0.278, QI, REED, { T = { yaw = 30, lean = 12, y = -0.6, z = -0.05 }, H = { y = -24, x = -6 }, RA = { a = V(0.48, -0.38, -0.79), b = UP }, RL = { x = 36 }, LL = { x = -31 } }),
		key(0.3, QO, REED, { T = { yaw = 54, lean = 18, y = -0.62, z = -0.45 }, H = { y = -48, x = -6 }, RA = W.fist(56, 0.02, 0.36), RL = { x = 40 }, LL = { x = -34 } }),
		key(0.37, SIO, REED, { T = { yaw = 58, lean = 21, y = -0.64, z = -0.52 }, H = { y = -50, x = -6 }, RA = W.fist(59, 0.04, 0.42), RL = { x = 40 }, LL = { x = -34 } }),
		key(0.52, SIO, REED, { T = { yaw = 50, lean = 16, y = -0.58, z = -0.38 }, H = { y = -44, x = -4 }, RA = W.fist(50, -0.05, 0.14), RL = { x = 36 }, LL = { x = -31 } }),
		key(0.84, nil, REED),
	})
	-- the blow swept aside, the hand drawn in under it, and the palm driven into the chest (the counter)
	S.PalmParry = W.blow({
		key(0, QO, GUARD),
		key(0.055, SIO, GUARD, { T = { yaw = 4, lean = 6, y = -0.3, z = 0.05 }, H = { y = -8, x = -2 }, RA = { a = V(0.9, 0.22, -0.38), b = UP }, RL = { x = 18 }, LL = { x = -18 } }),
		key(0.11, QI, GUARD, { T = { yaw = 12, lean = 12, y = -0.42, z = 0.08 }, H = { y = -12, x = -4 }, RA = { a = V(0.42, -0.62, -0.66), b = UP }, RL = { x = 24 }, LL = { x = -21 } }),
		key(0.13, QI, GUARD, { T = { yaw = 32, lean = 15, y = -0.45, z = -0.12 }, H = { y = -28, x = -4 }, RA = { a = V(0.3, -0.3, -0.9), b = UP, push = 0.08 }, RL = { x = 27 }, LL = { x = -23 } }),
		key(0.152, QO, GUARD, { T = { yaw = 46, lean = 19, y = -0.48, z = -0.36 }, H = { y = -42, x = -4 }, RA = W.fist(48, 0.1, 0.3), RL = { x = 30 }, LL = { x = -25 } }),
		key(0.2, QO, GUARD, { T = { yaw = 49, lean = 20, y = -0.48, z = -0.4 }, H = { y = -44, x = -4 }, RA = W.fist(50, 0.12, 0.35), RL = { x = 30 }, LL = { x = -25 } }),
		key(0.32, SIO, GUARD, { T = { yaw = 36, lean = 13, y = -0.38, z = -0.15 }, H = { y = -30, x = -3 }, RA = { a = V(0.26, -0.55, -0.79), b = UP }, RL = { x = 24 }, LL = { x = -21 } }),
		key(0.6, nil, REED),
	})
	-- a broken guard: sunk as low as the legs go, a breath of tension, and up through it with the heel of the hand
	S.PalmRiposte = W.blow({
		key(0, SIO, REED),
		key(0.3, SIO, REED, { T = { yaw = -10, lean = 14, y = -0.85, z = 0.2 }, H = { y = 8, x = -8 }, RA = { a = V(0.58, -0.78, 0.22), b = UP, push = -0.06 }, RL = { x = 40 }, LL = { x = -32 } }),
		key(0.36, QI, REED, { T = { yaw = -15, lean = 15, y = -0.9, z = 0.24 }, H = { y = 12, x = -9 }, RA = { a = V(0.56, -0.74, 0.36), b = UP, push = -0.08 }, RL = { x = 42 }, LL = { x = -33 } }),
		key(0.395, QI, REED, { T = { yaw = 26, lean = 20, y = -0.78, z = -0.1 }, H = { y = -22, x = -6 }, RA = { a = V(0.45, -0.45, -0.77), b = UP }, RL = { x = 44 }, LL = { x = -34 } }),
		key(0.42, QO, REED, { T = { yaw = 52, lean = 26, y = -0.74, z = -0.5 }, H = { y = -46, x = -8 }, RA = W.fist(54, -0.02, 0.4), RL = { x = 48 }, LL = { x = -36 } }),
		key(0.52, SIO, REED, { T = { yaw = 56, lean = 28, y = -0.76, z = -0.58 }, H = { y = -50, x = -8 }, RA = W.fist(58, 0, 0.45), RL = { x = 48 }, LL = { x = -36 } }),
		key(0.74, SIO, REED, { T = { yaw = 50, lean = 23, y = -0.7, z = -0.42 }, H = { y = -44, x = -6 }, RA = W.fist(50, -0.06, 0.18), RL = { x = 44 }, LL = { x = -34 } }),
		key(1.0, nil, REED),
	})

	----- the struck body (played on the striker's screen, over whatever it was doing: only the joints named) -----
	W.react = function(keys)
		return { priority = "Action4", human = false, keys = keys }
	end
	W.STILL = { T = {}, H = {} }
	W.LIMP = { T = {}, H = {}, RA = REST.RA, LA = REST.LA }
	S.HitJab = W.react({
		key(0, XO, W.STILL),
		key(0.04, SIO, W.STILL, { T = { yaw = -10, lean = -10, z = 0.18 }, H = { x = 24, y = 12 } }),
		key(0.16, SIO, W.STILL, { T = { yaw = -7, lean = -7, z = 0.12 }, H = { x = 16, y = 8 } }),
		key(0.42, nil, W.STILL),
	})
	S.HitBody = W.react({
		key(0, XO, W.LIMP),
		key(0.05, SIO, W.LIMP, { T = { lean = 24, y = -0.2, z = 0.14 }, H = { x = -18 }, RA = { a = V(-0.3, -0.7, -0.65) }, LA = { a = V(0.3, -0.7, -0.65) } }),
		key(0.2, SIO, W.LIMP, { T = { lean = 20, y = -0.16, z = 0.1 }, H = { x = -14 }, RA = { a = V(-0.25, -0.75, -0.6) }, LA = { a = V(0.25, -0.75, -0.6) } }),
		key(0.5, nil, W.LIMP),
	})
	S.HitChin = W.react({
		key(0, XO, W.STILL),
		key(0.05, SIO, W.STILL, { T = { lean = -22, z = 0.2, roll = 4 }, H = { x = 30, y = -8 } }),
		key(0.2, SIO, W.STILL, { T = { lean = -16, z = 0.15, roll = 3 }, H = { x = 22, y = -5 } }),
		key(0.5, nil, W.STILL),
	})
	S.HitHeavy = W.react({
		key(0, XO, W.LIMP),
		key(0.05, SIO, W.LIMP, { T = { lean = -28, yaw = -14, z = 0.35, roll = 6 }, H = { x = 26, y = 16 }, RA = { a = V(0.55, -0.3, -0.78) }, LA = { a = V(-0.55, -0.3, -0.78) } }),
		key(0.24, SIO, W.LIMP, { T = { lean = -18, yaw = -10, z = 0.25, roll = 4 }, H = { x = 18, y = 10 }, RA = { a = V(0.4, -0.6, -0.7) }, LA = { a = V(-0.4, -0.6, -0.7) } }),
		key(0.6, nil, W.LIMP),
	})
end

----- Pass 11f: Rootfist's four stances (bible 21.4), the Rain as the critical, the ways in and out -----
-- Every move starts and ends in its own stance's pose, so a string runs on without a seam; the ways in and the
-- letting go are the hands only (they play over a walk). The poses live in one table (this chunk is near Luau's
-- 200-locals limit).
do
	local F = {}
	F.HANG = { RA = REST.RA, LA = REST.LA }
	-- Root: planted, heavy. Feet wide, sunk, both fists low before you like a man at the plough's handles
	F.ROOT = { T = { yaw = 6, lean = 12, y = -0.45 }, H = { y = -6, x = -8 }, RA = { a = V(0.3, -0.72, -0.62), b = UP }, LA = { a = V(-0.3, -0.74, -0.6), b = UP }, RL = { x = 26, z = 12 }, LL = { x = -22, z = -12 } }
	-- Willow: tall, the weight on the back foot, the lead hand open at the chest and the other low, swaying
	F.WILLOW = { T = { yaw = 26, lean = -2, y = -0.3, roll = 3 }, H = { y = -22, x = -2 }, RA = { a = ahead(26, 0.05), b = UP }, LA = { a = V(-0.2, -0.45, -0.87), b = UP }, RL = { x = 8 }, LL = { x = -22 } }
	-- Bramble: a low crouch, the left shoulder leading, both fists up before the chin, never still
	F.BRAMBLE = { T = { yaw = -18, lean = 16, y = -0.38 }, H = { y = 16, x = -12 }, RA = { a = V(0.25, -0.35, -0.9), b = UP }, LA = { a = V(-0.02, -0.38, -0.92), b = UP }, RL = { x = -18 }, LL = { x = 22 } }
	-- Skyseed: up on one foot, the other knee lifted, one arm raised behind like a wing and the other reaching
	F.SKY = { T = { yaw = 12, lean = -4, y = 0.05 }, H = { y = -12, x = 4 }, RA = { a = V(0.8, 0.45, 0.4), b = UP }, LA = { a = ahead(12, 0.25), b = UP }, RL = { x = 42 }, LL = { x = -4 } }
	-- the Rain: the Bent Reed sunk lower, the hidden hand still hidden
	F.RAIN = { T = { yaw = 30, lean = 14, y = -0.4 }, H = { y = -26, x = -2 }, LA = HID, RL = { x = 24 }, LL = { x = -20 } }
	----- (pass 13d) weight, the 13c way (see "Pass 13c: weight" above), for the four stances -----
	-- A blow LOADS, the HIPS go ahead of the fist, the CONTACT comes on an accelerating curve exactly at the swing's
	-- windup (MartialKit), the arm DRIVES a hair past the mark (the same line carried on, `push` growing), SNAPS BACK
	-- along it while the body is still turned, and goes home. F.strike makes those keys from the stance's own pose, the
	-- load and the contact (the limbs they name) and the swing's windup / active / recover; `arms` are the striking ones
	-- (they trail the hips into the blow and come back first).
	F.mix = function(p, q, k)
		local out = {}
		for limb, a in p do
			local b = q[limb]
			if b then
				local m = {}
				for f, v in a do
					if typeof(v) == "number" and b[f] == nil then
						m[f] = v * (1 - k) -- (a field the other pose doesn't name is 0 there)
					else
						m[f] = v
					end
				end
				for f, w in b do
					local v = a[f]
					if typeof(w) == "Vector3" then
						m[f] = if v then v:Lerp(w, k) else w
					else
						m[f] = (v or 0) + (w - (v or 0)) * k
					end
				end
				out[limb] = m
			else
				out[limb] = a
			end
		end
		return out
	end
	F.strike = function(base, load, hit, windup, active, recover, arms)
		local L, C = with(base, load), with(base, hit)
		local hips = F.mix(L, C, 0.72)
		local over = F.mix(L, C, 1.12)
		local back = F.mix(C, base, 0.5)
		for _, limb in arms do
			hips[limb] = F.mix(L, C, 0.3)[limb]
			back[limb] = F.mix(C, base, 0.75)[limb]
			back[limb].push = 0
		end
		return { priority = "Action2", overlap = { H = { lag = 0.045, w = 0.5 } }, stagger = { H = 0.03 }, settle = true, plant = true, keys = {
			key(0, QO, base),
			key(windup * 0.55, QI, L),
			key(windup * 0.8, QI, hips),
			key(windup, QO, C),
			key(windup + math.min(0.05, active * 0.6), SIO, over),
			key(windup + active + 0.06, SIO, back),
			key(windup + active + recover, nil, base),
		} }
	end

	----- the ways in (hands only) and the letting go -----
	S.ReedIn = { priority = "Action", keys = {
		key(0, SIO, F.HANG),
		key(0.18, SIO, { RA = { a = V(0.12, -0.8, -0.58), b = UP }, LA = { a = V(-0.2, -0.92, 0.33) } }),
		key(0.4, nil, { RA = REED.RA, LA = HID }),
	} }
	S.RootIn = { priority = "Action", keys = {
		key(0, SIO, F.HANG),
		key(0.2, QO, { RA = { a = V(0.36, -0.86, -0.36), b = UP }, LA = { a = V(-0.36, -0.86, -0.36), b = UP } }),
		key(0.45, nil, { RA = F.ROOT.RA, LA = F.ROOT.LA }),
	} }
	S.WillowIn = { priority = "Action", keys = {
		key(0, SIO, F.HANG),
		key(0.18, SIO, { RA = { a = V(0.45, 0.15, -0.88), b = UP }, LA = { a = V(-0.45, 0.15, -0.88), b = UP } }),
		key(0.34, SIO, { RA = { a = V(0.42, -0.15, -0.9), b = UP }, LA = { a = V(-0.4, -0.4, -0.82), b = UP } }),
		key(0.5, nil, { RA = F.WILLOW.RA, LA = F.WILLOW.LA }),
	} }
	S.BrambleIn = { priority = "Action", keys = {
		key(0, SIO, F.HANG),
		key(0.12, QO, { RA = { a = V(0.3, -0.15, -0.94), b = UP }, LA = { a = V(-0.05, -0.18, -0.98), b = UP } }),
		key(0.3, nil, { RA = F.BRAMBLE.RA, LA = F.BRAMBLE.LA }),
	} }
	S.SkyIn = { priority = "Action", keys = {
		key(0, SIO, F.HANG),
		key(0.2, QO, { RA = { a = V(0.95, 0.25, 0.18), b = UP }, LA = { a = V(-0.95, 0.25, 0.18), b = UP } }),
		key(0.45, nil, { RA = F.SKY.RA, LA = F.SKY.LA }),
	} }
	-- out of any stance: the hands let go of it, drop and shake loose
	S.StanceEase = { priority = "Action", keys = {
		key(0, SIO, { RA = { a = V(0.18, -0.85, -0.5), b = UP }, LA = { a = V(-0.18, -0.85, -0.5), b = UP } }),
		key(0.22, SIO, { RA = { a = V(0.22, -0.95, 0.2) }, LA = { a = V(-0.22, -0.95, 0.2) } }),
		key(0.36, SIO, { RA = { a = V(0.1, -0.98, -0.12) }, LA = { a = V(-0.1, -0.98, -0.12) } }),
		key(0.55, nil, F.HANG),
	} }

	----- Root -----
	S.RootStance = { priority = "Idle", loop = true, noise = { H = { amp = 0.6, freq = 0.25 } }, keys = {
		key(0, SIO, F.ROOT),
		key(1.5, SIO, F.ROOT, { T = { yaw = 7, lean = 14, y = -0.53 }, RA = { a = V(0.31, -0.76, -0.58), b = UP }, LA = { a = V(-0.31, -0.77, -0.57), b = UP } }),
		key(3, nil, F.ROOT),
	} }
	S.RootArms = { priority = "Action", loop = true, keys = {
		key(0, SIO, { RA = { a = V(0.3, -0.76, -0.58), b = UP }, LA = { a = V(-0.3, -0.76, -0.58), b = UP } }),
		key(1.3, SIO, { RA = { a = V(0.3, -0.72, -0.62), b = UP }, LA = { a = V(-0.3, -0.72, -0.62), b = UP } }),
		key(2.6, nil, { RA = { a = V(0.3, -0.76, -0.58), b = UP }, LA = { a = V(-0.3, -0.76, -0.58), b = UP } }),
	} }
	-- the hammer hook: the right fist swung round short and heavy
	S.RootJab1 = F.strike(F.ROOT,
		{ T = { yaw = -18, lean = 12, y = -0.5, z = 0.1 }, H = { y = 12, x = -8 }, RA = { a = V(0.92, -0.2, 0.34), b = UP, push = -0.05 }, RL = { x = 28, z = 12 }, LL = { x = -24, z = -12 } },
		{ T = { yaw = 32, lean = 18, y = -0.56, z = -0.28 }, H = { y = -28, x = -6 }, RA = { a = ahead(34, -0.05), b = UP, push = 0.3 }, RL = { x = 32, z = 12 }, LL = { x = -27, z = -12 } },
		0.13, 0.08, 0.24, { "RA" })
	-- the other fist, the other way
	S.RootJab2 = F.strike(F.ROOT,
		{ T = { yaw = 28, lean = 12, y = -0.5, z = 0.1 }, H = { y = -26, x = -8 }, LA = { a = V(-0.92, -0.2, 0.34), b = UP, push = -0.05 }, RL = { x = 24, z = 12 }, LL = { x = -30, z = -12 } },
		{ T = { yaw = -22, lean = 18, y = -0.56, z = -0.28 }, H = { y = 20, x = -6 }, LA = { a = ahead(-24, -0.05), b = UP, push = 0.3 }, RL = { x = 24, z = 12 }, LL = { x = -32, z = -12 } },
		0.13, 0.08, 0.24, { "LA" })
	-- both fists up over the head together and hammered down onto the collarbone
	S.RootJab3 = F.strike(F.ROOT,
		{ T = { yaw = 4, lean = -10, y = -0.28, z = 0.12 }, H = { x = 14 }, RA = { a = V(0.22, 0.95, 0.2), b = V(0, -0.2, 0.98) }, LA = { a = V(-0.22, 0.95, 0.2), b = V(0, -0.2, 0.98) } },
		{ T = { yaw = 4, lean = 34, y = -0.78, z = -0.25 }, H = { x = -22 }, RA = { a = V(0.18, -0.4, -0.9), b = UP, push = 0.2 }, LA = { a = V(-0.18, -0.4, -0.9), b = UP, push = 0.2 }, RL = { x = 36, z = 12 }, LL = { x = -32, z = -12 } },
		0.22, 0.1, 0.36, { "RA", "LA" })
	-- Mountain-Splitting Furrow: the knee drawn high, the arms flung wide, and the stomp, both fists driven down
	S.RootHeavy = F.strike(F.ROOT,
		{ T = { yaw = 4, lean = -8, y = -0.02, z = 0.08 }, H = { x = 8 }, RA = { a = V(0.78, -0.25, 0.58), b = UP }, LA = { a = V(-0.78, -0.25, 0.58), b = UP }, RL = { x = 92 }, LL = { x = -4 } },
		{ T = { yaw = 4, lean = 24, y = -0.78, z = -0.15 }, H = { x = -18 }, RA = { a = V(0.42, -0.88, -0.2), b = UP, push = 0.15 }, LA = { a = V(-0.42, -0.88, -0.2), b = UP, push = 0.15 }, RL = { x = 34, z = 14 }, LL = { x = -30, z = -14 } },
		0.34, 0.14, 0.42, { "RA", "LA" })

	----- Willow -----
	S.WillowStance = { priority = "Idle", loop = true, noise = { RA = { amp = 2, freq = 0.35 }, LA = { amp = 1.5, freq = 0.3 } }, keys = {
		key(0, SIO, F.WILLOW),
		key(1.6, SIO, F.WILLOW, { T = { yaw = 20, lean = -1, y = -0.27, roll = -3 }, H = { y = -17, x = -2 }, RA = { a = ahead(20, 0.16), b = UP }, LA = { a = V(-0.26, -0.36, -0.9), b = UP } }),
		key(3.2, nil, F.WILLOW),
	} }
	S.WillowArms = { priority = "Action", loop = true, keys = {
		key(0, SIO, { RA = { a = V(0.12, -0.42, -0.9), b = UP }, LA = { a = V(-0.2, -0.5, -0.84), b = UP } }),
		key(1.3, SIO, { RA = { a = V(0.16, -0.36, -0.92), b = UP }, LA = { a = V(-0.24, -0.46, -0.85), b = UP } }),
		key(2.6, nil, { RA = { a = V(0.12, -0.42, -0.9), b = UP }, LA = { a = V(-0.2, -0.5, -0.84), b = UP } }),
	} }
	-- the lead palm, pushed out as the weight comes forward
	S.WillowJab1 = F.strike(F.WILLOW,
		{ T = { yaw = 32, lean = -8, y = -0.34, roll = 4, z = 0.12 }, H = { y = -24, x = -2 }, RA = { a = V(0.5, -0.4, -0.77), b = UP, push = -0.05 }, RL = { x = 6 }, LL = { x = -24 } },
		{ T = { yaw = 30, lean = 12, y = -0.38, z = -0.32 }, H = { y = -26, x = -2 }, RA = { a = ahead(30, 0.12), b = UP, push = 0.32 }, RL = { x = 22 }, LL = { x = -28 } },
		0.12, 0.07, 0.2, { "RA" })
	-- the hips turn and the back of the other hand sweeps round with them
	S.WillowJab2 = F.strike(F.WILLOW,
		{ T = { yaw = 48, lean = 0, y = -0.34, roll = 5, z = 0.06 }, H = { y = -42 }, LA = { a = V(-0.85, -0.25, 0.46), b = UP } },
		{ T = { yaw = -20, lean = 9, y = -0.37, roll = -4, z = -0.2 }, H = { y = 16 }, LA = { a = ahead(-22, 0.08), b = UP, push = 0.28 }, RA = { a = V(0.55, -0.5, 0.67), b = UP }, RL = { x = 14 }, LL = { x = -26 } },
		0.16, 0.08, 0.22, { "LA" })
	-- both palms drawn to the chest and pushed out together
	S.WillowJab3 = F.strike(F.WILLOW,
		{ T = { yaw = 4, lean = -8, y = -0.44, z = 0.15 }, H = { y = -4 }, RA = { a = V(0.35, -0.55, -0.76), b = UP, push = -0.08 }, LA = { a = V(-0.35, -0.55, -0.76), b = UP, push = -0.08 }, RL = { x = 10 }, LL = { x = -18 } },
		{ T = { yaw = 2, lean = 20, y = -0.48, z = -0.38 }, H = { y = -2, x = -6 }, RA = { a = V(0.22, 0.1, -0.97), b = UP, push = 0.34 }, LA = { a = V(-0.22, 0.1, -0.97), b = UP, push = 0.34 }, RL = { x = 30 }, LL = { x = -32 } },
		0.2, 0.1, 0.33, { "RA", "LA" })
	-- the willow whip: wound round, then the whole way round on the spot, the palm last
	S.WillowHeavy = { priority = "Action2", overlap = { H = OV.H }, settle = true, plant = true, keys = {
		key(0, SIO, F.WILLOW),
		key(0.14, QUI, F.WILLOW, { T = { yaw = 90, lean = 4, y = -0.5, roll = 0 }, H = { y = -60 }, RA = { a = V(-0.6, -0.25, -0.76), b = UP }, LA = { a = V(-0.6, 0, 0.8), b = UP }, RL = { x = 20 }, LL = { x = -26 } }),
		key(0.22, LIN, F.WILLOW, { T = { yaw = 0, lean = 8, y = -0.55, roll = 0 }, H = { y = 0 }, RA = { a = V(0.95, 0.05, 0.3), b = UP }, LA = { a = V(-0.9, 0.1, 0.42), b = UP }, RL = { x = 18 }, LL = { x = -24 } }),
		key(0.3, LIN, F.WILLOW, { T = { yaw = -90, lean = 8, y = -0.55, roll = 0 }, H = { y = 0 }, RA = { a = V(0.95, 0.05, 0.3), b = UP }, LA = { a = V(-0.9, 0.1, 0.42), b = UP }, RL = { x = 18 }, LL = { x = -24 } }),
		key(0.37, LIN, F.WILLOW, { T = { yaw = -180, lean = 8, y = -0.55, roll = 0 }, H = { y = 0 }, RA = { a = V(0.95, 0.05, 0.3), b = UP }, LA = { a = V(-0.9, 0.1, 0.42), b = UP }, RL = { x = 18 }, LL = { x = -24 } }),
		key(0.41, LIN, F.WILLOW, { T = { yaw = -240, lean = 10, y = -0.53, roll = 0 }, H = { y = -20 }, RA = { a = V(0.9, 0.08, -0.42), b = UP }, LA = { a = V(-0.8, 0, 0.6), b = UP }, RL = { x = 22 }, LL = { x = -26 } }),
		key(0.44, XO, F.WILLOW, { T = { yaw = -300, lean = 16, y = -0.5, roll = 0, z = -0.28 }, H = { y = -40 }, RA = { a = ahead(-300, 0.1), b = UP, push = 0.32 }, LA = { a = V(-0.7, -0.2, 0.68), b = UP }, RL = { x = 26 }, LL = { x = -28 } }),
		key(0.56, QO, F.WILLOW, { T = { yaw = -318, lean = 12, y = -0.46, roll = 0, z = -0.18 }, H = { y = -36 }, RA = { a = ahead(-318, 0.08), b = UP, push = 0.16 }, LA = { a = V(-0.6, -0.3, 0.74), b = UP }, RL = { x = 22 }, LL = { x = -26 } }),
		key(0.84, nil, F.WILLOW, { T = { yaw = 26 - 360, lean = -2, y = -0.3, roll = 3 } }),
	} }
	-- Willow Whip Throw (out of a parry): the wrist caught in both hands, a whole turn, and flung
	S.WillowThrow = { priority = "Action2", overlap = { H = OV.H }, settle = true, plant = true, keys = {
		key(0, XO, F.WILLOW),
		key(0.06, SIO, F.WILLOW, { T = { yaw = 26, lean = 8, y = -0.42, roll = 0 }, H = { y = -22 }, RA = { a = ahead(26, 0.05), b = UP }, LA = { a = ahead(16, 0.02), b = UP }, RL = { x = 18 }, LL = { x = -24 } }),
		key(0.13, LIN, F.WILLOW, { T = { yaw = -50, lean = 6, y = -0.5, roll = 0 }, H = { y = 20 }, RA = { a = V(0.75, -0.1, -0.65), b = UP }, LA = { a = V(0.35, -0.1, -0.93), b = UP }, RL = { x = 18 }, LL = { x = -24 } }),
		key(0.2, LIN, F.WILLOW, { T = { yaw = -140, lean = 4, y = -0.52, roll = 0 }, H = { y = 10 }, RA = { a = V(0.95, 0.05, 0.3), b = UP }, LA = { a = V(0.75, 0.05, -0.66), b = UP }, RL = { x = 18 }, LL = { x = -24 } }),
		key(0.26, LIN, F.WILLOW, { T = { yaw = -230, lean = 4, y = -0.52, roll = 0 }, H = { y = 0 }, RA = { a = V(0.95, 0.05, 0.3), b = UP }, LA = { a = V(0.75, 0.05, -0.66), b = UP }, RL = { x = 18 }, LL = { x = -24 } }),
		key(0.32, XO, F.WILLOW, { T = { yaw = -315, lean = 20, y = -0.45, roll = 0, z = -0.3 }, H = { y = -40 }, RA = { a = ahead(-315, 0.35), b = UP, push = 0.3 }, LA = { a = ahead(-325, 0.3), b = UP, push = 0.3 }, RL = { x = 28 }, LL = { x = -30 } }),
		key(0.44, QO, F.WILLOW, { T = { yaw = -322, lean = 16, y = -0.44, roll = 0, z = -0.2 }, H = { y = -36 }, RA = { a = ahead(-322, 0.3), b = UP, push = 0.15 }, LA = { a = ahead(-330, 0.25), b = UP, push = 0.15 }, RL = { x = 26 }, LL = { x = -28 } }),
		key(0.72, nil, F.WILLOW, { T = { yaw = 26 - 360, lean = -2, y = -0.3, roll = 3 } }),
	} }

	----- Bramble -----
	S.BrambleStance = { priority = "Idle", loop = true, keys = {
		key(0, SIO, F.BRAMBLE),
		key(0.18, SIO, F.BRAMBLE, { T = { yaw = -16, lean = 15, y = -0.28 }, RL = { x = -14 }, LL = { x = 18 } }),
		key(0.36, SIO, F.BRAMBLE),
		key(0.54, SIO, F.BRAMBLE, { T = { yaw = -21, lean = 17, y = -0.3 }, H = { y = 18, x = -12 }, RA = { a = V(0.27, -0.33, -0.9), b = UP }, LA = { a = V(0, -0.36, -0.93), b = UP }, RL = { x = -14 }, LL = { x = 18 } }),
		key(0.72, nil, F.BRAMBLE),
	} }
	S.BrambleArms = { priority = "Action", loop = true, keys = {
		key(0, SIO, { RA = { a = V(0.25, -0.38, -0.89), b = UP }, LA = { a = V(-0.02, -0.4, -0.92), b = UP } }),
		key(0.36, SIO, { RA = { a = V(0.25, -0.33, -0.91), b = UP }, LA = { a = V(-0.02, -0.35, -0.94), b = UP } }),
		key(0.72, nil, { RA = { a = V(0.25, -0.38, -0.89), b = UP }, LA = { a = V(-0.02, -0.4, -0.92), b = UP } }),
	} }
	-- the lead jab, the cross, the hook, the uppercut: quick, the body rocking behind each
	S.BrambleJab1 = F.strike(F.BRAMBLE,
		{ T = { yaw = -14, lean = 15, y = -0.38, z = 0.05 }, LA = { a = V(-0.08, -0.5, -0.86), b = UP, push = -0.04 } },
		{ T = { yaw = -28, lean = 20, y = -0.42, z = -0.2 }, H = { y = 24, x = -12 }, LA = { a = ahead(-28, 0.04), b = UP, push = 0.28 }, RL = { x = -20 }, LL = { x = 27 } },
		0.07, 0.06, 0.12, { "LA" })
	S.BrambleJab2 = F.strike(F.BRAMBLE,
		{ T = { yaw = -28, lean = 15, y = -0.4, z = 0.06 }, RA = { a = V(0.5, -0.5, -0.71), b = UP, push = -0.05 } },
		{ T = { yaw = 24, lean = 22, y = -0.45, z = -0.26 }, H = { y = -21, x = -12 }, RA = { a = ahead(24, 0.03), b = UP, push = 0.32 }, LA = { a = V(-0.3, -0.3, -0.9), b = UP }, RL = { x = -25 }, LL = { x = 23 } },
		0.08, 0.06, 0.13, { "RA" })
	S.BrambleJab3 = F.strike(F.BRAMBLE,
		{ T = { yaw = 14, lean = 15, y = -0.4, z = 0.04 }, H = { y = -8, x = -12 }, LA = { a = V(-0.92, -0.15, 0.36), b = UP } },
		{ T = { yaw = -40, lean = 20, y = -0.43, z = -0.18 }, H = { y = 33, x = -12 }, LA = { a = ahead(-32, 0.02), b = UP, push = 0.22 }, RL = { x = -22 }, LL = { x = 25 } },
		0.09, 0.06, 0.14, { "LA" })
	S.BrambleJab4 = F.strike(F.BRAMBLE,
		{ T = { yaw = -6, lean = 26, y = -0.62, z = 0.1 }, H = { y = 6, x = -16 }, RA = { a = V(0.36, -0.86, -0.36), b = UP }, RL = { x = -27 }, LL = { x = 29 } },
		{ T = { yaw = 26, lean = -8, y = -0.16, z = -0.22 }, H = { y = -23, x = 6 }, RA = { a = ahead(26, 0.8), b = UP, push = 0.3 }, LA = { a = V(-0.25, -0.35, -0.9), b = UP }, RL = { x = -14 }, LL = { x = 18 } },
		0.11, 0.08, 0.2, { "RA" })
	-- Crown of Briars: wound round, then a spinning heel kick, the leg out at head height the whole way round
	S.BrambleHeavy = { priority = "Action2", overlap = { H = OV.H }, settle = true, keys = {
		key(0, QUI, F.BRAMBLE),
		key(0.12, XI, F.BRAMBLE, { T = { yaw = 60, lean = 8, y = -0.38 }, H = { y = -60, x = -6 }, RA = { a = V(0.35, -0.4, -0.85), b = UP }, LA = { a = V(-0.1, -0.4, -0.91), b = UP }, RL = { x = -10 }, LL = { x = 14 } }),
		key(0.2, LIN, F.BRAMBLE, { T = { yaw = -20, lean = -6, y = -0.3 }, H = { y = 0, x = 0 }, RA = { a = V(0.6, -0.5, 0.62), b = UP }, LA = { a = V(-0.6, -0.5, 0.62), b = UP }, RL = { x = 45, z = 18 }, LL = { x = -6 } }),
		key(0.27, LIN, F.BRAMBLE, { T = { yaw = -110, lean = -16, y = -0.25 }, H = { y = 0, x = 6 }, RA = { a = V(0.6, -0.5, 0.62), b = UP }, LA = { a = V(-0.6, -0.5, 0.62), b = UP }, RL = { x = 88, z = 34 }, LL = { x = -6 } }),
		key(0.34, LIN, F.BRAMBLE, { T = { yaw = -200, lean = -16, y = -0.25 }, H = { y = 0, x = 6 }, RA = { a = V(0.6, -0.5, 0.62), b = UP }, LA = { a = V(-0.6, -0.5, 0.62), b = UP }, RL = { x = 88, z = 34 }, LL = { x = -6 } }),
		key(0.41, XO, F.BRAMBLE, { T = { yaw = -290, lean = -14, y = -0.27 }, H = { y = -30, x = 6 }, RA = { a = V(0.55, -0.45, 0.7), b = UP }, LA = { a = V(-0.4, -0.5, -0.77), b = UP }, RL = { x = 82, z = 30 }, LL = { x = -6 } }),
		key(0.5, QO, F.BRAMBLE, { T = { yaw = -340, lean = 6, y = -0.36 }, H = { y = -20, x = -6 }, RA = { a = V(0.3, -0.4, -0.87), b = UP }, LA = { a = V(-0.05, -0.4, -0.91), b = UP }, RL = { x = 20, z = 8 }, LL = { x = 8 } }),
		key(0.78, nil, F.BRAMBLE, { T = { yaw = -18 - 360, lean = 16, y = -0.38 } }),
	} }

	----- Skyseed -----
	S.SkyStance = { priority = "Idle", loop = true, noise = { RA = { amp = 2.5, freq = 0.3 }, LA = { amp = 1.5, freq = 0.35 } }, keys = {
		key(0, SIO, F.SKY),
		key(1.2, SIO, F.SKY, { T = { yaw = 14, lean = -5, y = 0.14 }, RA = { a = V(0.82, 0.5, 0.28), b = UP }, LA = { a = ahead(14, 0.32), b = UP }, RL = { x = 48 }, LL = { x = -6 } }),
		key(2.4, nil, F.SKY),
	} }
	S.SkyArms = { priority = "Action", loop = true, keys = {
		key(0, SIO, { RA = { a = V(0.65, -0.15, 0.74), b = UP }, LA = { a = V(-0.1, -0.05, -0.99), b = UP } }),
		key(1.2, SIO, { RA = { a = V(0.7, -0.05, 0.71), b = UP }, LA = { a = V(-0.12, 0.02, -0.99), b = UP } }),
		key(2.4, nil, { RA = { a = V(0.65, -0.15, 0.74), b = UP }, LA = { a = V(-0.1, -0.05, -0.99), b = UP } }),
	} }
	-- the rising palm: up under the chin from low
	S.SkyJab1 = F.strike(F.SKY,
		{ T = { yaw = 10, lean = 10, y = -0.18, z = 0.08 }, H = { y = -10, x = -3 }, LA = { a = V(-0.3, -0.85, -0.42), b = UP }, RL = { x = 32 }, LL = { x = -8 } },
		{ T = { yaw = 14, lean = -14, y = 0.24, z = -0.25 }, H = { y = -14, x = 11 }, LA = { a = ahead(14, 0.85), b = UP, push = 0.3 }, RL = { x = 20 }, LL = { x = -12 } },
		0.11, 0.07, 0.18, { "LA" })
	S.SkyJab1.plant = false
	-- the flying knee
	S.SkyJab2 = F.strike(F.SKY,
		{ T = { yaw = 8, lean = 18, y = -0.38, z = 0.1 }, H = { y = -8, x = -10 }, RA = { a = V(0.45, -0.6, 0.66), b = UP }, LA = { a = V(-0.45, -0.6, 0.66), b = UP }, RL = { x = 26 }, LL = { x = -20 } },
		{ T = { yaw = 6, lean = -10, y = 0.9, z = -0.3 }, H = { y = -6, x = 10 }, RA = { a = V(0.5, -0.65, 0.57), b = UP }, LA = { a = V(-0.5, -0.65, 0.57), b = UP }, RL = { x = 104 }, LL = { x = -24 } },
		0.13, 0.08, 0.24, {})
	S.SkyJab2.plant = false
	-- the flash kick: a whole backflip, the foot coming up under them first
	S.SkyJab3 = { priority = "Action2", overlap = { H = OV.H }, settle = true, keys = {
		key(0, QUI, F.SKY),
		key(0.08, XI, F.SKY, { T = { yaw = 8, lean = 18, y = -0.4 }, H = { x = -10 }, RA = { a = V(0.4, -0.7, 0.6), b = UP }, LA = { a = V(-0.4, -0.7, 0.6), b = UP }, RL = { x = 28 }, LL = { x = -22 } }),
		key(0.16, XO, F.SKY, { T = { yaw = 8, lean = -60, y = 1 }, H = { x = -10 }, RA = { a = V(0.5, 0.75, 0.43), b = UP }, LA = { a = V(-0.5, 0.75, 0.43), b = UP }, RL = { x = 140 }, LL = { x = 10 } }),
		key(0.22, LIN, F.SKY, { T = { yaw = 8, lean = -150, y = 1.6 }, H = { x = 10 }, RA = { a = V(0.6, 0.2, 0.77), b = UP }, LA = { a = V(-0.6, 0.2, 0.77), b = UP }, RL = { x = 100 }, LL = { x = 40 } }),
		key(0.28, LIN, F.SKY, { T = { yaw = 8, lean = -240, y = 1.6 }, H = { x = 10 }, RA = { a = V(0.6, 0.2, 0.77), b = UP }, LA = { a = V(-0.6, 0.2, 0.77), b = UP }, RL = { x = 90 }, LL = { x = 50 } }),
		key(0.34, QO, F.SKY, { T = { yaw = 10, lean = -330, y = 1 }, H = { x = 0 }, RA = { a = V(0.8, 0.2, 0.56), b = UP }, LA = { a = V(-0.8, 0.2, 0.56), b = UP }, RL = { x = 30 }, LL = { x = 10 } }),
		key(0.5, nil, F.SKY, { T = { yaw = 12, lean = -4 - 360, y = 0.05 } }),
	} }
	-- Root Uppercut: sunk deep, then up off the ground with the fist, the arm to the sky
	S.SkyHeavy = F.strike(F.SKY,
		{ T = { yaw = 2, lean = 30, y = -0.75, z = 0.15 }, H = { y = -4, x = -20 }, RA = { a = V(0.42, -0.86, 0.28), b = UP, push = -0.06 }, LA = { a = V(-0.4, -0.6, -0.69), b = UP }, RL = { x = 42 }, LL = { x = -32 } },
		{ T = { yaw = 22, lean = -18, y = 1.25, z = -0.25 }, H = { y = -20, x = 14 }, RA = { a = ahead(22, 0.92), b = UP, push = 0.36 }, LA = { a = V(-0.5, -0.7, 0.5), b = UP }, RL = { x = 34 }, LL = { x = -40 } },
		0.3, 0.12, 0.4, { "RA" })
	S.SkyHeavy.plant = false

	----- The Hundred-Thorn Rain, the critical (G) -----
	-- (pass 13e) the Rain remade with weight: the wind-up coils and holds a tremble of tension; each blow of the blur
	-- accelerates into its mark and snaps back with the arm driven out and the body juddering in behind it; the Last
	-- Thorn is a blow like the stances' (F.strike) and comes home to the Bent Reed
	F.RET = { a = ahead(30, -0.45), b = UP }
	S.RainWind = { priority = "Action2", overlap = OVF, stagger = { H = 0.03 }, plant = true, keys = {
		key(0, QO, REED),
		key(0.12, SIO, F.RAIN, { T = { yaw = -4, lean = 8, y = -0.56, z = 0.18 }, H = { y = 2, x = -6 }, RA = { a = V(0.6, -0.6, 0.53), b = UP, push = -0.08 }, RL = { x = 30 }, LL = { x = -26 } }),
		key(0.2, SIO, F.RAIN, { T = { yaw = -9, lean = 9, y = -0.6, z = 0.22 }, H = { y = 6, x = -7 }, RA = { a = V(0.62, -0.58, 0.56), b = UP, push = -0.1 }, RL = { x = 31 }, LL = { x = -27 } }),
		key(0.25, SIO, F.RAIN, { T = { yaw = -7, lean = 8.5, y = -0.59, z = 0.21 }, H = { y = 5, x = -7 }, RA = { a = V(0.61, -0.59, 0.55), b = UP, push = -0.09 }, RL = { x = 31 }, LL = { x = -27 } }),
		key(0.3, nil, F.RAIN, { T = { yaw = -10, lean = 9, y = -0.61, z = 0.23 }, H = { y = 6, x = -7 }, RA = { a = V(0.62, -0.58, 0.56), b = UP, push = -0.1 }, RL = { x = 31 }, LL = { x = -27 } }),
	} }
	S.RainLoop = { priority = "Action2", loop = true, stagger = { H = 0.03 }, keys = {
		key(0, QI, F.RAIN, { RA = F.RET }),
		key(0.04, QO, F.RAIN, { T = { yaw = 38, lean = 15, y = -0.42, z = -0.08 }, RA = { a = ahead(39, 0.24), b = UP, push = 0.3 } }),
		key(0.08, QI, F.RAIN, { T = { yaw = 31, lean = 14, y = -0.4, z = 0.02 }, RA = { a = ahead(28, -0.42), b = UP } }),
		key(0.12, QO, F.RAIN, { T = { yaw = 41, lean = 17, y = -0.46, z = -0.1 }, RA = { a = ahead(43, -0.04), b = UP, push = 0.32 } }),
		key(0.16, QI, F.RAIN, { RA = F.RET }),
		key(0.2, QO, F.RAIN, { T = { yaw = 35, lean = 21, y = -0.5, z = -0.08 }, RA = { a = ahead(35, -0.28), b = UP, push = 0.3 } }),
		key(0.24, QI, F.RAIN, { T = { yaw = 30, lean = 15, y = -0.41, z = 0.02 }, RA = { a = ahead(30, -0.42), b = UP } }),
		key(0.28, QO, F.RAIN, { T = { yaw = 27, lean = 16, y = -0.43, z = -0.09 }, RA = { a = ahead(24, 0.08), b = UP, push = 0.3 } }),
		key(0.32, nil, F.RAIN, { RA = F.RET }),
	} }
	S.RainLast = F.strike(with(F.RAIN, { RA = F.RET }),
		{ T = { yaw = -12, lean = 5, y = -0.62, z = 0.18 }, H = { y = 6, x = -4 }, RA = { a = V(0.66, -0.6, 0.45), b = UP, push = -0.08 }, RL = { x = 30 }, LL = { x = -28 } },
		{ T = { yaw = 54, lean = 22, y = -0.66, z = -0.48 }, H = { y = -46, x = -4 }, RA = { a = ahead(56, 0.02), b = UP, push = 0.42 }, RL = { x = 40 }, LL = { x = -34 } },
		0.2, 0.12, 0.4, { "RA" })
	S.RainLast.keys[#S.RainLast.keys] = key(0.72, nil, REED)
	----- (pass 13f) the Rootbreakers: Oakheart's finishers, F on a Broken foe, one for each stance -----
	-- Every one ends where it began (its stance's own pose), and its blows fall on MartialKit's `breaker.hits`.
	F.OVB = { H = { lag = 0.045, w = 0.5 } }
	F.breaker = function(keys, plant)
		return { priority = "Action2", overlap = F.OVB, stagger = { H = 0.03 }, settle = true, plant = plant ~= false, keys = keys }
	end
	-- the Bent Reed: THE LAST LEAF. The open hand comes up slowly and is laid flat on their chest; a breath of perfect
	-- stillness while a leaf falls between you; then the inch: the hips snap and the whole body goes through the palm
	S.ReedBreaker = F.breaker({
		key(0, SIO, REED),
		key(0.22, SIO, REED, { T = { yaw = 30, lean = 9, y = -0.3, z = -0.06 }, H = { y = -26, x = -4 }, RA = { a = ahead(32, 0.1), b = UP, push = 0.05 }, RL = { x = 22 }, LL = { x = -19 } }),
		key(0.3, SIO, REED, { T = { yaw = 32, lean = 10, y = -0.34, z = -0.08 }, H = { y = -28, x = -6 }, RA = { a = ahead(34, 0.12), b = UP, push = 0.1 }, RL = { x = 24 }, LL = { x = -21 } }),
		key(0.6, QI, REED, { T = { yaw = 29, lean = 11, y = -0.4, z = -0.03 }, H = { y = -27, x = -13 }, RA = { a = ahead(34, 0.12), b = UP, push = 0.08 }, RL = { x = 26 }, LL = { x = -23 } }),
		key(0.68, QO, REED, { T = { yaw = 50, lean = 17, y = -0.52, z = -0.42 }, H = { y = -46, x = -4 }, RA = { a = ahead(50, 0.1), b = UP, push = 0.38 }, RL = { x = 34 }, LL = { x = -28 } }),
		key(0.86, SIO, REED, { T = { yaw = 52, lean = 18, y = -0.54, z = -0.44 }, H = { y = -48, x = -2 }, RA = { a = ahead(52, 0.1), b = UP, push = 0.4 }, RL = { x = 34 }, LL = { x = -28 } }),
		key(1.25, nil, REED),
	})
	-- Root: THE FELLING BLOW (bible 21.5). Up on the toes with both fists locked together high behind the head, like a
	-- beetle swung to drive a wedge; a held beat at the top; then down onto the crown of their head, and the body goes
	-- down after it into a squat while the roots close over them
	F.MAUL = { a = V(0.12, 0.7, 0.7), b = V(0, -0.7, 0.7) }
	S.FellingBlow = F.breaker({
		key(0, QO, F.ROOT),
		key(0.2, SIO, F.ROOT, { T = { yaw = 2, lean = -8, y = -0.1, z = 0.1 }, H = { x = 10 }, RA = { a = V(0.16, 0.82, 0.55), b = V(0, -0.55, 0.83) }, LA = { a = V(-0.16, 0.82, 0.55), b = V(0, -0.55, 0.83) }, RL = { x = 14, z = 8 }, LL = { x = -12, z = -8 } }),
		key(0.34, SIO, F.ROOT, { T = { yaw = 2, lean = -16, y = 0.04, z = 0.16 }, H = { x = 18 }, RA = F.MAUL, LA = { a = V(-0.12, 0.7, 0.7), b = V(0, -0.7, 0.7) }, RL = { x = 8, z = 8 }, LL = { x = -8, z = -8 } }),
		key(0.44, XI, F.ROOT, { T = { yaw = 2, lean = -19, y = 0.07, z = 0.19 }, H = { x = 21 }, RA = { a = V(0.12, 0.64, 0.76), b = V(0, -0.76, 0.64) }, LA = { a = V(-0.12, 0.64, 0.76), b = V(0, -0.76, 0.64) }, RL = { x = 8, z = 8 }, LL = { x = -8, z = -8 } }),
		key(0.56, QO, F.ROOT, { T = { yaw = 2, lean = 40, y = -0.85, z = -0.32 }, H = { x = -26 }, RA = { a = V(0.14, -0.5, -0.86), b = UP, push = 0.25 }, LA = { a = V(-0.14, -0.5, -0.86), b = UP, push = 0.25 }, RL = { x = 40, z = 14 }, LL = { x = -34, z = -14 } }),
		key(0.66, SIO, F.ROOT, { T = { yaw = 2, lean = 50, y = -1.15, z = -0.38 }, H = { x = -34 }, RA = { a = V(0.12, -0.78, -0.62), b = UP, push = 0.32 }, LA = { a = V(-0.12, -0.78, -0.62), b = UP, push = 0.32 }, RL = { x = 52, z = 16 }, LL = { x = -42, z = -16 } }),
		key(0.98, SIO, F.ROOT, { T = { yaw = 4, lean = 46, y = -1.08, z = -0.32 }, H = { x = -22 }, RA = { a = V(0.14, -0.8, -0.58), b = UP, push = 0.2 }, LA = { a = V(-0.14, -0.8, -0.58), b = UP, push = 0.2 }, RL = { x = 48, z = 16 }, LL = { x = -40, z = -16 } }),
		key(1.5, nil, F.ROOT),
	})
	-- Willow: THE WEEPING FALL. Both hands catch the wrist, draw it up and over the head in a great arc the way a
	-- willow's branches weep, and cut it down: they turn over their own arm in the air and come down flat on their back
	S.WillowBreaker = F.breaker({
		key(0, QO, F.WILLOW),
		key(0.14, SIO, F.WILLOW, { T = { yaw = 10, lean = 8, y = -0.38, z = -0.15, roll = 0 }, H = { y = -8, x = -4 }, RA = { a = ahead(12, 0.02), b = UP, push = 0.2 }, LA = { a = ahead(-4, -0.04), b = UP, push = 0.16 }, RL = { x = 20 }, LL = { x = -24 } }),
		key(0.26, SIO, F.WILLOW, { T = { yaw = -12, lean = 0, y = -0.3, z = -0.05, roll = -4 }, H = { y = 10, x = 14 }, RA = { a = V(-0.1, 0.7, -0.7), b = V(-1, 0, 0) }, LA = { a = V(-0.3, 0.62, -0.72), b = V(-1, 0, 0) }, RL = { x = 16 }, LL = { x = -20 } }),
		key(0.4, XI, F.WILLOW, { T = { yaw = -32, lean = -10, y = -0.18, z = 0.05, roll = -6 }, H = { y = 24, x = 24 }, RA = { a = V(-0.22, 0.95, 0.2), b = V(-1, 0, 0) }, LA = { a = V(-0.38, 0.9, 0.2), b = V(-1, 0, 0) }, RL = { x = 12 }, LL = { x = -18 } }),
		key(0.55, QO, F.WILLOW, { T = { yaw = 42, lean = 36, y = -1.0, z = -0.3, roll = 2 }, H = { y = -30, x = -30 }, RA = { a = V(0.38, -0.72, -0.58), b = UP, push = 0.22 }, LA = { a = V(0.15, -0.78, -0.6), b = UP, push = 0.2 }, RL = { x = 58, z = 12 }, LL = { x = -46, z = -12 } }),
		key(0.66, SIO, F.WILLOW, { T = { yaw = 46, lean = 40, y = -1.08, z = -0.33, roll = 2 }, H = { y = -34, x = -34 }, RA = { a = V(0.4, -0.8, -0.45), b = UP, push = 0.26 }, LA = { a = V(0.18, -0.84, -0.5), b = UP, push = 0.22 }, RL = { x = 60, z = 12 }, LL = { x = -48, z = -12 } }),
		key(1.0, SIO, F.WILLOW, { T = { yaw = 40, lean = 32, y = -0.95, z = -0.25, roll = 2 }, H = { y = -28, x = -20 }, RA = { a = V(0.35, -0.8, -0.48), b = UP }, LA = { a = V(0.12, -0.85, -0.5), b = UP }, RL = { x = 54, z = 12 }, LL = { x = -44, z = -12 } }),
		key(1.6, nil, F.WILLOW),
	})
	-- Bramble: LAYING THE HEDGE. Five jabs up the body faster than they can be counted, each driving a Barb in like the
	-- stakes of a laid hedge; then a whole turn and the back of the fist lays them over sideways, and the Barbs go off
	F.BJ = function(t, right)
		if right then
			return key(t, QO, F.BRAMBLE, { T = { yaw = 14, lean = 18, y = -0.42, z = -0.2 }, H = { y = -10, x = -10 }, RA = { a = ahead(14, 0.08 + t * 0.4), b = UP, push = 0.3 }, RL = { x = -14 }, LL = { x = 24 } })
		end
		return key(t, QO, F.BRAMBLE, { T = { yaw = -38, lean = 18, y = -0.42, z = -0.2 }, H = { y = 30, x = -10 }, LA = { a = ahead(-38, 0.08 + t * 0.4), b = UP, push = 0.3 }, RL = { x = -20 }, LL = { x = 20 } })
	end
	F.BBACK = function(t)
		return key(t, QI, F.BRAMBLE, { T = { yaw = -12, lean = 15, y = -0.38, z = -0.04 } })
	end
	S.BrambleBreaker = F.breaker({
		key(0, QI, F.BRAMBLE),
		F.BJ(0.1, true), F.BBACK(0.135), F.BJ(0.17, false), F.BBACK(0.205), F.BJ(0.24, true), F.BBACK(0.275), F.BJ(0.31, false), F.BBACK(0.345), F.BJ(0.38, true),
		key(0.46, SIO, F.BRAMBLE, { T = { yaw = 40, lean = 12, y = -0.4 }, H = { y = -30, x = -8 }, RA = { a = V(-0.62, -0.2, -0.76), b = UP }, LA = { a = V(-0.1, -0.35, -0.93), b = UP }, RL = { x = -12 }, LL = { x = 18 } }),
		key(0.54, LIN, F.BRAMBLE, { T = { yaw = -90, lean = 8, y = -0.42 }, H = { y = 10, x = -4 }, RA = { a = V(0.98, 0.0, 0.2), b = UP }, LA = { a = V(-0.3, -0.4, -0.86), b = UP }, RL = { x = -8 }, LL = { x = 16 } }),
		key(0.6, LIN, F.BRAMBLE, { T = { yaw = -210, lean = 8, y = -0.42 }, H = { y = 10, x = -4 }, RA = { a = V(0.98, 0.0, 0.2), b = UP }, LA = { a = V(-0.3, -0.4, -0.86), b = UP }, RL = { x = -8 }, LL = { x = 16 } }),
		key(0.66, XO, F.BRAMBLE, { T = { yaw = -320, lean = 16, y = -0.46, z = -0.22 }, H = { y = -40, x = -6 }, RA = { a = ahead(-332, 0.12), b = UP, push = 0.34 }, LA = { a = V(-0.2, -0.4, -0.9), b = UP }, RL = { x = -16 }, LL = { x = 24 } }),
		key(0.8, QO, F.BRAMBLE, { T = { yaw = -340, lean = 14, y = -0.44, z = -0.14 }, H = { y = -36, x = -4 }, RA = { a = ahead(-372, 0.05), b = UP, push = 0.18 }, LA = { a = V(-0.1, -0.38, -0.92), b = UP }, RL = { x = -18 }, LL = { x = 24 } }),
		key(1.35, nil, F.BRAMBLE, { T = { yaw = -18 - 360, lean = 16, y = -0.38 } }),
	})
	-- Skyseed: METEOR SEED (bible 21.5, as a finisher). The Root Uppercut throws them skyward; you spring up after them,
	-- three jabs at the top of the climb, both fists locked over the head and hammered down, and you fall after them
	-- into the crater
	F.SJ = function(t, right)
		local arm = { a = ahead(if right then 10 else -10, 0.12), b = UP, push = 0.3 }
		return key(t, QO, F.SKY, { T = { yaw = if right then 18 else -14, lean = 12, y = 5.25, z = -0.15 }, H = { y = 0, x = 2 }, RA = if right then arm else { a = V(0.4, -0.3, 0.86), b = UP }, LA = if right then { a = V(-0.4, -0.3, 0.86), b = UP } else arm, RL = { x = 80 }, LL = { x = 50 } })
	end
	S.SkyBreaker = F.breaker({
		key(0, QI, F.SKY),
		key(0.2, XI, F.SKY, { T = { yaw = 2, lean = 30, y = -0.75, z = 0.15 }, H = { y = -4, x = -20 }, RA = { a = V(0.42, -0.86, 0.28), b = UP, push = -0.06 }, LA = { a = V(-0.4, -0.6, -0.69), b = UP }, RL = { x = 42 }, LL = { x = -32 } }),
		key(0.3, QO, F.SKY, { T = { yaw = 22, lean = -18, y = 1.25, z = -0.25 }, H = { y = -20, x = 16 }, RA = { a = ahead(22, 0.92), b = UP, push = 0.36 }, LA = { a = V(-0.5, -0.7, 0.5), b = UP }, RL = { x = 34 }, LL = { x = -40 } }),
		key(0.5, QO, F.SKY, { T = { yaw = 6, lean = 10, y = 5.1, z = -0.05 }, H = { y = -4, x = 10 }, RA = { a = V(0.4, -0.3, 0.86), b = UP }, LA = { a = V(-0.4, -0.3, 0.86), b = UP }, RL = { x = 92 }, LL = { x = 70 } }),
		F.SJ(0.58, true), F.SJ(0.65, false), F.SJ(0.72, true),
		key(0.82, XI, F.SKY, { T = { yaw = 2, lean = -24, y = 5.9, z = 0.1 }, H = { x = 18 }, RA = { a = V(0.12, 0.68, 0.72), b = V(0, -0.72, 0.68) }, LA = { a = V(-0.12, 0.68, 0.72), b = V(0, -0.72, 0.68) }, RL = { x = 60 }, LL = { x = 30 } }),
		key(0.92, QI, F.SKY, { T = { yaw = 2, lean = 46, y = 4.3, z = -0.3 }, H = { x = -30 }, RA = { a = V(0.14, -0.62, -0.77), b = UP, push = 0.3 }, LA = { a = V(-0.14, -0.62, -0.77), b = UP, push = 0.3 }, RL = { x = 40 }, LL = { x = 20 } }),
		key(1.12, QO, F.SKY, { T = { yaw = 2, lean = 32, y = -0.9, z = -0.2 }, H = { x = -18 }, RA = { a = V(0.3, -0.85, -0.42), b = UP }, LA = { a = V(-0.3, -0.85, -0.42), b = UP }, RL = { x = 70 }, LL = { x = -40 } }),
		key(1.25, SIO, F.SKY, { T = { yaw = 4, lean = 26, y = -0.8, z = -0.15 }, H = { x = -12 }, RA = { a = V(0.35, -0.8, -0.48), b = UP }, LA = { a = V(-0.3, -0.82, -0.48), b = UP }, RL = { x = 66 }, LL = { x = -36 } }),
		key(1.7, nil, F.SKY),
	}, false)
end

-- Sword and rondel, the Twin Momentum: the sword in the right hand, the rondel reversed in the left (its blade runs
-- from the little finger back along the forearm). The left shoulder leads; the dagger catches, the sword answers.
local TWIN = { T = { yaw = -20, lean = 12, y = -0.45 }, H = { y = 16, x = -4 }, RA = { a = V(0.5, -0.82, 0.25), b = V(0, -0.35, -0.94) }, LA = { a = V(-0.22, -0.15, -0.96), b = UP }, RL = { x = -20 }, LL = { x = 24 } }
S.TwinStance = { priority = "Idle", loop = true, noise = { LA = { amp = 1.2, freq = 0.4 }, H = { amp = 0.8, freq = 0.3 } }, keys = {
	key(0, SIO, TWIN),
	key(1.2, SIO, TWIN, { T = { yaw = -18, lean = 13, y = -0.5 }, LA = { a = V(-0.22, -0.11, -0.97), b = UP } }),
	key(2.4, nil, TWIN),
} }
-- the forehand: over the shoulder and down across, the dagger hand flung back for the turn
S.TwinCut1 = { priority = "Action", overlap = OV, settle = true, keys = {
	key(0, QO, TWIN),
	key(0.11, XO, TWIN, { T = { yaw = -46, lean = 8, y = -0.4 }, H = { y = 30 }, RA = { a = V(0.6, 0.7, 0.3), b = V(-0.3, 0.1, 0.95) }, LA = { a = V(-0.1, -0.2, -0.97), b = UP } }),
	key(0.2, SIO, TWIN, { T = { yaw = 34, lean = 16, y = -0.5 }, H = { y = -20 }, RA = { a = V(-0.4, -0.72, -0.56), b = V(-0.78, -0.1, 0.6) }, LA = { a = V(-0.55, -0.72, 0.4), b = UP }, RL = { x = 22 }, LL = { x = -14 } }),
	key(0.28, QO, TWIN, { T = { yaw = 40, lean = 16, y = -0.5 }, H = { y = -22 }, RA = { a = V(-0.45, -0.74, -0.5), b = V(-0.8, -0.1, 0.58) }, LA = { a = V(-0.55, -0.72, 0.4), b = UP }, RL = { x = 22 }, LL = { x = -14 } }),
	key(0.48, nil, TWIN),
} }
-- the momentum carries back: the rondel rakes across first, the sword's backhand follows it through
S.TwinCut2 = { priority = "Action", overlap = OV, settle = true, keys = {
	key(0, QO, TWIN),
	key(0.09, XO, TWIN, { T = { yaw = 38, lean = 10, y = -0.42 }, H = { y = -20 }, LA = { a = V(0.75, -0.25, -0.6), b = UP }, RA = { a = V(-0.45, -0.7, -0.55), b = V(-0.8, -0.2, 0.55) } }),
	key(0.16, XO, TWIN, { T = { yaw = 2, lean = 12, y = -0.45 }, H = { y = 0 }, LA = { a = V(-0.85, -0.05, -0.5), b = UP }, RA = { a = V(-0.45, -0.7, -0.55), b = V(-0.8, -0.2, 0.55) } }),
	key(0.24, SIO, TWIN, { T = { yaw = -38, lean = 12, y = -0.48 }, H = { y = 26 }, RA = { a = V(0.78, 0.3, -0.55), b = V(0.3, 0.6, 0.75) }, LA = { a = V(-0.7, -0.5, 0.45), b = UP }, LL = { x = 20 }, RL = { x = -14 } }),
	key(0.32, QO, TWIN, { T = { yaw = -44, lean = 12, y = -0.48 }, H = { y = 28 }, RA = { a = V(0.8, 0.25, -0.54), b = V(0.3, 0.62, 0.72) }, LA = { a = V(-0.7, -0.5, 0.45), b = UP }, LL = { x = 20 }, RL = { x = -14 } }),
	key(0.52, nil, TWIN),
} }
-- the whirl: wound round to the left, and both blades out wide as the body unwinds
S.TwinCut3 = { priority = "Action", overlap = OV, settle = true, keys = {
	key(0, QO, TWIN),
	key(0.17, XO, TWIN, { T = { yaw = 72, lean = 4, y = -0.55 }, H = { y = -40 }, RA = { a = V(-0.85, -0.2, 0.45), b = V(-0.35, 0.15, -0.92) }, LA = { a = V(-0.6, -0.5, 0.62), b = UP }, RL = { x = 26 }, LL = { x = -20 } }),
	key(0.26, SIO, TWIN, { T = { yaw = -60, lean = 14, y = -0.5 }, H = { y = 40 }, RA = { a = V(0.95, -0.05, 0.3), b = V(0.25, 0, 0.97) }, LA = { a = V(-0.9, 0, -0.42), b = UP }, RL = { x = -18 }, LL = { x = 28 } }),
	key(0.34, QO, TWIN, { T = { yaw = -78, lean = 14, y = -0.5 }, H = { y = 44 }, RA = { a = V(0.9, -0.15, 0.4), b = V(0.35, 0, 0.94) }, LA = { a = V(-0.88, -0.1, -0.45), b = UP }, RL = { x = -18 }, LL = { x = 28 } }),
	key(0.72, nil, TWIN),
} }
-- the low lunge (F): gathered low, then flat out along the ground behind the point, the rondel thrown back
S.TwinLunge = { priority = "Action", overlap = OV, settle = true, plant = true, keys = {
	key(0, SIO, TWIN),
	key(0.34, XO, TWIN, { T = { yaw = -30, lean = 10, y = -0.7 }, H = { y = 26, x = 6 }, RA = { a = V(0.6, -0.55, 0.58), b = V(0, 0.3, -0.95) }, LA = { a = V(-0.2, -0.1, -0.97), b = UP }, RL = { x = -26 }, LL = { x = 38 } }),
	key(0.44, SIO, TWIN, { T = { yaw = 12, lean = 32, y = -1.1 }, H = { y = -6, x = -20 }, RA = { a = V(0.12, -0.5, -0.86), b = V(0, 0.86, -0.5) }, LA = { a = V(-0.55, -0.55, 0.62), b = UP }, RL = { x = -40 }, LL = { x = 62 } }),
	key(0.56, QO, TWIN, { T = { yaw = 14, lean = 33, y = -1.1 }, H = { y = -8, x = -20 }, RA = { a = V(0.12, -0.48, -0.87), b = V(0, 0.87, -0.48) }, LA = { a = V(-0.55, -0.55, 0.62), b = UP }, RL = { x = -40 }, LL = { x = 62 } }),
	key(1.02, nil, TWIN),
} }
-- the guard: the rondel up and across, its blade lying flat before you to take the blow
local CATCH = { T = { yaw = -24, lean = 6, y = -0.35 }, H = { y = 18, x = -4 }, LA = { a = V(0.3, 0.7, -0.65), b = V(-1, 0, 0) }, RA = { a = V(0.35, -0.3, -0.89), b = V(-0.8, 0.55, 0.1) }, RL = { x = -18 }, LL = { x = 20 } }
S.TwinCatch = { priority = "Action", loop = true, keys = {
	key(0, SIO, CATCH),
	key(1, SIO, CATCH, { LA = { a = V(0.3, 0.66, -0.69), b = V(-1, 0, 0) } }),
	key(2, nil, CATCH),
} }
-- the catch and the answer: the blow turned high on the rondel, the sword in under it
S.TwinParry = { priority = "Action2", overlap = OV, settle = true, keys = {
	key(0, XO, CATCH),
	key(0.06, SIO, CATCH, { T = { yaw = -30, lean = 6, y = -0.38 }, LA = { a = V(0.42, 0.68, -0.6), b = V(-1, 0, 0) } }),
	key(0.15, XO, CATCH, { T = { yaw = -36, lean = 10, y = -0.5 }, LA = { a = V(0.42, 0.68, -0.6), b = V(-1, 0, 0) }, RA = { a = V(0.55, -0.55, 0.62), b = V(0, 0.3, -0.95) } }),
	key(0.22, SIO, CATCH, { T = { yaw = 10, lean = 24, y = -0.7 }, H = { y = -4, x = -10 }, LA = { a = V(0.34, 0.6, -0.72), b = V(-1, 0, 0) }, RA = { a = V(0.12, -0.5, -0.86), b = V(0, 0.86, -0.5) }, RL = { x = -28 }, LL = { x = 40 } }),
	key(0.32, QO, CATCH, { T = { yaw = 12, lean = 24, y = -0.7 }, H = { y = -4, x = -10 }, LA = { a = V(0.34, 0.58, -0.74), b = V(-1, 0, 0) }, RA = { a = V(0.12, -0.48, -0.87), b = V(0, 0.87, -0.48) }, RL = { x = -28 }, LL = { x = 40 } }),
	key(0.6, nil, TWIN),
} }
-- a broken guard: the rondel hooks behind the neck and hauls them onto the sword
S.TwinRiposte = { priority = "Action2", overlap = OV, plant = true, keys = {
	key(0, QO, TWIN),
	key(0.3, XO, TWIN, { T = { yaw = -30, lean = 14, y = -0.6 }, LA = { a = V(0.1, 0.1, -0.99), b = UP }, RA = { a = V(0.6, -0.5, 0.62), b = V(0, 0.3, -0.95) }, RL = { x = -24 }, LL = { x = 36 } }),
	key(0.48, SIO, TWIN, { T = { yaw = 18, lean = 26, y = -0.75 }, H = { y = -6, x = -12 }, LA = { a = V(-0.4, -0.75, 0.5), b = UP }, RA = { a = V(0.12, -0.45, -0.88), b = V(0, 0.88, -0.45) }, RL = { x = -36 }, LL = { x = 48 } }),
	key(0.85, QO, TWIN, { T = { yaw = 20, lean = 26, y = -0.75 }, H = { y = -6, x = -12 }, LA = { a = V(-0.4, -0.75, 0.5), b = UP }, RA = { a = V(0.12, -0.44, -0.89), b = V(0, 0.89, -0.44) }, RL = { x = -36 }, LL = { x = 48 } }),
	key(1.15, nil, TWIN),
} }

----- Pass 13a: Oakheart -----
-- the other hand: round out from behind his back to catch the fist before his chest (the left shoulder brought forward,
-- the body giving with the blow), held a beat while he laughs, then back behind him where it lives
do
	local CATCH_T = { yaw = -16, lean = -5, y = -0.36 }
	local CAUGHT = { T = CATCH_T, H = { y = 16, x = -4 }, LA = { a = ahead(-16, 0.12), b = V(1, 0, 0) }, RA = { a = V(0.28, -0.9, 0.3), b = UP }, RL = { x = 10 }, LL = { x = -18 } }
	S.OswyCatch = { priority = "Action2", overlap = OVF, settle = true, keys = {
		key(0, XO, REED),
		key(0.12, XO, REED, { T = { yaw = 4, lean = 2, y = -0.3 }, LA = { a = V(-0.88, -0.32, 0.34), b = UP } }),
		key(0.22, SIO, CAUGHT),
		key(0.34, QO, CAUGHT, { T = { yaw = -18, lean = -8, y = -0.4 } }),
		key(0.9, SIO, CAUGHT, { H = { y = 18, x = 10 } }),
		key(1.25, SIO, CAUGHT, { H = { y = 14, x = -6 } }),
		key(1.6, SIO, CAUGHT, { H = { y = 16, x = 6 } }),
		key(2.0, SIO, REED, { LA = { a = V(-0.7, -0.6, 0.38), b = UP } }),
		key(2.4, nil, REED),
	} }
end

----- Pass 13h: the Chain Rampage -----
-- (bible 21.5) After a finisher the vine is thrown at the next foe and you are hauled to them through the air into a
-- flying knee, then on to the next. 0.62 s, and the root is carried along its path by the Controller (`follow`): the
-- arm is jerked out straight along the vine, the body hauled off its feet flat behind it, the other arm flung back;
-- both hands come forward to take the head as the knee comes up under it (the Thai clinch), the hips are driven
-- through it (contact 0.34 s: MartialKit `rampage.hit`), then you push off them, arms wide, and come down in the
-- Bent Reed's carriage ready for the next.
do
	local FLY = { T = { yaw = 0, lean = 34, y = 0.3 }, H = { y = 0, x = 22 }, RA = { a = ahead(0, 0.12), b = V(-1, 0, 0), push = 0.2 }, LA = { a = V(-0.5, -0.2, 0.84), b = UP }, RL = { x = -30 }, LL = { x = -12 } }
	S.RampageKnee = { priority = "Action2", overlap = OV, settle = true, plant = false, keys = {
		key(0, XO, REED),
		key(0.06, QO, REED, { T = { yaw = 6, lean = 16, y = -0.05 }, H = { y = -4, x = 10 }, RA = { a = ahead(6, 0.2), b = V(-1, 0, 0), push = 0.3 }, LA = { a = V(-0.4, -0.5, 0.77), b = UP }, RL = { x = -8 }, LL = { x = 12 } }),
		key(0.16, SIO, FLY),
		key(0.26, QI, FLY, { T = { yaw = 0, lean = 18, y = 0.42 }, H = { x = 12 }, RA = { a = ahead(-10, 0.42), b = UP, push = 0.1 }, LA = { a = ahead(10, 0.42), b = UP, push = 0.1 }, RL = { x = 64 }, LL = { x = -32 } }),
		key(0.34, QO, FLY, { T = { yaw = 0, lean = -12, y = 0.55, z = -0.3 }, H = { x = -8 }, RA = { a = V(0.22, -0.1, -0.97), b = UP, push = 0.12 }, LA = { a = V(-0.22, -0.1, -0.97), b = UP, push = 0.12 }, RL = { x = 106 }, LL = { x = -26 } }),
		key(0.42, SIO, FLY, { T = { yaw = 0, lean = -10, y = 0.5, z = -0.28 }, H = { x = -6 }, RA = { a = V(0.24, -0.14, -0.96), b = UP, push = 0.1 }, LA = { a = V(-0.24, -0.14, -0.96), b = UP, push = 0.1 }, RL = { x = 100 }, LL = { x = -24 } }),
		key(0.52, QO, FLY, { T = { yaw = 4, lean = -16, y = 0.25, z = 0 }, H = { x = 4 }, RA = { a = V(0.82, -0.25, 0.5), b = UP, push = 0 }, LA = { a = V(-0.82, -0.25, 0.5), b = UP, push = 0 }, RL = { x = 36 }, LL = { x = 8 } }),
		key(0.62, nil, REED),
	} }
end

----- Pass 13i: aerial chains -----
-- THE FALL (F in the air on a body the storm holds): both fists locked together and swung up over the head, the back
-- arched and the knees tucked; then hammered down onto them (contact 0.2 s: MartialKit `aerial.fall`) with the body
-- pitched in after the blow, and you come down after them onto one knee, the fists to the ground; then up into the
-- Bent Reed's carriage. The Controller carries the root down the air to the ground beside them.
do
	local LOCK_UP = { a = V(0.12, 0.72, 0.68), b = V(0, -0.68, 0.72) }
	local LOCK_UP_L = { a = V(-0.12, 0.72, 0.68), b = V(0, -0.68, 0.72) }
	S.AirHammer = { priority = "Action2", overlap = OV, settle = true, plant = false, keys = {
		key(0, XO, REED),
		key(0.1, SIO, REED, { T = { yaw = 2, lean = -22, y = 0.4, z = 0.1 }, H = { y = 0, x = 16 }, RA = LOCK_UP, LA = LOCK_UP_L, RL = { x = 72 }, LL = { x = 52 } }),
		key(0.14, XI, REED, { T = { yaw = 2, lean = -26, y = 0.45, z = 0.12 }, H = { y = 0, x = 20 }, RA = { a = V(0.12, 0.64, 0.76), b = V(0, -0.76, 0.64) }, LA = { a = V(-0.12, 0.64, 0.76), b = V(0, -0.76, 0.64) }, RL = { x = 74 }, LL = { x = 54 } }),
		key(0.2, QO, REED, { T = { yaw = 2, lean = 48, y = 0.1, z = -0.3 }, H = { y = 0, x = -30 }, RA = { a = V(0.14, -0.62, -0.77), b = UP, push = 0.3 }, LA = { a = V(-0.14, -0.62, -0.77), b = UP, push = 0.3 }, RL = { x = 40 }, LL = { x = 22 } }),
		key(0.34, QO, REED, { T = { yaw = 4, lean = 32, y = -1.1, z = -0.2 }, H = { y = -6, x = -16 }, RA = { a = V(0.22, -0.9, -0.38), b = UP, push = 0.1 }, LA = { a = V(-0.22, -0.9, -0.38), b = UP, push = 0.1 }, RL = { x = 72 }, LL = { x = -42 } }),
		key(0.46, SIO, REED, { T = { yaw = 6, lean = 28, y = -1.0, z = -0.15 }, H = { y = -10, x = -8 }, RA = { a = V(0.3, -0.88, -0.37), b = UP }, LA = { a = V(-0.26, -0.88, -0.4), b = UP }, RL = { x = 68 }, LL = { x = -38 } }),
		key(0.62, nil, REED),
	} }
end

----- Pass 13j: Brother Kael, the Unbent -----
-- Oswy's student who turned the art white (bible 21.1). He stands as his name says: tall, the back straight as a rod, the
-- chin level, the left shoulder forward and the lead arm held out straight at you, open, the rear hand open low by the
-- hip; quite still, and he doesn't blink. Every blow is the shortest line to the face. THE WHITE HAND, the Choir's
-- stroke: the palm laid flat over your face and drawn down it, the way they draw a face off the living.
do
	local UNBENT = { T = { yaw = -12, lean = -2, y = 0.08 }, H = { y = 12, x = 0 }, LA = { a = V(-0.06, -0.22, -0.97), b = UP }, RA = { a = V(0.42, -0.84, -0.34), b = UP }, RL = { x = -6 }, LL = { x = 10 } }
	local OVK = { H = { lag = 0.03, w = 0.3 } } -- (his head hardly trails: he watches you, not the blow)
	S.KaelStance = { priority = "Idle", loop = true, keys = {
		key(0, SIO, UNBENT),
		key(2, SIO, UNBENT, { T = { yaw = -12, lean = -2, y = 0.11 } }),
		key(4, nil, UNBENT),
	} }
	-- the lead palm: no wind-up, a hair drawn and then straight down the line it was already on
	S.KaelPalm1 = { priority = "Action", overlap = OVK, settle = true, keys = {
		key(0, QO, UNBENT),
		key(0.06, XO, UNBENT, { T = { yaw = -8, lean = -3, y = 0.05 }, LA = { a = V(-0.08, -0.2, -0.97), b = UP, push = -0.12 } }),
		key(0.12, QO, UNBENT, { T = { yaw = -22, lean = 5, y = 0, z = -0.15 }, H = { y = 22 }, LA = { a = ahead(-22, 0.1), b = UP, push = 0.38 }, RL = { x = -10 }, LL = { x = 16 } }),
		key(0.2, SIO, UNBENT, { T = { yaw = -20, lean = 4, y = 0.02, z = -0.12 }, H = { y = 20 }, LA = { a = ahead(-20, 0.08), b = UP, push = 0.3 }, RL = { x = -10 }, LL = { x = 16 } }),
		key(0.45, nil, UNBENT),
	} }
	-- the rear palm: the hip turns it through, the whole body behind the heel of the hand
	S.KaelPalm2 = { priority = "Action", overlap = OVK, settle = true, keys = {
		key(0, QO, UNBENT),
		key(0.1, XI, UNBENT, { T = { yaw = -26, lean = -2, y = -0.05 }, H = { y = 26 }, RA = { a = V(0.5, -0.5, 0.7), b = UP }, LA = { a = V(-0.2, -0.3, -0.93), b = UP } }),
		key(0.2, QO, UNBENT, { T = { yaw = 22, lean = 9, y = -0.12, z = -0.3 }, H = { y = -20 }, RA = { a = ahead(22, 0.12), b = UP, push = 0.42 }, LA = { a = V(-0.45, -0.6, 0.62), b = UP }, RL = { x = -22 }, LL = { x = 24 } }),
		key(0.3, SIO, UNBENT, { T = { yaw = 20, lean = 8, y = -0.1, z = -0.26 }, H = { y = -18 }, RA = { a = ahead(20, 0.1), b = UP, push = 0.34 }, LA = { a = V(-0.45, -0.6, 0.62), b = UP }, RL = { x = -20 }, LL = { x = 22 } }),
		key(0.6, nil, UNBENT),
	} }
	-- THE WHITE HAND: reached out slow, laid flat over the face (0.24), pressed, and drawn down it to the breastbone (0.72)
	S.KaelSmear = { priority = "Action2", overlap = OVK, settle = true, keys = {
		key(0, QO, UNBENT),
		key(0.14, SIO, UNBENT, { T = { yaw = 6, lean = 4, y = 0 }, H = { y = -4, x = -4 }, RA = { a = ahead(6, 0.35), b = UP, push = 0.1 }, LA = { a = V(-0.3, -0.6, -0.74), b = UP } }),
		key(0.24, QO, UNBENT, { T = { yaw = 14, lean = 10, z = -0.25 }, H = { y = -12, x = -8 }, RA = { a = ahead(14, 0.28), b = UP, push = 0.4 }, LA = { a = V(-0.4, -0.7, -0.6), b = UP }, RL = { x = -14 }, LL = { x = 20 } }),
		key(0.42, LIN, UNBENT, { T = { yaw = 14, lean = 11, z = -0.27 }, H = { y = -12, x = -10 }, RA = { a = ahead(14, 0.26), b = UP, push = 0.44 }, LA = { a = V(-0.4, -0.7, -0.6), b = UP }, RL = { x = -14 }, LL = { x = 20 } }),
		key(0.72, QI, UNBENT, { T = { yaw = 12, lean = 18, y = -0.2, z = -0.22 }, H = { y = -10, x = -16 }, RA = { a = ahead(12, -0.45), b = UP, push = 0.32 }, LA = { a = V(-0.4, -0.72, -0.57), b = UP }, RL = { x = -16 }, LL = { x = 22 } }),
		key(0.82, SIO, UNBENT, { T = { yaw = 12, lean = 17, y = -0.2, z = -0.2 }, H = { y = -10, x = -14 }, RA = { a = ahead(12, -0.5), b = UP, push = 0.26 }, LA = { a = V(-0.4, -0.72, -0.57), b = UP }, RL = { x = -16 }, LL = { x = 22 } }),
		key(1.1, nil, UNBENT),
	} }
	-- his guard: the lead palm sweeps your blow aside across his body (0.1) and the rear one is laid flat on your chest (0.24)
	S.KaelTurn = { priority = "Action2", overlap = OVK, settle = true, keys = {
		key(0, XO, UNBENT),
		key(0.1, QO, UNBENT, { T = { yaw = 8, lean = -4 }, H = { y = -8 }, LA = { a = ahead(36, 0.05), b = UP } }),
		key(0.24, QO, UNBENT, { T = { yaw = 16, lean = 6, z = -0.2 }, H = { y = -14 }, RA = { a = ahead(16, -0.1), b = UP, push = 0.34 }, LA = { a = ahead(40, -0.05), b = UP }, RL = { x = -12 }, LL = { x = 16 } }),
		key(0.5, nil, UNBENT),
	} }
	-- out of reach: a glide back on the balls of the feet, the guard never moving
	S.KaelStep = { priority = "Action", overlap = OVK, settle = true, keys = {
		key(0, XO, UNBENT),
		key(0.12, SIO, UNBENT, { T = { yaw = -12, lean = -6, y = -0.18 }, RL = { x = -24 }, LL = { x = 18 } }),
		key(0.3, SIO, UNBENT, { T = { yaw = -12, lean = -3, y = -0.08 }, RL = { x = -8 }, LL = { x = 12 } }),
		key(0.45, nil, UNBENT),
	} }
end

----- (pass 19c) the folk's fidgets: one-shots laid over a standing idle now and then (Townsfolk), so nobody stands
-- like a post - a glance round, a scratch, a stretch, a shift of weight, cold hands rubbed, a look at the sky, a neck
-- rolled. Each starts and ends at the plain stand; the idle under it takes over again as it fades.
do
	local STAND = { T = {}, H = {}, RA = { a = V(0.12, -0.97, -0.18) }, LA = { a = V(-0.12, -0.97, -0.18) }, RL = {}, LL = {} }
	local function fidget(keys)
		return { priority = "Action", overlap = OV, settle = true, keys = keys }
	end
	S.FolkFidgetLook = fidget({
		key(0, SIO, STAND),
		key(0.55, SIO, STAND, { T = { yaw = 7 }, H = { y = 34, x = -2 } }),
		key(1.35, SIO, STAND, { T = { yaw = 7 }, H = { y = 29, x = 1 } }),
		key(1.95, SIO, STAND, { T = { yaw = -6 }, H = { y = -31, x = -3 } }),
		key(2.7, SIO, STAND, { T = { yaw = -6 }, H = { y = -26, x = 0 } }),
		key(3.3, nil, STAND),
	})
	local scratchAt = { T = { roll = -3 }, H = { x = 9, y = -7 }, RA = { a = V(-0.22, 0.84, 0.5), b = V(-1, 0, 0) } }
	S.FolkFidgetScratch = fidget({
		key(0, QO, STAND),
		key(0.45, SIO, STAND, scratchAt),
		key(0.62, SIO, STAND, with(scratchAt, { RA = { a = V(-0.3, 0.8, 0.52), b = V(-1, 0, 0) } })),
		key(0.8, SIO, STAND, scratchAt),
		key(0.98, SIO, STAND, with(scratchAt, { RA = { a = V(-0.3, 0.8, 0.52), b = V(-1, 0, 0) } })),
		key(1.16, SIO, STAND, scratchAt),
		key(1.75, nil, STAND),
	})
	local up = { T = { lean = -9, y = 0.07 }, H = { x = -15 }, RA = { a = V(0.3, 0.94, 0.14) }, LA = { a = V(-0.3, 0.94, 0.14) }, RL = { x = -2 }, LL = { x = -2 } }
	S.FolkFidgetStretch = fidget({
		key(0, QO, STAND),
		key(0.75, SIO, STAND, up),
		key(1.5, SIO, STAND, with(up, { T = { lean = -12, y = 0.08 }, H = { x = -18 } })),
		key(2.35, nil, STAND),
	})
	local hip = { T = { roll = 5, y = -0.04, yaw = -4 }, H = { y = 8, x = 2 }, RA = { a = V(0.62, -0.62, 0.12), b = V(0, 0, 1) }, RL = { x = 3 }, LL = { x = -7 } }
	S.FolkFidgetShift = fidget({
		key(0, SIO, STAND),
		key(0.6, SIO, STAND, hip),
		key(2.1, SIO, STAND, with(hip, { H = { y = 3, x = 0 } })),
		key(2.8, nil, STAND),
	})
	local cold = { T = { lean = 6 }, H = { x = 10 }, RA = { a = V(-0.08, -0.48, -0.87) }, LA = { a = V(0.08, -0.48, -0.87) } }
	local cold2 = with(cold, { RA = { a = V(-0.16, -0.44, -0.88) }, LA = { a = V(0.16, -0.52, -0.84) } })
	S.FolkFidgetRub = fidget({
		key(0, QO, STAND),
		key(0.4, SIO, STAND, cold),
		key(0.58, SIO, STAND, cold2),
		key(0.76, SIO, STAND, cold),
		key(0.94, SIO, STAND, cold2),
		key(1.12, SIO, STAND, cold),
		key(1.3, SIO, STAND, cold2),
		key(1.9, nil, STAND),
	})
	local sky = { T = { lean = -4 }, H = { x = -28, y = 6 }, RA = { a = V(0.05, 0.6, -0.8), b = V(0, 1, 0) } }
	S.FolkFidgetSky = fidget({
		key(0, SIO, STAND),
		key(0.6, SIO, STAND, sky),
		key(2.0, SIO, STAND, with(sky, { H = { x = -24, y = -8 } })),
		key(2.7, nil, STAND),
	})
	S.FolkFidgetNeck = fidget({
		key(0, SIO, STAND),
		key(0.35, SIO, STAND, { T = { y = 0.05 }, H = { x = 12, y = 10 } }),
		key(0.75, SIO, STAND, { T = { y = 0.05 }, H = { x = -4, y = 20 } }),
		key(1.15, SIO, STAND, { T = { y = 0.03 }, H = { x = -12, y = 0 } }),
		key(1.55, SIO, STAND, { T = { y = 0.02 }, H = { x = -4, y = -20 } }),
		key(1.95, SIO, STAND, { H = { x = 10, y = -10 } }),
		key(2.4, nil, STAND),
	})
end

----- (pass 20a) the body in motion, remade, each move handing over to the next: a slide is a drop, a glide on the hip
-- and a way out (up into the run, down into the crouch, or a leap that keeps the slide's speed); a jump takes off the
-- way you were going (from a stand on both feet, out of a run off one); a fall lands as hard and as fast as it came
-- down; Rootspring winds down into its coil before it holds there. (The crouch's way down and up moves only the torso,
-- head and arms, so the legs under it keep walking.)
do
	local slideLow = { T = { lean = -24, yaw = 16, roll = -8, y = -1.55 }, H = { x = 22, y = -14 }, RA = { a = V(0.82, -0.25, 0.5), b = V(0.25, 0.5, 0.85) }, LA = { a = V(-0.55, -0.82, 0.15), b = V(0, 0, -1) }, RL = { x = 70, z = 4 }, LL = { x = 50, z = -12 } }
	local runReady = { T = { lean = 14, y = -0.15 }, H = { x = -4 }, RA = { a = V(0.3, -0.55, -0.78) }, LA = { a = V(-0.3, -0.6, 0.74) }, RL = { x = -18 }, LL = { x = 32 } }
	local prowl = { ground = true, T = { lean = 26, yaw = -10 }, H = { x = -18, y = 8 }, RA = { a = V(0.42, -0.86, 0.28), b = V(0.1, 0.2, -0.97) }, LA = { a = V(-0.35, -0.6, -0.72) }, RL = { x = 72, z = 2 }, LL = { x = -16, z = -2 } }
	local airborne = { T = { lean = 6 }, H = { x = 6 }, RA = { a = V(0.7, 0.35, -0.62) }, LA = { a = V(-0.7, 0.4, -0.6) }, RL = { x = 26 }, LL = { x = 12 } }

	-- the slide: out of the run the lead leg kicks out, the body drops back onto the hip, the hand reaches down
	S.SlideEnter = { priority = "Action3", overlap = OV, settle = false, keys = {
		key(0, QO, runReady),
		key(0.09, QI, { T = { lean = -6, yaw = 8, roll = -4, y = -0.7 }, H = { x = 14, y = -8 }, RA = { a = V(0.7, -0.1, 0.7) }, LA = { a = V(-0.45, -0.85, 0.25) }, RL = { x = 62, z = 2 }, LL = { x = 30, z = -6 } }),
		key(0.2, nil, slideLow),
	} }
	-- held on the hip: the ground chattering up the legs, the trailing hand skimming it
	S.SlideLoop = { priority = "Action3", loop = true, overlap = OV, noise = { RL = { amp = 1.2, freq = 9 }, LL = { amp = 1.4, freq = 8 }, LA = { amp = 2.5, freq = 7 }, T = { amp = 0.6, freq = 6, axes = { 1, 0, 1 } } }, keys = {
		key(0, SIO, slideLow),
		key(0.6, SIO, slideLow, { T = { lean = -27, yaw = 14, roll = -10, y = -1.6 }, H = { x = 18, y = -10 }, RA = { a = V(0.85, -0.15, 0.48), b = V(0.25, 0.5, 0.85) }, RL = { x = 72, z = 4 } }),
		key(1.2, nil, slideLow),
	} }
	-- up off the tucked leg, the next stride already going
	S.SlideRise = { priority = "Action3", overlap = OV, settle = false, keys = {
		key(0, QO, slideLow),
		key(0.14, SIO, { T = { lean = 24, y = -0.95 }, H = { x = 6 }, RA = { a = V(0.4, -0.55, -0.74), b = V(0, 0.5, -0.85) }, LA = { a = V(-0.4, -0.5, 0.77) }, RL = { x = 22 }, LL = { x = 70 } }),
		key(0.34, nil, runReady),
	} }
	-- or rolled forward off the hip into the crouch, still going
	S.SlideCrouch = { priority = "Action3", overlap = OV, settle = false, keys = {
		key(0, QO, slideLow),
		key(0.18, SIO, { ground = true, T = { lean = 8, yaw = 2 }, H = { x = -6 }, RA = { a = V(0.55, -0.7, 0.2) }, LA = { a = V(-0.4, -0.75, -0.5) }, RL = { x = 64, z = 2 }, LL = { x = 6 } }),
		key(0.38, nil, prowl),
	} }
	-- or the leap out of it: driven off the trailing leg, the lead knee up, one arm thrown on and the other back, a
	-- hurdler's split over the ground, gathered to land
	S.SlideLeap = { priority = "Action3", overlap = OV, keys = {
		key(0, XO, slideLow),
		key(0.08, QO, { T = { lean = 16, y = -0.4 }, H = { x = -12 }, RA = { a = V(0.25, 0.55, -0.8) }, LA = { a = V(-0.45, -0.3, 0.84) }, RL = { x = 74 }, LL = { x = -38 } }),
		key(0.24, SIO, { T = { lean = 22, y = 0.15, roll = 3 }, H = { x = -14 }, RA = { a = V(0.3, 0.6, -0.74) }, LA = { a = V(-0.6, -0.15, 0.78) }, RL = { x = 84 }, LL = { x = -50 } }),
		key(0.48, SIO, { T = { lean = 10, y = 0.1 }, H = { x = -4 }, RA = { a = V(0.7, 0.25, -0.66) }, LA = { a = V(-0.7, 0.2, -0.68) }, RL = { x = 52 }, LL = { x = 14 } }),
		key(0.72, nil, { T = { lean = 12 }, H = {}, RA = { a = V(0.5, -0.25, -0.83) }, LA = { a = V(-0.5, -0.2, -0.84) }, RL = { x = 34 }, LL = { x = 18 } }),
	} }

	-- a jump from a stand: both feet, the arms swung up through it, the knees gathered at the top
	S.JumpStand = { priority = "Movement", overlap = OV, keys = {
		key(0, XO, { T = { lean = -2, y = 0.12 }, H = { x = -8 }, RA = { a = V(0.28, 0.88, -0.38) }, LA = { a = V(-0.28, 0.88, -0.38) }, RL = { x = -6 }, LL = { x = -4 } }),
		key(0.2, SIO, { T = { lean = 6, y = 0.1 }, H = { x = 2 }, RA = { a = V(0.6, 0.45, -0.66) }, LA = { a = V(-0.6, 0.45, -0.66) }, RL = { x = 46 }, LL = { x = 38 } }),
		key(0.42, SIO, { T = { lean = 8, y = 0.08 }, H = { x = 4 }, RA = { a = V(0.62, 0.15, -0.77) }, LA = { a = V(-0.62, 0.15, -0.77) }, RL = { x = 52 }, LL = { x = 44 } }),
		key(0.6, nil, airborne),
	} }
	-- out of a run: off one foot, the other knee driven up and the opposite arm with it, a stride through the air
	S.JumpRun = { priority = "Movement", overlap = OV, keys = {
		key(0, XO, { T = { lean = 10, y = 0.1 }, H = { x = -6 }, RA = { a = V(0.25, 0.5, -0.83) }, LA = { a = V(-0.32, -0.5, 0.8) }, RL = { x = 72 }, LL = { x = -32 } }),
		key(0.22, SIO, { T = { lean = 12, y = 0.12 }, H = { x = -4 }, RA = { a = V(0.42, 0.42, -0.8) }, LA = { a = V(-0.58, -0.05, 0.81) }, RL = { x = 80 }, LL = { x = -42 } }),
		key(0.46, SIO, { T = { lean = 7 }, H = { x = 2 }, RA = { a = V(0.62, 0.15, -0.77) }, LA = { a = V(-0.6, 0.2, -0.77) }, RL = { x = 48 }, LL = { x = 22 } }),
		key(0.62, nil, airborne),
	} }
	S.JumpRunB = { mirror = "JumpRun", priority = "Movement" }

	-- falling: the arms out wide for balance and working, the legs pedalling a little
	local fallA = { T = { lean = 8 }, H = { x = 10 }, RA = { a = V(0.8, 0.5, -0.33) }, LA = { a = V(-0.78, 0.56, -0.28) }, RL = { x = 24 }, LL = { x = -8 } }
	S.Fall = { priority = "Movement", loop = true, overlap = OV, noise = { RA = { amp = 4, freq = 1.3 }, LA = { amp = 4, freq = 1.5 }, H = { amp = 1.5, freq = 0.8 } }, keys = {
		key(0, SIO, fallA),
		key(0.7, SIO, fallA, { T = { lean = 10, roll = 2 }, RA = { a = V(0.76, 0.32, -0.56) }, LA = { a = V(-0.82, 0.42, -0.4) }, RL = { x = -4 }, LL = { x = 22 } }),
		key(1.4, nil, fallA),
	} }

	-- the landings: a hop is a dip of the knees; down out of a run, a step that takes it and runs on; a long drop, low
	-- with a hand to the ground; a long fast fall, over a shoulder and up running
	S.LandSoft = { priority = "Action", overlap = OV, keys = {
		key(0, XO, { ground = true, T = { lean = 10 }, H = { x = -4 }, RA = { a = V(0.3, -0.85, -0.42) }, LA = { a = V(-0.3, -0.85, -0.42) }, RL = { x = 26 }, LL = { x = 16 } }),
		key(0.3, nil, REST),
	} }
	S.LandRun = { priority = "Action", overlap = OV, settle = false, keys = {
		key(0, XO, { ground = true, T = { lean = 20 }, H = { x = -8 }, RA = { a = V(0.35, -0.45, -0.82) }, LA = { a = V(-0.38, -0.4, 0.84) }, RL = { x = 44 }, LL = { x = -22 } }),
		key(0.3, nil, runReady),
	} }
	S.Land = { priority = "Action", overlap = OV, keys = {
		key(0, XO, { ground = true, T = { lean = 34 }, H = { x = -20 }, RA = { a = V(0.25, -0.92, -0.3), b = V(0, 0, -1) }, LA = { a = V(-0.7, -0.1, 0.7) }, RL = { x = 96 }, LL = { x = -44 } }),
		key(0.16, SIO, { ground = true, T = { lean = 38 }, H = { x = -12 }, RA = { a = V(0.22, -0.94, -0.26), b = V(0, 0, -1) }, LA = { a = V(-0.72, -0.15, 0.68) }, RL = { x = 100 }, LL = { x = -46 } }),
		key(0.58, nil, REST),
	} }
	local ball = { H = { x = 40 }, RA = { a = V(0.3, -0.5, -0.81), b = V(0, 0, -1) }, LA = { a = V(-0.3, -0.5, -0.81), b = V(0, 0, -1) }, RL = { x = 100 }, LL = { x = 92 } }
	S.LandRoll = { priority = "Action3", human = false, keys = {
		key(0, QO, ball, { T = { lean = 40, y = -1 } }),
		key(0.14, LIN, ball, { T = { lean = 130, y = -1.7, roll = 6 } }),
		key(0.28, LIN, ball, { T = { lean = 230, y = -1.8, roll = 6 } }),
		key(0.42, QO, ball, { T = { lean = 320, y = -1.2 }, RL = { x = 70 }, LL = { x = 30 } }),
		key(0.62, nil, runReady, { T = { lean = 374, y = -0.15 } }),
	} }

	-- Rootspring's wind: from the stand down into the coil, the briars biting deeper as it's held (SpringCharge then
	-- holds there); and the launch out of it: everything flung straight up at once, then the body streamlined, a knee
	-- up, gathered at the top
	S.SpringWind = { priority = "Action", overlap = OV, settle = false, keys = {
		key(0, SIO, REST),
		key(0.22, QO, { ground = true, T = { lean = 18, yaw = -4 }, H = { x = -12 }, RA = { a = V(0.35, -0.8, -0.48) }, LA = { a = V(-0.4, -0.55, 0.73) }, RL = { x = 46 }, LL = { x = 6 } }),
		key(0.6, SIO, { ground = true, T = { lean = 34, yaw = -8 }, H = { x = -22 }, RA = { a = V(0.2, -0.85, -0.5), b = V(0, 0, -1) }, LA = { a = V(-0.48, 0.15, 0.86), b = V(0, 1, 0) }, RL = { x = 66 }, LL = { x = 14 } }),
		key(0.75, nil, wound),
	} }
	S.SpringLaunch = { priority = "Action2", overlap = OV, keys = {
		key(0, XO, wound),
		key(0.06, QO, { T = { lean = -16, y = 0.45 }, H = { x = 26 }, RA = { a = V(0.18, 0.97, 0.15), b = V(0, 0, 1) }, LA = { a = V(-0.18, 0.97, 0.15), b = V(0, 0, 1) }, RL = { x = -12 }, LL = { x = -6 } }),
		key(0.26, SIO, { T = { lean = -4, y = 0.3 }, H = { x = 10 }, RA = { a = V(0.25, 0.92, -0.3) }, LA = { a = V(-0.25, 0.92, -0.3) }, RL = { x = 58 }, LL = { x = -6 } }),
		key(0.5, SIO, { T = { lean = 6, y = 0.1 }, H = { x = 2 }, RA = { a = V(0.66, 0.35, -0.66) }, LA = { a = V(-0.66, 0.35, -0.66) }, RL = { x = 48 }, LL = { x = 30 } }),
		key(0.72, nil, airborne),
	} }

	-- the crouch: a dip of the shoulders down into it, and up out of it (the legs are the Sneak loop's, or the walk's)
	S.CrouchDown = { priority = "Action", overlap = OV, settle = false, keys = {
		key(0, QO, { T = {}, H = {}, RA = REST.RA, LA = REST.LA }),
		key(0.12, SIO, { T = { lean = 30, yaw = -6, y = -0.45 }, H = { x = -12, y = 4 }, RA = { a = V(0.4, -0.88, 0.1) }, LA = { a = V(-0.35, -0.75, -0.55) } }),
		key(0.26, nil, { T = { lean = 26, yaw = -10, y = -0.3 }, H = { x = -18, y = 8 }, RA = prowl.RA, LA = prowl.LA }),
	} }
	S.CrouchUp = { priority = "Action", overlap = OV, keys = {
		key(0, QO, { T = { lean = 26, yaw = -10, y = -0.3 }, H = { x = -18, y = 8 }, RA = prowl.RA, LA = prowl.LA }),
		key(0.26, nil, { T = {}, H = {}, RA = REST.RA, LA = REST.LA }),
	} }
end

----- (pass 20b) Thornstride as the bible has it (12.6, Prototype's way): the body turned onto the wall, the wall its
-- floor, a sprint up it (or along it, or down it); onto it with a knee driven in and the hands reaching; over the lip
-- with both hands pressed on the top and the knees drawn through; off it in a kick, the back arched, gathered to fall
do
	local runReady = { T = { lean = 14, y = -0.15 }, H = { x = -4 }, RA = { a = V(0.3, -0.55, -0.78) }, LA = { a = V(-0.3, -0.6, 0.74) }, RL = { x = -18 }, LL = { x = 32 } }
	local airborne = { T = { lean = 6 }, H = { x = 6 }, RA = { a = V(0.7, 0.35, -0.62) }, LA = { a = V(-0.7, 0.4, -0.6) }, RL = { x = 26 }, LL = { x = 12 } }
	local stepA = { T = { lean = 16, y = 0.05 }, H = { x = -14 }, RA = { a = V(0.22, -0.55, 0.8) }, LA = { a = V(-0.25, -0.05, -0.97) }, RL = { x = 62 }, LL = { x = -40 } }
	local passA = { T = { lean = 14, y = 0.2 }, H = { x = -12 }, RA = { a = V(0.22, -0.8, 0.55) }, LA = { a = V(-0.22, -0.5, -0.84) }, RL = { x = 18 }, LL = { x = 4 } }
	local stepB = { T = { lean = 16, y = 0.05 }, H = { x = -14 }, RA = { a = V(0.25, -0.05, -0.97) }, LA = { a = V(-0.22, -0.55, 0.8) }, RL = { x = -40 }, LL = { x = 62 } }
	local passB = { T = { lean = 14, y = 0.2 }, H = { x = -12 }, RA = { a = V(0.22, -0.5, -0.84) }, LA = { a = V(-0.22, -0.8, 0.55) }, RL = { x = 4 }, LL = { x = 18 } }
	S.WallRun = { priority = "Action2", loop = true, overlap = OV, keys = {
		key(0, SIO, stepA),
		key(0.14, SIO, passA),
		key(0.28, SIO, stepB),
		key(0.42, SIO, passB),
		key(0.56, nil, stepA),
	} }
	S.WallMount = { priority = "Action2", overlap = OV, settle = false, keys = {
		key(0, XO, { T = { lean = 30, y = -0.3 }, H = { x = -20 }, RA = { a = V(0.3, 0.55, -0.78) }, LA = { a = V(-0.3, 0.3, -0.9) }, RL = { x = 80 }, LL = { x = -20 } }),
		key(0.22, nil, stepA),
	} }
	S.WallCrest = { priority = "Action2", overlap = OV, keys = {
		key(0, XO, { T = { lean = 45, y = 0.2 }, H = { x = -24 }, RA = { a = V(0.3, -0.75, -0.6) }, LA = { a = V(-0.3, -0.75, -0.6) }, RL = { x = 70 }, LL = { x = 50 } }),
		key(0.2, SIO, { T = { lean = 30, y = 0.3 }, H = { x = -10 }, RA = { a = V(0.35, -0.85, 0.4) }, LA = { a = V(-0.35, -0.85, 0.4) }, RL = { x = 96 }, LL = { x = 84 } }),
		key(0.5, nil, runReady),
	} }
	S.WallKick = { priority = "Action2", overlap = OV, keys = {
		key(0, XO, { T = { lean = -26, y = 0.2 }, H = { x = 20 }, RA = { a = V(0.75, 0.6, 0.25) }, LA = { a = V(-0.75, 0.6, 0.25) }, RL = { x = -14 }, LL = { x = 4 } }),
		key(0.22, SIO, { T = { lean = -10, y = 0.15 }, H = { x = 10 }, RA = { a = V(0.85, 0.3, -0.4) }, LA = { a = V(-0.85, 0.3, -0.4) }, RL = { x = 40 }, LL = { x = 24 } }),
		key(0.55, nil, airborne),
	} }
end

----- (pass 19e) the feast talks: what the seated guests do between their cups, laid over FolkSit / FolkSitDrink (the
-- torso, the head and the arms only, so they stay sat): a word with the hands, a laugh thrown back and a fist on the
-- board, a turn to the neighbour, a cup raised and drunk
do
	local seat = { T = { lean = 6 }, H = { x = -6 }, RA = { a = V(0.25, -0.7, -0.65) }, LA = { a = V(-0.25, -0.7, -0.65) } }
	local function gesture(keys)
		return { priority = "Action2", overlap = OV, settle = true, keys = keys }
	end
	S.SeatTalk = gesture({
		key(0, SIO, seat),
		key(0.35, SIO, seat, { T = { lean = 9, yaw = 6 }, H = { x = -4, y = 10 }, RA = { a = V(0.38, -0.12, -0.92), b = V(0, 1, 0) } }),
		key(0.8, SIO, seat, { T = { lean = 10, yaw = 8 }, H = { x = -1, y = 12 }, RA = { a = V(0.5, 0.02, -0.86), b = V(0, 1, 0) } }),
		key(1.25, SIO, seat, { T = { lean = 9, yaw = 6 }, H = { x = -6, y = 10 }, RA = { a = V(0.32, -0.2, -0.92), b = V(0.4, 1, 0) } }),
		key(1.7, SIO, seat, { T = { lean = 8, yaw = 4 }, H = { x = -2, y = 8 }, RA = { a = V(0.44, -0.05, -0.89), b = V(0, 1, 0) } }),
		key(2.2, nil, seat),
	})
	S.SeatLaugh = gesture({
		key(0, SIO, seat),
		key(0.3, QO, seat, { T = { lean = -9 }, H = { x = -16 }, RA = { a = V(0.15, -0.65, -0.5) }, LA = { a = V(-0.2, -0.6, -0.55) } }),
		key(0.6, SIO, seat, { T = { lean = -6 }, H = { x = -12 } }),
		key(0.95, XO, seat, { T = { lean = 14 }, H = { x = 4 }, RA = { a = V(0.22, -0.85, -0.48) } }),
		key(1.8, nil, seat),
	})
	S.SeatTurn = gesture({
		key(0, SIO, seat),
		key(0.5, SIO, seat, { T = { lean = 4, yaw = 18 }, H = { x = -4, y = 26 }, LA = { a = V(-0.1, -0.35, -0.93), b = V(0, 1, 0) } }),
		key(1.3, SIO, seat, { T = { lean = 5, yaw = 20 }, H = { x = -2, y = 30 }, LA = { a = V(-0.02, -0.25, -0.97), b = V(0, 1, 0) } }),
		key(2.1, SIO, seat, { T = { lean = 4, yaw = 16 }, H = { x = -6, y = 24 } }),
		key(2.6, nil, seat),
	})
	S.SeatToast = gesture({
		key(0, SIO, seat),
		key(0.4, QO, seat, { T = { lean = 0 }, H = { x = -12 }, RA = { a = V(0.25, 0.6, -0.76) } }),
		key(0.85, SIO, seat, { T = { lean = -2 }, H = { x = -10 }, RA = { a = V(0.22, 0.66, -0.72) } }),
		key(1.3, SIO, seat, { T = { lean = -6 }, H = { x = -22 }, RA = { a = V(-0.1, 0.4, -0.91) } }),
		key(2.0, nil, seat),
	})
end

----- Pass 24a: Brawling -----
-- The user: the very first fists have "only two moves, punching left and right ... a simple animation". What bare
-- hands do before the Hand's road (Rootfist is the Hand's alone): a loose square stance, the left side a touch
-- forward and both fists out before the chin (R6 has no elbows: the arms angle down and in); a left jab straight down
-- the line, a right cross off the back foot with the hips turned through; the guard is both forearms crossed up
-- in front of the face. Their moments are MartialKit's `brawl` (PunchL windup 0.09, PunchR 0.12).
do
	local BRAWL = { T = { yaw = -12, lean = 7, y = -0.3 }, H = { y = 10, x = -6 }, RA = { a = V(-0.32, -0.55, -0.77).Unit, b = UP }, LA = { a = V(-0.05, -0.45, -0.89).Unit, b = UP }, RL = { x = -12 }, LL = { x = 14 } }
	local function blow(keys)
		return { priority = "Action2", overlap = { H = { lag = 0.045, w = 0.5 } }, stagger = { H = 0.03 }, settle = true, plant = true, keys = keys }
	end
	S.BrawlStance = { priority = "Idle", loop = true, noise = { RA = { amp = 1.6, freq = 0.45 }, LA = { amp = 1.6, freq = 0.4 }, H = { amp = 0.8, freq = 0.3 } }, keys = {
		key(0, SIO, BRAWL),
		key(1.2, SIO, BRAWL, { T = { yaw = -10, lean = 8, y = -0.36 }, RA = { a = V(-0.3, -0.5, -0.8).Unit, b = UP }, LA = { a = V(-0.04, -0.4, -0.92).Unit, b = UP } }),
		key(2.4, nil, BRAWL),
	} }
	-- the same two fists over a walk or a run (the shoulders only: the legs are the walk's)
	local ARMS = { RA = BRAWL.RA, LA = BRAWL.LA }
	S.BrawlArms = { priority = "Action", loop = true, keys = {
		key(0, SIO, ARMS),
		key(1.2, SIO, ARMS, { RA = { a = V(-0.3, -0.5, -0.8).Unit, b = UP }, LA = { a = V(-0.04, -0.4, -0.92).Unit, b = UP } }),
		key(2.4, nil, ARMS),
	} }
	-- the guard: chin down, both forearms crossed up before the face
	local GUARD = { T = { yaw = -4, lean = 10, y = -0.4 }, H = { y = 4, x = -12 }, RA = { a = V(-0.6, 0.22, -0.77).Unit, b = UP }, LA = { a = V(0.58, 0.28, -0.76).Unit, b = UP }, RL = { x = -12 }, LL = { x = 14 } }
	S.BrawlGuard = { priority = "Action", loop = true, keys = {
		key(0, SIO, GUARD),
		key(1, SIO, GUARD, { T = { yaw = -4, lean = 11, y = -0.43 } }),
		key(2, nil, GUARD),
	} }
	-- the left: a short load, the lead shoulder turned in, the fist straight down the line and back to the chin
	S.PunchL = blow({
		key(0, QO, BRAWL),
		key(0.045, QI, BRAWL, { T = { yaw = -8, lean = 6, y = -0.32 }, LA = { a = V(-0.02, -0.52, -0.85).Unit, b = UP, push = -0.05 } }),
		key(0.09, QO, BRAWL, { T = { yaw = -26, lean = 11, y = -0.33, z = -0.12 }, H = { y = 22, x = -6 }, LA = { a = ahead(-18, 0.06), b = UP, push = 0.3 }, RL = { x = -15 }, LL = { x = 18 } }),
		key(0.14, QO, BRAWL, { T = { yaw = -28, lean = 12, y = -0.34, z = -0.14 }, H = { y = 24, x = -6 }, LA = { a = ahead(-19, 0.08), b = UP, push = 0.34 }, RL = { x = -15 }, LL = { x = 18 } }),
		key(0.22, SIO, BRAWL, { T = { yaw = -18, lean = 9, y = -0.31 }, H = { y = 16, x = -6 }, LA = { a = V(-0.08, -0.38, -0.92).Unit, b = UP } }),
		key(0.36, nil, BRAWL),
	})
	-- the right: weight back and the right fist cocked, then the hips turn through and the fist goes over the top
	S.PunchR = blow({
		key(0, QO, BRAWL),
		key(0.06, QI, BRAWL, { T = { yaw = -18, lean = 6, y = -0.36, z = 0.06 }, H = { y = 16, x = -6 }, RA = { a = V(-0.26, -0.62, -0.74).Unit, b = UP, push = -0.06 }, RL = { x = -16 }, LL = { x = 16 } }),
		key(0.12, QO, BRAWL, { T = { yaw = 30, lean = 13, y = -0.38, z = -0.18 }, H = { y = -26, x = -6 }, RA = { a = ahead(22, 0.04), b = UP, push = 0.34 }, LA = { a = V(0.35, -0.3, -0.89).Unit, b = UP }, RL = { x = -20 }, LL = { x = 20 } }),
		key(0.18, QO, BRAWL, { T = { yaw = 32, lean = 14, y = -0.39, z = -0.2 }, H = { y = -28, x = -6 }, RA = { a = ahead(23, 0.06), b = UP, push = 0.38 }, LA = { a = V(0.35, -0.3, -0.89).Unit, b = UP }, RL = { x = -20 }, LL = { x = 20 } }),
		key(0.28, SIO, BRAWL, { T = { yaw = 8, lean = 9, y = -0.33 }, H = { y = -4, x = -6 }, RA = { a = V(-0.2, -0.45, -0.87).Unit, b = UP } }),
		key(0.46, nil, BRAWL),
	})
end

----- Pass 29a: the Lanternfall -----
-- Bellsquare at dusk (bible 4.3): paper lanterns, fiddles, a crowd. The jig is danced in couples facing each other
-- (Lanternfall turns each pair round its middle); the crowd claps the time; two fiddlers and a bodhran play it; at the
-- end a bearer lifts a sky lantern and lets it go on the "Release" marker.
do
	local BEAT = 0.5
	-- the jig: a hop on every beat, landing on one foot with the other kicked out before, then flicked behind; the
	-- body over the standing foot, the arms loose and swinging against the legs
	local function land(side, kick)
		local s = side -- (1: on the right foot)
		local free = if kick == "front" then 38 else -34
		return { T = { y = -0.18, roll = -5 * s, lean = if kick == "front" then 4 else 9 }, H = { x = -4, y = 4 * s },
			RL = { x = if s > 0 then -4 else free }, LL = { x = if s > 0 then free else -4 },
			RA = { a = V(0.3, -0.85, -0.42 * s).Unit, b = V(1, 0, 0) }, LA = { a = V(-0.3, -0.85, 0.42 * s).Unit, b = V(-1, 0, 0) } }
	end
	local function hop(yaw)
		return { T = { y = 0.32, lean = 2, yaw = yaw }, H = { x = 3, y = -yaw * 0.4 }, RL = { x = -10 }, LL = { x = 10 },
			RA = { a = V(0.34, -0.94, -0.05).Unit, b = V(1, 0, 0) }, LA = { a = V(-0.34, -0.94, -0.05).Unit, b = V(-1, 0, 0) } }
	end
	S.FolkJig = { priority = "Action", loop = true, noise = { H = { amp = 1.5, freq = 0.5 } }, overlap = { H = { lag = 0.05, w = 0.5 }, RA = { lag = 0.04, w = 0.4 }, LA = { lag = 0.04, w = 0.4 } }, keys = {
		key(0, QO, land(1, "front")),
		key(BEAT * 0.5, QI, hop(0)),
		key(BEAT, QO, land(-1, "front")),
		key(BEAT * 1.5, QI, hop(0)),
		key(BEAT * 2, QO, land(1, "behind")),
		key(BEAT * 2.5, QI, hop(14)),
		key(BEAT * 3, QO, land(-1, "behind")),
		key(BEAT * 3.5, QI, hop(-14)),
		key(BEAT * 4, nil, land(1, "front")),
	} }
	-- the clap: twice a beat-pair, the straight arms swung in to meet before the chest, a nod and a heel on each
	local OPEN = { T = { y = 0, lean = 2 }, H = { x = 0 }, RA = { a = V(-0.35, -0.2, -0.92).Unit, b = V(1, 0, 0) }, LA = { a = V(0.35, -0.2, -0.92).Unit, b = V(-1, 0, 0) }, RL = {}, LL = {} }
	local function clap(s)
		return { T = { y = -0.06, lean = 4, yaw = 4 * s }, H = { x = -6, y = -3 * s }, RA = { a = V(-0.7, -0.2, -0.69).Unit, b = V(1, 0, 0) }, LA = { a = V(0.7, -0.2, -0.69).Unit, b = V(-1, 0, 0) },
			RL = { x = if s > 0 then 8 else 0 }, LL = { x = if s > 0 then 0 else 8 } }
	end
	S.FolkClap = { priority = "Action", loop = true, noise = { T = { amp = 0.6, freq = 0.3 } }, overlap = { H = { lag = 0.04, w = 0.4 } }, keys = {
		key(0, SIO, OPEN),
		key(0.2, QI, OPEN, { RA = { a = V(-0.45, -0.2, -0.87).Unit, b = V(1, 0, 0) }, LA = { a = V(0.45, -0.2, -0.87).Unit, b = V(-1, 0, 0) } }),
		key(0.25, QO, clap(1)),
		key(0.5, SIO, OPEN, { T = { y = 0, lean = 2, yaw = 2 } }),
		key(0.7, QI, OPEN, { RA = { a = V(-0.45, -0.2, -0.87).Unit, b = V(1, 0, 0) }, LA = { a = V(0.45, -0.2, -0.87).Unit, b = V(-1, 0, 0) } }),
		key(0.75, QO, clap(-1)),
		key(1.0, nil, OPEN),
	} }
	-- the fiddle: the chin down on it, the head turned to the scroll; the left arm out along the neck, fingering; the
	-- bow arm drawn out to the right on the down-bow and pushed back across on the up, two long and four short a bar;
	-- the body sways with the bow, a toe taps the beat
	-- (R6's shoulders are wide: the left arm reaches in and up to the neck, the bow hand in to the strings at the frog)
	local HOLD = { T = { lean = 4, yaw = 8, roll = -4, y = -0.05 }, H = { y = 20, x = -16 }, LA = { a = V(0.18, 0.05, -0.98).Unit, b = V(-0.6, -0.8, 0) }, RL = { x = 0 }, LL = { x = 4 } }
	-- (the back of the hand is the arm's -Z, the bow along its -X: the back of the hand up, the bow lies across the
	-- strings by the bridge; the hand drawn out along the bow, frog to tip, the arm swinging at the shoulder)
	local BACK = V(0.31, 0.94, -0.125)
	local FROG = { a = V(-0.77, 0.33, -0.55).Unit, b = BACK }
	local TIP = { a = V(-0.13, 0.07, -0.99).Unit, b = BACK }
	local MID = { a = V(-0.5, 0.22, -0.84).Unit, b = BACK }
	local function bowed(arm, sway, tap)
		return with(HOLD, { RA = arm, T = { lean = 4, yaw = 8 + sway * 3, roll = -4 + sway * 2, y = -0.05 }, RL = { x = tap and 9 or 0 } })
	end
	S.FolkFiddle = { priority = "Action", loop = true, noise = { LA = { amp = 1.4, freq = 2.2 }, H = { amp = 1.0, freq = 0.4 } }, overlap = { H = { lag = 0.06, w = 0.5 } }, keys = {
		key(0, SIO, bowed(FROG, -1, true)),
		key(0.5, SIO, bowed(TIP, 1, true)),
		key(1.0, SIO, bowed(FROG, -1, true)),
		key(1.25, SIO, bowed(MID, 0, false)),
		key(1.5, SIO, bowed(FROG, -1, true)),
		key(1.75, SIO, bowed(MID, 0, false)),
		key(2.0, nil, bowed(FROG, -1, true)),
	} }
	-- the bodhran: stood on the left forearm before the left shoulder, the tipper in the right hand stroking it
	-- down-up-down to each beat, the first of the three the hard one; the head nods it
	local DRUM = { T = { lean = 6, yaw = -10, y = -0.08 }, H = { y = 10, x = -10 }, LA = { a = V(0.65, -0.3, -0.7).Unit, b = V(-1, 0, 0) }, RL = { x = 6 }, LL = { x = -2 } }
	local TOWARD = V(-0.22, 0.97, -0.13) -- (so the tipper, along the arm's -X, points into the skin)
	local HIGH = { a = V(-0.49, -0.22, -0.84).Unit, b = TOWARD }
	local LOW = { a = V(-0.46, -0.39, -0.8).Unit, b = TOWARD }
	local function struck(arm, nod)
		return with(DRUM, { RA = arm, H = { y = 10, x = -10 - nod * 6 }, T = { lean = 6 + nod * 2, yaw = -10, y = -0.08 - nod * 0.05 } })
	end
	local T3 = BEAT / 3
	S.FolkDrum = { priority = "Action", loop = true, noise = { H = { amp = 0.8, freq = 0.4 } }, keys = {
		key(0, QO, struck(LOW, 1)),
		key(T3, QO, struck(HIGH, 0)),
		key(2 * T3, QO, struck(LOW, 0.3)),
		key(BEAT, QO, struck(HIGH, 0)),
		key(BEAT + T3, QO, struck(LOW, 1)),
		key(BEAT + 2 * T3, QO, struck(HIGH, 0)),
		key(BEAT * 2, nil, struck(LOW, 1)),
	} }
	-- the sky lantern: held low while it fills, lifted overhead, a rise on the toes, let go; the eyes follow it up
	local UPA = { a = V(-0.32, 0.92, -0.22).Unit, b = V(0, 0, 1) } -- (the hands in together under the ring)
	local UPB = { a = V(0.32, 0.92, -0.22).Unit, b = V(0, 0, 1) }
	S.FolkLanternLift = { priority = "Action", overlap = { H = { lag = 0.08, w = 0.6 } }, settle = true, markers = { { 2.3, "Release" } }, keys = {
		key(0, SIO, REST),
		key(0.6, SIO, { T = { lean = 8, y = -0.15 }, H = { x = -14 }, RA = { a = V(-0.22, -0.6, -0.77).Unit, b = UP }, LA = { a = V(0.22, -0.6, -0.77).Unit, b = UP }, RL = {}, LL = {} }),
		key(1.4, SIO, { T = { lean = -3, y = 0.05 }, H = { x = 22 }, RA = UPA, LA = UPB, RL = {}, LL = {} }),
		key(2.1, QI, { T = { lean = -6, y = 0.18 }, H = { x = 28 }, RA = { a = V(-0.28, 0.95, -0.15).Unit, b = V(0, 0, 1) }, LA = { a = V(0.28, 0.95, -0.15).Unit, b = V(0, 0, 1) }, RL = { x = -4 }, LL = { x = -4 } }),
		key(2.3, QO, { T = { lean = -8, y = 0.2 }, H = { x = 34 }, RA = { a = V(0.55, 0.8, -0.22).Unit, b = V(0, 0, 1) }, LA = { a = V(-0.55, 0.8, -0.22).Unit, b = V(0, 0, 1) }, RL = { x = -4 }, LL = { x = -4 } }),
		key(3.2, SIO, { T = { lean = -6, y = 0 }, H = { x = 36 }, RA = { a = V(0.4, -0.2, -0.9).Unit, b = UP }, LA = { a = V(-0.4, -0.2, -0.9).Unit, b = UP }, RL = {}, LL = {} }),
		key(4.2, nil, REST, { H = { x = 30 } }),
	} }
end

return S
