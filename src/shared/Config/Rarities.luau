--!strict
-- Two rarity ladders:
--  * `grades`  — the 7 ore grades (Common … Secret), used by ore spawns and gem drops.
--  * `levels`  — the 46 Greek pet rarity levels. Level 46, "Apeiron" (the
--                boundless), is held by exactly one pet in the whole game.

export type Grade = {
	id: string,
	order: number,
	color: Color3,
	gemChance: number, -- ore break -> chance to drop gems
	letterChance: number, -- ore break -> chance to drop a Word Forge letter
}

export type Level = {
	level: number,
	name: string,
	color: Color3,
	glow: boolean, -- neon accents on the pet model
	rainbow: boolean, -- animated rainbow label/aura
}

local grades: { Grade } = {
	{
		id = "Common",
		order = 1,
		color = Color3.fromRGB(190, 190, 190),
		gemChance = 0.002,
		letterChance = 0.02,
	},
	{
		id = "Uncommon",
		order = 2,
		color = Color3.fromRGB(92, 214, 92),
		gemChance = 0.006,
		letterChance = 0.03,
	},
	{ id = "Rare", order = 3, color = Color3.fromRGB(64, 170, 255), gemChance = 0.02, letterChance = 0.05 },
	{ id = "Epic", order = 4, color = Color3.fromRGB(184, 92, 255), gemChance = 0.06, letterChance = 0.08 },
	{
		id = "Legendary",
		order = 5,
		color = Color3.fromRGB(255, 184, 40),
		gemChance = 0.15,
		letterChance = 0.15,
	},
	{ id = "Mythic", order = 6, color = Color3.fromRGB(255, 80, 140), gemChance = 0.4, letterChance = 0.3 },
	{ id = "Secret", order = 7, color = Color3.fromRGB(30, 30, 30), gemChance = 1, letterChance = 1 },
}

local gradeById: { [string]: Grade } = {}
for _, grade in grades do
	gradeById[grade.id] = grade
end

-- 24 classical letters, 6 archaic letters, 16 gods and primordials.
local LEVEL_NAMES = {
	"Alpha",
	"Beta",
	"Gamma",
	"Delta",
	"Epsilon",
	"Zeta",
	"Eta",
	"Theta",
	"Iota",
	"Kappa",
	"Lambda",
	"Mu",
	"Nu",
	"Xi",
	"Omicron",
	"Pi",
	"Rho",
	"Sigma",
	"Tau",
	"Upsilon",
	"Phi",
	"Chi",
	"Psi",
	"Omega",
	"Digamma",
	"Heta",
	"San",
	"Koppa",
	"Sampi",
	"Stigma",
	"Hermes",
	"Artemis",
	"Apollo",
	"Athena",
	"Ares",
	"Hephaestus",
	"Poseidon",
	"Hades",
	"Hera",
	"Zeus",
	"Kronos",
	"Gaia",
	"Uranus",
	"Nyx",
	"Chaos",
	"Apeiron",
}

-- Colors sweep the hue wheel twice (letters, then archaic+gods) and get
-- brighter as they climb, so neighbouring levels are always distinguishable.
local levels: { Level } = {}
for index, name in LEVEL_NAMES do
	local hue: number
	local sat: number
	local val: number
	if index <= 24 then
		hue = ((index - 1) / 24 * 0.85 + 0.33) % 1
		sat = 0.35 + 0.5 * (index / 24)
		val = 0.75 + 0.2 * (index / 24)
	else
		hue = ((index - 25) / 21 * 1.0 + 0.08) % 1
		sat = 0.85
		val = 1
	end
	local color = Color3.fromHSV(hue, sat, val)
	if index == 1 then
		color = Color3.fromRGB(196, 196, 196)
	elseif index == 46 then
		color = Color3.fromRGB(255, 255, 255)
	end
	table.insert(levels, {
		level = index,
		name = name,
		color = color,
		glow = index >= 18,
		rainbow = index >= 40,
	})
end

return table.freeze({
	grades = grades,
	gradeById = gradeById,
	levels = levels,
	MAX_LEVEL = 46,
	-- Ore grade lookup (falls back to Common).
	get = function(id: string): Grade
		return gradeById[id] or grades[1]
	end,
	-- Pet level lookup (clamped to 1..46).
	level = function(level: number): Level
		return levels[math.clamp(math.floor(level), 1, 46)]
	end,
})
