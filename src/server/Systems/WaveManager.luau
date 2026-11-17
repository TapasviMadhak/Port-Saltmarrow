-- Infinite round loop: intermission -> spawn the round's zombies from active spawn points -> round
-- cleared when every zombie of the round is dead -> survival bonus -> next round.
-- Every 5th round is special (Waves.specialType): a hellhound round, or a normal round plus a Brute.
-- If every player is down, the match ends (MatchEnded) and resets after a short delay.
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
local GameState = require(script.Parent.GameState)
local MapService = require(script.Parent.MapService)
local EconomyManager = require(script.Parent.EconomyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local ZombieAI = require(script.Parent.ZombieAI)
local BarricadeManager = require(script.Parent.BarricadeManager)

local RESET_DELAY = 10

local WaveManager = {}

WaveManager.RoundStarted = Signal.new() -- (round)
WaveManager.RoundEnded = Signal.new() -- (round)
WaveManager.SpecialRoundCleared = Signal.new() -- (round, lastKillPosition) DropManager gives Max Ammo here
WaveManager.MatchEnded = Signal.new() -- (roundsSurvived)
WaveManager.MatchReset = Signal.new() -- () every system restores its starting state

local round = 0
local paused = false
local forcedEndPhase: string? = nil
local toSpawn = 0
local waveZombies: { [Model]: boolean } = {}
local aliveCount = 0
local lastKillPosition: Vector3? = nil

local function publish()
	if paused then
		return
	end
	GameState.set("ZombiesRemaining", toSpawn + aliveCount)
end

local function forget(model: Model): boolean
	if waveZombies[model] then
		waveZombies[model] = nil
		aliveCount -= 1
		return true
	end
	return false
end

-- Prefer spawn points close to living players so zombies arrive quickly.
local function pickSpawnPoint(): BasePart?
	local points = MapService.getActive(Tags.SpawnPoint)
	if #points == 0 then
		return nil
	end
	local targets = PlayerStateManager.getTargetablePlayers()
	local scored = {}
	for _, point in points do
		if point:IsA("BasePart") then
			local nearest = math.huge
			for _, player in targets do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root then
					nearest = math.min(nearest, (root.Position - point.Position).Magnitude)
				end
			end
			table.insert(scored, { point = point, distance = nearest })
		end
	end
	table.sort(scored, function(a, b)
		return a.distance < b.distance
	end)
	local pool = math.min(#scored, 4)
	if pool == 0 then
		return nil
	end
	return scored[math.random(1, pool)].point
end

local function spawnWaveZombie(typeName: string): boolean
	local point = pickSpawnPoint()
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

-- Testing hook (DevCommands): the next round to start will be `n`.
function WaveManager.setNextRound(n: number)
	round = math.max(0, math.floor(n) - 1)
end

function WaveManager.getRound(): number
	return round
end

-- Pauses new spawns (zombies already alive keep fighting) and pauses intermission progression. Used by Exfil.
function WaveManager.setPaused(value: boolean)
	paused = value
end

-- Ends the current match cleanly as "Victory" or "GameOver" (used by EscapeManager).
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

-- Returns false if the team wiped or the match ended externally during the round.
local function runRound(): boolean
	round += 1
	GameState.set("Round", round)
	GameState.set("Phase", "Round")
	EconomyManager.resetRoundCaps()
	WaveManager.RoundStarted:Fire(round)

	local special = Waves.specialType(round)
	local typeName = if special == "Hellhound" then "Hellhound" else "Walker"
	toSpawn = Waves.zombieCount(round, #Players:GetPlayers())
	if special == "Hellhound" then
		toSpawn = math.max(4, math.floor(toSpawn * 0.5))
	end
	local bruteAt = if special == "Brute" then math.max(1, math.floor(toSpawn / 2)) else -1
	local spawned = 0
	lastKillPosition = nil
	Net.fireAll("Notify", if special then `Round {round} - {special}!` else `Round {round}`, "Round")
	publish()

	while toSpawn > 0 or aliveCount > 0 do
		if forcedEndPhase or PlayerStateManager.allDown() then
			return false
		end
		if not paused and toSpawn > 0 and aliveCount < Waves.MaxAlive then
			if spawnWaveZombie(typeName) then
				toSpawn -= 1
				spawned += 1
				if spawned == bruteAt then
					spawnWaveZombie("Brute")
				end
				publish()
				task.wait(Waves.spawnInterval(round, #Players:GetPlayers()) * (if typeName == "Hellhound" then 1.5 else 1))
			else
				task.wait(1)
			end
		else
			task.wait(0.25)
		end
	end

	if special and lastKillPosition then
		WaveManager.SpecialRoundCleared:Fire(round, lastKillPosition)
	end
	return true
end

local function waitForPlayers()
	while #PlayerStateManager.getTargetablePlayers() == 0 do
		task.wait(1)
	end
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
	aliveCount = 0
	toSpawn = 0
	round = 0
	paused = false
	forcedEndPhase = nil
	GameState.reset()
	MapService.resetZones()
	MapService.setPower(false)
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
			publish()
		end
	end)
	ZombieAI.Despawned:Connect(function(model)
		if forget(model) then
			toSpawn += 1 -- stuck zombie: respawn it somewhere else
			publish()
		end
	end)
end

function WaveManager.start()
	while true do
		waitForPlayers()
		GameState.set("Phase", "Intermission")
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
			if not waitInterruptible(Waves.IntermissionTime, true) then
				break
			end
		end

		GameState.set("Phase", forcedEndPhase or "GameOver")
		WaveManager.MatchEnded:Fire(round)
		Net.fireAll("GameOver", buildGameOverSummary())
		task.wait(RESET_DELAY)
		resetMatch()
	end
end

return WaveManager
