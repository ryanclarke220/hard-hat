--!strict
-- Remembers one click made just before the cooldown ends. Dropped when digging is
-- blocked, so a click from before a hazard never fires after it.

export type BiteBuffer = {
	Press: (timeLeft: number, window: number) -> (),
	SetBlocked: (isBlocked: boolean) -> (),
	IsBlocked: () -> boolean,
	Clear: () -> (),
	HasBite: () -> boolean,
}

local BiteBuffer = {}

function BiteBuffer.new(): BiteBuffer
	local hasBite = false
	local blocked = false

	return {
		Press = function(timeLeft: number, window: number)
			if not blocked and timeLeft <= window then
				hasBite = true
			end
		end,
		SetBlocked = function(isBlocked: boolean)
			blocked = isBlocked
			hasBite = false
		end,
		IsBlocked = function(): boolean
			return blocked
		end,
		Clear = function()
			hasBite = false
		end,
		HasBite = function(): boolean
			return hasBite
		end,
	}
end

return BiteBuffer
