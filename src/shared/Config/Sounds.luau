--!strict
-- Audio asset IDs and mix settings for Saltmarrow client playback.
-- Weapon fire/reload IDs match the verified Sound objects inside ReplicatedStorage.WeaponModels;
-- UI and gameplay event cues use built-in rbxasset://sounds/ assets for zero third-party asset restrictions.

export type WeaponSoundEntry = {
	Fire: string,
	Reload: string,
	Volume: number?,
	Pitch: number?,
}

export type SoundEntry = {
	Id: string,
	Volume: number?,
	Pitch: number?,
}

local Sounds = {}

Sounds.Weapons = {
	Pistol = {
		Fire = "rbxassetid://3806566911",
		Reload = "rbxassetid://3821789416",
		Volume = 0.55,
		Pitch = 1.0,
	},
	Shotgun = {
		Fire = "rbxassetid://3821792787",
		Reload = "rbxassetid://3821792115",
		Volume = 0.7,
		Pitch = 1.0,
	},
	SMG = {
		Fire = "rbxassetid://4812801977",
		Reload = "rbxassetid://3821793228",
		Volume = 0.5,
		Pitch = 1.05,
	},
	Rifle = {
		Fire = "rbxassetid://3806349898",
		Reload = "rbxassetid://3821787597",
		Volume = 0.6,
		Pitch = 1.0,
	},
	LMG = {
		Fire = "rbxassetid://3806349898",
		Reload = "rbxassetid://3821787597",
		Volume = 0.65,
		Pitch = 0.88,
	},
	Sniper = {
		Fire = "rbxassetid://3821795742",
		Reload = "rbxassetid://3821795168",
		Volume = 0.75,
		Pitch = 1.0,
	},
	PlasmaRay = {
		Fire = "rbxasset://sounds/electronicpingshort.wav",
		Reload = "rbxassetid://3821789416",
		Volume = 0.6,
		Pitch = 1.35,
	},
} :: { [string]: WeaponSoundEntry }

Sounds.Events = {
	HitMarker = {
		Id = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.45,
		Pitch = 1.4,
	},
	KillMarker = {
		Id = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.65,
		Pitch = 1.85,
	},
	Damage = {
		Id = "rbxasset://sounds/uuhhh.mp3",
		Volume = 0.55,
		Pitch = 1.0,
	},
	Repair = {
		Id = "rbxasset://sounds/switch.wav",
		Volume = 0.45,
		Pitch = 1.1,
	},
	RoundStart = {
		Id = "rbxasset://sounds/swordslash.wav",
		Volume = 0.6,
		Pitch = 0.7,
	},
	NotifyInfo = {
		Id = "rbxasset://sounds/button.wav",
		Volume = 0.4,
		Pitch = 1.1,
	},
	NotifyError = {
		Id = "rbxasset://sounds/button.wav",
		Volume = 0.45,
		Pitch = 0.7,
	},
	Victory = {
		Id = "rbxasset://sounds/victory.wav",
		Volume = 0.7,
		Pitch = 1.0,
	},
	GameOver = {
		Id = "rbxasset://sounds/action_get_up.mp3",
		Volume = 0.65,
		Pitch = 0.75,
	},
	Downed = {
		Id = "rbxasset://sounds/uuhhh.mp3",
		Volume = 0.65,
		Pitch = 0.8,
	},
	Revived = {
		Id = "rbxasset://sounds/action_get_up.mp3",
		Volume = 0.55,
		Pitch = 1.15,
	},
} :: { [string]: SoundEntry }

return Sounds
