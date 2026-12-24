--!strict
-- Unit tests for Shared/Logic. In a fresh playtest, run on the server:
--   require(game.ServerScriptService.Server.Tests.RunTests)()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DigConfig = require(ReplicatedStorage.Shared.Config.DigConfig)
local FeelConfig = require(ReplicatedStorage.Shared.Config.FeelConfig)
local HazardConfig = require(ReplicatedStorage.Shared.Config.HazardConfig)
local ArmIk = require(ReplicatedStorage.Shared.Logic.ArmIk)
local BiteBuffer = require(ReplicatedStorage.Shared.Logic.BiteBuffer)
local DigMath = require(ReplicatedStorage.Shared.Logic.DigMath)
local ParryLogic = require(ReplicatedStorage.Shared.Logic.ParryLogic)
local TimingStats = require(ReplicatedStorage.Shared.Logic.TimingStats)

type Test = { name: string, run: () -> () }

local tests: { Test } = {}

local function test(name: string, run: () -> ())
	table.insert(tests, { name = name, run = run })
end

local function near(actual: number, expected: number, tolerance: number)
	if not (math.abs(actual - expected) <= tolerance) then
		error(`expected {expected} within {tolerance}, got {actual}`, 2)
	end
end

local function grid(sizeX: number, sizeY: number, sizeZ: number, value: number): DigMath.VoxelGrid
	local planes = {}
	for x = 1, sizeX do
		planes[x] = {}
		for y = 1, sizeY do
			planes[x][y] = table.create(sizeZ, value)
		end
	end
	return planes
end

local BOX_MIN = Vector3.new(-24, 4, -84)
local BOX_MAX = Vector3.new(24, 20, -36)

test("finite check accepts ordinary vectors", function()
	assert(DigMath.IsFiniteVector(Vector3.new(1, -2, 3.5)))
end)

test("finite check rejects NaN and infinity on every axis", function()
	for _, bad in { 0 / 0, math.huge, -math.huge } do
		assert(not DigMath.IsFiniteVector(Vector3.new(bad, 0, 0)))
		assert(not DigMath.IsFiniteVector(Vector3.new(0, bad, 0)))
		assert(not DigMath.IsFiniteVector(Vector3.new(0, 0, bad)))
	end
end)

test("box check includes the edges and rejects points outside", function()
	assert(DigMath.IsInsideBox(BOX_MIN, BOX_MIN, BOX_MAX))
	assert(DigMath.IsInsideBox(BOX_MAX, BOX_MIN, BOX_MAX))
	assert(not DigMath.IsInsideBox(BOX_MAX + Vector3.new(0, 0.1, 0), BOX_MIN, BOX_MAX))
	assert(not DigMath.IsInsideBox(BOX_MIN - Vector3.new(0.1, 0, 0), BOX_MIN, BOX_MAX))
end)

test("voxel bounds are on the grid and stay inside the pit", function()
	local low, high = DigMath.VoxelBounds(Vector3.new(23, 19, -37), 7, BOX_MIN, BOX_MAX)
	for _, corner in { low, high } do
		assert(corner / 4 == (corner / 4):Floor(), "off the grid")
		assert(DigMath.IsInsideBox(corner, BOX_MIN, BOX_MAX), "outside the pit")
	end
	assert(low.X <= 16 and low.Y <= 12 and low.Z <= -44, "misses part of the ball")
end)

test("solid volume is 64 cubic studs per full voxel", function()
	near(DigMath.SolidVolume(grid(2, 3, 4, 1)), 24 * 64, 1e-6)
	near(DigMath.SolidVolume(grid(2, 3, 4, 0.5)), 12 * 64, 1e-6)
end)

test("ball estimate is close to the true volume of a buried ball", function()
	local estimate = DigMath.PredictRemovedVolume(grid(6, 6, 6, 1), Vector3.zero, Vector3.one * 12, 7)
	local exact = 4 / 3 * math.pi * 7 ^ 3
	near(estimate, exact, exact * 0.15)
end)

test("ball estimate is zero in empty air", function()
	near(DigMath.PredictRemovedVolume(grid(6, 6, 6, 0), Vector3.zero, Vector3.one * 12, 7), 0, 0)
end)

test("a spot that is already dug out predicts nothing more to remove", function()
	local center, radius = Vector3.one * 12, 7
	local dug = grid(6, 6, 6, 1)
	for x = 1, 6 do
		for y = 1, 6 do
			for z = 1, 6 do
				local distance = ((Vector3.new(x, y, z) - Vector3.one * 0.5) * 4 - center).Magnitude
				dug[x][y][z] = math.clamp(0.5 + (distance - radius) / 4, 0, 1)
			end
		end
	end
	near(DigMath.PredictRemovedVolume(dug, Vector3.zero, center, radius), 0, 1e-3)
end)

test("cooldown allows only the tolerance early", function()
	assert(DigMath.IsCooldownOver(10, 10, 0.1))
	assert(DigMath.IsCooldownOver(9.95, 10, 0.1))
	assert(not DigMath.IsCooldownOver(9.85, 10, 0.1))
end)

test("arriving early every time does not dig faster overall", function()
	local readyAt = 0
	for _ = 1, 10 do
		readyAt = DigMath.NextReadyAt(math.max(0, readyAt - 0.1), readyAt, 1.2)
	end
	near(readyAt, 12, 1e-6)
end)

test("arm keeps its lengths and reaches a target in range", function()
	local shoulder, target = Vector3.new(0, 26, -26), Vector3.new(15, 18, -60)
	local elbow, wrist = ArmIk.Solve(shoulder, target, 34, 34)
	near((elbow - shoulder).Magnitude, 34, 1e-2)
	near((wrist - elbow).Magnitude, 34, 1e-2)
	near((wrist - target).Magnitude, 0, 1e-2)
	assert(elbow.Y > shoulder.Y, "elbow should bend up")
end)

test("arm stretches towards a target out of range", function()
	local _, wrist = ArmIk.Solve(Vector3.zero, Vector3.new(0, 0, -500), 34, 34)
	near((wrist - Vector3.new(0, 0, -68)).Magnitude, 0, 0.1)
end)

test("arm copes with a target at or directly below the shoulder", function()
	for _, target in { Vector3.zero, Vector3.new(0, -20, 0) } do
		local elbow, wrist = ArmIk.Solve(Vector3.zero, target, 34, 34)
		assert(DigMath.IsFiniteVector(elbow) and DigMath.IsFiniteVector(wrist))
	end
end)

local WINDOWS = HazardConfig.Windows

test("parry windows include their edges and are the same early and late", function()
	for _, side in { -1, 1 } do
		assert(ParryLogic.Judge(0, WINDOWS) == "Perfect")
		assert(ParryLogic.Judge(side * 0.08, WINDOWS) == "Perfect")
		assert(ParryLogic.Judge(side * 0.081, WINDOWS) == "Good")
		assert(ParryLogic.Judge(side * 0.18, WINDOWS) == "Good")
		assert(ParryLogic.Judge(side * 0.181, WINDOWS) == "Miss")
	end
end)

test("only a press before the Good window is too early", function()
	assert(ParryLogic.IsTooEarly(-0.181, WINDOWS))
	assert(not ParryLogic.IsTooEarly(-0.18, WINDOWS))
	assert(not ParryLogic.IsTooEarly(0.5, WINDOWS))
end)

local function check(active: ParryLogic.Attemptable?, id: unknown, pressedAt: unknown, now: number): string?
	return ParryLogic.CheckAttempt(active, id, pressedAt, now, HazardConfig.MAX_FUTURE, HazardConfig.MAX_AGE)
end

test("rejected presses do not use the attempt, so a valid one still counts", function()
	local hazard = { id = "a", impactAt = 100, attemptUsed = false }
	assert(check(hazard, "b", 100, 100) == "WrongHazard")
	assert(check(hazard, "a", 100.06, 100) == "FromFuture")
	assert(check(hazard, "a", 99.7, 100) == "TooOld")
	for _, bad in { 0 / 0, math.huge, -math.huge, "100", {}, false } :: { any } do
		assert(check(hazard, "a", bad, 100) == "BadArguments")
	end
	assert(check(hazard, nil, 100, 100) == "BadArguments")
	assert(check(hazard, 5, 100, 100) == "BadArguments")
	assert(not hazard.attemptUsed, "a rejected press used the attempt")
	assert(check(hazard, "a", 100, 100.1) == nil)
end)

test("a valid early press is accepted, judged a miss, and blocks a second press", function()
	local hazard = { id = "a", impactAt = 100, attemptUsed = false }
	assert(check(hazard, "a", 99.5, 99.55) == nil)
	assert(ParryLogic.Judge(99.5 - hazard.impactAt, WINDOWS) == "Miss")
	hazard.attemptUsed = true
	assert(check(hazard, "a", 100, 100) == "AttemptUsed")
end)

test("a press with no active hazard is rejected", function()
	assert(check(nil, "a", 100, 100) == "WrongHazard")
end)

test("hazards wait for the free bites, then follow the roll", function()
	assert(not ParryLogic.ShouldWake(2, 3, false, 0, 0.5))
	assert(ParryLogic.ShouldWake(3, 3, false, 0.49, 0.5))
	assert(not ParryLogic.ShouldWake(3, 3, false, 0.5, 0.5))
end)

test("no hazard wakes while a refill is pending", function()
	assert(not ParryLogic.ShouldWake(99, 3, true, 0, 1))
end)

test("a refill waits for the hazard to end", function()
	assert(not ParryLogic.CanRefill(true, true))
	assert(ParryLogic.CanRefill(true, false))
	assert(not ParryLogic.CanRefill(false, false))
end)

test("results change hull and combo as listed", function()
	local function same(result: any, hull: number, combo: number, damage: number)
		local newHull, newCombo, dealt = ParryLogic.ApplyResult(result, 10, 4, 15)
		assert(newHull == hull and newCombo == combo and dealt == damage)
	end
	same("Perfect", 10, 5, 0)
	same("Good", 10, 4, 0)
	same("Miss", 0, 0, 15) -- hull stops at zero
end)

test("a broken hull always refills before another hazard can wake", function()
	assert(HazardConfig.MIN_FREE_BITES * DigConfig.BITE_COOLDOWN > HazardConfig.HULL_REFILL_DELAY)
end)

test("the flash fits inside every windup", function()
	for _, hazard in HazardConfig.Hazards do
		assert(hazard.WINDUP > HazardConfig.FLASH_LEAD)
	end
end)

test("the fake pulse is over before the real flash and does not copy it", function()
	local gas, windup = FeelConfig.GasPocket, HazardConfig.Hazards.GasPocket.WINDUP
	local fakeEnd = windup * gas.FAKE_PULSE_AT + gas.FAKE_PULSE_TIME
	assert(fakeEnd < windup - HazardConfig.FLASH_LEAD)
	assert(gas.FAKE_PULSE_COLOR ~= FeelConfig.Tell.FLASH_COLOR)
	assert(1 + gas.FAKE_PULSE_SCALE < FeelConfig.Tell.FLASH_SCALE)
end)

test("falling for the fake pulse is a miss", function()
	local windup = HazardConfig.Hazards.GasPocket.WINDUP
	local fakeEnd = windup * FeelConfig.GasPocket.FAKE_PULSE_AT + FeelConfig.GasPocket.FAKE_PULSE_TIME
	assert(ParryLogic.IsTooEarly(fakeEnd - windup, WINDOWS))
end)

test("a hazard drops the buffered bite and it does not fire afterwards", function()
	local buffer = BiteBuffer.new()
	buffer.Press(0.1, 0.2)
	assert(buffer.HasBite())
	buffer.SetBlocked(true)
	assert(not buffer.HasBite(), "kept when the hazard woke")
	buffer.Press(0, 0.2)
	assert(not buffer.HasBite(), "accepted during the hazard")
	buffer.SetBlocked(false)
	assert(not buffer.HasBite(), "came back after the hazard")
	buffer.Press(0.1, 0.2)
	assert(buffer.HasBite(), "digging did not resume")
end)

test("clicks too long before the cooldown ends are not buffered", function()
	local buffer = BiteBuffer.new()
	buffer.Press(0.3, 0.2)
	assert(not buffer.HasBite())
end)

local function findSpot(occupancies: DigMath.VoxelGrid, bite: Vector3, angle: number): Vector3
	return DigMath.FindHazardSpot(
		occupancies,
		BOX_MIN,
		BOX_MAX,
		bite,
		DigConfig.BITE_RADIUS,
		DigConfig.MIN_REMOVED_VOLUME,
		HazardConfig.Spot,
		angle
	)
end

test("hazard spots stay inside the pit, even for bites on its corners", function()
	for _, fill in { 0, 0.3, 1 } do
		local occupancies = grid(12, 4, 12, fill)
		for _, x in { BOX_MIN.X, 0, BOX_MAX.X } do
			for _, y in { BOX_MIN.Y, BOX_MAX.Y } do
				for _, z in { BOX_MIN.Z, -60, BOX_MAX.Z } do
					for angle = 0, 5 do
						local spot = findSpot(occupancies, Vector3.new(x, y, z), angle)
						assert(DigMath.IsInsideBox(spot, BOX_MIN, BOX_MAX), `outside: {spot}`)
					end
				end
			end
		end
	end
end)

test("the hazard picks the side with the most ground left", function()
	local occupancies = grid(12, 4, 12, 1)
	for x = 1, 6 do -- everything left of the bite is gone
		for y = 1, 4 do
			for z = 1, 12 do
				occupancies[x][y][z] = 0
			end
		end
	end
	assert(findSpot(occupancies, Vector3.new(0, 20, -60), 0.3).X > 0)
end)

test("the hazard looks further out when everything nearby is dug", function()
	local occupancies = grid(12, 4, 12, 0)
	for x = 11, 12 do
		for y = 1, 4 do
			occupancies[x][y] = table.create(12, 1)
		end
	end
	local spot = findSpot(occupancies, Vector3.new(0, 4, -60), 0)
	local volume = DigMath.PredictRemovedVolume(occupancies, BOX_MIN, spot, DigConfig.BITE_RADIUS)
	assert(volume >= DigConfig.MIN_REMOVED_VOLUME, `only {volume} left at {spot}`)
end)

test("a free hole skips the minimum that a normal bite needs", function()
	local min = DigConfig.MIN_REMOVED_VOLUME
	assert(DigMath.CanCarve(true, 1, min))
	assert(not DigMath.CanCarve(false, min - 1, min))
	assert(DigMath.CanCarve(false, min, min))
end)

test("ground height follows part-filled voxels and falls back to the floor", function()
	local occupancies = grid(12, 4, 12, 0)
	near(DigMath.GroundHeight(occupancies, BOX_MIN, 0, -60), BOX_MIN.Y, 1e-6)
	occupancies[7][1][7] = 1
	occupancies[7][2][7] = 0.5
	near(DigMath.GroundHeight(occupancies, BOX_MIN, 1, -59), BOX_MIN.Y + 6, 1e-6)
end)

test("timing stats match a hand-worked average and spread", function()
	local stats = TimingStats.new()
	near(TimingStats.Spread(stats), 0, 0)
	for _, value in { -0.02, 0.04, 0.10 } do
		TimingStats.Add(stats, value)
	end
	assert(stats.count == 3)
	near(stats.mean, 0.04, 1e-9)
	near(TimingStats.Spread(stats), 0.06, 1e-9)
end)

return function(): (number, number)
	local failed = 0
	for _, case in tests do
		local ok, message = pcall(case.run)
		if ok then
			print(`[PASS] {case.name}`)
		else
			failed += 1
			warn(`[FAIL] {case.name}: {message}`)
		end
	end
	print(`[SUMMARY] {#tests} run, {failed} failed`)
	return #tests, failed
end
