--!strict
-- Short camera scenes, each played once per player: the opening on Pixel
-- Meadows (where every new player starts), a tour of the hub and an arrival
-- scene for every other island. Positions are local to the zone's frame: on
-- islands -Z faces the hub (arrival side) and the landmark stands at z = 138.

local Worlds = require(script.Parent.Worlds)

export type Shot = {
	from: Vector3, -- camera start
	to: Vector3, -- camera end
	lookFrom: Vector3,
	lookTo: Vector3,
	seconds: number,
	title: string,
	text: string,
}

local v = Vector3.new

local function shot(
	from: Vector3,
	to: Vector3,
	lookFrom: Vector3,
	lookTo: Vector3,
	seconds: number,
	title: string,
	text: string
): Shot
	return {
		from = from,
		to = to,
		lookFrom = lookFrom,
		lookTo = lookTo,
		seconds = seconds,
		title = title,
		text = text,
	}
end

-- world id -> { tagline, landmark name, landmark line }
local ARRIVALS: { [string]: { string } } = {
	canyon = { "Gold sleeps under the sand", "The Sunstone Arch", "Older than every map" },
	frost = { "Cold air, colder diamonds", "The Frost Lighthouse", "Its beam never stops turning" },
	magma = { "Mind your step", "The Magma Core", "Its lava never sleeps" },
	cosmic = { "You left the sky behind", "The Star Observatory", "Someone up there is watching" },
	crystal = { "Every wall is a treasure", "The Crystal Spire", "It hums when you get close" },
	olympus = { "Mine where the gods walk", "The Golden Gate", "Only the worthy pass" },
	apeiron = { "The end of everything countable", "The Shattered Cube", "Infinity, broken in eight" },
}

local scenes: { [string]: { Shot } } = {}

for id, words in ARRIVALS do
	scenes[id] = {
		shot(v(74, 54, -128), v(26, 40, -112), v(0, 4, 0), v(0, 10, 40), 3.4, Worlds.byId[id].name, words[1]),
		shot(v(-44, 30, 62), v(30, 36, 66), v(0, 22, 138), v(0, 26, 138), 3, words[2], words[3]),
	}
end

scenes.meadow = {
	shot(
		v(120, 86, -150),
		v(58, 52, -122),
		v(0, 0, 10),
		v(0, 6, 40),
		4,
		"PIXEL MINES",
		"A whole sky full of islands to dig"
	),
	shot(
		v(-34, 20, -44),
		v(24, 17, -40),
		v(0, 0, 14),
		v(4, 0, 18),
		2.8,
		"Mine ores",
		"Rare ones glow. Dig them first!"
	),
	shot(
		v(-8, 17, -46),
		v(-20, 15, -48),
		v(-26, 3, -72),
		v(-48, 3, -70),
		2.8,
		"Sell and upgrade",
		"Better pickaxes, bigger backpacks"
	),
	shot(
		v(18, 13, -48),
		v(32, 11, -50),
		v(28, 4, -70),
		v(28, 5, -70),
		2.6,
		"Hatch pets",
		"They follow you and make you stronger"
	),
}

scenes[Worlds.HUB_ID] = {
	shot(
		v(96, 78, 132),
		v(20, 62, 128),
		v(0, 0, 0),
		v(0, 4, 0),
		3.6,
		"Pixel Hub",
		"Eight portals, eight worlds"
	),
	shot(
		v(-42, 34, 34),
		v(-30, 26, -34),
		v(0, 6, -40),
		v(20, 6, -60),
		3,
		"Everything starts here",
		"Rare eggs, the Word Forge and the Rebirth Temple"
	),
}

for _, list in scenes do
	table.freeze(list)
end

return table.freeze(scenes)
