--!strict
-- Building blocks for the classic brick look: studded plastic parts, textures
-- (when uploaded), welding and small helpers shared by every model factory.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetIds = require(ReplicatedStorage.Shared.AssetIds)

local Voxel = {}

export type BlockProps = {
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	studs: boolean?,
	anchored: boolean?,
	canCollide: boolean?,
	transparency: number?,
	name: string?,
	parent: Instance?,
	shape: Enum.PartType?,
	texture: string?, -- key in AssetIds.textures
	textureTile: number?, -- studs per tile
	castShadow: boolean?,
}

function Voxel.block(props: BlockProps): Part
	local part = Instance.new("Part")
	part.Name = props.name or "Block"
	part.Size = props.size
	part.CFrame = props.cframe
	part.Color = props.color
	part.Material = props.material or Enum.Material.SmoothPlastic
	part.Anchored = if props.anchored == nil then true else props.anchored
	part.CanCollide = if props.canCollide == nil then true else props.canCollide
	part.Transparency = props.transparency or 0
	part.CastShadow = if props.castShadow == nil then true else props.castShadow
	if props.shape then
		part.Shape = props.shape
	end
	if props.studs then
		Voxel.studs(part)
	else
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
	end
	if props.texture then
		Voxel.texture(part, props.texture, props.textureTile or 8)
	end
	part.Parent = props.parent
	return part
end

local STUDS_PER_TILE = 2 -- studs.png / inlet.png hold a 2 x 2 grid of studs

local function faceTexture(part: BasePart, name: string, id: string, face: Enum.NormalId)
	local texture = Instance.new("Texture")
	texture.Name = name
	texture.Texture = id
	texture.Face = face
	texture.StudsPerTileU = STUDS_PER_TILE
	texture.StudsPerTileV = STUDS_PER_TILE
	texture.Parent = part
end

-- Classic studs on top and inlets underneath. Roblox recommends textures for
-- studs (SurfaceType.Studs/Inlet is legacy), so the uploaded overlays win;
-- until tools/upload_assets.py fills AssetIds.textures.studs the legacy
-- surfaces stand in.
function Voxel.studs(part: BasePart)
	local studs = AssetIds.textures.studs
	if studs and studs ~= "" then
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		faceTexture(part, "Studs", studs, Enum.NormalId.Top)
		local inlet = AssetIds.textures.inlet
		-- the underside of anchored scenery is never seen: skipping it halves
		-- the map's Texture instances (faster joins, lighter on mobile)
		if inlet and inlet ~= "" and not part.Anchored then
			faceTexture(part, "Inlet", inlet, Enum.NormalId.Bottom)
		end
	else
		part.TopSurface = Enum.SurfaceType.Studs
		part.BottomSurface = Enum.SurfaceType.Inlet
	end
end

local ALL_FACES = {
	Enum.NormalId.Top,
	Enum.NormalId.Bottom,
	Enum.NormalId.Front,
	Enum.NormalId.Back,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
}

-- Applies an uploaded pixel-art texture on the given faces (all by default).
-- No-op until tools/upload_assets.py has filled AssetIds.textures[key].
function Voxel.texture(part: BasePart, key: string, studsPerTile: number, faces: { Enum.NormalId }?)
	local id = AssetIds.textures[key]
	if not id or id == "" then
		return
	end
	for _, face in faces or ALL_FACES do
		local texture = Instance.new("Texture")
		texture.Texture = id
		texture.Face = face
		texture.StudsPerTileU = studsPerTile
		texture.StudsPerTileV = studsPerTile
		texture.Parent = part
	end
end

function Voxel.hasTexture(key: string): boolean
	local id = AssetIds.textures[key]
	return id ~= nil and id ~= ""
end

-- Welds every BasePart in `model` to `root` (for unanchored pets/tools).
function Voxel.weldAll(model: Instance, root: BasePart)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant ~= root then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = descendant
			weld.Parent = descendant
		end
	end
end

function Voxel.setAll(model: Instance, anchored: boolean, canCollide: boolean)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = anchored
			descendant.CanCollide = canCollide
			descendant.CanQuery = canCollide
			descendant.CanTouch = false
			descendant.Massless = true
		end
	end
end

function Voxel.light(parent: Instance, color: Color3, range: number, brightness: number?): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness or 1.5
	light.Shadows = false
	light.Parent = parent
	return light
end

function Voxel.sparkles(parent: Instance, color: Color3, rate: number?): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Sparkles"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.6, 1.2)
	emitter.Rate = rate or 6
	emitter.Speed = NumberRange.new(1, 2.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = parent
	return emitter
end

-- Floating text label (signs, prices). Retro pixel font.
function Voxel.billboard(
	parent: Instance,
	text: string,
	color: Color3,
	size: UDim2?,
	offset: Vector3?,
	maxDistance: number?
): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = size or UDim2.fromScale(8, 2)
	gui.StudsOffset = offset or Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = maxDistance or 140
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.FontFace = Font.new("rbxasset://fonts/families/PressStart2P.json")
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(24, 20, 37)
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = parent
	return gui
end

-- Text painted on one face of a part (signs, leaderboards).
function Voxel.surfaceText(
	part: BasePart,
	face: Enum.NormalId,
	text: string,
	color: Color3,
	bg: Color3?
): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = bg or Color3.new(0, 0, 0)
	label.BackgroundTransparency = if bg then 0 else 1
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.FontFace = Font.new("rbxasset://fonts/families/PressStart2P.json")
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.05, 0)
	padding.PaddingRight = UDim.new(0.05, 0)
	padding.PaddingTop = UDim.new(0.1, 0)
	padding.PaddingBottom = UDim.new(0.1, 0)
	padding.Parent = label
	label.Parent = gui
	gui.Parent = part
	return label
end

function Voxel.model(name: string, parent: Instance?): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

-- Punchier version of a colour for the mesh models: more saturated and a
-- little brighter. Greys, black and white keep their look (no hue to push).
function Voxel.vivid(color: Color3): Color3
	local h, s, v = color:ToHSV()
	if s < 0.12 then
		return color
	end
	return Color3.fromHSV(h, math.min(1, s * 1.25 + 0.08), math.min(1, v + (1 - v) * 0.2))
end

-- Client effects (GlowController): "Blink" flashes a part towards white,
-- "Rainbow" cycles its hue. A part's own colour is the resting colour.
Voxel.BLINK = "Blink"
Voxel.RAINBOW = "Rainbow"

function Voxel.blink(part: BasePart, speed: number?)
	part:SetAttribute("BlinkSpeed", speed or 1)
	part:AddTag(Voxel.BLINK)
end

function Voxel.rainbow(part: BasePart, offset: number?)
	part:SetAttribute("HueOffset", offset or 0)
	part:AddTag(Voxel.RAINBOW)
end

-- Darker/lighter variants for pixel shading.
function Voxel.shade(color: Color3, factor: number): Color3
	return Color3.new(
		math.clamp(color.R * factor, 0, 1),
		math.clamp(color.G * factor, 0, 1),
		math.clamp(color.B * factor, 0, 1)
	)
end

return Voxel
