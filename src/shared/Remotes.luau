--!strict
-- The single list of remotes. The server creates them (see Net); clients only wait for them.
-- Adding a remote = adding a name here. Payload types live in Types.luau.
return {
	Events = {
		-- client -> server (every handler is rate-limited and validated server-side)
		"FireWeapon", -- (origin: Vector3, directions: Types.FireDirections)
		"ReloadWeapon", -- ()
		"EquipSlot", -- (slot: number)
		"SetSprint", -- (sprinting: boolean)
		"UseHeal", -- (kind: "Bandage" | "FirstAid")
		"RequestWeaponState", -- () client asks for a fresh WeaponState snapshot (e.g. on load)
		"DevCommand", -- (commandLine: string) Studio playtests only; ignored in live servers
		"ClientLog", -- (kind: Types.LogKind, message: string) Studio only: client warnings/errors -> StudioBridge
		-- server -> client
		"WeaponState", -- (snapshot: Types.WeaponStateSnapshot)
		"Notify", -- (text: string, kind: Types.NotifyKind?)
		"HitMarker", -- (headshot: boolean, killed: boolean)
		"Effect", -- (name: Types.EffectName, data: Types.EffectData)
		"GameOver", -- (summary: Types.GameOverSummary)
	},
}
