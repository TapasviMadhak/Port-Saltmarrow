--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Tags = require(Shared.Tags)
local Economy = require(Shared.Config.Economy)
local Perks = require(Shared.Config.Perks)
local Weapons = require(Shared.Config.Weapons)
local Missions = require(Shared.Config.Missions)
local MapService = require(script.Parent.MapService)
local EconomyManager = require(script.Parent.EconomyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local WaveManager = require(script.Parent.WaveManager)
local WeaponSystem = require(script.Parent.WeaponSystem)
local MissionManager = require(script.Parent.MissionManager)

local InteractionManager = {}

type SavedPart = {
	part: BasePart,
	transparency: number,
	canCollide: boolean,
	canQuery: boolean,
}

type SavedDoorState = {
	inst: Instance,
	prompt: ProximityPrompt,
	parts: { SavedPart },
	lights: { { inst: PointLight, enabled: boolean } },
	guis: { { inst: SurfaceGui, enabled: boolean } },
}

type DoorEntry = {
	inst: Instance,
	prompt: ProximityPrompt,
	baseCost: number,
	fromZone: string?,
	toZone: string?,
	requiredKey: string?,
	requiresPower: boolean,
	doorLabel: string?,
}

local KEY_LOCATIONS: { [string]: string } = {
	Key_Boatyard = "Chart Table inside the Harbourmaster's Office [Zone 2]",
	Key_Cannery = "east workbench inside Tregarth & Son Boat Shed [Zone 5]",
	Key_UpperLobby = "Foreman's Desk inside the Canning Co. [Zone 3]",
	Key_Lighthouse = "Long Counter inside the Customs House [Zone 4]",
}

local keyDisplayName = MapService.getKeyDisplayName

local prompts: { [Instance]: ProximityPrompt } = {}
local openedDoors: { [Instance]: SavedDoorState } = {}
local doorEntries: { DoorEntry } = {}
local powerSwitches: { { inst: Instance, prompt: ProximityPrompt, dial: BasePart? } } = {}
local lootChests: { { inst: Instance, prompt: ProximityPrompt } } = {}

local function activePlayerCount(leaving: Player?): number
	local count = 0
	for _, p in Players:GetPlayers() do
		if p ~= leaving then
			count += 1
		end
	end
	return math.max(1, count)
end

local function missingFuse(toZone: string?): number?
	local index = if toZone then Missions.GateFuses[toZone] else nil
	if index and not MissionManager.hasFuse(index) then
		return index
	end
	return nil
end

local function computeDoorActionText(entry: DoorEntry, pc: number): string
	if not WaveManager.isZoneWaveCleared(entry.fromZone) then
		return "Locked: clear a wave here first"
	end
	local missingPower = entry.requiresPower and not MapService.isPowerOn()
	local missingKey = entry.requiredKey ~= nil and not MapService.hasKey(entry.requiredKey)
	if missingPower and missingKey then
		if entry.requiredKey == "Key_UpperLobby" then
			return "Locked (Need Cannery Power & Upper Lobby Key)"
		end
		return `Locked (Need Cannery Power & {keyDisplayName(entry.requiredKey)})`
	elseif missingPower then
		return "Locked (Turn On Main Dynamo in Cannery)"
	elseif missingKey then
		return `Locked (Need {keyDisplayName(entry.requiredKey)})`
	elseif missingFuse(entry.toZone) then
		return `Locked (Take lighthouse fuse {missingFuse(entry.toZone)} first)`
	elseif entry.baseCost > 0 then
		local needed = Economy.teamCost(entry.baseCost, pc)
		return "Unlock Gate ($" .. tostring(needed) .. " Team)"
	elseif entry.requiredKey then
		return "Unlock Gate (Use " .. keyDisplayName(entry.requiredKey) .. ")"
	else
		return "Unlock Gate"
	end
end

local function buildLockHint(missingPower: boolean, missingKey: boolean, requiredKey: string?): string
	if missingPower and missingKey then
		if requiredKey == "Key_UpperLobby" then
			return "Locked — turn on the Main Dynamo and find the Upper Lobby Key (Foreman's Desk) inside the Canning Co. [Zone 3]!"
		end
		local loc = if requiredKey then KEY_LOCATIONS[requiredKey] else nil
		return `Locked — turn on the Main Dynamo in Canning Co. [Zone 3] and find the {keyDisplayName(requiredKey)}{if loc then ` ({loc})` else ""}!`
	elseif missingPower then
		return "Locked — turn on the Main Dynamo Switch inside the Canning Co. [Zone 3]!"
	else
		local loc = if requiredKey then KEY_LOCATIONS[requiredKey] else nil
		if loc then
			return `Locked — find the {keyDisplayName(requiredKey)} at the {loc}!`
		end
		return `Locked — requires {keyDisplayName(requiredKey)}!`
	end
end

local function refreshDoorPrompts(leaving: Player?)
	local pc = activePlayerCount(leaving)
	for _, entry in doorEntries do
		if entry.inst.Parent and entry.inst:GetAttribute("Opened") ~= true then
			entry.prompt.ActionText = computeDoorActionText(entry, pc)
		end
	end
	local powerBusy = not WaveManager.isZoneWaveCleared("3")
	for _, sw in powerSwitches do
		if sw.inst.Parent and not MapService.isPowerOn() then
			sw.prompt.ActionText = if powerBusy
				then "Clear a Canning Co. wave first"
				else "Restore Power"
		end
	end
end

local function getPromptHost(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	elseif inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function createPrompt(
	host: BasePart,
	name: string,
	objectText: string,
	actionText: string,
	holdDuration: number,
	maxDistance: number
): ProximityPrompt
	local existing = host:FindFirstChild(name)
	if existing and existing:IsA("ProximityPrompt") then
		existing:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ObjectText = objectText
	prompt.ActionText = actionText
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = holdDuration
	prompt.MaxActivationDistance = maxDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = host
	return prompt
end

local function resolveWeaponId(weaponName: any): string?
	if typeof(weaponName) ~= "string" then
		return nil
	end
	if Weapons[weaponName] then
		return weaponName
	end
	for id, stats in Weapons do
		if stats.Model == weaponName then
			return id
		end
	end
	return nil
end

local function bindTag(tag: string, setupFn: (Instance) -> (), teardownFn: ((Instance) -> ())?)
	local function onAdded(inst: Instance)
		if not inst:IsDescendantOf(workspace) or prompts[inst] then
			return
		end
		setupFn(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(onAdded)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		if teardownFn then
			teardownFn(inst)
		end
		local prompt = prompts[inst]
		if prompt then
			prompt:Destroy()
			prompts[inst] = nil
		end
	end)
	for _, inst in CollectionService:GetTagged(tag) do
		onAdded(inst)
	end
end

local function hideDoor(inst: Instance, prompt: ProximityPrompt)
	inst:SetAttribute("Opened", true)
	prompt.Enabled = false

	if not openedDoors[inst] then
		local parts: { SavedPart } = {}
		local lights: { { inst: PointLight, enabled: boolean } } = {}
		local guis: { { inst: SurfaceGui, enabled: boolean } } = {}
		for _, d in inst:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, {
					part = d,
					transparency = d.Transparency,
					canCollide = d.CanCollide,
					canQuery = d.CanQuery,
				})
				d.Transparency = 1
				d.CanCollide = false
				d.CanQuery = false
			elseif d:IsA("PointLight") then
				table.insert(lights, { inst = d, enabled = d.Enabled })
				d.Enabled = false
			elseif d:IsA("SurfaceGui") then
				table.insert(guis, { inst = d, enabled = d.Enabled })
				d.Enabled = false
			end
		end
		openedDoors[inst] = {
			inst = inst,
			prompt = prompt,
			parts = parts,
			lights = lights,
			guis = guis,
		}
	end

	for _, attrName in { "FromZone", "ToZone", "Zone", "ZoneId" } do
		local z = inst:GetAttribute(attrName)
		if typeof(z) == "string" and z ~= "" then
			MapService.unlockZone(z)
		end
	end
end

local function setupDoor(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local costAttr = inst:GetAttribute("Cost")
	local cost = if typeof(costAttr) == "number" then costAttr else 750
	local fromAttr = inst:GetAttribute("FromZone")
	local fromZone = if typeof(fromAttr) == "string" and fromAttr ~= "" then fromAttr else nil
	local toAttr = inst:GetAttribute("ToZone")
	local toZone = if typeof(toAttr) == "string" and toAttr ~= "" then toAttr else nil
	local keyAttr = inst:GetAttribute("RequiredKey")
	local requiredKey = if typeof(keyAttr) == "string" and keyAttr ~= "" then keyAttr else nil
	local requiresPower = inst:GetAttribute("RequiresPower") == true
	local labelAttr = inst:GetAttribute("DoorLabel")
	local doorLabel = if typeof(labelAttr) == "string" and labelAttr ~= "" then labelAttr else nil

	local objectText = doorLabel
		or (if fromZone and toZone then `Harbour Barrier (Z{fromZone}-Z{toZone})` else "Harbour Barrier")

	local prompt = createPrompt(host, "DoorPrompt", objectText, "Locked", 0.4, 13)
	prompts[inst] = prompt

	local entry: DoorEntry = {
		inst = inst,
		prompt = prompt,
		baseCost = cost,
		fromZone = fromZone,
		toZone = toZone,
		requiredKey = requiredKey,
		requiresPower = requiresPower,
		doorLabel = doorLabel,
	}
	table.insert(doorEntries, entry)
	prompt.ActionText = computeDoorActionText(entry, activePlayerCount(nil))

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if inst:GetAttribute("Opened") == true then
			return
		end
		if fromZone and not MapService.isZoneUnlocked(fromZone) then
			Net.fire(player, "Notify", `Locked — unlock Zone {fromZone} before opening this gate!`, "Error")
			return
		end
		if not WaveManager.isZoneWaveCleared(fromZone) then
			Net.fire(player, "Notify", "This zone's first wave isn't cleared yet. Clear one wave here to unlock it.", "Error")
			return
		end
		local missingPower = requiresPower and not MapService.isPowerOn()
		local missingKey = requiredKey ~= nil and not MapService.hasKey(requiredKey)
		if missingPower or missingKey then
			Net.fire(player, "Notify", buildLockHint(missingPower, missingKey, requiredKey), "Error")
			return
		end
		local fuse = missingFuse(toZone)
		if fuse then
			Net.fire(player, "Notify", `Take lighthouse fuse {fuse} before you move on. Follow the yellow path.`, "Error")
			return
		end

		local needed = if cost > 0 then Economy.teamCost(cost, activePlayerCount(nil)) else 0
		if needed > 0 and not EconomyManager.trySpendPooled(player, needed, "Door") then
			Net.fire(
				player,
				"Notify",
				string.format("Team needs $%d pooled credits (have $%d)!", needed, EconomyManager.getTeamTotal()),
				"Error"
			)
			return
		end
		hideDoor(inst, prompt)
		local gateName = doorLabel or (if toZone then `Zone {toZone}` else "Harbour Gate")
		if needed > 0 then
			Net.fireAll(
				"Notify",
				string.format("%s unlocked %s (Team Pool -$%d)!", player.DisplayName, gateName, needed),
				"Info"
			)
		else
			Net.fireAll("Notify", `{player.DisplayName} unlocked {gateName}!`, "Info")
		end
	end)
end

local function setupWallBuy(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local weaponId = resolveWeaponId(inst:GetAttribute("WeaponName"))
	if not weaponId then
		warn(`[InteractionManager] Unknown WallBuy weapon "{tostring(inst:GetAttribute("WeaponName"))}" on {inst.Name}`)
		return
	end
	local stats = Weapons[weaponId]
	local cost = (inst:GetAttribute("Cost") :: number?) or stats.WallCost or 1000
	local prompt = createPrompt(host, "WallBuyPrompt", stats.DisplayName, `Buy (${cost}) / Ammo`, 0.25, 9)
	prompts[inst] = prompt

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		local owned = WeaponSystem.getSlot(player, weaponId)
		if not owned then
			if not EconomyManager.trySpend(player, cost, "WallBuy") then
				Net.fire(player, "Notify", `Need ${cost} credits!`, "Error")
				return
			end
			WeaponSystem.giveWeapon(player, weaponId, false)
			Net.fire(player, "PlayCue", "BuyWeapon")
			Net.fire(player, "Notify", `Purchased {stats.DisplayName}`, "Info")
		else
			if WeaponSystem.isWeaponFull(player, weaponId) then
				Net.fire(player, "Notify", `{stats.DisplayName} ammo is already full`, "Info")
				return
			end
			local ammoCost = if owned.upgraded
				then Economy.UpgradedAmmoCost
				else math.floor(cost * Economy.AmmoCostFraction)
			if not EconomyManager.trySpend(player, ammoCost, "WallBuyAmmo") then
				Net.fire(player, "Notify", `Need ${ammoCost} credits for ammo!`, "Error")
				return
			end
			WeaponSystem.refillWeapon(player, weaponId)
			Net.fire(player, "PlayCue", "BuyAmmo")
			Net.fire(player, "Notify", `Refilled {stats.DisplayName} (-${ammoCost})`, "Info")
		end
	end)
end

local function rollBoxWeapon(player: Player): string
	local carried = WeaponSystem.getCarriedIds(player)
	local pool: { { id: string, weight: number } } = {}
	local totalWeight = 0
	for id, stats in Weapons do
		if stats.BoxWeight > 0 and not carried[id] then
			table.insert(pool, { id = id, weight = stats.BoxWeight })
			totalWeight += stats.BoxWeight
		end
	end
	if #pool == 0 then
		for id, stats in Weapons do
			if stats.BoxWeight > 0 then
				table.insert(pool, { id = id, weight = stats.BoxWeight })
				totalWeight += stats.BoxWeight
			end
		end
	end
	local roll = math.random() * totalWeight
	for _, entry in pool do
		roll -= entry.weight
		if roll <= 0 then
			return entry.id
		end
	end
	return pool[1].id
end

local function setupMysteryBox(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local prompt = createPrompt(host, "MysteryBoxPrompt", "Salvage Chest", `Roll Weapon (${Economy.MysteryBoxCost})`, 0.4, 9)
	prompts[inst] = prompt

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if inst:GetAttribute("Busy") == true then
			return
		end
		if not EconomyManager.trySpend(player, Economy.MysteryBoxCost, "MysteryBox") then
			Net.fire(player, "Notify", `Need ${Economy.MysteryBoxCost} credits!`, "Error")
			return
		end
		inst:SetAttribute("Busy", true)
		local chosenId = rollBoxWeapon(player)
		WeaponSystem.giveWeapon(player, chosenId, false)
		Net.fire(player, "PlayCue", "MysteryBox")
		Net.fire(player, "Notify", `Salvage Chest: {Weapons[chosenId].DisplayName}!`, "Info")
		task.delay(0.5, function()
			if inst.Parent then
				inst:SetAttribute("Busy", false)
			end
		end)
	end)
end

local function setupPerkMachine(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local perkType = inst:GetAttribute("PerkType")
	local perkInfo = if typeof(perkType) == "string" then Perks[perkType] else nil
	if typeof(perkType) ~= "string" or not perkInfo then
		warn(`[InteractionManager] Unknown PerkMachine "{tostring(perkType)}" on {inst.Name}`)
		return
	end
	local cost = (inst:GetAttribute("Cost") :: number?) or perkInfo.Cost
	local prompt = createPrompt(
		host,
		"PerkPrompt",
		perkInfo.DisplayName,
		`{perkInfo.Description} (${cost})`,
		0.5,
		9
	)
	prompts[inst] = prompt

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if not MapService.isPowerOn() then
			Net.fire(player, "Notify", "Requires Power — turn on the Main Dynamo in the Cannery!", "Error")
			return
		end
		local attr = "Perk_" .. perkType
		if player:GetAttribute(attr) == true then
			Net.fire(player, "Notify", `You already have {perkInfo.DisplayName}`, "Info")
			return
		end
		if not EconomyManager.trySpend(player, cost, "Perk") then
			Net.fire(player, "Notify", `Need ${cost} credits!`, "Error")
			return
		end
		player:SetAttribute(attr, true)
		PlayerStateManager.refreshStats(player)
		WeaponSystem.sendState(player)
		Net.fire(player, "PlayCue", "BuyPerk")
		Net.fire(player, "Notify", `{perkInfo.DisplayName} active!`, "Info")
	end)
end

local function setupUpgradeStation(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local cost = (inst:GetAttribute("Cost") :: number?) or Economy.UpgradeCost
	local prompt = createPrompt(host, "UpgradePrompt", "Stormglass Engine", `Temper Weapon (${cost})`, 0.6, 11)
	prompts[inst] = prompt

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if not MapService.isPowerOn() then
			Net.fire(player, "Notify", "Requires Power — turn on the Main Dynamo in the Cannery!", "Error")
			return
		end
		local weaponId, isUpgraded = WeaponSystem.getCurrent(player)
		if not weaponId then
			return
		end
		if isUpgraded then
			Net.fire(player, "Notify", "Current weapon is already Stormglass-tempered!", "Info")
			return
		end
		if not EconomyManager.trySpend(player, cost, "Upgrade") then
			Net.fire(player, "Notify", `Need ${cost} credits!`, "Error")
			return
		end
		if WeaponSystem.upgradeCurrent(player) then
			local upgradedName = Weapons[weaponId].Upgrade.DisplayName
			Net.fire(player, "PlayCue", "Upgrade")
			Net.fire(player, "Notify", `Weapon tempered into {upgradedName}!`, "Info")
		end
	end)
end

local function setupPowerSwitch(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local prompt = createPrompt(
		host,
		"PowerPrompt",
		"Main Dynamo",
		if not WaveManager.isZoneWaveCleared("3")
			then "Clear a Canning Co. wave first"
			else "Restore Power",
		0.5,
		10
	)
	prompts[inst] = prompt

	local dialInst = inst:FindFirstChild("DialOff")
	local dial = if dialInst and dialInst:IsA("BasePart") then dialInst else nil
	table.insert(powerSwitches, { inst = inst, prompt = prompt, dial = dial })

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if MapService.isPowerOn() then
			return
		end
		if not WaveManager.isZoneWaveCleared("3") then
			Net.fire(player, "Notify", "Clear a Canning Co. wave before restoring the Main Dynamo.", "Error")
			return
		end
		MapService.setPower(true)
		prompt.Enabled = false
		if dial then
			dial.Color = Color3.fromRGB(70, 255, 110)
		end
		Net.fireAll("Notify", "Cannery Dynamo online! Power restored across Port Saltmarrow.", "Info")
	end)
end

local function setupAmmoCache(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local prompt = createPrompt(
		host,
		"AmmoPrompt",
		"Munitions Crate",
		`Refill Current Ammo ($500 / ${Economy.UpgradedAmmoCost})`,
		0.4,
		9
	)
	prompts[inst] = prompt

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		local weaponId, isUpgraded = WeaponSystem.getCurrent(player)
		if not weaponId then
			return
		end
		if WeaponSystem.isWeaponFull(player, weaponId) then
			Net.fire(player, "Notify", "Ammo is already full!", "Info")
			return
		end
		local cost = if isUpgraded then Economy.UpgradedAmmoCost else 500
		if not EconomyManager.trySpend(player, cost, "AmmoCache") then
			Net.fire(player, "Notify", `Need ${cost} credits!`, "Error")
			return
		end
		WeaponSystem.refillWeapon(player, weaponId)
		Net.fire(player, "PlayCue", "BuyAmmo")
		Net.fire(player, "Notify", `Refilled {Weapons[weaponId].DisplayName} (-${cost})`, "Info")
	end)
end

local function setupLootChest(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local prompt = createPrompt(host, "LootPrompt", "Smuggler's Chest", "Search Chest", 0.5, 9)
	prompts[inst] = prompt
	table.insert(lootChests, { inst = inst, prompt = prompt })

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if inst:GetAttribute("Opened") == true then
			return
		end
		inst:SetAttribute("Opened", true)
		prompt.Enabled = false
		EconomyManager.add(player, 750, "LootChest", true)
		local weaponId = WeaponSystem.getCurrent(player)
		if weaponId then
			WeaponSystem.refillWeapon(player, weaponId)
		end
		Net.fire(player, "PlayCue", "Chest")
		Net.fire(player, "Notify", "Found +750 Credits & spare ammo in the chest!", "Info")
	end)
end

local function setupLoreNote(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local prompt = createPrompt(host, "LorePrompt", "Harbour Log", "Read", 0.25, 8)
	prompts[inst] = prompt

	prompt.Triggered:Connect(function(player)
		Net.fire(
			player,
			"Notify",
			"Keeper's Log: Strongroom code split (Harbourmaster, Cannery, Customs). Insert 3 Beacon Fuses and throw the Cannery Dynamo!",
			"Info"
		)
	end)
end

function InteractionManager.openDoorsBetween(zones: { [string]: boolean })
	for _, entry in doorEntries do
		if entry.fromZone and entry.toZone and zones[entry.fromZone] and zones[entry.toZone] then
			hideDoor(entry.inst, entry.prompt)
		end
	end
end

function InteractionManager.openAllDoors()
	for _, inst in CollectionService:GetTagged(Tags.Door) do
		if inst:IsDescendantOf(workspace) then
			local prompt = prompts[inst]
			if prompt then
				hideDoor(inst, prompt)
			end
		end
	end
	for _, entry in powerSwitches do
		entry.prompt.Enabled = false
		if entry.dial then
			entry.dial.Color = Color3.fromRGB(70, 255, 110)
		end
	end
end

local function onMatchReset()
	for _, saved in table.clone(openedDoors) do
		saved.inst:SetAttribute("Opened", false)
		saved.prompt.Enabled = true
		for _, p in saved.parts do
			p.part.Transparency = p.transparency
			p.part.CanCollide = p.canCollide
			p.part.CanQuery = p.canQuery
		end
		for _, l in saved.lights do
			l.inst.Enabled = l.enabled
		end
		for _, g in saved.guis do
			g.inst.Enabled = g.enabled
		end
	end
	table.clear(openedDoors)

	for _, entry in powerSwitches do
		entry.prompt.Enabled = true
		if entry.dial then
			entry.dial.Color = Color3.fromRGB(255, 80, 60)
		end
	end
	for _, entry in lootChests do
		entry.inst:SetAttribute("Opened", false)
		entry.prompt.Enabled = true
	end
	refreshDoorPrompts(nil)
end

local function teardownDoor(inst: Instance)
	for i = #doorEntries, 1, -1 do
		if doorEntries[i].inst == inst then
			table.remove(doorEntries, i)
		end
	end
end

function InteractionManager.init()
	bindTag(Tags.Door, setupDoor, teardownDoor)
	bindTag(Tags.WallBuy, setupWallBuy)
	bindTag(Tags.MysteryBox, setupMysteryBox)
	bindTag(Tags.PerkMachine, setupPerkMachine)
	bindTag(Tags.UpgradeStation, setupUpgradeStation)
	bindTag(Tags.PowerSwitch, setupPowerSwitch)
	bindTag(Tags.AmmoCache, setupAmmoCache)
	bindTag(Tags.LootChest, setupLootChest)
	bindTag(Tags.LoreNote, setupLoreNote)

	Players.PlayerAdded:Connect(function()
		refreshDoorPrompts(nil)
	end)
	Players.PlayerRemoving:Connect(function(leaving)
		refreshDoorPrompts(leaving)
	end)

	MapService.KeyFound:Connect(function()
		refreshDoorPrompts(nil)
	end)
	MapService.KeysReset:Connect(function()
		refreshDoorPrompts(nil)
	end)
	MapService.ZoneUnlocked:Connect(function()
		refreshDoorPrompts(nil)
	end)

	MapService.PowerChanged:Connect(function(isOn)
		if isOn then
			for _, entry in powerSwitches do
				entry.prompt.Enabled = false
				if entry.dial then
					entry.dial.Color = Color3.fromRGB(70, 255, 110)
				end
			end
		end
		refreshDoorPrompts(nil)
	end)

	WaveManager.RoundStarted:Connect(function()
		refreshDoorPrompts(nil)
	end)
	WaveManager.RoundEnded:Connect(function()
		refreshDoorPrompts(nil)
	end)
	WaveManager.ZoneWaveCleared:Connect(function()
		refreshDoorPrompts(nil)
	end)
	WaveManager.RemainingChanged:Connect(function()
		refreshDoorPrompts(nil)
	end)
	MissionManager.FuseTaken:Connect(function()
		refreshDoorPrompts(nil)
	end)
	WaveManager.MatchReset:Connect(onMatchReset)
end

return InteractionManager
