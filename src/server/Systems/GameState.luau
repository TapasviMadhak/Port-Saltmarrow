--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DEFAULTS: { [string]: any } = {
	Round = 0,
	Phase = "Lobby",
	ZombiesRemaining = 0,
	PowerOn = false,
	UnlockedZones = "",
	ClearedZoneWaves = "",
	CurrentZoneWaveCleared = false,
	FoundKeys = "",
	ObjectiveChecklist = "STAGE 1/6 · FERRY PIER|0:Clear Wave 1 on Ferry Pier|-1:Unlock Main Lobby Gate ($750)",
	HintTargetPos = Vector3.zero,
	GuideAction = "",
	GuidePlace = "",
	GuideKind = "",
	GuideStage = "",
	GuideStepId = "",
	LobbyLeader = "",
	PartyCode = "",
	NextWaveAt = 0,
	ExfilAvailable = false,
	ExfilBoarding = false,
	ExfilBossHP = 0,
	ExfilBossMaxHP = 0,
	InstaKillEndsAt = 0,
	DoublePointsEndsAt = 0,
	NextZoneGoal = "",
	LancePedestal = Vector3.zero,
	TeamCredits = 500,
}

local KEPT_ON_RESET: { [string]: boolean } = { PartyCode = true }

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
		if not KEPT_ON_RESET[key] then
			f:SetAttribute(key, value)
		end
	end
end

return GameState
