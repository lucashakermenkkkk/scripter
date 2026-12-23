--!strict
-- Keeps the pickaxe Tool in every character's hands and the backpack on their
-- back matching the profile's tiers (after spawning, buying an upgrade or rebirthing).
-- Purely cosmetic: mining damage is always computed from the profile.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeshLibrary = require(ReplicatedStorage.Shared.Models.MeshLibrary)
local Tools = require(ReplicatedStorage.Shared.Config.Tools)
local BackpackModels = require(ReplicatedStorage.Shared.Models.BackpackModels)
local PickaxeModels = require(ReplicatedStorage.Shared.Models.PickaxeModels)
local DataService = require(script.Parent.DataService)

local ToolService = {}

local CHECK_INTERVAL = 1

local function currentTool(character: Model): Tool?
	for _, child in character:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("Tier") ~= nil then
			return child
		end
	end
	return nil
end

-- The bag rides on the UpperTorso (or the root part of a bare test rig).
local function syncBackpack(character: Model, tier: number)
	local worn = character:FindFirstChild("MinerBackpack")
	local wantsMesh = MeshLibrary.has(`bag_{tier}`)
	if worn then
		if worn:GetAttribute("Tier") == tier and (worn:GetAttribute("Mesh") == true) == wantsMesh then
			return
		end
		worn:Destroy()
	end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	local bag = BackpackModels.build(tier)
	local root = bag.PrimaryPart :: BasePart
	bag:PivotTo(torso.CFrame * CFrame.new(0, 0, torso.Size.Z / 2))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = root
	weld.Parent = root
	bag.Parent = character
end

function ToolService.sync(player: Player)
	local character = player.Character
	local profile = DataService.get(player)
	if not character or not profile then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	syncBackpack(character, profile.backpack)
	local tool = currentTool(character)
	local wantsMesh =
		MeshLibrary.has("pick_" .. Tools.pickaxes[math.clamp(profile.pickaxe, 1, #Tools.pickaxes)].mesh)
	if
		tool
		and tool:GetAttribute("Tier") == profile.pickaxe
		and (tool:GetAttribute("Mesh") == true) == wantsMesh
	then
		return
	end
	if tool then
		tool:Destroy()
	end
	-- Drop stray copies left in the Backpack.
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, child in backpack:GetChildren() do
			if child:IsA("Tool") and child:GetAttribute("Tier") ~= nil then
				child:Destroy()
			end
		end
	end
	local newTool = PickaxeModels.buildTool(profile.pickaxe)
	newTool.Parent = character
end

function ToolService.start()
	task.spawn(function()
		while true do
			task.wait(CHECK_INTERVAL)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(ToolService.sync, player)
				if not ok then
					warn(`[ToolService] {player.Name}: {err}`)
				end
			end
		end
	end)
end

return ToolService
