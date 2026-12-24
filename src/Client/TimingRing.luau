--!strict
-- A ring that closes onto a point in the world. Drawn on the screen, so the digger's
-- arm and the sides of a hole can never hide it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local FeelConfig = require(ReplicatedStorage.Shared.Config.FeelConfig)

local RING = FeelConfig.Ring

export type TimingRing = {
	Show: (center: Vector3, studsAcross: number) -> (),
	Destroy: () -> (),
}

local TimingRing = {}

local function addCircle(gui: ScreenGui, color: Color3, thickness: number, layer: number): Frame
	local circle = Instance.new("Frame")
	circle.AnchorPoint = Vector2.one / 2
	circle.BackgroundTransparency = 1
	circle.ZIndex = layer
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = circle
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = circle
	circle.Parent = gui
	return circle
end

function TimingRing.new(): TimingRing
	local gui = Instance.new("ScreenGui")
	gui.Name = "TimingRing"
	gui.IgnoreGuiInset = true -- lines up with WorldToViewportPoint
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1 -- behind the HUD text
	gui.Enabled = false
	-- The outline sits outside and inside the ring, so it reads on any ground.
	local outline = addCircle(gui, RING.OUTLINE_COLOR, RING.THICKNESS + RING.OUTLINE * 2, 1)
	local ring = addCircle(gui, RING.COLOR, RING.THICKNESS, 2)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	return {
		Show = function(center: Vector3, studsAcross: number)
			local camera = Workspace.CurrentCamera
			local point = camera:WorldToViewportPoint(center)
			gui.Enabled = point.Z > 0
			if point.Z <= 0 then
				return
			end
			local pixelsPerStud = camera.ViewportSize.Y / (2 * point.Z * math.tan(math.rad(camera.FieldOfView) / 2))
			local width = studsAcross * pixelsPerStud
			for _, circle in { outline, ring } do
				circle.Position = UDim2.fromOffset(point.X, point.Y)
			end
			ring.Size = UDim2.fromOffset(width, width)
			-- Strokes grow outwards, so start the outline further in to centre it.
			outline.Size = UDim2.fromOffset(width - RING.OUTLINE * 2, width - RING.OUTLINE * 2)
		end,
		Destroy = function()
			gui:Destroy()
		end,
	}
end

return TimingRing
