--!strict
-- First-session guide. Shows the current tutorial step as a banner and draws
-- a glowing beam plus a bouncing arrow from the character to the nearest
-- target of that step in the current zone. Step 6 ("equip your pet") points
-- at the PETS button instead.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Rewards = require(Shared.Config.Rewards)
local Kit = require(script.Parent.Parent.UI.Kit)
local Windows = require(script.Parent.Parent.UI.Windows)
local State = require(script.Parent.Parent.State)
local CutsceneController = require(script.Parent.CutsceneController)

local C = Kit.Colors
local player = Players.LocalPlayer

local TutorialController = {}

local banner: Frame
local bannerText: TextLabel
local stepLabel: TextLabel
local beam: Beam
local fromAttachment: Attachment
local toAttachment: Attachment
local anchor: Part
local arrowGui: BillboardGui
local uiArrow: TextLabel? = nil
local currentTarget: BasePart? = nil

local function step(): number
	local profile = State.profile
	return if profile then profile.tutorial else #Rewards.tutorial + 1
end

local function findTarget(tagName: string): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	local zone = player:GetAttribute("Zone")
	local best: BasePart? = nil
	local bestDistance = math.huge
	for _, instance in CollectionService:GetTagged(tagName) do
		if instance:IsA("BasePart") and instance:GetAttribute("Zone") == zone then
			local distance = (instance.Position - root.Position).Magnitude
			if distance < bestDistance then
				best = instance
				bestDistance = distance
			end
		end
	end
	return best
end

local function petsButton(): GuiObject?
	local hud = player.PlayerGui:FindFirstChild("HUD")
	local root = hud and hud:FindFirstChild("Root")
	local menu = root and root:FindFirstChild("Menu")
	return menu and menu:FindFirstChild("Pets") :: GuiObject?
end

local function setUiArrow(visible: boolean)
	local button = petsButton()
	if visible and button and not uiArrow then
		uiArrow = Kit.label({
			Name = "TutorialArrow",
			Text = "◀",
			Size = UDim2.fromOffset(40, 40),
			Position = UDim2.new(1, 8, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			Color = C.Yellow,
			MaxSize = 36,
			ZIndex = 10,
			Parent = button,
		})
	elseif not visible and uiArrow then
		uiArrow:Destroy()
		uiArrow = nil
	end
end

local function refresh()
	local index = step()
	local tutorialStep = Rewards.tutorial[index]
	if not tutorialStep then
		banner.Visible = false
		beam.Enabled = false
		arrowGui.Enabled = false
		setUiArrow(false)
		currentTarget = nil
		return
	end
	banner.Visible = true
	bannerText.Text = tutorialStep.text
	stepLabel.Text = `{index}/{#Rewards.tutorial}`
	Kit.pop(banner, 0.1)
	setUiArrow(tutorialStep.target == "")
end

local function update()
	local tutorialStep = Rewards.tutorial[step()]
	if
		not tutorialStep
		or tutorialStep.target == ""
		or Windows.current() ~= nil
		or CutsceneController.isActive()
	then
		beam.Enabled = false
		arrowGui.Enabled = false
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	currentTarget = findTarget(tutorialStep.target)
	local target = currentTarget
	if not target then
		beam.Enabled = false
		arrowGui.Enabled = false
		return
	end
	if fromAttachment.Parent ~= root then
		fromAttachment.Parent = root
	end
	local bob = math.sin(os.clock() * 4) * 0.8
	anchor.CFrame = CFrame.new(target.Position + Vector3.new(0, target.Size.Y * 0.5 + 6 + bob, 0))
	local near = (target.Position - root.Position).Magnitude < 14
	beam.Enabled = not near
	arrowGui.Enabled = true
end

function TutorialController.init()
	local gui = Kit.new("ScreenGui", {
		Name = "Tutorial",
		ResetOnSpawn = false,
		DisplayOrder = 4,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local root = Kit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	Windows.autoScale(root, Vector2.new(1280, 760), 0.55)
	banner = Kit.panel({
		Name = "Banner",
		Size = UDim2.fromOffset(620, 50),
		Position = UDim2.new(0.5, 0, 1, -88),
		AnchorPoint = Vector2.new(0.5, 1),
		Color = C.OrangeDark,
		Visible = false,
		Parent = root,
	})
	stepLabel = Kit.label({
		Text = "1/7",
		Size = UDim2.fromOffset(64, 30),
		Position = UDim2.fromOffset(10, 10),
		Color = C.Yellow,
		MaxSize = 14,
		Parent = banner,
	})
	bannerText = Kit.label({
		Text = "",
		Size = UDim2.new(1, -96, 1, -14),
		Position = UDim2.fromOffset(84, 7),
		Align = Enum.TextXAlignment.Left,
		Wrapped = true,
		MaxSize = 14,
		Parent = banner,
	})

	anchor = Instance.new("Part")
	anchor.Name = "TutorialAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Parent = Workspace
	toAttachment = Instance.new("Attachment")
	toAttachment.Parent = anchor
	fromAttachment = Instance.new("Attachment")
	fromAttachment.Name = "TutorialFrom"
	beam = Instance.new("Beam")
	beam.Attachment0 = fromAttachment
	beam.Attachment1 = toAttachment
	beam.Color = ColorSequence.new(C.Yellow, C.Orange)
	beam.Width0 = 0.8
	beam.Width1 = 0.8
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Segments = 12
	beam.CurveSize0 = 6
	beam.Transparency = NumberSequence.new(0.2)
	beam.Enabled = false
	beam.Parent = anchor
	arrowGui = Kit.new("BillboardGui", {
		Size = UDim2.fromOffset(80, 80),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Enabled = false,
		Parent = anchor,
	})
	Kit.label({
		Text = "▼",
		Size = UDim2.fromScale(1, 1),
		Color = C.Yellow,
		MaxSize = 64,
		Parent = arrowGui,
	})
end

function TutorialController.start()
	State.watch({ "tutorial" }, refresh)
	RunService.Heartbeat:Connect(update)
	task.spawn(function()
		-- Bounce the PETS arrow.
		while true do
			local arrow = uiArrow
			if arrow then
				arrow.Position = UDim2.new(1, 8 + math.abs(math.sin(os.clock() * 5)) * 10, 0.5, 0)
			end
			task.wait(0.03)
		end
	end)
end

return TutorialController
