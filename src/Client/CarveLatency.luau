--!strict
-- Learns how long a bite takes to show up as a hole on this client, so the bucket
-- can be timed to land at that moment on any connection.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local DigConfig = require(ReplicatedStorage.Shared.Config.DigConfig)
local FeelConfig = require(ReplicatedStorage.Shared.Config.FeelConfig)
local DigMath = require(ReplicatedStorage.Shared.Logic.DigMath)

local SYNC = FeelConfig.Sync

type Watch = { sentAt: number, low: Vector3, high: Vector3, startVolume: number }

local CarveLatency = {}

local estimate = SYNC.STARTING_LATENCY
local watch: Watch? = nil

local function readVolume(low: Vector3, high: Vector3): number
	local _, occupancies = Workspace.Terrain:ReadVoxels(Region3.new(low, high), DigMath.VOXEL)
	return DigMath.SolidVolume(occupancies :: any)
end

-- Call when a bite is sent.
function CarveLatency.Begin(target: Vector3, boxMin: Vector3, boxMax: Vector3)
	local low, high = DigMath.VoxelBounds(target, DigConfig.BITE_RADIUS, boxMin, boxMax)
	watch = { sentAt = os.clock(), low = low, high = high, startVolume = readVolume(low, high) }
end

-- Call when a bite is refused, since no hole is coming.
function CarveLatency.Cancel()
	watch = nil
end

-- Call every frame. Only reads terrain while a bite is on its way.
function CarveLatency.Step()
	local current = watch
	if not current then
		return
	end
	local elapsed = os.clock() - current.sentAt
	if elapsed > SYNC.TIMEOUT then
		watch = nil
	elseif current.startVolume - readVolume(current.low, current.high) >= DigConfig.MIN_REMOVED_VOLUME / 2 then
		watch = nil
		-- A moving average, so one slow packet does not upset the rhythm.
		estimate += (elapsed - estimate) * SYNC.LEARN_RATE
	end
end

-- Seconds from click to impact that should match the hole appearing.
function CarveLatency.GetImpactDelay(): number
	return math.clamp(estimate - SYNC.IMPACT_LEAD, SYNC.MIN_IMPACT_DELAY, SYNC.MAX_IMPACT_DELAY)
end

return CarveLatency
