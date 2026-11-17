--!strict
-- Client audio controller for weapons, UI alerts, combat hits, and match states.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Sounds = require(Shared.Config.Sounds)
local Types = require(Shared.Types)
local WeaponController = require(script.Parent.WeaponController)

local localPlayer = assert(Players.LocalPlayer, "SoundController requires LocalPlayer")
local rng = Random.new()

local SoundController = {}

local soundGroup: SoundGroup
local gameState: Instance
local lastReloadingUntil = 0
local lastDamageSoundAt = 0
local wasDowned = false

local function playOneShot(id: string, volume: number?, pitch: number?)
	if id == "" or not soundGroup then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume or 0.5
	sound.PlaybackSpeed = pitch or 1
	sound.PlayOnRemove = false
	sound.SoundGroup = soundGroup
	sound.Parent = soundGroup

	local cleaned = false
	local function cleanup()
		if cleaned then
			return
		end
		cleaned = true
		if sound.Parent then
			sound:Destroy()
		end
	end

	sound.Ended:Once(cleanup)
	task.delay(6, cleanup)
	sound:Play()
end

local function playEvent(key: string, pitchMultiplier: number?)
	local entry = Sounds.Events[key]
	if not entry then
		return
	end
	local pitch = (entry.Pitch or 1) * (pitchMultiplier or 1)
	playOneShot(entry.Id, entry.Volume, pitch)
end

local function resolveGameOverAudio()
	local phase = gameState:GetAttribute("Phase")
	if phase == "Victory" then
		playEvent("Victory")
	else
		playEvent("GameOver")
	end
end

function SoundController.init()
	local existing = SoundService:FindFirstChild("SaltmarrowSfx")
	if existing and existing:IsA("SoundGroup") then
		soundGroup = existing
	else
		local group = Instance.new("SoundGroup")
		group.Name = "SaltmarrowSfx"
		group.Volume = 1
		group.Parent = SoundService
		soundGroup = group
	end
	gameState = ReplicatedStorage:WaitForChild("GameState")
end

function SoundController.start()
	WeaponController.Fired:Connect(function(slot: Types.WeaponSlotState)
		local entry = Sounds.Weapons[slot.Id]
		if not entry then
			return
		end
		local basePitch = entry.Pitch or 1
		local upgradedMult = if slot.Upgraded then 1.06 else 1
		local jitter = rng:NextNumber(-0.03, 0.03)
		playOneShot(entry.Fire, entry.Volume, basePitch * upgradedMult + jitter)
	end)

	WeaponController.Changed:Connect(function(snapshot: Types.WeaponStateSnapshot?)
		if not snapshot then
			lastReloadingUntil = 0
			return
		end
		local now = workspace:GetServerTimeNow()
		if snapshot.ReloadingUntil > lastReloadingUntil and snapshot.ReloadingUntil > now then
			local slot = snapshot.Slots[snapshot.Current]
			if slot then
				local entry = Sounds.Weapons[slot.Id]
				if entry then
					playOneShot(entry.Reload, (entry.Volume or 0.5) * 0.85, entry.Pitch or 1)
				end
			end
		end
		lastReloadingUntil = snapshot.ReloadingUntil
	end)

	Net.listen("HitMarker", function(headshot: boolean, killed: boolean)
		if killed then
			playEvent("KillMarker", if headshot then 1.1 else 1)
		else
			playEvent("HitMarker", if headshot then 1.15 else 1)
		end
	end)

	Net.listen("Effect", function(name: Types.EffectName, _data: Types.EffectData)
		if name == "Damage" then
			local now = os.clock()
			if now - lastDamageSoundAt >= 0.15 then
				lastDamageSoundAt = now
				playEvent("Damage", rng:NextNumber(0.95, 1.05))
			end
		elseif name == "Repair" then
			playEvent("Repair")
		end
	end)

	Net.listen("Notify", function(_text: string, kind: Types.NotifyKind?)
		if kind == "Dev" then
			return
		end
		if kind == "Round" then
			playEvent("RoundStart")
		elseif kind == "Error" then
			playEvent("NotifyError")
		else
			playEvent("NotifyInfo")
		end
	end)

	Net.listen("GameOver", function(_summary: Types.GameOverSummary)
		local phase = gameState:GetAttribute("Phase")
		if phase == "Victory" or phase == "GameOver" then
			resolveGameOverAudio()
		else
			-- Wait one tick if GameState attribute replication lags behind the RemoteEvent.
			task.delay(0.05, resolveGameOverAudio)
		end
	end)

	wasDowned = localPlayer:GetAttribute("Downed") == true
	localPlayer:GetAttributeChangedSignal("Downed"):Connect(function()
		local downed = localPlayer:GetAttribute("Downed") == true
		if downed and not wasDowned then
			playEvent("Downed")
		elseif not downed and wasDowned then
			playEvent("Revived")
		end
		wasDowned = downed
	end)
end

return SoundController
