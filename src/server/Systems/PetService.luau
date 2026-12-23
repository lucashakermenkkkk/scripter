--!strict
-- Pet inventory: creation, equip/unequip, Equip Best, delete, lock and
-- 5-into-1 fusion (Normal → Golden → Rainbow). Soulbound pets (the unique
-- 46-letter pet and the Rune Warden) can never be deleted, fused or traded.
-- Equipped pets are mirrored to a player attribute so every client can render
-- everyone's followers without extra remotes.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Pets = require(Shared.Config.Pets)
local Types = require(Shared.Types)
local Formulas = require(Shared.Util.Formulas)
local Guard = require(script.Parent.Parent.Core.Guard)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local StatsService = require(script.Parent.StatsService)

type PetInstance = Types.PetInstance

local PetService = {}

local MAX_BATCH = 100

local function findPet(profile: Types.Profile, uid: string): (PetInstance?, number?)
	for index, pet in profile.pets do
		if pet.uid == uid then
			return pet, index
		end
	end
	return nil, nil
end

local function isEquipped(profile: Types.Profile, uid: string): boolean
	return table.find(profile.equipped, uid) ~= nil
end

-- Replicates the visual description of equipped pets (for followers).
local function publishEquipped(player: Player, profile: Types.Profile)
	local list = {}
	for _, uid in profile.equipped do
		local pet = findPet(profile, uid)
		if pet then
			table.insert(list, { pet.petId, pet.tier, pet.level, pet.size or 0 })
		end
	end
	player:SetAttribute("EquippedPets", HttpService:JSONEncode(list))
end

local function changed(player: Player, profile: Types.Profile, equipChanged: boolean)
	DataService.markDirty(player, "pets")
	if equipChanged then
		DataService.markDirty(player, "equipped")
		publishEquipped(player, profile)
		Bus.PetEquipped:Fire(player)
	end
	Bus.StatsDirty:Fire(player)
end

function PetService.isSoulbound(pet: PetInstance): boolean
	if pet.soulbound then
		return true
	end
	local def = Pets.byId[pet.petId]
	return def ~= nil and def.soulbound == true
end

-- Trading/selling is never allowed for soulbound pets.
function PetService.isTradeable(pet: PetInstance): boolean
	return not PetService.isSoulbound(pet) and not pet.locked
end

function PetService.hasRoom(player: Player, count: number): boolean
	local profile = DataService.get(player)
	if not profile then
		return false
	end
	return #profile.pets + count <= StatsService.get(player).storage
end

function PetService.find(player: Player, uid: string): PetInstance?
	local profile = DataService.get(player)
	if not profile then
		return nil
	end
	return (findPet(profile, uid))
end

function PetService.owns(player: Player, petId: string): boolean
	local profile = DataService.get(player)
	if not profile then
		return false
	end
	for _, pet in profile.pets do
		if pet.petId == petId then
			return true
		end
	end
	return false
end

-- Adds a pet. `force` ignores the storage cap (unique/reward pets must never
-- be lost to a full inventory).
function PetService.create(
	player: Player,
	petId: string,
	tier: number?,
	level: number?,
	force: boolean?,
	size: number?
): PetInstance?
	local profile = DataService.get(player)
	local def = Pets.byId[petId]
	if not profile or not def then
		return nil
	end
	if not force and not PetService.hasRoom(player, 1) then
		return nil
	end
	profile.petSeq += 1
	local pet: PetInstance = {
		uid = `{player.UserId}-{profile.petSeq}`,
		petId = petId,
		tier = math.clamp(tier or 0, 0, Pets.MAX_TIER),
		level = math.clamp(level or def.level, 1, 46),
		size = if size and size > 0 then math.min(size, Pets.MAX_SIZE) else nil,
		-- Huge pets start locked: nobody should delete one by accident
		locked = def.soulbound == true or (size or 0) >= Pets.MAX_SIZE,
		soulbound = if def.soulbound then true else nil,
	}
	table.insert(profile.pets, pet)
	if not profile.petIndex[petId] then
		profile.petIndex[petId] = true
		DataService.markDirty(player, "petIndex")
	end
	changed(player, profile, false)
	return pet
end

function PetService.equip(player: Player, uid: string): boolean
	local profile = DataService.get(player)
	if not profile or isEquipped(profile, uid) or not findPet(profile, uid) then
		return false
	end
	if #profile.equipped >= StatsService.get(player).equipSlots then
		Remote.notify(player, "All pet slots are full! Unequip one or get more slots.", "error")
		return false
	end
	table.insert(profile.equipped, uid)
	changed(player, profile, true)
	return true
end

function PetService.unequip(player: Player, uid: string): boolean
	local profile = DataService.get(player)
	if not profile then
		return false
	end
	local index = table.find(profile.equipped, uid)
	if not index then
		return false
	end
	table.remove(profile.equipped, index)
	changed(player, profile, true)
	return true
end

function PetService.equipBest(player: Player)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local stats = StatsService.get(player)
	local skills = StatsService.skills(player)
	profile.equipped = Formulas.bestPets(profile.pets, stats.equipSlots, profile.rebirths, skills.petBoost)
	changed(player, profile, true)
end

-- Removes pets by uid (skips locked/soulbound). Returns how many were removed.
function PetService.remove(player: Player, uids: { string }): number
	local profile = DataService.get(player)
	if not profile then
		return 0
	end
	local doomed: { [string]: boolean } = {}
	for _, uid in uids do
		local pet = findPet(profile, uid)
		if pet and not pet.locked and not PetService.isSoulbound(pet) then
			doomed[uid] = true
		end
	end
	local removed = 0
	local equipChanged = false
	for i = #profile.pets, 1, -1 do
		if doomed[profile.pets[i].uid] then
			table.remove(profile.pets, i)
			removed += 1
		end
	end
	for i = #profile.equipped, 1, -1 do
		if doomed[profile.equipped[i]] then
			table.remove(profile.equipped, i)
			equipChanged = true
		end
	end
	if removed > 0 then
		changed(player, profile, equipChanged)
	end
	return removed
end

-- Fuses FUSE_COUNT copies (same species, tier and level) into one of the next
-- tier. The result keeps the size of the pet the player picked.
function PetService.fuse(player: Player, uid: string): PetInstance?
	local profile = DataService.get(player)
	if not profile then
		return nil
	end
	local base = findPet(profile, uid)
	if not base or PetService.isSoulbound(base) then
		return nil
	end
	if base.tier >= Pets.MAX_TIER then
		Remote.notify(player, "This pet is already Rainbow!", "error")
		return nil
	end
	local group: { string } = { base.uid }
	for _, pet in Formulas.fuseMaterials(profile.pets, base) do
		if #group >= Pets.FUSE_COUNT then
			break
		end
		table.insert(group, pet.uid)
	end
	if #group < Pets.FUSE_COUNT then
		Remote.notify(player, `You need {Pets.FUSE_COUNT} identical unlocked pets to fuse`, "error")
		return nil
	end
	local wasEquipped = isEquipped(profile, base.uid)
	local petId, tier, level, size = base.petId, base.tier + 1, base.level, base.size
	-- base may be locked by the player; unlock for the merge
	base.locked = false
	PetService.remove(player, group)
	local result = PetService.create(player, petId, tier, level, true, size)
	if result and wasEquipped then
		PetService.equip(player, result.uid)
	end
	return result
end

local function uidList(value: unknown): { string }?
	if typeof(value) == "string" then
		local uid = Guard.str(value, 40)
		return if uid then { uid } else nil
	end
	if typeof(value) ~= "table" then
		return nil
	end
	local list = {}
	for i, item in value :: { any } do
		if i > MAX_BATCH then
			return nil
		end
		local uid = Guard.str(item, 40)
		if not uid then
			return nil
		end
		table.insert(list, uid)
	end
	return list
end

function PetService.init()
	Remote.on("EquipPet", 6, 12, function(player, uid: unknown)
		local id = Guard.str(uid, 40)
		if id then
			PetService.equip(player, id)
		end
	end)
	Remote.on("UnequipPet", 6, 12, function(player, uid: unknown)
		local id = Guard.str(uid, 40)
		if id then
			PetService.unequip(player, id)
		end
	end)
	Remote.on("EquipBest", 1, 3, function(player)
		PetService.equipBest(player)
	end)
	Remote.on("UnequipAll", 1, 3, function(player)
		local profile = DataService.get(player)
		if profile and #profile.equipped > 0 then
			profile.equipped = {}
			changed(player, profile, true)
		end
	end)
	Remote.on("DeletePet", 2, 4, function(player, uids: unknown)
		local list = uidList(uids)
		if not list then
			return
		end
		local removed = PetService.remove(player, list)
		if removed > 0 then
			Remote.notify(player, `Deleted {removed} pet{if removed == 1 then "" else "s"}`, "info")
		end
	end)
	Remote.on("LockPet", 4, 8, function(player, uid: unknown, locked: unknown)
		local id = Guard.str(uid, 40)
		local flag = Guard.bool(locked)
		local profile = DataService.get(player)
		if not id or flag == nil or not profile then
			return
		end
		local pet = findPet(profile, id)
		if pet and not PetService.isSoulbound(pet) then
			pet.locked = flag
			DataService.markDirty(player, "pets")
		end
	end)
	Remote.on("FusePets", 1, 3, function(player, uid: unknown)
		local id = Guard.str(uid, 40)
		if not id then
			return
		end
		local result = PetService.fuse(player, id)
		if result then
			local def = Pets.byId[result.petId]
			local tierName = Pets.TIERS[result.tier + 1].name
			Remote.notify(player, `Fused a {tierName} {if def then def.name else result.petId}!`, "rare")
			Remote.fire(player, "Effect", "Fuse", result.petId, result.tier, result.level)
		end
	end)
end

function PetService.start()
	DataService.ProfileLoaded:Connect(function(player, profile)
		publishEquipped(player, profile)
	end)
	for _, player in Players:GetPlayers() do
		local profile = DataService.get(player)
		if profile then
			publishEquipped(player, profile)
		end
	end
end

return PetService
