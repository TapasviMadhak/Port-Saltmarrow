--!strict
-- Power-up drops spawned on zombie kills (3% chance capped per round, plus guaranteed Brute and
-- special-round drops). Floating orbs bob for 25s until a living player walks within pickup range.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Tags = require(Shared.Tags)
local Economy = require(Shared.Config.Economy)
local PowerUps = require(Shared.Config.PowerUps)
local Zombies = require(Shared.Config.Zombies)
local UiTheme = require(Shared.UiTheme)
local GameState = require(script.Parent.GameState)
local EconomyManager = require(script.Parent.EconomyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local BarricadeManager = require(script.Parent.BarricadeManager)
local ZombieAI = require(script.Parent.ZombieAI)
local WaveManager = require(script.Parent.WaveManager)
local WeaponSystem = require(script.Parent.WeaponSystem)

local DropManager = {}

type ActiveDrop = {
	part: Part,
	dropType: string,
	basePos: Vector3,
	expiresAt: number,
}

local container: Folder
local activeDrops: { ActiveDrop } = {}
local dropsThisRound = 0
local lastMultiplier = 1

local function pickWeightedType(): string
	local pool: { { id: string, weight: number } } = {}
	local total = 0
	for id, info in PowerUps.Types do
		if info.Weight > 0 then
			table.insert(pool, { id = id, weight = info.Weight })
			total += info.Weight
		end
	end
	local roll = math.random() * total
	for _, entry in pool do
		roll -= entry.weight
		if roll <= 0 then
			return entry.id
		end
	end
	return "MaxAmmo"
end

local function applyDrop(dropType: string, picker: Player)
	local info = PowerUps.Types[dropType]
	local display = if info then info.DisplayName else dropType
	local now = workspace:GetServerTimeNow()

	if dropType == "MaxAmmo" then
		WeaponSystem.refillAll()
	elseif dropType == "InstaKill" then
		GameState.set("InstaKillEndsAt", now + PowerUps.Duration)
	elseif dropType == "DoublePoints" then
		GameState.set("DoublePointsEndsAt", now + PowerUps.Duration)
		EconomyManager.setMultiplier(Economy.DoublePointsMultiplier)
		lastMultiplier = Economy.DoublePointsMultiplier
	elseif dropType == "Nuke" then
		ZombieAI.killAll(picker)
		EconomyManager.awardAll(Economy.NukeReward, "Nuke", true)
	elseif dropType == "Carpenter" then
		BarricadeManager.repairAll()
		EconomyManager.awardAll(200, "Carpenter", true)
	end

	Net.fireAll("Notify", `{picker.DisplayName} activated {display}!`, "Info")
end

function DropManager.spawnDrop(dropType: string, position: Vector3): Instance?
	local info = PowerUps.Types[dropType]
	if not info then
		warn(`[DropManager] Unknown drop type "{dropType}"`)
		return nil
	end
	if not container or not container.Parent then
		return nil
	end

	local basePos = position + Vector3.new(0, 2.5, 0)
	local orb = Instance.new("Part")
	orb.Name = "Drop_" .. dropType
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(2.2, 2.2, 2.2)
	orb.Material = Enum.Material.Neon
	orb.Color = info.Color
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = false
	orb.CastShadow = false
	orb.Position = basePos
	orb:SetAttribute("DropType", dropType)

	local light = Instance.new("PointLight")
	light.Color = info.Color
	light.Range = 14
	light.Brightness = 1.8
	light.Parent = orb

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(140, 36)
	gui.StudsOffset = Vector3.new(0, 2.2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 80
	gui.Parent = orb

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = UiTheme.Font.Strong
	label.TextScaled = true
	label.Text = info.DisplayName
	label.TextColor3 = info.Color
	label.TextStrokeTransparency = 0.25
	label.Parent = gui

	CollectionService:AddTag(orb, Tags.PowerUp)
	orb.Parent = container

	table.insert(activeDrops, {
		part = orb,
		dropType = dropType,
		basePos = basePos,
		expiresAt = os.clock() + PowerUps.Lifetime,
	})
	return orb
end

local function clearDrops()
	for _, entry in activeDrops do
		entry.part:Destroy()
	end
	table.clear(activeDrops)
	dropsThisRound = 0
	lastMultiplier = 1
	EconomyManager.setMultiplier(1)
end

local function stepDrops()
	local serverNow = workspace:GetServerTimeNow()
	local doubleUntil = GameState.get("DoublePointsEndsAt") or 0
	local targetMult = if serverNow < doubleUntil then Economy.DoublePointsMultiplier else 1
	if targetMult ~= lastMultiplier then
		lastMultiplier = targetMult
		EconomyManager.setMultiplier(targetMult)
	end

	if #activeDrops == 0 then
		return
	end

	local clockNow = os.clock()
	local players = PlayerStateManager.getTargetablePlayers()
	local i = #activeDrops
	while i >= 1 do
		local entry = activeDrops[i]
		if not entry.part.Parent or clockNow >= entry.expiresAt then
			if entry.part.Parent then
				entry.part:Destroy()
			end
			table.remove(activeDrops, i)
		else
			local bob = math.sin(clockNow * 3 + i) * 0.55
			entry.part.CFrame = CFrame.new(entry.basePos + Vector3.new(0, bob, 0))
				* CFrame.Angles(0, clockNow * 2, 0)

			local pickedBy: Player? = nil
			for _, player in players do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					local flat = Vector3.new(root.Position.X - entry.basePos.X, 0, root.Position.Z - entry.basePos.Z).Magnitude
					if flat <= PowerUps.PickupRadius and math.abs(root.Position.Y - entry.basePos.Y) <= 7 then
						pickedBy = player
						break
					end
				end
			end

			if pickedBy then
				local dropType = entry.dropType
				entry.part:Destroy()
				table.remove(activeDrops, i)
				applyDrop(dropType, pickedBy)
			end
		end
		i -= 1
	end
end

function DropManager.init()
	local existing = workspace:FindFirstChild("Drops")
	if existing then
		existing:Destroy()
	end
	container = Instance.new("Folder")
	container.Name = "Drops"
	container.Parent = workspace

	ZombieAI.Died:Connect(function(_model, _killer, _headshot, typeName, position)
		local config = Zombies.Types[typeName]
		if config and config.DropOnDeath then
			DropManager.spawnDrop(config.DropOnDeath, position)
			return
		end
		if dropsThisRound < PowerUps.MaxDropsPerRound and math.random() < PowerUps.DropChance then
			dropsThisRound += 1
			DropManager.spawnDrop(pickWeightedType(), position)
		end
	end)

	WaveManager.SpecialRoundCleared:Connect(function(_round, position)
		DropManager.spawnDrop("MaxAmmo", position)
	end)

	WaveManager.RoundStarted:Connect(function()
		dropsThisRound = 0
	end)

	WaveManager.MatchReset:Connect(clearDrops)
end

function DropManager.start()
	RunService.Heartbeat:Connect(stepDrops)
end

return DropManager
