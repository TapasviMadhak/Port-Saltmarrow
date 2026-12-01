--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Hints = require(Shared.Config.Hints)
local GameState = require(script.Parent.GameState)
local LobbyManager = require(script.Parent.LobbyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local WaveManager = require(script.Parent.WaveManager)

local HintManager = {}

local used: { [number]: { [string]: number } } = {}

local function currentStage(): string
	return GameState.get("GuideStage") or ""
end

local function usedThisStage(player: Player): number
	local stages = used[player.UserId]
	return if stages then stages[currentStage()] or 0 else 0
end

local function publishLeft(player: Player)
	player:SetAttribute("HintsLeft", math.max(0, Hints.PerStage - usedThisStage(player)))
end

local function publishAll()
	for _, player in Players:GetPlayers() do
		publishLeft(player)
	end
end

local function isShowing(player: Player, stepId: string): boolean
	local showingUntil = (player:GetAttribute("HintUntil") :: number?) or 0
	return player:GetAttribute("HintStep") == stepId and showingUntil > workspace:GetServerTimeNow()
end

local function pointsSomewhere(): boolean
	local folder = ReplicatedStorage:FindFirstChild("GameState")
	local reference = folder and folder:FindFirstChild("GuideTarget")
	local target = if reference and reference:IsA("ObjectValue") then reference.Value else nil
	local position = GameState.get("HintTargetPos")
	return target ~= nil or (typeof(position) == "Vector3" and position ~= Vector3.zero)
end

local function nothingToShow(): string?
	if GameState.get("GuideKind") == "Wave" then
		local remaining = WaveManager.getRemainingCount()
		if GameState.get("Phase") ~= "Round" or remaining <= 0 then
			return "There's nowhere to point to yet. Your hint is saved."
		end
		if remaining > Hints.HuntBelow then
			return `Keep fighting. A hint can find the last {Hints.HuntBelow} zombies. Your hint is saved.`
		end
		return nil
	end
	if not pointsSomewhere() then
		return "There's nowhere to point to yet. Your hint is saved."
	end
	return nil
end

local function useHint(player: Player)
	if LobbyManager.isLobby() then
		Net.fire(player, "Notify", "Hints start once you reach Saltmarrow.", "Info")
		return
	end
	local stepId = GameState.get("GuideStepId") or ""
	if stepId == "" or not PlayerStateManager.isTargetable(player) or isShowing(player, stepId) then
		return
	end
	if usedThisStage(player) >= Hints.PerStage then
		Net.fire(player, "Notify", "No hints left for this stage.", "Error")
		return
	end
	local reason = nothingToShow()
	if reason then
		Net.fire(player, "Notify", reason, "Info")
		return
	end

	local stages = used[player.UserId] or {}
	used[player.UserId] = stages
	local stage = currentStage()
	stages[stage] = (stages[stage] or 0) + 1
	player:SetAttribute("HintStep", stepId)
	player:SetAttribute("HintUntil", workspace:GetServerTimeNow() + Hints.Duration)
	publishLeft(player)
end

function HintManager.init()
	Net.on("UseHint", useHint, { rate = 3, burst = 3 })
	Players.PlayerAdded:Connect(publishLeft)
	for _, player in Players:GetPlayers() do
		publishLeft(player)
	end
	WaveManager.MatchReset:Connect(function()
		table.clear(used)
		for _, player in Players:GetPlayers() do
			player:SetAttribute("HintStep", "")
			player:SetAttribute("HintUntil", 0)
		end
		publishAll()
	end)
end

function HintManager.start()
	local folder = ReplicatedStorage:WaitForChild("GameState")
	folder:GetAttributeChangedSignal("GuideStage"):Connect(publishAll)
	publishAll()
end

return HintManager
