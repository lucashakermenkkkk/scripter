--!strict
-- The Word Forge. Build a word from the letter tiles found while mining;
-- the closer it is to the 46-letter word, the higher the Greek level
-- inscribed on the chosen pet. The live preview uses the same pure formulas
-- as the server. Spelling it exactly creates the one-and-only APEIRON pet —
-- for the first player ever; everyone after gets level 45.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Net = require(Shared.Net)
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local WordForge = require(Shared.Config.WordForge)
local Formulas = require(Shared.Util.Formulas)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Reveal = require(script.Parent.Parent.Reveal)
local Toast = require(script.Parent.Parent.Toast)
local Windows = require(script.Parent.Parent.Windows)
local State = require(script.Parent.Parent.Parent.State)

local C = Kit.Colors

local function build(body: Frame): () -> ()
	local selected: string? = nil
	local busy = false

	-- ── Header ──────────────────────────────────────────────────────────
	Kit.label({
		Text = `Spell the longest word of the Portuguese language ({WordForge.TARGET_LENGTH} letters), or its English twin. Closer = rarer. Exact = the only APEIRON in the game.`,
		Size = UDim2.new(1, 0, 0, 34),
		Wrapped = true,
		Color = C.TextDim,
		MaxSize = 11,
		Parent = body,
	})
	local ownerLabel = Kit.label({
		Text = "",
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 36),
		Color = C.Yellow,
		MaxSize = 11,
		Parent = body,
	})

	-- ── Letters (left) ──────────────────────────────────────────────────
	local lettersPanel = Kit.panel({
		Size = UDim2.new(0.34, -6, 1, -62),
		Position = UDim2.fromOffset(0, 60),
		Color = C.PanelDark,
		Parent = body,
	})
	Kit.label({
		Text = "YOUR LETTERS",
		Size = UDim2.new(1, -16, 0, 20),
		Position = UDim2.fromOffset(8, 10),
		MaxSize = 12,
		Parent = lettersPanel,
	})
	local tileGrid = Kit.new("Frame", {
		Size = UDim2.new(1, -16, 1, -44),
		Position = UDim2.fromOffset(8, 38),
		BackgroundTransparency = 1,
		Parent = lettersPanel,
	})
	Kit.grid(tileGrid, UDim2.fromOffset(62, 70), 6)

	-- ── Word + preview (centre) ─────────────────────────────────────────
	local centre = Kit.panel({
		Size = UDim2.new(0.4, -6, 1, -62),
		Position = UDim2.new(0.34, 3, 0, 60),
		Color = C.PanelDark,
		Parent = body,
	})
	local input = Kit.new("TextBox", {
		Name = "Word",
		Text = "",
		PlaceholderText = "type or click letters…",
		ClearTextOnFocus = false,
		Size = UDim2.new(1, -20, 0, 54),
		Position = UDim2.fromOffset(10, 12),
		BackgroundColor3 = C.Ink,
		TextColor3 = C.Paper,
		PlaceholderColor3 = C.TextDim,
		FontFace = Kit.bodyFont(),
		TextScaled = true,
		TextWrapped = true,
		Parent = centre,
	})
	Kit.corner(input)
	Kit.stroke(input, C.Pink, 2)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 26, Parent = input })
	local lengthLabel = Kit.label({
		Text = "0 / 46",
		Size = UDim2.new(1, -20, 0, 16),
		Position = UDim2.fromOffset(10, 70),
		Color = C.TextDim,
		MaxSize = 11,
		Parent = centre,
	})
	local editRow = Kit.new("Frame", {
		Size = UDim2.new(1, -20, 0, 40),
		Position = UDim2.fromOffset(10, 92),
		BackgroundTransparency = 1,
		Parent = centre,
	})
	Kit.grid(editRow, UDim2.new(0.5, -4, 1, 0), 8)
	Kit.button({
		Text = "⌫ BACK",
		Color = C.PanelLight,
		LayoutOrder = 1,
		Parent = editRow,
		OnClick = function()
			local chars = Formulas.chars(input.Text)
			table.remove(chars)
			input.Text = table.concat(chars)
		end,
	})
	Kit.button({
		Text = "CLEAR",
		Color = C.RedDark,
		LayoutOrder = 2,
		Parent = editRow,
		OnClick = function()
			input.Text = ""
		end,
	})

	local meter = Kit.bar({
		Size = UDim2.new(1, -20, 0, 30),
		Position = UDim2.fromOffset(10, 146),
		Color = C.Pink,
		Parent = centre,
	})
	local levelLabel = Kit.label({
		Text = "",
		Size = UDim2.new(1, -20, 0, 30),
		Position = UDim2.fromOffset(10, 186),
		MaxSize = 20,
		Parent = centre,
	})
	local upgradeLabel = Kit.label({
		Text = "",
		Size = UDim2.new(1, -20, 0, 40),
		Position = UDim2.fromOffset(10, 220),
		Wrapped = true,
		MaxSize = 12,
		Parent = centre,
	})
	local missingLabel = Kit.label({
		Text = "",
		Size = UDim2.new(1, -20, 0, 36),
		Position = UDim2.fromOffset(10, 262),
		Wrapped = true,
		Color = C.Red,
		MaxSize = 11,
		Parent = centre,
	})
	local inscribeButton = Kit.button({
		Text = "INSCRIBE",
		Color = C.Pink,
		Size = UDim2.new(1, -20, 0, 58),
		Position = UDim2.new(0, 10, 1, -68),
		MaxSize = 20,
		Parent = centre,
	})

	-- ── Pet picker (right) ──────────────────────────────────────────────
	local picker = Kit.panel({
		Size = UDim2.new(0.26, -3, 1, -62),
		Position = UDim2.new(0.74, 3, 0, 60),
		Color = C.PanelDark,
		Parent = body,
	})
	Kit.label({
		Text = "PICK A PET",
		Size = UDim2.new(1, -16, 0, 20),
		Position = UDim2.fromOffset(8, 10),
		MaxSize = 12,
		Parent = picker,
	})
	local petList =
		Kit.scroll({ Size = UDim2.new(1, -12, 1, -44), Position = UDim2.fromOffset(6, 38), Parent = picker })
	Kit.list(petList, 6)

	local function bonusLevels(): (number, boolean)
		local profile = State.profile
		local resonance = Formulas.isResonanceMinute(Workspace:GetServerTimeNow())
		local skill = if profile
			then Formulas.skillEffects(profile.skills, profile.rebirths).forgeLevel
			else 0
		return skill + (if resonance then 1 else 0), resonance
	end

	local function selectedPet(): Types.PetInstance?
		return if selected then State.findPet(selected) else nil
	end

	local function preview()
		local profile = State.profile
		if not profile then
			return
		end
		local word = Formulas.normalizeWord(input.Text)
		local chars = Formulas.chars(word)
		lengthLabel.Text = `{#chars} / {WordForge.TARGET_LENGTH}`
		lengthLabel.TextColor3 = if #chars > WordForge.MAX_INPUT then C.Red else C.TextDim
		if #chars == 0 then
			meter.set(0, "0%")
			levelLabel.Text = ""
			upgradeLabel.Text = ""
			missingLabel.Text = ""
			return
		end
		local closeness = Formulas.closeness(word)
		local bonus, resonance = bonusLevels()
		local level: number
		local exact = Formulas.isExactWord(word)
		if exact then
			level = if State.server.uniqueOwner then WordForge.MAX_FORGED_LEVEL else Rarities.MAX_LEVEL
		else
			level = Formulas.forgedLevel(closeness, bonus)
		end
		local rarity = Rarities.level(level)
		meter.set(closeness, string.format("%.1f%%", closeness * 100))
		meter.fill.BackgroundColor3 = rarity.color
		levelLabel.Text = Icons.levelText(level) .. (if resonance then "  *" else "")
		levelLabel.TextColor3 = rarity.color

		local pet = selectedPet()
		if exact and not State.server.uniqueOwner then
			upgradeLabel.Text =
				Icons.color("THE WORD! The APEIRON awaits the first to inscribe it...", C.Yellow)
		elseif Formulas.missesAccent(word) then
			upgradeLabel.Text = Icons.color("One accent away! It needs the rare Ó tile", C.Yellow)
		elseif pet then
			if level > pet.level then
				upgradeLabel.Text =
					`{Icons.levelText(pet.level)} → {Icons.color(Icons.levelText(level), rarity.color)}`
			else
				upgradeLabel.Text =
					Icons.color(`Needs more than Lv.{pet.level} to upgrade this pet`, C.TextDim)
			end
		else
			upgradeLabel.Text = Icons.color("Pick a pet on the right →", C.TextDim)
		end

		local counts, err = Formulas.letterCounts(word)
		if not counts then
			missingLabel.Text = err or ""
			return
		end
		local missing = {}
		for ch, n in counts do
			local have = profile.letters[ch] or 0
			if have < n then
				local letter = WordForge.byChar[ch]
				table.insert(missing, `{if letter then letter.label else ch}×{n - have}`)
			end
		end
		table.sort(missing)
		missingLabel.Text = if #missing > 0 then "Missing: " .. table.concat(missing, " ") else ""
	end

	local function renderLetters()
		local profile = State.profile
		if not profile then
			return
		end
		Kit.clear(tileGrid, true)
		for index, letter in WordForge.letters do
			local count = profile.letters[letter.char] or 0
			local special = letter.char == WordForge.SPECIAL_LETTER
			local tile = Kit.button({
				Text = letter.label,
				Color = if count == 0 then C.PanelLight elseif special then C.Yellow else C.Paper,
				TextColor = C.Ink,
				LayoutOrder = index,
				MaxSize = 22,
				Parent = tileGrid,
				OnClick = function()
					if #Formulas.chars(input.Text) < WordForge.MAX_INPUT then
						input.Text ..= letter.char
					end
				end,
			})
			local face = (tile :: any).Face :: Frame
			local label = face:FindFirstChild("Text") :: TextLabel
			label.Size = UDim2.new(1, -8, 0.6, 0)
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke:Destroy()
			end
			Kit.label({
				Text = `x{Icons.num(count)}`,
				Size = UDim2.new(1, -6, 0, 14),
				Position = UDim2.new(0, 3, 1, -18),
				Color = C.Ink,
				Stroke = false,
				MaxSize = 10,
				ZIndex = 3,
				Parent = face,
			})
		end
	end

	local function renderPets()
		local profile = State.profile
		if not profile then
			return
		end
		Kit.clear(petList, true)
		local pets = table.clone(profile.pets)
		table.sort(pets, function(a, b)
			if a.level ~= b.level then
				return a.level > b.level
			end
			return a.uid < b.uid
		end)
		for index, pet in pets do
			local def = Pets.byId[pet.petId]
			if not def or def.unique then
				continue
			end
			local rarity = Rarities.level(pet.level)
			local row = Kit.new("TextButton", {
				Text = "",
				AutoButtonColor = false,
				Size = UDim2.new(1, -10, 0, 58),
				BackgroundColor3 = if selected == pet.uid then Kit.shade(rarity.color, 0.6) else C.Panel,
				LayoutOrder = index,
				Parent = petList,
			})
			Kit.corner(row)
			Kit.stroke(row, if selected == pet.uid then C.Yellow else rarity.color, 2)
			Icons.pet(pet.petId, pet.tier, pet.level, UDim2.fromOffset(52, 52), row).Position =
				UDim2.fromOffset(3, 3)
			Kit.label({
				Text = Icons.petName(pet.petId, pet.tier, pet.size),
				Size = UDim2.new(1, -66, 0, 18),
				Position = UDim2.fromOffset(60, 8),
				Align = Enum.TextXAlignment.Left,
				MaxSize = 11,
				Parent = row,
			})
			Kit.label({
				Text = Icons.levelText(pet.level),
				Size = UDim2.new(1, -66, 0, 16),
				Position = UDim2.fromOffset(60, 32),
				Align = Enum.TextXAlignment.Left,
				Color = rarity.color,
				MaxSize = 10,
				Parent = row,
			})
			row.Activated:Connect(function()
				selected = pet.uid
				renderPets()
				preview()
			end)
		end
		if selected and not State.findPet(selected) then
			selected = nil
		end
	end

	local function inscribe()
		if busy then
			return
		end
		local pet = selectedPet()
		if not pet then
			Toast.show("Pick a pet to inscribe first", "error")
			return
		end
		local word = Formulas.normalizeWord(input.Text)
		local counts, err = Formulas.letterCounts(word)
		if not counts then
			Toast.show(err or "Invalid word", "error")
			return
		end
		local profile = State.profile
		if profile and not Formulas.hasLetters(profile.letters, counts) then
			Toast.show("You don't have enough letters for that word", "error")
			return
		end
		busy = true
		Kit.setButton(inscribeButton, "FORGING...", C.PanelLight)
		local ok, result, message = pcall(function()
			return Net.func("Inscribe"):InvokeServer(pet.uid, word)
		end)
		busy = false
		Kit.setButton(inscribeButton, "INSCRIBE", C.Pink)
		if not ok then
			Toast.show("The forge did not answer. Try again.", "error")
			return
		end
		if typeof(result) ~= "table" then
			Toast.show(if typeof(message) == "string" then message else "Try again", "error")
			return
		end
		local forge = result :: Types.ForgeResult
		if not forge.ok then
			Toast.show(forge.message, "error")
			return
		end
		input.Text = ""
		if forge.unique then
			Windows.close()
			Reveal.play(
				{ { petId = Pets.UNIQUE_PET, tier = 0, level = Rarities.MAX_LEVEL } },
				nil,
				"APEIRON — THE WORD IS YOURS"
			)
		else
			local level = forge.level or pet.level
			Reveal.play(
				{ { petId = pet.petId, tier = pet.tier, level = level, size = pet.size } },
				nil,
				`INSCRIBED: {string.upper(Rarities.level(level).name)}{if forge.resonance then " *" else ""}`
			)
		end
	end
	inscribeButton.Activated:Connect(inscribe)

	local function refreshOwner()
		local owner = State.server.uniqueOwner
		ownerLabel.Text = if owner
			then `* The APEIRON belongs to {owner}. The exact word now forges level 45. *`
			else "* The APEIRON is still unclaimed... *"
	end

	input:GetPropertyChangedSignal("Text"):Connect(preview)
	local c1 = State.watch({ "letters" }, function()
		renderLetters()
		preview()
	end)
	local c2 = State.watch({ "pets" }, function()
		renderPets()
		preview()
	end)
	local c3 = State.ServerChanged:Connect(function()
		refreshOwner()
		preview()
	end)
	refreshOwner()
	return function()
		c1:Disconnect()
		c2:Disconnect()
		c3:Disconnect()
	end
end

return {
	title = "WORD FORGE",
	color = C.Pink,
	size = Vector2.new(1120, 640),
	build = build,
}
