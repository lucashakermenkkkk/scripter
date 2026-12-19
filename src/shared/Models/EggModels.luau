--!strict
-- Voxel egg: stacked square layers form a chunky egg silhouette with pixel
-- spots. Used on egg stands (server) and in the hatch animation (client).
-- When the Blender mesh for an egg is loaded (MeshLibrary) it is used instead.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local MeshLibrary = require(script.Parent.MeshLibrary)
local Voxel = require(script.Parent.Voxel)

local EggModels = {}

-- (height offset, width) for each layer, bottom to top.
local LAYERS = {
	{ 0.0, 2.0 },
	{ 0.7, 2.6 },
	{ 1.4, 2.9 },
	{ 2.1, 2.9 },
	{ 2.8, 2.6 },
	{ 3.5, 2.1 },
	{ 4.1, 1.3 },
}
local LAYER_HEIGHT = 0.72

function EggModels.build(egg: Eggs.Egg, scale: number?): Model
	local s = scale or 1
	local model = Voxel.model(egg.name)
	local root = Voxel.block({
		name = "Root",
		size = Vector3.new(1, 1, 1) * s,
		cframe = CFrame.new(0, 2.2 * s, 0),
		color = egg.shell,
		transparency = 1,
		canCollide = false,
		parent = model,
	})
	model.PrimaryPart = root
	model:SetAttribute("EggId", egg.id)
	model:SetAttribute("Scale", s)

	local mesh, meshParts = MeshLibrary.fit("egg_" .. egg.id, s)
	if mesh then
		local glow = egg.paidRandom or egg.minRebirths > 0
		local shell, spots = Voxel.vivid(egg.shell), Voxel.vivid(egg.spots)
		local roles: { [string]: { any } } = {
			shell = { shell, Enum.Material.SmoothPlastic },
			spots = { spots, if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic },
			glow = { spots, Enum.Material.Neon },
			gold = {
				Color3.fromRGB(255, 200, 40),
				if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			},
		}
		for _, part in meshParts do
			local look = roles[MeshLibrary.role(part)] or roles.shell
			part.Color = look[1]
			part.Material = look[2]
			part.Anchored = true
			part.Parent = model
			if part.Material == Enum.Material.Neon then
				Voxel.blink(part, 0.8)
			end
		end
		mesh:Destroy()
		model:SetAttribute("Mesh", true)
		Voxel.sparkles(root, spots, if glow then 8 else 3)
		return model
	end

	for index, layer in LAYERS do
		local y, width = layer[1] * s, layer[2] * s
		Voxel.block({
			name = "Shell" .. index,
			size = Vector3.new(width, LAYER_HEIGHT * s, width),
			cframe = CFrame.new(0, y + LAYER_HEIGHT * s / 2, 0),
			color = Voxel.vivid(egg.shell),
			parent = model,
		})
	end

	-- Spots on the four sides, alternating rows.
	local spots = {
		{ 1.0, 1, 0.35 },
		{ 1.0, -1, -0.25 },
		{ 2.2, 1, -0.4 },
		{ 2.2, -1, 0.3 },
		{ 3.1, 1, 0.1 },
		{ 3.1, -1, -0.1 },
	}
	for index, spot in spots do
		local y, side, offset = spot[1] * s, spot[2], spot[3] * s
		local width = (if y < 2 * s then 2.9 else 2.6) * s
		local onX = index % 2 == 0
		local position = if onX
			then Vector3.new(side * width / 2, y, offset)
			else Vector3.new(offset, y, side * width / 2)
		local spot = Voxel.block({
			name = "Spot",
			size = Vector3.new(0.55, 0.55, 0.55) * s,
			cframe = CFrame.new(position),
			color = Voxel.vivid(egg.spots),
			material = if egg.paidRandom or egg.minRebirths > 0 then Enum.Material.Neon else nil,
			canCollide = false,
			parent = model,
		})
		if egg.paidRandom or egg.minRebirths > 0 then
			Voxel.blink(spot, 0.8)
		end
	end

	if egg.paidRandom or egg.minRebirths > 0 then
		Voxel.sparkles(root, egg.spots, 5)
	end
	return model
end

return EggModels
