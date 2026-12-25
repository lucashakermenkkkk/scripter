--!strict
-- Potions, game passes and developer products.
-- IDs are 0 until you create the passes/products on the Creator Dashboard;
-- run tools/upload_assets.py or edit this file to fill them in. With an id of 0
-- purchases are simulated in Studio and hidden in live servers.

export type Potion = {
	paidRandom: boolean?, -- luck, or currency that buys eggs: blocked where paid random items are restricted
	id: string,
	name: string,
	description: string,
	duration: number,
	gemPrice: number,
	color: Color3,
}

export type GamePass = {
	paidRandom: boolean?, -- luck, or currency that buys eggs: blocked where paid random items are restricted
	key: string,
	id: number,
	name: string,
	description: string,
	robux: number,
	icon: string,
}

export type Product = {
	paidRandom: boolean?, -- luck, or currency that buys eggs: blocked where paid random items are restricted
	key: string,
	id: number,
	name: string,
	description: string,
	robux: number,
	icon: string,
	kind: string, -- gems | coins | serverLuck | potions
	amount: number,
}

local rgb = Color3.fromRGB

local potions: { Potion } = {
	{
		id = "coins2x",
		name = "Coin Potion",
		description = "2x coins for 15 minutes",
		duration = 900,
		gemPrice = 60,
		color = rgb(255, 210, 50),
	},
	{
		id = "luck2x",
		paidRandom = true,
		name = "Luck Potion",
		description = "2x egg luck and gem drops for 15 minutes",
		duration = 900,
		gemPrice = 80,
		color = rgb(90, 230, 110),
	},
	{
		id = "power2x",
		name = "Power Potion",
		description = "2x mining damage for 15 minutes",
		duration = 900,
		gemPrice = 60,
		color = rgb(255, 80, 80),
	},
}

local passes: { GamePass } = {
	{
		key = "vip",
		id = 2132113233,
		name = "VIP",
		description = "+25% coins, VIP chat tag and a free daily VIP chest",
		robux = 599,
		icon = "icon_vip",
	},
	{
		key = "coins2x",
		id = 2130751407,
		name = "2x Coins",
		description = "Double every coin you earn, forever",
		robux = 99,
		icon = "icon_coin",
	},
	{
		key = "autoMine",
		id = 2129941440,
		name = "Auto Mine",
		description = "Mines the closest ore for you, even while AFK",
		robux = 650,
		icon = "icon_pickaxe",
	},
	{
		key = "petSlots",
		id = 2132059252,
		name = "+3 Pet Slots",
		description = "Equip 3 more pets at once",
		robux = 299,
		icon = "icon_paw",
	},
	{
		key = "luckyHatch",
		paidRandom = true,
		id = 2130481073,
		name = "Lucky Hatch",
		description = "1.5x luck on every egg",
		robux = 350,
		icon = "icon_clover",
	},
	{
		key = "tripleHatch",
		id = 2130529517,
		name = "Triple Hatch",
		description = "Hatch 3 eggs at once",
		robux = 200,
		icon = "icon_egg",
	},
	{
		key = "autoSell",
		id = 2130235754,
		name = "Auto Sell",
		description = "Sells your ores automatically when your bag is full",
		robux = 150,
		icon = "icon_sell",
	},
	{
		key = "petStorage",
		id = 2128645175,
		name = "+100 Pet Storage",
		description = "Keep 100 more pets in your inventory",
		robux = 350,
		icon = "icon_chest",
	},
}

local products: { Product } = {
	{
		key = "gems100",
		id = 0,
		name = "Pile of Gems",
		description = "100 gems",
		robux = 49,
		icon = "icon_gem",
		kind = "gems",
		amount = 100,
	},
	{
		key = "gems550",
		id = 0,
		name = "Bag of Gems",
		description = "550 gems (+10%)",
		robux = 199,
		icon = "icon_gem",
		kind = "gems",
		amount = 550,
	},
	{
		key = "gems1200",
		id = 0,
		name = "Chest of Gems",
		description = "1,200 gems (+20%)",
		robux = 399,
		icon = "icon_gem",
		kind = "gems",
		amount = 1_200,
	},
	{
		key = "gems3200",
		id = 0,
		name = "Vault of Gems",
		description = "3,200 gems (+40%)",
		robux = 899,
		icon = "icon_gem",
		kind = "gems",
		amount = 3_200,
	},
	{
		key = "serverLuck",
		paidRandom = true,
		id = 0,
		name = "Server Luck x2",
		description = "2x luck for EVERYONE in the server for 15 minutes",
		robux = 99,
		icon = "icon_clover",
		kind = "serverLuck",
		amount = 900,
	},
	{
		key = "coinsSmall",
		paidRandom = true,
		id = 0,
		name = "Coin Stack",
		description = "10 minutes of your best mining income",
		robux = 29,
		icon = "icon_coin",
		kind = "coins",
		amount = 10,
	},
	{
		key = "coinsLarge",
		paidRandom = true,
		id = 0,
		name = "Coin Mountain",
		description = "60 minutes of your best mining income",
		robux = 129,
		icon = "icon_coin",
		kind = "coins",
		amount = 60,
	},
	{
		key = "potionKit",
		paidRandom = true,
		id = 0,
		name = "Potion Kit",
		description = "3 of every potion",
		robux = 79,
		icon = "icon_potion",
		kind = "potions",
		amount = 3,
	},
}

local potionById: { [string]: Potion } = {}
for _, potion in potions do
	potionById[potion.id] = potion
end
local passByKey: { [string]: GamePass } = {}
for _, pass in passes do
	passByKey[pass.key] = pass
end
local productByKey: { [string]: Product } = {}
for _, product in products do
	productByKey[product.key] = product
end

return table.freeze({
	potions = potions,
	potionById = potionById,
	passes = passes,
	passByKey = passByKey,
	products = products,
	productByKey = productByKey,
	GROUP_ID = 0, -- your Roblox group id: members get +10% coins
})
