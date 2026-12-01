
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Types = require(Shared.Types)

local STAGE_BUTTONS = {
	{ key = "1", label = "Stage 1" },
	{ key = "2", label = "Stage 2" },
	{ key = "3", label = "Stage 3" },
	{ key = "4", label = "Stage 4" },
	{ key = "5", label = "Stage 5" },
	{ key = "6", label = "Stage 6" },
	{ key = "boat", label = "Boat" },
}

local DevController = {}

function DevController.init()
	if not RunService:IsStudio() then
		return
	end
	local player = Players.LocalPlayer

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

	local stageRow = Instance.new("Frame")
	stageRow.Size = UDim2.new(0, 520, 0, 30)
	stageRow.Position = UDim2.new(0.5, -260, 0, 24)
	stageRow.BackgroundTransparency = 1
	stageRow.Parent = gui

	local stageLayout = Instance.new("UIListLayout")
	stageLayout.FillDirection = Enum.FillDirection.Horizontal
	stageLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stageLayout.Padding = UDim.new(0, 4)
	stageLayout.Parent = stageRow

	for index, choice in STAGE_BUTTONS do
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(0, 71, 1, 0)
		button.LayoutOrder = index
		button.BackgroundColor3 = Color3.fromRGB(30, 60, 45)
		button.TextColor3 = Color3.fromRGB(190, 255, 210)
		button.Font = Enum.Font.Code
		button.TextSize = 14
		button.Text = choice.label
		button.Modal = true
		button.Parent = stageRow
		button.Activated:Connect(function()
			Net.send("DevCommand", `stage {choice.key}`)
		end)
	end

	local SoundBank = require(script.Parent.SoundBank)

	local soundToggle = Instance.new("TextButton")
	soundToggle.Size = UDim2.new(0, 130, 0, 26)
	soundToggle.Position = UDim2.new(0.5, -260, 0, 124)
	soundToggle.BackgroundColor3 = Color3.fromRGB(60, 45, 25)
	soundToggle.TextColor3 = Color3.fromRGB(255, 225, 170)
	soundToggle.Font = Enum.Font.Code
	soundToggle.TextSize = 14
	soundToggle.Text = "Soundboard"
	soundToggle.Parent = gui

	local board = Instance.new("ScrollingFrame")
	board.Size = UDim2.new(0, 520, 0, 260)
	board.Position = UDim2.new(0.5, -260, 0, 154)
	board.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
	board.BackgroundTransparency = 0.1
	board.CanvasSize = UDim2.new()
	board.AutomaticCanvasSize = Enum.AutomaticSize.Y
	board.ScrollBarThickness = 8
	board.Visible = false
	board.Parent = gui

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0, 124, 0, 24)
	grid.CellPadding = UDim2.new(0, 4, 0, 4)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = board

	for index, name in SoundBank.names() do
		local button = Instance.new("TextButton")
		button.LayoutOrder = index
		button.BackgroundColor3 = Color3.fromRGB(38, 44, 56)
		button.TextColor3 = Color3.fromRGB(225, 232, 245)
		button.Font = Enum.Font.Code
		button.TextSize = 12
		button.Text = name
		button.Parent = board
		button.Activated:Connect(function()
			SoundBank.play(name)
		end)
	end

	soundToggle.Activated:Connect(function()
		board.Visible = not board.Visible
	end)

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
