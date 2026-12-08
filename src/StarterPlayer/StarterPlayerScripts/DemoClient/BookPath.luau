--!strict
-- BookPath: the paths the 3D grimoire's pages, bookmarks and ribbons take (BookView), kept out of the book's own parts.
-- A box is clear of the book if it is wholly in front of the book's front (the farthest any shown book part reaches
-- along n, the way the open pages face): its centre at least front + its half-diagonal + PAD along n. So a page peels
-- straight out along n first (off its page block, away from both halves of the open spread), crosses over in front,
-- turning and growing on the way, then settles back to its own depth (its place there is held out of the book's sphere
-- by BookView.clear). Pure maths, no instances: the self-check below and the Edit-time measure run it as BookView does.
-- Container: StarterPlayerScripts.DemoClient

local BookPath = {}

BookPath.PAD = 0.05 -- studs past the front
BookPath.LIFT, BookPath.CROSS = 0.3, 0.8 -- the peel's phases: out along n to 0.3, over in front to 0.8, then settle
BookPath.LEAD = 0.3 -- a ribbon's first bend this far past the front (its curve's start is in the spine: the bend carries it clear)

local SIGNS = {
	Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1),
	Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1),
}

-- the farthest any box ({ CFrame, Size }: a BasePart will do) reaches along n
function BookPath.front(boxes: { any }, n: Vector3): number
	local best = -math.huge
	for _, b in boxes do
		local h = b.Size / 2
		for _, s in SIGNS do
			best = math.max(best, (b.CFrame :: CFrame):PointToWorldSpace(h * s):Dot(n))
		end
	end
	return best
end

local function inOut(a: number): number
	return if a < 0.5 then 2 * a * a else 1 - 2 * (1 - a) * (1 - a)
end

-- where a box of this half-diagonal is clear of the front, straight out along n from p (p itself if it already is)
function BookPath.outFront(p: Vector3, n: Vector3, front: number, half: number): Vector3
	return p + n * math.max(0, front + half + BookPath.PAD - p:Dot(n))
end

-- u 0..1: from `from` (in the book) to `to` (its place), size0 -> size1. arc: a bow on the crossing (kept off n)
function BookPath.peel(from: CFrame, to: CFrame, size0: Vector3, size1: Vector3, u: number, n: Vector3, front: number, arc: Vector3): (CFrame, Vector3)
	local half = math.max(size0.Magnitude, size1.Magnitude) / 2 -- (any turn of either size stays inside this)
	local p0, p3 = from.Position, to.Position
	local lift, over = BookPath.outFront(p0, n, front, half), BookPath.outFront(p3, n, front, half)
	local r0, r1 = from - p0, to - p3
	if u <= 0 then
		return from, size0
	elseif u < BookPath.LIFT then
		return r0 + p0:Lerp(lift, inOut(u / BookPath.LIFT)), size0
	elseif u < BookPath.CROSS then
		local e = inOut((u - BookPath.LIFT) / (BookPath.CROSS - BookPath.LIFT))
		local mid = (lift + over) / 2 + (arc - n * arc:Dot(n)) -- (the bow never dips toward the book)
		local pos = (1 - e) * (1 - e) * lift + 2 * (1 - e) * e * mid + e * e * over
		return r0:Lerp(r1, e) + pos, size0:Lerp(size1, e)
	elseif u < 1 then
		return r1 + over:Lerp(p3, inOut((u - BookPath.CROSS) / (1 - BookPath.CROSS))), size1
	end
	return to, size1
end

-- a ribbon (Beam) from the spine's head to a bookmark's head: out of the spine along `out` until clear of the front,
-- then down into the tab from above it (up: the tab's up). Returns the Beam's two attachment frames (X axis: the curve's
-- way), curve sizes, and the bend out of the spine (where a bookmark comes out)
function BookPath.ribbon(head: Vector3, out: Vector3, tabHead: Vector3, up: Vector3, n: Vector3, front: number, width: number): (CFrame, number, CFrame, number, Vector3)
	local need = front + width / 2 + BookPath.PAD + BookPath.LEAD - head:Dot(n)
	local k = math.max(0.1, need / math.max(0.2, out:Dot(n)))
	local p1 = head + out * k
	local p2 = BookPath.outFront(tabHead + up * 0.5, n, front, width / 2)
	local a0 = CFrame.fromMatrix(head, out, (if math.abs(out:Dot(up)) < 0.99 then up else n):Cross(out).Unit:Cross(out))
	local d1 = tabHead - p2
	local x1 = if d1.Magnitude > 1e-3 then d1.Unit else -up
	local a1 = CFrame.fromMatrix(tabHead, x1, (if math.abs(x1:Dot(n)) < 0.99 then n else up):Cross(x1).Unit:Cross(x1))
	return a0, k * 0.75, a1, d1.Magnitude * 0.75, p1 -- (a Beam's control points: 3/4 of the way to each bend)
end

-- a cubic Bezier point (the Beam's curve, for the measure)
function BookPath.bezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local s = 1 - t
	return s * s * s * p0 + 3 * s * s * t * p1 + 3 * s * t * t * p2 + t * t * t * p3
end

do -- self-check: a flat book at z <= 0 (front 0, n +Z); a page from in it to beside it never dips into it
	local n = Vector3.zAxis
	local from = CFrame.new(0, 0, 0.03) -- (on its face: its back at 0.01)
	local to = CFrame.new(3, 1, -0.3) * CFrame.Angles(0, 0, 0.3)
	local size = Vector3.new(0.9, 1.2, 0.04)
	local f = 0
	for i = 0, 100 do
		local cf, sz = BookPath.peel(from, to, size, size * 1.1, i / 100, n, f, Vector3.yAxis)
		local reach = math.abs(cf.RightVector.Z) * sz.X / 2 + math.abs(cf.UpVector.Z) * sz.Y / 2 + math.abs(cf.LookVector.Z) * sz.Z / 2
		if math.abs(cf.Position.X) < 2 + sz.Magnitude / 2 then -- (over the book: wholly in front of it)
			assert(cf.Position.Z - reach >= f - 1e-6, "[BookPath] a page dips into the book at " .. i)
		end
	end
	local a, b = BookPath.peel(from, to, size, size, 1, n, f, Vector3.zero)
	assert(a == to and b == size, "[BookPath] ends at its place")
	assert(BookPath.front({ { CFrame = CFrame.new(0, 0, 1), Size = Vector3.new(2, 2, 2) } }, n) == 2, "[BookPath] front")
end

return BookPath
