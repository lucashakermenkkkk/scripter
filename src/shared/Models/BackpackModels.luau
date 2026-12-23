--!strict
-- Backpacks, worn on the back and shown as shop / HUD icons. Every tier has
-- its own Blender mesh (assets/models/bag_<tier>.fbx); until it is loaded a
-- small voxel version stands in. Model space: the wearer's back is the plane
-- z = 0 and the bag grows towards +Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Tools = require(Shared.Config.Tools)
local MeshLibrary = require(Shared.Models.MeshLibrary)
local Voxel = require(Shared.Models.Voxel)

local BackpackModels = {}

local STRAP = Color3.fromRGB(74, 50, 34)
local SILVER = Color3.fromRGB(200, 202, 214)
local GOLD = Color3.fromRGB(236, 190, 80)
local TEMPLE_WORLD = 7 -- Olympus bags have gold fittings

function BackpackModels.build(tier: number): Model
	local def = Tools.backpacks[math.clamp(math.floor(tier), 1, #Tools.backpacks)]
	local model = Voxel.model("MinerBackpack")
	model:SetAttribute("Tier", def.tier)

	local root = Voxel.block({
		name = "Root",
		size = Vector3.new(0.4, 0.4, 0.4),
		cframe = CFrame.identity,
		color = STRAP,
		transparency = 1,
		anchored = false,
		canCollide = false,
		castShadow = false,
		parent = model,
	})
	root.Massless = true
	root.CanQuery = false
	root.CanTouch = false
	model.PrimaryPart = root

	local plastic = Enum.Material.SmoothPlastic
	local body = Voxel.vivid(def.color)
	local looks: { [string]: { any } } = {
		body = { body, plastic },
		flap = { Voxel.shade(body, 0.72), plastic },
		strap = { STRAP, plastic },
		accent = { def.accent, plastic },
		glow = { def.accent, Enum.Material.Neon },
		metal = { if Tools.worldIndex(def.tier) == TEMPLE_WORLD then GOLD else SILVER, Enum.Material.Metal },
	}

	local mesh, parts = MeshLibrary.fit(`bag_{def.tier}`, 1, CFrame.identity)
	if mesh then
		for _, part in parts do
			local look = looks[MeshLibrary.role(part)] or looks.body
			part.Color = look[1]
			part.Material = look[2]
			part.CanQuery = false
			part.Parent = model
			if part.Material == Enum.Material.Neon then
				Voxel.blink(part, 0.7)
			end
		end
		mesh:Destroy()
		model:SetAttribute("Mesh", true)
	else
		-- grows with the slot inside its world, like the meshes do
		local slot = (def.tier - 1) % Tools.PER_WORLD + 1
		local k = 0.7 + slot * 0.1
		for _, piece in
			{
				{ "body", Vector3.new(1.45, 1.6, 0.8) * k, Vector3.new(0, 0, 0.4) * k },
				{ "flap", Vector3.new(1.55, 0.5, 0.9) * k, Vector3.new(0, 0.6, 0.43) * k },
				{ "accent", Vector3.new(0.8, 0.5, 0.2) * k, Vector3.new(0, -0.35, 0.88) * k },
				{ "metal", Vector3.new(0.25, 0.2, 0.1) * k, Vector3.new(0, 0.3, 0.92) * k },
			}
		do
			local look = looks[piece[1] :: string]
			local part = Voxel.block({
				name = piece[1] :: string,
				size = piece[2] :: Vector3,
				cframe = CFrame.new(piece[3] :: Vector3),
				color = look[1],
				material = look[2],
				anchored = false,
				canCollide = false,
				parent = model,
			})
			part.Massless = true
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	Voxel.weldAll(model, root)
	return model
end

return BackpackModels
