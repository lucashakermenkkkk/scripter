--!strict
-- Builds the whole map procedurally at server start: the hub plaza plus the
-- eight floating islands, and returns an anchor registry that gameplay
-- services use for authoritative distance checks (nodes, eggs, sell pads,
-- portals, forge, runes). Deterministic: same seeds → same map every server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AssetIds = require(Shared.AssetIds)
local Eggs = require(Shared.Config.Eggs)
local Game = require(Shared.Config.Game)
local NumberFormat = require(Shared.Util.NumberFormat)
local Secrets = require(Shared.Config.Secrets)
local Worlds = require(Shared.Config.Worlds)
local Voxel = require(Shared.Models.Voxel)
local Decor = require(script.Parent.Decor)
local Island = require(script.Parent.Island)
local Landmarks = require(script.Parent.Landmarks)
local Structures = require(script.Parent.Structures)

local WorldBuilder = {}

export type Zone = {
	id: string,
	center: Vector3,
	radius: number,
	frame: CFrame,
	spawn: CFrame,
}

export type Rune = { index: number, zone: string, position: Vector3 }

export type Anchors = {
	zones: { [string]: Zone },
	nodes: { [string]: { Vector3 } }, -- world id -> ground positions for ore nodes
	fieldCenter: { [string]: Vector3 },
	fieldRadius: number,
	eggs: { [string]: Vector3 }, -- egg id -> stand position
	sellPads: { BasePart },
	portals: { BasePart },
	forge: Vector3,
	altar: Vector3,
	shrine: Vector3,
	vipChest: Vector3,
	runes: { Rune },
	meteorSpots: { Vector3 }, -- hub positions where Meteor Shower rocks land
	monument: Structures.Monument,
	folder: Folder,
}

local FIELD_OFFSET = Vector3.new(0, 0, 22) -- island-local centre of the ore field
local FIELD_SPACING = 17
local FIELD_SIZE = 6 -- 6 x 6 = 36 nodes
local HUB_PORTAL_RADIUS = 86

type Reserved = { { position: Vector3, radius: number } }

local function free(reserved: Reserved, p: Vector3, r: number): boolean
	for _, entry in reserved do
		local dx, dz = p.X - entry.position.X, p.Z - entry.position.Z
		if dx * dx + dz * dz < (r + entry.radius) ^ 2 then
			return false
		end
	end
	return true
end

-- Scatter decoration props over the free parts of an island top.
local function scatter(
	biome: string,
	parent: Instance,
	frame: CFrame,
	radius: number,
	count: number,
	reserved: Reserved,
	rng: Random,
	theme: Worlds.WorldTheme
)
	local placed = 0
	local tries = 0
	while placed < count and tries < count * 12 do
		tries += 1
		local angle = rng:NextNumber(0, math.pi * 2)
		local r = math.sqrt(rng:NextNumber(0.04, 1)) * (radius - 10)
		local localPos = Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
		if free(reserved, localPos, 6) then
			table.insert(reserved, { position = localPos, radius = 4 })
			Decor.place(
				biome,
				parent,
				frame * CFrame.new(localPos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
				rng,
				theme
			)
			placed += 1
			-- a cluster, not a lone prop: 2-3 small companions around it
			for _ = 1, rng:NextInteger(2, 3) do
				local a = rng:NextNumber(0, math.pi * 2)
				local d = rng:NextNumber(7.5, 9.5)
				local p = localPos + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
				if p.Magnitude < radius - 8 and free(reserved, p, 3.2) then
					table.insert(reserved, { position = p, radius = 3.2 })
					Decor.companion(biome, parent, frame * CFrame.new(p) * CFrame.Angles(0, a, 0), rng, theme)
				end
			end
		end
	end
end

-- Positions on the rim of an island where runes hide (behind props, on edges).
local function runeSpots(radius: number, count: number, reserved: Reserved, rng: Random): { Vector3 }
	local spots = {}
	local tries = 0
	while #spots < count do
		tries += 1
		local angle = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(radius * 0.72, radius * 0.84)
		local p = Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
		-- relax the spacing if the rim is crowded so we always place every rune
		local spacing = if tries < 300 then 6 elseif tries < 600 then 2 else -100
		if free(reserved, p, spacing) then
			table.insert(reserved, { position = p, radius = 6 })
			table.insert(spots, p)
		end
	end
	return spots
end

-- Cobblestone tone for a zone: its ground colour pulled towards warm stone.
local function pathColor(theme: Worlds.WorldTheme): Color3
	return theme.ground:Lerp(Color3.fromRGB(205, 200, 190), 0.65)
end

local function buildIsland(
	world: Worlds.World,
	folder: Folder,
	anchors: Anchors,
	runeRng: Random,
	nextRune: () -> number
)
	local theme = world.theme
	local radius = Worlds.ISLAND_RADIUS
	local hubLevel = Vector3.new(0, world.center.Y, 0)
	local frame = CFrame.lookAt(world.center, hubLevel)
	local zoneFolder = Instance.new("Folder")
	zoneFolder.Name = world.id
	zoneFolder:SetAttribute("Zone", world.id)
	zoneFolder.Parent = folder

	Island.build({
		name = "Island",
		frame = frame,
		radius = radius,
		theme = theme,
		seed = world.index * 46,
		parent = zoneFolder,
	})

	local reserved: Reserved = {}
	local function reserve(p: Vector3, r: number)
		table.insert(reserved, { position = p, radius = r })
	end

	-- ore field
	local fieldSize = FIELD_SPACING * FIELD_SIZE
	Island.floor(
		zoneFolder,
		frame * CFrame.new(FIELD_OFFSET),
		Vector2.new(fieldSize + 6, fieldSize + 6),
		Voxel.shade(theme.groundSide, 0.85),
		theme.accent
	)
	reserve(FIELD_OFFSET, fieldSize * 0.72)
	local rng = Random.new(world.index * 1000 + Secrets.RUNE_SEED)
	local nodes: { Vector3 } = {}
	for i = 0, FIELD_SIZE - 1 do
		for j = 0, FIELD_SIZE - 1 do
			local x = (i - (FIELD_SIZE - 1) / 2) * FIELD_SPACING + rng:NextNumber(-2.5, 2.5)
			local z = (j - (FIELD_SIZE - 1) / 2) * FIELD_SPACING + rng:NextNumber(-2.5, 2.5)
			table.insert(nodes, (frame * CFrame.new(FIELD_OFFSET + Vector3.new(x, 0.4, z))).Position)
		end
	end
	assert(#nodes == Game.NODES_PER_WORLD, "node grid must match NODES_PER_WORLD")
	anchors.nodes[world.id] = nodes
	anchors.fieldCenter[world.id] = (frame * CFrame.new(FIELD_OFFSET)).Position
	Structures.marker(
		zoneFolder,
		frame * CFrame.new(FIELD_OFFSET + Vector3.new(0, 3, 0)),
		"OreField",
		world.id
	)

	-- arrival + portal home
	local spawnLocal = Vector3.new(0, 3, -92)
	local spawnCf = frame * CFrame.new(spawnLocal) * CFrame.Angles(0, math.pi, 0)
	reserve(Vector3.new(0, 0, -100), 16)
	local portal = Structures.portal(
		zoneFolder,
		frame * CFrame.new(0, 0, -112),
		Worlds.HUB_ID,
		"HUB",
		"All worlds & eggs",
		Worlds.HUB_THEME.accent,
		world.id
	)
	table.insert(anchors.portals, portal)

	-- sell pad, shops, egg stand (all facing the arrival point)
	local function facing(localPos: Vector3): CFrame
		local target = Vector3.new(0, 0, -60)
		return frame * CFrame.lookAt(localPos, Vector3.new(target.X, 0, target.Z + 0.001))
	end
	local sellLocal = Vector3.new(-26, 0, -72)
	local pad = Structures.sellPad(zoneFolder, facing(sellLocal), world.id)
	table.insert(anchors.sellPads, pad)
	reserve(sellLocal, 14)

	local pickLocal = Vector3.new(-64, 0, -66)
	Structures.shop(zoneFolder, facing(pickLocal), "pickaxe", theme, world.id)
	reserve(pickLocal, 14)
	local packLocal = Vector3.new(64, 0, -66)
	Structures.shop(zoneFolder, facing(packLocal), "backpack", theme, world.id)
	reserve(packLocal, 14)

	local egg = Eggs.byId[world.eggId]
	if egg then
		local eggLocal = Vector3.new(28, 0, -70)
		local stand = Structures.eggStand(zoneFolder, facing(eggLocal), egg, world.id)
		anchors.eggs[egg.id] = stand.CFrame.Position
		reserve(eggLocal, 10)
	end

	-- signpost toward the next island
	local nextWorld = Worlds.list[world.index + 1]
	if nextWorld then
		local text =
			`NEXT: {string.upper(nextWorld.name)}\n🪙 {NumberFormat.abbreviate(nextWorld.unlockCost)}`
		local signLocal = Vector3.new(0, 0, 96)
		Structures.sign(
			zoneFolder,
			frame * CFrame.new(signLocal) * CFrame.Angles(0, math.pi, 0),
			text,
			theme.accent,
			18
		)
		reserve(signLocal, 10)
	end

	-- the 5 runes of this island, then decoration around them
	for _, p in runeSpots(radius, Secrets.RUNES_PER_WORLD, reserved, runeRng) do
		local index = nextRune()
		local cf = frame * CFrame.new(p) * CFrame.Angles(0, runeRng:NextNumber(0, 6.28), 0)
		local tablet = Structures.rune(zoneFolder, cf, index, world.id)
		table.insert(anchors.runes, { index = index, zone = world.id, position = tablet.CFrame.Position })
	end
	-- diorama dressing, added after the runes so their positions never move
	local dress = Random.new(world.index * 7919 + 46)
	local seed = world.index * 46
	Landmarks.fieldPosts(zoneFolder, frame, FIELD_OFFSET, (fieldSize + 6) / 2, reserved, theme)
	Landmarks.landmark(world.id, zoneFolder, frame, reserved, theme, dress)
	local fallAngle = Landmarks.waterfall(zoneFolder, frame, radius, seed, reserved, theme)
	Landmarks.paths(zoneFolder, frame, {
		{ Vector3.new(0, 0, -86), Vector3.new(0, 0, -30) },
		{ Vector3.new(0, 0, -74), Vector3.new(-26, 0, -72) },
		{ Vector3.new(-26, 0, -72), Vector3.new(-64, 0, -66) },
		{ Vector3.new(0, 0, -74), Vector3.new(28, 0, -70) },
		{ Vector3.new(28, 0, -70), Vector3.new(64, 0, -66) },
	}, reserved, pathColor(theme), dress)
	for i, z in { -84, -64, -50 } do
		for _, x in { -6, 6 } do
			Landmarks.lamp(zoneFolder, frame, Vector3.new(x, 0, z), reserved, theme, i == 1)
		end
	end
	-- hills on both flanks and beside the landmark; never in front of the fall
	local hillAngles = {}
	for _, degrees in { -22, -4, 14, 32, 50, 66, 114, 130, 148, 166, 184, 202 } do
		local a = math.rad(degrees)
		local gap = if fallAngle
			then math.abs(math.atan2(math.sin(a - fallAngle), math.cos(a - fallAngle)))
			else math.pi
		if gap > 0.22 then
			table.insert(hillAngles, a)
		end
	end
	Landmarks.hills(world.id, zoneFolder, frame, radius, hillAngles, reserved, theme, dress)
	Landmarks.islets(
		world.id,
		zoneFolder,
		frame,
		radius,
		theme,
		dress,
		{ math.pi / 2, fallAngle or math.pi / 2 }
	)
	Landmarks.cloudRing(zoneFolder, frame, radius, 7, theme, dress)

	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = zoneFolder
	scatter(world.id, decor, frame, radius, 50, reserved, rng, theme)

	anchors.zones[world.id] = {
		id = world.id,
		center = world.center,
		radius = radius + 50, -- covers the landmark platform and the hills
		frame = frame,
		spawn = spawnCf,
	}
end

-- ── classic hub dressing ────────────────────────────────────────────────

local PALETTE = Worlds.PALETTE
local PLAZA_HALF = 20 -- the low walls run along this square
local WALL_HEIGHT = 2.4 -- two bricks
local OPENING = 5 -- half-width of the four walkways out of the plaza
local CANAL_INNER, CANAL_OUTER = 14, 18
local TOWER_RADII = { 93, 89, 97, 78 }
local TOWER_TURNS = { 0, math.rad(8), -math.rad(8) } -- nudges around the spoke

-- First free tower spot on a spoke: each radius on the spoke itself, then
-- turned a few degrees either way (a rune can sit right on the spoke).
local function towerSpot(spokeDir: Vector3, reserved: Reserved): Vector3?
	for _, turn in TOWER_TURNS do
		local dir = CFrame.Angles(0, turn, 0):VectorToWorldSpace(spokeDir)
		for _, r in TOWER_RADII do
			if free(reserved, dir * r, 5) then
				return dir * r
			end
		end
	end
	return nil
end

-- Our own spawn mark. The uploaded decal (a 10-point star) when there is one,
-- else an 8-point star made of two thin black squares.
local function spawnStar(spawnLocation: SpawnLocation)
	local id = AssetIds.textures.spawn_star
	if id and id ~= "" then
		local decal = Instance.new("Decal")
		decal.Name = "SpawnStar"
		decal.Texture = id
		decal.Face = Enum.NormalId.Top
		decal.Parent = spawnLocation
		return
	end
	local top = spawnLocation.CFrame * CFrame.new(0, spawnLocation.Size.Y / 2 + 0.03, 0)
	for _, angle in { 0, math.pi / 4 } do
		local square = Voxel.block({
			name = "SpawnStar",
			size = Vector3.new(5, 0.05, 5),
			cframe = top * CFrame.Angles(0, angle, 0),
			color = PALETTE.black,
			canCollide = false,
			castShadow = false,
			parent = spawnLocation,
		})
		square.CanQuery = false
		square.CanTouch = false
	end
end

local function brick(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3): Part
	return Voxel.block({ name = name, size = size, cframe = cf, color = color, studs = true, parent = parent })
end

-- Low green and blue walls around the plaza, a blue canal inside them and
-- tall green towers between the portals. Pieces that would land on a rune,
-- a meteor spot or a landmark are skipped.
local function classicHub(hub: Instance, frame: CFrame, reserved: Reserved)
	local model = Voxel.model("Classic", hub)
	local colors = { PALETTE.brightGreen, PALETTE.brightBlue }

	-- walls: two segments per side, leaving a walkway in the middle. The
	-- north/south walls own the corners; east/west stop at their inner face so
	-- no two walls overlap (that would z-fight).
	local segment = 0
	for _, side in
		{ Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0) }
	do
		local along = Vector3.new(-side.Z, 0, side.X)
		local reach = if side.X == 0 then PLAZA_HALF + 1 else PLAZA_HALF - 1
		local length = reach - OPENING
		local mid = OPENING + length / 2
		for _, sign in { -1, 1 } do
			segment += 1
			local centre = side * PLAZA_HALF + along * (sign * mid)
			local size = if side.X == 0
				then Vector3.new(length, WALL_HEIGHT, 2)
				else Vector3.new(2, WALL_HEIGHT, length)
			brick(
				model,
				"Wall",
				frame * CFrame.new(centre + Vector3.new(0, 0.4 + WALL_HEIGHT / 2, 0)),
				size,
				colors[segment % 2 + 1]
			)
			table.insert(reserved, { position = centre, radius = length / 2 })
		end
	end

	-- canal: a dark bed under translucent blue "water", bridged at the walkways
	local width = CANAL_OUTER - CANAL_INNER
	local centreLine = (CANAL_INNER + CANAL_OUTER) / 2
	for _, side in
		{ Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0) }
	do
		local along = Vector3.new(-side.Z, 0, side.X)
		-- the north/south strips run into the corners, the east/west ones stop at them
		local reach = if side.X == 0 then CANAL_OUTER else CANAL_INNER
		local span = reach - OPENING
		for _, sign in { -1, 1 } do
			local centre = side * centreLine + along * (sign * (OPENING + span / 2))
			local size = if side.X == 0 then Vector3.new(span, 0, width) else Vector3.new(width, 0, span)
			Voxel.block({
				name = "CanalBed",
				size = size + Vector3.new(0, 0.1, 0),
				cframe = frame * CFrame.new(centre + Vector3.new(0, 0.45, 0)),
				color = Voxel.shade(PALETTE.brightBlue, 0.85),
				parent = model,
			})
			Voxel.block({
				name = "Water",
				size = size + Vector3.new(0, 0.3, 0),
				cframe = frame * CFrame.new(centre + Vector3.new(0, 0.65, 0)),
				color = PALETTE.brightBlue,
				transparency = 0.3,
				castShadow = false,
				parent = model,
			})
		end
	end

	-- towers on the spokes between the eight portals
	for index = 1, #Worlds.list do
		local a = Worlds.list[index].center
		local b = Worlds.list[(index % #Worlds.list) + 1].center
		local spokeDir = (Vector3.new(a.X, 0, a.Z).Unit + Vector3.new(b.X, 0, b.Z).Unit).Unit
		local pos = towerSpot(spokeDir, reserved)
		if pos then
			table.insert(reserved, { position = pos, radius = 5 })
			local tower = Voxel.model("Tower", model)
			local base = frame * CFrame.new(pos)
			brick(tower, "Base", base * CFrame.new(0, 0.6, 0), Vector3.new(8, 1.2, 8), PALETTE.darkStoneGrey)
			-- each tower wears the colour of the world it stands next to
			local accent = Worlds.list[index].theme.accent
			brick(
				tower,
				"Column",
				base * CFrame.new(0, 1.2 + 15, 0),
				Vector3.new(6, 30, 6),
				Voxel.shade(accent, 0.9)
			)
			brick(
				tower,
				"Cap",
				base * CFrame.new(0, 31.2 + 0.6, 0),
				Vector3.new(8, 1.2, 8),
				PALETTE.darkStoneGrey
			)
			local lantern = Voxel.block({
				name = "Lantern",
				size = Vector3.new(3, 3, 3),
				cframe = base * CFrame.new(0, 32.4 + 1.5, 0),
				color = accent,
				material = Enum.Material.Neon,
				castShadow = false,
				parent = tower,
			})
			lantern.CanCollide = false
			brick(
				tower,
				"Roof",
				base * CFrame.new(0, 35.4 + 0.4, 0),
				Vector3.new(4, 0.8, 4),
				PALETTE.darkStoneGrey
			)
		end
	end
end

local function buildHub(folder: Folder, anchors: Anchors, runeRng: Random, nextRune: () -> number)
	local theme = Worlds.HUB_THEME
	local frame = CFrame.new(Worlds.HUB_CENTER)
	local radius = Worlds.HUB_RADIUS
	local hub = Instance.new("Folder")
	hub.Name = Worlds.HUB_ID
	hub:SetAttribute("Zone", Worlds.HUB_ID)
	hub.Parent = folder

	Island.build({
		name = "Island",
		frame = frame,
		radius = radius,
		theme = theme,
		seed = 4646,
		parent = hub,
	})
	local reserved: Reserved = {}
	local function reserve(p: Vector3, r: number)
		table.insert(reserved, { position = p, radius = r })
	end

	-- central plaza (a studded grey baseplate) + the classic yellow spawn
	Island.floor(hub, frame, Vector2.new(PLAZA_HALF * 2, PLAZA_HALF * 2), PALETTE.mediumStoneGrey)
	reserve(Vector3.zero, 22)
	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "HubSpawn"
	spawnLocation.Size = Vector3.new(10, 1, 10)
	spawnLocation.CFrame = frame * CFrame.new(0, 0.9, 0)
	spawnLocation.Anchored = true
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Color = PALETTE.brightYellow
	spawnLocation.Material = Enum.Material.Plastic
	Voxel.studs(spawnLocation)
	spawnStar(spawnLocation)
	spawnLocation.Parent = hub

	-- central pickaxe statue
	local statue = Voxel.model("PickaxeStatue", hub)
	local scf = frame * CFrame.new(0, 0, 10)
	for _, spec in
		{
			{ Vector3.new(6, 2, 6), Vector3.new(0, 1, 0), Color3.fromRGB(96, 92, 110) },
			{ Vector3.new(1.4, 13, 1.4), Vector3.new(0, 8.5, 0), Color3.fromRGB(150, 104, 62) },
			{ Vector3.new(10, 2, 2), Vector3.new(0, 15, 0), Color3.fromRGB(120, 230, 255) },
			{ Vector3.new(2, 2, 2), Vector3.new(-5.6, 14, 0), Color3.fromRGB(120, 230, 255) },
			{ Vector3.new(2, 2, 2), Vector3.new(5.6, 14, 0), Color3.fromRGB(120, 230, 255) },
		}
	do
		Voxel.block({
			name = "Statue",
			size = spec[1],
			cframe = scf * CFrame.new(spec[2]),
			color = spec[3],
			studs = true,
			parent = statue,
		})
	end
	Voxel.billboard(
		statue:GetChildren()[1],
		"PIXEL MINES",
		Color3.fromRGB(255, 220, 80),
		UDim2.fromScale(16, 3),
		Vector3.new(0, 20, 0),
		250
	)

	-- the eight portals, each pointing at its island
	for _, world in Worlds.list do
		local dir = Vector3.new(world.center.X, 0, world.center.Z).Unit
		local pos = dir * HUB_PORTAL_RADIUS
		local cf = frame * CFrame.lookAt(pos, Vector3.zero)
		local requirement = if world.minRebirths > 0 then ` · R{world.minRebirths}+` else ""
		local cost = if world.unlockCost > 0
			then `🪙 {NumberFormat.abbreviate(world.unlockCost)}{requirement}`
			else "FREE"
		local field = Structures.portal(
			hub,
			cf,
			world.id,
			`{world.index}. {string.upper(world.name)}`,
			cost,
			world.theme.accent,
			Worlds.HUB_ID
		)
		table.insert(anchors.portals, field)
		reserve(pos, 14)
	end

	-- landmarks between the portal spokes
	local function spoke(index: number, r: number): (Vector3, CFrame)
		local a = Worlds.list[index].center
		local b = Worlds.list[(index % #Worlds.list) + 1].center
		local dir = (Vector3.new(a.X, 0, a.Z).Unit + Vector3.new(b.X, 0, b.Z).Unit).Unit
		local pos = dir * r
		return pos, frame * CFrame.lookAt(pos, Vector3.new(0, 0, 0.001))
	end

	-- 1: Mythic egg
	local mythic = Eggs.byId.mythic_egg
	if mythic then
		local pos, cf = spoke(1, 60)
		local stand = Structures.eggStand(hub, cf, mythic, Worlds.HUB_ID, 1.1)
		anchors.eggs[mythic.id] = stand.CFrame.Position
		reserve(pos, 12)
	end
	-- 2: leaderboards
	do
		local pos, cf = spoke(2, 58)
		Structures.leaderboard(
			hub,
			cf * CFrame.new(-14, 0, 0),
			"TOP COINS",
			"Coins",
			Color3.fromRGB(255, 205, 50)
		)
		Structures.leaderboard(hub, cf, "TOP REBIRTHS", "Rebirths", Color3.fromRGB(170, 90, 255))
		Structures.leaderboard(
			hub,
			cf * CFrame.new(14, 0, 0),
			"TOP FORGE",
			"Forge",
			Color3.fromRGB(255, 140, 60)
		)
		reserve(pos, 24)
	end
	-- 3: Word Forge
	do
		local pos, cf = spoke(3, 60)
		local anvil = Structures.forge(hub, cf, Worlds.HUB_ID)
		anchors.forge = anvil.CFrame.Position
		reserve(pos, 16)
	end
	-- 4: Rebirth Temple with the five rebirth eggs
	local templeRoof = Vector3.zero
	do
		local pos, cf = spoke(4, 52)
		local templeEggs = {}
		for _, egg in Eggs.list do
			if egg.world == "temple" then
				table.insert(templeEggs, egg)
			end
		end
		table.sort(templeEggs, function(x, y)
			return x.minRebirths < y.minRebirths
		end)
		local result = Structures.temple(hub, cf, templeEggs, Worlds.HUB_ID)
		for id, p in result.eggs do
			anchors.eggs[id] = p
		end
		anchors.altar = result.altar.CFrame.Position
		templeRoof = result.roofTop
		reserve(pos, 28)
	end
	-- 5: Skill shrine
	do
		local pos, cf = spoke(5, 60)
		anchors.shrine = Structures.shrine(hub, cf, Worlds.HUB_ID).CFrame.Position
		reserve(pos, 10)
	end
	-- 6: VIP chest
	do
		local pos, cf = spoke(6, 60)
		anchors.vipChest = Structures.chest(
			hub,
			cf,
			"vip",
			"VIP CHEST",
			Color3.fromRGB(255, 205, 50),
			Worlds.HUB_ID
		).CFrame.Position
		reserve(pos, 8)
	end
	-- 7: codes board
	do
		local pos, cf = spoke(7, 60)
		Structures.codesBoard(hub, cf, Worlds.HUB_ID)
		reserve(pos, 8)
	end
	-- 8: the monument of the 46-letter word
	do
		local pos, cf = spoke(8, 62)
		anchors.monument = Structures.monument(hub, cf, Worlds.HUB_ID)
		Structures.statue(anchors.monument, false)
		reserve(pos, 12)
	end

	-- six hub runes: one on the temple roof (look up!), five around the rim
	local roofIndex = nextRune()
	local roofRune = Structures.rune(hub, CFrame.new(templeRoof), roofIndex, Worlds.HUB_ID)
	table.insert(
		anchors.runes,
		{ index = roofIndex, zone = Worlds.HUB_ID, position = roofRune.CFrame.Position }
	)
	for _, p in runeSpots(radius, Secrets.RUNES_IN_HUB - 1, reserved, runeRng) do
		local index = nextRune()
		local tablet = Structures.rune(
			hub,
			frame * CFrame.new(p) * CFrame.Angles(0, runeRng:NextNumber(0, 6.28), 0),
			index,
			Worlds.HUB_ID
		)
		table.insert(
			anchors.runes,
			{ index = index, zone = Worlds.HUB_ID, position = tablet.CFrame.Position }
		)
	end

	-- meteor landing spots (kept free of decoration)
	local meteorRng = Random.new(4646)
	local tries = 0
	while #anchors.meteorSpots < 12 and tries < 500 do
		tries += 1
		local angle = meteorRng:NextNumber(0, math.pi * 2)
		local r = meteorRng:NextNumber(26, 74)
		local p = Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
		if free(reserved, p, 7) then
			reserve(p, 7)
			table.insert(anchors.meteorSpots, (frame * CFrame.new(p)).Position)
		end
	end

	-- classic brick dressing, added after runes and meteor spots were placed
	-- so their positions stay exactly as before
	classicHub(hub, frame, reserved)

	-- cobble spokes from the plaza to every portal
	local spokes = {}
	for _, world in Worlds.list do
		local dir = Vector3.new(world.center.X, 0, world.center.Z).Unit
		table.insert(spokes, { dir * 30, dir * 76 })
	end
	Landmarks.paths(hub, frame, spokes, reserved, Color3.fromRGB(186, 182, 176), Random.new(4647))

	-- hills behind the towers, between the portals
	local hubDress = Random.new(4648)
	local hillAngles = {}
	for index = 1, #Worlds.list do
		local a = Worlds.list[index].center
		local b = Worlds.list[(index % #Worlds.list) + 1].center
		local dir = (Vector3.new(a.X, 0, a.Z).Unit + Vector3.new(b.X, 0, b.Z).Unit).Unit
		table.insert(hillAngles, math.atan2(dir.Z, dir.X))
	end
	Landmarks.hills("hub", hub, frame, radius, hillAngles, reserved, theme, hubDress)
	Landmarks.cloudRing(hub, frame, radius, 7, theme, hubDress)

	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = hub
	scatter("hub", decor, frame, radius, 36, reserved, Random.new(46), theme)

	anchors.zones[Worlds.HUB_ID] = {
		id = Worlds.HUB_ID,
		center = Worlds.HUB_CENTER,
		radius = radius + 30,
		frame = frame,
		spawn = frame * CFrame.new(0, 4, -8),
	}
end

function WorldBuilder.build(parent: Instance): Anchors
	local folder = Instance.new("Folder")
	folder.Name = "World"

	local anchors: Anchors = {
		zones = {},
		nodes = {},
		fieldCenter = {},
		fieldRadius = FIELD_SPACING * FIELD_SIZE * 0.5,
		eggs = {},
		sellPads = {},
		portals = {},
		forge = Vector3.zero,
		altar = Vector3.zero,
		shrine = Vector3.zero,
		vipChest = Vector3.zero,
		runes = {},
		meteorSpots = {},
		monument = nil :: any,
		folder = folder,
	}

	local runeRng = Random.new(Secrets.RUNE_SEED)
	local runeCounter = 0
	local function nextRune(): number
		runeCounter += 1
		return runeCounter
	end

	buildHub(folder, anchors, runeRng, nextRune)
	for _, world in Worlds.list do
		buildIsland(world, folder, anchors, runeRng, nextRune)
	end
	assert(
		#anchors.runes == Secrets.RUNE_COUNT,
		`expected {Secrets.RUNE_COUNT} runes, built {#anchors.runes}`
	)

	-- pixel clouds drifting between the islands
	local sky = Instance.new("Folder")
	sky.Name = "Sky"
	sky.Parent = folder
	local cloudRng = Random.new(460)
	local clouds = 0
	while clouds < 34 do
		local angle = cloudRng:NextNumber(0, math.pi * 2)
		local r = cloudRng:NextNumber(180, 760)
		local position = Vector3.new(math.cos(angle) * r, cloudRng:NextNumber(-60, 260), math.sin(angle) * r)
		local clear = true
		for _, zone in anchors.zones do
			local flat = Vector3.new(position.X - zone.center.X, 0, position.Z - zone.center.Z)
			if flat.Magnitude < zone.radius + 40 then
				clear = false
				break
			end
		end
		if clear then
			Decor.cloud(sky, position, cloudRng)
			clouds += 1
		end
	end

	-- sea of clouds far below every island
	Landmarks.cloudSea(folder, -150, 1000)

	folder.Parent = parent
	return anchors
end

return WorldBuilder
