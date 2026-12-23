--!strict
-- Pixel Mines server entry point. Exactly one Script; everything else is a
-- ModuleScript. Two-phase bootstrap: init() every system (wire remotes,
-- build the world), then start() every system (connect players, loops).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
Net.setupServer()

local Systems = script.Systems

-- Explicit order: dependencies first. Modules not listed here are still
-- loaded afterwards so nothing is silently skipped.
local ORDER = {
	"Telemetry",
	"DataService",
	"MonetizationService",
	"EconomyService",
	"BoostService",
	"EventService",
	"StatsService",
	"MeshService",
	"WorldService",
	"PetService",
	"MiningService",
	"ShopService",
	"EggService",
	"ForgeService",
	"SkillService",
	"RebirthService",
	"QuestService",
	"RewardService",
	"SecretService",
	"LeaderboardService",
	"StatueService",
	"ToolService",
	"CharacterService", -- after WorldService: spawns need the map
	"AdminService",
}

type System = { init: (() -> ())?, start: (() -> ())? }

local loaded: { { name: string, module: System } } = {}
local seen: { [string]: boolean } = {}

local function load(name: string)
	if seen[name] then
		return
	end
	local moduleScript = Systems:FindFirstChild(name)
	if not moduleScript or not moduleScript:IsA("ModuleScript") then
		warn(`[Server] missing system {name}`)
		return
	end
	seen[name] = true
	table.insert(loaded, { name = name, module = require(moduleScript) :: any })
end

for _, name in ORDER do
	load(name)
end
for _, child in Systems:GetChildren() do
	if child:IsA("ModuleScript") then
		load(child.Name)
	end
end

for _, entry in loaded do
	local init = entry.module.init
	if init then
		local ok, err = pcall(init)
		if not ok then
			warn(`[Server] {entry.name}.init failed: {err}`)
		end
	end
end

for _, entry in loaded do
	local start = entry.module.start
	if start then
		task.spawn(function()
			local ok, err = pcall(start)
			if not ok then
				warn(`[Server] {entry.name}.start failed: {err}`)
			end
		end)
	end
end

print(`[Pixel Mines] server started with {#loaded} systems`)
