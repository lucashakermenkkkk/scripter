--!strict
-- The 30 ores. `weight` is the relative spawn weight inside the ore's world;
-- `hp` is damage needed to break a node; `value` is coins per ore before
-- multipliers. Texture keys map to pixel-art files in assets/textures.

export type Ore = {
	id: string,
	name: string,
	world: string,
	rarity: string,
	hp: number,
	value: number,
	weight: number,
	color: Color3,
	speck: Color3,
	glow: boolean,
	texture: string,
}

local function ore(
	id: string,
	name: string,
	world: string,
	rarity: string,
	hp: number,
	value: number,
	weight: number,
	color: Color3,
	speck: Color3,
	glow: boolean?
): Ore
	return {
		id = id,
		name = name,
		world = world,
		rarity = rarity,
		hp = hp,
		value = value,
		weight = weight,
		color = color,
		speck = speck,
		glow = glow == true,
		texture = "ore_" .. id,
	}
end

local rgb = Color3.fromRGB

local list: { Ore } = {
	-- Pixel Meadows
	ore("stone", "Stone", "meadow", "Common", 3, 1, 50, rgb(128, 128, 132), rgb(96, 96, 100)),
	ore("coal", "Coal", "meadow", "Uncommon", 6, 3, 27, rgb(110, 110, 114), rgb(30, 30, 34)),
	ore("copper", "Copper", "meadow", "Rare", 12, 8, 14, rgb(120, 116, 112), rgb(224, 128, 72)),
	ore("iron", "Iron", "meadow", "Epic", 25, 20, 6.5, rgb(124, 120, 118), rgb(232, 206, 180)),
	ore(
		"emerald",
		"Emerald",
		"meadow",
		"Legendary",
		60,
		75,
		2.3,
		rgb(112, 120, 112),
		rgb(40, 230, 110),
		true
	),
	ore(
		"sunstone",
		"Sunstone",
		"meadow",
		"Secret",
		300,
		1_500,
		0.2,
		rgb(255, 200, 60),
		rgb(255, 250, 180),
		true
	),

	-- Dusty Dunes
	ore("sandstone", "Sandstone", "canyon", "Common", 30, 15, 50, rgb(230, 196, 130), rgb(206, 164, 100)),
	ore("gold", "Gold", "canyon", "Uncommon", 60, 40, 27, rgb(214, 176, 118), rgb(255, 214, 40)),
	ore("topaz", "Topaz", "canyon", "Rare", 120, 110, 14, rgb(206, 170, 116), rgb(255, 160, 40)),
	ore("ruby", "Ruby", "canyon", "Epic", 250, 280, 6.5, rgb(196, 160, 112), rgb(230, 30, 60), true),
	ore(
		"sapphire",
		"Sapphire",
		"canyon",
		"Legendary",
		600,
		900,
		2.3,
		rgb(190, 156, 110),
		rgb(40, 90, 255),
		true
	),
	ore(
		"scarab_opal",
		"Scarab Opal",
		"canyon",
		"Secret",
		3_000,
		20_000,
		0.2,
		rgb(40, 200, 170),
		rgb(255, 120, 230),
		true
	),

	-- Frosty Peaks
	ore("ice", "Ice Chunk", "frost", "Common", 300, 180, 50, rgb(180, 224, 255), rgb(230, 246, 255)),
	ore("silver", "Silver", "frost", "Uncommon", 600, 480, 27, rgb(150, 170, 190), rgb(236, 240, 248)),
	ore("aquamarine", "Aquamarine", "frost", "Rare", 1_200, 1_300, 14, rgb(140, 170, 200), rgb(80, 240, 220)),
	ore(
		"frost_diamond",
		"Frost Diamond",
		"frost",
		"Epic",
		2_500,
		3_500,
		6.5,
		rgb(130, 160, 196),
		rgb(200, 250, 255),
		true
	),
	ore(
		"glacial_core",
		"Glacial Core",
		"frost",
		"Legendary",
		6_000,
		11_000,
		2.3,
		rgb(90, 130, 190),
		rgb(60, 200, 255),
		true
	),
	ore(
		"aurora_crystal",
		"Aurora Crystal",
		"frost",
		"Secret",
		30_000,
		250_000,
		0.2,
		rgb(120, 60, 200),
		rgb(90, 255, 160),
		true
	),

	-- Magma Core
	ore("obsidian", "Obsidian", "magma", "Common", 3_000, 2_200, 50, rgb(44, 34, 56), rgb(90, 60, 120)),
	ore(
		"magmite",
		"Magmite",
		"magma",
		"Uncommon",
		6_000,
		6_000,
		27,
		rgb(60, 44, 40),
		rgb(255, 100, 30),
		true
	),
	ore(
		"fire_opal",
		"Fire Opal",
		"magma",
		"Rare",
		12_000,
		16_000,
		14,
		rgb(70, 48, 44),
		rgb(255, 60, 40),
		true
	),
	ore(
		"dragonstone",
		"Dragonstone",
		"magma",
		"Epic",
		25_000,
		45_000,
		6.5,
		rgb(50, 40, 40),
		rgb(160, 255, 60),
		true
	),
	ore(
		"infernium",
		"Infernium",
		"magma",
		"Legendary",
		60_000,
		140_000,
		2.3,
		rgb(80, 30, 20),
		rgb(255, 220, 60),
		true
	),
	ore(
		"phoenix_ember",
		"Phoenix Ember",
		"magma",
		"Secret",
		300_000,
		3_000_000,
		0.2,
		rgb(255, 90, 20),
		rgb(255, 240, 120),
		true
	),

	-- Cosmic Void
	ore(
		"stardust",
		"Stardust",
		"cosmic",
		"Common",
		30_000,
		28_000,
		50,
		rgb(70, 60, 120),
		rgb(255, 250, 200),
		true
	),
	ore(
		"moonstone",
		"Moonstone",
		"cosmic",
		"Uncommon",
		60_000,
		75_000,
		27,
		rgb(80, 80, 120),
		rgb(210, 220, 255),
		true
	),
	ore(
		"nebulite",
		"Nebulite",
		"cosmic",
		"Rare",
		120_000,
		200_000,
		14,
		rgb(70, 40, 110),
		rgb(255, 90, 220),
		true
	),
	ore(
		"voidstone",
		"Voidstone",
		"cosmic",
		"Epic",
		250_000,
		560_000,
		6.5,
		rgb(20, 14, 34),
		rgb(150, 80, 255),
		true
	),
	ore(
		"galaxite",
		"Galaxite",
		"cosmic",
		"Legendary",
		600_000,
		1_800_000,
		2.3,
		rgb(30, 30, 80),
		rgb(90, 255, 255),
		true
	),
	ore(
		"singularity",
		"Singularity",
		"cosmic",
		"Secret",
		3_000_000,
		40_000_000,
		0.2,
		rgb(8, 8, 12),
		rgb(255, 255, 255),
		true
	),
}

local byId: { [string]: Ore } = {}
local byWorld: { [string]: { Ore } } = {}
for _, entry in list do
	byId[entry.id] = entry
	local bucket = byWorld[entry.world]
	if not bucket then
		bucket = {}
		byWorld[entry.world] = bucket
	end
	table.insert(bucket, entry)
end

return table.freeze({
	list = list,
	byId = byId,
	byWorld = byWorld,
})
