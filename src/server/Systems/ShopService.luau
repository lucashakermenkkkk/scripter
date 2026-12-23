--!strict
-- Coin shops (pickaxes, backpacks), world unlocks and the gem/coin Robux
-- products. Tiers must be bought in order; prices get the Haggler discount.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Tools = require(Shared.Config.Tools)
local Worlds = require(Shared.Config.Worlds)
local Formulas = require(Shared.Util.Formulas)
local Guard = require(script.Parent.Parent.Core.Guard)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MonetizationService = require(script.Parent.MonetizationService)
local StatsService = require(script.Parent.StatsService)
local WorldService = require(script.Parent.WorldService)

local ShopService = {}

function ShopService.price(player: Player, basePrice: number): number
	return Formulas.discounted(basePrice, StatsService.skills(player).discount)
end

local function buyTier(player: Player, kind: "pickaxe" | "backpack", tier: number): boolean
	local profile = DataService.get(player)
	if not profile then
		return false
	end
	local current = if kind == "pickaxe" then profile.pickaxe else profile.backpack
	local basePrice: number, name: string
	if kind == "pickaxe" then
		local item = Tools.pickaxes[tier]
		if not item then
			return false
		end
		basePrice, name = item.price, item.name
	else
		local item = Tools.backpacks[tier]
		if not item then
			return false
		end
		basePrice, name = item.price, item.name
	end
	if tier <= current then
		Remote.notify(player, "You already own that!", "info")
		return false
	end
	-- Skipping ahead is fine (you pay that tier's price); the world that
	-- sells it has to be open.
	local world = Worlds.list[Tools.worldIndex(tier)]
	if not profile.worlds[world.id] then
		Remote.notify(player, `Unlock {world.name} to buy this`, "error")
		return false
	end
	local price = ShopService.price(player, basePrice)
	if not EconomyService.spendCoins(player, price, "Shop", `{kind}_{tier}`) then
		Remote.notify(player, "Not enough coins", "error")
		return false
	end
	if kind == "pickaxe" then
		profile.pickaxe = tier
		DataService.markDirty(player, "pickaxe")
		Bus.PickaxeBought:Fire(player, tier)
	else
		profile.backpack = tier
		DataService.markDirty(player, "backpack")
		Bus.BackpackBought:Fire(player, tier)
	end
	Bus.StatsDirty:Fire(player)
	Remote.notify(player, `Bought {name}!`, "success")
	Remote.fire(player, "Effect", "Purchase", kind, tier)
	return true
end

function ShopService.unlockWorld(player: Player, worldId: string): boolean
	local profile = DataService.get(player)
	local world = Worlds.byId[worldId]
	if not profile or not world then
		return false
	end
	if profile.worlds[worldId] then
		return WorldService.teleport(player, worldId)
	end
	-- worlds unlock in order
	local previous = Worlds.list[world.index - 1]
	if previous and not profile.worlds[previous.id] then
		Remote.notify(player, `Unlock {previous.name} first`, "error")
		return false
	end
	local ok, reason = Formulas.canUnlockWorld(worldId, profile.coins, profile.rebirths)
	if not ok then
		Remote.notify(player, reason or "Locked", "error")
		return false
	end
	if
		world.unlockCost > 0
		and not EconomyService.spendCoins(player, world.unlockCost, "Shop", "world_" .. worldId)
	then
		Remote.notify(player, "Not enough coins", "error")
		return false
	end
	profile.worlds[worldId] = true
	DataService.markDirty(player, "worlds")
	Bus.WorldUnlocked:Fire(player, worldId)
	Bus.StatsDirty:Fire(player)
	Remote.fireAll("Announce", `{player.DisplayName} unlocked {world.name}!`, world.theme.accent)
	WorldService.teleport(player, worldId)
	return true
end

function ShopService.init()
	Remote.on("BuyPickaxe", 3, 5, function(player, tier: unknown)
		local n = Guard.int(tier, 1, #Tools.pickaxes)
		if n then
			buyTier(player, "pickaxe", n)
		end
	end)
	Remote.on("BuyBackpack", 3, 5, function(player, tier: unknown)
		local n = Guard.int(tier, 1, #Tools.backpacks)
		if n then
			buyTier(player, "backpack", n)
		end
	end)
	Remote.on("UnlockWorld", 1, 3, function(player, worldId: unknown)
		local id = Guard.key(worldId, Worlds.byId)
		if id then
			ShopService.unlockWorld(player, id)
		end
	end)

	MonetizationService.registerProduct("gems", function(player, product)
		local ok = EconomyService.addGems(player, product.amount, "IAP", product.key)
		if ok then
			Remote.notify(player, `+{product.amount} gems! Thank you!`, "rare")
		end
		return ok
	end)
	-- Coin packs scale with progress: N minutes of the player's best income.
	MonetizationService.registerProduct("coins", function(player, product)
		local profile = DataService.get(player)
		if not profile then
			return false
		end
		local stats = StatsService.get(player)
		local income = Formulas.incomePerMinute(Formulas.bestWorldIndex(profile.worlds), stats.coinMultiplier)
		local coins = math.max(1_000, income * product.amount)
		local ok = EconomyService.addCoins(player, coins, "IAP", product.key)
		if ok then
			Remote.notify(player, "Coin pack delivered! Thank you!", "rare")
		end
		return ok
	end)
end

return ShopService
