--!strict
-- Port Saltmarrow's three interconnected harbour quests:
--   1. Customs Strongroom: 3 cipher CodeClues -> Keypad -> StrongroomDoor
--   2. Stormglass Lance (Beacon Head, last stage): 3 QuestParts on the headland -> Storm Forge, held for
--      FORGE_TIME against its own horde; the lamp switch stays locked until the lance exists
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
local UiTheme = require(Shared.UiTheme)
local GameState = require(script.Parent.GameState)
local MapService = require(script.Parent.MapService)
local EconomyManager = require(script.Parent.EconomyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local WaveManager = require(script.Parent.WaveManager)
local WeaponSystem = require(script.Parent.WeaponSystem)
local ZombieAI = require(script.Parent.ZombieAI)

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
	zoneId: string?,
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
local fuseNodes: { { inst: Instance, index: number, zoneId: string?, saved: SavedNode } } = {}
local socketNodes: { { inst: Instance, saved: SavedNode } } = {}
local lampSwitches: { { inst: Instance, zoneId: string?, prompt: ProximityPrompt } } = {}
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
local FORGE_TIME = 45 -- seconds of charge with someone standing at the forge
local FORGE_RADIUS = 22
local forgeProgress = 0
local forgeCharging = false
local forgeToken = 0
local forgeVisuals: { core: BasePart?, glow: PointLight? } = {}
local LANCE_PART_PLACES: { [string]: { pos: Vector3, place: string } } = {
	CoilBattery = { pos = Vector3.new(-293, 39.3, -68), place = "Fog Signal House" },
	StormglassLens = { pos = Vector3.new(-216, 35.8, -128), place = "the sheep fold" },
	LanceShaft = { pos = Vector3.new(-279, 35.4, -107), place = "the upturned dinghy" },
}
local FORGE_POS = Vector3.new(-282, 37, -40)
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

local function computeObjectiveState(leaving: Player?): (string, string, string, string, Vector3, string)
	local pc = activePlayerCount(leaving)
	local phase = GameState.get("Phase")
	local rem = WaveManager.getRemainingCount()
	local waveActive = WaveManager.isWaveActive()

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
		local bossHP = (GameState.get("ExfilBossHP") :: number?) or 0
		local bossMax = (GameState.get("ExfilBossMaxHP") :: number?) or 0
		local bossDefeated = bossMax > 0 and bossHP <= 0
		local checklist = table.concat({
			"FINAL STAGE · HOLD FISH PIER",
			(if bossDefeated then "1" else "0") .. ":Defeat the Dockyard Titan",
			(if rem == 0 then "1" else "0") .. string.format(":Clear the horde on the pier (%d left)", rem),
			"0:Stay on the Fish Pier",
		}, "|")
		local bellPos = (GameState.get("ExfilBellPos") :: Vector3?) or Vector3.new(-36, 9, 155)
		return stageText, missionText, "Exfil", checklist, bellPos, "Fish Pier Extraction Zone (Stay Near Bell!)"
	elseif phase == "Victory" then
		return "FINAL STAGE: Evacuation complete! Escaped Port Saltmarrow!",
			"EVACUATION COMPLETE!",
			"Exfil",
			"FINAL STAGE · ESCAPED|1:Lit the Saltmarrow Light|1:Killed the Dockyard Titan|1:Escaped Port Saltmarrow",
			Vector3.new(-36, 9, 155),
			"Escaped Port Saltmarrow!"
	elseif phase == "GameOver" then
		return "MATCH OVER: Resetting Port Saltmarrow...",
			"Match Over — Resetting Port Saltmarrow...",
			"",
			"MATCH OVER|0:A new match starts in a moment",
			Vector3.new(150, 8, 100),
			"Match Resetting"
	end

	if Exfil.isAvailable(beaconLit) then
		local exCost = Economy.teamCost(Exfil.Cost, pc)
		local bellPos = (GameState.get("ExfilBellPos") :: Vector3?) or Vector3.new(-36, 9, 155)
		local checklist = table.concat({
			"FINAL STAGE · EVACUATION",
			"1:The Saltmarrow Light is lit",
			"0:Go back to the Fish Pier",
			string.format("0:Ring the pilot boat bell ($%d from the purse)", exCost),
		}, "|")
		return string.format("FINAL OBJECTIVE: Lighthouse Lit! Ring the Pilot Boat Bell on Fish Pier ($%d Team)!", exCost),
			"Exfil Ready: Return to the Fish Pier [Main Lobby] & ring the Rescue Bell to Escape!",
			"Exfil",
			checklist,
			bellPos,
			"Pilot Boat Signal Bell — South End of Fish Pier"
	end

	if not MapService.isZoneUnlocked("2") then
		local c = Economy.teamCost(nextDoorCost("2", 750), pc)
		local z1Cleared = WaveManager.isZoneWaveCleared("1")
		local checklist = table.concat({
			"STAGE 1/6 · FERRY PIER",
			(if z1Cleared then "1" else "0")
				.. ":Clear Wave 1 on Ferry Pier"
				.. (if waveActive and not z1Cleared then string.format(" (%d left)", rem) else ""),
			(if z1Cleared then "0" else "-1") .. string.format(":Unlock Main Lobby Gate ($%d Team)", c),
		}, "|")
		return "OBJECTIVE 1/6: Clear the Ferry Pier & unlock the Main Lobby Gate ($" .. tostring(c) .. " Team)",
			"Spawn [Zone 1]: Fight off the wave & open the Pier-Head Gate to the Main Lobby",
			"2",
			checklist,
			Vector3.new(150, 6.5, 80),
			"Main Lobby Gate (North end of Ferry Pier)"
	elseif not MapService.isZoneUnlocked("5") then
		local z2Cleared = WaveManager.isZoneWaveCleared("2")
		local hasBoatKey = MapService.hasKey("Key_Boatyard")
		local checklist = table.concat({
			"STAGE 2/6 · MAIN LOBBY",
			(if z2Cleared then "1" else "0")
				.. ":Clear Main Lobby Wave"
				.. (if waveActive and not z2Cleared then string.format(" (%d left)", rem) else ""),
			(if hasBoatKey then "1" elseif z2Cleared then "0" else "-1") .. ":Find Boatyard Key (Harbourmaster)",
			(if hasBoatKey and z2Cleared then "0" else "-1") .. ":Unlock Boat Builders Gate (East Quay)",
		}, "|")
		local hintPos = if not hasBoatKey then Vector3.new(163.5, 7.7, 16.2) else Vector3.new(200, 6.5, 50)
		local hintLabel = if not hasBoatKey
			then "Boatyard Key — Harbourmaster's Office Chart Table"
			else "Boat Builders Gate — East End of The Quay"
		if not hasBoatKey then
			return "OBJECTIVE 2/6: Clear the Main Lobby & find the Boatyard Key (Harbourmaster's Office)",
				"Main Lobby [Zone 2]: Search the Chart Table inside the Harbourmaster's Office",
				"Key_Boatyard",
				checklist,
				hintPos,
				hintLabel
		end
		return "OBJECTIVE 2/6: Boatyard Key found! Unlock the Boat Builders Gate (East Quay)",
			"Key Ready: Take the Boatyard Key to the East Quay Gate -> Boat Builders [Zone 5]",
			"5",
			checklist,
			hintPos,
			hintLabel
	elseif not MapService.isZoneUnlocked("3") then
		local z5Cleared = WaveManager.isZoneWaveCleared("5")
		local hasCanKey = MapService.hasKey("Key_Cannery")
		local checklist = table.concat({
			"STAGE 3/6 · BOAT BUILDERS",
			(if z5Cleared then "1" else "0")
				.. ":Clear Boat Builders Wave"
				.. (if waveActive and not z5Cleared then string.format(" (%d left)", rem) else ""),
			(if hasCanKey then "1" elseif z5Cleared then "0" else "-1") .. ":Find Bolt Cutters (Boat Shed)",
			(if hasCanKey and z5Cleared then "0" else "-1") .. ":Unlock Canning Co. Gate (West Quay)",
		}, "|")
		local hintPos = if not hasCanKey then Vector3.new(289.8, 7.8, -25) else Vector3.new(-118, 6.5, 50)
		local hintLabel = if not hasCanKey
			then "Heavy Bolt Cutters — Tregarth Boat Shed Workbench"
			else "Canning Co. Gate — West End of The Quay"
		if not hasCanKey then
			return "OBJECTIVE 3/6: Clear Boat Builders & find the Heavy Bolt Cutters (Boat Shed)",
				"Boat Builders [Zone 5]: Search the east workbench inside Tregarth & Son Boat Shed",
				"Key_Cannery",
				checklist,
				hintPos,
				hintLabel
		end
		return "OBJECTIVE 3/6: Bolt Cutters found! Break the Canning Co. Gate chain (West Quay)",
			"Tool Ready: Head to the West Quay Gate & break the padlock into Canning Co. [Zone 3]",
			"3",
			checklist,
			hintPos,
			hintLabel
	elseif not MapService.isZoneUnlocked("4") then
		local z3Cleared = WaveManager.isZoneWaveCleared("3")
		local powerOn = MapService.isPowerOn()
		local hasUpperKey = MapService.hasKey("Key_UpperLobby")
		local checklist = table.concat({
			"STAGE 4/6 · CANNING CO.",
			(if z3Cleared then "1" else "0")
				.. ":Clear Canning Co. Wave"
				.. (if waveActive and not z3Cleared then string.format(" (%d left)", rem) else ""),
			(if powerOn then "1" elseif z3Cleared then "0" else "-1") .. ":Flip Main Dynamo Power Switch",
			(if hasUpperKey then "1" elseif z3Cleared then "0" else "-1") .. ":Find Upper Lobby Key (Foreman's Desk)",
			(if fuseFound[1] then "1" elseif z3Cleared then "0" else "-1") .. ":Grab Lighthouse Fuse #1 (Conveyor)",
			(if powerOn and hasUpperKey and z3Cleared then "0" else "-1") .. ":Unlock Kipper Stairs Gate (Upper Lobby)",
		}, "|")
		local hintPos, hintLabel
		if not powerOn then
			hintPos = Vector3.new(-156, 9.4, 120.2)
			hintLabel = "Main Dynamo Switch — Canning Co. Generator Room"
		elseif not hasUpperKey then
			hintPos = Vector3.new(-151, 7.4, 98.2)
			hintLabel = "Upper Lobby Key — Cannery Foreman's Desk"
		elseif not fuseFound[1] then
			hintPos = Vector3.new(-172, 7.8, 99)
			hintLabel = "Lighthouse Fuse #1 — Canning Co. East Conveyor"
		else
			hintPos = Vector3.new(-9, 16, 7.6)
			hintLabel = "Kipper Stairs Gate — Next to Fish Market"
		end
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
			return stageText, missionText, if not powerOn then "Power" else "Key_UpperLobby", checklist, hintPos, hintLabel
		end
		return "OBJECTIVE 4/6: Power & Key ready! Unlock Kipper Stairs Gate to the Upper Lobby",
			"Gate Ready: Climb Kipper Stairs (next to Fish Market) to open the Upper Lobby [Zone 4]",
			"4",
			checklist,
			hintPos,
			hintLabel
	elseif not MapService.isZoneUnlocked("6") then
		local z4Cleared = WaveManager.isZoneWaveCleared("4")
		local hasLightKey = MapService.hasKey("Key_Lighthouse")
		local checklist = table.concat({
			"STAGE 5/6 · UPPER LOBBY",
			(if z4Cleared then "1" else "0")
				.. ":Clear Upper Lobby Wave"
				.. (if waveActive and not z4Cleared then string.format(" (%d left)", rem) else ""),
			(if hasLightKey then "1" elseif z4Cleared then "0" else "-1") .. ":Find Lighthouse Key (Customs House)",
			(if fuseFound[2] then "1" elseif z4Cleared then "0" else "-1") .. ":Grab Lighthouse Fuse #2 (Clock Tower)",
			(if hasLightKey and z4Cleared then "0" else "-1") .. ":Unlock Beacon Road Gate (To Lighthouse)",
		}, "|")
		local hintPos, hintLabel
		if not hasLightKey then
			hintPos = Vector3.new(155, 18.5, -58)
			hintLabel = "Lighthouse Key — Customs House Long Counter"
		elseif not fuseFound[2] then
			hintPos = Vector3.new(80.9, 19.6, -58)
			hintLabel = "Lighthouse Fuse #2 — Clock Square Base Niche"
		else
			hintPos = Vector3.new(-126, 17, -20)
			hintLabel = "Beacon Road Gate — West End of Lantern Row"
		end
		if not hasLightKey then
			return "OBJECTIVE 5/6: Clear the Upper Lobby & find the Lighthouse Key (Customs House)",
				string.format(
					"Upper Lobby [Zone 4]: Key at Customs House Counter | Fuse #2 at Clock Tower [%s]",
					if fuseFound[2] then "FOUND" else "Grab on way"
				),
				"Key_Lighthouse",
				checklist,
				hintPos,
				hintLabel
		end
		return "OBJECTIVE 5/6: Lighthouse Key found! Open the Beacon Road Gate (West Upper Lobby)",
			"Key Ready: Head to the west end of the Upper Lobby & unlock Beacon Road -> Lighthouse",
			"6",
			checklist,
			hintPos,
			hintLabel
	else
		local z6Cleared = WaveManager.isZoneWaveCleared("6")
		local checklist = table.concat({
			"STAGE 6/6 · BEACON HEAD",
			(if z6Cleared then "1" else "0")
				.. ":Clear Lighthouse Headland Wave"
				.. (if waveActive and not z6Cleared then string.format(" (%d left)", rem) else ""),
			(if fusesPickedUp >= 3 then "1" elseif z6Cleared then "0" else "-1")
				.. string.format(":Collect 3 Lighthouse Fuses (%d/3)", fusesPickedUp),
			(if fusesInserted >= 3 then "1" elseif fusesPickedUp >= 3 then "0" else "-1")
				.. string.format(":Insert Fuses in Engine House (%d/3)", fusesInserted),
			(if countCollectedParts() >= 3 then "1" elseif z6Cleared then "0" else "-1")
				.. string.format(":Find the 3 lance parts on the headland (%d/3)", countCollectedParts()),
			(if lanceBuilt then "1" elseif countCollectedParts() >= 3 then "0" else "-1")
				.. (if forgeCharging
					then string.format(":Hold the Storm Forge while it charges (%d%%)", math.floor(forgeProgress / FORGE_TIME * 100))
					else ":Charge the Storm Forge by the signal mast"),
			(if fusesInserted >= 3 and z6Cleared and lanceBuilt then "0" else "-1") .. ":Flip Lighthouse Switch (Engine House)",
		}, "|")
		local hintPos, hintLabel
		local missingPart: string? = nil
		for _, id in REQUIRED_LANCE_PARTS do
			if not collectedParts[id] then
				missingPart = id
				break
			end
		end
		if z6Cleared and missingPart then
			hintPos = LANCE_PART_PLACES[missingPart].pos
			hintLabel = `Lance part — {LANCE_PART_PLACES[missingPart].place}`
		elseif z6Cleared and not lanceBuilt then
			hintPos = FORGE_POS
			hintLabel = "Storm Forge — foot of the signal mast"
		elseif not fuseFound[3] then
			hintPos = Vector3.new(-246.4, 38.4, -89)
			hintLabel = "Lighthouse Fuse #3 — Keeper's Cottage Desk"
		elseif not fuseFound[1] then
			hintPos = Vector3.new(-172, 7.8, 99)
			hintLabel = "Lighthouse Fuse #1 — Canning Co. East Conveyor"
		elseif not fuseFound[2] then
			hintPos = Vector3.new(80.9, 19.6, -58)
			hintLabel = "Lighthouse Fuse #2 — Clock Square Base Niche"
		else
			hintPos = Vector3.new(-270, 40, 11.3)
			hintLabel = "Fuse Board & Lighthouse Switch — Lamp Engine House"
		end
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
		return stageText, missionText, "6", checklist, hintPos, hintLabel
	end
end

local function refreshMissionPrompts()
	for _, entry in objectiveKeyNodes do
		if entry.inst.Parent and not MapService.hasKey(entry.keyId) then
			local busy = not WaveManager.isZoneWaveCleared(entry.zoneId)
			entry.saved.prompt.ActionText = if busy
				then "Clear a wave here first"
				else "Pick Up Key / Tool"
		end
	end
	for _, entry in fuseNodes do
		if entry.inst.Parent and not fuseFound[entry.index] and not beaconLit then
			local busy = not WaveManager.isZoneWaveCleared(entry.zoneId)
			entry.saved.prompt.ActionText = if busy
				then "Clear a wave here first"
				else "Pick Up Fuse"
		end
	end
	for _, sw in lampSwitches do
		if sw.inst.Parent and not beaconLit then
			local busy = not WaveManager.isZoneWaveCleared(sw.zoneId)
			sw.prompt.ActionText = if busy
				then "Clear a wave here first"
				else "Ignite Saltmarrow Light"
		end
	end
end

function MissionManager.updateStageDirector(leaving: Player?)
	if GameState.get("Phase") == "Lobby" then
		return -- LobbyManager owns the checklist on Gull Rock
	end
	local stageText, _, nextGoal, checklist, hintPos, hintLabel = computeObjectiveState(leaving)
	GameState.set("StageDirectorText", stageText)
	GameState.set("NextZoneGoal", nextGoal)
	GameState.set("ObjectiveChecklist", checklist)
	GameState.set("HintTargetPos", hintPos)
	GameState.set("HintTargetLabel", hintLabel)
end

local function updateMissionText()
	if GameState.get("Phase") == "Lobby" then
		return
	end
	local _, missionText, _, checklist, hintPos, hintLabel = computeObjectiveState(nil)
	GameState.set("ObjectiveChecklist", checklist)
	GameState.set("HintTargetPos", hintPos)
	GameState.set("HintTargetLabel", hintLabel)
	if GameState.get("Phase") == "Exfil" then
		return
	end
	GameState.set("MissionText", missionText)
end
MissionManager.updateMissionText = updateMissionText

local function refreshObjectives(leaving: Player?)
	updateMissionText()
	MissionManager.updateStageDirector(leaving)
	refreshMissionPrompts()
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

local digitMarkers: { BillboardGui } = {}

-- a read digit stays floating over its ledger for the rest of the match, so nobody has to memorise it
local function showDigitMarker(host: BasePart, idx: number)
	local bb = Instance.new("BillboardGui")
	bb.Name = "CipherDigit"
	bb.Size = UDim2.fromOffset(120, 74)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 2.8, 0)
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	bb.Parent = host
	local caption = Instance.new("TextLabel")
	caption.Size = UDim2.new(1, 0, 0, 20)
	caption.BackgroundTransparency = 1
	caption.FontFace = UiTheme.Font.Strong
	caption.TextSize = 16
	caption.TextColor3 = UiTheme.Color.Sailcloth
	caption.TextStrokeTransparency = 0.4
	caption.Text = `Strongroom digit {idx} of 3`
	caption.Parent = bb
	local digit = Instance.new("TextLabel")
	digit.Position = UDim2.fromOffset(0, 18)
	digit.Size = UDim2.new(1, 0, 1, -18)
	digit.BackgroundTransparency = 1
	digit.FontFace = UiTheme.Font.Display
	digit.TextSize = 46
	digit.TextColor3 = UiTheme.Color.Signal
	digit.TextStrokeTransparency = 0.3
	digit.Text = tostring(codeDigits[idx])
	digit.Parent = bb
	table.insert(digitMarkers, bb)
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
		if foundDigits[idx] then
			return
		end
		foundDigits[idx] = true
		prompt.Enabled = false
		showDigitMarker(host, idx)
		updateMissionText()
		Net.fireAll("Notify", `Strongroom digit {idx} is {codeDigits[idx]}. It stays marked over the ledger.`, "Info")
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
		if not WaveManager.isZoneWaveCleared(MapService.getZone(inst)) then
			Net.fire(player, "Notify", "This zone's first wave isn't cleared yet. Clear one wave here to unlock it.", "Error")
			return
		end
		collectedParts[partId] = true
		hideSavedNode(saved)
		refreshObjectives()
		Net.fireAll(
			"Notify",
			`{player.DisplayName} recovered {partId} ({countCollectedParts()}/3)`,
			"Info"
		)
	end)
end

local function setForgeGlow(t: number)
	if forgeVisuals.core then
		forgeVisuals.core.Transparency = 0.75 - 0.7 * t
	end
	if forgeVisuals.glow then
		forgeVisuals.glow.Brightness = 0.4 + 1.1 * t
		forgeVisuals.glow.Range = 14 + 6 * t
	end
end

local function zone6Spawns(): { BasePart }
	local out = {}
	for _, pt in CollectionService:GetTagged(Tags.SpawnPoint) do
		if pt:IsA("BasePart") and MapService.getZone(pt) == "6" then
			table.insert(out, pt)
		end
	end
	return out
end

-- The forge charges only while someone stands at it; the storm sends its own horde the whole time.
local function runForge(host: BasePart, starter: Player)
	forgeCharging = true
	forgeToken += 1
	local token = forgeToken
	local spawned: { [Model]: boolean } = {}
	local lastSpawn, lastWarn, lastRefresh, brutes = 0, 0, 0, 0
	Net.fireAll("Notify", `{starter.DisplayName} lit the Storm Forge. Hold the signal mast for {FORGE_TIME}s.`, "Round")
	while forgeToken == token and forgeProgress < FORGE_TIME do
		task.wait(0.5)
		if forgeToken ~= token then
			return
		end
		local near = 0
		for _, p in PlayerStateManager.getTargetablePlayers() do
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and (root.Position - host.Position).Magnitude <= FORGE_RADIUS then
				near += 1
			end
		end
		if near > 0 then
			forgeProgress = math.min(FORGE_TIME, forgeProgress + 0.5)
		elseif os.clock() - lastWarn > 6 then
			lastWarn = os.clock()
			Net.fireAll("Notify", "The Storm Forge has stopped charging. Someone get back to it.", "Error")
		end
		setForgeGlow(forgeProgress / FORGE_TIME)
		-- horde: keeps 5 + 2 per player alive at the forge, mostly walkers, hounds mixed in, two brutes
		local alive = 0
		for m in spawned do
			if m.Parent then
				alive += 1
			else
				spawned[m] = nil
			end
		end
		local cap = 5 + 2 * #PlayerStateManager.getTargetablePlayers()
		if alive < cap and os.clock() - lastSpawn > 1.6 then
			local points = zone6Spawns()
			if #points > 0 then
				lastSpawn = os.clock()
				local kind = "Walker"
				if brutes < 2 and forgeProgress >= FORGE_TIME * (0.35 + brutes * 0.35) then
					kind = "Brute"
					brutes += 1
				elseif math.random() < 0.25 then
					kind = "Hellhound"
				end
				local z = ZombieAI.spawn(kind, math.max(1, WaveManager.getRound()), points[math.random(1, #points)], { skipBarricade = true })
				if z then
					spawned[z] = true
				end
			end
		end
		if os.clock() - lastRefresh > 1 then
			lastRefresh = os.clock()
			refreshObjectives()
		end
	end
	forgeCharging = false
	if forgeToken ~= token then
		return
	end
	lanceBuilt = true
	setForgeGlow(1)
	EconomyManager.awardAll(1000, "Mission", true)
	refreshObjectives()
	Net.fireAll("Notify", "The Stormglass Lance is forged. Each of you can take one from the forge. It hits the Titan hardest.", "Round")
end

local function setupWeaponBench(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local core = inst:FindFirstChild("Core", true)
	forgeVisuals.core = if core and core:IsA("BasePart") then core else nil
	local glow = inst:FindFirstChild("ForgeGlow", true)
	forgeVisuals.glow = if glow and glow:IsA("PointLight") then glow else nil
	local prompt = createPrompt(host, "WeaponBenchPrompt", "Storm Forge", "Charge the forge", 0.8, 10)
	prompts[inst] = prompt
	table.insert(weaponBenches, { inst = inst, prompt = prompt })

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if lanceBuilt then
			WeaponSystem.giveWeapon(player, "PlasmaRay", false)
			Net.fire(player, "Notify", "You took a Stormglass Lance.", "Info")
			return
		end
		if forgeCharging then
			return
		end
		if not WaveManager.isZoneWaveCleared(MapService.getZone(inst)) then
			Net.fire(player, "Notify", "This zone's first wave isn't cleared yet. Clear one wave here to unlock it.", "Error")
			return
		end
		if countCollectedParts() < #REQUIRED_LANCE_PARTS then
			local missing = {}
			for _, id in REQUIRED_LANCE_PARTS do
				if not collectedParts[id] then
					table.insert(missing, LANCE_PART_PLACES[id].place)
				end
			end
			Net.fire(player, "Notify", "The forge needs all 3 lance parts. Still missing: " .. table.concat(missing, ", "), "Error")
			return
		end
		prompt.ActionText = "Take the Stormglass Lance"
		task.spawn(runForge, host, player)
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
	local zoneId = MapService.getZone(inst)

	local prompt = createPrompt(host, "ObjectiveKeyPrompt", label, "Pick Up Key / Tool", 0.35, 9)
	prompts[inst] = prompt
	local saved = captureSavedNode(inst, prompt)
	table.insert(objectiveKeyNodes, { inst = inst, keyId = keyId, label = label, zoneId = zoneId, saved = saved })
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
		if not WaveManager.isZoneWaveCleared(zoneId) then
			Net.fire(player, "Notify", "This zone's first wave isn't cleared yet. Clear one wave here to unlock it.", "Error")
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
	local zoneId = MapService.getZone(inst)
	local prompt = createPrompt(host, "LampFusePrompt", `Lighthouse Fuse #{idx}`, "Pick Up Fuse", 0.3, 8)
	prompts[inst] = prompt
	local saved = captureSavedNode(inst, prompt)
	table.insert(fuseNodes, { inst = inst, index = idx, zoneId = zoneId, saved = saved })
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
		if not WaveManager.isZoneWaveCleared(zoneId) then
			Net.fire(player, "Notify", "This zone's first wave isn't cleared yet. Clear one wave here to unlock it.", "Error")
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
	local zoneId = MapService.getZone(inst)
	local prompt = createPrompt(host, "LampSwitchPrompt", "Lighthouse Switch", "Ignite Saltmarrow Light", 0.6, 8)
	prompts[inst] = prompt
	table.insert(lampSwitches, { inst = inst, zoneId = zoneId, prompt = prompt })

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) or beaconLit then
			return
		end
		if not WaveManager.isZoneWaveCleared(zoneId) then
			Net.fire(player, "Notify", "This zone's first wave isn't cleared yet. Clear one wave here to unlock it.", "Error")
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
		if not lanceBuilt then
			Net.fire(player, "Notify", "Forge the Stormglass Lance first. You'll need it against what the light draws in.", "Error")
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

-- Testing hook (DevCommands "quest <keys|strongroom|forge|lance|light|all>").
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
	if lower == "forge" and player and not lanceBuilt and not forgeCharging then
		for _, id in REQUIRED_LANCE_PARTS do
			collectedParts[id] = true
		end
		for _, entry in questPartNodes do
			hideSavedNode(entry.saved)
		end
		local bench = weaponBenches[1]
		local host = bench and getPromptHost(bench.inst)
		if host then
			bench.prompt.ActionText = "Take the Stormglass Lance"
			task.spawn(runForge, host, player)
		end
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
		forgeToken += 1
		forgeCharging = false
		forgeProgress = FORGE_TIME
		setForgeGlow(1)
		for _, entry in weaponBenches do
			entry.prompt.ActionText = "Take the Stormglass Lance"
		end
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
		return "usage: quest <keys|strongroom|forge|lance|light|all>"
	end
	refreshObjectives()
	return `completed quest: {lower}`
end

local function resetMissions()
	MapService.reset()
	generateCode()
	table.clear(foundDigits)
	for _, bb in digitMarkers do
		bb:Destroy()
	end
	table.clear(digitMarkers)
	strongroomOpen = false
	table.clear(collectedParts)
	lanceBuilt = false
	forgeToken += 1
	forgeCharging = false
	forgeProgress = 0
	setForgeGlow(0)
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
		entry.prompt.ActionText = "Charge the forge"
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
	-- leaving the lobby (or returning to it) swaps who owns the checklist
	ReplicatedStorage:WaitForChild("GameState"):GetAttributeChangedSignal("Phase"):Connect(function()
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
	WaveManager.RoundEnded:Connect(function()
		refreshObjectives()
	end)
	WaveManager.ZoneWaveCleared:Connect(function()
		refreshObjectives()
	end)
	WaveManager.RemainingChanged:Connect(function()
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
