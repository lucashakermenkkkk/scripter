--!strict
-- Biome decoration made of pixel blocks. Every prop is a small anchored Model
-- placed on the island's top surface (local y = 0 of the given CFrame).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Worlds = require(ReplicatedStorage.Shared.Config.Worlds)
local Voxel = require(ReplicatedStorage.Shared.Models.Voxel)

type Theme = Worlds.WorldTheme
type Prop = (parent: Instance, cf: CFrame, rng: Random, theme: Theme) -> ()

local Decor = {}

local rgb = Color3.fromRGB
local WOOD = rgb(122, 84, 52)
local WOOD_DARK = rgb(92, 62, 40)
local LEAF = rgb(64, 168, 64)
local LEAF_DARK = rgb(44, 130, 52)
local WHITE = rgb(248, 248, 255)
local MARBLE = rgb(238, 236, 228)
local GOLD = rgb(255, 204, 60)
local INK = rgb(24, 20, 37)

local function blk(
	parent: Instance,
	cf: CFrame,
	size: Vector3,
	offset: Vector3,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): Part
	return Voxel.block({
		name = "Prop",
		size = size,
		cframe = cf * CFrame.new(offset),
		color = color,
		material = material,
		studs = material == nil,
		canCollide = if collide == nil then true else collide,
		parent = parent,
	})
end

local function neon(parent: Instance, cf: CFrame, size: Vector3, offset: Vector3, color: Color3): Part
	local part = blk(parent, cf, size, offset, color, Enum.Material.Neon, false)
	part.CastShadow = false
	return part
end

-- ── shared props ─────────────────────────────────────────────────────────

local function oak(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local m = Voxel.model("Oak", parent)
	local h = rng:NextInteger(5, 8)
	blk(m, cf, Vector3.new(2, h, 2), Vector3.new(0, h / 2, 0), WOOD)
	local leaf = if rng:NextNumber() < 0.5 then LEAF else LEAF_DARK
	blk(m, cf, Vector3.new(9, 4, 9), Vector3.new(0, h + 1.5, 0), leaf)
	blk(m, cf, Vector3.new(6, 3, 6), Vector3.new(0, h + 5, 0), Voxel.shade(leaf, 1.1))
	if rng:NextNumber() < 0.4 then
		blk(m, cf, Vector3.new(1, 1, 1), Vector3.new(3, h + 0.2, -3.6), rgb(230, 60, 60), nil, false)
		blk(m, cf, Vector3.new(1, 1, 1), Vector3.new(-3.6, h + 1.2, 2), rgb(230, 60, 60), nil, false)
	end
end

local function flower(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local colors = { rgb(255, 90, 110), rgb(255, 220, 70), rgb(160, 120, 255), rgb(255, 255, 255) }
	local m = Voxel.model("Flower", parent)
	-- flowers snap to a 0.9-stud grid (heads are 0.8) so they never overlap
	local used: { [number]: boolean } = {}
	for _ = 1, rng:NextInteger(3, 6) do
		local cx, cz = rng:NextInteger(-3, 3), rng:NextInteger(-3, 3)
		local color = colors[rng:NextInteger(1, #colors)]
		if not used[cx * 16 + cz] then
			used[cx * 16 + cz] = true
			local x, z = cx * 0.9, cz * 0.9
			blk(m, cf, Vector3.new(0.3, 1, 0.3), Vector3.new(x, 0.5, z), LEAF_DARK, nil, false)
			blk(m, cf, Vector3.new(0.8, 0.8, 0.8), Vector3.new(x, 1.4, z), color, nil, false)
		end
	end
end

local function bush(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local m = Voxel.model("Bush", parent)
	local s = rng:NextNumber(2.5, 4)
	blk(m, cf, Vector3.new(s, s * 0.7, s), Vector3.new(0, s * 0.35, 0), LEAF_DARK)
	blk(m, cf, Vector3.new(s * 0.7, s * 0.5, s * 0.7), Vector3.new(s * 0.08, s * 0.85, s * 0.04), LEAF)
end

local function rock(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("Rock", parent)
	local base = Voxel.shade(theme.groundSide, 0.9)
	local s = rng:NextNumber(2, 4.5)
	blk(m, cf, Vector3.new(s * 1.4, s, s), Vector3.new(0, s / 2, 0), base)
	blk(
		m,
		cf,
		Vector3.new(s * 0.8, s * 0.6, s * 0.8),
		Vector3.new(s * 0.25, s * 1.2, 0), -- stays inside the base's side planes
		Voxel.shade(base, 1.12)
	)
end

local function mushroom(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local m = Voxel.model("Mushroom", parent)
	local h = rng:NextNumber(1.5, 3)
	blk(m, cf, Vector3.new(1, h, 1), Vector3.new(0, h / 2, 0), rgb(240, 230, 210))
	blk(m, cf, Vector3.new(3.4, 1.2, 3.4), Vector3.new(0, h + 0.6, 0), rgb(220, 50, 50))
	blk(m, cf, Vector3.new(0.6, 0.3, 0.6), Vector3.new(0.8, h + 1.3, 0.6), WHITE, nil, false)
	blk(m, cf, Vector3.new(0.6, 0.3, 0.6), Vector3.new(-0.9, h + 1.3, -0.4), WHITE, nil, false)
end

-- ── canyon ───────────────────────────────────────────────────────────────

local function cactus(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local m = Voxel.model("Cactus", parent)
	local green = rgb(70, 160, 70)
	local h = rng:NextInteger(5, 9)
	blk(m, cf, Vector3.new(2, h, 2), Vector3.new(0, h / 2, 0), green)
	local armY = h * 0.5
	blk(m, cf, Vector3.new(2, 1.6, 1.6), Vector3.new(1.8, armY, 0), green)
	blk(m, cf, Vector3.new(1.6, 3, 1.6), Vector3.new(2.6, armY + 1.4, 0), green)
	if rng:NextNumber() < 0.6 then
		blk(m, cf, Vector3.new(2, 1.6, 1.6), Vector3.new(-1.8, armY - 1, 0), green)
		blk(m, cf, Vector3.new(1.6, 2.4, 1.6), Vector3.new(-2.6, armY + 0.2, 0), green)
	end
	blk(m, cf, Vector3.new(1, 0.6, 1), Vector3.new(0, h + 0.3, 0), rgb(255, 120, 170), nil, false)
end

local function mesa(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("Mesa", parent)
	local y = 0
	local w = rng:NextNumber(7, 11)
	for i = 1, rng:NextInteger(3, 5) do
		local h = rng:NextNumber(2, 4)
		local color = if i % 2 == 0 then theme.groundSide else Voxel.shade(theme.accent, 0.85)
		blk(m, cf, Vector3.new(w, h, w * 0.8), Vector3.new(rng:NextNumber(-0.6, 0.6), y + h / 2, 0), color)
		y += h
		w *= rng:NextNumber(0.75, 0.92)
	end
end

local function bones(parent: Instance, cf: CFrame, _rng: Random, _theme: Theme)
	local m = Voxel.model("Bones", parent)
	local bone = rgb(240, 232, 210)
	blk(m, cf, Vector3.new(6, 0.8, 0.8), Vector3.new(0, 0.4, 0), bone, nil, false)
	for i = -2, 2 do
		blk(m, cf, Vector3.new(0.6, 2.4, 0.6), Vector3.new(i * 1.2, 1.2, 0.8), bone, nil, false)
	end
	blk(m, cf, Vector3.new(2, 1.8, 2), Vector3.new(4, 0.9, 0), bone)
	blk(m, cf, Vector3.new(0.5, 0.5, 0.1), Vector3.new(4.4, 1.1, -1.01), INK, nil, false)
	blk(m, cf, Vector3.new(0.5, 0.5, 0.1), Vector3.new(3.6, 1.1, -1.01), INK, nil, false)
end

-- ── frost ────────────────────────────────────────────────────────────────

local function pine(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local m = Voxel.model("Pine", parent)
	local green = rgb(40, 110, 80)
	blk(m, cf, Vector3.new(1.6, 3, 1.6), Vector3.new(0, 1.5, 0), WOOD_DARK)
	local y = 3
	local w = rng:NextNumber(8, 10)
	while w > 2 do
		blk(m, cf, Vector3.new(w, 2, w), Vector3.new(0, y + 1, 0), green)
		blk(m, cf, Vector3.new(w * 0.8, 0.5, w * 0.8), Vector3.new(0, y + 2.25, 0), WHITE, nil, false)
		y += 2.4
		w -= 2.2
	end
	blk(m, cf, Vector3.new(1.4, 1.4, 1.4), Vector3.new(0, y + 0.7, 0), WHITE)
end

local function iceSpike(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("IceSpike", parent)
	local w = rng:NextNumber(3, 5)
	local y = 0
	while w > 0.8 do
		local h = rng:NextNumber(2.5, 4)
		local p =
			blk(m, cf, Vector3.new(w, h, w), Vector3.new(0, y + h / 2, 0), theme.accent, Enum.Material.Ice)
		p.Transparency = 0.15
		y += h
		w *= 0.68
	end
end

local function snowman(parent: Instance, cf: CFrame, _rng: Random, _theme: Theme)
	local m = Voxel.model("Snowman", parent)
	blk(m, cf, Vector3.new(4, 3.4, 4), Vector3.new(0, 1.7, 0), WHITE)
	blk(m, cf, Vector3.new(3, 2.6, 3), Vector3.new(0, 4.7, 0), WHITE)
	blk(m, cf, Vector3.new(2.2, 2.2, 2.2), Vector3.new(0, 7.1, 0), WHITE)
	blk(m, cf, Vector3.new(0.5, 0.5, 1.4), Vector3.new(0, 7.1, -1.6), rgb(255, 140, 40), nil, false)
	blk(m, cf, Vector3.new(0.4, 0.4, 0.1), Vector3.new(0.5, 7.6, -1.11), INK, nil, false)
	blk(m, cf, Vector3.new(0.4, 0.4, 0.1), Vector3.new(-0.5, 7.6, -1.11), INK, nil, false)
	blk(m, cf, Vector3.new(2.6, 0.4, 2.6), Vector3.new(0, 8.4, 0), INK)
	blk(m, cf, Vector3.new(1.8, 1.4, 1.8), Vector3.new(0, 9.3, 0), INK)
	blk(m, cf, Vector3.new(3.2, 0.6, 3.2), Vector3.new(0, 6.0, 0), rgb(220, 50, 60), nil, false)
end

-- ── magma ────────────────────────────────────────────────────────────────

local function basalt(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("Basalt", parent)
	-- columns stand in separate 3.6-stud slots (max width 3.4): no overlaps
	local slots = { { -1.8, -1.8 }, { 1.8, -1.8 }, { -1.8, 1.8 }, { 1.8, 1.8 } }
	for i = 1, rng:NextInteger(2, 4) do
		local w = rng:NextNumber(2, 3.4)
		local h = rng:NextNumber(4, 12)
		local x, z = slots[i][1], slots[i][2]
		blk(
			m,
			cf,
			Vector3.new(w, h, w),
			Vector3.new(x, h / 2, z),
			Voxel.shade(theme.groundSide, rng:NextNumber(0.8, 1.2))
		)
		if rng:NextNumber() < 0.5 then
			neon(m, cf, Vector3.new(w + 0.1, 0.3, w + 0.1), Vector3.new(x, h * 0.6, z), theme.accent)
		end
	end
end

local function lavaPool(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("LavaPool", parent)
	local w = rng:NextNumber(6, 10)
	blk(m, cf, Vector3.new(w + 2, 0.6, w + 2), Vector3.new(0, 0.3, 0), Voxel.shade(theme.groundSide, 0.7))
	local lava = neon(m, cf, Vector3.new(w, 0.4, w), Vector3.new(0, 0.62, 0), theme.accent)
	Voxel.light(lava, theme.accent, 14, 1.2)
	if rng:NextNumber() < 0.5 then
		local fire = Instance.new("Fire")
		fire.Size = 4
		fire.Heat = 6
		fire.Color = theme.accent
		fire.Parent = lava
	end
end

local function obsidian(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local m = Voxel.model("Obsidian", parent)
	local purple = rgb(40, 20, 60)
	for i = 1, 3 do
		local h = rng:NextNumber(3, 7)
		local tilt = CFrame.Angles(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.3, 0.3))
		Voxel.block({
			name = "Shard",
			size = Vector3.new(1.4, h, 1.4),
			cframe = cf * CFrame.new((i - 2) * 1.6, h / 2, 0) * tilt,
			color = purple,
			material = Enum.Material.Glass,
			parent = m,
		})
	end
end

-- ── cosmic ───────────────────────────────────────────────────────────────

local function floatCrystal(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("FloatCrystal", parent)
	local y = rng:NextNumber(4, 9)
	local s = rng:NextNumber(1.5, 3)
	local part = Voxel.block({
		name = "Crystal",
		size = Vector3.new(s, s * 2, s),
		cframe = cf * CFrame.new(0, y, 0) * CFrame.Angles(0, math.rad(45), math.rad(rng:NextNumber(-20, 20))),
		color = theme.accent,
		material = Enum.Material.Neon,
		canCollide = false,
		castShadow = false,
		parent = m,
	})
	part:AddTag("Bob")
	blk(m, cf, Vector3.new(3, 0.6, 3), Vector3.new(0, 0.3, 0), Voxel.shade(theme.groundSide, 1.3))
end

local function planet(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("Planet", parent)
	local y = rng:NextNumber(10, 18)
	local s = rng:NextNumber(4, 7)
	local colors = { rgb(255, 120, 180), rgb(255, 190, 90), rgb(110, 200, 255), rgb(170, 120, 255) }
	local color = colors[rng:NextInteger(1, #colors)]
	local ball = Voxel.block({
		name = "Planet",
		size = Vector3.new(s, s, s),
		cframe = cf * CFrame.new(0, y, 0),
		color = color,
		canCollide = false,
		parent = m,
	})
	ball:AddTag("Spin")
	Voxel.block({
		name = "Ring",
		size = Vector3.new(s * 1.9, 0.3, s * 1.9),
		cframe = cf * CFrame.new(0, y, 0) * CFrame.Angles(0.3, 0, 0.2),
		color = theme.accent,
		material = Enum.Material.Neon,
		canCollide = false,
		castShadow = false,
		transparency = 0.3,
		parent = m,
	})
end

local function alienShroom(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("AlienShroom", parent)
	local h = rng:NextNumber(3, 6)
	blk(m, cf, Vector3.new(1.2, h, 1.2), Vector3.new(0, h / 2, 0), rgb(200, 190, 255))
	local cap = neon(m, cf, Vector3.new(4.4, 1.2, 4.4), Vector3.new(0, h + 0.6, 0), theme.accent)
	Voxel.light(cap, theme.accent, 10, 1)
end

-- ── crystal ──────────────────────────────────────────────────────────────

local function crystalCluster(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("CrystalCluster", parent)
	local tints = { theme.accent, rgb(140, 220, 255), rgb(255, 170, 230) }
	for i = 1, rng:NextInteger(3, 6) do
		local h = rng:NextNumber(3, 10)
		local w = rng:NextNumber(1.2, 2.4)
		local angle = CFrame.Angles(
			rng:NextNumber(-0.45, 0.45),
			rng:NextNumber(0, math.pi),
			rng:NextNumber(-0.45, 0.45)
		)
		local part = Voxel.block({
			name = "Crystal",
			size = Vector3.new(w, h, w),
			cframe = cf * CFrame.new(rng:NextNumber(-2, 2), h * 0.4, rng:NextNumber(-2, 2)) * angle,
			color = tints[(i % #tints) + 1],
			material = Enum.Material.Glass,
			transparency = 0.1,
			parent = m,
		})
		if i == 1 then
			Voxel.light(part, part.Color, 12, 1.4)
		end
	end
end

local function geode(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("Geode", parent)
	local s = rng:NextNumber(4, 6)
	blk(m, cf, Vector3.new(s, s * 0.8, s), Vector3.new(0, s * 0.4, 0), Voxel.shade(theme.groundSide, 1.2))
	neon(m, cf, Vector3.new(s * 0.6, s * 0.5, 0.2), Vector3.new(0, s * 0.45, -s / 2 - 0.05), theme.accent)
end

-- ── olympus ──────────────────────────────────────────────────────────────

local function column(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local m = Voxel.model("Column", parent)
	local broken = rng:NextNumber() < 0.4
	local h = if broken then rng:NextNumber(3, 7) else rng:NextNumber(10, 14)
	blk(m, cf, Vector3.new(3.6, 1.1, 3.6), Vector3.new(0, 0.55, 0), MARBLE)
	blk(m, cf, Vector3.new(2.4, h, 2.4), Vector3.new(0, 1.1 + h / 2, 0), WHITE)
	if not broken then
		blk(m, cf, Vector3.new(3.8, 1, 3.8), Vector3.new(0, 1.6 + h, 0), MARBLE)
		blk(m, cf, Vector3.new(4, 0.4, 4), Vector3.new(0, 2.3 + h, 0), GOLD)
	else
		blk(m, cf, Vector3.new(2.4, 2.4, 5), Vector3.new(3, 1.2, 1), WHITE)
	end
end

local function cloudPuff(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local m = Voxel.model("CloudPuff", parent)
	for _ = 1, rng:NextInteger(3, 5) do
		local s = rng:NextNumber(2.5, 5)
		blk(
			m,
			cf,
			Vector3.new(s * 1.4, s, s),
			Vector3.new(rng:NextNumber(-3, 3), s / 2, rng:NextNumber(-2, 2)),
			WHITE,
			nil,
			false
		)
	end
end

local function laurel(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local m = Voxel.model("Laurel", parent)
	blk(m, cf, Vector3.new(3, 1.5, 3), Vector3.new(0, 0.75, 0), MARBLE)
	blk(m, cf, Vector3.new(3.4, 3, 3.4), Vector3.new(0, 3, 0), rgb(110, 150, 70))
	if rng:NextNumber() < 0.5 then
		blk(m, cf, Vector3.new(0.8, 0.8, 0.8), Vector3.new(1.2, 4.6, -1), GOLD, nil, false)
	end
end

-- ── apeiron ──────────────────────────────────────────────────────────────

local function monolith(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local m = Voxel.model("Monolith", parent)
	local h = rng:NextNumber(10, 18)
	blk(m, cf, Vector3.new(4, h, 1.6), Vector3.new(0, h / 2, 0), rgb(8, 8, 10), Enum.Material.SmoothPlastic)
	neon(m, cf, Vector3.new(0.3, h * 0.8, 1.7), Vector3.new(0, h / 2, 0), WHITE)
end

local function voidCube(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local m = Voxel.model("VoidCube", parent)
	local s = rng:NextNumber(1, 2.6)
	local part = Voxel.block({
		name = "Cube",
		size = Vector3.new(s, s, s),
		cframe = cf
			* CFrame.new(0, rng:NextNumber(3, 12), 0)
			* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)),
		color = WHITE,
		material = Enum.Material.Neon,
		canCollide = false,
		castShadow = false,
		parent = m,
	})
	part:AddTag("Spin")
end

local function glitch(parent: Instance, cf: CFrame, rng: Random, _theme: Theme)
	local m = Voxel.model("Glitch", parent)
	local colors = { rgb(255, 0, 90), rgb(0, 255, 200), rgb(255, 255, 255), rgb(120, 0, 255) }
	for i = 1, rng:NextInteger(5, 9) do
		local size = Vector3.new(rng:NextNumber(0.4, 2.4), rng:NextNumber(0.2, 0.6), 0.2)
		local x, y = rng:NextNumber(-3, 3), rng:NextNumber(1, 7)
		-- each bar gets its own depth layer (0.25 apart) so no two share a plane
		local z = -1 + (i - 1) * 0.25 + rng:NextNumber(-1, 1) * 0.02
		neon(m, cf, size, Vector3.new(x, y, z), colors[rng:NextInteger(1, #colors)])
	end
end

-- ── hub ──────────────────────────────────────────────────────────────────

local function lamp(parent: Instance, cf: CFrame, _rng: Random, theme: Theme)
	local m = Voxel.model("Lamp", parent)
	blk(m, cf, Vector3.new(1.6, 0.6, 1.6), Vector3.new(0, 0.3, 0), INK)
	blk(m, cf, Vector3.new(0.6, 8, 0.6), Vector3.new(0, 4.3, 0), INK)
	local bulb = neon(m, cf, Vector3.new(1.6, 1.6, 1.6), Vector3.new(0, 9, 0), theme.accent)
	blk(m, cf, Vector3.new(2, 0.4, 2), Vector3.new(0, 10, 0), INK)
	Voxel.light(bulb, theme.accent, 16, 1.2)
end

local function bench(parent: Instance, cf: CFrame, _rng: Random, _theme: Theme)
	local m = Voxel.model("Bench", parent)
	blk(m, cf, Vector3.new(6, 0.5, 2), Vector3.new(0, 1.6, 0), WOOD)
	blk(m, cf, Vector3.new(6, 1.6, 0.4), Vector3.new(0, 2.6, 0.8), WOOD)
	for _, x in { -2.5, 2.5 } do
		blk(m, cf, Vector3.new(0.5, 1.4, 1.8), Vector3.new(x, 0.7, 0), INK)
	end
end

-- ── small companions (clustered around the bigger props) ────────────────

local function tuft(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("Tuft", parent)
	-- three blades in separate 0.7-stud slots
	for i = -1, 1 do
		local h = rng:NextNumber(0.8, 1.8)
		blk(
			m,
			cf,
			Vector3.new(0.4, h, 0.4),
			Vector3.new(i * 0.7, h / 2, rng:NextNumber(-0.1, 0.1)),
			Voxel.shade(theme.ground, if i == 0 then 1.15 else 0.85),
			Enum.Material.SmoothPlastic,
			false
		)
	end
end

local function pebbles(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("Pebbles", parent)
	local slots = { { -1.2, 0 }, { 0.3, 0.9 }, { 1.1, -0.8 } }
	for i = 1, rng:NextInteger(2, 3) do
		local s = rng:NextNumber(0.6, 1.1)
		blk(
			m,
			cf,
			Vector3.new(s, s * 0.6, s),
			Vector3.new(slots[i][1], s * 0.3, slots[i][2]),
			Voxel.shade(theme.underside, rng:NextNumber(1, 1.25)),
			Enum.Material.SmoothPlastic,
			false
		)
	end
end

local function tinyCrystal(parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local m = Voxel.model("TinyCrystal", parent)
	for i = 1, 2 do
		local h = rng:NextNumber(1.2, 2.6)
		local part = Voxel.block({
			name = "Crystal",
			size = Vector3.new(0.7, h, 0.7),
			cframe = cf * CFrame.new((i - 1.5) * 1.2, h * 0.4, 0) * CFrame.Angles(0, 0.7, (i - 1.5) * 0.5),
			color = theme.accent,
			material = Enum.Material.Neon,
			canCollide = false,
			castShadow = false,
			parent = m,
		})
		part.CanQuery = false
	end
end

local COMPANIONS: { [string]: { Prop } } = {
	hub = { flower, bush, tuft, tuft },
	meadow = { flower, flower, bush, tuft, tuft, mushroom, pebbles },
	canyon = { pebbles },
	frost = { pebbles },
	magma = { pebbles, obsidian },
	cosmic = { pebbles, tinyCrystal },
	crystal = { pebbles, tinyCrystal, tinyCrystal },
	olympus = { laurel, pebbles, flower },
	apeiron = { pebbles, glitch },
}

-- A small prop picked to sit next to a bigger one (clusters, not scatter).
function Decor.companion(biome: string, parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local list = COMPANIONS[biome] or COMPANIONS.meadow
	list[rng:NextInteger(1, #list)](parent, cf, rng, theme)
end

local BIOMES: { [string]: { { prop: Prop, weight: number } } } = {
	hub = {
		{ prop = oak, weight = 4 },
		{ prop = flower, weight = 5 },
		{ prop = bush, weight = 3 },
		{ prop = lamp, weight = 2 },
		{ prop = bench, weight = 1 },
	},
	meadow = {
		{ prop = oak, weight = 6 },
		{ prop = flower, weight = 6 },
		{ prop = bush, weight = 4 },
		{ prop = rock, weight = 2 },
		{ prop = mushroom, weight = 2 },
	},
	canyon = {
		{ prop = cactus, weight = 6 },
		{ prop = mesa, weight = 3 },
		{ prop = rock, weight = 4 },
		{ prop = bones, weight = 1 },
	},
	frost = {
		{ prop = pine, weight = 7 },
		{ prop = iceSpike, weight = 4 },
		{ prop = rock, weight = 2 },
		{ prop = snowman, weight = 1 },
	},
	magma = {
		{ prop = basalt, weight = 6 },
		{ prop = lavaPool, weight = 3 },
		{ prop = obsidian, weight = 3 },
		{ prop = rock, weight = 2 },
	},
	cosmic = {
		{ prop = floatCrystal, weight = 5 },
		{ prop = alienShroom, weight = 4 },
		{ prop = planet, weight = 1 },
		{ prop = rock, weight = 2 },
	},
	crystal = {
		{ prop = crystalCluster, weight = 7 },
		{ prop = geode, weight = 3 },
		{ prop = alienShroom, weight = 2 },
	},
	olympus = {
		{ prop = column, weight = 6 },
		{ prop = cloudPuff, weight = 4 },
		{ prop = laurel, weight = 3 },
	},
	apeiron = {
		{ prop = monolith, weight = 4 },
		{ prop = voidCube, weight = 5 },
		{ prop = glitch, weight = 4 },
	},
}

function Decor.place(biome: string, parent: Instance, cf: CFrame, rng: Random, theme: Theme)
	local entries = BIOMES[biome] or BIOMES.meadow
	local total = 0
	for _, entry in entries do
		total += entry.weight
	end
	local roll = rng:NextNumber() * total
	for _, entry in entries do
		roll -= entry.weight
		if roll <= 0 then
			entry.prop(parent, cf, rng, theme)
			return
		end
	end
	entries[#entries].prop(parent, cf, rng, theme)
end

-- Lamp post (also used along paths).
Decor.lamp = lamp

-- Big soft pixel clouds drifting around the sky (non-colliding).
function Decor.cloud(parent: Instance, position: Vector3, rng: Random)
	local m = Voxel.model("Cloud", parent)
	local cf = CFrame.new(position)
	for _ = 1, rng:NextInteger(3, 6) do
		local w = rng:NextNumber(12, 30)
		local part = blk(
			m,
			cf,
			Vector3.new(w, rng:NextNumber(5, 9), w * rng:NextNumber(0.5, 0.9)),
			Vector3.new(rng:NextNumber(-18, 18), rng:NextNumber(-3, 3), rng:NextNumber(-10, 10)),
			WHITE,
			Enum.Material.SmoothPlastic,
			false
		)
		part.Transparency = 0.12
		part.CastShadow = false
		part.CanQuery = false
	end
end

return Decor
