--!strict
-- Owns the pits: who has which plot, filling the ground, and carving bites.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local DigConfig = require(ReplicatedStorage.Shared.Config.DigConfig)
local HazardConfig = require(ReplicatedStorage.Shared.Config.HazardConfig)
local DigMath = require(ReplicatedStorage.Shared.Logic.DigMath)
local ParryLogic = require(ReplicatedStorage.Shared.Logic.ParryLogic)
local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)
local RateLimiter = require(ServerScriptService.Server.RateLimiter)

local PLOT_TAG = "PitPlot"
local VOLUME_TAG = "DigVolume"
local SEAT_TAG = "OperatorSeat"

-- A new character is still being placed in the world, so the first Sit can be undone.
local SEAT_ATTEMPTS = 20
local SEAT_RETRY_DELAY = 0.1

type Plot = {
	model: Model,
	seat: Seat,
	boxMin: Vector3,
	boxMax: Vector3,
	owner: Player?,
	removedVolume: number,
	readyAt: number,
	refilling: boolean, -- cleared, and waiting to be filled
	refillDue: boolean, -- the wait is over
	hazardActive: boolean,
}

-- isRefillPending is true when the bite cleared the pit.
export type BiteListener = (player: Player, position: Vector3, isRefillPending: boolean) -> ()

local plots: { [Model]: Plot } = {}
local limiter = RateLimiter.new(DigConfig.REQUEST_RATE, DigConfig.REQUEST_BURST)
local biteResultRemote: RemoteEvent
local rejectedRemote: RemoteEvent
local biteListener: BiteListener? = nil

local PitService = {}

local function findTagged(model: Model, tag: string): Instance?
	for _, descendant in model:GetDescendants() do
		if CollectionService:HasTag(descendant, tag) then
			return descendant
		end
	end
	return nil
end

local function getPlotOf(player: Player): Plot?
	for _, plot in plots do
		if plot.owner == player then
			return plot
		end
	end
	return nil
end

local function fill(plot: Plot, material: Enum.Material)
	local size = plot.boxMax - plot.boxMin
	Workspace.Terrain:FillBlock(CFrame.new(plot.boxMin + size / 2), size, material)
end

local function refill(plot: Plot)
	fill(plot, DigConfig.PIT_MATERIAL)
	plot.removedVolume = 0
	plot.refilling = false
	plot.refillDue = false
	plot.model:SetAttribute("Refilling", false)
end

local function refillIfAllowed(plot: Plot)
	if plots[plot.model] == plot and ParryLogic.CanRefill(plot.refillDue, plot.hazardActive) then
		refill(plot)
	end
end

local function seatPlayer(plot: Plot, player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	-- Jumping is how a player leaves a seat, so removing it keeps them at the rig.
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 0

	for _ = 1, SEAT_ATTEMPTS do
		if plot.owner ~= player or player.Character ~= character or humanoid.Health <= 0 then
			return
		end
		if plot.seat.Occupant ~= humanoid then
			plot.seat:Sit(humanoid)
		end
		task.wait(SEAT_RETRY_DELAY)
	end
end

local function claimFreePlot(player: Player)
	if getPlotOf(player) then
		return
	end
	for _, plot in plots do
		if not plot.owner then
			plot.owner = player
			plot.readyAt = 0
			plot.model:SetAttribute("OwnerUserId", player.UserId)
			local character = player.Character
			if character then
				task.spawn(seatPlayer, plot, player, character)
			end
			return
		end
	end
end

local function assignWaitingPlayers()
	for _, player in Players:GetPlayers() do
		claimFreePlot(player)
	end
end

local function addPlot(instance: Instance)
	if not instance:IsA("Model") or not instance:IsDescendantOf(Workspace) or plots[instance] then
		return
	end
	local volume = findTagged(instance, VOLUME_TAG)
	local seat = findTagged(instance, SEAT_TAG)
	if not (volume and volume:IsA("BasePart") and seat and seat:IsA("Seat")) then
		warn(`{instance:GetFullName()} needs a {VOLUME_TAG} part and an {SEAT_TAG} seat`)
		return
	end

	local half = volume.Size / 2
	local plot: Plot = {
		model = instance,
		seat = seat,
		boxMin = volume.Position - half,
		boxMax = volume.Position + half,
		owner = nil,
		removedVolume = 0,
		readyAt = 0,
		refilling = false,
		refillDue = false,
		hazardActive = false,
	}
	plots[instance] = plot
	refill(plot)
	assignWaitingPlayers()
end

local function removePlot(instance: Instance)
	local plot = plots[instance :: Model]
	if plot then
		plots[instance :: Model] = nil
		fill(plot, Enum.Material.Air)
	end
end

local function readOccupancies(low: Vector3, high: Vector3): DigMath.VoxelGrid
	local _, occupancies = Workspace.Terrain:ReadVoxels(Region3.new(low, high), DigMath.VOXEL)
	return occupancies :: any
end

-- Carves a hole, tells everyone, and schedules the refill if it clears the pit.
-- Returns false, changing nothing, if a normal bite would remove too little.
local function carve(plot: Plot, player: Player, position: Vector3, source: Types.HoleSource): boolean
	local radius = DigConfig.BITE_RADIUS
	local low, high = DigMath.VoxelBounds(position, radius, plot.boxMin, plot.boxMax)
	local before = readOccupancies(low, high)
	local predicted = DigMath.PredictRemovedVolume(before, low, position, radius)
	if not DigMath.CanCarve(source ~= "Bite", predicted, DigConfig.MIN_REMOVED_VOLUME) then
		return false
	end

	Workspace.Terrain:FillBall(position, radius, Enum.Material.Air)
	local after = readOccupancies(low, high)
	plot.removedVolume += DigMath.SolidVolume(before) - DigMath.SolidVolume(after)

	local result: Types.BiteResult = {
		userId = player.UserId,
		source = source,
		position = position,
		radius = radius,
	}
	biteResultRemote:FireAllClients(result)

	local size = plot.boxMax - plot.boxMin
	if not plot.refilling and plot.removedVolume >= size.X * size.Y * size.Z * DigConfig.CLEAR_FRACTION then
		plot.refilling = true
		plot.model:SetAttribute("Refilling", true)
		task.delay(DigConfig.REFILL_DELAY, function()
			-- Someone leaving can refill the pit first, which settles this one.
			if plot.refilling then
				plot.refillDue = true
				refillIfAllowed(plot)
			end
		end)
	end
	return true
end

-- Carves one bite, or returns why it was refused. A refused bite changes nothing.
local function tryBite(player: Player, target: unknown): Types.RejectReason?
	if typeof(target) ~= "Vector3" or not DigMath.IsFiniteVector(target) then
		return "BadArguments"
	end
	local plot = getPlotOf(player)
	if not plot then
		return "NoPlot"
	end
	if plot.refilling then
		return "Refilling"
	end
	if plot.hazardActive then
		return "HazardActive"
	end
	local now = os.clock()
	if not DigMath.IsCooldownOver(now, plot.readyAt, DigConfig.COOLDOWN_TOLERANCE) then
		return "Cooldown"
	end
	if not DigMath.IsInsideBox(target, plot.boxMin, plot.boxMax) then
		return "OutsidePit"
	end

	if not carve(plot, player, target, "Bite") then
		return "NotEnoughGround"
	end
	plot.readyAt = DigMath.NextReadyAt(now, plot.readyAt, DigConfig.BITE_COOLDOWN)

	if biteListener then
		biteListener(player, target, plot.refilling)
	end
	return nil
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		local plot = getPlotOf(player)
		if plot then
			seatPlayer(plot, player, character)
		end
	end)
	claimFreePlot(player)
end

local function onPlayerRemoving(player: Player)
	local plot = getPlotOf(player)
	if not plot then
		return
	end
	plot.owner = nil
	plot.hazardActive = false
	plot.model:SetAttribute("OwnerUserId", nil)
	if not plot.refilling then
		refill(plot)
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			claimFreePlot(other)
		end
	end
end

-- HazardService requires this module, so it hooks in here instead of being required back.
function PitService.OnBiteAccepted(listener: BiteListener)
	biteListener = listener
end

-- Blocks digging and refilling while a hazard is active.
function PitService.SetHazardActive(player: Player, isActive: boolean)
	local plot = getPlotOf(player)
	if plot then
		plot.hazardActive = isActive
		refillIfAllowed(plot)
	end
end

-- Where a hazard woken by this bite should appear, or nil if the player has no pit.
function PitService.FindHazardSpot(player: Player, bite: Vector3, startAngle: number): Vector3?
	local plot = getPlotOf(player)
	if not plot then
		return nil
	end
	return DigMath.FindHazardSpot(
		readOccupancies(plot.boxMin, plot.boxMax),
		plot.boxMin,
		plot.boxMax,
		bite,
		DigConfig.BITE_RADIUS,
		DigConfig.MIN_REMOVED_VOLUME,
		HazardConfig.Spot,
		startAngle
	)
end

-- A Perfect parry's reward. Counts towards clearing the pit but costs no cooldown.
function PitService.CarveFreeHole(player: Player, position: Vector3)
	local plot = getPlotOf(player)
	if plot then
		carve(plot, player, position, "Parry")
	end
end

function PitService.Init()
	biteResultRemote = Net.Get("BiteResult")
	rejectedRemote = Net.Get("Rejected")
end

function PitService.Start()
	CollectionService:GetInstanceAddedSignal(PLOT_TAG):Connect(addPlot)
	CollectionService:GetInstanceRemovedSignal(PLOT_TAG):Connect(removePlot)
	for _, instance in CollectionService:GetTagged(PLOT_TAG) do
		addPlot(instance)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	Net.Get("RequestBite").OnServerEvent:Connect(function(player: Player, target: unknown)
		-- No reply when rate limited, so spam cannot make the server send traffic.
		if not limiter.Allow(player) then
			return
		end
		local reason = tryBite(player, target)
		if reason then
			rejectedRemote:FireClient(player, "RequestBite", reason)
		end
	end)
end

return PitService
