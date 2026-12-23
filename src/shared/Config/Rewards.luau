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

-- Sky and light of the whole map while an event runs (see Worlds.WorldTheme).
export type Mood = {
	clockTime: number,
	ambient: Color3,
	fog: Color3,
	sky: Color3,
	tint: Color3,
	saturation: number,
	atmosphereDensity: number,
	skybox: string,
}

export type ServerEvent = {
	id: string,
	name: string,
	description: string,
	duration: number,
	weight: number,
	color: Color3,
	mood: Mood,
}

export type TutorialStep = {
	text: string,
	icon: string, -- key in AssetIds.images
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
		mood = {
			clockTime = 0,
			ambient = rgb(120, 92, 112),
			fog = rgb(120, 46, 56),
			sky = rgb(44, 10, 26),
			tint = rgb(255, 224, 212),
			saturation = 0.12,
			atmosphereDensity = 0.36,
			skybox = "night",
		},
	},
	{
		id = "golden",
		name = "Golden Hour",
		description = "2x coins for everyone!",
		duration = 300,
		weight = 3,
		color = rgb(255, 210, 50),
		mood = {
			clockTime = 17,
			ambient = rgb(176, 156, 118),
			fog = rgb(255, 212, 126),
			sky = rgb(232, 152, 62),
			tint = rgb(255, 240, 206),
			saturation = 0.2,
			atmosphereDensity = 0.38,
			skybox = "",
		},
	},
	{
		id = "gemrush",
		name = "Gem Rush",
		description = "3x gem drops from every ore!",
		duration = 240,
		weight = 2,
		color = rgb(90, 200, 255),
		mood = {
			clockTime = 6.4,
			ambient = rgb(124, 152, 184),
			fog = rgb(116, 222, 255),
			sky = rgb(40, 96, 206),
			tint = rgb(224, 244, 255),
			saturation = 0.2,
			atmosphereDensity = 0.4,
			skybox = "",
		},
	},
	{
		id = "lucky",
		name = "Lucky Hour",
		description = "2x egg luck for everyone!",
		duration = 300,
		weight = 2,
		color = rgb(90, 230, 110),
		mood = {
			clockTime = 14,
			ambient = rgb(140, 168, 146),
			fog = rgb(172, 255, 192),
			sky = rgb(64, 190, 124),
			tint = rgb(232, 255, 236),
			saturation = 0.2,
			atmosphereDensity = 0.38,
			skybox = "",
		},
	},
}

-- A couple of words and an icon each: many players are too young to read more.
local tutorial: { TutorialStep } = {
	{ text = "Tap the ores!", icon = "icon_pickaxe", target = "OreField" },
	{ text = "Sell your ores!", icon = "icon_sell", target = "SellPad" },
	{ text = "Buy a pickaxe!", icon = "icon_pickaxe", target = "PickaxeShop" },
	{ text = "Buy a backpack!", icon = "icon_bag", target = "BackpackShop" },
	{ text = "Hatch an egg!", icon = "icon_egg", target = "EggStand" },
	{ text = "Equip your pet!", icon = "icon_paw", target = "" },
	{ text = "Open a new world!", icon = "icon_map", target = "Portal" },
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
