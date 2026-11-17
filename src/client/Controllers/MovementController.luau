-- Sprint input. The server owns WalkSpeed (PlayerStateManager); this only reports the key state.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local MovementController = {}

local sprinting = false

local function setSprint(value: boolean)
	if value ~= sprinting then
		sprinting = value
		Net.send("SetSprint", value)
	end
end

function MovementController.init()
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.LeftShift then
			setSprint(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.LeftShift then
			setSprint(false)
		end
	end)
end

return MovementController
