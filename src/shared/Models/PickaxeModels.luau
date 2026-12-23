--!strict
-- Pickaxe Tool for every tier: the Blender mesh when it is loaded
-- (MeshLibrary), otherwise the voxel version. The Handle part is the same in
-- both, so the grip and swing animation never change.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tools = require(ReplicatedStorage.Shared.Config.Tools)
local MeshLibrary = require(script.Parent.MeshLibrary)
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

	local mesh, meshParts = MeshLibrary.fit("pick_" .. def.mesh, 1, handle.CFrame)
	if mesh then
		handle.Transparency = 1
		local head = Voxel.vivid(def.head)
		local roles: { [string]: { any } } = {
			handle = { def.handle, Enum.Material.SmoothPlastic },
			grip = { Voxel.shade(def.handle, 0.7), Enum.Material.SmoothPlastic },
			head = { head, Enum.Material.SmoothPlastic },
			headDark = { Voxel.shade(head, 0.78), Enum.Material.SmoothPlastic },
			glow = { head, if def.glow then Enum.Material.Neon else Enum.Material.SmoothPlastic },
			gem = {
				if tier < 5 then Color3.new(1, 1, 1) else Voxel.shade(head, 1.25),
				if def.glow then Enum.Material.Neon else Enum.Material.Glass,
			},
			metal = { Color3.fromRGB(200, 202, 214), Enum.Material.Metal },
		}
		for _, part in meshParts do
			local role = MeshLibrary.role(part)
			local look = roles[role] or roles.head
			part.Color = look[1]
			part.Material = look[2]
			part.Parent = tool
			if role == "gem" or part.Material == Enum.Material.Neon then
				Voxel.blink(part, if role == "gem" then 1.3 else 0.9)
			end
		end
		mesh:Destroy()
		Voxel.weldAll(tool, handle)
		if def.glow then
			Voxel.light(handle, def.head, 6, 1)
		end
		tool:SetAttribute("Mesh", true)
		return tool
	end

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
		if part.Material == Enum.Material.Neon then
			Voxel.blink(part, 0.9)
		end
	end
	Voxel.weldAll(tool, handle)
	if def.glow then
		Voxel.light(handle, def.head, 6, 1)
	end
	return tool
end

return PickaxeModels
