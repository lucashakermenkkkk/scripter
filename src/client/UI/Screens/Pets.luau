--!strict
-- Pet inventory: grid of 3D cards sorted by boost, a detail panel (boost,
-- Greek level, tier, lock / equip / fuse / delete), Equip Best, multi-delete
-- and the Pet Index (collect every pet of an egg for a permanent bonus).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Net = require(Shared.Net)
local Pets = require(Shared.Config.Pets)
local Eggs = require(Shared.Config.Eggs)
local Rarities = require(Shared.Config.Rarities)
local Rewards = require(Shared.Config.Rewards)
local Formulas = require(Shared.Util.Formulas)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Windows = require(script.Parent.Parent.Windows)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

type PetInstance = Types.PetInstance

local function boostOf(pet: PetInstance): number
	local profile = State.profile
	if not profile then
		return 0
	end
	local skills = Formulas.skillEffects(profile.skills, profile.rebirths)
	return Formulas.petBoost(pet, profile.rebirths, skills.petBoost)
end

-- The selected pet plus everything the server would accept as material.
local function fuseCount(pet: PetInstance): number
	local profile = State.profile
	return if profile then 1 + #Formulas.fuseMaterials(profile.pets, pet) else 0
end

local function buildInventory(container: Frame): () -> ()
	local selected: string? = nil
	local deleteMode = false
	local marked: { [string]: boolean } = {}

	local header =
		Kit.new("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, Parent = container })
	local counts = Kit.label({
		Text = "",
		Size = UDim2.new(0.42, 0, 0, 22),
		Position = UDim2.fromOffset(0, 12),
		Align = Enum.TextXAlignment.Left,
		MaxSize = 13,
		Parent = header,
	})
	local actions = Kit.new("Frame", {
		Size = UDim2.fromScale(0.58, 1),
		Position = UDim2.fromScale(0.42, 0),
		BackgroundTransparency = 1,
		Parent = header,
	})
	Kit.list(actions, 8, true, Enum.HorizontalAlignment.Right)

	local grid = Kit.scroll({
		Size = UDim2.new(0.62, -8, 1, -56),
		Position = UDim2.fromOffset(0, 56),
		Parent = container,
	})
	Kit.grid(grid, UDim2.fromOffset(104, 124), 8)
	Kit.padding(grid, 4)

	local detail = Kit.panel({
		Size = UDim2.new(0.38, 0, 1, -56),
		Position = UDim2.new(0.62, 0, 0, 56),
		Color = C.PanelDark,
		Parent = container,
	})

	local render: () -> ()

	local deleteButton = Kit.button({
		Text = "DELETE",
		Color = C.Red,
		Size = UDim2.fromOffset(150, 42),
		LayoutOrder = 3,
		Parent = actions,
		OnClick = function()
			if not deleteMode then
				deleteMode = true
				table.clear(marked)
				render()
				return
			end
			local list = {}
			for uid in marked do
				table.insert(list, uid)
			end
			deleteMode = false
			if #list > 0 then
				Windows.confirm(
					`Delete {#list} pet{if #list == 1 then "" else "s"}? This can't be undone.`,
					"DELETE",
					function()
						Net.event("DeletePet"):FireServer(list)
					end,
					C.Red
				)
			end
			table.clear(marked)
			render()
		end,
	})
	Kit.button({
		Text = "UNEQUIP",
		Color = C.PanelLight,
		Size = UDim2.fromOffset(140, 42),
		LayoutOrder = 2,
		Parent = actions,
		OnClick = function()
			Net.event("UnequipAll"):FireServer()
		end,
	})
	Kit.button({
		Text = "BEST",
		Color = C.Green,
		Size = UDim2.fromOffset(120, 42),
		LayoutOrder = 1,
		Parent = actions,
		OnClick = function()
			Net.event("EquipBest"):FireServer()
		end,
	})

	local function renderDetail(pet: PetInstance?)
		Kit.clear(detail)
		local profile = State.profile
		if not pet or not profile then
			Kit.label({
				Text = "Select a pet",
				Size = UDim2.new(1, -20, 0, 24),
				Position = UDim2.new(0, 10, 0.5, -12),
				Color = C.TextDim,
				MaxSize = 14,
				Parent = detail,
			})
			return
		end
		local def = Pets.byId[pet.petId]
		local rarity = Rarities.level(pet.level)
		local preview = Kit.new("Frame", {
			Size = UDim2.new(1, -20, 0, 170),
			Position = UDim2.fromOffset(10, 10),
			BackgroundColor3 = Kit.shade(rarity.color, 0.3),
			Parent = detail,
		})
		Kit.corner(preview)
		Kit.stroke(preview, rarity.color, 3)
		Icons.pet(pet.petId, pet.tier, pet.level, UDim2.fromScale(1, 1), preview, true)
		Kit.label({
			Text = Icons.petName(pet.petId, pet.tier, pet.size),
			Size = UDim2.new(1, -20, 0, 24),
			Position = UDim2.fromOffset(10, 188),
			MaxSize = 16,
			Parent = detail,
		})
		Kit.label({
			Text = Icons.levelText(pet.level),
			Size = UDim2.new(1, -20, 0, 20),
			Position = UDim2.fromOffset(10, 214),
			Color = rarity.color,
			MaxSize = 13,
			Parent = detail,
		})
		local lines = { `Boost: {Icons.color(Icons.mult(1 + boostOf(pet)), C.Green)}` }
		local size = Formulas.petSize(pet.size)
		if size.id > 0 then
			table.insert(lines, Icons.color(`{string.upper(size.name)}: boost x{size.multiplier}`, C.Pink))
		end
		if def and def.omni then
			table.insert(lines, Icons.color(`ALL STATS x{Icons.num(def.omni)}`, C.Yellow))
		end
		if pet.soulbound then
			table.insert(lines, Icons.color("Soulbound: can't be traded or sold", C.Pink))
		end
		Kit.label({
			Text = table.concat(lines, "\n"),
			Size = UDim2.new(1, -20, 0, 66),
			Position = UDim2.fromOffset(10, 238),
			Wrapped = true,
			MaxSize = 12,
			Parent = detail,
		})

		local equipped = State.isEquipped(pet.uid)
		local buttons = Kit.new("Frame", {
			Size = UDim2.new(1, -20, 0, 104),
			Position = UDim2.new(0, 10, 1, -112),
			BackgroundTransparency = 1,
			Parent = detail,
		})
		Kit.grid(buttons, UDim2.new(0.5, -4, 0, 48), 8)
		Kit.button({
			Text = if equipped then "UNEQUIP" else "EQUIP",
			Color = if equipped then C.Orange else C.Green,
			LayoutOrder = 1,
			Parent = buttons,
			OnClick = function()
				Net.event(if equipped then "UnequipPet" else "EquipPet"):FireServer(pet.uid)
			end,
		})
		if not pet.soulbound then
			Kit.button({
				Text = if pet.locked then "UNLOCK" else "LOCK",
				Color = C.Blue,
				LayoutOrder = 2,
				Parent = buttons,
				OnClick = function()
					Net.event("LockPet"):FireServer(pet.uid, not pet.locked)
				end,
			})
			local count = fuseCount(pet)
			local canFuse = pet.tier < Pets.MAX_TIER and count >= Pets.FUSE_COUNT
			Kit.button({
				Text = if pet.tier >= Pets.MAX_TIER
					then "MAX TIER"
					else `FUSE {math.min(count, Pets.FUSE_COUNT)}/{Pets.FUSE_COUNT}`,
				Color = if canFuse then C.Yellow else C.PanelLight,
				TextColor = if canFuse then C.Ink else C.Text,
				LayoutOrder = 3,
				Parent = buttons,
				OnClick = function()
					if canFuse then
						Net.event("FusePets"):FireServer(pet.uid)
					end
				end,
			})
			Kit.button({
				Text = "DELETE",
				Color = C.Red,
				LayoutOrder = 4,
				Parent = buttons,
				OnClick = function()
					if pet.locked then
						return
					end
					Windows.confirm(
						`Delete {Icons.petName(pet.petId, pet.tier, pet.size)}?`,
						"DELETE",
						function()
							Net.event("DeletePet"):FireServer(pet.uid)
						end,
						C.Red
					)
				end,
			})
		end
	end

	render = function()
		local profile = State.profile
		local stats = State.stats
		if not profile then
			return
		end
		Kit.setButton(
			deleteButton,
			if deleteMode then "CONFIRM" else "DELETE",
			if deleteMode then C.Orange else C.Red
		)
		counts.Text =
			`Equipped {#profile.equipped}/{if stats then stats.equipSlots else "?"}   Pets {#profile.pets}/{if stats
				then stats.storage
				else "?"}`
		Kit.clear(grid, true)
		local sorted = table.clone(profile.pets)
		local boosts: { [string]: number } = {}
		for _, pet in sorted do
			boosts[pet.uid] = boostOf(pet)
		end
		table.sort(sorted, function(a, b)
			local ea, eb = State.isEquipped(a.uid), State.isEquipped(b.uid)
			if ea ~= eb then
				return ea
			end
			if boosts[a.uid] ~= boosts[b.uid] then
				return boosts[a.uid] > boosts[b.uid]
			end
			return a.uid < b.uid
		end)
		for index, pet in sorted do
			local rarity = Rarities.level(pet.level)
			local card = Kit.new("TextButton", {
				Text = "",
				AutoButtonColor = false,
				BackgroundColor3 = Kit.shade(rarity.color, if selected == pet.uid then 0.6 else 0.3),
				LayoutOrder = index,
				Parent = grid,
			})
			Kit.corner(card)
			Kit.stroke(
				card,
				if marked[pet.uid] then C.Red elseif selected == pet.uid then C.Yellow else rarity.color,
				3
			)
			Icons.pet(pet.petId, pet.tier, pet.level, UDim2.fromOffset(96, 86), card).Position =
				UDim2.fromOffset(4, 4)
			Kit.label({
				Text = Icons.mult(1 + boosts[pet.uid]),
				Size = UDim2.new(1, -8, 0, 16),
				Position = UDim2.new(0, 4, 1, -32),
				Color = C.Green,
				MaxSize = 11,
				Parent = card,
			})
			Kit.label({
				Text = rarity.name,
				Size = UDim2.new(1, -8, 0, 12),
				Position = UDim2.new(0, 4, 1, -15),
				Color = rarity.color,
				MaxSize = 9,
				Parent = card,
			})
			local size = Formulas.petSize(pet.size)
			if size.id > 0 then
				Kit.label({
					Text = string.upper(size.name),
					Size = UDim2.new(1, -8, 0, 14),
					Position = UDim2.fromOffset(5, 5),
					Align = Enum.TextXAlignment.Left,
					Color = C.Pink,
					MaxSize = 11,
					Parent = card,
				}).ZIndex =
					3
			end
			local badges = {}
			if State.isEquipped(pet.uid) then
				table.insert(badges, "✔")
			end
			if pet.locked then
				table.insert(badges, "🔒")
			end
			if pet.tier == 1 then
				table.insert(badges, "★")
			elseif pet.tier == 2 then
				table.insert(badges, "*")
			end
			if #badges > 0 then
				Kit.label({
					Text = table.concat(badges, " "),
					Size = UDim2.new(1, -8, 0, 16),
					Position = UDim2.fromOffset(4, 4),
					Align = Enum.TextXAlignment.Right,
					Color = C.Yellow,
					MaxSize = 12,
					Parent = card,
				})
			end
			card.Activated:Connect(function()
				if deleteMode then
					if not pet.locked and not pet.soulbound and not State.isEquipped(pet.uid) then
						marked[pet.uid] = not marked[pet.uid] or nil
					end
				else
					selected = pet.uid
				end
				render()
			end)
		end
		renderDetail(if selected then State.findPet(selected) else nil)
	end

	local connection = State.watch({ "pets", "equipped", "skills", "rebirths" }, render)
	local statsConnection = State.onStats(function()
		render()
	end)
	return function()
		connection:Disconnect()
		statsConnection:Disconnect()
	end
end

local function buildIndex(container: Frame): () -> ()
	local profile = State.profile
	local list = Kit.scroll({ Size = UDim2.fromScale(1, 1), Parent = container })
	Kit.list(list, 10)
	Kit.padding(list, 4)
	if not profile then
		return function() end
	end
	local completed = 0
	for order, egg in Eggs.list do
		local found = 0
		for _, entry in egg.pets do
			if profile.petIndex[entry.petId] then
				found += 1
			end
		end
		if found == #egg.pets then
			completed += 1
		end
		local row = Kit.panel({
			Size = UDim2.new(1, -12, 0, 118),
			Color = if found == #egg.pets then C.GreenDark else C.PanelDark,
			LayoutOrder = order + 1,
			Parent = list,
		})
		Kit.label({
			Text = `{egg.name}  {found}/{#egg.pets}`,
			Size = UDim2.new(1, -20, 0, 20),
			Position = UDim2.fromOffset(10, 8),
			Align = Enum.TextXAlignment.Left,
			MaxSize = 14,
			Parent = row,
		})
		local strip = Kit.new("Frame", {
			Size = UDim2.new(1, -20, 0, 76),
			Position = UDim2.fromOffset(10, 34),
			BackgroundTransparency = 1,
			Parent = row,
		})
		Kit.list(strip, 6, true)
		for i, entry in egg.pets do
			local def = Pets.byId[entry.petId]
			local cell = Kit.new("Frame", {
				Size = UDim2.fromOffset(76, 76),
				BackgroundColor3 = C.Panel,
				LayoutOrder = i,
				Parent = strip,
			})
			Kit.corner(cell)
			if profile.petIndex[entry.petId] and def then
				Icons.pet(entry.petId, 0, def.level, UDim2.fromScale(1, 1), cell)
			else
				Kit.label({
					Text = "?",
					Size = UDim2.fromScale(1, 1),
					Color = C.TextDim,
					MaxSize = 30,
					Parent = cell,
				})
			end
		end
	end
	Kit.label({
		Text = `Completed eggs: {completed}  ·  Bonus {Icons.color(
			"+" .. math.floor(completed * Rewards.PET_INDEX_BONUS * 100) .. "% coins",
			C.Green
		)}`,
		Size = UDim2.new(1, -12, 0, 24),
		LayoutOrder = 0,
		MaxSize = 14,
		Parent = list,
	})
	return function() end
end

local function build(body: Frame): () -> ()
	local tabs =
		Kit.new("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Parent = body })
	Kit.list(tabs, 10, true)
	local content = Kit.new("Frame", {
		Size = UDim2.new(1, 0, 1, -54),
		Position = UDim2.fromOffset(0, 54),
		BackgroundTransparency = 1,
		Parent = body,
	})
	local cleanup: () -> () = function() end
	local buttons: { [string]: TextButton } = {}
	local function show(name: string)
		cleanup()
		Kit.clear(content)
		for key, button in buttons do
			Kit.setButton(button, nil, if key == name then C.Orange else C.PanelLight)
		end
		cleanup = if name == "index" then buildIndex(content) else buildInventory(content)
	end
	for _, info in { { "inventory", "MY PETS" }, { "index", "INDEX" } } do
		buttons[info[1]] = Kit.button({
			Text = info[2],
			Color = C.PanelLight,
			Size = UDim2.fromOffset(200, 42),
			Parent = tabs,
			OnClick = function()
				show(info[1])
			end,
		})
	end
	show("inventory")
	return function()
		cleanup()
	end
end

return {
	title = "PETS",
	color = C.Orange,
	size = Vector2.new(1040, 640),
	build = build,
}
