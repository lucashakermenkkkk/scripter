--!strict
-- Client-side read-only mirror of the server state. The server owns every
-- number; this module only stores what it was sent and tells the UI when a
-- key changed. Nothing here is ever trusted by the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Signal = require(Shared.Util.Signal)
local Net = require(Shared.Net)

type Profile = Types.Profile

local State = {}

State.profile = nil :: Profile?
State.stats = nil :: Types.Stats?
State.server = {
	event = nil,
	eventEndsAt = 0,
	serverLuckEndsAt = 0,
	serverLuckBuyer = nil,
	uniqueOwner = nil,
} :: Types.ServerState
State.loadedAt = 0 -- os.clock() when the profile first arrived (session gifts)
State.giftsClaimed = {} :: { [number]: boolean }
State.isAdmin = false

-- Fired with the changed top-level key ("*" after a full snapshot).
State.Changed = Signal.new() :: Signal.Signal<string>
State.StatsChanged = Signal.new() :: Signal.Signal<Types.Stats>
State.ServerChanged = Signal.new() :: Signal.Signal<Types.ServerState>
State.Loaded = Signal.new() :: Signal.Signal<Profile>

function State.ready(): boolean
	return State.profile ~= nil
end

-- Yields until the first snapshot arrives.
function State.await(): Profile
	while not State.profile do
		task.wait(0.1)
	end
	return State.profile :: Profile
end

-- Calls `fn` now (if loaded) and whenever one of `keys` changes.
function State.watch(keys: { string }, fn: () -> ()): Signal.Connection
	local lookup: { [string]: boolean } = {}
	for _, key in keys do
		lookup[key] = true
	end
	if State.profile then
		task.spawn(fn)
	end
	return State.Changed:Connect(function(key: string)
		if key == "*" or lookup[key] then
			fn()
		end
	end)
end

function State.onStats(fn: (Types.Stats) -> ()): Signal.Connection
	if State.stats then
		task.spawn(fn, State.stats)
	end
	return State.StatsChanged:Connect(fn)
end

function State.sessionSeconds(): number
	return if State.loadedAt > 0 then os.clock() - State.loadedAt else 0
end

function State.findPet(uid: string): Types.PetInstance?
	local profile = State.profile
	if not profile then
		return nil
	end
	for _, pet in profile.pets do
		if pet.uid == uid then
			return pet
		end
	end
	return nil
end

function State.isEquipped(uid: string): boolean
	local profile = State.profile
	return profile ~= nil and table.find(profile.equipped, uid) ~= nil
end

function State.hasPass(key: string): boolean
	local stats = State.stats
	return stats ~= nil and stats.passes[key] == true
end

function State.init()
	Net.event("Data").OnClientEvent:Connect(function(kind: string, a: any, b: any)
		if kind == "full" then
			local first = State.profile == nil
			State.profile = a
			if first then
				State.loadedAt = os.clock()
				State.Loaded:Fire(a)
			end
			State.Changed:Fire("*")
		elseif kind == "set" and State.profile then
			(State.profile :: any)[a] = b
			State.Changed:Fire(a)
		end
	end)
	Net.event("Stats").OnClientEvent:Connect(function(stats: Types.Stats)
		State.stats = stats
		State.StatsChanged:Fire(stats)
	end)
	Net.event("ServerState").OnClientEvent:Connect(function(server: Types.ServerState)
		State.server = server
		State.ServerChanged:Fire(server)
	end)
	Net.event("Effect").OnClientEvent:Connect(function(kind: string, index: any)
		if kind == "Gift" and typeof(index) == "number" then
			State.giftsClaimed[index] = true
			State.Changed:Fire("gifts")
		end
	end)
end

function State.start()
	task.spawn(function()
		local ok, result = pcall(function()
			return Net.func("IsAdmin"):InvokeServer()
		end)
		State.isAdmin = ok and result == true
	end)
end

return State
