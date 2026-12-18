--!strict
-- Pickaxe and backpack shop. Tiers must be bought in order; prices shown
-- already include the Haggler skill discount (the server recomputes it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Tools = require(Shared.Config.Tools)
local Formulas = require(Shared.Util.Formulas)
local PickaxeModels = require(Shared.Models.PickaxeModels)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

local function toolPreview(tier: number, parent: Instance)
	local tool = PickaxeModels.buildTool(tier)
	local model = Instance.new("Model")
	for _, child in tool:GetChildren() do
		child.Parent = model
	end
	tool:Destroy()
	local viewport = Kit.viewport(model, UDim2.fromOffset(84, 84), parent, false)
	viewport.Position = UDim2.fromOffset(8, 8)
end

local function bagPreview(color: Color3, parent: Instance)
	local bag = Kit.new("Frame", {
		Size = UDim2.fromOffset(54, 60),
		Position = UDim2.fromOffset(23, 20),
		BackgroundColor3 = color,
		Parent = parent,
	})
	Kit.corner(bag, 6)
	Kit.stroke(bag, C.Ink, 3)
	local flap = Kit.new("Frame", {
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundColor3 = Kit.shade(color, 0.7),
		Parent = bag,
	})
	Kit.corner(flap, 4)
end

local function build(body: Frame, kind: string?): () -> ()
	local tab = if kind == "backpack" then "backpack" else "pickaxe"
	local tabs =
		Kit.new("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, Parent = body })
	Kit.list(tabs, 10, true)
	local list =
		Kit.scroll({ Size = UDim2.new(1, 0, 1, -56), Position = UDim2.fromOffset(0, 56), Parent = body })
	Kit.list(list, 8)
	Kit.padding(list, 4)

	local tabButtons: { [string]: TextButton } = {}

	local function render()
		local profile = State.profile
		if not profile then
			return
		end
		for name, button in tabButtons do
			Kit.setButton(button, nil, if name == tab then C.Blue else C.PanelLight)
		end
		Kit.clear(list, true)
		local discount = Formulas.skillEffects(profile.skills, profile.rebirths).discount
		local owned = if tab == "pickaxe" then profile.pickaxe else profile.backpack
		local entries: { any } = if tab == "pickaxe" then Tools.pickaxes else Tools.backpacks
		for _, entry in entries do
			local price = Formulas.discounted(entry.price, discount)
			local row = Kit.panel({
				Size = UDim2.new(1, -12, 0, 100),
				Color = if entry.tier <= owned then C.PanelDark else C.Panel,
				LayoutOrder = entry.tier,
				Parent = list,
			})
			if tab == "pickaxe" then
				toolPreview(entry.tier, row)
			else
				bagPreview(entry.color, row)
			end
			Kit.label({
				Text = entry.name,
				Size = UDim2.new(0.5, 0, 0, 26),
				Position = UDim2.fromOffset(106, 14),
				Align = Enum.TextXAlignment.Left,
				MaxSize = 18,
				Parent = row,
			})
			local detail = if tab == "pickaxe"
				then `Power {Icons.num(entry.power)}  ·  {entry.speed} swings/s`
				else `Holds {Icons.num(entry.capacity)} ores (before bonuses)`
			Kit.label({
				Text = detail,
				Size = UDim2.new(0.5, 0, 0, 20),
				Position = UDim2.fromOffset(106, 50),
				Align = Enum.TextXAlignment.Left,
				Color = C.TextDim,
				MaxSize = 12,
				Parent = row,
			})
			local buttonText: string
			local color: Color3
			if entry.tier <= owned then
				buttonText = if entry.tier == owned then "EQUIPPED" else "OWNED"
				color = C.PanelLight
			elseif entry.tier == owned + 1 then
				buttonText = if price == 0 then "FREE" else `🪙 {Icons.num(price)}`
				color = if profile.coins >= price then C.Green else C.RedDark
			else
				buttonText = "LOCKED"
				color = C.PanelDark
			end
			Kit.button({
				Text = buttonText,
				Color = color,
				Size = UDim2.fromOffset(200, 54),
				Position = UDim2.new(1, -14, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Parent = row,
				OnClick = function()
					if entry.tier == owned + 1 then
						Net.event(if tab == "pickaxe" then "BuyPickaxe" else "BuyBackpack")
							:FireServer(entry.tier)
					end
				end,
			})
		end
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
				render()
			end,
		})
	end

	local connection = State.watch({ "coins", "pickaxe", "backpack", "skills" }, render)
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
