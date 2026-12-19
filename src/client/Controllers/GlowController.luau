--!strict
-- Blinking and colour-cycling effects for parts tagged by the model
-- factories (Voxel.blink / Voxel.rainbow):
--   Blink   - flashes towards white and back (BlinkSpeed, BlinkStrength)
--   Rainbow - cycles the hue (HueOffset)
-- Only parts in the Workspace and near the camera animate, about 30 times a
-- second. Flashes stay under 3 per second (photosensitivity guidance) and
-- everything rests on its own colour with Low Graphics on.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Voxel = require(ReplicatedStorage.Shared.Models.Voxel)
local State = require(script.Parent.Parent.State)

local GlowController = {}

local DISTANCE = 180
local STEP = 1 / 30
local WHITE = Color3.new(1, 1, 1)

type Glow = { part: BasePart, base: Color3, speed: number, strength: number, phase: number, hue: number }

local blinkers: { [Instance]: Glow } = {}
local rainbows: { [Instance]: Glow } = {}
local enabled = true

-- The resting colour is remembered on the part, so a model culled and
-- re-parented mid-flash does not pick up the flashed colour.
local function baseColor(part: BasePart): Color3
	local stored = part:GetAttribute("BaseColor")
	if typeof(stored) == "Color3" then
		return stored
	end
	part:SetAttribute("BaseColor", part.Color)
	return part.Color
end

local function number(part: BasePart, name: string, default: number): number
	local value = part:GetAttribute(name)
	return if typeof(value) == "number" then value else default
end

local function make(instance: Instance): Glow?
	if not instance:IsA("BasePart") or not instance:IsDescendantOf(Workspace) then
		return nil
	end
	return {
		part = instance,
		base = baseColor(instance),
		speed = math.clamp(number(instance, "BlinkSpeed", 1), 0.2, 2),
		strength = math.clamp(number(instance, "BlinkStrength", 0.6), 0, 1),
		phase = math.random() * math.pi * 2,
		hue = number(instance, "HueOffset", 0),
	}
end

local function track(tagName: string, store: { [Instance]: Glow })
	local function add(instance: Instance)
		store[instance] = make(instance)
	end
	for _, instance in CollectionService:GetTagged(tagName) do
		add(instance)
	end
	CollectionService:GetInstanceAddedSignal(tagName):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tagName):Connect(function(instance)
		store[instance] = nil
	end)
end

local function restore()
	for _, store in { blinkers, rainbows } do
		for _, glow in store do
			pcall(function()
				glow.part.Color = glow.base
			end)
		end
	end
end

-- Distance check that also drops parts destroyed without a tag-removed
-- signal (mined ores, headless tests): reading a dead part throws.
local function near(store: { [Instance]: Glow }, key: Instance, glow: Glow, eye: Vector3): boolean
	local ok, distance = pcall(function()
		return (glow.part.Position - eye).Magnitude
	end)
	if not ok then
		store[key] = nil
		return false
	end
	return distance < DISTANCE
end

local elapsed = 0
local function step(dt: number)
	elapsed += dt
	if not enabled or elapsed < STEP then
		return
	end
	elapsed = 0
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local t = os.clock()
	for key, glow in blinkers do
		if near(blinkers, key, glow, eye) then
			-- 0.9 Hz at speed 1: a short sharp flash, then rest
			local wave = (math.sin(t * glow.speed * 0.9 * math.pi * 2 + glow.phase) + 1) / 2
			glow.part.Color = glow.base:Lerp(WHITE, wave ^ 4 * glow.strength)
		end
	end
	for key, glow in rainbows do
		if near(rainbows, key, glow, eye) then
			glow.part.Color = Color3.fromHSV((t * 0.25 + glow.hue) % 1, 0.8, 1)
		end
	end
end

function GlowController.start()
	track(Voxel.BLINK, blinkers)
	track(Voxel.RAINBOW, rainbows)
	RunService.Heartbeat:Connect(step)
	State.watch({ "settings" }, function()
		local profile = State.profile
		local low = profile ~= nil and profile.settings.lowGraphics
		enabled = not low
		if low then
			restore()
		end
	end)
end

return GlowController
