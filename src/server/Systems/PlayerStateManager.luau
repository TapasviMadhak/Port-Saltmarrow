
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
local Missions = require(Shared.Config.Missions)
local EconomyManager = require(script.Parent.EconomyManager)
local LobbyManager = require(script.Parent.LobbyManager)
local MapService = require(script.Parent.MapService)
local UiTheme = require(Shared.UiTheme)

local PlayerStateManager = {}

PlayerStateManager.Damaged = Signal.new()
PlayerStateManager.Downed = Signal.new()
PlayerStateManager.Revived = Signal.new()

local lastDamage: { [Player]: number } = {}
local graceUntil: { [Player]: number } = {}
local sprinting: { [Player]: boolean } = {}
local revivePrompts: { [Player]: ProximityPrompt } = {}
local savedJump: { [Player]: { jumpPower: number, jumpHeight: number } } = {}
local bleedToken: { [Player]: number } = {}
local lastSlide: { [Player]: number } = {}
local slideToken: { [Player]: number } = {}
local safeSpots: { [Player]: { Vector3 } } = {}

local WATER_LEVEL = 1.2
local SAFE_MIN_HEIGHT = 2.5
local SAFE_HISTORY = 6
local DEFAULT_RESCUE = Vector3.new(150, 7.5, 130)

local function hasPerk(player: Player, id: string): boolean
	return player:GetAttribute("Perk_" .. id) == true
end
PlayerStateManager.hasPerk = hasPerk

local function stripPerks(player: Player)
	for perkId in Perks do
		player:SetAttribute("Perk_" .. perkId, false)
	end
end

local PRONE = CFrame.new(0, -2.4, 0) * CFrame.Angles(math.rad(-82), 0, 0)
local SLIDING = CFrame.new(0, -1.7, 0) * CFrame.Angles(math.rad(38), 0, 0)

local function poseRoot(character: Model, offset: CFrame?)
	local hrp = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	local rootAttachment = hrp and hrp:FindFirstChild("RootRigAttachment")
	local joint = hrp and hrp:FindFirstChild("RootJoint")
	if rootAttachment and rootAttachment:IsA("Attachment") and humanoid then
		local standing = rootAttachment:GetAttribute("StandCFrame")
		if typeof(standing) ~= "CFrame" then
			standing = rootAttachment.CFrame
			rootAttachment:SetAttribute("StandCFrame", standing)
		end
		rootAttachment.CFrame = if offset then offset * (standing :: CFrame) else standing :: CFrame
		humanoid:BuildRigFromAttachments()
	elseif joint and joint:IsA("Motor6D") then
		local standing = joint:GetAttribute("StandC0")
		if typeof(standing) ~= "CFrame" then
			standing = joint.C0
			joint:SetAttribute("StandC0", standing)
		end
		joint.C0 = if offset then offset * (standing :: CFrame) else standing :: CFrame
	end
end

local function setProne(player: Player, prone: boolean)
	local character = player.Character
	if not character then
		return
	end
	slideToken[player] = (slideToken[player] or 0) + 1
	poseRoot(character, if prone then PRONE else nil)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.CollisionGroup = if prone then MapService.Groups.Downed else MapService.Groups.Players
		end
	end
	if humanoid then
		humanoid.CameraOffset = if prone then Vector3.new(0, -2.3, 0) else Vector3.zero
	end
end

local function addDownedMarker(player: Player, root: BasePart)
	local bb = Instance.new("BillboardGui")
	bb.Name = "DownedMarker"
	bb.Size = UDim2.fromOffset(180, 40)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 400
	bb.PlayerToHideFrom = player
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = UiTheme.Font.Strong
	label.TextSize = 18
	label.TextColor3 = UiTheme.Color.Flag
	label.TextStrokeTransparency = 0.3
	label.Text = `{player.DisplayName} needs a revive`
	label.Parent = bb
	bb.Parent = root
end

local function clearRevivePrompt(player: Player)
	local prompt = revivePrompts[player]
	if prompt then
		prompt:Destroy()
		revivePrompts[player] = nil
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local marker = root and root:FindFirstChild("DownedMarker")
	if marker then
		marker:Destroy()
	end
	setProne(player, false)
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

function PlayerStateManager.finalStageReached(): boolean
	return MapService.isZoneUnlocked(Missions.FinalZone)
end

function PlayerStateManager.respawnFallen()
	if PlayerStateManager.finalStageReached() then
		return
	end
	for _, player in Players:GetPlayers() do
		if not PlayerStateManager.isAlive(player) then
			task.spawn(function()
				player:LoadCharacter()
			end)
		end
	end
end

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
		Net.fire(reviver, "PlayCue", "ReviveGiven")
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
	addDownedMarker(player, root)
	setProne(player, true)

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
	if player:GetAttribute("DevGod") == true then
		return
	end
	if os.clock() - (lastDamage[player] or 0) < PlayerConfig.HitCooldown then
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

local function endSlidePose(player: Player)
	local character = player.Character
	if character and not PlayerStateManager.isDowned(player) then
		poseRoot(character, nil)
	end
end

local function onSlide(player: Player, active: any)
	if typeof(active) ~= "boolean" or not PlayerStateManager.isTargetable(player) then
		return
	end
	local character = player.Character
	if not character then
		return
	end
	if not active then
		slideToken[player] = (slideToken[player] or 0) + 1
		endSlidePose(player)
		return
	end
	if os.clock() - (lastSlide[player] or 0) < PlayerConfig.Slide.Cooldown * 0.8 then
		return
	end
	lastSlide[player] = os.clock()
	local token = (slideToken[player] or 0) + 1
	slideToken[player] = token
	poseRoot(character, SLIDING)
	task.delay(PlayerConfig.Slide.Duration, function()
		if slideToken[player] == token then
			endSlidePose(player)
		end
	end)
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

local function rememberSafeSpot(player: Player, character: Model, root: BasePart)
	local exclude: { Instance } = { character }
	local zombies = workspace:FindFirstChild("Zombies")
	if zombies then
		table.insert(exclude, zombies)
	end
	groundParams.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -5, 0), groundParams)
	if not hit or hit.Material == Enum.Material.Water or hit.Position.Y < SAFE_MIN_HEIGHT then
		return
	end
	local history = safeSpots[player] or {}
	safeSpots[player] = history
	table.insert(history, root.Position)
	if #history > SAFE_HISTORY then
		table.remove(history, 1)
	end
end

local function pullFromWater(player: Player, character: Model, root: BasePart)
	root.AssemblyLinearVelocity = Vector3.zero
	if LobbyManager.isLobby() then
		LobbyManager.placeInLobby(player)
	else
		local history = safeSpots[player]
		local spot = if history and history[1] then history[1] else DEFAULT_RESCUE
		character:PivotTo(CFrame.new(spot + Vector3.new(0, 1.5, 0)) * root.CFrame.Rotation)
	end
	Net.fire(player, "PlayCue", "Splash")
	Net.fire(player, "Notify", "Pulled out of the water.", "Info")
end

local function onCharacter(player: Player, character: Model)
	safeSpots[player] = nil
	graceUntil[player] = os.clock() + 2.5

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
		lastSlide[player] = nil
		slideToken[player] = nil
		safeSpots[player] = nil
	end)

	Net.on("SetSprint", function(player, isSprinting)
		if typeof(isSprinting) ~= "boolean" then
			return
		end
		sprinting[player] = isSprinting
		applyMovement(player)
	end, { rate = 8, burst = 8 })
	Net.on("Slide", onSlide, { rate = 6, burst = 6 })
end

function PlayerStateManager.start()
	local STEP = 0.2
	while true do
		task.wait(STEP)
		Players.RespawnTime = if LobbyManager.isLobby() then PlayerConfig.RespawnTime.Lobby else PlayerConfig.RespawnTime.Match
		local now = os.clock()
		local serverNow = workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			local humanoid = PlayerStateManager.getHumanoid(player)
			if not humanoid or humanoid.Health <= 0 then
				continue
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if character and root and root:IsA("BasePart") then
				if root.Position.Y < WATER_LEVEL then
					pullFromWater(player, character, root)
				elseif not LobbyManager.isLobby() then
					rememberSafeSpot(player, character, root)
				end
			end
			if PlayerStateManager.isDowned(player) then
				if player:GetAttribute("SelfReviving") ~= true then
					local endsAt = (player:GetAttribute("BleedOutEndsAt") :: number?) or 0
					if endsAt > 0 and serverNow >= endsAt then
						clearRevivePrompt(player)
						player:SetAttribute("Downed", false)
						player:SetAttribute("BleedOutEndsAt", 0)
						humanoid.Health = 0
						local fate = if PlayerStateManager.finalStageReached() then "was lost to the sea" else "bled out"
						Net.fireAll("Notify", `{player.DisplayName} {fate}!`, "Error")
					end
				end
			elseif humanoid.Health < humanoid.MaxHealth and now - (lastDamage[player] or 0) >= PlayerConfig.RegenDelay then
				humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + PlayerConfig.RegenPerSecond * STEP)
			end
		end
	end
end

return PlayerStateManager
