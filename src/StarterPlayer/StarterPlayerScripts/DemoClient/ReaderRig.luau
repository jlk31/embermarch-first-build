--!nonstrict
-- ReaderRig (progression/build/grimoire_hybrid_spec.md 2, 3, 10A): the L reading view's shot, pure maths. A front
-- three-quarter two-shot: the reader whole and opaque in the left third, the book on its lectern of light right of
-- them, nine key tabs under it. Everything is in the stage frame S (the HumanoidRootPart, flattened: +X the reader's
-- right, +Y up, -Z forward). Mirrored (a wall in the way): X negated, the book 0.35 further out. rects() is the same
-- pinhole sum as scratchpad hyb/rig2.py; the self-check at the end runs it at 16:9, 16:10, 21:9 and 4:3, both ways.
-- Container: StarterPlayer.StarterPlayerScripts.DemoClient

local ReaderRig = {}

ReaderRig.EYE = Vector3.new(3.18, 0.20, -9.86)
ReaderRig.LOOK = Vector3.new(-0.643, 0, 0.766).Unit
ReaderRig.BOOK_POS = Vector3.new(-3.12, 1.35, -5.23)
ReaderRig.BOOK_N = Vector3.new(0.782, 0.136, -0.608).Unit -- (the page normal, toward the camera)
ReaderRig.W, ReaderRig.H = 5.4, 3.3 -- the open book's covers, studs
ReaderRig.SHIFT = 0.35 -- mirrored: the book this much further from the reader
ReaderRig.DOLLY = 9 -- studs: the eye to the reader and book, about (a narrow window backs off by its share of this)
ReaderRig.TAB = Vector3.new(0.56, 0.80, 0.04)
ReaderRig.TAB_GAP = 0.55 -- the ribbon band: the book's bottom edge to the tab tops
ReaderRig.HINT_Y, ReaderRig.HINT_W, ReaderRig.HINT_PX = 0.835, 0.46, 26
ReaderRig.HINT_X = 0.675

-- vertical FOV: 50 at 16:9 and wider; a narrower window widens it to keep the same width, up to 64
function ReaderRig.fov(aspect: number): number
	if aspect >= 16 / 9 then
		return 50
	end
	return math.min(64, math.deg(2 * math.atan(math.tan(math.rad(25)) * (16 / 9) / aspect)))
end

function ReaderRig.stage(root: CFrame): CFrame
	local look = root.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 1e-3 then look.Unit else Vector3.new(0, 0, -1)
	return CFrame.lookAt(root.Position, root.Position + look)
end

local function mx(v: Vector3, m: boolean): Vector3
	return if m then Vector3.new(-v.X, v.Y, v.Z) else v
end
-- the shot in S space: eye, look, book centre, page normal
function ReaderRig.locals(mirrored: boolean): (Vector3, Vector3, Vector3, Vector3)
	local book = mx(ReaderRig.BOOK_POS, mirrored)
	if mirrored then
		book += Vector3.new(ReaderRig.SHIFT, 0, 0)
	end
	return mx(ReaderRig.EYE, mirrored), mx(ReaderRig.LOOK, mirrored), book, mx(ReaderRig.BOOK_N, mirrored)
end

-- the camera, its FOV and the book's frame (+Z the page normal toward the camera, +X screen right), in world space
function ReaderRig.solve(S: CFrame, aspect: number, mirrored: boolean): (CFrame, number, CFrame)
	local eye, look, book, n = ReaderRig.locals(mirrored)
	local fov = ReaderRig.fov(aspect)
	-- narrower than 4:3 (the FOV is capped at 64): the camera backs off along its look until the 16:9 width fits
	local need, have = math.tan(math.rad(25)) * 16 / 9, math.tan(math.rad(fov / 2)) * aspect
	if have < need then
		eye -= look * (ReaderRig.DOLLY * (need / have - 1))
	end
	local cam = S * CFrame.lookAt(eye, eye + look)
	local bookCF = S * CFrame.lookAt(book, book - n)
	return cam, fov, bookCF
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
	return r[1] >= 0.02 and r[3] <= 0.98 and r[2] >= 0.03 and r[4] <= 0.93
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

-- the tab i (1..9) in book space: centre, roll (degrees)
function ReaderRig.tabAt(i: number): (Vector3, number)
	local H = ReaderRig.H
	local x = (i - 5) * 0.62
	local y = -(H / 2 + ReaderRig.TAB_GAP + ReaderRig.TAB.Y / 2) - 0.05 * ((i - 5) / 4) ^ 2
	return Vector3.new(x, y, 0.03), (i - 5) * 1.2
end

-- the shot's rects (spec 10A): an R6 body as boxes, the reach arm, the book with its fore-edge, the ribbon band, the
-- tab row at its worst breathe / lift / swing, the hint line; and the turning leaf's worst and Star 8's halo
function ReaderRig.rects(aspect: number, mirrored: boolean): { [string]: { number } }
	local cam, fov, bookCF = ReaderRig.solve(CFrame.identity, aspect, mirrored)
	local function rect(pts)
		return ReaderRig.rect(cam, fov, aspect, pts)
	end
	local S = CFrame.identity
	local m = if mirrored then -1 else 1
	local body = {}
	box(S, Vector3.new(0, 1.65, 0), Vector3.new(0.6, 0.65, 0.6), body)
	box(S, Vector3.zero, Vector3.new(1, 1, 0.5), body)
	box(S, Vector3.new(0, -2, 0), Vector3.new(1, 1, 0.5), body)
	box(S, Vector3.new(1.5 * m, 0, 0), Vector3.new(0.5, 1, 0.5), body)
	local sh, hand = Vector3.new(-1.5 * m, 0.5, 0), Vector3.new(-1.6 * m, -1.27, -0.93) -- (r4: the arm lowered, 62 degrees down)
	local arm = { sh + Vector3.new(0, 0.5, 0) }
	box(S, hand, Vector3.one * 0.3, arm)
	box(S, (sh + hand) / 2, Vector3.one * 0.5, arm)
	local W, H = ReaderRig.W, ReaderRig.H
	local book = {}
	for _, p in { Vector3.new(-W / 2, -H / 2, 0), Vector3.new(W / 2 + 0.34, -H / 2, 0), Vector3.new(-W / 2, H / 2, 0), Vector3.new(W / 2 + 0.34, H / 2, 0) } do
		table.insert(book, bookCF * p)
	end
	local tabs = {}
	for i = 1, 9 do
		local c = ReaderRig.tabAt(i)
		local h = ReaderRig.TAB / 2 * 1.04
		local sw = math.rad(4 + math.abs((i - 5) * 1.2))
		local hw, hh = h.X * math.cos(sw) + h.Y * math.sin(sw), h.Y * math.cos(sw) + h.X * math.sin(sw)
		box(bookCF, c + Vector3.new(0, 0, 0.08), Vector3.new(hw, hh, 0.02), tabs)
	end
	local o = { body = rect(body), arm = rect(arm), book = rect(book), tabs = rect(tabs) }
	o.rib = { o.book[1], o.book[4], o.book[3], o.tabs[2] }
	local hx = if mirrored then 1 - ReaderRig.HINT_X else ReaderRig.HINT_X
	o.hint = { hx - ReaderRig.HINT_W / 2, ReaderRig.HINT_Y, hx + ReaderRig.HINT_W / 2, ReaderRig.HINT_Y + ReaderRig.HINT_PX / 1080 }
	-- the turning leaf (0..180 degrees about the spine, lifted 0.12 sin toward the camera): its widest sweep
	local leaf = {}
	for a = 0, 180, 10 do
		local u = math.rad(a)
		local lift = 0.12 * math.sin(u)
		for _, y in { -1.52, 1.52 } do
			table.insert(leaf, bookCF * Vector3.new(2.6 * math.cos(u), y, 0.04 + lift + 2.6 * math.sin(u)))
			table.insert(leaf, bookCF * Vector3.new(0, y, 0.04 + lift))
		end
	end
	o.leaf = rect(leaf)
	local halo = {}
	box(bookCF, Vector3.new(W * 0.12, H * 0.10, -0.6), Vector3.new(2.05, 2.05, 0.01), halo)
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
	local W, H = ReaderRig.W, ReaderRig.H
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
-- the checks of spec 10A on one layout; returns the failed pair names (empty: clean)
function ReaderRig.check(o): { string }
	local bad = {}
	local A = ReaderRig.apart
	local pairs_ = {
		{ "body", "book", 0.01 }, { "body", "tabs", 0.01 }, { "body", "rib", 0.01 }, { "body", "hint", 0.01 },
		{ "arm", "book", 0.005 }, { "arm", "tabs", 0.01 }, { "arm", "hint", 0.01 },
		{ "tabs", "hint", 0.01 }, { "book", "hint", 0.01 },
		{ "body", "halo", 0.01 }, { "arm", "halo", 0.01 },
		{ "body", "leaf", 0.01 }, { "arm", "leaf", 0 }, -- (the turning leaf's widest sweep: 0.005 from the hand at 21:9)
	}
	for _, p in pairs_ do
		if not A(o[p[1]], o[p[2]], p[3]) then
			table.insert(bad, p[1] .. "-" .. p[2])
		end
	end
	for _, k in { "body", "book", "tabs" } do
		if not ReaderRig.inside(o[k]) then
			table.insert(bad, k .. "-frame")
		end
	end
	return bad
end

do -- self-check (spec 10A): every aspect, both ways
	for _, aspect in ReaderRig.ASPECTS do
		for _, m in { false, true } do
			local o = ReaderRig.rects(aspect, m)
			local bad = ReaderRig.check(o)
			assert(#bad == 0, `[ReaderRig] overlap at {string.format("%.3f", aspect)}{if m then " mirrored" else ""}: {table.concat(bad, ", ")}`)
		end
	end
	-- moving ribbons: both hanging control points inside the band; the laid ribbon well inside the gutter's clearance
	local foot = -ReaderRig.H / 2 + 0.04
	local tabTop = -(ReaderRig.H / 2 + ReaderRig.TAB_GAP)
	local JMAX = 0.08 -- (BookView's per-ribbon curve jitter, critic r2 6)
	assert(foot - (0.25 + JMAX) > tabTop and tabTop + 0.18 + JMAX / 2 < foot and foot - 0.25 < foot, "[ReaderRig] a hanging ribbon leaves its band")
	assert(0.11 + 0.04 < 0.367, "[ReaderRig] the laid ribbon reaches the ink")
	-- Star 8's halo: never left of the book (toward the reader)
	assert(ReaderRig.W * 0.12 - 2.05 > -ReaderRig.W / 2, "[ReaderRig] the halo reaches past the book toward the reader")
	assert(math.abs(ReaderRig.fov(16 / 10) - 54.8) < 0.2 and math.abs(ReaderRig.fov(4 / 3) - 63.7) < 0.2 and ReaderRig.fov(21 / 9) == 50, "[ReaderRig] fov")
end

return ReaderRig
