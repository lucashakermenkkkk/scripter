--!nocheck
-- A tiny fake Roblox engine for headless server integration tests.
--
-- Real Lune Instances (property names validated against the reflection
-- database) are combined with implemented events/methods (PlayerAdded,
-- Heartbeat, Touched, Triggered, OnServerEvent, FireClient...) and in-memory
-- services (DataStores that enforce serializability, Marketplace, Policy,
-- Messaging, Analytics). The real server bootstrap (src/server/init.server)
-- runs on top, so whole play sessions can be scripted and asserted.

local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")

local Engine = {}

-- ── Signals ──────────────────────────────────────────────────────────────

local function newSignal()
	local handlers = {}
	local signal = {}
	function signal:Connect(fn)
		local connection = { Connected = true }
		function connection:Disconnect()
			self.Connected = false
			handlers[connection] = nil
		end
		handlers[connection] = fn
		return connection
	end
	function signal:Once(fn)
		local connection
		connection = signal:Connect(function(...)
			connection:Disconnect()
			fn(...)
		end)
		return connection
	end
	function signal:Fire(...)
		local list = {}
		for connection, fn in handlers do
			table.insert(list, fn)
		end
		for _, fn in list do
			task.spawn(function(...)
				local ok, err = pcall(fn, ...)
				if not ok then
					local shim = Engine.Shim
					if shim then
						table.insert(shim.errors, tostring(err))
					end
					print("[handler error]", err)
				end
			end, ...)
		end
	end
	function signal:Wait()
		local thread = coroutine.running()
		signal:Once(function(...)
			task.spawn(thread, ...)
		end)
		return coroutine.yield()
	end
	return signal
end
Engine.newSignal = newSignal

-- strong keys: Lune may recreate the userdata wrapper after GC, which would
-- silently drop handlers on a weak table
local instanceSignals = {}
local function eventProperty(className: string, eventName: string)
	roblox.implementProperty(className, eventName, function(instance)
		local bag = instanceSignals[instance]
		if not bag then
			bag = {}
			instanceSignals[instance] = bag
		end
		local signal = bag[eventName]
		if not signal then
			signal = newSignal()
			bag[eventName] = signal
		end
		return signal
	end)
end

for _, spec in
	{
		{ "Players", { "PlayerAdded", "PlayerRemoving", "PlayerMembershipChanged" } },
		{ "Player", { "CharacterAdded", "CharacterRemoving" } },
		{ "RunService", { "Heartbeat", "Stepped", "RenderStepped", "PreSimulation" } },
		{ "Part", { "Touched", "TouchEnded" } },
		{ "SpawnLocation", { "Touched", "TouchEnded" } },
		{ "ProximityPrompt", { "Triggered", "PromptShown", "PromptHidden" } },
		{ "RemoteEvent", { "OnServerEvent", "OnClientEvent" } },
		{ "Humanoid", { "Died" } },
		-- client-side events (inherited by every subclass)
		{ "Instance", { "Destroying", "AncestryChanged", "DescendantAdded", "ChildAdded", "ChildRemoved" } },
		{ "GuiButton", { "Activated", "MouseButton1Down", "MouseButton1Up", "MouseEnter", "MouseLeave" } },
		{ "TextBox", { "FocusLost", "Focused" } },
		{ "Sound", { "Ended", "Played" } },
		{ "ProximityPromptService", { "PromptTriggered" } },
	}
do
	for _, eventName in spec[2] do
		eventProperty(spec[1], eventName)
	end
end

local invokeHandlers = {}
roblox.implementProperty("RemoteFunction", "OnServerInvoke", function(remote)
	return invokeHandlers[remote]
end, function(remote, fn)
	invokeHandlers[remote] = fn
end)

-- ── Methods ──────────────────────────────────────────────────────────────

Engine.clientLog = {} -- { { player = Player?, name = string, args = {...} } }
Engine.kicks = {}
Engine.warnings = {}
Engine.studio = true

local function players()
	return Engine.dataModel:GetService("Players")
end

roblox.implementMethod("Players", "GetPlayers", function(service)
	local list = {}
	for _, child in service:GetChildren() do
		if child:IsA("Player") then
			table.insert(list, child)
		end
	end
	return list
end)
roblox.implementMethod("Players", "GetPlayerFromCharacter", function(service, character)
	for _, child in service:GetChildren() do
		if child:IsA("Player") and child.Character == character then
			return child
		end
	end
	return nil
end)
roblox.implementMethod("Players", "GetPlayerByUserId", function(service, userId)
	for _, child in service:GetChildren() do
		if child:IsA("Player") and child.UserId == userId then
			return child
		end
	end
	return nil
end)
roblox.implementMethod("Players", "GetNameFromUserIdAsync", function(_, userId)
	return "User" .. tostring(userId)
end)
roblox.implementMethod("Player", "Kick", function(player, message)
	table.insert(Engine.kicks, { player = player, message = message })
end)
Engine.avatarRules = nil -- rules of the last spawn
roblox.implementMethod("Player", "LoadCharacterWithAvatarRulesAsync", function(player, rules)
	Engine.avatarRules = rules
	Engine.spawnCharacter(player)
end)
roblox.implementMethod("Player", "IsInGroup", function()
	return false
end)
roblox.implementMethod("RunService", "IsStudio", function()
	return Engine.studio
end)
roblox.implementMethod("RunService", "IsServer", function()
	return true
end)
roblox.implementMethod("RunService", "IsClient", function()
	return false
end)
roblox.implementMethod("RemoteEvent", "FireClient", function(remote, player, ...)
	table.insert(Engine.clientLog, { player = player, name = remote.Name, args = table.pack(...) })
	if Engine.localPlayer ~= nil and player == Engine.localPlayer then
		remote.OnClientEvent:Fire(...)
	end
end)
roblox.implementMethod("RemoteEvent", "FireAllClients", function(remote, ...)
	table.insert(Engine.clientLog, { player = nil, name = remote.Name, args = table.pack(...) })
	if Engine.localPlayer ~= nil then
		remote.OnClientEvent:Fire(...)
	end
end)
-- Client -> server, as the emulated LocalPlayer.
roblox.implementMethod("RemoteEvent", "FireServer", function(remote, ...)
	remote.OnServerEvent:Fire(Engine.localPlayer, ...)
end)
roblox.implementMethod("RemoteFunction", "InvokeServer", function(remote, ...)
	local handler = invokeHandlers[remote]
	assert(handler, `no OnServerInvoke for {remote.Name}`)
	return handler(Engine.localPlayer, ...)
end)

-- Change signals cannot be wired to real property writes in Lune; specs fire
-- them explicitly with Engine.changed(instance, name).
local function bagSignal(instance, key)
	local bag = instanceSignals[instance]
	if not bag then
		bag = {}
		instanceSignals[instance] = bag
	end
	local signal = bag[key]
	if not signal then
		signal = newSignal()
		bag[key] = signal
	end
	return signal
end
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(instance, name)
	return bagSignal(instance, "prop:" .. name)
end)
roblox.implementMethod("Instance", "GetAttributeChangedSignal", function(instance, name)
	return bagSignal(instance, "attr:" .. name)
end)
function Engine.changed(instance, name: string, attribute: boolean?)
	bagSignal(instance, (if attribute then "attr:" else "prop:") .. name):Fire()
	task.wait()
end
roblox.implementMethod("Model", "GetBoundingBox", function(model)
	local minV, maxV
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local p, half = d.CFrame.Position, d.Size / 2
			local lo, hi = p - half, p + half
			minV = if minV then minV:Min(lo) else lo
			maxV = if maxV then maxV:Max(hi) else hi
		end
	end
	if not minV then
		return roblox.CFrame.new(), roblox.Vector3.zero
	end
	return roblox.CFrame.new((minV + maxV) / 2), maxV - minV
end)
roblox.implementMethod("Camera", "ViewportPointToRay", function(camera, x, y)
	return { Origin = camera.CFrame.Position, Direction = camera.CFrame.LookVector }
end)
roblox.implementMethod("Workspace", "Raycast", function()
	return nil
end)
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return os.time()
end)
roblox.implementMethod("Sound", "Play", function() end)
roblox.implementMethod("Sound", "Stop", function() end)
for _, className in
	{ "Model", "Folder", "Player", "Part", "Workspace", "Players", "SurfaceGui", "BillboardGui", "PlayerGui" }
do
	roblox.implementMethod(className, "WaitForChild", function(instance, name, timeout)
		local deadline = os.clock() + (timeout or 5)
		repeat
			local child = instance:FindFirstChild(name)
			if child then
				return child
			end
			task.wait(0.05)
		until os.clock() > deadline
		return nil
	end)
end

-- ── In-memory services ───────────────────────────────────────────────────

-- DataStores only accept JSON-like data: arrays or string-keyed dictionaries,
-- finite numbers, strings, booleans. Anything else is a real-world bug.
local function assertStorable(value, path: string)
	local kind = type(value)
	if kind == "number" then
		assert(value == value and value ~= math.huge and value ~= -math.huge, `non-finite number at {path}`)
	elseif kind == "table" then
		local n = #value
		local count = 0
		for key, item in value do
			count += 1
			if n > 0 then
				assert(type(key) == "number", `mixed table at {path}`)
			else
				assert(type(key) == "string", `non-string key {tostring(key)} at {path}`)
			end
			assertStorable(item, `{path}.{tostring(key)}`)
		end
		assert(n == 0 or count == n, `sparse array at {path}`)
	elseif kind ~= "string" and kind ~= "boolean" and kind ~= "nil" then
		error(`unstorable {typeof(value)} at {path}`)
	end
end

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function newStore(name: string)
	local data = {}
	local store = { name = name, data = data, failing = false }
	local function check()
		if store.failing then
			error("DataStore request failed (simulated)")
		end
	end
	function store:GetAsync(key)
		check()
		return deepCopy(data[key])
	end
	function store:SetAsync(key, value)
		check()
		assertStorable(value, name .. "/" .. key)
		data[key] = deepCopy(value)
	end
	function store:UpdateAsync(key, transform)
		check()
		local result = transform(deepCopy(data[key]))
		if result ~= nil then
			assertStorable(result, name .. "/" .. key)
			data[key] = deepCopy(result)
		end
		return result
	end
	function store:RemoveAsync(key)
		check()
		local old = data[key]
		data[key] = nil
		return old
	end
	function store:GetSortedAsync(ascending, pageSize)
		check()
		local entries = {}
		for key, value in data do
			table.insert(entries, { key = key, value = value })
		end
		table.sort(entries, function(a, b)
			if ascending then
				return a.value < b.value
			end
			return a.value > b.value
		end)
		local page = {}
		for i = 1, math.min(pageSize, #entries) do
			page[i] = entries[i]
		end
		return {
			IsFinished = true,
			GetCurrentPage = function()
				return page
			end,
			AdvanceToNextPageAsync = function() end,
		}
	end
	return store
end

Engine.stores = {}
local function storeFor(name: string)
	local store = Engine.stores[name]
	if not store then
		store = newStore(name)
		Engine.stores[name] = store
	end
	return store
end

local DataStoreService = {}
function DataStoreService:GetDataStore(name)
	return storeFor(name)
end
function DataStoreService:GetOrderedDataStore(name)
	return storeFor("ordered:" .. name)
end

local MarketplaceService = {
	ProcessReceipt = nil,
	PromptGamePassPurchaseFinished = newSignal(),
}
function MarketplaceService:UserOwnsGamePassAsync()
	return false
end

local PolicyService = {}
function PolicyService:GetPolicyInfoForPlayerAsync()
	return { ArePaidRandomItemsRestricted = Engine.paidRandomRestricted == true }
end

local AnalyticsService = setmetatable({}, {
	__index = function()
		return function() end
	end,
})

Engine.published = {}
local subscriptions = {}
local MessagingService = {}
function MessagingService:PublishAsync(topic, data)
	table.insert(Engine.published, { topic = topic, data = data })
end
function MessagingService:SubscribeAsync(topic, callback)
	subscriptions[topic] = subscriptions[topic] or {}
	table.insert(subscriptions[topic], callback)
end
function Engine.deliver(topic, data)
	for _, callback in subscriptions[topic] or {} do
		task.spawn(callback, { Data = data, Sent = os.time() })
	end
end

local HttpService = {}
function HttpService:JSONEncode(value)
	return serde.encode("json", value)
end
function HttpService:JSONDecode(text)
	return serde.decode("json", text)
end
function HttpService:GenerateGUID()
	return tostring(math.random(1, 2 ^ 30))
end

-- Client-side engine services.
local TweenService = {}
function TweenService:Create(instance, _info, goal)
	local tween = { Completed = newSignal() }
	function tween:Play()
		for key, value in goal do
			instance[key] = value -- validated against the reflection database
		end
		tween.Completed:Fire(roblox.Enum.PlaybackState.Completed)
	end
	function tween:Cancel() end
	function tween:Pause() end
	return tween
end

local UserInputService = {
	TouchEnabled = false,
	KeyboardEnabled = true,
	MouseEnabled = true,
	InputBegan = newSignal(),
	InputChanged = newSignal(),
	InputEnded = newSignal(),
}
function UserInputService:GetMouseLocation()
	return roblox.Vector2.new(640, 380)
end

local CollectionService = {}
local tagIndex, tagIndexAt = nil, 0
local tagSignals = {}
function CollectionService:GetTagged(tag)
	if not tagIndex or os.clock() - tagIndexAt > 2 then
		tagIndex = {}
		tagIndexAt = os.clock()
		for _, d in Engine.dataModel:GetService("Workspace"):GetDescendants() do
			for _, name in d:GetTags() do
				tagIndex[name] = tagIndex[name] or {}
				table.insert(tagIndex[name], d)
			end
		end
	end
	return table.clone(tagIndex[tag] or {})
end
local function tagSignal(kind, tag)
	local key = kind .. tag
	tagSignals[key] = tagSignals[key] or newSignal()
	return tagSignals[key]
end
function CollectionService:GetInstanceAddedSignal(tag)
	return tagSignal("added:", tag)
end
function CollectionService:GetInstanceRemovedSignal(tag)
	return tagSignal("removed:", tag)
end

-- Offline: uploaded meshes never arrive (like a slow network), so MeshService
-- stays quiet and every model keeps its voxel build. Meshes.spec drives
-- MeshService with its own loader.
local InsertService = {}
function InsertService:LoadAsset(_assetId)
	return coroutine.yield()
end

local Debris = {}
function Debris:AddItem(instance, seconds)
	task.delay(seconds or 10, function()
		instance:Destroy()
	end)
end

-- ── Boot ─────────────────────────────────────────────────────────────────

local closeCallbacks = {}

function Engine.boot(Shim)
	if Engine.booted then
		return
	end
	Engine.booted = true
	Engine.Shim = Shim
	Engine.dataModel = Shim.dataModel
	Shim.services.DataStoreService = DataStoreService
	Shim.services.MarketplaceService = MarketplaceService
	Shim.services.PolicyService = PolicyService
	Shim.services.AnalyticsService = AnalyticsService
	Shim.services.MessagingService = MessagingService
	Shim.services.HttpService = HttpService
	Shim.services.InsertService = InsertService
	-- The shim's ReplicatedStorage only knows Shared: mesh templates live in a
	-- plain folder instead.
	Engine.replicated = roblox.Instance.new("Folder")
	Engine.replicated.Name = "ReplicatedStorage"
	Shim.require("src/shared/Models/MeshLibrary.luau").container = function()
		return Engine.replicated
	end
	Shim.gameProperties.JobId = "test-job"
	Shim.gameProperties.PlaceId = 46
	Shim.gameProperties.CreatorId = 1
	Shim.gameProperties.CreatorType = roblox.Enum.CreatorType.User
	Shim.gameProperties.BindToClose = function(_, fn)
		table.insert(closeCallbacks, fn)
	end
	Shim.onWarn = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			table.insert(parts, tostring(select(i, ...)))
		end
		table.insert(Engine.warnings, table.concat(parts, " "))
	end

	-- Remotes without a ReplicatedStorage instance: a fake Net with real
	-- RemoteEvent/RemoteFunction instances (events implemented above).
	local remotes = {}
	local FakeNet = {}
	function FakeNet.setupServer() end
	local function get(name, className)
		local remote = remotes[name]
		if not remote then
			remote = roblox.Instance.new(className)
			remote.Name = name
			remotes[name] = remote
		end
		return remote
	end
	function FakeNet.event(name)
		return get(name, "RemoteEvent")
	end
	function FakeNet.func(name)
		return get(name, "RemoteFunction")
	end
	Engine.Net = FakeNet
	Shim.preload("src/shared/Net.luau", FakeNet)

	Shim.require("src/server")
	Engine.syncPositions(Engine.dataModel:GetService("Workspace"))

	-- drive Heartbeat at ~20 Hz while tests run
	Engine.running = true
	task.spawn(function()
		local last = os.clock()
		while Engine.running do
			task.wait(0.05)
			local now = os.clock()
			Engine.dataModel:GetService("RunService").Heartbeat:Fire(now - last)
			last = now
		end
	end)
end

-- Lune keeps Position and CFrame as independent stored properties; mirror
-- CFrame into Position so engine-style `part.Position` reads work.
function Engine.syncPositions(root)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d.Position = d.CFrame.Position
		end
	end
end

function Engine.stop()
	Engine.running = false
end

function Engine.close()
	for _, fn in closeCallbacks do
		fn()
	end
end

-- ── Players ──────────────────────────────────────────────────────────────

function Engine.spawnCharacter(player, position)
	local character = roblox.Instance.new("Model")
	character.Name = player.Name
	local root = roblox.Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = roblox.Vector3.new(2, 2, 1)
	root.CFrame = roblox.CFrame.new(position or roblox.Vector3.new(0, 5, 0))
	root.Position = root.CFrame.Position
	root.AssemblyLinearVelocity = roblox.Vector3.zero -- no default in Lune
	root.Parent = character
	local humanoid = roblox.Instance.new("Humanoid")
	humanoid.Health = 100
	humanoid.Parent = character
	character.PrimaryPart = root
	character.Parent = Engine.dataModel:GetService("Workspace")
	player.Character = character
	player.CharacterAdded:Fire(character)
	return character
end

function Engine.addPlayer(userId: number, name: string, prepare: ((any) -> ())?)
	local player = roblox.Instance.new("Player")
	player.Name = name
	player.DisplayName = name
	player.UserId = userId
	player.MembershipType = roblox.Enum.MembershipType.None
	if prepare then
		prepare(player) -- e.g. boot the client before the server sees the join
	end
	player.Parent = players()
	players().PlayerAdded:Fire(player)
	if not player.Character then -- CharacterService spawns players itself
		Engine.spawnCharacter(player)
	end
	return player
end

function Engine.removePlayer(player)
	players().PlayerRemoving:Fire(player)
	task.wait(0.1)
	player.Parent = nil
end

function Engine.root(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

function Engine.moveTo(player, position)
	local root = Engine.root(player)
	root.CFrame = roblox.CFrame.new(position + roblox.Vector3.new(0, 3, 0))
	root.Position = root.CFrame.Position
end

-- Client -> server
function Engine.fire(player, name, ...)
	Engine.Net.event(name).OnServerEvent:Fire(player, ...)
	task.wait()
end

function Engine.invoke(player, name, ...)
	local handler = Engine.Net.func(name).OnServerInvoke
	assert(handler, `no OnServerInvoke for {name}`)
	return handler(player, ...)
end

function Engine.waitFor(predicate, timeout: number?): boolean
	local deadline = os.clock() + (timeout or 5)
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		task.wait(0.05)
	end
	return predicate() and true or false
end

-- Last server -> client event with this name (optionally for one player).
function Engine.lastClient(name: string, player)
	for i = #Engine.clientLog, 1, -1 do
		local entry = Engine.clientLog[i]
		if entry.name == name and (player == nil or entry.player == player or entry.player == nil) then
			return entry.args
		end
	end
	return nil
end

function Engine.clearLog()
	table.clear(Engine.clientLog)
end

-- ── Client ───────────────────────────────────────────────────────────────

-- Boots src/client/init.client as `player` (call from addPlayer's prepare
-- hook so the client listens before the server sends the first snapshot).
function Engine.bootClient(player)
	local Shim = Engine.Shim
	Engine.localPlayer = player
	players().LocalPlayer = player
	local playerGui = roblox.Instance.new("PlayerGui")
	playerGui.Parent = player
	local workspace = Engine.dataModel:GetService("Workspace")
	local camera = roblox.Instance.new("Camera")
	camera.CFrame = roblox.CFrame.new(0, 40, 60)
	camera.ViewportSize = roblox.Vector2.new(1280, 720)
	camera.Parent = workspace
	workspace.CurrentCamera = camera
	Shim.services.TweenService = TweenService
	Shim.services.UserInputService = UserInputService
	Shim.services.CollectionService = CollectionService
	Shim.services.Debris = Debris
	Engine.UserInputService = UserInputService
	Shim.require("src/client")
	Engine.clientRunning = true
	task.spawn(function()
		local last = os.clock()
		while Engine.clientRunning do
			task.wait(1 / 30)
			local now = os.clock()
			Engine.dataModel:GetService("RunService").RenderStepped:Fire(now - last)
			last = now
		end
	end)
	return playerGui
end

function Engine.stopClient()
	Engine.clientRunning = false
	Engine.localPlayer = nil
end

-- Simulated tap on a GuiButton.
function Engine.click(button)
	button.MouseButton1Down:Fire()
	button.MouseButton1Up:Fire()
	button.Activated:Fire()
	task.wait()
end

-- Finds a descendant TextButton whose label (Face.Text or Text) matches.
function Engine.findButton(root, pattern: string)
	for _, d in root:GetDescendants() do
		if d:IsA("TextButton") then
			local face = d:FindFirstChild("Face")
			local label = face and face:FindFirstChild("Text")
			local text = if label then label.Text else d.Text
			if string.find(text, pattern) then
				return d
			end
		end
	end
	return nil
end

return Engine
