--!strict
-- Hazard and parry rules. The server enforces these; the client reads them to predict results.

return table.freeze({
	WAKE_CHANCE = 0.5, -- per accepted bite, once enough free bites have passed
	MIN_FREE_BITES = 3, -- hazard-free bites guaranteed between hazards

	-- Seconds between the real flash and the impact. Taken out of the windup, not added to it.
	FLASH_LEAD = 0.25,

	Windows = table.freeze({
		PERFECT = 0.08, -- seconds either side of the impact
		GOOD = 0.18,
	}),

	-- How far a client's timestamp can be trusted.
	MAX_FUTURE = 0.05, -- seconds ahead of the server clock, for small clock differences
	MAX_AGE = 0.25, -- seconds a press may take to arrive

	Hazards = table.freeze({
		Boulder = table.freeze({ WINDUP = 0.9, DAMAGE = 15 }),
		GasPocket = table.freeze({ WINDUP = 1.3, DAMAGE = 22 }),
	}),

	-- Where a hazard can wake, measured from the bite that woke it.
	Spot = table.freeze({
		POINTS = 8, -- tried on each ring
		RINGS = table.freeze({ 7, 14, 21 }), -- studs. Wider rings are only used if the last one is nearly empty
		WALL_INSET = 3, -- studs kept clear of the pit walls
	}),

	HULL_MAX = 100,
	-- Milestone 2 only: a broken hull refills itself until shifts exist.
	HULL_REFILL_DELAY = 1.5, -- seconds

	-- Requests per second per player, and how many can arrive in one burst.
	REQUEST_RATE = 5,
	REQUEST_BURST = 5,
})
