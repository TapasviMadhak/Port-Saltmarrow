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
local UiTheme = require(Shared.UiTheme)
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
local readyToBoard = false
local runToken = 0
local exfilZombies: { [Model]: boolean } = {}
local exfilAlive = 0
local toSpawnExfil = 0
local exfilBossSpawned = false
local bossModel: Model? = nil
local exfilBeaconModel: Model? = nil
local exfilVisualsModel: Model? = nil

local function destroyVisuals()
	if exfilBeaconModel then
		exfilBeaconModel:Destroy()
		exfilBeaconModel = nil
	end
	if exfilVisualsModel then
		exfilVisualsModel:Destroy()
		exfilVisualsModel = nil
	end
end

local function destroyBeacon()
	if exfilBeaconModel then
		exfilBeaconModel:Destroy()
		exfilBeaconModel = nil
	end
end

local function makeVisualPart(parent: Instance, name: string, cf: CFrame, size: Vector3, mat: Enum.Material, color: Color3, extra: { [string]: any }?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CFrame = cf
	p.Size = size
	p.Material = mat
	p.Color = color
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if extra then
		for k, v in extra do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function ensureExfilBeacon()
	if not EscapeManager.isAvailable() or exfilActive then
		destroyBeacon()
		return
	end
	if exfilBeaconModel and exfilBeaconModel.Parent then
		return
	end
	local bellPos = if primaryBell then primaryBell.pos else Vector3.new(-36, 9, 155)
	GameState.set("ExfilBellPos", bellPos)

	local m = Instance.new("Model")
	m.Name = "ExfilSignalBeacon"
	local col = makeVisualPart(
		m,
		"Beam",
		CFrame.new(bellPos.X, 4 + 32.5, bellPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Vector3.new(65, 2.2, 2.2),
		Enum.Material.Neon,
		Color3.fromRGB(76, 212, 138),
		{ Shape = Enum.PartType.Cylinder, Transparency = 0.55 }
	)
	local bbg = Instance.new("BillboardGui")
	bbg.Name = "BeaconTag"
	bbg.Size = UDim2.fromOffset(140, 32)
	bbg.StudsOffset = Vector3.new(0, 26, 0)
	bbg.AlwaysOnTop = true
	bbg.MaxDistance = 650
	bbg.Parent = col

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(11, 22, 18)
	lbl.BackgroundTransparency = 0.2
	lbl.FontFace = UiTheme.Font.Heavy
	lbl.TextSize = 13
	lbl.TextColor3 = Color3.fromRGB(108, 240, 170)
	lbl.Text = "⚓ EXFIL BELL"
	lbl.Parent = bbg
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = lbl
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(76, 212, 138)
	stroke.Thickness = 1.5
	stroke.Parent = lbl

	m.Parent = workspace
	exfilBeaconModel = m
end

local function buildExfilVisuals(bellPos: Vector3)
	destroyVisuals()
	local m = Instance.new("Model")
	m.Name = "ExfilVisuals"

	-- 24-segment Extraction Zone Perimeter Ring (radius = Exfil.ClearRadius = 55)
	local ringY = 4.25
	local segCount = 24
	local radius = Exfil.ClearRadius
	for i = 1, segCount do
		local angle = (i / segCount) * math.pi * 2
		local nextAngle = ((i + 0.65) / segCount) * math.pi * 2
		local p1 = Vector3.new(bellPos.X + math.cos(angle) * radius, ringY, bellPos.Z + math.sin(angle) * radius)
		local p2 = Vector3.new(bellPos.X + math.cos(nextAngle) * radius, ringY, bellPos.Z + math.sin(nextAngle) * radius)
		local mid = (p1 + p2) * 0.5
		makeVisualPart(
			m,
			"ZoneRing_" .. i,
			CFrame.lookAt(mid, p2),
			Vector3.new(0.8, 0.25, (p2 - p1).Magnitude),
			Enum.Material.Neon,
			if i % 2 == 0 then Color3.fromRGB(76, 212, 138) else Color3.fromRGB(224, 178, 88),
			{ Transparency = 0.25 }
		)
	end

	-- 4 signal flares at the Fish Pier deck perimeter
	for idx, pos in {
		Vector3.new(-49, 4, 158),
		Vector3.new(-23, 4, 158),
		Vector3.new(-49, 4, 102),
		Vector3.new(-23, 4, 102),
	} do
		makeVisualPart(m, "FlareBase_" .. idx, CFrame.new(pos + Vector3.new(0, 0.4, 0)), Vector3.new(1.1, 0.8, 1.1), Enum.Material.Metal, Color3.fromRGB(46, 48, 52), { CanCollide = true })
		local tip = makeVisualPart(m, "FlareTip_" .. idx, CFrame.new(pos + Vector3.new(0, 1.1, 0)), Vector3.new(0.65, 0.65, 0.65), Enum.Material.Neon, Color3.fromRGB(90, 245, 160))
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(90, 245, 160)
		pl.Brightness = 2
		pl.Range = 20
		pl.Parent = tip
	end

	-- Pilot Rescue Boat moored off the end of the Fish Pier + boarding gangplank
	local boatWaterline = Vector3.new(bellPos.X, 0, bellPos.Z + 18)
	local boatCf = CFrame.lookAt(boatWaterline, boatWaterline + Vector3.new(30, 0, 0))
	local boat = Instance.new("Model")
	boat.Name = "PilotBoat_Rescue"
	boat.Parent = m

	makeVisualPart(boat, "Hull", boatCf * CFrame.new(0, 1.0, 0), Vector3.new(12, 5.4, 34), Enum.Material.WoodPlanks, Color3.fromRGB(58, 72, 86), { CanCollide = true })
	makeVisualPart(boat, "BootStripe", boatCf * CFrame.new(0, 0.2, 0), Vector3.new(12.2, 0.7, 34.2), Enum.Material.WoodPlanks, Color3.fromRGB(142, 62, 54))
	makeVisualPart(boat, "Deck", boatCf * CFrame.new(0, 3.8, 0), Vector3.new(11.2, 0.4, 33.2), Enum.Material.WoodPlanks, Color3.fromRGB(116, 98, 78), { CanCollide = true })
	makeVisualPart(boat, "Wheelhouse", boatCf * CFrame.new(0, 6.8, 3), Vector3.new(7.4, 5.6, 9), Enum.Material.WoodPlanks, Color3.fromRGB(214, 212, 204), { CanCollide = true })
	makeVisualPart(boat, "WheelhouseRoof", boatCf * CFrame.new(0, 9.8, 3), Vector3.new(8.2, 0.4, 10.2), Enum.Material.WoodPlanks, Color3.fromRGB(42, 38, 36))
	local win = makeVisualPart(boat, "CabinGlass", boatCf * CFrame.new(0, 7.6, 3), Vector3.new(7.5, 1.8, 7.6), Enum.Material.Neon, Color3.fromRGB(255, 214, 152), { Transparency = 0.2 })
	local cabinLight = Instance.new("PointLight")
	cabinLight.Color = Color3.fromRGB(255, 214, 152)
	cabinLight.Brightness = 2
	cabinLight.Range = 36
	cabinLight.Parent = win

	makeVisualPart(boat, "RescueMast", boatCf * CFrame.new(0, 14, -7), Vector3.new(0.6, 12, 0.6), Enum.Material.WoodPlanks, Color3.fromRGB(128, 116, 100))
	makeVisualPart(boat, "NavGreen", boatCf * CFrame.new(-3.8, 10.2, 0), Vector3.new(0.8, 0.8, 0.8), Enum.Material.Neon, Color3.fromRGB(80, 255, 130))
	makeVisualPart(boat, "NavRed", boatCf * CFrame.new(3.8, 10.2, 0), Vector3.new(0.8, 0.8, 0.8), Enum.Material.Neon, Color3.fromRGB(255, 80, 80))

	local plankStart = Vector3.new(bellPos.X, 4.1, 159.5)
	local plankEnd = Vector3.new(bellPos.X, 4.0, bellPos.Z + 12.2)
	makeVisualPart(
		m,
		"BoardingGangplank",
		CFrame.lookAt((plankStart + plankEnd) * 0.5, plankEnd),
		Vector3.new(5.5, 0.4, (plankEnd - plankStart).Magnitude + 1.5),
		Enum.Material.WoodPlanks,
		Color3.fromRGB(128, 106, 82),
		{ CanCollide = true }
	)

	m.Parent = workspace
	exfilVisualsModel = m
end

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
	local available = EscapeManager.isAvailable()
	GameState.set("ExfilAvailable", available)
	if available and not exfilActive then
		ensureExfilBeacon()
	elseif not available then
		destroyBeacon()
	end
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
	local quayNear: { { part: BasePart, dist: number } } = {}
	local scored: { { part: BasePart, dist: number } } = {}
	for _, pt in points do
		if pt:IsA("BasePart") then
			local dist = (pt.Position - targetPos).Magnitude
			local entry = { part = pt, dist = dist }
			table.insert(scored, entry)
			if MapService.getZone(pt) == "2" and dist <= 120 then
				table.insert(quayNear, entry)
			end
		end
	end
	local candidates = if #quayNear > 0 then quayNear else scored
	if #candidates == 0 then
		return nil
	end
	table.sort(candidates, function(a, b)
		return a.dist < b.dist
	end)
	local pool = math.min(4, #candidates)
	return candidates[math.random(1, pool)].part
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

local function finishVictory(msg: string?)
	if not exfilActive then
		return
	end
	exfilActive = false
	readyToBoard = false
	runToken += 1
	for _, prompt in prompts do
		prompt.Enabled = false
	end
	ZombieAI.clear()
	destroyVisuals()
	GameState.set("ZombiesRemaining", 0)
	GameState.set("ExfilBossHP", 0)
	GameState.set("ExfilBossMaxHP", 0)
	GameState.set("MissionText", "EVACUATION COMPLETE!")
	GameState.set("StageDirectorText", "FINAL STAGE: Evacuation complete! Escaped Port Saltmarrow!")
	Net.fireAll("Notify", msg or "EVACUATION COMPLETE — You escaped Port Saltmarrow!", "Round")
	WaveManager.endMatch("Victory")
end

local function finishFailure(reason: string)
	if not exfilActive then
		return
	end
	exfilActive = false
	readyToBoard = false
	runToken += 1
	ZombieAI.clear()
	destroyVisuals()
	GameState.set("ExfilBossHP", 0)
	GameState.set("ExfilBossMaxHP", 0)
	Net.fireAll("Notify", reason, "Error")
	WaveManager.endMatch("GameOver")
end

local function startExfil(bellPos: Vector3)
	if exfilActive then
		return
	end
	exfilActive = true
	readyToBoard = false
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
	local lastAwayWarning = 0

	GameState.set("ExfilBellPos", bellPos)
	GameState.set("ExfilBossHP", 0)
	GameState.set("ExfilBossMaxHP", 0)
	buildExfilVisuals(bellPos)

	GameState.set("Phase", "Exfil")
	GameState.set("ExfilEndsAt", endsAt)
	GameState.set("MissionText", "EVACUATE: Defeat the Dockyard Titan & hold the Fish Pier!")
	publishExfilRemaining()
	MissionManager.updateStageDirector()
	Net.fireAll("Notify", "PILOT BOAT SIGNALED! Defeat the Dockyard Titan & hold the Fish Pier!", "Round")

	task.spawn(function()
		while exfilActive and runToken == token do
			if PlayerStateManager.allDown() then
				finishFailure("Crew lost on the Fish Pier!")
				return
			end

			local serverNow = workspace:GetServerTimeNow()
			if serverNow >= endsAt then
				if exfilBossSpawned and bossModel == nil and playerNearBell(bellPos) then
					finishVictory("PILOT BOAT DEPARTING — Crew extracted from the Fish Pier!")
				elseif bossModel ~= nil or not exfilBossSpawned then
					finishFailure("Evacuation failed — the Dockyard Titan was not defeated in time!")
				else
					finishFailure("Evacuation failed — you were too far from the Fish Pier when the Pilot Boat departed!")
				end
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
						local hum = boss:FindFirstChildOfClass("Humanoid")
						if hum then
							GameState.set("ExfilBossMaxHP", hum.MaxHealth)
							GameState.set("ExfilBossHP", hum.Health)
							hum.HealthChanged:Connect(function(hp)
								if exfilActive and runToken == token then
									GameState.set("ExfilBossHP", math.max(0, math.ceil(hp)))
								end
							end)
						end
						publishExfilRemaining()
						MissionManager.updateStageDirector()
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

			-- Keep Exfil zombies near the Fish Pier; despawn/requeue any stragglers trapped far away.
			for z in table.clone(exfilZombies) do
				local zRoot = z:FindFirstChild("HumanoidRootPart")
				if zRoot and zRoot:IsA("BasePart") and (zRoot.Position - bellPos).Magnitude > 135 then
					ZombieAI.despawn(z)
				end
			end

			if not playerNearBell(bellPos) and os.clock() - lastAwayWarning >= 8 then
				lastAwayWarning = os.clock()
				Net.fireAll("Notify", "⚠ RETURN TO THE FISH PIER! The Pilot Boat cannot extract you outside the pier!", "Error")
			end

			if exfilBossSpawned and bossModel == nil and toSpawnExfil == 0 and exfilAlive == 0 then
				if playerNearBell(bellPos) then
					finishVictory()
					return
				elseif not clearedAnnounced then
					clearedAnnounced = true
					readyToBoard = true
					for _, prompt in prompts do
						prompt.ActionText = "Board Pilot Boat (Escape Now!)"
						prompt.HoldDuration = 0.25
						prompt.Enabled = true
					end
					GameState.set("MissionText", "Fish Pier clear! Gather at the Rescue Bell to board the Pilot Boat!")
					GameState.set(
						"StageDirectorText",
						"FINAL STAGE: Hostiles cleared! Gather at the Fish Pier Bell to board the Pilot Boat!"
					)
					MissionManager.updateStageDirector()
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
		GameState.set("ExfilBellPos", host.Position)
	end

	local lamp = inst:FindFirstChild("SignalLamp")
	if lamp and lamp:IsA("BasePart") then
		table.insert(lamps, { part = lamp, baseTransparency = lamp.Transparency })
	end

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if exfilActive then
			if readyToBoard then
				finishVictory()
			end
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
		if WaveManager.isWaveActive() then
			Net.fire(
				player,
				"Notify",
				string.format("Clear the current wave before calling Exfil! (%d hostiles left)", WaveManager.getRemainingCount()),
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
				GameState.set("ExfilBossHP", 0)
				Net.fireAll("Notify", "DOCKYARD TITAN DEFEATED! Clear remaining hostiles & hold the Fish Pier!", "Round")
			end
			publishExfilRemaining()
			MissionManager.updateStageDirector()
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
					GameState.set("ExfilBossHP", 0)
				else
					toSpawnExfil += 1
				end
			end
			publishExfilRemaining()
			MissionManager.updateStageDirector()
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
		readyToBoard = false
		table.clear(exfilZombies)
		exfilAlive = 0
		toSpawnExfil = 0
		exfilBossSpawned = false
		bossModel = nil
		destroyVisuals()
		GameState.set("ExfilBossHP", 0)
		GameState.set("ExfilBossMaxHP", 0)
		for _, prompt in prompts do
			prompt.HoldDuration = 0.8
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
