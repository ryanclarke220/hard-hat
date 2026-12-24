--!strict
-- Poses every digger arm on this client. Purely visual, so nothing here is sent anywhere.
-- A rig needs Boom, Stick and Bucket parts (long axis Z) and a Shoulder attachment.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FeelConfig = require(ReplicatedStorage.Shared.Config.FeelConfig)
local ArmIk = require(ReplicatedStorage.Shared.Logic.ArmIk)
local PlotFinder = require(script.Parent.Parent.PlotFinder)

local ARM = FeelConfig.Arm

type Swing = {
	target: Vector3,
	startTip: Vector3,
	startedAt: number,
	impactTime: number, -- seconds from the click to the bucket landing
	holdTime: number, -- seconds frozen at the start, for a parry's hit-stop
	landed: boolean,
	onImpact: () -> (),
}

type Arm = {
	plot: Model,
	shoulder: Attachment,
	boom: BasePart,
	stick: BasePart,
	bucket: BasePart,
	tip: Vector3, -- where the bucket teeth are
	aim: Vector3,
	swing: Swing?,
}

local arms: { [Instance]: Arm } = {}

local ArmController = {}

local function smooth(alpha: number): number
	return alpha * alpha * (3 - 2 * alpha)
end

local function lerp(from: number, to: number, alpha: number): number
	return from + (to - from) * alpha
end

-- Where the teeth are, and how far the bucket has curled, at this point of a swing.
local function sampleSwing(arm: Arm, swing: Swing, time: number): (Vector3, number)
	local windupTime = swing.impactTime - ARM.SLAM_TIME
	local scoopEnd = swing.impactTime + ARM.SCOOP_TIME
	local top = swing.target + Vector3.yAxis * ARM.WINDUP_HEIGHT
	local bottom = swing.target - Vector3.yAxis * ARM.DIG_DEPTH
	if time < windupTime then
		-- Fastest at the start, so the arm visibly reacts on the frame of the click.
		local alpha = 1 - (1 - time / windupTime) ^ 3
		return swing.startTip:Lerp(top, alpha), lerp(ARM.BUCKET_IDLE_ANGLE, ARM.BUCKET_SLAM_ANGLE, alpha)
	end
	if time < swing.impactTime then
		-- Squared, so the bucket is fastest at the moment it lands.
		local alpha = ((time - windupTime) / ARM.SLAM_TIME) ^ 2
		return top:Lerp(bottom, alpha), ARM.BUCKET_SLAM_ANGLE
	end

	local toRig = (arm.shoulder.WorldPosition - swing.target) * Vector3.new(1, 0, 1)
	local pull = if toRig.Magnitude > ARM.SCOOP_PULL then toRig.Unit * ARM.SCOOP_PULL else Vector3.zero
	local scooped = bottom + pull
	if time < scoopEnd then
		local alpha = smooth((time - swing.impactTime) / ARM.SCOOP_TIME)
		return bottom:Lerp(scooped, alpha), lerp(ARM.BUCKET_SLAM_ANGLE, ARM.BUCKET_CURL_ANGLE, alpha)
	end
	local alpha = smooth(math.min(1, (time - scoopEnd) / ARM.RECOVER_TIME))
	local hover = arm.aim + Vector3.yAxis * ARM.HOVER_HEIGHT
	return scooped:Lerp(hover, alpha), lerp(ARM.BUCKET_CURL_ANGLE, ARM.BUCKET_IDLE_ANGLE, alpha)
end

local function placeBetween(part: BasePart, from: Vector3, to: Vector3)
	part.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
end

local function pose(arm: Arm, bucketAngle: number)
	local shoulder = arm.shoulder.WorldPosition
	-- The wrist sits above the teeth by the length of the bucket.
	local wristGoal = arm.tip + Vector3.yAxis * arm.bucket.Size.Y
	local elbow, wrist = ArmIk.Solve(shoulder, wristGoal, arm.boom.Size.Z, arm.stick.Size.Z)
	placeBetween(arm.boom, shoulder, elbow)
	placeBetween(arm.stick, elbow, wrist)

	local forward = (wrist - shoulder) * Vector3.new(1, 0, 1)
	local facing = if forward.Magnitude > 0.01 then forward.Unit else -Vector3.zAxis
	arm.bucket.CFrame = CFrame.lookAlong(wrist, facing)
		* CFrame.Angles(-math.rad(bucketAngle), 0, 0)
		* CFrame.new(0, -arm.bucket.Size.Y / 2, 0)
end

local function updateArm(arm: Arm, deltaTime: number)
	local bucketAngle = ARM.BUCKET_IDLE_ANGLE
	local swing = arm.swing
	if swing then
		-- Clock time, not summed frame times, so a low frame rate cannot land it early.
		local elapsed = math.max(0, os.clock() - swing.startedAt - swing.holdTime)
		arm.tip, bucketAngle = sampleSwing(arm, swing, elapsed)
		if not swing.landed and elapsed >= swing.impactTime then
			swing.landed = true
			swing.onImpact()
		end
		if elapsed >= swing.impactTime + ARM.SCOOP_TIME + ARM.RECOVER_TIME then
			arm.swing = nil
		end
	else
		local hover = arm.aim + Vector3.yAxis * ARM.HOVER_HEIGHT
		-- Exponential decay follows at the same speed on any frame rate.
		arm.tip = arm.tip:Lerp(hover, 1 - math.exp(-ARM.FOLLOW_SPEED * deltaTime))
	end
	pose(arm, bucketAngle)
end

local function addRig(rig: Instance)
	-- Parts can arrive after the model does, so wait for each one.
	local shoulder = rig:WaitForChild("Base"):WaitForChild("Shoulder") :: Attachment
	local boom = rig:WaitForChild("Boom") :: BasePart
	local stick = rig:WaitForChild("Stick") :: BasePart
	local bucket = rig:WaitForChild("Bucket") :: BasePart
	local plot = rig:FindFirstAncestorOfClass("Model")
	if not plot or not CollectionService:HasTag(rig, "DiggerRig") then
		return
	end
	local volume = PlotFinder.GetVolume(plot)
	local rest = if volume
		then volume.Position + Vector3.yAxis * (volume.Size.Y / 2)
		else shoulder.WorldPosition - Vector3.zAxis * boom.Size.Z
	arms[rig] = {
		plot = plot,
		shoulder = shoulder,
		boom = boom,
		stick = stick,
		bucket = bucket,
		tip = rest,
		aim = rest,
		swing = nil,
	}
end

local function getArm(plot: Model): Arm?
	for _, arm in arms do
		if arm.plot == plot then
			return arm
		end
	end
	return nil
end

function ArmController.Init() end

function ArmController.Start()
	CollectionService:GetInstanceAddedSignal("DiggerRig"):Connect(addRig)
	CollectionService:GetInstanceRemovedSignal("DiggerRig"):Connect(function(rig)
		arms[rig] = nil
	end)
	for _, rig in CollectionService:GetTagged("DiggerRig") do
		task.spawn(addRig, rig)
	end
	RunService:BindToRenderStep("DiggerArms", Enum.RenderPriority.Last.Value, function(deltaTime)
		for _, arm in arms do
			updateArm(arm, deltaTime)
		end
	end)
end

function ArmController.SetAim(plot: Model, position: Vector3)
	local arm = getArm(plot)
	if arm then
		arm.aim = position
	end
end

-- onImpact runs on the frame the bucket lands, or at once if there is no arm to show.
function ArmController.Swing(plot: Model, target: Vector3, impactTime: number, onImpact: () -> ())
	local arm = getArm(plot)
	if not arm then
		onImpact()
		return
	end
	arm.swing = {
		target = target,
		startTip = arm.tip,
		startedAt = os.clock(),
		impactTime = math.max(impactTime, FeelConfig.Sync.MIN_IMPACT_DELAY),
		holdTime = 0,
		landed = false,
		onImpact = onImpact,
	}
end

-- A parry: the bucket is already there on this frame, holds, then follows through.
function ArmController.Strike(plot: Model, target: Vector3, holdTime: number)
	local arm = getArm(plot)
	if arm then
		arm.swing = {
			target = target + Vector3.yAxis * ARM.DIG_DEPTH, -- hit the target, do not dig below it
			startTip = arm.tip,
			startedAt = os.clock(),
			impactTime = 0,
			holdTime = holdTime,
			landed = true,
			onImpact = function() end,
		}
	end
end

function ArmController.GetShoulderPosition(plot: Model): Vector3?
	local arm = getArm(plot)
	return arm and arm.shoulder.WorldPosition
end

return ArmController
