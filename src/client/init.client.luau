--!strict
-- Pixel Mines client entry point. Exactly one LocalScript; everything else
-- is a ModuleScript. Two-phase bootstrap like the server: init() builds UI
-- and wires listeners, start() connects to live data and loops.

local State = require(script.State)
local Windows = require(script.UI.Windows)

type Controller = { init: (() -> ())?, start: (() -> ())? }

local ORDER = {
	"NotifyController",
	"HudController",
	"WorldController",
	"WeatherController",
	"AnimationController",
	"MiningController",
	"PetController",
	"EffectsController",
	"TutorialController",
	"AudioController",
	"CutsceneController",
}

local loaded: { { name: string, module: Controller } } = {
	{ name = "State", module = State :: any },
	{ name = "Windows", module = Windows :: any },
}
local seen: { [string]: boolean } = {}

local function load(name: string)
	if seen[name] then
		return
	end
	local moduleScript = script.Controllers:FindFirstChild(name)
	if not moduleScript or not moduleScript:IsA("ModuleScript") then
		warn(`[Client] missing controller {name}`)
		return
	end
	seen[name] = true
	table.insert(loaded, { name = name, module = require(moduleScript) :: any })
end

for _, name in ORDER do
	load(name)
end
for _, child in script.Controllers:GetChildren() do
	if child:IsA("ModuleScript") then
		load(child.Name)
	end
end

-- Screens: every ModuleScript in UI/Screens registers under its own name.
for _, screen in script.UI.Screens:GetChildren() do
	if screen:IsA("ModuleScript") then
		local ok, result = pcall(require, screen)
		if ok then
			Windows.register(screen.Name, result :: any)
		else
			warn(`[Client] screen {screen.Name} failed: {result}`)
		end
	end
end

for _, entry in loaded do
	local init = entry.module.init
	if init then
		local ok, err = pcall(init)
		if not ok then
			warn(`[Client] {entry.name}.init failed: {err}`)
		end
	end
end

for _, entry in loaded do
	local start = entry.module.start
	if start then
		task.spawn(function()
			local ok, err = pcall(start)
			if not ok then
				warn(`[Client] {entry.name}.start failed: {err}`)
			end
		end)
	end
end
