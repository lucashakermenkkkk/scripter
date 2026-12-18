--!strict
-- Daily login streak, playtime gifts, daily quests, server events, tutorial.

export type Reward = {
	kind: string, -- gems | potion | coinsMinutes
	id: string?,
	amount: number,
}

export type Gift = { minutes: number, reward: Reward }

export type QuestTemplate = {
	kind: string, -- mine | mineRare | sell | hatch | earn | play
	base: number,
	reward: number,
	text: string,
}

export type ServerEvent = {
	id: string,
	name: string,
	description: string,
	duration: number,
	weight: number,
	color: Color3,
}

export type TutorialStep = {
	text: string,
	target: string, -- world tag the 3D arrow points at
}

local rgb = Color3.fromRGB

local daily: { Reward } = {
	{ kind = "gems", amount = 25 },
	{ kind = "potion", id = "power2x", amount = 1 },
	{ kind = "gems", amount = 50 },
	{ kind = "potion", id = "coins2x", amount = 1 },
	{ kind = "gems", amount = 100 },
	{ kind = "potion", id = "luck2x", amount = 2 },
	{ kind = "gems", amount = 250 },
}

local playtime: { Gift } = {
	{ minutes = 2, reward = { kind = "gems", amount = 10 } },
	{ minutes = 5, reward = { kind = "coinsMinutes", amount = 3 } },
	{ minutes = 10, reward = { kind = "potion", id = "power2x", amount = 1 } },
	{ minutes = 15, reward = { kind = "gems", amount = 25 } },
	{ minutes = 20, reward = { kind = "potion", id = "coins2x", amount = 1 } },
	{ minutes = 30, reward = { kind = "gems", amount = 50 } },
	{ minutes = 45, reward = { kind = "potion", id = "luck2x", amount = 1 } },
	{ minutes = 60, reward = { kind = "gems", amount = 150 } },
}

local quests: { QuestTemplate } = {
	{ kind = "mine", base = 60, reward = 20, text = "Mine %s ores" },
	{ kind = "mineRare", base = 6, reward = 30, text = "Mine %s Rare+ ores" },
	{ kind = "sell", base = 8, reward = 15, text = "Sell your bag %s times" },
	{ kind = "hatch", base = 5, reward = 25, text = "Hatch %s eggs" },
	{ kind = "earn", base = 10, reward = 25, text = "Earn %s coins" }, -- base = minutes of income
	{ kind = "play", base = 15, reward = 30, text = "Play for %s minutes" },
}

local events: { ServerEvent } = {
	{
		id = "meteor",
		name = "Meteor Shower",
		description = "Meteors crashed in the Hub! Mine them for huge rewards!",
		duration = 150,
		weight = 3,
		color = rgb(255, 120, 40),
	},
	{
		id = "golden",
		name = "Golden Hour",
		description = "2x coins for everyone!",
		duration = 300,
		weight = 3,
		color = rgb(255, 210, 50),
	},
	{
		id = "gemrush",
		name = "Gem Rush",
		description = "3x gem drops from every ore!",
		duration = 240,
		weight = 2,
		color = rgb(90, 200, 255),
	},
	{
		id = "lucky",
		name = "Lucky Hour",
		description = "2x egg luck for everyone!",
		duration = 300,
		weight = 2,
		color = rgb(90, 230, 110),
	},
}

local tutorial: { TutorialStep } = {
	{ text = "Click or tap ores to mine them!", target = "OreField" },
	{ text = "Your bag is filling up! Walk onto the SELL pad.", target = "SellPad" },
	{ text = "Buy a better pickaxe at the shop!", target = "PickaxeShop" },
	{ text = "Buy a bigger backpack!", target = "BackpackShop" },
	{ text = "Hatch your first egg!", target = "EggStand" },
	{ text = "Open the Pets menu and equip your pet!", target = "" },
	{ text = "Collect 2,500 coins and unlock Dusty Dunes!", target = "Portal" },
}

return table.freeze({
	daily = daily,
	playtime = playtime,
	quests = quests,
	events = events,
	tutorial = tutorial,
	QUESTS_PER_DAY = 3,
	EVENT_INTERVAL = 12 * 60,
	FIRST_EVENT_DELAY = 4 * 60,
	PET_INDEX_BONUS = 0.05, -- per completed egg
	METEOR_COUNT = 8,
})
