--!strict
-- Pickaxe and backpack shop, five of each per world. Any better tier can be
-- bought once its world is open; prices shown already include the Haggler skill discount (the server recomputes it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Tools = require(Shared.Config.Tools)
local Formulas = require(Shared.Util.Formulas)
local Worlds = require(Shared.Config.Worlds)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

type Row = { tier: number, price: number, panel: Frame, button: TextButton }

local HEADER_HEIGHT = 40
local ROW_HEIGHT = 100
local GAP = 8

local function build(body: Frame, kind: string?): () -> ()
	local tab = if kind == "backpack" then "backpack" else "pickaxe"
	local tabs =
		Kit.new("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, Parent = body })
	Kit.list(tabs, 10, true)
	local list =
		Kit.scroll({ Size = UDim2.new(1, 0, 1, -56), Position = UDim2.fromOffset(0, 56), Parent = body })
	Kit.list(list, GAP)
	Kit.padding(list, 4)

	local tabButtons: { [string]: TextButton } = {}
	local rows: { Row } = {}
	local headers: { { worldId: string, name: string, label: TextLabel } } = {}

	local function owned(): number
		local profile = State.profile
		return if not profile then 1 elseif tab == "pickaxe" then profile.pickaxe else profile.backpack
	end

	-- Prices, colours and locks; cheap enough to run on every coin change.
	local function refresh()
		local profile = State.profile
		if not profile then
			return
		end
		local current = owned()
		local discount = Formulas.skillEffects(profile.skills, profile.rebirths).discount
		for _, header in headers do
			header.label.Text = if profile.worlds[header.worldId]
				then header.name
				else `{header.name}  -  UNLOCK THIS WORLD FIRST`
		end
		for _, row in rows do
			local price = Formulas.discounted(row.price, discount)
			local world = Worlds.list[Tools.worldIndex(row.tier)]
			local text: string, color: Color3
			if row.tier <= current then
				text = if row.tier == current then "EQUIPPED" else "OWNED"
				color = C.PanelLight
			elseif not profile.worlds[world.id] then
				text = `🔒 {Icons.num(price)}`
				color = C.PanelDark
			else
				text = if price == 0 then "FREE" else `$ {Icons.num(price)}`
				color = if profile.coins >= price then C.Green else C.RedDark
			end
			Kit.setButton(row.button, text, color)
			row.panel.BackgroundColor3 = if row.tier <= current then C.PanelDark else C.Panel
		end
	end

	local function rebuild()
		for name, button in tabButtons do
			Kit.setButton(button, nil, if name == tab then C.Blue else C.PanelLight)
		end
		Kit.clear(list, true)
		table.clear(rows)
		table.clear(headers)
		local entries: { any } = if tab == "pickaxe" then Tools.pickaxes else Tools.backpacks
		for _, entry in entries do
			local world = Worlds.list[Tools.worldIndex(entry.tier)]
			if (entry.tier - 1) % Tools.PER_WORLD == 0 then
				local label = Kit.label({
					Text = "",
					Size = UDim2.new(1, -12, 0, HEADER_HEIGHT),
					Align = Enum.TextXAlignment.Left,
					Color = world.theme.accent:Lerp(Color3.new(1, 1, 1), 0.4),
					MaxSize = 18,
					Parent = list,
				})
				label.LayoutOrder = entry.tier * 2 - 1
				table.insert(headers, {
					worldId = world.id,
					name = `{world.index}. {string.upper(world.name)}`,
					label = label,
				})
			end
			local row = Kit.panel({
				Size = UDim2.new(1, -12, 0, ROW_HEIGHT),
				Color = C.Panel,
				LayoutOrder = entry.tier * 2,
				Parent = list,
			})
			local preview = if tab == "pickaxe"
				then Icons.pickaxe(entry.tier, UDim2.fromOffset(84, 84), row)
				else Icons.backpack(entry.tier, UDim2.fromOffset(84, 84), row)
			preview.Position = UDim2.fromOffset(8, 8)
			Kit.label({
				Text = entry.name,
				Size = UDim2.new(0.5, 0, 0, 26),
				Position = UDim2.fromOffset(106, 14),
				Align = Enum.TextXAlignment.Left,
				MaxSize = 18,
				Parent = row,
			})
			Kit.label({
				Text = if tab == "pickaxe"
					then `Power {Icons.num(entry.power)}  ·  {entry.speed} swings/s`
					else `Holds {Icons.num(entry.capacity)} ores (before bonuses)`,
				Size = UDim2.new(0.5, 0, 0, 20),
				Position = UDim2.fromOffset(106, 50),
				Align = Enum.TextXAlignment.Left,
				Color = C.TextDim,
				MaxSize = 12,
				Parent = row,
			})
			local button = Kit.button({
				Text = "",
				Color = C.PanelLight,
				Size = UDim2.fromOffset(200, 54),
				Position = UDim2.new(1, -14, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Parent = row,
				OnClick = function()
					if entry.tier > owned() then
						Net.event(if tab == "pickaxe" then "BuyPickaxe" else "BuyBackpack")
							:FireServer(entry.tier)
					end
				end,
			})
			table.insert(rows, { tier = entry.tier, price = entry.price, panel = row, button = button })
		end
		refresh()
		-- open at the item you own, with the next ones right below (measured
		-- after layout: the window is scaled to the screen)
		local mine = rows[owned()]
		task.defer(function()
			pcall(function()
				local offset = mine.panel.AbsolutePosition.Y - list.AbsolutePosition.Y
				list.CanvasPosition = Vector2.new(0, math.max(0, list.CanvasPosition.Y + offset - GAP))
			end)
		end)
	end

	for _, info in { { "pickaxe", "PICKAXES" }, { "backpack", "BACKPACKS" } } do
		local name = info[1]
		tabButtons[name] = Kit.button({
			Text = info[2],
			Size = UDim2.fromOffset(220, 44),
			Color = C.PanelLight,
			Parent = tabs,
			OnClick = function()
				tab = name
				rebuild()
			end,
		})
	end

	rebuild()
	local connection = State.watch({ "coins", "pickaxe", "backpack", "skills", "worlds" }, refresh)
	return function()
		connection:Disconnect()
	end
end

return {
	title = "SHOP",
	color = C.Blue,
	size = Vector2.new(820, 600),
	build = build,
}
