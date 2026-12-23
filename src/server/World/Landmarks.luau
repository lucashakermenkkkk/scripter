--!strict
-- Diorama set dressing (docs/DIRECAO_DE_ARTE.md): one big landmark per island
-- on a platform behind the ore field, terraced hills around the rim, a stream
-- that pours off the edge, floating islets, stone paths and clouds.
-- Everything is plain blocks; moving bits use the client animation tags
-- (Spin, Bob, Wheel).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Worlds = require(ReplicatedStorage.Shared.Config.Worlds)
local Voxel = require(ReplicatedStorage.Shared.Models.Voxel)
local Decor = require(script.Parent.Decor)
local Island = require(script.Parent.Island)

type Theme = Worlds.WorldTheme
export type Reserved = { { position: Vector3, radius: number } }

local Landmarks = {}

local rgb = Color3.fromRGB
local WHITE = rgb(244, 242, 236)
local MARBLE = rgb(232, 228, 216)
local GOLD = rgb(255, 204, 60)
local STONE = rgb(150, 144, 138)
local WOOD = rgb(122, 84, 52)
local INK = rgb(30, 28, 40)
local CLOUD = rgb(236, 242, 255)

local function free(reserved: Reserved, p: Vector3, r: number): boolean
	for _, entry in reserved do
		local dx, dz = p.X - entry.position.X, p.Z - entry.position.Z
		if dx * dx + dz * dz < (r + entry.radius) ^ 2 then
			return false
		end
	end
	return true
end
Landmarks.free = free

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
		name = "Piece",
		size = size,
		cframe = cf * CFrame.new(offset),
		color = color,
		material = material,
		studs = material == nil,
		canCollide = if collide == nil then true else collide,
		parent = parent,
	})
end

local function glow(parent: Instance, cf: CFrame, size: Vector3, offset: Vector3, color: Color3): Part
	local part = blk(parent, cf, size, offset, color, Enum.Material.Neon, false)
	part.CastShadow = false
	part.CanQuery = false
	return part
end

-- ── landmarks ───────────────────────────────────────────────────────────

local function windmill(m: Model, cf: CFrame, _theme: Theme, _rng: Random)
	blk(m, cf, Vector3.new(9, 3, 9), Vector3.new(0, 1.5, 0), STONE)
	blk(m, cf, Vector3.new(7, 10, 7), Vector3.new(0, 8, 0), WHITE)
	blk(m, cf, Vector3.new(6, 6, 6), Vector3.new(0, 16, 0), WHITE)
	local red = rgb(206, 62, 52)
	blk(m, cf, Vector3.new(7.4, 2, 7.4), Vector3.new(0, 20, 0), red)
	blk(m, cf, Vector3.new(5, 2, 5), Vector3.new(0, 22, 0), red)
	blk(m, cf, Vector3.new(2.6, 1.6, 2.6), Vector3.new(0, 23.8, 0), red)
	blk(m, cf, Vector3.new(2.4, 3.6, 0.2), Vector3.new(0, 4.8, -3.6), WOOD, Enum.Material.SmoothPlastic)
	blk(
		m,
		cf,
		Vector3.new(1.6, 1.6, 0.2),
		Vector3.new(0, 10, -3.6),
		rgb(110, 190, 255),
		Enum.Material.SmoothPlastic
	)

	local blades = Voxel.model("Blades", m)
	local hubCf = cf * CFrame.new(0, 16, -3.8)
	local hub =
		blk(blades, hubCf, Vector3.new(1.6, 1.6, 1.6), Vector3.zero, WOOD, Enum.Material.SmoothPlastic, false)
	for k = 0, 3 do
		local spin = hubCf * CFrame.Angles(0, 0, k * math.pi / 2)
		blk(
			blades,
			spin,
			Vector3.new(1, 9, 0.4),
			Vector3.new(0, 5.3, -0.3),
			WOOD,
			Enum.Material.SmoothPlastic,
			false
		)
		blk(
			blades,
			spin,
			Vector3.new(2.4, 6.4, 0.2),
			Vector3.new(1.75, 6.2, -0.3),
			WHITE,
			Enum.Material.SmoothPlastic,
			false
		)
	end
	blades.PrimaryPart = hub
	hub:SetAttribute("WheelSpeed", 0.7)
	hub:AddTag("Wheel")
end

local function rockArch(m: Model, cf: CFrame, theme: Theme, rng: Random)
	local bands =
		{ theme.ground, Voxel.shade(theme.accent, 0.8), theme.groundSide, Voxel.shade(theme.ground, 0.85) }
	for _, x in { -7, 7 } do
		local y = 0
		for i = 1, 4 do
			local h = 4.5
			local w = 6 - (i - 1) * 0.4 + rng:NextNumber(-0.2, 0.2)
			blk(m, cf, Vector3.new(w, h, 5), Vector3.new(x, y + h / 2, 0), bands[i])
			y += h
		end
	end
	blk(m, cf, Vector3.new(20, 4, 5.4), Vector3.new(0, 20, 0), bands[1])
	blk(m, cf, Vector3.new(16, 2.5, 4.8), Vector3.new(0, 23.25, 0), bands[2])
	blk(m, cf, Vector3.new(9, 2, 4.2), Vector3.new(-1.5, 25.5, 0), bands[3])
	-- a hanging lantern under the span
	blk(m, cf, Vector3.new(0.3, 3, 0.3), Vector3.new(0, 16.5, 0), INK, Enum.Material.SmoothPlastic, false)
	local lamp = glow(m, cf, Vector3.new(1.4, 1.4, 1.4), Vector3.new(0, 14.3, 0), rgb(255, 190, 90))
	Voxel.light(lamp, rgb(255, 190, 90), 16, 1.2)
end

local function lighthouse(m: Model, cf: CFrame, theme: Theme, _rng: Random)
	blk(m, cf, Vector3.new(10, 2, 10), Vector3.new(0, 1, 0), STONE)
	local widths = { 8, 7, 6, 5 }
	for i, w in widths do
		blk(
			m,
			cf,
			Vector3.new(w, 4, w),
			Vector3.new(0, 2 + (i - 1) * 4 + 2, 0),
			if i % 2 == 1 then WHITE else theme.accent
		)
	end
	local glass =
		blk(m, cf, Vector3.new(4.6, 3, 4.6), Vector3.new(0, 19.5, 0), rgb(200, 235, 255), Enum.Material.Glass)
	glass.Transparency = 0.35
	local core = glow(m, cf, Vector3.new(2, 2, 2), Vector3.new(0, 19.5, 0), rgb(255, 250, 220))
	Voxel.light(core, rgb(255, 250, 220), 24, 1.4)
	blk(m, cf, Vector3.new(5.6, 1, 5.6), Vector3.new(0, 21.5, 0), theme.accent)
	blk(m, cf, Vector3.new(2, 1.4, 2), Vector3.new(0, 22.7, 0), theme.accent)
	local beam = glow(m, cf, Vector3.new(0.6, 0.6, 30), Vector3.new(0, 19.5, 0), rgb(255, 250, 220))
	beam.Name = "Beam"
	beam.Transparency = 0.55
	beam:AddTag("Spin")
end

local function volcano(m: Model, cf: CFrame, theme: Theme, rng: Random)
	local widths = { 20, 16, 12.5, 9, 6 }
	local y = 0
	local lava = theme.accent
	for i, w in widths do
		local h = if i == #widths then 2.5 else 3
		blk(
			m,
			cf,
			Vector3.new(w, h, w),
			Vector3.new(0, y + h / 2, 0),
			Voxel.shade(theme.ground, if i % 2 == 0 then 0.78 else 0.95)
		)
		-- lava running down the front of every tier
		local x = rng:NextNumber(-1.2, 1.2)
		glow(m, cf, Vector3.new(1.6, h, 0.3), Vector3.new(x, y + h / 2, -w / 2 - 0.15), lava)
		y += h
	end
	local crater = glow(m, cf, Vector3.new(4, 0.4, 4), Vector3.new(0, y + 0.2, 0), lava)
	Voxel.light(crater, lava, 30, 2)
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 9
	fire.Color = lava
	fire.SecondaryColor = rgb(255, 220, 80)
	fire.Parent = crater
	local smoke = Instance.new("Smoke")
	smoke.Color = rgb(70, 60, 60)
	smoke.Opacity = 0.18
	smoke.RiseVelocity = 7
	smoke.Size = 8
	smoke.Parent = crater
end

local function observatory(m: Model, cf: CFrame, theme: Theme, _rng: Random)
	local shell = rgb(206, 200, 236)
	blk(m, cf, Vector3.new(14, 2, 14), Vector3.new(0, 1, 0), Voxel.shade(theme.groundSide, 1.2))
	blk(m, cf, Vector3.new(10, 6, 10), Vector3.new(0, 5, 0), shell)
	blk(m, cf, Vector3.new(9, 2, 9), Vector3.new(0, 9, 0), WHITE)
	blk(m, cf, Vector3.new(7, 2, 7), Vector3.new(0, 11, 0), WHITE)
	blk(m, cf, Vector3.new(4.6, 1.6, 4.6), Vector3.new(0, 12.8, 0), WHITE)
	glow(m, cf, Vector3.new(4, 0.6, 0.2), Vector3.new(0, 4, -5.1), theme.accent)
	Voxel.block({
		name = "Telescope",
		size = Vector3.new(1.6, 1.6, 9),
		cframe = cf * CFrame.new(0, 11.5, -4) * CFrame.Angles(math.rad(35), 0, 0),
		color = INK,
		parent = m,
	})
	local planet = blk(m, cf, Vector3.new(5, 5, 5), Vector3.new(0, 24, 0), rgb(255, 130, 190), nil, false)
	planet:AddTag("Spin")
	local ring = glow(m, cf, Vector3.new(9.5, 0.3, 9.5), Vector3.new(0, 24, 0), theme.accent)
	ring.CFrame = ring.CFrame * CFrame.Angles(0.35, 0, 0.2)
	ring.Transparency = 0.3
	local moon = glow(m, cf, Vector3.new(1.6, 1.6, 1.6), Vector3.new(7, 19, 0), rgb(255, 240, 200))
	moon:AddTag("Bob")
end

local function crystalSpire(m: Model, cf: CFrame, theme: Theme, rng: Random)
	local tints = { rgb(140, 220, 255), rgb(255, 170, 230), theme.accent }
	blk(m, cf, Vector3.new(12, 2, 12), Vector3.new(0, 1, 0), Voxel.shade(theme.groundSide, 1.1))
	Voxel.block({
		name = "Spire",
		size = Vector3.new(4, 20, 4),
		cframe = cf * CFrame.new(0, 11.5, 0) * CFrame.Angles(0, math.rad(45), 0),
		color = tints[1],
		material = Enum.Material.Glass,
		transparency = 0.15,
		parent = m,
	})
	local core = glow(m, cf, Vector3.new(1.6, 16, 1.6), Vector3.new(0, 11, 0), rgb(200, 250, 255))
	Voxel.light(core, rgb(160, 230, 255), 28, 1.6)
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		local h = rng:NextNumber(6, 11)
		Voxel.block({
			name = "Shard",
			size = Vector3.new(2, h, 2),
			cframe = cf
				* CFrame.new(math.cos(a) * 4.2, 2 + h * 0.4, math.sin(a) * 4.2)
				* CFrame.Angles(0, -a, math.rad(rng:NextNumber(18, 30))),
			color = tints[(i % #tints) + 1],
			material = Enum.Material.Glass,
			transparency = 0.15,
			parent = m,
		})
	end
	for i = 1, 3 do
		local shard = glow(
			m,
			cf,
			Vector3.new(1.2, 2.4, 1.2),
			Vector3.new((i - 2) * 5, 24 + i, (i % 2) * 2 - 1),
			tints[i]
		)
		shard:AddTag("Bob")
	end
end

local function goldenGate(m: Model, cf: CFrame, _theme: Theme, _rng: Random)
	for _, x in { -8, 8 } do
		blk(m, cf, Vector3.new(5, 1.4, 5), Vector3.new(x, 0.7, 0), MARBLE)
		blk(m, cf, Vector3.new(3.4, 16, 3.4), Vector3.new(x, 1.4 + 8, 0), WHITE)
		blk(m, cf, Vector3.new(5.4, 1.4, 5.4), Vector3.new(x, 18.1, 0), MARBLE)
	end
	blk(m, cf, Vector3.new(22, 2.4, 5.6), Vector3.new(0, 20, 0), MARBLE)
	blk(m, cf, Vector3.new(18, 1.6, 5), Vector3.new(0, 22, 0), WHITE)
	blk(m, cf, Vector3.new(12, 1.6, 4.6), Vector3.new(0, 23.6, 0), MARBLE)
	blk(m, cf, Vector3.new(6, 1.4, 4.2), Vector3.new(0, 25.1, 0), GOLD)
	glow(m, cf, Vector3.new(22.2, 0.4, 0.2), Vector3.new(0, 19, -2.9), GOLD)
	local orb = Voxel.block({
		name = "Orb",
		size = Vector3.new(3.4, 3.4, 3.4),
		cframe = cf * CFrame.new(0, 11, 0),
		color = GOLD,
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		canCollide = false,
		castShadow = false,
		parent = m,
	})
	orb:AddTag("Bob")
	Voxel.light(orb, GOLD, 24, 1.6)
end

local function shatteredCube(m: Model, cf: CFrame, _theme: Theme, rng: Random)
	blk(m, cf, Vector3.new(8, 1, 8), Vector3.new(0, 0.5, 0), rgb(12, 12, 16), Enum.Material.SmoothPlastic)
	local core = Voxel.block({
		name = "Core",
		size = Vector3.new(3, 3, 3),
		cframe = cf * CFrame.new(0, 13, 0),
		color = WHITE,
		material = Enum.Material.Neon,
		canCollide = false,
		castShadow = false,
		parent = m,
	})
	core:AddTag("Spin")
	Voxel.light(core, rgb(220, 220, 255), 26, 1.5)
	local n = 0
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				n += 1
				local spread = rng:NextNumber(4.6, 6)
				local cube = Voxel.block({
					name = "Shard",
					size = Vector3.new(3.6, 3.6, 3.6),
					cframe = cf * CFrame.new(sx * spread, 13 + sy * spread, sz * spread) * CFrame.Angles(
						rng:NextNumber(-0.4, 0.4),
						rng:NextNumber(0, 1.5),
						rng:NextNumber(-0.4, 0.4)
					),
					color = if n % 3 == 0 then rgb(255, 0, 90) else rgb(14, 14, 20),
					material = if n % 3 == 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic,
					canCollide = false,
					castShadow = false,
					parent = m,
				})
				cube:AddTag(if n % 2 == 0 then "Spin" else "Bob")
			end
		end
	end
end

local LANDMARKS: { [string]: (Model, CFrame, Theme, Random) -> () } = {
	meadow = windmill,
	canyon = rockArch,
	frost = lighthouse,
	magma = volcano,
	cosmic = observatory,
	crystal = crystalSpire,
	olympus = goldenGate,
	apeiron = shatteredCube,
}

local LANDMARK_SCALE = 2
local PLATFORM_Z = 138 -- behind the ore field, just outside every rune spot
local PLATFORM_HALF = 26

-- Grows everything in `m` around `pivot` (lights and fires included).
local function scaleAround(m: Model, pivot: CFrame, k: number)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(d.CFrame)
			d.Size *= k
			d.CFrame = pivot * (rel + rel.Position * (k - 1))
		elseif d:IsA("PointLight") then
			d.Range = math.min(d.Range * k, 60)
		elseif d:IsA("Fire") then
			d.Size = math.min(d.Size * k, 30)
		elseif d:IsA("Smoke") then
			d.Size *= k
		end
	end
end

-- The island's landmark at double scale on its own rocky platform behind the
-- ore field: it closes the view for a player arriving at the front.
function Landmarks.landmark(
	biome: string,
	parent: Instance,
	frame: CFrame,
	reserved: Reserved,
	theme: Theme,
	rng: Random
)
	local build = LANDMARKS[biome]
	if not build then
		return
	end
	local at = Vector3.new(0, 0, PLATFORM_Z)
	local cf = frame * CFrame.new(at) -- front (-Z) already faces the field
	local base = Voxel.model("LandmarkPlatform", parent)
	local w = PLATFORM_HALF * 2
	blk(base, cf, Vector3.new(w, 9.3, w), Vector3.new(0, 1.2 - 4.65, 0), Voxel.shade(theme.ground, 0.9))
	blk(base, cf, Vector3.new(w - 7, 1.2, w - 7), Vector3.new(0, 1.8, 0), Voxel.shade(theme.ground, 1.06))
	-- tapering rock under the platform
	local y = -8.1
	for i, h in { 7, 9, 11, 8 } do
		local rw = w * (1 - i * 0.19)
		local rock = blk(
			base,
			cf,
			Vector3.new(rw, h, rw),
			Vector3.new(0, y - h / 2, 0),
			if i == 1 then theme.groundSide else Voxel.shade(theme.underside, 1.1 - i * 0.05),
			Enum.Material.SmoothPlastic
		)
		rock.CastShadow = false
		y -= h
	end
	local top = cf * CFrame.new(0, 2.4, 0)
	local m = Voxel.model("Landmark", parent)
	build(m, top, theme, rng)
	scaleAround(m, top, LANDMARK_SCALE)
	-- keep decoration off the platform's front edge
	for x = -24, 24, 12 do
		table.insert(reserved, { position = Vector3.new(x, 0, PLATFORM_Z - PLATFORM_HALF), radius = 8 })
	end
end

-- ── stepped hills ───────────────────────────────────────────────────────

-- Terraced hills around the rim, outside the playable layout: every step is a
-- soil block under a wider grass cap (jumpable), a prop on the summit and
-- rock underneath. `angles` are island-local radians (+X towards +Z). A hill
-- that would touch a rune or a building slides outwards, then gives up.
function Landmarks.hills(
	biome: string,
	parent: Instance,
	frame: CFrame,
	radius: number,
	angles: { number },
	reserved: Reserved,
	theme: Theme,
	rng: Random
): number
	local folder = Instance.new("Folder")
	folder.Name = "Hills"
	folder.Parent = parent
	local built = 0
	for _, angle in angles do
		local half = rng:NextNumber(11, 16)
		local steps = rng:NextInteger(2, 5)
		local first = radius * 0.86 + half + rng:NextNumber(1, 4)
		local spot: Vector3? = nil
		for push = 0, 12, 4 do
			local r = first + push
			local p = Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
			if free(reserved, p, half * 1.2) then
				spot = p
				break
			end
		end
		if not spot then
			continue
		end
		table.insert(reserved, { position = spot, radius = half * 1.2 })
		local m = Voxel.model("Hill", folder)
		local cf = frame * CFrame.new(spot) * CFrame.Angles(0, rng:NextNumber(0.15, 1.4), 0)
		local w = half * 2
		local deep = rng:NextNumber(0.68, 1) -- oval footprints, not square pyramids
		-- root: soil and rock below the island top
		local root = rng:NextInteger(9, 12) + 0.4 -- never level with the island's whole-stud rock
		blk(
			m,
			cf,
			Vector3.new(w * 0.94, root, w * deep * 0.94),
			Vector3.new(0, -root / 2 - 0.1, 0),
			theme.groundSide,
			Enum.Material.SmoothPlastic
		)
		blk(
			m,
			cf,
			Vector3.new(w * 0.62, 11, w * deep * 0.62),
			Vector3.new(0, -root - 5.6, 0),
			theme.underside,
			Enum.Material.SmoothPlastic
		)
		local y = 0
		local offset = Vector3.zero
		for i = 1, steps do
			local h = rng:NextNumber(4, 6.2)
			blk(
				m,
				cf,
				Vector3.new(w - 1.4, h - 1.1, w * deep - 1.4),
				offset + Vector3.new(0, y + (h - 1.1) / 2, 0),
				Voxel.shade(theme.groundSide, 1 + i * 0.06),
				Enum.Material.SmoothPlastic
			)
			blk(
				m,
				cf,
				Vector3.new(w, 1.1, w * deep),
				offset + Vector3.new(0, y + h - 0.55, 0),
				Voxel.shade(theme.ground, if i % 2 == 0 then 1.08 else 0.96)
			)
			y += h
			if i < steps then
				-- terraces lean to one side, so no two hills share a silhouette
				local next_ = w * rng:NextNumber(0.62, 0.8)
				local slack = (w - next_) * 0.42
				offset += Vector3.new(rng:NextNumber(-slack, slack), 0, rng:NextNumber(-slack, slack) * deep)
				w = next_
			end
		end
		if w * deep > 9 then
			Decor.place(biome, m, cf * CFrame.new(offset.X, y, offset.Z), rng, theme)
		else
			Decor.companion(biome, m, cf * CFrame.new(offset.X, y, offset.Z), rng, theme)
		end
		built += 1
	end
	return built
end

-- ── waterfall ───────────────────────────────────────────────────────────

local FALL_LOOK: { [string]: { material: Enum.Material, transparency: number, mist: boolean, light: boolean } } =
	{
		water = { material = Enum.Material.SmoothPlastic, transparency = 0.25, mist = true, light = false },
		sand = { material = Enum.Material.SmoothPlastic, transparency = 0, mist = true, light = false },
		ice = { material = Enum.Material.Ice, transparency = 0.15, mist = false, light = false },
		lava = { material = Enum.Material.Neon, transparency = 0, mist = true, light = true },
		stardust = { material = Enum.Material.Neon, transparency = 0.3, mist = true, light = true },
		crystal = { material = Enum.Material.Neon, transparency = 0.35, mist = true, light = true },
		cloud = { material = Enum.Material.SmoothPlastic, transparency = 0.1, mist = true, light = false },
		void = { material = Enum.Material.Neon, transparency = 0.5, mist = false, light = false },
	}

local STREAM = 24 -- stream length from the rim inward
local POND = 10
local FALL_HEIGHT = 64

local function mist(parent: BasePart, color: Color3, rate: number, speed: NumberRange, size: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.3
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(1.5, 2.6)
	emitter.Speed = speed
	emitter.SpreadAngle = Vector2.new(40, 40)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.5),
		NumberSequenceKeypoint.new(1, size),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = parent
end

-- A stream with stone banks running from a small pond to the rim, then
-- pouring off the edge. Returns the angle used (or nil when no rim fit).
function Landmarks.waterfall(
	parent: Instance,
	frame: CFrame,
	radius: number,
	seed: number,
	reserved: Reserved,
	theme: Theme
): number?
	local look = FALL_LOOK[theme.fallKind] or FALL_LOOK.water
	local bank = Voxel.shade(STONE, 0.95)
	for _, angle in { 0.25, -0.3, math.pi - 0.25, math.pi + 0.3, 0.75, math.pi - 0.75, 1.2, math.pi - 1.2 } do
		local cell, n = Island.rimCell(radius, seed, angle)
		local face = cell + n * (Island.CELL / 2)
		local across = Vector3.new(n.Z, 0, -n.X) -- right-handed: across x up = n
		local ok = true
		for d = 0, STREAM + POND, 4 do
			if not free(reserved, face - n * d, if d > STREAM then 7 else 4) then
				ok = false
				break
			end
		end
		if not ok then
			continue
		end
		for d = 0, STREAM + POND, 4 do
			table.insert(reserved, { position = face - n * d, radius = if d > STREAM then 7 else 4 })
		end
		local m = Voxel.model("Waterfall", parent)
		local base = frame * CFrame.fromMatrix(face, across, Vector3.yAxis, n)
		-- in `base`, local -Z points inward (away from the void)
		local function piece(
			size: Vector3,
			offset: Vector3,
			color: Color3,
			material: Enum.Material?,
			t: number?
		): Part
			local part = Voxel.block({
				name = "Water",
				size = size,
				cframe = base * CFrame.new(offset),
				color = color,
				material = material,
				transparency = t,
				canCollide = false,
				castShadow = false,
				parent = m,
			})
			part.CanQuery = false
			return part
		end
		piece(
			Vector3.new(5, 0.2, STREAM),
			Vector3.new(0, 0.12, -STREAM / 2),
			theme.fall,
			look.material,
			look.transparency
		)
		local pond = piece(
			Vector3.new(POND, 0.2, POND),
			Vector3.new(0, 0.12, -STREAM - POND / 2),
			theme.fall,
			look.material,
			look.transparency
		)
		-- stone banks: along the stream, then around the pond (stream gap left open)
		for _, side in { -1, 1 } do
			blk(
				m,
				base,
				Vector3.new(1.2, 0.7, STREAM - 1.2),
				Vector3.new(side * 3.1, 0.35, -(STREAM - 1.2) / 2),
				bank
			)
			blk(m, base, Vector3.new(3.7, 0.7, 1.2), Vector3.new(side * 4.35, 0.35, -STREAM + 0.6), bank)
			blk(
				m,
				base,
				Vector3.new(1.2, 0.7, POND),
				Vector3.new(side * (POND / 2 + 0.6), 0.35, -STREAM - POND / 2),
				bank
			)
		end
		blk(m, base, Vector3.new(POND + 2.4, 0.7, 1.2), Vector3.new(0, 0.35, -STREAM - POND - 0.6), bank)
		local fall = piece(
			Vector3.new(5, FALL_HEIGHT, 1.2),
			Vector3.new(0, 0.22 - FALL_HEIGHT / 2, 0.6),
			theme.fall,
			look.material,
			look.transparency
		)
		if look.mist then
			local bottom =
				piece(Vector3.new(6, 1, 6), Vector3.new(0, -FALL_HEIGHT + 2, 1.5), theme.fall, nil, 1)
			mist(bottom, Color3.new(1, 1, 1):Lerp(theme.fall, 0.3), 5, NumberRange.new(2, 5), 9)
			mist(fall, Color3.new(1, 1, 1):Lerp(theme.fall, 0.5), 4, NumberRange.new(0.5, 1.5), 3)
		end
		if look.light then
			Voxel.light(pond, theme.fall, 18, 1.2)
		end
		return angle
	end
	return nil
end

-- ── floating islets ─────────────────────────────────────────────────────

function Landmarks.islets(
	biome: string,
	parent: Instance,
	frame: CFrame,
	radius: number,
	theme: Theme,
	rng: Random,
	avoid: { number }
)
	local folder = Instance.new("Folder")
	folder.Name = "Islets"
	folder.Parent = parent
	local placed = 0
	local start = rng:NextNumber(0, math.pi * 2)
	for k = 0, 5 do
		if placed >= 3 then
			break
		end
		local angle = start + k * math.pi / 3
		local gap = math.pi
		for _, other in avoid do
			gap = math.min(gap, math.abs(math.atan2(math.sin(angle - other), math.cos(angle - other))))
		end
		-- keep the front (stations, arrival) clear of islets
		local front = math.abs(math.atan2(math.sin(angle + math.pi / 2), math.cos(angle + math.pi / 2)))
		if gap < 0.45 or front < 0.9 then
			continue
		end
		local r = radius + rng:NextNumber(42, 58)
		local local_ = Vector3.new(math.cos(angle) * r, rng:NextNumber(-16, 10), math.sin(angle) * r)
		local m = Voxel.model("Islet", folder)
		local cf = frame * CFrame.new(local_) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		local s = rng:NextNumber(12, 16)
		blk(m, cf, Vector3.new(s, 2, s), Vector3.new(0, -1, 0), theme.ground)
		blk(
			m,
			cf,
			Vector3.new(s, 3, s),
			Vector3.new(0, -3.5, 0),
			theme.groundSide,
			Enum.Material.SmoothPlastic
		)
		blk(
			m,
			cf,
			Vector3.new(s * 0.7, 5, s * 0.7),
			Vector3.new(0, -7.5, 0),
			theme.underside,
			Enum.Material.SmoothPlastic
		)
		blk(
			m,
			cf,
			Vector3.new(s * 0.4, 4, s * 0.4),
			Vector3.new(0, -12, 0),
			Voxel.shade(theme.underside, 0.85),
			Enum.Material.SmoothPlastic
		)
		Decor.place(biome, m, cf, rng, theme)
		placed += 1
	end
end

-- ── stone paths ─────────────────────────────────────────────────────────

local TILE = 3.2

-- Rasterises the segments onto an axis-aligned grid in the island's frame
-- (so crossings share cells and never overlap), drops cells inside reserved
-- spots and lays one cobble per cell. Every cell is then reserved.
function Landmarks.paths(
	parent: Instance,
	frame: CFrame,
	segments: { { Vector3 } },
	reserved: Reserved,
	color: Color3,
	rng: Random
)
	local m = Voxel.model("Paths", parent)
	local cells: { [number]: Vector3 } = {}
	local order: { number } = {}
	for _, seg in segments do
		local a, b = seg[1], seg[2]
		local length = (b - a).Magnitude
		for t = 0, length, 1 do
			local p = a + (b - a) * (t / math.max(length, 1e-3))
			for _, w in { -1.6, 1.6 } do
				local side = Vector3.new(-(b - a).Unit.Z, 0, (b - a).Unit.X) * w
				local q = p + side
				local ci, cj = math.floor(q.X / TILE + 0.5), math.floor(q.Z / TILE + 0.5)
				local key = (ci + 512) * 2048 + (cj + 512)
				if not cells[key] then
					cells[key] = Vector3.new(ci * TILE, 0, cj * TILE)
					table.insert(order, key)
				end
			end
		end
	end
	local kept = {}
	for _, key in order do
		local c = cells[key]
		local blocked = false
		for _, entry in reserved do
			local dx, dz = c.X - entry.position.X, c.Z - entry.position.Z
			if dx * dx + dz * dz < (entry.radius * 0.7 + 1.6) ^ 2 then
				blocked = true
				break
			end
		end
		if not blocked then
			table.insert(kept, c)
		end
	end
	for _, c in kept do
		local w = rng:NextNumber(2.5, 2.95)
		local d = rng:NextNumber(2.5, 2.95)
		local tile = Voxel.block({
			name = "Cobble",
			size = Vector3.new(w, 0.25, d),
			cframe = frame * CFrame.new(c.X, 0.125, c.Z),
			color = Voxel.shade(color, rng:NextNumber(0.9, 1.08)),
			castShadow = false,
			parent = m,
		})
		tile.CanCollide = false
		table.insert(reserved, { position = c, radius = 1.8 })
	end
	return #kept
end

-- A lamp post on the path side (only when the spot is free).
function Landmarks.lamp(
	parent: Instance,
	frame: CFrame,
	p: Vector3,
	reserved: Reserved,
	theme: Theme,
	light: boolean
)
	if not free(reserved, p, 1.5) then
		return
	end
	table.insert(reserved, { position = p, radius = 1.5 })
	local m = Voxel.model("PathLamp", parent)
	local cf = frame * CFrame.new(p)
	blk(m, cf, Vector3.new(1.4, 0.6, 1.4), Vector3.new(0, 0.3, 0), INK, Enum.Material.SmoothPlastic)
	blk(m, cf, Vector3.new(0.5, 6, 0.5), Vector3.new(0, 3.6, 0), INK, Enum.Material.SmoothPlastic)
	local bulb = glow(m, cf, Vector3.new(1.3, 1.3, 1.3), Vector3.new(0, 7.25, 0), theme.accent)
	blk(m, cf, Vector3.new(1.8, 0.4, 1.8), Vector3.new(0, 8.1, 0), INK, Enum.Material.SmoothPlastic)
	if light then
		Voxel.light(bulb, theme.accent, 14, 1)
	end
end

-- Corner posts with glowing caps around an ore field.
function Landmarks.fieldPosts(
	parent: Instance,
	frame: CFrame,
	center: Vector3,
	half: number,
	reserved: Reserved,
	theme: Theme
)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = center + Vector3.new(sx * (half + 1.6), 0, sz * (half + 1.6))
			if free(reserved, p, 1.5) then
				table.insert(reserved, { position = p, radius = 1.5 })
				local m = Voxel.model("FieldPost", parent)
				local cf = frame * CFrame.new(p)
				blk(
					m,
					cf,
					Vector3.new(1.6, 5, 1.6),
					Vector3.new(0, 2.5, 0),
					Voxel.shade(theme.groundSide, 0.8)
				)
				glow(m, cf, Vector3.new(1.6, 1.6, 1.6), Vector3.new(0, 5.8, 0), theme.accent)
			end
		end
	end
end

-- ── clouds ──────────────────────────────────────────────────────────────

-- A chunky core with a lobe on each side and one on top. One tone per cloud colour, so
-- overlapping banks never flicker.
local function cloudBank(parent: Instance, cf: CFrame, w: number, d: number, color: Color3)
	local m = Voxel.model("CloudBank", parent)
	for _, spec in
		{
			{ Vector3.new(w * 0.6, w * 0.26, d), Vector3.zero },
			{ Vector3.new(w * 0.4, w * 0.17, d * 0.72), Vector3.new(-w * 0.4, -w * 0.03, d * 0.06) },
			{ Vector3.new(w * 0.36, w * 0.14, d * 0.62), Vector3.new(w * 0.42, -w * 0.04, -d * 0.08) },
			{ Vector3.new(w * 0.34, w * 0.14, d * 0.6), Vector3.new(-w * 0.07, w * 0.19, d * 0.05) },
		}
	do
		local part = Voxel.block({
			name = "Puff",
			size = spec[1],
			cframe = cf * CFrame.new(spec[2]),
			color = color,
			transparency = 0.1,
			canCollide = false,
			castShadow = false,
			parent = m,
		})
		part.CanQuery = false
		part.CanTouch = false
	end
end

-- Clouds hugging a zone just below its rim, tinted by its sky.
function Landmarks.cloudRing(
	parent: Instance,
	frame: CFrame,
	radius: number,
	count: number,
	theme: Theme,
	rng: Random
)
	local folder = Instance.new("Folder")
	folder.Name = "CloudRing"
	folder.Parent = parent
	local color = CLOUD:Lerp(theme.fog, 0.3)
	for k = 1, count do
		local angle = (k + rng:NextNumber(-0.25, 0.25)) / count * math.pi * 2
		local w = rng:NextNumber(38, 62)
		local r = radius + 62 + w / 2 + rng:NextNumber(0, 16)
		local cf = frame
			* CFrame.new(math.cos(angle) * r, rng:NextNumber(-34, -14), math.sin(angle) * r)
			* CFrame.Angles(0, -angle + math.pi / 2 + rng:NextNumber(-0.3, 0.3), 0)
		cloudBank(folder, cf, w, w * rng:NextNumber(0.5, 0.7), color)
	end
end

-- Big cloud banks far below every island, so the gaps between islands read
-- as sky instead of an empty void.
function Landmarks.cloudSea(parent: Instance, y: number, reach: number)
	local folder = Instance.new("Folder")
	folder.Name = "CloudSea"
	folder.Parent = parent
	local rng = Random.new(4600)
	for _ = 1, 72 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local r = math.sqrt(rng:NextNumber(0, 1)) * reach
		local cf = CFrame.new(math.cos(angle) * r, y + rng:NextNumber(-12, 12), math.sin(angle) * r)
			* CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		local w = rng:NextNumber(50, 90)
		cloudBank(folder, cf, w, w * rng:NextNumber(0.5, 0.8), CLOUD)
	end
end

return Landmarks
