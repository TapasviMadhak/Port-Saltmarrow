--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Tags = require(Shared.Tags)
local Types = require(Shared.Types)
local Sounds = require(Shared.Config.Sounds)
local Waves = require(Shared.Config.Waves)
local SoundBank = require(script.Parent.SoundBank)
local WeaponController = require(script.Parent.WeaponController)
local MovementController = require(script.Parent.MovementController)

local LOW_HEALTH = 0.35
local CRITICAL_HEALTH = 0.18
local COUNTDOWN_FROM = 5
local UPGRADED_PITCH = 1.07

local localPlayer = assert(Players.LocalPlayer, "SoundController requires LocalPlayer")

local SoundController = {}

local gameState: Instance
local streak = 0
local lastKillAt = -math.huge

local function stringState(name: string): string
	local value = gameState:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

local function numberState(name: string): number
	local value = gameState:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function countEntries(list: string): number
	local count = 0
	for _ in string.gmatch(list, "[^,]+") do
		count += 1
	end
	return count
end

local function onHit(headshot: boolean, killed: boolean)
	if not killed then
		SoundBank.play(if headshot then "HitHead" else "HitBody")
		return
	end
	SoundBank.play(if headshot then "KillHead" else "KillBody")
	SoundBank.play("CoinDrop")

	local now = os.clock()
	streak = if now - lastKillAt <= Sounds.Streak.Window then streak + 1 else 1
	lastKillAt = now
	if streak >= 2 then
		local semitones = math.min(streak - 2, Sounds.Streak.MaxSemitones)
		task.delay(0.09, SoundBank.play, "StreakTick", { pitch = 2 ^ (semitones / 12) })
	end
	if streak % Sounds.Streak.BonusEvery == 0 then
		task.delay(0.2, SoundBank.play, "StreakBonus")
	end
end

local function bindWeapons()
	local reloadingUntil = 0
	local held: string? = nil

	WeaponController.Fired:Connect(function(slot: Types.WeaponSlotState)
		local entry = Sounds.Weapons[slot.Id]
		if entry then
			SoundBank.play(entry.Fire, { pitch = if slot.Upgraded then UPGRADED_PITCH else 1 })
		end
	end)
	WeaponController.DryFired:Connect(function()
		SoundBank.play("DryFire")
	end)
	WeaponController.Changed:Connect(function(snapshot: Types.WeaponStateSnapshot?)
		local slot = snapshot and snapshot.Slots[snapshot.Current]
		if not snapshot or not slot then
			reloadingUntil = 0
			held = nil
			return
		end
		if held and held ~= slot.Id then
			SoundBank.play("Equip")
		end
		held = slot.Id
		local now = workspace:GetServerTimeNow()
		if snapshot.ReloadingUntil > reloadingUntil and snapshot.ReloadingUntil > now then
			local entry = Sounds.Weapons[slot.Id]
			if entry then
				SoundBank.play(entry.Reload)
			end
		end
		reloadingUntil = snapshot.ReloadingUntil
	end)
	MovementController.Slid:Connect(function()
		SoundBank.play("Slide")
	end)
end

local function bindServerMessages()
	Net.listen("HitMarker", onHit)
	Net.listen("PlayCue", function(name: string, position: Vector3?)
		SoundBank.play(name, if position then { position = position } else nil)
	end)
	Net.listen("Effect", function(name: Types.EffectName, _data: Types.EffectData)
		if name == "Damage" then
			SoundBank.play("Hurt")
		end
	end)
	Net.listen("Notify", function(_text: string, kind: Types.NotifyKind?)
		if kind == "Error" then
			SoundBank.play("Denied")
		end
	end)
	Net.listen("GameOver", function(_summary: Types.GameOverSummary)
		task.delay(0.1, function()
			SoundBank.play(if stringState("Phase") == "Victory" then "Victory" else "GameOver")
		end)
	end)
end

local function bindPlayer()
	local wasDowned = localPlayer:GetAttribute("Downed") == true
	localPlayer:GetAttributeChangedSignal("Downed"):Connect(function()
		local downed = localPlayer:GetAttribute("Downed") == true
		if downed ~= wasDowned then
			SoundBank.play(if downed then "Downed" else "Revived")
		end
		wasDowned = downed
	end)

	local healing = ""
	local healingEndsAt = 0
	localPlayer:GetAttributeChangedSignal("HealingKind"):Connect(function()
		local kind = (localPlayer:GetAttribute("HealingKind") :: string?) or ""
		if kind ~= "" then
			healingEndsAt = workspace:GetServerTimeNow() + 0.5
			SoundBank.play(if kind == "FirstAid" then "FirstAid" else "Bandage")
		elseif healing ~= "" and workspace:GetServerTimeNow() >= healingEndsAt and not wasDowned then
			SoundBank.play("HealDone")
		end
		healing = kind
	end)

	localPlayer:GetAttributeChangedSignal("HintUntil"):Connect(function()
		local showingUntil = localPlayer:GetAttribute("HintUntil")
		if typeof(showingUntil) == "number" and showingUntil > workspace:GetServerTimeNow() then
			SoundBank.play("HintUsed")
		end
	end)
end

local function onState(name: string, handler: () -> ())
	gameState:GetAttributeChangedSignal(name):Connect(handler)
end

local function bindMatch()
	local phase = stringState("Phase")
	onState("Phase", function()
		local previous = phase
		phase = stringState("Phase")
		if phase == "Round" and previous ~= "Round" then
			if Waves.specialType(numberState("Round")) then
				SoundBank.play("SpecialRound")
			end
			SoundBank.play("RoundStart")
		elseif phase == "Intermission" and previous == "Round" then
			SoundBank.play("RoundClear")
		elseif phase == "Intermission" and previous == "Lobby" then
			SoundBank.play("Sail")
		elseif phase == "Exfil" then
			SoundBank.play("BoatHorn")
			task.delay(1.6, SoundBank.play, "TitanRoar")
		end
	end)

	local zones = countEntries(stringState("UnlockedZones"))
	onState("UnlockedZones", function()
		local count = countEntries(stringState("UnlockedZones"))
		if count > zones then
			SoundBank.play("DoorOpen")
		end
		zones = count
	end)

	local keys = countEntries(stringState("FoundKeys"))
	onState("FoundKeys", function()
		local count = countEntries(stringState("FoundKeys"))
		if count > keys then
			SoundBank.play("KeyFound")
		end
		keys = count
	end)

	onState("PowerOn", function()
		if gameState:GetAttribute("PowerOn") == true then
			SoundBank.play("PowerOn")
		end
	end)
	onState("ExfilAvailable", function()
		if gameState:GetAttribute("ExfilAvailable") == true then
			SoundBank.play("LighthouseLit")
		end
	end)
	onState("ExfilBoarding", function()
		if gameState:GetAttribute("ExfilBoarding") == true then
			SoundBank.play("BossDown")
			task.delay(1.2, SoundBank.play, "DoorOpen")
		end
	end)

	local stopHum: (() -> ())? = nil
	onState("GuideKind", function()
		local charging = stringState("GuideKind") == "Hold"
		local reference = gameState:FindFirstChild("GuideTarget")
		local forge = if reference and reference:IsA("ObjectValue") then reference.Value else nil
		if charging and not stopHum and forge and forge:IsA("PVInstance") then
			stopHum = SoundBank.loop("ForgeHum", forge:GetPivot().Position)
		elseif not charging and stopHum then
			stopHum()
			stopHum = nil
		end
	end)
end

local function watchBarricade(barricade: Instance)
	if not barricade:IsA("Model") then
		return
	end
	local planks = (barricade:GetAttribute("Planks") :: number?) or 0
	barricade:GetAttributeChangedSignal("Planks"):Connect(function()
		local count = (barricade:GetAttribute("Planks") :: number?) or 0
		local change = count - planks
		planks = count
		if change == -1 then
			SoundBank.play("PlankTear", { position = barricade:GetPivot().Position })
		elseif change == 1 then
			SoundBank.play("PlankRepair", { position = barricade:GetPivot().Position })
		end
	end)
end

local function bindWorld()
	CollectionService:GetInstanceAddedSignal(Tags.Barricade):Connect(watchBarricade)
	for _, barricade in CollectionService:GetTagged(Tags.Barricade) do
		watchBarricade(barricade)
	end
	CollectionService:GetInstanceAddedSignal(Tags.PowerUp):Connect(function(drop: Instance)
		if drop:IsA("BasePart") then
			SoundBank.play("DropSpawn", { position = drop.Position })
		end
	end)
end

local function bindTickers()
	local nextBeat = 0
	local lastTick = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local character = localPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and localPlayer:GetAttribute("Downed") ~= true then
			local fraction = humanoid.Health / math.max(1, humanoid.MaxHealth)
			if fraction <= LOW_HEALTH and now >= nextBeat then
				nextBeat = now + (if fraction <= CRITICAL_HEALTH then 0.55 else 0.85)
				SoundBank.play("Heartbeat")
			end
		end

		if stringState("Phase") == "Intermission" then
			local seconds = math.ceil(numberState("NextWaveAt") - workspace:GetServerTimeNow())
			if seconds >= 1 and seconds <= COUNTDOWN_FROM and seconds ~= lastTick then
				lastTick = seconds
				SoundBank.play("CountTick", { pitch = if seconds == 1 then 1.35 else 1 })
			end
		else
			lastTick = 0
		end
	end)
end

function SoundController.init()
	gameState = ReplicatedStorage:WaitForChild("GameState")
end

function SoundController.start()
	bindWeapons()
	bindServerMessages()
	bindPlayer()
	bindMatch()
	bindWorld()
	bindTickers()
end

return SoundController
