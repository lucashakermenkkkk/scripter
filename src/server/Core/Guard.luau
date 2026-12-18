--!strict
-- Validation predicates for hostile remote arguments:
-- type -> range -> permission -> plausibility.

local Guard = {}

function Guard.finite(value: unknown): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function Guard.int(value: unknown, min: number, max: number): number?
	if not Guard.finite(value) then
		return nil
	end
	local n = value :: number
	if n ~= math.floor(n) or n < min or n > max then
		return nil
	end
	return n
end

function Guard.str(value: unknown, maxLength: number): string?
	if typeof(value) ~= "string" then
		return nil
	end
	local s = value :: string
	if #s == 0 or #s > maxLength then
		return nil
	end
	return s
end

function Guard.bool(value: unknown): boolean?
	if typeof(value) ~= "boolean" then
		return nil
	end
	return value :: boolean
end

-- Key must exist in the given lookup table (server-side catalog).
function Guard.key<T>(value: unknown, lookup: { [string]: T }, maxLength: number?): (string?, T?)
	local s = Guard.str(value, maxLength or 64)
	if not s then
		return nil, nil
	end
	local entry = lookup[s]
	if entry == nil then
		return nil, nil
	end
	return s, entry
end

function Guard.rootPart(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

function Guard.within(player: Player, position: Vector3, maxDistance: number): boolean
	local root = Guard.rootPart(player)
	if not root then
		return false
	end
	return (root.Position - position).Magnitude <= maxDistance
end

return Guard
