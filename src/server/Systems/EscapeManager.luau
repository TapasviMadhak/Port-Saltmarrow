--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Tags = require(Shared.Tags)
local Economy = require(Shared.Config.Economy)
local Exfil = require(Shared.Config.Exfil)
local UiTheme = require(Shared.UiTheme)
local GameState = require(script.Parent.GameState)
local EconomyManager = require(script.Parent.EconomyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local ZombieAI = require(script.Parent.ZombieAI)
local WaveManager = require(script.Parent.WaveManager)
local MissionManager = require(script.Parent.MissionManager)
local SpawnPicker = require(script.Parent.SpawnPicker)

local DOCK = Exfil.DockPosition
local DECK_TOP = DOCK.Y
local GANGWAY_HALF = 6
local DECK_HALF_LENGTH = 18
local DECK_NEAR = DOCK.Z + 5
local DECK_FAR = DOCK.Z + 19
local DECK_DEPTH = DECK_FAR - DECK_NEAR
local DECK_MIDDLE = (DECK_NEAR + DECK_FAR) / 2
local RAIL_HEIGHT = 3.4
local BARRIER_HEIGHT = 16
local SPAWN_GAP = 0.8

local PLANK = Color3.fromRGB(128, 106, 82)
local TIMBER = Color3.fromRGB(116, 98, 78)
local HULL = Color3.fromRGB(58, 72, 86)
local STRIPE = Color3.fromRGB(142, 62, 54)
local CABIN = Color3.fromRGB(214, 212, 204)
local DARK = Color3.fromRGB(42, 38, 36)
local RAIL = Color3.fromRGB(92, 70, 52)
local SAFE_GREEN = Color3.fromRGB(90, 245, 160)
local LAMP = Color3.fromRGB(255, 214, 152)

local EscapeManager = {}

type SavedGatePart = { part: BasePart, transparency: number, canCollide: boolean }

local prompts: { [Instance]: ProximityPrompt } = {}
local promptBaseCosts: { [Instance]: number } = {}
local lamps: { { part: BasePart, baseTransparency: number } } = {}
local bellPosition: Vector3? = nil

local exfilActive = false
local runToken = 0
local exfilZombies: { [Model]: boolean } = {}
local toSpawnExfil = 0
local bossModel: Model? = nil
local bossDead = false
local bossHealth = 0
local beaconModel: Model? = nil
local boatModel: Model? = nil
local boardingZone: BasePart? = nil
local openedGate: { SavedGatePart } = {}

local function destroyBeacon()
	if beaconModel then
		beaconModel:Destroy()
		beaconModel = nil
	end
end

local function destroyBoat()
	if boatModel then
		boatModel:Destroy()
		boatModel = nil
		boardingZone = nil
	end
end

local function makePart(
	parent: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	material: Enum.Material,
	color: Color3,
	solid: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CFrame = cf
	p.Size = size
	p.Material = material
	p.Color = color
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addLight(parent: BasePart, color: Color3, range: number, brightness: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Parent = parent
end

local function buildBarrier(parent: Instance, from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	local middle = (from + to) / 2 + Vector3.new(0, BARRIER_HEIGHT / 2, 0)
	local wall = makePart(
		parent,
		"SafetyBarrier",
		CFrame.lookAt(middle, middle + (to - from).Unit),
		Vector3.new(0.6, BARRIER_HEIGHT, length),
		Enum.Material.SmoothPlastic,
		Color3.new(),
		true
	)
	wall.Transparency = 1
	wall.CanQuery = false
end

local function buildRailing(parent: Instance, from: Vector3, to: Vector3)
	local along = (to - from).Unit
	local length = (to - from).Magnitude
	local posts = math.max(1, math.round(length / 3))
	for i = 0, posts do
		local base = from + along * (length * i / posts)
		makePart(parent, "RailPost", CFrame.new(base + Vector3.new(0, RAIL_HEIGHT / 2, 0)), Vector3.new(0.45, RAIL_HEIGHT, 0.45), Enum.Material.WoodPlanks, RAIL, false)
	end
	for _, height in { RAIL_HEIGHT, RAIL_HEIGHT * 0.55 } do
		local middle = (from + to) / 2 + Vector3.new(0, height, 0)
		makePart(parent, "Rail", CFrame.lookAt(middle, middle + along), Vector3.new(0.35, 0.35, length), Enum.Material.WoodPlanks, RAIL, false)
	end
	buildBarrier(parent, from, to)
end

local function buildHull(parent: Instance)
	local width = DECK_HALF_LENGTH * 2
	makePart(parent, "Hull", CFrame.new(DOCK.X, DECK_TOP - 2.9, DECK_MIDDLE), Vector3.new(width, 5, DECK_DEPTH), Enum.Material.WoodPlanks, HULL, true)
	makePart(parent, "BootStripe", CFrame.new(DOCK.X, DECK_TOP - 3.6, DECK_MIDDLE), Vector3.new(width + 0.2, 0.7, DECK_DEPTH + 0.2), Enum.Material.WoodPlanks, STRIPE, false)
	makePart(parent, "Deck", CFrame.new(DOCK.X, DECK_TOP - 0.2, DECK_MIDDLE), Vector3.new(width, 0.4, DECK_DEPTH), Enum.Material.WoodPlanks, TIMBER, true)
	makePart(parent, "Wheelhouse", CFrame.new(DOCK.X + 13, DECK_TOP + 3, DECK_MIDDLE + 1.5), Vector3.new(8, 6, 8), Enum.Material.WoodPlanks, CABIN, true)
	local cabinCap = makePart(parent, "CabinCap", CFrame.new(DOCK.X + 13, DECK_TOP + 6 + BARRIER_HEIGHT / 2, DECK_MIDDLE + 1.5), Vector3.new(8, BARRIER_HEIGHT, 8), Enum.Material.SmoothPlastic, Color3.new(), true)
	cabinCap.Transparency = 1
	cabinCap.CanQuery = false
	makePart(parent, "WheelhouseRoof", CFrame.new(DOCK.X + 13, DECK_TOP + 6.2, DECK_MIDDLE + 1.5), Vector3.new(9, 0.4, 9), Enum.Material.WoodPlanks, DARK, false)
	local glass = makePart(parent, "CabinGlass", CFrame.new(DOCK.X + 13, DECK_TOP + 4, DECK_MIDDLE + 1.5), Vector3.new(8.1, 1.8, 6.6), Enum.Material.Neon, LAMP, false)
	glass.Transparency = 0.25
	addLight(glass, LAMP, 14, 0.7)
	makePart(parent, "Mast", CFrame.new(DOCK.X - 14, DECK_TOP + 7, DECK_FAR - 2), Vector3.new(0.6, 14, 0.6), Enum.Material.WoodPlanks, PLANK, true)
	local mastLamp = makePart(parent, "MastLamp", CFrame.new(DOCK.X - 14, DECK_TOP + 14.4, DECK_FAR - 2), Vector3.new(0.9, 0.9, 0.9), Enum.Material.Neon, SAFE_GREEN, false)
	addLight(mastLamp, SAFE_GREEN, 10, 0.5)
end

local function buildGangway(parent: Instance)
	local near = DOCK.Z - 1.5
	local far = DECK_NEAR + 0.2
	makePart(
		parent,
		"Gangway",
		CFrame.new(DOCK.X, DECK_TOP - 0.18, (near + far) / 2),
		Vector3.new(GANGWAY_HALF * 2, 0.4, far - near),
		Enum.Material.WoodPlanks,
		PLANK,
		true
	)
	for _, side in { -1, 1 } do
		local x = DOCK.X + side * GANGWAY_HALF
		buildRailing(parent, Vector3.new(x, DECK_TOP, DOCK.Z), Vector3.new(x, DECK_TOP, DECK_NEAR + 0.3))
		local lampPart = makePart(parent, "GangwayLamp", CFrame.new(x, DECK_TOP + RAIL_HEIGHT + 0.6, DOCK.Z + 0.5), Vector3.new(0.5, 0.5, 0.5), Enum.Material.Neon, SAFE_GREEN, false)
		addLight(lampPart, SAFE_GREEN, 6, 0.4)
	end
end

local function buildDeckRailings(parent: Instance)
	local near, far = DECK_NEAR + 0.3, DECK_FAR - 0.3
	local left, right = DOCK.X - DECK_HALF_LENGTH + 0.3, DOCK.X + DECK_HALF_LENGTH - 0.3
	local function at(x: number, z: number): Vector3
		return Vector3.new(x, DECK_TOP, z)
	end
	buildRailing(parent, at(left, near), at(DOCK.X - GANGWAY_HALF, near))
	buildRailing(parent, at(DOCK.X + GANGWAY_HALF, near), at(right, near))
	buildRailing(parent, at(left, far), at(right, far))
	buildRailing(parent, at(left, near), at(left, far))
	buildRailing(parent, at(right, near), at(right, far))
end

local function buildBoat()
	destroyBoat()
	local model = Instance.new("Model")
	model.Name = "PilotBoat"
	buildHull(model)
	buildGangway(model)
	buildDeckRailings(model)

	local zone = makePart(
		model,
		"BoardingZone",
		CFrame.new(DOCK.X, DECK_TOP + 5, DECK_MIDDLE),
		Vector3.new(DECK_HALF_LENGTH * 2 - 1, 10, DECK_DEPTH - 1),
		Enum.Material.SmoothPlastic,
		SAFE_GREEN,
		false
	)
	zone.Transparency = 1
	CollectionService:AddTag(zone, Tags.ExfilBoard)

	model.Parent = workspace
	boatModel = model
	boardingZone = zone
end

local function openGate()
	if #openedGate > 0 then
		return
	end
	for _, gate in CollectionService:GetTagged(Tags.ExfilGate) do
		local parts = gate:GetDescendants()
		table.insert(parts, gate)
		for _, d in parts do
			if d:IsA("BasePart") then
				table.insert(openedGate, { part = d, transparency = d.Transparency, canCollide = d.CanCollide })
				d.Transparency = 1
				d.CanCollide = false
			end
		end
	end
end

local function closeGate()
	for _, saved in openedGate do
		saved.part.Transparency = saved.transparency
		saved.part.CanCollide = saved.canCollide
	end
	table.clear(openedGate)
end

local function ensureBeacon()
	if not EscapeManager.isAvailable() or exfilActive or not bellPosition then
		destroyBeacon()
		return
	end
	if beaconModel and beaconModel.Parent then
		return
	end
	local model = Instance.new("Model")
	model.Name = "ExfilSignalBeacon"
	local beam = makePart(
		model,
		"Beam",
		CFrame.new(bellPosition.X, DECK_TOP + 32.5, bellPosition.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Vector3.new(65, 2.2, 2.2),
		Enum.Material.Neon,
		SAFE_GREEN,
		false
	)
	beam.Shape = Enum.PartType.Cylinder
	beam.Transparency = 0.55

	local board = Instance.new("BillboardGui")
	board.Name = "BeaconTag"
	board.Size = UDim2.fromOffset(140, 32)
	board.StudsOffset = Vector3.new(0, 26, 0)
	board.AlwaysOnTop = true
	board.MaxDistance = 650
	board.Parent = beam

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = UiTheme.Color.Tar
	label.BackgroundTransparency = 0.2
	label.FontFace = UiTheme.Font.Heavy
	label.TextSize = 13
	label.TextColor3 = SAFE_GREEN
	label.Text = "Pilot boat bell"
	label.Parent = board

	model.Parent = workspace
	beaconModel = model
end

local function teamCost(baseCost: number, leaving: Player?): number
	local count = 0
	for _, player in Players:GetPlayers() do
		if player ~= leaving then
			count += 1
		end
	end
	return Economy.teamCost(baseCost, math.max(1, count))
end

local function refreshPrompts(leaving: Player?)
	for inst, prompt in prompts do
		if inst.Parent then
			prompt.ActionText = `Signal Evacuation (${teamCost(promptBaseCosts[inst] or Exfil.Cost, leaving)} Team)`
		end
	end
end

local function publishRemaining()
	if not exfilActive then
		return
	end
	local alive = 0
	for _ in exfilZombies do
		alive += 1
	end
	GameState.set("ZombiesRemaining", toSpawnExfil + alive)
end

local function updateAvailability()
	local available = EscapeManager.isAvailable()
	GameState.set("ExfilAvailable", available)
	if available and not exfilActive then
		ensureBeacon()
	elseif not available then
		destroyBeacon()
	end
end

local function isAboard(player: Player): boolean
	local zone = boardingZone
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not zone or not root or not root:IsA("BasePart") then
		return false
	end
	local offset = zone.CFrame:PointToObjectSpace(root.Position)
	local half = zone.Size / 2
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

local function crewAboard(): boolean
	local standing = PlayerStateManager.getTargetablePlayers()
	for _, player in standing do
		if not isAboard(player) then
			return false
		end
	end
	return #standing > 0
end

local function finish(phase: string, message: string)
	if not exfilActive then
		return
	end
	exfilActive = false
	runToken += 1
	ZombieAI.clear()
	table.clear(exfilZombies)
	toSpawnExfil = 0
	GameState.set("ZombiesRemaining", 0)
	GameState.set("ExfilBossHP", 0)
	GameState.set("ExfilBossMaxHP", 0)
	Net.fireAll("Notify", message, if phase == "Victory" then "Round" else "Error")
	WaveManager.endMatch(phase)
end

local function spawnBoss(token: number): boolean
	local point = SpawnPicker.near(DOCK)
	if not point then
		return false
	end
	local boss = ZombieAI.spawn("ExfilBoss", math.max(1, WaveManager.getRound()), point, { skipBarricade = true })
	local humanoid = boss and boss:FindFirstChildOfClass("Humanoid")
	if not boss or not humanoid then
		return false
	end
	if bossHealth > 0 then
		humanoid.Health = math.min(bossHealth, humanoid.MaxHealth)
	end
	bossModel = boss
	bossHealth = humanoid.Health
	exfilZombies[boss] = true
	GameState.set("ExfilBossMaxHP", humanoid.MaxHealth)
	GameState.set("ExfilBossHP", math.ceil(humanoid.Health))
	humanoid.HealthChanged:Connect(function(health)
		if exfilActive and runToken == token and bossModel == boss then
			bossHealth = health
			GameState.set("ExfilBossHP", math.max(0, math.ceil(health)))
		end
	end)
	return true
end

local function spawnEscort(): boolean
	local point = SpawnPicker.nearPlayers()
	if not point then
		return false
	end
	local zombie = ZombieAI.spawn("Walker", math.max(1, WaveManager.getRound()), point, { skipBarricade = true })
	if not zombie then
		return false
	end
	exfilZombies[zombie] = true
	toSpawnExfil -= 1
	return true
end

local function runEvacuation(token: number)
	while exfilActive and runToken == token do
		if PlayerStateManager.allDown() then
			finish("GameOver", "The whole crew went down on the Fish Pier.")
			return
		end
		if bossDead then
			if crewAboard() then
				finish("Victory", "The pilot boat is leaving with the crew aboard.")
				return
			end
		else
			if not bossModel then
				spawnBoss(token)
			elseif toSpawnExfil > 0 then
				spawnEscort()
			end
			publishRemaining()
		end
		task.wait(if not bossDead and toSpawnExfil > 0 then SPAWN_GAP else 0.25)
	end
end

local function startExfil()
	if exfilActive then
		return
	end
	exfilActive = true
	runToken += 1
	for _, prompt in prompts do
		prompt.Enabled = false
	end
	for _, lamp in lamps do
		lamp.part.Transparency = 0
	end
	destroyBeacon()
	WaveManager.setPaused(true)
	ZombieAI.clear()
	table.clear(exfilZombies)
	toSpawnExfil = Exfil.HordeSize
	bossModel = nil
	bossDead = false
	bossHealth = 0

	GameState.set("ExfilBoarding", false)
	GameState.set("ExfilBossHP", 0)
	GameState.set("ExfilBossMaxHP", 0)
	closeGate()
	buildBoat()
	GameState.set("Phase", "Exfil")
	publishRemaining()
	Net.fireAll("Notify", "The pilot boat is docking. Kill the Dockyard Titan to lower the gate.", "Round")
	task.spawn(runEvacuation, runToken)
end

local function onBossKilled()
	bossModel = nil
	bossDead = true
	toSpawnExfil = 0
	openGate()
	GameState.set("ExfilBoarding", true)
	GameState.set("ExfilBossHP", 0)
	Net.fireAll("Notify", "The Titan is down. Get on the boat!", "Round")
end

local function getPromptHost(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	elseif inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function setupExfilPoint(inst: Instance)
	if not inst:IsDescendantOf(workspace) or prompts[inst] then
		return
	end
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local cost = (inst:GetAttribute("Cost") :: number?) or Exfil.Cost
	promptBaseCosts[inst] = cost
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ExfilPrompt"
	prompt.ObjectText = "Pilot Boat Signal Bell"
	prompt.ActionText = `Signal Evacuation (${teamCost(cost, nil)} Team)`
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = 0.8
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = host
	prompts[inst] = prompt
	bellPosition = bellPosition or host.Position

	local lamp = inst:FindFirstChild("SignalLamp")
	if lamp and lamp:IsA("BasePart") then
		table.insert(lamps, { part = lamp, baseTransparency = lamp.Transparency })
	end

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) or exfilActive then
			return
		end
		if not EscapeManager.isAvailable() then
			Net.fire(player, "Notify", "The bell only works once the Saltmarrow Light is lit.", "Error")
			return
		end
		local needed = teamCost(cost, nil)
		if not EconomyManager.trySpendPooled(player, needed, "Exfil") then
			Net.fire(player, "Notify", `The boat costs ${needed}. The crew has ${EconomyManager.getTeamTotal()}.`, "Error")
			return
		end
		Net.fireAll("PlayCue", "ExfilBell")
		startExfil()
	end)
end

function EscapeManager.isAvailable(): boolean
	return Exfil.isAvailable(MissionManager.isBeaconLit())
end

function EscapeManager.forceStart(): string
	if exfilActive then
		return "exfil already active"
	end
	startExfil()
	return "exfil started"
end

local function removeExfilZombie(model: Model): boolean
	if not exfilZombies[model] then
		return false
	end
	exfilZombies[model] = nil
	return true
end

function EscapeManager.init()
	CollectionService:GetInstanceAddedSignal(Tags.ExfilPoint):Connect(setupExfilPoint)
	for _, inst in CollectionService:GetTagged(Tags.ExfilPoint) do
		setupExfilPoint(inst)
	end

	ZombieAI.Died:Connect(function(model)
		if removeExfilZombie(model) and exfilActive then
			if model == bossModel then
				onBossKilled()
			end
			publishRemaining()
		end
	end)
	ZombieAI.Despawned:Connect(function(model)
		if removeExfilZombie(model) and exfilActive then
			if model == bossModel then
				bossModel = nil
			else
				toSpawnExfil += 1
			end
			publishRemaining()
		end
	end)

	MissionManager.BeaconLit:Connect(updateAvailability)
	WaveManager.RoundStarted:Connect(updateAvailability)
	Players.PlayerAdded:Connect(function()
		refreshPrompts(nil)
	end)
	Players.PlayerRemoving:Connect(refreshPrompts)

	WaveManager.MatchReset:Connect(function()
		runToken += 1
		exfilActive = false
		table.clear(exfilZombies)
		toSpawnExfil = 0
		bossModel = nil
		bossDead = false
		bossHealth = 0
		destroyBoat()
		closeGate()
		for _, prompt in prompts do
			prompt.Enabled = true
		end
		refreshPrompts(nil)
		for _, lamp in lamps do
			lamp.part.Transparency = lamp.baseTransparency
		end
		task.defer(updateAvailability)
	end)

	updateAvailability()
end

return EscapeManager
