--!nonstrict
-- ChoreoFolk (pass 9c+, after the user found the folk robotic and in step): the common folk's idles,
-- gestures and work, and the fighters' rests, written again for Choreo. Every loop is long and uneven
-- (a look round, a shift of the weight, a fidget, a breath taken) so two bodies on one loop never read as
-- one; every gesture winds up, lands on a hard curve and settles; most gestures have a second way of being
-- done (<name>B: Anim.variant picks one). Choreo's HUMAN pass adds the breath, the head's wander and the
-- stagger on top. Poses are AnimBuilder's stage directions (torso space: +X right, +Y up, -Z ahead; arms
-- { a = where the arm points, b = where the back of the hand points }; T = { lean (forward +), yaw (left +),
-- roll, y, z }; H and legs in degrees, x + forward / up). A gesture keys only the head and the arms, so
-- whatever the body stands in (an idle, a walk) keeps its torso and legs under it.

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

local SIO, QO, QI, CO, CI = { "Sine", "InOut" }, { "Quad", "Out" }, { "Quad", "In" }, { "Cubic", "Out" }, { "Cubic", "In" }
local BO, QUO, SO = { "Back", "Out" }, { "Quart", "Out" }, { "Sine", "Out" }
local HANG_R, HANG_L = { a = V(0.12, -0.97, -0.18) }, { a = V(-0.12, -0.97, -0.18) }

local S = {}

----- Standing about: each their own way of it (Townsfolk IDLES), eight seconds or so, never the same twice -----
-- arms folded: a look left, the weight onto the other hip, the arms re-tucked, the chin up
local folded = { T = { lean = -2, roll = 2.5 }, H = { x = -3 }, RA = { a = V(-0.6, -0.35, -0.72) }, LA = { a = V(0.62, -0.3, -0.73) }, RL = { z = 4 }, LL = { x = 6, z = -3 } }
S.FolkFolded = { priority = "Action", loop = true, keys = {
	key(0, SIO, folded),
	key(1.6, SIO, folded, { H = { x = -1, y = 16 }, T = { lean = -2, roll = 2.5, yaw = 5 } }),
	key(3.0, QO, folded, { H = { x = -4, y = 10 }, T = { lean = -2, roll = 2.5, yaw = 3 } }),
	key(3.6, SIO, folded, { T = { lean = -1, roll = -2.5 }, RL = { x = 5, z = 4 }, LL = { x = 0, z = -4 }, H = { x = -2, y = -4 } }),
	key(5.4, SIO, folded, { T = { lean = -1, roll = -2.5 }, RL = { x = 5, z = 4 }, LL = { x = 0, z = -4 }, RA = { a = V(-0.56, -0.42, -0.71) }, H = { x = -7, y = -10 } }),
	key(6.9, SIO, folded, { T = { lean = -2, roll = 0 }, RL = { x = 2, z = 4 }, LL = { x = 3, z = -3 }, H = { x = 2, y = 2 } }),
	key(8.4, nil, folded),
} }
-- hands on the hips: a look to the right, a small shake of the head, the weight over, a hand to the neck
local hips = { T = { lean = -4, roll = -2 }, H = { x = 3 }, RA = { a = V(0.55, -0.8, 0.18), b = V(0.6, 0.5, -0.6) }, LA = { a = V(-0.55, -0.8, 0.18), b = V(-0.6, 0.5, -0.6) }, RL = { x = 3, z = 5 }, LL = { z = -5 } }
S.FolkHips = { priority = "Action", loop = true, keys = {
	key(0, SIO, hips),
	key(2.0, SIO, hips, { H = { x = 4, y = -22 }, T = { lean = -4, roll = -2, yaw = -8 } }),
	key(3.3, SIO, hips, { H = { x = 2, y = -28 }, T = { lean = -4, roll = -2, yaw = -8 } }),
	key(4.3, QO, hips, { H = { x = 2, y = -2 }, T = { lean = -3, roll = -2, yaw = -2 } }),
	key(5.6, SIO, hips, { T = { lean = -3, roll = 3 }, RL = { x = 0, z = 5 }, LL = { x = 4, z = -5 }, H = { x = -2, y = 4 } }),
	key(6.4, CO, hips, { T = { lean = -2, roll = 3 }, RL = { x = 0, z = 5 }, LL = { x = 4, z = -5 }, RA = { a = V(-0.1, 0.9, 0.36) }, H = { x = -10, y = 8, z = 5 } }),
	key(7.2, SIO, hips, { T = { lean = -2, roll = 3 }, RL = { x = 0, z = 5 }, LL = { x = 4, z = -5 }, RA = { a = V(-0.06, 0.92, 0.33) }, H = { x = -12, y = 10, z = 6 } }),
	key(8.0, QO, hips, { T = { lean = -3, roll = 1 }, RL = { x = 1, z = 5 }, LL = { x = 2, z = -5 }, H = { x = 0, y = 2 } }),
	key(9.2, nil, hips),
} }
-- hands clasped before the belly: rocking on the heels, the hands rubbed, a look up and away
local clasp = { T = { lean = 5 }, H = { x = -8 }, RA = { a = V(-0.38, -0.86, -0.36) }, LA = { a = V(0.38, -0.86, -0.36) }, RL = {}, LL = { x = 2 } }
S.FolkClasp = { priority = "Action", loop = true, keys = {
	key(0, SIO, clasp),
	key(1.8, SIO, clasp, { T = { lean = 1, z = 0.08 }, H = { x = -4 } }),
	key(3.2, SIO, clasp, { T = { lean = 8, z = -0.06 }, H = { x = -10 }, RA = { a = V(-0.3, -0.85, -0.43) }, LA = { a = V(0.44, -0.86, -0.3) } }),
	key(3.9, SIO, clasp, { T = { lean = 7, z = -0.04 }, H = { x = -9 }, RA = { a = V(-0.42, -0.85, -0.32) }, LA = { a = V(0.34, -0.87, -0.36) } }),
	key(4.9, SIO, clasp, { T = { lean = 3, yaw = 4 }, H = { x = 6, y = 14 } }),
	key(6.1, SIO, clasp, { T = { lean = 4, yaw = 2 }, H = { x = 2, y = 8 } }),
	key(7.6, nil, clasp),
} }
-- the weight on one hip, a thumb hooked in the belt: the head turns, the hips switch, the other thumb hooks
local weight = { T = { roll = 5, lean = 1 }, H = { x = -2, z = -3 }, RA = { a = V(0.3, -0.86, -0.4), b = V(0.9, 0.3, 0.3) }, LA = { a = V(-0.14, -0.96, -0.24) }, RL = { x = 2, z = 7 }, LL = { x = -1, z = -2 } }
local weightL = { T = { roll = -5, lean = 1 }, H = { x = -2, z = 3 }, RA = { a = V(0.14, -0.96, -0.24) }, LA = { a = V(-0.3, -0.86, -0.4), b = V(-0.9, 0.3, 0.3) }, RL = { x = -1, z = 2 }, LL = { x = 2, z = -7 } }
S.FolkWeight = { priority = "Action", loop = true, keys = {
	key(0, SIO, weight),
	key(2.2, SIO, weight, { H = { x = -1, y = -20, z = -3 } }),
	key(3.8, SIO, weight, { H = { x = 3, y = 6, z = -2 } }),
	key(4.3, QI, weight, { T = { roll = 3, lean = 2, y = -0.04 }, H = { x = 0, y = 4 } }),
	key(4.9, BO, weightL),
	key(6.8, SIO, weightL, { H = { x = -1, y = 16, z = 3 } }),
	key(7.8, QI, weightL, { T = { roll = -3, lean = 2, y = -0.04 }, H = { x = 0, y = 6 } }),
	key(8.4, BO, weight),
} }
-- a hand at the chin, thinking: the head tilts the other way, a thought looks up, a slow nod
local chin = { T = { lean = 3, yaw = 3 }, H = { x = -5, z = 7 }, RA = { a = V(-0.28, 0.52, -0.81), b = V(0.8, 0.4, 0.4) }, LA = { a = V(0.62, -0.42, -0.66) }, RL = {}, LL = { x = 4 } }
S.FolkChin = { priority = "Action", loop = true, keys = {
	key(0, SIO, chin),
	key(2.4, SIO, chin, { H = { x = -8, z = -5 }, RA = { a = V(-0.24, 0.5, -0.83), b = V(0.8, 0.4, 0.4) } }),
	key(3.6, SIO, chin, { T = { lean = 1, yaw = 3 }, H = { x = 6, y = 10, z = -2 } }),
	key(4.4, SIO, chin, { T = { lean = 1, yaw = 4 }, H = { x = 4, y = 12, z = -1 } }),
	key(5.2, CO, chin, { H = { x = -9, y = 4, z = 2 }, RA = { a = V(-0.26, 0.54, -0.8), b = V(0.8, 0.4, 0.4) } }),
	key(6.4, SIO, chin, { H = { x = -6, y = 0, z = 5 } }),
	key(7.8, nil, chin),
} }
-- looking out, a hand shading the eyes: the gaze sweeps and stops, the hand drops and comes up again
local lookout = { T = { lean = -3 }, H = { x = 5 }, RA = { a = V(0.2, 0.76, -0.62), b = V(0, 0.6, 0.8) }, LA = { a = V(-0.14, -0.96, -0.24) }, RL = { x = 3 }, LL = { z = -3 } }
S.FolkLookout = { priority = "Action", loop = true, keys = {
	key(0, SIO, lookout, { H = { x = 5, y = -24 }, T = { lean = -3, yaw = -6 } }),
	key(1.6, SIO, lookout, { H = { x = 6, y = -27 }, T = { lean = -3, yaw = -7 } }),
	key(2.6, SIO, lookout, { H = { x = 6, y = 0 }, T = { lean = -3, yaw = 2 } }),
	key(4.0, SIO, lookout, { H = { x = 5, y = 22 }, T = { lean = -3, yaw = 6 } }),
	key(5.2, SIO, lookout, { H = { x = 4, y = 25 }, T = { lean = -3, yaw = 7 } }),
	key(6.0, QO, lookout, { H = { x = 2, y = 8 }, T = { lean = -1, yaw = 2 }, RA = { a = V(0.14, -0.96, -0.24) } }),
	key(7.0, CO, lookout, { H = { x = 4, y = -10 }, T = { lean = -2, yaw = -3 } }),
	key(8.0, nil, lookout, { H = { x = 5, y = -24 }, T = { lean = -3, yaw = -6 } }),
} }
-- the old: hands behind the back, a hunch, the head turning slowly, a rock back and forward
local behind = { T = { lean = 6 }, H = { x = 3 }, RA = { a = V(0.2, -0.75, 0.63) }, LA = { a = V(-0.2, -0.75, 0.63) }, RL = {}, LL = { x = 3 } }
S.FolkBehind = { priority = "Action", loop = true, keys = {
	key(0, SIO, behind, { H = { x = 3, y = -12 } }),
	key(2.2, SIO, behind, { H = { x = 0, y = 2 } }),
	key(3.4, SIO, behind, { H = { x = 4, y = 14 }, T = { lean = 6, yaw = 4 } }),
	key(5.0, SIO, behind, { H = { x = -2, y = 6 }, T = { lean = 9, z = -0.05 } }),
	key(6.4, SIO, behind, { H = { x = 2, y = -6 }, T = { lean = 5, z = 0.05 } }),
	key(8.0, nil, behind, { H = { x = 3, y = -12 } }),
} }

----- Talking with the hands, and what a body does between words: one-shots over anything -----
-- a point made with the right hand: it comes up, opens, makes two beats, drops
S.FolkGesture = { priority = "Action2", keys = {
	key(0, QO, { RA = {}, LA = {}, H = {} }),
	key(0.12, QO, { RA = { a = V(0.3, -0.55, -0.78) }, H = { x = 2 } }),
	key(0.4, CO, { RA = { a = V(0.5, -0.3, -0.81), b = V(0.5, 0.6, 0) }, H = { y = 8 } }),
	key(0.7, SIO, { RA = { a = V(0.62, -0.2, -0.76), b = V(0.5, 0.6, 0) }, LA = { a = V(-0.32, -0.5, -0.81) }, H = { y = 10, x = 2 } }),
	key(1.0, QO, { RA = { a = V(0.36, -0.45, -0.82), b = V(0.5, 0.6, 0) }, LA = { a = V(-0.2, -0.75, -0.63) }, H = { y = 2 } }),
	key(1.3, SIO, { RA = { a = V(0.5, -0.35, -0.79), b = V(0.5, 0.6, 0) }, H = { x = 4, y = 4 } }),
	key(1.75, nil, { RA = {}, LA = {}, H = {} }),
} }
-- "what can you do": both hands open, palms up, the head on one side
S.FolkGestureB = { priority = "Action2", keys = {
	key(0, QO, { RA = {}, LA = {}, H = {} }),
	key(0.15, QI, { RA = { a = V(0.2, -0.9, -0.4) }, LA = { a = V(-0.2, -0.9, -0.4) }, H = { x = -3 } }),
	key(0.42, BO, { RA = { a = V(0.66, -0.42, -0.62), b = V(0.5, 0.8, 0.3) }, LA = { a = V(-0.66, -0.42, -0.62), b = V(-0.5, 0.8, 0.3) }, H = { x = 5, z = 8 } }),
	key(0.9, SIO, { RA = { a = V(0.6, -0.5, -0.62), b = V(0.5, 0.8, 0.3) }, LA = { a = V(-0.7, -0.38, -0.6), b = V(-0.5, 0.8, 0.3) }, H = { x = 3, z = 6 } }),
	key(1.2, QO, { RA = { a = V(0.55, -0.56, -0.62), b = V(0.5, 0.8, 0.3) }, LA = { a = V(-0.55, -0.56, -0.62), b = V(-0.5, 0.8, 0.3) }, H = { x = 0, z = 2 } }),
	key(1.65, nil, { RA = {}, LA = {}, H = {} }),
} }
-- a nod: up a hair first, two nods, the second smaller
S.FolkNod = { priority = "Action2", keys = {
	key(0, QO, { H = {} }),
	key(0.1, QO, { H = { x = 4 } }),
	key(0.26, CO, { H = { x = -15 } }),
	key(0.46, SIO, { H = { x = -2 } }),
	key(0.62, QO, { H = { x = -9 } }),
	key(0.95, nil, { H = {} }),
} }
-- one slow, deep nod
S.FolkNodB = { priority = "Action2", keys = {
	key(0, SIO, { H = {} }),
	key(0.22, SIO, { H = { x = 5 } }),
	key(0.6, CO, { H = { x = -17, z = 3 } }),
	key(1.0, SIO, { H = { x = -12, z = 2 } }),
	key(1.5, nil, { H = {} }),
} }
-- a shake of the head: quick, dying away
S.FolkShake = { priority = "Action2", keys = {
	key(0, QO, { H = {} }),
	key(0.14, QO, { H = { y = 14 } }),
	key(0.32, SIO, { H = { y = -16 } }),
	key(0.5, SIO, { H = { y = 11 } }),
	key(0.68, SIO, { H = { y = -6 } }),
	key(0.9, nil, { H = {} }),
} }
-- a slow no, looking down
S.FolkShakeB = { priority = "Action2", keys = {
	key(0, SIO, { H = {} }),
	key(0.3, SIO, { H = { x = -8, y = 10 } }),
	key(0.8, SIO, { H = { x = -10, y = -12 } }),
	key(1.3, SIO, { H = { x = -8, y = 8 } }),
	key(1.8, nil, { H = {} }),
} }
-- a shrug: a dip, both arms thrown a little out, held, dropped
S.FolkShrug = { priority = "Action2", keys = {
	key(0, QO, { RA = {}, LA = {}, H = {} }),
	key(0.12, QI, { RA = { a = V(0.14, -0.97, -0.2) }, LA = { a = V(-0.14, -0.97, -0.2) }, H = { x = -2 } }),
	key(0.34, BO, { RA = { a = V(0.56, -0.62, -0.55), b = V(0.6, 0.7, 0.3) }, LA = { a = V(-0.56, -0.62, -0.55), b = V(-0.6, 0.7, 0.3) }, H = { x = 4, z = 10 } }),
	key(0.8, SIO, { RA = { a = V(0.52, -0.66, -0.54), b = V(0.6, 0.7, 0.3) }, LA = { a = V(-0.52, -0.66, -0.54), b = V(-0.6, 0.7, 0.3) }, H = { x = 3, z = 8 } }),
	key(1.15, nil, { RA = {}, LA = {}, H = {} }),
} }
-- one shoulder
S.FolkShrugB = { priority = "Action2", keys = {
	key(0, QO, { RA = {}, H = {} }),
	key(0.3, QO, { RA = { a = V(0.5, -0.68, -0.53), b = V(0.6, 0.6, 0.5) }, H = { x = 3, y = -10, z = -8 } }),
	key(0.75, SIO, { RA = { a = V(0.46, -0.72, -0.52), b = V(0.6, 0.6, 0.5) }, H = { x = 2, y = -12, z = -6 } }),
	key(1.2, nil, { RA = {}, H = {} }),
} }
-- a laugh: the head back, a hand to the belly, the shoulders going
local laughA = { key(0, QO, { H = {}, RA = {}, LA = {} }), key(0.18, QO, { H = { x = 12 }, LA = { a = V(0.3, -0.6, -0.74) }, RA = { a = V(0.2, -0.95, -0.24) } }) }
for k = 0, 4 do
	local up = k % 2 == 0
	table.insert(laughA, key(0.32 + k * 0.14, SIO, { H = { x = if up then 16 else 10 }, RA = { a = if up then V(0.25, -0.9, -0.35) else V(0.2, -0.95, -0.24) }, LA = { a = if up then V(0.32, -0.56, -0.76) else V(0.3, -0.62, -0.72) } }))
end
table.insert(laughA, key(1.1, SIO, { H = { x = 8 }, RA = { a = V(0.16, -0.96, -0.22) }, LA = { a = V(0.26, -0.7, -0.66) } }))
table.insert(laughA, key(1.45, nil, { H = {}, RA = {}, LA = {} }))
S.FolkLaugh = { priority = "Action2", keys = laughA }
-- bent forward laughing, a hand on the knee
local laughB = { key(0, QO, { H = {}, RA = {}, LA = {} }), key(0.25, CO, { H = { x = -14 }, RA = { a = V(0.18, -0.75, -0.64) }, LA = { a = V(-0.3, -0.65, -0.7) } }) }
for k = 0, 3 do
	local down = k % 2 == 0
	table.insert(laughB, key(0.4 + k * 0.15, SIO, { H = { x = if down then -18 else -10, y = if down then 4 else -3 }, RA = { a = if down then V(0.2, -0.7, -0.68) else V(0.18, -0.76, -0.63) } }))
end
table.insert(laughB, key(1.2, SIO, { H = { x = -4 }, RA = { a = V(0.16, -0.9, -0.4) }, LA = { a = V(-0.2, -0.86, -0.46) } }))
table.insert(laughB, key(1.6, nil, { H = {}, RA = {}, LA = {} }))
S.FolkLaughB = { priority = "Action2", keys = laughB }
-- a scratch of the head
S.FolkScratch = { priority = "Action2", keys = {
	key(0, QO, { H = {}, RA = {} }),
	key(0.14, QI, { RA = { a = V(0.2, -0.5, -0.84) } }),
	key(0.42, CO, { RA = { a = V(-0.15, 0.88, 0.45) }, H = { z = -10, x = -5 } }),
	key(0.58, SIO, { RA = { a = V(-0.1, 0.9, 0.42) }, H = { z = -12, x = -5 } }),
	key(0.72, SIO, { RA = { a = V(-0.17, 0.87, 0.46) } }),
	key(0.86, SIO, { RA = { a = V(-0.1, 0.9, 0.42) } }),
	key(1.05, QO, { RA = { a = V(0.25, -0.3, -0.92) }, H = { z = -4, x = -2 } }),
	key(1.4, nil, { H = {}, RA = {} }),
} }
-- the chin, or the beard
S.FolkScratchB = { priority = "Action2", keys = {
	key(0, QO, { H = {}, RA = {} }),
	key(0.3, CO, { RA = { a = V(-0.2, 0.5, -0.84), b = V(0.9, 0.2, 0.3) }, H = { x = -6, z = 6 } }),
	key(0.5, SIO, { RA = { a = V(-0.22, 0.46, -0.86), b = V(0.9, 0.2, 0.3) } }),
	key(0.7, SIO, { RA = { a = V(-0.18, 0.52, -0.83), b = V(0.9, 0.2, 0.3) } }),
	key(0.9, SIO, { RA = { a = V(-0.22, 0.46, -0.86), b = V(0.9, 0.2, 0.3) }, H = { x = -8, z = 8 } }),
	key(1.3, nil, { H = {}, RA = {} }),
} }
-- pointing with the left hand, the head after it
S.FolkPointB = { priority = "Action3", keys = {
	key(0, QO, { H = {}, LA = {} }),
	key(0.2, QO, { LA = { a = V(-0.38, 0.28, -0.88) }, H = { y = 14 } }),
	key(1.2, SIO, { LA = { a = V(-0.4, 0.3, -0.86) }, H = { y = 12, x = 2 } }),
	key(1.6, nil, { H = {}, LA = {} }),
} }
-- a stretch overhead, with a yawn; the arms come down heavy
S.FolkStretchBackB = { priority = "Action2", keys = {
	key(0, SIO, { T = {}, H = {}, RA = {}, LA = {} }),
	key(0.6, SIO, { T = { lean = -10, y = 0.08 }, H = { x = 26 }, RA = { a = V(0.32, 0.94, 0.08), b = V(0.9, -0.3, 0) }, LA = { a = V(-0.32, 0.94, 0.08), b = V(-0.9, -0.3, 0) } }),
	key(1.5, SIO, { T = { lean = -13, y = 0.08, roll = 3 }, H = { x = 28 }, RA = { a = V(0.36, 0.93, 0.05), b = V(0.9, -0.3, 0) }, LA = { a = V(-0.3, 0.95, 0.1), b = V(-0.9, -0.3, 0) } }),
	key(2.3, QO, { T = {}, H = { x = 4 }, RA = { a = V(0.3, -0.6, -0.74) }, LA = { a = V(-0.3, -0.6, -0.74) } }),
	key(2.7, nil, { T = {}, H = {}, RA = {}, LA = {} }),
} }
-- a quick bob of the head and shoulders (a peasant's bow)
S.FolkBowB = { priority = "Action2", keys = {
	key(0, QO, { T = {}, H = {} }),
	key(0.25, CO, { T = { lean = 22, y = -0.1 }, H = { x = -10 } }),
	key(0.5, SIO, { T = { lean = 20, y = -0.08 }, H = { x = -8 } }),
	key(0.95, nil, { T = {}, H = {} }),
} }

----- Work: a few strokes, then the breath a body takes between them -----
-- the broom: three sweeps, then straightened up on it for a look about, and down again
local swept = { T = { lean = 12 }, H = { x = -24 }, RA = { a = V(0.15, 0.05, -0.99), b = V(0, -0.99, 0.05) }, LA = { a = V(0.12, -0.12, -0.99) }, RL = { x = 8 }, LL = { x = -6 } }
local sweepR = with(swept, { T = { lean = 12, yaw = 14 }, RA = { a = V(0.42, 0.02, -0.9), b = V(0, -0.99, 0.02) }, LA = { a = V(0.4, -0.15, -0.9) } })
local sweepL = with(swept, { T = { lean = 13, yaw = -12 }, RA = { a = V(-0.2, 0.02, -0.98), b = V(0, -0.99, 0.02) }, LA = { a = V(-0.22, -0.15, -0.96) } })
S.FolkSweep = { priority = "Action", loop = true, keys = {
	key(0, CI, sweepR),
	key(0.62, QO, sweepL),
	key(1.3, CI, sweepR, { H = { x = -22, y = 4 } }),
	key(1.9, QO, sweepL),
	key(2.6, SIO, sweepR, { T = { lean = 11, yaw = 10 } }),
	key(3.2, SIO, swept, { T = { lean = 2 }, H = { x = 2, y = -10 }, RA = { a = V(0.2, -0.3, -0.93), b = V(0, -0.93, -0.3) }, LA = { a = V(0.15, -0.5, -0.85) }, RL = { x = 2 }, LL = { x = 0 } }),
	key(4.0, SIO, swept, { T = { lean = 1 }, H = { x = 3, y = 8 }, RA = { a = V(0.2, -0.3, -0.93), b = V(0, -0.93, -0.3) }, LA = { a = V(0.15, -0.5, -0.85) }, RL = { x = 2 }, LL = { x = 0 } }),
	key(4.5, CI, sweepR, { T = { lean = 10, yaw = 12 } }),
	key(4.7, nil, sweepR),
} }
-- the hoe: two strokes, then a hand to the small of the back and a look down the row
local hoeDrawn = { ground = true, T = { lean = 16, y = -0.2 }, H = { x = -18 }, RA = { a = V(0.12, -0.45, -0.88), b = V(0, -0.88, 0.45) }, LA = { a = V(-0.04, -0.46, -0.89) }, RL = { x = 22 }, LL = { x = -4 } }
local hoeUp = with(hoeDrawn, { T = { lean = -2, y = 0 }, H = { x = 2 }, RA = { a = V(0.15, 0.6, -0.78), b = V(0, 0.79, 0.61) }, LA = { a = V(0.03, 0.52, -0.85) } })
local hoeIn = with(hoeDrawn, { T = { lean = 24, y = -0.3 }, H = { x = -24 }, RA = { a = V(0.1, -0.2, -0.97), b = V(0, -0.97, 0.2) }, LA = { a = V(-0.05, -0.22, -0.97) } })
S.FolkHoe = { priority = "Action", loop = true, keys = {
	key(0, SIO, hoeDrawn),
	key(0.62, SIO, hoeUp),
	key(0.86, CI, hoeIn),
	key(1.02, QO, hoeIn, { T = { lean = 25, y = -0.32 } }),
	key(1.62, SIO, hoeDrawn),
	key(2.24, SIO, hoeUp, { T = { lean = -3, y = 0, yaw = 3 } }),
	key(2.48, CI, hoeIn),
	key(2.64, QO, hoeIn, { T = { lean = 25, y = -0.32 } }),
	key(3.3, SIO, hoeDrawn, { T = { lean = 8, y = -0.1 }, H = { x = -4 } }),
	key(3.9, SIO, hoeDrawn, { T = { lean = -4, y = 0 }, H = { x = 6, y = -14 }, LA = { a = V(-0.22, -0.78, 0.58) }, RA = { a = V(0.1, -0.5, -0.86), b = V(0, -0.86, 0.5) } }),
	key(4.7, SIO, hoeDrawn, { T = { lean = -3, y = 0 }, H = { x = 4, y = 10 }, LA = { a = V(-0.22, -0.78, 0.58) }, RA = { a = V(0.1, -0.5, -0.86), b = V(0, -0.86, 0.5) } }),
	key(5.4, nil, hoeDrawn),
} }
-- the axe: two blows, then the next log reached for and stood up
local axeLow = { T = { lean = 10, y = -0.1 }, H = { x = -16 }, RA = { a = V(0.08, -0.55, -0.83), b = V(0, -0.83, 0.55) }, LA = { a = V(-0.03, -0.56, -0.83) }, RL = { x = 14 }, LL = { x = -8 } }
local axeUp = with(axeLow, { T = { lean = -8, y = 0.05 }, H = { x = 8 }, RA = { a = V(0.1, 0.92, -0.38), b = V(0, 0.38, 0.92) }, LA = { a = V(0.04, 0.9, -0.43) } })
local axeDown = with(axeLow, { T = { lean = 22, y = -0.3 }, H = { x = -26 }, RA = { a = V(0.08, -0.3, -0.95), b = V(0, -0.95, 0.3) }, LA = { a = V(-0.03, -0.32, -0.95) } })
S.FolkChop = { priority = "Action", loop = true, keys = {
	key(0, SIO, axeLow),
	key(0.6, SIO, axeUp),
	key(0.8, CI, axeDown),
	key(0.95, QO, axeDown, { T = { lean = 23, y = -0.32 } }),
	key(1.5, SIO, axeLow),
	key(2.1, SIO, axeUp, { T = { lean = -9, y = 0.05, yaw = -3 } }),
	key(2.3, CI, axeDown),
	key(2.45, QO, axeDown, { T = { lean = 23, y = -0.32 } }),
	key(3.0, SIO, axeLow, { T = { lean = 6, y = -0.05 }, H = { x = -10, y = -12 } }),
	key(3.6, SIO, axeLow, { ground = true, T = { lean = 30, yaw = -14, y = -0.4 }, H = { x = -20, y = -6 }, RA = { a = V(0.2, -0.5, -0.84), b = V(0, -0.84, 0.5) }, LA = { a = V(-0.32, -0.5, -0.8) }, RL = { x = 30 }, LL = { x = -16 } }),
	key(4.3, SIO, axeLow, { T = { lean = 12, yaw = -4, y = -0.12 }, H = { x = -14, y = -2 }, LA = { a = V(-0.2, -0.75, -0.63) } }),
	key(4.8, nil, axeLow),
} }

----- The fighters at their ease -----
-- a word with a friend: the free hand making its points, a listen, a nod
S.AITalk = { priority = "Action", loop = true, keys = {
	key(0, SIO, { T = {}, H = {}, LA = { a = V(-0.35, -0.55, -0.75) } }),
	key(0.4, CO, { T = { yaw = 4 }, H = { x = -6 }, LA = { a = V(-0.5, -0.2, -0.85), b = V(-0.5, 0.7, 0.2) } }),
	key(0.8, SIO, { T = { yaw = 3 }, H = { x = 2, y = 6 }, LA = { a = V(-0.56, -0.3, -0.77), b = V(-0.5, 0.7, 0.2) } }),
	key(1.3, QO, { T = { yaw = -2 }, H = { x = -4, y = 2 }, LA = { a = V(-0.25, -0.5, -0.83) } }),
	key(2.1, SIO, { T = { yaw = -3, lean = 2 }, H = { x = 3, y = -8 }, LA = { a = V(-0.2, -0.8, -0.56) } }),
	key(2.6, CO, { T = { yaw = 1 }, H = { x = -10, y = -4 }, LA = { a = V(-0.2, -0.8, -0.56) } }),
	key(3.0, SIO, { T = { yaw = 2 }, H = { x = -2, y = 2 }, LA = { a = V(-0.6, -0.25, -0.76), b = V(-0.5, 0.7, 0.2) } }),
	key(3.6, nil, { T = {}, H = {}, LA = { a = V(-0.35, -0.55, -0.75) } }),
} }
-- bored on a post, the point on the ground and both hands on the pommel: the head droops, a weight shift
local post = { T = { roll = 4, lean = 5 }, H = { x = -8, y = 12 }, RA = { a = V(-0.3, -0.5, -0.8), b = V(0, -0.85, 0.5) }, LA = { a = V(0.3, -0.5, -0.8) }, RL = { z = 5 }, LL = { z = -3, x = 6 } }
S.AILean = { priority = "Action", loop = true, keys = {
	key(0, SIO, post),
	key(1.6, SIO, post, { T = { roll = 5, lean = 7 }, H = { x = -12, y = -6 } }),
	key(3.0, SIO, post, { T = { roll = 5, lean = 9 }, H = { x = -20, y = -2 } }),
	key(3.5, QO, post, { T = { roll = 3, lean = 4 }, H = { x = 2, y = 4 } }),
	key(4.4, SIO, post, { T = { roll = -4, lean = 5 }, H = { x = -6, y = 18 }, RL = { z = 3, x = 6 }, LL = { z = -5 } }),
	key(6.2, SIO, post, { T = { roll = -4, lean = 6 }, H = { x = -10, y = 10 }, RL = { z = 3, x = 6 }, LL = { z = -5 } }),
	key(7.0, nil, post),
} }
-- hands to the fire: rubbed together, a shiver, held out again
local warm = { T = { lean = 8 }, H = { x = -10 }, RA = { a = V(0.2, -0.35, -0.9) }, LA = { a = V(-0.2, -0.35, -0.9) } }
S.AIWarm = { priority = "Action", loop = true, keys = {
	key(0, SIO, warm),
	key(0.9, SIO, warm, { RA = { a = V(0.1, -0.28, -0.95) }, LA = { a = V(-0.1, -0.28, -0.95) } }),
	key(1.5, SIO, warm, { RA = { a = V(0.02, -0.45, -0.89) }, LA = { a = V(-0.02, -0.45, -0.89) }, H = { x = -14 } }),
	key(1.75, SIO, warm, { RA = { a = V(0.06, -0.4, -0.91) }, LA = { a = V(-0.08, -0.5, -0.86) }, H = { x = -14 } }),
	key(2.0, SIO, warm, { RA = { a = V(0.0, -0.5, -0.87) }, LA = { a = V(-0.04, -0.4, -0.92) }, H = { x = -14 } }),
	key(2.25, SIO, warm, { RA = { a = V(0.06, -0.4, -0.91) }, LA = { a = V(-0.08, -0.5, -0.86) }, H = { x = -14 } }),
	key(2.7, QO, warm, { T = { lean = 10, roll = 2 }, RA = { a = V(0.26, -0.33, -0.9) }, LA = { a = V(-0.3, -0.35, -0.88) }, H = { x = -6, y = 6 } }),
	key(3.6, nil, warm),
} }
-- sat by the fire: a hand to the knee, a look round, the chin down again
local sit = { ground = true, T = { lean = 6 }, H = { x = -6 }, RA = { a = V(0.25, -0.7, -0.65) }, LA = { a = V(-0.25, -0.7, -0.65) }, RL = { x = 82, z = 8 }, LL = { x = 82, z = -8 } }
S.AISit = { priority = "Action", loop = true, keys = {
	key(0, SIO, sit),
	key(1.5, SIO, sit, { T = { lean = 10 }, H = { x = -10, y = 5 } }),
	key(2.8, SIO, sit, { T = { lean = 4, yaw = -6 }, H = { x = 2, y = -18 }, RA = { a = V(0.3, -0.62, -0.72) } }),
	key(4.0, SIO, sit, { T = { lean = 8, yaw = -2 }, H = { x = -8, y = -4 }, RA = { a = V(0.3, -0.62, -0.72) } }),
	key(5.2, nil, sit),
} }

return S
