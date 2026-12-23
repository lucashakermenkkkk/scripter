--!strict
-- Stepped brick island: a disc of 20-stud cells. Each cell is a studded
-- plastic slab (a classic baseplate) on top of a column whose depth grows
-- towards the centre, so the underside reads as an inverted mountain.
-- Diorama dressing (docs/DIRECAO_DE_ARTE.md): soft colour patches on the
-- grass, a thicker grass lip on the rim with blocks "dripping" over the
-- edge, two soil strata under it and loose rocks floating below.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Worlds = require(ReplicatedStorage.Shared.Config.Worlds)
local Voxel = require(ReplicatedStorage.Shared.Models.Voxel)

local Island = {}

local CELL = 20
local TOP = 2
local LIP = 1 -- extra grass depth on rim cells
local DIRT = 6
local SLOTS = 4 -- drip slots per rim side

Island.CELL = CELL

export type Params = {
	name: string,
	frame: CFrame, -- top-surface centre; local -Z faces the hub
	radius: number,
	theme: Worlds.WorldTheme,
	seed: number,
	parent: Instance,
}

-- The core of every island (the playable layout) is always solid; noise only
-- nibbles the rim so silhouettes differ between islands.
local function inside(x: number, z: number, radius: number, seed: number): boolean
	local d = math.sqrt(x * x + z * z)
	if d <= radius * 0.86 then
		return true
	end
	local n = math.noise(x * 0.045, z * 0.045, seed * 0.173)
	return d <= radius + n * 26
end

local function cellSolid(i: number, j: number, radius: number, seed: number): boolean
	return inside(i * CELL, j * CELL, radius, seed)
end

-- Grass patch tint: large soft blobs a few percent lighter or darker.
local function patch(x: number, z: number, seed: number): number
	local n = math.noise(x * 0.018, z * 0.018, seed * 0.71)
	return if n > 0.18 then 1.07 elseif n < -0.22 then 0.93 else 1
end

-- The rim cell reached walking from the centre along `angle` (island-local,
-- radians from +X towards +Z), and the axis-aligned side of it that faces the
-- void. Used to hang waterfalls exactly on an edge.
function Island.rimCell(radius: number, seed: number, angle: number): (Vector3, Vector3)
	local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local last = Vector3.zero
	local r = 0
	while r < radius + 60 do
		local i = math.floor(dir.X * r / CELL + 0.5)
		local j = math.floor(dir.Z * r / CELL + 0.5)
		if cellSolid(i, j, radius, seed) then
			last = Vector3.new(i, 0, j)
		elseif r > radius * 0.86 then
			break
		end
		r += 2
	end
	local best, bestDot = Vector3.new(1, 0, 0), -math.huge
	for _, side in
		{ Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }
	do
		local n = last + side
		if not cellSolid(n.X, n.Z, radius, seed) and side:Dot(dir) > bestDot then
			best, bestDot = side, side:Dot(dir)
		end
	end
	return last * CELL, best
end

function Island.build(params: Params): Model
	local model = Voxel.model(params.name, params.parent)
	local theme = params.theme
	local radius = params.radius
	local rng = Random.new(params.seed)
	local half = math.ceil(radius / CELL) + 1
	local dripColor = Voxel.shade(theme.ground, 0.94)
	local soilLow = Voxel.shade(theme.groundSide, 0.78)

	local solid: { [number]: boolean } = {}
	local function key(i: number, j: number): number
		return (i + 64) * 256 + (j + 64)
	end
	for i = -half, half do
		for j = -half, half do
			if inside(i * CELL, j * CELL, radius, params.seed) then
				solid[key(i, j)] = true
			end
		end
	end

	local SIDES = {
		{ di = 1, dj = 0, normal = Vector3.new(1, 0, 0), along = Vector3.new(0, 0, 1) },
		{ di = -1, dj = 0, normal = Vector3.new(-1, 0, 0), along = Vector3.new(0, 0, 1) },
		{ di = 0, dj = 1, normal = Vector3.new(0, 0, 1), along = Vector3.new(1, 0, 0) },
		{ di = 0, dj = -1, normal = Vector3.new(0, 0, -1), along = Vector3.new(1, 0, 0) },
	}

	for i = -half, half do
		for j = -half, half do
			if not solid[key(i, j)] then
				continue
			end
			local x, z = i * CELL, j * CELL
			local open = {}
			for _, side in SIDES do
				if not solid[key(i + side.di, j + side.dj)] then
					table.insert(open, side)
				end
			end
			local edge = #open > 0
			local d = math.sqrt(x * x + z * z) / radius
			local depth = 8
				+ (1 - math.clamp(d, 0, 1) ^ 1.4) * 64
				+ math.noise(x * 0.09, z * 0.09, params.seed * 0.31) * 14
			depth = math.max(6, math.floor(depth / 2) * 2)

			local grassDepth = TOP + (if edge then LIP else 0)
			Voxel.block({
				name = "Grass",
				size = Vector3.new(CELL, grassDepth, CELL),
				cframe = params.frame * CFrame.new(x, -grassDepth / 2, z),
				color = Voxel.shade(theme.ground, patch(x, z, params.seed)),
				studs = true,
				parent = model,
			})

			local columnTop = -grassDepth
			if edge then
				-- two soil strata under the lip
				local upper = DIRT * 0.5
				local lower = DIRT - upper - LIP
				Voxel.block({
					name = "Dirt",
					size = Vector3.new(CELL, upper, CELL),
					cframe = params.frame * CFrame.new(x, columnTop - upper / 2, z),
					color = theme.groundSide,
					parent = model,
				})
				Voxel.block({
					name = "Dirt",
					size = Vector3.new(CELL, lower, CELL),
					cframe = params.frame * CFrame.new(x, columnTop - upper - lower / 2, z),
					color = soilLow,
					parent = model,
				})
				columnTop = -TOP - DIRT
				-- grass dripping over each open side: one block per slot at most,
				-- kept inside its slot so neighbours never overlap
				local slot = CELL / SLOTS
				for _, side in open do
					for s = 1, SLOTS do
						if rng:NextNumber() < 0.55 then
							local w = rng:NextNumber(2.2, slot - 0.8)
							local h = rng:NextNumber(1.6, 4.2)
							local offset = (s - (SLOTS + 1) / 2) * slot
							local center = Vector3.new(x, 0, z)
								+ side.normal * (CELL / 2 + 0.35)
								+ side.along * offset
							local size = if side.normal.X ~= 0
								then Vector3.new(0.7, h, w)
								else Vector3.new(w, h, 0.7)
							local drip = Voxel.block({
								name = "Drip",
								size = size,
								cframe = params.frame * CFrame.new(center.X, -0.15 - h / 2, center.Z),
								color = dripColor,
								canCollide = false,
								castShadow = false,
								parent = model,
							})
							drip.CanQuery = false
						end
					end
				end
			end
			local columnHeight = depth - (if edge then DIRT else 0)
			if columnHeight < 0.5 then
				continue
			end
			local column = Voxel.block({
				name = "Rock",
				size = Vector3.new(CELL, columnHeight, CELL),
				cframe = params.frame * CFrame.new(x, columnTop - columnHeight / 2, z),
				color = Voxel.shade(theme.underside, rng:NextNumber(0.9, 1.06)),
				castShadow = false,
				parent = model,
			})
			column.CanCollide = false
			column.CanQuery = false
			-- dangling pixel stalactites under the deepest cells
			if d < 0.55 and rng:NextNumber() < 0.25 then
				local h = rng:NextInteger(3, 6) * 2
				Voxel.block({
					name = "Stalactite",
					size = Vector3.new(CELL * 0.5, h, CELL * 0.5),
					cframe = params.frame * CFrame.new(x, columnTop - columnHeight - h / 2, z),
					color = Voxel.shade(theme.underside, 0.85),
					canCollide = false,
					castShadow = false,
					parent = model,
				})
			end
			-- loose rocks floating just outside the rim
			if edge and rng:NextNumber() < 0.14 then
				local side = open[rng:NextInteger(1, #open)]
				local s = rng:NextNumber(3, 7)
				local p = Vector3.new(x, 0, z)
					+ side.normal * (CELL / 2 + 6 + s)
					+ side.along * rng:NextNumber(-6, 6)
				local floater = Voxel.block({
					name = "FloatingRock",
					size = Vector3.new(s, s * 0.8, s),
					cframe = params.frame
						* CFrame.new(p.X, -rng:NextNumber(10, 26), p.Z)
						* CFrame.Angles(0, rng:NextNumber(0, 1.5), 0),
					color = Voxel.shade(theme.underside, rng:NextNumber(0.85, 1.1)),
					canCollide = false,
					castShadow = false,
					parent = model,
				})
				floater.CanQuery = false
				Voxel.block({
					name = "FloatingRockTop",
					size = Vector3.new(s * 0.9, 0.6, s * 0.9),
					cframe = floater.CFrame * CFrame.new(0, s * 0.4 + 0.3, 0),
					color = theme.ground,
					canCollide = false,
					castShadow = false,
					parent = model,
				}).CanQuery =
					false
			end
		end
	end
	return model
end

-- Flat inset slab marking a special floor area (ore field, plazas).
function Island.floor(parent: Instance, frame: CFrame, size: Vector2, color: Color3, border: Color3?): Part
	local slab = Voxel.block({
		name = "Floor",
		size = Vector3.new(size.X, 0.4, size.Y),
		cframe = frame * CFrame.new(0, 0.2, 0),
		color = color,
		studs = true,
		parent = parent,
	})
	if border then
		local w, d = size.X, size.Y
		for _, spec in
			{
				{ Vector3.new(w + 2, 0.8, 1), Vector3.new(0, 0.4, -d / 2 - 0.5) },
				{ Vector3.new(w + 2, 0.8, 1), Vector3.new(0, 0.4, d / 2 + 0.5) },
				{ Vector3.new(1, 0.8, d), Vector3.new(-w / 2 - 0.5, 0.4, 0) },
				{ Vector3.new(1, 0.8, d), Vector3.new(w / 2 + 0.5, 0.4, 0) },
			}
		do
			Voxel.block({
				name = "Border",
				size = spec[1],
				cframe = frame * CFrame.new(spec[2]),
				color = border,
				studs = true,
				parent = parent,
			})
		end
	end
	return slab
end

return Island
