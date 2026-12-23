--!strict
-- Admin / QA panel (only visible when the server sets the Admin attribute;
-- every command is re-authorised on the server).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Kit = require(script.Parent.Parent.Kit)

local C = Kit.Colors

local QUICK: { { label: string, args: { any } } } = {
	{ label = "+1M coins", args = { "coins", 1_000_000 } },
	{ label = "+1T coins", args = { "coins", 1e12 } },
	{ label = "+1K gems", args = { "gems", 1000 } },
	{ label = "Rebirths = 5", args = { "rebirths", 5 } },
	{ label = "Rebirths = 46", args = { "rebirths", 46 } },
	{ label = "Letters: THE WORD", args = { "letters" } },
	{ label = "Unlock all", args = { "unlockall" } },
	{ label = "Meteor", args = { "event", "meteor" } },
	{ label = "Golden hour", args = { "event", "golden" } },
	{ label = "Gem rush", args = { "event", "gemrush" } },
	{ label = "Lucky hour", args = { "event", "lucky" } },
	{ label = "Skip tutorial", args = { "tutorial" } },
	{ label = "Reset unique", args = { "resetunique" } },
}

local function build(body: Frame): () -> ()
	local grid =
		Kit.new("Frame", { Size = UDim2.new(1, 0, 1, -80), BackgroundTransparency = 1, Parent = body })
	Kit.grid(grid, UDim2.new(0.25, -8, 0, 52), 8)
	for index, entry in QUICK do
		Kit.button({
			Text = entry.label,
			Color = C.Red,
			LayoutOrder = index,
			MaxSize = 12,
			Parent = grid,
			OnClick = function()
				Net.event("AdminCommand"):FireServer(table.unpack(entry.args))
			end,
		})
	end
	local box = Kit.new("TextBox", {
		Text = "",
		PlaceholderText = "command args…  (e.g. pet pneumo 0 46, tp frost)",
		ClearTextOnFocus = false,
		Size = UDim2.new(1, -170, 0, 56),
		Position = UDim2.new(0, 0, 1, -60),
		BackgroundColor3 = C.Ink,
		TextColor3 = C.Paper,
		PlaceholderColor3 = C.TextDim,
		FontFace = Kit.bodyFont(),
		TextScaled = true,
		Parent = body,
	})
	Kit.corner(box)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 20, Parent = box })
	Kit.button({
		Text = "RUN",
		Color = C.Green,
		Size = UDim2.fromOffset(160, 56),
		Position = UDim2.new(1, 0, 1, -60),
		AnchorPoint = Vector2.new(1, 0),
		Parent = body,
		OnClick = function()
			local parts = string.split(box.Text, " ")
			local args: { any } = {}
			for _, part in parts do
				if part ~= "" then
					table.insert(args, tonumber(part) or part)
				end
			end
			if #args > 0 then
				Net.event("AdminCommand"):FireServer(table.unpack(args))
			end
		end,
	})
	return function() end
end

return {
	title = "ADMIN",
	color = C.Red,
	size = Vector2.new(900, 420),
	build = build,
}
