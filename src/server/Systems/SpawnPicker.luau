--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tags = require(Shared.Tags)
local Zombies = require(Shared.Config.Zombies)
local MapService = require(script.Parent.MapService)
local PlayerStateManager = require(script.Parent.PlayerStateManager)

local SpawnPicker = {}

type Candidate = { point: BasePart, score: number }

local function targetPositions(): { Vector3 }
	local positions = {}
	for _, player in PlayerStateManager.getTargetablePlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(positions, root.Position)
		end
	end
	return positions
end

local function walkScore(from: Vector3, to: Vector3): number
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z).Magnitude
	return flat + math.abs(to.Y - from.Y) * Zombies.VerticalDistanceWeight
end

local function tooCloseToSomeone(position: Vector3, positions: { Vector3 }): boolean
	for _, other in positions do
		if (other - position).Magnitude < Zombies.MinSpawnDistance then
			return true
		end
	end
	return false
end

local function pickClosest(points: { Instance }, focus: Vector3, positions: { Vector3 }): BasePart?
	local clear: { Candidate } = {}
	local crowded: { Candidate } = {}
	for _, point in points do
		if point:IsA("BasePart") then
			local entry = { point = point, score = walkScore(focus, point.Position) }
			table.insert(if tooCloseToSomeone(point.Position, positions) then crowded else clear, entry)
		end
	end
	local pool = if #clear > 0 then clear else crowded
	if #pool == 0 then
		return nil
	end
	table.sort(pool, function(a, b)
		return a.score < b.score
	end)
	return pool[math.random(1, math.min(Zombies.SpawnChoices, #pool))].point
end

function SpawnPicker.near(focus: Vector3): BasePart?
	return pickClosest(MapService.getActive(Tags.SpawnPoint), focus, targetPositions())
end

function SpawnPicker.nearPlayers(): BasePart?
	local positions = targetPositions()
	if #positions == 0 then
		return nil
	end
	return pickClosest(MapService.getActive(Tags.SpawnPoint), positions[math.random(1, #positions)], positions)
end

return SpawnPicker
