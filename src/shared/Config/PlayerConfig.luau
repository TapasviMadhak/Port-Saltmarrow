--!strict
-- Player movement, health and downed-state tunables.
return {
	BaseMaxHealth = 100,
	WalkSpeed = 16,
	SprintSpeed = 24,
	RegenDelay = 4, -- seconds after last damage before health regenerates
	RegenPerSecond = 25,
	HitCooldown = 0.35, -- min seconds between hits on one player, so a pile-up of zombies cannot delete a full bar at once

	BleedOutTime = 45,
	ReviveTime = 4,
	DownedSpeed = 4,
	DownedWeapon = "Pistol",

	-- healing supplies: carried counts, caps, use time (seconds) and heal (fraction of max health)
	Supplies = {
		Bandage = { Start = 2, Max = 4, UseTime = 1.2, Heal = 0.5, Key = "Q", Name = "Bandage" },
		FirstAid = { Start = 1, Max = 2, UseTime = 2.5, Heal = 1, Key = "E", Name = "First aid kit" },
	},
	SupplyRestock = 90, -- seconds before a map supply crate refills

	BaseWeaponSlots = 2,
	StartingWeapon = "Pistol",
}
