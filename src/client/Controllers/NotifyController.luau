--!strict
-- Toasts (Notify), server-wide announcements (Announce) and the live event
-- banner (ServerState). Also routes "please buy / please unlock" effects to
-- the right menu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Rewards = require(Shared.Config.Rewards)
local Kit = require(script.Parent.Parent.UI.Kit)
local Icons = require(script.Parent.Parent.UI.Icons)
local Windows = require(script.Parent.Parent.UI.Windows)
local Toast = require(script.Parent.Parent.UI.Toast)
local State = require(script.Parent.Parent.State)

local C = Kit.Colors

local NotifyController = {}

local KIND_COLORS: { [string]: Color3 } = {
	info = C.Blue,
	success = C.Green,
	error = C.Red,
	rare = C.Purple,
}

local gui: ScreenGui
local toastList: Frame
local announceHolder: Frame
local banner: Frame
local bannerLabel: TextLabel
local uniqueLabel: TextLabel
local toastCount = 0
local lastToast: { text: string, at: number } = { text = "", at = 0 }

-- Fired so AudioController can play a matching jingle.
NotifyController.onToast = nil :: ((kind: string) -> ())?

function NotifyController.toast(text: string, kind: string?)
	local k = kind or "info"
	-- Collapse identical spam (e.g. "Bag full" while holding the mouse).
	if text == lastToast.text and os.clock() - lastToast.at < 1.2 then
		return
	end
	lastToast = { text = text, at = os.clock() }
	toastCount += 1
	local color = KIND_COLORS[k] or C.Blue
	local toast = Kit.panel({
		Name = "Toast",
		Size = UDim2.fromOffset(460, 48),
		Color = Kit.shade(color, 0.55),
		LayoutOrder = -toastCount,
		Parent = toastList,
	})
	local stripe = Kit.new("Frame", {
		Size = UDim2.new(0, 10, 1, 0),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = toast,
	})
	Kit.corner(stripe)
	Kit.label({
		Text = text,
		Size = UDim2.new(1, -30, 1, -12),
		Position = UDim2.fromOffset(20, 6),
		Align = Enum.TextXAlignment.Left,
		Wrapped = true,
		MaxSize = 14,
		Parent = toast,
	})
	Kit.pop(toast, 0.2)
	if NotifyController.onToast then
		NotifyController.onToast(k)
	end
	-- Keep at most 5 on screen.
	local toasts = {}
	for _, child in toastList:GetChildren() do
		if child:IsA("Frame") then
			table.insert(toasts, child)
		end
	end
	table.sort(toasts, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 6, #toasts do
		toasts[i]:Destroy()
	end
	task.delay(if k == "rare" then 5 else 3.2, function()
		if toast.Parent then
			Kit.tween(toast, 0.25, { BackgroundTransparency = 1 })
			task.wait(0.25)
			toast:Destroy()
		end
	end)
end

function NotifyController.announce(text: string, color: Color3?)
	local tint = color or C.Yellow
	local frame = Kit.panel({
		Name = "Announce",
		Size = UDim2.fromOffset(760, 56),
		Position = UDim2.new(0.5, 0, 0, -70),
		AnchorPoint = Vector2.new(0.5, 0),
		Color = C.Ink,
		Parent = announceHolder,
	})
	Kit.stroke(frame, tint, 3)
	local label = Kit.label({
		Text = text,
		Size = UDim2.new(1, -24, 1, -14),
		Position = UDim2.fromOffset(12, 7),
		Color = tint,
		MaxSize = 18,
		Parent = frame,
	})
	-- Slide in, shimmer for legendary-tier texts, slide out.
	Kit.tween(frame, 0.35, { Position = UDim2.fromScale(0.5, 0) }, Enum.EasingStyle.Back)
	local upper = string.upper(text)
	local rainbow = string.find(upper, "APEIRON") ~= nil or string.find(upper, "THE WORD") ~= nil
	task.spawn(function()
		local started = os.clock()
		while frame.Parent and os.clock() - started < 6 do
			if rainbow then
				local hue = ((os.clock() - started) * 0.5) % 1
				label.TextColor3 = Color3.fromHSV(hue, 0.7, 1)
			end
			task.wait(0.05)
		end
		if frame.Parent then
			Kit.tween(frame, 0.3, { Position = UDim2.new(0.5, 0, 0, -70) })
			task.wait(0.3)
			frame:Destroy()
		end
	end)
end

local function refreshBanner()
	local server = State.server
	local now = Workspace:GetServerTimeNow()
	local active = server.event ~= nil and server.eventEndsAt > now
	if active then
		local name = server.event :: string
		for _, event in Rewards.events do
			if event.id == server.event then
				name = event.name
				banner.BackgroundColor3 = Kit.shade(event.color, 0.45)
				break
			end
		end
		bannerLabel.Text = `{string.upper(name)}  {Icons.time(server.eventEndsAt - now)}`
	end
	-- something to look forward to: count down to the next event
	local upcoming = not active and server.nextEventAt ~= nil and server.nextEventAt > now
	if upcoming then
		banner.BackgroundColor3 = C.PanelDark
		bannerLabel.Text = `NEXT EVENT  {Icons.time(server.nextEventAt :: number - now)}`
	end
	banner.Visible = active or upcoming
	if server.uniqueOwner then
		uniqueLabel.Text = `APEIRON: {server.uniqueOwner}`
		uniqueLabel.Visible = true
	else
		uniqueLabel.Visible = false
	end
end

-- Gold [VIP] prefix in chat for owners of the VIP pass (server sets the
-- "VIP" player attribute). pcall: some chat setups reject the callback.
local function installChatTags()
	pcall(function()
		TextChatService.OnIncomingMessage = function(message: TextChatMessage)
			local properties = Instance.new("TextChatMessageProperties")
			local source = message.TextSource
			local speaker = if source then Players:GetPlayerByUserId(source.UserId) else nil
			if speaker and speaker:GetAttribute("VIP") then
				properties.PrefixText = `<font color="#FFD23C">[VIP]</font> {message.PrefixText}`
			end
			return properties
		end
	end)
end

function NotifyController.init()
	Toast.handler = NotifyController.toast
	installChatTags()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = Kit.new("ScreenGui", {
		Name = "Notifications",
		ResetOnSpawn = false,
		DisplayOrder = 20,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	local root = Kit.new("Frame", {
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Windows.autoScale(root, Vector2.new(1280, 760), 0.55)

	toastList = Kit.new("Frame", {
		Name = "Toasts",
		Size = UDim2.fromOffset(460, 300),
		Position = UDim2.new(1, -224, 1, -90),
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		Parent = root,
	})
	local layout = Kit.list(toastList, 6, false, Enum.HorizontalAlignment.Right)
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom

	announceHolder = Kit.new("Frame", {
		Name = "Announcements",
		Size = UDim2.new(1, 0, 0, 70),
		Position = UDim2.fromOffset(0, 70),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		Parent = root,
	})

	-- The event banner lives in its own gui under the menus (Windows is 10):
	-- toasts stay on top, but an open window always covers the banner.
	local eventGui = Kit.new("ScreenGui", {
		Name = "EventBanner",
		ResetOnSpawn = false,
		DisplayOrder = 3,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	local eventRoot = Kit.new("Frame", {
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = eventGui,
	})
	Windows.autoScale(eventRoot, Vector2.new(1280, 760), 0.55)
	banner = Kit.panel({
		Name = "EventBanner",
		Size = UDim2.fromOffset(420, 40),
		Position = UDim2.new(0.5, 0, 0, 140),
		AnchorPoint = Vector2.new(0.5, 0),
		Color = C.OrangeDark,
		Visible = false,
		Parent = eventRoot,
	})
	bannerLabel = Kit.label({
		Text = "",
		Size = UDim2.new(1, -16, 1, -12),
		Position = UDim2.fromOffset(8, 6),
		MaxSize = 14,
		Parent = banner,
	})
	uniqueLabel = Kit.label({
		Name = "UniqueOwner",
		Text = "",
		Size = UDim2.fromOffset(420, 18),
		Position = UDim2.new(0.5, 0, 0, 186),
		AnchorPoint = Vector2.new(0.5, 0),
		Color = C.Yellow,
		MaxSize = 11,
		Parent = eventRoot,
	})
	uniqueLabel.Visible = false
end

function NotifyController.start()
	Net.event("Notify").OnClientEvent:Connect(function(text: string, kind: string?)
		if typeof(text) == "string" then
			NotifyController.toast(text, kind)
		end
	end)
	Net.event("Announce").OnClientEvent:Connect(function(text: string, color: Color3?)
		if typeof(text) == "string" then
			NotifyController.announce(text, color)
		end
	end)
	Net.event("Effect").OnClientEvent:Connect(function(kind: string, a: any)
		if kind == "PromptPass" and typeof(a) == "string" then
			Windows.open("Store", a)
		elseif kind == "PromptUnlock" and typeof(a) == "string" then
			Windows.open("Worlds", a)
		elseif kind == "BagFull" then
			NotifyController.toast("Your bag is full! Walk onto a SELL pad.", "error")
		elseif kind == "StorageFull" then
			NotifyController.toast("Pet storage full! Delete or fuse pets.", "error")
		end
	end)
	State.ServerChanged:Connect(refreshBanner)
	task.spawn(function()
		while true do
			refreshBanner()
			task.wait(1)
		end
	end)
end

return NotifyController
