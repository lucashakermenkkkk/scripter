--!nocheck
-- No flickering: no two visible block faces may share a plane, face the same
-- way, overlap and differ in colour/material (z-fighting). Covers the whole
-- procedural map and every model factory. `lune run tools/zfight` lists the
-- offending parts when this fails.
return function(t, Shim)
	local it, expect = t.it, t.expect
	local roblox = Shim.roblox
	local ZFight = require("../lib/ZFight")

	local function check(name, issues)
		if #issues > 0 then
			print(`    {name}: {#issues} z-fighting pair(s)\n{ZFight.report(issues, 12)}`)
		end
		expect(#issues).toBe(0)
	end

	local function perModel(folder)
		local issues = {}
		for _, child in folder:GetChildren() do
			for _, issue in ZFight.scan(child) do
				table.insert(issues, issue)
			end
		end
		return issues
	end

	it("the map has no z-fighting", function()
		local WorldBuilder = Shim.require("src/server/World/WorldBuilder.luau")
		local world = roblox.Instance.new("Folder")
		WorldBuilder.build(world)
		check("map", ZFight.scan(world))
	end)

	it("pets (every tier), eggs, pickaxes and ores have no z-fighting", function()
		local Pets = Shim.require("src/shared/Config/Pets.luau")
		local PetModels = Shim.require("src/shared/Models/PetModels.luau")
		local pets = roblox.Instance.new("Folder")
		for _, def in Pets.list do
			for tier = 0, 2 do
				PetModels.build(def, tier, def.level).Parent = pets
			end
		end
		check("pets", perModel(pets))

		local Eggs = Shim.require("src/shared/Config/Eggs.luau")
		local EggModels = Shim.require("src/shared/Models/EggModels.luau")
		local eggs = roblox.Instance.new("Folder")
		for _, egg in Eggs.list do
			EggModels.build(egg).Parent = eggs
		end
		check("eggs", perModel(eggs))

		local Tools = Shim.require("src/shared/Config/Tools.luau")
		local PickaxeModels = Shim.require("src/shared/Models/PickaxeModels.luau")
		local picks = roblox.Instance.new("Folder")
		for tier = 1, #Tools.pickaxes do
			PickaxeModels.buildTool(tier).Parent = picks
		end
		check("pickaxes", perModel(picks))

		local Ores = Shim.require("src/shared/Config/Ores.luau")
		local OreModels = Shim.require("src/shared/Models/OreModels.luau")
		local ores = roblox.Instance.new("Folder")
		local rng = Shim.Random.new(46)
		for i, ore in Ores.list do
			OreModels.build(ore, roblox.Vector3.new(i * 40, 0, 0), rng).Parent = ores
		end
		check("ores", perModel(ores))
	end)

	it("the detector catches a flickering pair and ignores hidden ones", function()
		local root = roblox.Instance.new("Model")
		local function block(size, position, color)
			local part = roblox.Instance.new("Part")
			part.Size = size
			part.CFrame = roblox.CFrame.new(position)
			part.Color = color
			part.Parent = root
			return part
		end
		local red, blue = roblox.Color3.new(1, 0, 0), roblox.Color3.new(0, 0, 1)
		-- a thin plate flush with the front of a box: flickers
		block(roblox.Vector3.new(4, 4, 4), roblox.Vector3.new(0, 0, 0), red)
		block(roblox.Vector3.new(2, 2, 0.2), roblox.Vector3.new(0, 0, -1.9), blue)
		expect(#ZFight.scan(root)).toBe(1)
		-- pushed 0.05 studs forward: fine
		root:GetChildren()[2].CFrame = roblox.CFrame.new(0, 0, -1.95)
		expect(#ZFight.scan(root)).toBe(0)
	end)
end
