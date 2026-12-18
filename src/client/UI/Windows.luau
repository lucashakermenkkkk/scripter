--!strict
-- Window manager: one menu open at a time, built fresh on open and destroyed
-- on close (so screens never show stale data), a dim backdrop, a pop-in
-- animation, responsive scaling for phones, and a small confirm dialog.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Kit = require(script.Parent.Kit)

local C = Kit.Colors

export type Cleanup = () -> ()
export type Screen = {
	title: string,
	color: Color3?,
	size: Vector2?, -- design size in px; scaled down to fit the viewport
	build: (body: Frame, ...any) -> Cleanup?,
}

local Windows = {}

Windows.Opened = Signal.new() :: Signal.Signal<string?>

local screens: { [string]: Screen } = {}
local gui: ScreenGui
local backdrop: TextButton
local holder: Frame
local currentName: string? = nil
local currentFrame: Frame? = nil
local currentCleanup: Cleanup? = nil
local openArgs: { any } = {}

local DESIGN = Vector2.new(1280, 760)

-- Keeps a UIScale on a full-screen container so a design laid out for
-- ~1280x760 fits phones and tablets.
function Windows.autoScale(target: Instance, design: Vector2?, minScale: number?): UIScale
	local base = design or DESIGN
	local scale = Kit.new("UIScale", { Name = "AutoScale", Parent = target })
	local function update()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local size = camera.ViewportSize
		local s = math.clamp(math.min(size.X / base.X, size.Y / base.Y), minScale or 0.5, 1.25)
		scale.Scale = s
		-- UIScale shrinks the container too: grow it by 1/s so it still
		-- covers the whole screen and centred children stay centred.
		if target:IsA("GuiObject") then
			target.Size = UDim2.fromScale(1 / s, 1 / s)
		end
	end
	update()
	local function hook()
		local camera = Workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
		end
	end
	hook()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		hook()
		update()
	end)
	return scale
end

function Windows.register(name: string, screen: Screen)
	screens[name] = screen
end

function Windows.current(): string?
	return currentName
end

function Windows.isOpen(name: string): boolean
	return currentName == name
end

function Windows.close()
	if currentCleanup then
		local cleanup = currentCleanup
		currentCleanup = nil
		local ok, err = pcall(cleanup)
		if not ok then
			warn(`[Windows] cleanup failed: {err}`)
		end
	end
	if currentFrame then
		currentFrame:Destroy()
		currentFrame = nil
	end
	local was = currentName
	currentName = nil
	backdrop.Visible = false
	holder.Visible = false
	if was then
		Windows.Opened:Fire(nil)
	end
end

local function buildFrame(name: string, screen: Screen): (Frame, Frame)
	local size = screen.size or Vector2.new(820, 540)
	local color = screen.color or C.Purple
	local frame = Kit.panel({
		Name = name,
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Color = C.Panel,
		Bevel = false,
		ZIndex = 2,
		Parent = holder,
	})
	frame.Active = true -- sink clicks so they never reach the backdrop
	Kit.new("UIScale", { Name = "Pop", Scale = 0.85, Parent = frame })

	local titleBar = Kit.new("Frame", {
		Name = "TitleBar",
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = frame,
	})
	Kit.corner(titleBar)
	Kit.new("Frame", {
		Size = UDim2.new(1, 0, 0, 6),
		Position = UDim2.new(0, 0, 1, -6),
		BackgroundColor3 = Kit.shade(color, 0.6),
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = titleBar,
	})
	Kit.label({
		Text = screen.title,
		Size = UDim2.new(1, -120, 0, 28),
		Position = UDim2.fromOffset(18, 10),
		Align = Enum.TextXAlignment.Left,
		MaxSize = 24,
		ZIndex = 3,
		Parent = titleBar,
	})
	Kit.button({
		Name = "Close",
		Text = "X",
		Color = C.Red,
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(1, -8, 0, 4),
		AnchorPoint = Vector2.new(1, 0),
		MaxSize = 20,
		ZIndex = 4,
		Parent = titleBar,
		OnClick = function()
			Windows.close()
		end,
	})

	local body = Kit.new("Frame", {
		Name = "Body",
		Size = UDim2.new(1, -24, 1, -70),
		Position = UDim2.fromOffset(12, 62),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = frame,
	})
	return frame, body
end

function Windows.open(name: string, ...: any)
	local screen = screens[name]
	if not screen then
		warn(`[Windows] unknown screen {name}`)
		return
	end
	Windows.close()
	currentName = name
	openArgs = table.pack(...)
	backdrop.Visible = true
	holder.Visible = true
	local frame, body = buildFrame(name, screen)
	currentFrame = frame
	local ok, result = pcall(screen.build, body, ...)
	if ok then
		currentCleanup = result
	else
		warn(`[Windows] {name} failed to build: {result}`)
	end
	local pop = frame:FindFirstChild("Pop") :: UIScale
	Kit.tween(pop, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	Windows.Opened:Fire(name)
end

-- Rebuilds the open screen with the same arguments (after big changes).
function Windows.refresh()
	local name = currentName
	if name then
		Windows.open(name, table.unpack(openArgs, 1, (openArgs :: any).n or #openArgs))
	end
end

function Windows.toggle(name: string, ...: any)
	if currentName == name then
		Windows.close()
	else
		Windows.open(name, ...)
	end
end

-- Modal yes/no dialog drawn above everything.
function Windows.confirm(text: string, yesText: string, onYes: () -> (), color: Color3?)
	local shade = Kit.new("TextButton", {
		Name = "Confirm",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.4,
		ZIndex = 20,
		Parent = gui,
	})
	local inner = Kit.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 20,
		Parent = shade,
	})
	Windows.autoScale(inner)
	local box = Kit.panel({
		Size = UDim2.fromOffset(460, 220),
		Name = "Box",
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 21,
		Parent = inner,
	})
	Kit.label({
		Text = text,
		Size = UDim2.new(1, -30, 0, 110),
		Position = UDim2.fromOffset(15, 18),
		Wrapped = true,
		MaxSize = 16,
		ZIndex = 22,
		Parent = box,
	})
	Kit.button({
		Text = yesText,
		Color = color or C.Green,
		Size = UDim2.fromOffset(180, 48),
		Position = UDim2.new(0.5, -10, 1, -18),
		AnchorPoint = Vector2.new(1, 1),
		ZIndex = 22,
		Parent = box,
		OnClick = function()
			shade:Destroy()
			onYes()
		end,
	})
	Kit.button({
		Text = "Cancel",
		Color = C.PanelLight,
		Size = UDim2.fromOffset(180, 48),
		Position = UDim2.new(0.5, 10, 1, -18),
		AnchorPoint = Vector2.new(0, 1),
		ZIndex = 22,
		Parent = box,
		OnClick = function()
			shade:Destroy()
		end,
	})
end

function Windows.gui(): ScreenGui
	return gui
end

function Windows.init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = Kit.new("ScreenGui", {
		Name = "Menus",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 10,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	backdrop = Kit.new("TextButton", {
		Name = "Backdrop",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.45,
		Visible = false,
		Parent = gui,
	})
	backdrop.Activated:Connect(function()
		Windows.close()
	end)
	holder = Kit.new("Frame", {
		Name = "Holder",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Visible = false,
		Parent = gui,
	})
	Windows.autoScale(holder)
end

return Windows
