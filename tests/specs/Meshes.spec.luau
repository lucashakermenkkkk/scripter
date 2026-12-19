--!nocheck
-- Blender meshes: with fake templates in the Meshes folder, every factory
-- swaps its voxel body for the mesh, fits it to MeshInfo, paints it by role,
-- and falls back to voxels again when the template is gone. MeshService
-- loads assets through an injectable loader and swaps eggs on the stands.
return function(t, Shim)
	local it, expect = t.it, t.expect
	local roblox = Shim.roblox
	local Vector3, CFrame, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3

	local MeshLibrary = Shim.require("src/shared/Models/MeshLibrary.luau")
	local MeshInfo = Shim.require("src/shared/Config/MeshInfo.luau")
	local Pets = Shim.require("src/shared/Config/Pets.luau")
	local Eggs = Shim.require("src/shared/Config/Eggs.luau")
	local PetModels = Shim.require("src/shared/Models/PetModels.luau")
	local PickaxeModels = Shim.require("src/shared/Models/PickaxeModels.luau")
	local EggModels = Shim.require("src/shared/Models/EggModels.luau")
	local Voxel = Shim.require("src/shared/Models/Voxel.luau")

	-- an isolated container (restored at the end so later specs see no meshes)
	local previousContainer = MeshLibrary.container
	local container = roblox.Instance.new("Folder")
	MeshLibrary.container = function()
		return container
	end
	local meshes = roblox.Instance.new("Folder")
	meshes.Name = MeshLibrary.FOLDER
	meshes.Parent = container

	-- a template in "import units": 3x bigger and far from the origin
	local function template(key, roles)
		local model = roblox.Instance.new("Model")
		model.Name = key
		for i, role in roles do
			local part = roblox.Instance.new("Part")
			part.Name = role
			part.Size = Vector3.new(3, 3, 3) * (1 / i)
			part.CFrame = CFrame.new(100 + i, 50 + i * 2, -30)
			part.Parent = model
		end
		model.Parent = meshes
		return model
	end

	local function near(a, b, tolerance)
		return (a - b).Magnitude <= (tolerance or 0.05)
	end

	it("names roles from mesh part names", function()
		local part = roblox.Instance.new("Part")
		for name, role in { ["glowAccent.001"] = "glowAccent", primary = "primary", ["eye_Mesh"] = "eye" } do
			part.Name = name
			expect(MeshLibrary.role(part)).toBe(role)
		end
	end)

	it("builds a pet from its mesh, fitted and painted by role", function()
		local bunny = Pets.byId.bunny
		expect(PetModels.build(bunny, 0, bunny.level):GetAttribute("Mesh")).toBe(nil)
		template("pet_bunny", { "primary", "eye", "glowAccent", "gold" })

		local model = PetModels.build(bunny, 0, bunny.level)
		expect(model:GetAttribute("Mesh")).toBe(true)
		local scale = (bunny.look.scale or 1) * 0.85
		local info = MeshInfo.pet_bunny
		local root = model.PrimaryPart
		local parts = {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d ~= root then
				parts[d.Name] = d
			end
		end
		expect(parts.primary.Color == Voxel.vivid(bunny.look.primary)).toBe(true)
		expect(parts.gold.Color == Color3.fromRGB(255, 200, 40)).toBe(true)
		-- effects: neon accents blink, the body rests on its own colour
		expect(
			parts.glowAccent:HasTag(Voxel.BLINK) == (parts.glowAccent.Material == roblox.Enum.Material.Neon)
		).toBe(true)
		expect(parts.primary:HasTag(Voxel.RAINBOW)).toBe(false)
		-- fitted: largest side and centre match the Blender measurements
		root.Parent = nil
		local frame, size = model:GetBoundingBox()
		root.Parent = model
		local wanted = math.max(info.size.X, info.size.Y, info.size.Z) * scale
		expect(math.abs(math.max(size.X, size.Y, size.Z) - wanted) < 0.01).toBe(true)
		expect(near(frame.Position, root.CFrame.Position + info.center * scale)).toBe(true)
		-- every mesh part is welded to the root
		local welds = 0
		for _, d in model:GetDescendants() do
			if d:IsA("WeldConstraint") then
				welds += 1
			end
		end
		expect(welds).toBe(4)

		local golden = PetModels.build(bunny, 1, bunny.level)
		for _, d in golden:GetDescendants() do
			if d.Name == "primary" then
				expect(d.Color == Color3.fromRGB(255, 200, 40)).toBe(true)
				expect(d:HasTag(Voxel.BLINK)).toBe(true) -- golden shimmer
			end
		end
		local rainbow = PetModels.build(bunny, 2, bunny.level)
		for _, d in rainbow:GetDescendants() do
			if d.Name == "primary" then
				expect(d:HasTag(Voxel.RAINBOW)).toBe(true)
			end
		end
	end)

	it("builds the pickaxe tool around an invisible handle", function()
		template("pick_3", { "handle", "head", "glow", "headDark" })
		local tool = PickaxeModels.buildTool(3)
		expect(tool:GetAttribute("Mesh")).toBe(true)
		local handle = tool:FindFirstChild("Handle")
		expect(handle ~= nil).toBe(true)
		expect(handle.Transparency).toBe(1)
		expect(tool:FindFirstChild("headDark") ~= nil).toBe(true)
		-- other tiers still use voxels
		expect(PickaxeModels.buildTool(4):GetAttribute("Mesh")).toBe(nil)
	end)

	it("MeshService loads assets and swaps the eggs already on stands", function()
		local MeshService = Shim.require("src/server/Systems/MeshService.luau")
		MeshService.init()

		local meadow = Eggs.byId.meadow_egg
		local world = roblox.Instance.new("Folder")
		local old = EggModels.build(meadow, 1.7)
		old:PivotTo(CFrame.new(10, 20, 30))
		old.PrimaryPart:AddTag("Bob")
		old.Parent = world

		-- the loader returns what InsertService would: a container model
		local loaded = MeshService.load("egg_meadow_egg", 123, function(assetId)
			expect(assetId).toBe(123)
			local box = roblox.Instance.new("Model")
			local inner = roblox.Instance.new("Model")
			inner.Name = "egg_meadow_egg.fbx"
			for _, role in { "shell", "spots" } do
				local part = roblox.Instance.new("Part")
				part.Name = role
				part.Size = Vector3.new(2, 3, 2)
				part.CFrame = CFrame.new(0, 1.5, 0)
				part.Parent = inner
			end
			inner.Parent = box
			return box
		end)
		expect(loaded).toBe(true)
		expect(MeshLibrary.has("egg_meadow_egg")).toBe(true)
		-- a failing asset only warns (captured here so other specs stay clean)
		local previousWarn, warned = Shim.onWarn, nil
		Shim.onWarn = function(message)
			warned = message
		end
		expect(MeshService.load("egg_nope", 1, function()
			error("asset not found")
		end)).toBe(false)
		Shim.onWarn = previousWarn
		expect(string.find(warned or "", "egg_nope", 1, true) ~= nil).toBe(true)

		MeshService.refreshEggs(world)
		local eggs = world:GetChildren()
		expect(#eggs).toBe(1)
		local fresh = eggs[1]
		expect(fresh:GetAttribute("Mesh")).toBe(true)
		expect(fresh.PrimaryPart:HasTag("Bob")).toBe(true)
		expect(near(fresh:GetPivot().Position, Vector3.new(10, 20, 30))).toBe(true)
		for _, d in fresh:GetDescendants() do
			if d.Name == "spots" then
				expect(d.Color == Voxel.vivid(meadow.spots)).toBe(true)
			end
		end
	end)

	it("falls back to voxels when the template is removed", function()
		meshes:ClearAllChildren()
		expect(PetModels.build(Pets.byId.bunny, 0, 1):GetAttribute("Mesh")).toBe(nil)
		expect(EggModels.build(Eggs.byId.meadow_egg):GetAttribute("Mesh")).toBe(nil)
		MeshLibrary.container = previousContainer
	end)
end
