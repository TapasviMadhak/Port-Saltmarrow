
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Signal = require(Shared.Signal)
local Types = require(Shared.Types)
local Weapons = require(Shared.Config.Weapons)
local PlayerConfig = require(Shared.Config.PlayerConfig)
local WeaponVisual = require(Shared.WeaponVisual)
local MovementController = require(script.Parent.MovementController)
local UiTheme = require(Shared.UiTheme)

type Snapshot = Types.WeaponStateSnapshot
type SlotState = Types.WeaponSlotState

local player = Players.LocalPlayer

local WeaponController = {}

WeaponController.Changed = Signal.new()
WeaponController.Fired = Signal.new()
WeaponController.DryFired = Signal.new()

local state: Snapshot? = nil
local triggerHeld = false
local lastShot = 0
local CADENCE_CARRY = 0.1
local CLICK_BUFFER = 0.2
local queuedClickAt: number? = nil
local recoil = 0
local climbGoal = 0
local climbShown = 0
local lastKickAt = 0
local sway = CFrame.new()
local bobPhase = 0

local SPRINT_HOLD = CFrame.new(-0.2, -0.2, 0.2) * CFrame.Angles(math.rad(-12), math.rad(24), math.rad(8))
local SLIDE_HOLD = CFrame.new(-0.15, 0.05, 0) * CFrame.Angles(0, 0, math.rad(22))

local function swayTarget(dt: number): CFrame
	local motion = MovementController.getMotion()
	if motion == "slide" then
		return SLIDE_HOLD
	end
	if motion == "idle" then
		return CFrame.new()
	end
	local sprinting = motion == "sprint"
	bobPhase += dt * (if sprinting then 13 else 9)
	local reach = if sprinting then 0.07 else 0.03
	local bob = CFrame.new(math.cos(bobPhase) * reach, -math.abs(math.sin(bobPhase)) * reach, 0)
	return if sprinting and not triggerHeld then SPRINT_HOLD * bob else bob
end

local viewmodel: WeaponVisual.Visual? = nil
local viewmodelKey = ""
local viewGrip = CFrame.new()
local muzzleLight: PointLight? = nil

local HIT_THICKNESS = 3
local HIT_DIRECTIONS = { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) }
local HIT_STYLES = {
	Hit = { color = Color3.new(1, 1, 1), length = 11, from = 5, to = 11, move = 0.12, hold = 0.02, fade = 0.12 },
	Headshot = { color = Color3.fromRGB(255, 210, 60), length = 14, from = 5, to = 13, move = 0.14, hold = 0.06, fade = 0.2 },
	Kill = { color = Color3.fromRGB(255, 70, 60), length = 17, from = 6, to = 16, move = 0.16, hold = 0.2, fade = 0.28 },
	HeadshotKill = { color = Color3.fromRGB(255, 120, 40), length = 19, from = 6, to = 18, move = 0.16, hold = 0.26, fade = 0.34 },
}

type HitTick = { frame: Frame, stroke: UIStroke, direction: Vector2 }

local hitmarker: Frame
local hitTicks: { HitTick } = {}
local hitTweens: { Tween } = {}

local function camera(): Camera
	return workspace.CurrentCamera
end

function WeaponController.getState(): Snapshot?
	return state
end

function WeaponController.getCurrent(): SlotState?
	if not state then
		return nil
	end
	return state.Slots[state.Current]
end

function WeaponController.isReloading(): boolean
	return state ~= nil and workspace:GetServerTimeNow() < state.ReloadingUntil
end

local function alive(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function buildGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "WeaponGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	local center = Instance.new("Frame")
	center.Name = "Crosshair"
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.Position = UDim2.fromScale(0.5, 0.5)
	center.Size = UDim2.fromOffset(24, 24)
	center.BackgroundTransparency = 1
	center.Parent = gui
	for _, spec in
		{
			{ UDim2.fromOffset(2, 7), UDim2.new(0.5, -1, 0, 0) },
			{ UDim2.fromOffset(2, 7), UDim2.new(0.5, -1, 1, -7) },
			{ UDim2.fromOffset(7, 2), UDim2.new(0, 0, 0.5, -1) },
			{ UDim2.fromOffset(7, 2), UDim2.new(1, -7, 0.5, -1) },
		}
	do
		local line = Instance.new("Frame")
		line.Size = spec[1]
		line.Position = spec[2]
		line.BorderSizePixel = 0
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		line.BackgroundTransparency = 0.2
		line.Parent = center
	end

	hitmarker = Instance.new("Frame")
	hitmarker.Name = "Hitmarker"
	hitmarker.AnchorPoint = Vector2.new(0.5, 0.5)
	hitmarker.Position = UDim2.fromScale(0.5, 0.5)
	hitmarker.Size = UDim2.fromOffset(60, 60)
	hitmarker.BackgroundTransparency = 1
	hitmarker.Parent = gui

	table.clear(hitTicks)
	for _, direction in HIT_DIRECTIONS do
		local tick = Instance.new("Frame")
		tick.Name = "Tick"
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Size = UDim2.fromOffset(HIT_STYLES.Hit.length, HIT_THICKNESS)
		tick.Rotation = if direction.X * direction.Y > 0 then 45 else -45
		tick.BackgroundTransparency = 1
		tick.BorderSizePixel = 0
		tick.Parent = hitmarker

		local outline = Instance.new("UIStroke")
		outline.Color = Color3.new(0, 0, 0)
		outline.Thickness = 1
		outline.Transparency = 1
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.Parent = tick

		table.insert(hitTicks, { frame = tick, stroke = outline, direction = direction })
	end
end

local function rebuildViewmodel()
	local slot = WeaponController.getCurrent()
	local key = if slot then `{slot.Id}:{slot.Upgraded}` else ""
	if key == viewmodelKey then
		return
	end
	viewmodelKey = key
	if viewmodel then
		viewmodel.model:Destroy()
		viewmodel = nil
		muzzleLight = nil
	end
	if not slot then
		return
	end
	local stats = Weapons[slot.Id]
	local visual = WeaponVisual.build(stats and stats.Model, if slot.Upgraded then slot.Color else nil)
	if not visual then
		return
	end
	visual.model.Name = "Viewmodel"
	for _, d in visual.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
	local part = visual.root
	local light = Instance.new("PointLight")
	light.Range = 10
	light.Brightness = 4
	light.Color = Color3.fromRGB(255, 200, 120)
	light.Enabled = false
	light.Parent = part
	visual.model.Parent = camera()
	viewmodel = visual
	muzzleLight = light
end

local function muzzlePosition(): Vector3
	if viewmodel then
		return (viewGrip * CFrame.new(viewmodel.tip)).Position
	end
	return camera().CFrame.Position
end

local tracerParams = RaycastParams.new()
tracerParams.FilterType = Enum.RaycastFilterType.Exclude

local function tracer(from: Vector3, direction: Vector3, range: number, color: Color3)
	local exclude: { Instance } = { camera() }
	if player.Character then
		table.insert(exclude, player.Character)
	end
	tracerParams.FilterDescendantsInstances = exclude
	local result = workspace:Raycast(camera().CFrame.Position, direction * range, tracerParams)
	local to = if result then result.Position else camera().CFrame.Position + direction * range
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.CastShadow = false
	beam.Material = Enum.Material.Neon
	beam.Color = color
	beam.Size = Vector3.new(0.06, 0.06, length)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	beam.Parent = camera()
	task.delay(0.05, function()
		beam:Destroy()
	end)
end

local function spreadDirection(direction: Vector3, degrees: number): Vector3
	if degrees <= 0 then
		return direction
	end
	local angle = math.rad(degrees) * math.sqrt(math.random())
	local roll = math.random() * math.pi * 2
	return (CFrame.lookAt(Vector3.zero, direction) * CFrame.Angles(0, 0, roll) * CFrame.Angles(angle, 0, 0)).LookVector
end

local function addCameraKick(weaponId: string)
	local stats = Weapons[weaponId]
	if stats then
		climbGoal = math.min(climbGoal + stats.Recoil.Kick, stats.Recoil.Limit)
		lastKickAt = os.clock()
	end
end

local function stepCameraKick(dt: number)
	if not alive() then
		climbGoal, climbShown = 0, 0
		return
	end
	local tuning = PlayerConfig.Recoil
	if os.clock() - lastKickAt > tuning.RecoverDelay then
		climbGoal *= math.exp(-dt * tuning.Recover)
		if climbGoal < 0.005 then
			climbGoal = 0
		end
	end
	local nextShown = climbShown + (climbGoal - climbShown) * math.min(1, dt * tuning.Snap)
	if math.abs(nextShown - climbGoal) < 0.002 then
		nextShown = climbGoal
	end
	local change = nextShown - climbShown
	climbShown = nextShown
	if change ~= 0 then
		camera().CFrame *= CFrame.Angles(math.rad(change), 0, 0)
	end
end

function WeaponController.getCameraKick(): number
	return climbShown
end

local function tryFire()
	local slot = WeaponController.getCurrent()
	if not slot or not alive() or WeaponController.isReloading() then
		return
	end
	if slot.Mag <= 0 then
		if slot.Reserve > 0 then
			Net.send("ReloadWeapon")
		else
			WeaponController.DryFired:Fire()
		end
		return
	end
	local now = os.clock()
	local sinceLast = now - lastShot
	if sinceLast < slot.FireInterval then
		return
	end
	lastShot = if sinceLast < slot.FireInterval + CADENCE_CARRY then lastShot + slot.FireInterval else now
	slot.Mag -= 1

	local cf = camera().CFrame
	local directions = table.create(slot.Pellets)
	for i = 1, slot.Pellets do
		directions[i] = spreadDirection(cf.LookVector, slot.Spread)
	end
	Net.send("FireWeapon", cf.Position, directions)

	local from = muzzlePosition()
	local color = slot.Color or Color3.fromRGB(255, 230, 150)
	for _, d in directions do
		tracer(from, d, slot.Range, color)
	end
	recoil = math.min(recoil + 1, 3)
	addCameraKick(slot.Id)
	if muzzleLight then
		local light = muzzleLight
		light.Enabled = true
		task.delay(0.04, function()
			light.Enabled = false
		end)
	end
	WeaponController.Fired:Fire(slot)
	WeaponController.Changed:Fire(state)
end

local function pressTrigger()
	local slot = WeaponController.getCurrent()
	if slot and not slot.Automatic and os.clock() - lastShot < slot.FireInterval then
		queuedClickAt = os.clock()
	else
		tryFire()
	end
end

local function fireQueuedClick()
	local queued = queuedClickAt
	if not queued then
		return
	end
	local slot = WeaponController.getCurrent()
	if not slot or os.clock() - queued > CLICK_BUFFER then
		queuedClickAt = nil
	elseif os.clock() - lastShot >= slot.FireInterval then
		queuedClickAt = nil
		tryFire()
	end
end

local function tickPosition(direction: Vector2, distance: number): UDim2
	local axis = distance / math.sqrt(2)
	return UDim2.new(0.5, direction.X * axis, 0.5, direction.Y * axis)
end

local function showHitmarker(headshot: boolean, killed: boolean)
	for _, tween in hitTweens do
		tween:Cancel()
	end
	table.clear(hitTweens)

	local style = if killed and headshot then HIT_STYLES.HeadshotKill
		elseif killed then HIT_STYLES.Kill
		elseif headshot then HIT_STYLES.Headshot
		else HIT_STYLES.Hit

	local moveInfo = TweenInfo.new(style.move, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local fadeInfo = TweenInfo.new(style.fade, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, style.move + style.hold)
	for _, tick in hitTicks do
		tick.frame.BackgroundColor3 = style.color
		tick.frame.BackgroundTransparency = 0
		tick.frame.Size = UDim2.fromOffset(style.length, HIT_THICKNESS)
		tick.frame.Position = tickPosition(tick.direction, style.from)
		tick.stroke.Transparency = 0.25

		local move = TweenService:Create(tick.frame, moveInfo, { Position = tickPosition(tick.direction, style.to) })
		local fade = TweenService:Create(tick.frame, fadeInfo, { BackgroundTransparency = 1 })
		local fadeStroke = TweenService:Create(tick.stroke, fadeInfo, { Transparency = 1 })
		table.insert(hitTweens, move)
		table.insert(hitTweens, fade)
		table.insert(hitTweens, fadeStroke)
		move:Play()
		fade:Play()
		fadeStroke:Play()
	end
end

function WeaponController.init()
	buildGui()
	UserInputService.MouseIconEnabled = false

	Net.listen("WeaponState", function(snapshot: Snapshot)
		state = snapshot
		rebuildViewmodel()
		WeaponController.Changed:Fire(state)
	end)
	Net.listen("HitMarker", showHitmarker)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			triggerHeld = true
			pressTrigger()
		elseif input.KeyCode == Enum.KeyCode.R then
			Net.send("ReloadWeapon")
		elseif input.KeyCode == Enum.KeyCode.One then
			Net.send("EquipSlot", 1)
		elseif input.KeyCode == Enum.KeyCode.Two then
			Net.send("EquipSlot", 2)
		elseif input.KeyCode == Enum.KeyCode.Three then
			Net.send("EquipSlot", 3)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			triggerHeld = false
		end
	end)
end

function WeaponController.fireOnce()
	tryFire()
end

function WeaponController.setTrigger(held: boolean)
	triggerHeld = held
	if held then
		pressTrigger()
	end
end

function WeaponController.reload()
	Net.send("ReloadWeapon")
end

function WeaponController.equip(slot: number)
	Net.send("EquipSlot", slot)
end

function WeaponController.cycleWeapon()
	if not state then
		return
	end
	local count = #state.Slots
	if count < 2 then
		return
	end
	Net.send("EquipSlot", state.Current % count + 1)
end

function WeaponController.click()
	pressTrigger()
end

function WeaponController.start()
	Net.send("RequestWeaponState")
	RunService:BindToRenderStep("WeaponCameraKick", Enum.RenderPriority.Camera.Value + 1, stepCameraKick)
	RunService.RenderStepped:Connect(function(dt)
		local slot = WeaponController.getCurrent()
		if triggerHeld and slot and slot.Automatic then
			tryFire()
		end
		fireQueuedClick()
		recoil = math.max(0, recoil - dt * 10)
		sway = sway:Lerp(swayTarget(dt), math.min(1, dt * 14))
		if viewmodel then
			local cf = camera().CFrame
			local kick = CFrame.new(0, 0, recoil * 0.12) * CFrame.Angles(math.rad(recoil * 2), 0, 0)
			local visible = alive()

			viewGrip = cf * CFrame.new(0.78, if visible then -0.88 else -500, -1.95) * sway * kick
			viewmodel.place(viewGrip)
		end
	end)
end

return WeaponController
