--!strict
-- Rebirth: reset coins, tools and ores for +0.5x earnings, gems, a skill
-- point and access to the temple's rebirth eggs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Eggs = require(Shared.Config.Eggs)
local SkillTree = require(Shared.Config.SkillTree)
local Formulas = require(Shared.Util.Formulas)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Windows = require(script.Parent.Parent.Windows)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

local function build(body: Frame): () -> ()
	local content =
		Kit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = body })

	local function render()
		local profile = State.profile
		if not profile then
			return
		end
		Kit.clear(content)
		local r = profile.rebirths
		local cost = Formulas.rebirthCost(r)
		local ready = profile.coins >= cost

		Kit.label({
			Text = `REBIRTH {r} → {r + 1}`,
			Size = UDim2.new(1, 0, 0, 34),
			Position = UDim2.fromOffset(0, 6),
			Color = C.Purple,
			MaxSize = 26,
			Parent = content,
		})
		local bar = Kit.bar({
			Size = UDim2.new(1, -40, 0, 34),
			Position = UDim2.fromOffset(20, 54),
			Color = if ready then C.Green else C.Purple,
			Parent = content,
		})
		bar.set(profile.coins / cost, `🪙 {Icons.num(profile.coins)} / {Icons.num(cost)}`)

		local gains = Kit.panel({
			Size = UDim2.new(0.5, -26, 0, 220),
			Position = UDim2.fromOffset(20, 104),
			Color = C.GreenDark,
			Parent = content,
		})
		local points = 1
		for _, milestone in SkillTree.MILESTONES do
			if milestone.rebirths == r + 1 then
				points += milestone.points
			end
		end
		local newEggs = {}
		for _, egg in Eggs.list do
			if egg.minRebirths == r + 1 then
				table.insert(newEggs, egg.name)
			end
		end
		local gainLines = {
			"YOU GET",
			`Earnings {Icons.mult(Formulas.rebirthMultiplier(r))} → {Icons.color(
				Icons.mult(Formulas.rebirthMultiplier(r + 1)),
				C.Yellow
			)}`,
			`+{Formulas.rebirthGems(r + 1)} 💎`,
			`+{points} skill point{if points == 1 then "" else "s"}`,
			`Pets +10% (resonance)`,
		}
		if #newEggs > 0 then
			table.insert(gainLines, Icons.color("Unlocks: " .. table.concat(newEggs, ", "), C.Pink))
		end
		Kit.label({
			Text = table.concat(gainLines, "\n"),
			Size = UDim2.new(1, -20, 1, -20),
			Position = UDim2.fromOffset(10, 10),
			Wrapped = true,
			Align = Enum.TextXAlignment.Left,
			MaxSize = 13,
			Parent = gains,
		})
		local loses = Kit.panel({
			Size = UDim2.new(0.5, -26, 0, 220),
			Position = UDim2.new(0.5, 6, 0, 104),
			Color = C.RedDark,
			Parent = content,
		})
		Kit.label({
			Text = "YOU LOSE\nCoins\nPickaxe & backpack\nOres in your bag\n\nYOU KEEP\nPets, gems, letters,\nworlds, skills",
			Size = UDim2.new(1, -20, 1, -20),
			Position = UDim2.fromOffset(10, 10),
			Wrapped = true,
			Align = Enum.TextXAlignment.Left,
			MaxSize = 13,
			Parent = loses,
		})
		Kit.button({
			Text = if ready then "REBIRTH!" else "NOT ENOUGH COINS",
			Color = if ready then C.Purple else C.PanelLight,
			Size = UDim2.fromOffset(360, 64),
			Position = UDim2.new(0.5, 0, 1, -10),
			AnchorPoint = Vector2.new(0.5, 1),
			MaxSize = 22,
			Parent = content,
			OnClick = function()
				if ready then
					Windows.confirm(
						`Rebirth now? You'll reset to Rebirth {r + 1} with {Icons.mult(
							Formulas.rebirthMultiplier(r + 1)
						)} earnings.`,
						"REBIRTH",
						function()
							Net.event("Rebirth"):FireServer()
							Windows.close()
						end,
						C.Purple
					)
				end
			end,
		})
	end

	local connection = State.watch({ "coins", "rebirths" }, render)
	return function()
		connection:Disconnect()
	end
end

return {
	title = "REBIRTH",
	color = C.Purple,
	size = Vector2.new(820, 520),
	build = build,
}
