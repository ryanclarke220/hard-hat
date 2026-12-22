--!strict
-- Digging rules. The server enforces these; the client reads them to predict timing.

return table.freeze({
	BITE_RADIUS = 7, -- studs
	BITE_COOLDOWN = 0.8, -- seconds
	COOLDOWN_TOLERANCE = 0.1, -- seconds a request may arrive early, to absorb network jitter
	MIN_REMOVED_VOLUME = 100, -- cubic studs
	CLEAR_FRACTION = 0.35, -- share of the dig volume

	-- Milestone 1 only: the pit refills itself until layers exist.
	REFILL_DELAY = 1.5, -- seconds
	PIT_MATERIAL = Enum.Material.Ground,

	-- Requests per second per player, and how many can arrive in one burst.
	REQUEST_RATE = 5,
	REQUEST_BURST = 5,
})
