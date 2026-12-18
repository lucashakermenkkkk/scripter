--!nocheck
-- Tiny describe/it/expect framework (TestEZ-flavoured) for Lune.

local Test = {}

local results = { passed = 0, failed = 0, failures = {} }
local prefix: { string } = {}

local function deepEqual(a, b): boolean
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not deepEqual(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

local function fmt(v): string
	if type(v) == "string" then
		return string.format("%q", v)
	end
	return tostring(v)
end

function Test.expect(actual)
	local e = {}
	function e.toBe(expected)
		if actual ~= expected then
			error(`expected {fmt(actual)} to be {fmt(expected)}`, 2)
		end
	end
	function e.toEqual(expected)
		if not deepEqual(actual, expected) then
			error(`expected tables to be deeply equal`, 2)
		end
	end
	function e.toBeCloseTo(expected, epsilon)
		epsilon = epsilon or 1e-6
		if math.abs(actual - expected) > epsilon then
			error(`expected {fmt(actual)} to be within {epsilon} of {fmt(expected)}`, 2)
		end
	end
	function e.toBeTruthy()
		if not actual then
			error(`expected {fmt(actual)} to be truthy`, 2)
		end
	end
	function e.toBeFalsy()
		if actual then
			error(`expected {fmt(actual)} to be falsy`, 2)
		end
	end
	function e.toBeGreaterThan(n)
		if not (actual > n) then
			error(`expected {fmt(actual)} > {fmt(n)}`, 2)
		end
	end
	function e.toBeLessThan(n)
		if not (actual < n) then
			error(`expected {fmt(actual)} < {fmt(n)}`, 2)
		end
	end
	return e
end

function Test.describe(name: string, fn: () -> ())
	table.insert(prefix, name)
	fn()
	table.remove(prefix)
end

function Test.it(name: string, fn: () -> ())
	local full = table.concat(prefix, " › ") .. " › " .. name
	local ok, err = pcall(fn)
	if ok then
		results.passed += 1
	else
		results.failed += 1
		table.insert(results.failures, `✗ {full}\n    {err}`)
	end
end

-- Deterministic PRNG (LCG) for tests: returns rng() in [0, 1).
function Test.seededRng(seed: number): () -> number
	local state = seed % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	return function()
		state = (state * 16807) % 2147483647
		return (state - 1) / 2147483646
	end
end

function Test.results()
	return results
end

return Test
