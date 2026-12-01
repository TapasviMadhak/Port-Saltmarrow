--!strict

export type WeaponSlotState = {
	Id: string,
	Name: string,
	Mag: number,
	MagSize: number,
	Reserve: number,
	Upgraded: boolean,
	Automatic: boolean,
	FireInterval: number,
	Spread: number,
	Pellets: number,
	Range: number,
	Length: number,
	Color: Color3?,
}

export type WeaponStateSnapshot = {
	Slots: { WeaponSlotState },
	Current: number,
	MaxSlots: number,
	ReloadingUntil: number,
}

export type FireDirections = { Vector3 }

export type EffectName = "Damage" | "Repair"
export type EffectData = {
	Amount: number?,
	Credits: number?,
}

export type NotifyKind = "Round" | "Info" | "Error" | "Dev"

export type LogKind = "out" | "warn" | "error"

export type GameOverPlayerStats = { Name: string, Kills: number, Headshots: number, Downs: number, Revives: number }
export type GameOverSummary = { RoundsSurvived: number, Players: { GameOverPlayerStats } }

return {}
