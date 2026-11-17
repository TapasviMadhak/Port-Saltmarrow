--!strict
-- Port Saltmarrow's three interconnected harbour quests:
--   1. Customs Strongroom: 3 cipher CodeClues -> Keypad -> StrongroomDoor
--   2. Stormglass Lance: 3 QuestParts (one behind the Strongroom) -> WeaponBench_BoatShed
--   3. Saltmarrow Light: 3 LampFuses -> 3 FuseSockets -> LampSwitch (+Power) -> BeaconLamp -> Exfil
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Signal = require(Shared.Signal)
local Tags = require(Shared.Tags)
local Perks = require(Shared.Config.Perks)
local Economy = require(Shared.Config.Economy)
local Exfil = require(Shared.Config.Exfil)
local GameState = require(script.Parent.GameState)
local MapService = require(script.Parent.MapService)
local EconomyManager = require(script.Parent.EconomyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local WaveManager = require(script.Parent.WaveManager)
local WeaponSystem = require(script.Parent.WeaponSystem)

local MissionManager = {}

MissionManager.BeaconLit = Signal.new()

type SavedPartState = {
	part: BasePart,
	transparency: number,
	canCollide: boolean,
	canQuery: boolean,
	color: Color3,
	material: Enum.Material,
}

type SavedLightState = {
	light: PointLight,
	enabled: boolean,
	brightness: number,
	range: number,
}

type SavedGuiState = {
	gui: SurfaceGui,
	enabled: boolean,
}

type SavedNode = {
	inst: Instance,
	prompt: ProximityPrompt,
	parts: { SavedPartState },
	lights: { SavedLightState },
	guis: { SavedGuiState },
}

type ObjectiveKeyEntry = {
	inst: Instance,
	keyId: string,
	label: string,
	saved: SavedNode,
}

local REQUIRED_LANCE_PARTS = { "CoilBattery", "StormglassLens", "LanceShaft" }

local prompts: { [Instance]: ProximityPrompt } = {}
local codeClueNodes: { { inst: Instance, index: number, saved: SavedNode } } = {}
local keypads: { { inst: Instance, prompt: ProximityPrompt } } = {}
local strongroomDoors: { SavedNode } = {}
local questPartNodes: { { inst: Instance, partId: string, saved: SavedNode } } = {}
local weaponBenches: { { inst: Instance, prompt: ProximityPrompt } } = {}
local objectiveKeyNodes: { ObjectiveKeyEntry } = {}
local fuseNodes: { { inst: Instance, index: number, saved: SavedNode } } = {}
local socketNodes: { { inst: Instance, saved: SavedNode } } = {}
local lampSwitches: { { inst: Instance, prompt: ProximityPrompt } } = {}
local beacons: { {
	lamp: BasePart,
	glow: PointLight?,
	beams: { { part: BasePart, rel: CFrame, baseTransparency: number } },
	baseGlowBrightness: number,
	baseGlowRange: number,
} } = {}

local codeDigits = { 1, 2, 3 }
local foundDigits: { [number]: boolean } = {}
local strongroomOpen = false
local collectedParts: { [string]: boolean } = {}
local lanceBuilt = false
local fuseFound: { [number]: boolean } = {}
local fusesPickedUp = 0
local fusesInserted = 0
local beaconLit = false
local sweepAngle = 0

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

local function captureSavedNode(inst: Instance, prompt: ProximityPrompt): SavedNode
	local parts: { SavedPartState } = {}
	local lights: { SavedLightState } = {}
	local guis: { SavedGuiState } = {}
	local function scan(obj: Instance)
		if obj:IsA("BasePart") then
			table.insert(parts, {
				part = obj,
				transparency = obj.Transparency,
				canCollide = obj.CanCollide,
				canQuery = obj.CanQuery,
				color = obj.Color,
				material = obj.Material,
			})
		elseif obj:IsA("PointLight") then
			table.insert(lights, {
				light = obj,
				enabled = obj.Enabled,
				brightness = obj.Brightness,
				range = obj.Range,
			})
		elseif obj:IsA("SurfaceGui") then
			table.insert(guis, {
				gui = obj,
				enabled = obj.Enabled,
			})
		end
	end
	scan(inst)
	for _, d in inst:GetDescendants() do
		scan(d)
	end
	return { inst = inst, prompt = prompt, parts = parts, lights = lights, guis = guis }
end

local function hideSavedNode(saved: SavedNode)
	saved.prompt.Enabled = false
	for _, p in saved.parts do
		p.part.Transparency = 1
		p.part.CanCollide = false
		p.part.CanQuery = false
	end
	for _, l in saved.lights do
		l.light.Enabled = false
	end
	for _, g in saved.guis do
		g.gui.Enabled = false
	end
end

local function restoreSavedNode(saved: SavedNode)
	saved.prompt.Enabled = true
	for _, p in saved.parts do
		p.part.Transparency = p.transparency
		p.part.CanCollide = p.canCollide
		p.part.CanQuery = p.canQuery
		p.part.Color = p.color
		p.part.Material = p.material
	end
	for _, l in saved.lights do
		l.light.Enabled = l.enabled
		l.light.Brightness = l.brightness
		l.light.Range = l.range
	end
	for _, g in saved.guis do
		g.gui.Enabled = g.enabled
	end
end

local function countCollectedParts(): number
	local n = 0
	for _, id in REQUIRED_LANCE_PARTS do
		if collectedParts[id] then
			n += 1
		end
	end
	return n
end

local function allDigitsFound(): boolean
	return foundDigits[1] == true and foundDigits[2] == true and foundDigits[3] == true
end

local function activePlayerCount(leaving: Player?): number
	local count = 0
	for _, p in Players:GetPlayers() do
		if p ~= leaving then
			count += 1
		end
	end
	return math.max(1, count)
end

local function nextDoorCost(targetZone: string, fallbackCost: number): number
	local best: number? = nil
	for _, inst in CollectionService:GetTagged(Tags.Door) do
		if inst:GetAttribute("Opened") ~= true then
			local fromZone = inst:GetAttribute("FromZone")
			local toZone = inst:GetAttribute("ToZone")
			local leadsToTarget = (
				toZone == targetZone
				and typeof(fromZone) == "string"
				and MapService.isZoneUnlocked(fromZone)
			)
				or (fromZone == targetZone and typeof(toZone) == "string" and MapService.isZoneUnlocked(toZone))
			if leadsToTarget then
				local cost = inst:GetAttribute("Cost")
				if typeof(cost) == "number" then
					best = if best then math.min(best, cost) else cost
				end
			end
		end
	end
	return best or fallbackCost
end

local function computeObjectiveState(leaving: Player?): (string, string, string)
	local pc = activePlayerCount(leaving)
	local phase = GameState.get("Phase")
	if phase == "Exfil" then
		local currentStage = GameState.get("StageDirectorText")
		local stageText = if currentStage
				== "FINAL STAGE: Hostiles cleared! Gather at the Fish Pier Bell to board the Pilot Boat!"
			then currentStage
			else "FINAL STAGE: Defeat the Dockyard Titan & clear the Fish Pier to Escape!"
		local currentMission = GameState.get("MissionText")
		local missionText = if typeof(currentMission) == "string" and currentMission ~= ""
			then currentMission
			else "EVACUATE: Defeat the Dockyard Titan & clear the Fish Pier!"
		return stageText, missionText, "Exfil"
	elseif phase == "Victory" then
		return "FINAL STAGE: Evacuation complete! Escaped Port Saltmarrow!", "EVACUATION COMPLETE!", "Exfil"
	elseif phase == "GameOver" then
		return "MATCH OVER: Resetting Port Saltmarrow...", "Match Over — Resetting Port Saltmarrow...", ""
	end

	if Exfil.isAvailable(beaconLit) then
		local exCost = Economy.teamCost(Exfil.Cost, pc)
		return string.format("FINAL OBJECTIVE: Lighthouse Lit! Ring the Pilot Boat Bell on Fish Pier ($%d Team)!", exCost),
			"Exfil Ready: Return to the Fish Pier [Main Lobby] & ring the Rescue Bell to Escape!",
			"Exfil"
	end

	if not MapService.isZoneUnlocked("2") then
		local c = Economy.teamCost(nextDoorCost("2", 750), pc)
		return "OBJECTIVE 1/6: Clear the Ferry Pier & unlock the Main Lobby Gate ($" .. tostring(c) .. " Team)",
			"Spawn [Zone 1]: Fight off the wave & open the Pier-Head Gate to the Main Lobby",
			"2"
	elseif not MapService.isZoneUnlocked("5") then
		if not MapService.hasKey("Key_Boatyard") then
			return "OBJECTIVE 2/6: Clear the Main Lobby & find the Boatyard Key (Harbourmaster's Office)",
				"Main Lobby [Zone 2]: Search the Chart Table inside the Harbourmaster's Office",
				"Key_Boatyard"
		end
		return "OBJECTIVE 2/6: Boatyard Key found! Unlock the Boat Builders Gate (East Quay)",
			"Key Ready: Take the Boatyard Key to the East Quay Gate -> Boat Builders [Zone 5]",
			"5"
	elseif not MapService.isZoneUnlocked("3") then
		if not MapService.hasKey("Key_Cannery") then
			return "OBJECTIVE 3/6: Clear Boat Builders & find the Heavy Bolt Cutters (Boat Shed)",
				"Boat Builders [Zone 5]: Search the east workbench inside Tregarth & Son Boat Shed",
				"Key_Cannery"
		end
		return "OBJECTIVE 3/6: Bolt Cutters found! Break the Canning Co. Gate chain (West Quay)",
			"Tool Ready: Head to the West Quay Gate & break the padlock into Canning Co. [Zone 3]",
			"3"
	elseif not MapService.isZoneUnlocked("4") then
		local powerOn = MapService.isPowerOn()
		local hasUpperKey = MapService.hasKey("Key_UpperLobby")
		local missionText = string.format(
			"Canning Co. [Zone 3]: Dynamo [%s] | Upper Key [%s] | Fuse #1 [%s]",
			if powerOn then "ON" else "OFF",
			if hasUpperKey then "FOUND" else "Foreman's Desk",
			if fuseFound[1] then "FOUND" else "Conveyor Line"
		)
		if not powerOn or not hasUpperKey then
			local stageText = if not powerOn and not hasUpperKey
				then "OBJECTIVE 4/6: Turn on the Main Dynamo & find the Upper Lobby Key in Canning Co."
				elseif powerOn then "OBJECTIVE 4/6: Power ON! Find the Upper Lobby Key on the Foreman's Desk in Canning Co."
				else "OBJECTIVE 4/6: Upper Lobby Key found! Flip the Main Dynamo Switch in Canning Co."
			return stageText, missionText, if not powerOn then "Power" else "Key_UpperLobby"
		end
		return "OBJECTIVE 4/6: Power & Key ready! Unlock Kipper Stairs Gate to the Upper Lobby",
			"Gate Ready: Climb Kipper Stairs (next to Fish Market) to open the Upper Lobby [Zone 4]",
			"4"
	elseif not MapService.isZoneUnlocked("6") then
		if not MapService.hasKey("Key_Lighthouse") then
			return "OBJECTIVE 5/6: Clear the Upper Lobby & find the Lighthouse Key (Customs House)",
				string.format(
					"Upper Lobby [Zone 4]: Key at Customs House Counter | Fuse #2 at Clock Tower [%s]",
					if fuseFound[2] then "FOUND" else "Grab on way"
				),
				"Key_Lighthouse"
		end
		return "OBJECTIVE 5/6: Lighthouse Key found! Open the Beacon Road Gate (West Upper Lobby)",
			"Key Ready: Head to the west end of the Upper Lobby & unlock Beacon Road -> Lighthouse",
			"6"
	else
		local stageText = if fusesInserted < 3 and fusesPickedUp < 3
			then string.format(
				"OBJECTIVE 6/6: Find all 3 Lighthouse Fuses (%d/3) & socket them in the Engine House (%d/3)",
				fusesPickedUp,
				fusesInserted
			)
			elseif fusesInserted < 3 then string.format(
				"OBJECTIVE 6/6: All 3 Fuses found! Insert them in the Lamp Engine House (%d/3)",
				fusesInserted
			)
			else "OBJECTIVE 6/6: Fuses socketed! Flip the Lighthouse Switch in the Lamp Engine House!"
		local missionText = string.format(
			"Lighthouse Fuses: #1 Cannery [%s] | #2 Clock Tower [%s] | #3 Cottage [%s]",
			if fuseFound[1] then "OK" else "Missing",
			if fuseFound[2] then "OK" else "Missing",
			if fuseFound[3] then "OK" else "Missing"
		)
		return stageText, missionText, "6"
	end
end

function MissionManager.updateStageDirector(leaving: Player?)
	local stageText, _, nextGoal = computeObjectiveState(leaving)
	GameState.set("StageDirectorText", stageText)
	GameState.set("NextZoneGoal", nextGoal)
end

local function updateMissionText()
	if GameState.get("Phase") == "Exfil" then
		return
	end
	local _, missionText = computeObjectiveState(nil)
	GameState.set("MissionText", missionText)
end
MissionManager.updateMissionText = updateMissionText

local function refreshObjectives(leaving: Player?)
	updateMissionText()
	MissionManager.updateStageDirector(leaving)
end

local function generateCode()
	codeDigits = { math.random(1, 9), math.random(1, 9), math.random(1, 9) }
end

local function openStrongroom()
	if strongroomOpen then
		return
	end
	strongroomOpen = true
	foundDigits[1] = true
	foundDigits[2] = true
	foundDigits[3] = true
	for _, entry in codeClueNodes do
		hideSavedNode(entry.saved)
	end
	for _, entry in keypads do
		entry.prompt.Enabled = false
	end
	for _, door in strongroomDoors do
		hideSavedNode(door)
	end
	EconomyManager.awardAll(1500, "Mission", true)
	updateMissionText()
	Net.fireAll("Notify", "Customs Strongroom unlocked! (+1500 Credits)", "Info")
end

local function grantRandomPerk(player: Player)
	local unowned: { string } = {}
	for perkId in Perks do
		if player:GetAttribute("Perk_" .. perkId) ~= true then
			table.insert(unowned, perkId)
		end
	end
	if #unowned == 0 then
		return
	end
	local pick = unowned[math.random(1, #unowned)]
	player:SetAttribute("Perk_" .. pick, true)
	PlayerStateManager.refreshStats(player)
	WeaponSystem.sendState(player)
	Net.fire(player, "Notify", `Lighthouse Blessing: gained {Perks[pick].DisplayName}!`, "Info")
end

local function lightBeacon(awardTeam: boolean)
	if beaconLit then
		return
	end
	beaconLit = true
	fuseFound[1] = true
	fuseFound[2] = true
	fuseFound[3] = true
	fusesPickedUp = math.max(3, fusesPickedUp)
	fusesInserted = math.max(3, fusesInserted)

	for _, entry in fuseNodes do
		hideSavedNode(entry.saved)
	end
	for _, entry in socketNodes do
		entry.saved.prompt.Enabled = false
		for _, p in entry.saved.parts do
			p.part.Material = Enum.Material.Neon
			p.part.Color = Color3.fromRGB(120, 215, 255)
		end
	end
	for _, sw in lampSwitches do
		sw.prompt.Enabled = false
	end
	for _, b in beacons do
		b.lamp:SetAttribute("Lit", true)
		if b.glow then
			b.glow.Brightness = 8
			b.glow.Range = 140
		end
		for _, beam in b.beams do
			beam.part.Transparency = 0.25
		end
	end

	GameState.set("ExfilAvailable", true)
	refreshObjectives()
	MissionManager.BeaconLit:Fire()

	if awardTeam then
		EconomyManager.awardAll(2500, "BeaconLit", true)
		for _, player in PlayerStateManager.getTargetablePlayers() do
			grantRandomPerk(player)
		end
	end
	Net.fireAll("Notify", "The Saltmarrow Light shines across the storm! Signal the Pilot Boat at the Fish Pier.", "Info")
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

local function setupCodeClue(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local idx = (inst:GetAttribute("DigitIndex") :: number?) or 1
	local prompt = createPrompt(host, "CodeCluePrompt", `Cipher Ledger #{idx}`, "Read Code Digit", 0.3, 8)
	prompts[inst] = prompt
	local saved = captureSavedNode(inst, prompt)
	table.insert(codeClueNodes, { inst = inst, index = idx, saved = saved })

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		foundDigits[idx] = true
		hideSavedNode(saved)
		updateMissionText()
		Net.fireAll("Notify", `Strongroom Code Digit #{idx}: {codeDigits[idx]}`, "Info")
	end)
end

local function setupKeypad(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local prompt = createPrompt(host, "KeypadPrompt", "Strongroom Keypad", "Enter Code", 0.5, 8)
	prompts[inst] = prompt
	table.insert(keypads, { inst = inst, prompt = prompt })

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) or strongroomOpen then
			return
		end
		if not allDigitsFound() then
			Net.fire(
				player,
				"Notify",
				"Missing cipher digits! Check Harbourmaster's Office, Cannery, and Customs desk.",
				"Error"
			)
			return
		end
		openStrongroom()
	end)
end

local function setupStrongroomDoor(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local dummyPrompt = createPrompt(host, "StrongroomDoorHint", "Customs Strongroom", "Locked by Keypad", 0, 0)
	dummyPrompt.Enabled = false
	prompts[inst] = dummyPrompt
	table.insert(strongroomDoors, captureSavedNode(inst, dummyPrompt))
end

local function setupQuestPart(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local partId = (inst:GetAttribute("PartId") :: string?) or inst.Name
	local prompt = createPrompt(host, "QuestPartPrompt", `Lance Part: {partId}`, "Collect Part", 0.35, 8)
	prompts[inst] = prompt
	local saved = captureSavedNode(inst, prompt)
	table.insert(questPartNodes, { inst = inst, partId = partId, saved = saved })

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if collectedParts[partId] then
			return
		end
		collectedParts[partId] = true
		hideSavedNode(saved)
		updateMissionText()
		Net.fireAll(
			"Notify",
			`{player.DisplayName} recovered {partId} ({countCollectedParts()}/3)`,
			"Info"
		)
	end)
end

local function setupWeaponBench(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local prompt = createPrompt(host, "WeaponBenchPrompt", "Boatyard Forge", "Assemble Stormglass Lance", 0.6, 9)
	prompts[inst] = prompt
	table.insert(weaponBenches, { inst = inst, prompt = prompt })

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if countCollectedParts() < #REQUIRED_LANCE_PARTS then
			local missing = {}
			for _, id in REQUIRED_LANCE_PARTS do
				if not collectedParts[id] then
					table.insert(missing, id)
				end
			end
			Net.fire(player, "Notify", "Missing Lance parts: " .. table.concat(missing, ", "), "Error")
			return
		end
		local firstCraft = not lanceBuilt
		lanceBuilt = true
		WeaponSystem.giveWeapon(player, "PlasmaRay", false)
		if firstCraft then
			EconomyManager.awardAll(1000, "Mission", true)
			updateMissionText()
			Net.fireAll("Notify", `{player.DisplayName} forged the Stormglass Lance!`, "Info")
		else
			Net.fire(player, "Notify", "Claimed Stormglass Lance from the Boatyard Forge!", "Info")
		end
	end)
end

local function setupObjectiveKey(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local keyAttr = inst:GetAttribute("KeyId")
	local keyId = if typeof(keyAttr) == "string" and keyAttr ~= "" then keyAttr else inst.Name
	local labelAttr = inst:GetAttribute("Label")
	local label = if typeof(labelAttr) == "string" and labelAttr ~= ""
		then labelAttr
		else MapService.getKeyDisplayName(keyId)

	local prompt = createPrompt(host, "ObjectiveKeyPrompt", label, "Pick Up Key / Tool", 0.35, 9)
	prompts[inst] = prompt
	local saved = captureSavedNode(inst, prompt)
	table.insert(objectiveKeyNodes, { inst = inst, keyId = keyId, label = label, saved = saved })
	if MapService.hasKey(keyId) then
		hideSavedNode(saved)
	end

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if not MapService.isInstanceActive(inst) then
			return
		end
		if MapService.hasKey(keyId) then
			return
		end
		MapService.grantKey(keyId)
		hideSavedNode(saved)
		EconomyManager.awardAll(250, "Mission", true)
		refreshObjectives()
		local displayName = MapService.getKeyDisplayName(keyId)
		Net.fireAll("Notify", `{player.DisplayName} found the {displayName}! (+$250 Team)`, "Info")
	end)
end

local function teardownObjectiveKey(inst: Instance)
	for i = #objectiveKeyNodes, 1, -1 do
		if objectiveKeyNodes[i].inst == inst then
			table.remove(objectiveKeyNodes, i)
		end
	end
end

local function setupLampFuse(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local idxAttr = inst:GetAttribute("Index")
	local idx = if typeof(idxAttr) == "number" then idxAttr else 1
	local prompt = createPrompt(host, "LampFusePrompt", `Lighthouse Fuse #{idx}`, "Pick Up Fuse", 0.3, 8)
	prompts[inst] = prompt
	local saved = captureSavedNode(inst, prompt)
	table.insert(fuseNodes, { inst = inst, index = idx, saved = saved })
	if fuseFound[idx] or beaconLit then
		hideSavedNode(saved)
	end

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if not MapService.isInstanceActive(inst) or fuseFound[idx] then
			return
		end
		fuseFound[idx] = true
		fusesPickedUp += 1
		hideSavedNode(saved)
		refreshObjectives()
		Net.fireAll("Notify", `Picked up Lighthouse Fuse #{idx} ({fusesPickedUp}/3)`, "Info")
	end)
end

local function setupFuseSocket(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local idx = (inst:GetAttribute("Index") :: number?) or 1
	local prompt = createPrompt(host, "FuseSocketPrompt", `Fuse Socket #{idx}`, "Insert Fuse", 0.35, 8)
	prompts[inst] = prompt
	local saved = captureSavedNode(inst, prompt)
	table.insert(socketNodes, { inst = inst, saved = saved })

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) or inst:GetAttribute("Filled") == true then
			return
		end
		if fusesInserted >= fusesPickedUp then
			Net.fire(player, "Notify", "Need a Heavy Lighthouse Fuse first (Cannery, Clock Tower, Keeper's Cottage).", "Error")
			return
		end
		inst:SetAttribute("Filled", true)
		fusesInserted += 1
		prompt.Enabled = false
		for _, p in saved.parts do
			p.part.Material = Enum.Material.Neon
			p.part.Color = Color3.fromRGB(120, 215, 255)
		end
		refreshObjectives()
		Net.fireAll("Notify", `Inserted Beacon Fuse ({fusesInserted}/3)`, "Info")
	end)
end

local function setupLampSwitch(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local prompt = createPrompt(host, "LampSwitchPrompt", "Lighthouse Switch", "Ignite Saltmarrow Light", 0.6, 8)
	prompts[inst] = prompt
	table.insert(lampSwitches, { inst = inst, prompt = prompt })

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) or beaconLit then
			return
		end
		if not MapService.isPowerOn() then
			Net.fire(player, "Notify", "Requires Power — restore the Main Dynamo in the Cannery!", "Error")
			return
		end
		if fusesInserted < 3 then
			Net.fire(player, "Notify", `Insert all 3 Beacon Fuses first ({fusesInserted}/3)!`, "Error")
			return
		end
		lightBeacon(true)
	end)
end

local function setupBeacon(inst: Instance)
	if not inst:IsDescendantOf(workspace) or not inst:IsA("BasePart") then
		return
	end
	for _, b in beacons do
		if b.lamp == inst then
			return
		end
	end
	local glowInst = inst:FindFirstChild("Glow")
	local glow = if glowInst and glowInst:IsA("PointLight") then glowInst else nil
	local beams = {}
	for _, child in inst:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(beams, {
				part = child,
				rel = inst.CFrame:ToObjectSpace(child.CFrame),
				baseTransparency = child.Transparency,
			})
		end
	end
	table.insert(beacons, {
		lamp = inst,
		glow = glow,
		beams = beams,
		baseGlowBrightness = if glow then glow.Brightness else 1.2,
		baseGlowRange = if glow then glow.Range else 60,
	})
end

function MissionManager.isBeaconLit(): boolean
	return beaconLit
end

-- Testing hook (DevCommands "quest <keys|strongroom|lance|light|all>").
function MissionManager.completeStep(step: string, player: Player?): string
	local lower = string.lower(step)
	local didAny = false
	if lower == "keys" or lower == "all" then
		MapService.grantAllKeys()
		didAny = true
	end
	if lower == "strongroom" or lower == "all" then
		openStrongroom()
		didAny = true
	end
	if lower == "lance" or lower == "all" then
		for _, id in REQUIRED_LANCE_PARTS do
			collectedParts[id] = true
		end
		for _, entry in questPartNodes do
			hideSavedNode(entry.saved)
		end
		lanceBuilt = true
		if player then
			WeaponSystem.giveWeapon(player, "PlasmaRay", false)
		end
		updateMissionText()
		didAny = true
	end
	if lower == "light" or lower == "beacon" or lower == "all" then
		MapService.setPower(true)
		lightBeacon(true)
		didAny = true
	end
	if not didAny then
		return "usage: quest <keys|strongroom|lance|light|all>"
	end
	refreshObjectives()
	return `completed quest: {lower}`
end

local function resetMissions()
	MapService.reset()
	generateCode()
	table.clear(foundDigits)
	strongroomOpen = false
	table.clear(collectedParts)
	lanceBuilt = false
	table.clear(fuseFound)
	fusesPickedUp = 0
	fusesInserted = 0
	beaconLit = false
	GameState.set("ExfilAvailable", false)

	for _, entry in codeClueNodes do
		restoreSavedNode(entry.saved)
	end
	for _, entry in keypads do
		entry.prompt.Enabled = true
	end
	for _, door in strongroomDoors do
		restoreSavedNode(door)
		door.prompt.Enabled = false
	end
	for _, entry in questPartNodes do
		restoreSavedNode(entry.saved)
	end
	for _, entry in weaponBenches do
		entry.prompt.Enabled = true
	end
	for _, entry in objectiveKeyNodes do
		restoreSavedNode(entry.saved)
	end
	for _, entry in fuseNodes do
		restoreSavedNode(entry.saved)
	end
	for _, entry in socketNodes do
		entry.inst:SetAttribute("Filled", false)
		restoreSavedNode(entry.saved)
	end
	for _, sw in lampSwitches do
		sw.prompt.Enabled = true
	end
	for _, b in beacons do
		b.lamp:SetAttribute("Lit", false)
		if b.glow then
			b.glow.Brightness = b.baseGlowBrightness
			b.glow.Range = b.baseGlowRange
		end
		for _, beam in b.beams do
			beam.part.Transparency = beam.baseTransparency
		end
	end

	refreshObjectives()
end

function MissionManager.init()
	generateCode()
	bindTag(Tags.CodeClue, setupCodeClue)
	bindTag(Tags.Keypad, setupKeypad)
	bindTag(Tags.StrongroomDoor, setupStrongroomDoor)
	bindTag(Tags.QuestPart, setupQuestPart)
	bindTag(Tags.WeaponBench, setupWeaponBench)
	bindTag(Tags.ObjectiveKey, setupObjectiveKey, teardownObjectiveKey)
	bindTag(Tags.LampFuse, setupLampFuse)
	bindTag(Tags.FuseSocket, setupFuseSocket)
	bindTag(Tags.LampSwitch, setupLampSwitch)

	CollectionService:GetInstanceAddedSignal(Tags.BeaconLamp):Connect(setupBeacon)
	for _, inst in CollectionService:GetTagged(Tags.BeaconLamp) do
		setupBeacon(inst)
	end

	MapService.ZoneUnlocked:Connect(function()
		refreshObjectives()
	end)
	MapService.PowerChanged:Connect(function()
		refreshObjectives()
	end)
	MapService.KeyFound:Connect(function(keyId)
		for _, entry in objectiveKeyNodes do
			if entry.keyId == keyId then
				hideSavedNode(entry.saved)
			end
		end
		refreshObjectives()
	end)
	MapService.KeysReset:Connect(function()
		refreshObjectives()
	end)
	MissionManager.BeaconLit:Connect(function()
		refreshObjectives()
	end)
	WaveManager.RoundStarted:Connect(function()
		refreshObjectives()
	end)
	WaveManager.MatchEnded:Connect(function()
		refreshObjectives()
	end)
	Players.PlayerAdded:Connect(function()
		refreshObjectives()
	end)
	Players.PlayerRemoving:Connect(function(leaving)
		refreshObjectives(leaving)
	end)
	WaveManager.MatchReset:Connect(resetMissions)
	refreshObjectives()
end

function MissionManager.start()
	while true do
		local dt = task.wait(0.05)
		if beaconLit then
			sweepAngle += dt * 0.65
			local rot = CFrame.Angles(0, sweepAngle, 0)
			for _, b in beacons do
				local base = b.lamp.CFrame * rot
				for _, beam in b.beams do
					beam.part.CFrame = base * beam.rel
				end
			end
		end
	end
end

return MissionManager
