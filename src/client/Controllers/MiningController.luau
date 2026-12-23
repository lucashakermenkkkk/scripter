--!strict
-- Mining input and feedback. Click / tap (and hold) an ore to swing at the
-- swing rate the server replicated; the server re-validates reach, rate and
-- bag space on every hit. The client only draws: hover highlight, HP bars,
-- floating damage numbers and the pickaxe swing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Game = require(Shared.Config.Game)
local Ores = require(Shared.Config.Ores)
local Rarities = require(Shared.Config.Rarities)
local Kit = require(script.Parent.Parent.UI.Kit)
local Icons = require(script.Parent.Parent.UI.Icons)
local Windows = require(script.Parent.Parent.UI.Windows)
local State = require(script.Parent.Parent.State)
local AnimationController = require(script.Parent.AnimationController)
local CutsceneController = require(script.Parent.CutsceneController)

local C = Kit.Colors
local player = Players.LocalPlayer

local MiningController = {}

-- Fired on every local swing (AudioController plays the "tink").
MiningController.onSwing = nil :: ((hit: boolean) -> ())?

local holding = false
local pointer = Vector2.zero
local target: Model? = nil
local hovered: Model? = nil
local lastSwing = 0
local highlight: Highlight
local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude

local bars: { [Model]: { gui: BillboardGui, bar: Kit.Bar, lastHp: number } } = {}

local function nodeFrom(instance: Instance?): Model?
	local current = instance
	while current and current ~= Workspace do
		if current:IsA("Model") and current:GetAttribute("NodeId") ~= nil then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function rootPart(): BasePart?
	local character = player.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function nodeCenter(node: Model): Vector3
	local primary = node.PrimaryPart
	return if primary then primary.CFrame.Position else node:GetPivot().Position
end

local function inReach(node: Model): boolean
	local root = rootPart()
	if not root then
		return false
	end
	local _, size = node:GetBoundingBox()
	return (root.Position - nodeCenter(node)).Magnitude <= Game.MINE_REACH + size.Magnitude * 0.5
end

local function pick(screen: Vector2): Model?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local character = player.Character
	raycastParams.FilterDescendantsInstances = if character then { character } else {}
	-- InputObject positions leave out the top bar inset; the Viewport variant
	-- of this call includes it and would pick what is 58 px above the cursor.
	local ray = camera:ScreenPointToRay(screen.X, screen.Y)
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 300, raycastParams)
	return if result then nodeFrom(result.Instance) else nil
end

local function floatText(position: Vector3, text: string, color: Color3, big: boolean?)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame =
		CFrame.new(position + Vector3.new((math.random() - 0.5) * 2, 2, (math.random() - 0.5) * 2))
	anchor.Parent = Workspace
	local gui = Kit.new("BillboardGui", {
		Size = UDim2.fromOffset(if big then 220 else 140, if big then 50 else 34),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Parent = anchor,
	})
	local label = Kit.label({
		Text = text,
		Size = UDim2.fromScale(1, 1),
		Color = color,
		MaxSize = if big then 28 else 20,
		Parent = gui,
	})
	Kit.tween(anchor, 0.8, { CFrame = anchor.CFrame + Vector3.new(0, 4, 0) })
	task.delay(0.45, function()
		Kit.tween(label, 0.35, { TextTransparency = 1 })
	end)
	task.delay(0.85, function()
		anchor:Destroy()
	end)
end
MiningController.floatText = floatText

local function swing(node: Model, interval: number)
	local id = node:GetAttribute("NodeId")
	if typeof(id) ~= "number" then
		return
	end
	Net.event("MineHit"):FireServer(id)
	AnimationController.swing(interval)
	if MiningController.onSwing then
		MiningController.onSwing(true)
	end
end

local function attachBar(node: Model)
	if bars[node] then
		return
	end
	local primary = node.PrimaryPart
	if not primary then
		return
	end
	local oreId = node:GetAttribute("OreId")
	local ore = if typeof(oreId) == "string" then Ores.byId[oreId] else nil
	local grade = Rarities.get(if ore then ore.rarity else "Common")
	local _, size = node:GetBoundingBox()
	local gui = Kit.new("BillboardGui", {
		Name = "HPBar",
		Size = UDim2.fromOffset(150, 44),
		StudsOffsetWorldSpace = Vector3.new(0, size.Y * 0.5 + 2, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 70,
		Enabled = false,
		Parent = primary,
	})
	Kit.label({
		Name = "Name",
		Text = if oreId == "meteor" then "METEOR" elseif ore then ore.name else "Ore",
		Size = UDim2.new(1, 0, 0, 16),
		Color = if oreId == "meteor" then C.Orange else grade.color,
		MaxSize = 12,
		Parent = gui,
	})
	local bar = Kit.bar({
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 22),
		Color = C.Red,
		Parent = gui,
	})
	local hp = node:GetAttribute("HP")
	local entry = { gui = gui, bar = bar, lastHp = if typeof(hp) == "number" then hp else 0 }
	bars[node] = entry
	local function update()
		local current = node:GetAttribute("HP")
		local max = node:GetAttribute("MaxHP")
		if typeof(current) ~= "number" or typeof(max) ~= "number" then
			return
		end
		local damage = entry.lastHp - current
		entry.lastHp = current
		bar.set(current / math.max(max, 1), Icons.num(math.max(0, math.ceil(current))))
		gui.Enabled = current < max or hovered == node
		if damage > 0 and target == node then
			floatText(nodeCenter(node), "-" .. Icons.num(damage), C.Yellow)
		end
	end
	node:GetAttributeChangedSignal("HP"):Connect(update)
	update()
	-- Secret ores: a pillar of light you can see from the whole island
	local pillar: Part? = nil
	if ore and ore.rarity == "Secret" then
		local light = Instance.new("Part")
		light.Name = "SecretPillar"
		light.Anchored = true
		light.CanCollide = false
		light.CanQuery = false
		light.CanTouch = false
		light.CastShadow = false
		light.Material = Enum.Material.Neon
		light.Color = grade.color
		light.Transparency = 0.55
		light.Size = Vector3.new(1.4, 90, 1.4)
		light.CFrame = CFrame.new(primary.CFrame.Position + Vector3.new(0, 45, 0))
		light.Parent = Workspace
		pillar = light
	end
	node.AncestryChanged:Connect(function()
		if not node:IsDescendantOf(Workspace) then
			bars[node] = nil
			if pillar then
				pillar:Destroy()
			end
		end
	end)
end

local function watchFolder(folder: Instance)
	for _, d in folder:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("NodeId") ~= nil then
			attachBar(d)
		end
	end
	folder.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			-- Attributes and PrimaryPart arrive with the model; defer a frame.
			task.defer(function()
				if d:GetAttribute("NodeId") ~= nil then
					attachBar(d)
				end
			end)
		end
	end)
end

local function setHovered(node: Model?)
	if hovered == node then
		return
	end
	local previous = hovered
	hovered = node
	if previous and bars[previous] then
		local hp = previous:GetAttribute("HP")
		local max = previous:GetAttribute("MaxHP")
		bars[previous].gui.Enabled = typeof(hp) == "number" and typeof(max) == "number" and hp < max
	end
	if node then
		highlight.Adornee = node
		highlight.Enabled = true
		highlight.OutlineColor = if inReach(node) then C.Yellow else C.Red
		local entry = bars[node]
		if entry then
			entry.gui.Enabled = true
		end
	else
		highlight.Enabled = false
		highlight.Adornee = nil
	end
end

local function blocked(): boolean
	return Windows.current() ~= nil or CutsceneController.isActive()
end

function MiningController.init()
	highlight = Instance.new("Highlight")
	highlight.Name = "OreHighlight"
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 0
	highlight.OutlineColor = C.Yellow
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Enabled = false
	highlight.Parent = Workspace
end

function MiningController.start()
	task.spawn(function()
		local world = Workspace:WaitForChild("World", 60)
		if world then
			watchFolder(world)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or blocked() then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			holding = true
			pointer = Vector2.new(input.Position.X, input.Position.Y)
			target = pick(pointer)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		then
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			holding = false
		end
	end)

	RunService.RenderStepped:Connect(function()
		if blocked() then
			setHovered(nil)
			return
		end
		-- Hover (desktop) follows the mouse; touch shows the current target.
		local under = if UserInputService.TouchEnabled then target else pick(pointer)
		setHovered(under)

		if not holding then
			return
		end
		local stats = State.stats
		local rate = if stats then stats.swingRate else 2.5
		local now = os.clock()
		if now - lastSwing < 1 / rate then
			return
		end
		local node = pick(pointer)
		if node then
			target = node
		elseif target and not target:IsDescendantOf(Workspace) then
			target = nil
		end
		if target and inReach(target) then
			lastSwing = now
			swing(target, 1 / rate)
		elseif target and now - lastSwing > 1.2 then
			lastSwing = now
			floatText(nodeCenter(target), "Too far!", C.Red)
		end
	end)
end

return MiningController
