--!strict
-- Server-side remote registration. Every handler is rate limited and runs in
-- a protected call so a malformed request can never kill the connection.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local RateLimit = require(script.Parent.RateLimit)

local Remote = {}

function Remote.on(name: Net.EventName, rate: number, burst: number, handler: (Player, ...any) -> ())
	Net.event(name).OnServerEvent:Connect(function(player: Player, ...: any)
		if not RateLimit.allow(player, name, rate, burst) then
			return
		end
		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(`[Remote:{name}] {player.Name}: {err}`)
		end
	end)
end

function Remote.invoke(
	name: Net.FunctionName,
	rate: number,
	burst: number,
	handler: (Player, ...any) -> ...any
)
	Net.func(name).OnServerInvoke = function(player: Player, ...: any): ...any
		if not RateLimit.allow(player, name, rate, burst) then
			return false, "Slow down!"
		end
		local results = table.pack(pcall(handler, player, ...))
		if not results[1] then
			warn(`[Remote:{name}] {player.Name}: {results[2]}`)
			return false, "Something went wrong"
		end
		return table.unpack(results, 2, results.n)
	end
end

function Remote.fire(player: Player, name: Net.EventName, ...: any)
	Net.event(name):FireClient(player, ...)
end

function Remote.fireAll(name: Net.EventName, ...: any)
	Net.event(name):FireAllClients(...)
end

-- Toast notification on the player's screen. kind: info | success | error | rare
function Remote.notify(player: Player, text: string, kind: string?)
	Net.event("Notify"):FireClient(player, text, kind or "info")
end

return Remote
