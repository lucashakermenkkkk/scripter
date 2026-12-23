--!strict
-- World map: unlock worlds in order (coins + rebirth gates) and travel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AssetIds = require(Shared.AssetIds)
local Net = require(Shared.Net)
local Worlds = require(Shared.Config.Worlds)
local Formulas = require(Shared.Util.Formulas)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Windows = require(script.Parent.Parent.Windows)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

local PICTURE = Vector2.new(112, 72)

-- A photo of the zone (assets/images/world_<id>.png, taken in the game); its
-- ground colours stand in until the picture is there.
local function picture(zone: string, theme: Worlds.WorldTheme, unlocked: boolean, parent: Instance)
	local holder = Kit.new("Frame", {
		Name = "Picture",
		Size = UDim2.fromOffset(PICTURE.X, PICTURE.Y),
		Position = UDim2.new(0, 10, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = theme.ground,
		Parent = parent,
	})
	Kit.corner(holder)
	Kit.stroke(holder, C.Ink, 3)
	local image = AssetIds.images["world_" .. zone]
	if image and image ~= "" then
		local photo = Kit.new("ImageLabel", {
			Image = image,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Crop,
			ImageColor3 = if unlocked then Color3.new(1, 1, 1) else Color3.fromRGB(150, 150, 165),
			Parent = holder,
		})
		Kit.corner(photo)
	end
end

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
			Size = UDim2.new(1, -12, 0, 92),
			Color = C.PanelLight,
			LayoutOrder = 0,
			Parent = list,
		})
		picture(Worlds.HUB_ID, Worlds.HUB_THEME, true, hub)
		Kit.label({
			Text = "Pixel Hub",
			Size = UDim2.new(1, -374, 0, 24),
			Position = UDim2.fromOffset(136, 18),
			Align = Enum.TextXAlignment.Left,
			Color = C.Yellow,
			MaxSize = 16,
			Parent = hub,
		})
		Kit.label({
			Text = "Rare eggs, forge, temple",
			Size = UDim2.new(1, -374, 0, 18),
			Position = UDim2.fromOffset(136, 52),
			Align = Enum.TextXAlignment.Left,
			Color = C.TextDim,
			MaxSize = 12,
			Parent = hub,
		})
		Kit.button({
			Text = "GO",
			Color = C.Blue,
			Size = UDim2.fromOffset(220, 56),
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
			picture(world.id, world.theme, unlocked, row)
			Kit.label({
				Text = `{world.index}. {world.name}`,
				Size = UDim2.new(1, -374, 0, 24),
				Position = UDim2.fromOffset(136, 18),
				Align = Enum.TextXAlignment.Left,
				Color = world.theme.accent:Lerp(Color3.new(1, 1, 1), 0.4),
				MaxSize = 16,
				Parent = row,
			})
			local requirement = if world.minRebirths > 0 then `  ·  ♻ {world.minRebirths}+` else ""
			Kit.label({
				Text = if unlocked then "Unlocked" else `$ {Icons.num(world.unlockCost)}{requirement}`,
				Size = UDim2.new(1, -374, 0, 18),
				Position = UDim2.fromOffset(136, 52),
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
