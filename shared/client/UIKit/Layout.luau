--!strict
-- Pure layout math for UIKit. No Roblox APIs, so it runs under Lune.

local Layout = {}

-- UI is designed at this resolution and scaled to the real screen.
Layout.DESIGN_WIDTH = 1280
Layout.DESIGN_HEIGHT = 720
-- Low enough that a landscape phone (about 390 points tall) still fits the
-- full 720-point design height.
Layout.MIN_SCALE = 0.5
Layout.MAX_SCALE = 1.25

-- Smallest comfortable touch target, in design pixels after scaling.
Layout.MIN_TOUCH = 44

function Layout.scale(width: number, height: number): number
	if width <= 0 or height <= 0 then
		return 1
	end
	local fit = math.min(width / Layout.DESIGN_WIDTH, height / Layout.DESIGN_HEIGHT)
	return math.clamp(fit, Layout.MIN_SCALE, Layout.MAX_SCALE)
end

-- Grows a size so that, once scaled, it is still a usable touch target.
function Layout.touchSize(width: number, height: number, scale: number): (number, number)
	local minimum = Layout.MIN_TOUCH / math.max(scale, 0.01)
	return math.max(width, minimum), math.max(height, minimum)
end

-- Short number format for coins and prices: 950, 1.2K, 3.4M, 5.6B.
function Layout.formatNumber(value: number): string
	local absolute = math.abs(value)
	local suffixes = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
	for _, entry in suffixes do
		local limit, suffix = entry[1], entry[2]
		if absolute >= limit then
			local short = math.floor(value / limit * 10) / 10
			local text = if short % 1 == 0
				then string.format("%d", short)
				else string.format("%.1f", short)
			return text .. suffix
		end
	end
	return string.format("%d", math.floor(value))
end

-- Columns for a grid of cards that fits the available width.
function Layout.columns(available: number, cardWidth: number, gap: number): number
	return math.max(1, math.floor((available + gap) / (cardWidth + gap)))
end

return Layout
