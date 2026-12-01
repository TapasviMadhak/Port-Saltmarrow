
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Signal = require(Shared.Signal)
local Tags = require(Shared.Tags)
local Types = require(Shared.Types)
local Perks = require(Shared.Config.Perks)
local Waves = require(Shared.Config.Waves)
local Economy = require(Shared.Config.Economy)
local Zombies = require(Shared.Config.Zombies)
local GameState = require(script.Parent.GameState)
local MapService = require(script.Parent.MapService)
local EconomyManager = require(script.Parent.EconomyManager)
local LobbyManager = require(script.Parent.LobbyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local ZombieAI = require(script.Parent.ZombieAI)
local SpawnPicker = require(script.Parent.SpawnPicker)
local BarricadeManager = require(script.Parent.BarricadeManager)

local RESET_DELAY = 10
local RESTART = "Restart"

local WaveManager = {}

WaveManager.RoundStarted = Signal.new()
WaveManager.RoundEnded = Signal.new()
WaveManager.ZoneWaveCleared = Signal.new()
WaveManager.RemainingChanged = Signal.new()
WaveManager.SpecialRoundCleared = Signal.new()
WaveManager.MatchEnded = Signal.new()
WaveManager.MatchReset = Signal.new()

local round = 0
local paused = false
local forcedEndPhase: string? = nil
local toSpawn = 0
local waveZombies: { [Model]: boolean } = {}
local aliveCount = 0
local lastKillPosition: Vector3? = nil
local lastActionClock = 0
local zoneWaveCleared: { [string]: boolean } = {}
local clearedNewZone = false
local waveZones: { [string]: boolean } = {}
local waveSize = 0

local function getCurrentStageZone(): string
	if not MapService.isZoneUnlocked("2") then
		return "1"
	elseif not MapService.isZoneUnlocked("5") then
		return "2"
	elseif not MapService.isZoneUnlocked("3") then
		return "5"
	elseif not MapService.isZoneUnlocked("4") then
		return "3"
	elseif not MapService.isZoneUnlocked("6") then
		return "4"
	else
		return "6"
	end
end

local function publishZoneWaveState()
	local list = {}
	for z, cleared in zoneWaveCleared do
		if cleared then
			table.insert(list, z)
		end
	end
	table.sort(list)
	GameState.set("ClearedZoneWaves", table.concat(list, ","))
	local stageZone = getCurrentStageZone()
	GameState.set("CurrentZoneWaveCleared", zoneWaveCleared[stageZone] == true)
end

local function publish()
	if paused then
		return
	end
	local rem = toSpawn + aliveCount
	GameState.set("ZombiesRemaining", rem)
	WaveManager.RemainingChanged:Fire(rem)
end

function WaveManager.isWaveActive(): boolean
	return GameState.get("Phase") == "Round" and (toSpawn + aliveCount) > 0
end

function WaveManager.getRemainingCount(): number
	return toSpawn + aliveCount
end

function WaveManager.isZoneWaveCleared(zone: string?): boolean
	return zone == nil or zoneWaveCleared[zone] == true
end

function WaveManager.markZoneWavesCleared(zones: { string })
	for _, z in zones do
		zoneWaveCleared[z] = true
	end
	publishZoneWaveState()
end

function WaveManager.markAllZoneWavesCleared()
	WaveManager.markZoneWavesCleared({ "1", "2", "3", "4", "5", "6" })
end

function WaveManager.waveCountsFor(zone: string): boolean
	return waveZones[zone] == true
end

function WaveManager.restart()
	forcedEndPhase = RESTART
end

local function forget(model: Model): boolean
	if waveZombies[model] then
		waveZombies[model] = nil
		aliveCount -= 1
		return true
	end
	return false
end

local function spawnWaveZombie(typeName: string): boolean
	local point = SpawnPicker.nearPlayers()
	if not point then
		return false
	end
	local zombie = ZombieAI.spawn(typeName, round, point)
	if not zombie then
		return false
	end
	waveZombies[zombie] = true
	aliveCount += 1
	return true
end

function WaveManager.setNextRound(n: number)
	round = math.max(0, math.floor(n) - 1)
end

function WaveManager.getRound(): number
	return round
end

function WaveManager.setPaused(value: boolean)
	paused = value
end

function WaveManager.endMatch(phase: string)
	if forcedEndPhase then
		return
	end
	forcedEndPhase = phase
end

local function waitInterruptible(seconds: number, holdWhilePaused: boolean): boolean
	local deadline = os.clock() + seconds
	while os.clock() < deadline or (holdWhilePaused and paused) do
		if forcedEndPhase or PlayerStateManager.allDown() then
			return false
		end
		task.wait(0.25)
	end
	return not forcedEndPhase and not PlayerStateManager.allDown()
end

local function runRound(): boolean
	round += 1
	local special = Waves.specialType(round)
	local typeName = if special == "Hellhound" then "Hellhound" else "Walker"
	toSpawn = Waves.zombieCount(round, #Players:GetPlayers())
	if special == "Hellhound" then
		toSpawn = math.max(4, math.floor(toSpawn * 0.5))
	end
	local bruteAt = -1
	if special == "Brute" then
		bruteAt = math.max(1, math.floor(toSpawn / 2))
		toSpawn += 1
	end
	local spawned = 0
	waveSize = toSpawn
	table.clear(waveZones)
	lastKillPosition = nil
	lastActionClock = os.clock()
	local enraged = false
	for _, z in { "1", "2", "3", "4", "5", "6" } do
		if MapService.isZoneUnlocked(z) then
			waveZones[z] = true
		end
	end

	GameState.set("Round", round)
	GameState.set("Phase", "Round")
	EconomyManager.resetRoundCaps()
	publish()
	publishZoneWaveState()
	WaveManager.RoundStarted:Fire(round)
	Net.fireAll("Notify", if special then `Round {round} - {special}!` else `Round {round}`, "Round")

	while toSpawn > 0 or aliveCount > 0 do
		if forcedEndPhase or PlayerStateManager.allDown() then
			return false
		end
		if not paused and toSpawn == 0 and aliveCount > 0 and aliveCount <= 3 and not enraged and os.clock() - lastActionClock >= Waves.StragglerEnrageDelay then
			enraged = true
			ZombieAI.enrageRemaining(Waves.StragglerEnrageSpeed)
			Net.fireAll("PlayCue", "Enraged")
			Net.fireAll("Notify", "Remaining hostiles enraged — finish the wave!", "Info")
		end
		if not paused and toSpawn > 0 and aliveCount < Zombies.MaxAlive then
			if spawnWaveZombie(if spawned + 1 == bruteAt then "Brute" else typeName) then
				toSpawn -= 1
				spawned += 1
				lastActionClock = os.clock()
				publish()
				task.wait(Waves.spawnInterval(round, #Players:GetPlayers()) * (if typeName == "Hellhound" then 1.5 else 1))
			else
				task.wait(1)
			end
		else
			task.wait(0.25)
		end
	end

	clearedNewZone = false
	for z in waveZones do
		if not zoneWaveCleared[z] then
			clearedNewZone = true
		end
		zoneWaveCleared[z] = true
	end
	GameState.set("ZombiesRemaining", 0)
	publishZoneWaveState()
	WaveManager.ZoneWaveCleared:Fire(round)

	if special and lastKillPosition then
		WaveManager.SpecialRoundCleared:Fire(round, lastKillPosition)
	end
	return true
end

local function buildGameOverSummary(): Types.GameOverSummary
	local playerStats: { Types.GameOverPlayerStats } = {}
	for _, p in Players:GetPlayers() do
		local ls = p:FindFirstChild("leaderstats")
		local killsVal = ls and ls:FindFirstChild("Kills")
		table.insert(playerStats, {
			Name = p.DisplayName,
			Kills = if killsVal and killsVal:IsA("IntValue") then killsVal.Value else 0,
			Headshots = (p:GetAttribute("Headshots") :: number?) or 0,
			Downs = (p:GetAttribute("Downs") :: number?) or 0,
			Revives = (p:GetAttribute("Revives") :: number?) or 0,
		})
	end
	return {
		RoundsSurvived = round,
		Players = playerStats,
	}
end

local function resetMatch()
	ZombieAI.clear()
	table.clear(waveZombies)
	table.clear(zoneWaveCleared)
	aliveCount = 0
	toSpawn = 0
	round = 0
	paused = false
	forcedEndPhase = nil
	GameState.reset()
	MapService.resetZones()
	MapService.setPower(false)
	publishZoneWaveState()
	BarricadeManager.repairAll()
	for _, player in Players:GetPlayers() do
		for perkId in Perks do
			player:SetAttribute("Perk_" .. perkId, false)
		end
		player:SetAttribute("Downed", false)
		player:SetAttribute("BleedOutEndsAt", 0)
		player:SetAttribute("SelfReviving", false)
		EconomyManager.resetPlayer(player)
	end
	WaveManager.MatchReset:Fire()
	for _, player in Players:GetPlayers() do
		task.spawn(function()
			player:LoadCharacter()
		end)
	end
end

function WaveManager.init()
	ZombieAI.Died:Connect(function(model, _killer, _headshot, _typeName, position)
		if forget(model) then
			lastKillPosition = position
			lastActionClock = os.clock()
			publish()
		end
	end)
	ZombieAI.Despawned:Connect(function(model)
		if forget(model) then
			toSpawn += 1
			publish()
		end
	end)
	MapService.ZoneUnlocked:Connect(function(zone)
		if GameState.get("Phase") == "Round" and toSpawn + aliveCount >= waveSize * Waves.MidWaveCreditFraction then
			waveZones[zone] = true
		end
		publishZoneWaveState()
	end)
end

function WaveManager.start()
	while true do
		LobbyManager.waitForStart()
		GameState.set("Phase", "Intermission")
		GameState.set("NextWaveAt", workspace:GetServerTimeNow() + Waves.FirstIntermission)
		waitInterruptible(Waves.FirstIntermission, true)

		while not forcedEndPhase do
			if not runRound() or forcedEndPhase then
				break
			end
			WaveManager.RoundEnded:Fire(round)
			for _, player in Players:GetPlayers() do
				if PlayerStateManager.isDowned(player) then
					PlayerStateManager.revive(player, nil)
				elseif not PlayerStateManager.isAlive(player) then
					task.spawn(function()
						player:LoadCharacter()
					end)
				end
			end
			for _, player in PlayerStateManager.getTargetablePlayers() do
				EconomyManager.add(player, Economy.roundSurvivalBonus(round), "RoundSurvived", true)
			end
			GameState.set("Phase", "Intermission")
			local breather = if clearedNewZone then Waves.ObjectiveBreak else Waves.IntermissionTime
			GameState.set("NextWaveAt", workspace:GetServerTimeNow() + breather)
			if clearedNewZone then
				Net.fireAll("Notify", `Wave cleared. You have {breather} seconds before the next one: go for the objective.`, "Round")
			end
			if not waitInterruptible(breather, true) then
				break
			end
		end

		if forcedEndPhase ~= RESTART then
			GameState.set("Phase", forcedEndPhase or "GameOver")
			WaveManager.MatchEnded:Fire(round)
			Net.fireAll("GameOver", buildGameOverSummary())
			task.wait(RESET_DELAY)
		end
		resetMatch()
	end
end

return WaveManager
