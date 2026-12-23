--!strict
-- Shared type definitions. Everything that crosses the client/server boundary
-- (profile schema, replicated stats, remote payloads) is declared here so both
-- sides agree by construction.

export type GradeId = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret"
export type Currency = "coins" | "gems"
export type PotionId = "coins2x" | "luck2x" | "power2x"

export type PetInstance = {
	uid: string,
	petId: string,
	tier: number, -- 0 normal, 1 golden, 2 rainbow
	level: number, -- Greek rarity level 1..46 (base from species, raised by the Word Forge)
	size: number?, -- nil/0 normal, 1 Big, 2 Huge (Config/Pets SIZES)
	locked: boolean,
	soulbound: boolean?, -- cannot be deleted, fused or traded (the unique pet)
}

export type QuestState = {
	kind: string,
	target: number,
	progress: number,
	reward: number,
	claimed: boolean,
	param: string?,
}

export type Settings = {
	music: boolean,
	sfx: boolean,
	lowGraphics: boolean,
	hideOtherPets: boolean,
}

export type Profile = {
	version: number,
	coins: number,
	gems: number,
	totalCoins: number,
	rebirths: number,
	pickaxe: number,
	backpack: number,
	ores: { [string]: number },
	oreCount: number,
	worlds: { [string]: boolean },
	pets: { PetInstance },
	equipped: { string },
	petSeq: number,
	potions: { [string]: number },
	boosts: { [string]: number }, -- potion id -> unix expiry
	quests: { day: number, list: { QuestState } },
	tutorial: number,
	daily: { lastDay: number, streak: number, vipDay: number },
	codes: { [string]: boolean },
	petIndex: { [string]: boolean },
	oreIndex: { [string]: boolean },
	stats: {
		oresMined: number,
		eggsHatched: number,
		playSeconds: number,
		secretsFound: number,
		sells: number,
	},
	settings: Settings,
	autoMine: boolean,
	receipts: { string },
	lastWorld: string,
	firstJoin: number,
	letters: { [string]: number }, -- Word Forge letter tiles
	skills: { [string]: number }, -- skill node id -> level
	respecs: number,
	runes: { [string]: boolean }, -- found hidden runes (index as string)
	secrets: { [string]: boolean },
	scenes: { [string]: boolean }, -- zones whose camera scene was already shown
	bestForged: number, -- highest level ever inscribed
	inscriptions: number,
}

-- Derived values the server computes and replicates (clients never compute
-- authoritative numbers; they only display these).
export type Stats = {
	coinMultiplier: number,
	petBoost: number,
	damage: number,
	swingRate: number,
	capacity: number,
	equipSlots: number,
	storage: number,
	luck: number,
	gemMultiplier: number,
	letterMultiplier: number,
	critChance: number,
	omni: number,
	passes: { [string]: boolean },
	indexBonus: number,
	skillPoints: number,
	skillPointsSpent: number,
}

-- Aggregated skill tree effects (see Formulas.skillEffects).
export type SkillEffects = {
	damage: number,
	swing: number,
	crit: number,
	capacity: number,
	doubleOre: number,
	coins: number,
	gems: number,
	discount: number,
	jackpot: number,
	petBoost: number,
	luck: number,
	slots: number,
	storage: number,
	letters: number,
	letterRefund: number,
	forgeLevel: number,
	all: number,
}

export type ForgeResult = {
	ok: boolean,
	message: string,
	level: number?,
	previousLevel: number?,
	closeness: number?,
	unique: boolean?,
	resonance: boolean?,
}

export type ServerState = {
	event: string?,
	eventEndsAt: number,
	nextEventAt: number?, -- unix time of the next scheduled event
	serverLuckEndsAt: number,
	serverLuckBuyer: string?,
	uniqueOwner: string?, -- display name of the unique pet's owner, if claimed
}

export type HatchResult = {
	petId: string,
	uid: string?,
	deleted: boolean,
}

return {}
