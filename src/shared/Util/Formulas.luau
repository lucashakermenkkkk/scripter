--!strict
-- Pure game math shared by server (authoritative) and client (display only).
-- No Roblox services, no global randomness: rolls take an injected `rng`
-- returning a number in [0, 1) so tests are deterministic.

local Config = script.Parent.Parent.Config
local Game = require(Config.Game)
local Ores = require(Config.Ores)
local Pets = require(Config.Pets)
local Eggs = require(Config.Eggs)
local Tools = require(Config.Tools)
local Rarities = require(Config.Rarities)
local Worlds = require(Config.Worlds)
local Rewards = require(Config.Rewards)

export type Rng = () -> number

export type PetLike = { uid: string, petId: string, tier: number }

export type MultiplierContext = {
	petBoost: number,
	rebirths: number,
	indexBonus: number,
	coins2xPass: boolean,
	vip: boolean,
	coinPotion: boolean,
	goldenHour: boolean,
	premium: boolean,
	group: boolean,
}

local Formulas = {}

-- ── Pets ────────────────────────────────────────────────────────────────

function Formulas.tierMultiplier(tier: number): number
	local entry = Pets.TIERS[math.clamp(math.floor(tier), 0, Pets.MAX_TIER) + 1]
	return entry.multiplier
end

function Formulas.petBoost(pet: PetLike): number
	local def = Pets.byId[pet.petId]
	if not def then
		return 0
	end
	return def.boost * Formulas.tierMultiplier(pet.tier)
end

function Formulas.totalPetBoost(pets: { PetLike }, equipped: { string }): number
	local equippedSet: { [string]: boolean } = {}
	for _, uid in equipped do
		equippedSet[uid] = true
	end
	local total = 0
	for _, pet in pets do
		if equippedSet[pet.uid] then
			total += Formulas.petBoost(pet)
		end
	end
	return total
end

function Formulas.equipSlots(rebirths: number, hasPass: boolean): number
	local slots = Game.BASE_EQUIP_SLOTS
	for _, milestone in Game.REBIRTH_SLOT_MILESTONES do
		if rebirths >= milestone then
			slots += 1
		end
	end
	if hasPass then
		slots += Game.PASS_EQUIP_SLOTS
	end
	return slots
end

function Formulas.petStorage(hasPass: boolean): number
	return Game.BASE_PET_STORAGE + (if hasPass then Game.PASS_PET_STORAGE else 0)
end

-- Best `slots` pets by boost (used by "Equip Best").
function Formulas.bestPets(pets: { PetLike }, slots: number): { string }
	local sorted = table.clone(pets)
	table.sort(sorted, function(a, b)
		local ba, bb = Formulas.petBoost(a), Formulas.petBoost(b)
		if ba == bb then
			return a.uid < b.uid
		end
		return ba > bb
	end)
	local result = {}
	for i = 1, math.min(slots, #sorted) do
		table.insert(result, sorted[i].uid)
	end
	return result
end

-- Each egg whose full pet list is discovered grants a permanent bonus.
function Formulas.indexBonus(petIndex: { [string]: boolean }): number
	local completed = 0
	for _, egg in Eggs.list do
		local all = true
		for _, entry in egg.pets do
			if not petIndex[entry.petId] then
				all = false
				break
			end
		end
		if all then
			completed += 1
		end
	end
	return completed * Rewards.PET_INDEX_BONUS
end

-- ── Rebirth ─────────────────────────────────────────────────────────────

function Formulas.rebirthCost(rebirths: number): number
	return Game.REBIRTH_BASE_COST * Game.REBIRTH_COST_GROWTH ^ rebirths
end

function Formulas.rebirthMultiplier(rebirths: number): number
	return 1 + Game.REBIRTH_MULTIPLIER * rebirths
end

function Formulas.rebirthGems(rebirths: number): number
	return Game.REBIRTH_GEMS_BASE + Game.REBIRTH_GEMS_PER * rebirths
end

-- ── Economy ─────────────────────────────────────────────────────────────

function Formulas.coinMultiplier(ctx: MultiplierContext): number
	local mult = (1 + ctx.petBoost) * Formulas.rebirthMultiplier(ctx.rebirths) * (1 + ctx.indexBonus)
	local flatBonus = 0
	if ctx.vip then
		flatBonus += Game.VIP_COIN_BONUS
	end
	if ctx.premium then
		flatBonus += Game.PREMIUM_COIN_BONUS
	end
	if ctx.group then
		flatBonus += Game.GROUP_COIN_BONUS
	end
	mult *= 1 + flatBonus
	if ctx.coins2xPass then
		mult *= 2
	end
	if ctx.coinPotion then
		mult *= 2
	end
	if ctx.goldenHour then
		mult *= 2
	end
	return mult
end

function Formulas.damage(pickaxeTier: number, petBoost: number, powerPotion: boolean): number
	local pickaxe = Tools.pickaxes[math.clamp(pickaxeTier, 1, #Tools.pickaxes)]
	local dmg = pickaxe.power * (1 + petBoost)
	if powerPotion then
		dmg *= 2
	end
	return dmg
end

function Formulas.swingRate(pickaxeTier: number): number
	return Tools.pickaxes[math.clamp(pickaxeTier, 1, #Tools.pickaxes)].speed
end

function Formulas.capacity(backpackTier: number): number
	return Tools.backpacks[math.clamp(backpackTier, 1, #Tools.backpacks)].capacity
end

function Formulas.sellValue(ores: { [string]: number }, multiplier: number): number
	local total = 0
	for oreId, count in ores do
		local ore = Ores.byId[oreId]
		if ore and count > 0 then
			total += ore.value * count
		end
	end
	return math.floor(total * multiplier)
end

-- Weighted average base value of a world's ores (for income estimates).
function Formulas.averageOreValue(worldId: string): number
	local list = Ores.byWorld[worldId]
	if not list then
		return 1
	end
	local weightSum, valueSum = 0, 0
	for _, ore in list do
		weightSum += ore.weight
		valueSum += ore.weight * ore.value
	end
	return if weightSum > 0 then valueSum / weightSum else 1
end

-- Rough coins/minute a player earns in their best world: used to scale
-- coin products, playtime coin gifts and "earn coins" quests.
function Formulas.incomePerMinute(bestWorldIndex: number, coinMultiplier: number): number
	local world = Worlds.list[math.clamp(bestWorldIndex, 1, #Worlds.list)]
	return math.floor(Formulas.averageOreValue(world.id) * 30 * coinMultiplier)
end

function Formulas.bestWorldIndex(unlocked: { [string]: boolean }): number
	local best = 1
	for _, world in Worlds.list do
		if unlocked[world.id] and world.index > best then
			best = world.index
		end
	end
	return best
end

-- ── Randomness ──────────────────────────────────────────────────────────

-- Picks an index from weights given a roll in [0, 1).
function Formulas.pickWeighted(weights: { number }, roll: number): number
	local total = 0
	for _, w in weights do
		total += math.max(w, 0)
	end
	if total <= 0 then
		return 1
	end
	local target = math.clamp(roll, 0, 0.999999999) * total
	local acc = 0
	for index, w in weights do
		acc += math.max(w, 0)
		if target < acc then
			return index
		end
	end
	return #weights
end

-- Luck multiplies the weight of every Rare-or-better entry.
local function luckFactor(rarityId: string, luck: number): number
	local order = Rarities.get(rarityId).order
	if order >= 3 then
		return luck
	end
	return 1
end

function Formulas.hatchWeights(eggId: string, luck: number): { { petId: string, weight: number } }
	local egg = Eggs.byId[eggId]
	local result = {}
	if not egg then
		return result
	end
	for _, entry in egg.pets do
		local pet = Pets.byId[entry.petId]
		local factor = if pet then luckFactor(pet.rarity, luck) else 1
		table.insert(result, { petId = entry.petId, weight = entry.weight * factor })
	end
	return result
end

-- Odds as probabilities (0..1) in egg order; what the egg UI displays.
function Formulas.hatchOdds(eggId: string, luck: number): { { petId: string, chance: number } }
	local weights = Formulas.hatchWeights(eggId, luck)
	local total = 0
	for _, entry in weights do
		total += entry.weight
	end
	local result = {}
	for _, entry in weights do
		table.insert(result, { petId = entry.petId, chance = if total > 0 then entry.weight / total else 0 })
	end
	return result
end

function Formulas.rollHatch(eggId: string, luck: number, rng: Rng): string?
	local weights = Formulas.hatchWeights(eggId, luck)
	if #weights == 0 then
		return nil
	end
	local list = {}
	for i, entry in weights do
		list[i] = entry.weight
	end
	return weights[Formulas.pickWeighted(list, rng())].petId
end

function Formulas.rollOre(worldId: string, luck: number, rng: Rng): string?
	local ores = Ores.byWorld[worldId]
	if not ores then
		return nil
	end
	local list = {}
	for i, ore in ores do
		list[i] = ore.weight * luckFactor(ore.rarity, luck)
	end
	return ores[Formulas.pickWeighted(list, rng())].id
end

-- Gems dropped when an ore breaks (0 most of the time).
function Formulas.gemDrop(oreId: string, gemMultiplier: number, rng: Rng): number
	local ore = Ores.byId[oreId]
	if not ore then
		return 0
	end
	local rarity = Rarities.get(ore.rarity)
	local world = Worlds.byId[ore.world]
	local worldIndex = if world then world.index else 1
	if rarity.id == "Secret" then
		return 25 * worldIndex
	end
	if rng() < math.min(rarity.gemChance * gemMultiplier, 1) then
		return worldIndex * (1 + math.floor(rng() * 3))
	end
	return 0
end

-- ── Quests ──────────────────────────────────────────────────────────────

function Formulas.questTarget(kind: string, base: number, worldIndex: number, incomePerMinute: number): number
	if kind == "earn" then
		return math.max(100, math.floor(base * incomePerMinute))
	elseif kind == "mine" then
		return base + 20 * (worldIndex - 1)
	end
	return base
end

-- ── Worlds ──────────────────────────────────────────────────────────────

function Formulas.canUnlockWorld(worldId: string, coins: number, rebirths: number): (boolean, string?)
	local world = Worlds.byId[worldId]
	if not world then
		return false, "Unknown world"
	end
	if rebirths < world.minRebirths then
		return false, `Requires {world.minRebirths} rebirth{if world.minRebirths == 1 then "" else "s"}`
	end
	if coins < world.unlockCost then
		return false, "Not enough coins"
	end
	return true, nil
end

-- Day number in UTC (for daily rewards / quest rotation).
function Formulas.dayNumber(unixTime: number): number
	return math.floor(unixTime / 86400)
end

return Formulas
