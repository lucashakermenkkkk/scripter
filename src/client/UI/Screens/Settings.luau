--!strict
-- Player settings (saved on the server profile).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Kit = require(script.Parent.Parent.Kit)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

local OPTIONS = {
	{ key = "music", label = "Music" },
	{ key = "sfx", label = "Sound effects" },
	{ key = "lowGraphics", label = "Low graphics (phones)" },
	{ key = "hideOtherPets", label = "Hide other players' pets" },
}

local function build(body: Frame): () -> ()
	local list = Kit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = body })
	Kit.list(list, 10)
	local function render()
		local profile = State.profile
		if not profile then
			return
		end
		Kit.clear(list, true)
		for index, option in OPTIONS do
			local value = (profile.settings :: any)[option.key] == true
			local row = Kit.panel({
				Size = UDim2.new(1, 0, 0, 70),
				Color = C.PanelDark,
				LayoutOrder = index,
				Parent = list,
			})
			Kit.label({
				Text = option.label,
				Size = UDim2.new(1, -220, 0, 24),
				Position = UDim2.fromOffset(16, 23),
				Align = Enum.TextXAlignment.Left,
				MaxSize = 15,
				Parent = row,
			})
			Kit.button({
				Text = if value then "ON" else "OFF",
				Color = if value then C.Green else C.Red,
				Size = UDim2.fromOffset(150, 50),
				Position = UDim2.new(1, -12, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Parent = row,
				OnClick = function()
					Net.event("SetSetting"):FireServer(option.key, not value)
				end,
			})
		end
	end
	local connection = State.watch({ "settings" }, render)
	return function()
		connection:Disconnect()
	end
end

return {
	title = "SETTINGS",
	color = C.PanelLight,
	size = Vector2.new(640, 420),
	build = build,
}
