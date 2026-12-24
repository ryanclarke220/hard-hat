--!strict
-- Types shared by the server and the client.

export type HoleSource = "Bite" | "Parry" | "Explosion"

export type BiteResult = {
	userId: number,
	source: HoleSource,
	position: Vector3,
	radius: number,
}

export type HazardKind = "Boulder" | "GasPocket"
export type ParryResult = "Perfect" | "Good" | "Miss"

export type HazardTell = {
	hazardId: string,
	kind: HazardKind,
	position: Vector3,
	impactAt: number, -- on the GetServerTimeNow clock
}

export type HazardResult = {
	hazardId: string,
	result: ParryResult,
	damage: number,
	combo: number,
	hull: number,
}

-- Milestone 3 adds the rest of the shift to this.
export type ShiftState = {
	hull: number,
	maxHull: number,
	combo: number,
}

export type BiteRejectReason =
	"BadArguments"
	| "NoPlot"
	| "Refilling"
	| "HazardActive"
	| "Cooldown"
	| "OutsidePit"
	| "NotEnoughGround"

export type ParryRejectReason = "BadArguments" | "WrongHazard" | "AttemptUsed" | "FromFuture" | "TooOld"

export type RejectReason = BiteRejectReason | ParryRejectReason

return nil
