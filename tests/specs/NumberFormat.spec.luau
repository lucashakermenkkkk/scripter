--!nocheck
return function(t, Shim)
	local NumberFormat = Shim.require("src/shared/Util/NumberFormat.luau")
	local it, expect = t.it, t.expect

	it("keeps small numbers intact", function()
		expect(NumberFormat.abbreviate(0)).toBe("0")
		expect(NumberFormat.abbreviate(7)).toBe("7")
		expect(NumberFormat.abbreviate(999)).toBe("999")
		expect(NumberFormat.abbreviate(12.5)).toBe("12.5")
	end)

	it("abbreviates thousands and beyond", function()
		expect(NumberFormat.abbreviate(1000)).toBe("1K")
		expect(NumberFormat.abbreviate(1234)).toBe("1.23K")
		expect(NumberFormat.abbreviate(15_600)).toBe("15.6K")
		expect(NumberFormat.abbreviate(2_500_000)).toBe("2.5M")
		expect(NumberFormat.abbreviate(1.5e9)).toBe("1.5B")
		expect(NumberFormat.abbreviate(4e12)).toBe("4T")
		expect(NumberFormat.abbreviate(7.77e15)).toBe("7.77Qa")
	end)

	it("never rounds up into the next suffix", function()
		expect(NumberFormat.abbreviate(999_999)).toBe("999K")
		expect(NumberFormat.abbreviate(999_999_999)).toBe("999M")
	end)

	it("handles NaN, infinity and negatives", function()
		expect(NumberFormat.abbreviate(0 / 0)).toBe("0")
		expect(NumberFormat.abbreviate(math.huge)).toBe("inf")
		expect(NumberFormat.abbreviate(-2500)).toBe("-2.5K")
	end)

	it("formats commas, percents, multipliers and time", function()
		expect(NumberFormat.commas(1234567)).toBe("1,234,567")
		expect(NumberFormat.commas(100)).toBe("100")
		expect(NumberFormat.percent(2.5)).toBe("+250%")
		expect(NumberFormat.multiplier(1.5)).toBe("x1.5")
		expect(NumberFormat.time(65)).toBe("1:05")
		expect(NumberFormat.time(3723)).toBe("1:02:03")
	end)
end
