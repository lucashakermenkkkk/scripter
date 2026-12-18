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

-- Sunset lighting shared by the daytime zones; cosmic and apeiron are night.
local SUNSET_CLOCK = 17.6
local SUNSET_HAZE = rgb(255, 120, 60) -- Atmosphere.Color without an uploaded sky
local SUNSET_DECAY = rgb(120, 20, 10)
local DAY_AMBIENT = rgb(128, 128, 128)
local NIGHT_HAZE = rgb(40, 20, 80)
local NIGHT_DECAY = rgb(10, 5, 25)
local NIGHT_AMBIENT = rgb(110, 105, 135)

export type WorldTheme = {
	ground: Color3,
	groundSide: Color3,
	underside: Color3,
	accent: Color3,
	fog: Color3,
	ambient: Color3,
	sky: Color3, -- Atmosphere.Decay
	skybox: string, -- "sunset" | "night": faces in AssetIds.skies["<skybox>_<Face>"]
	clockTime: number,
	fogEnd: number,
	atmosphereDensity: number,
	music: string,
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
			groundSide = EARTH_GREEN,
			underside = DARK_STONE_GREY,
			accent = BRIGHT_YELLOW,
			fog = SUNSET_HAZE,
			ambient = DAY_AMBIENT,
			sky = SUNSET_DECAY,
			skybox = "sunset",
			clockTime = SUNSET_CLOCK,
			fogEnd = 2000,
			atmosphereDensity = 0.3,
			music = "music_meadow",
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
			fog = SUNSET_HAZE,
			ambient = DAY_AMBIENT,
			sky = SUNSET_DECAY,
			skybox = "sunset",
			clockTime = SUNSET_CLOCK,
			fogEnd = 2000,
			atmosphereDensity = 0.3,
			music = "music_canyon",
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
			fog = SUNSET_HAZE,
			ambient = DAY_AMBIENT,
			sky = SUNSET_DECAY,
			skybox = "sunset",
			clockTime = SUNSET_CLOCK,
			fogEnd = 2000,
			atmosphereDensity = 0.3,
			music = "music_frost",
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
			fog = SUNSET_HAZE,
			ambient = DAY_AMBIENT,
			sky = SUNSET_DECAY,
			skybox = "sunset",
			clockTime = SUNSET_CLOCK,
			fogEnd = 2000,
			atmosphereDensity = 0.3,
			music = "music_magma",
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
			ground = BLACK,
			groundSide = BRIGHT_VIOLET,
			underside = BLACK,
			accent = BRIGHT_BLUE,
			fog = NIGHT_HAZE,
			ambient = NIGHT_AMBIENT,
			sky = NIGHT_DECAY,
			skybox = "night",
			clockTime = 0,
			fogEnd = 2000,
			atmosphereDensity = 0.3,
			music = "music_cosmic",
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
			fog = SUNSET_HAZE,
			ambient = DAY_AMBIENT,
			sky = SUNSET_DECAY,
			skybox = "sunset",
			clockTime = SUNSET_CLOCK,
			fogEnd = 2000,
			atmosphereDensity = 0.3,
			music = "music_crystal",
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
			fog = SUNSET_HAZE,
			ambient = DAY_AMBIENT,
			sky = SUNSET_DECAY,
			skybox = "sunset",
			clockTime = SUNSET_CLOCK,
			fogEnd = 2000,
			atmosphereDensity = 0.3,
			music = "music_olympus",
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
			ground = BLACK,
			groundSide = BLACK,
			underside = BLACK,
			accent = WHITE,
			fog = NIGHT_HAZE,
			ambient = NIGHT_AMBIENT,
			sky = NIGHT_DECAY,
			skybox = "night",
			clockTime = 0,
			fogEnd = 2000,
			atmosphereDensity = 0.3,
			music = "music_apeiron",
		},
	},
}

local byId: { [string]: World } = {}
for _, world in list do
	byId[world.id] = world
end

local HUB_THEME: WorldTheme = {
	ground = MEDIUM_STONE_GREY,
	groundSide = DARK_STONE_GREY,
	underside = DARK_STONE_GREY,
	accent = BRIGHT_YELLOW,
	fog = SUNSET_HAZE,
	ambient = DAY_AMBIENT,
	sky = SUNSET_DECAY,
	skybox = "sunset",
	clockTime = SUNSET_CLOCK,
	fogEnd = 2000,
	atmosphereDensity = 0.3,
	music = "music_hub",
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
