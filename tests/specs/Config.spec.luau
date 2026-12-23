--!nocheck
-- Data integrity checks: catches typos in content tables before they ship.
return function(t, Shim)
	local it, expect = t.it, t.expect
	local Ores = Shim.require("src/shared/Config/Ores.luau")
	local Pets = Shim.require("src/shared/Config/Pets.luau")
	local Eggs = Shim.require("src/shared/Config/Eggs.luau")
	local Worlds = Shim.require("src/shared/Config/Worlds.luau")
	local Tools = Shim.require("src/shared/Config/Tools.luau")
	local Rarities = Shim.require("src/shared/Config/Rarities.luau")
	local Shop = Shim.require("src/shared/Config/Shop.luau")
	local Rewards = Shim.require("src/shared/Config/Rewards.luau")

	it("has 48 ores, 6 per world, unique ids and valid grades", function()
		expect(#Ores.list).toBe(48)
		expect(#Worlds.list).toBe(8)
		local seen = {}
		for _, ore in Ores.list do
			expect(seen[ore.id]).toBe(nil)
			seen[ore.id] = true
			expect(Worlds.byId[ore.world] ~= nil).toBeTruthy()
			expect(Rarities.gradeById[ore.rarity] ~= nil).toBeTruthy()
			expect(ore.hp).toBeGreaterThan(0)
			expect(ore.value).toBeGreaterThan(0)
		end
		for _, world in Worlds.list do
			expect(#Ores.byWorld[world.id]).toBe(6)
		end
	end)

	it("gives every world a richer economy than the previous one", function()
		for i = 2, #Worlds.list do
			local prev = Ores.byWorld[Worlds.list[i - 1].id]
			local cur = Ores.byWorld[Worlds.list[i].id]
			expect(cur[1].value).toBeGreaterThan(prev[1].value)
			expect(Worlds.list[i].unlockCost).toBeGreaterThan(Worlds.list[i - 1].unlockCost)
		end
	end)

	it("only references existing pets in eggs, and every pet is in an egg", function()
		local inEgg = {}
		for _, egg in Eggs.list do
			expect(#egg.pets).toBeGreaterThan(0)
			for _, entry in egg.pets do
				expect(Pets.byId[entry.petId] ~= nil).toBeTruthy()
				expect(entry.weight).toBeGreaterThan(0)
				inEgg[entry.petId] = true
			end
			if egg.world ~= "hub" and egg.world ~= "temple" then
				expect(Worlds.byId[egg.world].eggId).toBe(egg.id)
			end
		end
		for _, pet in Pets.list do
			if pet.id ~= Pets.UNIQUE_PET and pet.id ~= Pets.RUNE_PET then
				expect(inEgg[pet.id]).toBeTruthy()
			end
			expect(pet.level >= 1 and pet.level <= 46).toBeTruthy()
		end
		expect(inEgg[Pets.UNIQUE_PET]).toBe(nil)
		expect(#Pets.list).toBe(89)
	end)

	it("sorts pets inside each egg from most to least common", function()
		for _, egg in Eggs.list do
			for i = 2, #egg.pets do
				expect(egg.pets[i].weight <= egg.pets[i - 1].weight).toBeTruthy()
			end
		end
	end)

	it("sells five pickaxes and backpacks per world at x2 then x2.5 prices", function()
		for _, list in { Tools.pickaxes, Tools.backpacks } do
			expect(#list).toBe(#Worlds.list * Tools.PER_WORLD)
			expect(list[1].price).toBe(0)
			expect(list[3].price).toBe(list[2].price * 2)
			for i = 4, #list do
				local ratio = list[i].price / list[i - 1].price
				expect(math.abs(ratio - 2.5) < 0.03).toBeTruthy()
			end
		end
		expect(Tools.worldIndex(5)).toBe(1)
		expect(Tools.worldIndex(6)).toBe(2)
	end)

	it("has strictly improving pickaxes and backpacks", function()
		for i = 2, #Tools.pickaxes do
			local a, b = Tools.pickaxes[i - 1], Tools.pickaxes[i]
			expect(b.power).toBeGreaterThan(a.power)
			expect(b.price).toBeGreaterThan(a.price)
			expect(b.speed >= a.speed).toBeTruthy()
			expect(b.tier).toBe(i)
		end
		for i = 2, #Tools.backpacks do
			expect(Tools.backpacks[i].capacity).toBeGreaterThan(Tools.backpacks[i - 1].capacity)
			expect(Tools.backpacks[i].price).toBeGreaterThan(Tools.backpacks[i - 1].price)
		end
	end)

	it("references valid potions in rewards", function()
		for _, reward in Rewards.daily do
			if reward.kind == "potion" then
				expect(Shop.potionById[reward.id] ~= nil).toBeTruthy()
			end
		end
		for _, gift in Rewards.playtime do
			if gift.reward.kind == "potion" then
				expect(Shop.potionById[gift.reward.id] ~= nil).toBeTruthy()
			end
		end
		expect(#Rewards.daily).toBe(7)
	end)

	it("has 46 distinct Greek rarity levels with Apeiron on top", function()
		expect(#Rarities.levels).toBe(46)
		local names = {}
		for _, level in Rarities.levels do
			expect(names[level.name]).toBe(nil)
			names[level.name] = true
		end
		expect(Rarities.level(46).name).toBe("Apeiron")
		expect(Rarities.level(24).name).toBe("Omega")
		expect(Rarities.level(999).name).toBe("Apeiron")
	end)

	it("reserves level 46 for the one unique, soulbound pet", function()
		local unique = Pets.byId[Pets.UNIQUE_PET]
		expect(unique.name).toBe("Pneumoultramicroscopicossilicovulcanoconiótico")
		expect(unique.level).toBe(46)
		expect(unique.soulbound).toBe(true)
		expect(unique.omni).toBe(1e46)
		for _, pet in Pets.list do
			if pet.id ~= Pets.UNIQUE_PET then
				expect(pet.level < 46).toBeTruthy()
			end
		end
	end)

	it("only lets rebirth eggs require rebirths", function()
		local rebirthEggs = 0
		for _, egg in Eggs.list do
			if egg.minRebirths > 0 then
				rebirthEggs += 1
				expect(egg.world).toBe("temple")
			end
		end
		expect(rebirthEggs).toBe(5)
	end)

	it("has unique pass and product keys", function()
		local keys = {}
		for _, pass in Shop.passes do
			expect(keys[pass.key]).toBe(nil)
			keys[pass.key] = true
		end
		local productKeys = {}
		for _, product in Shop.products do
			expect(productKeys[product.key]).toBe(nil)
			productKeys[product.key] = true
		end
	end)
end
