--!strict

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

local Format = {}

-- 1234 -> "1.23K", 15000000 -> "15M". Always rounds down so it never overstates.
function Format.short(n: number): string
	if n ~= n or n < 0 then
		return "0"
	end
	if n < 1000 then
		return tostring(math.floor(n))
	end

	local tier = math.floor(math.log10(n) / 3)
	local scaled = n / 10 ^ (tier * 3)
	if scaled >= 1000 then
		tier += 1
		scaled /= 1000
	end
	if tier >= #SUFFIXES then
		return string.format("%.2e", n)
	end

	local text
	if scaled < 10 then
		text = string.format("%.2f", math.floor(scaled * 100) / 100)
	elseif scaled < 100 then
		text = string.format("%.1f", math.floor(scaled * 10) / 10)
	else
		text = tostring(math.floor(scaled))
	end
	if string.find(text, ".", 1, true) then
		text = (string.gsub(text, "0+$", ""))
		text = (string.gsub(text, "%.$", ""))
	end
	return text .. SUFFIXES[tier + 1]
end

return Format
