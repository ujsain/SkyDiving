local CoinStringParsor = {}

local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

local DEFAULT_DECIMALS = 1

function CoinStringParsor.Format(amount: number?, decimals: number?): string
	if type(amount) ~= "number" or amount ~= amount then
		return "0"
	end

	decimals = decimals or DEFAULT_DECIMALS

	local sign = amount < 0 and "-" or ""
	local n = math.abs(amount)

	if n < 1000 then
		return sign .. tostring(math.floor(n))
	end

	local tier = 0
	while n >= 1000 and tier < #SUFFIXES do
		n = n / 1000
		tier += 1
	end

	local mult = 10 ^ decimals
	n = math.floor(n * mult) / mult

	local str = string.format("%." .. decimals .. "f", n)
	str = (str:gsub("%.?0+$", ""))

	return sign .. str .. SUFFIXES[tier]
end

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
