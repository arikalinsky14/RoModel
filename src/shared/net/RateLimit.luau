--!strict
-- Token bucket per key. Pure: the clock is injected so tests can drive it.

export type Limiter = {
	take: (self: Limiter, key: any) -> boolean,
	forget: (self: Limiter, key: any) -> (),
}

type Bucket = { tokens: number, at: number }

type Internal = {
	capacity: number,
	perSecond: number,
	now: () -> number,
	buckets: { [any]: Bucket },
}

local RateLimit = {}
RateLimit.__index = RateLimit

function RateLimit.new(capacity: number, perSecond: number, now: () -> number): Limiter
	local self: Internal = { capacity = capacity, perSecond = perSecond, now = now, buckets = {} }
	return (setmetatable(self, RateLimit) :: any) :: Limiter
end

function RateLimit.take(self: Internal, key: any): boolean
	local t = self.now()
	local bucket = self.buckets[key]
	if bucket == nil then
		bucket = { tokens = self.capacity, at = t }
		self.buckets[key] = bucket
	else
		local elapsed = math.max(0, t - bucket.at)
		bucket.tokens = math.min(self.capacity, bucket.tokens + elapsed * self.perSecond)
		bucket.at = t
	end
	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

function RateLimit.forget(self: Internal, key: any)
	self.buckets[key] = nil
end

return RateLimit
