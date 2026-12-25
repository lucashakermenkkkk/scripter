--!strict
-- Robux store (game passes, developer products) and the gem potion shop.
-- Passes/products with id 0 are not created yet: in Studio they can be
-- simulated through the admin command, in live servers they show "SOON".

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Shop = require(Shared.Config.Shop)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Toast = require(script.Parent.Parent.Toast)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors
local player = Players.LocalPlayer

local ICONS: { [string]: string } = {
	icon_vip = "👑",
	icon_coin = "$",
	icon_pickaxe = "⛏️",
	icon_paw = "🐾",
	icon_clover = "🍀",
	icon_egg = "🥚",
	icon_sell = "💰",
	icon_chest = "📦",
	icon_gem = "💎",
	icon_potion = "🧪",
}

-- Luck (and coins, which buy eggs) can't be sold where paid random items are
-- restricted; the server refuses them too.
local function blocked(item: { paidRandom: boolean? }): boolean
	return item.paidRandom == true and player:GetAttribute("PaidRandomAllowed") ~= true
end

local function buy(kind: string, key: string, id: number, item: { paidRandom: boolean? })
	if blocked(item) then
		Toast.show("Not available in your region", "info")
	elseif id > 0 then
		if kind == "pass" then
			MarketplaceService:PromptGamePassPurchase(player, id)
		else
			MarketplaceService:PromptProductPurchase(player, id)
		end
	elseif RunService:IsStudio() then
		Net.event("AdminCommand"):FireServer("simulate", key)
	else
		Toast.show("Coming soon!", "info")
	end
end

local function card(
	parent: Instance,
	order: number,
	icon: string,
	name: string,
	description: string,
	highlight: boolean
): Frame
	local frame = Kit.panel({
		Color = if highlight then C.GreenDark else C.Panel,
		LayoutOrder = order,
		Parent = parent,
	})
	if highlight then
		Kit.stroke(frame, C.Yellow, 4)
	end
	local iconHolder = Kit.new("Frame", {
		Size = UDim2.fromOffset(64, 64),
		Position = UDim2.new(0.5, 0, 0, 10),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = frame,
	})
	Kit.icon(icon, ICONS[icon] or "⭐", UDim2.fromScale(1, 1), iconHolder)
	Kit.label({
		Text = name,
		Size = UDim2.new(1, -12, 0, 20),
		Position = UDim2.fromOffset(6, 80),
		MaxSize = 13,
		Parent = frame,
	})
	Kit.label({
		Text = description,
		Size = UDim2.new(1, -16, 0, 46),
		Position = UDim2.fromOffset(8, 104),
		Wrapped = true,
		Body = true,
		Color = C.TextDim,
		MaxSize = 14,
		Parent = frame,
	})
	return frame
end

local function buildPasses(container: Frame, focus: string?): () -> ()
	local grid = Kit.scroll({ Size = UDim2.fromScale(1, 1), Parent = container })
	Kit.grid(grid, UDim2.new(0.25, -8, 0, 214), 8)
	Kit.padding(grid, 4)
	local function render()
		Kit.clear(grid, true)
		for index, pass in Shop.passes do
			local owned = State.hasPass(pass.key)
			local frame = card(grid, index, pass.icon, pass.name, pass.description, focus == pass.key)
			Kit.button({
				Text = if owned
					then "OWNED"
					elseif blocked(pass) then "UNAVAILABLE"
					elseif pass.id == 0 and not RunService:IsStudio() then "SOON"
					else `R$ {pass.robux}`,
				Color = if owned or blocked(pass) then C.PanelLight else C.Green,
				Size = UDim2.new(1, -16, 0, 44),
				Position = UDim2.new(0, 8, 1, -52),
				Parent = frame,
				OnClick = function()
					if not owned then
						buy("pass", pass.key, pass.id, pass)
					end
				end,
			})
		end
	end
	local connection = State.onStats(function()
		render()
	end)
	render()
	return function()
		connection:Disconnect()
	end
end

local function buildProducts(container: Frame): () -> ()
	local grid = Kit.scroll({ Size = UDim2.fromScale(1, 1), Parent = container })
	Kit.grid(grid, UDim2.new(0.25, -8, 0, 214), 8)
	Kit.padding(grid, 4)
	for index, product in Shop.products do
		local frame = card(grid, index, product.icon, product.name, product.description, false)
		Kit.button({
			Text = if blocked(product)
				then "UNAVAILABLE"
				elseif product.id == 0 and not RunService:IsStudio() then "SOON"
				else `R$ {product.robux}`,
			Color = if blocked(product) then C.PanelLight else C.Green,
			Size = UDim2.new(1, -16, 0, 44),
			Position = UDim2.new(0, 8, 1, -52),
			Parent = frame,
			OnClick = function()
				buy("product", product.key, product.id, product)
			end,
		})
	end
	return function() end
end

local function buildPotions(container: Frame): () -> ()
	local list =
		Kit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = container })
	Kit.list(list, 10)
	local function render()
		local profile = State.profile
		if not profile then
			return
		end
		Kit.clear(list, true)
		local now = Workspace:GetServerTimeNow()
		for index, potion in Shop.potions do
			local owned = profile.potions[potion.id] or 0
			local expiry = profile.boosts[potion.id]
			local row = Kit.panel({
				Size = UDim2.new(1, 0, 0, 96),
				Color = Kit.shade(potion.color, 0.4),
				LayoutOrder = index,
				Parent = list,
			})
			local bottle = Kit.new("Frame", {
				Size = UDim2.fromOffset(40, 56),
				Position = UDim2.fromOffset(20, 20),
				BackgroundColor3 = potion.color,
				Parent = row,
			})
			Kit.corner(bottle, 8)
			Kit.stroke(bottle, C.Ink, 3)
			Kit.label({
				Text = `{potion.name}  (x{owned})`,
				Size = UDim2.new(1, -420, 0, 24),
				Position = UDim2.fromOffset(80, 18),
				Align = Enum.TextXAlignment.Left,
				MaxSize = 16,
				Parent = row,
			})
			Kit.label({
				Text = potion.description
					.. (if expiry and expiry > now then `  ·  active {Icons.time(expiry - now)}` else ""),
				Size = UDim2.new(1, -420, 0, 20),
				Position = UDim2.fromOffset(80, 54),
				Align = Enum.TextXAlignment.Left,
				Color = C.TextDim,
				MaxSize = 12,
				Parent = row,
			})
			Kit.button({
				Text = if blocked(potion) then "UNAVAILABLE" else `BUY 💎{potion.gemPrice}`,
				Color = if blocked(potion)
					then C.PanelLight
					elseif profile.gems >= potion.gemPrice then C.Blue
					else C.RedDark,
				Size = UDim2.fromOffset(160, 50),
				Position = UDim2.new(1, -184, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Parent = row,
				OnClick = function()
					Net.event("BuyPotion"):FireServer(potion.id)
				end,
			})
			Kit.button({
				Text = "USE",
				Color = if owned > 0 then C.Green else C.PanelLight,
				Size = UDim2.fromOffset(150, 50),
				Position = UDim2.new(1, -16, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Parent = row,
				OnClick = function()
					if owned > 0 then
						Net.event("UsePotion"):FireServer(potion.id)
					end
				end,
			})
		end
	end
	local connection = State.watch({ "potions", "boosts", "gems" }, render)
	return function()
		connection:Disconnect()
	end
end

local function build(body: Frame, focus: string?): () -> ()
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
			Kit.setButton(button, nil, if key == name then C.Green else C.PanelLight)
		end
		if name == "products" then
			cleanup = buildProducts(content)
		elseif name == "potions" then
			cleanup = buildPotions(content)
		else
			cleanup = buildPasses(content, focus)
		end
	end
	for _, info in { { "passes", "PASSES" }, { "products", "GEMS & BOOSTS" }, { "potions", "POTIONS" } } do
		buttons[info[1]] = Kit.button({
			Text = info[2],
			Color = C.PanelLight,
			Size = UDim2.fromOffset(240, 42),
			Parent = tabs,
			OnClick = function()
				show(info[1])
			end,
		})
	end
	show("passes")
	return function()
		cleanup()
	end
end

return {
	title = "STORE",
	color = C.Green,
	size = Vector2.new(1060, 640),
	build = build,
}
