--!strict
-- Pilot Boat evacuation at ExfilPoint_FishPier: team-pooled trigger available strictly once the
-- Saltmarrow Light is lit, spawns ExfilBoss + horde on a 90s timer, and resolves Victory or
-- GameOver cleanly through WaveManager.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Tags = require(Shared.Tags)
local Economy = require(Shared.Config.Economy)
local Exfil = require(Shared.Config.Exfil)
local GameState = require(script.Parent.GameState)
local MapService = require(script.Parent.MapService)
local EconomyManager = require(script.Parent.EconomyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local ZombieAI = require(script.Parent.ZombieAI)
local WaveManager = require(script.Parent.WaveManager)
local MissionManager = require(script.Parent.MissionManager)

local MAX_CONCURRENT_EXFIL = 24

local EscapeManager = {}

local prompts: { [Instance]: ProximityPrompt } = {}
local promptBaseCosts: { [Instance]: number } = {}
local lamps: { { part: BasePart, baseTransparency: number } } = {}
local primaryBell: { inst: Instance, pos: Vector3 }? = nil

local exfilActive = false
local runToken = 0
local exfilZombies: { [Model]: boolean } = {}
local exfilAlive = 0
local toSpawnExfil = 0
local exfilBossSpawned = false
local bossModel: Model? = nil

local function activePlayerCount(leaving: Player?): number
	local count = 0
	for _, p in Players:GetPlayers() do
		if p ~= leaving then
			count += 1
		end
	end
	return math.max(1, count)
end

local function refreshExfilPrompts(leaving: Player?)
	local pc = activePlayerCount(leaving)
	for inst, prompt in prompts do
		if inst.Parent then
			local baseCost = promptBaseCosts[inst] or Exfil.Cost
			local needed = Economy.teamCost(baseCost, pc)
			prompt.ActionText = string.format("Signal Evacuation ($%d Team)", needed)
		end
	end
end

local function publishExfilRemaining()
	if exfilActive then
		GameState.set("ZombiesRemaining", toSpawnExfil + exfilAlive)
	end
end

local function getPromptHost(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	elseif inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

function EscapeManager.isAvailable(): boolean
	return Exfil.isAvailable(MissionManager.isBeaconLit())
end

local function updateAvailability()
	GameState.set("ExfilAvailable", EscapeManager.isAvailable())
	MissionManager.updateStageDirector()
end

local function pickSpawnNear(targetPos: Vector3): BasePart?
	local points = MapService.getActive(Tags.SpawnPoint)
	if #points == 0 then
		local map = MapService.getMap()
		for _, inst in CollectionService:GetTagged(Tags.SpawnPoint) do
			if not map or inst:IsDescendantOf(map) then
				table.insert(points, inst)
			end
		end
	end
	local scored: { { part: BasePart, dist: number } } = {}
	for _, pt in points do
		if pt:IsA("BasePart") then
			table.insert(scored, { part = pt, dist = (pt.Position - targetPos).Magnitude })
		end
	end
	if #scored == 0 then
		return nil
	end
	table.sort(scored, function(a, b)
		return a.dist < b.dist
	end)
	local pool = math.min(5, #scored)
	return scored[math.random(1, pool)].part
end

local function playerNearBell(bellPos: Vector3): boolean
	for _, player in PlayerStateManager.getTargetablePlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			if (root.Position - bellPos).Magnitude <= Exfil.ClearRadius then
				return true
			end
		end
	end
	return false
end

local function startExfil(bellPos: Vector3)
	if exfilActive then
		return
	end
	exfilActive = true
	runToken += 1
	local token = runToken
	table.clear(exfilZombies)
	exfilAlive = 0

	for _, prompt in prompts do
		prompt.Enabled = false
	end
	for _, lamp in lamps do
		lamp.part.Transparency = 0
	end

	WaveManager.setPaused(true)
	local round = math.max(1, WaveManager.getRound())
	local endsAt = workspace:GetServerTimeNow() + Exfil.Countdown
	exfilBossSpawned = false
	bossModel = nil
	toSpawnExfil = Exfil.HordeSize
	local clearedAnnounced = false

	GameState.set("Phase", "Exfil")
	GameState.set("ExfilEndsAt", endsAt)
	GameState.set("MissionText", "EVACUATE: Defeat the Dockyard Titan & clear the Fish Pier!")
	publishExfilRemaining()
	MissionManager.updateStageDirector()
	Net.fireAll("Notify", "PILOT BOAT SIGNALED! Defeat the Dockyard Titan & clear the Fish Pier!", "Round")

	task.spawn(function()
		while exfilActive and runToken == token do
			if PlayerStateManager.allDown() then
				exfilActive = false
				WaveManager.endMatch("GameOver")
				return
			end

			local serverNow = workspace:GetServerTimeNow()
			if serverNow >= endsAt then
				exfilActive = false
				ZombieAI.clear()
				Net.fireAll("Notify", "Evacuation failed — the Pilot Boat departed without you!", "Error")
				WaveManager.endMatch("GameOver")
				return
			end

			if not exfilBossSpawned then
				local pt = pickSpawnNear(bellPos)
				if pt then
					local boss = ZombieAI.spawn("ExfilBoss", round, pt, { skipBarricade = true })
					if boss then
						exfilBossSpawned = true
						bossModel = boss
						exfilZombies[boss] = true
						exfilAlive += 1
						publishExfilRemaining()
					end
				end
			end

			if toSpawnExfil > 0 and exfilAlive < MAX_CONCURRENT_EXFIL then
				local pt = pickSpawnNear(bellPos)
				if pt then
					local z = ZombieAI.spawn("Walker", round, pt, { skipBarricade = true })
					if z then
						toSpawnExfil -= 1
						exfilZombies[z] = true
						exfilAlive += 1
						publishExfilRemaining()
						task.wait(0.55)
						continue
					end
				end
			end

			if exfilBossSpawned and toSpawnExfil == 0 and exfilAlive == 0 then
				if playerNearBell(bellPos) then
					exfilActive = false
					ZombieAI.clear()
					GameState.set("ZombiesRemaining", 0)
					GameState.set("MissionText", "EVACUATION COMPLETE!")
					GameState.set("StageDirectorText", "FINAL STAGE: Evacuation complete! Escaped Port Saltmarrow!")
					Net.fireAll("Notify", "EVACUATION COMPLETE — You escaped Port Saltmarrow!", "Round")
					WaveManager.endMatch("Victory")
					return
				elseif not clearedAnnounced then
					clearedAnnounced = true
					GameState.set("MissionText", "Fish Pier clear! Gather at the Rescue Bell to board the Pilot Boat!")
					GameState.set(
						"StageDirectorText",
						"FINAL STAGE: Hostiles cleared! Gather at the Fish Pier Bell to board the Pilot Boat!"
					)
					Net.fireAll("Notify", "Hostiles cleared! Gather at the Fish Pier Bell to board the Pilot Boat!", "Info")
				end
			end

			task.wait(0.35)
		end
	end)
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
	local initialNeeded = Economy.teamCost(cost, activePlayerCount(nil))
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ExfilPrompt"
	prompt.ObjectText = "Pilot Boat Signal Bell"
	prompt.ActionText = string.format("Signal Evacuation ($%d Team)", initialNeeded)
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = 0.8
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = host
	prompts[inst] = prompt

	if not primaryBell then
		primaryBell = { inst = inst, pos = host.Position }
	end

	local lamp = inst:FindFirstChild("SignalLamp")
	if lamp and lamp:IsA("BasePart") then
		table.insert(lamps, { part = lamp, baseTransparency = lamp.Transparency })
	end

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) or exfilActive then
			return
		end
		if not EscapeManager.isAvailable() then
			Net.fire(
				player,
				"Notify",
				"Evacuation locked — reach the Saltmarrow Lighthouse [Zone 6], insert all 3 Fuses, and ignite the Beacon first!",
				"Error"
			)
			return
		end
		local needed = Economy.teamCost(cost, activePlayerCount(nil))
		if not EconomyManager.trySpendPooled(player, needed, "Exfil") then
			Net.fire(
				player,
				"Notify",
				string.format(
					"Team needs $%d pooled credits (have $%d) to signal the Pilot Boat!",
					needed,
					EconomyManager.getTeamTotal()
				),
				"Error"
			)
			return
		end
		startExfil(host.Position)
	end)
end

-- Testing hook (DevCommands "exfil").
function EscapeManager.forceStart(player: Player?): string
	if exfilActive then
		return "exfil already active"
	end
	local pos = if primaryBell
		then primaryBell.pos
		elseif player and player.Character and player.Character:FindFirstChild("HumanoidRootPart") then (player.Character:FindFirstChild(
			"HumanoidRootPart"
		) :: BasePart).Position
		else Vector3.new(-36, 10, 155)
	startExfil(pos)
	return "exfil started"
end

function EscapeManager.init()
	CollectionService:GetInstanceAddedSignal(Tags.ExfilPoint):Connect(setupExfilPoint)
	for _, inst in CollectionService:GetTagged(Tags.ExfilPoint) do
		setupExfilPoint(inst)
	end

	ZombieAI.Died:Connect(function(model)
		if exfilZombies[model] then
			exfilZombies[model] = nil
			exfilAlive = math.max(0, exfilAlive - 1)
			if model == bossModel then
				bossModel = nil
			end
			publishExfilRemaining()
		end
	end)

	ZombieAI.Despawned:Connect(function(model)
		if exfilZombies[model] then
			exfilZombies[model] = nil
			exfilAlive = math.max(0, exfilAlive - 1)
			if exfilActive then
				if model == bossModel then
					bossModel = nil
					exfilBossSpawned = false
				else
					toSpawnExfil += 1
				end
			end
			publishExfilRemaining()
		end
	end)

	MissionManager.BeaconLit:Connect(updateAvailability)
	MapService.ZoneUnlocked:Connect(updateAvailability)
	WaveManager.RoundStarted:Connect(updateAvailability)
	Players.PlayerAdded:Connect(function()
		refreshExfilPrompts(nil)
	end)
	Players.PlayerRemoving:Connect(function(leaving)
		refreshExfilPrompts(leaving)
	end)

	WaveManager.MatchReset:Connect(function()
		runToken += 1
		exfilActive = false
		table.clear(exfilZombies)
		exfilAlive = 0
		toSpawnExfil = 0
		exfilBossSpawned = false
		bossModel = nil
		for _, prompt in prompts do
			prompt.Enabled = true
		end
		refreshExfilPrompts(nil)
		for _, lamp in lamps do
			lamp.part.Transparency = lamp.baseTransparency
		end
		task.defer(updateAvailability)
	end)

	updateAvailability()
end

return EscapeManager
