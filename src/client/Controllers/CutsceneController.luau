--!strict
-- Plays the camera scenes in Config/Scenes the first time a player reaches a
-- zone: letterbox bars, a caption per shot, a SKIP button, then the camera
-- glides back behind the character. The HUD is hidden meanwhile and ALWAYS
-- restored, even if a shot errors. The server remembers what was seen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Scenes = require(Shared.Config.Scenes)
local Worlds = require(Shared.Config.Worlds)
local Kit = require(script.Parent.Parent.UI.Kit)
local Reveal = require(script.Parent.Parent.UI.Reveal)
local Windows = require(script.Parent.Parent.UI.Windows)
local State = require(script.Parent.Parent.State)
local WorldController = require(script.Parent.WorldController)

local C = Kit.Colors
local player = Players.LocalPlayer

local CutsceneController = {}

CutsceneController.enabled = true
CutsceneController.speed = 1 -- tests run scenes faster

local BAR = 0.12 -- height of each letterbox bar (screen fraction)
local GLIDE = 0.9
local RENDER_STEP = "PixelMinesCutscene"
local LOAD_TIMEOUT = 4
local HIDDEN = { "HUD", "Tutorial", "Notifications", "EventBanner", "ZoneTitle" }

local active = false
local seen: { [string]: boolean } = {}

function CutsceneController.isActive(): boolean
	return active
end

local function zoneFrame(zone: string): CFrame
	local world = Worlds.byId[zone]
	if not world then
		return CFrame.new(Worlds.HUB_CENTER)
	end
	return CFrame.lookAt(world.center, Vector3.new(0, world.center.Y, 0))
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

local function setControls(enabled: boolean)
	pcall(function()
		local controls = (require :: any)((player :: any).PlayerScripts.PlayerModule):GetControls()
		if enabled then
			controls:Enable()
		else
			controls:Disable()
		end
	end)
end

-- Yields until the scene ends or is skipped.
function CutsceneController.play(zone: string)
	local shots = Scenes[zone]
	local camera = Workspace.CurrentCamera
	if active or not shots or not camera then
		return
	end
	active = true
	Windows.close()
	local playerGui = player:FindFirstChild("PlayerGui") :: Instance
	local hidden: { ScreenGui } = {}
	for _, name in HIDDEN do
		local gui = playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") and gui.Enabled then
			gui.Enabled = false
			table.insert(hidden, gui)
		end
	end
	setControls(false)

	local gui = Kit.new("ScreenGui", {
		Name = "Cutscene",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 40,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	local skipped = false
	local keys = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.X or input.KeyCode == Enum.KeyCode.ButtonB then
			skipped = true
		end
	end)
	local home = camera.CFrame
	local view = home
	-- The default camera script can switch the camera back to the character at
	-- any moment (it does while the player is still loading), so the scene
	-- writes its view right after it, every frame.
	local function film()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = view
	end
	pcall(function()
		RunService:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Camera.Value + 1, film)
	end)

	local ok, err = pcall(function()
		for _, top in { true, false } do
			local bar = Kit.new("Frame", {
				Name = "Bar",
				Size = UDim2.fromScale(1, BAR),
				AnchorPoint = Vector2.new(0, if top then 1 else 0),
				Position = UDim2.fromScale(0, if top then 0 else 1),
				BackgroundColor3 = C.Ink,
				BorderSizePixel = 0,
				Parent = gui,
			})
			Kit.tween(bar, 0.4, { Position = UDim2.fromScale(0, if top then BAR else 1 - BAR) })
		end
		local root = Kit.new("Frame", {
			Name = "Root",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Parent = gui,
		})
		Windows.autoScale(root, Vector2.new(1280, 760), 0.55)
		local world = Worlds.byId[zone]
		local title = Kit.label({
			Text = "",
			Size = UDim2.fromOffset(1000, 56),
			Position = UDim2.fromScale(0.5, 0.74),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Color = (if world then world.theme.accent else C.Yellow):Lerp(Color3.new(1, 1, 1), 0.35),
			MaxSize = 40,
			Parent = root,
		})
		local caption = Kit.label({
			Text = "",
			Size = UDim2.fromOffset(1000, 26),
			Position = UDim2.new(0.5, 0, 0.74, 42),
			AnchorPoint = Vector2.new(0.5, 0.5),
			MaxSize = 18,
			Parent = root,
		})
		Kit.button({
			Name = "Skip",
			Text = "SKIP [X]",
			Color = C.PanelLight,
			Size = UDim2.fromOffset(150, 46),
			Position = UDim2.new(1, -24, 1, -22),
			AnchorPoint = Vector2.new(1, 1),
			Parent = root,
			OnClick = function()
				skipped = true
			end,
		})

		local frame = zoneFrame(zone)
		for _, shot in shots do
			if skipped then
				break
			end
			title.Text = string.upper(shot.title)
			caption.Text = shot.text
			Kit.pop(title, 0.25)
			local started = os.clock()
			local length = shot.seconds / CutsceneController.speed
			while not skipped do
				local t = math.min((os.clock() - started) / length, 1)
				local k = smooth(t)
				view = CFrame.lookAt(
					frame * shot.from:Lerp(shot.to, k),
					frame * shot.lookFrom:Lerp(shot.lookTo, k)
				)
				film()
				if t >= 1 then
					break
				end
				task.wait()
			end
		end
		-- glide home, or cut straight back when skipping
		title.Text = ""
		caption.Text = ""
		if not skipped then
			local from, started = view, os.clock()
			local length = GLIDE / CutsceneController.speed
			while not skipped and os.clock() - started < length do
				view = from:Lerp(home, smooth((os.clock() - started) / length))
				film()
				task.wait()
			end
		end
	end)

	keys:Disconnect()
	pcall(function()
		RunService:UnbindFromRenderStep(RENDER_STEP)
	end)
	camera.CameraType = Enum.CameraType.Custom
	gui:Destroy()
	for _, screen in hidden do
		screen.Enabled = true
	end
	setControls(true)
	active = false
	if not ok then
		warn(`[Cutscene] {zone}: {err}`)
	end
end

-- Islands stream in: starting before the landmark exists would film the sky.
local function waitForZone(zone: string)
	local deadline = os.clock() + LOAD_TIMEOUT
	while os.clock() < deadline do
		local world = Workspace:FindFirstChild("World")
		local folder = world and world:FindFirstChild(zone)
		if folder and folder:FindFirstChild(if zone == Worlds.HUB_ID then "HubSpawn" else "Landmark") then
			return
		end
		task.wait(0.1)
	end
end

local function visit(zone: string)
	local profile = State.await()
	if not CutsceneController.enabled or not Scenes[zone] or seen[zone] or profile.scenes[zone] then
		return
	end
	seen[zone] = true
	waitForZone(zone)
	task.wait(0.4) -- let the default camera settle behind the character
	while active or Reveal.busy() do
		task.wait(0.2)
	end
	if WorldController.zone ~= zone then
		seen[zone] = nil -- already left: show it on the next visit
		return
	end
	Net.event("SceneSeen"):FireServer(zone)
	CutsceneController.play(zone)
end

function CutsceneController.start()
	WorldController.ZoneChanged:Connect(function(zone: string)
		task.spawn(visit, zone)
	end)
	State.await()
	while typeof(player:GetAttribute("Zone")) ~= "string" do
		task.wait(0.1)
	end
	visit(player:GetAttribute("Zone") :: string)
end

return CutsceneController
