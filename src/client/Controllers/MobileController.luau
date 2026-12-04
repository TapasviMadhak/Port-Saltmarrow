--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Platform = require(Shared.Platform)
local Hints = require(Shared.Config.Hints)
local Mobile = require(Shared.Config.Mobile)
local UiTheme = require(Shared.UiTheme)
local WeaponController = require(script.Parent.WeaponController)
local MovementController = require(script.Parent.MovementController)
local HudController = require(script.Parent.HudController)
local MinimapController = require(script.Parent.MinimapController)
local GuideController = require(script.Parent.GuideController)
local TouchStick = require(script.Parent.TouchStick)
local SpectateController = require(script.Parent.SpectateController)

local C = UiTheme.Color

local REFRESH_INTERVAL = 0.1
local TOUCH_SCALE_NAME = "TouchScale"
local BAR_NAME = "TouchBottomBar"
local LINE_BREAK = string.char(10)

local HUD_TARGETS: { [string]: { string } } = {
	HudGui = {
		"WavePanel",
		"SquadPanel",
		"PowerupRow",
		"ObjectiveMessage",
		"BossHealth",
		"ToastBanner",
	},
	MinimapGui = { "RadarCard" },
}

local INSET_GUIS = { "HudGui", "MinimapGui" }

type Placement = "right" | "column" | "leftOfBar"

type Control = {
	name: string,
	button: TextButton,
	label: TextLabel,
	stroke: UIStroke,
	width: number,
	height: number,
	fromRight: number,
	fromBottom: number,
	placement: Placement,
	textRatio: number,
	shownText: string,
	enabled: boolean,
	pressed: boolean,
}

type SavedPlacement = { position: UDim2, anchor: Vector2, size: UDim2, parent: Instance? }
type SavedLook = { transparency: number, strokes: { [UIStroke]: boolean } }

local localPlayer = Players.LocalPlayer :: Player
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local MobileController = {}

local gameState: Instance
local gui: ScreenGui
local controls: { [string]: Control } = {}
local controlOrder: { Control } = {}
local fireInput: InputObject? = nil
local firePresses = 0
local jumpHeld = false
local jumpRepeats = false
local pendingLook = Vector2.zero
local stickMoving = false
local savedPlacements: { [GuiObject]: SavedPlacement } = {}
local savedLooks: { [GuiObject]: SavedLook } = {}
local savedInsets: { [ScreenGui]: Enum.ScreenInsets } = {}
local bar: Frame? = nil
local barDivider: Frame? = nil
local swapButton: TextButton? = nil
local swapLabel: TextLabel? = nil
local swapShown = ""
local sinceRefresh = 0
local wasTouch = false

local function viewportHeight(): number
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize.Y else Mobile.ReferenceControlHeight
end

local function controlScale(): number
	local range = Mobile.ControlScale
	return math.clamp(viewportHeight() / Mobile.ReferenceControlHeight, range.Min, range.Max)
end

local function hudScale(): number
	local range = Mobile.HudScale
	return math.clamp(viewportHeight() / Mobile.ReferenceHudHeight, range.Min, range.Max)
end

local function stringAttr(instance: Instance, name: string): string
	local value = instance:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

local function numberAttr(instance: Instance, name: string, fallback: number): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else fallback
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

local function sameInput(input: InputObject, active: InputObject): boolean
	if input == active then
		return true
	end
	return active.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1
end

local function twoLine(title: string, detail: string, detailSize: number): string
	return `{title}{LINE_BREAK}<font size="{detailSize}">{detail}</font>`
end

local function setPressed(control: Control, pressed: boolean)
	control.pressed = pressed
	control.stroke.Color = if pressed then C.Signal else C.Seam
	control.button.BackgroundTransparency = if pressed then 0.1 elseif control.enabled then 0.35 else 0.6
end

local function setEnabled(control: Control, enabled: boolean)
	if control.enabled == enabled then
		return
	end
	control.enabled = enabled
	control.label.TextTransparency = if enabled then 0 else 0.5
	setPressed(control, control.pressed)
end

local function setText(control: Control, text: string)
	if control.shownText ~= text then
		control.shownText = text
		control.label.Text = text
	end
end

local function addControl(
	name: string,
	text: string,
	width: number,
	height: number,
	fromRight: number,
	fromBottom: number,
	placement: Placement,
	textRatio: number
): Control
	local button = Instance.new("TextButton")
	button.Name = name
	button.AnchorPoint = if placement == "column" then Vector2.new(1, 0) else Vector2.new(0.5, 0.5)
	button.AutoButtonColor = false
	button.Active = true
	button.Text = ""
	button.BackgroundColor3 = C.Tar
	button.BackgroundTransparency = 0.35
	button.BorderSizePixel = 0
	button.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = if placement == "column" then UDim.new(0, 8) else UDim.new(0.5, 0)
	corner.Parent = button

	local stroke = Instance.new("UIStroke")
	stroke.Color = C.Seam
	stroke.Thickness = 2
	stroke.Transparency = 0.2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = UiTheme.Font.Strong
	label.TextColor3 = C.Sailcloth
	label.RichText = true
	label.Text = text
	label.Parent = button

	local control: Control = {
		name = name,
		button = button,
		label = label,
		stroke = stroke,
		width = width,
		height = height,
		fromRight = fromRight,
		fromBottom = fromBottom,
		placement = placement,
		textRatio = textRatio,
		shownText = text,
		enabled = true,
		pressed = false,
	}
	controls[name] = control
	table.insert(controlOrder, control)
	return control
end

local function bindPress(control: Control, onDown: (InputObject) -> (), onUp: (() -> ())?)
	local active: InputObject? = nil
	control.button.InputBegan:Connect(function(input: InputObject)
		if active or not isPress(input) or not control.enabled then
			return
		end
		active = input
		setPressed(control, true)
		onDown(input)
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local current = active
		if current and sameInput(input, current) then
			active = nil
			setPressed(control, false)
			if onUp then
				onUp()
			end
		end
	end)
end

local function findHud(screenName: string, name: string): GuiObject?
	local screen = playerGui:FindFirstChild(screenName)
	local inst = screen and screen:FindFirstChild(name)
	return if inst and inst:IsA("GuiObject") then inst else nil
end

local function remember(inst: GuiObject)
	if not savedPlacements[inst] then
		savedPlacements[inst] = {
			position = inst.Position,
			anchor = inst.AnchorPoint,
			size = inst.Size,
			parent = inst.Parent,
		}
	end
end

local function restyle(inst: GuiObject, transparency: number, hideStrokes: boolean)
	local saved = savedLooks[inst]
	if not saved then
		saved = { transparency = inst.BackgroundTransparency, strokes = {} }
		savedLooks[inst] = saved
		for _, child in inst:GetChildren() do
			if child:IsA("UIStroke") then
				saved.strokes[child] = child.Enabled
			end
		end
	end
	inst.BackgroundTransparency = transparency
	if hideStrokes then
		for stroke in saved.strokes do
			stroke.Enabled = false
		end
	end
end

local function restoreLooks()
	for inst, saved in savedLooks do
		inst.BackgroundTransparency = saved.transparency
		for stroke, enabled in saved.strokes do
			stroke.Enabled = enabled
		end
	end
	table.clear(savedLooks)
end

local function restorePlacements()
	for inst, placement in savedPlacements do
		if placement.parent and inst.Parent ~= placement.parent then
			inst.Parent = placement.parent
		end
		inst.Position = placement.position
		inst.AnchorPoint = placement.anchor
		inst.Size = placement.size
	end
	table.clear(savedPlacements)
end

local function touchScaleOf(inst: GuiObject): UIScale
	local existing = inst:FindFirstChild(TOUCH_SCALE_NAME)
	if existing and existing:IsA("UIScale") then
		return existing
	end
	local created = Instance.new("UIScale")
	created.Name = TOUCH_SCALE_NAME
	created.Parent = inst
	return created
end

local function ensureBar(): Frame?
	if bar and bar.Parent then
		return bar
	end
	local hud = playerGui:FindFirstChild("HudGui")
	if not hud then
		return nil
	end

	local frame = Instance.new("Frame")
	frame.Name = BAR_NAME
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -Mobile.PanelBottom)
	frame.Size = UDim2.fromOffset(0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.XY
	frame.BackgroundColor3 = C.Tar
	frame.BackgroundTransparency = 0.12
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = hud

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 2)
	corner.Parent = frame

	local outline = Instance.new("UIStroke")
	outline.Color = C.Seam
	outline.Thickness = 1
	outline.Transparency = 0.7
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Parent = frame

	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.LayoutOrder = 2
	divider.Size = UDim2.fromOffset(1, 1)
	divider.BackgroundColor3 = C.Seam
	divider.BackgroundTransparency = 0.5
	divider.BorderSizePixel = 0
	divider.Parent = frame

	local swap = Instance.new("TextButton")
	swap.Name = "SwapWeapon"
	swap.LayoutOrder = 4
	swap.Size = UDim2.fromOffset(Mobile.SwapWidth, 1)
	swap.AutoButtonColor = false
	swap.Active = true
	swap.Text = ""
	swap.BackgroundColor3 = C.TarLight
	swap.BackgroundTransparency = 0.2
	swap.BorderSizePixel = 0
	swap.Parent = frame

	local swapText = Instance.new("TextLabel")
	swapText.Name = "Label"
	swapText.Size = UDim2.fromScale(1, 1)
	swapText.BackgroundTransparency = 1
	swapText.FontFace = UiTheme.Font.Strong
	swapText.TextSize = 13
	swapText.TextColor3 = C.Sailcloth
	swapText.RichText = true
	swapText.Text = "Swap"
	swapText.Parent = swap

	swap.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			WeaponController.cycleWeapon()
		end
	end)

	bar = frame
	barDivider = divider
	swapButton = swap
	swapLabel = swapText
	return frame
end

local function layoutControls()
	local scale = controlScale()
	local radarCard = findHud("MinimapGui", "RadarCard")
	local columnRight = 0
	local columnTop = 0
	if radarCard then
		columnRight = radarCard.AbsolutePosition.X - gui.AbsolutePosition.X - Mobile.Column.FromRadarEdge * scale
		columnTop = radarCard.AbsolutePosition.Y - gui.AbsolutePosition.Y
	else
		columnRight = gui.AbsoluteSize.X - 160 * scale
		columnTop = 32 * scale
	end

	local barLeft = 160 * scale
	if bar and bar.Visible then
		barLeft = bar.AbsolutePosition.X - gui.AbsolutePosition.X
	end

	local columnIndex = 0
	for _, control in controlOrder do
		local width = control.width * scale
		local height = control.height * scale
		control.button.Size = UDim2.fromOffset(width, height)
		control.label.TextSize = math.floor(math.min(width, height) * control.textRatio)
		if control.placement == "column" then
			local top = columnTop + columnIndex * (height + Mobile.Column.Gap * scale)
			control.button.Position = UDim2.fromOffset(columnRight, top)
			columnIndex += 1
		elseif control.placement == "leftOfBar" then
			local gap = Mobile.Buttons.FireLeft.Gap * scale
			control.button.Position = UDim2.new(0, math.max(barLeft - gap - width / 2, width / 2 + 8), 1, -control.fromBottom * scale)
		else
			control.button.Position = UDim2.new(1, -control.fromRight * scale, 1, -control.fromBottom * scale)
		end
	end

	TouchStick.layout(scale)

	local squad = findHud("HudGui", "SquadPanel")
	if squad and Platform.isTouch() then
		remember(squad)
		restyle(squad, Mobile.SquadTransparency, true)
		squad.AnchorPoint = Vector2.new(1, 0)
		local columnLeft = columnRight - Mobile.Column.Width * scale
		squad.Position = UDim2.fromOffset(columnLeft - Mobile.SquadGap, Mobile.SquadTop)
		for _, descendant in squad:GetDescendants() do
			if descendant:IsA("Frame") and string.sub(descendant.Name, 1, 9) == "SquadRow_" then
				restyle(descendant, Mobile.SquadTransparency, false)
			end
		end
	end
end

local function layoutBottomBar()
	if not Platform.isTouch() then
		return
	end
	local barFrame = ensureBar()
	local status = findHud("HudGui", "StatusPanel")
	local weapon = findHud("HudGui", "WeaponPanel")
	local powerups = findHud("HudGui", "PowerupRow")
	local divider = barDivider
	local swap = swapButton
	if not barFrame or not status or not weapon or not powerups or not divider or not swap then
		return
	end

	remember(status)
	remember(weapon)
	remember(powerups)
	restyle(status, 1, true)
	restyle(weapon, 1, true)

	status.Parent = barFrame
	status.LayoutOrder = 1
	status.Size = UDim2.fromOffset(Mobile.PanelWidth, 0)
	weapon.Parent = barFrame
	weapon.LayoutOrder = 3
	weapon.Size = UDim2.fromOffset(Mobile.PanelWidth, 0)

	local scale = touchScaleOf(barFrame)
	scale.Scale = hudScale()
	barFrame.Visible = true

	local innerHeight = math.max(status.AbsoluteSize.Y, weapon.AbsoluteSize.Y) / scale.Scale
	divider.Size = UDim2.fromOffset(1, innerHeight)
	swap.Size = UDim2.fromOffset(Mobile.SwapWidth, innerHeight)

	powerups.AnchorPoint = Vector2.new(0.5, 1)
	powerups.Position = UDim2.new(0.5, 0, 1, -(Mobile.PanelBottom + barFrame.AbsoluteSize.Y + Mobile.PowerupGap))
end

local function hideBar()
	if bar then
		bar.Visible = false
	end
end

local function refreshControls()
	local phase = stringAttr(gameState, "Phase")
	local combat = phase ~= "Lobby"
	local showControls = Platform.isTouch() and phase ~= "Victory" and phase ~= "GameOver" and not SpectateController.isActive()
	gui.Enabled = showControls
	TouchStick.setEnabled(showControls)
	local slot = WeaponController.getCurrent()
	local state = WeaponController.getState()
	local motion = MovementController.getMotion()

	for name, control in controls do
		control.button.Visible = name == "Jump" or combat
	end

	setText(controls.Jump, if motion == "sprint" then "Slide" else "Jump")

	local reloading = WeaponController.isReloading()
	setEnabled(controls.Reload, slot ~= nil and not reloading)
	controls.Reload.stroke.Color = if controls.Reload.pressed then C.Signal
		elseif slot and slot.Mag <= 0 then C.Flag
		else C.Seam

	local bandages = numberAttr(localPlayer, "Bandage", 0)
	local kits = numberAttr(localPlayer, "FirstAid", 0)
	setEnabled(controls.Bandage, bandages > 0)
	setEnabled(controls.FirstAid, kits > 0)
	setText(controls.Bandage, twoLine("Bandage", tostring(bandages), 18))
	setText(controls.FirstAid, twoLine("First aid", tostring(kits), 18))

	local showing = GuideController.hintSecondsLeft()
	local left = numberAttr(localPlayer, "HintsLeft", Hints.PerStage)
	setEnabled(controls.Hint, showing <= 0 and left > 0)
	setText(controls.Hint, if showing > 0 then twoLine("Hint", `{math.ceil(showing)}s`, 14) else twoLine("Hint", tostring(left), 18))

	local slotCount = if state then #state.Slots else 0
	local label = swapLabel
	if label then
		local text = if slotCount > 1 and state then twoLine("Swap", `{state.Current}/{slotCount}`, 14) else "Swap"
		if text ~= swapShown then
			swapShown = text
			label.Text = text
		end
		label.TextTransparency = if slotCount > 1 then 0 else 0.6
	end

	if fireInput and not controls.Fire.button.Visible then
		firePresses = 0
		fireInput = nil
		WeaponController.setTrigger(false)
	end
end

local function pressFire(input: InputObject?)
	firePresses += 1
	if input then
		fireInput = input
	end
	WeaponController.setTrigger(true)
end

local function releaseFire(trackedInput: boolean)
	firePresses = math.max(0, firePresses - 1)
	if trackedInput then
		fireInput = nil
	end
	if firePresses == 0 then
		WeaponController.setTrigger(false)
	end
end

local function buildControls()
	gui = Instance.new("ScreenGui")
	gui.Name = "MobileControls"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Enabled = false
	gui.Parent = playerGui

	TouchStick.build(gui)

	local buttons = Mobile.Buttons
	local column = Mobile.Column

	local fire = addControl("Fire", "Fire", buttons.Fire.Size, buttons.Fire.Size, buttons.Fire.FromRight, buttons.Fire.FromBottom, "right", 0.24)
	local fireLeft = addControl("FireLeft", "Fire", buttons.FireLeft.Size, buttons.FireLeft.Size, 0, buttons.FireLeft.FromBottom, "leftOfBar", 0.26)
	local jump = addControl("Jump", "Jump", buttons.Jump.Size, buttons.Jump.Size, buttons.Jump.FromRight, buttons.Jump.FromBottom, "right", 0.26)
	local reload = addControl("Reload", "Reload", buttons.Reload.Size, buttons.Reload.Size, buttons.Reload.FromRight, buttons.Reload.FromBottom, "right", 0.24)
	local hint = addControl("Hint", "Hint", column.Width, column.Height, 0, 0, "column", 0.26)
	local bandage = addControl("Bandage", "Bandage", column.Width, column.Height, 0, 0, "column", 0.26)
	local firstAid = addControl("FirstAid", "First aid", column.Width, column.Height, 0, 0, "column", 0.26)

	fire.stroke.Thickness = 3
	fire.button.BackgroundColor3 = C.Flag:Lerp(C.Tar, 0.45)
	fireLeft.stroke.Thickness = 3
	fireLeft.button.BackgroundColor3 = C.Flag:Lerp(C.Tar, 0.45)

	bindPress(fire, function(input: InputObject)
		pressFire(input)
	end, function()
		releaseFire(true)
	end)
	bindPress(fireLeft, function()
		pressFire(nil)
	end, function()
		releaseFire(false)
	end)
	bindPress(jump, function()
		jumpHeld = true
		if MovementController.getMotion() == "sprint" then
			jumpRepeats = false
			MovementController.slide()
		else
			jumpRepeats = true
			MovementController.jump()
		end
	end, function()
		jumpHeld = false
		jumpRepeats = false
	end)
	bindPress(reload, function()
		WeaponController.reload()
	end)
	bindPress(hint, function()
		Net.send("UseHint")
	end)
	bindPress(bandage, function()
		Net.send("UseHeal", "Bandage")
	end)
	bindPress(firstAid, function()
		Net.send("UseHeal", "FirstAid")
	end)
end

local function applyLook()
	if pendingLook == Vector2.zero then
		return
	end
	local delta = pendingLook
	pendingLook = Vector2.zero
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local frame = camera.CFrame
	local position = frame.Position
	local currentPitch = math.asin(math.clamp(frame.LookVector.Y, -1, 1))
	local wantedPitch = math.clamp(currentPitch - delta.Y * Mobile.LookSensitivity, -Mobile.PitchLimit, Mobile.PitchLimit)
	local yaw = -delta.X * Mobile.LookSensitivity
	local rotation = CFrame.Angles(0, yaw, 0) * (frame - position) * CFrame.Angles(wantedPitch - currentPitch, 0, 0)
	camera.CFrame = CFrame.new(position) * rotation
end

local function trackLook(input: InputObject)
	local drag = fireInput
	if not drag then
		return
	end
	local isDrag = input == drag
		or (drag.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
	if isDrag then
		pendingLook += Vector2.new(input.Delta.X, input.Delta.Y)
	end
end

local function stepMovement()
	if not Platform.isTouch() then
		return
	end
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local move = TouchStick.getMove()
	local active = move ~= Vector2.zero
	if humanoid and (active or stickMoving) then
		humanoid:Move(Vector3.new(move.X, 0, move.Y), true)
	end
	stickMoving = active
	MovementController.setTouchSprint(active and TouchStick.isSprinting())
end

local function suppressDefaultJump()
	local touchGui = playerGui:WaitForChild("TouchGui", 30)
	local frame = touchGui and touchGui:WaitForChild("TouchControlFrame", 10)
	local jump = frame and frame:WaitForChild("JumpButton", 10)
	if not jump or not jump:IsA("GuiObject") then
		return
	end
	local function hide()
		if jump.Visible then
			jump.Visible = false
		end
	end
	hide()
	jump:GetPropertyChangedSignal("Visible"):Connect(hide)
end

local function applyHudLayout(touch: boolean)
	local base = if touch then hudScale() else 1
	for screenName, names in HUD_TARGETS do
		for _, name in names do
			local inst = findHud(screenName, name)
			if inst then
				local factor = if touch and name == "RadarCard" then Mobile.RadarFactor else 1
				touchScaleOf(inst).Scale = base * factor
			end
		end
	end

	for _, screenName in INSET_GUIS do
		local screen = playerGui:FindFirstChild(screenName)
		if screen and screen:IsA("ScreenGui") then
			if touch then
				if savedInsets[screen] == nil then
					savedInsets[screen] = screen.ScreenInsets
				end
				screen.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
			elseif savedInsets[screen] ~= nil then
				screen.ScreenInsets = savedInsets[screen]
				savedInsets[screen] = nil
			end
		end
	end

	local radarCard = findHud("MinimapGui", "RadarCard")
	if touch then
		if radarCard then
			remember(radarCard)
			radarCard.Position = UDim2.new(1, -Mobile.RadarMargin, 0, Mobile.RadarMargin)
			radarCard.Active = true
			if not radarCard:GetAttribute("TouchTapBound") then
				radarCard:SetAttribute("TouchTapBound", true)
				radarCard.InputBegan:Connect(function(input: InputObject)
					if Platform.isTouch() and isPress(input) then
						MinimapController.toggleZoom()
					end
				end)
			end
		end
		layoutBottomBar()
	else
		hideBar()
		restorePlacements()
		restoreLooks()
		if radarCard then
			radarCard.Active = false
		end
		HudController.updateLayout()
	end
end

local function applyPlatform()
	local touch = Platform.isTouch()
	gui.Enabled = touch
	applyHudLayout(touch)
	layoutControls()
	MinimapController.refreshLabels()
	HudController.refreshChecklist()
	if touch then
		playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
		pcall(function()
			localPlayer.DevTouchMovementMode = Enum.DevTouchMovementMode.Scriptable
		end)
		refreshControls()
	else
		jumpHeld = false
		jumpRepeats = false
		fireInput = nil
		firePresses = 0
		stickMoving = false
		TouchStick.setEnabled(false)
		MovementController.setTouchSprint(false)
		WeaponController.setTrigger(false)
	end
	wasTouch = touch
end

function MobileController.init()
	gameState = ReplicatedStorage:WaitForChild("GameState")
	buildControls()

	UserInputService.InputChanged:Connect(trackLook)
	Platform.Changed:Connect(applyPlatform)
end

function MobileController.start()
	task.spawn(suppressDefaultJump)

	RunService:BindToRenderStep("MobileLook", Enum.RenderPriority.Camera.Value + 2, applyLook)
	RunService:BindToRenderStep("MobileMove", Enum.RenderPriority.Input.Value + 1, stepMovement)

	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if Platform.isTouch() then
				applyHudLayout(true)
				layoutControls()
			end
		end)
	end

	for _, name in { "StatusPanel", "WeaponPanel" } do
		local panel = findHud("HudGui", name)
		if panel then
			panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutBottomBar)
		end
	end
	local radarCard = findHud("MinimapGui", "RadarCard")
	if radarCard then
		radarCard:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
			if Platform.isTouch() then
				layoutControls()
			end
		end)
	end
	local barFrame = ensureBar()
	if barFrame then
		barFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if Platform.isTouch() then
				layoutBottomBar()
				layoutControls()
			end
		end)
	end

	applyPlatform()

	RunService.Heartbeat:Connect(function(dt: number)
		if not Platform.isTouch() then
			return
		end
		if jumpHeld and jumpRepeats and MovementController.getMotion() ~= "sprint" then
			MovementController.jump()
		end
		sinceRefresh += dt
		if sinceRefresh >= REFRESH_INTERVAL then
			sinceRefresh = 0
			refreshControls()
		end
	end)
end

return MobileController
