--!nocheck
-- Unit test entry point: `lune run tests/run`
local fs = require("@lune/fs")
local process = require("@lune/process")

local Test = require("./lib/Test")
local Shim = require("./lib/RobloxShim")

local specs = {}
for _, name in fs.readDir("tests/specs") do
	if string.match(name, "%.spec%.luau$") then
		table.insert(specs, name)
	end
end
table.sort(specs)

for _, name in specs do
	local spec = require("./specs/" .. string.gsub(name, "%.luau$", ""))
	Test.describe(string.gsub(name, "%.spec%.luau$", ""), function()
		spec(Test, Shim)
	end)
end

local results = Test.results()
for _, failure in results.failures do
	print(failure)
end
print(`\n{results.passed} passed, {results.failed} failed`)
-- background threads (server loops in the integration spec) must not keep
-- the process alive
process.exit(if results.failed > 0 then 1 else 0)
