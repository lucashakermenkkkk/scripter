--!strict
-- Rarity tiers shared by ores and pets. `order` drives sorting and luck math.

export type Rarity = {
	id: string,
	order: number,
	color: Color3,
	gemChance: number, -- ore break -> chance to drop gems
}

local list: { Rarity } = {
	{ id = "Common", order = 1, color = Color3.fromRGB(190, 190, 190), gemChance = 0.002 },
	{ id = "Uncommon", order = 2, color = Color3.fromRGB(92, 214, 92), gemChance = 0.006 },
	{ id = "Rare", order = 3, color = Color3.fromRGB(64, 170, 255), gemChance = 0.02 },
	{ id = "Epic", order = 4, color = Color3.fromRGB(184, 92, 255), gemChance = 0.06 },
	{ id = "Legendary", order = 5, color = Color3.fromRGB(255, 184, 40), gemChance = 0.15 },
	{ id = "Mythic", order = 6, color = Color3.fromRGB(255, 80, 140), gemChance = 0.4 },
	{ id = "Secret", order = 7, color = Color3.fromRGB(30, 30, 30), gemChance = 1 },
}

local byId: { [string]: Rarity } = {}
for _, rarity in list do
	byId[rarity.id] = rarity
end

return table.freeze({
	list = list,
	byId = byId,
	get = function(id: string): Rarity
		return byId[id] or list[1]
	end,
})
