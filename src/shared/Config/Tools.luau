--!strict
-- Pickaxes (damage + swing rate) and backpacks (capacity), bought with coins:
-- five of each per world. Index in each list is the "tier" stored in the
-- profile; tiers 1-5 belong to world 1, 6-10 to world 2, and so on.
--
-- Pricing rule: the first three are the easy start (free, then the price
-- doubles); from the fourth on every purchase costs 2.5x the previous one.
-- With five per world, the first item of each world costs about what the
-- world itself did.

export type Pickaxe = {
	tier: number,
	name: string,
	power: number,
	speed: number, -- swings per second
	price: number,
	head: Color3,
	handle: Color3,
	glow: boolean,
	mesh: number, -- shape: assets/models/pick_<mesh>.fbx, painted per tier
}

export type Backpack = {
	tier: number,
	name: string,
	capacity: number,
	price: number,
	color: Color3,
	accent: Color3,
	glow: boolean,
}

local PER_WORLD = 5

local rgb = Color3.fromRGB

local pickaxes: { Pickaxe } = {}
local backpacks: { Backpack } = {}

local function pick(
	name: string,
	power: number,
	speed: number,
	price: number,
	head: Color3,
	handle: Color3,
	mesh: number,
	glow: boolean?
)
	table.insert(pickaxes, {
		tier = #pickaxes + 1,
		name = name .. " Pickaxe",
		power = power,
		speed = speed,
		price = price,
		head = head,
		handle = handle,
		glow = glow == true,
		mesh = mesh,
	})
end

local function bag(
	name: string,
	capacity: number,
	price: number,
	color: Color3,
	accent: Color3,
	glow: boolean?
)
	table.insert(backpacks, {
		tier = #backpacks + 1,
		name = name,
		capacity = capacity,
		price = price,
		color = color,
		accent = accent,
		glow = glow == true,
	})
end

-- meadow
pick("Wooden", 1, 2.5, 0, rgb(150, 110, 70), rgb(110, 76, 44), 1)
pick("Stone", 2, 2.55, 50, rgb(130, 130, 134), rgb(110, 76, 44), 2)
pick("Copper", 3, 2.61, 100, rgb(224, 128, 72), rgb(96, 66, 40), 3)
pick("Iron", 4, 2.66, 250, rgb(220, 220, 226), rgb(96, 66, 40), 4)
pick("Golden", 6, 2.72, 625, rgb(255, 210, 50), rgb(80, 54, 34), 5)

-- canyon
pick("Sandstone", 7, 2.77, 1_560, rgb(230, 190, 120), rgb(130, 84, 44), 2)
pick("Amber", 11, 2.82, 3_910, rgb(255, 170, 40), rgb(120, 70, 36), 4)
pick("Topaz", 16, 2.88, 9_770, rgb(255, 214, 90), rgb(110, 60, 36), 5)
pick("Ruby", 25, 2.93, 24_400, rgb(230, 30, 60), rgb(60, 40, 30), 6, true)
pick("Scarab", 38, 2.98, 61_000, rgb(40, 200, 170), rgb(240, 190, 60), 10, true)

-- frost
pick("Ice", 58, 3.04, 153_000, rgb(190, 232, 255), rgb(90, 120, 160), 3)
pick("Silver", 88, 3.09, 381_000, rgb(214, 222, 236), rgb(70, 90, 130), 4)
pick("Aquamarine", 140, 3.15, 954_000, rgb(70, 230, 215), rgb(60, 90, 140), 6, true)
pick("Glacier", 220, 3.2, 2_380_000, rgb(90, 170, 255), rgb(50, 70, 130), 7, true)
pick("Aurora", 340, 3.25, 5_960_000, rgb(110, 255, 170), rgb(110, 60, 200), 11, true)

-- magma
pick("Obsidian", 540, 3.31, 14_900_000, rgb(96, 66, 130), rgb(40, 30, 40), 2)
pick("Ember", 850, 3.36, 37_300_000, rgb(255, 120, 50), rgb(60, 36, 30), 5)
pick("Fire Opal", 1_300, 3.42, 93_100_000, rgb(255, 70, 60), rgb(50, 30, 30), 6, true)
pick("Dragon", 2_000, 3.47, 233_000_000, rgb(150, 235, 60), rgb(60, 20, 24), 8, true)
pick("Infernal", 2_800, 3.52, 582_000_000, rgb(255, 60, 20), rgb(30, 20, 24), 10, true)

-- cosmic
pick("Stardust", 4_000, 3.58, 1_460_000_000, rgb(255, 244, 190), rgb(70, 60, 130), 3, true)
pick("Lunar", 5_400, 3.63, 3_640_000_000, rgb(200, 214, 255), rgb(60, 60, 110), 6, true)
pick("Nebula", 6_500, 3.68, 9_090_000_000, rgb(255, 90, 220), rgb(50, 30, 100), 7, true)
pick("Void", 7_900, 3.74, 22_700_000_000, rgb(140, 80, 255), rgb(24, 16, 44), 9, true)
pick("Singularity", 9_600, 3.79, 56_800_000_000, rgb(120, 240, 255), rgb(12, 10, 24), 9, true)

-- crystal
pick("Quartz", 12_000, 3.85, 142_000_000_000, rgb(236, 226, 255), rgb(120, 96, 160), 4, true)
pick("Amethyst", 14_000, 3.9, 355_000_000_000, rgb(190, 110, 255), rgb(80, 50, 130), 6, true)
pick("Prism", 17_000, 3.95, 888_000_000_000, rgb(120, 255, 255), rgb(90, 60, 140), 11, true)
pick("Heartstone", 21_000, 4.01, 2_220_000_000_000, rgb(255, 90, 190), rgb(70, 40, 110), 10, true)
pick("Prismatic", 26_000, 4.06, 5_550_000_000_000, rgb(255, 170, 255), rgb(240, 240, 255), 11, true)

-- olympus
pick("Marble", 32_000, 4.12, 13_900_000_000_000, rgb(244, 240, 230), rgb(190, 170, 130), 4, true)
pick("Orichalcum", 39_000, 4.17, 34_700_000_000_000, rgb(255, 160, 84), rgb(230, 220, 200), 5, true)
pick("Olympian", 49_000, 4.22, 86_700_000_000_000, rgb(255, 214, 90), rgb(240, 240, 232), 12, true)
pick("Titan", 60_000, 4.28, 217_000_000_000_000, rgb(110, 200, 255), rgb(230, 190, 80), 12, true)
pick("Zeus", 76_000, 4.33, 542_000_000_000_000, rgb(255, 250, 150), rgb(120, 150, 255), 12, true)

-- apeiron
pick("Primordial", 97_000, 4.38, 1_360_000_000_000_000, rgb(90, 255, 200), rgb(30, 30, 44), 13, true)
pick("Aether", 120_000, 4.44, 3_390_000_000_000_000, rgb(170, 200, 255), rgb(40, 40, 60), 11, true)
pick("Eternal", 160_000, 4.49, 8_470_000_000_000_000, rgb(255, 120, 170), rgb(20, 20, 30), 12, true)
pick("Chaos", 200_000, 4.55, 21_200_000_000_000_000, rgb(255, 30, 90), rgb(10, 10, 16), 13, true)
pick("Apeiron", 260_000, 4.6, 52_900_000_000_000_000, rgb(255, 255, 255), rgb(10, 10, 16), 13, true)

-- meadow
bag("Pouch", 15, 0, rgb(150, 110, 70), rgb(230, 190, 90))
bag("Sack", 30, 40, rgb(196, 170, 120), rgb(200, 80, 70))
bag("Backpack", 50, 80, rgb(70, 130, 220), rgb(255, 205, 60))
bag("Miner Pack", 75, 200, rgb(60, 170, 84), rgb(255, 150, 50))
bag("Harvest Pack", 120, 500, rgb(240, 170, 40), rgb(255, 240, 120))

-- canyon
bag("Desert Satchel", 130, 1_250, rgb(214, 160, 96), rgb(60, 170, 160))
bag("Barrel Pack", 190, 3_120, rgb(168, 96, 50), rgb(236, 196, 90))
bag("Nomad Pack", 280, 7_810, rgb(220, 96, 60), rgb(90, 210, 200))
bag("Ruby Trunk", 420, 19_500, rgb(178, 36, 56), rgb(255, 200, 60))
bag("Pharaoh Pack", 620, 48_800, rgb(246, 196, 50), rgb(40, 150, 220), true)

-- frost
bag("Snow Pouch", 910, 122_000, rgb(236, 244, 252), rgb(110, 180, 240))
bag("Frost Satchel", 1_300, 305_000, rgb(150, 205, 240), rgb(255, 255, 255))
bag("Igloo Pack", 2_000, 763_000, rgb(206, 230, 250), rgb(255, 110, 110), true)
bag("Glacier Pack", 3_000, 1_910_000, rgb(64, 140, 230), rgb(170, 250, 255), true)
bag("Aurora Pack", 4_500, 4_770_000, rgb(70, 60, 170), rgb(100, 255, 170), true)

-- magma
bag("Ember Pouch", 6_300, 11_900_000, rgb(120, 50, 36), rgb(255, 150, 50))
bag("Basalt Satchel", 9_000, 29_800_000, rgb(74, 66, 76), rgb(255, 96, 30))
bag("Lava Pack", 13_000, 74_500_000, rgb(210, 60, 24), rgb(255, 214, 70), true)
bag("Dragon Pack", 19_000, 186_000_000, rgb(60, 110, 40), rgb(255, 80, 40), true)
bag("Volcano Pack", 27_000, 466_000_000, rgb(52, 36, 40), rgb(255, 120, 20), true)

-- cosmic
bag("Star Pouch", 40_000, 1_160_000_000, rgb(60, 60, 130), rgb(255, 240, 140))
bag("Moon Satchel", 59_000, 2_910_000_000, rgb(190, 200, 230), rgb(110, 120, 255))
bag("Orbit Pack", 87_000, 7_280_000_000, rgb(40, 90, 190), rgb(255, 140, 210), true)
bag("Nebula Pack", 120_000, 18_200_000_000, rgb(150, 50, 190), rgb(90, 240, 255), true)
bag("Black Hole Pack", 140_000, 45_500_000_000, rgb(24, 16, 44), rgb(255, 160, 60), true)

-- crystal
bag("Quartz Pouch", 180_000, 114_000_000_000, rgb(232, 216, 246), rgb(200, 120, 255))
bag("Geode Satchel", 220_000, 284_000_000_000, rgb(104, 84, 130), rgb(255, 120, 230))
bag("Crystal Pack", 270_000, 711_000_000_000, rgb(80, 200, 230), rgb(255, 255, 255), true)
bag("Prism Pack", 340_000, 1_780_000_000_000, rgb(170, 90, 250), rgb(120, 255, 240), true)
bag("Crystal Heart Pack", 420_000, 4_440_000_000_000, rgb(250, 80, 170), rgb(255, 220, 250), true)

-- olympus
bag("Marble Pouch", 510_000, 11_100_000_000_000, rgb(240, 236, 226), rgb(230, 180, 70))
bag("Amphora Pack", 630_000, 27_800_000_000_000, rgb(206, 110, 64), rgb(255, 214, 110))
bag("Laurel Pack", 770_000, 69_400_000_000_000, rgb(90, 160, 80), rgb(255, 210, 70), true)
bag("Titan Pack", 950_000, 173_000_000_000_000, rgb(70, 120, 190), rgb(255, 200, 80), true)
bag("Zeus Pack", 1_200_000, 434_000_000_000_000, rgb(255, 240, 190), rgb(80, 170, 255), true)

-- apeiron
bag("Void Pouch", 1_500_000, 1_080_000_000_000_000, rgb(40, 40, 56), rgb(110, 255, 220))
bag("Aether Satchel", 2_000_000, 2_710_000_000_000_000, rgb(120, 150, 230), rgb(255, 255, 255))
bag("Eternal Pack", 2_600_000, 6_780_000_000_000_000, rgb(210, 60, 120), rgb(255, 230, 150), true)
bag("Chaos Pack", 3_400_000, 16_900_000_000_000_000, rgb(20, 16, 24), rgb(255, 30, 90), true)
bag("Apeiron Pack", 4_500_000, 42_400_000_000_000_000, rgb(250, 250, 255), rgb(150, 110, 255), true)

return table.freeze({
	PER_WORLD = PER_WORLD,
	pickaxes = pickaxes,
	backpacks = backpacks,
	-- Index of the world whose shop sells `tier`.
	worldIndex = function(tier: number): number
		return math.ceil(tier / PER_WORLD)
	end,
})
