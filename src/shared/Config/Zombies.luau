--!strict
-- Zombie archetypes. HealthMultiplier scales the round's base health (Waves.health).
-- Speed = nil means use the round's speed curve (Waves.speedRange).

export type ZombieType = {
	HealthMultiplier: number,
	Damage: number,
	AttackRange: number,
	AttackCooldown: number,
	Speed: number?,
	Scale: number,
	BodyColor: Color3,
	BodyDamageMultiplier: number, -- armor: non-headshot damage is multiplied by this
	DropOnDeath: string?, -- guaranteed power-up id
}

local Zombies = {
	PathRecomputeInterval = 0.5,
	DirectChaseDistance = 10, -- skip pathfinding and walk straight at the target inside this range
	PlankTearTime = 1.2, -- seconds per plank
	DespawnIfStuckAfter = 14, -- seconds without progress before respawning elsewhere

	Types = {
		Walker = {
			HealthMultiplier = 1,
			Damage = 40,
			AttackRange = 5,
			AttackCooldown = 1.25,
			Speed = nil,
			Scale = 1,
			BodyColor = Color3.fromRGB(95, 120, 85),
			BodyDamageMultiplier = 1,
			DropOnDeath = nil,
		},
		Hellhound = {
			HealthMultiplier = 0.5,
			Damage = 28,
			AttackRange = 4.5,
			AttackCooldown = 0.8,
			Speed = 20,
			Scale = 0.7,
			BodyColor = Color3.fromRGB(60, 20, 15),
			BodyDamageMultiplier = 1,
			DropOnDeath = nil,
		},
		Brute = {
			HealthMultiplier = 12,
			Damage = 80,
			AttackRange = 7,
			AttackCooldown = 1.8,
			Speed = 13,
			Scale = 1.6,
			BodyColor = Color3.fromRGB(110, 70, 60),
			BodyDamageMultiplier = 1,
			DropOnDeath = "MaxAmmo",
		},
		HVT = {
			HealthMultiplier = 18,
			Damage = 60,
			AttackRange = 6,
			AttackCooldown = 1.4,
			Speed = 15,
			Scale = 1.4,
			BodyColor = Color3.fromRGB(40, 40, 50),
			BodyDamageMultiplier = 0.5,
			DropOnDeath = nil,
		},
		ExfilBoss = {
			HealthMultiplier = 30,
			Damage = 90,
			AttackRange = 8,
			AttackCooldown = 1.6,
			Speed = 14,
			Scale = 2,
			BodyColor = Color3.fromRGB(120, 20, 20),
			BodyDamageMultiplier = 0.75,
			DropOnDeath = nil,
		},
	} :: { [string]: ZombieType },
}

return Zombies
