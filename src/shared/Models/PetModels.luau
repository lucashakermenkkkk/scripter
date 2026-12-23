--!strict
-- Procedural voxel pets. Nine archetypes are assembled from blocks and then
-- decorated with optional features (ears, tails, wings, horns, halo…). The
-- result is a welded Model whose PrimaryPart "Root" can be moved by CFrame.
-- Golden/Rainbow tiers recolour the body; high rarity levels add neon + sparkles.
-- When the Blender mesh for a pet is loaded (MeshLibrary), it replaces the
-- voxel body and is painted with exactly the same colour roles.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local MeshLibrary = require(script.Parent.MeshLibrary)
local Voxel = require(script.Parent.Voxel)

type Look = Pets.PetLook

local PetModels = {}

local INK = Color3.fromRGB(24, 20, 37)
local WHITE = Color3.fromRGB(255, 255, 255)
local GOLD = Color3.fromRGB(255, 200, 40)
local GOLD_DARK = Color3.fromRGB(214, 150, 20)
local HALO = Color3.fromRGB(255, 240, 120)

type Builder = {
	model: Model,
	root: Part,
	scale: number,
	partIndex: number,
	look: Look,
	tier: number,
	glow: boolean,
}

local function rainbowColor(index: number): Color3
	return Color3.fromHSV((index * 0.13) % 1, 0.75, 1)
end

-- role: "primary" | "secondary" | "accent" | "eye" | "ink" | "white" | "glowAccent"
local function colorFor(b: Builder, role: string): (Color3, Enum.Material)
	local look = b.look
	local material = Enum.Material.SmoothPlastic
	local color: Color3
	if role == "primary" then
		color = Voxel.vivid(look.primary)
	elseif role == "secondary" then
		color = Voxel.vivid(look.secondary)
	elseif role == "accent" or role == "glowAccent" then
		color = Voxel.vivid(look.accent)
		if b.glow or look.glow then
			material = Enum.Material.Neon
		end
	elseif role == "eye" then
		color = look.eye or INK
	elseif role == "white" then
		color = WHITE
	elseif role == "gold" then -- crowns (mesh models)
		color = GOLD
		if b.glow or look.glow then
			material = Enum.Material.Neon
		end
	elseif role == "halo" then
		color = HALO
		material = Enum.Material.Neon
	else
		color = INK
	end
	if role == "primary" or role == "secondary" then
		if b.tier == 1 then
			color = if role == "primary" then GOLD else GOLD_DARK
			material = Enum.Material.SmoothPlastic
		elseif b.tier >= 2 or look.rainbow then
			color = rainbowColor(b.partIndex)
		end
	end
	return color, material
end

local function add(b: Builder, size: Vector3, offset: Vector3, role: string, rotation: CFrame?): Part
	b.partIndex += 1
	local color, material = colorFor(b, role)
	local s = b.scale
	local part = Voxel.block({
		name = role,
		size = size * s,
		cframe = b.root.CFrame * CFrame.new(offset * s) * (rotation or CFrame.identity),
		color = color,
		material = material,
		anchored = false,
		canCollide = false,
		castShadow = false,
		parent = b.model,
	})
	return part
end

-- Two eyes with a white highlight pixel, on a face at depth z.
local function eyes(b: Builder, y: number, z: number, spacing: number, size: number)
	for _, side in { -1, 1 } do
		add(b, Vector3.new(size, size * 1.2, 0.12), Vector3.new(side * spacing, y, z), "eye")
		add(
			b,
			Vector3.new(size * 0.4, size * 0.4, 0.12),
			Vector3.new(side * spacing + size * 0.18, y + size * 0.25, z - 0.05),
			"white"
		)
	end
end

local function ears(b: Builder, kind: string?, headTop: number, headZ: number, spread: number)
	if not kind then
		return
	end
	for _, side in { -1, 1 } do
		local x = side * spread
		if kind == "pointy" then
			add(b, Vector3.new(0.45, 0.5, 0.25), Vector3.new(x, headTop + 0.25, headZ), "primary")
			add(b, Vector3.new(0.22, 0.3, 0.2), Vector3.new(x, headTop + 0.65, headZ), "secondary")
		elseif kind == "long" then
			add(b, Vector3.new(0.35, 1.3, 0.25), Vector3.new(x, headTop + 0.65, headZ), "primary")
			add(b, Vector3.new(0.18, 0.9, 0.25), Vector3.new(x, headTop + 0.65, headZ - 0.06), "secondary")
		elseif kind == "floppy" then
			add(b, Vector3.new(0.3, 0.9, 0.5), Vector3.new(x * 1.25, headTop - 0.35, headZ), "secondary")
		elseif kind == "big" then
			add(b, Vector3.new(0.7, 0.9, 0.2), Vector3.new(x * 1.1, headTop + 0.45, headZ), "primary")
			add(
				b,
				Vector3.new(0.4, 0.6, 0.2),
				Vector3.new(x * 1.1, headTop + 0.45, headZ - 0.05),
				"secondary"
			)
		elseif kind == "tufts" then
			add(b, Vector3.new(0.35, 0.45, 0.35), Vector3.new(x, headTop + 0.2, headZ), "primary")
		end
	end
end

local function tail(b: Builder, kind: string?, y: number, z: number)
	if not kind then
		return
	end
	if kind == "thin" then
		add(b, Vector3.new(0.25, 0.25, 0.9), Vector3.new(0, y + 0.2, z + 0.45), "primary")
		add(b, Vector3.new(0.21, 0.6, 0.21), Vector3.new(0, y + 0.55, z + 0.85), "primary")
	elseif kind == "fluffy" then
		add(b, Vector3.new(0.7, 0.7, 1.0), Vector3.new(0, y + 0.3, z + 0.55), "primary")
		add(b, Vector3.new(0.5, 0.5, 0.4), Vector3.new(0, y + 0.45, z + 1.15), "secondary")
	elseif kind == "puff" then
		add(b, Vector3.new(0.55, 0.55, 0.55), Vector3.new(0, y + 0.15, z + 0.3), "secondary")
	elseif kind == "flame" then
		add(b, Vector3.new(0.3, 0.3, 0.8), Vector3.new(0, y + 0.2, z + 0.4), "primary")
		local flame = add(b, Vector3.new(0.55, 0.75, 0.55), Vector3.new(0, y + 0.55, z + 0.9), "glowAccent")
		flame.Material = Enum.Material.Neon
		local fire = Instance.new("Fire")
		fire.Size = 2
		fire.Heat = 4
		fire.Color = b.look.accent
		fire.SecondaryColor = b.look.secondary
		fire.Parent = flame
	elseif kind == "stinger" then
		add(b, Vector3.new(0.35, 0.35, 0.8), Vector3.new(0, y + 0.2, z + 0.4), "primary")
		add(b, Vector3.new(0.31, 0.8, 0.31), Vector3.new(0, y + 0.7, z + 0.8), "primary")
		add(b, Vector3.new(0.26, 0.3, 0.5), Vector3.new(0, y + 1.15, z + 0.55), "accent")
	end
end

local function wings(b: Builder, kind: string?, y: number, z: number, spread: number)
	if not kind then
		return
	end
	for _, side in { -1, 1 } do
		local x = side * spread
		if kind == "feather" then
			add(b, Vector3.new(0.25, 0.9, 1.3), Vector3.new(x, y, z), "secondary")
			add(b, Vector3.new(0.25, 0.5, 0.8), Vector3.new(x + side * 0.05, y - 0.55, z + 0.3), "primary")
		elseif kind == "bat" then
			add(b, Vector3.new(1.2, 0.15, 0.9), Vector3.new(x + side * 0.55, y + 0.35, z), "secondary")
			add(b, Vector3.new(0.7, 0.15, 0.6), Vector3.new(x + side * 1.3, y + 0.55, z + 0.2), "secondary")
			add(b, Vector3.new(0.2, 0.2, 1.0), Vector3.new(x + side * 0.9, y + 0.5, z - 0.3), "accent")
		elseif kind == "angel" then
			local wingRole = if b.look.rainbow then "secondary" else "white"
			add(b, Vector3.new(0.25, 1.0, 1.2), Vector3.new(x, y + 0.3, z + 0.2), wingRole)
			add(b, Vector3.new(0.25, 0.7, 0.9), Vector3.new(x + side * 0.2, y + 0.95, z + 0.5), wingRole)
			add(b, Vector3.new(0.25, 0.5, 0.6), Vector3.new(x + side * 0.35, y + 1.4, z + 0.75), wingRole)
		end
	end
end

local function headwear(b: Builder, top: number, z: number, width: number)
	local look = b.look
	if look.horn then
		add(b, Vector3.new(0.3, 0.3, 0.3), Vector3.new(0, top + 0.15, z - 0.3), "accent")
		add(b, Vector3.new(0.2, 0.45, 0.2), Vector3.new(0, top + 0.5, z - 0.35), "accent")
	end
	if look.horns then
		for _, side in { -1, 1 } do
			add(
				b,
				Vector3.new(0.22, 0.5, 0.22),
				Vector3.new(side * width * 0.35, top + 0.3, z + 0.17),
				"accent"
			)
			add(
				b,
				Vector3.new(0.17, 0.3, 0.33),
				Vector3.new(side * width * 0.42, top + 0.62, z + 0.3),
				"accent"
			)
		end
	end
	if look.antenna then
		for _, side in { -1, 1 } do
			add(b, Vector3.new(0.12, 0.6, 0.12), Vector3.new(side * width * 0.25, top + 0.3, z), "ink")
			add(
				b,
				Vector3.new(0.28, 0.28, 0.28),
				Vector3.new(side * width * 0.25, top + 0.65, z),
				"glowAccent"
			)
		end
	end
	if look.crown then
		add(b, Vector3.new(width * 0.7, 0.25, width * 0.7), Vector3.new(0, top + 0.12, z), "glowAccent").Color =
			GOLD
		for i = -1, 1 do
			add(
				b,
				Vector3.new(0.2, 0.35, 0.2),
				Vector3.new(i * width * 0.25, top + 0.42, z - width * 0.3),
				"glowAccent"
			).Color =
				GOLD
		end
	end
	if look.helmet then
		add(b, Vector3.new(width * 1.05, 0.5, width * 1.05), Vector3.new(0, top + 0.05, z), "secondary")
		add(b, Vector3.new(0.18, 0.6, width * 0.8), Vector3.new(0, top + 0.5, z + 0.1), "accent")
	end
	if look.halo then
		-- An 8-pixel ring floating above the head.
		local radius = width * 0.45
		for i = 0, 7 do
			local angle = i / 8 * math.pi * 2
			local piece = add(
				b,
				Vector3.new(0.22, 0.12, 0.22),
				Vector3.new(math.cos(angle) * radius, top + 0.9, z + math.sin(angle) * radius),
				"accent"
			)
			piece.Color = Color3.fromRGB(255, 240, 120)
			piece.Material = Enum.Material.Neon
		end
	end
	if look.mane then
		add(b, Vector3.new(width * 0.5, 0.35, width * 0.9), Vector3.new(0, top + 0.12, z + 0.2), "secondary")
		add(b, Vector3.new(width * 0.46, 0.8, 0.35), Vector3.new(0, top - 0.3, z + width * 0.55), "secondary")
	end
end

-- ── Archetypes ──────────────────────────────────────────────────────────

local function quad(b: Builder)
	local look = b.look
	add(b, Vector3.new(1.8, 1.4, 2.2), Vector3.new(0, 0, 0.2), "primary")
	add(b, Vector3.new(1.4, 0.6, 1.6), Vector3.new(0, -0.45, 0.2), "secondary")
	add(b, Vector3.new(1.6, 1.5, 1.5), Vector3.new(0, 0.8, -1.2), "primary")
	add(b, Vector3.new(0.8, 0.5, 0.35), Vector3.new(0, 0.45, -2.05), "secondary")
	add(b, Vector3.new(0.25, 0.2, 0.1), Vector3.new(0, 0.62, -2.25), "ink")
	eyes(b, 1.0, -1.96, 0.42, 0.3)
	for _, x in { -0.55, 0.55 } do
		for _, z in { -0.5, 0.9 } do
			add(b, Vector3.new(0.45, 0.7, 0.45), Vector3.new(x, -1.0, z), "primary")
		end
	end
	if look.hump then
		add(b, Vector3.new(1.0, 0.6, 1.0), Vector3.new(0, 0.95, 0.4), "secondary")
	end
	ears(b, look.ears, 1.55, -1.1, 0.5)
	tail(b, look.tail, 0.2, 1.3)
	wings(b, look.wings, 0.7, 0.2, 1.0)
	headwear(b, 1.55, -1.2, 1.6)
end

local function bird(b: Builder)
	local look = b.look
	add(b, Vector3.new(1.8, 1.9, 1.7), Vector3.new(0, 0.2, 0), "primary")
	add(b, Vector3.new(1.2, 1.2, 0.12), Vector3.new(0, -0.05, -0.86), "secondary")
	add(b, Vector3.new(0.45, 0.32, 0.55), Vector3.new(0, 0.45, -1.1), "accent")
	eyes(b, 0.8, -0.87, 0.42, 0.32)
	for _, x in { -0.4, 0.4 } do
		add(b, Vector3.new(0.3, 0.35, 0.45), Vector3.new(x, -0.9, -0.15), "accent")
	end
	ears(b, look.ears, 1.15, -0.2, 0.55)
	wings(b, look.wings or "feather", 0.2, 0.1, 1.0)
	tail(b, look.tail, -0.2, 0.75)
	headwear(b, 1.15, 0, 1.8)
end

local function blob(b: Builder)
	local look = b.look
	add(b, Vector3.new(2.2, 1.7, 2.2), Vector3.new(0, 0, 0), "primary")
	add(b, Vector3.new(1.7, 0.35, 1.7), Vector3.new(0, 1.0, 0), "secondary")
	add(b, Vector3.new(1.8, 0.3, 1.8), Vector3.new(0, -0.95, 0), "secondary")
	eyes(b, 0.25, -1.11, 0.5, 0.42)
	add(b, Vector3.new(0.6, 0.15, 0.1), Vector3.new(0, -0.3, -1.12), "ink")
	ears(b, look.ears, 1.15, 0, 0.6)
	wings(b, look.wings, 0.2, 0.2, 1.1)
	headwear(b, 1.15, 0, 2.2)
end

local function dragon(b: Builder)
	local look = b.look
	add(b, Vector3.new(1.8, 1.4, 2.6), Vector3.new(0, 0, 0.3), "primary")
	add(b, Vector3.new(1.3, 0.5, 2.0), Vector3.new(0, -0.5, 0.3), "secondary")
	add(b, Vector3.new(1.5, 1.3, 1.6), Vector3.new(0, 0.9, -1.3), "primary")
	add(b, Vector3.new(1.1, 0.6, 0.8), Vector3.new(0, 0.6, -2.3), "primary")
	add(b, Vector3.new(0.9, 0.15, 0.6), Vector3.new(0, 0.35, -2.35), "ink")
	eyes(b, 1.15, -2.11, 0.45, 0.28)
	for _, x in { -0.6, 0.6 } do
		for _, z in { -0.5, 1.1 } do
			add(b, Vector3.new(0.45, 0.7, 0.5), Vector3.new(x, -1.0, z), "primary")
		end
	end
	for i = 0, 2 do
		add(b, Vector3.new(0.3, 0.35, 0.35), Vector3.new(0, 0.85, -0.4 + i * 0.7), "accent")
	end
	add(b, Vector3.new(0.6, 0.6, 1.2), Vector3.new(0, 0.1, 2.1), "primary")
	add(b, Vector3.new(0.4, 0.4, 0.9), Vector3.new(0, 0.35, 3.0), "primary")
	add(b, Vector3.new(0.6, 0.15, 0.5), Vector3.new(0, 0.5, 3.55), "accent")
	wings(b, look.wings or "bat", 0.7, 0.2, 1.0)
	headwear(b, 1.55, -1.3, 1.5)
end

local function golem(b: Builder)
	local look = b.look
	add(b, Vector3.new(2.2, 1.9, 1.6), Vector3.new(0, 0.2, 0), "primary")
	add(b, Vector3.new(1.4, 1.2, 1.2), Vector3.new(0, 1.75, -0.05), "primary")
	local eyeL = add(b, Vector3.new(0.35, 0.25, 0.1), Vector3.new(-0.32, 1.85, -0.66), "glowAccent")
	local eyeR = add(b, Vector3.new(0.35, 0.25, 0.1), Vector3.new(0.32, 1.85, -0.66), "glowAccent")
	eyeL.Material = Enum.Material.Neon
	eyeR.Material = Enum.Material.Neon
	for _, side in { -1, 1 } do
		add(b, Vector3.new(0.7, 1.7, 0.7), Vector3.new(side * 1.5, 0.1, 0), "secondary")
		add(b, Vector3.new(0.8, 0.5, 0.8), Vector3.new(side * 1.5, -0.9, 0), "primary")
		add(b, Vector3.new(0.8, 0.7, 0.8), Vector3.new(side * 0.55, -1.1, 0), "primary")
	end
	-- glowing cracks
	add(b, Vector3.new(0.15, 1.0, 0.1), Vector3.new(0.3, 0.3, -0.81), "accent")
	add(b, Vector3.new(0.6, 0.15, 0.1), Vector3.new(-0.2, 0.6, -0.81), "accent")
	headwear(b, 2.35, -0.05, 1.4)
	wings(b, look.wings, 0.7, 0.6, 1.2)
end

local function bug(b: Builder)
	local look = b.look
	add(b, Vector3.new(2.0, 0.9, 2.4), Vector3.new(0, 0, 0.2), "primary")
	add(b, Vector3.new(1.6, 0.25, 1.9), Vector3.new(0, 0.55, 0.2), "secondary")
	add(b, Vector3.new(0.1, 0.27, 1.98), Vector3.new(0, 0.56, 0.2), "ink")
	add(b, Vector3.new(1.2, 0.8, 0.9), Vector3.new(0, 0.1, -1.35), "primary")
	eyes(b, 0.25, -1.81, 0.35, 0.25)
	for _, side in { -1, 1 } do
		for i = -1, 1 do
			add(b, Vector3.new(0.7, 0.18, 0.18), Vector3.new(side * 1.25, -0.25, 0.2 + i * 0.7), "ink")
			add(b, Vector3.new(0.18, 0.5, 0.18), Vector3.new(side * 1.55, -0.55, 0.2 + i * 0.7), "ink")
		end
		if look.pincers then
			add(b, Vector3.new(0.35, 0.35, 0.9), Vector3.new(side * 0.6, 0, -2.1), "primary")
			add(b, Vector3.new(0.5, 0.42, 0.3), Vector3.new(side * 0.45, 0, -2.6), "accent")
		end
	end
	headwear(b, 0.5, -1.35, 1.2)
	wings(b, look.wings, 0.6, 0.4, 0.8)
	tail(b, look.tail, 0.1, 1.4)
end

local function fish(b: Builder)
	local look = b.look
	add(b, Vector3.new(1.7, 1.5, 2.8), Vector3.new(0, 0, 0), "primary")
	add(b, Vector3.new(1.3, 0.6, 2.4), Vector3.new(0, -0.55, -0.1), "secondary")
	add(b, Vector3.new(1.3, 1.1, 0.6), Vector3.new(0, 0.05, -1.6), "primary")
	eyes(b, 0.25, -1.91, 0.45, 0.3)
	add(b, Vector3.new(0.15, 1.3, 0.8), Vector3.new(0, 0.2, 1.8), "accent")
	add(b, Vector3.new(0.15, 0.6, 0.5), Vector3.new(0, 0.9, 1.95), "accent")
	add(b, Vector3.new(0.15, 0.6, 0.5), Vector3.new(0, -0.5, 1.95), "accent")
	add(b, Vector3.new(0.2, 0.6, 0.8), Vector3.new(0, 0.95, 0.1), "accent")
	for _, side in { -1, 1 } do
		add(b, Vector3.new(0.6, 0.15, 0.6), Vector3.new(side * 1.0, -0.4, -0.5), "accent")
	end
	headwear(b, 0.75, -0.5, 1.6)
	wings(b, look.wings, 0.4, 0.2, 0.9)
end

local function humanoid(b: Builder)
	local look = b.look
	add(b, Vector3.new(1.5, 1.4, 0.9), Vector3.new(0, 0, 0), "primary")
	add(b, Vector3.new(1.0, 0.6, 1.0), Vector3.new(0, -0.2, 0), "secondary")
	add(b, Vector3.new(1.4, 1.3, 1.2), Vector3.new(0, 1.35, 0), "primary")
	add(b, Vector3.new(1.0, 0.7, 0.12), Vector3.new(0, 1.25, -0.6), "secondary")
	eyes(b, 1.4, -0.66, 0.3, 0.26)
	for _, side in { -1, 1 } do
		add(b, Vector3.new(0.45, 1.3, 0.45), Vector3.new(side * 1.0, -0.05, 0), "primary")
		add(b, Vector3.new(0.55, 0.8, 0.55), Vector3.new(side * 0.4, -1.1, 0), "secondary")
	end
	headwear(b, 2.0, 0, 1.4)
	wings(b, look.wings, 0.3, 0.5, 0.8)
	ears(b, look.ears, 2.0, 0, 0.5)
end

local function bat(b: Builder)
	local look = b.look
	add(b, Vector3.new(1.4, 1.4, 1.3), Vector3.new(0, 0, 0), "primary")
	add(b, Vector3.new(1.0, 0.7, 0.1), Vector3.new(0, -0.15, -0.66), "secondary")
	eyes(b, 0.25, -0.67, 0.32, 0.26)
	ears(b, look.ears or "pointy", 0.7, 0, 0.4)
	wings(b, "bat", 0.0, 0.0, 0.7)
	for _, x in { -0.3, 0.3 } do
		add(b, Vector3.new(0.12, 0.25, 0.08), Vector3.new(x, -0.45, -0.7), "white")
	end
	headwear(b, 0.7, 0, 1.4)
end

local ARCHETYPES: { [string]: (Builder) -> () } = {
	quad = quad,
	bird = bird,
	blob = blob,
	dragon = dragon,
	golem = golem,
	bug = bug,
	fish = fish,
	humanoid = humanoid,
	bat = bat,
}

-- tier: 0 normal, 1 golden, 2 rainbow; level: Greek rarity level.
-- `scale` enlarges the whole pet (Big and Huge followers).
function PetModels.build(def: Pets.Pet, tier: number, level: number, scale: number?): Model
	local look = def.look
	local rarity = Rarities.level(level)
	local model = Voxel.model(def.name)
	local root = Voxel.block({
		name = "Root",
		size = Vector3.new(1, 1, 1),
		cframe = CFrame.new(),
		color = WHITE,
		transparency = 1,
		anchored = true,
		canCollide = false,
		parent = model,
	})
	model.PrimaryPart = root

	local builder: Builder = {
		model = model,
		root = root,
		scale = (look.scale or 1) * 0.85 * (scale or 1),
		partIndex = 0,
		look = look,
		tier = tier,
		glow = rarity.glow,
	}
	local mesh, meshParts = MeshLibrary.fit("pet_" .. def.id, builder.scale, root.CFrame)
	if mesh then
		for _, part in meshParts do
			builder.partIndex += 1
			local color, material = colorFor(builder, MeshLibrary.role(part))
			part.Color = color
			part.Material = material
			part.CastShadow = false
			part.Parent = model
		end
		mesh:Destroy()
		model:SetAttribute("Mesh", true)
	else
		local build = ARCHETYPES[look.archetype] or blob
		build(builder)
	end

	Voxel.weldAll(model, root)
	Voxel.setAll(model, false, false)
	root.Anchored = true

	if look.sparkle or tier >= 1 or rarity.rainbow then
		local color = if tier == 1 then GOLD elseif rarity.rainbow then rarity.color else look.accent
		Voxel.sparkles(root, color, if tier >= 2 then 10 else 5)
	end
	if look.glow or rarity.glow then
		Voxel.light(root, look.accent, 8, 0.8)
	end
	-- Client effects: neon bits blink, Rainbow bodies cycle their hue and
	-- Golden bodies shimmer.
	local rainbow = tier >= 2 or look.rainbow == true
	local index = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			index += 1
			local role = MeshLibrary.role(part)
			local body = role == "primary" or role == "secondary"
			if body and rainbow then
				Voxel.rainbow(part, index * 0.13)
			elseif body and tier == 1 then
				Voxel.blink(part, 0.5)
				part:SetAttribute("BlinkStrength", 0.3)
			elseif part.Material == Enum.Material.Neon then
				Voxel.blink(part, 1 + (index % 3) * 0.25)
			end
		end
	end
	model:SetAttribute("PetId", def.id)
	model:SetAttribute("Tier", tier)
	model:SetAttribute("Level", level)
	return model
end

return PetModels
