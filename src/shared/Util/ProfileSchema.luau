--!strict
-- Player profile schema: defaults, migrations and reconciliation. Pure (no
-- DataStore calls) so every migration step is unit tested against fixtures.

local Config = script.Parent.Parent.Config
local Game = require(Config.Game)
local Pets = require(Config.Pets)
local Tools = require(Config.Tools)
local Types = require(script.Parent.Parent.Types)

type Profile = Types.Profile

local ProfileSchema = {}

ProfileSchema.VERSION = Game.DATA_VERSION

function ProfileSchema.default(now: number): Profile
	return {
		version = ProfileSchema.VERSION,
		coins = Game.STARTING_COINS,
		gems = 0,
		totalCoins = 0,
		rebirths = 0,
		pickaxe = 1,
		backpack = 1,
		ores = {},
		oreCount = 0,
		worlds = { meadow = true },
		pets = {},
		equipped = {},
		petSeq = 0,
		potions = { coins2x = 0, luck2x = 0, power2x = 0 },
		boosts = {},
		quests = { day = -1, list = {} },
		tutorial = 1,
		daily = { lastDay = -1, streak = 0, vipDay = -1 },
		codes = {},
		petIndex = {},
		oreIndex = {},
		stats = {
			oresMined = 0,
			eggsHatched = 0,
			playSeconds = 0,
			secretsFound = 0,
			sells = 0,
		},
		settings = {
			music = true,
			sfx = true,
			lowGraphics = false,
			hideOtherPets = false,
		},
		autoMine = false,
		receipts = {},
		lastWorld = "meadow",
		firstJoin = now,
		letters = {},
		skills = {},
		respecs = 0,
		runes = {},
		secrets = {},
		scenes = {},
		bestForged = 0,
		inscriptions = 0,
	}
end

-- Migration steps: MIGRATIONS[n] upgrades a v{n} profile to v{n+1}.
-- Add a step here (never edit an old one) whenever the schema changes.
local MIGRATIONS: { [number]: (any) -> any } = {
	[0] = function(data: any): any
		-- v0 was the closed-beta format that stored a flat pet id list.
		if typeof(data.petList) == "table" then
			data.pets = {}
			for i, petId in data.petList do
				local def = Pets.byId[petId]
				table.insert(data.pets, {
					uid = "m" .. i,
					petId = petId,
					tier = 0,
					level = if def then def.level else 1,
					locked = false,
				})
			end
			data.petSeq = #data.petList
			data.petList = nil
		end
		return data
	end,
}

function ProfileSchema.migrate(data: any): any
	if typeof(data.version) ~= "number" then
		data.version = 0
	end
	while data.version < ProfileSchema.VERSION do
		local step = MIGRATIONS[data.version]
		if not step then
			error(`missing profile migration from v{data.version}`)
		end
		data = step(data)
		data.version += 1
	end
	return data
end

local function isArray(t: any): boolean
	return typeof(t) == "table" and (#t > 0 or next(t) == nil)
end

-- Fill missing keys from the default (recursively for record tables). Arrays
-- (pets, equipped, receipts, quest lists) are kept as stored.
local function reconcileInto(target: any, template: any)
	for key, defaultValue in template do
		local current = target[key]
		if current == nil or typeof(current) ~= typeof(defaultValue) then
			if typeof(defaultValue) == "table" then
				target[key] = table.clone(defaultValue)
				reconcileInto(target[key], defaultValue)
			else
				target[key] = defaultValue
			end
		elseif typeof(defaultValue) == "table" and not isArray(defaultValue) then
			reconcileInto(current, defaultValue)
		end
	end
end

local function finite(n: any, fallback: number): number
	if typeof(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return n
end

function ProfileSchema.reconcile(data: any, now: number): Profile
	local migrated = ProfileSchema.migrate(data)
	reconcileInto(migrated, ProfileSchema.default(now))
	-- Defensive: never let a corrupted number poison the economy.
	migrated.coins = math.max(0, finite(migrated.coins, 0))
	migrated.gems = math.max(0, finite(migrated.gems, 0))
	migrated.totalCoins = math.max(0, finite(migrated.totalCoins, 0))
	migrated.rebirths = math.max(0, math.floor(finite(migrated.rebirths, 0)))
	migrated.pickaxe = math.clamp(math.floor(finite(migrated.pickaxe, 1)), 1, #Tools.pickaxes)
	migrated.backpack = math.clamp(math.floor(finite(migrated.backpack, 1)), 1, #Tools.backpacks)
	migrated.worlds.meadow = true
	-- Recount the bag so oreCount can never drift from the ore table.
	local count = 0
	for oreId, n in migrated.ores do
		local safe = math.max(0, math.floor(finite(n, 0)))
		migrated.ores[oreId] = if safe > 0 then safe else nil
		count += safe
	end
	migrated.oreCount = count
	-- Drop pets whose species no longer exists; fill per-pet fields added later.
	local pets = {}
	for _, pet in migrated.pets do
		local def = if typeof(pet) == "table" then Pets.byId[pet.petId] else nil
		if def then
			pet.tier = math.clamp(math.floor(finite(pet.tier, 0)), 0, Pets.MAX_TIER)
			pet.level = math.clamp(math.floor(finite(pet.level, def.level)), 1, 46)
			local size = math.clamp(math.floor(finite(pet.size, 0)), 0, Pets.MAX_SIZE)
			pet.size = if size > 0 then size else nil
			pet.locked = pet.locked == true
			pet.soulbound = def.soulbound == true or pet.soulbound == true
			table.insert(pets, pet)
		end
	end
	migrated.pets = pets
	-- Equipped uids must point at owned pets.
	local owned: { [string]: boolean } = {}
	for _, pet in pets do
		owned[pet.uid] = true
	end
	local equipped = {}
	for _, uid in migrated.equipped do
		if owned[uid] and not table.find(equipped, uid) then
			table.insert(equipped, uid)
		end
	end
	migrated.equipped = equipped
	-- Cap receipt history so the profile never grows unbounded.
	while #migrated.receipts > 50 do
		table.remove(migrated.receipts, 1)
	end
	return migrated :: Profile
end

return ProfileSchema
