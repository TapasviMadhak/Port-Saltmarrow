--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Signal = require(Shared.Signal)
local Tags = require(Shared.Tags)
local Perks = require(Shared.Config.Perks)
local UiTheme = require(Shared.UiTheme)
local GameState = require(script.Parent.GameState)
local MapService = require(script.Parent.MapService)
local EconomyManager = require(script.Parent.EconomyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local WaveManager = require(script.Parent.WaveManager)
local WeaponSystem = require(script.Parent.WeaponSystem)
local ZombieAI = require(script.Parent.ZombieAI)
local SpawnPicker = require(script.Parent.SpawnPicker)

local MissionManager = {}

MissionManager.BeaconLit = Signal.new()
MissionManager.FuseTaken = Signal.new()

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
local lanceTaken = false
local FORGE_TIME = 25
local PROMPT_REFRESH = 0.3
local FORGE_RADIUS = 22
local forgeProgress = 0
local forgeCharging = false
local forgeToken = 0
local forgeVisuals: { core: BasePart?, glow: PointLight? } = {}
local LANCE_PART_PLACES: { [string]: string } = {
	CoilBattery = "Fog Signal House",
	StormglassLens = "The sheep fold",
	LanceShaft = "The upturned dinghy",
}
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
	Net.fireAll("PlayCue", "Strongroom")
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
		Net.fireAll("PlayCue", "PickupChime")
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
		Net.fireAll("PlayCue", "LancePart")
		Net.fireAll(
			"Notify",
			`{player.DisplayName} recovered {partId} ({countCollectedParts()}/3)`,
			"Info"
		)
	end)
end

local LANCE_PROMPT = "Take your Stormglass Lance"

local function announceLanceReady(host: BasePart)
	GameState.set("LancePedestal", host.Position + Vector3.new(0, 0.6, 0))
	for _, entry in weaponBenches do
		entry.prompt.ActionText = LANCE_PROMPT
	end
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

local function runForge(host: BasePart, starter: Player)
	forgeCharging = true
	forgeToken += 1
	local token = forgeToken
	local spawned: { [Model]: boolean } = {}
	local lastSpawn, lastWarn, brutes = 0, 0, 0
	Net.fireAll("PlayCue", "ForgeStart")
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
			local point = SpawnPicker.near(host.Position)
			if point then
				lastSpawn = os.clock()
				local kind = "Walker"
				if brutes < 2 and forgeProgress >= FORGE_TIME * (0.35 + brutes * 0.35) then
					kind = "Brute"
					brutes += 1
				elseif math.random() < 0.25 then
					kind = "Hellhound"
				end
				local z = ZombieAI.spawn(kind, math.max(1, WaveManager.getRound()), point, { skipBarricade = true })
				if z then
					spawned[z] = true
				end
			end
		end
	end
	forgeCharging = false
	if forgeToken ~= token then
		return
	end
	lanceBuilt = true
	setForgeGlow(1)
	announceLanceReady(host)
	EconomyManager.awardAll(1000, "Mission", true)
	Net.fireAll("PlayCue", "ForgeDone")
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
			lanceTaken = true
			Net.fire(player, "PlayCue", "Reveal")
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
					table.insert(missing, LANCE_PART_PLACES[id])
				end
			end
			Net.fire(player, "Notify", "The forge needs all 3 lance parts. Still missing: " .. table.concat(missing, ", "), "Error")
			return
		end
		prompt.ActionText = "Forge is charging"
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
		MissionManager.FuseTaken:Fire(idx)
		Net.fireAll("PlayCue", "FusePickup")
		Net.fireAll("Notify", `Picked up Lighthouse Fuse #{idx} ({fusesPickedUp}/3)`, "Info")
	end)
end

local function fillSocket(entry: { inst: Instance, saved: SavedNode })
	entry.inst:SetAttribute("Filled", true)
	fusesInserted += 1
	entry.saved.prompt.Enabled = false
	for _, p in entry.saved.parts do
		p.part.Material = Enum.Material.Neon
		p.part.Color = Color3.fromRGB(120, 215, 255)
	end
end

local function insertCarriedFuses(): number
	local inserted = 0
	for _, entry in socketNodes do
		if fusesInserted < fusesPickedUp and entry.inst:GetAttribute("Filled") ~= true then
			fillSocket(entry)
			inserted += 1
		end
	end
	return inserted
end

local function setupFuseSocket(inst: Instance)
	local host = getPromptHost(inst)
	if not host then
		return
	end
	local idx = (inst:GetAttribute("Index") :: number?) or 1
	local prompt = createPrompt(host, "FuseSocketPrompt", `Fuse Socket #{idx}`, "Insert Fuses", 0.35, 8)
	prompts[inst] = prompt
	local saved = captureSavedNode(inst, prompt)
	table.insert(socketNodes, { inst = inst, saved = saved })

	prompt.Triggered:Connect(function(player)
		if not PlayerStateManager.isTargetable(player) then
			return
		end
		if insertCarriedFuses() == 0 then
			Net.fire(player, "Notify", "You have no fuse to put in.", "Error")
			return
		end
		Net.fireAll("PlayCue", "SocketInsert")
		Net.fireAll("Notify", `Fuses in the board: {fusesInserted} of 3`, "Info")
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

function MissionManager.hasFuse(index: number): boolean
	return fuseFound[index] == true
end

function MissionManager.hasLancePart(partId: string): boolean
	return collectedParts[partId] == true
end

function MissionManager.getLancePartPlace(partId: string): string
	return LANCE_PART_PLACES[partId] or "Beacon Head"
end

function MissionManager.getProgress()
	return {
		lanceParts = REQUIRED_LANCE_PARTS,
		lancePartsFound = countCollectedParts(),
		lanceBuilt = lanceBuilt,
		lanceTaken = lanceTaken,
		forgeCharging = forgeCharging,
		forgeFraction = forgeProgress / FORGE_TIME,
		fusesPickedUp = fusesPickedUp,
		fusesInserted = fusesInserted,
		beaconLit = beaconLit,
	}
end

function MissionManager.fastForwardFuses(indices: { number })
	for _, index in indices do
		if not fuseFound[index] then
			fuseFound[index] = true
			fusesPickedUp += 1
			for _, entry in fuseNodes do
				if entry.index == index then
					hideSavedNode(entry.saved)
				end
			end
			MissionManager.FuseTaken:Fire(index)
		end
	end
end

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
			bench.prompt.ActionText = "Forge is charging"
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
		local bench = weaponBenches[1]
		local host = bench and getPromptHost(bench.inst)
		if host then
			announceLanceReady(host)
		end
		if player then
			WeaponSystem.giveWeapon(player, "PlasmaRay", false)
			lanceTaken = true
		end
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
	lanceTaken = false
	forgeToken += 1
	forgeCharging = false
	forgeProgress = 0
	setForgeGlow(0)
	GameState.set("LancePedestal", Vector3.zero)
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

	MapService.KeyFound:Connect(function(keyId)
		for _, entry in objectiveKeyNodes do
			if entry.keyId == keyId then
				hideSavedNode(entry.saved)
			end
		end
	end)
	WaveManager.MatchReset:Connect(resetMissions)
end

function MissionManager.start()
	local sinceRefresh = 0
	while true do
		local dt = task.wait(0.05)
		sinceRefresh += dt
		if sinceRefresh >= PROMPT_REFRESH then
			sinceRefresh = 0
			refreshMissionPrompts()
		end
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
