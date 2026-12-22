--!strict
-- Finds plots on the client. The server marks ownership with an attribute.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local PlotFinder = {}

function PlotFinder.GetByOwner(userId: number): Model?
	for _, plot in CollectionService:GetTagged("PitPlot") do
		if plot:IsA("Model") and plot:GetAttribute("OwnerUserId") == userId then
			return plot
		end
	end
	return nil
end

function PlotFinder.GetMine(): Model?
	return PlotFinder.GetByOwner(Players.LocalPlayer.UserId)
end

function PlotFinder.GetVolume(plot: Model): BasePart?
	for _, volume in CollectionService:GetTagged("DigVolume") do
		if volume:IsA("BasePart") and volume:IsDescendantOf(plot) then
			return volume
		end
	end
	return nil
end

return PlotFinder
