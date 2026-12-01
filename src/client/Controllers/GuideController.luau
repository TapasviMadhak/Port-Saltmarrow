--!strict

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Tags = require(Shared.Tags)
local Hints = require(Shared.Config.Hints)
local UiTheme = require(Shared.UiTheme)

local REPATH_INTERVAL = 0.8
local POLL_INTERVAL = 0.1
local ARRIVE_DISTANCE = 9
local ARROW_SPACING = 5
local FIRST_ARROW = 5
local MAX_ARROWS = 22
local EDGE_MARGIN = 90
local STUDS_TO_METRES = 0.28
local STAND_OFFSETS = { 0, 3.5, 7, 11 }
local GATE_OFFSETS = { 3.5, 6, 10, 14 }
local PATH_COLOR = UiTheme.Color.Signal
local HUNT_COLOR = UiTheme.Color.Flag

local localPlayer = Players.LocalPlayer :: Player

type Target = { position: Vector3, instance: Instance?, color: Color3 }
type Arrow = { left: BasePart, right: BasePart }

local GuideController = {}

local gameState: Instance
local target: Target? = nil
local arrows: { Arrow } = {}
local placedArrows = 0
local trailFolder: Folder
local highlight: Highlight
local marker: Frame
local markerPoint: TextLabel
local markerDistance: TextLabel

local function getRoot(): BasePart?
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function numberState(name: string): number
	local value = gameState:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function stringState(name: string): string
	local value = gameState:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

local function nearestZombie(from: Vector3): (Model?, Vector3?)
	local best: Model? = nil
	local bestPosition: Vector3? = nil
	local bestDistance = math.huge
	for _, zombie in CollectionService:GetTagged(Tags.Zombie) do
		local root = zombie:FindFirstChild("HumanoidRootPart")
		if zombie:IsA("Model") and root and root:IsA("BasePart") then
			local distance = (root.Position - from).Magnitude
			if distance < bestDistance then
				best, bestPosition, bestDistance = zombie, root.Position, distance
			end
		end
	end
	return best, bestPosition
end

local function objectiveTarget(): Target?
	local reference = gameState:FindFirstChild("GuideTarget")
	local instance = if reference and reference:IsA("ObjectValue") then reference.Value else nil
	if instance and instance:IsA("Model") then
		local body = instance:FindFirstChild("HumanoidRootPart")
		if body and body:IsA("BasePart") then
			return { position = body.Position, instance = instance, color = HUNT_COLOR }
		end
	end
	local position = gameState:GetAttribute("HintTargetPos")
	if typeof(position) ~= "Vector3" or position == Vector3.zero then
		return nil
	end
	return { position = position, instance = instance, color = PATH_COLOR }
end

function GuideController.hintSecondsLeft(): number
	local showingUntil = localPlayer:GetAttribute("HintUntil")
	if typeof(showingUntil) ~= "number" or localPlayer:GetAttribute("HintStep") ~= stringState("GuideStepId") then
		return 0
	end
	return math.max(0, showingUntil - workspace:GetServerTimeNow())
end

function GuideController.isHintActive(): boolean
	return GuideController.hintSecondsLeft() > 0
end

local function resolveTarget(): Target?
	if not GuideController.isHintActive() then
		return nil
	end
	local phase = stringState("Phase")
	local root = getRoot()
	if not root or phase == "Victory" or phase == "GameOver" or localPlayer:GetAttribute("Downed") == true then
		return nil
	end
	if stringState("GuideKind") == "Wave" then
		local remaining = numberState("ZombiesRemaining")
		if phase ~= "Round" or remaining <= 0 or remaining > Hints.HuntBelow then
			return nil
		end
		local zombie, position = nearestZombie(root.Position)
		return if zombie and position then { position = position, instance = zombie, color = HUNT_COLOR } else nil
	end
	return objectiveTarget()
end

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.RespectCanCollide = true

local function refreshFloorFilter(targetInstance: Instance?)
	local exclude: { Instance } = { trailFolder }
	if targetInstance then
		table.insert(exclude, targetInstance)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	local zombies = workspace:FindFirstChild("Zombies")
	if zombies then
		table.insert(exclude, zombies)
	end
	floorParams.FilterDescendantsInstances = exclude
end

local function floorUnder(position: Vector3): Vector3
	local hit = workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -24, 0), floorParams)
	return if hit then hit.Position else position
end

local route = PathfindingService:CreatePath({
	AgentRadius = 1.6,
	AgentHeight = 5,
	AgentCanJump = true,
	WaypointSpacing = 4,
})

local function standingSpots(from: Vector3, goal: Target): { Vector3 }
	local instance = goal.instance
	local gate = if instance and CollectionService:HasTag(instance, Tags.Door) and instance:IsA("Model")
		then instance.PrimaryPart
		else nil
	local toward = Vector3.new(from.X - goal.position.X, 0, from.Z - goal.position.Z)
	toward = if toward.Magnitude > 0.1 then toward.Unit else Vector3.zAxis
	local offsets = STAND_OFFSETS
	if gate then
		local normal = if gate.Size.X < gate.Size.Z then gate.CFrame.RightVector else gate.CFrame.LookVector
		toward = if normal:Dot(toward) >= 0 then normal else -normal
		offsets = GATE_OFFSETS
	end
	local spots = {}
	for _, offset in offsets do
		table.insert(spots, floorUnder(goal.position + toward * offset))
	end
	return spots
end

local function findRoute(from: Vector3, goal: Target): { Vector3 }?
	for _, spot in standingSpots(from, goal) do
		local ok = pcall(function()
			route:ComputeAsync(from, spot)
		end)
		if ok and route.Status == Enum.PathStatus.Success then
			local points = {}
			for _, waypoint in route:GetWaypoints() do
				table.insert(points, waypoint.Position)
			end
			return points
		end
	end
	return nil
end

local function makeStroke(): BasePart
	local part = Instance.new("Part")
	part.Name = "GuideStroke"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Size = Vector3.new(0.28, 0.12, 1.5)
	part.Transparency = 1
	part.Parent = trailFolder
	return part
end

local function getArrow(index: number): Arrow
	local arrow = arrows[index]
	if not arrow then
		arrow = { left = makeStroke(), right = makeStroke() }
		arrows[index] = arrow
	end
	return arrow
end

local function placeArrow(index: number, position: Vector3, heading: Vector3, color: Color3)
	local arrow = getArrow(index)
	local base = CFrame.lookAt(position, position + heading)
	arrow.left.CFrame = base * CFrame.new(-0.5, 0, 0.1) * CFrame.Angles(0, math.rad(-40), 0)
	arrow.right.CFrame = base * CFrame.new(0.5, 0, 0.1) * CFrame.Angles(0, math.rad(40), 0)
	arrow.left.Color = color
	arrow.right.Color = color
end

local function hideTrail(fromIndex: number)
	for index = fromIndex, #arrows do
		arrows[index].left.Transparency = 1
		arrows[index].right.Transparency = 1
	end
	placedArrows = math.min(placedArrows, fromIndex - 1)
end

local function layTrail(points: { Vector3 }, color: Color3)
	local count = 0
	local travelled = 0
	local nextAt = FIRST_ARROW
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local length = (b - a).Magnitude
		local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		while length > 0 and flat.Magnitude > 0.05 and travelled + length >= nextAt and count < MAX_ARROWS do
			local spot = a:Lerp(b, (nextAt - travelled) / length)
			count += 1
			placeArrow(count, floorUnder(spot) + Vector3.new(0, 0.2, 0), flat.Unit, color)
			nextAt += ARROW_SPACING
		end
		travelled += length
	end
	hideTrail(count + 1)
	placedArrows = count
end

local function updateTrail()
	local root = getRoot()
	local goal = target
	if not root or not goal or (goal.position - root.Position).Magnitude < ARRIVE_DISTANCE then
		hideTrail(1)
		return
	end
	refreshFloorFilter(goal.instance)
	local points = findRoute(root.Position, goal)
	refreshFloorFilter(nil)
	if points and target then
		layTrail(points, goal.color)
	else
		hideTrail(1)
	end
end

local function animateTrail()
	local wave = os.clock() * 7
	for index = 1, placedArrows do
		local transparency = 0.15 + 0.6 * (((index - wave) % 6) / 6)
		arrows[index].left.Transparency = transparency
		arrows[index].right.Transparency = transparency
	end
end

local function buildInterface()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "GuideGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 8
	gui.Parent = playerGui

	marker = Instance.new("Frame")
	marker.Name = "Marker"
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Size = UDim2.fromOffset(160, 52)
	marker.BackgroundTransparency = 1
	marker.Visible = false
	marker.Parent = gui

	markerPoint = Instance.new("TextLabel")
	markerPoint.AnchorPoint = Vector2.new(0.5, 0)
	markerPoint.Position = UDim2.fromScale(0.5, 0)
	markerPoint.Size = UDim2.fromOffset(32, 28)
	markerPoint.BackgroundTransparency = 1
	markerPoint.FontFace = UiTheme.Font.Heavy
	markerPoint.TextSize = 30
	markerPoint.TextStrokeTransparency = 0.2
	markerPoint.Text = "◆"
	markerPoint.Parent = marker

	markerDistance = Instance.new("TextLabel")
	markerDistance.Position = UDim2.fromOffset(0, 28)
	markerDistance.Size = UDim2.new(1, 0, 0, 22)
	markerDistance.BackgroundTransparency = 1
	markerDistance.FontFace = UiTheme.Font.Heavy
	markerDistance.TextSize = 18
	markerDistance.TextColor3 = UiTheme.Color.Sailcloth
	markerDistance.TextStrokeTransparency = 0.15
	markerDistance.Parent = marker

	highlight = Instance.new("Highlight")
	highlight.Name = "GuideHighlight"
	highlight.FillTransparency = 0.75
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Enabled = false
	highlight.Parent = gui

	trailFolder = Instance.new("Folder")
	trailFolder.Name = "GuideTrail"
	trailFolder.Parent = workspace
end

local function updateMarker()
	local camera = workspace.CurrentCamera
	local root = getRoot()
	local goal = target
	if not camera or not root or not goal then
		marker.Visible = false
		highlight.Enabled = false
		return
	end

	highlight.Adornee = goal.instance
	highlight.Enabled = goal.instance ~= nil
	highlight.FillColor = goal.color
	highlight.OutlineColor = goal.color

	local above = goal.position + Vector3.new(0, 2.5, 0)
	local screen, onScreen = camera:WorldToViewportPoint(above)
	local size = camera.ViewportSize
	local inside = onScreen
		and screen.X > EDGE_MARGIN
		and screen.X < size.X - EDGE_MARGIN
		and screen.Y > EDGE_MARGIN
		and screen.Y < size.Y - EDGE_MARGIN
	local metres = math.max(1, math.round((goal.position - root.Position).Magnitude * STUDS_TO_METRES))

	marker.Visible = true
	markerPoint.TextColor3 = goal.color
	if inside then
		marker.Position = UDim2.fromOffset(screen.X, screen.Y)
		markerPoint.Text = "◆"
		markerPoint.Rotation = 0
		markerDistance.Text = `{metres} m`
		return
	end

	local relative = camera.CFrame:PointToObjectSpace(above)
	local heading = Vector2.new(relative.X, -relative.Y)
	if heading.Magnitude < 0.1 or (relative.Z > 0 and math.abs(relative.X) < 2) then
		heading = Vector2.new(0, 1)
	end
	heading = heading.Unit
	local half = size / 2 - Vector2.new(EDGE_MARGIN, EDGE_MARGIN)
	local reach = math.min(half.X / math.max(math.abs(heading.X), 0.001), half.Y / math.max(math.abs(heading.Y), 0.001))
	local spot = size / 2 + heading * reach
	marker.Position = UDim2.fromOffset(spot.X, spot.Y)
	markerPoint.Text = "▲"
	markerPoint.Rotation = math.deg(math.atan2(heading.X, -heading.Y))
	markerDistance.Text = if relative.Z > 0 then `Behind you, {metres} m` else `{metres} m`
end

function GuideController.init()
	gameState = ReplicatedStorage:WaitForChild("GameState")
	buildInterface()
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.H then
			Net.send("UseHint")
		end
	end)
end

function GuideController.start()
	RunService.RenderStepped:Connect(function()
		target = resolveTarget()
		updateMarker()
		animateTrail()
		if not target then
			hideTrail(1)
		end
	end)
	local nextPathAt = 0
	while true do
		if not target then
			nextPathAt = 0
		elseif os.clock() >= nextPathAt then
			nextPathAt = os.clock() + REPATH_INTERVAL
			local ok, err = pcall(updateTrail)
			if not ok then
				warn(`[GuideController] path update failed: {err}`)
			end
		end
		task.wait(POLL_INTERVAL)
	end
end

return GuideController
