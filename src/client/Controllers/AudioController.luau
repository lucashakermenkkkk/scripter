--!strict
-- Sound effects and per-zone chiptune music. Sound ids come from
-- AssetIds.sounds (filled by tools/upload_assets.py); missing keys are
-- simply silent, so the game runs before any audio upload.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage.Shared
local AssetIds = require(Shared.AssetIds)
local Net = require(Shared.Net)
local Worlds = require(Shared.Config.Worlds)
local Rarities = require(Shared.Config.Rarities)
local Kit = require(script.Parent.Parent.UI.Kit)
local Reveal = require(script.Parent.Parent.UI.Reveal)
local State = require(script.Parent.Parent.State)
local NotifyController = require(script.Parent.NotifyController)
local EffectsController = require(script.Parent.EffectsController)
local MiningController = require(script.Parent.MiningController)
local WorldController = require(script.Parent.WorldController)

local AudioController = {}

local sfxGroup: SoundGroup
local musicGroup: SoundGroup
local pool: { [string]: Sound } = {}
local music: Sound? = nil
local musicKey = ""

local function soundId(key: string): string?
	local id = AssetIds.sounds[key]
	return if id and id ~= "" then id else nil
end

function AudioController.play(key: string, volume: number?, pitch: number?)
	local id = soundId(key)
	if not id then
		return
	end
	local template = pool[key]
	if not template then
		template = Instance.new("Sound")
		template.Name = key
		template.SoundId = id
		template.SoundGroup = sfxGroup
		template.Parent = SoundService
		pool[key] = template
	end
	local sound = template:Clone()
	sound.Volume = volume or 0.6
	sound.PlaybackSpeed = pitch or 1
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(6, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

local function playMusic(key: string)
	if key == musicKey then
		return
	end
	musicKey = key
	local previous = music
	if previous then
		Kit.tween(previous, 1.2, { Volume = 0 })
		task.delay(1.3, function()
			previous:Destroy()
		end)
	end
	local id = soundId(key)
	if not id then
		music = nil
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "Music"
	sound.SoundId = id
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = musicGroup
	sound.Parent = SoundService
	sound:Play()
	Kit.tween(sound, 1.5, { Volume = 0.35 })
	music = sound
end

local function zoneMusic(zone: string)
	local world = Worlds.byId[zone]
	playMusic(if world then world.theme.music else Worlds.HUB_THEME.music)
end

local EFFECT_SOUNDS: { [string]: string } = {
	Break = "sfx_break",
	Crit = "sfx_crit",
	Rebirth = "sfx_rebirth",
	Secret = "sfx_secret",
	Rune = "sfx_rune",
	Fuse = "sfx_fuse",
	Teleport = "sfx_teleport",
	Purchase = "sfx_purchase",
	Skill = "sfx_upgrade",
	Gift = "sfx_gift",
	BagFull = "sfx_error",
}

function AudioController.init()
	sfxGroup = Instance.new("SoundGroup")
	sfxGroup.Name = "SFX"
	sfxGroup.Volume = 0.8
	sfxGroup.Parent = SoundService
	musicGroup = Instance.new("SoundGroup")
	musicGroup.Name = "Music"
	musicGroup.Volume = 0.6
	musicGroup.Parent = SoundService
end

function AudioController.start()
	Kit.onClick = function()
		AudioController.play("sfx_click", 0.4)
	end
	MiningController.onSwing = function()
		AudioController.play("sfx_mine", 0.35, 0.9 + math.random() * 0.25)
	end
	NotifyController.onToast = function(kind: string)
		if kind == "error" then
			AudioController.play("sfx_error", 0.4)
		elseif kind == "rare" then
			AudioController.play("sfx_rare", 0.6)
		elseif kind == "success" then
			AudioController.play("sfx_success", 0.45)
		end
	end
	EffectsController.onEffect = function(kind: string)
		local key = EFFECT_SOUNDS[kind]
		if key then
			AudioController.play(key, 0.6)
		end
	end
	Reveal.onCrack = function(level: number)
		local rarity = Rarities.level(level)
		AudioController.play(if rarity.glow then "sfx_hatch_rare" else "sfx_hatch", 0.7)
	end
	WorldController.ZoneChanged:Connect(zoneMusic)
	zoneMusic(WorldController.zone)
	State.watch({ "settings" }, function()
		local profile = State.profile
		if profile then
			musicGroup.Volume = if profile.settings.music then 0.6 else 0
			sfxGroup.Volume = if profile.settings.sfx then 0.8 else 0
		end
	end)
	Net.event("Sold").OnClientEvent:Connect(function(_, _, lucky: boolean)
		AudioController.play(if lucky then "sfx_jackpot" else "sfx_sell", 0.6)
	end)
end

return AudioController
