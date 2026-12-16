--!strict
-- Day/night clock. Server owns Lighting.ClockTime (it replicates); every
-- client grades its view from it via VisualStyleEngine.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local TimeService = {}

-- Real minutes for one full in-game day.
local DAY_MINUTES = 24
local START_HOUR = 9

function TimeService.start()
	Lighting.ClockTime = START_HOUR
	local hoursPerSecond = 24 / (DAY_MINUTES * 60)
	local pending = 0
	RunService.Heartbeat:Connect(function(dt)
		-- Step once a second so ClockTime isn't replicated every frame.
		pending += dt
		if pending >= 1 then
			Lighting.ClockTime = (Lighting.ClockTime + pending * hoursPerSecond) % 24
			pending = 0
		end
	end)
end

return TimeService
