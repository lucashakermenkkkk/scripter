--!strict
-- Global tunables. Replicated to clients (nothing secret here); the server
-- never trusts a client-reported value from this file.

return table.freeze({
	GAME_NAME = "Pixel Mines",
	DATA_VERSION = 1,
	DATASTORE_NAME = "PixelMines_Profiles_v1",
	LEADERBOARD_PREFIX = "PixelMines_LB_v1_",

	AUTOSAVE_INTERVAL = 90,
	SESSION_LOCK_TIMEOUT = 300,

	-- Mining
	MINE_REACH = 22, -- studs from the character to a node
	NODES_PER_WORLD = 36,
	NODE_RESPAWN_MIN = 4,
	NODE_RESPAWN_MAX = 9,
	CONTRIBUTION_SHARE = 0.15, -- share of damage needed to receive the drop
	AUTO_MINE_RANGE = 26,

	-- Pets
	BASE_EQUIP_SLOTS = 3,
	PASS_EQUIP_SLOTS = 3,
	REBIRTH_SLOT_MILESTONES = { 2, 5, 10 },
	BASE_PET_STORAGE = 60,
	PASS_PET_STORAGE = 100,

	-- Rebirth
	REBIRTH_BASE_COST = 50_000,
	REBIRTH_COST_GROWTH = 2.5,
	REBIRTH_MULTIPLIER = 0.5,
	REBIRTH_GEMS_BASE = 25,
	REBIRTH_GEMS_PER = 10,

	-- Multipliers
	VIP_COIN_BONUS = 0.25,
	PREMIUM_COIN_BONUS = 0.10,
	GROUP_COIN_BONUS = 0.10,
	LUCKY_HATCH_LUCK = 1.5,
	VIP_CHEST_GEMS = 50,

	-- Misc
	SELL_COOLDOWN = 0.75,
	MAX_HATCH = 3,
	STARTING_COINS = 0,
})
