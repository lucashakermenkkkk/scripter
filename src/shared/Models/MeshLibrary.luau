--!strict
-- Blender-made mesh models (tools/blender/build_models.py), uploaded with
-- tools/upload_assets.py and loaded by the server's MeshService into
-- ReplicatedStorage.Meshes. Every model is a set of MeshParts named after a
-- colour ROLE ("primary", "accent", "shell", ...); the model factories paint
-- them at runtime, so Golden/Rainbow tiers and per-pet colours keep working.
--
-- Until a mesh is available (nothing uploaded, still loading, Studio offline)
-- the factories keep using their voxel builders: callers never need to care.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MeshInfo = require(Shared.Config.MeshInfo)
local Signal = require(Shared.Util.Signal)

local MeshLibrary = {}

MeshLibrary.FOLDER = "Meshes"
-- Extra turn (radians, around Y) applied to every mesh. The Roblox FBX
-- importer turns the export 180 degrees (pet faces land on +Z and the
-- MeshInfo centres come out mirrored in Z), so math.pi puts them back.
MeshLibrary.YAW = math.pi
-- Fires (debounced) when templates arrive, so already-built models can swap.
MeshLibrary.Changed = Signal.new() :: Signal.Signal<>

-- Where the Meshes folder lives. A function so headless tests can point it
-- at a plain Folder.
function MeshLibrary.container(): Instance
	return ReplicatedStorage
end

local function folder(): Instance?
	return MeshLibrary.container():FindFirstChild(MeshLibrary.FOLDER)
end

function MeshLibrary.template(key: string): Model?
	local meshes = folder()
	local template = meshes and meshes:FindFirstChild(key)
	if template and template:IsA("Model") and MeshInfo[key] then
		return template
	end
	return nil
end

function MeshLibrary.has(key: string): boolean
	return MeshLibrary.template(key) ~= nil
end

-- Role of a mesh part from its name: the leading letters, so "glowAccent",
-- "glowAccent.001" and "glowAccent_Mesh" all read as "glowAccent".
function MeshLibrary.role(part: BasePart): string
	return string.match(part.Name, "^(%a+)") or part.Name
end

-- Clone of the template, scaled and placed so that its bounds match what the
-- Blender export measured (MeshInfo: size and centre at scale 1), relative to
-- `origin`. Returns the model and its parts, or nil when there is no mesh.
function MeshLibrary.fit(key: string, scale: number, origin: CFrame?): (Model?, { BasePart })
	local template = MeshLibrary.template(key)
	local info = MeshInfo[key]
	if not template or not info then
		return nil, {}
	end
	local model = template:Clone()
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		elseif d:IsA("SurfaceAppearance") then
			d:Destroy() -- colours come from the role, not from import materials
		end
	end
	if #parts == 0 then
		model:Destroy()
		return nil, {}
	end
	local boxFrame, boxSize = model:GetBoundingBox()
	local measured = math.max(boxSize.X, boxSize.Y, boxSize.Z)
	local wanted = math.max(info.size.X, info.size.Y, info.size.Z) * scale
	local factor = if measured > 1e-4 then wanted / measured else 1
	local target = (origin or CFrame.identity)
		* CFrame.new(info.center * scale)
		* CFrame.Angles(0, MeshLibrary.YAW, 0)
	local center = CFrame.new(boxFrame.Position)
	for _, part in parts do
		local relative = center:ToObjectSpace(part.CFrame)
		part.Size = part.Size * factor
		part.CFrame = target * CFrame.new(relative.Position * factor) * relative.Rotation
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.Massless = true
		if part:IsA("MeshPart") then
			part.TextureID = ""
		end
	end
	return model, parts
end

-- Watches the Meshes folder (created by the server) and fires Changed once
-- per burst of arrivals.
local watching = false
function MeshLibrary.watch()
	if watching then
		return
	end
	watching = true
	task.spawn(function()
		local meshes: Instance? = nil
		for _ = 1, 120 do
			meshes = folder()
			if meshes then
				break
			end
			task.wait(0.5)
		end
		if not meshes then
			return
		end
		local pending = false
		meshes.ChildAdded:Connect(function()
			if pending then
				return
			end
			pending = true
			task.delay(1, function()
				pending = false
				MeshLibrary.Changed:Fire()
			end)
		end)
		if #meshes:GetChildren() > 0 then
			MeshLibrary.Changed:Fire()
		end
	end)
end

return MeshLibrary
