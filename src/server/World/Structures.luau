--!strict
-- Interactive landmarks built from pixel blocks. Interaction points carry a
-- CollectionService tag + attributes; ProximityPrompts carry an "Action"
-- attribute that the client maps to a menu (e.g. "Shop:pickaxe", "Egg:meadow_egg").
-- The server never trusts the prompt: every action is re-validated by the
-- owning service (distance, currency, unlocks).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local NumberFormat = require(Shared.Util.NumberFormat)
local Pets = require(Shared.Config.Pets)
local Voxel = require(Shared.Models.Voxel)
local EggModels = require(Shared.Models.EggModels)
local PetModels = require(Shared.Models.PetModels)

local Structures = {}

local rgb = Color3.fromRGB
local INK = rgb(24, 20, 37)
local WHITE = rgb(255, 255, 255)
local WOOD = rgb(150, 104, 62)
local WOOD_DARK = rgb(104, 70, 44)
local GOLD = rgb(255, 204, 60)
local MARBLE = rgb(240, 238, 230)
local STONE = rgb(96, 92, 110)
local STONE_DARK = rgb(64, 60, 78)
local PROMPT_DISTANCE = 12

local function blk(
	parent: Instance,
	cf: CFrame,
	size: Vector3,
	offset: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return Voxel.block({
		name = "Block",
		size = size,
		cframe = cf * CFrame.new(offset),
		color = color,
		material = material,
		studs = material == nil,
		parent = parent,
	})
end

function Structures.prompt(
	parent: BasePart,
	action: string,
	actionText: string,
	objectText: string,
	distance: number?
): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.MaxActivationDistance = distance or PROMPT_DISTANCE
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt:SetAttribute("Action", action)
	prompt.Parent = parent
	return prompt
end

local function tag(part: Instance, name: string, zone: string)
	part:AddTag(name)
	part:SetAttribute("Zone", zone)
end

function Structures.sign(parent: Instance, cf: CFrame, text: string, color: Color3, width: number?): Part
	local w = width or 14
	local m = Voxel.model("Sign", parent)
	for _, x in { -w / 2 + 1, w / 2 - 1 } do
		blk(m, cf, Vector3.new(1, 6, 1), Vector3.new(x, 3, 0), WOOD_DARK)
	end
	local board = blk(m, cf, Vector3.new(w, 4, 0.8), Vector3.new(0, 7, 0), WOOD)
	Voxel.surfaceText(board, Enum.NormalId.Front, text, color, INK)
	Voxel.surfaceText(board, Enum.NormalId.Back, text, color, INK)
	return board
end

-- ── Sell pad ─────────────────────────────────────────────────────────────

function Structures.sellPad(parent: Instance, cf: CFrame, zone: string): Part
	local m = Voxel.model("SellArea", parent)
	blk(m, cf, Vector3.new(18, 0.6, 18), Vector3.new(0, 0.3, 0), INK)
	local pad = Voxel.block({
		name = "SellPad",
		size = Vector3.new(16, 0.6, 16),
		cframe = cf * CFrame.new(0, 0.5, 0),
		color = rgb(255, 196, 40),
		material = Enum.Material.Neon,
		parent = m,
	})
	pad.Transparency = 0.1
	Voxel.surfaceText(pad, Enum.NormalId.Top, "SELL", INK)
	tag(pad, "SellPad", zone)
	-- coin booth
	blk(m, cf, Vector3.new(1.2, 10, 1.2), Vector3.new(-8.6, 5, -8.6), INK)
	blk(m, cf, Vector3.new(1.2, 10, 1.2), Vector3.new(8.6, 5, -8.6), INK)
	local banner = blk(m, cf, Vector3.new(18, 3, 1), Vector3.new(0, 10.5, -8.6), rgb(255, 196, 40))
	Voxel.surfaceText(banner, Enum.NormalId.Front, "$ SELL ORES $", INK)
	Voxel.surfaceText(banner, Enum.NormalId.Back, "$ SELL ORES $", INK)
	local coin = Voxel.block({
		name = "Coin",
		size = Vector3.new(4, 4, 0.8),
		cframe = cf * CFrame.new(0, 6, 0),
		color = GOLD,
		material = Enum.Material.Neon,
		canCollide = false,
		castShadow = false,
		parent = m,
	})
	coin:AddTag("Spin")
	Voxel.sparkles(coin, GOLD, 4)
	return pad
end

-- ── Shops ────────────────────────────────────────────────────────────────

local function pickaxeIcon(parent: Instance, cf: CFrame)
	blk(parent, cf, Vector3.new(0.8, 6, 0.8), Vector3.new(0, 0, 0), WOOD)
	blk(parent, cf, Vector3.new(5, 1, 1), Vector3.new(0, 3, 0), rgb(150, 220, 255))
	blk(parent, cf, Vector3.new(1, 1, 1), Vector3.new(-3, 2.5, 0), rgb(150, 220, 255))
	blk(parent, cf, Vector3.new(1, 1, 1), Vector3.new(3, 2.5, 0), rgb(150, 220, 255))
end

local function backpackIcon(parent: Instance, cf: CFrame)
	blk(parent, cf, Vector3.new(4, 5, 2.4), Vector3.new(0, 0, 0), rgb(200, 90, 60))
	blk(parent, cf, Vector3.new(4.2, 1.6, 2.6), Vector3.new(0, 2.2, 0), rgb(160, 60, 40))
	blk(parent, cf, Vector3.new(2.6, 1.8, 0.6), Vector3.new(0, -0.8, -1.4), rgb(230, 130, 80))
	blk(parent, cf, Vector3.new(0.8, 0.6, 0.3), Vector3.new(0, 1.4, -1.45), GOLD)
end

function Structures.shop(
	parent: Instance,
	cf: CFrame,
	kind: string,
	theme: { accent: Color3 },
	zone: string
): Part
	local isPick = kind == "pickaxe"
	local m = Voxel.model(if isPick then "PickaxeShop" else "BackpackShop", parent)
	local stripe = if isPick then rgb(70, 140, 255) else rgb(240, 70, 80)
	blk(m, cf, Vector3.new(18, 0.6, 12), Vector3.new(0, 0.3, 0), WOOD_DARK)
	local counter = blk(m, cf, Vector3.new(14, 4, 3), Vector3.new(0, 2.6, -3), WOOD)
	blk(m, cf, Vector3.new(14.4, 0.6, 3.4), Vector3.new(0, 4.9, -3), WOOD_DARK)
	blk(m, cf, Vector3.new(15.8, 12, 1), Vector3.new(0, 6.6, 5), WOOD_DARK)
	for _, x in { -7.4, 7.4 } do
		blk(m, cf, Vector3.new(1, 12, 1), Vector3.new(x, 6.6, -4.5), WOOD_DARK)
	end
	-- striped awning
	for i = 0, 7 do
		local color = if i % 2 == 0 then stripe else WHITE
		Voxel.block({
			name = "Awning",
			size = Vector3.new(2, 0.6, 11),
			cframe = cf * CFrame.new(-7 + i * 2, 12.6, 0) * CFrame.Angles(math.rad(-12), 0, 0),
			color = color,
			parent = m,
		})
	end
	local board = blk(m, cf, Vector3.new(14, 3, 0.8), Vector3.new(0, 15, -4.2), INK)
	Voxel.surfaceText(board, Enum.NormalId.Front, if isPick then "PICKAXES" else "BACKPACKS", theme.accent)
	local icon = Voxel.model("Icon", m)
	if isPick then
		pickaxeIcon(icon, cf * CFrame.new(0, 8.5, 3.6) * CFrame.Angles(0, 0, math.rad(35)))
	else
		backpackIcon(icon, cf * CFrame.new(0, 8.5, 3.6))
	end
	Structures.prompt(
		counter,
		if isPick then "Shop:pickaxe" else "Shop:backpack",
		"Open Shop",
		if isPick then "Pickaxes" else "Backpacks"
	)
	tag(counter, if isPick then "PickaxeShop" else "BackpackShop", zone)
	return counter
end

-- ── Egg stands ───────────────────────────────────────────────────────────

local function priceText(egg: Eggs.Egg): string
	local symbol = if egg.currency == "gems" then "💎" else "$"
	return `{symbol} {NumberFormat.abbreviate(egg.price)}`
end

function Structures.eggStand(parent: Instance, cf: CFrame, egg: Eggs.Egg, zone: string, scale: number?): Part
	local m = Voxel.model("EggStand_" .. egg.id, parent)
	local s = scale or 1
	blk(m, cf, Vector3.new(10, 1, 10) * Vector3.new(s, 1, s), Vector3.new(0, 0.5, 0), STONE_DARK)
	local top = blk(m, cf, Vector3.new(7, 2, 7) * Vector3.new(s, 1, s), Vector3.new(0, 2, 0), STONE)
	blk(m, cf, Vector3.new(7.4, 0.4, 7.4) * Vector3.new(s, 1, s), Vector3.new(0, 3.1, 0), egg.spots)
	local eggModel = EggModels.build(egg, 1.7 * s)
	eggModel:PivotTo(cf * CFrame.new(0, 3.3 + 2.6 * s, 0))
	eggModel.Parent = m
	local root = eggModel.PrimaryPart
	if root then
		root:AddTag("Bob")
	end
	local requirement = if egg.minRebirths > 0 then `\nREBIRTH {egg.minRebirths}+` else ""
	Voxel.billboard(
		top,
		`{string.upper(egg.name)}\n{priceText(egg)}{requirement}`,
		WHITE,
		UDim2.fromScale(9, 3.6),
		Vector3.new(0, 9 * s + 2, 0),
		90
	)
	local action = if egg.minRebirths > 0 then "Rebirth egg" else "Hatch"
	Structures.prompt(top, "Egg:" .. egg.id, action, egg.name, 14)
	tag(top, "EggStand", zone)
	top:SetAttribute("EggId", egg.id)
	return top
end

-- ── Portals ──────────────────────────────────────────────────────────────

function Structures.portal(
	parent: Instance,
	cf: CFrame,
	target: string,
	title: string,
	subtitle: string,
	color: Color3,
	zone: string
): Part
	local m = Voxel.model("Portal_" .. target, parent)
	blk(m, cf, Vector3.new(20, 1, 10), Vector3.new(0, 0.5, 0), STONE_DARK)
	for _, x in { -8, 8 } do
		blk(m, cf, Vector3.new(3, 17, 3), Vector3.new(x, 9.5, 0), STONE)
		blk(m, cf, Vector3.new(4, 1.4, 4), Vector3.new(x, 1.7, 0), STONE_DARK)
		local cap = blk(m, cf, Vector3.new(4, 1.4, 4), Vector3.new(x, 17.7, 0), color, Enum.Material.Neon)
		Voxel.light(cap, color, 10, 1)
	end
	blk(m, cf, Vector3.new(19.6, 3, 3.4), Vector3.new(0, 19.6, 0), STONE)
	blk(m, cf, Vector3.new(14, 1, 3.6), Vector3.new(0, 21.6, 0), STONE_DARK)
	local field = Voxel.block({
		name = "PortalField",
		size = Vector3.new(13, 16, 1),
		cframe = cf * CFrame.new(0, 9.5, 0),
		color = color,
		material = Enum.Material.Neon,
		transparency = 0.35,
		canCollide = false,
		castShadow = false,
		parent = m,
	})
	field.CanTouch = true
	field:SetAttribute("Target", target)
	tag(field, "Portal", zone)
	local sparkles = Voxel.sparkles(field, color, 10)
	sparkles.SpreadAngle = Vector2.new(20, 20)
	Voxel.billboard(
		field,
		`{title}\n{subtitle}`,
		WHITE,
		UDim2.fromScale(12, 3.6),
		Vector3.new(0, 13.5, 0),
		200
	)
	return field
end

-- ── Leaderboard ──────────────────────────────────────────────────────────

function Structures.leaderboard(
	parent: Instance,
	cf: CFrame,
	title: string,
	stat: string,
	color: Color3
): Part
	local m = Voxel.model("Leaderboard_" .. stat, parent)
	for _, x in { -6.5, 6.5 } do
		blk(m, cf, Vector3.new(1.4, 22, 1.4), Vector3.new(x, 11, 0.6), INK)
	end
	local board = Voxel.block({
		name = "Board",
		size = Vector3.new(12, 18, 0.8),
		cframe = cf * CFrame.new(0, 12, 0),
		color = INK,
		parent = m,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Name = "BoardGui"
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	local header = Instance.new("TextLabel")
	header.Name = "Title"
	header.Size = UDim2.fromScale(1, 0.12)
	header.BackgroundColor3 = color
	header.Text = title
	header.TextColor3 = INK
	header.TextScaled = true
	header.FontFace = Font.new("rbxasset://fonts/families/PressStart2P.json")
	header.Parent = gui
	for i = 1, 10 do
		local row = Instance.new("TextLabel")
		row.Name = "Row" .. i
		row.Position = UDim2.fromScale(0.03, 0.13 + (i - 1) * 0.087)
		row.Size = UDim2.fromScale(0.94, 0.08)
		row.BackgroundTransparency = 1
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.Text = `{i}. ---`
		row.TextColor3 = if i == 1
			then GOLD
			elseif i == 2 then rgb(220, 220, 230)
			elseif i == 3 then rgb(230, 150, 90)
			else WHITE
		row.TextScaled = true
		row.FontFace = Font.new("rbxasset://fonts/families/PressStart2P.json")
		row.Parent = gui
	end
	gui.Parent = board
	board:AddTag("Leaderboard")
	board:SetAttribute("Stat", stat)
	return board
end

-- ── Word Forge ───────────────────────────────────────────────────────────

local FORGE_LETTERS = { "P", "N", "E", "U", "M", "O", "4", "6", "Ó", "S", "I", "C" }

function Structures.forge(parent: Instance, cf: CFrame, zone: string): Part
	local m = Voxel.model("WordForge", parent)
	blk(m, cf, Vector3.new(24, 1, 24), Vector3.new(0, 0.5, 0), STONE_DARK)
	blk(m, cf, Vector3.new(20, 1, 20), Vector3.new(0, 1.5, 0), STONE)
	blk(m, cf, Vector3.new(16, 1, 16), Vector3.new(0, 2.5, 0), STONE_DARK)
	for _, corner in
		{
			Vector3.new(-11.5, 1.1, -11.5),
			Vector3.new(11.5, 1.1, -11.5),
			Vector3.new(-11.5, 1.1, 11.5),
			Vector3.new(11.5, 1.1, 11.5),
		}
	do
		blk(m, cf, Vector3.new(1.2, 0.2, 1.2), corner, GOLD)
	end
	-- anvil
	blk(m, cf, Vector3.new(6, 2, 3.4), Vector3.new(0, 4, 0), INK)
	blk(m, cf, Vector3.new(3, 2, 2.4), Vector3.new(0, 6, 0), STONE_DARK)
	local anvil = blk(m, cf, Vector3.new(8, 2, 3.4), Vector3.new(0, 8, 0), rgb(70, 70, 86))
	blk(m, cf, Vector3.new(2.4, 1.4, 2), Vector3.new(5, 8.2, 0), rgb(70, 70, 86))
	local glow = Voxel.block({
		name = "Glow",
		size = Vector3.new(6, 0.3, 2.6),
		cframe = cf * CFrame.new(0, 9.15, 0),
		color = rgb(255, 140, 40),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = m,
	})
	Voxel.light(glow, rgb(255, 160, 60), 18, 2)
	-- braziers
	for _, x in { -9, 9 } do
		blk(m, cf, Vector3.new(2.4, 4, 2.4), Vector3.new(x, 5, 6), INK)
		local coal =
			blk(m, cf, Vector3.new(2, 0.6, 2), Vector3.new(x, 7.3, 6), rgb(255, 110, 30), Enum.Material.Neon)
		local fire = Instance.new("Fire")
		fire.Size = 5
		fire.Heat = 9
		fire.Color = rgb(255, 120, 40)
		fire.SecondaryColor = rgb(255, 220, 90)
		fire.Parent = coal
	end
	-- ring of floating letter tiles (the client spins the "LetterRing" model)
	local ring = Voxel.model("LetterRing", m)
	for i, letter in FORGE_LETTERS do
		local angle = (i - 1) / #FORGE_LETTERS * math.pi * 2
		local tile = Voxel.block({
			name = "Tile",
			size = Vector3.new(1.8, 1.8, 1.8),
			cframe = cf * CFrame.new(math.cos(angle) * 9, 14, math.sin(angle) * 9),
			color = rgb(255, 236, 190),
			canCollide = false,
			castShadow = false,
			parent = ring,
		})
		Voxel.billboard(tile, letter, INK, UDim2.fromScale(1.6, 1.6), Vector3.zero, 120).AlwaysOnTop = false
	end
	ring:AddTag("SpinRing")
	ring:SetAttribute("Center", (cf * CFrame.new(0, 14, 0)).Position)
	local board = blk(m, cf, Vector3.new(18, 3.4, 1), Vector3.new(0, 20, 0), INK)
	Voxel.surfaceText(board, Enum.NormalId.Front, "WORD FORGE", rgb(255, 170, 60))
	Voxel.surfaceText(board, Enum.NormalId.Back, "WORD FORGE", rgb(255, 170, 60))
	Structures.prompt(anvil, "Forge", "Inscribe", "Word Forge", 16)
	tag(anvil, "Forge", zone)
	return anvil
end

-- ── Rebirth Temple ───────────────────────────────────────────────────────

export type TempleResult = {
	altar: Part,
	eggs: { [string]: Vector3 },
	roofTop: Vector3,
}

function Structures.temple(parent: Instance, cf: CFrame, eggs: { Eggs.Egg }, zone: string): TempleResult
	local m = Voxel.model("RebirthTemple", parent)
	blk(m, cf, Vector3.new(50, 1.5, 38), Vector3.new(0, 0.75, 0), MARBLE)
	blk(m, cf, Vector3.new(46, 1.5, 34), Vector3.new(0, 2.25, 0), WHITE)
	blk(m, cf, Vector3.new(42, 1.5, 30), Vector3.new(0, 3.75, 0), MARBLE)
	local floorY = 4.5
	for _, x in { -18, -6, 6, 18 } do
		for _, z in { -12.5, 12.5 } do
			blk(m, cf, Vector3.new(3.6, 1, 3.6), Vector3.new(x, floorY + 0.5, z), MARBLE)
			blk(m, cf, Vector3.new(2.4, 13, 2.4), Vector3.new(x, floorY + 7.5, z), WHITE)
			blk(m, cf, Vector3.new(3.8, 1, 3.8), Vector3.new(x, floorY + 14.5, z), MARBLE)
		end
	end
	local beamY = floorY + 15.75
	local frieze = blk(m, cf, Vector3.new(44, 1.5, 30), Vector3.new(0, beamY, 0), MARBLE)
	Voxel.surfaceText(frieze, Enum.NormalId.Front, "REBIRTH TEMPLE", rgb(180, 120, 20))
	blk(m, cf, Vector3.new(44.6, 0.4, 30.6), Vector3.new(0, beamY + 0.95, 0), GOLD)
	local y = beamY + 1.15
	local width = 44
	while width > 4 do
		blk(m, cf, Vector3.new(width, 1.4, 30), Vector3.new(0, y + 0.7, 0), WHITE)
		y += 1.4
		width -= 6
	end
	local roofTop = (cf * CFrame.new(0, y + 0.5, 0)).Position

	local positions: { [string]: Vector3 } = {}
	local count = #eggs
	for i, egg in eggs do
		local x = (i - (count + 1) / 2) * 7.6
		local stand = Structures.eggStand(m, cf * CFrame.new(x, floorY, 4), egg, zone, 0.72)
		positions[egg.id] = stand.CFrame.Position
	end
	-- rebirth altar at the front
	blk(m, cf, Vector3.new(6, 1, 6), Vector3.new(0, floorY + 0.5, -8), INK)
	local altar = blk(
		m,
		cf,
		Vector3.new(4, 3, 4),
		Vector3.new(0, floorY + 2.5, -8),
		rgb(170, 90, 255),
		Enum.Material.Neon
	)
	Voxel.light(altar, rgb(170, 90, 255), 16, 1.5)
	Voxel.sparkles(altar, rgb(220, 180, 255), 8)
	Voxel.billboard(altar, "REBIRTH\n+0.5x COINS", WHITE, UDim2.fromScale(8, 3), Vector3.new(0, 5, 0), 120)
	Structures.prompt(altar, "Rebirth", "Rebirth", "Rebirth Altar", 14)
	tag(altar, "RebirthAltar", zone)
	return { altar = altar, eggs = positions, roofTop = roofTop }
end

-- ── Skill shrine ─────────────────────────────────────────────────────────

function Structures.shrine(parent: Instance, cf: CFrame, zone: string): Part
	local m = Voxel.model("SkillShrine", parent)
	local accent = rgb(90, 220, 255)
	blk(m, cf, Vector3.new(14, 1, 14), Vector3.new(0, 0.5, 0), STONE_DARK)
	blk(m, cf, Vector3.new(10, 2, 10), Vector3.new(0, 2, 0), STONE)
	local base = blk(m, cf, Vector3.new(6, 10, 6), Vector3.new(0, 8, 0), STONE_DARK)
	blk(m, cf, Vector3.new(4.5, 8, 4.5), Vector3.new(0, 17, 0), STONE)
	blk(m, cf, Vector3.new(3, 5, 3), Vector3.new(0, 23.5, 0), STONE_DARK)
	local tip = blk(m, cf, Vector3.new(1.6, 1.6, 1.6), Vector3.new(0, 26.8, 0), accent, Enum.Material.Neon)
	Voxel.light(tip, accent, 20, 2)
	for _, face in
		{
			Vector3.new(0, 0, -3.05),
			Vector3.new(0, 0, 3.05),
			Vector3.new(-3.05, 0, 0),
			Vector3.new(3.05, 0, 0),
		}
	do
		local size = if face.X ~= 0 then Vector3.new(0.2, 7, 0.8) else Vector3.new(0.8, 7, 0.2)
		blk(m, cf, size, Vector3.new(0, 8, 0) + face, accent, Enum.Material.Neon)
	end
	Voxel.billboard(tip, "SKILL TREE", accent, UDim2.fromScale(10, 2), Vector3.new(0, 3, 0), 160)
	Structures.prompt(base, "Skills", "Open", "Skill Tree", 14)
	tag(base, "SkillShrine", zone)
	return base
end

-- ── Chests ───────────────────────────────────────────────────────────────

function Structures.chest(
	parent: Instance,
	cf: CFrame,
	kind: string,
	label: string,
	color: Color3,
	zone: string
): Part
	local m = Voxel.model("Chest_" .. kind, parent)
	blk(m, cf, Vector3.new(9, 1, 7), Vector3.new(0, 0.5, 0), STONE_DARK)
	local box = blk(m, cf, Vector3.new(6, 3.4, 4), Vector3.new(0, 2.7, 0), color)
	blk(m, cf, Vector3.new(6.4, 1.6, 4.4), Vector3.new(0, 5.2, 0), Voxel.shade(color, 0.75))
	blk(m, cf, Vector3.new(6.5, 0.4, 4.5), Vector3.new(0, 4.4, 0), GOLD)
	blk(m, cf, Vector3.new(1, 1.4, 0.4), Vector3.new(0, 4.3, -2.3), GOLD)
	Voxel.sparkles(box, color, 4)
	Voxel.billboard(box, label, WHITE, UDim2.fromScale(8, 2.4), Vector3.new(0, 5.5, 0), 100)
	Structures.prompt(box, "Chest:" .. kind, "Open", label, 12)
	tag(box, "Chest", zone)
	box:SetAttribute("Kind", kind)
	return box
end

function Structures.codesBoard(parent: Instance, cf: CFrame, zone: string): Part
	local board = Structures.sign(parent, cf, "CODES", rgb(90, 220, 255), 10)
	Structures.prompt(board, "Codes", "Redeem", "Codes", 12)
	tag(board, "CodesBoard", zone)
	return board
end

-- ── Monument of the 46-letter word ───────────────────────────────────────

-- 3x5 pixel font for the digits on the plinth.
local DIGITS: { [string]: { string } } = {
	["4"] = { "1.1", "1.1", "111", "..1", "..1" },
	["6"] = { "111", "1..", "111", "1.1", "111" },
}

export type Monument = {
	model: Model,
	statueAnchor: CFrame,
	label: TextLabel,
}

function Structures.monument(parent: Instance, cf: CFrame, zone: string): Monument
	local m = Voxel.model("Monument46", parent)
	blk(m, cf, Vector3.new(20, 1, 20), Vector3.new(0, 0.5, 0), STONE_DARK)
	blk(m, cf, Vector3.new(16, 1, 16), Vector3.new(0, 1.5, 0), MARBLE)
	local plinth = blk(m, cf, Vector3.new(10, 6, 10), Vector3.new(0, 5, 0), STONE)
	blk(m, cf, Vector3.new(10.6, 0.6, 10.6), Vector3.new(0, 8.3, 0), GOLD)
	local px = 0.7
	for d, digit in { "4", "6" } do
		local rows = DIGITS[digit]
		for r, row in rows do
			for c = 1, 3 do
				if string.sub(row, c, c) == "1" then
					local x = (d - 1.5) * 3.2 + (c - 2) * px
					local y = 5 + (3 - r) * px
					blk(
						m,
						cf,
						Vector3.new(px, px, 0.2),
						Vector3.new(x, y, -5.1),
						rgb(255, 230, 120),
						Enum.Material.Neon
					)
				end
			end
		end
	end
	local label = Voxel.surfaceText(plinth, Enum.NormalId.Back, "THE WORD AWAITS...", WHITE, INK)
	local info = Voxel.billboard(
		plinth,
		"ONLY ONE MAY EVER\nFORGE THE 46-LETTER WORD",
		rgb(255, 230, 120),
		UDim2.fromScale(14, 3),
		Vector3.new(0, 17, 0),
		120
	)
	info.Name = "MonumentLabel"
	tag(plinth, "Monument", zone)
	return {
		model = m,
		statueAnchor = cf * CFrame.new(0, 12.5, 0),
		label = info:FindFirstChildOfClass("TextLabel") or label,
	}
end

-- Places the unique pet as a statue: a dark silhouette until claimed.
function Structures.statue(monument: Monument, revealed: boolean): Model?
	local old = monument.model:FindFirstChild("Statue")
	if old then
		old:Destroy()
	end
	local def = Pets.byId[Pets.UNIQUE_PET]
	if not def then
		return nil
	end
	local statue = PetModels.build(def, 0, def.level)
	statue.Name = "Statue"
	statue:ScaleTo(2.2)
	if not revealed then
		for _, d in statue:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = INK
				d.Material = Enum.Material.Glass
				d.Transparency = if d.Name == "Root" then 1 else 0.15
			elseif d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Fire") then
				d:Destroy()
			end
		end
	end
	statue:PivotTo(monument.statueAnchor)
	statue.Parent = monument.model
	return statue
end

-- ── Runes (the 46 hidden secrets) ────────────────────────────────────────

function Structures.rune(parent: Instance, cf: CFrame, index: number, zone: string): Part
	local rng = Random.new(4600 + index)
	local m = Voxel.model("Rune" .. index, parent)
	local tablet = Voxel.block({
		name = "Rune",
		size = Vector3.new(2.4, 3, 0.6),
		cframe = cf * CFrame.new(0, 1.5, 0),
		color = STONE_DARK,
		parent = m,
	})
	local glyph = rgb(190, 120, 255)
	for r = 0, 3 do
		for c = 0, 2 do
			if rng:NextNumber() < 0.55 then
				Voxel.block({
					name = "Glyph",
					size = Vector3.new(0.45, 0.45, 0.1),
					cframe = cf * CFrame.new((c - 1) * 0.55, 2.4 - r * 0.55, -0.35),
					color = glyph,
					material = Enum.Material.Neon,
					canCollide = false,
					castShadow = false,
					parent = m,
				})
			end
		end
	end
	Voxel.light(tablet, glyph, 6, 0.6)
	local prompt = Structures.prompt(tablet, "Rune", "Read", "Ancient Rune", 8)
	prompt.RequiresLineOfSight = true
	tablet:AddTag("Rune")
	tablet:SetAttribute("Zone", zone)
	tablet:SetAttribute("RuneIndex", index)
	return tablet
end

function Structures.marker(parent: Instance, cf: CFrame, tagName: string, zone: string): Part
	local part = Voxel.block({
		name = tagName,
		size = Vector3.new(1, 1, 1),
		cframe = cf,
		color = WHITE,
		transparency = 1,
		canCollide = false,
		parent = parent,
	})
	part.CanQuery = false
	part.CanTouch = false
	tag(part, tagName, zone)
	return part
end

return Structures
