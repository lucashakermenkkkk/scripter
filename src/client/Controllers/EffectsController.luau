--!strict
-- Game feel: voxel debris when an ore breaks, CRIT pops, loot popups
-- (ores, gems, Word Forge letters), a coin shower on sale, the rebirth
-- flash, secret / rune reveals, fusion reveal and the teleport fade.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Ores = require(Shared.Config.Ores)
local Rarities = require(Shared.Config.Rarities)
local Secrets = require(Shared.Config.Secrets)
local Kit = require(script.Parent.Parent.UI.Kit)
local Icons = require(script.Parent.Parent.UI.Icons)
local Windows = require(script.Parent.Parent.UI.Windows)
local Reveal = require(script.Parent.Parent.UI.Reveal)
local State = require(script.Parent.Parent.State)
local MiningController = require(script.Parent.MiningController)

local C = Kit.Colors
local player = Players.LocalPlayer

local EffectsController = {}

-- Hook for sounds: (kind, ...) like the Effect remote.
EffectsController.onEffect = nil :: ((kind: string, ...any) -> ())?

local overlay: ScreenGui
local overlayRoot: Frame
local lowGraphics = false

local function debris(position: Vector3, color: Color3, count: number, speed: number)
	if lowGraphics then
		count = math.ceil(count / 3)
	end
	for _ = 1, count do
		local cube = Instance.new("Part")
		cube.Size = Vector3.one * (0.4 + math.random() * 0.5)
		cube.Color = color
		cube.Material = Enum.Material.SmoothPlastic
		cube.TopSurface = Enum.SurfaceType.Smooth
		cube.BottomSurface = Enum.SurfaceType.Smooth
		cube.CanCollide = true
		cube.CanQuery = false
		cube.CanTouch = false
		cube.CastShadow = false
		cube.CFrame = CFrame.new(position + Vector3.new(0, 1, 0))
		cube.CollisionGroup = "Default"
		cube.Parent = Workspace
		local direction =
			Vector3.new(math.random() - 0.5, 0.8 + math.random() * 0.6, math.random() - 0.5).Unit
		cube.AssemblyLinearVelocity = direction * speed * (0.6 + math.random() * 0.6)
		cube.AssemblyAngularVelocity = Vector3.new(math.random(), math.random(), math.random()) * 10
		Debris:AddItem(cube, 1.6)
		task.delay(1.1, function()
			if cube.Parent then
				Kit.tween(cube, 0.4, { Transparency = 1, Size = Vector3.one * 0.1 })
			end
		end)
	end
end

-- One-shot burst of glittering stars (rare ore breaks).
local function sparkleBurst(position: Vector3, color: Color3, amount: number)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.new(position + Vector3.new(0, 1.5, 0))
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.5, 1)
	emitter.Speed = NumberRange.new(8, 16)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = 0
	emitter.Parent = anchor
	anchor.Parent = Workspace
	emitter:Emit(if lowGraphics then math.ceil(amount / 3) else amount)
	Debris:AddItem(anchor, 1.5)
end

local function shake(strength: number, duration: number)
	local camera = Workspace.CurrentCamera
	if not camera or lowGraphics then
		return
	end
	task.spawn(function()
		local started = os.clock()
		while os.clock() - started < duration do
			local fade = 1 - (os.clock() - started) / duration
			local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * strength * fade
			camera.CFrame *= CFrame.new(offset)
			task.wait()
		end
	end)
end

local function bigText(text: string, color: Color3, seconds: number?, size: number?)
	local label = Kit.label({
		Text = text,
		Size = UDim2.fromOffset(1000, size or 70),
		Position = UDim2.fromScale(0.5, 0.4),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Color = color,
		MaxSize = 56,
		Parent = overlayRoot,
	})
	Kit.pop(label, 0.5)
	task.delay(seconds or 2, function()
		Kit.tween(label, 0.5, { TextTransparency = 1 })
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			Kit.tween(stroke, 0.5, { Transparency = 1 })
		end
		task.wait(0.5)
		label:Destroy()
	end)
	return label
end

local function flash(color: Color3, from: number?)
	local frame = Kit.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BackgroundTransparency = from or 0.2,
		ZIndex = 0,
		Parent = overlay,
	})
	Kit.tween(frame, 0.8, { BackgroundTransparency = 1 })
	Debris:AddItem(frame, 0.9)
end

-- Little coin icons flying from screen centre to the coin counter.
local function coinShower(count: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local n = math.clamp(count, 3, if lowGraphics then 6 else 16)
	for i = 1, n do
		local coin = Kit.label({
			Text = "🪙",
			Size = UDim2.fromOffset(34, 34),
			Position = UDim2.new(0.5, math.random(-160, 160), 1, -110 - math.random(0, 60)),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Stroke = false,
			MaxSize = 30,
			Parent = overlayRoot,
		})
		task.delay(i * 0.03, function()
			Kit.tween(coin, 0.6, { Position = UDim2.new(0.5, -110, 0, 30) }, Enum.EasingStyle.Quad)
			task.wait(0.6)
			coin:Destroy()
		end)
	end
end

local function onOreMined(
	oreId: string,
	amount: number,
	gems: number,
	letters: { string }?,
	pos: Vector3,
	coins: number
)
	if typeof(pos) ~= "Vector3" then
		return
	end
	if oreId == "meteor" then
		MiningController.floatText(pos, `+{Icons.num(coins)} 🪙`, C.Coin, true)
	else
		local ore = Ores.byId[oreId]
		if ore and amount > 0 then
			local grade = Rarities.get(ore.rarity)
			MiningController.floatText(pos, `+{amount} {ore.name}`, grade.color, grade.order >= 4)
		end
	end
	if gems > 0 then
		task.delay(0.15, function()
			MiningController.floatText(pos, `+{gems} 💎`, C.Gem, true)
		end)
	end
	if typeof(letters) == "table" and #letters > 0 then
		task.delay(0.3, function()
			MiningController.floatText(pos, "+ " .. string.upper(table.concat(letters, " ")), C.Pink, true)
		end)
	end
end

local function onSold(coins: number, count: number, lucky: boolean, jackpot: boolean)
	coinShower(count)
	local text = `+{Icons.num(coins)} COINS`
	if lucky then
		bigText("46! LUCKY SALE x4.6", C.Yellow, 2.4)
		task.delay(0.4, function()
			bigText(text, C.Coin, 1.6, 50).Position = UDim2.fromScale(0.5, 0.5)
		end)
	elseif jackpot then
		bigText("JACKPOT x5!", C.Orange, 2)
		task.delay(0.4, function()
			bigText(text, C.Coin, 1.6, 50).Position = UDim2.fromScale(0.5, 0.5)
		end)
	else
		local label = bigText(text, C.Coin, 1.1, 44)
		label.Position = UDim2.fromScale(0.5, 0.72)
	end
end

local function onEffect(kind: string, a: any, b: any, c: any)
	if kind == "Break" and typeof(a) == "Vector3" then
		local ore = if typeof(b) == "string" then Ores.byId[b] else nil
		local color = if ore then ore.color elseif b == "meteor" then C.Orange else Color3.new(0.5, 0.5, 0.5)
		debris(a, color, 10, 30)
		if ore then
			debris(a, ore.speck, 4, 36)
			local order = Rarities.get(ore.rarity).order
			if order >= 3 then
				sparkleBurst(a, ore.speck, 10 + order * 5)
			end
		end
		if b == "meteor" then
			shake(1.2, 0.4)
		end
	elseif kind == "Crit" and typeof(a) == "Vector3" then
		MiningController.floatText(a, "CRIT!", C.Orange, true)
		shake(0.4, 0.15)
	elseif kind == "Rebirth" then
		flash(C.Purple, 0)
		bigText(`REBIRTH {a}!`, C.Purple, 3)
		task.delay(0.5, function()
			bigText("+0.5x EARNINGS  +1 SKILL POINT", C.Text, 2.5, 36).Position = UDim2.fromScale(0.5, 0.5)
		end)
		shake(1, 0.6)
	elseif kind == "Secret" and typeof(a) == "string" then
		local secret = Secrets.byId[a]
		flash(C.Purple, 0.4)
		bigText("SECRET FOUND!", C.Yellow, 3)
		task.delay(0.4, function()
			bigText(if secret then secret.name else a, C.Pink, 2.6, 44).Position = UDim2.fromScale(0.5, 0.5)
		end)
	elseif kind == "Rune" and typeof(b) == "number" then
		flash(Color3.fromRGB(120, 255, 220), 0.5)
		bigText(`ᚱ RUNE {b}/{Secrets.RUNE_COUNT} ᚱ`, Color3.fromRGB(120, 255, 220), 2.4)
	elseif kind == "Fuse" and typeof(a) == "string" then
		task.spawn(Reveal.play, { { petId = a, tier = b or 0, level = c or 1 } }, nil, "FUSION!")
	elseif kind == "Teleport" then
		local fade = Kit.new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.Ink,
			BackgroundTransparency = 0,
			Parent = overlay,
		})
		Kit.tween(fade, 0.7, { BackgroundTransparency = 1 })
		Debris:AddItem(fade, 0.8)
	elseif kind == "Purchase" then
		flash(C.Green, 0.6)
	elseif kind == "Skill" then
		flash(C.Green, 0.7)
	end
	if EffectsController.onEffect then
		EffectsController.onEffect(kind, a, b, c)
	end
end

function EffectsController.init()
	overlay = Kit.new("ScreenGui", {
		Name = "Effects",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 15,
		Parent = player:WaitForChild("PlayerGui"),
	})
	overlayRoot = Kit.new("Frame", {
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = overlay,
	})
	Windows.autoScale(overlayRoot, Vector2.new(1280, 760), 0.55)
end

function EffectsController.start()
	Net.event("OreMined").OnClientEvent:Connect(onOreMined)
	Net.event("Sold").OnClientEvent:Connect(onSold)
	Net.event("Effect").OnClientEvent:Connect(onEffect)
	State.watch({ "settings" }, function()
		local profile = State.profile
		lowGraphics = profile ~= nil and profile.settings.lowGraphics
		Icons.lowGraphics = lowGraphics
	end)
end

return EffectsController
