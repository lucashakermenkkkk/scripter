--!strict
-- The Word Forge. A player spends letter tiles to spell a word; its closeness
-- to "pneumoultramicroscopicossilicovulcanoconiótico" (edit distance) decides
-- the Greek rarity level inscribed on one of their pets (1..45).
--
-- The exact word grants the unique pet — level 46 "Apeiron", soulbound, x10^46
-- on every stat — to the FIRST player in the whole game only. The claim is a
-- single atomic UpdateAsync on a global DataStore key, so two servers can
-- never both win. Everyone after that gets level 45 for the exact word.

local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local WordForge = require(Shared.Config.WordForge)
local Types = require(Shared.Types)
local Formulas = require(Shared.Util.Formulas)
local Guard = require(script.Parent.Parent.Core.Guard)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local EventService = require(script.Parent.EventService)
local PetService = require(script.Parent.PetService)
local StatsService = require(script.Parent.StatsService)
local Telemetry = require(script.Parent.Telemetry)
local WorldService = require(script.Parent.WorldService)

type ForgeResult = Types.ForgeResult
type OwnerRecord = { userId: number, name: string, time: number }

local ForgeService = {}

local rng = Random.new()
local store: GlobalDataStore? = nil
local owner: OwnerRecord? = nil
local studioClaim: OwnerRecord? = nil -- in-memory claim when DataStores are unavailable in Studio
local busy: { [Player]: boolean } = {}

local ANNOUNCE_LEVEL = 40

local function applyOwner(record: OwnerRecord)
	owner = record
	EventService.setUniqueOwner(record.name)
	WorldService.revealMonument(record.name)
end

function ForgeService.owner(): OwnerRecord?
	return owner
end

local function readOwner(): OwnerRecord?
	if not store then
		return studioClaim
	end
	local activeStore = store
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return activeStore:GetAsync(WordForge.UNIQUE_KEY)
		end)
		if ok then
			if typeof(result) == "table" and typeof(result.userId) == "number" then
				return {
					userId = result.userId,
					name = tostring(result.name),
					time = tonumber(result.time) or 0,
				}
			end
			return nil
		end
		task.wait(attempt * 2)
	end
	return owner
end

-- Atomic claim. Returns ("won" | "taken" | "error", record?)
local function claim(player: Player): (string, OwnerRecord?)
	local mine: OwnerRecord = { userId = player.UserId, name = player.DisplayName, time = os.time() }
	if not store then
		if not RunService:IsStudio() then
			return "error", nil
		end
		if studioClaim then
			return "taken", studioClaim
		end
		studioClaim = mine
		return "won", mine
	end
	local activeStore = store
	local outcome, record = "error", nil :: OwnerRecord?
	local ok, err = pcall(function()
		activeStore:UpdateAsync(WordForge.UNIQUE_KEY, function(current: any)
			if typeof(current) == "table" and typeof(current.userId) == "number" then
				outcome = "taken"
				record = {
					userId = current.userId,
					name = tostring(current.name),
					time = tonumber(current.time) or 0,
				}
				return nil -- keep the existing owner
			end
			outcome = "won"
			record = mine
			return mine
		end)
	end)
	if not ok then
		warn(`[Forge] unique claim failed: {err}`)
		return "error", nil
	end
	return outcome, record
end

local function announceUnique(record: OwnerRecord)
	local text = `{record.name} FORGED THE 46-LETTER WORD! The one and only APEIRON pet is born.`
	Remote.fireAll("Announce", text, Rarities.level(46).color)
	pcall(function()
		MessagingService:PublishAsync(
			WordForge.ANNOUNCE_TOPIC,
			{ kind = "unique", userId = record.userId, name = record.name, time = record.time }
		)
	end)
end

local function grantUnique(player: Player): boolean
	if PetService.owns(player, Pets.UNIQUE_PET) then
		return true
	end
	local pet = PetService.create(player, Pets.UNIQUE_PET, 0, 46, true)
	if pet then
		-- with every slot taken, Equip Best makes room (omni pets come first)
		local profile = DataService.get(player)
		if profile and #profile.equipped >= StatsService.get(player).equipSlots then
			PetService.equipBest(player)
		else
			PetService.equip(player, pet.uid)
		end
		DataService.saveNow(player)
		return true
	end
	return false
end

local function refund(player: Player, counts: { [string]: number })
	local profile = DataService.get(player)
	if not profile then
		return
	end
	for ch, n in counts do
		profile.letters[ch] = (profile.letters[ch] or 0) + n
	end
	DataService.markDirty(player, "letters")
end

local function consume(player: Player, profile: Types.Profile, counts: { [string]: number }): boolean
	if not Formulas.hasLetters(profile.letters, counts) then
		return false
	end
	for ch, n in counts do
		local left = (profile.letters[ch] or 0) - n
		profile.letters[ch] = if left > 0 then left else nil
	end
	DataService.markDirty(player, "letters")
	return true
end

local function inscribe(player: Player, uid: string, rawWord: string): ForgeResult
	local profile = DataService.get(player)
	if not profile then
		return { ok = false, message = "Loading..." }
	end
	if not WorldService.near(player, WorldService.anchors().forge, WordForge.FORGE_DISTANCE) then
		return { ok = false, message = "Stand next to the Word Forge" }
	end
	local pet = PetService.find(player, uid)
	if not pet then
		return { ok = false, message = "Pick one of your pets" }
	end
	if pet.petId == Pets.UNIQUE_PET then
		return { ok = false, message = "This pet already carries THE WORD" }
	end
	local word = Formulas.normalizeWord(rawWord)
	local counts, problem = Formulas.letterCounts(word)
	if not counts then
		return { ok = false, message = problem or "Invalid word" }
	end
	if not Formulas.hasLetters(profile.letters, counts) then
		return { ok = false, message = "You don't have those letter tiles" }
	end

	local closeness = Formulas.closeness(word)
	local exact = Formulas.isExactWord(word)
	local resonance = Formulas.isResonanceMinute(os.time())
	local skills = StatsService.skills(player)
	local previous = pet.level

	if exact then
		if owner and owner.userId == player.UserId then
			return { ok = false, message = "You already hold THE WORD" }
		end
		if not consume(player, profile, counts) then
			return { ok = false, message = "You don't have those letter tiles" }
		end
		local outcome, record = claim(player)
		if outcome == "error" then
			refund(player, counts)
			return { ok = false, message = "The forge flickers... try again in a moment" }
		end
		if outcome == "won" and record then
			if not grantUnique(player) then
				refund(player, counts)
				return { ok = false, message = "The forge flickers... try again in a moment" }
			end
			applyOwner(record)
			announceUnique(record)
			profile.bestForged = 46
			profile.inscriptions += 1
			DataService.markDirty(player, "bestForged")
			DataService.markDirty(player, "inscriptions")
			Bus.Forged:Fire(player, 46, true)
			Bus.SecretFound:Fire(player, "the_word")
			Bus.SecretFound:Fire(player, "long_word")
			Telemetry.custom(player, "unique_pet_forged", 1)
			return {
				ok = true,
				message = "YOU FORGED THE WORD. The Apeiron pet is yours alone.",
				level = 46,
				previousLevel = previous,
				closeness = 1,
				unique = true,
				resonance = resonance,
			}
		end
		-- someone else got there first: the word still forges the highest level
		if record and owner == nil then
			applyOwner(record)
		end
	end

	local bonus = skills.forgeLevel + (if resonance then 1 else 0)
	local level = if exact then WordForge.MAX_FORGED_LEVEL else Formulas.forgedLevel(closeness, bonus)
	if level <= previous then
		if exact then
			refund(player, counts)
		end
		local name = Rarities.level(level).name
		return {
			ok = false,
			message = `This word forges {name} (Lv.{level}); your pet is already Lv.{previous}`,
			level = level,
			previousLevel = previous,
			closeness = closeness,
		}
	end
	if not exact and not consume(player, profile, counts) then
		return { ok = false, message = "You don't have those letter tiles" }
	end
	local kept = rng:NextNumber() < skills.letterRefund
	if kept then
		refund(player, counts)
	end

	pet.level = level
	profile.bestForged = math.max(profile.bestForged, level)
	profile.inscriptions += 1
	DataService.markDirty(player, "pets")
	DataService.markDirty(player, "bestForged")
	DataService.markDirty(player, "inscriptions")
	Bus.StatsDirty:Fire(player)
	Bus.Forged:Fire(player, level, false)
	if table.find(profile.equipped, pet.uid) then
		-- refresh follower visuals
		PetService.unequip(player, pet.uid)
		PetService.equip(player, pet.uid)
	end

	local rarity = Rarities.level(level)
	local def = Pets.byId[pet.petId]
	if level >= ANNOUNCE_LEVEL then
		Remote.fireAll(
			"Announce",
			`{player.DisplayName} forged a {rarity.name} {if def then def.name else pet.petId}!`,
			rarity.color
		)
	end
	if resonance then
		Bus.SecretFound:Fire(player, "resonance")
	end
	if #Formulas.chars(word) == WordForge.TARGET_LENGTH then
		Bus.SecretFound:Fire(player, "long_word")
	end
	if profile.inscriptions >= 46 then
		Bus.SecretFound:Fire(player, "inscribe46")
	end
	local message = if exact
		then `THE WORD was already forged by {if owner then owner.name else "someone"}. Your pet reaches {rarity.name}!`
		else `Inscribed {rarity.name} (Lv.{level})!`
	if kept then
		message ..= " Echo: your letters were kept!"
	end
	return {
		ok = true,
		message = message,
		level = level,
		previousLevel = previous,
		closeness = closeness,
		unique = false,
		resonance = resonance,
	}
end

-- Admin/Studio helper: forget the in-memory Studio claim.
function ForgeService.resetStudioClaim()
	if RunService:IsStudio() then
		studioClaim = nil
		owner = nil
	end
end

function ForgeService.init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(WordForge.UNIQUE_STORE)
	end)
	if ok then
		store = result
	else
		warn(`[Forge] global store unavailable: {result}`)
	end

	Remote.invoke("Inscribe", 0.5, 2, function(player, uid: unknown, word: unknown): ForgeResult
		local id = Guard.str(uid, 40)
		local text = Guard.str(word, 200)
		if not id or not text then
			return { ok = false, message = "Invalid request" }
		end
		if busy[player] then
			return { ok = false, message = "The forge is busy" }
		end
		busy[player] = true
		local okCall, result = pcall(inscribe, player, id, text)
		busy[player] = nil
		if not okCall then
			warn(`[Forge] {result}`)
			return { ok = false, message = "Something went wrong" }
		end
		return result
	end)
end

function ForgeService.start()
	-- Studio without API access: GetAsync errors; treat as "unclaimed" locally.
	if store and RunService:IsStudio() then
		local activeStore = store
		local probe = pcall(function()
			activeStore:GetAsync("probe")
		end)
		if not probe then
			store = nil
		end
	end

	task.spawn(function()
		local record = readOwner()
		if record then
			applyOwner(record)
		end
	end)

	pcall(function()
		MessagingService:SubscribeAsync(WordForge.ANNOUNCE_TOPIC, function(message)
			local data = message.Data
			if typeof(data) == "table" and data.kind == "unique" and typeof(data.userId) == "number" then
				local record =
					{ userId = data.userId, name = tostring(data.name), time = tonumber(data.time) or 0 }
				if not owner then
					applyOwner(record)
					Remote.fireAll(
						"Announce",
						`{record.name} FORGED THE 46-LETTER WORD in another server!`,
						Rarities.level(46).color
					)
				end
			end
		end)
	end)

	-- Recovery: if the global record names this player but their profile lost
	-- the pet (rollback, data incident), give it back.
	DataService.ProfileLoaded:Connect(function(player, _profile)
		task.wait(1)
		local record = owner or readOwner()
		if record and record.userId == player.UserId and player.Parent then
			if grantUnique(player) then
				Remote.notify(player, "The Apeiron pet is with you.", "rare")
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

return ForgeService
