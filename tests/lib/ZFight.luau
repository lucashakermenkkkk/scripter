--!nocheck
-- Z-fighting detector. Two block faces that lie in the same plane, face the
-- same way, overlap and differ in colour/material make the GPU alternate
-- between them every frame ("blocks that keep changing colour"). This scans
-- every visible block of a tree, buckets faces by plane, and reports each
-- overlapping pair whose overlap is not hidden inside a third block.
--
--   local ZFight = require("tests/lib/ZFight")
--   local issues = ZFight.scan(root)   -- { {a, b, normal, point}, ... }
--   print(ZFight.report(issues))

local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local Enum = roblox.Enum

local ZFight = {}

local PLANE_TOLERANCE = 0.012 -- studs: closer than this flickers at distance
local OVERLAP_EPSILON = 0.02 -- ignore faces that merely touch at an edge
local OCCLUSION_STEP = 0.06 -- probe this far in front of the face
local CELL = 16

local function isBlock(part): boolean
	if not part:IsA("BasePart") or part:IsA("MeshPart") or part:IsA("UnionOperation") then
		return false
	end
	if part:IsA("Part") and part.Shape ~= Enum.PartType.Block then
		return false
	end
	if part:IsA("WedgePart") or part:IsA("CornerWedgePart") or part:IsA("TrussPart") then
		return false
	end
	return part.Transparency < 1
end

local function axes(cf)
	return cf.RightVector, cf.UpVector, -cf.LookVector
end

-- The six faces of a block as { n, center, u, v, hu, hv }.
local function faces(part)
	local cf, size = part.CFrame, part.Size
	local x, y, z = axes(cf)
	local list = {}
	local specs = {
		{ x, size.X, y, size.Y, z, size.Z },
		{ y, size.Y, x, size.X, z, size.Z },
		{ z, size.Z, x, size.X, y, size.Y },
	}
	for _, s in specs do
		for _, sign in { 1, -1 } do
			local n = s[1] * sign
			table.insert(list, {
				n = n,
				center = cf.Position + n * (s[2] / 2),
				u = s[3],
				hu = s[4] / 2,
				v = s[5],
				hv = s[6] / 2,
			})
		end
	end
	return list
end

local function q(value: number, step: number): number
	return math.floor(value / step + 0.5)
end

local function normalKey(n): string
	return `{q(n.X, 0.001)},{q(n.Y, 0.001)},{q(n.Z, 0.001)}`
end

-- 2D separating-axis test of two rectangles lying in one plane. Returns the
-- smallest penetration across the candidate axes (<= 0 means no overlap).
local function overlap(a, b): number
	local delta = b.center - a.center
	local smallest = math.huge
	for _, w in { a.u, a.v, b.u, b.v } do
		local ra = a.hu * math.abs(a.u:Dot(w)) + a.hv * math.abs(a.v:Dot(w))
		local rb = b.hu * math.abs(b.u:Dot(w)) + b.hv * math.abs(b.v:Dot(w))
		local depth = ra + rb - math.abs(delta:Dot(w))
		if depth < smallest then
			smallest = depth
		end
	end
	return smallest
end

local function looksDifferent(a, b): boolean
	if a.Material ~= b.Material then
		return true
	end
	if math.abs(a.Transparency - b.Transparency) > 0.01 then
		return true
	end
	local ca, cb = a.Color, b.Color
	return math.abs(ca.R - cb.R) + math.abs(ca.G - cb.G) + math.abs(ca.B - cb.B) > 0.02
end

local function inside(part, point): boolean
	local localPoint = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2
	return math.abs(localPoint.X) < half.X
		and math.abs(localPoint.Y) < half.Y
		and math.abs(localPoint.Z) < half.Z
end

local function cellKey(x: number, y: number, z: number): string
	return `{x},{y},{z}`
end

function ZFight.scan(root)
	local blocks = {}
	local consider = if root:IsA("BasePart")
		then { root, table.unpack(root:GetDescendants()) }
		else root:GetDescendants()
	for _, d in consider do
		if isBlock(d) then
			table.insert(blocks, d)
		end
	end

	-- spatial grid of solid blocks for the occlusion probe
	local grid = {}
	for _, part in blocks do
		local cf, half = part.CFrame, part.Size / 2
		local x, y, z = axes(cf)
		local extent = Vector3.new(
			math.abs(x.X) * half.X + math.abs(y.X) * half.Y + math.abs(z.X) * half.Z,
			math.abs(x.Y) * half.X + math.abs(y.Y) * half.Y + math.abs(z.Y) * half.Z,
			math.abs(x.Z) * half.X + math.abs(y.Z) * half.Y + math.abs(z.Z) * half.Z
		)
		local lo, hi = cf.Position - extent, cf.Position + extent
		for gx = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do
			for gy = math.floor(lo.Y / CELL), math.floor(hi.Y / CELL) do
				for gz = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
					local key = cellKey(gx, gy, gz)
					local bucket = grid[key]
					if not bucket then
						bucket = {}
						grid[key] = bucket
					end
					table.insert(bucket, part)
				end
			end
		end
	end
	local function hidden(point, a, b): boolean
		local bucket =
			grid[cellKey(math.floor(point.X / CELL), math.floor(point.Y / CELL), math.floor(point.Z / CELL))]
		if not bucket then
			return false
		end
		for _, part in bucket do
			if part ~= a and part ~= b and part.Transparency == 0 and inside(part, point) then
				return true
			end
		end
		return false
	end

	-- bucket faces by (normal, plane offset)
	local planes = {}
	for _, part in blocks do
		for _, face in faces(part) do
			face.part = part
			local offset = q(face.n:Dot(face.center), PLANE_TOLERANCE)
			local key = normalKey(face.n) .. "|" .. offset
			local bucket = planes[key]
			if not bucket then
				bucket = { faces = {}, n = face.n, offset = offset }
				planes[key] = bucket
			end
			table.insert(bucket.faces, face)
		end
	end

	local issues = {}
	local seen = {}
	local function compare(list1, list2, same: boolean)
		for i, a in list1 do
			for j = if same then i + 1 else 1, #list2 do
				local b = list2[j]
				if
					a.part ~= b.part
					and math.abs(a.n:Dot(b.center) - a.n:Dot(a.center)) <= PLANE_TOLERANCE
				then
					if looksDifferent(a.part, b.part) and overlap(a, b) > OVERLAP_EPSILON then
						-- probe in front of the smaller face's centre
						local small = if a.hu * a.hv <= b.hu * b.hv then a else b
						local big = if small == a then b else a
						local point = small.center
						local d = point - big.center
						local cu = math.clamp(d:Dot(big.u), -big.hu, big.hu)
						local cv = math.clamp(d:Dot(big.v), -big.hv, big.hv)
						point = (big.center + big.u * cu + big.v * cv):Lerp(small.center, 0.5)
						-- five probes in front of the overlap; it only flickers on
						-- screen if most of them are out in the open
						local covered = 0
						for _, offset in
							{ { 0, 0 }, { 0.3, 0.3 }, { -0.3, 0.3 }, { 0.3, -0.3 }, { -0.3, -0.3 } }
						do
							local probe = point
								+ small.u * (offset[1] * small.hu)
								+ small.v * (offset[2] * small.hv)
								+ a.n * OCCLUSION_STEP
							if hidden(probe, a.part, b.part) then
								covered += 1
							end
						end
						local pairKey = if a.part:GetFullName() < b.part:GetFullName()
							then tostring(a.part) .. tostring(b.part)
							else tostring(b.part) .. tostring(a.part)
						if not seen[pairKey] and covered < 3 then
							seen[pairKey] = true
							table.insert(issues, { a = a.part, b = b.part, normal = a.n, point = point })
						end
					end
				end
			end
		end
	end
	for key, bucket in planes do
		compare(bucket.faces, bucket.faces, true)
		-- neighbour offset bucket (plane tolerance straddling a rounding edge)
		local nextKey = normalKey(bucket.n) .. "|" .. (bucket.offset + 1)
		local neighbour = planes[nextKey]
		if neighbour then
			compare(bucket.faces, neighbour.faces, false)
		end
		local _ = key
	end
	return issues
end

-- "Model/PartName" for readable reports.
local function label(part): string
	local model = part:FindFirstAncestorOfClass("Model")
	local owner = if model then model.Name else (part.Parent and part.Parent.Name or "?")
	return `{owner}/{part.Name}`
end

function ZFight.report(issues, limit: number?): string
	local groups = {}
	local order = {}
	for _, issue in issues do
		local la, lb = label(issue.a), label(issue.b)
		local key = if la < lb then `{la} × {lb}` else `{lb} × {la}`
		if not groups[key] then
			groups[key] = { count = 0, sample = issue.point }
			table.insert(order, key)
		end
		groups[key].count += 1
	end
	table.sort(order, function(x, y)
		return groups[x].count > groups[y].count
	end)
	local lines = {}
	for i, key in order do
		if limit and i > limit then
			table.insert(lines, `      … {#order - limit} more groups`)
			break
		end
		local p = groups[key].sample
		table.insert(
			lines,
			string.format("      %4d  %s  (e.g. %.1f, %.1f, %.1f)", groups[key].count, key, p.X, p.Y, p.Z)
		)
	end
	return table.concat(lines, "\n")
end

return ZFight
