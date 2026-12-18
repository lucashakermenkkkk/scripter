--!nocheck
-- Headless smoke tests for every procedural builder. Lune validates each
-- property name against the Roblox reflection database, so typos and wrong
-- enum/datatype assignments fail here instead of in Studio.
return function(t, Shim)
	local it, expect = t.it, t.expect
	local roblox = Shim.roblox
	local Worlds = Shim.require("src/shared/Config/Worlds.luau")
	local Eggs = Shim.require("src/shared/Config/Eggs.luau")
	local Pets = Shim.require("src/shared/Config/Pets.luau")
	local Ores = Shim.require("src/shared/Config/Ores.luau")
	local Tools = Shim.require("src/shared/Config/Tools.luau")
	local Secrets = Shim.require("src/shared/Config/Secrets.luau")
	local Game = Shim.require("src/shared/Config/Game.luau")

	local function countParts(root): number
		local n = 0
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
			end
		end
		return n
	end

	it("builds the whole map with every anchor", function()
		local WorldBuilder = Shim.require("src/server/World/WorldBuilder.luau")
		local parent = roblox.Instance.new("Folder")
		local anchors = WorldBuilder.build(parent)

		expect(#anchors.runes).toBe(Secrets.RUNE_COUNT)
		local seen = {}
		for _, rune in anchors.runes do
			expect(seen[rune.index]).toBe(nil)
			seen[rune.index] = true
			expect(anchors.zones[rune.zone] ~= nil).toBeTruthy()
		end
		for _, world in Worlds.list do
			expect(#anchors.nodes[world.id]).toBe(Game.NODES_PER_WORLD)
			expect(anchors.zones[world.id] ~= nil).toBeTruthy()
			expect(anchors.fieldCenter[world.id] ~= nil).toBeTruthy()
		end
		for _, egg in Eggs.list do
			expect(anchors.eggs[egg.id] ~= nil).toBeTruthy()
		end
		expect(#anchors.sellPads).toBe(#Worlds.list)
		expect(#anchors.portals).toBe(#Worlds.list * 2)
		expect(anchors.forge.Magnitude).toBeGreaterThan(1)
		expect(anchors.monument ~= nil).toBeTruthy()
		expect(#anchors.meteorSpots).toBeGreaterThan(7)

		-- every rune sits on its own zone's island disc
		for _, rune in anchors.runes do
			local zone = anchors.zones[rune.zone]
			local flat =
				roblox.Vector3.new(rune.position.X - zone.center.X, 0, rune.position.Z - zone.center.Z)
			expect(flat.Magnitude).toBeLessThan(zone.radius)
		end

		local parts = countParts(parent)
		expect(parts).toBeGreaterThan(2000)
		expect(parts).toBeLessThan(20000)
		local tags =
			{ "SellPad", "PickaxeShop", "BackpackShop", "EggStand", "Portal", "OreField", "Rune", "Forge" }
		local counts = {}
		for _, d in parent:GetDescendants() do
			for _, tagName in tags do
				if d:HasTag(tagName) then
					counts[tagName] = (counts[tagName] or 0) + 1
				end
			end
		end
		expect(counts.Rune).toBe(46)
		expect(counts.OreField).toBe(8)
		expect(counts.EggStand).toBe(#Eggs.list)
		expect(counts.Forge).toBe(1)
		print(`    map: {parts} parts`)
	end)

	it("builds every pet in every tier, including the unique pet", function()
		local PetModels = Shim.require("src/shared/Models/PetModels.luau")
		for _, def in Pets.list do
			for tier = 0, Pets.MAX_TIER do
				local model = PetModels.build(def, tier, def.level)
				expect(model.PrimaryPart ~= nil).toBeTruthy()
				expect(countParts(model)).toBeGreaterThan(4)
			end
		end
		local unique = PetModels.build(Pets.byId[Pets.UNIQUE_PET], 0, 46)
		expect(unique:GetAttribute("Level")).toBe(46)
	end)

	it("builds every egg, ore node and pickaxe", function()
		local EggModels = Shim.require("src/shared/Models/EggModels.luau")
		local OreModels = Shim.require("src/shared/Models/OreModels.luau")
		local PickaxeModels = Shim.require("src/shared/Models/PickaxeModels.luau")
		for _, egg in Eggs.list do
			expect(EggModels.build(egg).PrimaryPart ~= nil).toBeTruthy()
		end
		local rng = Shim.Random.new(46)
		for _, ore in Ores.list do
			local model = OreModels.build(ore, roblox.Vector3.new(0, 0, 0), rng)
			expect(model:GetAttribute("OreId")).toBe(ore.id)
		end
		for tier = 1, #Tools.pickaxes do
			local tool = PickaxeModels.buildTool(tier)
			expect(tool:FindFirstChild("Handle") ~= nil).toBeTruthy()
		end
	end)
end
