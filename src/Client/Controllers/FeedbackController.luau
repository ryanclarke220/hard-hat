--!strict
-- Dust and sound for the moment a bucket lands.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local FeelConfig = require(ReplicatedStorage.Shared.Config.FeelConfig)
local Types = require(ReplicatedStorage.Shared.Types)

local DUST = FeelConfig.Dust
local SOUND = FeelConfig.Sound
local PARRY = FeelConfig.Parry
local PARRY_SOUNDS = FeelConfig.ParrySounds
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

export type ParrySound = "Rumble" | "Hiss" | "FakePulse" | "Flash" | "Perfect" | "Good" | "Miss"

local FeedbackController = {}

local random = Random.new()
local impactPoint: Attachment
local puffs: ParticleEmitter
local clods: ParticleEmitter
local crunch: AudioPlayer
local chunks: ParticleEmitter
local gas: ParticleEmitter
local parryPlayers: { [string]: AudioPlayer } = {}

local function createEmitter(color: Color3): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false -- only ever fired in bursts with Emit
	emitter.Texture = SMOKE_TEXTURE
	emitter.Color = ColorSequence.new(color)
	emitter.LightInfluence = 1
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = impactPoint
	return emitter
end

local function createDust()
	local anchor = Instance.new("Part")
	anchor.Name = "ImpactEffects"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	impactPoint = Instance.new("Attachment")
	impactPoint.Parent = anchor

	-- Wide, slow cloud. It also hides the wait for the server to carve the hole.
	puffs = createEmitter(DUST.COLOR)
	puffs.Lifetime = NumberRange.new(0.45, 0.9)
	puffs.Speed = NumberRange.new(8, 20)
	puffs.SpreadAngle = Vector2.new(75, 75)
	puffs.Drag = 4
	puffs.RotSpeed = NumberRange.new(-60, 60)
	puffs.Size = NumberSequence.new(4, 9)
	puffs.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.4, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})

	-- Small heavy specks that fly up and fall back.
	clods = createEmitter(DUST.CLOD_COLOR)
	clods.Lifetime = NumberRange.new(0.5, 0.9)
	clods.Speed = NumberRange.new(22, 44)
	clods.SpreadAngle = Vector2.new(45, 45)
	clods.Acceleration = Vector3.new(0, -Workspace.Gravity / 2, 0)
	clods.Size = NumberSequence.new(1.3, 0.5)
	clods.Transparency = NumberSequence.new(0)

	-- Heavier, greyer pieces for rock breaking.
	chunks = createEmitter(PARRY.CHUNK_COLOR)
	chunks.Lifetime = NumberRange.new(0.5, 1)
	chunks.Speed = NumberRange.new(30, 70)
	chunks.SpreadAngle = Vector2.new(180, 180)
	chunks.Acceleration = Vector3.new(0, -Workspace.Gravity / 2, 0)
	chunks.Size = NumberSequence.new(2, 0.6)
	chunks.Transparency = NumberSequence.new(0)

	-- A fast green cloud for a gas pocket going up.
	gas = createEmitter(FeelConfig.GasPocket.COLOR)
	gas.Lifetime = NumberRange.new(0.4, 0.9)
	gas.Speed = NumberRange.new(20, 48)
	gas.SpreadAngle = Vector2.new(180, 180)
	gas.Drag = 5
	gas.Size = NumberSequence.new(3, 8)
	gas.Transparency = NumberSequence.new(0.3, 1)

	anchor.Parent = Workspace
end

local function createPlayer(name: string, assetId: string, output: AudioDeviceOutput): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = assetId
	player.Parent = SoundService

	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = output
	wire.Parent = player
	return player
end

local function createSound()
	local output = Instance.new("AudioDeviceOutput")
	output.Name = "DigOutput"
	output.Parent = SoundService

	crunch = createPlayer("DigCrunch", SOUND.CRUNCH_ID, output)
	for name, sound in PARRY_SOUNDS do
		parryPlayers[name] = createPlayer("Parry" .. name, sound.ID, output)
	end
end

function FeedbackController.Init()
	createDust()
	createSound()
end

function FeedbackController.Start() end

function FeedbackController.PlayImpact(position: Vector3, isMine: boolean)
	impactPoint.WorldPosition = position
	puffs:Emit(DUST.PUFF_COUNT)
	clods:Emit(DUST.CLOD_COUNT)

	-- A slightly different pitch each time keeps a repeated sound from grating.
	crunch.PlaybackSpeed = random:NextNumber(SOUND.PITCH_MIN, SOUND.PITCH_MAX)
	crunch.Volume = SOUND.CRUNCH_VOLUME * (if isMine then 1 else SOUND.OTHER_PLAYER_VOLUME)
	crunch.TimePosition = 0
	crunch:Play()
end

-- pitchScale defaults to 1.
function FeedbackController.PlaySound(name: ParrySound, pitchScale: number?)
	local sound = PARRY_SOUNDS[name]
	local player = parryPlayers[name]
	player.PlaybackSpeed = sound.PITCH * (pitchScale or 1)
	player.Volume = sound.VOLUME
	player.TimePosition = sound.START
	player:Play()
end

function FeedbackController.StopSound(name: ParrySound)
	parryPlayers[name]:Stop()
end

-- Amount is the number of pieces thrown out.
function FeedbackController.BreakHazard(kind: Types.HazardKind, position: Vector3, amount: number)
	impactPoint.WorldPosition = position
	if kind == "GasPocket" then
		gas:Emit(amount)
		return
	end
	chunks:Emit(amount)
	puffs:Emit(math.ceil(amount / 3))
end

return FeedbackController
