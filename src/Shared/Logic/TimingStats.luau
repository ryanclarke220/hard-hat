--!strict
-- Running average and spread of press timing, using Welford's method so no history is kept.

export type TimingStats = { count: number, mean: number, squares: number }

local TimingStats = {}

function TimingStats.new(): TimingStats
	return { count = 0, mean = 0, squares = 0 }
end

function TimingStats.Add(stats: TimingStats, value: number)
	stats.count += 1
	local delta = value - stats.mean
	stats.mean += delta / stats.count
	stats.squares += delta * (value - stats.mean)
end

-- Sample standard deviation. Zero until there are two values to compare.
function TimingStats.Spread(stats: TimingStats): number
	return if stats.count < 2 then 0 else math.sqrt(stats.squares / (stats.count - 1))
end

return TimingStats
