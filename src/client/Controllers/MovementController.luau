--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Signal = require(Shared.Signal)
local PlayerConfig = require(Shared.Config.PlayerConfig)
local Perks = require(Shared.Config.Perks)

local SLIDE = PlayerConfig.Slide
local FOV = PlayerConfig.FieldOfView
local SPRINT_KEYS = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift }
local SLIDE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.C] = true,
	[Enum.KeyCode.LeftControl] = true,
}
local STALL_GRACE = 0.15

local localPlayer = Players.LocalPlayer :: Player

export type Motion = "idle" | "walk" | "sprint" | "slide"

type Slide = {
	startedAt: number,
	direction: Vector3,
	root: BasePart,
	attachment: Attachment,
	velocity: LinearVelocity,
}

local MovementController = {}

MovementController.Slid = Signal.new()

local sentSprint = false
local activeSlide: Slide? = nil
local slideReadyAt = 0
local cameraDrop = 0
local motion: Motion = "idle"

local function getBody(): (Humanoid?, BasePart?)
	local character = localPlayer.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil, nil
	end
	return humanoid, root
end

local function isDowned(): boolean
	return localPlayer:GetAttribute("Downed") == true
end

local touchSprint = false

local function sprintHeld(): boolean
	if touchSprint then
		return true
	end
	if UserInputService:GetFocusedTextBox() then
		return false
	end
	for _, key in SPRINT_KEYS do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return false
end

local function flatSpeed(root: BasePart): number
	local v = root.AssemblyLinearVelocity
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

local function targetWalkSpeed(sprinting: boolean): number
	if isDowned() then
		return PlayerConfig.DownedSpeed
	end
	local bonus = if localPlayer:GetAttribute("Perk_Marathon") == true then (Perks.Marathon.SpeedBonus or 0) else 0
	return (if sprinting then PlayerConfig.SprintSpeed else PlayerConfig.WalkSpeed) + bonus
end

local function endSlide(notifyServer: boolean)
	local slide = activeSlide
	if not slide then
		return
	end
	activeSlide = nil
	slide.velocity:Destroy()
	slide.attachment:Destroy()
	slideReadyAt = os.clock() + SLIDE.Cooldown
	if notifyServer then
		Net.send("Slide", false)
	end
end

local function startSlide()
	if activeSlide or os.clock() < slideReadyAt or isDowned() or not sprintHeld() then
		return
	end
	local humanoid, root = getBody()
	if not humanoid or not root or root.Anchored or humanoid.FloorMaterial == Enum.Material.Air then
		return
	end
	local move = Vector3.new(humanoid.MoveDirection.X, 0, humanoid.MoveDirection.Z)
	if move.Magnitude < 0.5 or flatSpeed(root) < SLIDE.MinEntrySpeed then
		return
	end

	local direction = move.Unit
	local attachment = Instance.new("Attachment")
	attachment.Name = "SlideAttachment"
	attachment.Parent = root

	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "SlideVelocity"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	velocity.PrimaryTangentAxis = Vector3.xAxis
	velocity.SecondaryTangentAxis = Vector3.zAxis
	velocity.PlaneVelocity = Vector2.new(direction.X, direction.Z) * SLIDE.StartSpeed
	velocity.MaxForce = root.AssemblyMass * 900
	velocity.Parent = root

	activeSlide = {
		startedAt = os.clock(),
		direction = direction,
		root = root,
		attachment = attachment,
		velocity = velocity,
	}
	Net.send("Slide", true)
	MovementController.Slid:Fire()
end

local function stepSlide()
	local slide = activeSlide
	if not slide then
		return
	end
	local humanoid, root = getBody()
	if not humanoid or root ~= slide.root or isDowned() then
		endSlide(false)
		return
	end
	local elapsed = os.clock() - slide.startedAt
	local stalled = elapsed > STALL_GRACE and flatSpeed(slide.root) < SLIDE.StallSpeed
	if elapsed >= SLIDE.Duration or stalled then
		endSlide(true)
		return
	end
	local alpha = (elapsed / SLIDE.Duration) ^ 2
	local speed = SLIDE.StartSpeed + (SLIDE.EndSpeed - SLIDE.StartSpeed) * alpha
	slide.velocity.PlaneVelocity = Vector2.new(slide.direction.X, slide.direction.Z) * speed
end

local function stepSprint()
	local held = sprintHeld()
	if held ~= sentSprint then
		sentSprint = held
		Net.send("SetSprint", held)
	end
	local humanoid, root = getBody()
	if not humanoid or not root then
		motion = "idle"
		return
	end
	local speed = targetWalkSpeed(held)
	if humanoid.WalkSpeed ~= speed then
		humanoid.WalkSpeed = speed
	end
	if activeSlide then
		motion = "slide"
	elseif humanoid.MoveDirection.Magnitude < 0.1 or flatSpeed(root) < 2 then
		motion = "idle"
	elseif held and not isDowned() then
		motion = "sprint"
	else
		motion = "walk"
	end
end

local function stepCamera(dt: number)
	local camera = workspace.CurrentCamera
	if camera then
		local fov = if motion == "slide" then FOV.Slide elseif motion == "sprint" then FOV.Sprint else FOV.Walk
		camera.FieldOfView += (fov - camera.FieldOfView) * math.min(1, dt * 10)
	end
	local humanoid = getBody()
	if not humanoid or isDowned() then
		cameraDrop = 0
		return
	end
	local target = if activeSlide then SLIDE.CameraDrop else 0
	if cameraDrop == target then
		return
	end
	cameraDrop += (target - cameraDrop) * math.min(1, dt * 14)
	if math.abs(target - cameraDrop) < 0.02 then
		cameraDrop = target
	end
	humanoid.CameraOffset = Vector3.new(0, -cameraDrop, 0)
end

function MovementController.getMotion(): Motion
	return motion
end

function MovementController.slide()
	startSlide()
end

function MovementController.setTouchSprint(held: boolean)
	touchSprint = held
end

function MovementController.jump()
	local humanoid = getBody()
	if not humanoid or isDowned() then
		return
	end
	endSlide(true)
	if humanoid.FloorMaterial ~= Enum.Material.Air then
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	end
	humanoid.Jump = true
end

function MovementController.init()
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and SLIDE_KEYS[input.KeyCode] then
			startSlide()
		end
	end)
	UserInputService.JumpRequest:Connect(function()
		endSlide(true)
	end)
	localPlayer.CharacterAdded:Connect(function()
		endSlide(false)
		sentSprint = false
		cameraDrop = 0
	end)
end

function MovementController.start()
	RunService.Heartbeat:Connect(function()
		stepSprint()
		stepSlide()
	end)
	RunService.RenderStepped:Connect(stepCamera)
end

return MovementController
