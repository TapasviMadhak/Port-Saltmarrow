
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

local WALK_ANIMATION = "rbxassetid://507777826"
local RELOCATABLE = { Walker = true, Hellhound = true }
local SHADOW_PARTS = { Head = true, UpperTorso = true, LowerTorso = true }
local UNUSED_STATES = {
	Enum.HumanoidStateType.Swimming,
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.Ragdoll,
	Enum.HumanoidStateType.Seated,
	Enum.HumanoidStateType.PlatformStanding,
	Enum.HumanoidStateType.Climbing,
}

local ZombieAI = {}

ZombieAI.Died = Signal.new()
ZombieAI.Despawned = Signal.new()

type ZombieData = {
	typeName: string,
	config: any,
	damage: number,
	dead: boolean,
	humanoid: Humanoid,
	root: BasePart,
	crowdAngle: number,
	turner: AlignOrientation?,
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
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanTouch = false
			d.CastShadow = SHADOW_PARTS[d.Name] == true
		end
	end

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

local THREAT_HALF_LIFE = 3
local THREAT_MIN = 25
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

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.RespectCanCollide = true
floorParams.IgnoreWater = true

local function flatten(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function ignoreBodies()
	local exclude: { Instance } = { container }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	floorParams.FilterDescendantsInstances = exclude
end

local function floorHeight(from: Vector3): number?
	local hit = workspace:Raycast(from, Vector3.new(0, -Zombies.Crowd.FloorProbeDepth, 0), floorParams)
	return if hit then hit.Position.Y else nil
end

local function canStandAt(spot: Vector3, targetPosition: Vector3, feet: number): boolean
	local height = floorHeight(spot)
	if not height or math.abs(height - feet) > Zombies.Crowd.MaxStep then
		return false
	end
	local level = feet + Zombies.Crowd.ClearanceHeight
	local from = Vector3.new(targetPosition.X, level, targetPosition.Z)
	local to = Vector3.new(spot.X, level, spot.Z)
	return workspace:Raycast(from, to - from, floorParams) == nil
end

local function ownDirection(data: ZombieData): Vector3
	return Vector3.new(math.cos(data.crowdAngle), 0, math.sin(data.crowdAngle))
end

local function neighbourPush(data: ZombieData): Vector3
	local push = Vector3.zero
	for _, other in info do
		if other ~= data then
			local apart = flatten(data.root.Position - other.root.Position)
			local gap = Zombies.Crowd.PersonalSpace * (data.config.Scale + other.config.Scale) / 2
			local distance = apart.Magnitude
			if distance < gap then
				local away = if distance > 0.05 then apart.Unit else ownDirection(data)
				push += away * (gap - distance)
			end
		end
	end
	local limit = Zombies.Crowd.MaxPush * data.config.Scale
	return if push.Magnitude > limit then push.Unit * limit else push
end

local function standOffDistance(config: any): number
	return config.AttackRange * Zombies.Crowd.StandOffFraction
end

local function crowdSpot(data: ZombieData, targetPosition: Vector3): Vector3?
	local standOff = standOffDistance(data.config)
	local fromTarget = flatten(data.root.Position - targetPosition)
	local bearing = if fromTarget.Magnitude > 0.05 then fromTarget.Unit else ownDirection(data)
	local push = neighbourPush(data)
	local spread = bearing * standOff + push
	if spread.Magnitude < standOff then
		spread = (if spread.Magnitude > 0.05 then spread.Unit else bearing) * standOff
	end
	local sideways = push - bearing * push:Dot(bearing)
	local slid = (bearing * standOff + sideways).Unit * standOff
	ignoreBodies()
	local feet = floorHeight(targetPosition) or targetPosition.Y - Zombies.Crowd.FootDrop
	for _, candidate in { spread, slid, bearing * standOff } do
		local spot = targetPosition + candidate
		if canStandAt(spot, targetPosition, feet) then
			return spot
		end
	end
	return nil
end

local function faceTowards(data: ZombieData, targetPosition: Vector3)
	local root = data.root
	local flat = Vector3.new(targetPosition.X, root.Position.Y, targetPosition.Z)
	if (flat - root.Position).Magnitude < 0.1 then
		return
	end
	local turner = data.turner
	if not turner then
		local attachment = Instance.new("Attachment")
		attachment.Name = "TurnAttachment"
		attachment.Parent = root
		local created = Instance.new("AlignOrientation")
		created.Name = "TurnToTarget"
		created.Mode = Enum.OrientationAlignmentMode.OneAttachment
		created.Attachment0 = attachment
		created.Responsiveness = Zombies.Crowd.TurnResponsiveness
		created.MaxTorque = 1e6
		created.Parent = root
		data.turner = created
		turner = created
	end
	local active = turner :: AlignOrientation
	active.CFrame = CFrame.lookAt(root.Position, flat).Rotation
	active.Enabled = true
	data.humanoid.AutoRotate = false
end

local function faceWhereWalking(data: ZombieData)
	if data.turner then
		data.turner.Enabled = false
	end
	data.humanoid.AutoRotate = true
end

local function isEngaging(data: ZombieData, targetRoot: BasePart): boolean
	local reach = standOffDistance(data.config) + Zombies.Crowd.EngageMargin
	return flatDistance(data.root.Position, targetRoot.Position) <= reach
		and math.abs(targetRoot.Position.Y - data.root.Position.Y) < Zombies.Crowd.MaxHeightGap
		and hasLineOfSight(data.root, targetRoot)
end

local function holdAround(data: ZombieData, targetRoot: BasePart)
	local spot = crowdSpot(data, targetRoot.Position)
	if not spot then
		local tooFar = flatDistance(data.root.Position, targetRoot.Position) > standOffDistance(data.config)
		spot = if tooFar then targetRoot.Position else data.root.Position
	end
	if flatDistance(data.root.Position, spot :: Vector3) > Zombies.Crowd.ArriveDistance then
		data.humanoid:MoveTo(spot :: Vector3)
	else
		data.humanoid:MoveTo(data.root.Position)
	end
	faceTowards(data, targetRoot.Position)
end

local function kill(model: Model, killer: Player?, headshot: boolean)
	local data = info[model]
	if not data or data.dead then
		return
	end
	data.dead = true
	info[model] = nil
	faceWhereWalking(data)
	local position = data.root.Position
	CollectionService:RemoveTag(model, Tags.Zombie)
	data.humanoid.Health = 0
	Debris:AddItem(model, Zombies.CorpseLifetime)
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

local pathsInFlight = 0

local function repathDelay(distance: number): number
	local base = Zombies.PathRecomputeInterval
	if distance < 30 then
		return base
	elseif distance < 70 then
		return base * 2
	end
	return base * 4
end

local function computeRoute(path: Path, from: Vector3, to: Vector3): { PathWaypoint }?
	pathsInFlight += 1
	local ok = pcall(function()
		path:ComputeAsync(from, to)
	end)
	pathsInFlight -= 1
	if ok and path.Status == Enum.PathStatus.Success then
		return path:GetWaypoints()
	end
	return nil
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
	local jitter = 0.8 + math.random() * 0.4
	local farSince: number? = nil
	local progressPosition, progressTime = root.Position, os.clock()

	while alive() do
		if root.Position.Y < 1.8 then
			ZombieAI.despawn(model)
			return
		end
		local target, targetRoot, distance = chooseTarget(root.Position)
		local now = os.clock()
		if not target or not targetRoot then
			faceWhereWalking(data)
			humanoid:MoveTo(root.Position)
			progressTime = now
			task.wait(0.5)
			continue
		end

		local nearestDistance = distance
		if RELOCATABLE[data.typeName] and distance > Zombies.RelocateDistance then
			local _, _, closest = nearestTarget(root.Position)
			nearestDistance = closest
		end
		if RELOCATABLE[data.typeName] and nearestDistance > Zombies.RelocateDistance then
			local since = farSince or now
			farSince = since
			if now - since > Zombies.RelocateAfter then
				ZombieAI.despawn(model)
				return
			end
		else
			farSince = nil
		end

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
			model:SetAttribute("AttackCount", ((model:GetAttribute("AttackCount") :: number?) or 0) + 1)
			PlayerStateManager.damage(victim, data.damage)
		end

		local sameElevation = math.abs(targetRoot.Position.Y - root.Position.Y) < 2.2
		local engaging = isEngaging(data, targetRoot)
		if not engaging then
			faceWhereWalking(data)
		end
		if engaging then
			holdAround(data, targetRoot)
			waypoints = nil
		elseif sameElevation and distance <= Zombies.DirectChaseDistance and hasLineOfSight(root, targetRoot) then
			humanoid:MoveTo(targetRoot.Position)
			waypoints = nil
		else
			local pause = if waypoints then repathDelay(distance) else Zombies.PathRetryDelay
			local due = now - lastPath >= pause * jitter
			if due and pathsInFlight < Zombies.MaxConcurrentPaths then
				lastPath = now
				waypoints = computeRoute(path, root.Position, targetRoot.Position)
				if not alive() then
					return
				end
				if waypoints then
					waypointIndex = 2
				elseif sameElevation then
					humanoid:MoveTo(targetRoot.Position)
				else
					humanoid:MoveTo(root.Position)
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

		if engaging or (root.Position - progressPosition).Magnitude > 3 or distance <= config.AttackRange + 2 then
			progressPosition, progressTime = root.Position, now
		elseif now - progressTime > Zombies.DespawnIfStuckAfter then
			ZombieAI.despawn(model)
			return
		end
		task.wait(Zombies.ThinkInterval)
	end
end

export type SpawnOptions = { skipBarricade: boolean? }

function ZombieAI.spawn(typeName: string, round: number, spawnPoint: BasePart, options: SpawnOptions?): Model?
	local config = Zombies.Types[typeName]
	local template = getTemplate(typeName)
	if not config or not template or ZombieAI.getAliveCount() >= Zombies.MaxAlive then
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
	for _, state in UNUSED_STATES do
		humanoid:SetStateEnabled(state, false)
	end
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
		crowdAngle = math.random() * math.pi * 2,
		turner = nil,
	}
	info[model] = data
	humanoid.Died:Connect(function()
		kill(model, nil, false)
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

function ZombieAI.enrageRemaining(minSpeed: number)
	for _, data in info do
		if not data.dead and data.humanoid.Parent and data.humanoid.WalkSpeed < minSpeed then
			data.humanoid.WalkSpeed = minSpeed
		end
	end
end

function ZombieAI.killAll(killer: Player?)
	for model in table.clone(info) do
		kill(model, killer, false)
	end
end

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

	for typeName in Zombies.Types do
		getTemplate(typeName)
	end
end

return ZombieAI
