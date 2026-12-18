--!strict
-- Voxel pickaxe Tool for every tier.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tools = require(ReplicatedStorage.Shared.Config.Tools)
local Voxel = require(script.Parent.Voxel)

local PickaxeModels = {}

function PickaxeModels.buildTool(tier: number): Tool
	local def = Tools.pickaxes[math.clamp(tier, 1, #Tools.pickaxes)]
	local tool = Instance.new("Tool")
	tool.Name = def.name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ToolTip = "Click ores to mine!"
	tool.Grip = CFrame.new(0, -1.1, 0)
	tool:SetAttribute("Tier", tier)

	local handle = Voxel.block({
		name = "Handle",
		size = Vector3.new(0.4, 3.4, 0.4),
		cframe = CFrame.new(),
		color = def.handle,
		anchored = false,
		canCollide = false,
		parent = tool,
	})
	handle.Massless = true

	local headMaterial = if def.glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local pieces = {
		-- center block, arms, and downward-pointing tips (pixel pick head)
		{ Vector3.new(0.7, 0.7, 0.7), Vector3.new(0, 1.55, 0), def.head, Enum.Material.SmoothPlastic },
		{ Vector3.new(0.5, 0.5, 1.1), Vector3.new(0, 1.65, -0.85), def.head, Enum.Material.SmoothPlastic },
		{ Vector3.new(0.5, 0.5, 1.1), Vector3.new(0, 1.65, 0.85), def.head, Enum.Material.SmoothPlastic },
		{ Vector3.new(0.45, 0.6, 0.45), Vector3.new(0, 1.3, -1.45), def.head, headMaterial },
		{ Vector3.new(0.45, 0.6, 0.45), Vector3.new(0, 1.3, 1.45), def.head, headMaterial },
		{
			Vector3.new(0.5, 0.35, 0.5),
			Vector3.new(0, -1.6, 0),
			Voxel.shade(def.handle, 0.7),
			Enum.Material.SmoothPlastic,
		},
	}
	for _, piece in pieces do
		local part = Voxel.block({
			name = "Head",
			size = piece[1],
			cframe = CFrame.new(piece[2]),
			color = piece[3],
			material = piece[4],
			anchored = false,
			canCollide = false,
			parent = tool,
		})
		part.Massless = true
	end
	Voxel.weldAll(tool, handle)
	if def.glow then
		Voxel.light(handle, def.head, 6, 1)
	end
	return tool
end

return PickaxeModels
