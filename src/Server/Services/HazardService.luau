--!strict
-- Wakes hazards, judges parries, and owns hull and combo until ShiftService exists (milestone 3).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local HazardConfig = require(ReplicatedStorage.Shared.Config.HazardConfig)
local ParryLogic = require(ReplicatedStorage.Shared.Logic.ParryLogic)
local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)
local RateLimiter = require(ServerScriptService.Server.RateLimiter)
local PitService = require(script.Parent.PitService)

type Hazard = {
	id: string,
	kind: Types.HazardKind,
	position: Vector3,
	impactAt: number,
	attemptUsed: boolean,
}

type Operator = {
	hull: number,
	combo: number,
	freeBites: number, -- since the last hazard
	hazard: Hazard?,
}

local KINDS: { Types.HazardKind } = { "Boulder", "GasPocket" }

local operators: { [Player]: Operator } = {}
local random = Random.new()
local limiter = RateLimiter.new(HazardConfig.REQUEST_RATE, HazardConfig.REQUEST_BURST)
local tellRemote: RemoteEvent
local resultRemote: RemoteEvent
local stateRemote: RemoteEvent
local rejectedRemote: RemoteEvent

local HazardService = {}

local function sendState(player: Player, operator: Operator)
	local state: Types.ShiftState = {
		hull = operator.hull,
		maxHull = HazardConfig.HULL_MAX,
		combo = operator.combo,
	}
	stateRemote:FireClient(player, state)
end

local function resolve(player: Player, hazard: Hazard, result: Types.ParryResult)
	local operator = operators[player]
	-- The timers below can outlive the hazard or the player.
	if not operator or operator.hazard ~= hazard then
		return
	end
	operator.hazard = nil
	local hull, combo, damage =
		ParryLogic.ApplyResult(result, operator.hull, operator.combo, HazardConfig.Hazards[hazard.kind].DAMAGE)
	operator.hull = hull
	operator.combo = combo

	local message: Types.HazardResult = {
		hazardId = hazard.id,
		result = result,
		damage = damage,
		combo = combo,
		hull = hull,
	}
	resultRemote:FireClient(player, message)

	-- Digging resumes before the free hole, so a hole that clears the pit can start the refill.
	PitService.SetHazardActive(player, false)
	if result == "Perfect" then
		PitService.CarveFreeHole(player, hazard.position)
	end

	if hull <= 0 then
		task.delay(HazardConfig.HULL_REFILL_DELAY, function()
			if operators[player] == operator then
				operator.hull = HazardConfig.HULL_MAX
				operator.combo = 0
				sendState(player, operator)
			end
		end)
	end
end

local function wake(player: Player, operator: Operator, bite: Vector3)
	local position = PitService.FindHazardSpot(player, bite, random:NextNumber(0, 2 * math.pi))
	if not position then
		return
	end
	local kind = KINDS[random:NextInteger(1, #KINDS)]
	local windup = HazardConfig.Hazards[kind].WINDUP
	local hazard: Hazard = {
		id = HttpService:GenerateGUID(false),
		kind = kind,
		position = position,
		impactAt = Workspace:GetServerTimeNow() + windup,
		attemptUsed = false,
	}
	operator.hazard = hazard
	operator.freeBites = 0
	PitService.SetHazardActive(player, true)

	local tell: Types.HazardTell = {
		hazardId = hazard.id,
		kind = kind,
		position = position,
		impactAt = hazard.impactAt,
	}
	tellRemote:FireClient(player, tell)

	-- With no press by now, none can still arrive in time to count.
	task.delay(windup + HazardConfig.Windows.GOOD + HazardConfig.MAX_AGE, resolve, player, hazard, "Miss")
end

local function onBiteAccepted(player: Player, position: Vector3, isRefillPending: boolean)
	local operator = operators[player]
	if not operator then
		return
	end
	if
		ParryLogic.ShouldWake(
			operator.freeBites,
			HazardConfig.MIN_FREE_BITES,
			isRefillPending,
			random:NextNumber(),
			HazardConfig.WAKE_CHANCE
		)
	then
		wake(player, operator, position)
	else
		operator.freeBites += 1
	end
end

-- Returns why the request was ignored. Ignored requests leave the attempt unused.
local function tryParry(player: Player, hazardId: unknown, pressedAt: unknown): Types.ParryRejectReason?
	local operator = operators[player]
	local hazard = operator and operator.hazard
	local now = Workspace:GetServerTimeNow()
	local reason =
		ParryLogic.CheckAttempt(hazard, hazardId, pressedAt, now, HazardConfig.MAX_FUTURE, HazardConfig.MAX_AGE)
	if reason or not hazard then
		return reason or "WrongHazard"
	end

	hazard.attemptUsed = true
	local offset = (pressedAt :: number) - hazard.impactAt
	local result = ParryLogic.Judge(offset, HazardConfig.Windows)
	if ParryLogic.IsTooEarly(offset, HazardConfig.Windows) then
		-- The hazard has not hit yet, so the damage waits for it.
		task.delay(math.max(0, hazard.impactAt - now), resolve, player, hazard, result)
	else
		resolve(player, hazard, result)
	end
	return nil
end

local function addPlayer(player: Player)
	if operators[player] then
		return
	end
	local operator: Operator = { hull = HazardConfig.HULL_MAX, combo = 0, freeBites = 0, hazard = nil }
	operators[player] = operator
	sendState(player, operator)
end

function HazardService.Init()
	tellRemote = Net.Get("HazardTell")
	resultRemote = Net.Get("HazardResult")
	stateRemote = Net.Get("ShiftState")
	rejectedRemote = Net.Get("Rejected")
	PitService.OnBiteAccepted(onBiteAccepted)
end

function HazardService.Start()
	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(function(player)
		operators[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end

	Net.Get("RequestParry").OnServerEvent:Connect(function(player: Player, hazardId: unknown, pressedAt: unknown)
		-- No reply when rate limited, so spam cannot make the server send traffic.
		if not limiter.Allow(player) then
			return
		end
		local reason = tryParry(player, hazardId, pressedAt)
		if reason then
			rejectedRemote:FireClient(player, "RequestParry", reason)
		end
	end)
end

return HazardService
