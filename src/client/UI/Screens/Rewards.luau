--!strict
-- Daily login streak (7 days), playtime gifts (session timers) and codes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Rewards = require(Shared.Config.Rewards)
local Shop = require(Shared.Config.Shop)
local Formulas = require(Shared.Util.Formulas)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Toast = require(script.Parent.Parent.Toast)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

local function rewardText(reward: Rewards.Reward): string
	if reward.kind == "gems" then
		return `💎 {reward.amount}`
	elseif reward.kind == "potion" then
		local potion = if reward.id then Shop.potionById[reward.id] else nil
		return `{reward.amount}x {if potion then potion.name else "Potion"}`
	elseif reward.kind == "coinsMinutes" then
		return `🪙 {reward.amount} min`
	end
	return reward.kind
end

local function buildDaily(container: Frame): () -> ()
	local row =
		Kit.new("Frame", { Size = UDim2.new(1, 0, 0, 170), BackgroundTransparency = 1, Parent = container })
	Kit.grid(row, UDim2.new(1 / 7, -8, 1, 0), 8)
	local claimButton = Kit.button({
		Text = "CLAIM",
		Color = C.Green,
		Size = UDim2.fromOffset(320, 60),
		Position = UDim2.new(0.5, 0, 0, 196),
		AnchorPoint = Vector2.new(0.5, 0),
		MaxSize = 20,
		Parent = container,
		OnClick = function()
			Net.event("ClaimDaily"):FireServer()
		end,
	})
	local info = Kit.label({
		Text = "",
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.fromOffset(0, 272),
		Color = C.TextDim,
		MaxSize = 12,
		Parent = container,
	})
	local function render()
		local profile = State.profile
		if not profile then
			return
		end
		Kit.clear(row, true)
		local today = Formulas.dayNumber(Workspace:GetServerTimeNow())
		local claimedToday = profile.daily.lastDay == today
		local continuing = profile.daily.lastDay == today - 1 or claimedToday
		local streak = if continuing then profile.daily.streak else 0
		local nextIndex = if claimedToday then nil else (streak % #Rewards.daily) + 1
		for day, reward in Rewards.daily do
			local done = day
				<= (if claimedToday then ((streak - 1) % #Rewards.daily) + 1 else streak % #Rewards.daily)
			local card = Kit.panel({
				Color = if day == nextIndex then C.GreenDark elseif done then C.PanelDark else C.Panel,
				LayoutOrder = day,
				Parent = row,
			})
			if day == nextIndex then
				Kit.stroke(card, C.Yellow, 4)
			end
			Kit.label({
				Text = `DAY {day}`,
				Size = UDim2.new(1, -8, 0, 20),
				Position = UDim2.fromOffset(4, 12),
				MaxSize = 13,
				Parent = card,
			})
			Kit.label({
				Text = rewardText(reward),
				Size = UDim2.new(1, -8, 0, 60),
				Position = UDim2.fromOffset(4, 50),
				Wrapped = true,
				Color = if reward.kind == "gems" then C.Gem else C.Pink,
				MaxSize = 14,
				Parent = card,
			})
			if done then
				Kit.label({
					Text = "✔",
					Size = UDim2.new(1, 0, 0, 30),
					Position = UDim2.new(0, 0, 1, -40),
					Color = C.Green,
					MaxSize = 26,
					Parent = card,
				})
			end
		end
		Kit.setButton(
			claimButton,
			if claimedToday then "COME BACK TOMORROW" else "CLAIM",
			if claimedToday then C.PanelLight else C.Green
		)
		info.Text = `Streak: {streak} day{if streak == 1 then "" else "s"} — don't miss a day!`
	end
	local connection = State.watch({ "daily" }, render)
	return function()
		connection:Disconnect()
	end
end

local function buildGifts(container: Frame): () -> ()
	local grid =
		Kit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = container })
	Kit.grid(grid, UDim2.new(0.25, -8, 0.5, -8), 8)
	local alive = true
	local timers: { [number]: { label: TextLabel, button: TextButton } } = {}
	for index, gift in Rewards.playtime do
		local card = Kit.panel({ Color = C.Panel, LayoutOrder = index, Parent = grid })
		Kit.label({
			Text = "🎁",
			Size = UDim2.new(1, 0, 0, 50),
			Position = UDim2.fromOffset(0, 10),
			Stroke = false,
			MaxSize = 44,
			Parent = card,
		})
		Kit.label({
			Text = rewardText(gift.reward),
			Size = UDim2.new(1, -10, 0, 34),
			Position = UDim2.fromOffset(5, 66),
			Wrapped = true,
			MaxSize = 12,
			Parent = card,
		})
		local label = Kit.label({
			Text = "",
			Size = UDim2.new(1, -10, 0, 18),
			Position = UDim2.fromOffset(5, 104),
			Color = C.TextDim,
			MaxSize = 12,
			Parent = card,
		})
		local button = Kit.button({
			Text = "CLAIM",
			Color = C.Green,
			Size = UDim2.new(1, -16, 0, 40),
			Position = UDim2.new(0, 8, 1, -48),
			Parent = card,
			OnClick = function()
				if not State.giftsClaimed[index] and State.sessionSeconds() >= gift.minutes * 60 then
					Net.event("ClaimGift"):FireServer(index)
				end
			end,
		})
		timers[index] = { label = label, button = button }
	end
	task.spawn(function()
		while alive do
			local session = State.sessionSeconds()
			for index, gift in Rewards.playtime do
				local entry = timers[index]
				local remaining = gift.minutes * 60 - session
				if State.giftsClaimed[index] then
					entry.label.Text = "Claimed"
					Kit.setButton(entry.button, "✔", C.PanelLight)
				elseif remaining <= 0 then
					entry.label.Text = "Ready!"
					Kit.setButton(entry.button, "CLAIM", C.Green)
				else
					entry.label.Text = Icons.time(remaining)
					Kit.setButton(entry.button, "WAIT", C.PanelDark)
				end
			end
			task.wait(0.5)
		end
	end)
	return function()
		alive = false
	end
end

local function buildCodes(container: Frame): () -> ()
	Kit.label({
		Text = "Enter a code (follow the game for new ones!)",
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, 30),
		Color = C.TextDim,
		MaxSize = 13,
		Parent = container,
	})
	local box = Kit.new("TextBox", {
		Text = "",
		PlaceholderText = "CODE",
		ClearTextOnFocus = false,
		Size = UDim2.fromOffset(460, 60),
		Position = UDim2.new(0.5, 0, 0, 80),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = C.Ink,
		TextColor3 = C.Paper,
		PlaceholderColor3 = C.TextDim,
		FontFace = Kit.pixelFont(),
		TextScaled = true,
		Parent = container,
	})
	Kit.corner(box)
	Kit.stroke(box, C.Yellow, 3)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 24, Parent = box })
	local busy = false
	Kit.button({
		Text = "REDEEM",
		Color = C.Green,
		Size = UDim2.fromOffset(260, 56),
		Position = UDim2.new(0.5, 0, 0, 160),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = container,
		OnClick = function()
			if busy or box.Text == "" then
				return
			end
			busy = true
			local ok, success, message = pcall(function()
				return Net.func("RedeemCode"):InvokeServer(box.Text)
			end)
			busy = false
			if ok then
				Toast.show(
					if typeof(message) == "string" then message else "Done",
					if success then "success" else "error"
				)
				if success then
					box.Text = ""
				end
			end
		end,
	})
	return function() end
end

local function build(body: Frame, tab: string?): () -> ()
	local tabs =
		Kit.new("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Parent = body })
	Kit.list(tabs, 10, true)
	local content = Kit.new("Frame", {
		Size = UDim2.new(1, 0, 1, -56),
		Position = UDim2.fromOffset(0, 56),
		BackgroundTransparency = 1,
		Parent = body,
	})
	local buttons: { [string]: TextButton } = {}
	local cleanup: () -> () = function() end
	local function show(name: string)
		cleanup()
		Kit.clear(content)
		for key, button in buttons do
			Kit.setButton(button, nil, if key == name then C.Red else C.PanelLight)
		end
		cleanup = if name == "gifts"
			then buildGifts(content)
			elseif name == "codes" then buildCodes(content)
			else buildDaily(content)
	end
	for _, info in { { "daily", "DAILY" }, { "gifts", "GIFTS" }, { "codes", "CODES" } } do
		buttons[info[1]] = Kit.button({
			Text = info[2],
			Color = C.PanelLight,
			Size = UDim2.fromOffset(180, 42),
			Parent = tabs,
			OnClick = function()
				show(info[1])
			end,
		})
	end
	show(if tab == "codes" or tab == "gifts" then tab else "daily")
	return function()
		cleanup()
	end
end

return {
	title = "REWARDS",
	color = C.Red,
	size = Vector2.new(920, 560),
	build = build,
}
