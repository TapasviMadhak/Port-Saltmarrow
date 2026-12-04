--!strict

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local GameState = require(script.Parent.GameState)
local LobbyManager = require(script.Parent.LobbyManager)

local ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
local CODE_LENGTH = 5
local TTL_SECONDS = 21600
local MAX_CODE_ATTEMPTS = 6
local MAP_NAME = "SaltmarrowParties"
local PARTY_REASON = "Party"

local PartyManager = {}

local studioParties: { [string]: string } = {}
local busy: { [Player]: boolean } = {}

local function say(player: Player, text: string, ok: boolean)
	Net.fire(player, "PartyStatus", text, ok)
end

local function normalise(raw: any): string?
	if typeof(raw) ~= "string" or #raw > 16 then
		return nil
	end
	local stripped = string.gsub(raw, "[%s%-]", "")
	local code = string.upper(stripped)
	if #code ~= CODE_LENGTH then
		return nil
	end
	for i = 1, #code do
		if not string.find(ALPHABET, string.sub(code, i, i), 1, true) then
			return nil
		end
	end
	return code
end

local function randomCode(): string
	local letters = table.create(CODE_LENGTH)
	for i = 1, CODE_LENGTH do
		local index = math.random(#ALPHABET)
		letters[i] = string.sub(ALPHABET, index, index)
	end
	return table.concat(letters)
end

local function partyMap(): MemoryStoreHashMap
	return MemoryStoreService:GetHashMap(MAP_NAME)
end

local function claimCode(code: string, accessCode: string): boolean
	if RunService:IsStudio() then
		if studioParties[code] then
			return false
		end
		studioParties[code] = accessCode
		return true
	end
	local ok, stored = pcall(function()
		return partyMap():UpdateAsync(code, function(existing: any)
			if existing ~= nil then
				return nil
			end
			return accessCode
		end, TTL_SECONDS)
	end)
	return ok and stored ~= nil
end

local function findParty(code: string): (boolean, string?)
	if RunService:IsStudio() then
		return true, studioParties[code]
	end
	local ok, stored = pcall(function()
		return partyMap():GetAsync(code)
	end)
	if not ok then
		return false, nil
	end
	return true, if typeof(stored) == "string" then stored else nil
end

local function sendTo(player: Player, accessCode: string, code: string)
	if RunService:IsStudio() then
		GameState.set("PartyCode", code)
		say(player, `Studio cannot teleport, so party {code} is only simulated here.`, true)
		return
	end
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = accessCode
	options:SetTeleportData({ reason = PARTY_REASON, partyCode = code })
	local ok = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not ok then
		say(player, "The teleport failed. Try again in a moment.", false)
	end
end

local function guardedStart(player: Player): boolean
	if busy[player] then
		return false
	end
	if not LobbyManager.isLobby() then
		say(player, "Parties can only be made or joined in the lobby, before sailing.", false)
		return false
	end
	busy[player] = true
	return true
end

local function createParty(player: Player)
	local existing = GameState.get("PartyCode")
	if typeof(existing) == "string" and existing ~= "" then
		say(player, `You are already in party {existing}.`, false)
		return
	end
	if not guardedStart(player) then
		return
	end
	task.spawn(function()
		local accessCode = "studio"
		if not RunService:IsStudio() then
			local ok, reserved = pcall(function()
				return TeleportService:ReserveServer(game.PlaceId)
			end)
			if not ok or typeof(reserved) ~= "string" then
				busy[player] = nil
				say(player, "Could not make a private server. Try again in a moment.", false)
				return
			end
			accessCode = reserved
		end
		local code: string? = nil
		for _ = 1, MAX_CODE_ATTEMPTS do
			local candidate = randomCode()
			if claimCode(candidate, accessCode) then
				code = candidate
				break
			end
		end
		if not code then
			busy[player] = nil
			say(player, "Could not make a party code. Try again in a moment.", false)
			return
		end
		say(player, `Party {code} is ready. Sending you there...`, true)
		sendTo(player, accessCode, code)
		busy[player] = nil
	end)
end

local function joinParty(player: Player, raw: any)
	local code = normalise(raw)
	if not code then
		say(player, `A party code has {CODE_LENGTH} letters or numbers.`, false)
		return
	end
	if GameState.get("PartyCode") == code then
		say(player, "You are already in that party.", false)
		return
	end
	if not guardedStart(player) then
		return
	end
	task.spawn(function()
		local reachable, accessCode = findParty(code)
		if not reachable then
			busy[player] = nil
			say(player, "Could not check that code right now. Try again in a moment.", false)
			return
		end
		if not accessCode then
			busy[player] = nil
			say(player, "No party has that code, or it has expired.", false)
			return
		end
		say(player, `Joining party {code}...`, true)
		sendTo(player, accessCode, code)
		busy[player] = nil
	end)
end

local function adoptArrivalCode(player: Player)
	local data = player:GetJoinData().TeleportData
	if typeof(data) ~= "table" or data.reason ~= PARTY_REASON then
		return
	end
	local code = normalise(data.partyCode)
	local current = GameState.get("PartyCode")
	if code and (current == nil or current == "") then
		GameState.set("PartyCode", code)
	end
end

function PartyManager.init()
	Net.on("CreateParty", function(player)
		createParty(player)
	end, { rate = 0.5, burst = 2 })
	Net.on("JoinParty", function(player, raw)
		joinParty(player, raw)
	end, { rate = 1, burst = 3 })

	Players.PlayerAdded:Connect(adoptArrivalCode)
	for _, player in Players:GetPlayers() do
		adoptArrivalCode(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

return PartyManager
