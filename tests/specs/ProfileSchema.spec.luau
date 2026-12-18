--!nocheck
return function(t, Shim)
	local it, expect = t.it, t.expect
	local ProfileSchema = Shim.require("src/shared/Util/ProfileSchema.luau")

	it("creates independent default profiles", function()
		local a = ProfileSchema.default(100)
		local b = ProfileSchema.default(100)
		a.ores.stone = 5
		table.insert(a.pets, { uid = "1", petId = "bunny", tier = 0, level = 1, locked = false })
		expect(b.ores.stone).toBe(nil)
		expect(#b.pets).toBe(0)
		expect(a.worlds.meadow).toBe(true)
		expect(a.version).toBe(ProfileSchema.VERSION)
	end)

	it("migrates the v0 beta format", function()
		local data = { coins = 50, petList = { "bunny", "fox" } }
		local profile = ProfileSchema.reconcile(data, 0)
		expect(profile.version).toBe(ProfileSchema.VERSION)
		expect(#profile.pets).toBe(2)
		expect(profile.pets[2].petId).toBe("fox")
		expect(profile.petSeq).toBe(2)
		expect(profile.coins).toBe(50)
		expect(profile.petList).toBe(nil)
	end)

	it("fills missing nested keys without touching stored values", function()
		local data = ProfileSchema.default(0)
		data.settings = { music = false }
		data.stats = nil
		data.gems = 77
		local profile = ProfileSchema.reconcile(data, 0)
		expect(profile.settings.music).toBe(false)
		expect(profile.settings.sfx).toBe(true)
		expect(profile.stats.oresMined).toBe(0)
		expect(profile.gems).toBe(77)
	end)

	it("sanitizes corrupted numbers and recounts the bag", function()
		local data = ProfileSchema.default(0)
		data.coins = 0 / 0
		data.gems = -5
		data.pickaxe = math.huge
		data.ores = { stone = 3, coal = -2, iron = 1.7 }
		data.oreCount = 9999
		local profile = ProfileSchema.reconcile(data, 0)
		expect(profile.coins).toBe(0)
		expect(profile.gems).toBe(0)
		expect(profile.pickaxe).toBe(1)
		expect(profile.ores.coal).toBe(nil)
		expect(profile.ores.iron).toBe(1)
		expect(profile.oreCount).toBe(4)
	end)

	it("caps receipt history", function()
		local data = ProfileSchema.default(0)
		for i = 1, 80 do
			table.insert(data.receipts, tostring(i))
		end
		local profile = ProfileSchema.reconcile(data, 0)
		expect(#profile.receipts).toBe(50)
		expect(profile.receipts[50]).toBe("80")
	end)

	it("drops unknown pets, fills levels and repairs equipped uids", function()
		local data = ProfileSchema.default(0)
		data.pets = {
			{ uid = "1", petId = "fox", tier = 0, locked = false },
			{ uid = "2", petId = "deleted_species", tier = 0, level = 3, locked = false },
			{ uid = "3", petId = "pneumo", tier = 0, level = 46, locked = false },
		}
		data.equipped = { "1", "2", "1", "999" }
		local profile = ProfileSchema.reconcile(data, 0)
		expect(#profile.pets).toBe(2)
		expect(profile.pets[1].level).toBe(5)
		expect(profile.pets[2].soulbound).toBe(true)
		expect(profile.equipped).toEqual({ "1" })
	end)
end
