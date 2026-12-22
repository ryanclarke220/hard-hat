--!strict
-- Pure digging maths, kept free of services so it can be unit tested.

local VOXEL = 4 -- studs, fixed by the engine
local VOXEL_VOLUME = VOXEL ^ 3

export type VoxelGrid = { { { number } } }

local DigMath = {}

DigMath.VOXEL = VOXEL

function DigMath.IsFiniteVector(value: Vector3): boolean
	-- NaN is the only value not equal to itself, and infinity fails the range test.
	local function finite(n: number): boolean
		return n == n and math.abs(n) < math.huge
	end
	return finite(value.X) and finite(value.Y) and finite(value.Z)
end

function DigMath.IsInsideBox(point: Vector3, boxMin: Vector3, boxMax: Vector3): boolean
	return point.X >= boxMin.X
		and point.Y >= boxMin.Y
		and point.Z >= boxMin.Z
		and point.X <= boxMax.X
		and point.Y <= boxMax.Y
		and point.Z <= boxMax.Z
end

-- Grid-aligned bounds of the voxels a ball can touch, limited to the box.
-- One voxel of padding covers the smoothing at the edge of the ball.
function DigMath.VoxelBounds(center: Vector3, radius: number, boxMin: Vector3, boxMax: Vector3): (Vector3, Vector3)
	local reach = Vector3.one * (radius + VOXEL)
	local low = ((center - reach) / VOXEL):Floor() * VOXEL
	local high = ((center + reach) / VOXEL):Ceil() * VOXEL
	return low:Max(boxMin), high:Min(boxMax)
end

function DigMath.SolidVolume(occupancies: VoxelGrid): number
	local total = 0
	for _, plane in ipairs(occupancies) do
		for _, row in ipairs(plane) do
			for _, occupancy in ipairs(row) do
				total += occupancy
			end
		end
	end
	return total * VOXEL_VOLUME
end

-- Predicts how much ground a bite would remove, so it can be rejected before carving.
function DigMath.PredictRemovedVolume(
	occupancies: VoxelGrid,
	gridMin: Vector3,
	center: Vector3,
	radius: number
): number
	local total = 0
	for x, plane in ipairs(occupancies) do
		for y, row in ipairs(plane) do
			for z, occupancy in ipairs(row) do
				local voxelCenter = gridMin + (Vector3.new(x, y, z) - Vector3.one * 0.5) * VOXEL
				local distance = (voxelCenter - center).Magnitude
				-- Voxels on the rim are only partly inside, fading over one voxel width.
				local coverage = math.clamp(0.5 + (radius - distance) / VOXEL, 0, 1)
				-- A bite leaves the part outside the ball, so only ground above that counts.
				-- Without this, an already dug hole would still look worth biting.
				total += math.max(0, occupancy - (1 - coverage))
			end
		end
	end
	return total * VOXEL_VOLUME
end

function DigMath.IsCooldownOver(now: number, readyAt: number, tolerance: number): boolean
	return now >= readyAt - tolerance
end

-- Counts from readyAt when a request came early, so the tolerance cannot be
-- used on every bite to dig faster than the real cooldown.
function DigMath.NextReadyAt(now: number, readyAt: number, cooldown: number): number
	return math.max(now, readyAt) + cooldown
end

return DigMath
