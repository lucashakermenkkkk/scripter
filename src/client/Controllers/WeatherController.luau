--!strict
-- What a server event looks like: particles falling around the camera and,
-- during a Meteor Shower, streaks crashing in the distance. The sky itself is
-- recoloured by WorldController (events' `mood` in Config/Rewards). Purely
-- cosmetic, client only, and off with the low graphics setting.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Rewards = require(ReplicatedStorage.Shared.Config.Rewards)
local State = require(script.Parent.Parent.State)

local WeatherController = {}

local HEIGHT = 34 -- studs above the camera where the rain starts
local AREA = 110
local METEOR_MIN, METEOR_MAX = 90, 230 -- distance from the camera
local METEOR_FALL = 1.1

type Look = { rate: number, size: number, speed: number, meteors: boolean? }

local LOOKS: { [string]: Look } = {
	meteor = { rate = 26, size = 0.45, speed = 16, meteors = true }, -- embers
	golden = { rate = 34, size = 0.55, speed = 9 },
	gemrush = { rate = 34, size = 0.6, speed = 13 },
	lucky = { rate = 30, size = 0.55, speed = 7 },
}

local cloud: Part
local emitter: ParticleEmitter
local current: string? = nil
local rng = Random.new()

local function colorOf(eventId: string): Color3
	for _, event in Rewards.events do
		if event.id == eventId then
			return event.color
		end
	end
	return Color3.new(1, 1, 1)
end

local function lowGraphics(): boolean
	local profile = State.profile
	return profile ~= nil and profile.settings.lowGraphics
end

local function meteor(color: Color3)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local angle = rng:NextNumber(0, math.pi * 2)
	local distance = rng:NextNumber(METEOR_MIN, METEOR_MAX)
	local land = camera.CFrame.Position
		+ Vector3.new(math.cos(angle) * distance, -30, math.sin(angle) * distance)
	local size = rng:NextNumber(2.5, 5)
	local rock = Instance.new("Part")
	rock.Name = "FallingMeteor"
	rock.Anchored = true
	rock.CanCollide = false
	rock.CanQuery = false
	rock.CanTouch = false
	rock.CastShadow = false
	rock.Material = Enum.Material.Neon
	rock.Color = color
	rock.Size = Vector3.one * size
	rock.CFrame = CFrame.new(land + Vector3.new(rng:NextNumber(-90, 90), 190, rng:NextNumber(-90, 90)))
		* CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0)
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0, size / 2, 0)
	bottom.Position = Vector3.new(0, -size / 2, 0)
	top.Parent, bottom.Parent = rock, rock
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.5
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 230, 140), color)
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Parent = rock
	rock.Parent = Workspace
	TweenService:Create(
		rock,
		TweenInfo.new(METEOR_FALL, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ CFrame = CFrame.new(land) }
	):Play()
	task.delay(METEOR_FALL, function()
		TweenService:Create(rock, TweenInfo.new(0.35), { Size = Vector3.one * size * 5, Transparency = 1 })
			:Play()
		task.wait(0.6)
		rock:Destroy()
	end)
end

local function apply()
	local server = State.server
	local event = if server.event
			and server.eventEndsAt > Workspace:GetServerTimeNow()
			and not lowGraphics()
		then server.event
		else nil
	if event == current then
		return
	end
	current = event
	local look = if event then LOOKS[event] else nil
	emitter.Enabled = look ~= nil
	if not event or not look then
		return
	end
	local color = colorOf(event)
	emitter.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color)
	emitter.Rate = look.rate
	emitter.Size = NumberSequence.new(look.size)
	emitter.Speed = NumberRange.new(look.speed * 0.7, look.speed * 1.2)
	emitter.Lifetime = NumberRange.new(HEIGHT * 1.6 / look.speed)
	if look.meteors then
		task.spawn(function()
			while current == event do
				meteor(color)
				task.wait(rng:NextNumber(0.5, 1.3))
			end
		end)
	end
end

function WeatherController.start()
	cloud = Instance.new("Part")
	cloud.Name = "WeatherCloud"
	cloud.Anchored = true
	cloud.CanCollide = false
	cloud.CanQuery = false
	cloud.CanTouch = false
	cloud.CastShadow = false
	cloud.Transparency = 1
	cloud.Size = Vector3.new(AREA, 1, AREA)
	emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.LightEmission = 0.7
	emitter.LightInfluence = 0
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-120, 120)
	emitter.SpreadAngle = Vector2.new(12, 12)
	emitter.Parent = cloud
	cloud.Parent = Workspace
	RunService.Heartbeat:Connect(function()
		local camera = Workspace.CurrentCamera
		if current and camera then
			cloud.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, HEIGHT, 0))
		end
	end)
	State.ServerChanged:Connect(apply)
	State.watch({ "settings" }, apply)
	task.spawn(function()
		while cloud.Parent do -- events end on the clock, not on a message
			task.wait(1)
			apply()
		end
	end)
end

return WeatherController
