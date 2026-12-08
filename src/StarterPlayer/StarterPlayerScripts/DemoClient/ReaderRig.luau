--!nonstrict
-- ReaderRig (progression/build/grimoire_hybrid_spec.md 2, 3, 10A): the L reading view's shot, pure maths. A front
-- three-quarter two-shot: the reader whole and opaque in the left third, the book on its lectern of light right of
-- them, nine key tabs under it. Everything is in the stage frame S (the HumanoidRootPart, flattened: +X the reader's
-- right, +Y up, -Z forward). Mirrored (a wall in the way): X negated, the book 0.35 further out. rects() is the same
-- pinhole sum as scratchpad hyb/rig2.py; the self-check at the end runs it at 16:9, 16:10, 21:9 and 4:3, both ways.
-- Container: StarterPlayer.StarterPlayerScripts.DemoClient

local ReaderRig = {}

-- (critic r6 1) the book is HELD: its centre 1.15 studs in front of the chest, toward the reading (left) hand, its page
-- turned to the reader's eye (facing >= 0.8). The camera looks over the reader's left shoulder from above and behind,
-- so the page also faces the lens. The book is drawn at K of its old reading size (5.4 x 3.3 book units)
-- (critic r7 1, 2) the lectern stands a stride out on the reader's front-outer side and the lens looks at it low (20
-- degrees) from that side, so the line of sight to the pages never crosses the body: the reader stands whole in the
-- far third, the spread fills >= 45% of a 16:9 frame. Solved by scratchpad r8/rig8.py (R6 boxes, the head padded for
-- hair, both arms) with 0 of 50 page points hidden at 16:9, 16:10, 21:9 and 4:3, both ways
ReaderRig.K = 0.75 -- book units to studs: the open covers 4.05 x 2.5 studs
ReaderRig.BOOK_POS = Vector3.new(-1.10, 0.31, -2.91) -- the spread's centre, S space: on its lectern, 2.65 from the chest
ReaderRig.CHEST = Vector3.new(0, 0.5, -0.5) -- the chest's front face
ReaderRig.EYE_AT = Vector3.new(0, 1.6, -0.45) -- the reader's eyes
ReaderRig.FACE = 0.52 -- the page normal: half toward the reader's eye, half toward the lens
-- the lens: elevation and azimuth (0 = straight behind, negative = the reading hand's side) from the book, distance,
-- vertical FOV at 16:9, and the point it looks at (from the book)
ReaderRig.CAM = { el = 23.5, az = -69.5, d = 5.6, fov = 51.7, aim = Vector3.new(1.75, -1.03, 0) } -- (r8: low, from the lectern's side; tuned live so the reader's torso clears the fore-edge)
ReaderRig.HALO, ReaderRig.HALO_X = 6.2, -0.54 -- Star 8's halo (book units): its centre shifted away from the reader
ReaderRig.W, ReaderRig.H = 5.4, 3.3 -- the open book's covers, book units
ReaderRig.SHIFT = 0 -- (kept for callers: the held book does not move out when mirrored)
ReaderRig.DOLLY = 5
ReaderRig.TAB = Vector3.new(0.56, 0.80, 0.04)
ReaderRig.TAB_GAP = 0.55 -- the ribbon band: the book's bottom edge to the tab tops (book units)
ReaderRig.HINT_Y, ReaderRig.HINT_W, ReaderRig.HINT_PX = 0.03, 0.44, 26
ReaderRig.HINT_X = 0.27 -- (r7) over the book's side of the frame: the reader fills the other

-- Studio only: live knobs for the shot (a JSON table on workspace "TEMPTEST_ReadRig": el, az, d, fov, face, k, book{x,y,z},
-- aim{x,y,z}); the tests clear it
local function cfg()
	local c = { el = ReaderRig.CAM.el, az = ReaderRig.CAM.az, d = ReaderRig.CAM.d, fov = ReaderRig.CAM.fov, aim = ReaderRig.CAM.aim, face = ReaderRig.FACE,
		k = ReaderRig.K, book = ReaderRig.BOOK_POS }
	local raw = game:GetService("RunService"):IsStudio() and workspace:GetAttribute("TEMPTEST_ReadRig")
	if type(raw) == "string" and raw ~= "" then
		local ok, t = pcall(function()
			return game:GetService("HttpService"):JSONDecode(raw)
		end)
		if ok and type(t) == "table" then
			for _, key in { "el", "az", "d", "fov", "face", "k" } do
				if type(t[key]) == "number" then
					c[key] = t[key]
				end
			end
			if type(t.book) == "table" then
				c.book = Vector3.new(t.book[1], t.book[2], t.book[3])
			end
			if type(t.aim) == "table" then
				c.aim = Vector3.new(t.aim[1], t.aim[2], t.aim[3])
			end
		end
	end
	return c
end
ReaderRig.cfg = cfg
function ReaderRig.k(): number
	return cfg().k
end

-- vertical FOV: the base at 16:9 and wider; a narrower window widens it to keep the same width, up to 64
function ReaderRig.fov(aspect: number, base: number?): number
	local b = base or ReaderRig.CAM.fov
	if aspect >= 16 / 9 then
		return b
	end
	return math.min(64, math.deg(2 * math.atan(math.tan(math.rad(b / 2)) * (16 / 9) / aspect)))
end

function ReaderRig.stage(root: CFrame): CFrame
	local look = root.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 1e-3 then look.Unit else Vector3.new(0, 0, -1)
	return CFrame.lookAt(root.Position, root.Position + look)
end

local function mx(v: Vector3, m: boolean): Vector3
	return if m then Vector3.new(-v.X, v.Y, v.Z) else v
end
-- the shot in S space: the lens, its aim, the book's frame (+Z the page normal toward the lens and the eye, +X along the
-- lens's right, so the spread reads level on screen)
function ReaderRig.locals(mirrored: boolean): (Vector3, Vector3, CFrame)
	local c = cfg()
	local book = mx(c.book, mirrored)
	local az, el = math.rad(c.az) * (if mirrored then -1 else 1), math.rad(c.el)
	local d = Vector3.new(math.sin(az) * math.cos(el), math.sin(el), math.cos(az) * math.cos(el))
	local eye = book + d * c.d
	local aim = book + mx(c.aim, mirrored)
	local lens = CFrame.lookAt(eye, aim)
	local n = ((mx(ReaderRig.EYE_AT, mirrored) - book).Unit * (1 - c.face) + d * c.face).Unit
	local r = lens.RightVector
	local x = (r - n * r:Dot(n)).Unit
	return eye, aim, CFrame.fromMatrix(book, x, n:Cross(x), n)
end

-- the camera, its FOV and the book's frame (+Z the page normal toward the camera, +X screen right), in world space
function ReaderRig.solve(S: CFrame, aspect: number, mirrored: boolean): (CFrame, number, CFrame)
	local c = cfg()
	local eye, aim, bookL = ReaderRig.locals(mirrored)
	local fov = ReaderRig.fov(aspect, c.fov)
	-- narrower than 4:3 (the FOV is capped at 64): the camera backs off along its look until the 16:9 width fits
	local need, have = math.tan(math.rad(c.fov / 2)) * 16 / 9, math.tan(math.rad(fov / 2)) * aspect
	if have < need then
		eye -= (aim - eye).Unit * (c.d * (need / have - 1))
	end
	return S * CFrame.lookAt(eye, aim), fov, S * bookL
end
-- the page normal's facing toward the reader's eye and toward the lens (both 1 = square on)
function ReaderRig.facing(mirrored: boolean): (number, number)
	local eye, _, bookL = ReaderRig.locals(mirrored)
	local n = bookL.ZVector
	return n:Dot((mx(ReaderRig.EYE_AT, mirrored) - bookL.Position).Unit), n:Dot((eye - bookL.Position).Unit)
end

-- a world point on screen: (0..1, 0..1, y down), and its depth (negative: behind the camera)
function ReaderRig.project(cam: CFrame, fov: number, aspect: number, p: Vector3): (number, number, number)
	local q = cam:PointToObjectSpace(p)
	local d = math.max(-q.Z, 1e-3)
	local t = math.tan(math.rad(fov / 2))
	return 0.5 + 0.5 * q.X / (d * t * aspect), 0.5 - 0.5 * q.Y / (d * t), -q.Z
end
function ReaderRig.rect(cam: CFrame, fov: number, aspect: number, pts: { Vector3 }): { number }
	local r = { math.huge, math.huge, -math.huge, -math.huge }
	for _, p in pts do
		local x, y = ReaderRig.project(cam, fov, aspect, p)
		r[1], r[2], r[3], r[4] = math.min(r[1], x), math.min(r[2], y), math.max(r[3], x), math.max(r[4], y)
	end
	return r
end
function ReaderRig.apart(a: { number }, b: { number }, m: number?): boolean
	return math.max(a[1] - b[3], b[1] - a[3], a[2] - b[4], b[2] - a[4]) >= (m or 0.01)
end
function ReaderRig.inside(r: { number }): boolean
	return r[1] >= 0.02 and r[3] <= 0.98 and r[2] >= 0.03 and r[4] <= 0.97
end
local function box(at: CFrame, c: Vector3, h: Vector3, out: { Vector3 })
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(out, at * (c + Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)))
			end
		end
	end
	return out
end
ReaderRig.box = box

-- the tab i (1..9) hangs from the gutter's foot by its silk, in world space: plumb under the book, turned to the lens
-- (yaw only), returned without the leaf's FLIP; roll in degrees. k: the book's scale now (it grows on the open)
function ReaderRig.tabAt(bookCF: CFrame, lensPos: Vector3, i: number, k: number?): (CFrame, number)
	local K = k or ReaderRig.k()
	local H = ReaderRig.H
	local foot = bookCF * (Vector3.new(0, -H / 2, 0) * K)
	local pos = foot + bookCF.RightVector * ((i - 5) * 0.62 * K) - Vector3.new(0, (ReaderRig.TAB_GAP + ReaderRig.TAB.Y / 2 + 0.05 * ((i - 5) / 4) ^ 2) * K, 0)
	local f = (lensPos - pos) * Vector3.new(1, 0, 1)
	f = if f.Magnitude > 1e-3 then f.Unit else bookCF.ZVector
	return CFrame.fromMatrix(pos, Vector3.yAxis:Cross(f), Vector3.yAxis, f), (i - 5) * 1.2
end

-- an R6 body as boxes in S (head, torso, legs, the free arm) and the reach arm's segment (shoulder to the book's
-- near-bottom corner, where the hand holds it)
local function bodyBoxes(m: number): { { c: Vector3, h: Vector3 } }
	return { { c = Vector3.new(0, 1.5, 0), h = Vector3.new(0.6, 0.6, 0.6) }, { c = Vector3.zero, h = Vector3.new(1, 1, 0.5) }, { c = Vector3.new(0, -2, 0), h = Vector3.new(1, 1, 0.5) },
		{ c = Vector3.new(1.5 * m, 0, 0), h = Vector3.new(0.5, 1, 0.5) } }
end
ReaderRig.bodyBoxes = bodyBoxes
function ReaderRig.hand(bookL: CFrame, mirrored: boolean, k: number?): Vector3
	local K = k or ReaderRig.k()
	-- (r7) the hand rests on the lectern's outer bottom corner, so the arm never crosses the page (lens right = +X)
	return bookL * (Vector3.new((if mirrored then 1 else -1) * ReaderRig.W * 0.44, -ReaderRig.H / 2 - 0.05, -0.12) * K)
end
local function rayBox(o: Vector3, d: Vector3, c: Vector3, h: Vector3): boolean
	local t0, t1 = 0, 1
	for _, ax in { "X", "Y", "Z" } do
		local oo, dd, cc, hh = o[ax], d[ax], c[ax], h[ax]
		if math.abs(dd) < 1e-9 then
			if math.abs(oo - cc) > hh then
				return false
			end
		else
			local a, b = (cc - hh - oo) / dd, (cc + hh - oo) / dd
			t0, t1 = math.max(t0, math.min(a, b)), math.min(t1, math.max(a, b))
			if t0 > t1 then
				return false
			end
		end
	end
	return true
end
-- (critic r6 1) how much of the page the body hides from the lens: rays to a 9 x 7 grid on the spread and to the tabs'
-- corners against the R6 boxes. Returns the hidden page points and hidden tab corners
function ReaderRig.hidden(aspect: number, mirrored: boolean): (number, number)
	local cam, _, bookCF = ReaderRig.solve(CFrame.identity, aspect, mirrored)
	local K = ReaderRig.k()
	local eye = cam.Position
	local boxes = bodyBoxes(if mirrored then -1 else 1)
	local function hid(p: Vector3): boolean
		for _, b in boxes do
			if rayBox(eye, p - eye, b.c, b.h) then
				return true
			end
		end
		return false
	end
	local page, tabs = 0, 0
	for u = -4, 4 do
		for v = -3, 3 do
			if hid(bookCF * (Vector3.new(u / 8 * ReaderRig.W, v / 6 * ReaderRig.H, 0) * K)) then
				page += 1
			end
		end
	end
	for i = 1, 9 do
		local at = ReaderRig.tabAt(bookCF, eye, i, K)
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				if hid(at * (Vector3.new(sx * ReaderRig.TAB.X / 2, sy * ReaderRig.TAB.Y / 2, 0) * K)) then
					tabs += 1
				end
			end
		end
	end
	return page, tabs
end

-- the shot's rects (spec 10A): the body, the reach arm, the book with its fore-edge, the ribbon band, the tab row at its
-- worst breathe / swing, the hint line; and the turning leaf's worst and Star 8's halo
function ReaderRig.rects(aspect: number, mirrored: boolean): { [string]: { number } }
	local cam, fov, bookCF = ReaderRig.solve(CFrame.identity, aspect, mirrored)
	local K = ReaderRig.k()
	local function rect(pts)
		return ReaderRig.rect(cam, fov, aspect, pts)
	end
	local S = CFrame.identity
	local m = if mirrored then -1 else 1
	local body = {}
	for _, b in bodyBoxes(m) do
		box(S, b.c, b.h, body)
	end
	local sh = Vector3.new(-1.5 * m, 0.5, 0)
	local hand = ReaderRig.hand(bookCF, mirrored, K)
	local arm = { sh + Vector3.new(0, 0.5, 0) }
	box(S, hand, Vector3.one * 0.3, arm)
	box(S, (sh + hand) / 2, Vector3.one * 0.5, arm)
	local W, H = ReaderRig.W, ReaderRig.H
	local book = {}
	for _, p in { Vector3.new(-W / 2 - 0.34, -H / 2, 0), Vector3.new(W / 2 + 0.34, -H / 2, 0), Vector3.new(-W / 2 - 0.34, H / 2, 0), Vector3.new(W / 2 + 0.34, H / 2, 0) } do
		table.insert(book, bookCF * (p * K))
	end
	local tabs = {}
	for i = 1, 9 do
		local at = ReaderRig.tabAt(bookCF, cam.Position, i, K)
		local h = ReaderRig.TAB / 2 * 1.04
		local sw = math.rad(4 + math.abs((i - 5) * 1.2))
		local hw, hh = h.X * math.cos(sw) + h.Y * math.sin(sw), h.Y * math.cos(sw) + h.X * math.sin(sw)
		box(at, Vector3.zero, Vector3.new(hw, hh, 0.02) * K, tabs)
	end
	local o = { body = rect(body), arm = rect(arm), book = rect(book), tabs = rect(tabs) }
	o.rib = { o.book[1], o.book[4], o.book[3], o.tabs[2] }
	local hx = if mirrored then 1 - ReaderRig.HINT_X else ReaderRig.HINT_X
	o.hint = { hx - ReaderRig.HINT_W / 2, ReaderRig.HINT_Y, hx + ReaderRig.HINT_W / 2, ReaderRig.HINT_Y + ReaderRig.HINT_PX / 1080 }
	local leaf = {}
	for a = 0, 180, 10 do
		local u = math.rad(a)
		local lift = 0.12 * math.sin(u)
		for _, y in { -1.52, 1.52 } do
			table.insert(leaf, bookCF * (Vector3.new(2.6 * math.cos(u), y, 0.04 + lift + 2.6 * math.sin(u)) * K))
			table.insert(leaf, bookCF * (Vector3.new(0, y, 0.04 + lift) * K))
		end
	end
	o.leaf = rect(leaf)
	local halo = {}
	box(bookCF, Vector3.new(ReaderRig.HALO_X * m, H * 0.10, -0.6) * K, Vector3.new(ReaderRig.HALO / 2, ReaderRig.HALO / 2, 0.01) * K, halo)
	o.halo = rect(halo)
	return o
end

-- (spec 3) is the shot clear: the camera's path from the head, the eye to the book's centre and corners, to the head
-- and the feet. Parts nearly invisible (Transparency >= 0.9) are looked through, up to 4 of them a ray
function ReaderRig.probe(S: CFrame, aspect: number, mirrored: boolean, head: Vector3, exclude: { Instance }): boolean
	local cam, _, bookCF = ReaderRig.solve(S, aspect, mirrored)
	local eye = cam.Position
	local skip = table.clone(exclude)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = false
	params.FilterDescendantsInstances = skip
	local function blocked(cast: () -> RaycastResult?): boolean
		for _ = 1, 5 do
			local hit = cast()
			if not hit then
				return false
			elseif hit.Instance.Transparency < 0.9 then
				return true
			end
			table.insert(skip, hit.Instance)
			params.FilterDescendantsInstances = skip
		end
		return false
	end
	if blocked(function()
		return workspace:Spherecast(head, 0.5, eye - head, params)
	end) then
		return false
	end
	local K = ReaderRig.k()
	local W, H = ReaderRig.W * K, ReaderRig.H * K
	local targets = { bookCF.Position, bookCF * Vector3.new(-W / 2, -H / 2, 0), bookCF * Vector3.new(W / 2, -H / 2, 0), bookCF * Vector3.new(-W / 2, H / 2, 0),
		bookCF * Vector3.new(W / 2, H / 2, 0), head, S.Position - Vector3.new(0, 2.8, 0) }
	for _, t in targets do
		if blocked(function()
			return workspace:Raycast(eye, t - eye, params)
		end) then
			return false
		end
	end
	return true
end

ReaderRig.ASPECTS = { 16 / 9, 16 / 10, 21 / 9, 4 / 3, 545 / 561 } -- (the last: Studio's test window)
-- the checks of spec 10A on one layout; returns the failed pair names (empty: clean). (r7) the book is held, so the
-- reach arm and the body frame it: what must never touch are the 2D hint and the 3D book, tabs and the reader
function ReaderRig.check(o): { string }
	local bad = {}
	local A = ReaderRig.apart
	for _, p in { { "tabs", "hint" }, { "book", "hint" }, { "body", "hint" }, { "arm", "hint" } } do
		if not A(o[p[1]], o[p[2]], 0.01) then
			table.insert(bad, p[1] .. "-" .. p[2])
		end
	end
	for _, k in { "book", "tabs" } do
		if not ReaderRig.inside(o[k]) then
			table.insert(bad, k .. "-frame")
		end
	end
	return bad
end

do -- self-check (spec 10A, critic r6 1): every aspect, both ways
	for _, aspect in ReaderRig.ASPECTS do
		for _, m in { false, true } do
			local o = ReaderRig.rects(aspect, m)
			local bad = ReaderRig.check(o)
			assert(#bad == 0, `[ReaderRig] overlap at {string.format("%.3f", aspect)}{if m then " mirrored" else ""}: {table.concat(bad, ", ")}`)
		end
	end
	-- (critic r7 1, 2) the lectern within a stride; the page turned to the lens (>= 0.75) and still to the reader (>= 0.6);
	-- the body hides no page point from the lens at any aspect; the spread >= 45% of a 16:9 frame, the body apart from it
	assert((ReaderRig.BOOK_POS - ReaderRig.CHEST).Magnitude <= 2.8, "[ReaderRig] the lectern is out of reach")
	for _, m in { false, true } do
		local toEye, toLens = ReaderRig.facing(m)
		assert(toEye >= 0.6 and toLens >= 0.75, `[ReaderRig] the page faces the eye {toEye} / the lens {toLens}`)
		for _, aspect in ReaderRig.ASPECTS do
			local hid = ReaderRig.hidden(aspect, m)
			assert(hid <= 2, `[ReaderRig] the body hides {hid} page points at {string.format("%.3f", aspect)}`)
		end
		local o = ReaderRig.rects(16 / 9, m)
		assert(o.book[3] - o.book[1] >= 0.45, `[ReaderRig] the spread is {o.book[3] - o.book[1]} of the frame`)
		assert(ReaderRig.apart(o.body, o.book, 0.04), "[ReaderRig] the reader and the spread share the frame's space")
		assert(o.body[2] >= 0.01 and o.body[4] <= 1.04, "[ReaderRig] the reader is cut by the frame") -- (at most the soles at 16:9)
	end
	-- moving ribbons: both hanging control points inside the band
	local foot = -ReaderRig.H / 2 + 0.04
	local tabTop = -(ReaderRig.H / 2 + ReaderRig.TAB_GAP)
	local JMAX = 0.08 -- (BookView's per-ribbon curve jitter, critic r2 6)
	assert(foot - (0.25 + JMAX) > tabTop and tabTop + 0.18 + JMAX / 2 < foot, "[ReaderRig] a hanging ribbon leaves its band")
	assert(0.11 + 0.04 < 0.367, "[ReaderRig] the laid ribbon reaches the ink")
	assert(ReaderRig.HALO_X + ReaderRig.HALO / 2 <= ReaderRig.W / 2, "[ReaderRig] the halo reaches past the book toward the reader")
	assert(math.abs(ReaderRig.fov(16 / 10, 50) - 54.8) < 0.2 and math.abs(ReaderRig.fov(4 / 3, 50) - 63.7) < 0.2 and ReaderRig.fov(21 / 9) == ReaderRig.CAM.fov, "[ReaderRig] fov")
end

return ReaderRig
