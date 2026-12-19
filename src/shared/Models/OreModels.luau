--!strict
-- Ore node: a studded pixel block in the ore's rock colour with protruding
-- gem cubes. Rarer grades are bigger, glow and sparkle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Ores = require(Shared.Config.Ores)
local Rarities = require(Shared.Config.Rarities)
local Voxel = require(script.Parent.Voxel)

local OreModels = {}

local SIZE_BY_GRADE: { [string]: number } = {
	Common = 4,
	Uncommon = 4.4,
	Rare = 4.8,
	Epic = 5.2,
	Legendary = 5.8,
	Mythic = 6.2,
	Secret = 6.6,
}

local FACES = {
	Vector3.new(1, 0, 0),
	Vector3.new(-1, 0, 0),
	Vector3.new(0, 0, 1),
	Vector3.new(0, 0, -1),
	Vector3.new(0, 1, 0),
}

function OreModels.size(ore: Ores.Ore): number
	return SIZE_BY_GRADE[ore.rarity] or 4
end

-- `origin` is the ground position the node sits on.
function OreModels.build(ore: Ores.Ore, origin: Vector3, rng: Random): Model
	local model = Voxel.model("OreNode")
	local size = OreModels.size(ore)
	local grade = Rarities.get(ore.rarity)
	local yaw = CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90 + rng:NextNumber(-8, 8)), 0)
	local center = CFrame.new(origin + Vector3.new(0, size / 2, 0)) * yaw

	local main = Voxel.block({
		name = "Main",
		size = Vector3.new(size, size, size),
		cframe = center,
		color = ore.color,
		studs = true,
		texture = ore.texture,
		textureTile = size,
		parent = model,
	})
	model.PrimaryPart = main

	-- Gem cubes poking out of the faces (the pixel "ore speckles").
	local gemMaterial = if ore.glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local count = 3 + grade.order // 2
	for i = 1, count do
		local face = FACES[((i - 1) % #FACES) + 1]
		local gemSize = size * rng:NextNumber(0.22, 0.34)
		local u = rng:NextNumber(-0.28, 0.28) * size
		local v = rng:NextNumber(-0.28, 0.28) * size
		local offset: Vector3
		if face.Y ~= 0 then
			offset = Vector3.new(u, size / 2 + gemSize * 0.2, v)
		elseif face.X ~= 0 then
			offset = Vector3.new(face.X * (size / 2 + gemSize * 0.15), v, u)
		else
			offset = Vector3.new(u, v, face.Z * (size / 2 + gemSize * 0.15))
		end
		local gem = Voxel.block({
			name = "Gem",
			size = Vector3.new(gemSize, gemSize, gemSize),
			cframe = center * CFrame.new(offset),
			color = Voxel.vivid(ore.speck),
			material = gemMaterial,
			canCollide = false,
			castShadow = false,
			parent = model,
		})
		gem.CanQuery = false
		if ore.glow then
			Voxel.blink(gem, 0.6 + (i % 4) * 0.2)
		end
	end

	if ore.glow then
		Voxel.light(main, ore.speck, 8 + grade.order * 2, 1 + grade.order * 0.2)
	end
	if grade.order >= 5 then
		Voxel.sparkles(main, ore.speck, 4 + grade.order * 2)
	end

	model:SetAttribute("OreId", ore.id)
	return model
end

-- Meteor Shower rock: charred voxel boulder with glowing cracks and fire.
function OreModels.meteor(origin: Vector3, rng: Random): Model
	local model = Voxel.model("Meteor")
	local size = 7
	local center = CFrame.new(origin + Vector3.new(0, size / 2 - 0.6, 0))
		* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local main = Voxel.block({
		name = "Main",
		size = Vector3.new(size, size * 0.85, size),
		cframe = center,
		color = Color3.fromRGB(46, 36, 40),
		studs = true,
		parent = model,
	})
	model.PrimaryPart = main
	local lava = Color3.fromRGB(255, 110, 30)
	for i = 1, 6 do
		local face = FACES[((i - 1) % #FACES) + 1]
		local w = rng:NextNumber(1.2, 2.6)
		local offset = face * (size / 2 + 0.05)
			+ Vector3.new(
				if face.X == 0 then rng:NextNumber(-2, 2) else 0,
				if face.Y == 0 then rng:NextNumber(-1.5, 1.5) else 0,
				if face.Z == 0 then rng:NextNumber(-2, 2) else 0
			)
		local crack = Voxel.block({
			name = "Crack",
			size = Vector3.new(
				if face.X ~= 0 then 0.2 else w,
				if face.Y ~= 0 then 0.2 else 0.5,
				if face.Z ~= 0 then 0.2 else w
			),
			cframe = center * CFrame.new(offset),
			color = lava,
			material = Enum.Material.Neon,
			canCollide = false,
			castShadow = false,
			parent = model,
		})
		crack.CanQuery = false
		Voxel.blink(crack, 1.4)
	end
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 8
	fire.Color = lava
	fire.SecondaryColor = Color3.fromRGB(255, 220, 90)
	fire.Parent = main
	Voxel.light(main, lava, 18, 2)
	model:SetAttribute("OreId", "meteor")
	return model
end

return OreModels
