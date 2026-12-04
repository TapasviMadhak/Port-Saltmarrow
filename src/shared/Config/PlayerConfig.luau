--!strict

return {
	BaseMaxHealth = 100,
	WalkSpeed = 18,
	SprintSpeed = 28,

	Recoil = {
		Snap = 28,
		Recover = 9,
		RecoverDelay = 0.17,
	},

	Slide = {
		StartSpeed = 48,
		EndSpeed = 22,
		Duration = 0.7,
		Cooldown = 0.9,
		MinEntrySpeed = 20,
		StallSpeed = 8,
		CameraDrop = 1.8,
	},

	FieldOfView = { Walk = 70, Sprint = 80, Slide = 88 },
	RegenDelay = 4,
	RegenPerSecond = 25,
	HitCooldown = 0.35,

	BleedOutTime = 45,
	RespawnTime = { Lobby = 3, Match = 600 },
	ReviveTime = 4,
	DownedSpeed = 4,
	DownedWeapon = "Pistol",

	Supplies = {
		Bandage = { Start = 2, Max = 4, UseTime = 1.2, Heal = 0.5, Key = "Q", Name = "Bandage" },
		FirstAid = { Start = 1, Max = 2, UseTime = 2.5, Heal = 1, Key = "E", Name = "First aid kit" },
	},
	SupplyRestock = 90,

	BaseWeaponSlots = 2,
	StartingWeapon = "Pistol",
}
