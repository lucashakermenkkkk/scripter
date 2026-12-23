--!strict
-- Hatching. The client asks (HatchEgg RemoteFunction); the server checks the
-- stand distance, zone, rebirth gate, paid-random policy, pet storage and
-- price, then rolls with the player's luck (x1.46 during minute :46).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local Game = require(Shared.Config.Game)
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local Secrets = require(Shared.Config.Secrets)
local Worlds = require(Shared.Config.Worlds)
local Formulas = require(Shared.Util.Formulas)
local Guard = require(script.Parent.Parent.Core.Guard)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MonetizationService = require(script.Parent.MonetizationService)
local PetService = require(script.Parent.PetService)
local ShopService = require(script.Parent.ShopService)
local StatsService = require(script.Parent.StatsService)
local Telemetry = require(script.Parent.Telemetry)
local WorldService = require(script.Parent.WorldService)

local EggService = {}

export type HatchEntry = { petId: string, uid: string, chance: number, level: number, size: number }

local rng = Random.new()
local function roll(): number
	return rng:NextNumber()
end

local HUGE_COLOR = Color3.fromRGB(255, 120, 220)
local ANNOUNCE_CHANCE = 0.01 -- server-wide shout for pets rarer than 1%

local function zoneForEgg(egg: Eggs.Egg): string
	if egg.world == "hub" or egg.world == "temple" then
		return Worlds.HUB_ID
	end
	return egg.world
end

function EggService.price(player: Player, egg: Eggs.Egg): number
	if egg.currency == "coins" then
		return ShopService.price(player, egg.price)
	end
	return egg.price
end

local function hatch(player: Player, eggId: string, count: number): (boolean, string | { HatchEntry })
	local egg = Eggs.byId[eggId]
	local profile = DataService.get(player)
	if not egg or not profile then
		return false, "Unknown egg"
	end
	if count > 1 and not MonetizationService.owns(player, "tripleHatch") then
		Remote.fire(player, "Effect", "PromptPass", "tripleHatch")
		return false, "Triple Hatch pass required"
	end
	local zone = zoneForEgg(egg)
	local standPosition = WorldService.anchors().eggs[egg.id]
	if WorldService.zone(player) ~= zone or not standPosition then
		return false, "Go to the egg first"
	end
	if not WorldService.near(player, standPosition, Eggs.MAX_DISTANCE + 4) then
		return false, "Get closer to the egg"
	end
	if egg.world ~= "hub" and egg.world ~= "temple" and not profile.worlds[egg.world] then
		return false, "World locked"
	end
	if profile.rebirths < egg.minRebirths then
		return false, `Requires {egg.minRebirths} rebirths`
	end
	if egg.paidRandom and MonetizationService.paidRandomRestricted(player) then
		return false, "This egg is not available in your region"
	end
	if not PetService.hasRoom(player, count) then
		Remote.fire(player, "Effect", "StorageFull")
		return false, "Pet storage is full! Delete or fuse pets."
	end
	local unitPrice = EggService.price(player, egg)
	local total = unitPrice * count
	local paid = if egg.currency == "gems"
		then EconomyService.spendGems(player, total, "Shop", "egg_" .. egg.id)
		else EconomyService.spendCoins(player, total, "Shop", "egg_" .. egg.id)
	if not paid then
		return false, if egg.currency == "gems" then "Not enough gems" else "Not enough coins"
	end

	local resonance = Formulas.isResonanceMinute(os.time())
	local luck = StatsService.get(player).luck * (if resonance then Secrets.RESONANCE_LUCK else 1)
	local odds: { [string]: number } = {}
	for _, entry in Formulas.hatchOdds(egg.id, luck) do
		odds[entry.petId] = entry.chance
	end

	local results: { HatchEntry } = {}
	local slots = StatsService.get(player).equipSlots
	for _ = 1, count do
		local petId = Formulas.rollHatch(egg.id, luck, roll)
		-- force: storage was checked above for the whole batch
		local pet = petId and PetService.create(player, petId, 0, nil, true, Formulas.rollPetSize(roll))
		if pet then
			-- a fresh pet follows you right away while a slot is free
			if #profile.equipped < slots then
				PetService.equip(player, pet.uid)
			end
			table.insert(results, {
				petId = pet.petId,
				uid = pet.uid,
				chance = odds[pet.petId] or 0,
				level = pet.level,
				size = pet.size or 0,
			})
			if pet.size == Pets.MAX_SIZE then
				local def = Pets.byId[pet.petId]
				local percent = Pets.SIZES[Pets.MAX_SIZE + 1].chance * 100
				Remote.fireAll(
					"Announce",
					`{player.DisplayName} hatched a HUGE {if def then def.name else pet.petId}! ({percent}%)`,
					HUGE_COLOR
				)
			end
			local chance = odds[pet.petId] or 1
			if chance <= ANNOUNCE_CHANCE then
				local def = Pets.byId[pet.petId]
				local level = Rarities.level(pet.level)
				local percent = string.format("%.3g", chance * 100)
				Remote.fireAll(
					"Announce",
					`{player.DisplayName} hatched a {level.name} {if def then def.name else pet.petId} ({percent}%)!`,
					level.color
				)
			end
		end
	end
	profile.stats.eggsHatched += #results
	DataService.markDirty(player, "stats")
	Bus.EggHatched:Fire(player, egg.id, #results)
	Telemetry.custom(player, "eggs_hatched", #results)
	if resonance then
		Bus.SecretFound:Fire(player, "resonance_hatch")
	end
	if profile.stats.eggsHatched >= 46 then
		Bus.SecretFound:Fire(player, "hatch46")
	end
	return true, results
end

function EggService.init()
	Remote.invoke("HatchEgg", 2, 4, function(player, eggId: unknown, count: unknown)
		local id = Guard.key(eggId, Eggs.byId)
		local n = Guard.int(count, 1, Game.MAX_HATCH)
		if not id or not n then
			return false, "Invalid request"
		end
		if n ~= 1 and n ~= Game.MAX_HATCH then
			return false, "Invalid amount"
		end
		return hatch(player, id, n)
	end)
end

return EggService
