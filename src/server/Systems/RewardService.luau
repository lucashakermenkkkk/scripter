--!strict
-- Retention rewards: daily login streak, in-session playtime gifts, promo
-- codes and the daily VIP chest. Also ticks the per-minute playtime fact.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Game = require(Shared.Config.Game)
local Rewards = require(Shared.Config.Rewards)
local Shop = require(Shared.Config.Shop)
local Formulas = require(Shared.Util.Formulas)
local Guard = require(script.Parent.Parent.Core.Guard)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MonetizationService = require(script.Parent.MonetizationService)
local StatsService = require(script.Parent.StatsService)
local WorldService = require(script.Parent.WorldService)

local RewardService = {}

-- Server-only promo codes (never replicated). Keys are upper-case.
local CODES: { [string]: { Rewards.Reward } } = {
	RELEASE = { { kind = "gems", amount = 100 }, { kind = "potion", id = "luck2x", amount = 1 } },
	PIXEL = { { kind = "gems", amount = 50 } },
	MINES = { { kind = "potion", id = "power2x", amount = 2 } },
	FORTYSIX = { { kind = "gems", amount = 46 } },
	PNEUMO = { { kind = "potion", id = "coins2x", amount = 2 } },
}

local giftsClaimed: { [Player]: { [number]: boolean } } = {}
local VIP_CHEST_REACH = 16

local function grant(player: Player, reward: Rewards.Reward, sku: string): string
	if reward.kind == "gems" then
		EconomyService.addGems(player, reward.amount, "TimedReward", sku)
		return `+{reward.amount} gems`
	elseif reward.kind == "potion" and reward.id then
		EconomyService.addPotion(player, reward.id, reward.amount)
		local potion = Shop.potionById[reward.id]
		return `+{reward.amount} {if potion then potion.name else reward.id}`
	elseif reward.kind == "coinsMinutes" then
		local profile = DataService.get(player)
		if profile then
			local income = Formulas.incomePerMinute(
				Formulas.bestWorldIndex(profile.worlds),
				StatsService.get(player).coinMultiplier
			)
			local coins = math.max(100, income * reward.amount)
			EconomyService.addCoins(player, coins, "TimedReward", sku)
			return `+{coins} coins`
		end
	end
	return ""
end

function RewardService.claimDaily(player: Player): boolean
	local profile = DataService.get(player)
	if not profile then
		return false
	end
	local today = Formulas.dayNumber(os.time())
	if profile.daily.lastDay >= today then
		Remote.notify(player, "Come back tomorrow for your next reward!", "info")
		return false
	end
	local streak = if profile.daily.lastDay == today - 1 then profile.daily.streak + 1 else 1
	profile.daily.lastDay = today
	profile.daily.streak = streak
	DataService.markDirty(player, "daily")
	local reward = Rewards.daily[((streak - 1) % #Rewards.daily) + 1]
	local text = grant(player, reward, "daily")
	Remote.notify(player, `Day {streak} reward: {text}`, "rare")
	return true
end

function RewardService.claimGift(player: Player, index: number): boolean
	local gift = Rewards.playtime[index]
	if not gift then
		return false
	end
	local claimed = giftsClaimed[player]
	if not claimed or claimed[index] then
		return false
	end
	if DataService.sessionSeconds(player) < gift.minutes * 60 - 2 then
		Remote.notify(player, "That gift is not ready yet", "error")
		return false
	end
	claimed[index] = true
	local text = grant(player, gift.reward, "gift_" .. index)
	Remote.notify(player, `Gift: {text}`, "success")
	Remote.fire(player, "Effect", "Gift", index)
	return true
end

local function redeem(player: Player, raw: string): (boolean, string)
	local profile = DataService.get(player)
	if not profile then
		return false, "Loading..."
	end
	local code = string.upper((string.gsub(raw, "%s+", "")))
	local rewards = CODES[code]
	if not rewards then
		return false, "Invalid code"
	end
	if profile.codes[code] then
		return false, "Already redeemed"
	end
	profile.codes[code] = true
	DataService.markDirty(player, "codes")
	local parts = {}
	for _, reward in rewards do
		table.insert(parts, grant(player, reward, "code_" .. code))
	end
	return true, table.concat(parts, ", ")
end

function RewardService.claimVipChest(player: Player): boolean
	local profile = DataService.get(player)
	if not profile then
		return false
	end
	if not MonetizationService.owns(player, "vip") then
		Remote.fire(player, "Effect", "PromptPass", "vip")
		return false
	end
	if not WorldService.near(player, WorldService.anchors().vipChest, VIP_CHEST_REACH) then
		Remote.notify(player, "Open the VIP chest in the hub", "error")
		return false
	end
	local today = Formulas.dayNumber(os.time())
	if profile.daily.vipDay >= today then
		Remote.notify(player, "The VIP chest refills tomorrow", "info")
		return false
	end
	profile.daily.vipDay = today
	DataService.markDirty(player, "daily")
	EconomyService.addGems(player, Game.VIP_CHEST_GEMS, "TimedReward", "vip_chest")
	EconomyService.addPotion(player, "coins2x", 1)
	Remote.notify(player, `VIP chest: +{Game.VIP_CHEST_GEMS} gems and a Coin Potion!`, "rare")
	return true
end

-- Client preferences (music, sfx, low graphics, hide other pets). Only the
-- known boolean keys are accepted; anything else is ignored.
local SETTING_KEYS: { [string]: boolean } =
	{ music = true, sfx = true, lowGraphics = true, hideOtherPets = true }

function RewardService.setSetting(player: Player, key: unknown, value: unknown): boolean
	local name = Guard.str(key, 24)
	local flag = Guard.bool(value)
	if not name or flag == nil or not SETTING_KEYS[name] then
		return false
	end
	local profile = DataService.get(player)
	if not profile then
		return false
	end
	if (profile.settings :: any)[name] == flag then
		return true
	end
	(profile.settings :: any)[name] = flag
	DataService.markDirty(player, "settings")
	return true
end

function RewardService.init()
	Remote.on("ClaimDaily", 0.5, 2, function(player)
		RewardService.claimDaily(player)
	end)
	Remote.on("ClaimGift", 2, 4, function(player, index: unknown)
		local n = Guard.int(index, 1, #Rewards.playtime)
		if n then
			RewardService.claimGift(player, n)
		end
	end)
	Remote.on("ClaimVipChest", 0.5, 2, function(player)
		RewardService.claimVipChest(player)
	end)
	Remote.on("SetSetting", 4, 8, function(player, key: unknown, value: unknown)
		RewardService.setSetting(player, key, value)
	end)
	Remote.invoke("RedeemCode", 0.5, 3, function(player, code: unknown)
		local text = Guard.str(code, 32)
		if not text then
			return false, "Type a code"
		end
		return redeem(player, text)
	end)
end

function RewardService.start()
	local function onPlayer(player: Player)
		giftsClaimed[player] = {}
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		giftsClaimed[player] = nil
	end)

	-- Playtime ticker: one fact per minute per player.
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				local profile = DataService.get(player)
				if profile then
					profile.stats.playSeconds += 60
					DataService.markDirty(player, "stats")
					Bus.PlayMinute:Fire(player)
					if DataService.sessionSeconds(player) >= 46 * 60 then
						Bus.SecretFound:Fire(player, "playtime46")
					end
				end
			end
		end
	end)
end

return RewardService
