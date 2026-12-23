--!strict
-- World (island) definitions. Eight islands float on a ring (radius 520)
-- around the hub, climbing higher as they get harder. Each keeps its own
-- colour identity inside the classic BrickColor palette below.

-- Classic plastic palette (BrickColor values) for the 2007-era brick look.
local rgb = Color3.fromRGB
local MEDIUM_STONE_GREY = rgb(163, 162, 165)
local BRIGHT_GREEN = rgb(75, 151, 75)
local BRIGHT_BLUE = rgb(13, 105, 172)
local BRIGHT_YELLOW = rgb(245, 205, 48)
local BRIGHT_RED = rgb(196, 40, 28)
local DARK_STONE_GREY = rgb(99, 95, 98)
local EARTH_GREEN = rgb(39, 70, 45)
local BRICK_YELLOW = rgb(215, 197, 154)
local WHITE = rgb(242, 243, 243)
local BLACK = rgb(27, 42, 53)
local BRIGHT_VIOLET = rgb(107, 50, 124)

-- Each zone has its own time of day and colour mood (docs/DIRECAO_DE_ARTE.md).
-- Atmosphere.Color tints the horizon, Atmosphere.Decay the far sky; day zones
-- use the engine sky (magma at dusk), the night zones the uploaded night
-- faces.
local DAY_AMBIENT = rgb(138, 138, 150)
local WARM_AMBIENT = rgb(150, 132, 120)
local NIGHT_AMBIENT = rgb(150, 142, 186)

export type WorldTheme = {
	ground: Color3,
	groundSide: Color3,
	underside: Color3,
	accent: Color3,
	fog: Color3,
	ambient: Color3,
	sky: Color3, -- Atmosphere.Decay
	skybox: string, -- "" engine sky | "sunset" | "night": faces in AssetIds.skies["<skybox>_<Face>"]
	clockTime: number,
	fogEnd: number,
	atmosphereDensity: number,
	music: string,
	tint: Color3, -- ColorCorrection.TintColor
	saturation: number, -- ColorCorrection.Saturation
	fall: Color3, -- what pours off the island edge
	fallKind: string, -- "water" | "sand" | "ice" | "lava" | "stardust" | "crystal" | "cloud" | "void"
}

export type World = {
	id: string,
	index: number,
	name: string,
	unlockCost: number,
	minRebirths: number,
	center: Vector3,
	eggId: string,
	theme: WorldTheme,
}

local list: { World } = {
	{
		id = "meadow",
		index = 1,
		name = "Pixel Meadows",
		unlockCost = 0,
		minRebirths = 0,
		center = Vector3.new(0, 0, -520),
		eggId = "meadow_egg",
		theme = {
			ground = BRIGHT_GREEN,
			groundSide = rgb(124, 88, 58), -- soil: reads against the grass on hills and the mine floor
			underside = DARK_STONE_GREY,
			accent = BRIGHT_YELLOW,
			fog = rgb(190, 228, 255),
			ambient = DAY_AMBIENT,
			sky = rgb(110, 165, 235),
			skybox = "",
			clockTime = 13,
			fogEnd = 2000,
			atmosphereDensity = 0.3,
			music = "music_meadow",
			tint = rgb(255, 252, 244),
			saturation = 0.14,
			fall = rgb(90, 190, 255),
			fallKind = "water",
		},
	},
	{
		id = "canyon",
		index = 2,
		name = "Dusty Dunes",
		unlockCost = 2_500,
		minRebirths = 0,
		center = Vector3.new(368, 30, -368),
		eggId = "canyon_egg",
		theme = {
			ground = BRICK_YELLOW,
			groundSide = BRIGHT_YELLOW,
			underside = DARK_STONE_GREY,
			accent = BRIGHT_RED,
			fog = rgb(255, 214, 160),
			ambient = WARM_AMBIENT,
			sky = rgb(214, 140, 80),
			skybox = "",
			clockTime = 16.4,
			fogEnd = 2000,
			atmosphereDensity = 0.36,
			music = "music_canyon",
			tint = rgb(255, 238, 214),
			saturation = 0.12,
			fall = rgb(236, 200, 120),
			fallKind = "sand",
		},
	},
	{
		id = "frost",
		index = 3,
		name = "Frosty Peaks",
		unlockCost = 150_000,
		minRebirths = 1,
		center = Vector3.new(520, 60, 0),
		eggId = "frost_egg",
		theme = {
			ground = WHITE,
			groundSide = BRIGHT_BLUE,
			underside = MEDIUM_STONE_GREY,
			accent = BRIGHT_BLUE,
			fog = rgb(214, 236, 255),
			ambient = DAY_AMBIENT,
			sky = rgb(150, 190, 240),
			skybox = "",
			clockTime = 9.5,
			fogEnd = 2000,
			atmosphereDensity = 0.42,
			music = "music_frost",
			tint = rgb(236, 246, 255),
			saturation = 0.06,
			fall = rgb(170, 225, 255),
			fallKind = "ice",
		},
	},
	{
		id = "magma",
		index = 4,
		name = "Magma Core",
		unlockCost = 12_000_000,
		minRebirths = 3,
		center = Vector3.new(368, 90, 368),
		eggId = "magma_egg",
		theme = {
			ground = DARK_STONE_GREY,
			groundSide = BRIGHT_RED,
			underside = BLACK,
			accent = BRIGHT_RED,
			fog = rgb(255, 150, 90),
			ambient = WARM_AMBIENT,
			sky = rgb(120, 44, 52),
			skybox = "",
			clockTime = 17.7,
			fogEnd = 2000,
			atmosphereDensity = 0.3,
			music = "music_magma",
			tint = rgb(255, 232, 220),
			saturation = 0.16,
			fall = rgb(255, 110, 30),
			fallKind = "lava",
		},
	},
	{
		id = "cosmic",
		index = 5,
		name = "Cosmic Void",
		unlockCost = 1_500_000_000,
		minRebirths = 6,
		center = Vector3.new(0, 120, 520),
		eggId = "cosmic_egg",
		theme = {
			ground = rgb(66, 50, 118),
			groundSide = BRIGHT_VIOLET,
			underside = BLACK,
			accent = BRIGHT_BLUE,
			fog = rgb(70, 40, 140),
			ambient = NIGHT_AMBIENT,
			sky = rgb(20, 10, 50),
			skybox = "night",
			clockTime = 0,
			fogEnd = 2000,
			atmosphereDensity = 0.3,
			music = "music_cosmic",
			tint = rgb(238, 232, 255),
			saturation = 0.18,
			fall = rgb(190, 130, 255),
			fallKind = "stardust",
		},
	},
	{
		id = "crystal",
		index = 6,
		name = "Crystal Caverns",
		unlockCost = 250_000_000_000,
		minRebirths = 10,
		center = Vector3.new(-368, 80, 368),
		eggId = "crystal_egg",
		theme = {
			ground = BRIGHT_VIOLET,
			groundSide = DARK_STONE_GREY,
			underside = BLACK,
			accent = WHITE,
			fog = rgb(190, 160, 255),
			ambient = NIGHT_AMBIENT,
			sky = rgb(80, 50, 170),
			skybox = "",
			clockTime = 18.9,
			fogEnd = 2000,
			atmosphereDensity = 0.36,
			music = "music_crystal",
			tint = rgb(244, 236, 255),
			saturation = 0.16,
			fall = rgb(120, 240, 255),
			fallKind = "crystal",
		},
	},
	{
		id = "olympus",
		index = 7,
		name = "Mount Olympus",
		unlockCost = 50_000_000_000_000,
		minRebirths = 20,
		center = Vector3.new(-520, 150, 0),
		eggId = "olympus_egg",
		theme = {
			ground = WHITE,
			groundSide = BRICK_YELLOW,
			underside = MEDIUM_STONE_GREY,
			accent = BRIGHT_YELLOW,
			fog = rgb(255, 232, 196),
			ambient = WARM_AMBIENT,
			sky = rgb(236, 176, 126),
			skybox = "",
			clockTime = 7.1,
			fogEnd = 2000,
			atmosphereDensity = 0.32,
			music = "music_olympus",
			tint = rgb(255, 246, 226),
			saturation = 0.1,
			fall = rgb(250, 250, 255),
			fallKind = "cloud",
		},
	},
	{
		id = "apeiron",
		index = 8,
		name = "Apeiron Rift",
		unlockCost = 46_000_000_000_000_000,
		minRebirths = 46,
		center = Vector3.new(-368, 200, -368),
		eggId = "apeiron_egg",
		theme = {
			ground = rgb(46, 46, 62),
			groundSide = BLACK,
			underside = BLACK,
			accent = WHITE,
			fog = rgb(24, 22, 34),
			ambient = NIGHT_AMBIENT,
			sky = rgb(6, 6, 12),
			skybox = "night",
			clockTime = 0,
			fogEnd = 2000,
			atmosphereDensity = 0.3,
			music = "music_apeiron",
			tint = rgb(240, 240, 255),
			saturation = -0.1,
			fall = rgb(255, 255, 255),
			fallKind = "void",
		},
	},
}

local byId: { [string]: World } = {}
for _, world in list do
	byId[world.id] = world
end

local HUB_THEME: WorldTheme = {
	ground = rgb(88, 170, 82),
	groundSide = rgb(118, 84, 56),
	underside = DARK_STONE_GREY,
	accent = BRIGHT_YELLOW,
	fog = rgb(200, 226, 255),
	ambient = DAY_AMBIENT,
	sky = rgb(110, 155, 225),
	skybox = "",
	clockTime = 14,
	fogEnd = 2000,
	atmosphereDensity = 0.28,
	music = "music_hub",
	tint = rgb(255, 252, 246),
	saturation = 0.12,
	fall = rgb(90, 190, 255),
	fallKind = "water",
}

return table.freeze({
	list = list,
	byId = byId,
	HUB_ID = "hub",
	HUB_CENTER = Vector3.new(0, 0, 0),
	HUB_THEME = HUB_THEME,
	PALETTE = table.freeze({
		mediumStoneGrey = MEDIUM_STONE_GREY,
		brightGreen = BRIGHT_GREEN,
		brightBlue = BRIGHT_BLUE,
		brightYellow = BRIGHT_YELLOW,
		brightRed = BRIGHT_RED,
		darkStoneGrey = DARK_STONE_GREY,
		earthGreen = EARTH_GREEN,
		brickYellow = BRICK_YELLOW,
		white = WHITE,
		black = BLACK,
		brightViolet = BRIGHT_VIOLET,
	}),
	ISLAND_RADIUS = 130, -- half-size of a world island top (studs)
	HUB_RADIUS = 110,
})
