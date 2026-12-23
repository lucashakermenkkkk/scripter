--!strict
-- Pet followers for every player, built locally from the replicated
-- "EquippedPets" attribute (JSON of {petId, tier, level, size}). Pets trail their
-- owner in an arc; flyers hover and bob, walkers hop. Rare pets carry a Greek
-- rarity tag; the unique Apeiron pet glows in shifting rainbow colours.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local Formulas = require(Shared.Util.Formulas)
local MeshLibrary = require(Shared.Models.MeshLibrary)
local PetModels = require(Shared.Models.PetModels)
local Kit = require(script.Parent.Parent.UI.Kit)
local State = require(script.Parent.Parent.State)

local PetController = {}

local FLYERS: { [string]: boolean } = { bird = true, dragon = true, bat = true, fish = true }
local CULL_DISTANCE = 220
local ROW, SPREAD = 4, 4.5 -- pets per row, studs per normal pet
local FLANK, FLANK_BACK = 2.5, 0.5 -- where the big ones walk: beside the owner
local TAG_LEVEL = 18 -- levels from here up show their Greek name

type Follower = {
	model: Model,
	root: BasePart,
	flyer: boolean,
	phase: number,
	current: CFrame,
	unique: boolean,
	offset: Vector3, -- place behind the owner
	lift: number, -- extra height so big pets stand on the ground too
}

type OwnerState = { key: string, followers: { Follower } }

local owners: { [Player]: OwnerState } = {}
local folder: Folder
local hideOthers = false

local function clear(owner: Player)
	local state = owners[owner]
	if state then
		for _, follower in state.followers do
			follower.model:Destroy()
		end
		owners[owner] = nil
	end
end

local function rarityTag(model: Model, root: BasePart, level: number, unique: boolean, sizeName: string)
	local rarity = Rarities.level(level)
	local _, size = model:GetBoundingBox()
	local gui = Kit.new("BillboardGui", {
		Name = "RarityTag",
		Size = UDim2.fromOffset(190, 22),
		StudsOffsetWorldSpace = Vector3.new(0, size.Y * 0.5 + 1.2, 0),
		LightInfluence = 0,
		MaxDistance = 60,
		Parent = root,
	})
	local label = Kit.label({
		Text = if unique then "* APEIRON *" else string.upper(`{sizeName} {rarity.name}`),
		Size = UDim2.fromScale(1, 1),
		Color = rarity.color,
		MaxSize = 12,
		Parent = gui,
	})
	if rarity.rainbow or unique then
		label:SetAttribute("Rainbow", true)
	end
end

-- Where each pet walks (local space). Normal pets trail in rows of four; Big
-- and Huge ones flank their owner left and right, because behind him they
-- would stand between the camera and the player.
local function slotOffsets(list: { { any } }): { Vector3 }
	local offsets: { Vector3 } = {}
	local normal: { number } = {}
	local edge = { [-1] = FLANK, [1] = FLANK } -- first free stud on each side
	local side = 1
	for index, entry in list do
		local size = Formulas.petSize(tonumber(entry[4]))
		if size.id == 0 then
			table.insert(normal, index)
		else
			local width = SPREAD * size.scale
			offsets[index] = Vector3.new(side * (edge[side] + width / 2), 0, FLANK_BACK)
			edge[side] += width
			side = -side
		end
	end
	for n, index in normal do
		local row = math.floor((n - 1) / ROW)
		local inRow = math.min(ROW, #normal - row * ROW)
		local x = ((n - 1) % ROW - (inRow - 1) / 2) * SPREAD
		offsets[index] = Vector3.new(x, 0, 5 + row * SPREAD + math.abs(x) * 0.25)
	end
	return offsets
end

local function build(owner: Player, list: { { any } })
	local followers: { Follower } = {}
	local character = owner.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local origin = if root then root.CFrame else CFrame.new()
	local offsets = slotOffsets(list)
	for index, entry in list do
		local petId, tier, level = entry[1], entry[2], entry[3]
		local def = if typeof(petId) == "string" then Pets.byId[petId] else nil
		if def and typeof(tier) == "number" and typeof(level) == "number" then
			local size = Formulas.petSize(if typeof(entry[4]) == "number" then entry[4] else 0)
			local model = PetModels.build(def, tier, level, size.scale)
			model.Name = `{owner.Name}_{def.id}`
			local petRoot = model.PrimaryPart :: BasePart
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanQuery = false
					d.CanTouch = false
					d.CastShadow = false
				end
			end
			if level >= TAG_LEVEL or def.unique or size.id > 0 then
				rarityTag(model, petRoot, level, def.unique == true, size.name)
			end
			if def.unique then
				local aura = Instance.new("PointLight")
				aura.Name = "Aura"
				aura.Range = 16
				aura.Brightness = 2
				aura.Parent = petRoot
			end
			-- PivotTo moves every part: outside the Workspace a WeldConstraint
			-- does not drag Part1 along, and it would lock in the wrong offset.
			local box, extents = model:GetBoundingBox()
			local below = petRoot.CFrame.Position.Y - (box.Position.Y - extents.Y / 2)
			model:PivotTo(origin)
			model.Parent = folder
			table.insert(followers, {
				model = model,
				root = petRoot,
				flyer = FLYERS[def.look.archetype] == true,
				phase = index * 1.7,
				current = origin,
				unique = def.unique == true,
				offset = offsets[index] or Vector3.new(0, 0, 5),
				lift = below * (1 - 1 / size.scale),
			})
		end
	end
	owners[owner] = { key = owner:GetAttribute("EquippedPets") :: string, followers = followers }
end

local function sync(owner: Player)
	local raw = owner:GetAttribute("EquippedPets")
	local hidden = hideOthers and owner ~= Players.LocalPlayer
	if typeof(raw) ~= "string" or raw == "" or raw == "[]" or hidden then
		clear(owner)
		return
	end
	local state = owners[owner]
	if state and state.key == raw then
		return
	end
	local ok, list = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	clear(owner)
	if ok and typeof(list) == "table" then
		build(owner, list)
	end
end

local function watch(owner: Player)
	owner:GetAttributeChangedSignal("EquippedPets"):Connect(function()
		sync(owner)
	end)
	owner.CharacterAdded:Connect(function()
		task.wait(0.5)
		local state = owners[owner]
		if state then
			state.key = ""
		end
		sync(owner)
	end)
	sync(owner)
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	local cameraPos = if camera then camera.CFrame.Position else Vector3.zero
	local t = os.clock()
	local alpha = 1 - math.exp(-dt * 8)
	for owner, state in owners do
		local character = owner.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			continue
		end
		local base = root.CFrame
		local far = (base.Position - cameraPos).Magnitude > CULL_DISTANCE
		local moving = root.AssemblyLinearVelocity.Magnitude > 2
		for _, follower in state.followers do
			if far then
				if follower.model.Parent then
					follower.model.Parent = nil
				end
				continue
			elseif not follower.model.Parent then
				follower.model.Parent = folder
			end
			local goal = base * CFrame.new(follower.offset)
			local height: number
			if follower.flyer then
				height = 1.5 + math.sin(t * 3 + follower.phase) * 0.6
			else
				height = -1.6 + (if moving then math.abs(math.sin(t * 10 + follower.phase)) * 1.1 else 0)
			end
			local position = follower.current.Position:Lerp(
				goal.Position + Vector3.new(0, height + follower.lift, 0),
				alpha
			)
			-- Face the owner's heading.
			local look = base.LookVector
			local cf = CFrame.lookAt(position, position + Vector3.new(look.X, 0, look.Z))
			follower.current = cf
			follower.root.CFrame = cf
		end
	end
	-- Rainbow tags + the unique aura.
	local hue = (t * 0.25) % 1
	local rainbow = Color3.fromHSV(hue, 0.75, 1)
	for _, state in owners do
		for _, follower in state.followers do
			local tag = follower.root:FindFirstChild("RarityTag")
			if tag then
				local label = tag:FindFirstChildOfClass("TextLabel")
				if label and label:GetAttribute("Rainbow") then
					label.TextColor3 = rainbow
				end
			end
			if follower.unique then
				local aura = follower.root:FindFirstChild("Aura") :: PointLight?
				if aura then
					aura.Color = rainbow
				end
			end
		end
	end
end

function PetController.init()
	folder = Instance.new("Folder")
	folder.Name = "ClientPets"
	folder.Parent = Workspace
end

function PetController.start()
	for _, owner in Players:GetPlayers() do
		watch(owner)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(clear)
	-- Blender meshes arrive a moment after joining: rebuild followers with them.
	MeshLibrary.watch()
	MeshLibrary.Changed:Connect(function()
		for _, owner in Players:GetPlayers() do
			local state = owners[owner]
			if state then
				state.key = ""
			end
			sync(owner)
		end
	end)
	State.watch({ "settings" }, function()
		local profile = State.profile
		local hide = profile ~= nil and profile.settings.hideOtherPets
		if hide ~= hideOthers then
			hideOthers = hide
			for _, owner in Players:GetPlayers() do
				local state = owners[owner]
				if state then
					state.key = ""
				end
				sync(owner)
			end
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return PetController
