--!strict
-- Daily quests (3 per UTC day, scaled to the player's progress) and the
-- 7-step tutorial, both driven by Bus facts. Tutorial steps feed the
-- onboarding funnel on the Creator Dashboard.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Ores = require(Shared.Config.Ores)
local Rarities = require(Shared.Config.Rarities)
local Rewards = require(Shared.Config.Rewards)
local Types = require(Shared.Types)
local Formulas = require(Shared.Util.Formulas)
local Guard = require(script.Parent.Parent.Core.Guard)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local StatsService = require(script.Parent.StatsService)
local Telemetry = require(script.Parent.Telemetry)

local QuestService = {}

-- Tutorial step -> the fact that completes it.
local STEP_EVENTS = { "mine", "sell", "pickaxe", "backpack", "hatch", "equip", "world" }

local rng = Random.new()

local function rollQuests(player: Player, profile: Types.Profile, day: number)
	local stats = StatsService.get(player)
	local worldIndex = Formulas.bestWorldIndex(profile.worlds)
	local income = Formulas.incomePerMinute(worldIndex, stats.coinMultiplier)
	local pool = table.clone(Rewards.quests)
	local list: { Types.QuestState } = {}
	for _ = 1, math.min(Rewards.QUESTS_PER_DAY, #pool) do
		local template = table.remove(pool, rng:NextInteger(1, #pool)) :: Rewards.QuestTemplate
		table.insert(list, {
			kind = template.kind,
			target = Formulas.questTarget(template.kind, template.base, worldIndex, income),
			progress = 0,
			reward = template.reward + 5 * (worldIndex - 1),
			claimed = false,
		})
	end
	profile.quests = { day = day, list = list }
	DataService.markDirty(player, "quests")
end

local function ensureToday(player: Player, profile: Types.Profile)
	local today = Formulas.dayNumber(os.time())
	if profile.quests.day ~= today then
		rollQuests(player, profile, today)
	end
end

local function progress(player: Player, kind: string, amount: number)
	local profile = DataService.get(player)
	if not profile or amount <= 0 then
		return
	end
	ensureToday(player, profile)
	local changed = false
	for _, quest in profile.quests.list do
		if quest.kind == kind and not quest.claimed and quest.progress < quest.target then
			quest.progress = math.min(quest.target, quest.progress + amount)
			changed = true
			if quest.progress >= quest.target then
				Remote.notify(player, "Quest complete! Claim your gems.", "success")
			end
		end
	end
	if changed then
		DataService.markDirty(player, "quests")
	end
end

local function tutorialFact(player: Player, fact: string)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local step = profile.tutorial
	if step < 1 or step > #STEP_EVENTS then
		return
	end
	if STEP_EVENTS[step] == fact then
		local name = Rewards.tutorial[step].target
		Telemetry.onboarding(player, step + 1, if name ~= "" then name else fact)
		profile.tutorial = step + 1
		DataService.markDirty(player, "tutorial")
		if profile.tutorial > #STEP_EVENTS then
			EconomyService.addGems(player, 50, "Onboarding", "tutorial")
			Remote.notify(player, "Tutorial complete! +50 gems", "rare")
		end
	end
end

function QuestService.claim(player: Player, index: number): boolean
	local profile = DataService.get(player)
	if not profile then
		return false
	end
	ensureToday(player, profile)
	local quest = profile.quests.list[index]
	if not quest or quest.claimed or quest.progress < quest.target then
		return false
	end
	quest.claimed = true
	DataService.markDirty(player, "quests")
	EconomyService.addGems(player, quest.reward, "TimedReward", "quest_" .. quest.kind)
	Remote.notify(player, `+{quest.reward} gems!`, "success")
	return true
end

function QuestService.init()
	Remote.on("ClaimQuest", 2, 4, function(player, index: unknown)
		local n = Guard.int(index, 1, Rewards.QUESTS_PER_DAY)
		if n then
			QuestService.claim(player, n)
		end
	end)

	Bus.OreMined:Connect(function(player, oreId, amount)
		progress(player, "mine", amount)
		local ore = Ores.byId[oreId]
		if ore and Rarities.get(ore.rarity).order >= 3 then
			progress(player, "mineRare", amount)
		end
		tutorialFact(player, "mine")
	end)
	Bus.Sold:Connect(function(player)
		progress(player, "sell", 1)
		tutorialFact(player, "sell")
	end)
	Bus.EggHatched:Connect(function(player, _eggId, count)
		progress(player, "hatch", count)
		tutorialFact(player, "hatch")
		-- a hatched pet is equipped on the spot: do not ask for it again
		local profile = DataService.get(player)
		if profile and #profile.equipped > 0 then
			tutorialFact(player, "equip")
		end
	end)
	Bus.CoinsEarned:Connect(function(player, amount)
		progress(player, "earn", amount)
	end)
	Bus.PlayMinute:Connect(function(player)
		progress(player, "play", 1)
	end)
	Bus.PickaxeBought:Connect(function(player)
		tutorialFact(player, "pickaxe")
	end)
	Bus.BackpackBought:Connect(function(player)
		tutorialFact(player, "backpack")
	end)
	Bus.PetEquipped:Connect(function(player)
		local profile = DataService.get(player)
		if profile and #profile.equipped > 0 then
			tutorialFact(player, "equip")
		end
	end)
	Bus.WorldUnlocked:Connect(function(player)
		tutorialFact(player, "world")
	end)
end

function QuestService.start()
	DataService.ProfileLoaded:Connect(function(player, profile)
		ensureToday(player, profile)
		if profile.tutorial == 1 then
			Telemetry.onboarding(player, 1, "Joined")
		end
	end)
	for _, player in Players:GetPlayers() do
		local profile = DataService.get(player)
		if profile then
			ensureToday(player, profile)
		end
	end
end

return QuestService
