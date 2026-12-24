--!strict
-- Presentation only. Nothing here affects what the server accepts, so tune freely.

return table.freeze({
	Input = table.freeze({
		BITE_BUFFER = 0.2, -- a click this close to the end of the cooldown is remembered
		AIM_SNAP = 5, -- studs outside the pit that still snap to its edge
	}),

	Arm = table.freeze({
		SLAM_TIME = 0.07, -- the windup fills the rest of the wait, see Sync
		SCOOP_TIME = 0.2,
		RECOVER_TIME = 0.3,
		HOVER_HEIGHT = 5, -- studs above the aim point while idle
		WINDUP_HEIGHT = 9,
		DIG_DEPTH = 2, -- how far the teeth sink in on impact
		SCOOP_PULL = 4, -- studs the bucket drags back towards the rig
		FOLLOW_SPEED = 24, -- higher follows the aim point more tightly
		BUCKET_IDLE_ANGLE = 20, -- degrees
		BUCKET_SLAM_ANGLE = -15,
		BUCKET_CURL_ANGLE = 75,
	}),

	-- Times the impact to the moment the server's hole appears on this client.
	Sync = table.freeze({
		STARTING_LATENCY = 0.22, -- seconds, used until the first bite is measured
		LEARN_RATE = 0.35, -- 1 trusts only the latest bite
		IMPACT_LEAD = 0.02, -- land this much early, so a hole never beats the bucket
		MIN_IMPACT_DELAY = 0.12,
		MAX_IMPACT_DELAY = 0.35, -- beyond this a longer windup feels worse than a late hole
		TIMEOUT = 1,
	}),

	Camera = table.freeze({
		OFFSET = Vector3.new(-30, 52, 44), -- from the centre of the dig volume. Off to one side so the boom does not block the view
		LOOK_OFFSET = Vector3.new(1, 0, 4),
		FIELD_OF_VIEW = 60,
		KICK_DROP = 26, -- studs per second of downward shove
		KICK_PITCH = 0.32, -- radians per second of nod
		SPRING_FREQUENCY = 5, -- oscillations per second
		SPRING_DAMPING = 0.55, -- 1 stops without bouncing
	}),

	Dust = table.freeze({
		COLOR = Color3.fromRGB(134, 104, 76),
		CLOD_COLOR = Color3.fromRGB(84, 62, 44),
		PUFF_COUNT = 34,
		CLOD_COUNT = 26,
	}),

	Sound = table.freeze({
		CRUNCH_ID = "rbxassetid://9114084044", -- Dirt Digging With Pick 5, Pro Sound Effects
		CRUNCH_VOLUME = 1,
		PITCH_MIN = 0.7,
		PITCH_MAX = 0.88,
		OTHER_PLAYER_VOLUME = 0.35, -- multiplier for bites that are not yours
	}),

	-- Shared by every hazard, so players only ever learn one real flash.
	Tell = table.freeze({
		RISE_TIME = 0.25, -- seconds to push up out of the ground
		FLASH_COLOR = Color3.fromRGB(255, 250, 225),
		FLASH_TIME = 0.1,
		FLASH_SCALE = 1.25, -- grows with the flash, so it reads without colour
		LEAP_UP = 7, -- studs travelled between the flash and the impact
		LEAP_FORWARD = 4,
	}),

	-- Appears with the real flash and closes onto the hazard exactly at the impact.
	Ring = table.freeze({
		START = 26, -- studs across
		GAP = 1, -- studs wider than the hazard when it closes
		COLOR = Color3.fromRGB(255, 255, 255),
		OUTLINE_COLOR = Color3.fromRGB(20, 20, 24), -- keeps it readable on bright ground
		THICKNESS = 8, -- pixels
		OUTLINE = 4, -- pixels either side
	}),

	Boulder = table.freeze({
		NAME = "Boulder",
		SIZE = 6.5, -- studs across
		COLOR = Color3.fromRGB(112, 108, 104),
		SHAKE = 0.35, -- studs
		SHAKE_SPEED = 38, -- radians per second
	}),

	GasPocket = table.freeze({
		NAME = "Gas pocket",
		SIZE = 6.5,
		COLOR = Color3.fromRGB(116, 150, 62),
		TRANSPARENCY = 0.25,
		SHAKE = 0.12,
		SHAKE_SPEED = 14,
		LEAK_RATE = 28, -- gas puffs per second
		START_SCALE = 0.55, -- inflates from this to full size by the real flash
		BURST_SCALE = 1.5, -- balloons to this by the impact, filling the ring
		-- The bluff. Duller, slower and greener than the real flash.
		FAKE_PULSE_AT = 0.5, -- share of the windup
		FAKE_PULSE_TIME = 0.24, -- seconds
		FAKE_PULSE_SCALE = 0.16, -- extra size at its peak
		FAKE_PULSE_COLOR = Color3.fromRGB(170, 178, 70),
	}),

	Parry = table.freeze({
		FREEZE = 0.07, -- seconds the arm and boulder hold still on a Perfect
		CHUNK_COLOR = Color3.fromRGB(128, 124, 118),
		PERFECT_CHUNKS = 60,
		GOOD_CHUNKS = 18,
		MISS_CHUNKS = 10,
		PERFECT_KICK = 1.6, -- multiples of a bite's camera kick
		GOOD_KICK = 0.6,
		MISS_KICK = 1.2,
		PITCH_PER_COMBO = 0.06,
		MAX_PITCH = 1.8,
	}),

	-- START skips the silence at the front of a recording, so it lands on time.
	ParrySounds = table.freeze({
		Rumble = table.freeze({ ID = "rbxassetid://9125877339", START = 0.1, VOLUME = 1, PITCH = 0.8 }), -- Rock Scrape
		Hiss = table.freeze({ ID = "rbxassetid://9114887989", START = 0.19, VOLUME = 2, PITCH = 1.3 }), -- Jet Boots Pneumatic Air Hisses 2
		FakePulse = table.freeze({ ID = "rbxassetid://9114887944", START = 0.1, VOLUME = 0.9, PITCH = 0.6 }), -- Jet Boots Pneumatic Air Hisses 1
		Flash = table.freeze({ ID = "rbxassetid://9116768449", START = 0.1, VOLUME = 0.7, PITCH = 1.9 }), -- Metal Pole Impact With Wrench 9
		Perfect = table.freeze({ ID = "rbxassetid://9113132611", START = 0, VOLUME = 1.6, PITCH = 1 }), -- Anvil Hit
		Good = table.freeze({ ID = "rbxassetid://9116503543", START = 0.11, VOLUME = 0.5, PITCH = 1.2 }), -- Metal 50 Gallon Drum 6
		Miss = table.freeze({ ID = "rbxassetid://9113437465", START = 0.07, VOLUME = 2, PITCH = 0.6 }), -- Big Thuds Wall Impact 1
	}),

	Hud = table.freeze({
		RESULT_TIME = 0.9, -- seconds a result stays up
		BREAK_TIME = 0.9, -- seconds the broken combo text stays up
		EDGE_TIME = 0.45, -- seconds the red edge takes to fade
		PERFECT_COLOR = Color3.fromRGB(255, 214, 90),
		GOOD_COLOR = Color3.fromRGB(150, 220, 150),
		MISS_COLOR = Color3.fromRGB(255, 96, 84),
		TEXT_COLOR = Color3.fromRGB(255, 255, 255),
	}),

	Marker = table.freeze({
		READY_COLOR = Color3.fromRGB(255, 196, 61),
		WAITING_COLOR = Color3.fromRGB(150, 150, 150),
		TRANSPARENCY = 0.65,
	}),
})
