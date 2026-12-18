--!strict
-- Pickaxes (damage + swing rate) and backpacks (capacity), bought with coins.
-- Index in each list is the "tier" stored in the profile.

export type Pickaxe = {
	tier: number,
	name: string,
	power: number,
	speed: number, -- swings per second
	price: number,
	head: Color3,
	handle: Color3,
	glow: boolean,
}

export type Backpack = {
	tier: number,
	name: string,
	capacity: number,
	price: number,
	color: Color3,
}

local rgb = Color3.fromRGB

local pickaxes: { Pickaxe } = {
	{
		tier = 1,
		name = "Wooden Pickaxe",
		power = 1,
		speed = 2.5,
		price = 0,
		head = rgb(150, 110, 70),
		handle = rgb(110, 76, 44),
		glow = false,
	},
	{
		tier = 2,
		name = "Stone Pickaxe",
		power = 2,
		speed = 2.6,
		price = 75,
		head = rgb(130, 130, 134),
		handle = rgb(110, 76, 44),
		glow = false,
	},
	{
		tier = 3,
		name = "Copper Pickaxe",
		power = 4,
		speed = 2.7,
		price = 400,
		head = rgb(224, 128, 72),
		handle = rgb(96, 66, 40),
		glow = false,
	},
	{
		tier = 4,
		name = "Iron Pickaxe",
		power = 8,
		speed = 2.8,
		price = 2_000,
		head = rgb(220, 220, 226),
		handle = rgb(96, 66, 40),
		glow = false,
	},
	{
		tier = 5,
		name = "Golden Pickaxe",
		power = 18,
		speed = 3.0,
		price = 12_000,
		head = rgb(255, 210, 50),
		handle = rgb(80, 54, 34),
		glow = false,
	},
	{
		tier = 6,
		name = "Ruby Pickaxe",
		power = 45,
		speed = 3.1,
		price = 90_000,
		head = rgb(230, 30, 60),
		handle = rgb(60, 40, 30),
		glow = true,
	},
	{
		tier = 7,
		name = "Frost Pickaxe",
		power = 120,
		speed = 3.2,
		price = 750_000,
		head = rgb(140, 230, 255),
		handle = rgb(60, 90, 140),
		glow = true,
	},
	{
		tier = 8,
		name = "Magma Pickaxe",
		power = 400,
		speed = 3.4,
		price = 8_000_000,
		head = rgb(255, 100, 30),
		handle = rgb(40, 30, 30),
		glow = true,
	},
	{
		tier = 9,
		name = "Cosmic Pickaxe",
		power = 1_500,
		speed = 3.6,
		price = 120_000_000,
		head = rgb(150, 90, 255),
		handle = rgb(30, 20, 60),
		glow = true,
	},
	{
		tier = 10,
		name = "Mythic Pickaxe",
		power = 5_000,
		speed = 4.0,
		price = 2_500_000_000,
		head = rgb(255, 80, 200),
		handle = rgb(255, 255, 255),
		glow = true,
	},
}

local backpacks: { Backpack } = {
	{ tier = 1, name = "Pouch", capacity = 15, price = 0, color = rgb(150, 110, 70) },
	{ tier = 2, name = "Sack", capacity = 40, price = 100, color = rgb(196, 170, 120) },
	{ tier = 3, name = "Backpack", capacity = 100, price = 800, color = rgb(70, 130, 220) },
	{ tier = 4, name = "Big Backpack", capacity = 250, price = 6_000, color = rgb(60, 180, 90) },
	{ tier = 5, name = "Miner Pack", capacity = 600, price = 45_000, color = rgb(240, 180, 40) },
	{ tier = 6, name = "Crystal Pack", capacity = 1_500, price = 400_000, color = rgb(200, 90, 255) },
	{ tier = 7, name = "Frost Pack", capacity = 4_000, price = 3_500_000, color = rgb(140, 220, 255) },
	{ tier = 8, name = "Magma Pack", capacity = 10_000, price = 40_000_000, color = rgb(255, 90, 30) },
	{ tier = 9, name = "Cosmic Pack", capacity = 30_000, price = 600_000_000, color = rgb(110, 70, 220) },
	{
		tier = 10,
		name = "Infinity Pack",
		capacity = 100_000,
		price = 10_000_000_000,
		color = rgb(255, 255, 255),
	},
}

return table.freeze({
	pickaxes = pickaxes,
	backpacks = backpacks,
})
