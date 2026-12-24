--!strict
-- Pure hazard and parry rules. The server decides with these and the client predicts
-- with the same code, so the two only disagree when a request is rejected.

local Types = require(script.Parent.Parent.Types)

export type Attemptable = { id: string, impactAt: number, attemptUsed: boolean }
export type Windows = { PERFECT: number, GOOD: number }

local ParryLogic = {}

-- Offset is pressedAt - impactAt, so negative means early.
function ParryLogic.Judge(offset: number, windows: Windows): Types.ParryResult
	local distance = math.abs(offset)
	if distance <= windows.PERFECT then
		return "Perfect"
	elseif distance <= windows.GOOD then
		return "Good"
	end
	return "Miss"
end

function ParryLogic.IsTooEarly(offset: number, windows: Windows): boolean
	return offset < -windows.GOOD
end

-- Returns why a request must be ignored, or nil if it counts as the one attempt.
-- An ignored request leaves the attempt unused, so lag or a bad packet cannot spend it.
function ParryLogic.CheckAttempt(
	active: Attemptable?,
	hazardId: unknown,
	pressedAt: unknown,
	now: number,
	maxFuture: number,
	maxAge: number
): Types.ParryRejectReason?
	if type(hazardId) ~= "string" or type(pressedAt) ~= "number" then
		return "BadArguments"
	end
	-- NaN is the only value not equal to itself.
	if pressedAt ~= pressedAt or math.abs(pressedAt) == math.huge then
		return "BadArguments"
	end
	if not active or active.id ~= hazardId then
		return "WrongHazard"
	end
	if active.attemptUsed then
		return "AttemptUsed"
	end
	if pressedAt - now > maxFuture then
		return "FromFuture"
	end
	if now - pressedAt > maxAge then
		return "TooOld"
	end
	return nil
end

-- freeBites counts hazard-free bites since the last hazard. Roll is from 0 up to 1.
function ParryLogic.ShouldWake(
	freeBites: number,
	minFreeBites: number,
	isRefillPending: boolean,
	roll: number,
	chance: number
): boolean
	return not isRefillPending and freeBites >= minFreeBites and roll < chance
end

-- A refill would bury the hazard and waste a Perfect's free hole, so it waits.
function ParryLogic.CanRefill(isRefillDue: boolean, isHazardActive: boolean): boolean
	return isRefillDue and not isHazardActive
end

-- Returns the new hull, the new combo and the damage dealt.
function ParryLogic.ApplyResult(
	result: Types.ParryResult,
	hull: number,
	combo: number,
	damage: number
): (number, number, number)
	if result == "Perfect" then
		return hull, combo + 1, 0
	elseif result == "Good" then
		return hull, combo, 0
	end
	return math.max(0, hull - damage), 0, damage
end

return ParryLogic
