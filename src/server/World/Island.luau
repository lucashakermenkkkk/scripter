--!strict
-- Stepped voxel island: a disc of 20-stud cells. Each cell is a grass slab on
-- top of a column whose depth grows towards the centre, so the underside reads
-- as an inverted pixel mountain. Edge cells get a visible dirt band.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Worlds = require(ReplicatedStorage.Shared.Config.Worlds)
local Voxel = require(ReplicatedStorage.Shared.Models.Voxel)

local Island = {}

local CELL = 20
local TOP = 2
local DIRT = 6

export type Params = {
	name: string,
	textureId: string, -- "meadow", "hub"...
	frame: CFrame, -- top-surface centre; local -Z faces the hub
	radius: number,
	theme: Worlds.WorldTheme,
	seed: number,
	parent: Instance,
}

local SIDE_FACES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }
local TOP_FACE = { Enum.NormalId.Top }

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

function Island.build(params: Params): Model
	local model = Voxel.model(params.name, params.parent)
	local theme = params.theme
	local radius = params.radius
	local rng = Random.new(params.seed)
	local half = math.ceil(radius / CELL) + 1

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

	local topKey = "top_" .. params.textureId
	local sideKey = "side_" .. params.textureId
	for i = -half, half do
		for j = -half, half do
			if not solid[key(i, j)] then
				continue
			end
			local x, z = i * CELL, j * CELL
			local edge = not (
				solid[key(i + 1, j)]
				and solid[key(i - 1, j)]
				and solid[key(i, j + 1)]
				and solid[key(i, j - 1)]
			)
			local d = math.sqrt(x * x + z * z) / radius
			local depth = 8
				+ (1 - math.clamp(d, 0, 1) ^ 1.4) * 64
				+ math.noise(x * 0.09, z * 0.09, params.seed * 0.31) * 14
			depth = math.max(6, math.floor(depth / 2) * 2)

			local top = Voxel.block({
				name = "Grass",
				size = Vector3.new(CELL, TOP, CELL),
				cframe = params.frame * CFrame.new(x, -TOP / 2, z),
				color = Voxel.shade(theme.ground, rng:NextNumber(0.95, 1.05)),
				studs = true,
				parent = model,
			})
			Voxel.texture(top, topKey, 8, TOP_FACE)

			local columnTop = -TOP
			if edge then
				local dirt = Voxel.block({
					name = "Dirt",
					size = Vector3.new(CELL, DIRT, CELL),
					cframe = params.frame * CFrame.new(x, -TOP - DIRT / 2, z),
					color = Voxel.shade(theme.groundSide, rng:NextNumber(0.95, 1.05)),
					parent = model,
				})
				Voxel.texture(dirt, sideKey, 8, SIDE_FACES)
				columnTop = -TOP - DIRT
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
