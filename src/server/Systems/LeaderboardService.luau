--!strict
-- Global leaderboards (OrderedDataStore) shown on the hub boards: lifetime
-- coins, rebirths and best forged rarity level. Coins go past 2^53, so they
-- are stored as fixed-point log10 to keep ordering exact and integer.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Game = require(Shared.Config.Game)
local Rarities = require(Shared.Config.Rarities)
local Types = require(Shared.Types)
local NumberFormat = require(Shared.Util.NumberFormat)
local DataService = require(script.Parent.DataService)
local WorldService = require(script.Parent.WorldService)

local LeaderboardService = {}

type Board = {
	stat: string,
	read: (Types.Profile) -> number,
	encode: (number) -> number,
	decode: (number) -> number,
	format: (number) -> string,
	store: OrderedDataStore?,
}

local LOG_SCALE = 1e9
local WRITE_INTERVAL = 90
local READ_INTERVAL = 120

local boards: { Board } = {
	{
		stat = "Coins",
		read = function(profile)
			return profile.totalCoins
		end,
		encode = function(value)
			return math.floor(math.log10(math.max(value, 0) + 1) * LOG_SCALE)
		end,
		decode = function(stored)
			return 10 ^ (stored / LOG_SCALE) - 1
		end,
		format = NumberFormat.abbreviate,
		store = nil,
	},
	{
		stat = "Rebirths",
		read = function(profile)
			return profile.rebirths
		end,
		encode = math.floor,
		decode = function(stored)
			return stored
		end,
		format = function(value)
			return NumberFormat.commas(value)
		end,
		store = nil,
	},
	{
		stat = "Forge",
		read = function(profile)
			return profile.bestForged
		end,
		encode = math.floor,
		decode = function(stored)
			return stored
		end,
		format = function(value)
			return if value > 0 then `Lv.{value} {Rarities.level(value).name}` else "-"
		end,
		store = nil,
	},
}

local nameCache: { [number]: string } = {}

local function nameFor(userId: number): string
	local cached = nameCache[userId]
	if cached then
		return cached
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		nameCache[userId] = player.DisplayName
		return player.DisplayName
	end
	local ok, result = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local name = if ok and typeof(result) == "string" then result else "???"
	nameCache[userId] = name
	return name
end

local function boardGui(stat: string): SurfaceGui?
	for _, part in WorldService.anchors().folder:GetDescendants() do
		if part:IsA("BasePart") and part:HasTag("Leaderboard") and part:GetAttribute("Stat") == stat then
			return part:FindFirstChildOfClass("SurfaceGui")
		end
	end
	return nil
end

local function writeAll()
	for _, player in Players:GetPlayers() do
		local profile = DataService.get(player)
		if profile and DataService.isPersistent(player) then
			for _, board in boards do
				local store = board.store
				if store then
					local value = board.encode(board.read(profile))
					if value > 0 then
						pcall(function()
							store:SetAsync(tostring(player.UserId), value)
						end)
					end
				end
			end
		end
		task.wait(0.5)
	end
end

local function refresh(board: Board)
	local store = board.store
	local gui = boardGui(board.stat)
	if not store or not gui then
		return
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, 10)
	end)
	if not ok or not pages then
		return
	end
	local entries = pages:GetCurrentPage()
	for i = 1, 10 do
		local row = gui:FindFirstChild("Row" .. i)
		if row and row:IsA("TextLabel") then
			local entry = entries[i]
			if entry then
				local userId = tonumber(entry.key) or 0
				row.Text = `{i}. {nameFor(userId)}  {board.format(board.decode(entry.value))}`
			else
				row.Text = `{i}. ---`
			end
		end
	end
end

function LeaderboardService.init()
	for _, board in boards do
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(Game.LEADERBOARD_PREFIX .. board.stat)
		end)
		if ok then
			board.store = store
		end
	end
end

function LeaderboardService.start()
	task.spawn(function()
		task.wait(15)
		while true do
			writeAll()
			task.wait(WRITE_INTERVAL)
		end
	end)
	task.spawn(function()
		task.wait(20)
		while true do
			for _, board in boards do
				refresh(board)
				task.wait(2)
			end
			task.wait(READ_INTERVAL)
		end
	end)
end

return LeaderboardService
