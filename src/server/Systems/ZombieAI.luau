-- Zombie spawning, damage and behaviour. Each zombie runs one brain coroutine:
--   1. walk to its barricade's OutsidePoint, tear planks until the window is open, climb in
--   2. chase the player dealing the most damage right now (threat), else the nearest; swing at whoever is in reach
--      (PathfindingService, direct MoveTo when close with line of sight)
--   3. melee when in range (cooldown + distance check), despawn and requeue if stuck
-- Special types (Hellhound, Brute, HVT, ExfilBoss) skip the barricade and appear at a window's InsidePoint.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Signal)
local Tags = require(Shared.Tags)
local Zombies = require(Shared.Config.Zombies)
local Waves = require(Shared.Config.Waves)
local MapService = require(script.Parent.MapService)
local BarricadeManager = require(script.Parent.BarricadeManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)

local WALK_ANIMATION = "rbxassetid://507777826" -- Roblox default R15 walk

local ZombieAI = {}

ZombieAI.Died = Signal.new() -- (zombie, killer: Player?, headshot: boolean, typeName: string, position: Vector3)
ZombieAI.Despawned = Signal.new() -- (zombie) removed without a kill (stuck); callers may requeue it

type ZombieData = {
	typeName: string,
	config: any,
	damage: number,
	dead: boolean,
	humanoid: Humanoid,
	root: BasePart,
}

local info: { [Model]: ZombieData } = {}
local templates: { [string]: Model } = {}
local container: Folder

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function buildTemplate(typeName: string): Model?
	local config = Zombies.Types[typeName]
	if not config then
		return nil
	end
	local body = config.BodyColor
	local dark = body:Lerp(Color3.new(0, 0, 0), 0.45)
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = body
	description.LeftArmColor = body
	description.RightArmColor = body
	description.TorsoColor = dark
	description.LeftLegColor = dark
	description.RightLegColor = dark

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn(`[ZombieAI] could not build {typeName} rig: {model}`)
		return nil
	end
	model.Name = typeName
	for _, name in { "Animate", "Health" } do
		local s = model:FindFirstChild(name)
		if s then
			s:Destroy()
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = true
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 40
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	-- arms out in front: the classic zombie pose
	for _, side in { "Left", "Right" } do
		local arm = model:FindFirstChild(side .. "UpperArm")
		local motor = arm and arm:FindFirstChild(side .. "Shoulder")
		if motor and motor:IsA("Motor6D") then
			motor.C0 = motor.C0 * CFrame.Angles(math.rad(85), 0, 0)
		end
	end
	if config.Scale ~= 1 then
		model:ScaleTo(config.Scale)
	end
	return model
end

local function getTemplate(typeName: string): Model?
	local template = templates[typeName]
	if not template then
		template = buildTemplate(typeName)
		if template then
			templates[typeName] = template
		end
	end
	return template
end

local function nearestTarget(position: Vector3): (Player?, BasePart?, number)
	local best, bestRoot, bestDistance = nil, nil, math.huge
	for _, player in PlayerStateManager.getTargetablePlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local d = (root.Position - position).Magnitude
			if d < bestDistance then
				best, bestRoot, bestDistance = player, root, d
			end
		end
	end
	return best, bestRoot, bestDistance
end

-- Threat: damage a player has dealt to zombies, halving every THREAT_HALF_LIFE seconds. The horde chases
-- the biggest threat within AGGRO_RANGE, so one player can draw zombies off while another revives.
local THREAT_HALF_LIFE = 3
local THREAT_MIN = 25 -- below this a player has stopped shooting for a while
local AGGRO_RANGE = 160
local threat: { [Player]: { value: number, at: number } } = setmetatable({}, { __mode = "k" }) :: any

local function threatOf(player: Player): number
	local t = threat[player]
	if not t then
		return 0
	end
	return t.value * 0.5 ^ ((os.clock() - t.at) / THREAT_HALF_LIFE)
end

local function chooseTarget(position: Vector3): (Player?, BasePart?, number)
	local best, bestRoot, bestDistance, bestThreat = nil, nil, math.huge, THREAT_MIN
	for _, player in PlayerStateManager.getTargetablePlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local d = (root.Position - position).Magnitude
			local t = threatOf(player)
			if d <= AGGRO_RANGE and t > bestThreat then
				best, bestRoot, bestDistance, bestThreat = player, root, d, t
			end
		end
	end
	if best then
		return best, bestRoot, bestDistance
	end
	return nearestTarget(position)
end

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude

local function hasLineOfSight(from: BasePart, to: BasePart): boolean
	local exclude: { Instance } = { container }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	losParams.FilterDescendantsInstances = exclude
	return workspace:Raycast(from.Position, to.Position - from.Position, losParams) == nil
end

local function kill(model: Model, killer: Player?, headshot: boolean)
	local data = info[model]
	if not data or data.dead then
		return
	end
	data.dead = true
	info[model] = nil
	local position = data.root.Position
	CollectionService:RemoveTag(model, Tags.Zombie)
	data.humanoid.Health = 0
	Debris:AddItem(model, 4)
	ZombieAI.Died:Fire(model, killer, headshot, data.typeName, position)
end

function ZombieAI.despawn(model: Model)
	local data = info[model]
	if not data then
		return
	end
	data.dead = true
	info[model] = nil
	model:Destroy()
	ZombieAI.Despawned:Fire(model)
end

local function enterThroughBarricade(model: Model, data: ZombieData, barricade: Model)
	local humanoid, root = data.humanoid, data.root
	local function alive()
		return info[model] == data
	end
	local outside = barricade:FindFirstChild("OutsidePoint") :: BasePart?
	local inside = barricade:FindFirstChild("InsidePoint") :: BasePart?
	if not outside or not inside then
		return
	end

	local t0 = os.clock()
	while alive() and flatDistance(root.Position, outside.Position) > 3 and os.clock() - t0 < 15 do
		humanoid:MoveTo(outside.Position)
		task.wait(0.3)
	end
	while alive() and BarricadeManager.getPlanks(barricade) > 0 do
		humanoid:MoveTo(outside.Position)
		task.wait(Zombies.PlankTearTime)
		if alive() then
			BarricadeManager.tear(barricade)
		end
	end
	local t1 = os.clock()
	while alive() and flatDistance(root.Position, inside.Position) > 3 and os.clock() - t1 < 6 do
		humanoid:MoveTo(inside.Position)
		task.wait(0.3)
	end
end

local function brain(model: Model, data: ZombieData, barricade: Model?)
	local humanoid, root, config = data.humanoid, data.root, data.config
	local function alive()
		return info[model] == data and model.Parent ~= nil
	end

	if barricade then
		enterThroughBarricade(model, data, barricade)
	end

	local path = PathfindingService:CreatePath({
		AgentRadius = 2 * config.Scale,
		AgentHeight = 5 * config.Scale,
		AgentCanJump = true,
		WaypointSpacing = 6,
	})
	local waypoints: { PathWaypoint }? = nil
	local waypointIndex = 0
	local lastPath = 0
	local lastAttack = 0
	local recompute = Zombies.PathRecomputeInterval * (0.8 + math.random() * 0.6)
	local progressPosition, progressTime = root.Position, os.clock()

	while alive() do
		if root.Position.Y < 1.8 then
			ZombieAI.despawn(model)
			return
		end
		local target, targetRoot, distance = chooseTarget(root.Position)
		local now = os.clock()
		if not target or not targetRoot then
			humanoid:MoveTo(root.Position)
			progressTime = now
			task.wait(0.5)
			continue
		end

		-- chasing someone else doesn't make a zombie ignore the player standing in its face
		local victim, victimRoot, victimDistance = target, targetRoot, distance
		if distance > config.AttackRange then
			local np, nr, nd = nearestTarget(root.Position)
			if np and nr and nd <= config.AttackRange then
				victim, victimRoot, victimDistance = np, nr, nd
			end
		end
		if
			victimDistance <= config.AttackRange
			and math.abs(victimRoot.Position.Y - root.Position.Y) < 6
			and now - lastAttack >= config.AttackCooldown
		then
			lastAttack = now
			PlayerStateManager.damage(victim, data.damage)
		end

		local sameElevation = math.abs(targetRoot.Position.Y - root.Position.Y) < 2.2
		if sameElevation and distance <= Zombies.DirectChaseDistance and hasLineOfSight(root, targetRoot) then
			humanoid:MoveTo(targetRoot.Position)
			waypoints = nil
		else
			if not waypoints or now - lastPath >= recompute then
				lastPath = now
				local ok = pcall(function()
					path:ComputeAsync(root.Position, targetRoot.Position)
				end)
				if ok and path.Status == Enum.PathStatus.Success then
					waypoints = path:GetWaypoints()
					waypointIndex = 2
				else
					waypoints = nil
					if sameElevation then
						humanoid:MoveTo(targetRoot.Position)
					else
						humanoid:MoveTo(root.Position)
					end
				end
			end
			if waypoints then
				local waypoint = waypoints[waypointIndex]
				if waypoint then
					if waypoint.Action == Enum.PathWaypointAction.Jump then
						humanoid.Jump = true
					end
					humanoid:MoveTo(waypoint.Position)
					if flatDistance(root.Position, waypoint.Position) < 3 then
						waypointIndex += 1
					end
				else
					waypoints = nil
					if sameElevation then
						humanoid:MoveTo(targetRoot.Position)
					end
				end
			end
		end

		if (root.Position - progressPosition).Magnitude > 3 or distance <= config.AttackRange + 2 then
			progressPosition, progressTime = root.Position, now
		elseif now - progressTime > Zombies.DespawnIfStuckAfter then
			ZombieAI.despawn(model)
			return
		end
		task.wait(0.1)
	end
end

export type SpawnOptions = { skipBarricade: boolean? }

-- Spawns a zombie of `typeName` scaled for `round` at a ZombieSpawnPoint. Returns the model or nil.
function ZombieAI.spawn(typeName: string, round: number, spawnPoint: BasePart, options: SpawnOptions?): Model?
	local config = Zombies.Types[typeName]
	local template = getTemplate(typeName)
	if not config or not template then
		return nil
	end
	local barricade = BarricadeManager.get(spawnPoint:GetAttribute("Barricade"))
	local skip = (options and options.skipBarricade) or typeName ~= "Walker"

	local position = spawnPoint.Position
	if skip and barricade then
		local inside = barricade:FindFirstChild("InsidePoint") :: BasePart?
		if inside then
			position = inside.Position
		end
	end

	local model = template:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local health = math.max(1, math.floor(Waves.health(round, #Players:GetPlayers()) * config.HealthMultiplier))
	humanoid.MaxHealth = health
	humanoid.Health = health
	local speed = config.Speed
	if not speed then
		local low, high = Waves.speedRange(round)
		speed = low + math.random() * (high - low)
	end
	humanoid.WalkSpeed = speed
	local damage = if typeName == "Walker" then Waves.damage(round, config.Damage) else config.Damage

	model:PivotTo(CFrame.new(position + Vector3.new(0, 1.5 * config.Scale, 0)))
	model:SetAttribute("ZombieType", typeName)
	CollectionService:AddTag(model, Tags.Zombie)
	MapService.setCollisionGroup(model, MapService.Groups.Zombies)
	model.Parent = container
	pcall(function()
		root:SetNetworkOwner(nil)
	end)

	local data: ZombieData = {
		typeName = typeName,
		config = config,
		damage = damage,
		dead = false,
		humanoid = humanoid,
		root = root,
	}
	info[model] = data
	humanoid.Died:Connect(function()
		kill(model, nil, false) -- falls / other deaths; no-op if already killed by damage()
	end)

	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local animation = Instance.new("Animation")
	animation.AnimationId = WALK_ANIMATION
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(animation)
	end)
	if ok and track then
		track.Looped = true
		track:Play()
		track:AdjustSpeed(math.clamp(speed / 12, 0.5, 2))
	end

	task.spawn(brain, model, data, if skip then nil else barricade)
	return model
end

-- Applies damage. Returns true if this hit killed the zombie, false if it survived,
-- nil if the model is not a living zombie (already dead, not a zombie).
function ZombieAI.damage(model: Model, amount: number, attacker: Player?, headshot: boolean): boolean?
	local data = info[model]
	if not data or data.dead then
		return nil
	end
	local humanoid = data.humanoid
	if attacker then
		threat[attacker] = { value = threatOf(attacker) + math.min(amount, humanoid.Health), at = os.clock() }
	end
	humanoid.Health = math.max(0, humanoid.Health - amount)
	if humanoid.Health <= 0 then
		kill(model, attacker, headshot)
		return true
	end
	return false
end

-- Living zombie model that owns `part`, if any.
function ZombieAI.fromPart(part: Instance): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		if info[model] then
			return model
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

function ZombieAI.getType(model: Model): (string?, any)
	local data = info[model]
	if not data then
		return nil, nil
	end
	return data.typeName, data.config
end

function ZombieAI.getAlive(): { Model }
	local list = {}
	for model in info do
		table.insert(list, model)
	end
	return list
end

function ZombieAI.getAliveCount(): number
	local n = 0
	for _ in info do
		n += 1
	end
	return n
end

-- Boosts walk speed on living stragglers so the final zombies cannot be kited indefinitely.
function ZombieAI.enrageRemaining(minSpeed: number)
	for _, data in info do
		if not data.dead and data.humanoid.Parent and data.humanoid.WalkSpeed < minSpeed then
			data.humanoid.WalkSpeed = minSpeed
		end
	end
end

-- Kills every living zombie (Nuke). Kill events fire with `killer` (may be nil).
function ZombieAI.killAll(killer: Player?)
	for model in table.clone(info) do
		kill(model, killer, false)
	end
end

-- Removes every zombie silently (match reset).
function ZombieAI.clear()
	for model, data in table.clone(info) do
		data.dead = true
		info[model] = nil
		model:Destroy()
	end
end

function ZombieAI.getContainer(): Folder
	return container
end

function ZombieAI.init()
	local existing = workspace:FindFirstChild("Zombies")
	if existing then
		existing:Destroy()
	end
	container = Instance.new("Folder")
	container.Name = "Zombies"
	container.Parent = workspace
end

function ZombieAI.start()
	-- Build rigs up front so the first spawn of each type doesn't hitch.
	for typeName in Zombies.Types do
		getTemplate(typeName)
	end
end

return ZombieAI
