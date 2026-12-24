--!strict
-- Holds a fixed view of your own pit and adds a springy kick on impact.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FeelConfig = require(ReplicatedStorage.Shared.Config.FeelConfig)
local PlotFinder = require(script.Parent.Parent.PlotFinder)

local CAMERA = FeelConfig.Camera
local MAX_STEP = 1 / 60 -- a long frame would make the spring explode

local CameraController = {}

-- X is the downward shove in studs, Y is the nod in radians.
local offset = Vector2.zero
local velocity = Vector2.zero
local isFixed = false

local function stepSpring(deltaTime: number)
	local angular = CAMERA.SPRING_FREQUENCY * 2 * math.pi
	local remaining = math.min(deltaTime, 0.25)
	while remaining > 0 do
		local step = math.min(remaining, MAX_STEP)
		local acceleration = offset * -(angular ^ 2) - velocity * (2 * CAMERA.SPRING_DAMPING * angular)
		velocity += acceleration * step
		offset += velocity * step
		remaining -= step
	end
end

local function update(deltaTime: number)
	local camera = Workspace.CurrentCamera
	local plot = PlotFinder.GetMine()
	local volume = plot and PlotFinder.GetVolume(plot)
	if not volume then
		if isFixed then
			isFixed = false
			camera.CameraType = Enum.CameraType.Custom
		end
		return
	end

	stepSpring(deltaTime)
	isFixed = true
	-- Set every frame because the default camera script resets it on respawn.
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = CAMERA.FIELD_OF_VIEW
	local view = CFrame.lookAt(volume.Position + CAMERA.OFFSET, volume.Position + CAMERA.LOOK_OFFSET)
	camera.CFrame = view * CFrame.new(0, -offset.X, 0) * CFrame.Angles(-offset.Y, 0, 0)
end

function CameraController.Init() end

function CameraController.Start()
	RunService:BindToRenderStep("PitCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

-- Strength is a multiple of a normal bite's kick.
function CameraController.Kick(strength: number?)
	if GuiService.ReducedMotionEnabled then
		return
	end
	velocity += Vector2.new(CAMERA.KICK_DROP, CAMERA.KICK_PITCH) * (strength or 1)
end

return CameraController
