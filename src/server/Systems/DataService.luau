--!strict
-- Player persistence: one DataStore key per player, session-locked via
-- UpdateAsync, retried with backoff, autosaved on a staggered timer, saved on
-- leave and on BindToClose. Gameplay code only touches the in-memory profile
-- (DataService.get) and calls DataService.markDirty to replicate a key.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Game = require(Shared.Config.Game)
local Types = require(Shared.Types)
local ProfileSchema = require(Shared.Util.ProfileSchema)
local Signal = require(Shared.Util.Signal)
local Net = require(Shared.Net)

type Profile = Types.Profile

type Session = {
	profile: Profile,
	persist: boolean,
	saving: boolean,
	nextSave: number,
	dirty: { [string]: boolean },
	joinedAt: number,
}

local DataService = {}

DataService.ProfileLoaded = Signal.new() :: Signal.Signal<Player, Profile>

local sessions: { [Player]: Session } = {}
local loading: { [Player]: boolean } = {}
local beforeSaveHooks: { (Player, Profile) -> () } = {}
local store: DataStore? = nil
local shuttingDown = false

-- Keys never sent to the client.
local PRIVATE_KEYS: { [string]: boolean } = { receipts = true }

local LOAD_ATTEMPTS = 5
local LOCK_RETRIES = 6
local LOCK_RETRY_DELAY = 5

local function keyFor(player: Player): string
	return "u_" .. player.UserId
end

local function withRetry(attempts: number, label: string, fn: () -> ()): boolean
	local delaySeconds = 1
	for attempt = 1, attempts do
		local ok, err = pcall(fn)
		if ok then
			return true
		end
		warn(`[DataService] {label} attempt {attempt}/{attempts} failed: {err}`)
		if attempt < attempts then
			task.wait(delaySeconds)
			delaySeconds = math.min(delaySeconds * 2, 16)
		end
	end
	return false
end

local function snapshotFor(profile: Profile): { [string]: any }
	local copy = {}
	for key, value in profile :: any do
		if not PRIVATE_KEYS[key] then
			copy[key] = value
		end
	end
	return copy
end

-- ── Load ────────────────────────────────────────────────────────────────

-- Returns "ok" | "locked" | "error" and the loaded profile.
local function claim(player: Player): (string, Profile?)
	local dataStore = store
	if not dataStore then
		return "error", nil
	end
	local status = "error"
	local loaded: Profile? = nil
	local ok, err = pcall(function()
		dataStore:UpdateAsync(keyFor(player), function(stored: any)
			local now = os.time()
			if stored ~= nil and typeof(stored) ~= "table" then
				status = "error"
				return nil
			end
			local record = stored or {}
			local lock = record.lock
			if
				typeof(lock) == "table"
				and lock.jobId ~= game.JobId
				and now - (tonumber(lock.time) or 0) < Game.SESSION_LOCK_TIMEOUT
			then
				status = "locked"
				return nil
			end
			local data = ProfileSchema.reconcile(record.data or ProfileSchema.default(now), now)
			record.data = data
			record.lock = { jobId = game.JobId, time = now }
			status = "ok"
			loaded = data
			return record
		end)
	end)
	if not ok then
		warn(`[DataService] load failed for {player.Name}: {err}`)
		return "error", nil
	end
	return status, loaded
end

local function startSession(player: Player, profile: Profile, persist: boolean)
	sessions[player] = {
		profile = profile,
		persist = persist,
		saving = false,
		-- Stagger autosaves so a full server never saves on the same tick.
		nextSave = os.clock() + Game.AUTOSAVE_INTERVAL * (0.5 + (player.UserId % 97) / 97),
		dirty = {},
		joinedAt = os.clock(),
	}
	Net.event("Data"):FireClient(player, "full", snapshotFor(profile))
	DataService.ProfileLoaded:Fire(player, profile)
end

local releaseLock: (Player) -> ()

local function load(player: Player)
	if loading[player] or sessions[player] then
		return
	end
	loading[player] = true

	local status, profile = "error", nil
	for attempt = 1, LOAD_ATTEMPTS + LOCK_RETRIES do
		status, profile = claim(player)
		-- No store at all (unpublished place / API access off) never recovers:
		-- retrying only made Studio joins wait ~46 s for the temporary profile.
		if status == "ok" or not player.Parent or store == nil then
			break
		end
		if status == "locked" and attempt <= LOCK_RETRIES then
			-- The previous server may still be writing the final save.
			task.wait(LOCK_RETRY_DELAY)
		elseif status == "error" and attempt <= LOAD_ATTEMPTS then
			task.wait(math.min(2 ^ attempt, 16))
		else
			break
		end
	end
	loading[player] = nil

	if not player.Parent then
		if status == "ok" then
			releaseLock(player)
		end
		return
	end

	if status == "ok" and profile then
		startSession(player, profile, true)
	elseif RunService:IsStudio() then
		-- Unpublished place / API access off: play with a throwaway profile.
		warn(
			"[DataService] DataStore unavailable in Studio — using a temporary profile (nothing will save)"
		)
		startSession(player, ProfileSchema.default(os.time()), false)
	elseif status == "locked" then
		player:Kick("Your data is still saving from another server. Please rejoin in a moment!")
	else
		-- Never let a player continue on a default profile: it would
		-- overwrite their real save on the next autosave.
		player:Kick("We couldn't load your data (Roblox servers are busy). Please rejoin!")
	end
end

-- ── Save ────────────────────────────────────────────────────────────────

local function save(player: Player, session: Session, release: boolean): boolean
	if not session.persist then
		return true
	end
	local dataStore = store
	if not dataStore then
		return false
	end
	while session.saving do
		task.wait(0.1)
	end
	session.saving = true
	for _, hook in beforeSaveHooks do
		local ok, err = pcall(hook, player, session.profile)
		if not ok then
			warn(`[DataService] beforeSave hook failed: {err}`)
		end
	end
	local profile = session.profile
	local lockLost = false
	local ok = withRetry(3, `save {player.Name}`, function()
		dataStore:UpdateAsync(keyFor(player), function(stored: any)
			local now = os.time()
			local record = if typeof(stored) == "table" then stored else {}
			local lock = record.lock
			if
				typeof(lock) == "table"
				and lock.jobId ~= game.JobId
				and now - (tonumber(lock.time) or 0) < Game.SESSION_LOCK_TIMEOUT
			then
				-- Another server owns this profile now; never overwrite it.
				lockLost = true
				return nil
			end
			record.data = profile
			record.lock = if release then nil else { jobId = game.JobId, time = now }
			return record
		end)
	end)
	session.saving = false
	if lockLost then
		warn(`[DataService] session lock lost for {player.Name}; save skipped`)
		return false
	end
	return ok
end

releaseLock = function(player: Player)
	local dataStore = store
	if not dataStore then
		return
	end
	withRetry(3, `release {player.Name}`, function()
		dataStore:UpdateAsync(keyFor(player), function(stored: any)
			if typeof(stored) ~= "table" then
				return nil
			end
			if typeof(stored.lock) == "table" and stored.lock.jobId == game.JobId then
				stored.lock = nil
				return stored
			end
			return nil
		end)
	end)
end

-- ── Replication ─────────────────────────────────────────────────────────

local function flushDirty()
	for player, session in sessions do
		if next(session.dirty) ~= nil then
			local remote = Net.event("Data")
			for key in session.dirty do
				remote:FireClient(player, "set", key, (session.profile :: any)[key])
			end
			table.clear(session.dirty)
		end
	end
end

-- ── Public API ──────────────────────────────────────────────────────────

function DataService.get(player: Player): Profile?
	local session = sessions[player]
	return if session then session.profile else nil
end

-- Yields until the player's profile is loaded (or they leave / time runs out).
function DataService.await(player: Player, timeout: number?): Profile?
	local deadline = os.clock() + (timeout or 60)
	while player.Parent and os.clock() < deadline do
		local session = sessions[player]
		if session then
			return session.profile
		end
		task.wait(0.2)
	end
	return nil
end

-- Queue a top-level profile key for replication (coalesced per frame).
function DataService.markDirty(player: Player, key: string)
	local session = sessions[player]
	if session and not PRIVATE_KEYS[key] then
		session.dirty[key] = true
	end
end

function DataService.resync(player: Player)
	local session = sessions[player]
	if session then
		Net.event("Data"):FireClient(player, "full", snapshotFor(session.profile))
	end
end

-- Immediate save (used by ProcessReceipt). Returns true when persisted.
function DataService.saveNow(player: Player): boolean
	local session = sessions[player]
	if not session then
		return false
	end
	return save(player, session, false)
end

function DataService.isPersistent(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.persist
end

function DataService.sessionSeconds(player: Player): number
	local session = sessions[player]
	return if session then os.clock() - session.joinedAt else 0
end

-- Hooks run synchronously right before every save (must not yield).
function DataService.beforeSave(hook: (Player, Profile) -> ())
	table.insert(beforeSaveHooks, hook)
end

function DataService.players(): { Player }
	local list = {}
	for player in sessions do
		table.insert(list, player)
	end
	return list
end

-- ── Lifecycle ───────────────────────────────────────────────────────────

function DataService.init()
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(Game.DATASTORE_NAME)
	end)
	if not ok then
		warn(`[DataService] GetDataStore failed: {err}`)
	end
end

function DataService.start()
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if not session then
			return
		end
		if not shuttingDown then
			save(player, session, true)
		end
		sessions[player] = nil
	end)

	RunService.Heartbeat:Connect(flushDirty)

	task.spawn(function()
		while true do
			task.wait(5)
			local now = os.clock()
			for player, session in sessions do
				if now >= session.nextSave and not session.saving then
					session.nextSave = now + Game.AUTOSAVE_INTERVAL
					task.spawn(save, player, session, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		shuttingDown = true
		local pending = 0
		for player, session in sessions do
			pending += 1
			task.spawn(function()
				save(player, session, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + (if RunService:IsStudio() then 3 else 25)
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService
