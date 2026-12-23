--!strict
-- Owns the map: builds it at init, tracks which zone (hub / island) every
-- player is in, handles portals, travel, respawn placement and void rescue,
-- and exposes the anchor registry for authoritative distance checks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Worlds = require(Shared.Config.Worlds)
local Remote = require(script.Parent.Parent.Core.Remote)
local Guard = require(script.Parent.Parent.Core.Guard)
local Bus = require(script.Parent.Parent.Core.Bus)
local DataService = require(script.Parent.DataService)
local WorldBuilder = require(script.Parent.Parent.World.WorldBuilder)
local Structures = require(script.Parent.Parent.World.Structures)

local WorldService = {}

local anchors: WorldBuilder.Anchors? = nil
local zoneOf: { [Player]: string } = {}
local portalCooldown: { [Player]: number } = {}

local PORTAL_COOLDOWN = 1.5
local VOID_DEPTH = 110
local ZONE_SCAN_INTERVAL = 0.5

function WorldService.anchors(): WorldBuilder.Anchors
	assert(anchors, "WorldService not initialised")
	return anchors
end

function WorldService.zone(player: Player): string
	return zoneOf[player] or Worlds.HUB_ID
end

local function setZone(player: Player, zone: string)
	if zoneOf[player] == zone then
		return
	end
	zoneOf[player] = zone
	player:SetAttribute("Zone", zone)
	local profile = DataService.get(player)
	if profile and zone ~= Worlds.HUB_ID and Worlds.byId[zone] and profile.worlds[zone] then
		profile.lastWorld = zone
	end
	Bus.Traveled:Fire(player, zone)
end

-- Horizontal distance from the player's character to a world position.
function WorldService.distance(player: Player, position: Vector3): number
	local root = Guard.rootPart(player)
	if not root then
		return math.huge
	end
	return (root.Position - position).Magnitude
end

function WorldService.near(player: Player, position: Vector3, reach: number): boolean
	return WorldService.distance(player, position) <= reach
end

function WorldService.nearSellPad(player: Player, reach: number): boolean
	local root = Guard.rootPart(player)
	if not root or not anchors then
		return false
	end
	for _, pad in anchors.sellPads do
		local offset = root.Position - pad.Position
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= reach and math.abs(offset.Y) < 14 then
			return true
		end
	end
	return false
end

function WorldService.canEnter(player: Player, zone: string): boolean
	if zone == Worlds.HUB_ID then
		return true
	end
	local profile = DataService.get(player)
	return profile ~= nil and Worlds.byId[zone] ~= nil and profile.worlds[zone] == true
end

local teleporting: { [Player]: boolean } = {}

function WorldService.teleport(player: Player, zone: string): boolean
	local character = player.Character
	local registry = anchors
	if not character or not registry then
		return false
	end
	local target = registry.zones[zone]
	if not target then
		return false
	end
	local offset = Vector3.new(math.random(-30, 30) / 10, 0, math.random(-30, 30) / 10)
	local destination = target.spawn + offset
	-- With streaming on, islands ~500 studs apart are not on the client yet:
	-- stream the destination in first so the player never lands in the void.
	if Workspace.StreamingEnabled then
		if teleporting[player] then
			return false
		end
		teleporting[player] = true
		pcall(function()
			player:RequestStreamAroundAsync(destination.Position, 4)
		end)
		teleporting[player] = nil
		if player.Character ~= character or character.Parent == nil then
			return false
		end
	end
	character:PivotTo(destination)
	setZone(player, zone)
	Remote.fire(player, "Effect", "Teleport", zone)
	return true
end

-- Nearest zone whose disc contains the position (nil while in the void).
local function zoneAt(position: Vector3): string?
	local registry = anchors
	if not registry then
		return nil
	end
	local best, bestDistance = nil, math.huge
	for id, zone in registry.zones do
		local flat = Vector3.new(position.X - zone.center.X, 0, position.Z - zone.center.Z).Magnitude
		if flat <= zone.radius and flat < bestDistance then
			best, bestDistance = id, flat
		end
	end
	return best
end

local function onPortalTouched(field: BasePart, hit: BasePart)
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	if not player then
		return
	end
	local now = os.clock()
	if (portalCooldown[player] or 0) > now then
		return
	end
	portalCooldown[player] = now + PORTAL_COOLDOWN
	local target = field:GetAttribute("Target")
	if typeof(target) ~= "string" then
		return
	end
	if WorldService.canEnter(player, target) then
		WorldService.teleport(player, target)
	else
		-- Locked: the client opens the unlock dialog (ShopService validates the purchase).
		Remote.fire(player, "Effect", "PromptUnlock", target)
	end
end

-- Reveal the unique pet on the hub monument once someone forged the word.
function WorldService.revealMonument(ownerName: string)
	local registry = anchors
	if not registry or not registry.monument then
		return
	end
	Structures.statue(registry.monument, true)
	registry.monument.label.Text = `FORGED BY\n{string.upper(ownerName)}`
end

local function onCharacter(player: Player, character: Model)
	local profile = DataService.await(player, 90)
	-- CharacterAdded fires before the character is parented: now that the
	-- profile is ready instantly, wait for it to enter the world first.
	local deadline = os.clock() + 10
	while character.Parent == nil and player.Character == character and os.clock() < deadline do
		task.wait(0.05)
	end
	if character.Parent == nil then
		return
	end
	-- let the default spawn settle, then move to the last visited island
	character:WaitForChild("HumanoidRootPart", 10)
	task.wait(0.1)
	-- no profile yet (slow DataStore): still give the player a zone in the hub
	local zone = if profile then profile.lastWorld else Worlds.HUB_ID
	if not WorldService.canEnter(player, zone) then
		zone = Worlds.HUB_ID
	end
	if player.Character == character then
		WorldService.teleport(player, zone)
	end
end

local function scanZones()
	for _, player in Players:GetPlayers() do
		local root = Guard.rootPart(player)
		if not root then
			continue
		end
		local current = WorldService.zone(player)
		local found = zoneAt(root.Position)
		if found and found ~= current then
			if WorldService.canEnter(player, found) then
				setZone(player, found)
			else
				task.spawn(WorldService.teleport, player, current) -- may yield (streaming)
			end
		end
		-- void rescue: fell off an island
		local registry = anchors
		local zone = registry and registry.zones[WorldService.zone(player)]
		if zone and root.Position.Y < zone.center.Y - VOID_DEPTH then
			task.spawn(WorldService.teleport, player, zone.id)
		end
	end
end

function WorldService.init()
	local built = WorldBuilder.build(Workspace)
	anchors = built
	-- Streaming: every prop (ore node, egg stand, bobbing decor, portal ring)
	-- arrives whole, so client animations and HP bars never see half a model.
	-- The island containers themselves stay non-atomic and stream by area.
	local world = Workspace:FindFirstChild("World")
	if world then
		for _, d in world:GetDescendants() do
			if d:IsA("Model") and d.Parent ~= world then
				d.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			end
		end
		world.DescendantAdded:Connect(function(d)
			if d:IsA("Model") and d.Parent ~= world then
				d.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			end
		end)
	end
	for _, field in built.portals do
		field.Touched:Connect(function(hit)
			onPortalTouched(field, hit)
		end)
	end

	-- The client played a zone's camera scene: remember it (cosmetic only).
	Remote.on("SceneSeen", 2, 10, function(player: Player, zone: unknown)
		local id = Guard.str(zone, 32)
		local profile = DataService.get(player)
		if id and built.zones[id] and profile and not profile.scenes[id] then
			profile.scenes[id] = true
			DataService.markDirty(player, "scenes")
		end
	end)

	-- Travel from the Worlds menu (only to unlocked zones).
	Remote.on("Travel", 1, 3, function(player: Player, zone: unknown)
		local id = Guard.str(zone, 32)
		if not id or not built.zones[id] then
			return
		end
		if not WorldService.canEnter(player, id) then
			Remote.notify(player, "That world is still locked!", "error")
			return
		end
		WorldService.teleport(player, id)
	end)
end

function WorldService.start()
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		zoneOf[player] = nil
		portalCooldown[player] = nil
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator >= ZONE_SCAN_INTERVAL then
			accumulator = 0
			scanZones()
		end
	end)
end

return WorldService
