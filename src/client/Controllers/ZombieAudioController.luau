--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tags = require(Shared.Tags)
local SoundBank = require(script.Parent.SoundBank)

local THINK_INTERVAL = 0.15
local HEARING_RANGE = 100
local HURT_GAP = 0.55
local STEP_GAP = 0.6
local STEP_MIN_SPEED = 3

type Voice = {
	Idle: string,
	Attack: string,
	Death: string,
	Hurt: string,
	Spawn: string?,
	Heavy: boolean,
	IdleMin: number,
	IdleMax: number,
}

local WALKER: Voice = { Idle = "ZombieIdle", Attack = "ZombieAttack", Death = "ZombieDeath", Hurt = "ZombieHurt", Heavy = false, IdleMin = 3.5, IdleMax = 9 }
local HOUND: Voice = { Idle = "HoundIdle", Attack = "HoundAttack", Death = "HoundDeath", Hurt = "ZombieHurt", Heavy = false, IdleMin = 2.5, IdleMax = 6 }
local BRUTE: Voice = { Idle = "BruteIdle", Attack = "BruteAttack", Death = "BruteDeath", Hurt = "ZombieHurt", Spawn = "BruteRoar", Heavy = true, IdleMin = 3, IdleMax = 6 }
local TITAN: Voice = { Idle = "BruteIdle", Attack = "BruteAttack", Death = "BruteDeath", Hurt = "ZombieHurt", Spawn = "TitanRoar", Heavy = true, IdleMin = 3, IdleMax = 5 }

local VOICES: { [string]: Voice } = {
	Walker = WALKER,
	Hellhound = HOUND,
	Brute = BRUTE,
	HVT = BRUTE,
	ExfilBoss = TITAN,
}

type Tracked = {
	voice: Voice,
	root: BasePart,
	dead: boolean,
	nextIdle: number,
	nextStep: number,
	lastHurt: number,
}

local ZombieAudioController = {}

local tracked: { [Model]: Tracked } = {}
local random = Random.new()

local function at(entry: Tracked): { position: Vector3 }
	return { position = entry.root.Position }
end

local function track(model: Instance)
	if not model:IsA("Model") or tracked[model] then
		return
	end
	local root = model:WaitForChild("HumanoidRootPart", 5)
	local humanoid = model:WaitForChild("Humanoid", 5)
	if not root or not root:IsA("BasePart") or not humanoid or not humanoid:IsA("Humanoid") or tracked[model] then
		return
	end
	local kind = model:GetAttribute("ZombieType")
	local voice = VOICES[if typeof(kind) == "string" then kind else model.Name] or WALKER
	local entry: Tracked = {
		voice = voice,
		root = root,
		dead = false,
		nextIdle = os.clock() + random:NextNumber(0.4, voice.IdleMax),
		nextStep = 0,
		lastHurt = 0,
	}
	tracked[model] = entry

	local health = humanoid.Health
	humanoid.HealthChanged:Connect(function(value)
		local lost = value < health
		health = value
		if entry.dead or not lost then
			return
		end
		if value <= 0 then
			entry.dead = true
			SoundBank.play(voice.Death, at(entry))
		elseif os.clock() - entry.lastHurt >= HURT_GAP then
			entry.lastHurt = os.clock()
			SoundBank.play(voice.Hurt, at(entry))
		end
	end)
	model:GetAttributeChangedSignal("AttackCount"):Connect(function()
		if not entry.dead then
			SoundBank.play(voice.Attack, at(entry))
		end
	end)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			tracked[model] = nil
		end
	end)
	if voice.Spawn then
		SoundBank.play(voice.Spawn, at(entry))
	end
end

local function think()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local now = os.clock()
	local ear = camera.CFrame.Position
	for model, entry in tracked do
		if not model:IsDescendantOf(workspace) then
			tracked[model] = nil
			continue
		end
		if entry.dead or (entry.root.Position - ear).Magnitude > HEARING_RANGE then
			continue
		end
		if now >= entry.nextIdle then
			entry.nextIdle = now + random:NextNumber(entry.voice.IdleMin, entry.voice.IdleMax)
			SoundBank.play(entry.voice.Idle, at(entry))
		end
		if entry.voice.Heavy and now >= entry.nextStep and entry.root.AssemblyLinearVelocity.Magnitude > STEP_MIN_SPEED then
			entry.nextStep = now + STEP_GAP
			SoundBank.play("BruteStep", at(entry))
		end
	end
end

function ZombieAudioController.start()
	CollectionService:GetInstanceAddedSignal(Tags.Zombie):Connect(track)
	for _, model in CollectionService:GetTagged(Tags.Zombie) do
		task.spawn(track, model)
	end
	while true do
		task.wait(THINK_INTERVAL)
		think()
	end
end

return ZombieAudioController
