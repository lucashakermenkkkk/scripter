--!strict
-- Rebirth: costs coins (x2.5 per rebirth), resets coins, pickaxe, backpack and
-- the ore bag, and grants +0.5x permanent earnings, a skill point (plus
-- milestone bonuses), gems, extra pet slots and access to rebirth eggs/worlds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Formulas = require(Shared.Util.Formulas)
local NumberFormat = require(Shared.Util.NumberFormat)
local SkillTree = require(Shared.Config.SkillTree)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Telemetry = require(script.Parent.Telemetry)

local RebirthService = {}

local ANNOUNCE_EVERY = 5

function RebirthService.rebirth(player: Player): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "Loading..."
	end
	local cost = Formulas.rebirthCost(profile.rebirths)
	if profile.coins < cost then
		return false, `You need {NumberFormat.abbreviate(cost)} coins`
	end
	local spent = profile.coins
	profile.coins = 0
	profile.pickaxe = 1
	profile.backpack = 1
	profile.ores = {}
	profile.oreCount = 0
	profile.rebirths += 1
	for _, key in { "coins", "pickaxe", "backpack", "ores", "oreCount", "rebirths" } do
		DataService.markDirty(player, key)
	end
	Telemetry.economy(player, "Sink", "Coins", spent, 0, "Gameplay", "rebirth")
	local gems = Formulas.rebirthGems(profile.rebirths)
	EconomyService.addGems(player, gems, "Gameplay", "rebirth")
	Bus.Rebirthed:Fire(player, profile.rebirths)
	Bus.StatsDirty:Fire(player)

	local r = profile.rebirths
	local bonusPoints = 0
	for _, milestone in SkillTree.MILESTONES do
		if milestone.rebirths == r then
			bonusPoints = milestone.points
		end
	end
	local message =
		`REBIRTH {r}! x{Formulas.rebirthMultiplier(r)} coins, +{gems} gems, +{1 + bonusPoints} skill point{if bonusPoints
				> 0
			then "s"
			else ""}`
	Remote.notify(player, message, "rare")
	Remote.fire(player, "Effect", "Rebirth", r)
	if r % ANNOUNCE_EVERY == 0 or r == 46 then
		Remote.fireAll("Announce", `{player.DisplayName} reached REBIRTH {r}!`, Color3.fromRGB(170, 90, 255))
	end
	if r >= 46 then
		Bus.SecretFound:Fire(player, "rebirth46")
	end
	Telemetry.custom(player, "rebirth", r)
	return true, nil
end

function RebirthService.init()
	Remote.on("Rebirth", 0.5, 1, function(player)
		local ok, reason = RebirthService.rebirth(player)
		if not ok then
			Remote.notify(player, reason or "Can't rebirth yet", "error")
		end
	end)
end

return RebirthService
