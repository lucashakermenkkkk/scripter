--!strict
-- "Book of Findings": hidden runes found, the named secrets (hints only after discovery
-- or a teaser) and the ladder of 46 Greek rarity levels.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Secrets = require(Shared.Config.Secrets)
local Rarities = require(Shared.Config.Rarities)
local Kit = require(script.Parent.Parent.Kit)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

local function buildSecrets(container: Frame)
	local profile = State.profile
	if not profile then
		return
	end
	local runes = 0
	for _ in profile.runes do
		runes += 1
	end
	local top = Kit.panel({ Size = UDim2.new(1, 0, 0, 74), Color = C.PanelDark, Parent = container })
	Kit.label({
		Text = `ᚱ RUNES  {runes} / {Secrets.RUNE_COUNT}`,
		Size = UDim2.new(0.5, 0, 0, 26),
		Position = UDim2.fromOffset(16, 10),
		Align = Enum.TextXAlignment.Left,
		Color = Color3.fromRGB(120, 255, 220),
		MaxSize = 18,
		Parent = top,
	})
	local bar = Kit.bar({
		Size = UDim2.new(1, -32, 0, 18),
		Position = UDim2.fromOffset(16, 46),
		Color = Color3.fromRGB(120, 255, 220),
		Parent = top,
	})
	bar.set(
		runes / Secrets.RUNE_COUNT,
		`{Secrets.RUNES_IN_HUB} in the hub, {Secrets.RUNES_PER_WORLD} on every island`
	)

	local list =
		Kit.scroll({ Size = UDim2.new(1, 0, 1, -86), Position = UDim2.fromOffset(0, 86), Parent = container })
	Kit.grid(list, UDim2.new(0.5, -8, 0, 92), 8)
	Kit.padding(list, 4)
	for index, secret in Secrets.list do
		local found = profile.secrets[secret.id] == true
		local card = Kit.panel({
			Color = if found then C.PurpleDark else C.Panel,
			LayoutOrder = index,
			Parent = list,
		})
		Kit.label({
			Text = if found then "* " .. secret.name else "??? " .. string.rep("?", #secret.name % 6 + 3),
			Size = UDim2.new(1, -20, 0, 22),
			Position = UDim2.fromOffset(10, 10),
			Align = Enum.TextXAlignment.Left,
			Color = if found then C.Yellow else C.TextDim,
			MaxSize = 14,
			Parent = card,
		})
		Kit.label({
			Text = secret.hint,
			Size = UDim2.new(1, -20, 0, 44),
			Position = UDim2.fromOffset(10, 38),
			Align = Enum.TextXAlignment.Left,
			Wrapped = true,
			Color = C.Text,
			Body = true,
			MaxSize = 14,
			Parent = card,
		})
	end
end

local function buildLadder(container: Frame)
	local list = Kit.scroll({ Size = UDim2.fromScale(1, 1), Parent = container })
	Kit.grid(list, UDim2.new(1 / 3, -8, 0, 40), 6)
	Kit.padding(list, 4)
	local best = if State.profile then State.profile.bestForged else 0
	for _, level in Rarities.levels do
		local row = Kit.panel({
			Color = Kit.shade(level.color, if level.level <= best then 0.55 else 0.22),
			LayoutOrder = level.level,
			Parent = list,
		})
		local label = Kit.label({
			Text = `{level.level}. {level.name}{if level.level == 46 then " *" else ""}`,
			Size = UDim2.new(1, -16, 1, -12),
			Position = UDim2.fromOffset(8, 6),
			Align = Enum.TextXAlignment.Left,
			Color = level.color,
			MaxSize = 13,
			Parent = row,
		})
		if level.rainbow then
			label:SetAttribute("Rainbow", true)
		end
	end
end

local function build(body: Frame): () -> ()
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
	local current = "secrets"
	local function show(name: string)
		current = name
		Kit.clear(content)
		for key, button in buttons do
			Kit.setButton(button, nil, if key == name then C.Purple else C.PanelLight)
		end
		if name == "ladder" then
			buildLadder(content)
		else
			buildSecrets(content)
		end
	end
	for _, info in { { "secrets", "SECRETS" }, { "ladder", "46 RARITIES" } } do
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
	show("secrets")
	local alive = true
	task.spawn(function()
		while alive do
			local color = Color3.fromHSV((os.clock() * 0.3) % 1, 0.7, 1)
			for _, d in content:GetDescendants() do
				if d:IsA("TextLabel") and d:GetAttribute("Rainbow") then
					d.TextColor3 = color
				end
			end
			task.wait(0.08)
		end
	end)
	local connection = State.watch({ "secrets", "runes", "bestForged" }, function()
		show(current)
	end)
	return function()
		alive = false
		connection:Disconnect()
	end
end

return {
	title = "BOOK OF FINDINGS",
	color = C.Purple,
	size = Vector2.new(980, 620),
	build = build,
}
