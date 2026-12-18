--!strict
-- The secrets of 46: the 46 hidden runes and the named secrets. Runes are
-- ProximityPrompts on stone tablets; the server re-checks the distance.
-- Finding all 46 runes grants the rare "ó" tile and the Rune Warden pet.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Pets = require(Shared.Config.Pets)
local Secrets = require(Shared.Config.Secrets)
local WordForge = require(Shared.Config.WordForge)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local PetService = require(script.Parent.PetService)
local WorldService = require(script.Parent.WorldService)

local SecretService = {}

function SecretService.award(player: Player, secretId: string): boolean
	local profile = DataService.get(player)
	local secret = Secrets.byId[secretId]
	if not profile or not secret or profile.secrets[secretId] then
		return false
	end
	profile.secrets[secretId] = true
	profile.stats.secretsFound += 1
	DataService.markDirty(player, "secrets")
	DataService.markDirty(player, "stats")
	EconomyService.addGems(player, Secrets.RUNE_GEMS, "Gameplay", "secret_" .. secretId)
	Remote.notify(player, `SECRET FOUND: {secret.name}! +{Secrets.RUNE_GEMS} gems`, "rare")
	Remote.fire(player, "Effect", "Secret", secretId)
	return true
end

local function runeCount(runes: { [string]: boolean }): number
	local n = 0
	for _ in runes do
		n += 1
	end
	return n
end

function SecretService.findRune(player: Player, index: number): boolean
	local profile = DataService.get(player)
	if not profile then
		return false
	end
	local key = tostring(index)
	if profile.runes[key] then
		Remote.notify(player, "You already read this rune.", "info")
		return false
	end
	local rune = nil
	for _, entry in WorldService.anchors().runes do
		if entry.index == index then
			rune = entry
			break
		end
	end
	if not rune or not WorldService.near(player, rune.position, Secrets.RUNE_REACH) then
		return false
	end
	profile.runes[key] = true
	DataService.markDirty(player, "runes")
	EconomyService.addGems(player, Secrets.RUNE_GEMS, "Gameplay", "rune")
	local count = runeCount(profile.runes)
	Remote.notify(player, `Rune {count}/{Secrets.RUNE_COUNT} deciphered! +{Secrets.RUNE_GEMS} gems`, "rare")
	Remote.fire(player, "Effect", "Rune", index, count)
	Bus.RuneFound:Fire(player, count)
	SecretService.award(player, "first_rune")
	if count >= Secrets.RUNE_COUNT then
		SecretService.award(player, "all_runes")
		EconomyService.addLetters(player, { WordForge.SPECIAL_LETTER })
		if not PetService.owns(player, Pets.RUNE_PET) then
			PetService.create(player, Pets.RUNE_PET, 0, nil, true)
		end
		Remote.fireAll(
			"Announce",
			`{player.DisplayName} deciphered all 46 runes and awakened the Rune Warden!`,
			Color3.fromRGB(190, 120, 255)
		)
	end
	return true
end

function SecretService.init()
	Bus.SecretFound:Connect(function(player, secretId)
		SecretService.award(player, secretId)
	end)
	Bus.Sold:Connect(function(player, _coins, count)
		if count == Secrets.LUCKY_SELL_COUNT then
			SecretService.award(player, "lucky_sell")
		end
	end)
end

function SecretService.start()
	local cooldown: { [Player]: number } = {}
	for _, descendant in WorldService.anchors().folder:GetDescendants() do
		if descendant:IsA("ProximityPrompt") and descendant:GetAttribute("Action") == "Rune" then
			local tablet = descendant.Parent
			local index = tablet and tablet:GetAttribute("RuneIndex")
			if typeof(index) == "number" then
				descendant.Triggered:Connect(function(player)
					local now = os.clock()
					if (cooldown[player] or 0) > now then
						return
					end
					cooldown[player] = now + 0.5
					SecretService.findRune(player, index)
				end)
			end
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		cooldown[player] = nil
	end)
end

return SecretService
