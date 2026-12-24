--!strict
-- Writes to the HUD found by tag. Layout and style belong to the ScreenGui, so it can be
-- restyled freely as long as these object names stay the same.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FeelConfig = require(ReplicatedStorage.Shared.Config.FeelConfig)
local HazardConfig = require(ReplicatedStorage.Shared.Config.HazardConfig)

local HUD = FeelConfig.Hud
local HUD_TAG = "UI_Hud"

type LabelName = "HullLabel" | "ComboLabel" | "ResultLabel" | "TimingLabel" | "StatsLabel"

-- Kept here so a HUD that arrives late, or is replaced, shows the current values.
local texts: { [LabelName]: { text: string, color: Color3 } } = {
	HullLabel = { text = `Hull {HazardConfig.HULL_MAX} / {HazardConfig.HULL_MAX}`, color = HUD.TEXT_COLOR },
	ComboLabel = { text = "Combo 0", color = HUD.TEXT_COLOR },
	ResultLabel = { text = "", color = HUD.TEXT_COLOR },
	TimingLabel = { text = "", color = HUD.TEXT_COLOR },
	StatsLabel = { text = "", color = HUD.TEXT_COLOR },
}
local hud: Instance? = nil
local combo = 0
local resultCount = 0
local comboCount = 0

local UiController = {}

local function applyText(name: LabelName)
	local label = hud and hud:FindFirstChild(name, true)
	if label and label:IsA("TextLabel") then
		label.Text = texts[name].text
		label.TextColor3 = texts[name].color
	end
end

local function setText(name: LabelName, text: string, color: Color3?)
	texts[name] = { text = text, color = color or HUD.TEXT_COLOR }
	applyText(name)
end

local function addHud(instance: Instance)
	-- The tag is also on the StarterGui original, which is never shown.
	if not instance:IsDescendantOf(Players.LocalPlayer:WaitForChild("PlayerGui")) then
		return
	end
	hud = instance
	for name in texts do
		if not instance:FindFirstChild(name, true) then
			warn(`{instance:GetFullName()} has no {name}`)
		end
		applyText(name)
	end
end

function UiController.Init()
	CollectionService:GetInstanceAddedSignal(HUD_TAG):Connect(addHud)
	CollectionService:GetInstanceRemovedSignal(HUD_TAG):Connect(function(instance)
		if hud == instance then
			hud = nil
		end
	end)
	for _, instance in CollectionService:GetTagged(HUD_TAG) do
		addHud(instance)
	end
end

function UiController.Start() end

function UiController.SetHull(hull: number, maxHull: number)
	setText("HullLabel", `Hull {hull} / {maxHull}`)
end

function UiController.SetCombo(newCombo: number)
	comboCount += 1
	local thisChange = comboCount
	local isBroken = newCombo == 0 and combo > 0
	combo = newCombo
	if not isBroken then
		setText("ComboLabel", `Combo {newCombo}`)
		return
	end
	setText("ComboLabel", "Combo broken", HUD.MISS_COLOR)
	task.delay(HUD.BREAK_TIME, function()
		if comboCount == thisChange then
			setText("ComboLabel", `Combo {combo}`)
		end
	end)
end

function UiController.ShowResult(text: string, color: Color3)
	resultCount += 1
	local thisResult = resultCount
	setText("ResultLabel", text, color)
	task.delay(HUD.RESULT_TIME, function()
		if resultCount == thisResult then
			setText("ResultLabel", "")
		end
	end)
end

function UiController.ShowTiming(text: string)
	setText("TimingLabel", text)
end

function UiController.ShowStats(text: string)
	setText("StatsLabel", text)
end

function UiController.FlashMissEdge()
	local stroke = hud and hud:FindFirstChild("MissStroke", true)
	if stroke and stroke:IsA("UIStroke") then
		stroke.Transparency = 0.2
		TweenService:Create(stroke, TweenInfo.new(HUD.EDGE_TIME), { Transparency = 1 }):Play()
	end
end

return UiController
