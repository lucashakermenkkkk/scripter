--!strict
-- Pickaxe swing for every character on screen, layered over the standard R15
-- walk / idle animations. The pose is added to each joint's Transform right
-- after the Animator wrote it (PreSimulation), so legs keep running while the
-- arms chop. The local player swings instantly; everybody else (and auto
-- mining) follows the "Swing" counter the server puts on the character.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnimationController = {}

local VISIBLE_DISTANCE = 160
local DEFAULT_DURATION = 0.34
local MIN_DURATION = 0.12
local LOCAL_ECHO = 0.6 -- ignore the server echo of a swing we already played

type Joint = Motor6D | AnimationConstraint
type Pose = { time: number, [string]: number }
type Swing = { started: number, duration: number }
type Rig = { animator: Animator?, joints: { [string]: Joint } }

-- Extra pitch in degrees (positive lifts an arm forward and up). The tool hold
-- animation already keeps the right arm level, so 0 is "pickaxe in front".
local POSES: { Pose } = {
	{ time = 0, RightShoulder = 0, RightElbow = 0, LeftShoulder = 0, LeftElbow = 0, Waist = 0 },
	{ time = 0.32, RightShoulder = 78, RightElbow = 34, LeftShoulder = 118, LeftElbow = 46, Waist = 14 },
	{ time = 0.58, RightShoulder = -38, RightElbow = 0, LeftShoulder = 40, LeftElbow = 12, Waist = -24 },
	{ time = 0.72, RightShoulder = -30, RightElbow = 4, LeftShoulder = 36, LeftElbow = 12, Waist = -20 },
	{ time = 1, RightShoulder = 0, RightElbow = 0, LeftShoulder = 0, LeftElbow = 0, Waist = 0 },
}
local JOINTS = { "RightShoulder", "RightElbow", "LeftShoulder", "LeftElbow", "Waist" }

local swings: { [Model]: Swing } = {}
local rigs: { [Model]: Rig } = {}
local lastLocal = 0

local function rigFor(character: Model): Rig
	local rig = rigs[character]
	if rig then
		return rig
	end
	local joints: { [string]: Joint } = {}
	for _, d in character:GetDescendants() do
		if (d:IsA("AnimationConstraint") or d:IsA("Motor6D")) and table.find(JOINTS, d.Name) then
			joints[d.Name] = d :: Joint
		end
	end
	local created = {
		animator = character:FindFirstChildWhichIsA("Animator", true),
		joints = joints,
	}
	rigs[character] = created
	return created
end

-- Angle of one joint at `alpha` (0..1) of the swing.
function AnimationController.sample(joint: string, alpha: number): number
	for i = 2, #POSES do
		local a, b = POSES[i - 1], POSES[i]
		if alpha <= b.time then
			local t = math.clamp((alpha - a.time) / (b.time - a.time), 0, 1)
			-- wind-up eases out, the strike accelerates into the rock
			t = if i == 3 then t * t else t * t * (3 - 2 * t)
			return a[joint] + (b[joint] - a[joint]) * t
		end
	end
	return 0
end

local function begin(character: Model, duration: number)
	rigs[character] = nil -- joints are rebuilt when the avatar finishes loading
	swings[character] = { started = os.clock(), duration = math.max(duration, MIN_DURATION) }
end

-- Swing of the local player; `interval` is the time until the next one.
function AnimationController.swing(interval: number)
	local character = Players.LocalPlayer.Character
	if not character then
		return
	end
	lastLocal = os.clock()
	begin(character, math.min(DEFAULT_DURATION, interval * 0.95))
end

local function apply()
	local now = os.clock()
	for character, swing in swings do
		local alpha = (now - swing.started) / swing.duration
		if alpha >= 1 or character.Parent == nil then
			swings[character] = nil
			rigs[character] = nil
			continue
		end
		local rig = rigFor(character)
		if rig.animator and rig.animator.EvaluationThrottled then
			continue -- Transform was not rewritten this frame: adding would pile up
		end
		for name, joint in rig.joints do
			local angle = math.rad(AnimationController.sample(name, alpha))
			joint.Transform = CFrame.Angles(angle, 0, 0) * joint.Transform
		end
	end
end

local function onCharacter(player: Player, character: Model)
	character:GetAttributeChangedSignal("Swing"):Connect(function()
		if player == Players.LocalPlayer and os.clock() - lastLocal < LOCAL_ECHO then
			return
		end
		local camera = Workspace.CurrentCamera
		if
			camera
			and (character:GetPivot().Position - camera.CFrame.Position).Magnitude > VISIBLE_DISTANCE
		then
			return
		end
		begin(character, DEFAULT_DURATION)
	end)
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
end

function AnimationController.start()
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	RunService.PreSimulation:Connect(apply)
end

return AnimationController
