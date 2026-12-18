--!strict
-- The only place coins and gems change. Every change is validated, logged to
-- analytics and replicated.

local Guard = require(script.Parent.Parent.Core.Guard)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local Telemetry = require(script.Parent.Telemetry)

local EconomyService = {}

-- transactionType follows Enum.AnalyticsEconomyTransactionType names:
-- "Gameplay" | "Shop" | "IAP" | "ContextualPurchase" | "TimedReward" | "Onboarding"
function EconomyService.addCoins(
	player: Player,
	amount: number,
	transactionType: string,
	sku: string?
): boolean
	local profile = DataService.get(player)
	if not profile or not Guard.finite(amount) or amount <= 0 then
		return false
	end
	local value = math.floor(amount)
	profile.coins += value
	profile.totalCoins += value
	DataService.markDirty(player, "coins")
	DataService.markDirty(player, "totalCoins")
	Telemetry.economy(player, "Source", "Coins", value, profile.coins, transactionType, sku)
	Bus.CoinsEarned:Fire(player, value)
	return true
end

function EconomyService.spendCoins(
	player: Player,
	amount: number,
	transactionType: string,
	sku: string?
): boolean
	local profile = DataService.get(player)
	if not profile or not Guard.finite(amount) or amount < 0 then
		return false
	end
	local value = math.floor(amount)
	if profile.coins < value then
		return false
	end
	profile.coins -= value
	DataService.markDirty(player, "coins")
	Telemetry.economy(player, "Sink", "Coins", value, profile.coins, transactionType, sku)
	return true
end

function EconomyService.addGems(
	player: Player,
	amount: number,
	transactionType: string,
	sku: string?
): boolean
	local profile = DataService.get(player)
	if not profile or not Guard.finite(amount) or amount <= 0 then
		return false
	end
	local value = math.floor(amount)
	profile.gems += value
	DataService.markDirty(player, "gems")
	Telemetry.economy(player, "Source", "Gems", value, profile.gems, transactionType, sku)
	return true
end

function EconomyService.spendGems(
	player: Player,
	amount: number,
	transactionType: string,
	sku: string?
): boolean
	local profile = DataService.get(player)
	if not profile or not Guard.finite(amount) or amount < 0 then
		return false
	end
	local value = math.floor(amount)
	if profile.gems < value then
		return false
	end
	profile.gems -= value
	DataService.markDirty(player, "gems")
	Telemetry.economy(player, "Sink", "Gems", value, profile.gems, transactionType, sku)
	return true
end

function EconomyService.addPotion(player: Player, potionId: string, amount: number)
	local profile = DataService.get(player)
	if not profile or amount <= 0 then
		return
	end
	profile.potions[potionId] = (profile.potions[potionId] or 0) + math.floor(amount)
	DataService.markDirty(player, "potions")
end

function EconomyService.addLetters(player: Player, chars: { string })
	local profile = DataService.get(player)
	if not profile or #chars == 0 then
		return
	end
	for _, ch in chars do
		profile.letters[ch] = (profile.letters[ch] or 0) + 1
	end
	DataService.markDirty(player, "letters")
end

return EconomyService
