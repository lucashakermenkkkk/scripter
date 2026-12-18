--!strict
-- World (island) definitions. Positions are island centers; the hub sits at
-- the origin and the islands float around it at different heights.

export type WorldTheme = {
	ground: Color3,
	groundSide: Color3,
	underside: Color3,
	accent: Color3,
	fog: Color3,
	ambient: Color3,
	sky: Color3,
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
		center = Vector3.new(0, 0, -420),
		eggId = "meadow_egg",
		theme = {
			ground = Color3.fromRGB(98, 196, 72),
			groundSide = Color3.fromRGB(134, 96, 58),
			underside = Color3.fromRGB(102, 74, 48),
			accent = Color3.fromRGB(255, 214, 92),
			fog = Color3.fromRGB(170, 220, 255),
			ambient = Color3.fromRGB(120, 130, 140),
			sky = Color3.fromRGB(120, 190, 255),
			clockTime = 13.5,
			fogEnd = 900,
			atmosphereDensity = 0.28,
			music = "music_meadow",
		},
	},
	{
		id = "canyon",
		index = 2,
		name = "Dusty Dunes",
		unlockCost = 2_500,
		minRebirths = 0,
		center = Vector3.new(420, 40, -200),
		eggId = "canyon_egg",
		theme = {
			ground = Color3.fromRGB(236, 200, 120),
			groundSide = Color3.fromRGB(205, 150, 88),
			underside = Color3.fromRGB(170, 112, 66),
			accent = Color3.fromRGB(255, 120, 60),
			fog = Color3.fromRGB(255, 214, 160),
			ambient = Color3.fromRGB(150, 120, 100),
			sky = Color3.fromRGB(255, 190, 120),
			clockTime = 16.2,
			fogEnd = 850,
			atmosphereDensity = 0.35,
			music = "music_canyon",
		},
	},
	{
		id = "frost",
		index = 3,
		name = "Frosty Peaks",
		unlockCost = 150_000,
		minRebirths = 1,
		center = Vector3.new(420, 80, 260),
		eggId = "frost_egg",
		theme = {
			ground = Color3.fromRGB(236, 246, 255),
			groundSide = Color3.fromRGB(150, 190, 230),
			underside = Color3.fromRGB(96, 132, 176),
			accent = Color3.fromRGB(120, 220, 255),
			fog = Color3.fromRGB(210, 230, 255),
			ambient = Color3.fromRGB(130, 150, 180),
			sky = Color3.fromRGB(180, 210, 255),
			clockTime = 10.5,
			fogEnd = 700,
			atmosphereDensity = 0.42,
			music = "music_frost",
		},
	},
	{
		id = "magma",
		index = 4,
		name = "Magma Core",
		unlockCost = 12_000_000,
		minRebirths = 3,
		center = Vector3.new(-420, 60, 260),
		eggId = "magma_egg",
		theme = {
			ground = Color3.fromRGB(60, 52, 56),
			groundSide = Color3.fromRGB(40, 34, 38),
			underside = Color3.fromRGB(28, 22, 26),
			accent = Color3.fromRGB(255, 110, 30),
			fog = Color3.fromRGB(120, 50, 30),
			ambient = Color3.fromRGB(140, 80, 60),
			sky = Color3.fromRGB(90, 30, 20),
			clockTime = 18.4,
			fogEnd = 650,
			atmosphereDensity = 0.45,
			music = "music_magma",
		},
	},
	{
		id = "cosmic",
		index = 5,
		name = "Cosmic Void",
		unlockCost = 1_500_000_000,
		minRebirths = 6,
		center = Vector3.new(-420, 120, -200),
		eggId = "cosmic_egg",
		theme = {
			ground = Color3.fromRGB(58, 40, 110),
			groundSide = Color3.fromRGB(36, 24, 74),
			underside = Color3.fromRGB(20, 12, 44),
			accent = Color3.fromRGB(120, 255, 240),
			fog = Color3.fromRGB(40, 20, 80),
			ambient = Color3.fromRGB(110, 90, 170),
			sky = Color3.fromRGB(20, 10, 50),
			clockTime = 0,
			fogEnd = 900,
			atmosphereDensity = 0.3,
			music = "music_cosmic",
		},
	},
}

local byId: { [string]: World } = {}
for _, world in list do
	byId[world.id] = world
end

local HUB_THEME: WorldTheme = {
	ground = Color3.fromRGB(110, 200, 90),
	groundSide = Color3.fromRGB(140, 100, 60),
	underside = Color3.fromRGB(100, 76, 52),
	accent = Color3.fromRGB(255, 220, 80),
	fog = Color3.fromRGB(180, 225, 255),
	ambient = Color3.fromRGB(125, 135, 145),
	sky = Color3.fromRGB(120, 190, 255),
	clockTime = 14.5,
	fogEnd = 1100,
	atmosphereDensity = 0.25,
	music = "music_hub",
}

return table.freeze({
	list = list,
	byId = byId,
	HUB_ID = "hub",
	HUB_CENTER = Vector3.new(0, 0, 0),
	HUB_THEME = HUB_THEME,
	ISLAND_RADIUS = 150, -- half-size of a world island top (studs)
	HUB_RADIUS = 110,
})
