--!strict

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Signal = require(script.Parent.Signal)

local FORCE_ATTRIBUTE = "ForceTouchUI"

local localPlayer = Players.LocalPlayer :: Player

local Platform = {}

Platform.Changed = Signal.new()

local touchActive = UserInputService.TouchEnabled
	and not UserInputService.KeyboardEnabled
	and not UserInputService.MouseEnabled

function Platform.isTouch(): boolean
	return touchActive or localPlayer:GetAttribute(FORCE_ATTRIBUTE) == true
end

local function setTouchActive(value: boolean)
	local before = Platform.isTouch()
	touchActive = value
	local after = Platform.isTouch()
	if after ~= before then
		Platform.Changed:Fire(after)
	end
end

UserInputService.LastInputTypeChanged:Connect(function(inputType: Enum.UserInputType)
	if inputType == Enum.UserInputType.Touch then
		setTouchActive(true)
	elseif inputType == Enum.UserInputType.Keyboard then
		setTouchActive(false)
	end
end)

localPlayer:GetAttributeChangedSignal(FORCE_ATTRIBUTE):Connect(function()
	Platform.Changed:Fire(Platform.isTouch())
end)

return Platform
