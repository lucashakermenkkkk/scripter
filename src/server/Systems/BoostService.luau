--!strict
-- Personal potions: bought with gems or earned from rewards, activated to add
-- 15 minutes to a timed boost. Durations stack.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local Guard = require(script.Parent.Parent.Core.Guard)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MonetizationService = require(script.Parent.MonetizationService)

local BoostService = {}

function BoostService.isActive(player: Player, potionId: string): boolean
	local profile = DataService.get(player)
	if not profile then
		return false
	end
	return (profile.boosts[potionId] or 0) > os.time()
end

function BoostService.activate(player: Player, potionId: string): boolean
	local profile = DataService.get(player)
	local potion = Shop.potionById[potionId]
	if not profile or not potion then
		return false
	end
	if (profile.potions[potionId] or 0) < 1 then
		return false
	end
	profile.potions[potionId] -= 1
	local now = os.time()
	profile.boosts[potionId] = math.max(now, profile.boosts[potionId] or 0) + potion.duration
	DataService.markDirty(player, "potions")
	DataService.markDirty(player, "boosts")
	Bus.StatsDirty:Fire(player)
	return true
end

function BoostService.init()
	Remote.on("UsePotion", 2, 4, function(player, potionId: unknown)
		local id = Guard.key(potionId, Shop.potionById)
		if not id then
			return
		end
		if BoostService.activate(player, id) then
			Remote.notify(player, `{Shop.potionById[id].name} activated!`, "success")
			Remote.fire(player, "Effect", "potion", id)
		else
			Remote.notify(player, "You don't have that potion", "error")
		end
	end)

	Remote.on("BuyPotion", 2, 4, function(player, potionId: unknown)
		local id, potion = Guard.key(potionId, Shop.potionById)
		if not id or not potion then
			return
		end
		if not MonetizationService.allowed(player, potion) then
			Remote.notify(player, "This item is not available in your region", "error")
			return
		end
		if EconomyService.spendGems(player, potion.gemPrice, "Shop", "potion_" .. id) then
			EconomyService.addPotion(player, id, 1)
			Remote.notify(player, `Bought a {potion.name}!`, "success")
		else
			Remote.notify(player, "Not enough gems", "error")
		end
	end)

	MonetizationService.registerProduct("potions", function(player, product)
		for _, potion in Shop.potions do
			EconomyService.addPotion(player, potion.id, product.amount)
		end
		Remote.notify(player, "Potion Kit delivered!", "rare")
		return true
	end)
end

return BoostService
