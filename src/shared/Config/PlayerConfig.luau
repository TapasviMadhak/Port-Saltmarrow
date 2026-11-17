--!strict
-- Player movement, health and downed-state tunables.
return {
	BaseMaxHealth = 100,
	WalkSpeed = 16,
	SprintSpeed = 24,
	RegenDelay = 4, -- seconds after last damage before health regenerates
	RegenPerSecond = 25,

	BleedOutTime = 45,
	ReviveTime = 4,
	DownedSpeed = 4,
	DownedWeapon = "Pistol",

	BaseWeaponSlots = 2,
	StartingWeapon = "Pistol",
}
