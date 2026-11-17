--!strict
-- Motion of Daily Tower's moving parts as a pure function of time. Server
-- and clients evaluate it with the same clock (Workspace:GetServerTimeNow),
-- so they agree on where every part is without replicating each frame.

local Motion = {}

-- Back-and-forth travel: returns the position factor in [-1, 1] (multiply
-- by the amplitude vector) and its rate of change per second (multiply by
-- the amplitude for the part's velocity).
function Motion.oscillate(time: number, period: number): (number, number)
	local omega = 2 * math.pi / period
	local phase = time * omega
	return math.sin(phase), omega * math.cos(phase)
end

-- Rotation angle in radians, in [0, 2pi).
function Motion.spin(time: number, period: number): number
	return (time * 2 * math.pi / period) % (2 * math.pi)
end

-- Laser state: on for the first 60% of each cycle, warning just before.
function Motion.laser(time: number, period: number, phase: number): (boolean, boolean)
	local cycle = (time / period + phase) % 1
	return cycle < 0.6, cycle > 0.85
end

return Motion
