--!strict
-- Full-screen reveal used by egg hatching and fusion:
--   1) the egg drops in, wobbles in three rounds that get stronger, and
--      cracks a little more after each round (chips fly off)
--   2) it swells and bursts into shell fragments with a white flash
--   3) the pets spin in on cards with light rays, twinkling sparkles and
--      their Greek rarity level and chance
-- Every beat calls Reveal.onSound (AudioController). A click skips ahead.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local Rarities = require(Shared.Config.Rarities)
local Formulas = require(Shared.Util.Formulas)
local Kit = require(script.Parent.Kit)
local Icons = require(script.Parent.Icons)
local Windows = require(script.Parent.Windows)

local C = Kit.Colors

local Reveal = {}

export type Entry = { petId: string, tier: number, level: number, chance: number?, size: number? }

local gui: ScreenGui? = nil
local busy = false

-- (soundKey, volume, pitch): set by AudioController.
Reveal.onSound = nil :: ((key: string, volume: number?, pitch: number?) -> ())?

local function sound(key: string, volume: number?, pitch: number?)
	if Reveal.onSound then
		Reveal.onSound(key, volume, pitch)
	end
end

local function getGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local created = Kit.new("ScreenGui", {
		Name = "Reveal",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 30,
		-- a card's content must draw above the card itself (scripts default to Global)
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	gui = created
	return created
end

function Reveal.busy(): boolean
	return busy
end

local function tween(
	instance: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?
): Tween
	local t = TweenService:Create(
		instance,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

-- Little squares flying out from `center` (shell chips and fragments).
local function burst(
	parent: Instance,
	center: UDim2,
	colors: { Color3 },
	count: number,
	reach: number,
	size: number
)
	for i = 1, count do
		local angle = (i / count) * math.pi * 2 + math.random() * 0.6
		local distance = reach * (0.6 + math.random() * 0.6)
		local side = size * (0.6 + math.random() * 0.8)
		local piece = Kit.new("Frame", {
			Size = UDim2.fromOffset(side, side),
			Position = center,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = colors[(i % #colors) + 1],
			BorderSizePixel = 0,
			Rotation = math.random(0, 90),
			ZIndex = 6,
			Parent = parent,
		})
		Kit.stroke(piece, C.Ink, 2)
		local target = center
			+ UDim2.fromOffset(math.cos(angle) * distance, math.sin(angle) * distance + reach * 0.25)
		tween(piece, 0.7, { Position = target, Rotation = piece.Rotation + math.random(-360, 360) })
		task.delay(0.35, function()
			tween(piece, 0.35, { BackgroundTransparency = 1 })
			local stroke = piece:FindFirstChildOfClass("UIStroke")
			if stroke then
				tween(stroke, 0.35, { Transparency = 1 })
			end
		end)
		task.delay(0.75, function()
			piece:Destroy()
		end)
	end
end

-- One zig-zag crack segment drawn on the egg (stage 1..3 adds more).
local CRACKS = {
	{ { 0.32, 0.46, 30 }, { 0.42, 0.5, -35 }, { 0.52, 0.46, 32 } },
	{ { 0.62, 0.5, -30 }, { 0.7, 0.45, 35 }, { 0.24, 0.52, -28 } },
	{ { 0.46, 0.36, 70 }, { 0.58, 0.6, -65 }, { 0.36, 0.62, 60 }, { 0.66, 0.34, -60 } },
}

local function crack(layer: Frame, stage: number)
	for _, line in CRACKS[stage] do
		local bar = Kit.new("Frame", {
			Size = UDim2.new(0.14, 0, 0, 5),
			Position = UDim2.fromScale(line[1], line[2]),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = line[3],
			BackgroundColor3 = C.Ink,
			BorderSizePixel = 0,
			ZIndex = 4,
			Parent = layer,
		})
		local scale = Kit.new("UIScale", { Scale = 0, Parent = bar })
		tween(scale, 0.12, { Scale = 1 })
	end
end

-- Light rays that turn slowly behind a card or the burst.
local function rays(parent: Instance, position: UDim2, color: Color3, size: number, zIndex: number): Frame
	local holder = Kit.new("Frame", {
		Size = UDim2.fromOffset(size, size),
		Position = position,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = zIndex,
		Parent = parent,
	})
	for i = 0, 7 do
		local bar = Kit.new("Frame", {
			Size = UDim2.new(1, 0, 0, size * 0.09),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = i * 22.5,
			BackgroundColor3 = color,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			ZIndex = zIndex,
			Parent = holder,
		})
		Kit.new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = bar,
		})
	end
	TweenService:Create(
		holder,
		TweenInfo.new(8, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
		{ Rotation = 360 }
	):Play()
	return holder
end

type Sparkle = { bars: { Frame }, holder: Frame, phase: number, speed: number }

-- Four-pointed stars made of two thin bars (the pixel font has no star glyph).
local function sparkles(parent: Instance, color: Color3, count: number, store: { Sparkle })
	for _ = 1, count do
		local side = math.random(14, 26)
		local holder = Kit.new("Frame", {
			Name = "Sparkle",
			Size = UDim2.fromOffset(side, side),
			Position = UDim2.fromScale(math.random() * 1.1 - 0.05, math.random() * 0.75),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 8,
			Parent = parent,
		})
		local tint = if math.random() < 0.5 then Color3.new(1, 1, 1) else color
		local bars = {}
		for _, size in { UDim2.new(1, 0, 0, 4), UDim2.new(0, 4, 1, 0) } do
			table.insert(
				bars,
				Kit.new("Frame", {
					Size = size,
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = tint,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Parent = holder,
				})
			)
		end
		table.insert(
			store,
			{ bars = bars, holder = holder, phase = math.random() * 6, speed = 2 + math.random() * 2 }
		)
	end
end

-- Plays the animation; yields until it is dismissed (or 5 s after the cards).
function Reveal.play(entries: { Entry }, eggId: string?, title: string?)
	if busy or #entries == 0 then
		return
	end
	busy = true
	local low = Icons.lowGraphics
	local screen = getGui()
	local shade = Kit.new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 1,
		Parent = screen,
	})
	tween(shade, 0.25, { BackgroundTransparency = 0.25 })
	local root =
		Kit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = shade })
	Windows.autoScale(root, Vector2.new(1280, 760), 0.5)

	local skip = false
	local clicks = shade.Activated:Connect(function()
		skip = true
	end)
	local function wait(seconds: number)
		if not skip then
			task.wait(seconds)
		end
	end

	local count = #entries
	local spacing = 300
	local best = 1
	for _, entry in entries do
		best = math.max(best, entry.level)
	end
	local bestRarity = Rarities.level(best)

	-- 1) egg(s): drop in, wobble and crack in three rounds
	local egg = if eggId then Eggs.byId[eggId] else nil
	if egg and eggId then
		local shellColors = { egg.shell, egg.spots, Kit.shade(egg.shell, 0.8) }
		type EggView = { holder: Frame, scale: UIScale, aura: Frame, cracks: Frame, center: UDim2 }
		local views: { EggView } = {}
		for i = 1, count do
			local center = UDim2.new(0.5, (i - (count + 1) / 2) * spacing, 0.5, 0)
			local holder = Kit.new("Frame", {
				Size = UDim2.fromOffset(260, 260),
				Position = center - UDim2.fromOffset(0, 520),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Parent = root,
			})
			local aura = Kit.new("Frame", {
				Size = UDim2.fromScale(1.15, 1.15),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = egg.spots,
				BackgroundTransparency = 0.85,
				ZIndex = 1,
				Parent = holder,
			})
			Kit.corner(aura, 999)
			local view = Icons.egg(eggId, UDim2.fromScale(1, 1), holder)
			view.ZIndex = 2
			local cracks = Kit.new("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				Parent = holder,
			})
			local scale = Kit.new("UIScale", { Parent = holder })
			tween(holder, 0.5, { Position = center }, Enum.EasingStyle.Bounce)
			table.insert(
				views,
				{ holder = holder, scale = scale, aura = aura, cracks = cracks, center = center }
			)
		end
		wait(0.45)
		sound("sfx_click", 0.5, 0.6)

		for stage = 1, 3 do
			local wobbles = 4 + stage * 2
			for w = 1, wobbles do
				if skip then
					break
				end
				local strength = (6 + stage * 7) * (0.6 + 0.4 * w / wobbles)
				for _, v in views do
					v.holder.Rotation = (if w % 2 == 0 then 1 else -1) * strength
				end
				if w % 2 == 1 then
					sound("sfx_click", 0.25, 0.85 + stage * 0.2 + w * 0.02)
				end
				task.wait(0.075 - stage * 0.012)
			end
			for _, v in views do
				v.holder.Rotation = 0
				crack(v.cracks, stage)
				tween(v.aura, 0.25, {
					BackgroundTransparency = 0.85 - stage * 0.17,
					Size = UDim2.fromScale(1.15 + stage * 0.15, 1.15 + stage * 0.15),
				})
				-- hop
				v.holder.Position = v.center - UDim2.fromOffset(0, 16 + stage * 6)
				tween(v.holder, 0.25, { Position = v.center }, Enum.EasingStyle.Bounce)
				if not low then
					burst(root, v.center, shellColors, 3 + stage * 2, 140, 14)
				end
			end
			sound("sfx_break", 0.5, 1 + stage * 0.15)
			wait(0.22)
		end

		-- swell, then burst into fragments
		for _, v in views do
			tween(v.scale, 0.16, { Scale = 1.22 }, Enum.EasingStyle.Back)
		end
		wait(0.16)
		for _, v in views do
			v.holder:Destroy()
			burst(root, v.center, shellColors, if low then 6 else 16, 380, 30)
		end
	end

	-- 2) flash
	sound(if bestRarity.glow then "sfx_hatch_rare" else "sfx_hatch", 0.7)
	local flash = Kit.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		ZIndex = 10,
		Parent = shade,
	})
	tween(flash, 0.5, { BackgroundTransparency = 1 })
	task.delay(0.5, function()
		flash:Destroy()
	end)

	-- 3) cards: spin in with rays and sparkles
	if title then
		local heading = Kit.label({
			Text = title,
			Size = UDim2.fromOffset(800, 40),
			Position = UDim2.new(0.5, 0, 0.5, -230),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Color = C.Yellow,
			MaxSize = 28,
			Parent = root,
		})
		Kit.pop(heading, 0.4)
	end
	local twinkles: { Sparkle } = {}
	local strokes: { UIStroke } = {}
	for i, entry in entries do
		local rarity = Rarities.level(entry.level)
		local center = UDim2.new(0.5, (i - (count + 1) / 2) * spacing, 0.5, 20)
		rays(root, center - UDim2.fromOffset(0, 50), rarity.color, if rarity.glow then 520 else 400, 1)
		local card = Kit.panel({
			Size = UDim2.fromOffset(270, 340),
			Position = center,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Color = Kit.shade(rarity.color, 0.35),
			Parent = root,
		})
		card.ZIndex = 2
		table.insert(strokes, Kit.stroke(card, rarity.color, 4))
		-- Big and Huge pets do not fit their card, on purpose
		local petSize = Formulas.petSize(entry.size)
		local side = 220 + petSize.id * 45
		local view = Icons.pet(
			entry.petId,
			entry.tier,
			entry.level,
			UDim2.fromOffset(side, side),
			card,
			2.2 + i * 0.25
		)
		view.Position = UDim2.fromOffset(135, 122 - petSize.id * 14)
		view.AnchorPoint = Vector2.new(0.5, 0.5)
		if petSize.id > 0 then
			local sizeLabel = Kit.label({
				Name = "SizeLabel",
				Text = `{string.upper(petSize.name)}! x{petSize.multiplier}`,
				Size = UDim2.fromOffset(260, 40),
				Position = UDim2.fromScale(0.5, 0) - UDim2.fromOffset(0, 26),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Color = C.Pink,
				MaxSize = 30,
				Parent = card,
			})
			sizeLabel.ZIndex = 9
			sizeLabel:SetAttribute("Rainbow", petSize.id >= 2)
		end
		Kit.label({
			Text = Icons.petName(entry.petId, entry.tier, entry.size),
			Size = UDim2.new(1, -16, 0, 26),
			Position = UDim2.fromOffset(8, 236),
			MaxSize = 16,
			Parent = card,
		})
		local levelLabel = Kit.label({
			Text = Icons.levelText(entry.level),
			Size = UDim2.new(1, -16, 0, 22),
			Position = UDim2.fromOffset(8, 266),
			Color = rarity.color,
			MaxSize = 14,
			Parent = card,
		})
		if rarity.rainbow then
			levelLabel:SetAttribute("Rainbow", true)
		end
		if entry.chance then
			Kit.label({
				Text = Icons.chance(entry.chance),
				Size = UDim2.new(1, -16, 0, 18),
				Position = UDim2.fromOffset(8, 296),
				Color = C.TextDim,
				MaxSize = 12,
				Parent = card,
			})
		end
		if not low then
			sparkles(card, rarity.color, if rarity.glow then 10 else 5, twinkles)
		end
		-- spin in
		card.Rotation = -200
		local pop = Kit.new("UIScale", { Scale = 0, Parent = card })
		task.delay((i - 1) * 0.12, function()
			sound("sfx_teleport", 0.35, 1.4 + i * 0.08)
			tween(card, 0.55, { Rotation = 0 }, Enum.EasingStyle.Back)
			tween(pop, 0.55, { Scale = 1 }, Enum.EasingStyle.Back)
		end)
	end
	local anyHuge = false
	for _, entry in entries do
		anyHuge = anyHuge or (entry.size or 0) >= 2
	end
	if bestRarity.glow or anyHuge then
		task.delay(0.45, function()
			sound("sfx_rare", 0.6)
		end)
	end

	skip = false
	local started = os.clock()
	while not skip and os.clock() - started < 5 do
		local t = os.clock()
		local hue = (t * 0.4) % 1
		for _, d in root:GetDescendants() do
			if d:IsA("TextLabel") and d:GetAttribute("Rainbow") then
				d.TextColor3 = Color3.fromHSV(hue, 0.7, 1)
			end
		end
		for _, s in twinkles do
			local wave = (math.sin(t * s.speed + s.phase) + 1) / 2
			for _, bar in s.bars do
				bar.BackgroundTransparency = 1 - wave
			end
			s.holder.Rotation = wave * 45
		end
		for _, stroke in strokes do
			stroke.Transparency = 0.5 - math.sin(t * 6) * 0.5
		end
		task.wait(0.05)
	end
	clicks:Disconnect()
	shade:Destroy()
	busy = false
end

return Reveal
