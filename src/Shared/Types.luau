--!strict
-- Types shared by the server and the client.

export type HoleSource = "Bite" | "Parry" | "Explosion"

export type BiteResult = {
	userId: number,
	source: HoleSource,
	position: Vector3,
	radius: number,
}

export type RejectReason = "BadArguments" | "NoPlot" | "Refilling" | "Cooldown" | "OutsidePit" | "NotEnoughGround"

return nil
