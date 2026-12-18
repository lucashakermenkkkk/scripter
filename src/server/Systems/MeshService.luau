--!strict
-- Loads the Blender mesh models listed in AssetIds.models (uploaded by
-- tools/upload_assets.py) into ReplicatedStorage.Meshes, where MeshLibrary
-- picks them up on the server and on every client. Loads run in parallel and
-- never block the server: until a model arrives, its voxel version is used,
-- and egg stands swap to the mesh egg as soon as it is in.
--
-- InsertService:LoadAsset only loads assets owned by the experience's owner
-- (the same user or group set as ROBLOX_CREATOR_* when uploading).

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local AssetIds = require(Shared.AssetIds)
local Eggs = require(Shared.Config.Eggs)
local EggModels = require(Shared.Models.EggModels)
local MeshLibrary = require(Shared.Models.MeshLibrary)

local MeshService = {}

type Loader = (assetId: number) -> Instance

local folder: Folder

local function defaultLoader(assetId: number): Instance
	return InsertService:LoadAsset(assetId)
end

-- The imported model inside LoadAsset's container (or the container itself).
local function unwrap(container: Instance): Model?
	local children = container:GetChildren()
	if #children == 1 and children[1]:IsA("Model") then
		return children[1] :: Model
	end
	if container:IsA("Model") then
		return container
	end
	return nil
end

function MeshService.load(key: string, assetId: number, loader: Loader?): boolean
	if folder:FindFirstChild(key) then
		return true
	end
	local ok, result = pcall(loader or defaultLoader, assetId)
	if not ok then
		warn(`[MeshService] {key} ({assetId}) failed to load: {result}`)
		return false
	end
	local model = unwrap(result :: Instance)
	if not model then
		warn(`[MeshService] {key} ({assetId}) has no model inside`)
		return false
	end
	model.Name = key
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	model.Parent = folder
	return true
end

local function numericId(value: string): number?
	return tonumber(string.match(value, "%d+") or "")
end

-- Swap voxel eggs already standing in the world for their mesh version.
function MeshService.refreshEggs(root: Instance?)
	local world = root or Workspace:FindFirstChild("World")
	if not world then
		return
	end
	-- collect first: swapping destroys descendants we would otherwise visit
	local voxelEggs: { Model } = {}
	for _, d in world:GetDescendants() do
		if d:IsA("Model") and typeof(d:GetAttribute("EggId")) == "string" and not d:GetAttribute("Mesh") then
			table.insert(voxelEggs, d)
		end
	end
	for _, d in voxelEggs do
		local eggId = d:GetAttribute("EggId") :: string
		local egg = Eggs.byId[eggId]
		if egg and MeshLibrary.has("egg_" .. eggId) then
			local scale = d:GetAttribute("Scale")
			local fresh = EggModels.build(egg, if typeof(scale) == "number" then scale else 1)
			fresh:PivotTo(d:GetPivot())
			local oldRoot, newRoot = d.PrimaryPart, fresh.PrimaryPart
			if oldRoot and newRoot then
				for _, tagName in oldRoot:GetTags() do
					newRoot:AddTag(tagName) -- keeps the client's Bob animation
				end
			end
			fresh.Parent = d.Parent
			d:Destroy()
		end
	end
end

function MeshService.loadAll(loader: Loader?)
	local models = (AssetIds :: any).models
	if typeof(models) ~= "table" then
		return
	end
	local pending = 0
	for key, value in models do
		local assetId = if typeof(value) == "string" then numericId(value) else nil
		if typeof(key) == "string" and assetId then
			pending += 1
			task.spawn(function()
				MeshService.load(key, assetId, loader)
				pending -= 1
				if pending == 0 then
					MeshService.refreshEggs()
				end
			end)
		end
	end
end

function MeshService.init()
	local container = MeshLibrary.container()
	local existing = container:FindFirstChild(MeshLibrary.FOLDER)
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = MeshLibrary.FOLDER
		folder.Parent = container
	end
end

function MeshService.start()
	MeshService.loadAll()
end

return MeshService
