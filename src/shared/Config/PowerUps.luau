--!strict
-- Power-up drops.
local PowerUps = {
	DropChance = 0.03,
	MaxDropsPerRound = 4,
	Lifetime = 25, -- seconds a drop floats before vanishing
	Duration = 30, -- timed effects (InstaKill, DoublePoints)
	PickupRadius = 5,

	Types = {
		MaxAmmo = { DisplayName = "Max Ammo", Weight = 30, Color = Color3.fromRGB(80, 255, 80) },
		InstaKill = { DisplayName = "Insta-Kill", Weight = 20, Color = Color3.fromRGB(255, 255, 255) },
		DoublePoints = { DisplayName = "Double Points", Weight = 25, Color = Color3.fromRGB(255, 215, 0) },
		Nuke = { DisplayName = "Nuke", Weight = 10, Color = Color3.fromRGB(255, 120, 40) },
		Carpenter = { DisplayName = "Carpenter", Weight = 15, Color = Color3.fromRGB(150, 110, 70) },
	} :: { [string]: { DisplayName: string, Weight: number, Color: Color3 } },
}

return PowerUps
