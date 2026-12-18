--!strict
-- Skill tree bought with rebirth points: nodes laid out on the grid from
-- SkillTree.position, connector lines for requirements, a detail panel and
-- respec (gem cost doubles, capped).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local SkillTree = require(Shared.Config.SkillTree)
local Formulas = require(Shared.Util.Formulas)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Windows = require(script.Parent.Parent.Windows)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

local BRANCH_COLORS: { [string]: Color3 } = {
	mining = C.Orange,
	wealth = C.Coin,
	pets = C.Green,
	forge = C.Pink,
	secret = C.Purple,
}

local CELL = Vector2.new(96, 96)
local GAP = Vector2.new(34, 34)

local function describe(node: SkillTree.SkillNode, level: number): string
	local percent = string.find(node.description, "%%%%") ~= nil
	local value = node.perLevel * math.max(level, 1)
	local shown = if percent
		then string.format("%g", math.floor(value * 1000 + 0.5) / 10)
		else string.format("%g", value)
	local text = string.gsub(node.description, "%%s", shown)
	text = string.gsub(text, "%%%%", "%%")
	return text
end

local function slot(position: Vector2): Vector2
	return Vector2.new((position.X - 1) * (CELL.X + GAP.X), (position.Y - 1) * (CELL.Y + GAP.Y))
end

local function build(body: Frame): () -> ()
	local selected: string? = nil

	local header =
		Kit.new("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, Parent = body })
	local pointsLabel = Kit.label({
		Text = "",
		Size = UDim2.new(0.6, 0, 0, 24),
		Position = UDim2.fromOffset(0, 10),
		Align = Enum.TextXAlignment.Left,
		Color = C.Green,
		MaxSize = 15,
		Parent = header,
	})
	local respecButton = Kit.button({
		Text = "RESPEC",
		Color = C.RedDark,
		Size = UDim2.fromOffset(230, 42),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = header,
		OnClick = function()
			local profile = State.profile
			if not profile then
				return
			end
			local cost = Formulas.respecCost(profile.respecs)
			Windows.confirm(`Refund every skill point for 💎 {Icons.num(cost)}?`, "RESPEC", function()
				Net.event("RespecSkills"):FireServer()
			end, C.Red)
		end,
	})

	local canvas = Kit.scroll({
		Size = UDim2.new(0.66, -8, 1, -56),
		Position = UDim2.fromOffset(0, 56),
		Axis = Enum.AutomaticSize.XY,
		Parent = body,
	})
	canvas.ScrollingDirection = Enum.ScrollingDirection.XY
	local detail = Kit.panel({
		Size = UDim2.new(0.34, 0, 1, -56),
		Position = UDim2.new(0.66, 0, 0, 56),
		Color = C.PanelDark,
		Parent = body,
	})

	local render: () -> ()

	local function renderDetail()
		Kit.clear(detail)
		local profile = State.profile
		local node = if selected then SkillTree.byId[selected] else nil
		if not profile or not node then
			Kit.label({
				Text = "Each rebirth = 1 skill point.\nMilestones give bonus points.\n\nPick a skill.",
				Size = UDim2.new(1, -20, 0, 120),
				Position = UDim2.fromOffset(10, 20),
				Wrapped = true,
				Color = C.TextDim,
				MaxSize = 13,
				Parent = detail,
			})
			local milestones = {}
			for _, m in SkillTree.MILESTONES do
				table.insert(milestones, `♻ {m.rebirths}: +{m.points}`)
			end
			Kit.label({
				Text = "Milestones\n" .. table.concat(milestones, "\n"),
				Size = UDim2.new(1, -20, 0, 120),
				Position = UDim2.fromOffset(10, 160),
				Wrapped = true,
				Color = C.Yellow,
				MaxSize = 12,
				Parent = detail,
			})
			return
		end
		local level = profile.skills[node.id] or 0
		local color = BRANCH_COLORS[node.branch] or C.Blue
		Kit.label({
			Text = node.name,
			Size = UDim2.new(1, -20, 0, 26),
			Position = UDim2.fromOffset(10, 14),
			Color = color,
			MaxSize = 18,
			Parent = detail,
		})
		Kit.label({
			Text = `Level {level}/{node.maxLevel}  ·  {node.cost} pt`,
			Size = UDim2.new(1, -20, 0, 18),
			Position = UDim2.fromOffset(10, 46),
			Color = C.TextDim,
			MaxSize = 12,
			Parent = detail,
		})
		local now = if level > 0 then "Now: " .. describe(node, level) else "Not learned yet"
		local nextText = if level < node.maxLevel then "Next: " .. describe(node, level + 1) else "MAXED"
		Kit.label({
			Text = `{now}\n{Icons.color(nextText, C.Green)}`,
			Size = UDim2.new(1, -20, 0, 80),
			Position = UDim2.fromOffset(10, 76),
			Wrapped = true,
			MaxSize = 13,
			Parent = detail,
		})
		if node.requires then
			local req = SkillTree.byId[node.requires.id]
			Kit.label({
				Text = `Requires {if req then req.name else node.requires.id} Lv.{node.requires.level}`,
				Size = UDim2.new(1, -20, 0, 34),
				Position = UDim2.fromOffset(10, 166),
				Wrapped = true,
				Color = C.Orange,
				MaxSize = 11,
				Parent = detail,
			})
		end
		local ok, reason = Formulas.canUpgradeSkill(profile.skills, node.id, profile.rebirths)
		Kit.button({
			Text = if ok then "UPGRADE" else (reason or "LOCKED"),
			Color = if ok then C.Green else C.PanelLight,
			Size = UDim2.new(1, -20, 0, 56),
			Position = UDim2.new(0, 10, 1, -66),
			MaxSize = if ok then 18 else 11,
			Parent = detail,
			OnClick = function()
				if ok then
					Net.event("UpgradeSkill"):FireServer(node.id)
				end
			end,
		})
	end

	render = function()
		local profile = State.profile
		if not profile then
			return
		end
		local total = Formulas.skillPoints(profile.rebirths)
		local spent = Formulas.skillPointsSpent(profile.skills)
		pointsLabel.Text = `Points: {total - spent}  (earned {total})`
		Kit.setButton(respecButton, `RESPEC 💎{Icons.num(Formulas.respecCost(profile.respecs))}`)
		Kit.clear(canvas)

		local maxSlot = Vector2.zero
		-- connectors first so nodes draw on top
		for _, node in SkillTree.nodes do
			if node.minRebirths and profile.rebirths < node.minRebirths then
				continue
			end
			local p = slot(node.position)
			maxSlot = Vector2.new(math.max(maxSlot.X, p.X), math.max(maxSlot.Y, p.Y))
			if node.requires then
				local parentNode = SkillTree.byId[node.requires.id]
				if parentNode then
					local a = slot(parentNode.position) + CELL / 2
					local b = p + CELL / 2
					local mid = (a + b) / 2
					local length = (b - a).Magnitude
					local met = (profile.skills[parentNode.id] or 0) >= node.requires.level
					Kit.new("Frame", {
						Size = UDim2.fromOffset(length, 6),
						Position = UDim2.fromOffset(mid.X + 10, mid.Y + 10),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Rotation = math.deg(math.atan2(b.Y - a.Y, b.X - a.X)),
						BackgroundColor3 = if met then C.Green else C.Ink,
						BorderSizePixel = 0,
						Parent = canvas,
					})
				end
			end
		end
		for _, node in SkillTree.nodes do
			local hidden = node.minRebirths ~= nil and profile.rebirths < node.minRebirths
			local p = slot(node.position)
			local level = profile.skills[node.id] or 0
			local color = BRANCH_COLORS[node.branch] or C.Blue
			local ok = Formulas.canUpgradeSkill(profile.skills, node.id, profile.rebirths)
			local button = Kit.new("TextButton", {
				Text = "",
				AutoButtonColor = false,
				Size = UDim2.fromOffset(CELL.X, CELL.Y),
				Position = UDim2.fromOffset(p.X + 10, p.Y + 10),
				BackgroundColor3 = if hidden
					then C.Ink
					elseif level > 0 then Kit.shade(color, 0.75)
					else C.Panel,
				ZIndex = 2,
				Parent = canvas,
			})
			Kit.corner(button, 8)
			Kit.stroke(
				button,
				if selected == node.id then C.Yellow elseif ok then C.Green else color,
				if ok then 4 else 3
			)
			Kit.label({
				Text = if hidden then "?" else node.name,
				Size = UDim2.new(1, -8, 0.6, 0),
				Position = UDim2.fromOffset(4, 6),
				Wrapped = true,
				MaxSize = 11,
				ZIndex = 3,
				Parent = button,
			})
			if not hidden then
				Kit.label({
					Text = `{level}/{node.maxLevel}`,
					Size = UDim2.new(1, -8, 0, 18),
					Position = UDim2.new(0, 4, 1, -24),
					Color = if level >= node.maxLevel then C.Yellow else C.TextDim,
					MaxSize = 12,
					ZIndex = 3,
					Parent = button,
				})
			end
			button.Activated:Connect(function()
				if hidden then
					return
				end
				selected = node.id
				render()
			end)
		end
		Kit.new("Frame", {
			Size = UDim2.fromOffset(1, 1),
			Position = UDim2.fromOffset(maxSlot.X + CELL.X + 20, maxSlot.Y + CELL.Y + 20),
			BackgroundTransparency = 1,
			Parent = canvas,
		})
		renderDetail()
	end

	local connection = State.watch({ "skills", "rebirths", "respecs" }, render)
	return function()
		connection:Disconnect()
	end
end

return {
	title = "SKILL TREE",
	color = C.Green,
	size = Vector2.new(1100, 640),
	build = build,
}
