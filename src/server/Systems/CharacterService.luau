--!strict
-- The game's own character: every player spawns with their own avatar (body,
-- clothes, accessories) on one shared rig, so tools, reach and animations
-- behave the same for everybody:
--   * always R15, blocky proportions, exactly as tall as a classic R6 (5 studs)
--   * always the standard R15 animations (some equipped animation packs never
--     load, which left characters sliding around without moving)
-- Players.CharacterAutoLoads is off: engine respawns would use the default
-- avatar settings, so this service also handles respawning.

local Players = game:GetService("Players")

local CharacterService = {}

local R6_HEIGHT = 5
local WATCH_INTERVAL = 0.5
local RETRY_DELAY = 3

local RULES = {
	AvatarRules = {
		AvatarBodyRules = {
			AvatarType = Enum.GameAvatarType.R15,
			BuildMode = Enum.AvatarSettingsBuildMode.CustomBuild,
			CustomBuildHeight = NumberRange.new(1, 1),
			CustomBuildWidth = NumberRange.new(1, 1),
			CustomBuildHead = NumberRange.new(1, 1),
			CustomBuildBodyType = NumberRange.new(0, 0),
			CustomBuildProportions = NumberRange.new(0, 0),
			ScaleMode = Enum.AvatarSettingsScaleMode.CustomScale,
			CustomWorldHeight = NumberRange.new(R6_HEIGHT, R6_HEIGHT),
		},
		AvatarAnimationRules = {
			AnimationPacksMode = Enum.AvatarSettingsAnimationPacksMode.StandardR15,
			MoodAnimationOverride = 0,
		},
	},
}

-- Feet to top of the head, without hats or tools.
function CharacterService.height(character: Model): number
	local low, high = math.huge, -math.huge
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			local up = part.CFrame:VectorToObjectSpace(Vector3.yAxis)
			local half = (
				math.abs(up.X) * part.Size.X
				+ math.abs(up.Y) * part.Size.Y
				+ math.abs(up.Z) * part.Size.Z
			) / 2
			low = math.min(low, part.Position.Y - half)
			high = math.max(high, part.Position.Y + half)
		end
	end
	return if high > low then high - low else 0
end

-- The engine's height rule leaves bodies a few percent off; finish the job.
local function fitHeight(character: Model?)
	if not character then
		return
	end
	local height = CharacterService.height(character)
	if height > 1 and math.abs(height - R6_HEIGHT) > 0.02 then
		character:ScaleTo(character:GetScale() * R6_HEIGHT / height)
	end
end

local function load(player: Player): boolean
	local ok, err = pcall(function()
		player:LoadCharacterWithAvatarRulesAsync(RULES)
	end)
	if ok then
		fitHeight(player.Character)
		return true
	end
	-- Avatar service hiccup: a default character beats no character.
	warn(`[CharacterService] {player.Name}: {err}`)
	return (pcall(function()
		player:LoadCharacterAsync()
	end))
end

local function isAlive(player: Player): boolean
	local character = player.Character
	if not character or character.Parent == nil then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Polling covers every way to lose a character: death, reset, falling into
-- the void or a script destroying it.
local function watch(player: Player)
	if not isAlive(player) then
		load(player)
	end
	while player.Parent do
		task.wait(WATCH_INTERVAL)
		if player.Parent and not isAlive(player) then
			task.wait(Players.RespawnTime)
			if player.Parent and not isAlive(player) and not load(player) then
				task.wait(RETRY_DELAY)
			end
		end
	end
end

function CharacterService.init()
	Players.CharacterAutoLoads = false
end

function CharacterService.start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

return CharacterService
