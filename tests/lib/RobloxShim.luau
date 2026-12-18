--!nocheck
-- Lets pure Roblox ModuleScripts (which use `script.Parent.X` requires and a
-- few Roblox datatypes) run under Lune. Each path in the Rojo tree becomes a
-- proxy "Instance" with Name/Parent/child indexing; `require(proxy)` loads the
-- file with a Roblox-like environment.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local Shim = {}

local cache: { [string]: any } = {}
local nodes: { [string]: any } = {}

-- fs calls may yield in Lune and metamethods cannot yield, so the src tree is
-- indexed up front and lookups below only read these sets.
local files: { [string]: boolean } = {}
local dirs: { [string]: boolean } = {}
local function scan(dir: string)
	dirs[dir] = true
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			scan(path)
		else
			files[path] = true
		end
	end
end
scan("src")

local function dirname(path: string): string
	return string.match(path, "^(.*)/[^/]+$") or "."
end

local function basename(path: string): string
	local name = string.match(path, "([^/]+)$") or path
	return (string.gsub(name, "%.luau$", ""))
end

local makeNode

local function childPath(dir: string, name: string): string?
	local file = dir .. "/" .. name .. ".luau"
	if files[file] then
		return file
	end
	local folder = dir .. "/" .. name
	if dirs[folder] then
		return folder
	end
	return nil
end

-- path is either a .luau file or a directory (optionally with init.luau)
makeNode = function(path: string)
	if nodes[path] then
		return nodes[path]
	end
	local node = setmetatable({ __path = path }, {
		__index = function(self, key)
			if key == "Name" then
				return basename(path)
			elseif key == "Parent" then
				return makeNode(dirname(path))
			elseif key == "WaitForChild" or key == "FindFirstChild" then
				return function(_, name)
					local child = childPath(path, name)
					return child and makeNode(child)
				end
			elseif key == "ClassName" then
				return if files[path] then "ModuleScript" else "Folder"
			elseif key == "IsA" then
				return function(_, className)
					return className == (if files[path] then "ModuleScript" else "Folder")
						or className == "Instance"
				end
			elseif key == "GetChildren" then
				return function()
					local children = {}
					if dirs[path] then
						local seen = {}
						for file in files do
							local dir, name = string.match(file, "^(.*)/([^/]+)%.luau$")
							if dir == path and not string.match(name, "^init") and not seen[name] then
								seen[name] = true
								table.insert(children, makeNode(file))
							end
						end
						for dir in dirs do
							if dirname(dir) == path and dir ~= path then
								table.insert(children, makeNode(dir))
							end
						end
					end
					table.sort(children, function(a, b)
						return rawget(a, "__path") < rawget(b, "__path")
					end)
					return children
				end
			end
			if dirs[path] then
				local child = childPath(path, key)
				if child then
					return makeNode(child)
				end
			end
			error(`[shim] {path} has no child '{key}'`, 2)
		end,
		__tostring = function()
			return path
		end,
	})
	nodes[path] = node
	return node
end

local shimRequire

-- ── Instance support ─────────────────────────────────────────────────────
-- Lune's roblox library gives real Instances whose property names are
-- validated against the Roblox reflection database, so world/model builders
-- can run headless. A few engine methods Lune lacks are implemented here.

local function modelPivot(model): any
	local primary = model.PrimaryPart
	if primary then
		return primary.CFrame
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			return d.CFrame
		end
	end
	return roblox.CFrame.new()
end

roblox.implementMethod("Model", "GetPivot", function(model)
	return modelPivot(model)
end)
roblox.implementMethod("Model", "PivotTo", function(model, target)
	local delta = target * modelPivot(model):Inverse()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = delta * d.CFrame
			d.Position = d.CFrame.Position -- Lune stores Position separately
		end
	end
end)
roblox.implementMethod("Model", "ScaleTo", function(model, factor)
	local pivot = modelPivot(model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local relative = pivot:ToObjectSpace(d.CFrame)
			d.Size = d.Size * factor
			d.CFrame = pivot * (relative - relative.Position + relative.Position * factor)
		end
	end
end)

-- Deterministic stand-in for Roblox's Random (xorshift; not bit-identical).
local RandomShim = {}
RandomShim.__index = RandomShim
function RandomShim.new(seed: number?)
	local state = math.floor(seed or os.clock() * 1e6) % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	return setmetatable({ state = state }, RandomShim)
end
function RandomShim:_next(): number
	self.state = (self.state * 48271) % 2147483647
	return self.state / 2147483647
end
function RandomShim:NextNumber(min: number?, max: number?): number
	local lo, hi = min or 0, max or 1
	return lo + (hi - lo) * self:_next()
end
function RandomShim:NextInteger(min: number, max: number): number
	return math.min(max, min + math.floor((max - min + 1) * self:_next()))
end

-- Errors raised in spawned/deferred/delayed threads (server loops, client
-- controllers, signal handlers) are recorded here so specs can fail on them
-- instead of only printing to stderr.
Shim.errors = {}
local function guard(fn)
	if type(fn) ~= "function" then
		return fn
	end
	return function(...)
		local ok, err = pcall(fn, ...)
		if not ok then
			table.insert(Shim.errors, tostring(err))
			print("[thread error]", err)
		end
	end
end
Shim.guard = guard
local guardedTask = setmetatable({
	spawn = function(fn, ...)
		return task.spawn(guard(fn), ...)
	end,
	defer = function(fn, ...)
		return task.defer(guard(fn), ...)
	end,
	delay = function(seconds, fn, ...)
		return task.delay(seconds, guard(fn), ...)
	end,
}, { __index = task })

-- Datatypes Lune does not provide (only their shape matters in tests).
local TweenInfoShim = {
	new = function(time, style, direction, repeatCount, reverses, delay)
		return {
			Time = time or 1,
			EasingStyle = style,
			EasingDirection = direction,
			RepeatCount = repeatCount or 0,
			Reverses = reverses or false,
			DelayTime = delay or 0,
		}
	end,
}
local RaycastParamsShim = {
	new = function()
		return { FilterType = nil, FilterDescendantsInstances = {}, IgnoreWater = false }
	end,
}

local dataModel = roblox.Instance.new("DataModel")
local replicatedProxy

-- Services can be swapped for in-memory fakes (see tests/lib/Engine.luau).
Shim.services = {}
Shim.gameProperties = {}
Shim.onWarn = nil

local game = setmetatable({}, {
	__index = function(_, key)
		if key == "GetService" then
			return function(_, name: string)
				if name == "ReplicatedStorage" then
					return replicatedProxy
				end
				local override = Shim.services[name]
				if override ~= nil then
					return override
				end
				return dataModel:GetService(name)
			end
		end
		local value = Shim.gameProperties[key]
		if value == nil then
			error(`[shim] game.{key} is not emulated`, 2)
		end
		return value
	end,
})

local function sourceFor(path: string): (string, string)
	if files[path] then
		return fs.readFile(path), path
	end
	for _, initName in { "/init.luau", "/init.server.luau", "/init.client.luau" } do
		local init = path .. initName
		if files[init] then
			return fs.readFile(init), init
		end
	end
	error(`[shim] cannot require {path}`)
end

shimRequire = function(target)
	if type(target) == "string" then
		return require(target)
	end
	local path = rawget(target, "__path")
	if cache[path] ~= nil then
		return cache[path]
	end
	local source, file = sourceFor(path)
	local chunk = luau.load(source, {
		debugName = file,
		environment = {
			script = target,
			require = shimRequire,
			task = guardedTask,
			Color3 = roblox.Color3,
			Vector3 = roblox.Vector3,
			Vector2 = roblox.Vector2,
			CFrame = roblox.CFrame,
			UDim2 = roblox.UDim2,
			UDim = roblox.UDim,
			Enum = roblox.Enum,
			NumberRange = roblox.NumberRange,
			NumberSequence = roblox.NumberSequence,
			ColorSequence = roblox.ColorSequence,
			NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
			ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
			Font = roblox.Font,
			Instance = roblox.Instance,
			Random = RandomShim,
			TweenInfo = TweenInfoShim,
			RaycastParams = RaycastParamsShim,
			Ray = roblox.Ray,
			game = game,
			warn = function(...)
				if Shim.onWarn then
					Shim.onWarn(...)
				else
					print("[warn]", ...)
				end
			end,
		},
	})
	local result = chunk()
	cache[path] = result
	return result
end

-- ReplicatedStorage.Shared resolves to the src/shared tree.
replicatedProxy = setmetatable({}, {
	__index = function(_, key)
		if key == "Shared" then
			return makeNode("src/shared")
		elseif key == "WaitForChild" or key == "FindFirstChild" then
			return function(_, name)
				return if name == "Shared" then makeNode("src/shared") else nil
			end
		end
		error(`[shim] ReplicatedStorage has no child '{key}'`, 2)
	end,
})

Shim.roblox = roblox
Shim.Random = RandomShim
Shim.dataModel = dataModel

-- Inject a module result (e.g. a fake Net) before anything requires it.
function Shim.preload(path: string, value: any)
	cache[path] = value
end

-- Run `fn` against a fresh module cache seeded with `preloads` (e.g. a fake
-- AssetIds with every id filled), then restore the shared cache.
function Shim.isolated(preloads: { [string]: any }, fn: () -> ())
	local saved = cache
	cache = table.clone(preloads)
	local ok, err = pcall(fn)
	cache = saved
	if not ok then
		error(err, 0)
	end
end

function Shim.node(path: string)
	return makeNode(path)
end

function Shim.require(path: string)
	return shimRequire(makeNode(path))
end

return Shim
