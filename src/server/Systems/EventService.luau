--!strict
-- Server-wide events (Meteor Shower, Golden Hour, Gem Rush, Lucky Hour), the
-- purchasable Server Luck boost and the shared server state every client sees.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Rewards = require(Shared.Config.Rewards)
local Types = require(Shared.Types)
local Signal = require(Shared.Util.Signal)
local Formulas = require(Shared.Util.Formulas)
local Remote = require(script.Parent.Parent.Core.Remote)
local Bus = require(script.Parent.Parent.Core.Bus)
local MonetizationService = require(script.Parent.MonetizationService)

local EventService = {}

EventService.EventStarted = Signal.new() :: Signal.Signal<string>
EventService.EventEnded = Signal.new() :: Signal.Signal<string>

local state: Types.ServerState = {
	event = nil,
	eventEndsAt = 0,
	serverLuckEndsAt = 0,
	serverLuckBuyer = nil,
	uniqueOwner = nil,
}

local eventById: { [string]: Rewards.ServerEvent } = {}
for _, event in Rewards.events do
	eventById[event.id] = event
end

local function broadcast()
	Remote.fireAll("ServerState", state)
end

local function dirtyAll()
	for _, player in Players:GetPlayers() do
		Bus.StatsDirty:Fire(player)
	end
end

function EventService.state(): Types.ServerState
	return state
end

function EventService.activeEvent(): string?
	if state.event and state.eventEndsAt > os.time() then
		return state.event
	end
	return nil
end

function EventService.goldenHour(): boolean
	return EventService.activeEvent() == "golden"
end

function EventService.gemMultiplier(): number
	return if EventService.activeEvent() == "gemrush" then 3 else 1
end

-- Server luck from purchases and the Lucky Hour event (both affect eggs and ore spawns).
function EventService.serverLuck(): number
	local luck = 1
	if state.serverLuckEndsAt > os.time() then
		luck *= 2
	end
	if EventService.activeEvent() == "lucky" then
		luck *= 2
	end
	return luck
end

-- The luck a player's own eggs get: the purchased part is a paid random item
-- booster, so it skips players whose policy restricts those.
function EventService.hatchLuck(player: Player): number
	if MonetizationService.paidRandomRestricted(player) then
		return if EventService.activeEvent() == "lucky" then 2 else 1
	end
	return EventService.serverLuck()
end

function EventService.setUniqueOwner(name: string)
	state.uniqueOwner = name
	broadcast()
end

function EventService.startEvent(eventId: string): boolean
	local event = eventById[eventId]
	if not event then
		return false
	end
	local previous = EventService.activeEvent()
	if previous then
		EventService.EventEnded:Fire(previous)
	end
	state.event = event.id
	state.eventEndsAt = os.time() + event.duration
	broadcast()
	Remote.fireAll("Announce", `{event.name}! {event.description}`, event.color)
	EventService.EventStarted:Fire(event.id)
	dirtyAll()
	task.delay(event.duration, function()
		if state.event == event.id and state.eventEndsAt <= os.time() + 1 then
			state.event = nil
			broadcast()
			EventService.EventEnded:Fire(event.id)
			dirtyAll()
		end
	end)
	return true
end

local function pickEvent(): string
	local weights = {}
	for i, event in Rewards.events do
		weights[i] = event.weight
	end
	return Rewards.events[Formulas.pickWeighted(weights, math.random())].id
end

function EventService.init()
	MonetizationService.registerProduct("serverLuck", function(player, product)
		local now = os.time()
		state.serverLuckEndsAt = math.max(now, state.serverLuckEndsAt) + product.amount
		state.serverLuckBuyer = player.DisplayName
		broadcast()
		Remote.fireAll(
			"Announce",
			`{player.DisplayName} activated SERVER LUCK x2 for everyone!`,
			Color3.fromRGB(90, 230, 110)
		)
		dirtyAll()
		task.delay(product.amount + 1, dirtyAll)
		return true
	end)
end

function EventService.start()
	Players.PlayerAdded:Connect(function(player)
		task.wait(2)
		if player.Parent then
			Remote.fire(player, "ServerState", state)
		end
	end)

	task.spawn(function()
		state.nextEventAt = os.time() + Rewards.FIRST_EVENT_DELAY
		broadcast()
		task.wait(Rewards.FIRST_EVENT_DELAY)
		while true do
			state.nextEventAt = os.time() + Rewards.EVENT_INTERVAL
			if #Players:GetPlayers() > 0 then
				EventService.startEvent(pickEvent())
			else
				broadcast()
			end
			task.wait(Rewards.EVENT_INTERVAL)
		end
	end)
end

return EventService
