--!strict
-- Keys and gamepad buttons, in one place so they don't clash.
-- E and gamepad X are already taken by Roblox's button prompts.

local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")

export type Control = {
	key: Enum.KeyCode | Enum.UserInputType,
	keyName: string,
	pad: Enum.KeyCode,
	padName: string,
}

local Controls = {}

Controls.Flashlight = { key = Enum.KeyCode.F, keyName = "F", pad = Enum.KeyCode.ButtonY, padName = "Y" } :: Control
Controls.Shoot =
	{ key = Enum.UserInputType.MouseButton1, keyName = "Click", pad = Enum.KeyCode.ButtonR2, padName = "RT" } :: Control
Controls.Ready = { key = Enum.KeyCode.R, keyName = "R", pad = Enum.KeyCode.DPadUp, padName = "D-pad ↑" } :: Control
Controls.Shop = { key = Enum.KeyCode.B, keyName = "B", pad = Enum.KeyCode.DPadDown, padName = "D-pad ↓" } :: Control
Controls.Close =
	{ key = Enum.KeyCode.Backspace, keyName = "Backspace", pad = Enum.KeyCode.ButtonB, padName = "B" } :: Control
Controls.Previous = { key = Enum.KeyCode.Q, keyName = "Q", pad = Enum.KeyCode.ButtonL1, padName = "LB" } :: Control
Controls.Next = { key = Enum.KeyCode.E, keyName = "E", pad = Enum.KeyCode.ButtonR1, padName = "RB" } :: Control

-- Runs onPress when the control is pressed. Return false from onPress to let
-- the press do whatever it normally does instead.
function Controls.bind(name: string, control: Control, onPress: () -> boolean)
	ContextActionService:BindAction(name, function(_, inputState: Enum.UserInputState)
		if inputState == Enum.UserInputState.Begin and onPress() then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, control.key, control.pad)
end

function Controls.usingGamepad(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

function Controls.usingTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- Adds the key to a button's text, such as "Ready up [R]". Touch has no keys.
function Controls.withHint(text: string, control: Control): string
	if Controls.usingTouch() then
		return text
	end
	return `{text} [{if Controls.usingGamepad() then control.padName else control.keyName}]`
end

return Controls
