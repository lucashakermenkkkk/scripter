--!strict
-- Ore nodes, mining, drops and selling — all server-authoritative.
--   * Nodes live on fixed slots per island (from the world anchors) and
--     respawn with a fresh ore roll (server luck applies to Rare+).
--   * A hit is accepted only from a player in the same zone, within reach,
--     at most at their swing rate, and with room in the bag.
--   * Shared nodes pay every player who dealt at least CONTRIBUTION_SHARE.
--   * Meteor Shower rocks in the hub are mined by hits (not damage) so new
--     and veteran players contribute equally; they pay minutes of income.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Game = require(Shared.Config.Game)
local Ores = require(Shared.Config.Ores)
local Rarities = require(Shared.Config.Rarities)
local Rewards = require(Shared.Config.Rewards)
local Worlds = require(Shared.Config.Worlds)
local Formulas = require(Shared.Util.Formulas)
local NumberFormat = require(Shared.Util.NumberFormat)
local OreModels = require(Shared.Models.OreModels)
local Guard = require(script.Parent.Parent.Core.Guard)
local Remote = require(script.Parent.Parent.Core.Remote)
local RateLimit = require(script.Parent.Parent.Core.RateLimit)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MonetizationService = require(script.Parent.MonetizationService)
local EventService = require(script.Parent.EventService)
local StatsService = require(script.Parent.StatsService)
local WorldService = require(script.Parent.WorldService)

local MiningService = {}

type Node = {
	id: number,
	zone: string,
	slot: number,
	oreId: string,
	meteor: boolean,
	hp: number,
	maxHp: number,
	position: Vector3,
	size: number,
	model: Model,
	damage: { [Player]: number },
	alive: boolean,
}

local rng = Random.new()
local function roll(): number
	return rng:NextNumber()
end

local nodes: { [number]: Node } = {}
local nextId = 0
local folders: { [string]: Folder } = {}
local lastSell: { [Player]: number } = {}
local lastFullWarning: { [Player]: number } = {}
local autoNext: { [Player]: number } = {}
local lastSecret = -math.huge -- os.clock() of the last "a secret stirs" shout

local METEOR_CONTRIBUTION = 0.05
local SECRET_SHOUT_COOLDOWN = 20
local METEOR_INCOME_MINUTES = 3

local function folderFor(zone: string): Folder
	local existing = folders[zone]
	if existing then
		return existing
	end
	local zoneFolder = WorldService.anchors().folder:FindFirstChild(zone)
	local folder = Instance.new("Folder")
	folder.Name = "Nodes"
	folder.Parent = zoneFolder or WorldService.anchors().folder
	folders[zone] = folder
	return folder
end

local function playersInZone(zone: string): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if WorldService.zone(player) == zone then
			table.insert(list, player)
		end
	end
	return list
end

local function register(node: Node)
	node.model:SetAttribute("NodeId", node.id)
	node.model:SetAttribute("HP", node.hp)
	node.model:SetAttribute("MaxHP", node.maxHp)
	node.model.Parent = folderFor(node.zone)
	nodes[node.id] = node
end

local spawnOre: (zone: string, slot: number) -> ()

spawnOre = function(zone: string, slot: number)
	local positions = WorldService.anchors().nodes[zone]
	if not positions or not positions[slot] then
		return
	end
	local oreId = Formulas.rollOre(zone, EventService.serverLuck(), roll)
	local ore = oreId and Ores.byId[oreId]
	if not ore then
		return
	end
	nextId += 1
	local model = OreModels.build(ore, positions[slot], rng)
	register({
		id = nextId,
		zone = zone,
		slot = slot,
		oreId = ore.id,
		meteor = false,
		hp = ore.hp,
		maxHp = ore.hp,
		position = positions[slot],
		size = OreModels.size(ore),
		model = model,
		damage = {},
		alive = true,
	})
	if
		ore.rarity == "Secret"
		and #Players:GetPlayers() > 0
		and os.clock() - lastSecret > SECRET_SHOUT_COOLDOWN
	then
		lastSecret = os.clock()
		local world = Worlds.byId[zone]
		Remote.fireAll(
			"Announce",
			`A secret stirs... {ore.name} appeared in {if world then world.name else zone}!`,
			Rarities.get(ore.rarity).color
		)
	end
end

local function spawnMeteors()
	local spots = table.clone(WorldService.anchors().meteorSpots)
	local count = math.min(Rewards.METEOR_COUNT, #spots)
	local hits = 30 + 10 * #Players:GetPlayers()
	for _ = 1, count do
		local position = table.remove(spots, rng:NextInteger(1, #spots)) :: Vector3
		nextId += 1
		register({
			id = nextId,
			zone = Worlds.HUB_ID,
			slot = 0,
			oreId = "meteor",
			meteor = true,
			hp = hits,
			maxHp = hits,
			position = position,
			size = 7,
			model = OreModels.meteor(position, rng),
			damage = {},
			alive = true,
		})
	end
end

local function clearMeteors()
	for id, node in nodes do
		if node.meteor then
			node.alive = false
			node.model:Destroy()
			nodes[id] = nil
		end
	end
end

-- ── Drops ───────────────────────────────────────────────────────────────

local function grantOre(player: Player, node: Node)
	local profile = DataService.get(player)
	local ore = Ores.byId[node.oreId]
	if not profile or not ore then
		return
	end
	local stats = StatsService.get(player)
	local skills = StatsService.skills(player)
	local amount = if roll() < skills.doubleOre then 2 else 1
	amount = math.max(0, math.min(amount, stats.capacity - profile.oreCount))
	if amount > 0 then
		profile.ores[ore.id] = (profile.ores[ore.id] or 0) + amount
		profile.oreCount += amount
		profile.stats.oresMined += amount
		DataService.markDirty(player, "ores")
		DataService.markDirty(player, "oreCount")
		DataService.markDirty(player, "stats")
	end
	if not profile.oreIndex[ore.id] then
		profile.oreIndex[ore.id] = true
		DataService.markDirty(player, "oreIndex")
	end
	local gems = Formulas.gemDrop(ore.id, stats.gemMultiplier, roll)
	if gems > 0 then
		EconomyService.addGems(player, gems, "Gameplay", "ore_" .. ore.id)
	end
	local letters = Formulas.letterDrop(ore.id, stats.letterMultiplier, roll)
	EconomyService.addLetters(player, letters)
	Remote.fire(player, "OreMined", ore.id, amount, gems, letters, node.position, 0)
	if amount > 0 then
		Bus.OreMined:Fire(player, ore.id, amount)
	end
	if ore.rarity == "Secret" then
		local grade = Rarities.get(ore.rarity)
		Remote.fireAll("Announce", `{player.DisplayName} mined a SECRET {ore.name}!`, grade.color)
	end
end

local function grantMeteor(player: Player, node: Node)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local stats = StatsService.get(player)
	local worldIndex = Formulas.bestWorldIndex(profile.worlds)
	local coins = Formulas.incomePerMinute(worldIndex, stats.coinMultiplier) * METEOR_INCOME_MINUTES
	EconomyService.addCoins(player, coins, "Gameplay", "meteor")
	local gems = math.floor((10 + 5 * worldIndex) * EventService.gemMultiplier())
	EconomyService.addGems(player, gems, "Gameplay", "meteor")
	local letters = { Formulas.rollLetter(roll), Formulas.rollLetter(roll) }
	EconomyService.addLetters(player, letters)
	Remote.fire(player, "OreMined", "meteor", 0, gems, letters, node.position, coins)
end

local function breakNode(node: Node)
	node.alive = false
	nodes[node.id] = nil
	local threshold = node.maxHp * (if node.meteor then METEOR_CONTRIBUTION else Game.CONTRIBUTION_SHARE)
	local top: Player? = nil
	local topDamage = 0
	for player, dealt in node.damage do
		if dealt > topDamage and player.Parent then
			top, topDamage = player, dealt
		end
	end
	for player, dealt in node.damage do
		if player.Parent and (dealt >= threshold or player == top) then
			if node.meteor then
				grantMeteor(player, node)
			else
				grantOre(player, node)
			end
		end
	end
	for _, player in playersInZone(node.zone) do
		Remote.fire(player, "Effect", "Break", node.position, node.oreId)
	end
	node.model:Destroy()
	if not node.meteor then
		task.delay(
			rng:NextNumber(Game.NODE_RESPAWN_MIN, Game.NODE_RESPAWN_MAX),
			spawnOre,
			node.zone,
			node.slot
		)
	end
end

-- ── Selling ─────────────────────────────────────────────────────────────

function MiningService.sell(player: Player): boolean
	local profile = DataService.get(player)
	if not profile or profile.oreCount <= 0 then
		return false
	end
	local now = os.clock()
	if (lastSell[player] or 0) + Game.SELL_COOLDOWN > now then
		return false
	end
	lastSell[player] = now
	local stats = StatsService.get(player)
	local skills = StatsService.skills(player)
	local count = profile.oreCount
	local lucky = Formulas.luckySellMultiplier(count)
	local jackpot = roll() < skills.jackpot
	local coins = Formulas.sellValue(profile.ores, stats.coinMultiplier) * lucky * (if jackpot then 5 else 1)
	profile.ores = {}
	profile.oreCount = 0
	profile.stats.sells += 1
	DataService.markDirty(player, "ores")
	DataService.markDirty(player, "oreCount")
	DataService.markDirty(player, "stats")
	if coins > 0 then
		EconomyService.addCoins(player, coins, "Gameplay", "sell")
	end
	Remote.fire(player, "Sold", coins, count, lucky > 1, jackpot)
	Bus.Sold:Fire(player, coins, count)
	if jackpot then
		Remote.notify(player, `JACKPOT! 5x sale: {NumberFormat.abbreviate(coins)} coins`, "rare")
	end
	return true
end

-- ── Hits ────────────────────────────────────────────────────────────────

local function bagFull(player: Player)
	Bus.BagFull:Fire(player)
	if MonetizationService.owns(player, "autoSell") then
		MiningService.sell(player)
		return
	end
	local now = os.clock()
	if (lastFullWarning[player] or 0) + 2 < now then
		lastFullWarning[player] = now
		Remote.fire(player, "Effect", "BagFull")
	end
end

-- Applies one swing from `player` to `node`. Rate limiting happens upstream.
local function hit(player: Player, node: Node): boolean
	if not node.alive then
		return false
	end
	local profile = DataService.get(player)
	if not profile then
		return false
	end
	if WorldService.zone(player) ~= node.zone then
		return false
	end
	if not WorldService.near(player, node.position, Game.MINE_REACH + node.size) then
		return false
	end
	local stats = StatsService.get(player)
	if not node.meteor and profile.oreCount >= stats.capacity then
		bagFull(player)
		return false
	end
	-- every client animates the swing from this counter (auto mine included)
	local character = player.Character
	if character then
		character:SetAttribute("Swing", ((character:GetAttribute("Swing") :: number?) or 0) + 1)
	end
	local crit = roll() < stats.critChance
	local dealt = if node.meteor then 1 else stats.damage
	if crit then
		dealt *= if node.meteor then 2 else 3
		Remote.fire(player, "Effect", "Crit", node.position)
	end
	node.damage[player] = (node.damage[player] or 0) + dealt
	node.hp -= dealt
	if node.hp <= 0 then
		breakNode(node)
	else
		node.model:SetAttribute("HP", node.hp)
	end
	return true
end

local function nearestNode(player: Player, range: number): Node?
	local root = Guard.rootPart(player)
	if not root then
		return nil
	end
	local zone = WorldService.zone(player)
	local best: Node? = nil
	local bestDistance = range
	for _, node in nodes do
		if node.alive and node.zone == zone then
			local distance = (node.position - root.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = node, distance
			end
		end
	end
	return best
end

local function autoMineTick()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local profile = DataService.get(player)
		if not profile or not profile.autoMine or not MonetizationService.owns(player, "autoMine") then
			continue
		end
		if (autoNext[player] or 0) > now then
			continue
		end
		local stats = StatsService.get(player)
		autoNext[player] = now + 1 / math.max(stats.swingRate, 0.1)
		local node = nearestNode(player, Game.AUTO_MINE_RANGE)
		if node then
			hit(player, node)
		end
	end
end

function MiningService.nodeCount(): number
	local n = 0
	for _ in nodes do
		n += 1
	end
	return n
end

function MiningService.init()
	Remote.on("MineHit", 20, 30, function(player, nodeId: unknown)
		local id = Guard.int(nodeId, 1, 2 ^ 31)
		local node = id and nodes[id]
		if not node then
			return
		end
		local stats = StatsService.get(player)
		-- the real swing limiter: tokens refill at the player's swing rate
		if not RateLimit.allow(player, "swing", stats.swingRate * 1.15, 3) then
			return
		end
		hit(player, node)
	end)

	Remote.on("Sell", 2, 3, function(player)
		if WorldService.nearSellPad(player, 16) or MonetizationService.owns(player, "autoSell") then
			MiningService.sell(player)
		else
			Remote.notify(player, "Walk onto a SELL pad (or get Auto Sell!)", "error")
		end
	end)

	Remote.on("SetAutoMine", 1, 2, function(player, enabled: unknown)
		local flag = Guard.bool(enabled)
		local profile = DataService.get(player)
		if flag == nil or not profile then
			return
		end
		if flag and not MonetizationService.owns(player, "autoMine") then
			Remote.fire(player, "Effect", "PromptPass", "autoMine")
			return
		end
		profile.autoMine = flag
		DataService.markDirty(player, "autoMine")
	end)
end

function MiningService.start()
	local anchors = WorldService.anchors()
	for zone, positions in anchors.nodes do
		for slot in positions do
			spawnOre(zone, slot)
		end
	end

	local padCooldown: { [Player]: number } = {}
	for _, pad in anchors.sellPads do
		pad.Touched:Connect(function(hitPart)
			local character = hitPart:FindFirstAncestorOfClass("Model")
			local player = character and Players:GetPlayerFromCharacter(character)
			if not player then
				return
			end
			local now = os.clock()
			if (padCooldown[player] or 0) > now then
				return
			end
			padCooldown[player] = now + 1
			MiningService.sell(player)
		end)
	end

	EventService.EventStarted:Connect(function(eventId)
		if eventId == "meteor" then
			clearMeteors()
			spawnMeteors()
		end
	end)
	EventService.EventEnded:Connect(function(eventId)
		if eventId == "meteor" then
			clearMeteors()
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastSell[player] = nil
		lastFullWarning[player] = nil
		autoNext[player] = nil
		padCooldown[player] = nil
		for _, node in nodes do
			node.damage[player] = nil
		end
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator >= 0.1 then
			accumulator = 0
			autoMineTick()
		end
	end)
end

return MiningService
