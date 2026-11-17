-- Credits (spendable in-run cash), kills and headshots. The only place credits change.
-- leaderstats.Credits / leaderstats.Kills replicate to everyone; Headshots/Revives are attributes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Signal = require(Shared.Signal)
local GameState = require(script.Parent.GameState)

local EconomyManager = {}

EconomyManager.CreditsChanged = Signal.new() -- (player, newValue, delta, reason)

local multiplier = 1
local plankEarnings: { [Player]: number } = {}

local function stat(player: Player, name: string): IntValue?
	local leaderstats = player:FindFirstChild("leaderstats")
	local value = leaderstats and leaderstats:FindFirstChild(name)
	if value and value:IsA("IntValue") then
		return value
	end
	return nil
end

local function computeTeamTotal(exclude: Player?): number
	local total = 0
	for _, p in Players:GetPlayers() do
		if p ~= exclude then
			local credits = stat(p, "Credits")
			total += if credits then credits.Value else 0
		end
	end
	return total
end

local function publishTeamCredits(exclude: Player?)
	GameState.set("TeamCredits", computeTeamTotal(exclude))
end

local function setupPlayer(player: Player)
	if player:FindFirstChild("leaderstats") then
		publishTeamCredits()
		return
	end
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"

	local credits = Instance.new("IntValue")
	credits.Name = "Credits"
	credits.Value = Economy.StartingCredits
	credits.Parent = leaderstats

	local kills = Instance.new("IntValue")
	kills.Name = "Kills"
	kills.Parent = leaderstats

	leaderstats.Parent = player
	player:SetAttribute("Headshots", 0)
	player:SetAttribute("Revives", 0)
	player:SetAttribute("Downs", 0)
	publishTeamCredits()
end

function EconomyManager.init()
	Players.PlayerAdded:Connect(setupPlayer)
	for _, player in Players:GetPlayers() do
		setupPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		plankEarnings[player] = nil
		publishTeamCredits(player)
	end)
	publishTeamCredits()
end

function EconomyManager.get(player: Player): number
	local credits = stat(player, "Credits")
	return credits and credits.Value or 0
end

-- Adds credits. Double Points applies unless `ignoreMultiplier` (lump-sum rewards such as missions).
function EconomyManager.add(player: Player, amount: number, reason: string, ignoreMultiplier: boolean?): number
	local credits = stat(player, "Credits")
	if not credits then
		return 0
	end
	local final = math.floor(amount * (if ignoreMultiplier then 1 else multiplier))
	if final <= 0 then
		return 0
	end
	credits.Value += final
	publishTeamCredits()
	EconomyManager.CreditsChanged:Fire(player, credits.Value, final, reason)
	return final
end

function EconomyManager.canAfford(player: Player, amount: number): boolean
	return EconomyManager.get(player) >= amount
end

function EconomyManager.trySpend(player: Player, amount: number, reason: string): boolean
	local credits = stat(player, "Credits")
	if not credits or amount < 0 or credits.Value < amount then
		return false
	end
	credits.Value -= amount
	publishTeamCredits()
	EconomyManager.CreditsChanged:Fire(player, credits.Value, -amount, reason)
	return true
end

-- Team-pooled purchase (exfil/doors). The activator pays first; the richest teammates cover the rest.
function EconomyManager.trySpendPooled(activator: Player, amount: number, reason: string): boolean
	local players = Players:GetPlayers()
	local total = 0
	for _, p in players do
		total += EconomyManager.get(p)
	end
	if total < amount then
		return false
	end
	table.sort(players, function(a, b)
		if a == activator then
			return true
		elseif b == activator then
			return false
		end
		return EconomyManager.get(a) > EconomyManager.get(b)
	end)
	local remaining = amount
	for _, p in players do
		if remaining <= 0 then
			break
		end
		local pay = math.min(remaining, EconomyManager.get(p))
		if pay > 0 then
			EconomyManager.trySpend(p, pay, reason)
			remaining -= pay
		end
	end
	return true
end

function EconomyManager.getTeamTotal(): number
	return computeTeamTotal(nil)
end

function EconomyManager.awardHit(player: Player)
	EconomyManager.add(player, Economy.HitReward, "Hit")
end

function EconomyManager.awardKill(player: Player, headshot: boolean)
	local round = math.max(1, (GameState.get("Round") :: number?) or 1)
	EconomyManager.add(player, Economy.killReward(round, headshot), "Kill")
	local kills = stat(player, "Kills")
	if kills then
		kills.Value += 1
	end
	if headshot then
		player:SetAttribute("Headshots", (player:GetAttribute("Headshots") or 0) + 1)
	end
end

-- Returns the credits actually paid (0 once the per-round cap is reached).
function EconomyManager.awardPlank(player: Player): number
	local earned = plankEarnings[player] or 0
	local pay = math.min(Economy.PlankReward, Economy.PlankRewardCapPerRound - earned)
	if pay <= 0 then
		return 0
	end
	plankEarnings[player] = earned + pay
	return EconomyManager.add(player, pay, "Repair", true)
end

function EconomyManager.awardAll(amount: number, reason: string, ignoreMultiplier: boolean?)
	for _, p in Players:GetPlayers() do
		EconomyManager.add(p, amount, reason, ignoreMultiplier)
	end
end

function EconomyManager.setMultiplier(value: number)
	multiplier = value
end

function EconomyManager.resetRoundCaps()
	table.clear(plankEarnings)
end

-- New match: back to starting credits and zeroed stats.
function EconomyManager.resetPlayer(player: Player)
	local credits = stat(player, "Credits")
	local kills = stat(player, "Kills")
	if credits then
		credits.Value = Economy.StartingCredits
	end
	if kills then
		kills.Value = 0
	end
	player:SetAttribute("Headshots", 0)
	player:SetAttribute("Revives", 0)
	player:SetAttribute("Downs", 0)
	publishTeamCredits()
end

return EconomyManager
