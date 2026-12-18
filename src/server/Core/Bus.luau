--!strict
-- Server-wide gameplay events. Systems fire facts here; listeners (quests,
-- tutorial, telemetry, leaderboards) subscribe without the emitters having to
-- know about them, which keeps the require graph acyclic.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

return {
	OreMined = Signal.new() :: Signal.Signal<Player, string, number>, -- player, oreId, amount
	Sold = Signal.new() :: Signal.Signal<Player, number, number>, -- player, coins, oreCount
	CoinsEarned = Signal.new() :: Signal.Signal<Player, number>,
	EggHatched = Signal.new() :: Signal.Signal<Player, string, number>, -- player, eggId, count
	PetEquipped = Signal.new() :: Signal.Signal<Player>,
	PickaxeBought = Signal.new() :: Signal.Signal<Player, number>,
	BackpackBought = Signal.new() :: Signal.Signal<Player, number>,
	WorldUnlocked = Signal.new() :: Signal.Signal<Player, string>,
	Rebirthed = Signal.new() :: Signal.Signal<Player, number>,
	PlayMinute = Signal.new() :: Signal.Signal<Player>,
	BagFull = Signal.new() :: Signal.Signal<Player>,
	StatsDirty = Signal.new() :: Signal.Signal<Player>, -- ask StatsService to recompute
}
