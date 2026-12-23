--!strict
-- Egg stand: odds with the player's current luck (hatchOdds is the same pure
-- function the server rolls with), Hatch x1 / x3 and Auto Hatch. The server
-- re-checks distance, price, rebirths, storage and region policy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Eggs = require(Shared.Config.Eggs)
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local Secrets = require(Shared.Config.Secrets)
local Formulas = require(Shared.Util.Formulas)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Reveal = require(script.Parent.Parent.Reveal)
local Toast = require(script.Parent.Parent.Toast)
local Windows = require(script.Parent.Parent.Windows)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

local hatching = false

local function hatch(eggId: string, count: number): boolean
	if hatching or Reveal.busy() then
		return false
	end
	hatching = true
	local ok, success, result = pcall(function()
		return Net.func("HatchEgg"):InvokeServer(eggId, count)
	end)
	hatching = false
	if not ok then
		return false
	end
	if success ~= true or typeof(result) ~= "table" then
		if typeof(result) == "string" then
			Toast.show(result, "error")
		end
		return false
	end
	local entries = {}
	for _, entry in result do
		table.insert(entries, {
			petId = entry.petId,
			tier = 0,
			level = entry.level or 1,
			chance = entry.chance,
			size = entry.size,
		})
	end
	Reveal.play(entries, eggId)
	return true
end

local function build(body: Frame, eggId: string): () -> ()
	local egg = Eggs.byId[eggId]
	if not egg then
		return function() end
	end
	local alive = true
	local auto = false

	local left = Kit.panel({ Size = UDim2.fromScale(0.38, 1), Color = C.PanelDark, Parent = body })
	local preview = Kit.new("Frame", {
		Size = UDim2.new(1, -20, 0, 230),
		Position = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1,
		Parent = left,
	})
	Icons.egg(egg.id, UDim2.fromScale(1, 1), preview, true)
	Kit.label({
		Text = egg.name,
		Size = UDim2.new(1, -20, 0, 26),
		Position = UDim2.fromOffset(10, 246),
		MaxSize = 18,
		Parent = left,
	})
	local priceText = if egg.currency == "gems"
		then `💎 {Icons.num(egg.price)}`
		else `$ {Icons.num(egg.price)}`
	Kit.label({
		Text = priceText .. (if egg.minRebirths > 0 then `  ·  ♻ {egg.minRebirths}+` else ""),
		Size = UDim2.new(1, -20, 0, 20),
		Position = UDim2.fromOffset(10, 276),
		Color = if egg.currency == "gems" then C.Gem else C.Coin,
		MaxSize = 14,
		Parent = left,
	})
	local luckLabel = Kit.label({
		Text = "",
		Size = UDim2.new(1, -20, 0, 18),
		Position = UDim2.fromOffset(10, 302),
		Color = C.Green,
		MaxSize = 11,
		Parent = left,
	})

	local sizes = {}
	for _, size in Pets.SIZES do
		if size.id > 0 then
			table.insert(sizes, `{size.name} {Icons.chance(size.chance)} (x{size.multiplier})`)
		end
	end
	Kit.label({
		Name = "SizeOdds",
		Text = table.concat(sizes, "   "),
		Size = UDim2.new(1, -20, 0, 18),
		Position = UDim2.fromOffset(10, 326),
		Color = C.Pink,
		MaxSize = 11,
		Parent = left,
	})

	local buttons = Kit.new("Frame", {
		Size = UDim2.new(1, -20, 0, 160),
		Position = UDim2.new(0, 10, 1, -170),
		BackgroundTransparency = 1,
		Parent = left,
	})
	Kit.list(buttons, 8)
	Kit.button({
		Text = "HATCH x1",
		Color = C.Green,
		Size = UDim2.new(1, 0, 0, 48),
		LayoutOrder = 1,
		Parent = buttons,
		OnClick = function()
			task.spawn(hatch, egg.id, 1)
		end,
	})
	Kit.button({
		Text = if State.hasPass("tripleHatch") then "HATCH x3" else "HATCH x3 🔒",
		Color = C.Blue,
		Size = UDim2.new(1, 0, 0, 48),
		LayoutOrder = 2,
		Parent = buttons,
		OnClick = function()
			if State.hasPass("tripleHatch") then
				task.spawn(hatch, egg.id, 3)
			else
				Windows.open("Store", "tripleHatch")
			end
		end,
	})
	local autoButton: TextButton
	autoButton = Kit.button({
		Text = "AUTO: OFF",
		Color = C.PanelLight,
		Size = UDim2.new(1, 0, 0, 48),
		LayoutOrder = 3,
		Parent = buttons,
		OnClick = function()
			auto = not auto
			Kit.setButton(
				autoButton,
				if auto then "AUTO: ON" else "AUTO: OFF",
				if auto then C.Orange else C.PanelLight
			)
			if auto then
				task.spawn(function()
					while alive and auto do
						local count = if State.hasPass("tripleHatch") then 3 else 1
						if not hatch(egg.id, count) then
							auto = false
							if alive then
								Kit.setButton(autoButton, "AUTO: OFF", C.PanelLight)
							end
							break
						end
						task.wait(0.4)
					end
				end)
			end
		end,
	})

	local odds = Kit.scroll({
		Size = UDim2.new(0.62, -12, 1, 0),
		Position = UDim2.new(0.38, 12, 0, 0),
		Parent = body,
	})
	Kit.list(odds, 6)
	Kit.padding(odds, 4)

	local function renderOdds()
		local stats = State.stats
		local profile = State.profile
		local luck = if stats then stats.luck else 1
		local resonance = Formulas.isResonanceMinute(Workspace:GetServerTimeNow())
		if resonance then
			luck *= Secrets.RESONANCE_LUCK
		end
		luckLabel.Text = `Luck {Icons.mult(luck)}{if resonance then "  * :46" else ""}`
		Kit.clear(odds, true)
		local list = Formulas.hatchOdds(egg.id, luck)
		table.sort(list, function(a, b)
			return a.chance > b.chance
		end)
		for index, entry in list do
			local def = Pets.byId[entry.petId]
			if not def then
				continue
			end
			local rarity = Rarities.level(def.level)
			local known = profile ~= nil and profile.petIndex[entry.petId] == true
			local row = Kit.panel({
				Size = UDim2.new(1, -12, 0, 70),
				Color = Kit.shade(rarity.color, 0.28),
				LayoutOrder = index,
				Parent = odds,
			})
			local iconHolder = Kit.new("Frame", {
				Size = UDim2.fromOffset(62, 62),
				Position = UDim2.fromOffset(4, 4),
				BackgroundTransparency = 1,
				Parent = row,
			})
			Icons.pet(def.id, 0, def.level, UDim2.fromScale(1, 1), iconHolder)
			Kit.label({
				Text = def.name .. (if known then "" else "  (new!)"),
				Size = UDim2.new(1, -200, 0, 22),
				Position = UDim2.fromOffset(74, 10),
				Align = Enum.TextXAlignment.Left,
				MaxSize = 14,
				Parent = row,
			})
			Kit.label({
				Text = `{Icons.levelText(def.level)}  ·  {Icons.mult(1 + def.boost)}`,
				Size = UDim2.new(1, -200, 0, 18),
				Position = UDim2.fromOffset(74, 38),
				Align = Enum.TextXAlignment.Left,
				Color = rarity.color,
				MaxSize = 11,
				Parent = row,
			})
			Kit.label({
				Text = Icons.chance(entry.chance),
				Size = UDim2.fromOffset(120, 26),
				Position = UDim2.new(1, -10, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Align = Enum.TextXAlignment.Right,
				Color = C.Yellow,
				MaxSize = 16,
				Parent = row,
			})
		end
	end

	local connection = State.onStats(function()
		renderOdds()
	end)
	renderOdds()
	return function()
		alive = false
		auto = false
		connection:Disconnect()
	end
end

return {
	title = "EGG",
	color = C.Yellow,
	size = Vector2.new(980, 600),
	build = build,
}
