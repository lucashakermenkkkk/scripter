--!strict
-- Daily quests (3 per day, scaled to your best world) and the tutorial step.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Rewards = require(Shared.Config.Rewards)
local Formulas = require(Shared.Util.Formulas)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

local function questText(kind: string, target: number): string
	for _, template in Rewards.quests do
		if template.kind == kind then
			return (string.gsub(template.text, "%%s", Icons.num(target)))
		end
	end
	return kind
end

local function build(body: Frame): () -> ()
	local list =
		Kit.new("Frame", { Size = UDim2.new(1, 0, 1, -40), BackgroundTransparency = 1, Parent = body })
	Kit.list(list, 12)
	local resetLabel = Kit.label({
		Text = "",
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.new(0, 0, 1, -22),
		Color = C.TextDim,
		MaxSize = 12,
		Parent = body,
	})

	local function render()
		local profile = State.profile
		if not profile then
			return
		end
		Kit.clear(list, true)
		for index, quest in profile.quests.list do
			local done = quest.progress >= quest.target
			local row = Kit.panel({
				Size = UDim2.new(1, 0, 0, 110),
				Color = if quest.claimed then C.PanelDark else C.Panel,
				LayoutOrder = index,
				Parent = list,
			})
			Kit.label({
				Text = questText(quest.kind, quest.target),
				Size = UDim2.new(1, -240, 0, 26),
				Position = UDim2.fromOffset(16, 16),
				Align = Enum.TextXAlignment.Left,
				MaxSize = 16,
				Parent = row,
			})
			local bar = Kit.bar({
				Size = UDim2.new(1, -260, 0, 26),
				Position = UDim2.fromOffset(16, 60),
				Color = if done then C.Green else C.Yellow,
				Parent = row,
			})
			bar.set(
				quest.progress / math.max(1, quest.target),
				`{Icons.num(math.min(quest.progress, quest.target))} / {Icons.num(quest.target)}`
			)
			Kit.button({
				Text = if quest.claimed
					then "CLAIMED"
					elseif done then `CLAIM 💎{quest.reward}`
					else `💎 {quest.reward}`,
				Color = if quest.claimed then C.PanelLight elseif done then C.Green else C.PanelDark,
				Size = UDim2.fromOffset(210, 56),
				Position = UDim2.new(1, -16, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Parent = row,
				OnClick = function()
					if done and not quest.claimed then
						Net.event("ClaimQuest"):FireServer(index)
					end
				end,
			})
		end
		if profile.tutorial <= #Rewards.tutorial then
			local step = Rewards.tutorial[profile.tutorial]
			local row = Kit.panel({
				Size = UDim2.new(1, 0, 0, 70),
				Color = C.OrangeDark,
				LayoutOrder = 10,
				Parent = list,
			})
			Kit.label({
				Text = `Tutorial {profile.tutorial}/{#Rewards.tutorial}: {step.text}  (+50 💎 at the end)`,
				Size = UDim2.new(1, -32, 1, -20),
				Position = UDim2.fromOffset(16, 10),
				Align = Enum.TextXAlignment.Left,
				Wrapped = true,
				MaxSize = 13,
				Parent = row,
			})
		end
	end

	local alive = true
	task.spawn(function()
		while alive do
			local now = Workspace:GetServerTimeNow()
			local nextDay = (Formulas.dayNumber(now) + 1) * 86400
			resetLabel.Text = `New quests in {Icons.time(nextDay - now)}`
			task.wait(1)
		end
	end)
	local connection = State.watch({ "quests", "tutorial" }, render)
	return function()
		alive = false
		connection:Disconnect()
	end
end

return {
	title = "DAILY QUESTS",
	color = C.Yellow,
	size = Vector2.new(860, 560),
	build = build,
}
