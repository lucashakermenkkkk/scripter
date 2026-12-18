--!strict
-- Skill tree bought with rebirth points. Each rebirth grants 1 point, plus
-- milestone bonuses. Nodes have levels; `requires` gates a node behind another
-- node's level so the tree reads as four branches growing outward.

export type SkillNode = {
	id: string,
	name: string,
	branch: string, -- mining | wealth | pets | forge | secret
	description: string, -- "%s" is replaced with the per-level value
	effect: string, -- key aggregated by Formulas.skillEffects
	perLevel: number,
	maxLevel: number,
	cost: number, -- points per level
	requires: { id: string, level: number }?,
	minRebirths: number?, -- hidden until the player has this many rebirths
	position: Vector2, -- layout slot in the UI grid (column, row)
}

local nodes: { SkillNode } = {
	-- Mining
	{
		id = "sharp",
		name = "Sharp Edge",
		branch = "mining",
		description = "+%s%% mining damage",
		effect = "damage",
		perLevel = 0.15,
		maxLevel = 10,
		cost = 1,
		position = Vector2.new(1, 1),
	},
	{
		id = "swift",
		name = "Swift Swing",
		branch = "mining",
		description = "+%s%% swing speed",
		effect = "swing",
		perLevel = 0.04,
		maxLevel = 5,
		cost = 2,
		requires = { id = "sharp", level = 3 },
		position = Vector2.new(1, 2),
	},
	{
		id = "crit",
		name = "Critical Hit",
		branch = "mining",
		description = "%s%% chance to deal 3x damage",
		effect = "crit",
		perLevel = 0.04,
		maxLevel = 5,
		cost = 2,
		requires = { id = "sharp", level = 5 },
		position = Vector2.new(1, 3),
	},
	{
		id = "pockets",
		name = "Deep Pockets",
		branch = "mining",
		description = "+%s%% bag capacity",
		effect = "capacity",
		perLevel = 0.2,
		maxLevel = 10,
		cost = 1,
		position = Vector2.new(2, 1),
	},
	{
		id = "double",
		name = "Double Ore",
		branch = "mining",
		description = "%s%% chance to get 2x ores",
		effect = "doubleOre",
		perLevel = 0.03,
		maxLevel = 5,
		cost = 3,
		requires = { id = "pockets", level = 5 },
		position = Vector2.new(2, 2),
	},

	-- Wealth
	{
		id = "merchant",
		name = "Merchant",
		branch = "wealth",
		description = "+%s%% coins",
		effect = "coins",
		perLevel = 0.15,
		maxLevel = 10,
		cost = 1,
		position = Vector2.new(3, 1),
	},
	{
		id = "gemfinder",
		name = "Gem Finder",
		branch = "wealth",
		description = "+%s%% gem drop chance",
		effect = "gems",
		perLevel = 0.2,
		maxLevel = 10,
		cost = 1,
		requires = { id = "merchant", level = 2 },
		position = Vector2.new(3, 2),
	},
	{
		id = "haggler",
		name = "Haggler",
		branch = "wealth",
		description = "-%s%% coin prices",
		effect = "discount",
		perLevel = 0.05,
		maxLevel = 5,
		cost = 2,
		requires = { id = "merchant", level = 5 },
		position = Vector2.new(3, 3),
	},
	{
		id = "jackpot",
		name = "Jackpot",
		branch = "wealth",
		description = "%s%% chance a sale pays 5x",
		effect = "jackpot",
		perLevel = 0.02,
		maxLevel = 5,
		cost = 3,
		requires = { id = "haggler", level = 2 },
		position = Vector2.new(3, 4),
	},

	-- Pets
	{
		id = "trainer",
		name = "Pet Trainer",
		branch = "pets",
		description = "+%s%% pet boost",
		effect = "petBoost",
		perLevel = 0.1,
		maxLevel = 10,
		cost = 1,
		position = Vector2.new(4, 1),
	},
	{
		id = "luck",
		name = "Lucky Paws",
		branch = "pets",
		description = "+%s%% egg luck",
		effect = "luck",
		perLevel = 0.1,
		maxLevel = 10,
		cost = 1,
		requires = { id = "trainer", level = 2 },
		position = Vector2.new(4, 2),
	},
	{
		id = "slots",
		name = "Pack Leader",
		branch = "pets",
		description = "+%s pet slot",
		effect = "slots",
		perLevel = 1,
		maxLevel = 3,
		cost = 5,
		requires = { id = "trainer", level = 5 },
		position = Vector2.new(4, 3),
	},
	{
		id = "storage",
		name = "Big Kennel",
		branch = "pets",
		description = "+%s pet storage",
		effect = "storage",
		perLevel = 25,
		maxLevel = 4,
		cost = 1,
		position = Vector2.new(5, 1),
	},

	-- Word Forge
	{
		id = "scribe",
		name = "Scribe",
		branch = "forge",
		description = "+%s%% letter drop chance",
		effect = "letters",
		perLevel = 0.15,
		maxLevel = 10,
		cost = 1,
		position = Vector2.new(6, 1),
	},
	{
		id = "echo",
		name = "Echo",
		branch = "forge",
		description = "%s%% chance to keep your letters",
		effect = "letterRefund",
		perLevel = 0.1,
		maxLevel = 5,
		cost = 3,
		requires = { id = "scribe", level = 3 },
		position = Vector2.new(6, 2),
	},
	{
		id = "etymology",
		name = "Etymology",
		branch = "forge",
		description = "+%s inscribed rarity level",
		effect = "forgeLevel",
		perLevel = 1,
		maxLevel = 3,
		cost = 8,
		requires = { id = "scribe", level = 5 },
		position = Vector2.new(6, 3),
	},

	-- Hidden until rebirth 46
	{
		id = "fortysix",
		name = "Forty-Six",
		branch = "secret",
		description = "+%s%% to EVERYTHING",
		effect = "all",
		perLevel = 0.46,
		maxLevel = 1,
		cost = 4,
		minRebirths = 46,
		position = Vector2.new(7, 1),
	},
}

local byId: { [string]: SkillNode } = {}
for _, node in nodes do
	byId[node.id] = node
end

-- Bonus points at rebirth milestones (on top of 1 per rebirth).
local MILESTONES: { { rebirths: number, points: number } } = {
	{ rebirths = 5, points = 1 },
	{ rebirths = 10, points = 2 },
	{ rebirths = 20, points = 3 },
	{ rebirths = 46, points = 46 },
}

return table.freeze({
	nodes = nodes,
	byId = byId,
	MILESTONES = MILESTONES,
	RESPEC_BASE_GEMS = 100,
	RESPEC_MAX_GEMS = 6_400,
})
