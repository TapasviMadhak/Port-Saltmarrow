--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Tags = require(Shared.Tags)
local GameState = require(script.Parent.GameState)

local MAX_PLAYERS = 4
local MATCH_PHASES: { [string]: boolean } = { Intermission = true, Round = true, Exfil = true }
local TURNED_AWAY_REASON = "MatchInProgress"
local FULL_MESSAGE = `This crew is full ({MAX_PLAYERS} players). Join again to find another lobby.`
local STARTED_MESSAGE = "That crew has already sailed. Join again to find a new lobby."
local FRESH_LOBBY_MESSAGE = "That crew had already sailed, so you are in a fresh lobby."
local FERRY_PIER_ARRIVAL = Vector3.new(186, 10.5, 128)

local LobbyManager = {}

local joinOrder: { Player } = {}
local startRequested = false
local overflowCode: string? = nil
local overflowCount = 0
local reservingOverflow = false

local function nextOverflowCode(): string?
	while reservingOverflow do
		task.wait()
	end
	local current = overflowCode
	if current and overflowCount < MAX_PLAYERS then
		overflowCount += 1
		return current
	end
	reservingOverflow = true
	local ok, code = pcall(function()
		return TeleportService:ReserveServer(game.PlaceId)
	end)
	reservingOverflow = false
	if not ok or typeof(code) ~= "string" then
		return nil
	end
	overflowCode = code
	overflowCount = 1
	return code
end

local function turnAway(player: Player, kickMessage: string)
	task.spawn(function()
		if RunService:IsStudio() then
			player:Kick(kickMessage)
			return
		end
		local code = nextOverflowCode()
		if not code then
			player:Kick(kickMessage)
			return
		end
		local options = Instance.new("TeleportOptions")
		options.ReservedServerAccessCode = code
		options:SetTeleportData({ reason = TURNED_AWAY_REASON })
		local ok = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, { player }, options)
		end)
		if not ok and player.Parent == Players then
			player:Kick(kickMessage)
		end
	end)
end

local function explainFreshLobby(player: Player)
	local data = player:GetJoinData().TeleportData
	if typeof(data) == "table" and data.reason == TURNED_AWAY_REASON then
		task.delay(4, function()
			if player.Parent == Players then
				Net.fire(player, "Notify", FRESH_LOBBY_MESSAGE, "Info")
			end
		end)
	end
end

function LobbyManager.isLobby(): boolean
	return GameState.get("Phase") == "Lobby"
end

local function leader(): Player?
	for _, p in joinOrder do
		if p.Parent == Players then
			return p
		end
	end
	return nil
end

local function firstTagged(tag: string): BasePart?
	for _, inst in CollectionService:GetTagged(tag) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
			return inst
		end
	end
	return nil
end

local function isAboard(player: Player, zone: BasePart): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	local p = zone.CFrame:PointToObjectSpace(root.Position)
	local h = zone.Size / 2
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end

local function notAboard(): { Player }
	local zone = firstTagged(Tags.LobbyBoarding)
	local out = {}
	for _, p in Players:GetPlayers() do
		if not zone or not isAboard(p, zone) then
			table.insert(out, p)
		end
	end
	return out
end

function LobbyManager.placeInLobby(player: Player)
	local spawn = firstTagged(Tags.LobbySpawn)
	local character = player.Character
	if not spawn or not character then
		return
	end
	local offset = Vector3.new(math.random(-6, 6), 3, math.random(-3, 3))
	character:PivotTo(CFrame.lookAt(spawn.Position + offset, spawn.Position + offset + Vector3.new(0, 0, -1)))
end

local function publish()
	local all = Players:GetPlayers()
	local waiting = notAboard()
	local lead = leader()
	local aboard = #all - #waiting
	GameState.set("LobbyLeader", if lead then lead.DisplayName else "")
	local ready = #all > 0 and #waiting == 0
	GameState.set(
		"ObjectiveChecklist",
		table.concat({
			"BEFORE SAILING · GULL ROCK",
			`{if ready then "1" else "0"}:Board the ferry ({aboard} of {#all} aboard)`,
			`{if ready then "0" else "-1"}:{if lead then lead.DisplayName else "The leader"} rings the ship's bell to sail`,
		}, "|")
	)
	local bell = firstTagged(Tags.LobbyBell)
	GameState.set("HintTargetPos", if bell then bell.Position else Vector3.zero)
	GameState.set("GuideKind", "Go")
	GameState.set("GuideAction", if ready then "Ring the ship's bell to sail" else "Board the ferry")
	GameState.set("GuidePlace", if ready then `{if lead then lead.DisplayName else "The leader"} rings it, by the gangway` else `{aboard} of {#all} aboard`)
end

function LobbyManager.waitForStart()
	startRequested = false
	GameState.set("Phase", "Lobby")
	for _, p in Players:GetPlayers() do
		LobbyManager.placeInLobby(p)
	end
	while not startRequested or #Players:GetPlayers() == 0 do
		publish()
		task.wait(0.5)
	end
	for i, p in Players:GetPlayers() do
		local character = p.Character
		if character then
			local at = FERRY_PIER_ARRIVAL + Vector3.new((i - 1) * 3 - 4.5, 0, 0)
			character:PivotTo(CFrame.lookAt(at, at + Vector3.new(0, 0, -1)))
		end
	end
	Net.fireAll("Notify", "Hold the pier. Shift to sprint, C to slide, H for a hint.", "Round")
end

function LobbyManager.forceStart()
	startRequested = true
end

local function setupBell(inst: Instance)
	if not inst:IsA("BasePart") or inst:FindFirstChild("BellPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BellPrompt"
	prompt.ObjectText = "Ship's bell"
	prompt.ActionText = "Ring to sail"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = inst
	prompt.Triggered:Connect(function(player)
		if not LobbyManager.isLobby() or startRequested then
			return
		end
		local lead = leader()
		if player ~= lead then
			Net.fire(player, "Notify", `Only {if lead then lead.DisplayName else "the leader"} can ring the bell.`, "Error")
			return
		end
		local waiting = notAboard()
		if #waiting > 0 then
			local names = {}
			for _, p in waiting do
				table.insert(names, p.DisplayName)
			end
			Net.fire(player, "Notify", "Still on the quay: " .. table.concat(names, ", "), "Error")
			return
		end
		startRequested = true
	end)
end

function LobbyManager.init()
	local function onJoin(player: Player)
		if #joinOrder >= MAX_PLAYERS then
			turnAway(player, FULL_MESSAGE)
			return
		end
		if MATCH_PHASES[tostring(GameState.get("Phase"))] then
			turnAway(player, STARTED_MESSAGE)
			return
		end
		explainFreshLobby(player)
		table.insert(joinOrder, player)
		player.CharacterAdded:Connect(function()
			if LobbyManager.isLobby() then
				task.defer(LobbyManager.placeInLobby, player)
			end
		end)
	end
	Players.PlayerAdded:Connect(onJoin)
	for _, p in Players:GetPlayers() do
		onJoin(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		local i = table.find(joinOrder, player)
		if i then
			table.remove(joinOrder, i)
		end
	end)
	CollectionService:GetInstanceAddedSignal(Tags.LobbyBell):Connect(setupBell)
	for _, inst in CollectionService:GetTagged(Tags.LobbyBell) do
		setupBell(inst)
	end
end

return LobbyManager
