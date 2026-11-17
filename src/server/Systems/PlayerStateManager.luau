-- Player health, regeneration, movement speed, downed/revive/bleed-out state, and targetability rules.
-- Perk effects are read from player attributes "Perk_<PerkId>" (set by the perk machines).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Signal = require(Shared.Signal)
local Types = require(Shared.Types)
local Economy = require(Shared.Config.Economy)
local PlayerConfig = require(Shared.Config.PlayerConfig)
local Perks = require(Shared.Config.Perks)
local EconomyManager = require(script.Parent.EconomyManager)

local PlayerStateManager = {}

PlayerStateManager.Damaged = Signal.new() -- (player, amount)
PlayerStateManager.Downed = Signal.new() -- (player)
PlayerStateManager.Revived = Signal.new() -- (player, reviver: Player?)

local lastDamage: { [Player]: number } = {}
local graceUntil: { [Player]: number } = {}
local sprinting: { [Player]: boolean } = {}
local revivePrompts: { [Player]: ProximityPrompt } = {}
local savedJump: { [Player]: { jumpPower: number, jumpHeight: number } } = {}
local bleedToken: { [Player]: number } = {}

local function hasPerk(player: Player, id: string): boolean
	return player:GetAttribute("Perk_" .. id) == true
end
PlayerStateManager.hasPerk = hasPerk

local function stripPerks(player: Player)
	for perkId in Perks do
		player:SetAttribute("Perk_" .. perkId, false)
	end
end

local function clearRevivePrompt(player: Player)
	local prompt = revivePrompts[player]
	if prompt then
		prompt:Destroy()
		revivePrompts[player] = nil
	end
end

function PlayerStateManager.getHumanoid(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

function PlayerStateManager.isAlive(player: Player): boolean
	local humanoid = PlayerStateManager.getHumanoid(player)
	return humanoid ~= nil and humanoid.Health > 0
end

function PlayerStateManager.isDowned(player: Player): boolean
	return player:GetAttribute("Downed") == true
end

-- Zombies chase and hurt only players that are alive and not downed.
function PlayerStateManager.isTargetable(player: Player): boolean
	return PlayerStateManager.isAlive(player) and not PlayerStateManager.isDowned(player)
end

function PlayerStateManager.canShoot(player: Player): boolean
	return PlayerStateManager.isAlive(player)
end

function PlayerStateManager.getTargetablePlayers(): { Player }
	local result = {}
	for _, player in Players:GetPlayers() do
		if PlayerStateManager.isTargetable(player) then
			table.insert(result, player)
		end
	end
	return result
end

-- True when at least one player is in the server and none can fight or self-revive.
function PlayerStateManager.allDown(): boolean
	local players = Players:GetPlayers()
	if #players == 0 then
		return false
	end
	for _, player in players do
		if PlayerStateManager.isTargetable(player) or player:GetAttribute("SelfReviving") == true then
			return false
		end
	end
	return true
end

local function applyMovement(player: Player)
	local humanoid = PlayerStateManager.getHumanoid(player)
	if not humanoid then
		return
	end
	if PlayerStateManager.isDowned(player) then
		humanoid.WalkSpeed = PlayerConfig.DownedSpeed
		return
	end
	local bonus = if hasPerk(player, "Marathon") then (Perks.Marathon.SpeedBonus or 0) else 0
	local base = if sprinting[player] then PlayerConfig.SprintSpeed else PlayerConfig.WalkSpeed
	humanoid.WalkSpeed = base + bonus
end

-- Re-applies max health and speed (call after perks or downed state change).
function PlayerStateManager.refreshStats(player: Player)
	local humanoid = PlayerStateManager.getHumanoid(player)
	if not humanoid then
		return
	end
	local maxHealth = if hasPerk(player, "Ironhide")
		then (Perks.Ironhide.MaxHealth or PlayerConfig.BaseMaxHealth)
		else PlayerConfig.BaseMaxHealth
	local wasFull = humanoid.Health >= humanoid.MaxHealth
	humanoid.MaxHealth = maxHealth
	if wasFull or humanoid.Health > maxHealth then
		humanoid.Health = maxHealth
	end
	applyMovement(player)
end

function PlayerStateManager.revive(player: Player, reviver: Player?): boolean
	if not PlayerStateManager.isDowned(player) then
		return false
	end
	clearRevivePrompt(player)
	bleedToken[player] = (bleedToken[player] or 0) + 1
	player:SetAttribute("Downed", false)
	player:SetAttribute("BleedOutEndsAt", 0)
	player:SetAttribute("SelfReviving", false)

	local humanoid = PlayerStateManager.getHumanoid(player)
	if humanoid and humanoid.Health > 0 then
		local jump = savedJump[player]
		if jump then
			humanoid.JumpPower = jump.jumpPower
			humanoid.JumpHeight = jump.jumpHeight
		end
		humanoid.MaxHealth = PlayerConfig.BaseMaxHealth
		humanoid.Health = PlayerConfig.BaseMaxHealth
	end
	savedJump[player] = nil
	lastDamage[player] = os.clock()
	graceUntil[player] = os.clock() + 2.5
	PlayerStateManager.refreshStats(player)

	if reviver and reviver ~= player then
		reviver:SetAttribute("Revives", ((reviver:GetAttribute("Revives") :: number?) or 0) + 1)
		EconomyManager.add(reviver, Economy.ReviveReward, "Revive", true)
		Net.fireAll("Notify", `{reviver.DisplayName} revived {player.DisplayName}!`, "Info")
	else
		Net.fire(player, "Notify", "Back on your feet!", "Info")
	end

	PlayerStateManager.Revived:Fire(player, reviver)
	return true
end

function PlayerStateManager.enterDowned(player: Player): boolean
	if PlayerStateManager.isDowned(player) or not PlayerStateManager.isAlive(player) then
		return false
	end
	local humanoid = PlayerStateManager.getHumanoid(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return false
	end

	local hadSecondWind = hasPerk(player, "SecondWind")
	stripPerks(player)

	player:SetAttribute("Downs", ((player:GetAttribute("Downs") :: number?) or 0) + 1)
	player:SetAttribute("Downed", true)
	player:SetAttribute("BleedOutEndsAt", workspace:GetServerTimeNow() + PlayerConfig.BleedOutTime)

	savedJump[player] = { jumpPower = humanoid.JumpPower, jumpHeight = humanoid.JumpHeight }
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid.MaxHealth = PlayerConfig.BaseMaxHealth
	humanoid.Health = PlayerConfig.BaseMaxHealth
	humanoid.WalkSpeed = PlayerConfig.DownedSpeed

	clearRevivePrompt(player)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RevivePrompt"
	prompt.ObjectText = player.DisplayName
	prompt.ActionText = "Revive Teammate"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = PlayerConfig.ReviveTime
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	revivePrompts[player] = prompt

	prompt.PromptButtonHoldBegan:Connect(function(reviver)
		local mult = if hasPerk(reviver, "SecondWind") then (Perks.SecondWind.ReviveTimeMultiplier or 0.5) else 1
		prompt.HoldDuration = PlayerConfig.ReviveTime * mult
	end)
	prompt.Triggered:Connect(function(reviver)
		if reviver ~= player and PlayerStateManager.isTargetable(reviver) then
			PlayerStateManager.revive(player, reviver)
		end
	end)

	local token = (bleedToken[player] or 0) + 1
	bleedToken[player] = token
	if hadSecondWind and #PlayerStateManager.getTargetablePlayers() == 0 then
		player:SetAttribute("SelfReviving", true)
		Net.fire(player, "Notify", "Second Wind activating — self-reviving!", "Info")
		task.delay(PlayerConfig.ReviveTime, function()
			if bleedToken[player] == token and PlayerStateManager.isDowned(player) then
				PlayerStateManager.revive(player, player)
			end
		end)
	else
		player:SetAttribute("SelfReviving", false)
	end

	PlayerStateManager.Downed:Fire(player)
	Net.fireAll("Notify", `{player.DisplayName} is down!`, "Error")
	return true
end

function PlayerStateManager.damage(player: Player, amount: number)
	if not PlayerStateManager.isTargetable(player) or os.clock() < (graceUntil[player] or 0) then
		return
	end
	if player:GetAttribute("DevGod") == true then -- set by DevCommands "god" (Studio only)
		return
	end
	local humanoid = PlayerStateManager.getHumanoid(player)
	if not humanoid then
		return
	end
	local hasForceField = player.Character and player.Character:FindFirstChildOfClass("ForceField") ~= nil
	lastDamage[player] = os.clock()
	PlayerStateManager.Damaged:Fire(player, amount)
	local data: Types.EffectData = { Amount = amount }
	Net.fire(player, "Effect", "Damage", data)

	if not hasForceField and humanoid.Health - amount <= 0 then
		PlayerStateManager.enterDowned(player)
	else
		humanoid:TakeDamage(amount)
	end
end

local function onCharacter(player: Player, character: Model)
	graceUntil[player] = os.clock() + 2.5
	-- Remove Roblox's default slow regen; this module regenerates CoD-style instead.
	local defaultHealth = character:WaitForChild("Health", 2)
	if defaultHealth and defaultHealth:IsA("Script") then
		defaultHealth:Destroy()
	end
	character:WaitForChild("Humanoid", 5)
	clearRevivePrompt(player)
	savedJump[player] = nil
	player:SetAttribute("Downed", false)
	player:SetAttribute("BleedOutEndsAt", 0)
	player:SetAttribute("SelfReviving", false)
	sprinting[player] = false
	graceUntil[player] = os.clock() + 2.5
	PlayerStateManager.refreshStats(player)
end

local function onPlayer(player: Player)
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

function PlayerStateManager.init()
	StarterPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
	StarterPlayer.CharacterWalkSpeed = PlayerConfig.WalkSpeed

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastDamage[player] = nil
		graceUntil[player] = nil
		sprinting[player] = nil
		savedJump[player] = nil
		bleedToken[player] = nil
		clearRevivePrompt(player)
	end)

	Net.on("SetSprint", function(player, isSprinting)
		if typeof(isSprinting) ~= "boolean" then
			return
		end
		sprinting[player] = isSprinting
		applyMovement(player)
	end, { rate = 8, burst = 8 })
end

function PlayerStateManager.start()
	local STEP = 0.2
	while true do
		task.wait(STEP)
		local now = os.clock()
		local serverNow = workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			local humanoid = PlayerStateManager.getHumanoid(player)
			if not humanoid or humanoid.Health <= 0 then
				continue
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if character and root and root:IsA("BasePart") and root.Position.Y < 1.2 then
				root.AssemblyLinearVelocity = Vector3.zero
				character:PivotTo(CFrame.new(150, 7.5, 130))
				Net.fire(player, "Notify", "Pulled from the harbour swell!", "Info")
			end
			if PlayerStateManager.isDowned(player) then
				if player:GetAttribute("SelfReviving") ~= true then
					local endsAt = (player:GetAttribute("BleedOutEndsAt") :: number?) or 0
					if endsAt > 0 and serverNow >= endsAt then
						clearRevivePrompt(player)
						player:SetAttribute("Downed", false)
						player:SetAttribute("BleedOutEndsAt", 0)
						humanoid.Health = 0
						Net.fireAll("Notify", `{player.DisplayName} bled out!`, "Error")
					end
				end
			elseif humanoid.Health < humanoid.MaxHealth and now - (lastDamage[player] or 0) >= PlayerConfig.RegenDelay then
				humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + PlayerConfig.RegenPerSecond * STEP)
			end
		end
	end
end

return PlayerStateManager
