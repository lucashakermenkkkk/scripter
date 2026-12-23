--!strict
-- Retro UI kit: chunky pixel panels (thick ink outline + bevel), arcade
-- buttons that press down, pixel-font labels, progress bars, scroll lists,
-- windows and 3D viewport icons. Every screen is built from these helpers so
-- the whole game reads as one consistent 8-bit interface.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Theme = require(Shared.Config.Theme)
local AssetIds = require(Shared.AssetIds)

local Kit = {}

local C = Theme.Colors
Kit.Colors = C

local PIXEL_FONT = Font.new(Theme.FontFamily)
local BODY_FONT = Font.new(Theme.BodyFamily, Enum.FontWeight.Bold)

-- Hook for click sounds (AudioController sets it).
Kit.onClick = nil :: (() -> ())?

type Props = { [string]: any }

-- Generic constructor: props are assigned in order, `Children` are parented.
function Kit.new(className: string, props: Props?, children: { Instance }?): any
	local instance = Instance.new(className) :: any
	local parent = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				instance[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

function Kit.pixelFont(): Font
	return PIXEL_FONT
end

function Kit.bodyFont(): Font
	return BODY_FONT
end

function Kit.shade(color: Color3, factor: number): Color3
	return Color3.new(
		math.clamp(color.R * factor, 0, 1),
		math.clamp(color.G * factor, 0, 1),
		math.clamp(color.B * factor, 0, 1)
	)
end

function Kit.stroke(parent: Instance, color: Color3?, thickness: number?): UIStroke
	return Kit.new("UIStroke", {
		Color = color or C.Ink,
		Thickness = thickness or Theme.Border,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Miter,
		Parent = parent,
	})
end

function Kit.corner(parent: Instance, radius: number?): UICorner
	return Kit.new("UICorner", { CornerRadius = UDim.new(0, radius or Theme.Corner), Parent = parent })
end

function Kit.padding(parent: Instance, px: number)
	Kit.new("UIPadding", {
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		Parent = parent,
	})
end

function Kit.list(
	parent: Instance,
	padding: number?,
	horizontal: boolean?,
	align: Enum.HorizontalAlignment?
): UIListLayout
	return Kit.new("UIListLayout", {
		Padding = UDim.new(0, padding or 6),
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

function Kit.grid(parent: Instance, cell: UDim2, padding: number?): UIGridLayout
	return Kit.new("UIGridLayout", {
		CellSize = cell,
		CellPadding = UDim2.fromOffset(padding or 6, padding or 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

-- Pixel panel: flat colour, ink outline and a lighter bevel strip on top.
function Kit.panel(props: Props): Frame
	local color = props.Color or C.Panel
	local frame = Kit.new("Frame", {
		Name = props.Name or "Panel",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		Visible = if props.Visible == nil then true else props.Visible,
		Parent = props.Parent,
	})
	Kit.corner(frame)
	Kit.stroke(frame)
	if props.Bevel ~= false then
		Kit.new("Frame", {
			Name = "Bevel",
			Size = UDim2.new(1, -6, 0, 3),
			Position = UDim2.fromOffset(3, 3),
			BackgroundColor3 = Kit.shade(color, 1.35),
			BorderSizePixel = 0,
			ZIndex = frame.ZIndex,
			Parent = frame,
		})
	end
	return frame
end

export type LabelProps = {
	Text: string,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Color: Color3?,
	Align: Enum.TextXAlignment?,
	MaxSize: number?,
	Body: boolean?,
	Parent: Instance?,
	Name: string?,
	LayoutOrder: number?,
	ZIndex: number?,
	Stroke: boolean?,
	Wrapped: boolean?,
}

function Kit.label(props: LabelProps): TextLabel
	local label = Kit.new("TextLabel", {
		Name = props.Name or "Label",
		Text = props.Text,
		Size = props.Size or UDim2.new(1, 0, 0, 24),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		TextColor3 = props.Color or C.Text,
		TextXAlignment = props.Align or Enum.TextXAlignment.Center,
		TextScaled = true,
		TextWrapped = props.Wrapped or false,
		FontFace = if props.Body then BODY_FONT else PIXEL_FONT,
		RichText = true,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	})
	Kit.new("UITextSizeConstraint", { MaxTextSize = props.MaxSize or 18, MinTextSize = 6, Parent = label })
	if props.Stroke ~= false then
		Kit.new("UIStroke", {
			Color = C.Ink,
			Thickness = 2,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
			Parent = label,
		})
	end
	return label
end

function Kit.tween(
	instance: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?
): Tween
	local tween = TweenService:Create(
		instance,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		goal
	)
	tween:Play()
	return tween
end

-- Quick "pop" scale bounce via a UIScale child.
function Kit.pop(instance: GuiObject, amount: number?)
	local scale = instance:FindFirstChild("PopScale") :: UIScale?
	if not scale then
		scale = Kit.new("UIScale", { Name = "PopScale", Parent = instance })
	end
	local s = scale :: UIScale
	s.Scale = 1 + (amount or 0.15)
	Kit.tween(s, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
end

export type ButtonProps = {
	Text: string,
	Color: Color3?,
	TextColor: Color3?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Parent: Instance?,
	Name: string?,
	LayoutOrder: number?,
	MaxSize: number?,
	ZIndex: number?,
	OnClick: (() -> ())?,
}

-- Arcade button: a darker "base" under a face that sinks when pressed.
function Kit.button(props: ButtonProps): TextButton
	local color = props.Color or C.Green
	local button = Kit.new("TextButton", {
		Name = props.Name or "Button",
		Text = "",
		AutoButtonColor = false,
		Size = props.Size or UDim2.fromOffset(140, 40),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = Kit.shade(color, 0.55),
		BorderSizePixel = 0,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	})
	Kit.corner(button)
	Kit.stroke(button)
	local face = Kit.new("Frame", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -4),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = button.ZIndex,
		Parent = button,
	})
	Kit.corner(face)
	Kit.new("Frame", {
		Name = "Shine",
		Size = UDim2.new(1, -8, 0, 3),
		Position = UDim2.fromOffset(4, 3),
		BackgroundColor3 = Kit.shade(color, 1.4),
		BorderSizePixel = 0,
		ZIndex = button.ZIndex,
		Parent = face,
	})
	local label = Kit.label({
		Name = "Text",
		Text = props.Text,
		Size = UDim2.new(1, -10, 1, -8),
		Position = UDim2.fromOffset(5, 4),
		Color = props.TextColor or C.Text,
		MaxSize = props.MaxSize or 16,
		ZIndex = button.ZIndex + 1,
		Parent = face,
	})
	label.Name = "Text"

	local function setPressed(pressed: boolean)
		face.Position = if pressed then UDim2.fromOffset(0, 3) else UDim2.new()
	end
	button.MouseButton1Down:Connect(function()
		setPressed(true)
	end)
	button.MouseButton1Up:Connect(function()
		setPressed(false)
	end)
	button.MouseLeave:Connect(function()
		setPressed(false)
		face.BackgroundColor3 = color
	end)
	button.MouseEnter:Connect(function()
		face.BackgroundColor3 = Kit.shade(color, 1.12)
	end)
	if props.OnClick then
		local callback = props.OnClick
		button.Activated:Connect(function()
			if Kit.onClick then
				Kit.onClick()
			end
			callback()
		end)
	end
	return button
end

function Kit.setButton(button: TextButton, text: string?, color: Color3?)
	local face = button:FindFirstChild("Face") :: Frame?
	if not face then
		return
	end
	if text then
		local label = face:FindFirstChild("Text") :: TextLabel?
		if label then
			label.Text = text
		end
	end
	if color then
		face.BackgroundColor3 = color
		button.BackgroundColor3 = Kit.shade(color, 0.55)
		local shine = face:FindFirstChild("Shine") :: Frame?
		if shine then
			shine.BackgroundColor3 = Kit.shade(color, 1.4)
		end
	end
end

export type Bar = { frame: Frame, fill: Frame, label: TextLabel, set: (ratio: number, text: string?) -> () }

function Kit.bar(props: Props): Bar
	local frame = Kit.new("Frame", {
		Name = props.Name or "Bar",
		Size = props.Size or UDim2.new(1, 0, 0, 20),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = C.PanelDark,
		BorderSizePixel = 0,
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	})
	Kit.corner(frame, 3)
	Kit.stroke(frame, C.Ink, 2)
	local fill = Kit.new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = props.Color or C.Green,
		BorderSizePixel = 0,
		Parent = frame,
	})
	Kit.corner(fill, 3)
	local label = Kit.label({ Text = "", Size = UDim2.fromScale(1, 1), MaxSize = 12, Parent = frame })
	local function set(ratio: number, text: string?)
		Kit.tween(fill, 0.2, { Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1) })
		if text then
			label.Text = text
		end
	end
	return { frame = frame, fill = fill, label = label, set = set }
end

function Kit.scroll(props: Props): ScrollingFrame
	return Kit.new("ScrollingFrame", {
		Name = props.Name or "Scroll",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.new(),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = C.PanelLight,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = props.Axis or Enum.AutomaticSize.Y,
		ScrollingDirection = if props.Axis == Enum.AutomaticSize.X
			then Enum.ScrollingDirection.X
			else Enum.ScrollingDirection.Y,
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	})
end

-- Icon: uploaded pixel image when available, otherwise an emoji label.
function Kit.icon(key: string, fallback: string, size: UDim2, parent: Instance?): GuiObject
	local image = AssetIds.images[key]
	if image and image ~= "" then
		return Kit.new("ImageLabel", {
			Name = "Icon",
			Image = image,
			Size = size,
			BackgroundTransparency = 1,
			ResampleMode = Enum.ResamplerMode.Pixelated,
			ScaleType = Enum.ScaleType.Fit,
			Parent = parent,
		})
	end
	local label = Kit.label({ Text = fallback, Size = size, MaxSize = 40, Stroke = false, Parent = parent })
	label.Name = "Icon"
	return label
end

-- 3D model preview (pets, eggs) inside a ViewportFrame.
-- `spin`: true turns forever; a number turns for that many seconds, slows
-- down and stops with the model facing the camera.
function Kit.viewport(model: Model, size: UDim2, parent: Instance?, spin: (boolean | number)?): ViewportFrame
	local viewport = Kit.new("ViewportFrame", {
		Name = "Viewport",
		Size = size,
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 210),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-1, -1.5, -1),
		Parent = parent,
	})
	local clone = model
	clone.Parent = viewport
	local camera = Kit.new("Camera", { FieldOfView = 30, Parent = viewport })
	viewport.CurrentCamera = camera
	local cf, extents = clone:GetBoundingBox()
	local radius = extents.Magnitude * 0.5
	local distance = radius / math.tan(math.rad(15)) * 1.05
	local angle = math.rad(200)
	local function place(a: number)
		local offset = Vector3.new(math.sin(a), 0.35, math.cos(a)).Unit * distance
		camera.CFrame = CFrame.lookAt(cf.Position + offset, cf.Position)
	end
	place(angle)
	if typeof(spin) == "number" then
		local elapsed = 0
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function(dt)
			elapsed += dt
			local t = math.clamp(elapsed / spin, 0, 1)
			local ok = pcall(place, math.pi + (1 - t) ^ 3 * math.pi * 6)
			if not ok or t >= 1 then
				connection:Disconnect()
			end
		end)
		viewport.Destroying:Connect(function()
			connection:Disconnect()
		end)
	elseif spin then
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function(dt)
			angle += dt * 0.9
			-- Stop once the viewport is gone (destroyed or unparented).
			local ok = pcall(place, angle)
			if not ok or viewport.Parent == nil then
				connection:Disconnect()
			end
		end)
		viewport.Destroying:Connect(function()
			connection:Disconnect()
		end)
	end
	return viewport
end

function Kit.clear(container: Instance, keepLayouts: boolean?)
	for _, child in container:GetChildren() do
		if not (keepLayouts and (child:IsA("UIGridStyleLayout") or child:IsA("UIPadding"))) then
			child:Destroy()
		end
	end
end

return Kit
