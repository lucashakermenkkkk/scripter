--!strict
-- Big-number formatting for simulator economies: 1234 -> "1.23K",
-- 5.6e12 -> "5.6T". Pure module (unit tested).

local SUFFIXES = {
	"",
	"K",
	"M",
	"B",
	"T",
	"Qa",
	"Qi",
	"Sx",
	"Sp",
	"Oc",
	"No",
	"Dc",
	"Ud",
	"Dd",
	"Td",
	"Qad",
	"Qid",
	"Sxd",
	"Spd",
	"Ocd",
	"Nod",
	"Vg",
}

local NumberFormat = {}

local function trimZeros(text: string): string
	if string.find(text, "%.") then
		text = string.gsub(text, "0+$", "")
		text = string.gsub(text, "%.$", "")
	end
	return text
end

-- Abbreviated form with up to 3 significant digits after the leading group.
function NumberFormat.abbreviate(value: number): string
	if value ~= value then
		return "0"
	end
	if value == math.huge then
		return "inf"
	end
	local negative = value < 0
	local n = math.abs(value)
	if n < 1000 then
		local text = if n == math.floor(n)
			then tostring(math.floor(n))
			else trimZeros(string.format("%.1f", n))
		return if negative then "-" .. text else text
	end
	local index = math.floor(math.log10(n) / 3)
	if index >= #SUFFIXES then
		local text = string.format("%.2e", n)
		return if negative then "-" .. text else text
	end
	local scaled = n / 10 ^ (index * 3)
	-- Floor (not round) so 999.99K never displays as "1000K".
	local decimals = if scaled >= 100 then 0 elseif scaled >= 10 then 1 else 2
	local factor = 10 ^ decimals
	scaled = math.floor(scaled * factor + 1e-9) / factor
	local text = trimZeros(string.format("%." .. decimals .. "f", scaled)) .. SUFFIXES[index + 1]
	return if negative then "-" .. text else text
end

-- Full number with thousands separators: 1234567 -> "1,234,567".
function NumberFormat.commas(value: number): string
	local n = math.floor(math.abs(value))
	local text = tostring(n)
	if n >= 1e15 then
		return NumberFormat.abbreviate(value)
	end
	local formatted = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1,")))
	formatted = string.gsub(formatted, "^,", "")
	return if value < 0 then "-" .. formatted else formatted
end

-- "+250%" style display for additive boosts.
function NumberFormat.percent(boost: number): string
	return "+" .. NumberFormat.abbreviate(math.floor(boost * 100 + 0.5)) .. "%"
end

-- "x12.5" style display for multipliers.
function NumberFormat.multiplier(value: number): string
	return "x" .. NumberFormat.abbreviate(math.floor(value * 100 + 0.5) / 100)
end

-- Seconds -> "1:05" / "1:02:03".
function NumberFormat.time(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h = s // 3600
	local m = (s % 3600) // 60
	local sec = s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, sec)
	end
	return string.format("%d:%02d", m, sec)
end

return NumberFormat
