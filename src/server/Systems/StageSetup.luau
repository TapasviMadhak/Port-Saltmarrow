--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local MapService = require(script.Parent.MapService)
local EconomyManager = require(script.Parent.EconomyManager)
local LobbyManager = require(script.Parent.LobbyManager)
local WaveManager = require(script.Parent.WaveManager)
local WeaponSystem = require(script.Parent.WeaponSystem)
local InteractionManager = require(script.Parent.InteractionManager)
local MissionManager = require(script.Parent.MissionManager)

local START_ATTRIBUTE = "DevStartStage"
local RELOAD_DELAY = 2
local WAIT_LIMIT = 30

type Plan = {
	name: string,
	round: number,
	zones: { string },
	keys: { string },
	fuses: { number },
	power: boolean,
	readyToEscape: boolean,
	credits: number,
	weapon: string?,
	spawn: Vector3,
}

local STAGES: { [string]: Plan } = {
	["1"] = {
		name = "Ferry Pier",
		round = 1,
		zones = { "1" },
		keys = {},
		fuses = {},
		power = false,
		readyToEscape = false,
		credits = 500,
		spawn = Vector3.new(150, 8, 100),
	},
	["2"] = {
		name = "The Quay",
		round = 2,
		zones = { "1", "2" },
		keys = {},
		fuses = {},
		power = false,
		readyToEscape = false,
		credits = 1500,
		spawn = Vector3.new(150, 8, 60),
	},
	["3"] = {
		name = "Boatyard",
		round = 3,
		zones = { "1", "2", "5" },
		keys = { "Key_Boatyard" },
		fuses = {},
		power = false,
		readyToEscape = false,
		credits = 2000,
		weapon = "SMG",
		spawn = Vector3.new(214, 8, 50),
	},
	["4"] = {
		name = "Cannery",
		round = 4,
		zones = { "1", "2", "5", "3" },
		keys = { "Key_Boatyard", "Key_Cannery" },
		fuses = {},
		power = false,
		readyToEscape = false,
		credits = 2500,
		weapon = "SMG",
		spawn = Vector3.new(-132, 8, 50),
	},
	["5"] = {
		name = "Lantern Row",
		round = 6,
		zones = { "1", "2", "5", "3", "4" },
		keys = { "Key_Boatyard", "Key_Cannery", "Key_UpperLobby" },
		fuses = { 1 },
		power = true,
		readyToEscape = false,
		credits = 3500,
		weapon = "Rifle",
		spawn = Vector3.new(-9, 18, -12),
	},
	["6"] = {
		name = "Beacon Head",
		round = 8,
		zones = { "1", "2", "5", "3", "4", "6" },
		keys = { "Key_Boatyard", "Key_Cannery", "Key_UpperLobby", "Key_Lighthouse" },
		fuses = { 1, 2 },
		power = true,
		readyToEscape = false,
		credits = 4500,
		weapon = "Rifle",
		spawn = Vector3.new(-200, 38, -24),
	},
	boat = {
		name = "Escape by boat",
		round = 10,
		zones = { "1", "2", "5", "3", "4", "6" },
		keys = { "Key_Boatyard", "Key_Cannery", "Key_UpperLobby", "Key_Lighthouse" },
		fuses = { 1, 2, 3 },
		power = true,
		readyToEscape = true,
		credits = 5000,
		weapon = "Rifle",
		spawn = Vector3.new(-36, 8, 112),
	},
}

local StageSetup = {}

local busy = false

local function waitFor(condition: () -> boolean): boolean
	local deadline = os.clock() + WAIT_LIMIT
	while not condition() do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.25)
	end
	return true
end

local function everyoneSpawned(): boolean
	local players = Players:GetPlayers()
	for _, player in players do
		local character = player.Character
		if not character or not character:FindFirstChild("HumanoidRootPart") or not character:FindFirstChild("RightHand") then
			return false
		end
	end
	return #players > 0
end

local function unlockWorld(plan: Plan)
	local zoneSet: { [string]: boolean } = {}
	for _, zone in plan.zones do
		zoneSet[zone] = true
		MapService.unlockZone(zone)
	end
	InteractionManager.openDoorsBetween(zoneSet)

	local cleared = table.clone(plan.zones)
	if not plan.readyToEscape then
		table.remove(cleared)
	end
	WaveManager.markZoneWavesCleared(cleared)

	if plan.power then
		MapService.setPower(true)
	end
	for _, keyId in plan.keys do
		MapService.grantKey(keyId)
	end
	MissionManager.fastForwardFuses(plan.fuses)
end

local function equipCrew(plan: Plan)
	local players = Players:GetPlayers()
	if plan.readyToEscape then
		MissionManager.completeStep("lance", players[1])
		MissionManager.completeStep("light", players[1])
	end
	for index, player in players do
		WeaponSystem.resetPlayer(player)
		if plan.weapon then
			WeaponSystem.giveWeapon(player, plan.weapon, false)
		end
		if plan.readyToEscape then
			WeaponSystem.giveWeapon(player, "PlasmaRay", false)
		end
		EconomyManager.setCredits(player, plan.credits)
		local character = player.Character
		if character then
			character:PivotTo(CFrame.new(plan.spawn + Vector3.new((index - 1) * 3, 0, 0)))
		end
	end
end

local function load(plan: Plan)
	if not LobbyManager.isLobby() then
		WaveManager.restart()
		assert(waitFor(LobbyManager.isLobby), "the match did not restart")
		task.wait(RELOAD_DELAY)
	end
	assert(waitFor(everyoneSpawned), "no character to place")
	assert(
		waitFor(function()
			if LobbyManager.isLobby() then
				LobbyManager.forceStart()
				return false
			end
			return true
		end),
		"could not leave the lobby"
	)
	task.wait(0.5)
	WaveManager.setNextRound(plan.round)
	unlockWorld(plan)
	equipCrew(plan)
end

function StageSetup.jump(key: string): string
	local plan = STAGES[key]
	if not plan then
		return "usage: stage <1|2|3|4|5|6|boat>"
	end
	if busy then
		return "still loading the last stage"
	end
	busy = true
	task.spawn(function()
		local ok, err = pcall(load, plan)
		busy = false
		if ok then
			print(`[StageSetup] stage {key} ready: {plan.name}`)
		else
			warn(`[StageSetup] stage {key} failed: {err}`)
		end
	end)
	return `loading stage {key}: {plan.name}`
end

function StageSetup.start()
	if not RunService:IsStudio() then
		return
	end
	local wanted = ServerStorage:GetAttribute(START_ATTRIBUTE)
	if typeof(wanted) == "string" and wanted ~= "" and waitFor(everyoneSpawned) then
		print(StageSetup.jump(wanted))
	end
end

return StageSetup
