--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Missions = require(Shared.Config.Missions)
local UiTheme = require(Shared.UiTheme)

local C = UiTheme.Color

local DISTANCE = 9
local START_PITCH = 0.25
local MIN_PITCH = -0.15
local MAX_PITCH = 1.2
local LOOK_SENSITIVITY = 0.005
local FOLLOW_RATE = 6
local FOCUS_RATE = 16
local WALL_MARGIN = 0.9
local MATCH_PHASES: { [string]: boolean } = { Intermission = true, Round = true, Exfil = true }

local localPlayer = Players.LocalPlayer :: Player
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local SpectateController = {}

local gameState: Instance
local gui: ScreenGui
local panel: Frame
local nameLabel: TextLabel
local healthFill: Frame
local noteLabel: TextLabel
local active = false
local target: Player? = nil
local followYaw = 0
local yawOffset = 0
local pitch = START_PITCH
local focus = Vector3.zero
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude

local function phase(): string
	local value = gameState:GetAttribute("Phase")
	return if typeof(value) == "string" then value else ""
end

local function finalStageReached(): boolean
	local zones = gameState:GetAttribute("UnlockedZones")
	if typeof(zones) ~= "string" then
		return false
	end
	return table.find(string.split(zones, ","), Missions.FinalZone) ~= nil
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function isAliveAndSpawned(player: Player): boolean
	local humanoid = humanoidOf(player)
	local character = player.Character
	return humanoid ~= nil
		and humanoid.Health > 0
		and character ~= nil
		and character:FindFirstChild("HumanoidRootPart") ~= nil
end

local function localIsDead(): boolean
	local humanoid = humanoidOf(localPlayer)
	return humanoid ~= nil and humanoid.Health <= 0
end

local function candidates(): { Player }
	local list: { Player } = {}
	for _, player in Players:GetPlayers() do
		if player ~= localPlayer and isAliveAndSpawned(player) then
			table.insert(list, player)
		end
	end
	table.sort(list, function(a: Player, b: Player): boolean
		return a.UserId < b.UserId
	end)
	return list
end

local function selectTarget(player: Player?)
	if target ~= player then
		yawOffset = 0
		pitch = START_PITCH
	end
	target = player
end

local function shift(step: number)
	local list = candidates()
	if #list == 0 then
		return
	end
	local index = if target then table.find(list, target) else nil
	local nextIndex = if index then (index - 1 + step) % #list + 1 else 1
	selectTarget(list[nextIndex])
end

local function wrapAngle(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function placeCamera(dt: number)
	local camera = workspace.CurrentCamera
	local current = target
	local character = current and current.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local head = character and character:FindFirstChild("Head")
	if not camera or not root or not root:IsA("BasePart") then
		return
	end
	local anchor = if head and head:IsA("BasePart") then head.Position else root.Position
	local wanted = anchor + Vector3.new(0, 0.6, 0)
	if focus == Vector3.zero then
		focus = wanted
	end
	focus = focus:Lerp(wanted, 1 - math.exp(-dt * FOCUS_RATE))

	local look = root.CFrame.LookVector
	local behind = math.atan2(-look.X, -look.Z)
	followYaw += wrapAngle(behind - followYaw) * (1 - math.exp(-dt * FOLLOW_RATE))

	local rotation = CFrame.Angles(0, followYaw + yawOffset, 0) * CFrame.Angles(-pitch, 0, 0)
	local wantedPosition = (CFrame.new(focus) * rotation * CFrame.new(0, 0, DISTANCE)).Position

	local exclude: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	wallParams.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(focus, wantedPosition - focus, wallParams)
	local position = if hit then focus + (hit.Position - focus) * WALL_MARGIN else wantedPosition
	camera.CFrame = CFrame.lookAt(position, focus)
end

local function setActive(on: boolean)
	active = on
	local camera = workspace.CurrentCamera
	panel.Visible = on
	UserInputService.MouseIconEnabled = on
	local weaponGui = playerGui:FindFirstChild("WeaponGui")
	if weaponGui and weaponGui:IsA("ScreenGui") then
		weaponGui.Enabled = not on
	end
	if on then
		focus = Vector3.zero
		if camera then
			camera.CameraType = Enum.CameraType.Scriptable
		end
	else
		selectTarget(nil)
		if camera then
			camera.CameraType = Enum.CameraType.Custom
			local humanoid = humanoidOf(localPlayer)
			if humanoid then
				camera.CameraSubject = humanoid
			end
		end
	end
end

local function refreshPanel()
	local current = target
	if not current then
		return
	end
	nameLabel.Text = current.DisplayName
	local humanoid = humanoidOf(current)
	local fraction = if humanoid and humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 0
	healthFill.Size = UDim2.fromScale(fraction, 1)
	healthFill.BackgroundColor3 = if current:GetAttribute("Downed") == true then C.Flag
		elseif fraction > 0.5 then C.Sailcloth
		elseif fraction > 0.25 then C.Ochre
		else C.Flag
	noteLabel.Text = if finalStageReached()
		then "You were lost to the sea. Watch your crew to the end."
		else "You bled out. You return when the crew unlocks the next stage."
end

local function step(dt: number)
	local wantSpectate = MATCH_PHASES[phase()] == true and localIsDead() and #candidates() > 0
	if wantSpectate ~= active then
		setActive(wantSpectate)
	end
	if not active then
		return
	end
	local current = target
	if not current or not isAliveAndSpawned(current) then
		selectTarget(candidates()[1])
	end
	if not target then
		return
	end
	placeCamera(dt)
	refreshPanel()
end

local function arrowButton(text: string, anchorX: number, parent: Instance): TextButton
	local item = Instance.new("TextButton")
	item.AnchorPoint = Vector2.new(anchorX, 0.5)
	item.Position = UDim2.new(anchorX, 0, 0.5, 0)
	item.Size = UDim2.fromOffset(48, 48)
	item.AutoButtonColor = true
	item.Modal = true
	item.BackgroundColor3 = C.TarLight
	item.BorderSizePixel = 0
	item.FontFace = UiTheme.Font.Heavy
	item.TextSize = 26
	item.TextColor3 = C.Sailcloth
	item.Text = text
	item.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = item

	local stroke = Instance.new("UIStroke")
	stroke.Color = C.Seam
	stroke.Thickness = 1
	stroke.Transparency = 0.3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = item
	return item
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "SpectateGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 25
	gui.Parent = playerGui

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -96)
	panel.Size = UDim2.fromOffset(340, 78)
	panel.BackgroundColor3 = C.Tar
	panel.BackgroundTransparency = 0.12
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = panel

	local outline = Instance.new("UIStroke")
	outline.Color = C.Seam
	outline.Thickness = 1
	outline.Transparency = 0.5
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Parent = panel

	noteLabel = Instance.new("TextLabel")
	noteLabel.Name = "Note"
	noteLabel.Size = UDim2.new(1, -16, 0, 18)
	noteLabel.Position = UDim2.fromOffset(8, 4)
	noteLabel.BackgroundTransparency = 1
	noteLabel.FontFace = UiTheme.Font.Strong
	noteLabel.TextSize = 13
	noteLabel.TextColor3 = C.Driftwood
	noteLabel.Text = ""
	noteLabel.Parent = panel

	local row = Instance.new("Frame")
	row.Name = "Row"
	row.Position = UDim2.fromOffset(8, 24)
	row.Size = UDim2.new(1, -16, 0, 48)
	row.BackgroundTransparency = 1
	row.Parent = panel

	local previous = arrowButton("<", 0, row)
	local following = arrowButton(">", 1, row)

	nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.AnchorPoint = Vector2.new(0.5, 0)
	nameLabel.Position = UDim2.new(0.5, 0, 0, 2)
	nameLabel.Size = UDim2.new(1, -120, 0, 26)
	nameLabel.BackgroundTransparency = 1
	nameLabel.FontFace = UiTheme.Font.Display
	nameLabel.TextSize = 19
	nameLabel.TextColor3 = C.Sailcloth
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.Text = ""
	nameLabel.Parent = row

	local track = Instance.new("Frame")
	track.Name = "HealthTrack"
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.Position = UDim2.new(0.5, 0, 0, 34)
	track.Size = UDim2.new(1, -120, 0, 8)
	track.BackgroundColor3 = C.TarLight
	track.BorderSizePixel = 0
	track.Parent = row

	healthFill = Instance.new("Frame")
	healthFill.Name = "Fill"
	healthFill.Size = UDim2.fromScale(1, 1)
	healthFill.BackgroundColor3 = C.Sailcloth
	healthFill.BorderSizePixel = 0
	healthFill.Parent = track

	previous.Activated:Connect(function()
		shift(-1)
	end)
	following.Activated:Connect(function()
		shift(1)
	end)
end

local function onInputBegan(input: InputObject, processed: boolean)
	if processed or not active then
		return
	end
	if input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.A then
		shift(-1)
	elseif input.KeyCode == Enum.KeyCode.Right or input.KeyCode == Enum.KeyCode.D then
		shift(1)
	end
end

local function onInputChanged(input: InputObject, processed: boolean)
	if not active then
		return
	end
	local dragging = (input.UserInputType == Enum.UserInputType.Touch and not processed)
		or (
			input.UserInputType == Enum.UserInputType.MouseMovement
			and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		)
	if dragging then
		yawOffset -= input.Delta.X * LOOK_SENSITIVITY
		pitch = math.clamp(pitch + input.Delta.Y * LOOK_SENSITIVITY, MIN_PITCH, MAX_PITCH)
	end
end

function SpectateController.isActive(): boolean
	return active
end

function SpectateController.init()
	gameState = ReplicatedStorage:WaitForChild("GameState")
	build()
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputChanged:Connect(onInputChanged)
end

function SpectateController.start()
	RunService:BindToRenderStep("Spectate", Enum.RenderPriority.Camera.Value + 5, step)
end

return SpectateController
