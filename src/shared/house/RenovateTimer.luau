--!strict
-- Pure renovate countdown (phase 2 decision 16). The clock is injected so tests can drive it;
-- the server passes workspace:GetServerTimeNow, the same base the client reads RenovateEndsAt in.

export type Timer = {
	remaining: (self: Timer) -> number,
	expired: (self: Timer) -> boolean,
	endsAt: (self: Timer) -> number,
}

type Internal = {
	deadline: number,
	now: () -> number,
}

local DEFAULT_SECONDS = 480
local MIN_SECONDS = 30
local MAX_SECONDS = 900

local RenovateTimer = {}
RenovateTimer.__index = RenovateTimer

RenovateTimer.DEFAULT_SECONDS = DEFAULT_SECONDS

-- The Studio-only override: a number clamped to 30..900, anything else falls back to the default.
function RenovateTimer.clampOverride(value: any): number
	if type(value) ~= "number" or value ~= value then
		return DEFAULT_SECONDS
	end
	return math.clamp(value, MIN_SECONDS, MAX_SECONDS)
end

function RenovateTimer.new(duration: number, now: () -> number): Timer
	local self: Internal = { deadline = now() + duration, now = now }
	return (setmetatable(self, RenovateTimer) :: any) :: Timer
end

function RenovateTimer.remaining(self: Internal): number
	return math.max(0, self.deadline - self.now())
end

-- True at the deadline itself and after.
function RenovateTimer.expired(self: Internal): boolean
	return self.now() >= self.deadline
end

function RenovateTimer.endsAt(self: Internal): number
	return self.deadline
end

return RenovateTimer
