--!strict
-- The #1 player of every hub leaderboard, as a dancing statue on top of the
-- board with their real avatar. LeaderboardService says who leads.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Voxel = require(ReplicatedStorage.Shared.Models.Voxel)
local LeaderboardService = require(script.Parent.LeaderboardService)

local StatueService = {}

local SCALE = 1.7
local GOLD = Color3.fromRGB(255, 205, 50)
-- Roblox's own R15 dances: one per board so the three never move in sync.
local DANCES = {
	Coins = "rbxassetid://507771019",
	Rebirths = "rbxassetid://507776043",
	Forge = "rbxassetid://507777268",
}

local shown: { [string]: number } = {}
local statues: { [string]: Model } = {}

local function build(stat: string, userId: number, name: string, board: BasePart): Model
	local description = Players:GetHumanoidDescriptionFromUserIdAsync(userId)
	local avatar = Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	avatar.Name = "Avatar"
	for _, d in avatar:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	avatar:ScaleTo(SCALE)
	local humanoid = avatar:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = avatar:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.EvaluateStateMachine = false -- a statue never walks, falls or dies
	root.Anchored = true

	local statue = Voxel.model("Statue_" .. stat)
	local top = board.CFrame * CFrame.new(0, board.Size.Y / 2, 0)
	local pedestal = Voxel.block({
		name = "Pedestal",
		size = Vector3.new(9, 1.4, 5),
		cframe = top * CFrame.new(0, 0.7, 0),
		color = GOLD,
		studs = true,
		parent = statue,
	})
	Voxel.billboard(pedestal, `#1 {name}`, GOLD, UDim2.fromScale(12, 2.2), Vector3.new(0, 12.5, 0), 220)
	Voxel.light(pedestal, GOLD, 18, 1)
	local stand = top * CFrame.new(0, 1.4 + humanoid.HipHeight + root.Size.Y / 2, 0)
	avatar:PivotTo(stand * root.CFrame:ToObjectSpace(avatar:GetPivot()))
	avatar.Parent = statue
	return statue
end

local function dance(statue: Model, stat: string)
	local animator = statue:FindFirstChildWhichIsA("Animator", true)
	if animator then
		local animation = Instance.new("Animation")
		animation.AnimationId = DANCES[stat] or DANCES.Coins
		local track = animator:LoadAnimation(animation)
		track.Looped = true
		track:Play()
	end
end

function StatueService.show(stat: string, userId: number, name: string, board: BasePart)
	if shown[stat] == userId then
		return
	end
	shown[stat] = userId
	local ok, result = pcall(build, stat, userId, name, board)
	if not ok then
		shown[stat] = nil -- avatar service hiccup: the next refresh tries again
		return
	end
	local old = statues[stat]
	if old then
		old:Destroy()
	end
	local statue = result :: Model
	statues[stat] = statue
	statue.Parent = board.Parent
	pcall(dance, statue, stat)
end

function StatueService.init()
	LeaderboardService.Top:Connect(function(stat: string, userId: number, name: string, board: BasePart)
		task.spawn(StatueService.show, stat, userId, name, board)
	end)
end

return StatueService
