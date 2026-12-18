--!strict
-- Skill tree: rebirth points buy node levels; a gem-priced respec refunds
-- every point (price doubles each time, capped).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local SkillTree = require(Shared.Config.SkillTree)
local Formulas = require(Shared.Util.Formulas)
local Guard = require(script.Parent.Parent.Core.Guard)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)

local SkillService = {}

function SkillService.upgrade(player: Player, nodeId: string): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "Loading..."
	end
	local ok, reason = Formulas.canUpgradeSkill(profile.skills, nodeId, profile.rebirths)
	if not ok then
		return false, reason
	end
	profile.skills[nodeId] = (profile.skills[nodeId] or 0) + 1
	DataService.markDirty(player, "skills")
	Bus.StatsDirty:Fire(player)
	return true, nil
end

function SkillService.respec(player: Player): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "Loading..."
	end
	if next(profile.skills) == nil then
		return false, "Nothing to reset"
	end
	local cost = Formulas.respecCost(profile.respecs)
	if not EconomyService.spendGems(player, cost, "Shop", "respec") then
		return false, "Not enough gems"
	end
	profile.skills = {}
	profile.respecs += 1
	DataService.markDirty(player, "skills")
	DataService.markDirty(player, "respecs")
	Bus.StatsDirty:Fire(player)
	return true, nil
end

function SkillService.init()
	Remote.on("UpgradeSkill", 4, 8, function(player, nodeId: unknown)
		local id, node = Guard.key(nodeId, SkillTree.byId)
		if not id or not node then
			return
		end
		local ok, reason = SkillService.upgrade(player, id)
		if ok then
			Remote.fire(player, "Effect", "Skill", id)
		else
			Remote.notify(player, reason or "Can't upgrade", "error")
		end
	end)
	Remote.on("RespecSkills", 0.5, 1, function(player)
		local ok, reason = SkillService.respec(player)
		Remote.notify(
			player,
			if ok then "Skill points refunded!" else reason or "Can't respec",
			if ok then "success" else "error"
		)
	end)
end

return SkillService
