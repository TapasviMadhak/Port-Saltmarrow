-- Boarded windows. Zombies tear planks off from outside; players hold F (ProximityPrompt on the
-- InsidePoint) to rebuild them one at a time for a per-round-capped credit reward.
-- State lives in the barricade model's "Planks" attribute; plank parts just mirror it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Signal = require(Shared.Signal)
local Tags = require(Shared.Tags)
local Types = require(Shared.Types)
local EconomyManager = require(script.Parent.EconomyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)

local BarricadeManager = {}

BarricadeManager.Changed = Signal.new() -- (barricade, planks)

local byName: { [string]: Model } = {}
local prompts: { [Model]: ProximityPrompt } = {}

local function maxPlanks(barricade: Model): number
	return barricade:GetAttribute("MaxPlanks") or 5
end

function BarricadeManager.getPlanks(barricade: Model): number
	return barricade:GetAttribute("Planks") or 0
end

local function plankParts(barricade: Model): { BasePart }
	local folder = barricade:FindFirstChild("Planks")
	local planks = {}
	if folder then
		for _, p in folder:GetChildren() do
			if p:IsA("BasePart") then
				table.insert(planks, p)
			end
		end
	end
	table.sort(planks, function(a, b)
		return (a:GetAttribute("PlankIndex") or 0) < (b:GetAttribute("PlankIndex") or 0)
	end)
	return planks
end

local function apply(barricade: Model)
	local count = BarricadeManager.getPlanks(barricade)
	for i, plank in plankParts(barricade) do
		local present = i <= count
		plank.Transparency = if present then 0 else 1
		plank.CanCollide = present
		plank.CanQuery = false -- bullets pass through boards
	end
	local prompt = prompts[barricade]
	if prompt then
		prompt.Enabled = count < maxPlanks(barricade)
	end
	BarricadeManager.Changed:Fire(barricade, count)
end

function BarricadeManager.tear(barricade: Model): boolean
	local count = BarricadeManager.getPlanks(barricade)
	if count <= 0 then
		return false
	end
	barricade:SetAttribute("Planks", count - 1)
	apply(barricade)
	return true
end

function BarricadeManager.repair(barricade: Model): boolean
	local count = BarricadeManager.getPlanks(barricade)
	if count >= maxPlanks(barricade) then
		return false
	end
	barricade:SetAttribute("Planks", count + 1)
	apply(barricade)
	return true
end

function BarricadeManager.repairAll()
	for _, barricade in byName do
		barricade:SetAttribute("Planks", maxPlanks(barricade))
		apply(barricade)
	end
end

function BarricadeManager.get(name: string?): Model?
	return if name then byName[name] else nil
end

local function setup(instance: Instance)
	if not instance:IsA("Model") or byName[instance.Name] == instance then
		return
	end
	local barricade = instance
	byName[barricade.Name] = barricade
	barricade:SetAttribute("Planks", maxPlanks(barricade))

	local inside = barricade:FindFirstChild("InsidePoint")
	if inside then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Repair"
		prompt.ObjectText = "Barricade"
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.HoldDuration = 0.4
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = inside
		prompts[barricade] = prompt
		prompt.Triggered:Connect(function(player)
			if not PlayerStateManager.isTargetable(player) then
				return
			end
			if BarricadeManager.repair(barricade) then
				local data: Types.EffectData = { Credits = EconomyManager.awardPlank(player) }
				Net.fire(player, "Effect", "Repair", data)
			end
		end)
	end
	apply(barricade)
end

-- Tag removed (or barricade destroyed): drop the prompt and forget the barricade.
local function teardown(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local prompt = prompts[instance]
	if prompt then
		prompt:Destroy() -- also disconnects its Triggered handler
		prompts[instance] = nil
	end
	if byName[instance.Name] == instance then
		byName[instance.Name] = nil
	end
end

function BarricadeManager.init()
	CollectionService:GetInstanceAddedSignal(Tags.Barricade):Connect(setup)
	CollectionService:GetInstanceRemovedSignal(Tags.Barricade):Connect(teardown)
	for _, barricade in CollectionService:GetTagged(Tags.Barricade) do
		setup(barricade)
	end
end

return BarricadeManager
