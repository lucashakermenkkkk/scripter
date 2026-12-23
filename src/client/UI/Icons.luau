--!strict
-- Cached 3D icons (pets, eggs, ores) rendered in ViewportFrames, plus small
-- display helpers shared by every screen. Models are built once per look and
-- cloned, so opening the pet inventory repeatedly stays cheap.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Pets = require(Shared.Config.Pets)
local Eggs = require(Shared.Config.Eggs)
local Ores = require(Shared.Config.Ores)
local Rarities = require(Shared.Config.Rarities)
local NumberFormat = require(Shared.Util.NumberFormat)
local Formulas = require(Shared.Util.Formulas)
local PetModels = require(Shared.Models.PetModels)
local BackpackModels = require(Shared.Models.BackpackModels)
local PickaxeModels = require(Shared.Models.PickaxeModels)
local EggModels = require(Shared.Models.EggModels)
local MeshLibrary = require(Shared.Models.MeshLibrary)
local OreModels = require(Shared.Models.OreModels)
local Kit = require(script.Parent.Kit)

local Icons = {}

local cache: { [string]: Model } = {}
Icons.lowGraphics = false

-- New meshes make the cached voxel icons stale.
MeshLibrary.Changed:Connect(function()
	for key, model in cache do
		model:Destroy()
		cache[key] = nil
	end
end)

local function cached(key: string, build: () -> Model): Model
	local model = cache[key]
	if not model then
		model = build()
		-- Particles and lights do not render in viewports; strip them.
		for _, d in model:GetDescendants() do
			if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("BillboardGui") then
				d:Destroy()
			end
		end
		cache[key] = model
	end
	return model:Clone()
end

function Icons.petModel(petId: string, tier: number, level: number): Model?
	local def = Pets.byId[petId]
	if not def then
		return nil
	end
	-- Level only changes glow (>= 18): bucket it to keep the cache small.
	local glowBucket = if Rarities.level(level).glow then 1 else 0
	return cached(`pet:{petId}:{tier}:{glowBucket}`, function()
		return PetModels.build(def, tier, level)
	end)
end

function Icons.pet(
	petId: string,
	tier: number,
	level: number,
	size: UDim2,
	parent: Instance?,
	spin: (boolean | number)?
): GuiObject
	local def = Pets.byId[petId]
	if Icons.lowGraphics or not def then
		local rarity = Rarities.level(level)
		local label = Kit.label({
			Text = if def then string.upper(string.sub(def.name, 1, 2)) else "??",
			Size = size,
			Color = rarity.color,
			MaxSize = 28,
			Parent = parent,
		})
		return label
	end
	local model = Icons.petModel(petId, tier, level) :: Model
	return Kit.viewport(model, size, parent, spin)
end

function Icons.egg(eggId: string, size: UDim2, parent: Instance?, spin: boolean?): GuiObject
	local egg = Eggs.byId[eggId]
	if not egg then
		return Kit.label({ Text = "?", Size = size, Parent = parent })
	end
	local model = cached(`egg:{eggId}`, function()
		return EggModels.build(egg, 1)
	end)
	return Kit.viewport(model, size, parent, spin)
end

-- Backpack seen from behind its wearer, i.e. its good side.
function Icons.backpack(tier: number, size: UDim2, parent: Instance?): GuiObject
	local model = cached(`bag:{tier}`, function()
		local bag = BackpackModels.build(tier)
		bag:PivotTo(CFrame.Angles(0, math.pi, 0))
		return bag
	end)
	return Kit.viewport(model, size, parent, false)
end

function Icons.pickaxe(tier: number, size: UDim2, parent: Instance?): GuiObject
	local model = cached(`pick:{tier}`, function()
		local tool = PickaxeModels.buildTool(tier)
		local loose = Instance.new("Model")
		for _, child in tool:GetChildren() do
			child.Parent = loose
		end
		tool:Destroy()
		loose:PivotTo(loose:GetPivot() * CFrame.Angles(0, math.rad(65), 0)) -- show the head's side
		return loose
	end)
	return Kit.viewport(model, size, parent, false)
end

function Icons.ore(oreId: string, size: UDim2, parent: Instance?): GuiObject
	local ore = Ores.byId[oreId]
	if Icons.lowGraphics or not ore then
		local frame = Kit.new("Frame", {
			Size = size,
			BackgroundColor3 = if ore then ore.color else Color3.new(0.5, 0.5, 0.5),
			Parent = parent,
		})
		Kit.corner(frame)
		Kit.stroke(frame, Kit.Colors.Ink, 2)
		return frame
	end
	local model = cached(`ore:{oreId}`, function()
		return OreModels.build(ore, Vector3.zero, Random.new(7))
	end)
	return Kit.viewport(model, size, parent, false)
end

-- ── Display helpers ─────────────────────────────────────────────────────

function Icons.num(value: number): string
	return NumberFormat.abbreviate(value)
end

function Icons.mult(value: number): string
	if value >= 1e6 then
		return "x" .. NumberFormat.abbreviate(value)
	end
	return NumberFormat.multiplier(value)
end

-- 0.125 -> "12.5%", 0.000046 -> "0.0046%"
function Icons.chance(chance: number): string
	local percent = chance * 100
	if percent >= 10 then
		return string.format("%.1f%%", percent)
	elseif percent >= 1 then
		return string.format("%.2f%%", percent)
	end
	return string.format("%.3g%%", percent)
end

function Icons.time(seconds: number): string
	return NumberFormat.time(seconds)
end

function Icons.levelText(level: number): string
	local rarity = Rarities.level(level)
	return `Lv.{rarity.level} {rarity.name}`
end

-- Rich-text colour wrapper.
function Icons.color(text: string, color: Color3): string
	return `<font color="#{color:ToHex()}">{text}</font>`
end

local TIER_NAMES = { [0] = "", [1] = "Golden ", [2] = "Rainbow " }
function Icons.petName(petId: string, tier: number, size: number?): string
	local def = Pets.byId[petId]
	local sizeName = Formulas.petSize(size).name
	return (if sizeName ~= "" then sizeName .. " " else "")
		.. (TIER_NAMES[tier] or "")
		.. (if def then def.name else petId)
end

return Icons
