--!strict
-- Turns device input into game actions. Built in code, not Studio, so it lives in Git.
-- Gamepad and touch bindings join these same actions in milestone 6.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InputController = {}

local aimAction: InputAction
local biteAction: InputAction
local parryAction: InputAction

local function createAction(context: InputContext, name: string, kind: Enum.InputActionType, key: Enum.KeyCode)
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = kind
	local binding = Instance.new("InputBinding")
	binding.Name = "KeyboardMouse"
	binding.KeyCode = key
	binding.Parent = action
	action.Parent = context
	return action
end

function InputController.Init()
	local context = Instance.new("InputContext")
	context.Name = "DigContext"
	aimAction = createAction(context, "Aim", Enum.InputActionType.ViewportPosition, Enum.KeyCode.MousePosition)
	biteAction = createAction(context, "Bite", Enum.InputActionType.Bool, Enum.KeyCode.MouseLeftButton)
	parryAction = createAction(context, "Parry", Enum.InputActionType.Bool, Enum.KeyCode.F)
	context.Parent = ReplicatedStorage
end

function InputController.Start() end

-- Viewport pixels, ready for Camera:ViewportPointToRay.
function InputController.GetAimPosition(): Vector2
	return aimAction:GetState() :: Vector2
end

function InputController.OnBite(callback: () -> ())
	biteAction.Pressed:Connect(callback)
end

function InputController.OnParry(callback: () -> ())
	parryAction.Pressed:Connect(callback)
end

return InputController
