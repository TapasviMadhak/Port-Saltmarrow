--!strict
-- Perk machines. All require the power to be on. DisplayName is what players see — rename freely.
export type Perk = {
	DisplayName: string,
	Cost: number,
	Color: Color3,
	Description: string,
	MaxHealth: number?,
	ReloadMultiplier: number?,
	FireRateMultiplier: number?,
	DamageMultiplier: number?,
	SpeedBonus: number?,
	ReviveTimeMultiplier: number?,
	ExtraWeaponSlots: number?,
}

local Perks: { [string]: Perk } = {
	Ironhide = {
		DisplayName = "Ironhide",
		Cost = 2500,
		Color = Color3.fromRGB(220, 40, 40),
		Description = "Max health 100 -> 200",
		MaxHealth = 200,
	},
	QuickHands = {
		DisplayName = "Quick Hands",
		Cost = 3000,
		Color = Color3.fromRGB(60, 200, 80),
		Description = "Reload 50% faster",
		ReloadMultiplier = 0.5,
	},
	RapidFire = {
		DisplayName = "Rapid Fire",
		Cost = 2000,
		Color = Color3.fromRGB(240, 170, 40),
		Description = "+33% fire rate, +50% bullet damage",
		FireRateMultiplier = 1.33,
		DamageMultiplier = 1.5,
	},
	Marathon = {
		DisplayName = "Marathon",
		Cost = 2000,
		Color = Color3.fromRGB(240, 220, 60),
		Description = "Faster walking and sprinting",
		SpeedBonus = 4,
	},
	SecondWind = {
		DisplayName = "Second Wind",
		Cost = 1500,
		Color = Color3.fromRGB(80, 170, 255),
		Description = "Revive teammates twice as fast",
		ReviveTimeMultiplier = 0.5,
	},
	PackMule = {
		DisplayName = "Pack Mule",
		Cost = 4000,
		Color = Color3.fromRGB(60, 140, 60),
		Description = "Carry a third weapon",
		ExtraWeaponSlots = 1,
	},
}

return Perks
