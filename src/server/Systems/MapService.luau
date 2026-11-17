--!strict
-- Owns workspace.SaltmarrowMap: tracks unlocked zones, key progression,
-- and power state; assigns collision groups (PlayerBlockers stop players while letting zombies
-- through); and filters active tagged instances to unlocked zones inside the active map root.
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Signal)
local Tags = require(Shared.Tags)
local GameState = require(script.Parent.GameState)

local MapService = {}

MapService.ZoneUnlocked = Signal.new() -- (zoneName)
MapService.PowerChanged = Signal.new() -- (isOn)
MapService.KeyFound = Signal.new() -- (keyId)
MapService.KeysReset = Signal.new() -- ()

local ALL_KEYS: { string } = {
	"Key_Boatyard",
	"Key_Cannery",
	"Key_UpperLobby",
	"Key_Lighthouse",
}

local KEY_DISPLAY_NAMES: { [string]: string } = {
	Key_Boatyard = "Boatyard Key",
	Key_Cannery = "Heavy Bolt Cutters",
	Key_UpperLobby = "Upper Lobby Key",
	Key_Lighthouse = "Lighthouse Key",
}

MapService.FOLDER_TAGS = {
	SpawnPoints = Tags.SpawnPoint,
	Barricades = Tags.Barricade,
	Doors = Tags.Door,
	WallBuys = Tags.WallBuy,
	MysteryBox = Tags.MysteryBox,
	Perks = Tags.PerkMachine,
	UpgradeStation = Tags.UpgradeStation,
	PowerSwitch = Tags.PowerSwitch,
	Missions = Tags.MissionTerminal,
	CircuitBoxes = Tags.CircuitBox,
	ExfilTerminal = Tags.ExfilTerminal,
	ExfilPad = Tags.ExfilPad,
}

MapService.Groups = {
	Players = "Players",
	Zombies = "Zombies",
	PlayerBlockers = "PlayerBlockers",
}

local map: Instance? = nil
local startZone = "1"
local unlocked: { [string]: boolean } = {}
local foundKeys: { [string]: boolean } = {}
local powerOn = false

local function registerGroup(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

local function setupCollisionGroups()
	local G = MapService.Groups
	registerGroup(G.Players)
	registerGroup(G.Zombies)
	registerGroup(G.PlayerBlockers)
	PhysicsService:CollisionGroupSetCollidable(G.PlayerBlockers, G.Zombies, false)
	PhysicsService:CollisionGroupSetCollidable(G.PlayerBlockers, G.Players, true)
	PhysicsService:CollisionGroupSetCollidable(G.Zombies, G.Zombies, false)
	PhysicsService:CollisionGroupSetCollidable(G.Zombies, G.Players, false)
end

local function setGroup(model: Instance, group: string)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
	model.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end)
end
MapService.setCollisionGroup = setGroup

local function applyPlayerBlocker(inst: Instance)
	local root = map
	if root and not inst:IsDescendantOf(root) then
		return
	end
	if inst:GetAttribute("BlocksZombies") == true or inst.Name == "BoundWall" or inst.Name == "Bound" then
		if inst:IsA("BasePart") then
			inst.CollisionGroup = "Default"
		else
			setGroup(inst, "Default")
		end
		return
	end
	if inst:IsA("BasePart") then
		inst.CollisionGroup = MapService.Groups.PlayerBlockers
	else
		setGroup(inst, MapService.Groups.PlayerBlockers)
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		setGroup(character, MapService.Groups.Players)
	end)
	if player.Character then
		setGroup(player.Character, MapService.Groups.Players)
	end
end

local function publishZones()
	local list: { string } = {}
	for zone in unlocked do
		table.insert(list, zone)
	end
	table.sort(list)
	GameState.set("UnlockedZones", table.concat(list, ","))
end

local function publishKeys()
	local list: { string } = {}
	for keyId in foundKeys do
		table.insert(list, keyId)
	end
	table.sort(list)
	GameState.set("FoundKeys", table.concat(list, ","))
end

local function configureBarricade(barricade: Instance)
	local root = map
	if root and not barricade:IsDescendantOf(root) then
		return
	end
	local blocker = barricade:FindFirstChild("PlayerBlocker")
	if blocker and blocker:IsA("BasePart") then
		blocker.CollisionGroup = MapService.Groups.PlayerBlockers
		blocker.Transparency = 1
	end
end

local function tagMap(root: Instance)
	for folderName, tag in MapService.FOLDER_TAGS do
		local f = root:FindFirstChild(folderName)
		if f then
			for _, child in f:GetChildren() do
				CollectionService:AddTag(child, tag)
			end
		end
	end
	for _, barricade in CollectionService:GetTagged(Tags.Barricade) do
		configureBarricade(barricade)
	end
	CollectionService:GetInstanceAddedSignal(Tags.Barricade):Connect(configureBarricade)

	for _, bound in CollectionService:GetTagged(Tags.PlayerBound) do
		applyPlayerBlocker(bound)
	end
	CollectionService:GetInstanceAddedSignal(Tags.PlayerBound):Connect(applyPlayerBlocker)

	local invisibleWalls = root:FindFirstChild("InvisibleWalls")
	if invisibleWalls then
		setGroup(invisibleWalls, MapService.Groups.PlayerBlockers)
	end
end

function MapService.init()
	setupCollisionGroups()

	local foundMap = workspace:FindFirstChild("SaltmarrowMap")
	map = foundMap
	if not foundMap then
		warn("[MapService] workspace.SaltmarrowMap is missing - run node tools/harbor/build.mjs")
		return
	end
	local startAttr = foundMap:GetAttribute("StartZone")
	startZone = if typeof(startAttr) == "string" and startAttr ~= "" then startAttr else "1"
	tagMap(foundMap)
	MapService.reset()

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

function MapService.getMap(): Instance?
	return map
end

function MapService.getFolder(name: string): Instance?
	local root = map
	return if root then root:FindFirstChild(name) else nil
end

function MapService.getZone(instance: Instance): string?
	local root = map
	local cur: Instance? = instance
	while cur and cur ~= root do
		local z = cur:GetAttribute("ZoneId") or cur:GetAttribute("Zone")
		if typeof(z) == "string" then
			return z
		end
		cur = cur.Parent
	end
	return nil
end

function MapService.isZoneUnlocked(zone: string?): boolean
	return zone ~= nil and unlocked[zone] == true
end

function MapService.isInstanceActive(instance: Instance): boolean
	local root = map
	if root and not instance:IsDescendantOf(root) then
		return false
	end
	local zone = MapService.getZone(instance)
	return zone == nil or unlocked[zone] == true
end

function MapService.unlockZone(zone: string)
	if unlocked[zone] then
		return
	end
	unlocked[zone] = true
	publishZones()
	MapService.ZoneUnlocked:Fire(zone)
end

function MapService.getKeyDisplayName(keyId: string?): string
	if keyId and KEY_DISPLAY_NAMES[keyId] then
		return KEY_DISPLAY_NAMES[keyId]
	end
	return if keyId and keyId ~= "" then keyId else "Key"
end

function MapService.hasKey(keyId: string): boolean
	return foundKeys[keyId] == true
end

function MapService.grantKey(keyId: string)
	if keyId == "" or foundKeys[keyId] then
		return
	end
	foundKeys[keyId] = true
	publishKeys()
	MapService.KeyFound:Fire(keyId)
end

function MapService.grantAllKeys()
	for _, keyId in ALL_KEYS do
		MapService.grantKey(keyId)
	end
	for _, inst in CollectionService:GetTagged(Tags.ObjectiveKey) do
		local keyAttr = inst:GetAttribute("KeyId")
		if typeof(keyAttr) == "string" and keyAttr ~= "" then
			MapService.grantKey(keyAttr)
		end
	end
end

function MapService.resetZones()
	table.clear(unlocked)
	unlocked[startZone] = true
	publishZones()
end

function MapService.reset()
	MapService.resetZones()
	powerOn = false
	GameState.set("PowerOn", false)
	table.clear(foundKeys)
	GameState.set("FoundKeys", "")
	MapService.KeysReset:Fire()
end

-- All tagged instances of `tag` that sit in an unlocked zone of the active map.
function MapService.getActive(tag: string): { Instance }
	local result: { Instance } = {}
	for _, inst in CollectionService:GetTagged(tag) do
		if MapService.isInstanceActive(inst) then
			table.insert(result, inst)
		end
	end
	return result
end

function MapService.isPowerOn(): boolean
	return powerOn
end

function MapService.setPower(isOn: boolean)
	if powerOn == isOn then
		return
	end
	powerOn = isOn
	GameState.set("PowerOn", isOn)
	MapService.PowerChanged:Fire(isOn)
end

return MapService
