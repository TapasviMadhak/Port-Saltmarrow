--!strict

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sounds = require(Shared.Config.Sounds)

local MIN_VOLUME = 0.03
local MAX_VOLUME = 5
local FADE_TIME = 0.12
local SAFETY_LIFETIME = 12
local DEFAULT_VOICES = 3
local ROLLOFF_MIN = 12

export type PlayOptions = {
	position: Vector3?,
	pitch: number?,
	scale: number?,
}

local SoundBank = {}

local groups: { [string]: SoundGroup } = {}
local lastPlayed: { [string]: number } = {}
local voices: { [string]: { () -> () } } = {}
local lastPick: { [string]: number } = {}
local templates: { [number]: Sound } = {}
local random = Random.new()

local function assetId(id: number): string
	return `rbxassetid://{id}`
end

local function pickClip(name: string, ids: { number }): number
	if #ids == 1 then
		return ids[1]
	end
	local index = random:NextInteger(1, #ids)
	if index == lastPick[name] then
		index = index % #ids + 1
	end
	lastPick[name] = index
	return ids[index]
end

local function volumeFor(level: number, id: number, scale: number): number
	local clip = Sounds.Clips[id]
	local peak = if clip then math.max(1, clip.Peak) else 200
	return math.clamp(level / peak * scale, MIN_VOLUME, MAX_VOLUME)
end

local function newSound(id: number): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = assetId(id)
	return sound
end

local function makeSound(cue: Sounds.Cue, id: number, position: Vector3?, scale: number): (Sound, Instance)
	local template = templates[id]
	local sound = if template then template:Clone() else newSound(id)
	sound.Volume = volumeFor(cue.Level, id, scale)
	sound.SoundGroup = groups[cue.Group]
	if not position then
		sound.Parent = groups[cue.Group]
		return sound, sound
	end
	local anchor = Instance.new("Attachment")
	anchor.Name = "SoundSpot"
	anchor.Parent = workspace.Terrain
	anchor.WorldPosition = position
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = ROLLOFF_MIN
	sound.RollOffMaxDistance = cue.Range or 100
	sound.Parent = anchor
	return sound, anchor
end

local function startAt(sound: Sound, id: number)
	local clip = Sounds.Clips[id]
	sound:Play()
	if clip and clip.Start > 0 then
		sound.TimePosition = clip.Start
	end
end

function SoundBank.play(name: string, options: PlayOptions?)
	local cue = Sounds.Cues[name]
	if not cue then
		warn(`[SoundBank] unknown cue "{name}"`)
		return
	end
	local now = os.clock()
	if cue.Cooldown and now - (lastPlayed[name] or -math.huge) < cue.Cooldown then
		return
	end
	local position = if options then options.position else nil
	local camera = workspace.CurrentCamera
	if position and camera and (camera.CFrame.Position - position).Magnitude > (cue.Range or 100) then
		return
	end
	local playing = voices[name]
	if not playing then
		playing = {}
		voices[name] = playing
	end
	if #playing >= (cue.Voices or DEFAULT_VOICES) then
		if not cue.Steal then
			return
		end
		playing[1]()
	end
	lastPlayed[name] = now

	local id = pickClip(name, cue.Ids)
	local sound, root = makeSound(cue, id, position, (options and options.scale) or 1)
	local jitter = cue.Jitter or 0
	local speed = (cue.Pitch or 1) * ((options and options.pitch) or 1) * (1 + random:NextNumber(-jitter, jitter))
	sound.PlaybackSpeed = speed

	local finished = false
	local function finish()
		if finished then
			return
		end
		finished = true
		local index = table.find(playing, finish)
		if index then
			table.remove(playing, index)
		end
		root:Destroy()
	end
	table.insert(playing, finish)

	sound.Ended:Once(finish)
	startAt(sound, id)
	if cue.Length then
		task.delay(cue.Length / speed, function()
			if not finished then
				TweenService:Create(sound, TweenInfo.new(FADE_TIME), { Volume = 0 }):Play()
				task.delay(FADE_TIME, finish)
			end
		end)
	end
	task.delay(SAFETY_LIFETIME, finish)

	if cue.Layers then
		for _, layer in cue.Layers do
			if layer.Delay then
				task.delay(layer.Delay, SoundBank.play, layer.Cue, options)
			else
				SoundBank.play(layer.Cue, options)
			end
		end
	end
end

function SoundBank.loop(name: string, position: Vector3): () -> ()
	local cue = Sounds.Cues[name]
	if not cue then
		return function() end
	end
	local id = cue.Ids[1]
	local sound, root = makeSound(cue, id, position, 1)
	sound.Looped = true
	startAt(sound, id)
	return function()
		root:Destroy()
	end
end

function SoundBank.names(): { string }
	local names = {}
	for name in Sounds.Cues do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

function SoundBank.init()
	local master = SoundService:FindFirstChild("SaltmarrowSfx")
	if not master or not master:IsA("SoundGroup") then
		local created = Instance.new("SoundGroup")
		created.Name = "SaltmarrowSfx"
		created.Volume = 1
		created.Parent = SoundService
		master = created
	end
	for name, volume in Sounds.GroupVolume do
		local group = Instance.new("SoundGroup")
		group.Name = name
		group.Volume = volume
		group.Parent = master
		groups[name] = group
	end
end

function SoundBank.start()
	local library = Instance.new("Folder")
	library.Name = "LoadedSounds"
	library.Parent = SoundService
	local queued: { Instance } = {}
	for _, cue in Sounds.Cues do
		for _, id in cue.Ids do
			if not templates[id] then
				local sound = newSound(id)
				sound.Parent = library
				templates[id] = sound
				table.insert(queued, sound)
			end
		end
	end
	ContentProvider:PreloadAsync(queued)
end

return SoundBank
