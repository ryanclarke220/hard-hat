--!strict
-- Two-bone inverse kinematics: given a shoulder and a target, where does the elbow go?

local EPSILON = 0.01

local ArmIk = {}

-- Returns the elbow and wrist positions. The elbow always bends upwards.
-- A target out of reach gives a wrist at the closest reachable distance.
function ArmIk.Solve(shoulder: Vector3, target: Vector3, boomLength: number, stickLength: number): (Vector3, Vector3)
	local offset = target - shoulder
	local flat = Vector3.new(offset.X, 0, offset.Z)
	-- A target straight above or below has no heading, so fall back to forwards.
	local forward = if flat.Magnitude > EPSILON then flat.Unit else -Vector3.zAxis

	local minReach = math.abs(boomLength - stickLength) + EPSILON
	local maxReach = boomLength + stickLength - EPSILON
	local distance = math.clamp(offset.Magnitude, minReach, maxReach)

	-- Law of cosines gives the angle between the boom and the line to the target.
	local cosine = (boomLength ^ 2 + distance ^ 2 - stickLength ^ 2) / (2 * boomLength * distance)
	local targetPitch = math.atan2(offset.Y, flat.Magnitude)
	local boomPitch = targetPitch + math.acos(math.clamp(cosine, -1, 1))

	local function along(pitch: number, length: number): Vector3
		return (forward * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)) * length
	end

	return shoulder + along(boomPitch, boomLength), shoulder + along(targetPitch, distance)
end

return ArmIk
