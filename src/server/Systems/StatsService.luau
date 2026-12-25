--!strict
-- Computes every derived number (multipliers, damage, capacity, luck…) from
-- the profile, passes, potions, events and skill tree, caches it, replicates
-- it to the owner and keeps leaderstats up to date.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Formulas = require(Shared.Util.Formulas)
local NumberFormat = require(Shared.Util.NumberFormat)
local Game = require(Shared.Config.Game)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local MonetizationService = require(script.Parent.MonetizationService)
local BoostService = require(script.Parent.BoostService)
local EventService = require(script.Parent.EventService)

local StatsService = {}

local cache: { [Player]: Types.Stats } = {}
local effectsCache: { [Player]: Types.SkillEffects } = {}
local lastSent: { [Player]: string } = {}
local dirty: { [Player]: boolean } = {}

local function defaultStats(): Types.Stats
	return {
		coinMultiplier = 1,
		petBoost = 0,
		damage = 1,
		swingRate = 2.5,
		capacity = 15,
		equipSlots = Game.BASE_EQUIP_SLOTS,
		storage = Game.BASE_PET_STORAGE,
		luck = 1,
		gemMultiplier = 1,
		letterMultiplier = 1,
		critChance = 0,
		omni = 1,
		passes = {},
		indexBonus = 0,
		skillPoints = 0,
		skillPointsSpent = 0,
	}
end

local function compute(player: Player): (Types.Stats?, Types.SkillEffects?)
	local profile = DataService.get(player)
	if not profile then
		return nil, nil
	end
	local passes = MonetizationService.passes(player)
	local skills = Formulas.skillEffects(profile.skills, profile.rebirths)
	local petBoost = Formulas.totalPetBoost(profile.pets, profile.equipped, profile.rebirths, skills.petBoost)
	local omni = Formulas.omniMultiplier(profile.pets, profile.equipped)
	local indexBonus = Formulas.indexBonus(profile.petIndex)
	local luckPotion = BoostService.isActive(player, "luck2x")

	local coinMultiplier = Formulas.coinMultiplier({
		petBoost = petBoost,
		rebirths = profile.rebirths,
		indexBonus = indexBonus,
		coins2xPass = passes.coins2x == true,
		vip = passes.vip == true,
		coinPotion = BoostService.isActive(player, "coins2x"),
		goldenHour = EventService.goldenHour(),
		premium = MonetizationService.isPremium(player),
		group = MonetizationService.isInGroup(player),
		skillCoins = skills.coins,
		skillAll = skills.all,
		omni = omni,
	})

	local luckyHatch = passes.luckyHatch and not MonetizationService.paidRandomRestricted(player)
	local luck = (if luckyHatch then Game.LUCKY_HATCH_LUCK else 1)
		* (if luckPotion then 2 else 1)
		* EventService.hatchLuck(player)
		* (1 + skills.luck)
		* (1 + skills.all)
		* omni

	local stats: Types.Stats = {
		coinMultiplier = coinMultiplier,
		petBoost = petBoost,
		damage = Formulas.damage(
			profile.pickaxe,
			petBoost,
			BoostService.isActive(player, "power2x"),
			skills.damage,
			skills.all,
			omni
		),
		swingRate = Formulas.swingRate(profile.pickaxe, skills.swing),
		capacity = Formulas.capacity(profile.backpack, skills.capacity, omni),
		equipSlots = Formulas.equipSlots(profile.rebirths, passes.petSlots == true, skills.slots),
		storage = Formulas.petStorage(passes.petStorage == true, skills.storage),
		luck = luck,
		gemMultiplier = (1 + skills.gems)
			* EventService.gemMultiplier()
			* (if luckPotion then 2 else 1)
			* (1 + skills.all)
			* omni,
		letterMultiplier = (1 + skills.letters) * (1 + skills.all),
		critChance = skills.crit,
		omni = omni,
		passes = passes,
		indexBonus = indexBonus,
		skillPoints = Formulas.skillPoints(profile.rebirths),
		skillPointsSpent = Formulas.skillPointsSpent(profile.skills),
	}
	return stats, skills
end

local function fingerprint(stats: Types.Stats): string
	local passKeys = {}
	for key in stats.passes do
		table.insert(passKeys, key)
	end
	table.sort(passKeys)
	return table.concat({
		stats.coinMultiplier,
		stats.damage,
		stats.swingRate,
		stats.capacity,
		stats.equipSlots,
		stats.storage,
		stats.luck,
		stats.gemMultiplier,
		stats.letterMultiplier,
		stats.critChance,
		stats.skillPoints,
		stats.skillPointsSpent,
		stats.indexBonus,
		table.concat(passKeys, ","),
	}, "|")
end

local function ensureLeaderstats(player: Player): Folder
	local existing = player:FindFirstChild("leaderstats")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local rebirths = Instance.new("IntValue")
	rebirths.Name = "Rebirths"
	rebirths.Parent = folder
	local coins = Instance.new("StringValue")
	coins.Name = "Coins"
	coins.Value = "0"
	coins.Parent = folder
	folder.Parent = player
	return folder
end

local function updateLeaderstats(player: Player)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local folder = ensureLeaderstats(player)
	local rebirths = folder:FindFirstChild("Rebirths")
	if rebirths and rebirths:IsA("IntValue") then
		rebirths.Value = profile.rebirths
	end
	local coins = folder:FindFirstChild("Coins")
	if coins and coins:IsA("StringValue") then
		coins.Value = NumberFormat.abbreviate(profile.coins)
	end
end

function StatsService.refresh(player: Player)
	local stats, skills = compute(player)
	if not stats or not skills then
		return
	end
	cache[player] = stats
	effectsCache[player] = skills
	local print_ = fingerprint(stats)
	if lastSent[player] ~= print_ then
		lastSent[player] = print_
		Remote.fire(player, "Stats", stats)
	end
end

function StatsService.get(player: Player): Types.Stats
	local stats = cache[player]
	if not stats then
		StatsService.refresh(player)
		stats = cache[player]
	end
	return stats or defaultStats()
end

function StatsService.skills(player: Player): Types.SkillEffects
	return effectsCache[player] or Formulas.emptySkillEffects()
end

function StatsService.init()
	Bus.StatsDirty:Connect(function(player)
		dirty[player] = true
	end)
	DataService.ProfileLoaded:Connect(function(player)
		ensureLeaderstats(player)
		StatsService.refresh(player)
		updateLeaderstats(player)
	end)
end

function StatsService.start()
	Players.PlayerRemoving:Connect(function(player)
		cache[player] = nil
		effectsCache[player] = nil
		lastSent[player] = nil
		dirty[player] = nil
	end)

	-- Dirty players refresh within 0.25s; everyone refreshes every 2s so
	-- potion/event expiries are picked up without extra bookkeeping.
	task.spawn(function()
		local elapsed = 0
		while true do
			local dt = task.wait(0.25)
			elapsed += dt
			local full = elapsed >= 2
			if full then
				elapsed = 0
			end
			for _, player in Players:GetPlayers() do
				if full or dirty[player] then
					dirty[player] = nil
					StatsService.refresh(player)
					updateLeaderstats(player)
				end
			end
		end
	end)
end

return StatsService
