--!strict
-- Replicated match state: attributes on ReplicatedStorage.GameState, read by the client HUD.
-- Only the server writes here. Created lazily so any system may call set() during init.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DEFAULTS: { [string]: any } = {
	Round = 0,
	Phase = "Lobby", -- Lobby | Intermission | Round | Exfil | Victory | GameOver
	ZombiesRemaining = 0,
	PowerOn = false,
	UnlockedZones = "",
	ClearedZoneWaves = "",
	CurrentZoneWaveCleared = false,
	FoundKeys = "",
	ObjectiveChecklist = "STAGE 1/6 · FERRY PIER|0:Clear Wave 1 on Ferry Pier|-1:Unlock Main Lobby Gate ($750)",
	HintTargetPos = Vector3.new(150, 7, 70),
	HintTargetLabel = "Main Lobby Gate (North end of Ferry Pier)",
	MissionText = "Spawn [Zone 1]: Defeat the wave & open the Pier-Head Gate to the Main Lobby", -- HUD side-mission tracker line
	MissionEndsAt = 0, -- workspace:GetServerTimeNow() timestamp, 0 = no timer
	ExfilEndsAt = 0,
	LobbyLeader = "", -- DisplayName of the player who can sail
	NextWaveAt = 0, -- workspace:GetServerTimeNow() when the next wave starts (HUD countdown)
	ExfilAvailable = false,
	ExfilBellPos = Vector3.new(-36, 5, 155),
	ExfilBossHP = 0,
	ExfilBossMaxHP = 0,
	InstaKillEndsAt = 0,
	DoublePointsEndsAt = 0,
	StageDirectorText = "OBJECTIVE 1/6: Clear the Ferry Pier & unlock the Main Lobby Gate ($750 Team)",
	NextZoneGoal = "2",
	TeamCredits = 500,
}

local GameState = {}

local folder: Folder? = nil

local function ensure(): Folder
	local current = folder
	if current and current.Parent then
		return current
	end
	local existing = ReplicatedStorage:FindFirstChild("GameState")
	if existing then
		existing:Destroy()
	end
	local created = Instance.new("Folder")
	created.Name = "GameState"
	for key, value in DEFAULTS do
		created:SetAttribute(key, value)
	end
	created.Parent = ReplicatedStorage
	folder = created
	return created
end

function GameState.init()
	ensure()
end

function GameState.set(key: string, value: any)
	assert(DEFAULTS[key] ~= nil, `Unknown GameState key "{key}"`)
	ensure():SetAttribute(key, value)
end

function GameState.get(key: string): any
	return ensure():GetAttribute(key)
end

function GameState.reset()
	local f = ensure()
	for key, value in DEFAULTS do
		f:SetAttribute(key, value)
	end
end

return GameState
