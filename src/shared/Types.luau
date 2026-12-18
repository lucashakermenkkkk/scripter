--!strict
-- Shared type definitions. Everything that crosses the client/server boundary
-- (profile schema, replicated stats, remote payloads) is declared here so both
-- sides agree by construction.

export type RarityId = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret"
export type Currency = "coins" | "gems"
export type PotionId = "coins2x" | "luck2x" | "power2x"

export type PetInstance = {
	uid: string,
	petId: string,
	tier: number, -- 0 normal, 1 golden, 2 rainbow
	locked: boolean,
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
	daily: { lastDay: number, streak: number },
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
	passes: { [string]: boolean },
	indexBonus: number,
}

export type ServerState = {
	event: string?,
	eventEndsAt: number,
	serverLuckEndsAt: number,
	serverLuckBuyer: string?,
}

export type HatchResult = {
	petId: string,
	uid: string?,
	deleted: boolean,
}

return {}
