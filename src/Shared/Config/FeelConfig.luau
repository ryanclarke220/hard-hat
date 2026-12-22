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

	Marker = table.freeze({
		READY_COLOR = Color3.fromRGB(255, 196, 61),
		WAITING_COLOR = Color3.fromRGB(150, 150, 150),
		TRANSPARENCY = 0.65,
	}),
})
