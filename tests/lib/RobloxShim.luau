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

local function sourceFor(path: string): (string, string)
	if files[path] then
		return fs.readFile(path), path
	end
	local init = path .. "/init.luau"
	if files[init] then
		return fs.readFile(init), init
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
			task = task,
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
		},
	})
	local result = chunk()
	cache[path] = result
	return result
end

function Shim.node(path: string)
	return makeNode(path)
end

function Shim.require(path: string)
	return shimRequire(makeNode(path))
end

return Shim
