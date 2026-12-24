--!strict
-- Starts every controller once the game has replicated.

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Controllers = script.Parent:WaitForChild("Controllers")

local CONTROLLERS = {
	require(Controllers.InputController),
	require(Controllers.CameraController),
	require(Controllers.ArmController),
	require(Controllers.FeedbackController),
	require(Controllers.DigController),
	require(Controllers.UiController),
	require(Controllers.HazardController),
} :: { { Init: () -> (), Start: () -> () } }

for _, controller in CONTROLLERS do
	controller.Init()
end
for _, controller in CONTROLLERS do
	controller.Start()
end
