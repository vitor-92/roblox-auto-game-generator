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

-- A step of a recurring funnel (e.g. one run of a course). Each attempt
-- needs its own `sessionId` (HttpService:GenerateGUID) so attempts are
-- counted separately. Roblox allows at most 10 funnels per experience.
function Telemetry.funnelStep(
	player: Player,
	funnel: string,
	sessionId: string,
	step: number,
	stepName: string
)
	safely(function()
		AnalyticsService:LogFunnelStepEvent(player, funnel, sessionId, step, stepName)
	end)
	Telemetry.event(player, funnel .. "_" .. stepName)
end

-- A step of the one-time onboarding funnel (first session only; Roblox
-- keeps a single onboarding funnel per experience).
function Telemetry.onboardingStep(player: Player, step: number, stepName: string)
	safely(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, stepName)
	end)
	Telemetry.event(player, "onboarding_" .. stepName)
end

return Telemetry
