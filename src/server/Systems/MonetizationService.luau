--!strict
-- Game passes, developer products, Premium/group perks and the paid random
-- item policy. ProcessReceipt is idempotent: the PurchaseId is recorded in the
-- profile and the profile is saved BEFORE PurchaseGranted is returned.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local Bus = require(script.Parent.Parent.Core.Bus)
local Remote = require(script.Parent.Parent.Core.Remote)
local DataService = require(script.Parent.DataService)
local Telemetry = require(script.Parent.Telemetry)

type ProductHandler = (Player, Shop.Product) -> boolean

local MonetizationService = {}

local owned: { [Player]: { [string]: boolean } } = {}
local studioGrants: { [Player]: { [string]: boolean } } = {}
local inGroup: { [Player]: boolean } = {}
local paidRandomRestricted: { [Player]: boolean } = {}
local handlers: { [string]: ProductHandler } = {}

local POLICY_ATTEMPTS = 3
local passKeyById: { [number]: string } = {}
local productKeyById: { [number]: string } = {}

for _, pass in Shop.passes do
	if pass.id ~= 0 then
		passKeyById[pass.id] = pass.key
	end
end
for _, product in Shop.products do
	if product.id ~= 0 then
		productKeyById[product.id] = product.key
	end
end

function MonetizationService.owns(player: Player, passKey: string): boolean
	local grants = studioGrants[player]
	if grants and grants[passKey] then
		return true
	end
	local cache = owned[player]
	return cache ~= nil and cache[passKey] == true
end

function MonetizationService.passes(player: Player): { [string]: boolean }
	local result: { [string]: boolean } = {}
	for _, pass in Shop.passes do
		if MonetizationService.owns(player, pass.key) then
			result[pass.key] = true
		end
	end
	return result
end

function MonetizationService.isPremium(player: Player): boolean
	return player.MembershipType == Enum.MembershipType.Premium
end

function MonetizationService.isInGroup(player: Player): boolean
	return inGroup[player] == true
end

-- Paid random items (the gem-priced Mythic Egg, anything flagged paidRandom in
-- the Shop config) are blocked where the player's policy restricts them.
-- Restricted until the policy is known.
function MonetizationService.paidRandomRestricted(player: Player): boolean
	return paidRandomRestricted[player] ~= false
end

-- Can this player buy (or benefit from) this pass, product or potion?
function MonetizationService.allowed(player: Player, item: { paidRandom: boolean? }): boolean
	return not (item.paidRandom and MonetizationService.paidRandomRestricted(player))
end

-- Systems register how each product kind is granted (gems, serverLuck, ...).
function MonetizationService.registerProduct(kind: string, handler: ProductHandler)
	handlers[kind] = handler
end

-- Replicated flags other clients need (the VIP chat tag).
local function refreshAttributes(player: Player)
	player:SetAttribute("VIP", if MonetizationService.owns(player, "vip") then true else nil)
end

-- Studio-only purchase simulation for passes/products whose id is still 0.
function MonetizationService.simulate(player: Player, key: string): boolean
	if not RunService:IsStudio() then
		return false
	end
	local pass = Shop.passByKey[key]
	if pass then
		local grants = studioGrants[player] or {}
		grants[key] = true
		studioGrants[player] = grants
		refreshAttributes(player)
		Bus.StatsDirty:Fire(player)
		Remote.notify(player, `[Studio] Simulated pass: {pass.name}`, "success")
		return true
	end
	local product = Shop.productByKey[key]
	if product then
		local handler = handlers[product.kind]
		if handler and MonetizationService.allowed(player, product) and handler(player, product) then
			Remote.notify(player, `[Studio] Simulated product: {product.name}`, "success")
			return true
		end
	end
	return false
end

-- Fail closed: if the policy can't be read, treat paid random items as restricted.
local function loadPolicy(player: Player)
	local restricted = true
	for attempt = 1, POLICY_ATTEMPTS do
		local ok, policy = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if ok then
			restricted = (policy :: any).ArePaidRandomItemsRestricted == true
			break
		elseif attempt < POLICY_ATTEMPTS then
			task.wait(attempt * 2)
		end
	end
	if not player.Parent then
		return
	end
	paidRandomRestricted[player] = restricted
	-- the store reads this to show "UNAVAILABLE"
	player:SetAttribute("PaidRandomAllowed", not restricted)
	Bus.StatsDirty:Fire(player)
end

local function loadPlayer(player: Player)
	task.spawn(loadPolicy, player)

	local cache: { [string]: boolean } = {}
	for _, pass in Shop.passes do
		if pass.id ~= 0 then
			local ok, result = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
			end)
			if ok and result then
				cache[pass.key] = true
			end
		end
	end
	owned[player] = cache

	if Shop.GROUP_ID ~= 0 then
		local ok, result = pcall(function()
			return player:IsInGroup(Shop.GROUP_ID)
		end)
		inGroup[player] = ok and result == true
	end

	refreshAttributes(player)
	Bus.StatsDirty:Fire(player)
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local productKey = productKeyById[receipt.ProductId]
	local product = productKey and Shop.productByKey[productKey]
	if not product then
		warn(`[Monetization] unknown product id {receipt.ProductId}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = DataService.await(player, 15)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receipt.PurchaseId)

	if table.find(profile.receipts, purchaseId) then
		-- Already granted in this session; just make sure it is persisted.
		if DataService.saveNow(player) or not DataService.isPersistent(player) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Never granted, so Roblox refunds it.
	if not MonetizationService.allowed(player, product) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local handler = handlers[product.kind]
	if not handler then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, granted = pcall(handler, player, product)
	if not ok or not granted then
		warn(`[Monetization] grant failed for {product.key}: {granted}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	table.insert(profile.receipts, purchaseId)
	while #profile.receipts > 50 do
		table.remove(profile.receipts, 1)
	end
	Telemetry.custom(player, "robux_" .. product.key, product.robux)
	Telemetry.economy(player, "Source", "Robux", product.robux, 0, "IAP", product.key)

	if DataService.saveNow(player) or not DataService.isPersistent(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function MonetizationService.init() end

function MonetizationService.start()
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		local key = passKeyById[passId]
		if not key then
			return
		end
		local cache = owned[player] or {}
		cache[key] = true
		owned[player] = cache
		refreshAttributes(player)
		local pass = Shop.passByKey[key]
		Remote.notify(player, `Thank you! {pass.name} unlocked!`, "rare")
		Telemetry.custom(player, "pass_" .. key, pass.robux)
		Bus.StatsDirty:Fire(player)
	end)

	Players.PlayerMembershipChanged:Connect(function(player)
		Bus.StatsDirty:Fire(player)
	end)

	Players.PlayerAdded:Connect(loadPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
		studioGrants[player] = nil
		inGroup[player] = nil
		paidRandomRestricted[player] = nil
	end)
end

return MonetizationService
