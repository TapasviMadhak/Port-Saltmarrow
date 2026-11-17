--!strict
-- CollectionService tag constants used across map builders, server systems, and client UI.

local Tags = table.freeze({
	SpawnPoint = "ZombieSpawn",
	Barricade = "Barricade",
	Door = "BuyableDoor",
	WallBuy = "WallBuy",
	MysteryBox = "MysteryBoxSpot",
	PerkMachine = "PerkMachine",
	UpgradeStation = "UpgradeStation",
	PowerSwitch = "PowerSwitch",
	AmmoCache = "AmmoCache",
	LootChest = "LootChest",
	CodeClue = "CodeClue",
	Keypad = "Keypad",
	StrongroomDoor = "StrongroomDoor",
	QuestPart = "QuestPart",
	WeaponBench = "WeaponBench",
	LampFuse = "LampFuse",
	FuseSocket = "FuseSocket",
	LampSwitch = "LampSwitch",
	BeaconLamp = "BeaconLamp",
	ObjectiveKey = "ObjectiveKey",
	ExfilPoint = "ExfilPoint",
	LoreNote = "LoreNote",
	PlayerBound = "PlayerBound",
	-- Legacy / backwards-compatible aliases
	MissionTerminal = "MissionTerminal",
	CircuitBox = "CircuitBox",
	ExfilTerminal = "ExfilPoint",
	ExfilPad = "ExfilPad",
	Zombie = "Zombie",
	PowerUp = "PowerUp",
})

return Tags
