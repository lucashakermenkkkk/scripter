--!nocheck
-- Reports z-fighting (coplanar overlapping faces that flicker between
-- colours) in the procedural map and in every model factory.
--
--   lune run tools/zfight            # summary + worst offenders
--   lune run tools/zfight -- all     # every group
local process = require("@lune/process")

local Shim = require("../tests/lib/RobloxShim")
local ZFight = require("../tests/lib/ZFight")
local roblox = Shim.roblox

local limit = if process.args[1] == "all" then nil else 30
local total = 0

-- Models are scanned one by one (they are all built at the origin).
local function run(name: string, root, perChild: boolean?)
	local issues = {}
	if perChild then
		for _, child in root:GetChildren() do
			for _, issue in ZFight.scan(child) do
				table.insert(issues, issue)
			end
		end
	else
		issues = ZFight.scan(root)
	end
	total += #issues
	print(`{name}: {#issues} z-fighting pair(s)`)
	if #issues > 0 then
		print(ZFight.report(issues, limit))
	end
end

local WorldBuilder = Shim.require("src/server/World/WorldBuilder.luau")
local world = roblox.Instance.new("Folder")
WorldBuilder.build(world)
run("map", world)

local Pets = Shim.require("src/shared/Config/Pets.luau")
local PetModels = Shim.require("src/shared/Models/PetModels.luau")
local pets = roblox.Instance.new("Folder")
for _, def in Pets.list do
	for tier = 0, 2 do
		local model = PetModels.build(def, tier, def.level)
		model.Name = `{def.id}#{tier}`
		model.Parent = pets
	end
end
run("pets", pets, true)

local Eggs = Shim.require("src/shared/Config/Eggs.luau")
local EggModels = Shim.require("src/shared/Models/EggModels.luau")
local eggs = roblox.Instance.new("Folder")
for _, egg in Eggs.list do
	EggModels.build(egg).Parent = eggs
end
run("eggs", eggs, true)

local Tools = Shim.require("src/shared/Config/Tools.luau")
local PickaxeModels = Shim.require("src/shared/Models/PickaxeModels.luau")
local picks = roblox.Instance.new("Folder")
for tier = 1, #Tools.pickaxes do
	PickaxeModels.buildTool(tier).Parent = picks
end
run("pickaxes", picks, true)

local Ores = Shim.require("src/shared/Config/Ores.luau")
local OreModels = Shim.require("src/shared/Models/OreModels.luau")
local ores = roblox.Instance.new("Folder")
local rng = Shim.Random.new(46)
for i, ore in Ores.list do
	OreModels.build(ore, roblox.Vector3.new(i * 40, 0, 0), rng).Parent = ores
end
OreModels.meteor(roblox.Vector3.new(0, 0, 80), rng).Parent = ores
run("ores", ores, true)

print(`\ntotal: {total}`)
process.exit(if total > 0 then 1 else 0)
