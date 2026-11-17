-- Studio-only dev console: F8 toggles a command box that sends lines to the server's DevCommands
-- system (which re-checks IsStudio itself). Replies arrive as "Dev" Notify messages and are shown
-- under the box. Does nothing in live games.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Types = require(Shared.Types)

local DevController = {}

function DevController.init()
	if not RunService:IsStudio() then
		return
	end
	local player = Players.LocalPlayer

	-- Forward client warnings/errors (and "[Client]" prints) to the server's StudioBridge.
	local sending = false
	game:GetService("LogService").MessageOut:Connect(function(message, messageType)
		if sending then
			return
		end
		local kind: Types.LogKind? = if messageType == Enum.MessageType.MessageError then "error"
			elseif messageType == Enum.MessageType.MessageWarning then "warn"
			elseif string.sub(message, 1, 8) == "[Client]" then "out"
			else nil
		if kind then
			sending = true
			pcall(Net.send, "ClientLog", kind, message)
			sending = false
		end
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "DevConsole"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0, 520, 0, 32)
	box.Position = UDim2.new(0.5, -260, 0, 60)
	box.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
	box.BackgroundTransparency = 0.15
	box.TextColor3 = Color3.fromRGB(120, 255, 160)
	box.PlaceholderText = "dev command (credits 5000, round 10, weapon SMG up, perk Ironhide, power, unlock...)"
	box.PlaceholderColor3 = Color3.fromRGB(90, 120, 100)
	box.Font = Enum.Font.Code
	box.TextSize = 16
	box.ClearTextOnFocus = true
	box.Text = ""
	box.Parent = gui

	local log = Instance.new("TextLabel")
	log.Size = UDim2.new(0, 520, 0, 22)
	log.Position = UDim2.new(0.5, -260, 0, 96)
	log.BackgroundTransparency = 1
	log.TextColor3 = Color3.fromRGB(200, 220, 200)
	log.TextXAlignment = Enum.TextXAlignment.Left
	log.Font = Enum.Font.Code
	log.TextSize = 14
	log.TextWrapped = true
	log.Text = ""
	log.Parent = gui

	box.FocusLost:Connect(function(enterPressed)
		if enterPressed and box.Text ~= "" then
			Net.send("DevCommand", box.Text)
		end
	end)

	Net.listen("Notify", function(text: string, kind: Types.NotifyKind?)
		if kind == "Dev" then
			log.Text = text
		end
	end)

	-- Aim bot (DevCommands "bot"): after the camera updates, look at the nearest visible zombie head
	-- and fire through the normal client path, so the full FireWeapon validation is exercised.
	local CollectionService = game:GetService("CollectionService")
	local RunService = game:GetService("RunService")
	local WeaponController = require(script.Parent.WeaponController)
	local Tags = require(Shared.Tags)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	RunService:BindToRenderStep("DevAimBot", Enum.RenderPriority.Camera.Value + 2, function()
		if player:GetAttribute("DevBot") ~= true then
			return
		end
		local camera = workspace.CurrentCamera
		local origin = camera.CFrame.Position
		params.FilterDescendantsInstances = { player.Character :: Instance, camera }
		local best, bestDistance = nil, math.huge
		for _, zombie in CollectionService:GetTagged(Tags.Zombie) do
			local head = zombie:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				local d = (head.Position - origin).Magnitude
				if d < bestDistance and d < 150 then
					local hit = workspace:Raycast(origin, head.Position - origin, params)
					if hit and hit.Instance:IsDescendantOf(zombie) then
						best, bestDistance = head, d
					end
				end
			end
		end
		if best then
			camera.CFrame = CFrame.lookAt(origin, best.Position)
			WeaponController.fireOnce()
		end
	end)

	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.F8 then
			gui.Enabled = not gui.Enabled
			if gui.Enabled then
				UserInputService.MouseIconEnabled = true
				box:CaptureFocus()
			else
				UserInputService.MouseIconEnabled = false
				box:ReleaseFocus()
			end
		end
	end)
end

return DevController
