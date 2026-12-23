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
local SkillTree = require(Config.SkillTree)
local WordForge = require(Config.WordForge)
local Secrets = require(Config.Secrets)
local Types = require(script.Parent.Parent.Types)

export type Rng = () -> number

export type PetLike = { uid: string, petId: string, tier: number, level: number, size: number? }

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
	skillCoins: number,
	skillAll: number,
	omni: number,
}

local Formulas = {}

-- ── Skill tree ──────────────────────────────────────────────────────────

function Formulas.skillPoints(rebirths: number): number
	local points = rebirths
	for _, milestone in SkillTree.MILESTONES do
		if rebirths >= milestone.rebirths then
			points += milestone.points
		end
	end
	return points
end

function Formulas.skillPointsSpent(skills: { [string]: number }): number
	local spent = 0
	for id, level in skills do
		local node = SkillTree.byId[id]
		if node then
			spent += node.cost * math.clamp(level, 0, node.maxLevel)
		end
	end
	return spent
end

function Formulas.emptySkillEffects(): Types.SkillEffects
	return {
		damage = 0,
		swing = 0,
		crit = 0,
		capacity = 0,
		doubleOre = 0,
		coins = 0,
		gems = 0,
		discount = 0,
		jackpot = 0,
		petBoost = 0,
		luck = 0,
		slots = 0,
		storage = 0,
		letters = 0,
		letterRefund = 0,
		forgeLevel = 0,
		all = 0,
	}
end

function Formulas.skillEffects(skills: { [string]: number }, rebirths: number): Types.SkillEffects
	local effects = Formulas.emptySkillEffects()
	local bag = effects :: any
	for id, level in skills do
		local node = SkillTree.byId[id]
		if node and (node.minRebirths == nil or rebirths >= node.minRebirths) then
			local value = node.perLevel * math.clamp(level, 0, node.maxLevel)
			bag[node.effect] = (bag[node.effect] or 0) + value
		end
	end
	return effects
end

function Formulas.canUpgradeSkill(
	skills: { [string]: number },
	nodeId: string,
	rebirths: number
): (boolean, string?)
	local node = SkillTree.byId[nodeId]
	if not node then
		return false, "Unknown skill"
	end
	if node.minRebirths and rebirths < node.minRebirths then
		return false, "Locked"
	end
	local level = skills[nodeId] or 0
	if level >= node.maxLevel then
		return false, "Maxed"
	end
	if node.requires and (skills[node.requires.id] or 0) < node.requires.level then
		local req = SkillTree.byId[node.requires.id]
		return false, `Needs {if req then req.name else node.requires.id} Lv.{node.requires.level}`
	end
	local available = Formulas.skillPoints(rebirths) - Formulas.skillPointsSpent(skills)
	if available < node.cost then
		return false, "Not enough rebirth points"
	end
	return true, nil
end

function Formulas.respecCost(respecs: number): number
	return math.min(SkillTree.RESPEC_BASE_GEMS * 2 ^ respecs, SkillTree.RESPEC_MAX_GEMS)
end

-- ── Pets ────────────────────────────────────────────────────────────────

function Formulas.tierMultiplier(tier: number): number
	local entry = Pets.TIERS[math.clamp(math.floor(tier), 0, Pets.MAX_TIER) + 1]
	return entry.multiplier
end

function Formulas.petSize(size: number?): typeof(Pets.SIZES[1])
	return Pets.SIZES[math.clamp(math.floor(size or 0), 0, Pets.MAX_SIZE) + 1]
end

-- 0 normal, 1 Big, 2 Huge.
function Formulas.rollPetSize(rng: Rng): number
	local weights = {}
	for i, size in Pets.SIZES do
		weights[i] = size.chance
	end
	return Pets.SIZES[Formulas.pickWeighted(weights, rng())].id
end

-- Pets that may be spent when fusing `base`: same species, tier and level,
-- unlocked, never bigger than `base`; the smallest go first.
function Formulas.fuseMaterials(pets: { Types.PetInstance }, base: Types.PetInstance): { Types.PetInstance }
	local result = {}
	for _, pet in pets do
		if
			pet.uid ~= base.uid
			and pet.petId == base.petId
			and pet.tier == base.tier
			and pet.level == base.level
			and (pet.size or 0) <= (base.size or 0)
			and not pet.locked
			and not pet.soulbound
		then
			table.insert(result, pet)
		end
	end
	table.sort(result, function(a, b)
		if (a.size or 0) ~= (b.size or 0) then
			return (a.size or 0) < (b.size or 0)
		end
		return a.uid < b.uid
	end)
	return result
end

-- Each inscribed level above the species' base level multiplies the boost.
function Formulas.levelMultiplier(petId: string, level: number): number
	local def = Pets.byId[petId]
	if not def then
		return 1
	end
	return Pets.LEVEL_GROWTH ^ math.max(0, level - def.level)
end

-- Base boost x word level x fusion tier x size x rebirth resonance x skill.
function Formulas.petBoost(pet: PetLike, rebirths: number, skillPetBoost: number): number
	local def = Pets.byId[pet.petId]
	if not def then
		return 0
	end
	return def.boost
		* Formulas.levelMultiplier(pet.petId, pet.level)
		* Formulas.tierMultiplier(pet.tier)
		* Formulas.petSize(pet.size).multiplier
		* (1 + Pets.REBIRTH_RESONANCE * rebirths)
		* (1 + skillPetBoost)
end

local function equippedSet(equipped: { string }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, uid in equipped do
		set[uid] = true
	end
	return set
end

function Formulas.totalPetBoost(
	pets: { PetLike },
	equipped: { string },
	rebirths: number,
	skillPetBoost: number
): number
	local set = equippedSet(equipped)
	local total = 0
	for _, pet in pets do
		if set[pet.uid] then
			total += Formulas.petBoost(pet, rebirths, skillPetBoost)
		end
	end
	return total
end

-- Product of the "omni" multipliers of equipped pets (10^46 for the unique pet).
function Formulas.omniMultiplier(pets: { PetLike }, equipped: { string }): number
	local set = equippedSet(equipped)
	local omni = 1
	for _, pet in pets do
		local def = Pets.byId[pet.petId]
		if set[pet.uid] and def and def.omni then
			omni *= def.omni
		end
	end
	return omni
end

function Formulas.equipSlots(rebirths: number, hasPass: boolean, skillSlots: number): number
	local slots = Game.BASE_EQUIP_SLOTS + skillSlots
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

function Formulas.petStorage(hasPass: boolean, skillStorage: number): number
	return Game.BASE_PET_STORAGE + (if hasPass then Game.PASS_PET_STORAGE else 0) + skillStorage
end

-- Best `slots` pets for "Equip Best": omni pets first, then by boost.
function Formulas.bestPets(
	pets: { PetLike },
	slots: number,
	rebirths: number,
	skillPetBoost: number
): { string }
	local scored = {}
	for _, pet in pets do
		local def = Pets.byId[pet.petId]
		table.insert(scored, {
			uid = pet.uid,
			omni = if def and def.omni then def.omni else 1,
			boost = Formulas.petBoost(pet, rebirths, skillPetBoost),
		})
	end
	table.sort(scored, function(a, b)
		if a.omni ~= b.omni then
			return a.omni > b.omni
		end
		if a.boost == b.boost then
			return a.uid < b.uid
		end
		return a.boost > b.boost
	end)
	local result = {}
	for i = 1, math.min(slots, #scored) do
		table.insert(result, scored[i].uid)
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

-- +0.5x earnings per rebirth.
function Formulas.rebirthMultiplier(rebirths: number): number
	return 1 + Game.REBIRTH_MULTIPLIER * rebirths
end

function Formulas.rebirthGems(rebirths: number): number
	return Game.REBIRTH_GEMS_BASE + Game.REBIRTH_GEMS_PER * rebirths
end

-- ── Economy ─────────────────────────────────────────────────────────────

function Formulas.coinMultiplier(ctx: MultiplierContext): number
	local mult = (1 + ctx.petBoost) * Formulas.rebirthMultiplier(ctx.rebirths) * (1 + ctx.indexBonus)
	local flatBonus = ctx.skillCoins
	if ctx.vip then
		flatBonus += Game.VIP_COIN_BONUS
	end
	if ctx.premium then
		flatBonus += Game.PREMIUM_COIN_BONUS
	end
	if ctx.group then
		flatBonus += Game.GROUP_COIN_BONUS
	end
	mult *= (1 + flatBonus) * (1 + ctx.skillAll) * ctx.omni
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

function Formulas.pickaxe(tier: number): Tools.Pickaxe
	return Tools.pickaxes[math.clamp(math.floor(tier), 1, #Tools.pickaxes)]
end

function Formulas.damage(
	pickaxeTier: number,
	petBoost: number,
	powerPotion: boolean,
	skillDamage: number,
	skillAll: number,
	omni: number
): number
	local dmg = Formulas.pickaxe(pickaxeTier).power
		* (1 + petBoost)
		* (1 + skillDamage)
		* (1 + skillAll)
		* omni
	if powerPotion then
		dmg *= 2
	end
	return dmg
end

function Formulas.swingRate(pickaxeTier: number, skillSwing: number): number
	return Formulas.pickaxe(pickaxeTier).speed * (1 + skillSwing)
end

function Formulas.capacity(backpackTier: number, skillCapacity: number, omni: number): number
	local base = Tools.backpacks[math.clamp(math.floor(backpackTier), 1, #Tools.backpacks)].capacity
	return math.floor(base * (1 + skillCapacity) * omni)
end

function Formulas.discounted(price: number, discount: number): number
	return math.floor(price * (1 - math.clamp(discount, 0, 0.9)))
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

-- Secret of 46: a bag holding exactly 46 ores sells for x4.6.
function Formulas.luckySellMultiplier(oreCount: number): number
	return if oreCount == Secrets.LUCKY_SELL_COUNT then Secrets.LUCKY_SELL_MULTIPLIER else 1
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

-- Luck multiplies the weight of every entry past the two most common ones.
function Formulas.hatchWeights(eggId: string, luck: number): { { petId: string, weight: number } }
	local egg = Eggs.byId[eggId]
	local result = {}
	if not egg then
		return result
	end
	for index, entry in egg.pets do
		local factor = if index >= 3 then luck else 1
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

-- Ore grades Rare and above get the (server) luck bonus.
function Formulas.rollOre(worldId: string, luck: number, rng: Rng): string?
	local ores = Ores.byWorld[worldId]
	if not ores then
		return nil
	end
	local list = {}
	for i, ore in ores do
		local factor = if Rarities.get(ore.rarity).order >= 3 then luck else 1
		list[i] = ore.weight * factor
	end
	return ores[Formulas.pickWeighted(list, rng())].id
end

-- Gems dropped when an ore breaks (0 most of the time).
function Formulas.gemDrop(oreId: string, gemMultiplier: number, rng: Rng): number
	local ore = Ores.byId[oreId]
	if not ore then
		return 0
	end
	local grade = Rarities.get(ore.rarity)
	local world = Worlds.byId[ore.world]
	local worldIndex = if world then world.index else 1
	if grade.id == "Secret" then
		return 25 * worldIndex
	end
	if rng() < math.min(grade.gemChance * gemMultiplier, 1) then
		return worldIndex * (1 + math.floor(rng() * 3))
	end
	return 0
end

-- ── Word Forge ──────────────────────────────────────────────────────────

-- Splits a UTF-8 string into characters (so "ó" counts as one letter).
function Formulas.chars(word: string): { string }
	local out = {}
	local ok = pcall(function()
		for _, code in utf8.codes(word) do
			table.insert(out, utf8.char(code))
		end
	end)
	if not ok then
		return {}
	end
	return out
end

-- Lowercase (including "Ó") and strip whitespace.
function Formulas.normalizeWord(word: string): string
	local lowered = string.lower(word)
	lowered = string.gsub(lowered, "Ó", "ó")
	lowered = string.gsub(lowered, "%s+", "")
	return lowered
end

-- Validates a forge word and returns how many of each letter it needs.
function Formulas.letterCounts(word: string): ({ [string]: number }?, string?)
	local chars = Formulas.chars(word)
	if #chars == 0 then
		return nil, "Type a word first"
	end
	if #chars > WordForge.MAX_INPUT then
		return nil, `Max {WordForge.MAX_INPUT} letters`
	end
	local counts: { [string]: number } = {}
	for _, ch in chars do
		if not WordForge.byChar[ch] then
			return nil, `The forge has no "{ch}" tile`
		end
		counts[ch] = (counts[ch] or 0) + 1
	end
	return counts, nil
end

function Formulas.hasLetters(inventory: { [string]: number }, counts: { [string]: number }): boolean
	for ch, n in counts do
		if (inventory[ch] or 0) < n then
			return false
		end
	end
	return true
end

-- Classic Levenshtein edit distance over character arrays.
function Formulas.editDistance(a: { string }, b: { string }): number
	local n, m = #a, #b
	if n == 0 then
		return m
	end
	if m == 0 then
		return n
	end
	local prev = table.create(m + 1, 0)
	local cur = table.create(m + 1, 0)
	for j = 0, m do
		prev[j + 1] = j
	end
	for i = 1, n do
		cur[1] = i
		for j = 1, m do
			local cost = if a[i] == b[j] then 0 else 1
			cur[j + 1] = math.min(prev[j + 1] + 1, cur[j] + 1, prev[j] + cost)
		end
		prev, cur = cur, prev
	end
	return prev[m + 1]
end

local TARGETS = { Formulas.chars(WordForge.TARGET), Formulas.chars(WordForge.TARGET_ENGLISH) }

-- 1.0 = the exact word, 0.0 = nothing in common.
function Formulas.closeness(word: string): number
	local chars = Formulas.chars(word)
	local best = 0
	for _, target in TARGETS do
		best = math.max(best, 1 - Formulas.editDistance(chars, target) / #target)
	end
	return math.clamp(best, 0, 1)
end

function Formulas.isExactWord(word: string): boolean
	return word == WordForge.TARGET or word == WordForge.TARGET_ENGLISH
end

-- The Portuguese word with a plain "o" where the rare accented tile belongs.
function Formulas.missesAccent(word: string): boolean
	local special = WordForge.SPECIAL_LETTER
	return word == (string.gsub(WordForge.TARGET, special, "o")) and word ~= WordForge.TARGET
end

-- Closeness -> Greek level (1..45). Quadratic so the last letters matter most.
function Formulas.forgedLevel(closeness: number, bonusLevels: number): number
	local level = 1
		+ math.floor(44 * math.clamp(closeness, 0, 1) ^ WordForge.LEVEL_CURVE + 1e-9)
		+ bonusLevels
	return math.clamp(level, 1, WordForge.MAX_FORGED_LEVEL)
end

-- Secret of 46: the forge (and eggs) resonate during minute :46 of every hour.
function Formulas.isResonanceMinute(unixTime: number): boolean
	return math.floor(unixTime / 60) % 60 == Secrets.RESONANCE_MINUTE
end

function Formulas.rollLetter(rng: Rng): string
	local weights = {}
	for i, letter in WordForge.letters do
		weights[i] = letter.weight
	end
	return WordForge.letters[Formulas.pickWeighted(weights, rng())].char
end

-- Letters dropped by breaking an ore: Secret ores always drop 3 letters plus
-- the rare "ó" tile; everything else rolls its grade's letter chance.
function Formulas.letterDrop(oreId: string, letterMultiplier: number, rng: Rng): { string }
	local ore = Ores.byId[oreId]
	local drops = {}
	if not ore then
		return drops
	end
	local grade = Rarities.get(ore.rarity)
	if grade.id == "Secret" then
		for _ = 1, 3 do
			table.insert(drops, Formulas.rollLetter(rng))
		end
		table.insert(drops, WordForge.SPECIAL_LETTER)
		return drops
	end
	if rng() < math.min(grade.letterChance * letterMultiplier, 1) then
		table.insert(drops, Formulas.rollLetter(rng))
	end
	return drops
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
