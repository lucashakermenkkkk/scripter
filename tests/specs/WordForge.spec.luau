--!nocheck
return function(t, Shim)
	local it, expect, describe = t.it, t.expect, t.describe
	local Formulas = Shim.require("src/shared/Util/Formulas.luau")
	local WordForge = Shim.require("src/shared/Config/WordForge.luau")
	local SkillTree = Shim.require("src/shared/Config/SkillTree.luau")

	local TARGET = WordForge.TARGET

	describe("the word", function()
		it("has exactly 46 letters", function()
			expect(#Formulas.chars(TARGET)).toBe(46)
			expect(WordForge.TARGET_LENGTH).toBe(46)
		end)

		it("only uses letters the forge has tiles for", function()
			local counts = Formulas.letterCounts(TARGET)
			expect(counts ~= nil).toBeTruthy()
			expect(counts["o"]).toBe(8)
			expect(counts["ó"]).toBe(1)
			local total = 0
			for _, n in counts do
				total += n
			end
			expect(total).toBe(46)
		end)

		it("normalizes case, the accented tile and spaces", function()
			expect(Formulas.normalizeWord("PNEUMO ultra")).toBe("pneumoultra")
			expect(Formulas.normalizeWord("CONIÓTICO")).toBe("coniótico")
		end)

		it("rejects letters the forge does not have", function()
			local counts, err = Formulas.letterCounts("pizza")
			expect(counts).toBe(nil)
			expect(err).toBe('The forge has no "z" tile')
			expect((Formulas.letterCounts(""))).toBe(nil)
			expect((Formulas.letterCounts(string.rep("o", 47)))).toBe(nil)
		end)

		it("checks the letter inventory", function()
			expect(Formulas.hasLetters({ o = 2, c = 1 }, { o = 2, c = 1 })).toBe(true)
			expect(Formulas.hasLetters({ o = 1 }, { o = 2 })).toBe(false)
		end)
	end)

	describe("closeness", function()
		it("computes edit distance", function()
			local c = Formulas.chars
			expect(Formulas.editDistance(c("kitten"), c("sitting"))).toBe(3)
			expect(Formulas.editDistance(c(""), c("abc"))).toBe(3)
			expect(Formulas.editDistance(c("ó"), c("o"))).toBe(1)
		end)

		it("is 1 for the exact word and drops with every mistake", function()
			expect(Formulas.closeness(TARGET)).toBe(1)
			expect(Formulas.isExactWord(TARGET)).toBe(true)
			-- the English spelling wins too, and its letters all have tiles
			local english = "pneumonoultramicroscopicsilicovolcanoconiosis"
			expect(Formulas.isExactWord(english)).toBe(true)
			expect(Formulas.closeness(english)).toBe(1)
			expect(Formulas.letterCounts(english) ~= nil).toBeTruthy()
			expect(Formulas.isExactWord(string.sub(english, 2))).toBe(false)
			local noAccent = "pneumoultramicroscopicossilicovulcanoconiotico"
			expect(Formulas.missesAccent(noAccent)).toBe(true)
			expect(Formulas.missesAccent(TARGET)).toBe(false)
			expect(Formulas.isExactWord(noAccent)).toBe(false)
			expect(Formulas.closeness(noAccent)).toBeCloseTo(45 / 46)
			expect(Formulas.closeness("pneumo")).toBeCloseTo(6 / 45)
		end)

		it("maps closeness to levels 1..45, hardest at the top", function()
			expect(Formulas.forgedLevel(0, 0)).toBe(1)
			expect(Formulas.forgedLevel(0.5, 0)).toBe(12)
			expect(Formulas.forgedLevel(45 / 46, 0)).toBe(43)
			expect(Formulas.forgedLevel(1, 0)).toBe(45)
			expect(Formulas.forgedLevel(1, 3)).toBe(45)
			expect(Formulas.forgedLevel(0.5, 1)).toBe(13)
			-- Monotonic: getting closer never lowers the level.
			local last = 0
			for i = 0, 46 do
				local level = Formulas.forgedLevel(i / 46, 0)
				expect(level >= last).toBeTruthy()
				last = level
			end
		end)

		it("resonates only during minute :46", function()
			expect(Formulas.isResonanceMinute(46 * 60)).toBe(true)
			expect(Formulas.isResonanceMinute(46 * 60 + 59)).toBe(true)
			expect(Formulas.isResonanceMinute(47 * 60)).toBe(false)
			expect(Formulas.isResonanceMinute(3600 + 46 * 60)).toBe(true)
		end)
	end)

	describe("letter drops", function()
		it("never drops the accented tile at random", function()
			local rng = t.seededRng(46)
			for _ = 1, 2000 do
				expect(Formulas.rollLetter(rng) ~= "ó").toBeTruthy()
			end
		end)

		it("gives secret ores 3 letters plus the accented tile", function()
			local drops = Formulas.letterDrop("sunstone", 1, t.seededRng(1))
			expect(#drops).toBe(4)
			expect(drops[4]).toBe("ó")
		end)
	end)

	describe("skill tree", function()
		it("grants 1 point per rebirth plus milestones", function()
			expect(Formulas.skillPoints(0)).toBe(0)
			expect(Formulas.skillPoints(4)).toBe(4)
			expect(Formulas.skillPoints(5)).toBe(6)
			expect(Formulas.skillPoints(10)).toBe(13)
			expect(Formulas.skillPoints(46)).toBe(46 + 1 + 2 + 3 + 46)
		end)

		it("enforces requirements, caps and point budgets", function()
			local skills = {}
			local ok, reason = Formulas.canUpgradeSkill(skills, "sharp", 0)
			expect(ok).toBe(false)
			expect(reason).toBe("Not enough rebirth points")
			ok = Formulas.canUpgradeSkill(skills, "sharp", 1)
			expect(ok).toBe(true)
			ok, reason = Formulas.canUpgradeSkill(skills, "swift", 10)
			expect(ok).toBe(false)
			expect(reason).toBe("Needs Sharp Edge Lv.3")
			skills.sharp = 10
			ok, reason = Formulas.canUpgradeSkill(skills, "sharp", 46)
			expect(reason).toBe("Maxed")
			ok, reason = Formulas.canUpgradeSkill({}, "fortysix", 45)
			expect(reason).toBe("Locked")
			expect(Formulas.skillPointsSpent({ sharp = 3, swift = 2 })).toBe(7)
		end)

		it("aggregates effects and hides Forty-Six below rebirth 46", function()
			local effects = Formulas.skillEffects({ sharp = 2, merchant = 10, fortysix = 1 }, 10)
			expect(effects.damage).toBeCloseTo(0.3)
			expect(effects.coins).toBeCloseTo(1.5)
			expect(effects.all).toBe(0)
			expect(Formulas.skillEffects({ fortysix = 1 }, 46).all).toBeCloseTo(0.46)
		end)

		it("doubles respec cost up to the cap", function()
			expect(Formulas.respecCost(0)).toBe(100)
			expect(Formulas.respecCost(2)).toBe(400)
			expect(Formulas.respecCost(20)).toBe(SkillTree.RESPEC_MAX_GEMS)
		end)
	end)
end
