--!nocheck
-- Exports the shared game configs (world themes, ores, rarities, pets,
-- asset keys) to build/config.json so the Python asset generators use the
-- exact same colours and ids as the game.
-- Usage (repo root): lune run tools/dump_config
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Shim = require("../tests/lib/RobloxShim")

local Worlds = Shim.require("src/shared/Config/Worlds.luau")
local Ores = Shim.require("src/shared/Config/Ores.luau")
local Rarities = Shim.require("src/shared/Config/Rarities.luau")
local Pets = Shim.require("src/shared/Config/Pets.luau")

local function rgb(c)
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local function theme(t)
	return {
		ground = rgb(t.ground),
		groundSide = rgb(t.groundSide),
		underside = rgb(t.underside),
		accent = rgb(t.accent),
		fog = rgb(t.fog),
		sky = rgb(t.sky),
		music = t.music,
	}
end

local out = { worlds = {}, ores = {}, levels = {}, pets = {} }
table.insert(out.worlds, { id = Worlds.HUB_ID, name = "Pixel Hub", index = 0, theme = theme(Worlds.HUB_THEME) })
for _, world in Worlds.list do
	table.insert(out.worlds, { id = world.id, name = world.name, index = world.index, theme = theme(world.theme) })
end
for _, ore in Ores.list do
	table.insert(out.ores, {
		id = ore.id,
		name = ore.name,
		world = ore.world,
		rarity = ore.rarity,
		color = rgb(ore.color),
		speck = rgb(ore.speck),
		glow = ore.glow,
		texture = ore.texture,
	})
end
for _, level in Rarities.levels do
	table.insert(out.levels, { level = level.level, name = level.name, color = rgb(level.color) })
end
for _, pet in Pets.list do
	table.insert(out.pets, {
		id = pet.id,
		name = pet.name,
		level = pet.level,
		archetype = pet.look.archetype,
		primary = rgb(pet.look.primary),
		secondary = rgb(pet.look.secondary),
		accent = rgb(pet.look.accent),
	})
end

fs.writeDir("build")
fs.writeFile("build/config.json", serde.encode("json", out, true))
print(`wrote build/config.json ({#out.worlds} zones, {#out.ores} ores, {#out.pets} pets)`)
