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

-- Height of the ground at a column of the pit, or the pit floor if it is dug right through.
function DigMath.GroundHeight(occupancies: VoxelGrid, boxMin: Vector3, x: number, z: number): number
	local column = occupancies[math.clamp(math.floor((x - boxMin.X) / VOXEL) + 1, 1, #occupancies)]
	for y = #column, 1, -1 do
		local row = column[y]
		local occupancy = row[math.clamp(math.floor((z - boxMin.Z) / VOXEL) + 1, 1, #row)]
		if occupancy > 0 then
			return boxMin.Y + (y - 1 + occupancy) * VOXEL
		end
	end
	return boxMin.Y
end

export type SpotRules = { POINTS: number, RINGS: { number }, WALL_INSET: number }

-- Finds the spot near a bite where a hole would remove the most ground.
-- Occupancies must cover the whole box. Wider rings are only tried if the last was nearly empty.
function DigMath.FindHazardSpot(
	occupancies: VoxelGrid,
	boxMin: Vector3,
	boxMax: Vector3,
	bite: Vector3,
	radius: number,
	minVolume: number,
	rules: SpotRules,
	startAngle: number
): Vector3
	local low = boxMin + Vector3.new(rules.WALL_INSET, 0, rules.WALL_INSET)
	local high = boxMax - Vector3.new(rules.WALL_INSET, 0, rules.WALL_INSET)
	local bestSpot = bite:Max(low):Min(high)
	local bestVolume = -1
	for _, distance in rules.RINGS do
		for point = 1, rules.POINTS do
			local angle = startAngle + point / rules.POINTS * 2 * math.pi
			local around = bite + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance
			local x = math.clamp(around.X, low.X, high.X)
			local z = math.clamp(around.Z, low.Z, high.Z)
			local spot = Vector3.new(x, DigMath.GroundHeight(occupancies, boxMin, x, z), z)
			local volume = DigMath.PredictRemovedVolume(occupancies, boxMin, spot, radius)
			if volume > bestVolume then
				bestSpot, bestVolume = spot, volume
			end
		end
		if bestVolume >= minVolume then
			break
		end
	end
	return bestSpot
end

-- Only a player's own bite needs enough ground. A Perfect's free hole always carves.
function DigMath.CanCarve(isFreeHole: boolean, predictedVolume: number, minVolume: number): boolean
	return isFreeHole or predictedVolume >= minVolume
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
