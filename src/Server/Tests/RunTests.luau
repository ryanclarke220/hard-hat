--!strict
-- Unit tests for Shared/Logic. In a fresh playtest, run on the server:
--   require(game.ServerScriptService.Server.Tests.RunTests)()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArmIk = require(ReplicatedStorage.Shared.Logic.ArmIk)
local DigMath = require(ReplicatedStorage.Shared.Logic.DigMath)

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
