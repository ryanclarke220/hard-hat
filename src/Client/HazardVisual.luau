--!strict
-- A hazard's tell: it stirs in the ground, flashes, then leaps at the rig.
-- Everything is a function of the time left, so any frame rate shows the same timing.
-- The flash, ring and leap are shared by every kind, so players only learn one real cue.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local FeelConfig = require(ReplicatedStorage.Shared.Config.FeelConfig)
local HazardConfig = require(ReplicatedStorage.Shared.Config.HazardConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local TimingRing = require(script.Parent.TimingRing)

local TELL = FeelConfig.Tell
local GAS = FeelConfig.GasPocket
local RING = FeelConfig.Ring
local LEAD = HazardConfig.FLASH_LEAD
-- Keeps moving until the Good window closes, so a late parry still meets it.
local MAX_LEAP = 1 + HazardConfig.Windows.GOOD / LEAD
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

export type Cue = "FakePulse" | "Flash"

export type HazardVisual = {
	-- Returns a cue on the one frame its sound should start.
	Update: (timeLeft: number) -> Cue?,
	Highlight: () -> (),
	GetPosition: () -> Vector3,
	Destroy: () -> (),
}

local HazardVisual = {}

local function addLeak(part: BasePart)
	local leak = Instance.new("ParticleEmitter")
	leak.Texture = SMOKE_TEXTURE
	leak.Color = ColorSequence.new(GAS.COLOR)
	leak.LightInfluence = 1
	leak.Rate = GAS.LEAK_RATE
	leak.Lifetime = NumberRange.new(0.5, 0.9)
	leak.Speed = NumberRange.new(6, 12)
	leak.SpreadAngle = Vector2.new(35, 35)
	leak.EmissionDirection = Enum.NormalId.Top
	leak.Size = NumberSequence.new(1.5, 4)
	leak.Transparency = NumberSequence.new(0.5, 1)
	leak.Parent = part
end

-- rigPosition is what it leaps towards.
function HazardVisual.new(kind: Types.HazardKind, ground: Vector3, rigPosition: Vector3): HazardVisual
	local look = if kind == "GasPocket" then FeelConfig.GasPocket else FeelConfig.Boulder
	local material = if kind == "GasPocket" then Enum.Material.SmoothPlastic else Enum.Material.Slate
	local windup = HazardConfig.Hazards[kind].WINDUP

	local part = Instance.new("Part")
	part.Name = kind
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * look.SIZE
	part.Color = look.COLOR
	part.Material = material
	part.Transparency = if kind == "GasPocket" then GAS.TRANSPARENCY else 0
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Position = ground - Vector3.yAxis * look.SIZE
	if kind == "GasPocket" then
		addLeak(part)
	end
	local ring = TimingRing.new()
	local finalScale = if kind == "GasPocket" then GAS.BURST_SCALE else 1
	local ringEnd = look.SIZE * finalScale + RING.GAP
	part.Parent = Workspace

	local toRig = (rigPosition - ground) * Vector3.new(1, 0, 1)
	local forward = if toRig.Magnitude > 0.01 then toRig.Unit else Vector3.zero
	local leap = forward * TELL.LEAP_FORWARD + Vector3.yAxis * TELL.LEAP_UP
	local hasPulsed = false
	local hasFlashed = false
	local lastScale = 1

	-- Scale is the size before the flash makes it bigger.
	local function setFlash(isOn: boolean, scale: number)
		lastScale = scale
		part.Color = if isOn then TELL.FLASH_COLOR else look.COLOR
		part.Material = if isOn then Enum.Material.Neon else material
		part.Size = Vector3.one * look.SIZE * scale * (if isOn then TELL.FLASH_SCALE else 1)
	end

	-- Inflates steadily, with one bluff swell halfway through the windup.
	local function updateGas(elapsed: number): Cue?
		local progress = (elapsed - windup * GAS.FAKE_PULSE_AT) / GAS.FAKE_PULSE_TIME
		local strength = if progress > 0 and progress < 1 then math.sin(progress * math.pi) else 0
		local inflated = GAS.START_SCALE + (1 - GAS.START_SCALE) * math.clamp(elapsed / (windup - LEAD), 0, 1)
		part.Size = Vector3.one * GAS.SIZE * (inflated + GAS.FAKE_PULSE_SCALE * strength)
		part.Color = GAS.COLOR:Lerp(GAS.FAKE_PULSE_COLOR, strength)
		if progress > 0 and not hasPulsed then
			hasPulsed = true
			return "FakePulse"
		end
		return nil
	end

	return {
		Update = function(timeLeft: number): Cue?
			if timeLeft > LEAD then
				local elapsed = windup - timeLeft
				local rise = math.clamp(elapsed / TELL.RISE_TIME, 0, 1)
				local phase = elapsed * look.SHAKE_SPEED
				local shake = Vector3.new(math.sin(phase), 0, math.cos(phase * 1.3)) * look.SHAKE
				part.Position = ground - Vector3.yAxis * look.SIZE * (1 - rise) + shake
				return if kind == "GasPocket" then updateGas(elapsed) else nil
			end
			local sinceFlash = LEAD - timeLeft
			local progress = math.min(sinceFlash / LEAD, MAX_LEAP)
			local toImpact = math.min(progress, 1)
			local scale = 1 + (finalScale - 1) * toImpact ^ 2
			setFlash(sinceFlash < TELL.FLASH_TIME, scale)
			part.Position = ground + leap * progress ^ 2
			-- Steady speed, so the eye can judge when it will touch.
			ring.Show(part.Position, RING.START + (ringEnd - RING.START) * toImpact)
			if not hasFlashed then
				hasFlashed = true
				return "Flash"
			end
			return nil
		end,
		Highlight = function()
			setFlash(true, lastScale)
		end,
		GetPosition = function(): Vector3
			return part.Position
		end,
		Destroy = function()
			ring.Destroy()
			part:Destroy()
		end,
	}
end

return HazardVisual
