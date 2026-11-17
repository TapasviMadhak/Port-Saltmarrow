--!strict
-- Healing supplies. Each player carries Bandages and FirstAid (player attributes, server-owned), starts a
-- match with PlayerConfig.Supplies[kind].Start, and uses one with Q / E (the "UseHeal" remote): it takes
-- UseTime seconds, then heals Heal * MaxHealth. MedSupply crates on the map hand out one at a time and
-- refill after PlayerConfig.SupplyRestock seconds.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Tags = require(Shared.Tags)
local PlayerConfig = require(Shared.Config.PlayerConfig)
local MapService = require(script.Parent.MapService)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local WaveManager = require(script.Parent.WaveManager)

local SupplyManager = {}

local KINDS = PlayerConfig.Supplies
local healToken: { [Player]: number } = {}

local function count(player: Player, kind: string): number
	return (player:GetAttribute(kind) :: number?) or 0
end

local function resetPlayer(player: Player)
	for kind, cfg in KINDS do
		player:SetAttribute(kind, cfg.Start)
	end
	player:SetAttribute("HealingKind", "")
	player:SetAttribute("HealingUntil", 0)
	healToken[player] = (healToken[player] or 0) + 1
end

local function stopHealing(player: Player)
	healToken[player] = (healToken[player] or 0) + 1
	player:SetAttribute("HealingKind", "")
	player:SetAttribute("HealingUntil", 0)
end

local function useHeal(player: Player, kind: any)
	if typeof(kind) ~= "string" or not KINDS[kind] then
		return
	end
	local cfg = KINDS[kind]
	local humanoid = PlayerStateManager.getHumanoid(player)
	if not humanoid or not PlayerStateManager.isTargetable(player) then
		return
	end
	if (player:GetAttribute("HealingUntil") :: number? or 0) > workspace:GetServerTimeNow() then
		return -- already healing
	end
	if count(player, kind) <= 0 then
		Net.fire(player, "Notify", `No {string.lower(cfg.Name)}s left. Supply crates restock around the map.`, "Error")
		return
	end
	if humanoid.Health >= humanoid.MaxHealth then
		Net.fire(player, "Notify", "You're already at full health.", "Error")
		return
	end
	healToken[player] = (healToken[player] or 0) + 1
	local token = healToken[player]
	player:SetAttribute("HealingKind", kind)
	player:SetAttribute("HealingUntil", workspace:GetServerTimeNow() + cfg.UseTime)
	task.delay(cfg.UseTime, function()
		if healToken[player] ~= token then
			return
		end
		player:SetAttribute("HealingKind", "")
		player:SetAttribute("HealingUntil", 0)
		local hum = PlayerStateManager.getHumanoid(player)
		if not hum or not PlayerStateManager.isTargetable(player) then
			return -- went down mid-use: the supply is not spent
		end
		player:SetAttribute(kind, count(player, kind) - 1)
		hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * cfg.Heal)
	end)
end

local function setupCrate(inst: Instance)
	if not inst:IsDescendantOf(workspace) then
		return
	end
	local kind = inst:GetAttribute("Kind")
	if typeof(kind) ~= "string" or not KINDS[kind] then
		return
	end
	local host = if inst:IsA("BasePart") then inst else (inst :: Model).PrimaryPart
	if not host or host:FindFirstChild("SupplyPrompt") then
		return
	end
	local cfg = KINDS[kind]
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SupplyPrompt"
	prompt.ObjectText = if kind == "Bandage" then "Bandages" else "First aid kits"
	prompt.ActionText = `Take a {string.lower(cfg.Name)}`
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = host
	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) or not MapService.isInstanceActive(inst) then
			return
		end
		if count(player, kind) >= cfg.Max then
			Net.fire(player, "Notify", `You can carry {cfg.Max} at most.`, "Error")
			return
		end
		player:SetAttribute(kind, count(player, kind) + 1)
		prompt.Enabled = false
		inst:SetAttribute("Stocked", false)
		task.delay(PlayerConfig.SupplyRestock, function()
			if inst.Parent then
				prompt.Enabled = true
				inst:SetAttribute("Stocked", true)
			end
		end)
	end)
	inst:SetAttribute("Stocked", true)
end

SupplyManager.use = useHeal -- DevCommands "use <Bandage|FirstAid>"

function SupplyManager.init()
	Players.PlayerAdded:Connect(resetPlayer)
	for _, p in Players:GetPlayers() do
		resetPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		healToken[p] = nil
	end)
	PlayerStateManager.Downed:Connect(stopHealing)
	WaveManager.MatchReset:Connect(function()
		for _, p in Players:GetPlayers() do
			resetPlayer(p)
		end
		for _, inst in CollectionService:GetTagged(Tags.MedSupply) do
			local host = if inst:IsA("BasePart") then inst else (inst :: Model).PrimaryPart
			local prompt = host and host:FindFirstChild("SupplyPrompt")
			if prompt and prompt:IsA("ProximityPrompt") then
				prompt.Enabled = true
			end
			inst:SetAttribute("Stocked", true)
		end
	end)
	Net.on("UseHeal", useHeal, { rate = 4, burst = 4 })
	CollectionService:GetInstanceAddedSignal(Tags.MedSupply):Connect(setupCrate)
	for _, inst in CollectionService:GetTagged(Tags.MedSupply) do
		setupCrate(inst)
	end
end

return SupplyManager
