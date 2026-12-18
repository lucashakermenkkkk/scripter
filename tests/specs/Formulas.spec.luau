--!nocheck
return function(t, Shim)
	local it, expect, describe = t.it, t.expect, t.describe
	local Formulas = Shim.require("src/shared/Util/Formulas.luau")
	local Eggs = Shim.require("src/shared/Config/Eggs.luau")
	local Ores = Shim.require("src/shared/Config/Ores.luau")

	describe("pets", function()
		it("applies tier multipliers", function()
			expect(Formulas.tierMultiplier(0)).toBe(1)
			expect(Formulas.tierMultiplier(1)).toBe(2.5)
			expect(Formulas.tierMultiplier(2)).toBe(6)
			expect(Formulas.tierMultiplier(99)).toBe(6)
		end)

		it("sums only equipped pets", function()
			local pets = {
				{ uid = "a", petId = "fox", tier = 0 },
				{ uid = "b", petId = "fox", tier = 1 },
				{ uid = "c", petId = "unicorn", tier = 0 },
			}
			expect(Formulas.totalPetBoost(pets, { "a", "b" })).toBeCloseTo(0.45 + 0.45 * 2.5)
			expect(Formulas.totalPetBoost(pets, {})).toBe(0)
			expect(Formulas.totalPetBoost(pets, { "missing" })).toBe(0)
		end)

		it("picks the best pets for Equip Best", function()
			local pets = {
				{ uid = "a", petId = "bunny", tier = 0 },
				{ uid = "b", petId = "unicorn", tier = 0 },
				{ uid = "c", petId = "fox", tier = 2 },
				{ uid = "d", petId = "kitty", tier = 0 },
			}
			expect(Formulas.bestPets(pets, 2)).toEqual({ "c", "b" })
			expect(#Formulas.bestPets(pets, 10)).toBe(4)
		end)

		it("grants equip slots from rebirth milestones and the pass", function()
			expect(Formulas.equipSlots(0, false)).toBe(3)
			expect(Formulas.equipSlots(2, false)).toBe(4)
			expect(Formulas.equipSlots(10, false)).toBe(6)
			expect(Formulas.equipSlots(10, true)).toBe(9)
		end)

		it("counts completed egg indexes", function()
			local index = {}
			expect(Formulas.indexBonus(index)).toBe(0)
			for _, entry in Eggs.byId.meadow_egg.pets do
				index[entry.petId] = true
			end
			expect(Formulas.indexBonus(index)).toBeCloseTo(0.05)
		end)
	end)

	describe("economy", function()
		local base = {
			petBoost = 0,
			rebirths = 0,
			indexBonus = 0,
			coins2xPass = false,
			vip = false,
			coinPotion = false,
			goldenHour = false,
			premium = false,
			group = false,
		}

		it("is 1x for a fresh player", function()
			expect(Formulas.coinMultiplier(base)).toBe(1)
		end)

		it("stacks every multiplier", function()
			local ctx = table.clone(base)
			ctx.petBoost = 1 -- x2
			ctx.rebirths = 2 -- x2
			ctx.vip = true
			ctx.premium = true -- x1.35 flat
			ctx.coins2xPass = true -- x2
			ctx.goldenHour = true -- x2
			expect(Formulas.coinMultiplier(ctx)).toBeCloseTo(2 * 2 * 1.35 * 2 * 2)
		end)

		it("computes sell value from the bag", function()
			expect(Formulas.sellValue({ stone = 10, coal = 2 }, 1)).toBe(16)
			expect(Formulas.sellValue({ stone = 10 }, 2.5)).toBe(25)
			expect(Formulas.sellValue({ not_an_ore = 99 }, 1)).toBe(0)
		end)

		it("scales damage with pets and potions", function()
			expect(Formulas.damage(1, 0, false)).toBe(1)
			expect(Formulas.damage(5, 1, false)).toBe(36)
			expect(Formulas.damage(5, 1, true)).toBe(72)
			expect(Formulas.damage(999, 0, false)).toBe(5000)
		end)

		it("grows rebirth cost exponentially", function()
			expect(Formulas.rebirthCost(0)).toBe(50_000)
			expect(Formulas.rebirthCost(1)).toBe(200_000)
			expect(Formulas.rebirthMultiplier(4)).toBe(3)
			expect(Formulas.rebirthGems(3)).toBe(55)
		end)

		it("estimates income for coin products", function()
			local early = Formulas.incomePerMinute(1, 1)
			local late = Formulas.incomePerMinute(5, 1)
			expect(early).toBeGreaterThan(0)
			expect(late).toBeGreaterThan(early * 1000)
			expect(Formulas.bestWorldIndex({ meadow = true, frost = true })).toBe(3)
		end)

		it("gates world unlocks on rebirths then coins", function()
			local ok, reason = Formulas.canUnlockWorld("frost", 1e9, 0)
			expect(ok).toBe(false)
			expect(reason).toBe("Requires 1 rebirth")
			ok = Formulas.canUnlockWorld("canyon", 100, 0)
			expect(ok).toBe(false)
			ok = Formulas.canUnlockWorld("canyon", 2500, 0)
			expect(ok).toBe(true)
		end)
	end)

	describe("randomness", function()
		it("picks weighted indexes at the boundaries", function()
			expect(Formulas.pickWeighted({ 1, 1 }, 0)).toBe(1)
			expect(Formulas.pickWeighted({ 1, 1 }, 0.49)).toBe(1)
			expect(Formulas.pickWeighted({ 1, 1 }, 0.5)).toBe(2)
			expect(Formulas.pickWeighted({ 1, 1 }, 1)).toBe(2)
			expect(Formulas.pickWeighted({ 0, 5 }, 0)).toBe(2)
		end)

		it("produces odds that sum to 1 and improve with luck", function()
			for _, egg in Eggs.list do
				local sum = 0
				for _, entry in Formulas.hatchOdds(egg.id, 1) do
					sum += entry.chance
				end
				expect(sum).toBeCloseTo(1, 1e-9)
			end
			local normal = Formulas.hatchOdds("meadow_egg", 1)
			local lucky = Formulas.hatchOdds("meadow_egg", 2)
			expect(lucky[6].chance).toBeGreaterThan(normal[6].chance)
			expect(lucky[1].chance).toBeLessThan(normal[1].chance)
		end)

		it("matches displayed odds over many hatches", function()
			local rng = t.seededRng(1234)
			local counts = {}
			local n = 20000
			for _ = 1, n do
				local petId = Formulas.rollHatch("meadow_egg", 1, rng)
				counts[petId] = (counts[petId] or 0) + 1
			end
			expect(math.abs(counts.bunny / n - 0.45)).toBeLessThan(0.02)
			expect(math.abs(counts.puppy / n - 0.30)).toBeLessThan(0.02)
		end)

		it("rolls ores from the right world", function()
			local rng = t.seededRng(99)
			for _ = 1, 200 do
				local oreId = Formulas.rollOre("frost", 1, rng)
				expect(Ores.byId[oreId].world).toBe("frost")
			end
			expect(Formulas.rollOre("nowhere", 1, rng)).toBe(nil)
		end)

		it("always drops gems from secret ores", function()
			local rng = t.seededRng(5)
			expect(Formulas.gemDrop("sunstone", 1, rng)).toBe(25)
			expect(Formulas.gemDrop("singularity", 1, rng)).toBe(125)
			local total = 0
			for _ = 1, 1000 do
				total += Formulas.gemDrop("stone", 1, rng)
			end
			expect(total).toBeLessThan(40)
		end)
	end)

	it("scales quest targets", function()
		expect(Formulas.questTarget("mine", 60, 3, 0)).toBe(100)
		expect(Formulas.questTarget("earn", 10, 1, 1000)).toBe(10000)
		expect(Formulas.questTarget("earn", 10, 1, 1)).toBe(100)
		expect(Formulas.questTarget("hatch", 5, 4, 0)).toBe(5)
	end)
end
