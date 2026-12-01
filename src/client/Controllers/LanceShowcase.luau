--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UiTheme = require(Shared.UiTheme)
local WeaponController = require(script.Parent.WeaponController)

local WEAPON_ID = "PlasmaRay"
local MODEL_NAME = "StormglassLance"
local SCALE = 1.5
local HOVER = 3.2
local BOB = 0.25
local SPIN_SPEED = 0.9
local BEAM_HEIGHT = 90
local BEAM_CLEARANCE = 1.7
local STORM = Color3.fromRGB(96, 206, 255)
local STORM_HOT = Color3.fromRGB(214, 246, 255)

local localPlayer = Players.LocalPlayer :: Player

type Showcase = {
	position: Vector3,
	folder: Folder,
	gun: Model,
	pivotFromCentre: CFrame,
	halo: BasePart,
}

local LanceShowcase = {}

local gameState: Instance
local showing: Showcase? = nil

local function ghostPart(name: string, parent: Instance, cf: CFrame, size: Vector3, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = STORM
	part.Transparency = transparency
	part.Size = size
	part.CFrame = cf
	part.Parent = parent
	return part
end

local function beamColumn(folder: Folder, position: Vector3, diameter: number, transparency: number): Part
	local middle = HOVER + BEAM_CLEARANCE + BEAM_HEIGHT / 2
	local upright = CFrame.new(position + Vector3.new(0, middle, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local part = ghostPart("Beam", folder, upright, Vector3.new(BEAM_HEIGHT, diameter, diameter), transparency)
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function addSign(anchor: BasePart)
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromOffset(320, 56)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
	sign.AlwaysOnTop = true
	sign.LightInfluence = 0
	sign.MaxDistance = 600
	sign.Parent = anchor

	local function line(text: string, top: number, height: number, font: Font, size: number, color: Color3)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(0, top)
		label.Size = UDim2.new(1, 0, 0, height)
		label.FontFace = font
		label.TextSize = size
		label.TextColor3 = color
		label.TextStrokeTransparency = 0.2
		label.Text = text
		label.Parent = sign
	end
	line("Stormglass Lance ready", 0, 30, UiTheme.Font.Display, 22, STORM_HOT)
	line("Hold F at the forge to take yours", 30, 20, UiTheme.Font.Strong, 15, Color3.new(1, 1, 1))
end

local function addSparks(anchor: BasePart)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "RisingSparks"
	sparks.Color = ColorSequence.new(STORM_HOT, STORM)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.28, 0)
	sparks.Transparency = NumberSequence.new(0.1, 1)
	sparks.Lifetime = NumberRange.new(0.9, 1.7)
	sparks.Speed = NumberRange.new(2, 5)
	sparks.SpreadAngle = Vector2.new(28, 28)
	sparks.Acceleration = Vector3.new(0, 3, 0)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Rate = 18
	sparks.Parent = anchor
end

local function build(position: Vector3): Showcase?
	local models = ReplicatedStorage:FindFirstChild("WeaponModels")
	local source = models and models:FindFirstChild(MODEL_NAME)
	if not source or not source:IsA("Model") then
		return nil
	end

	local folder = Instance.new("Folder")
	folder.Name = "LanceShowcase"

	local gun = source:Clone()
	for _, d in gun:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	gun:ScaleTo(gun:GetScale() * SCALE)
	local centre = gun:GetBoundingBox()
	local pivotFromCentre = centre:ToObjectSpace(gun:GetPivot())
	gun.Parent = folder

	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = STORM_HOT
	outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	outline.Parent = gun

	beamColumn(folder, position, 0.45, 0.5)
	local halo = beamColumn(folder, position, 2.4, 0.87)

	local anchor = ghostPart("Anchor", folder, CFrame.new(position + Vector3.new(0, HOVER, 0)), Vector3.new(1.5, 0.2, 1.5), 1)
	local light = Instance.new("PointLight")
	light.Color = STORM
	light.Range = 12
	light.Brightness = 0.7
	light.Parent = anchor
	addSparks(anchor)
	addSign(anchor)

	folder.Parent = workspace
	return { position = position, folder = folder, gun = gun, pivotFromCentre = pivotFromCentre, halo = halo }
end

local function carriesLance(): boolean
	local state = WeaponController.getState()
	if state then
		for _, slot in state.Slots do
			if slot.Id == WEAPON_ID then
				return true
			end
		end
	end
	return false
end

local function pedestal(): Vector3?
	local position = gameState:GetAttribute("LancePedestal")
	local phase = gameState:GetAttribute("Phase")
	if typeof(position) ~= "Vector3" or position == Vector3.zero then
		return nil
	end
	if phase == "Lobby" or phase == "Victory" or phase == "GameOver" or carriesLance() then
		return nil
	end
	return position
end

local function clear()
	if showing then
		showing.folder:Destroy()
		showing = nil
	end
end

local function refresh()
	local position = pedestal()
	if not position then
		clear()
		return
	end
	if showing and showing.position == position then
		return
	end
	clear()
	showing = build(position)
end

local function animate()
	local current = showing
	if not current then
		return
	end
	local now = os.clock()
	local height = HOVER + math.sin(now * 2) * BOB
	local centre = CFrame.new(current.position + Vector3.new(0, height, 0)) * CFrame.Angles(0, now * SPIN_SPEED, 0)
	current.gun:PivotTo(centre * current.pivotFromCentre)
	current.halo.Transparency = 0.86 + math.sin(now * 4) * 0.04
end

function LanceShowcase.init()
	gameState = ReplicatedStorage:WaitForChild("GameState")
	localPlayer:GetAttributeChangedSignal("Downed"):Connect(refresh)
end

function LanceShowcase.start()
	for _, name in { "LancePedestal", "Phase" } do
		gameState:GetAttributeChangedSignal(name):Connect(refresh)
	end
	WeaponController.Changed:Connect(refresh)
	RunService.RenderStepped:Connect(animate)
	refresh()
end

return LanceShowcase
