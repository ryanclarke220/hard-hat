--!strict
-- Shows hazards and handles the parry button. Plays the likely result at once;
-- hull and combo only ever come from the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FeelConfig = require(ReplicatedStorage.Shared.Config.FeelConfig)
local HazardConfig = require(ReplicatedStorage.Shared.Config.HazardConfig)
local ParryLogic = require(ReplicatedStorage.Shared.Logic.ParryLogic)
local TimingStats = require(ReplicatedStorage.Shared.Logic.TimingStats)
local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)
local HazardVisual = require(script.Parent.Parent.HazardVisual)
local PlotFinder = require(script.Parent.Parent.PlotFinder)
local ArmController = require(script.Parent.ArmController)
local CameraController = require(script.Parent.CameraController)
local DigController = require(script.Parent.DigController)
local FeedbackController = require(script.Parent.FeedbackController)
local InputController = require(script.Parent.InputController)
local UiController = require(script.Parent.UiController)

local PARRY = FeelConfig.Parry
local HUD = FeelConfig.Hud
local WINDOWS = HazardConfig.Windows
-- Plays from the moment a hazard wakes until its outcome.
local WAKE_SOUNDS: { [Types.HazardKind]: FeedbackController.ParrySound } = { Boulder = "Rumble", GasPocket = "Hiss" }

type Active = {
	tell: Types.HazardTell,
	plot: Model?,
	visual: HazardVisual.HazardVisual?, -- nil once the outcome has played
	offset: number?, -- pressedAt - impactAt, once pressed
	predicted: Types.ParryResult?,
}

local HazardController = {}

local requestParry: RemoteEvent
local active: Active? = nil
local combo = 0
local stats: { [Types.HazardKind]: TimingStats.TimingStats } = {}

local function toMilliseconds(seconds: number): number
	return math.round(seconds * 1000)
end

local function showStats(kind: Types.HazardKind, offset: number)
	local kindStats = stats[kind] or TimingStats.new()
	stats[kind] = kindStats
	TimingStats.Add(kindStats, offset)

	local lines = {}
	for name, entry in stats do
		local average, spread = toMilliseconds(entry.mean), toMilliseconds(TimingStats.Spread(entry))
		table.insert(lines, `{FeelConfig[name].NAME}: average {average} ms, spread {spread} ms, {entry.count} presses`)
	end
	table.sort(lines)
	UiController.ShowStats(table.concat(lines, "\n"))
end

-- Ends the visual and returns where it was, or nil if the outcome already played.
local function takeVisual(hazard: Active): (HazardVisual.HazardVisual?, Vector3)
	local visual = hazard.visual
	hazard.visual = nil
	FeedbackController.StopSound(WAKE_SOUNDS[hazard.tell.kind])
	-- Its long tail would otherwise run into the next hazard.
	FeedbackController.StopSound("FakePulse")
	return visual, if visual then visual.GetPosition() else hazard.tell.position
end

local function playPerfect(hazard: Active)
	local visual, position = takeVisual(hazard)
	if not visual then
		return
	end
	local pitch = math.min(PARRY.MAX_PITCH, 1 + combo * PARRY.PITCH_PER_COMBO)
	FeedbackController.PlaySound("Perfect", pitch)
	UiController.ShowResult("PERFECT", HUD.PERFECT_COLOR)
	visual.Highlight()
	if hazard.plot then
		ArmController.Strike(hazard.plot, position, PARRY.FREEZE)
	end
	-- Everything holds still for a moment, then breaks.
	task.delay(PARRY.FREEZE, function()
		visual.Destroy()
		FeedbackController.BreakHazard(hazard.tell.kind, position, PARRY.PERFECT_CHUNKS)
		CameraController.Kick(PARRY.PERFECT_KICK)
	end)
end

local function playGood(hazard: Active)
	local visual, position = takeVisual(hazard)
	if not visual then
		return
	end
	FeedbackController.PlaySound("Good")
	UiController.ShowResult("Good", HUD.GOOD_COLOR)
	if hazard.plot then
		ArmController.Strike(hazard.plot, position, 0)
	end
	visual.Destroy()
	FeedbackController.BreakHazard(hazard.tell.kind, position, PARRY.GOOD_CHUNKS)
	CameraController.Kick(PARRY.GOOD_KICK)
end

-- The hit itself. Any text is shown by whoever knows why it was missed.
local function playHit(hazard: Active)
	local visual, position = takeVisual(hazard)
	if visual then
		visual.Destroy()
		FeedbackController.BreakHazard(hazard.tell.kind, position, PARRY.MISS_CHUNKS)
	end
	FeedbackController.PlaySound("Miss")
	CameraController.Kick(PARRY.MISS_KICK)
	UiController.FlashMissEdge()
end

local function onParryPressed()
	-- Read first, so nothing below can make the press look later than it was.
	local pressedAt = Workspace:GetServerTimeNow()
	local hazard = active
	if not hazard or hazard.predicted then
		return
	end
	local offset = pressedAt - hazard.tell.impactAt
	local result = ParryLogic.Judge(offset, WINDOWS)
	hazard.offset = offset
	hazard.predicted = result
	requestParry:FireServer(hazard.tell.hazardId, pressedAt)

	local milliseconds = toMilliseconds(offset)
	UiController.ShowTiming(if milliseconds < 0 then `{milliseconds} ms early` else `+{milliseconds} ms late`)
	if result == "Perfect" then
		playPerfect(hazard)
	elseif result == "Good" then
		playGood(hazard)
	elseif ParryLogic.IsTooEarly(offset, WINDOWS) then
		-- The hazard keeps coming, and update() lands it on time.
		UiController.ShowResult("Too early", HUD.MISS_COLOR)
	else
		UiController.ShowResult("Too late", HUD.MISS_COLOR)
		if hazard.visual then
			playHit(hazard)
		end
	end
end

local function update()
	local hazard = active
	local visual = hazard and hazard.visual
	if not hazard or not visual then
		return
	end
	local timeLeft = hazard.tell.impactAt - Workspace:GetServerTimeNow()
	local cue = visual.Update(timeLeft)
	if cue then
		FeedbackController.PlaySound(cue)
	end

	if hazard.predicted == "Miss" then
		if timeLeft <= 0 then
			playHit(hazard)
		end
	elseif timeLeft < -WINDOWS.GOOD then
		UiController.ShowResult("Missed", HUD.MISS_COLOR)
		playHit(hazard)
	end
end

local function onTell(tell: Types.HazardTell)
	local plot = PlotFinder.GetMine()
	local rigPosition = plot and ArmController.GetShoulderPosition(plot)
	DigController.SetBlocked(true)
	-- Left up, the last press would look like it belonged to this hazard.
	UiController.ShowTiming("")
	active = {
		tell = tell,
		plot = plot,
		visual = HazardVisual.new(tell.kind, tell.position, rigPosition or tell.position),
		offset = nil,
		predicted = nil,
	}
	if plot then
		ArmController.SetAim(plot, tell.position)
	end
	FeedbackController.PlaySound(WAKE_SOUNDS[tell.kind])
end

local function onResult(message: Types.HazardResult)
	combo = message.combo
	UiController.SetHull(message.hull, HazardConfig.HULL_MAX)
	UiController.SetCombo(message.combo)

	local hazard = active
	if not hazard or hazard.tell.hazardId ~= message.hazardId then
		return
	end
	active = nil
	DigController.SetBlocked(false)
	if hazard.offset then
		showStats(hazard.tell.kind, hazard.offset)
	end

	local wasPredicted = hazard.predicted == message.result
	if message.result == "Miss" then
		local promisedParry = hazard.predicted ~= nil and not wasPredicted
		if promisedParry then
			-- The press reached the server too late to count.
			UiController.ShowResult("Missed", HUD.MISS_COLOR)
		end
		if hazard.visual or promisedParry then
			playHit(hazard)
		end
	elseif not wasPredicted then
		-- Unreachable while both sides share ParryLogic, but the server still wins.
		if message.result == "Perfect" then
			playPerfect(hazard)
		else
			playGood(hazard)
		end
	end
end

local function onRejected(request: string, _reason: Types.RejectReason)
	local hazard = active
	if request ~= "RequestParry" or not hazard then
		return
	end
	-- It never counted, so keep it out of the averages.
	hazard.offset = nil
	-- The server still has the attempt open. If the hazard is still coming, allow another press.
	if hazard.visual then
		hazard.predicted = nil
	end
end

function HazardController.Init()
	requestParry = Net.Get("RequestParry")
end

function HazardController.Start()
	InputController.OnParry(onParryPressed)
	Net.Get("HazardTell").OnClientEvent:Connect(onTell)
	Net.Get("HazardResult").OnClientEvent:Connect(onResult)
	Net.Get("Rejected").OnClientEvent:Connect(onRejected)
	Net.Get("ShiftState").OnClientEvent:Connect(function(state: Types.ShiftState)
		combo = state.combo
		UiController.SetHull(state.hull, state.maxHull)
		UiController.SetCombo(state.combo)
	end)
	RunService:BindToRenderStep("Hazards", Enum.RenderPriority.Camera.Value + 3, update)
end

return HazardController
