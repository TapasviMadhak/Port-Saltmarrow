--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Mobile = require(Shared.Config.Mobile)
local UiTheme = require(Shared.UiTheme)

local C = UiTheme.Color
local STICK = Mobile.Stick

local TouchStick = {}

local host: ScreenGui
local zone: Frame
local home: Frame
local base: Frame
local knob: Frame
local knobStroke: UIStroke
local activeInput: InputObject? = nil
local origin = Vector2.zero
local pointer = Vector2.zero
local radius = STICK.Radius
local sprinting = false

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

local function sameInput(input: InputObject, active: InputObject): boolean
	if input == active then
		return true
	end
	return active.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1
end

local function circle(name: string, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = C.Tar
	frame.BorderSizePixel = 0
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	return frame
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number): UIStroke
	local line = Instance.new("UIStroke")
	line.Color = color
	line.Thickness = thickness
	line.Transparency = transparency
	line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	line.Parent = parent
	return line
end

local function toLocal(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y) - host.AbsolutePosition
end

local function offset(): Vector2
	return pointer - origin
end

local function stretch(): number
	return offset().Magnitude / radius
end

local function showKnob()
	local delta = offset()
	if delta.Magnitude > radius then
		delta = delta.Unit * radius
	end
	knob.Position = UDim2.fromOffset(base.Position.X.Offset + delta.X, base.Position.Y.Offset + delta.Y)
end

local function updateSprint()
	local amount = stretch()
	if sprinting then
		if amount < STICK.SprintOff then
			sprinting = false
		end
	elseif amount >= STICK.SprintOn then
		sprinting = true
	end
	knobStroke.Color = if sprinting then C.Signal else C.Seam
end

local function begin(input: InputObject)
	if activeInput or not isPress(input) then
		return
	end
	activeInput = input
	origin = toLocal(input)
	pointer = origin
	sprinting = false
	base.Position = UDim2.fromOffset(origin.X, origin.Y)
	base.Visible = true
	knob.Visible = true
	home.Visible = false
	showKnob()
	updateSprint()
end

function TouchStick.release()
	activeInput = nil
	sprinting = false
	base.Visible = false
	knob.Visible = false
	home.Visible = zone.Visible
end

function TouchStick.build(parent: ScreenGui)
	host = parent

	zone = Instance.new("Frame")
	zone.Name = "StickZone"
	zone.Position = UDim2.fromScale(0, STICK.ZoneTop)
	zone.Size = UDim2.fromScale(STICK.ZoneFraction, 1 - STICK.ZoneTop)
	zone.BackgroundTransparency = 1
	zone.Active = true
	zone.Parent = parent

	home = circle("StickHome", parent)
	home.BackgroundTransparency = 0.8
	stroke(home, C.Seam, 2, 0.6)

	base = circle("StickBase", parent)
	base.BackgroundTransparency = 0.55
	base.Visible = false
	stroke(base, C.Seam, 2, 0.3)

	knob = circle("StickKnob", parent)
	knob.BackgroundColor3 = C.Sailcloth
	knob.BackgroundTransparency = 0.35
	knob.Visible = false
	knobStroke = stroke(knob, C.Seam, 3, 0.1)

	zone.InputBegan:Connect(begin)

	UserInputService.InputChanged:Connect(function(input: InputObject)
		local active = activeInput
		if not active then
			return
		end
		local moves = input == active
			or (active.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
		if moves then
			pointer = toLocal(input)
			showKnob()
			updateSprint()
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		local active = activeInput
		if active and sameInput(input, active) then
			TouchStick.release()
		end
	end)
end

function TouchStick.layout(scale: number)
	radius = STICK.Radius * scale
	local homeSize = radius * 2
	home.Size = UDim2.fromOffset(homeSize, homeSize)
	home.Position = UDim2.new(0, STICK.HomeLeft * scale, 1, -STICK.HomeBottom * scale)
	base.Size = UDim2.fromOffset(homeSize, homeSize)
	knob.Size = UDim2.fromOffset(radius * 0.8, radius * 0.8)
end

function TouchStick.setEnabled(enabled: boolean)
	zone.Visible = enabled
	home.Visible = enabled and activeInput == nil
	if not enabled then
		TouchStick.release()
	end
end

function TouchStick.getMove(): Vector2
	if not activeInput then
		return Vector2.zero
	end
	local delta = offset()
	if delta.Magnitude / radius < STICK.Deadzone then
		return Vector2.zero
	end
	return delta.Unit
end

function TouchStick.isSprinting(): boolean
	return activeInput ~= nil and sprinting
end

return TouchStick
