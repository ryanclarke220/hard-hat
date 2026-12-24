--!strict
-- The boulder's tell: shakes in the ground, flashes, then leaps at the rig.
-- Everything is a function of the time left, so any frame rate shows the same timing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local FeelConfig = require(ReplicatedStorage.Shared.Config.FeelConfig)
local HazardConfig = require(ReplicatedStorage.Shared.Config.HazardConfig)

local BOULDER = FeelConfig.Boulder
local LEAD = HazardConfig.FLASH_LEAD
-- Keeps moving until the Good window closes, so a late parry still meets it.
local MAX_LEAP = 1 + HazardConfig.Windows.GOOD / LEAD

export type BoulderVisual = {
	Update: (timeLeft: number) -> (),
	Highlight: () -> (),
	GetPosition: () -> Vector3,
	Destroy: () -> (),
}

local BoulderVisual = {}

-- rigPosition is what it leaps towards.
function BoulderVisual.new(ground: Vector3, rigPosition: Vector3): BoulderVisual
	local part = Instance.new("Part")
	part.Name = "Boulder"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * BOULDER.SIZE
	part.Color = BOULDER.COLOR
	part.Material = Enum.Material.Slate
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Position = ground - Vector3.yAxis * BOULDER.SIZE
	part.Parent = Workspace

	local windup = HazardConfig.Hazards.Boulder.WINDUP
	local toRig = (rigPosition - ground) * Vector3.new(1, 0, 1)
	local forward = if toRig.Magnitude > 0.01 then toRig.Unit else Vector3.zero
	local leap = forward * BOULDER.LEAP_FORWARD + Vector3.yAxis * BOULDER.LEAP_UP

	local function setFlash(isOn: boolean)
		part.Color = if isOn then BOULDER.FLASH_COLOR else BOULDER.COLOR
		part.Material = if isOn then Enum.Material.Neon else Enum.Material.Slate
		part.Size = Vector3.one * BOULDER.SIZE * (if isOn then BOULDER.FLASH_SCALE else 1)
	end

	return {
		Update = function(timeLeft: number)
			if timeLeft > LEAD then
				local elapsed = windup - timeLeft
				local rise = math.clamp(elapsed / BOULDER.RISE_TIME, 0, 1)
				local phase = elapsed * BOULDER.SHAKE_SPEED
				local shake = Vector3.new(math.sin(phase), 0, math.cos(phase * 1.3)) * BOULDER.SHAKE
				part.Position = ground - Vector3.yAxis * BOULDER.SIZE * (1 - rise) + shake
				return
			end
			local sinceFlash = LEAD - timeLeft
			setFlash(sinceFlash < BOULDER.FLASH_TIME)
			local progress = math.min(sinceFlash / LEAD, MAX_LEAP)
			part.Position = ground + leap * progress ^ 2
		end,
		Highlight = function()
			setFlash(true)
		end,
		GetPosition = function(): Vector3
			return part.Position
		end,
		Destroy = function()
			part:Destroy()
		end,
	}
end

return BoulderVisual
