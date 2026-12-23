--!strict
-- The single list of remotes. The server creates them at startup inside
-- ReplicatedStorage.Remotes; clients only ever look them up.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type EventName =
	-- client -> server
	"MineHit"
	| "Sell"
	| "BuyPickaxe"
	| "BuyBackpack"
	| "UnlockWorld"
	| "Travel"
	| "EquipPet"
	| "UnequipPet"
	| "EquipBest"
	| "UnequipAll"
	| "DeletePet"
	| "LockPet"
	| "FusePets"
	| "Rebirth"
	| "ClaimQuest"
	| "ClaimDaily"
	| "ClaimGift"
	| "ClaimVipChest"
	| "BuyPotion"
	| "UsePotion"
	| "SetSetting"
	| "SetAutoMine"
	| "UpgradeSkill"
	| "RespecSkills"
	| "AdminCommand"
	| "SceneSeen"
	-- server -> client
	| "Data"
	| "Stats"
	| "Notify"
	| "OreMined"
	| "Sold"
	| "ServerState"
	| "Announce"
	| "Effect"

export type FunctionName = "HatchEgg" | "RedeemCode" | "IsAdmin" | "Inscribe"

local EVENTS: { EventName } = {
	"MineHit",
	"Sell",
	"BuyPickaxe",
	"BuyBackpack",
	"UnlockWorld",
	"Travel",
	"EquipPet",
	"UnequipPet",
	"EquipBest",
	"UnequipAll",
	"DeletePet",
	"LockPet",
	"FusePets",
	"Rebirth",
	"ClaimQuest",
	"ClaimDaily",
	"ClaimGift",
	"ClaimVipChest",
	"BuyPotion",
	"UsePotion",
	"SetSetting",
	"SetAutoMine",
	"UpgradeSkill",
	"RespecSkills",
	"AdminCommand",
	"SceneSeen",
	"Data",
	"Stats",
	"Notify",
	"OreMined",
	"Sold",
	"ServerState",
	"Announce",
	"Effect",
}

local FUNCTIONS: { FunctionName } = { "HatchEgg", "RedeemCode", "IsAdmin", "Inscribe" }

local FOLDER_NAME = "Remotes"

local Net = {}

local folder: Folder? = nil

local function getFolder(): Folder
	if folder then
		return folder
	end
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing and existing:IsA("Folder") then
			folder = existing
		else
			local created = Instance.new("Folder")
			created.Name = FOLDER_NAME
			created.Parent = ReplicatedStorage
			folder = created
		end
	else
		folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
	end
	return folder :: Folder
end

-- Server only: create every remote once, before any client can look them up.
function Net.setupServer()
	assert(RunService:IsServer(), "Net.setupServer is server-only")
	local root = getFolder()
	for _, name in EVENTS do
		if not root:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = root
		end
	end
	for _, name in FUNCTIONS do
		if not root:FindFirstChild(name) then
			local remote = Instance.new("RemoteFunction")
			remote.Name = name
			remote.Parent = root
		end
	end
end

function Net.event(name: EventName): RemoteEvent
	local root = getFolder()
	local remote = if RunService:IsServer() then root:FindFirstChild(name) else root:WaitForChild(name)
	assert(remote and remote:IsA("RemoteEvent"), `missing RemoteEvent {name}`)
	return remote
end

function Net.func(name: FunctionName): RemoteFunction
	local root = getFolder()
	local remote = if RunService:IsServer() then root:FindFirstChild(name) else root:WaitForChild(name)
	assert(remote and remote:IsA("RemoteFunction"), `missing RemoteFunction {name}`)
	return remote
end

return Net
