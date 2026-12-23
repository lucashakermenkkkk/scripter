--!strict
-- World map: unlock worlds in order (coins + rebirth gates) and travel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Worlds = require(Shared.Config.Worlds)
local Formulas = require(Shared.Util.Formulas)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Windows = require(script.Parent.Parent.Windows)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

local function build(body: Frame, focus: string?): () -> ()
	local list = Kit.scroll({ Size = UDim2.fromScale(1, 1), Parent = body })
	Kit.list(list, 8)
	Kit.padding(list, 4)

	local function render()
		local profile = State.profile
		if not profile then
			return
		end
		Kit.clear(list, true)
		local hub = Kit.panel({
			Size = UDim2.new(1, -12, 0, 70),
			Color = C.PanelLight,
			LayoutOrder = 0,
			Parent = list,
		})
		Kit.label({
			Text = "PIXEL HUB — eggs, forge, temple, shrine, leaderboards",
			Size = UDim2.new(1, -240, 0, 22),
			Position = UDim2.fromOffset(16, 24),
			Align = Enum.TextXAlignment.Left,
			MaxSize = 13,
			Parent = hub,
		})
		Kit.button({
			Text = "GO",
			Color = C.Blue,
			Size = UDim2.fromOffset(180, 50),
			Position = UDim2.new(1, -12, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Parent = hub,
			OnClick = function()
				Net.event("Travel"):FireServer(Worlds.HUB_ID)
				Windows.close()
			end,
		})
		local previousUnlocked = true
		for _, world in Worlds.list do
			local unlocked = profile.worlds[world.id] == true
			local row = Kit.panel({
				Size = UDim2.new(1, -12, 0, 92),
				Color = if unlocked then Kit.shade(world.theme.ground, 0.55) else C.PanelDark,
				LayoutOrder = world.index,
				Parent = list,
			})
			if focus == world.id then
				Kit.stroke(row, C.Yellow, 4)
			end
			local swatch = Kit.new("Frame", {
				Size = UDim2.fromOffset(64, 64),
				Position = UDim2.fromOffset(14, 14),
				BackgroundColor3 = world.theme.ground,
				Parent = row,
			})
			Kit.corner(swatch)
			Kit.stroke(swatch, C.Ink, 3)
			Kit.new("Frame", {
				Size = UDim2.fromScale(1, 0.45),
				Position = UDim2.fromScale(0, 0.55),
				BackgroundColor3 = world.theme.groundSide,
				BorderSizePixel = 0,
				Parent = swatch,
			})
			Kit.label({
				Text = `{world.index}. {world.name}`,
				Size = UDim2.new(1, -330, 0, 24),
				Position = UDim2.fromOffset(92, 18),
				Align = Enum.TextXAlignment.Left,
				Color = world.theme.accent,
				MaxSize = 16,
				Parent = row,
			})
			local requirement = if world.minRebirths > 0 then `  ·  ♻ {world.minRebirths}+` else ""
			Kit.label({
				Text = if unlocked then "Unlocked" else `$ {Icons.num(world.unlockCost)}{requirement}`,
				Size = UDim2.new(1, -330, 0, 18),
				Position = UDim2.fromOffset(92, 52),
				Align = Enum.TextXAlignment.Left,
				Color = C.TextDim,
				MaxSize = 12,
				Parent = row,
			})
			local text: string
			local color: Color3
			local action: (() -> ())?
			if unlocked then
				text, color = "TRAVEL", C.Blue
				action = function()
					Net.event("Travel"):FireServer(world.id)
					Windows.close()
				end
			elseif previousUnlocked then
				local ok, reason = Formulas.canUnlockWorld(world.id, profile.coins, profile.rebirths)
				text = if ok then "UNLOCK" else (reason or "LOCKED")
				color = if ok then C.Green else C.RedDark
				if ok then
					action = function()
						Net.event("UnlockWorld"):FireServer(world.id)
					end
				end
			else
				text, color = "LOCKED", C.PanelDark
			end
			Kit.button({
				Text = text,
				Color = color,
				Size = UDim2.fromOffset(220, 56),
				Position = UDim2.new(1, -12, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				MaxSize = if #text > 10 then 10 else 16,
				Parent = row,
				OnClick = function()
					if action then
						action()
					end
				end,
			})
			previousUnlocked = unlocked
		end
	end

	local connection = State.watch({ "worlds", "coins", "rebirths" }, render)
	return function()
		connection:Disconnect()
	end
end

return {
	title = "WORLDS",
	color = C.Blue,
	size = Vector2.new(860, 620),
	build = build,
}
