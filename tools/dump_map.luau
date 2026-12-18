--!nocheck
-- Builds the procedural map headless (same code the server runs) and dumps
-- every part's footprint to build/map.json for tools/render_map.py.
-- Usage (repo root): lune run tools/dump_map
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Shim = require("../tests/lib/RobloxShim")

local WorldBuilder = Shim.require("src/server/World/WorldBuilder.luau")
local parent = Shim.roblox.Instance.new("Folder")
local anchors = WorldBuilder.build(parent)

local parts = {}
for _, d in parent:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 0.9 then
		local cf, size = d.CFrame, d.Size
		local corners = {}
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local p = cf * Shim.roblox.Vector3.new(sx * size.X / 2, size.Y / 2, sz * size.Z / 2)
				table.insert(corners, { p.X, p.Z })
			end
		end
		-- reorder to a convex loop
		corners = { corners[1], corners[2], corners[4], corners[3] }
		local c = d.Color
		table.insert(parts, {
			top = cf.Position.Y + size.Y / 2,
			corners = corners,
			color = { math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255) },
			neon = d.Material == Shim.roblox.Enum.Material.Neon,
		})
	end
end
local runes = {}
for _, rune in anchors.runes do
	table.insert(runes, { rune.position.X, rune.position.Z, rune.zone })
end
fs.writeDir("build")
fs.writeFile("build/map.json", serde.encode("json", { parts = parts, runes = runes }))
print(`dumped {#parts} parts`)
