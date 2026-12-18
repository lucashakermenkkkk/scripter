--!strict
-- Full-screen reveal used by egg hatching and fusion: the egg wobbles harder
-- and harder, cracks with a white flash, and the pets pop out on cards with
-- their Greek rarity level and the chance they had.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Rarities = require(Shared.Config.Rarities)
local Kit = require(script.Parent.Kit)
local Icons = require(script.Parent.Icons)
local Windows = require(script.Parent.Windows)

local C = Kit.Colors

local Reveal = {}

export type Entry = { petId: string, tier: number, level: number, chance: number? }

local gui: ScreenGui? = nil
local busy = false

-- Fired at the crack moment with the best level (AudioController).
Reveal.onCrack = nil :: ((bestLevel: number) -> ())?

local function getGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local created = Kit.new("ScreenGui", {
		Name = "Reveal",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 30,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	gui = created
	return created
end

function Reveal.busy(): boolean
	return busy
end

-- Plays the animation; yields until it is dismissed (or 4 s pass).
function Reveal.play(entries: { Entry }, eggId: string?, title: string?)
	if busy or #entries == 0 then
		return
	end
	busy = true
	local screen = getGui()
	local shade = Kit.new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.25,
		Parent = screen,
	})
	local root =
		Kit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = shade })
	Windows.autoScale(root, Vector2.new(1280, 760), 0.5)

	-- 1) wobbling egg(s)
	if eggId then
		local eggs: { GuiObject } = {}
		local count = #entries
		for i = 1, count do
			local holder = Kit.new("Frame", {
				Size = UDim2.fromOffset(260, 260),
				Position = UDim2.new(0.5, (i - (count + 1) / 2) * 300, 0.5, 0),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Parent = root,
			})
			Icons.egg(eggId, UDim2.fromScale(1, 1), holder)
			table.insert(eggs, holder)
		end
		local shakes = 14
		for step = 1, shakes do
			local strength = step / shakes
			for _, holder in eggs do
				holder.Rotation = (if step % 2 == 0 then 1 else -1) * (6 + 22 * strength)
			end
			task.wait(0.09 - 0.04 * strength)
		end
		for _, holder in eggs do
			holder:Destroy()
		end
	end

	-- 2) flash
	local best = 1
	for _, entry in entries do
		best = math.max(best, entry.level)
	end
	if Reveal.onCrack then
		Reveal.onCrack(best)
	end
	local flash = Kit.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		ZIndex = 10,
		Parent = shade,
	})
	Kit.tween(flash, 0.5, { BackgroundTransparency = 1 })
	task.delay(0.5, function()
		flash:Destroy()
	end)

	-- 3) cards
	if title then
		Kit.label({
			Text = title,
			Size = UDim2.fromOffset(800, 40),
			Position = UDim2.new(0.5, 0, 0.5, -230),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Color = C.Yellow,
			MaxSize = 28,
			Parent = root,
		})
	end
	local count = #entries
	for i, entry in entries do
		local rarity = Rarities.level(entry.level)
		local card = Kit.panel({
			Size = UDim2.fromOffset(270, 340),
			Position = UDim2.new(0.5, (i - (count + 1) / 2) * 300, 0.5, 20),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Color = Kit.shade(rarity.color, 0.35),
			Parent = root,
		})
		Kit.stroke(card, rarity.color, 4)
		-- sunburst behind the pet
		local burst = Kit.new("Frame", {
			Size = UDim2.fromOffset(200, 200),
			Position = UDim2.new(0.5, 0, 0, 120),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = rarity.color,
			BackgroundTransparency = 0.6,
			Rotation = 45,
			Parent = card,
		})
		Kit.tween(burst, 4, { Rotation = 45 + 360 }, Enum.EasingStyle.Linear)
		Icons.pet(entry.petId, entry.tier, entry.level, UDim2.fromOffset(220, 220), card, true).Position =
			UDim2.fromOffset(25, 12)
		Kit.label({
			Text = Icons.petName(entry.petId, entry.tier),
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
		Kit.pop(card, 0.35)
	end

	local done = false
	shade.Activated:Connect(function()
		done = true
	end)
	local started = os.clock()
	while not done and os.clock() - started < 4 do
		local hue = (os.clock() * 0.4) % 1
		for _, d in root:GetDescendants() do
			if d:IsA("TextLabel") and d:GetAttribute("Rainbow") then
				d.TextColor3 = Color3.fromHSV(hue, 0.7, 1)
			end
		end
		task.wait(0.05)
	end
	shade:Destroy()
	busy = false
end

return Reveal
