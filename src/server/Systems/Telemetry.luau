--!strict
-- Thin, failure-proof wrapper around AnalyticsService so economy, onboarding
-- and progression funnels show up on the Creator Dashboard. Analytics must
-- never break gameplay, so every call is protected.

local AnalyticsService = game:GetService("AnalyticsService")

local Telemetry = {}

local function safe(label: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		-- Analytics failures are expected in Studio; stay quiet but traceable.
		if string.find(tostring(err), "Studio", 1, true) == nil then
			warn(`[Telemetry] {label}: {err}`)
		end
	end
end

-- flow: "Source" (earned) | "Sink" (spent); currency: "Coins" | "Gems"
function Telemetry.economy(
	player: Player,
	flow: "Source" | "Sink",
	currency: string,
	amount: number,
	balance: number,
	transactionType: string,
	sku: string?
)
	if amount <= 0 or amount ~= amount or amount == math.huge then
		return
	end
	safe("economy", function()
		local flowType = if flow == "Source"
			then Enum.AnalyticsEconomyFlowType.Source
			else Enum.AnalyticsEconomyFlowType.Sink
		AnalyticsService:LogEconomyEvent(
			player,
			flowType,
			currency,
			math.min(amount, 1e15),
			math.min(balance, 1e15),
			transactionType,
			sku
		)
	end)
end

-- First-time user experience funnel (tutorial steps).
function Telemetry.onboarding(player: Player, step: number, name: string)
	safe("onboarding", function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

function Telemetry.funnel(player: Player, funnel: string, step: number, name: string)
	safe("funnel", function()
		AnalyticsService:LogFunnelStepEvent(player, funnel, nil, step, name)
	end)
end

function Telemetry.custom(player: Player, eventName: string, value: number?)
	safe("custom", function()
		AnalyticsService:LogCustomEvent(player, eventName, value or 1)
	end)
end

return Telemetry
