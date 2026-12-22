--!strict
-- Token bucket per player: allows short bursts but caps the sustained request rate.

local Players = game:GetService("Players")

type Bucket = { tokens: number, updatedAt: number }

export type RateLimiter = { Allow: (player: Player) -> boolean }

local RateLimiter = {}

function RateLimiter.new(ratePerSecond: number, burst: number): RateLimiter
	local buckets: { [Player]: Bucket } = {}

	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)

	local function allow(player: Player): boolean
		-- A late event from a player who already left must not recreate their bucket.
		if player.Parent ~= Players then
			return false
		end
		local now = os.clock()
		local bucket = buckets[player]
		if not bucket then
			bucket = { tokens = burst, updatedAt = now }
			buckets[player] = bucket
		end
		bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.updatedAt) * ratePerSecond)
		bucket.updatedAt = now
		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	return { Allow = allow }
end

return RateLimiter
