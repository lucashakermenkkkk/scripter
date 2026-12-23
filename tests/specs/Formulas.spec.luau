--!nocheck
return function(t, Shim)
	local it, expect, describe = t.it, t.expect, t.describe
	local Tools = Shim.require("src/shared/Config/Tools.luau")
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

		it("rolls Big and Huge pets at the advertised odds and strength", function()
			local Pets = Shim.require("src/shared/Config/Pets.luau")
			local total = 0
			for _, size in Pets.SIZES do
				total += size.chance
			end
			expect(total).toBeCloseTo(1)
			expect(Formulas.rollPetSize(function()
				return 0.5
			end)).toBe(0)
			expect(Formulas.rollPetSize(function()
				return 0.97
			end)).toBe(1)
			expect(Formulas.rollPetSize(function()
				return 0.999
			end)).toBe(2)
			local function boost(size)
				return Formulas.petBoost({ uid = "a", petId = "fox", tier = 0, level = 5, size = size }, 0, 0)
			end
			expect(boost(1)).toBeCloseTo(boost(nil) * 2)
			expect(boost(2)).toBeCloseTo(boost(0) * 5)
		end)

		it("never spends a bigger pet when fusing", function()
			local function pet(uid, size, locked)
				return { uid = uid, petId = "fox", tier = 0, level = 5, size = size, locked = locked == true }
			end
			local small, big, huge = pet("a"), pet("b", 1), pet("c", 2)
			local all = { huge, big, small, pet("d"), pet("e", nil, true) }
			expect(#Formulas.fuseMaterials(all, small)).toBe(1) -- only "d"
			local forBig = Formulas.fuseMaterials(all, big)
			expect(#forBig).toBe(2)
			expect(forBig[1].uid).toBe("a")
			expect(#Formulas.fuseMaterials(all, huge)).toBe(3)
		end)

		it("sums only equipped pets", function()
			local pets = {
				{ uid = "a", petId = "fox", tier = 0, level = 5 },
				{ uid = "b", petId = "fox", tier = 1, level = 5 },
				{ uid = "c", petId = "unicorn", tier = 0, level = 9 },
			}
			expect(Formulas.totalPetBoost(pets, { "a", "b" }, 0, 0)).toBeCloseTo(0.45 + 0.45 * 2.5)
			expect(Formulas.totalPetBoost(pets, {}, 0, 0)).toBe(0)
			expect(Formulas.totalPetBoost(pets, { "missing" }, 0, 0)).toBe(0)
		end)

		it("grows pet boost with inscribed level, rebirths and skills", function()
			local base = { uid = "a", petId = "bunny", tier = 0, level = 1 }
			local inscribed = { uid = "b", petId = "bunny", tier = 0, level = 3 }
			expect(Formulas.petBoost(base, 0, 0)).toBeCloseTo(0.1)
			expect(Formulas.petBoost(inscribed, 0, 0)).toBeCloseTo(0.1 * 1.5 * 1.5)
			expect(Formulas.petBoost(base, 10, 0)).toBeCloseTo(0.1 * 2)
			expect(Formulas.petBoost(base, 0, 0.5)).toBeCloseTo(0.15)
			-- A level below the species base never reduces the boost.
			expect(Formulas.levelMultiplier("unicorn", 1)).toBe(1)
		end)

		it("applies the 10^46 omni multiplier of the unique pet", function()
			local pets = {
				{ uid = "u", petId = "pneumo", tier = 0, level = 46 },
				{ uid = "b", petId = "bunny", tier = 0, level = 1 },
			}
			expect(Formulas.omniMultiplier(pets, { "b" })).toBe(1)
			expect(Formulas.omniMultiplier(pets, { "u", "b" })).toBe(1e46)
			expect(Formulas.bestPets(pets, 1, 0, 0)).toEqual({ "u" })
		end)

		it("picks the best pets for Equip Best", function()
			local pets = {
				{ uid = "a", petId = "bunny", tier = 0, level = 1 },
				{ uid = "b", petId = "unicorn", tier = 0, level = 9 },
				{ uid = "c", petId = "fox", tier = 2, level = 5 },
				{ uid = "d", petId = "kitty", tier = 0, level = 3 },
			}
			expect(Formulas.bestPets(pets, 2, 0, 0)).toEqual({ "c", "b" })
			expect(#Formulas.bestPets(pets, 10, 0, 0)).toBe(4)
		end)

		it("grants equip slots from rebirth milestones, skills and the pass", function()
			expect(Formulas.equipSlots(0, false, 0)).toBe(3)
			expect(Formulas.equipSlots(2, false, 0)).toBe(4)
			expect(Formulas.equipSlots(10, false, 0)).toBe(6)
			expect(Formulas.equipSlots(10, true, 3)).toBe(12)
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
			skillCoins = 0,
			skillAll = 0,
			omni = 1,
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

		it("scales damage with pets, potions, skills and omni", function()
			expect(Formulas.damage(1, 0, false, 0, 0, 1)).toBe(1)
			local power = Tools.pickaxes[5].power
			expect(Formulas.damage(5, 1, false, 0, 0, 1)).toBe(power * 2)
			expect(Formulas.damage(5, 1, true, 0, 0, 1)).toBe(power * 4)
			expect(Formulas.damage(5, 1, false, 0.5, 0, 1)).toBe(power * 3)
			expect(Formulas.damage(999, 0, false, 0, 0, 1)).toBe(Tools.pickaxes[#Tools.pickaxes].power)
			expect(Formulas.damage(1, 0, false, 0, 0, 1e46)).toBe(1e46)
		end)

		it("adds +0.5x per rebirth and grows the cost exponentially", function()
			expect(Formulas.rebirthCost(0)).toBe(50_000)
			expect(Formulas.rebirthCost(1)).toBe(125_000)
			expect(Formulas.rebirthCost(2)).toBe(312_500)
			expect(Formulas.rebirthMultiplier(1)).toBe(1.5)
			expect(Formulas.rebirthMultiplier(4)).toBe(3)
			expect(Formulas.rebirthGems(3)).toBe(55)
		end)

		it("pays x4.6 for a bag of exactly 46 ores", function()
			expect(Formulas.luckySellMultiplier(46)).toBe(4.6)
			expect(Formulas.luckySellMultiplier(45)).toBe(1)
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
			expect(lucky[3].chance).toBeGreaterThan(normal[3].chance)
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
