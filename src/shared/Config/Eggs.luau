--!strict
-- Eggs and their drop tables. Odds shown to players are computed from these
-- weights (see Formulas.hatchOdds) so the UI can never drift from the server.

export type EggEntry = { petId: string, weight: number }

export type Egg = {
	id: string,
	name: string,
	world: string, -- world id, or "hub" for the Mythic Egg
	currency: string, -- "coins" | "gems"
	price: number,
	shell: Color3,
	spots: Color3,
	pets: { EggEntry },
	paidRandom: boolean, -- purchasable-currency eggs fall under paid random item policy
}

local rgb = Color3.fromRGB

local list: { Egg } = {
	{
		id = "meadow_egg",
		name = "Meadow Egg",
		world = "meadow",
		currency = "coins",
		price = 100,
		shell = rgb(250, 250, 240),
		spots = rgb(110, 210, 90),
		paidRandom = false,
		pets = {
			{ petId = "bunny", weight = 45 },
			{ petId = "puppy", weight = 30 },
			{ petId = "kitty", weight = 15 },
			{ petId = "fox", weight = 7.48 },
			{ petId = "owl", weight = 2 },
			{ petId = "unicorn", weight = 0.5 },
			{ petId = "clover_spirit", weight = 0.02 },
		},
	},
	{
		id = "canyon_egg",
		name = "Dune Egg",
		world = "canyon",
		currency = "coins",
		price = 8_000,
		shell = rgb(240, 210, 150),
		spots = rgb(220, 110, 50),
		paidRandom = false,
		pets = {
			{ petId = "lizard", weight = 45 },
			{ petId = "scorpion", weight = 30 },
			{ petId = "camel", weight = 15 },
			{ petId = "fennec", weight = 7.48 },
			{ petId = "sphinx_cat", weight = 2 },
			{ petId = "golden_scarab", weight = 0.5 },
			{ petId = "sand_djinn", weight = 0.02 },
		},
	},
	{
		id = "frost_egg",
		name = "Frost Egg",
		world = "frost",
		currency = "coins",
		price = 500_000,
		shell = rgb(220, 240, 255),
		spots = rgb(90, 170, 255),
		paidRandom = false,
		pets = {
			{ petId = "penguin", weight = 45 },
			{ petId = "seal", weight = 30 },
			{ petId = "snow_owl", weight = 15 },
			{ petId = "arctic_wolf", weight = 7.48 },
			{ petId = "yeti", weight = 2 },
			{ petId = "ice_dragon", weight = 0.5 },
			{ petId = "aurora_fox", weight = 0.02 },
		},
	},
	{
		id = "magma_egg",
		name = "Magma Egg",
		world = "magma",
		currency = "coins",
		price = 40_000_000,
		shell = rgb(70, 50, 50),
		spots = rgb(255, 110, 30),
		paidRandom = false,
		pets = {
			{ petId = "lava_slime", weight = 45 },
			{ petId = "fire_bat", weight = 30 },
			{ petId = "salamander", weight = 15 },
			{ petId = "magma_golem", weight = 7.48 },
			{ petId = "inferno_hound", weight = 2 },
			{ petId = "phoenix", weight = 0.5 },
			{ petId = "ember_king", weight = 0.02 },
		},
	},
	{
		id = "cosmic_egg",
		name = "Cosmic Egg",
		world = "cosmic",
		currency = "coins",
		price = 4_000_000_000,
		shell = rgb(50, 30, 100),
		spots = rgb(120, 255, 240),
		paidRandom = false,
		pets = {
			{ petId = "star_blob", weight = 45 },
			{ petId = "alien", weight = 30 },
			{ petId = "moon_bunny", weight = 15 },
			{ petId = "comet_cat", weight = 7.48 },
			{ petId = "nebula_whale", weight = 2 },
			{ petId = "galaxy_dragon", weight = 0.5 },
			{ petId = "black_hole_cat", weight = 0.02 },
		},
	},
	{
		id = "mythic_egg",
		name = "Mythic Egg",
		world = "hub",
		currency = "gems",
		price = 750,
		shell = rgb(255, 90, 200),
		spots = rgb(255, 240, 120),
		paidRandom = true,
		pets = {
			{ petId = "pixel_knight", weight = 55 },
			{ petId = "crystal_golem", weight = 30 },
			{ petId = "rainbow_unicorn", weight = 11 },
			{ petId = "shadow_dragon", weight = 3.5 },
			{ petId = "angel_cat", weight = 0.45 },
			{ petId = "pixel_titan", weight = 0.05 },
		},
	},
}

local byId: { [string]: Egg } = {}
for _, egg in list do
	byId[egg.id] = egg
end

return table.freeze({
	list = list,
	byId = byId,
	MAX_DISTANCE = 18, -- studs from the egg stand to be allowed to hatch
})
