--[[
	CoinStringParsor  (ReplicatedStorage.CoinStringParsor)

	Formats coin amounts into short, human-readable strings the way most
	Roblox games do:
	    1500        -> "1.5K"
	    10_000_000  -> "10M"
	    2_500_000_0 -> "2.5B"

	Rules:
	  - abs(amount) < 1000  -> plain integer ("999", "-50")
	  - otherwise           -> K/M/B/... tier, 1 decimal, TRUNCATED (never
	                           rounds up into the next tier)
	  - trailing ".0" trimmed ("10M" not "10.0M")
	  - sign preserved        (-1500 -> "-1.5K")

	API:
	  CoinStringParsor.Format(amount, decimals?) -> string   (decimals default 1)
	  CoinStringParsor.WithCommas(amount)         -> string   (10000000 -> "10,000,000")
]]

local CoinStringParsor = {}

-- Tier suffixes, smallest first. Index n covers 1000^n.
local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

local DEFAULT_DECIMALS = 1

--- Format a number into an abbreviated coin string.
function CoinStringParsor.Format(amount: number?, decimals: number?): string
	-- Guard against nil / NaN.
	if type(amount) ~= "number" or amount ~= amount then
		return "0"
	end

	decimals = decimals or DEFAULT_DECIMALS

	local sign = amount < 0 and "-" or ""
	local n = math.abs(amount)

	-- Below the first tier: show as a whole number.
	if n < 1000 then
		return sign .. tostring(math.floor(n))
	end

	-- Step down by powers of 1000 (loop avoids math.log float precision bugs
	-- that could tip exact values like 1_000_000 into "1000K").
	local tier = 0
	while n >= 1000 and tier < #SUFFIXES do
		n = n / 1000
		tier += 1
	end

	-- Truncate (not round) to `decimals` places.
	local mult = 10 ^ decimals
	n = math.floor(n * mult) / mult

	-- Format, then trim a trailing ".0" / ".00" so whole values read clean.
	local str = string.format("%." .. decimals .. "f", n)
	str = (str:gsub("%.?0+$", ""))

	return sign .. str .. SUFFIXES[tier]
end

--- Format with thousands separators: 10000000 -> "10,000,000".
function CoinStringParsor.WithCommas(amount: number?): string
	if type(amount) ~= "number" or amount ~= amount then
		return "0"
	end
	local sign = amount < 0 and "-" or ""
	local whole = tostring(math.floor(math.abs(amount)))
	local formatted = (whole:reverse():gsub("(%d%d%d)", "%1,"):reverse())
	formatted = (formatted:gsub("^,", ""))
	return sign .. formatted
end

return CoinStringParsor
