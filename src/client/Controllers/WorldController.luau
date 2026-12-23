--!strict
-- Local presentation of the world: per-zone classic lighting (sunset or night
-- skybox, hard plastic light), the big zone title when you arrive, decor animations (Spin / Bob /
-- SpinRing tags) and routing of ProximityPrompts to menus.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local AssetIds = require(Shared.AssetIds)
local Net = require(Shared.Net)
local Rewards = require(Shared.Config.Rewards)
local Signal = require(Shared.Util.Signal)
local Worlds = require(Shared.Config.Worlds)
local Kit = require(script.Parent.Parent.UI.Kit)
local Windows = require(script.Parent.Parent.UI.Windows)
local State = require(script.Parent.Parent.State)

local player = Players.LocalPlayer

local WorldController = {}

WorldController.ZoneChanged = Signal.new() :: Signal.Signal<string>
WorldController.zone = Worlds.HUB_ID

local ANIMATE_DISTANCE = 260

local SKY_FACES = { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" }
local SKY_HAZE = 0.06 -- light haze kept over an uploaded skybox

local atmosphere: Atmosphere
local bloom: BloomEffect
local grade: ColorCorrectionEffect
local sky: Sky? = nil
local titleGui: ScreenGui

type Spinner = { part: BasePart, base: CFrame, speed: number }
type Bobber = { target: BasePart | Model, base: CFrame, phase: number, isModel: boolean }
type Ring = { model: Model, center: Vector3, base: CFrame }
type Wheel = { model: Model, base: CFrame, speed: number }

local spinners: { [Instance]: Spinner } = {}
local bobbers: { [Instance]: Bobber } = {}
local rings: { [Instance]: Ring } = {}
local wheels: { [Instance]: Wheel } = {}

-- A running server event repaints the sky of every zone.
local function eventMood(): Rewards.Mood?
	local server = State.server
	if not server.event or server.eventEndsAt <= Workspace:GetServerTimeNow() then
		return nil
	end
	for _, event in Rewards.events do
		if event.id == server.event then
			return event.mood
		end
	end
	return nil
end

local function themeFor(zone: string): Worlds.WorldTheme
	local world = Worlds.byId[zone]
	local theme = if world then world.theme else Worlds.HUB_THEME
	local mood = eventMood()
	if not mood then
		return theme
	end
	local mixed = table.clone(theme) :: any
	for key, value in mood :: any do
		mixed[key] = value
	end
	return mixed
end

local function zoneName(zone: string): string
	local world = Worlds.byId[zone]
	return if world then world.name else "Pixel Hub"
end

-- Every face of the zone's skybox, or nil until tools/upload_assets.py has
-- sent assets/skies (then the reddish Atmosphere alone paints the sunset).
local function skyFaces(theme: Worlds.WorldTheme): { [string]: string }?
	local faces = {}
	for _, face in SKY_FACES do
		local id = AssetIds.skies[`{theme.skybox}_{face}`]
		if not id or id == "" then
			return nil
		end
		faces[face] = id
	end
	return faces
end

local function hazeFor(theme: Worlds.WorldTheme): number
	return if skyFaces(theme) then SKY_HAZE else theme.atmosphereDensity
end

local function applySky(theme: Worlds.WorldTheme)
	local faces = skyFaces(theme)
	if not faces then
		if sky then
			sky:Destroy()
			sky = nil
		end
		return
	end
	local current = sky or Instance.new("Sky")
	current.Name = "ClassicSky"
	for face, id in faces do
		(current :: any)["Skybox" .. face] = id
	end
	current.StarCount = if theme.skybox == "night" then 3000 else 0
	current.Parent = Lighting
	sky = current
end

local function applyLighting(zone: string, instant: boolean?)
	local theme = themeFor(zone)
	local info = TweenInfo.new(if instant then 0 else 1.6, Enum.EasingStyle.Sine)
	applySky(theme)
	TweenService:Create(Lighting, info, {
		Ambient = theme.ambient,
		OutdoorAmbient = theme.ambient,
		ClockTime = theme.clockTime,
		FogColor = theme.fog,
		FogEnd = theme.fogEnd,
		FogStart = theme.fogEnd * 0.35,
	}):Play()
	TweenService:Create(atmosphere, info, {
		Color = theme.fog,
		Decay = theme.sky,
		Density = hazeFor(theme),
		-- clear air under the engine sky, thicker glow over painted skyboxes
		Haze = if theme.skybox == "" then 0.6 else 1.2,
	}):Play()
	TweenService:Create(grade, info, {
		TintColor = theme.tint,
		Saturation = theme.saturation,
	}):Play()
end

local function showTitle(zone: string)
	local world = Worlds.byId[zone]
	Kit.clear(titleGui)
	local root = Kit.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = titleGui,
	})
	Windows.autoScale(root, Vector2.new(1280, 760), 0.55)
	local title = Kit.label({
		Text = string.upper(zoneName(zone)),
		Size = UDim2.fromOffset(900, 64),
		Position = UDim2.fromScale(0.5, 0.26),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Color = if world then world.theme.accent else Kit.Colors.Yellow,
		MaxSize = 48,
		Parent = root,
	})
	local subtitle = Kit.label({
		Text = if world then `WORLD {world.index}` else "HOME",
		Size = UDim2.fromOffset(600, 26),
		Position = UDim2.new(0.5, 0, 0.26, 46),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Color = Kit.Colors.TextDim,
		MaxSize = 18,
		Parent = root,
	})
	Kit.pop(title, 0.4)
	task.delay(2.4, function()
		if title.Parent then
			Kit.tween(title, 0.6, { TextTransparency = 1 })
			Kit.tween(subtitle, 0.6, { TextTransparency = 1 })
			local s1 = title:FindFirstChildOfClass("UIStroke")
			local s2 = subtitle:FindFirstChildOfClass("UIStroke")
			if s1 then
				Kit.tween(s1, 0.6, { Transparency = 1 })
			end
			if s2 then
				Kit.tween(s2, 0.6, { Transparency = 1 })
			end
		end
	end)
end

local function onZone()
	local zone = player:GetAttribute("Zone")
	if typeof(zone) ~= "string" or zone == WorldController.zone then
		return
	end
	WorldController.zone = zone
	applyLighting(zone)
	showTitle(zone)
	WorldController.ZoneChanged:Fire(zone)
end

-- ── Decor animation ─────────────────────────────────────────────────────

local function addSpinner(instance: Instance)
	if instance:IsA("BasePart") then
		spinners[instance] =
			{ part = instance, base = instance.CFrame, speed = 0.6 + (#instance.Name % 5) * 0.15 }
	end
end

local function addBobber(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local parent = instance.Parent
	if parent and parent:IsA("Model") and parent.PrimaryPart == instance then
		bobbers[instance] =
			{ target = parent, base = parent:GetPivot(), phase = math.random() * 6, isModel = true }
	else
		bobbers[instance] =
			{ target = instance, base = instance.CFrame, phase = math.random() * 6, isModel = false }
	end
end

local function addRing(instance: Instance)
	if instance:IsA("Model") then
		local center = instance:GetAttribute("Center")
		if typeof(center) == "Vector3" then
			rings[instance] = { model = instance, center = center, base = instance:GetPivot() }
		end
	end
end

-- Wheel: the tagged part is the hub (PrimaryPart) of a model that turns
-- around the hub's own Z axis (windmill blades).
local function addWheel(instance: Instance)
	local model = instance.Parent
	if instance:IsA("BasePart") and model and model:IsA("Model") then
		local speed = instance:GetAttribute("WheelSpeed")
		wheels[instance] = {
			model = model,
			base = instance.CFrame,
			speed = if typeof(speed) == "number" then speed else 0.6,
		}
	end
end

local function track(tagName: string, add: (Instance) -> (), store: { [Instance]: any })
	for _, instance in CollectionService:GetTagged(tagName) do
		add(instance)
	end
	CollectionService:GetInstanceAddedSignal(tagName):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tagName):Connect(function(instance)
		store[instance] = nil
	end)
end

local function animate()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local t = os.clock()
	for _, spinner in spinners do
		if (spinner.base.Position - eye).Magnitude < ANIMATE_DISTANCE then
			spinner.part.CFrame = spinner.base * CFrame.Angles(0, t * spinner.speed, 0)
		end
	end
	for _, bobber in bobbers do
		if (bobber.base.Position - eye).Magnitude < ANIMATE_DISTANCE then
			local offset = CFrame.new(0, math.sin(t * 1.6 + bobber.phase) * 0.6, 0)
			if bobber.isModel then
				(bobber.target :: Model):PivotTo(offset * bobber.base * CFrame.Angles(0, t * 0.5, 0))
			else
				(bobber.target :: BasePart).CFrame = offset * bobber.base
			end
		end
	end
	for _, wheel in wheels do
		if (wheel.base.Position - eye).Magnitude < ANIMATE_DISTANCE then
			wheel.model:PivotTo(wheel.base * CFrame.Angles(0, 0, t * wheel.speed))
		end
	end
	for _, ring in rings do
		if (ring.center - eye).Magnitude < ANIMATE_DISTANCE then
			local pivot = CFrame.new(ring.center)
			ring.model:PivotTo(pivot * CFrame.Angles(0, t * 0.4, 0) * pivot:Inverse() * ring.base)
		end
	end
end

-- ── Prompts → menus ─────────────────────────────────────────────────────

local function onPrompt(prompt: ProximityPrompt, who: Player)
	if who ~= player then
		return
	end
	local action = prompt:GetAttribute("Action")
	if typeof(action) ~= "string" then
		return
	end
	local kind, arg = string.match(action, "^(%w+):?(.*)$")
	if kind == "Shop" then
		Windows.open("Shop", arg)
	elseif kind == "Egg" then
		Windows.open("Egg", arg)
	elseif kind == "Forge" then
		Windows.open("Forge")
	elseif kind == "Rebirth" then
		Windows.open("Rebirth")
	elseif kind == "Skills" then
		Windows.open("Skills")
	elseif kind == "Codes" then
		Windows.open("Rewards", "codes")
	elseif kind == "Chest" then
		Net.event("ClaimVipChest"):FireServer()
	end
	-- "Rune" is handled by the server (it checks distance itself).
end

function WorldController.init()
	atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Offset = 0.1
	atmosphere.Glare = 0
	atmosphere.Haze = 1.2
	atmosphere.Parent = Lighting
	-- a bloom that makes neon bits and the
	-- GlowController flashes pop
	bloom = Instance.new("BloomEffect")
	bloom.Name = "ClassicBloom"
	bloom.Intensity = 0.35
	bloom.Size = 16
	bloom.Threshold = 1.8
	bloom.Parent = Lighting
	-- per-zone colour mood (tint + saturation from the zone theme)
	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "ZoneGrade"
	grade.Contrast = 0.06
	grade.Parent = Lighting

	titleGui = Kit.new("ScreenGui", {
		Name = "ZoneTitle",
		ResetOnSpawn = false,
		DisplayOrder = 5,
		IgnoreGuiInset = true,
		Parent = player:WaitForChild("PlayerGui"),
	})
	applyLighting(Worlds.HUB_ID, true)
end

function WorldController.start()
	player:GetAttributeChangedSignal("Zone"):Connect(onZone)
	onZone()
	track("Spin", addSpinner, spinners)
	track("Bob", addBobber, bobbers)
	track("SpinRing", addRing, rings)
	track("Wheel", addWheel, wheels)
	RunService.RenderStepped:Connect(animate)
	local lastEvent = State.server.event
	State.ServerChanged:Connect(function()
		if State.server.event ~= lastEvent then
			lastEvent = State.server.event
			applyLighting(WorldController.zone)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(onPrompt)
	State.watch({ "settings" }, function()
		local profile = State.profile
		local low = profile ~= nil and profile.settings.lowGraphics
		bloom.Enabled = not low
		grade.Enabled = not low
		atmosphere.Density = if low then 0 else hazeFor(themeFor(WorldController.zone))
		Lighting.GlobalShadows = not low
	end)
end

return WorldController
