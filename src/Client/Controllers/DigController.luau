--!strict
-- Aiming and biting. Plays the swing at once and lets the server decide what is removed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DigConfig = require(ReplicatedStorage.Shared.Config.DigConfig)
local FeelConfig = require(ReplicatedStorage.Shared.Config.FeelConfig)
local BiteBuffer = require(ReplicatedStorage.Shared.Logic.BiteBuffer)
local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)
local CarveLatency = require(script.Parent.Parent.CarveLatency)
local PlotFinder = require(script.Parent.Parent.PlotFinder)
local ArmController = require(script.Parent.ArmController)
local CameraController = require(script.Parent.CameraController)
local FeedbackController = require(script.Parent.FeedbackController)
local InputController = require(script.Parent.InputController)

local MARKER = FeelConfig.Marker
local RAY_LENGTH = 500
local MARKER_LIFT = 0.3 -- studs, stops the marker flickering into the ground
-- Keeps a clamped target just inside, so rounding never puts it outside the pit.
local EDGE_INSET = Vector3.one * 0.05

local DigController = {}

local requestBite: RemoteEvent
local marker: Part
local readyAt = 0
local buffer = BiteBuffer.new()
local currentPlot: Model? = nil
local currentTarget: Vector3? = nil

-- Returns the bite target, plus where the ground was hit and its normal for the marker.
local function findTarget(plot: Model): (Vector3?, Vector3, Vector3)
	local volume = PlotFinder.GetVolume(plot)
	if not volume then
		return nil, Vector3.zero, Vector3.yAxis
	end
	local pixel = InputController.GetAimPosition()
	local ray = Workspace.CurrentCamera:ViewportPointToRay(pixel.X, pixel.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain, plot }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, params)
	if not hit then
		return nil, Vector3.zero, Vector3.yAxis
	end

	local half = volume.Size / 2
	local clamped = hit.Position:Max(volume.Position - half + EDGE_INSET):Min(volume.Position + half - EDGE_INSET)
	if (clamped - hit.Position).Magnitude > FeelConfig.Input.AIM_SNAP then
		return nil, Vector3.zero, Vector3.yAxis
	end
	return clamped, hit.Position, hit.Normal
end

local function bite(plot: Model, target: Vector3)
	readyAt = os.clock() + DigConfig.BITE_COOLDOWN
	buffer.Clear()
	local volume = PlotFinder.GetVolume(plot)
	if volume then
		local half = volume.Size / 2
		CarveLatency.Begin(target, volume.Position - half, volume.Position + half)
	end
	-- Sent now, and the swing lands when the hole is expected back.
	requestBite:FireServer(target)
	ArmController.Swing(plot, target, CarveLatency.GetImpactDelay(), function()
		FeedbackController.PlayImpact(target, true)
		CameraController.Kick()
	end)
end

local function canBite(plot: Model): boolean
	return os.clock() >= readyAt and not buffer.IsBlocked() and not plot:GetAttribute("Refilling")
end

local function onBitePressed()
	local plot, target = currentPlot, currentTarget
	if not plot or not target then
		return
	end
	if canBite(plot) then
		bite(plot, target)
	else
		buffer.Press(readyAt - os.clock(), FeelConfig.Input.BITE_BUFFER)
	end
end

local function updateMarker(isVisible: boolean, position: Vector3, normal: Vector3, isReady: boolean)
	if not isVisible then
		marker.Transparency = 1
		return
	end
	marker.Transparency = MARKER.TRANSPARENCY
	marker.Color = if isReady then MARKER.READY_COLOR else MARKER.WAITING_COLOR
	-- A cylinder's flat faces point along X, so aim X along the surface normal.
	local tangent = if math.abs(normal.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
	marker.CFrame = CFrame.lookAlong(position + normal * MARKER_LIFT, normal, tangent) * CFrame.Angles(0, math.pi / 2, 0)
end

local function update()
	CarveLatency.Step()
	local plot = PlotFinder.GetMine()
	currentPlot = plot
	if not plot then
		currentTarget = nil
		buffer.Clear()
		updateMarker(false, Vector3.zero, Vector3.yAxis, false)
		return
	end

	local target, surface, normal = findTarget(plot)
	currentTarget = target
	-- During a hazard the arm waits over the hazard instead.
	if target and not buffer.IsBlocked() then
		ArmController.SetAim(plot, target)
	end
	if plot:GetAttribute("Refilling") then
		buffer.Clear()
	end
	local isReady = canBite(plot)
	if buffer.HasBite() and isReady and target then
		bite(plot, target)
		isReady = false
	end
	-- Drawn on the visible surface, which bulges a little above the dig volume.
	updateMarker(target ~= nil, surface, normal, isReady)
end

local function onBiteResult(result: Types.BiteResult)
	-- Your own swing already played when you clicked.
	if result.userId == Players.LocalPlayer.UserId then
		return
	end
	local plot = PlotFinder.GetByOwner(result.userId)
	if plot then
		ArmController.SetAim(plot, result.position)
		ArmController.Swing(plot, result.position, FeelConfig.Sync.MIN_IMPACT_DELAY, function()
			FeedbackController.PlayImpact(result.position, false)
		end)
	end
end

local function onRejected(request: string, reason: Types.RejectReason)
	if request == "RequestBite" then
		CarveLatency.Cancel()
	end
	-- The server spent no cooldown on these, so do not make the player wait either.
	if request == "RequestBite" and reason ~= "Cooldown" then
		readyAt = 0
	end
end

-- Stops digging during a hazard, and drops any click still waiting on the cooldown.
function DigController.SetBlocked(isBlocked: boolean)
	buffer.SetBlocked(isBlocked)
end

function DigController.Init()
	requestBite = Net.Get("RequestBite")

	marker = Instance.new("Part")
	marker.Name = "AimMarker"
	marker.Shape = Enum.PartType.Cylinder
	marker.Size = Vector3.new(0.2, DigConfig.BITE_RADIUS * 2, DigConfig.BITE_RADIUS * 2)
	marker.Material = Enum.Material.Neon
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.CastShadow = false
	marker.Transparency = 1
	marker.Parent = Workspace
end

function DigController.Start()
	InputController.OnBite(onBitePressed)
	Net.Get("BiteResult").OnClientEvent:Connect(onBiteResult)
	Net.Get("Rejected").OnClientEvent:Connect(onRejected)
	-- After the camera moves, so the aim ray matches what is on screen.
	RunService:BindToRenderStep("DigAim", Enum.RenderPriority.Camera.Value + 2, update)
end

return DigController
