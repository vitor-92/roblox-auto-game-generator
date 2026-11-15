--!strict
-- Server-side telemetry shared by every game. Events land in the native
-- Creator Hub analytics dashboard (custom events + funnels).

-- Every event is also counted in Metrics, the daily aggregate the
-- orchestrator reads from outside the game.

local AnalyticsService = game:GetService("AnalyticsService")
local RunService = game:GetService("RunService")

local Metrics = require(script.Parent.Metrics)

local Telemetry = {}

local function safely(callback: () -> ())
	-- Analytics calls fail in Studio and must never break gameplay.
	if RunService:IsStudio() then
		return
	end
	local ok, err = pcall(callback)
	if not ok then
		warn("[Telemetry]", err)
	end
end

-- Counts the event in Metrics; when a value is given its total is also kept
-- as "<name>_sum" (e.g. coins paid, seconds per run) for averages.
function Telemetry.event(player: Player, name: string, value: number?)
	Metrics.add(name)
	if value then
		Metrics.add(name .. "_sum", value)
	end
	safely(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1)
	end)
end

function Telemetry.funnelStep(player: Player, funnel: string, step: number, stepName: string)
	safely(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, stepName)
	end)
	Telemetry.event(player, funnel .. "_" .. stepName)
end

return Telemetry
