--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Perks = require(Shared.Config.Perks)
local PowerUps = require(Shared.Config.PowerUps)
local Tags = require(Shared.Tags)
local UiTheme = require(Shared.UiTheme)
local Platform = require(Shared.Platform)
local GuideController = require(script.Parent.GuideController)

local TAG_OBJECTIVE_KEY: string = ((Tags :: any).ObjectiveKey :: string?) or "ObjectiveKey"

local localPlayer = assert(Players.LocalPlayer, "MinimapController requires LocalPlayer")
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local RADAR_RADIUS_PX = 98
local COMPASS_RADIUS_PX = 88
local RIM_CLAMP_PX = 84
local VIEW_RADIUS_NORMAL = 135
local VIEW_RADIUS_OVERVIEW = 260
local WALLBUY_RANGE_STUDS = 55
local SONAR_RANGE_STUDS = 28
local REDRAW_INTERVAL = 1 / 30

local COLOR_CARD_BG = UiTheme.Color.Tar
local COLOR_BRASS = UiTheme.Color.Seam
local COLOR_BRASS_BRIGHT = UiTheme.Color.Signal
local COLOR_VIEWPORT_BG = Color3.fromRGB(32, 46, 48)
local COLOR_RING = Color3.fromRGB(88, 112, 106)
local COLOR_TEXT = UiTheme.Color.Sailcloth
local COLOR_MUTED = UiTheme.Color.Driftwood
local COLOR_FOOTER_BTN = UiTheme.Color.TarLight
local COLOR_FOOTER_STROKE = UiTheme.Color.Seam

local COLOR_PAD_UNLOCKED = Color3.fromRGB(98, 90, 76)
local COLOR_PAD_LOCKED = Color3.fromRGB(60, 56, 50)
local COLOR_PIER_UNLOCKED = Color3.fromRGB(112, 90, 64)
local COLOR_PIER_LOCKED = Color3.fromRGB(70, 60, 48)
local COLOR_BOAT_UNLOCKED = Color3.fromRGB(96, 84, 70)
local COLOR_STAIR_UNLOCKED = Color3.fromRGB(128, 116, 96)
local COLOR_STAIR_LOCKED = Color3.fromRGB(76, 70, 60)
local COLOR_BLDG_UNLOCKED = Color3.fromRGB(66, 56, 46)
local COLOR_BLDG_LOCKED = Color3.fromRGB(46, 42, 38)
local COLOR_BLDG_STROKE_ON = Color3.fromRGB(158, 144, 122)
local COLOR_BLDG_STROKE_OFF = Color3.fromRGB(92, 84, 72)

local COLOR_DOOR_AMBER = Color3.fromRGB(245, 178, 62)
local COLOR_POWER_GOLD = Color3.fromRGB(255, 210, 75)
local COLOR_POWER_CYAN = Color3.fromRGB(72, 214, 236)
local COLOR_UPGRADE_VIOLET = Color3.fromRGB(178, 122, 255)
local COLOR_UPGRADE_CYAN = Color3.fromRGB(84, 220, 242)
local COLOR_EXFIL_EMERALD = Color3.fromRGB(76, 212, 138)
local COLOR_MYSTERY_GOLD = Color3.fromRGB(238, 198, 96)
local COLOR_AMMO_GREEN = Color3.fromRGB(108, 224, 152)
local COLOR_WALLBUY_CHALK = Color3.fromRGB(185, 228, 255)
local COLOR_SONAR_GOLD = Color3.fromRGB(255, 212, 72)
local COLOR_SONAR_CYAN = Color3.fromRGB(72, 226, 245)
local COLOR_ZOMBIE_RED = Color3.fromRGB(228, 56, 56)
local COLOR_BOSS_CRIMSON = Color3.fromRGB(255, 42, 68)
local COLOR_PLAYER_BLUE = Color3.fromRGB(72, 168, 255)
local COLOR_DOWNED_RED = Color3.fromRGB(255, 64, 64)
local COLOR_BADGE_BG = UiTheme.Color.Tar
local COLOR_GOAL_GOLD = Color3.fromRGB(255, 215, 70)

local BOSS_TYPES: { [string]: boolean } = {
	Brute = true,
	HVT = true,
	ExfilBoss = true,
}

type FootprintSpec = {
	name: string,
	wx: number,
	wz: number,
	ww: number,
	wd: number,
	zone: string,
	kind: string,
}

local MAP_FOOTPRINTS: { FootprintSpec } = {

	{ name = "Zone1Pier", wx = 150, wz = 125, ww = 44, wd = 110, zone = "1", kind = "pier" },
	{ name = "FerryMarigold", wx = 195, wz = 141, ww = 38, wd = 90, zone = "1", kind = "boat" },
	{ name = "Zone2Quay", wx = 35, wz = 38, ww = 330, wd = 64, zone = "2", kind = "pad" },
	{ name = "FishPier", wx = -36, wz = 115, ww = 28, wd = 90, zone = "2", kind = "pier" },
	{ name = "Zone3CanneryWharf", wx = -180, wz = 80, ww = 100, wd = 100, zone = "3", kind = "pad" },
	{ name = "Zone4LanternRow", wx = 40, wz = -37, ww = 320, wd = 86, zone = "4", kind = "pad" },
	{ name = "Zone5Boatyard", wx = 250, wz = 5, ww = 100, wd = 130, zone = "5", kind = "pad" },
	{ name = "Slipway", wx = 262, wz = 91, ww = 24, wd = 42, zone = "5", kind = "pier" },
	{ name = "Zone6BeaconHead", wx = -255, wz = -55, ww = 110, wd = 170, zone = "6", kind = "pad" },
	{ name = "Overlook", wx = -165, wz = 5, ww = 70, wd = 30, zone = "6", kind = "pad" },
	{ name = "BeaconRoad", wx = -160, wz = -20, ww = 80, wd = 20, zone = "6", kind = "stair" },
	{ name = "GullSteps", wx = 142, wz = 18, ww = 12, wd = 24, zone = "2", kind = "stair" },
	{ name = "KipperStairs", wx = -9, wz = 18, ww = 8, wd = 24, zone = "2", kind = "stair" },
	{ name = "CliffStairs", wx = -165, wz = 25, ww = 70, wd = 10, zone = "3", kind = "stair" },
	{ name = "RopewalkStairs", wx = 211, wz = -30, ww = 22, wd = 10, zone = "5", kind = "stair" },

	{ name = "FerryTerminal", wx = 142, wz = 135, ww = 28, wd = 50, zone = "1", kind = "building" },
	{ name = "Saloon", wx = 195, wz = 153, ww = 22, wd = 34, zone = "1", kind = "building" },
	{ name = "HarbourmastersOffice", wx = 172, wz = 18, ww = 44, wd = 24, zone = "2", kind = "building" },
	{ name = "BrineAndTackle", wx = 113, wz = 18, ww = 42, wd = 24, zone = "2", kind = "building" },
	{ name = "TheDrownedLantern", wx = 67, wz = 18, ww = 50, wd = 24, zone = "2", kind = "building" },
	{ name = "NetLoft", wx = 19, wz = 18, ww = 46, wd = 24, zone = "2", kind = "building" },
	{ name = "FishMarketHall", wx = -40, wz = 18.5, ww = 50, wd = 23, zone = "2", kind = "building" },
	{ name = "IceHouse", wx = -92, wz = 18, ww = 52, wd = 24, zone = "2", kind = "building" },
	{ name = "WeighHouse", wx = -29.5, wz = 126, ww = 13, wd = 14, zone = "2", kind = "building" },
	{ name = "Cannery", wx = -184, wz = 90, ww = 76, wd = 64, zone = "3", kind = "building" },
	{ name = "CustomsHouse", wx = 169, wz = -57, ww = 58, wd = 38, zone = "4", kind = "building" },
	{ name = "Apothecary", wx = 116, wz = -50, ww = 40, wd = 24, zone = "4", kind = "building" },
	{ name = "ClockTower", wx = 74, wz = -60, ww = 17, wd = 17, zone = "4", kind = "building" },
	{ name = "WrensBakery", wx = 30, wz = -50, ww = 44, wd = 24, zone = "4", kind = "building" },
	{ name = "SeamensMission", wx = -21, wz = -55, ww = 58, wd = 34, zone = "4", kind = "building" },
	{ name = "CooperWorkshop", wx = -106, wz = -60, ww = 24, wd = 28, zone = "4", kind = "building" },
	{ name = "BoatShed", wx = 264, wz = -32, ww = 60, wd = 44, zone = "5", kind = "building" },
	{ name = "Speedwell", wx = 262, wz = 34, ww = 15, wd = 52, zone = "5", kind = "building" },
	{ name = "WinchHouse", wx = 287, wz = 59, ww = 14, wd = 14, zone = "5", kind = "building" },
	{ name = "PaintStore", wx = 215, wz = -50, ww = 24, wd = 20, zone = "5", kind = "building" },
	{ name = "SaltmarrowLight", wx = -274, wz = -6, ww = 28, wd = 28, zone = "6", kind = "building" },
	{ name = "LampEngineHouse", wx = -276, wz = 19, ww = 28, wd = 18, zone = "6", kind = "building" },
	{ name = "KeepersCottage", wx = -236, wz = -100, ww = 40, wd = 28, zone = "6", kind = "building" },
	{ name = "FogSignalHouse", wx = -296, wz = -65, ww = 16, wd = 14, zone = "6", kind = "building" },
}

local CARDINALS: { { label: string, rad: number, color: Color3 } } = {
	{ label = "N", rad = 0, color = UiTheme.Color.Signal },
	{ label = "E", rad = math.pi * 0.5, color = Color3.fromRGB(162, 178, 194) },
	{ label = "S", rad = math.pi, color = Color3.fromRGB(162, 178, 194) },
	{ label = "W", rad = -math.pi * 0.5, color = Color3.fromRGB(162, 178, 194) },
}

type StaticRectNode = {
	spec: FootprintSpec,
	frame: Frame,
	stroke: UIStroke?,
}

type StaticBlipWidget = {
	inst: Instance,
	kind: string,
	baseSizePx: number,
	baseZIndex: number,
	baseColor: Color3,
	isSonar: boolean,
	container: Frame,
	label: TextLabel,
	stroke: UIStroke?,
	ring: Frame?,
	ringStroke: UIStroke?,
}

type ZombieDotWidget = {
	frame: Frame,
}

type BossBlipWidget = {
	container: Frame,
	diamond: Frame,
	ring: Frame,
	ringStroke: UIStroke,
}

type DropBlipWidget = {
	frame: Frame,
}

type PlayerBlipWidget = {
	container: Frame,
	dot: Frame,
	cross: TextLabel,
}

local MinimapController = {}

local gui: ScreenGui
local mapPivot: Frame
local blipLayer: Frame
local goalBlip: Frame
local zoneLabel: TextLabel
local zoomButton: TextButton

local gameState: Instance? = nil
local isOverview = false
local lastHeadingRad = 0
local lastZoneText = ""

local unlockedZones: { [string]: boolean } = { ["1"] = true }
local remoteUnlockedZones: { [string]: boolean } = {}
local foundKeys: { [string]: boolean } = {}

local staticRects: { StaticRectNode } = {}
local compassTicks: { { label: TextLabel, rad: number } } = {}

local trackedDoors: { [Instance]: StaticBlipWidget } = {}
local doorConns: { [Instance]: RBXScriptConnection } = {}
local trackedUtilities: { [Instance]: StaticBlipWidget } = {}
local trackedObjectives: { [Instance]: StaticBlipWidget } = {}
local trackedSonar: { [Instance]: StaticBlipWidget } = {}

local zombieDotPool: { ZombieDotWidget } = {}
local bossPool: { BossBlipWidget } = {}
local dropPool: { DropBlipWidget } = {}
local playerPool: { PlayerBlipWidget } = {}

local zombieEntitySet: { [Instance]: boolean } = {}
local dropEntitySet: { [Instance]: boolean } = {}

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number, transparency: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

local function strAttr(inst: Instance, name: string): string?
	local value = inst:GetAttribute(name)
	return if typeof(value) == "string" and value ~= "" then value else nil
end

local function getWorldPos(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		local hrp = inst:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return hrp.Position
		end
		if inst.PrimaryPart then
			return inst.PrimaryPart.Position
		end
		local part = inst:FindFirstChildWhichIsA("BasePart", true)
		return if part then part.Position else nil
	end
	return nil
end

local function getInstanceZone(inst: Instance): string?
	local cur: Instance? = inst
	while cur and cur ~= workspace do
		local z = strAttr(cur, "ZoneId") or strAttr(cur, "Zone")
		if z then
			return z
		end
		local zonePrefix = string.match(cur.Name, "^Zone(%d+)_")
		if zonePrefix then
			return zonePrefix
		end
		cur = cur.Parent
	end
	return nil
end

local function isValidWorldInstance(inst: Instance): boolean
	return inst.Parent ~= nil and inst:IsDescendantOf(workspace)
end

local function isPickableActive(inst: Instance): boolean
	if not isValidWorldInstance(inst) then
		return false
	end
	if inst:IsA("BasePart") then
		if not inst.CanQuery or inst.Transparency >= 1 then
			return false
		end
		local prompt = inst:FindFirstChildOfClass("ProximityPrompt")
		if prompt and not prompt.Enabled then
			return false
		end
		return true
	elseif inst:IsA("Model") then
		local host = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
		if host then
			if not host.CanQuery then
				return false
			end
			local prompt = host:FindFirstChildOfClass("ProximityPrompt")
			if prompt and not prompt.Enabled then
				return false
			end
		end
		local tray = inst:FindFirstChild("Tray")
		if tray and tray:IsA("BasePart") then
			return tray.Transparency < 1
		end
		for _, desc in inst:GetDescendants() do
			if desc:IsA("BasePart") and desc ~= inst.PrimaryPart then
				if desc.Transparency < 1 then
					return true
				end
			end
		end
		return if host then host.Transparency < 1 else false
	end
	return false
end

local function parseCsvSet(raw: unknown): { [string]: boolean }
	local set: { [string]: boolean } = {}
	if typeof(raw) == "string" and raw ~= "" then
		for token in string.gmatch(raw, "[^,]+") do
			local trimmed = string.match(token, "^%s*(.-)%s*$")
			if trimmed and trimmed ~= "" then
				set[trimmed] = true
			end
		end
	end
	return set
end

local function getCurrentZoneName(pos: Vector3): string
	local x, y, z = pos.X, pos.Y, pos.Z
	if x >= 124 and x <= 220 and z >= 80 then
		return "FERRY PIER"
	end
	if x >= 200 and (z <= 75 or (x >= 245 and z <= 118)) then
		return "THE BOATYARD"
	end
	if
		(x <= -200 and z <= 32)
		or (x <= -126 and z >= -34 and z <= -8 and y >= 15)
		or (x <= -120 and z >= -10 and z <= 22 and y >= 25)
	then
		return "BEACON HEAD"
	end
	if x <= -118 and z >= 6 then
		return "THE CANNERY"
	end
	if z <= 7 and x >= -126 and x <= 201 then
		return "LANTERN ROW"
	end
	return "THE QUAY"
end

local function rebuildUnlockedZones()
	local nextZones: { [string]: boolean } = { ["1"] = true }
	for zoneId in remoteUnlockedZones do
		nextZones[zoneId] = true
	end

	if gameState then
		for zoneId in parseCsvSet(gameState:GetAttribute("UnlockedZones")) do
			nextZones[zoneId] = true
		end
	end

	for door in trackedDoors do
		if isValidWorldInstance(door) and door:GetAttribute("Opened") == true then
			local fromZ = strAttr(door, "FromZone")
			local toZ = strAttr(door, "ToZone")
			local z = strAttr(door, "ZoneId") or strAttr(door, "Zone")
			if fromZ then
				nextZones[fromZ] = true
			end
			if toZ then
				nextZones[toZ] = true
			end
			if z then
				nextZones[z] = true
			end
		end
	end

	unlockedZones = nextZones
end

local function rebuildFoundKeys()
	foundKeys = if gameState then parseCsvSet(gameState:GetAttribute("FoundKeys")) else {}
end

local function makeBadgeWidget(
	name: string,
	sizePx: number,
	glyph: string,
	color: Color3,
	zIndex: number,
	round: boolean,
	isSonar: boolean,
	withRing: boolean
): (Frame, TextLabel, UIStroke?, Frame?, UIStroke?)
	local container = Instance.new("Frame")
	container.Name = name
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Size = UDim2.fromOffset(sizePx, sizePx)
	container.BackgroundColor3 = COLOR_BADGE_BG
	container.BackgroundTransparency = if isSonar then 1 else 0.14
	container.BorderSizePixel = 0
	container.ZIndex = zIndex
	container.Visible = false
	container.Parent = blipLayer

	addCorner(container, if round or isSonar then 999 else 4)
	local stroke = addStroke(container, color, 1.25, if isSonar then 1 else 0.1)

	local ring: Frame? = nil
	local ringStroke: UIStroke? = nil
	if withRing then
		local r = Instance.new("Frame")
		r.Name = "PulseRing"
		r.AnchorPoint = Vector2.new(0.5, 0.5)
		r.Position = UDim2.fromScale(0.5, 0.5)
		r.Size = UDim2.fromOffset(14, 14)
		r.BackgroundTransparency = 1
		r.ZIndex = zIndex
		r.Visible = isSonar
		r.Parent = container
		addCorner(r, 999)
		ringStroke = addStroke(r, color, 1.5, 0.2)
		ring = r
	end

	local label = Instance.new("TextLabel")
	label.Name = "Glyph"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = UiTheme.Font.Heavy
	label.TextSize = if isSonar then 15 else 11
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = glyph
	label.ZIndex = zIndex + 1
	label.Parent = container

	return container, label, stroke, ring, ringStroke
end

local function createDoorWidget(door: Instance): StaticBlipWidget
	local container, label, stroke, ring, ringStroke =
		makeBadgeWidget("Door_" .. door.Name, 17, "$", COLOR_DOOR_AMBER, 7, true, false, true)
	return {
		inst = door,
		kind = Tags.Door,
		baseSizePx = 17,
		baseZIndex = 7,
		baseColor = COLOR_DOOR_AMBER,
		isSonar = false,
		container = container,
		label = label,
		stroke = stroke,
		ring = ring,
		ringStroke = ringStroke,
	}
end

local function createUtilityWidget(inst: Instance, kind: string): StaticBlipWidget
	local glyph = "?"
	local color = COLOR_TEXT
	local round = false
	local zIndex = 5

	if kind == Tags.PowerSwitch then
		glyph = "⚡"
		color = COLOR_POWER_GOLD
		round = true
		zIndex = 7
	elseif kind == Tags.UpgradeStation then
		glyph = "★"
		color = COLOR_UPGRADE_VIOLET
		round = true
		zIndex = 7
	elseif kind == Tags.ExfilPoint then
		glyph = "⚓"
		color = COLOR_EXFIL_EMERALD
		round = true
		zIndex = 7
	elseif kind == Tags.PerkMachine then
		glyph = "P"
		local perkType = strAttr(inst, "PerkType")
		local perkCfg = if perkType then (Perks :: { [string]: any })[perkType] else nil
		color = if perkCfg and perkCfg.Color then perkCfg.Color else COLOR_POWER_CYAN
	elseif kind == Tags.MysteryBox then
		glyph = "?"
		color = COLOR_MYSTERY_GOLD
		round = true
	elseif kind == Tags.AmmoCache then
		glyph = "A"
		color = COLOR_AMMO_GREEN
	elseif kind == Tags.WallBuy then
		glyph = "W"
		color = COLOR_WALLBUY_CHALK
	end

	local sizePx = if zIndex >= 7 then 18 else 15
	local withRing = kind == Tags.PowerSwitch or kind == Tags.UpgradeStation or kind == Tags.ExfilPoint
	local container, label, stroke, ring, ringStroke =
		makeBadgeWidget(kind .. "_" .. inst.Name, sizePx, glyph, color, zIndex, round, false, withRing)
	return {
		inst = inst,
		kind = kind,
		baseSizePx = sizePx,
		baseZIndex = zIndex,
		baseColor = color,
		isSonar = false,
		container = container,
		label = label,
		stroke = stroke,
		ring = ring,
		ringStroke = ringStroke,
	}
end

local function createSonarWidget(inst: Instance, kind: string): StaticBlipWidget
	local isChest = kind == Tags.LootChest
	local glyph = if isChest then "◆" else "◇"
	local color = if isChest then COLOR_SONAR_GOLD else COLOR_SONAR_CYAN
	local container, label, stroke, ring, ringStroke =
		makeBadgeWidget("Sonar_" .. inst.Name, 22, glyph, color, 6, true, true, true)
	return {
		inst = inst,
		kind = kind,
		baseSizePx = 22,
		baseZIndex = 6,
		baseColor = color,
		isSonar = true,
		container = container,
		label = label,
		stroke = stroke,
		ring = ring,
		ringStroke = ringStroke,
	}
end

local function createObjectiveWidget(inst: Instance, kind: string): StaticBlipWidget
	local isKey = kind == TAG_OBJECTIVE_KEY
	local glyph = if isKey then "K" else "F"
	local color = if isKey then COLOR_GOAL_GOLD else COLOR_SONAR_CYAN
	local zIndex = if isKey then 7 else 6
	local container, label, stroke, ring, ringStroke =
		makeBadgeWidget(kind .. "_" .. inst.Name, 18, glyph, color, zIndex, true, not isKey, true)

	container.BackgroundTransparency = 0.14
	label.TextSize = 11
	return {
		inst = inst,
		kind = kind,
		baseSizePx = 18,
		baseZIndex = zIndex,
		baseColor = color,
		isSonar = not isKey,
		container = container,
		label = label,
		stroke = stroke,
		ring = ring,
		ringStroke = ringStroke,
	}
end

local function destroyWidget(widget: StaticBlipWidget)
	widget.container:Destroy()
end

local function bindDoorInstance(door: Instance)
	if trackedDoors[door] or not isValidWorldInstance(door) then
		return
	end
	trackedDoors[door] = createDoorWidget(door)
	doorConns[door] = door:GetAttributeChangedSignal("Opened"):Connect(rebuildUnlockedZones)
	if door:GetAttribute("Opened") == true then
		rebuildUnlockedZones()
	end
end

local function unbindDoorInstance(door: Instance)
	local conn = doorConns[door]
	if conn then
		conn:Disconnect()
		doorConns[door] = nil
	end
	local widget = trackedDoors[door]
	if widget then
		destroyWidget(widget)
		trackedDoors[door] = nil
	end
	rebuildUnlockedZones()
end

local function bindTrackedTag(
	tag: string,
	store: { [Instance]: StaticBlipWidget },
	createWidget: (Instance, string) -> StaticBlipWidget
)
	local function onAdded(inst: Instance)
		if store[inst] or not isValidWorldInstance(inst) then
			return
		end
		store[inst] = createWidget(inst, tag)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(onAdded)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst: Instance)
		local widget = store[inst]
		if widget then
			destroyWidget(widget)
			store[inst] = nil
		end
	end)
	for _, inst in CollectionService:GetTagged(tag) do
		onAdded(inst)
	end
end

local function ensureZombieDot(index: number): ZombieDotWidget
	local existing = zombieDotPool[index]
	if existing then
		return existing
	end
	local dot = Instance.new("Frame")
	dot.Name = "ZombieDot_" .. index
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Size = UDim2.fromOffset(6, 6)
	dot.BackgroundColor3 = COLOR_ZOMBIE_RED
	dot.BorderSizePixel = 0
	dot.ZIndex = 5
	dot.Visible = false
	dot.Parent = blipLayer
	addCorner(dot, 999)
	addStroke(dot, Color3.fromRGB(40, 8, 8), 1, 0.3)

	local widget: ZombieDotWidget = { frame = dot }
	zombieDotPool[index] = widget
	return widget
end

local function ensureBossWidget(index: number): BossBlipWidget
	local existing = bossPool[index]
	if existing then
		return existing
	end
	local container = Instance.new("Frame")
	container.Name = "BossBlip_" .. index
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Size = UDim2.fromOffset(22, 22)
	container.BackgroundTransparency = 1
	container.ZIndex = 7
	container.Visible = false
	container.Parent = blipLayer

	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromOffset(18, 18)
	ring.BackgroundTransparency = 1
	ring.ZIndex = 7
	ring.Parent = container
	addCorner(ring, 999)
	local ringStroke = addStroke(ring, COLOR_BOSS_CRIMSON, 1.5, 0.2)

	local diamond = Instance.new("Frame")
	diamond.Name = "Diamond"
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Position = UDim2.fromScale(0.5, 0.5)
	diamond.Size = UDim2.fromOffset(10, 10)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = COLOR_BOSS_CRIMSON
	diamond.BorderSizePixel = 0
	diamond.ZIndex = 8
	diamond.Parent = container
	addCorner(diamond, 2)
	addStroke(diamond, COLOR_TEXT, 1, 0.25)

	local widget: BossBlipWidget = {
		container = container,
		diamond = diamond,
		ring = ring,
		ringStroke = ringStroke,
	}
	bossPool[index] = widget
	return widget
end

local function ensureDropWidget(index: number): DropBlipWidget
	local existing = dropPool[index]
	if existing then
		return existing
	end
	local frame = Instance.new("Frame")
	frame.Name = "DropBlip_" .. index
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(8, 8)
	frame.Rotation = 45
	frame.BackgroundColor3 = COLOR_SONAR_GOLD
	frame.BorderSizePixel = 0
	frame.ZIndex = 6
	frame.Visible = false
	frame.Parent = blipLayer
	addCorner(frame, 2)
	addStroke(frame, COLOR_TEXT, 1, 0.15)

	local widget: DropBlipWidget = { frame = frame }
	dropPool[index] = widget
	return widget
end

local function ensurePlayerWidget(index: number): PlayerBlipWidget
	local existing = playerPool[index]
	if existing then
		return existing
	end
	local container = Instance.new("Frame")
	container.Name = "PlayerBlip_" .. index
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Size = UDim2.fromOffset(16, 16)
	container.BackgroundTransparency = 1
	container.ZIndex = 7
	container.Visible = false
	container.Parent = blipLayer

	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(8, 8)
	dot.BackgroundColor3 = COLOR_PLAYER_BLUE
	dot.BorderSizePixel = 0
	dot.ZIndex = 7
	dot.Parent = container
	addCorner(dot, 999)
	addStroke(dot, COLOR_TEXT, 1, 0.2)

	local cross = Instance.new("TextLabel")
	cross.Name = "DownedCross"
	cross.AnchorPoint = Vector2.new(0.5, 0.5)
	cross.Position = UDim2.fromScale(0.5, 0.5)
	cross.Size = UDim2.fromScale(1, 1)
	cross.BackgroundTransparency = 1
	cross.FontFace = UiTheme.Font.Heavy
	cross.TextSize = 18
	cross.TextColor3 = COLOR_DOWNED_RED
	cross.TextStrokeTransparency = 0.2
	cross.Text = "+"
	cross.ZIndex = 8
	cross.Visible = false
	cross.Parent = container

	local widget: PlayerBlipWidget = {
		container = container,
		dot = dot,
		cross = cross,
	}
	playerPool[index] = widget
	return widget
end

local function rotatePoint(
	wx: number,
	wz: number,
	px: number,
	pz: number,
	scale: number,
	cosA: number,
	sinA: number
): (number, number)
	local dx = (wx - px) * scale
	local dy = (wz - pz) * scale
	local rx = dx * cosA - dy * sinA
	local ry = dx * sinA + dy * cosA
	return rx, ry
end

local function placeBlip(rx: number, ry: number, clampToRim: boolean): (boolean, number, number)
	if clampToRim then
		local dist = math.sqrt(rx * rx + ry * ry)
		if dist > RIM_CLAMP_PX then
			local inv = RIM_CLAMP_PX / dist
			return true, rx * inv, ry * inv
		end
		return true, rx, ry
	end
	if math.abs(rx) > RADAR_RADIUS_PX - 2 or math.abs(ry) > RADAR_RADIUS_PX - 2 then
		return false, 0, 0
	end
	return true, rx, ry
end

local function updateZoomUi()
	if isOverview then
		zoomButton.Text = if Platform.isTouch() then "2x" else "M  2x"
		zoomButton.TextColor3 = COLOR_BRASS_BRIGHT
	else
		zoomButton.Text = if Platform.isTouch() then "1x" else "M  1x"
		zoomButton.TextColor3 = COLOR_TEXT
	end
end

local function toggleZoom()
	isOverview = not isOverview
	updateZoomUi()
end

function MinimapController.toggleZoom()
	toggleZoom()
end

function MinimapController.refreshLabels()
	updateZoomUi()
end

local function buildUi()
	table.clear(staticRects)
	table.clear(compassTicks)
	lastZoneText = ""

	local old = playerGui:FindFirstChild("MinimapGui")
	if old then
		old:Destroy()
	end

	gui = Instance.new("ScreenGui")
	gui.Name = "MinimapGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Parent = playerGui

	local radarCard = Instance.new("Frame")
	radarCard.Name = "RadarCard"
	radarCard.AnchorPoint = Vector2.new(1, 0)
	radarCard.Position = UDim2.new(1, -16, 0, 52)
	radarCard.Size = UDim2.fromOffset(216, 252)
	radarCard.BackgroundColor3 = COLOR_CARD_BG
	radarCard.BackgroundTransparency = 0.08
	radarCard.BorderSizePixel = 0
	radarCard.Parent = gui
	addCorner(radarCard, 2)
	addStroke(radarCard, COLOR_BRASS, 1, 0.7)

	local mapViewport = Instance.new("Frame")
	mapViewport.Name = "MapViewport"
	mapViewport.Position = UDim2.fromOffset(10, 10)
	mapViewport.Size = UDim2.fromOffset(196, 196)
	mapViewport.BackgroundColor3 = COLOR_VIEWPORT_BG
	mapViewport.BorderSizePixel = 0
	mapViewport.ClipsDescendants = true
	mapViewport.Parent = radarCard
	addCorner(mapViewport, 2)
	addStroke(mapViewport, UiTheme.Color.Seam, 1, 0.6)

	mapPivot = Instance.new("Frame")
	mapPivot.Name = "MapPivot"
	mapPivot.Position = UDim2.fromScale(0.5, 0.5)
	mapPivot.Size = UDim2.fromOffset(0, 0)
	mapPivot.BackgroundTransparency = 1
	mapPivot.ZIndex = 1
	mapPivot.Parent = mapViewport

	for _, spec in MAP_FOOTPRINTS do
		local rect = Instance.new("Frame")
		rect.Name = spec.name
		rect.AnchorPoint = Vector2.new(0.5, 0.5)
		rect.BorderSizePixel = 0
		rect.Parent = mapPivot

		local stroke: UIStroke? = nil
		if spec.kind == "building" then
			rect.ZIndex = 3
			rect.BackgroundColor3 = COLOR_BLDG_LOCKED
			addCorner(rect, 2)
			stroke = addStroke(rect, COLOR_BLDG_STROKE_OFF, 1, 0.25)
		elseif spec.kind == "stair" then
			rect.ZIndex = 2
			rect.BackgroundColor3 = COLOR_STAIR_LOCKED
		elseif spec.kind == "boat" then
			rect.ZIndex = 2
			rect.BackgroundColor3 = COLOR_BOAT_UNLOCKED
			addCorner(rect, 4)
			stroke = addStroke(rect, COLOR_BRASS, 1, 0.45)
		elseif spec.kind == "pier" then
			rect.ZIndex = 1
			rect.BackgroundColor3 = COLOR_PIER_LOCKED
		else
			rect.ZIndex = 1
			rect.BackgroundColor3 = COLOR_PAD_LOCKED
		end

		table.insert(staticRects, {
			spec = spec,
			frame = rect,
			stroke = stroke,
		})
	end

	local rangeRing = Instance.new("Frame")
	rangeRing.Name = "RangeRing"
	rangeRing.AnchorPoint = Vector2.new(0.5, 0.5)
	rangeRing.Position = UDim2.fromScale(0.5, 0.5)
	rangeRing.Size = UDim2.fromOffset(110, 110)
	rangeRing.BackgroundTransparency = 1
	rangeRing.ZIndex = 4
	rangeRing.Parent = mapViewport
	addCorner(rangeRing, 999)
	addStroke(rangeRing, COLOR_RING, 1, 0.65)

	blipLayer = Instance.new("Frame")
	blipLayer.Name = "BlipLayer"
	blipLayer.Position = UDim2.fromScale(0.5, 0.5)
	blipLayer.Size = UDim2.fromOffset(0, 0)
	blipLayer.BackgroundTransparency = 1
	blipLayer.ZIndex = 5
	blipLayer.Parent = mapViewport

	goalBlip = Instance.new("Frame")
	goalBlip.Name = "GoalBlip"
	goalBlip.AnchorPoint = Vector2.new(0.5, 0.5)
	goalBlip.Size = UDim2.fromOffset(12, 12)
	goalBlip.Rotation = 45
	goalBlip.BackgroundColor3 = COLOR_GOAL_GOLD
	goalBlip.BorderSizePixel = 0
	goalBlip.ZIndex = 10
	goalBlip.Visible = false
	goalBlip.Parent = blipLayer
	addStroke(goalBlip, COLOR_BADGE_BG, 2, 0)

	for _, card in CARDINALS do
		local tick = Instance.new("TextLabel")
		tick.Name = "Compass_" .. card.label
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Size = UDim2.fromOffset(16, 16)
		tick.BackgroundColor3 = COLOR_BADGE_BG
		tick.BackgroundTransparency = 0.25
		tick.FontFace = UiTheme.Font.Heavy
		tick.TextSize = 10
		tick.TextColor3 = card.color
		tick.Text = card.label
		tick.ZIndex = 8
		tick.Parent = mapViewport
		addCorner(tick, 999)
		table.insert(compassTicks, { label = tick, rad = card.rad })
	end

	local pointer = Instance.new("TextLabel")
	pointer.Name = "PlayerPointer"
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.Position = UDim2.fromScale(0.5, 0.5)
	pointer.Size = UDim2.fromOffset(16, 16)
	pointer.BackgroundTransparency = 1
	pointer.FontFace = UiTheme.Font.Heavy
	pointer.TextSize = 14
	pointer.TextColor3 = COLOR_TEXT
	pointer.TextStrokeTransparency = 0.25
	pointer.Text = "▲"
	pointer.ZIndex = 9
	pointer.Parent = mapViewport

	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.Position = UDim2.fromOffset(10, 212)
	footer.Size = UDim2.fromOffset(196, 30)
	footer.BackgroundTransparency = 1
	footer.Parent = radarCard

	zoneLabel = Instance.new("TextLabel")
	zoneLabel.Name = "ZoneLabel"
	zoneLabel.Position = UDim2.fromOffset(2, 0)
	zoneLabel.Size = UDim2.new(1, -66, 1, 0)
	zoneLabel.BackgroundTransparency = 1
	zoneLabel.FontFace = UiTheme.Font.Display
	zoneLabel.TextSize = 14
	zoneLabel.TextColor3 = COLOR_BRASS_BRIGHT
	zoneLabel.TextXAlignment = Enum.TextXAlignment.Left
	zoneLabel.TextTruncate = Enum.TextTruncate.AtEnd
	zoneLabel.Text = "Ferry Pier"
	zoneLabel.Parent = footer

	zoomButton = Instance.new("TextButton")
	zoomButton.Name = "ZoomButton"
	zoomButton.AnchorPoint = Vector2.new(1, 0.5)
	zoomButton.Position = UDim2.new(1, 0, 0.5, 0)
	zoomButton.Size = UDim2.fromOffset(60, 24)
	zoomButton.BackgroundColor3 = COLOR_FOOTER_BTN
	zoomButton.AutoButtonColor = true
	zoomButton.FontFace = UiTheme.Font.Strong
	zoomButton.TextSize = 11
	zoomButton.TextColor3 = COLOR_TEXT
	zoomButton.BorderSizePixel = 0
	zoomButton.Parent = footer
	addCorner(zoomButton, 2)
	addStroke(zoomButton, COLOR_FOOTER_STROKE, 1, 0.25)

	updateZoomUi()
end

local function bindGameState(gs: Instance)
	gameState = gs
	gs:GetAttributeChangedSignal("UnlockedZones"):Connect(function()
		local raw = gs:GetAttribute("UnlockedZones")
		if raw == "1" or raw == "" then
			table.clear(remoteUnlockedZones)
		end
		rebuildUnlockedZones()
	end)
	gs:GetAttributeChangedSignal("FoundKeys"):Connect(rebuildFoundKeys)
	rebuildUnlockedZones()
	rebuildFoundKeys()
end

local function isDoorVisible(door: Instance): boolean
	if not isValidWorldInstance(door) or door:GetAttribute("Opened") == true then
		return false
	end
	local fromZ = strAttr(door, "FromZone")
	local toZ = strAttr(door, "ToZone")
	return (fromZ ~= nil and unlockedZones[fromZ] == true) or (toZ ~= nil and unlockedZones[toZ] == true)
end

local function isUtilityVisible(widget: StaticBlipWidget, horizDist: number, escapeActive: boolean): (boolean, boolean)
	local inst = widget.inst
	if not isValidWorldInstance(inst) then
		return false, false
	end
	local kind = widget.kind
	if kind == Tags.PowerSwitch then
		return unlockedZones["3"] == true, true
	elseif kind == Tags.UpgradeStation then
		return unlockedZones["6"] == true, true
	elseif kind == Tags.ExfilPoint then
		return unlockedZones["2"] == true or escapeActive, true
	end

	local zone = getInstanceZone(inst)
	if zone ~= nil and unlockedZones[zone] ~= true then
		return false, false
	end
	if kind == Tags.WallBuy then
		return horizDist <= WALLBUY_RANGE_STUDS, false
	end
	return true, false
end

local function bindWorldContainers()
	local function watchFolder(folderName: string, targetSet: { [Instance]: boolean })
		local function attach(folder: Instance)
			folder.ChildAdded:Connect(function(child)
				targetSet[child] = true
			end)
			folder.ChildRemoved:Connect(function(child)
				targetSet[child] = nil
			end)
			for _, child in folder:GetChildren() do
				targetSet[child] = true
			end
		end

		local existing = workspace:FindFirstChild(folderName)
		if existing then
			attach(existing)
		end
		workspace.ChildAdded:Connect(function(child)
			if child.Name == folderName then
				attach(child)
			end
		end)
	end

	watchFolder("Zombies", zombieEntitySet)
	watchFolder("Enemies", zombieEntitySet)
	watchFolder("Drops", dropEntitySet)
	watchFolder("ActiveDrops", dropEntitySet)

	CollectionService:GetInstanceAddedSignal(Tags.Zombie):Connect(function(inst)
		if isValidWorldInstance(inst) then
			zombieEntitySet[inst] = true
		end
	end)
	CollectionService:GetInstanceRemovedSignal(Tags.Zombie):Connect(function(inst)
		zombieEntitySet[inst] = nil
	end)
	for _, inst in CollectionService:GetTagged(Tags.Zombie) do
		if isValidWorldInstance(inst) then
			zombieEntitySet[inst] = true
		end
	end

	CollectionService:GetInstanceAddedSignal(Tags.PowerUp):Connect(function(inst)
		if isValidWorldInstance(inst) then
			dropEntitySet[inst] = true
		end
	end)
	CollectionService:GetInstanceRemovedSignal(Tags.PowerUp):Connect(function(inst)
		dropEntitySet[inst] = nil
	end)
	for _, inst in CollectionService:GetTagged(Tags.PowerUp) do
		if isValidWorldInstance(inst) then
			dropEntitySet[inst] = true
		end
	end
end

local function stepRadar()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local playerPos = camera.CFrame.Position
	local character = localPlayer.Character
	if character then
		local pos = getWorldPos(character)
		if pos then
			playerPos = pos
		end
	end

	local look = camera.CFrame.LookVector
	local headingRad = lastHeadingRad
	if look.X * look.X + look.Z * look.Z > 1e-6 then
		headingRad = math.atan2(look.X, -look.Z)
		lastHeadingRad = headingRad
	end

	local viewRadiusStuds = if isOverview then VIEW_RADIUS_OVERVIEW else VIEW_RADIUS_NORMAL
	local scale = RADAR_RADIUS_PX / viewRadiusStuds
	local px, pz = playerPos.X, playerPos.Z
	local cosA = math.cos(-headingRad)
	local sinA = math.sin(-headingRad)
	local nowClock = os.clock()

	mapPivot.Rotation = -math.deg(headingRad)
	for _, item in staticRects do
		local spec = item.spec
		local isUnlocked = unlockedZones[spec.zone] == true
		item.frame.Position = UDim2.fromOffset((spec.wx - px) * scale, (spec.wz - pz) * scale)
		item.frame.Size = UDim2.fromOffset(math.max(2, spec.ww * scale), math.max(2, spec.wd * scale))

		if spec.kind == "building" then
			item.frame.BackgroundColor3 = if isUnlocked then COLOR_BLDG_UNLOCKED else COLOR_BLDG_LOCKED
			if item.stroke then
				item.stroke.Color = if isUnlocked then COLOR_BLDG_STROKE_ON else COLOR_BLDG_STROKE_OFF
			end
		elseif spec.kind == "stair" then
			item.frame.BackgroundColor3 = if isUnlocked then COLOR_STAIR_UNLOCKED else COLOR_STAIR_LOCKED
		elseif spec.kind == "pier" then
			item.frame.BackgroundColor3 = if isUnlocked then COLOR_PIER_UNLOCKED else COLOR_PIER_LOCKED
		elseif spec.kind == "pad" then
			item.frame.BackgroundColor3 = if isUnlocked then COLOR_PAD_UNLOCKED else COLOR_PAD_LOCKED
		end
	end

	for _, tick in compassTicks do
		local angle = tick.rad - headingRad
		local cx = math.sin(angle) * COMPASS_RADIUS_PX
		local cy = -math.cos(angle) * COMPASS_RADIUS_PX
		tick.label.Position = UDim2.new(0.5, cx, 0.5, cy)
	end

	local currentZone = getCurrentZoneName(playerPos)
	if currentZone ~= lastZoneText then
		lastZoneText = currentZone
		zoneLabel.Text = (string.gsub(string.lower(currentZone), "(%a)([%w']*)", function(a: string, b: string): string
			return string.upper(a) .. b
		end))
	end

	local hinting = GuideController.isHintActive()
	local nextGoal = if hinting and gameState then strAttr(gameState, "NextZoneGoal") else nil
	local pulseT = (nowClock * 1.6) % 1
	local goalSizeBoost = math.floor(0.5 + (0.5 + 0.5 * math.sin(nowClock * 5.2)) * 4.5)

	local function applyGoalStyle(
		widget: StaticBlipWidget,
		isGoal: boolean,
		defaultColor: Color3,
		defaultThickness: number
	)
		if isGoal then
			local sizePx = widget.baseSizePx + goalSizeBoost
			widget.container.Size = UDim2.fromOffset(sizePx, sizePx)
			widget.container.ZIndex = 8
			widget.label.ZIndex = 9
			if widget.stroke then
				widget.stroke.Color = COLOR_GOAL_GOLD
				widget.stroke.Thickness = 2
				widget.stroke.Transparency = 0
			end
			if widget.ring and widget.ringStroke then
				widget.ring.Visible = true
				local ringSize = sizePx + 2 + pulseT * 14
				widget.ring.Size = UDim2.fromOffset(ringSize, ringSize)
				widget.ringStroke.Color = COLOR_GOAL_GOLD
				widget.ringStroke.Transparency = 0.05 + pulseT * 0.9
			end
		else
			widget.container.Size = UDim2.fromOffset(widget.baseSizePx, widget.baseSizePx)
			widget.container.ZIndex = widget.baseZIndex
			widget.label.ZIndex = widget.baseZIndex + 1
			if widget.stroke then
				widget.stroke.Color = defaultColor
				widget.stroke.Thickness = defaultThickness
				widget.stroke.Transparency = if widget.isSonar then 1 else 0.1
			end
			if widget.isSonar then
				if widget.ring and widget.ringStroke then
					widget.ring.Visible = true
					local ringSize = 10 + pulseT * 14
					widget.ring.Size = UDim2.fromOffset(ringSize, ringSize)
					widget.ringStroke.Color = defaultColor
					widget.ringStroke.Transparency = 0.15 + pulseT * 0.85
				end
			elseif widget.ring then
				widget.ring.Visible = false
			end
		end
	end

	for door, widget in trackedDoors do
		if not isDoorVisible(door) then
			widget.container.Visible = false
			continue
		end
		local pos = getWorldPos(door)
		if not pos then
			widget.container.Visible = false
			continue
		end
		local rx, ry = rotatePoint(pos.X, pos.Z, px, pz, scale, cosA, sinA)
		local visible, bx, by = placeBlip(rx, ry, true)
		widget.container.Visible = visible
		if visible then
			widget.container.Position = UDim2.fromOffset(bx, by)
			local isGoal = nextGoal ~= nil and strAttr(door, "ToZone") == nextGoal
			applyGoalStyle(widget, isGoal, widget.baseColor, 1.25)
		end
	end

	local goalPosition = if hinting and gameState then gameState:GetAttribute("HintTargetPos") else nil
	if typeof(goalPosition) == "Vector3" and goalPosition ~= Vector3.zero then
		local gx, gy = rotatePoint(goalPosition.X, goalPosition.Z, px, pz, scale, cosA, sinA)
		local _, bx, by = placeBlip(gx, gy, true)
		local size = 11 + 4 * (0.5 + 0.5 * math.sin(nowClock * 6))
		goalBlip.Size = UDim2.fromOffset(size, size)
		goalBlip.Position = UDim2.fromOffset(bx, by)
		goalBlip.Visible = true
	else
		goalBlip.Visible = false
	end

	local powerOn = gameState ~= nil and gameState:GetAttribute("PowerOn") == true
	local escapeActive = gameState ~= nil
		and (gameState:GetAttribute("ExfilAvailable") == true or gameState:GetAttribute("Phase") == "Exfil")

	for inst, widget in trackedUtilities do
		local pos = getWorldPos(inst)
		if not pos then
			widget.container.Visible = false
			continue
		end
		local dx = pos.X - px
		local dz = pos.Z - pz
		local horizDist = math.sqrt(dx * dx + dz * dz)
		local show, clampToRim = isUtilityVisible(widget, horizDist, escapeActive)
		if not show then
			widget.container.Visible = false
			continue
		end

		local defaultColor = widget.baseColor
		if widget.kind == Tags.PowerSwitch then
			defaultColor = if powerOn then COLOR_POWER_CYAN else COLOR_POWER_GOLD
			widget.label.TextColor3 = defaultColor
		elseif widget.kind == Tags.UpgradeStation then
			local pulse = 0.5 + 0.5 * math.sin(nowClock * 3.5)
			widget.label.TextColor3 = COLOR_UPGRADE_VIOLET:Lerp(COLOR_UPGRADE_CYAN, pulse)
			defaultColor = COLOR_UPGRADE_CYAN
		end

		local rx, ry = rotatePoint(pos.X, pos.Z, px, pz, scale, cosA, sinA)
		local visible, bx, by = placeBlip(rx, ry, clampToRim)
		widget.container.Visible = visible
		if visible then
			widget.container.Position = UDim2.fromOffset(bx, by)
			local isGoal = ((nextGoal == "Power" or nextGoal == "3") and widget.kind == Tags.PowerSwitch)
				or (nextGoal == "Exfil" and widget.kind == Tags.ExfilPoint)
			applyGoalStyle(widget, isGoal, defaultColor, 1.25)
		end
	end

	local chestAlpha = 0.5 + 0.5 * math.sin(nowClock * 5)
	for inst, widget in trackedObjectives do
		if not isPickableActive(inst) then
			widget.container.Visible = false
			continue
		end
		local pos = getWorldPos(inst)
		if not pos then
			widget.container.Visible = false
			continue
		end
		local zone = getInstanceZone(inst)
		if zone ~= nil and unlockedZones[zone] ~= true then
			widget.container.Visible = false
			continue
		end

		local dx = pos.X - px
		local dz = pos.Z - pz
		local inSonar = dx * dx + dz * dz <= SONAR_RANGE_STUDS * SONAR_RANGE_STUDS

		local isGoal = false
		local clampToRim = false
		local textColor = widget.baseColor
		local textTransparency = 0
		local defaultThickness = 1.25

		if widget.kind == TAG_OBJECTIVE_KEY then
			local keyId = strAttr(inst, "KeyId")
			if keyId and foundKeys[keyId] == true then
				widget.container.Visible = false
				continue
			end
			isGoal = nextGoal ~= nil and keyId ~= nil and nextGoal == keyId
			clampToRim = isGoal
			if not isGoal and not inSonar then
				widget.container.Visible = false
				continue
			end
			textColor = COLOR_GOAL_GOLD
		elseif widget.kind == Tags.LampFuse then
			if escapeActive or nextGoal == "Exfil" then
				widget.container.Visible = false
				continue
			end
			local isStage6 = nextGoal == "6" and unlockedZones["6"] == true
			isGoal = isStage6
			clampToRim = isStage6
			if not isStage6 and not inSonar then
				widget.container.Visible = false
				continue
			end
			textColor = if isStage6 then COLOR_GOAL_GOLD else COLOR_SONAR_CYAN
			textTransparency = if isStage6 then 0 else 0.2 * (1 - chestAlpha)
			defaultThickness = 1.5
		else
			widget.container.Visible = false
			continue
		end

		local rx, ry = rotatePoint(pos.X, pos.Z, px, pz, scale, cosA, sinA)
		local visible, bx, by = placeBlip(rx, ry, clampToRim)
		widget.container.Visible = visible
		if visible then
			widget.container.Position = UDim2.fromOffset(bx, by)
			widget.label.TextColor3 = textColor
			widget.label.TextTransparency = textTransparency
			applyGoalStyle(widget, isGoal, widget.baseColor, defaultThickness)
		end
	end

	for inst, widget in trackedSonar do
		if not isValidWorldInstance(inst) then
			widget.container.Visible = false
			continue
		end
		if widget.kind == Tags.LootChest and inst:GetAttribute("Opened") == true then
			widget.container.Visible = false
			continue
		end
		local pos = getWorldPos(inst)
		if not pos then
			widget.container.Visible = false
			continue
		end
		local dx = pos.X - px
		local dz = pos.Z - pz
		local isGoal = nextGoal == "6"
			and ((widget.kind == Tags.FuseSocket and inst:GetAttribute("Filled") ~= true) or widget.kind == Tags.LampSwitch)
		local guideLampInZone6 = widget.kind == Tags.LampSwitch and nextGoal == "6" and unlockedZones["6"] == true
		if not guideLampInZone6 and dx * dx + dz * dz > SONAR_RANGE_STUDS * SONAR_RANGE_STUDS then
			widget.container.Visible = false
			continue
		end

		local rx, ry = rotatePoint(pos.X, pos.Z, px, pz, scale, cosA, sinA)
		local visible, bx, by = placeBlip(rx, ry, guideLampInZone6)
		widget.container.Visible = visible
		if visible then
			widget.container.Position = UDim2.fromOffset(bx, by)
			widget.label.TextTransparency = if isGoal then 0 else 0.25 * (1 - chestAlpha)
			widget.label.TextColor3 = if isGoal then COLOR_GOAL_GOLD else widget.baseColor
			applyGoalStyle(widget, isGoal, widget.baseColor, 1.5)
		end
	end

	local zombieCount = 0
	local bossCount = 0
	local bossPulse = (nowClock * 2.2) % 1
	for zombie in zombieEntitySet do
		if not isValidWorldInstance(zombie) then
			continue
		end
		local hum = zombie:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health <= 0 then
			continue
		end
		local pos = getWorldPos(zombie)
		if not pos then
			continue
		end

		local zType = strAttr(zombie, "ZombieType") or zombie.Name
		local isBoss = BOSS_TYPES[zType] == true or zombie:GetAttribute("IsBoss") == true
		local rx, ry = rotatePoint(pos.X, pos.Z, px, pz, scale, cosA, sinA)

		if isBoss then
			local visible, bx, by = placeBlip(rx, ry, true)
			if visible then
				bossCount += 1
				local w = ensureBossWidget(bossCount)
				w.container.Visible = true
				w.container.Position = UDim2.fromOffset(bx, by)
				local ringSize = 13 + bossPulse * 11
				w.ring.Size = UDim2.fromOffset(ringSize, ringSize)
				w.ringStroke.Transparency = 0.1 + bossPulse * 0.85
			end
		else
			local visible, bx, by = placeBlip(rx, ry, false)
			if visible then
				zombieCount += 1
				local w = ensureZombieDot(zombieCount)
				w.frame.Visible = true
				w.frame.Position = UDim2.fromOffset(bx, by)
			end
		end
	end
	for i = zombieCount + 1, #zombieDotPool do
		zombieDotPool[i].frame.Visible = false
	end
	for i = bossCount + 1, #bossPool do
		bossPool[i].container.Visible = false
	end

	local dropCount = 0
	for drop in dropEntitySet do
		if not isValidWorldInstance(drop) then
			continue
		end
		local pos = getWorldPos(drop)
		if not pos then
			continue
		end
		local rx, ry = rotatePoint(pos.X, pos.Z, px, pz, scale, cosA, sinA)
		local visible, bx, by = placeBlip(rx, ry, false)
		if visible then
			dropCount += 1
			local w = ensureDropWidget(dropCount)
			local dropType = strAttr(drop, "DropType")
			local dropInfo = if dropType then PowerUps.Types[dropType] else nil
			local color = if dropInfo
				then dropInfo.Color
				elseif drop:IsA("BasePart") then drop.Color
				else COLOR_SONAR_GOLD
			w.frame.BackgroundColor3 = color
			w.frame.Visible = true
			w.frame.Position = UDim2.fromOffset(bx, by)
		end
	end
	for i = dropCount + 1, #dropPool do
		dropPool[i].frame.Visible = false
	end

	local otherCount = 0
	local downedPulse = 0.5 + 0.5 * math.sin(nowClock * 7)
	for _, other in Players:GetPlayers() do
		if other == localPlayer then
			continue
		end
		local char = other.Character
		if not char then
			continue
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health <= 0 then
			continue
		end
		local pos = getWorldPos(char)
		if not pos then
			continue
		end

		local downed = other:GetAttribute("Downed") == true
		local rx, ry = rotatePoint(pos.X, pos.Z, px, pz, scale, cosA, sinA)
		local visible, bx, by = placeBlip(rx, ry, downed)
		if visible then
			otherCount += 1
			local w = ensurePlayerWidget(otherCount)
			w.container.Visible = true
			w.container.Position = UDim2.fromOffset(bx, by)
			if downed then
				w.dot.Visible = false
				w.cross.Visible = true
				w.cross.TextTransparency = 0.45 * (1 - downedPulse)
			else
				w.dot.Visible = true
				w.cross.Visible = false
			end
		end
	end
	for i = otherCount + 1, #playerPool do
		playerPool[i].container.Visible = false
	end
end

function MinimapController.init()
	buildUi()
end

function MinimapController.start()
	task.spawn(function()
		for i = 0, 20 do
			pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
			end)
			if i < 20 then
				task.wait(0.5)
			end
		end
	end)

	local existingGs = ReplicatedStorage:FindFirstChild("GameState") or ReplicatedStorage:WaitForChild("GameState", 10)
	if existingGs then
		bindGameState(existingGs)
	else
		ReplicatedStorage.ChildAdded:Connect(function(child)
			if child.Name == "GameState" and not gameState then
				bindGameState(child)
			end
		end)
	end

	local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
	local zoneUnlockedRemote = if remotesFolder then remotesFolder:FindFirstChild("ZoneUnlocked") else nil
	if zoneUnlockedRemote and zoneUnlockedRemote:IsA("RemoteEvent") then
		zoneUnlockedRemote.OnClientEvent:Connect(function(zoneId: unknown)
			if typeof(zoneId) == "string" and zoneId ~= "" then
				remoteUnlockedZones[zoneId] = true
				rebuildUnlockedZones()
			end
		end)
	end

	CollectionService:GetInstanceAddedSignal(Tags.Door):Connect(bindDoorInstance)
	CollectionService:GetInstanceRemovedSignal(Tags.Door):Connect(unbindDoorInstance)
	for _, door in CollectionService:GetTagged(Tags.Door) do
		bindDoorInstance(door)
	end

	for _, tag in {
		Tags.PowerSwitch,
		Tags.UpgradeStation,
		Tags.ExfilPoint,
		Tags.PerkMachine,
		Tags.MysteryBox,
		Tags.AmmoCache,
		Tags.WallBuy,
	} do
		bindTrackedTag(tag, trackedUtilities, createUtilityWidget)
	end

	for _, tag in {
		TAG_OBJECTIVE_KEY,
		Tags.LampFuse,
	} do
		bindTrackedTag(tag, trackedObjectives, createObjectiveWidget)
	end

	for _, tag in {
		Tags.LootChest,
		Tags.Keypad,
		Tags.WeaponBench,
		Tags.FuseSocket,
		Tags.LampSwitch,
	} do
		bindTrackedTag(tag, trackedSonar, createSonarWidget)
	end

	bindWorldContainers()

	zoomButton.Activated:Connect(toggleZoom)
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.M then
			toggleZoom()
		end
	end)

	local sinceRedraw = 0
	RunService.RenderStepped:Connect(function(dt: number)
		sinceRedraw += dt
		if sinceRedraw >= REDRAW_INTERVAL then
			sinceRedraw = 0
			stepRadar()
		end
	end)
end

return MinimapController
