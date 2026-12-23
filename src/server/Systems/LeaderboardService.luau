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
local Signal = require(Shared.Util.Signal)
local NumberFormat = require(Shared.Util.NumberFormat)
local DataService = require(script.Parent.DataService)
local WorldService = require(script.Parent.WorldService)

local LeaderboardService = {}

-- (stat, userId, name, board part) of the current #1, fired on every refresh.
LeaderboardService.Top = Signal.new() :: Signal.Signal<string, number, string, BasePart>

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
local OFFLINE_INTERVAL = 15 -- no store to read: only ranks this server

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

local function boardPart(stat: string): BasePart?
	for _, part in WorldService.anchors().folder:GetDescendants() do
		if part:IsA("BasePart") and part:HasTag("Leaderboard") and part:GetAttribute("Stat") == stat then
			return part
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

type Entry = { userId: number, value: number }

-- Top ten from the store. Without one (unpublished place) rank whoever is on
-- this server, so the boards and statues can be seen in Studio too.
local function topEntries(board: Board): { Entry }?
	local entries: { Entry } = {}
	local store = board.store
	if store then
		local ok, page = pcall(function()
			return store:GetSortedAsync(false, 10):GetCurrentPage()
		end)
		if not ok then
			return nil
		end
		for _, entry in page do
			table.insert(entries, { userId = tonumber(entry.key) or 0, value = board.decode(entry.value) })
		end
		return entries
	end
	for _, player in Players:GetPlayers() do
		local profile = DataService.get(player)
		local value = if profile then board.read(profile) else 0
		if value > 0 then
			table.insert(entries, { userId = player.UserId, value = value })
		end
	end
	table.sort(entries, function(a, b)
		return a.value > b.value
	end)
	return entries
end

local function refresh(board: Board)
	local part = boardPart(board.stat)
	local gui = part and part:FindFirstChildOfClass("SurfaceGui")
	local entries = if gui then topEntries(board) else nil
	if not part or not gui or not entries then
		return
	end
	for i = 1, 10 do
		local row = gui:FindFirstChild("Row" .. i)
		if row and row:IsA("TextLabel") then
			local entry = entries[i]
			row.Text = if entry
				then `{i}. {nameFor(entry.userId)}  {board.format(entry.value)}`
				else `{i}. ---`
		end
	end
	local first = entries[1]
	if first and first.userId > 0 then
		LeaderboardService.Top:Fire(board.stat, first.userId, nameFor(first.userId), part)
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
			task.wait(if boards[1].store then READ_INTERVAL else OFFLINE_INTERVAL)
		end
	end)
end

return LeaderboardService
