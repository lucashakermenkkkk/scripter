--!strict
-- Always-on HUD: currencies, rebirth multiplier, bag meter with SELL, the
-- left menu column (with "!" badges when something can be claimed), active
-- potion timers and the Auto Mine toggle.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Formulas = require(Shared.Util.Formulas)
local Rewards = require(Shared.Config.Rewards)
local Shop = require(Shared.Config.Shop)
local MeshLibrary = require(Shared.Models.MeshLibrary)
local Kit = require(script.Parent.Parent.UI.Kit)
local Icons = require(script.Parent.Parent.UI.Icons)
local Windows = require(script.Parent.Parent.UI.Windows)
local State = require(script.Parent.Parent.State)

local C = Kit.Colors

local HudController = {}

type MenuButton = { name: string, text: string, icon: string, image: string, color: Color3, badge: Frame? }

local MENU: { MenuButton } = {
	{ name = "Pets", text = "PETS", icon = "🐾", image = "icon_paw", color = C.Orange },
	{ name = "Shop", text = "SHOP", icon = "⛏️", image = "icon_pickaxe", color = C.Blue },
	{ name = "Forge", text = "FORGE", icon = "🔤", image = "icon_forge", color = C.Pink },
	{ name = "Skills", text = "SKILLS", icon = "🌳", image = "icon_tree", color = C.Green },
	{ name = "Rebirth", text = "REBIRTH", icon = "♻️", image = "icon_rebirth", color = C.Purple },
	{ name = "Quests", text = "QUESTS", icon = "📜", image = "icon_quest", color = C.Yellow },
	{ name = "Rewards", text = "GIFTS", icon = "🎁", image = "icon_gift", color = C.Red },
	{ name = "Worlds", text = "WORLDS", icon = "🗺️", image = "icon_map", color = C.Blue },
	{ name = "Secrets", text = "BOOK OF\nFINDINGS", icon = "📖", image = "icon_book", color = C.Purple },
	{ name = "Store", text = "STORE", icon = "💎", image = "icon_store", color = C.Green },
	{ name = "Settings", text = "", icon = "⚙️", image = "icon_settings", color = C.PanelLight },
}

local hud: ScreenGui
local root: Frame
local coinLabel: TextLabel
local gemLabel: TextLabel
local rebirthLabel: TextLabel
local bagBar: Kit.Bar
local autoButton: TextButton
local boostList: Frame
local adminButton: TextButton
local badges: { [string]: Frame } = {}
local shownCoins = 0
local shownGems = 0

local function pill(parent: Instance, color: Color3, icon: string, image: string, order: number): TextLabel
	local frame = Kit.panel({
		Name = "Pill",
		Size = UDim2.fromOffset(210, 46),
		Color = C.PanelDark,
		LayoutOrder = order,
		Parent = parent,
	})
	local iconHolder = Kit.new("Frame", {
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.fromOffset(4, 3),
		BackgroundTransparency = 1,
		Parent = frame,
	})
	Kit.icon(image, icon, UDim2.fromScale(1, 1), iconHolder)
	local label = Kit.label({
		Text = "0",
		Size = UDim2.new(1, -56, 0, 26),
		Position = UDim2.fromOffset(48, 10),
		Align = Enum.TextXAlignment.Left,
		Color = color,
		MaxSize = 20,
		Parent = frame,
	})
	return label
end

local function animateNumber(label: TextLabel, from: number, to: number, onStep: (number) -> ())
	if math.abs(to - from) < 1 or to > 1e15 then
		label.Text = Icons.num(to)
		onStep(to)
		return
	end
	task.spawn(function()
		local steps = 10
		for i = 1, steps do
			local value = from + (to - from) * (i / steps)
			label.Text = Icons.num(math.floor(value))
			task.wait(0.03)
		end
		label.Text = Icons.num(to)
		onStep(to)
	end)
	Kit.pop(label, 0.25)
end

local function buildTop()
	local top = Kit.new("Frame", {
		Name = "Top",
		Size = UDim2.new(1, 0, 0, 56),
		Position = UDim2.new(0.5, 0, 0, 8),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = root,
	})
	Kit.list(top, 10, true, Enum.HorizontalAlignment.Center)
	coinLabel = pill(top, C.Coin, "$", "icon_coin", 1)
	gemLabel = pill(top, C.Gem, "💎", "icon_gem", 2)
	rebirthLabel = pill(top, C.Purple, "♻️", "icon_rebirth", 3)
end

local function buildBag()
	local holder = Kit.panel({
		Name = "Bag",
		Size = UDim2.fromOffset(420, 62),
		Position = UDim2.new(0.5, 0, 1, -14),
		AnchorPoint = Vector2.new(0.5, 1),
		Color = C.PanelDark,
		Parent = root,
	})
	local iconHolder = Kit.new("Frame", {
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.fromOffset(8, 8),
		BackgroundTransparency = 1,
		Parent = holder,
	})
	-- the backpack you are wearing, in 3D
	local shownBag = 0
	local function refreshBag(force: boolean?)
		local profile = State.profile
		local tier = if profile then profile.backpack else 1
		if tier == shownBag and not force then
			return
		end
		shownBag = tier
		Kit.clear(iconHolder)
		Icons.backpack(tier, UDim2.fromScale(1, 1), iconHolder)
	end
	refreshBag()
	State.watch({ "backpack" }, function()
		refreshBag()
	end)
	MeshLibrary.Changed:Connect(function()
		refreshBag(true)
	end)
	bagBar = Kit.bar({
		Size = UDim2.new(1, -200, 0, 28),
		Position = UDim2.fromOffset(60, 17),
		Color = C.Green,
		Parent = holder,
	})
	Kit.button({
		Name = "Sell",
		Text = "SELL",
		Color = C.Coin,
		TextColor = C.Ink,
		Size = UDim2.fromOffset(120, 46),
		Position = UDim2.new(1, -8, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Parent = holder,
		OnClick = function()
			Net.event("Sell"):FireServer()
		end,
	})
end

local function buildMenu()
	local column = Kit.new("Frame", {
		Name = "Menu",
		Size = UDim2.fromOffset(176, 620),
		Position = UDim2.new(0, 10, 0.5, 20),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		Parent = root,
	})
	Kit.grid(column, UDim2.fromOffset(82, 82), 8)
	for index, entry in MENU do
		local button = Kit.button({
			Name = entry.name,
			Text = "",
			Color = entry.color,
			Size = UDim2.fromOffset(82, 82),
			LayoutOrder = index,
			Parent = column,
			OnClick = function()
				Windows.toggle(entry.name)
			end,
		})
		local face = (button :: any).Face :: Frame
		local iconHolder = Kit.new("Frame", {
			Size = UDim2.fromOffset(46, 46),
			Position = UDim2.new(0.5, 0, 0, 6),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			ZIndex = 2,
			Parent = face,
		})
		Kit.icon(entry.image, entry.icon, UDim2.fromScale(1, 1), iconHolder)
		local text = face:FindFirstChild("Text") :: TextLabel
		text.Text = entry.text
		text.Size = UDim2.new(1, -6, 0, 16)
		text.Position = UDim2.new(0, 3, 1, -22)
		if string.find(entry.text, "\n") then
			-- two-line names: a slightly smaller icon makes room
			iconHolder.Size = UDim2.fromOffset(38, 38)
			iconHolder.Position = UDim2.new(0.5, 0, 0, 4)
			text.Size = UDim2.new(1, -4, 0, 28)
			text.Position = UDim2.new(0, 2, 1, -33)
		end
		local badge = Kit.new("Frame", {
			Name = "Badge",
			Size = UDim2.fromOffset(26, 26),
			Position = UDim2.new(1, 4, 0, -6),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundColor3 = C.Red,
			Visible = false,
			ZIndex = 5,
			Parent = button,
		})
		Kit.corner(badge, 13)
		Kit.stroke(badge, C.Ink, 2)
		Kit.label({ Text = "!", Size = UDim2.fromScale(1, 1), MaxSize = 14, ZIndex = 6, Parent = badge })
		badges[entry.name] = badge
	end
end

local function buildRight()
	local column = Kit.new("Frame", {
		Name = "Right",
		Size = UDim2.fromOffset(200, 420),
		Position = UDim2.new(1, -10, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Parent = root,
	})
	Kit.list(column, 8, false, Enum.HorizontalAlignment.Right)
	autoButton = Kit.button({
		Name = "AutoMine",
		Text = "AUTO: OFF",
		Color = C.PanelLight,
		Size = UDim2.fromOffset(190, 50),
		LayoutOrder = 1,
		Parent = column,
		OnClick = function()
			local profile = State.profile
			if profile then
				Net.event("SetAutoMine"):FireServer(not profile.autoMine)
			end
		end,
	})
	adminButton = Kit.button({
		Name = "Admin",
		Text = "ADMIN",
		Color = C.Red,
		Size = UDim2.fromOffset(190, 44),
		LayoutOrder = 2,
		Parent = column,
		OnClick = function()
			Windows.toggle("Admin")
		end,
	})
	adminButton.Visible = false
	boostList = Kit.new("Frame", {
		Name = "Boosts",
		Size = UDim2.fromOffset(190, 300),
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		Parent = column,
	})
	Kit.list(boostList, 6, false, Enum.HorizontalAlignment.Right)
end

local function refreshBoosts()
	local profile = State.profile
	if not profile then
		return
	end
	Kit.clear(boostList, true)
	local now = Workspace:GetServerTimeNow()
	local order = 0
	for _, potion in Shop.potions do
		local expiry = profile.boosts[potion.id]
		if expiry and expiry > now then
			order += 1
			local row = Kit.panel({
				Name = potion.id,
				Size = UDim2.fromOffset(190, 40),
				Color = Kit.shade(potion.color, 0.5),
				LayoutOrder = order,
				Parent = boostList,
			})
			row:SetAttribute("Expiry", expiry)
			Kit.label({
				Name = "Timer",
				Text = `{potion.name} {Icons.time(expiry - now)}`,
				Size = UDim2.new(1, -12, 0, 20),
				Position = UDim2.fromOffset(6, 10),
				MaxSize = 11,
				Parent = row,
			})
		end
	end
	local server = State.server
	if server.serverLuckEndsAt > now then
		order += 1
		local row = Kit.panel({
			Name = "ServerLuck",
			Size = UDim2.fromOffset(190, 40),
			Color = C.GreenDark,
			LayoutOrder = order,
			Parent = boostList,
		})
		row:SetAttribute("Expiry", server.serverLuckEndsAt)
		Kit.label({
			Name = "Timer",
			Text = `Server Luck {Icons.time(server.serverLuckEndsAt - now)}`,
			Size = UDim2.new(1, -12, 0, 20),
			Position = UDim2.fromOffset(6, 10),
			MaxSize = 11,
			Parent = row,
		})
	end
end

local function tickBoosts()
	local now = Workspace:GetServerTimeNow()
	local expired = false
	for _, row in boostList:GetChildren() do
		local expiry = row:GetAttribute("Expiry")
		if typeof(expiry) == "number" then
			local timer = row:FindFirstChild("Timer") :: TextLabel?
			if expiry <= now then
				expired = true
			elseif timer then
				timer.Text = string.gsub(timer.Text, "%d+:%d+[:%d]*$", Icons.time(expiry - now))
			end
		end
	end
	if expired then
		refreshBoosts()
	end
end

-- Which menus deserve a "!" right now.
local function refreshBadges()
	local profile = State.profile
	if not profile then
		return
	end
	local quests = false
	for _, quest in profile.quests.list do
		if not quest.claimed and quest.progress >= quest.target then
			quests = true
		end
	end
	badges.Quests.Visible = quests

	local today = Formulas.dayNumber(Workspace:GetServerTimeNow())
	local gifts = profile.daily.lastDay ~= today
	local session = State.sessionSeconds()
	for index, gift in Rewards.playtime do
		if not State.giftsClaimed[index] and session >= gift.minutes * 60 then
			gifts = true
		end
	end
	badges.Rewards.Visible = gifts

	local stats = State.stats
	if stats then
		local points = stats.skillPoints - stats.skillPointsSpent
		badges.Skills.Visible = points > 0
	end
	badges.Rebirth.Visible = profile.coins >= Formulas.rebirthCost(profile.rebirths)
end

local function refreshCurrencies()
	local profile = State.profile
	if not profile then
		return
	end
	if profile.coins ~= shownCoins then
		local from = shownCoins
		shownCoins = profile.coins
		animateNumber(coinLabel, from, profile.coins, function() end)
	end
	if profile.gems ~= shownGems then
		local from = shownGems
		shownGems = profile.gems
		animateNumber(gemLabel, from, profile.gems, function() end)
	end
	rebirthLabel.Text = `{profile.rebirths}  {Icons.mult(Formulas.rebirthMultiplier(profile.rebirths))}`
end

local function refreshBag()
	local profile = State.profile
	local stats = State.stats
	if not profile or not stats then
		return
	end
	local ratio = profile.oreCount / math.max(1, stats.capacity)
	local full = profile.oreCount >= stats.capacity
	bagBar.set(
		ratio,
		`{Icons.num(profile.oreCount)} / {Icons.num(stats.capacity)}{if full then "  FULL!" else ""}`
	)
	bagBar.fill.BackgroundColor3 = if full then C.Red elseif ratio > 0.75 then C.Orange else C.Green
	if profile.oreCount == 46 then
		bagBar.label.Text ..= "  ✦"
	end
end

local function refreshAuto()
	local profile = State.profile
	if not profile then
		return
	end
	local owned = State.hasPass("autoMine")
	if profile.autoMine then
		Kit.setButton(autoButton, "AUTO: ON", C.Green)
	else
		Kit.setButton(autoButton, if owned then "AUTO: OFF" else "AUTO MINE", C.PanelLight)
	end
end

function HudController.badge(name: string): Frame?
	return badges[name]
end

function HudController.init()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	hud = Kit.new("ScreenGui", {
		Name = "HUD",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		DisplayOrder = 1,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	root = Kit.new("Frame", {
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = hud,
	})
	Windows.autoScale(root, Vector2.new(1280, 760), 0.55)
	buildTop()
	buildBag()
	buildMenu()
	buildRight()

	-- Hide the HUD's left column while a menu is open on small screens.
	Windows.Opened:Connect(function(name: string?)
		local menu = root:FindFirstChild("Menu") :: Frame?
		if menu then
			menu.Visible = name == nil or not UserInputService.TouchEnabled
		end
	end)
end

function HudController.start()
	State.watch({ "coins", "gems", "rebirths" }, function()
		refreshCurrencies()
		refreshBadges()
	end)
	State.watch({ "oreCount", "backpack" }, refreshBag)
	State.watch({ "autoMine" }, refreshAuto)
	State.watch({ "boosts" }, refreshBoosts)
	State.watch({ "quests", "daily", "gifts", "skills" }, refreshBadges)
	State.onStats(function()
		refreshBag()
		refreshAuto()
		refreshBadges()
	end)
	State.ServerChanged:Connect(refreshBoosts)
	task.spawn(function()
		while true do
			task.wait(1)
			tickBoosts()
			refreshBadges()
			if State.isAdmin and not adminButton.Visible then
				adminButton.Visible = true
			end
		end
	end)
end

return HudController
