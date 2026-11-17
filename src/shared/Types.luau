--!strict
-- Types that cross the client/server boundary. Server builds these payloads, client consumes them;
-- both sides annotate with these so a shape change breaks type-checking on both ends together.

-- WeaponState remote (server -> client): one entry per carried weapon.
export type WeaponSlotState = {
	Id: string, -- key into Config/Weapons
	Name: string, -- display name (upgraded name when upgraded)
	Mag: number,
	MagSize: number,
	Reserve: number,
	Upgraded: boolean,
	Automatic: boolean,
	FireInterval: number, -- seconds between shots, perks applied
	Spread: number, -- cone half-angle, degrees
	Pellets: number,
	Range: number,
	Length: number, -- visual gun length (studs)
	Color: Color3?, -- upgrade tint
}

export type WeaponStateSnapshot = {
	Slots: { WeaponSlotState },
	Current: number,
	MaxSlots: number,
	ReloadingUntil: number, -- workspace:GetServerTimeNow() timestamp, 0 = not reloading
}

-- FireWeapon remote (client -> server): (origin: Vector3, directions: FireDirections)
-- One unit vector per pellet; the server checks count, length and spread before raycasting.
export type FireDirections = { Vector3 }

-- Effect remote (server -> client): (name: EffectName, data: EffectData)
export type EffectName = "Damage" | "Repair"
export type EffectData = {
	Amount: number?, -- Damage
	Credits: number?, -- Repair
}

-- Notify remote (server -> client): (text: string, kind: NotifyKind?)
export type NotifyKind = "Round" | "Info" | "Error" | "Dev"

-- HitMarker remote (server -> client): (headshot: boolean, killed: boolean)

-- ClientLog remote (client -> server, Studio only): (kind: LogKind, message: string)
export type LogKind = "out" | "warn" | "error"

-- GameOver remote (server -> client): (summary: GameOverSummary)
export type GameOverPlayerStats = { Name: string, Kills: number, Headshots: number, Downs: number, Revives: number }
export type GameOverSummary = { RoundsSurvived: number, Players: { GameOverPlayerStats } }

return {}
