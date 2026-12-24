--!strict
-- Creates the remotes, then starts every service.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local HazardService = require(script.Parent.Services.HazardService)
local PitService = require(script.Parent.Services.PitService)

local SERVICES = { PitService, HazardService }

Net.CreateAll()

-- Every Init runs before any Start, so services can rely on each other in Start.
for _, service in SERVICES do
	service.Init()
end
for _, service in SERVICES do
	service.Start()
end
