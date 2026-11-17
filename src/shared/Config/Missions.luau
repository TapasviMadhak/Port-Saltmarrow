--!strict
-- Optional mid-round side missions, started from MissionTerminal parts (MissionType attribute).
local Missions = {
	CooldownAfterMission = 60, -- seconds before any terminal can be used again
	MinRound = 2,

	Types = {
		DataDownload = {
			DisplayName = "Data Download",
			Description = "Defend the uplink: stay in the zone or kill zombies inside it",
			Duration = 60,
			Radius = 18,
			KillsRequired = 20,
			RewardCredits = 1250, -- each living player
			RewardWeapon = true, -- random Mystery Box weapon to the activator
		},
		HVTBounty = {
			DisplayName = "HVT Bounty",
			Description = "Kill the armored elite before it escapes",
			TimeLimit = 90,
			RewardCredits = 1500, -- each living player
			RewardWeapon = false,
		},
		PowerNodeRepair = {
			DisplayName = "Power Node Repair",
			Description = "Repair the 3 sparking circuit boxes",
			TimeLimit = 90,
			NodesRequired = 3,
			RepairHoldTime = 2,
			RewardCredits = 1000,
			RewardWeapon = true,
		},
	},
}

return Missions
