--!strict
-- Gated QA/cheat commands for live-state testing. Allowed in Studio for
-- everyone, and in live servers only for the game owner and ADMIN_IDS.
-- Destructive commands (reset, unique reset) are Studio-only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Pets = require(Shared.Config.Pets)
local Rewards = require(Shared.Config.Rewards)
local Tools = require(Shared.Config.Tools)
local Worlds = require(Shared.Config.Worlds)
local WordForge = require(Shared.Config.WordForge)
local Formulas = require(Shared.Util.Formulas)
local ProfileSchema = require(Shared.Util.ProfileSchema)
local Guard = require(script.Parent.Parent.Core.Guard)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EventService = require(script.Parent.EventService)
local ForgeService = require(script.Parent.ForgeService)
local MonetizationService = require(script.Parent.MonetizationService)
local PetService = require(script.Parent.PetService)
local WorldService = require(script.Parent.WorldService)

local AdminService = {}

-- Add your own UserIds here for live-server QA.
local ADMIN_IDS: { [number]: boolean } = {}

function AdminService.isAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if ADMIN_IDS[player.UserId] then
		return true
	end
	return game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
end

local function dirty(player: Player, keys: { string })
	for _, key in keys do
		DataService.markDirty(player, key)
	end
	Bus.StatsDirty:Fire(player)
end

type Command = (Player, { any }) -> string

local commands: { [string]: Command } = {
	coins = function(player, args)
		local amount = Guard.finite(args[1]) and args[1] :: number or 1e6
		EconomyService.addCoins(player, amount, "Gameplay", "admin")
		return `+{amount} coins`
	end,
	gems = function(player, args)
		local amount = Guard.finite(args[1]) and args[1] :: number or 1000
		EconomyService.addGems(player, amount, "Gameplay", "admin")
		return `+{amount} gems`
	end,
	rebirths = function(player, args)
		local profile = DataService.get(player)
		local n = Guard.int(args[1], 0, 1000)
		if profile and n then
			profile.rebirths = n
			dirty(player, { "rebirths" })
		end
		return `rebirths = {n}`
	end,
	tutorial = function(player, args)
		local profile = DataService.get(player)
		local step = Guard.int(args[1], 1, #Rewards.tutorial + 1) or #Rewards.tutorial + 1
		if profile then
			profile.tutorial = step
			dirty(player, { "tutorial" })
		end
		return `tutorial step {step}`
	end,
	letters = function(player, args)
		local word = Guard.str(args[1], 200) or WordForge.TARGET
		EconomyService.addLetters(player, Formulas.chars(Formulas.normalizeWord(word)))
		return `letters for "{word}"`
	end,
	pickaxe = function(player, args)
		local profile = DataService.get(player)
		local tier = Guard.int(args[1], 1, #Tools.pickaxes)
		if not profile or not tier then
			return "unknown tier"
		end
		profile.pickaxe = tier
		dirty(player, { "pickaxe" })
		return `pickaxe = {Tools.pickaxes[tier].name}`
	end,
	backpack = function(player, args)
		local profile = DataService.get(player)
		local tier = Guard.int(args[1], 1, #Tools.backpacks)
		if not profile or not tier then
			return "unknown tier"
		end
		profile.backpack = tier
		dirty(player, { "backpack" })
		return `backpack = {Tools.backpacks[tier].name}`
	end,
	pet = function(player, args)
		local id = Guard.key(args[1], Pets.byId)
		if not id then
			return "unknown pet"
		end
		local tier = Guard.int(args[2], 0, Pets.MAX_TIER) or 0
		local level = Guard.int(args[3], 1, 45)
		local size = Guard.int(args[4], 0, Pets.MAX_SIZE)
		local pet = PetService.create(player, id, tier, level, true, size)
		return if pet then `gave {id}` else "failed"
	end,
	unlockall = function(player)
		local profile = DataService.get(player)
		if profile then
			for _, world in Worlds.list do
				profile.worlds[world.id] = true
			end
			dirty(player, { "worlds" })
		end
		return "all worlds unlocked"
	end,
	tp = function(player, args)
		local zone = Guard.str(args[1], 32) or Worlds.HUB_ID
		return if WorldService.teleport(player, zone) then `teleported to {zone}` else "unknown zone"
	end,
	event = function(_player, args)
		local id = Guard.str(args[1], 32) or Rewards.events[1].id
		return if EventService.startEvent(id) then `event {id}` else "unknown event"
	end,
	simulate = function(player, args)
		local key = Guard.str(args[1], 32)
		return if key and MonetizationService.simulate(player, key) then `simulated {key}` else "studio only"
	end,
	reset = function(player)
		if not RunService:IsStudio() then
			return "studio only"
		end
		local profile = DataService.get(player)
		if profile then
			local fresh = ProfileSchema.default(os.time())
			for key in profile :: any do
				(profile :: any)[key] = nil
			end
			for key, value in fresh :: any do
				(profile :: any)[key] = value
			end
			DataService.resync(player)
			Bus.StatsDirty:Fire(player)
		end
		return "profile reset"
	end,
	resetunique = function()
		ForgeService.resetStudioClaim()
		return if RunService:IsStudio() then "studio unique claim cleared" else "studio only"
	end,
}

function AdminService.init()
	Remote.invoke("IsAdmin", 1, 3, function(player)
		return AdminService.isAdmin(player)
	end)
	Remote.on("AdminCommand", 4, 8, function(player, name: unknown, ...: any)
		if not AdminService.isAdmin(player) then
			return
		end
		local key = Guard.str(name, 32)
		local command = key and commands[string.lower(key)]
		if not command then
			Remote.notify(player, "Unknown command", "error")
			return
		end
		local result = command(player, { ... })
		Remote.notify(player, `[Admin] {result}`, "info")
		print(`[Admin] {player.Name}: {key} -> {result}`)
	end)
end

function AdminService.start()
	Players.PlayerAdded:Connect(function(player)
		if AdminService.isAdmin(player) then
			player:SetAttribute("Admin", true)
		end
	end)
	for _, player in Players:GetPlayers() do
		if AdminService.isAdmin(player) then
			player:SetAttribute("Admin", true)
		end
	end
end

return AdminService
