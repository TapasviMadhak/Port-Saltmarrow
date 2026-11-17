--!strict
-- Dark Harbour player HUD and end-of-match GameOver scoreboard.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Exfil = require(Shared.Config.Exfil)
local Net = require(Shared.Net)
local Perks = require(Shared.Config.Perks)
local PlayerConfig = require(Shared.Config.PlayerConfig)
local Types = require(Shared.Types)
local UiTheme = require(Shared.UiTheme)
local WeaponController = require(script.Parent.WeaponController)

local localPlayer = assert(Players.LocalPlayer, "HudController requires LocalPlayer")
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local PERK_ORDER = { "Ironhide", "QuickHands", "RapidFire", "Marathon", "SecondWind", "PackMule" }

local C = UiTheme.Color
local COLOR_BG = C.Tar
local COLOR_BG_ALT = C.TarLight
local COLOR_BG_HI = C.TarLight:Lerp(C.Signal, 0.12) -- your own row / selected slot
local COLOR_STROKE = C.Seam
local COLOR_TEXT = C.Sailcloth
local COLOR_MUTED = C.Driftwood
local COLOR_TEAL = C.SeaGlass
local COLOR_BRASS = C.Signal
local COLOR_CRIMSON = C.Flag
local COLOR_EMERALD = C.SeaGlass
local COLOR_AMBER = C.Ochre

local FONT_DISPLAY = UiTheme.Font.Display
local FONT_HEAVY = UiTheme.Font.Heavy
local FONT_STRONG = UiTheme.Font.Strong
local FONT_BODY = UiTheme.Font.Body

local TOP_Y = 84 -- clear of Roblox's own top-bar buttons

local PHASE_LABELS: { [string]: string } = {
	Lobby = "Before sailing",
	Waiting = "Waiting for the crew",
	Intermission = "Calm water",
	Round = "Incoming tide",
	Exfil = "Evacuating",
	Victory = "Escaped",
	GameOver = "Lost at sea",
}

local HudController = {}

local gameState: Instance
local gui: ScreenGui

-- Vignette edges
local vignetteEdges: { { frame: Frame, gradient: UIGradient } } = {}
local vignetteFlashAlpha = 0
local vignetteFlashColor = COLOR_CRIMSON

-- Wave / compact checklist panel
type ChecklistRow = {
	frame: Frame,
	box: Frame,
	boxStroke: UIStroke,
	glyph: TextLabel,
	label: TextLabel,
}
local wavePanel: Frame
local waveLabel: TextLabel
local phaseLabel: TextLabel
local hostilesLabel: TextLabel
local powerPill: TextLabel
local exfilPill: TextLabel
local checklistFrame: Frame
local checklistHeaderLabel: TextLabel
local hintKeyPill: TextButton
local hintPillStroke: UIStroke
local collapseKeyPill: TextButton
local checklistRowsContainer: Frame
local checklistRows: { ChecklistRow } = {}
local checklistCollapsed = false

-- Top-center Exfil banner
local exfilBanner: Frame
local exfilBannerStroke: UIStroke
local exfilTimerLabel: TextLabel
local exfilBossFill: Frame
local exfilBossText: TextLabel
local exfilZoneLabel: TextLabel

-- On-demand [H] Scout Hint & 3D directional arrow
local HINT_COOLDOWN = 20
local HINT_DURATION = 4.5
local hintCooldownUntil = 0
local hintActiveUntil = 0
local hintZombieMode = false
local scoutArrowModel: Model? = nil
local scoutArrowParts: { BasePart } = {}
local scoutArrowBillboard: BillboardGui? = nil
local scoutArrowDistLabel: TextLabel? = nil

-- Co-op squad panel
type SquadRow = {
	frame: Frame,
	stroke: UIStroke,
	nameLabel: TextLabel,
	killsLabel: TextLabel,
	creditsLabel: TextLabel,
	healthTrack: Frame,
	healthFill: Frame,
	downedBadge: TextLabel,
}
local squadPanel: Frame
local teamPoolLabel: TextLabel
local squadRowsContainer: Frame
local squadRows: { [Player]: SquadRow } = {}
local lastSquadRefresh = 0

-- Notify toast
local toastFrame: Frame
local toastStroke: UIStroke
local toastLabel: TextLabel
local toastToken = 0

-- Bottom-left status
local creditsLabel: TextLabel
local deltaLabel: TextLabel
local deltaToken = 0
local lastCredits: number? = nil
local healthTitleLabel: TextLabel
local healthValueLabel: TextLabel
local healthFill: Frame
local perksRow: Frame
local suppliesLabel: TextLabel
local perkBadges: { [string]: Frame } = {}

-- Bottom-right weapon panel
local weaponNameLabel: TextLabel
local temperedBadge: TextLabel
local ammoMagLabel: TextLabel
local ammoReserveLabel: TextLabel
local reloadBg: Frame
local reloadFill: Frame
local slotsRow: Frame
local slotLabels: { Frame } = {}
local reloadStartTime = 0
local lastReloadingUntil = 0

-- Powerup pills
local powerupRow: Frame
local instaKillPill: Frame
local instaKillLabel: TextLabel
local doublePointsPill: Frame
local doublePointsLabel: TextLabel

-- GameOver modal
local gameOverOverlay: Frame
local gameOverTitle: TextLabel
local gameOverSubtitle: TextLabel
local gameOverList: Frame
local gameOverRows: { Frame } = {}

-- Tracked humanoid
local currentHumanoid: Humanoid? = nil

local function numAttr(inst: Instance, name: string, fallback: number): number
	local value = inst:GetAttribute(name)
	return if typeof(value) == "number" then value else fallback
end

local function strAttr(inst: Instance, name: string, fallback: string): string
	local value = inst:GetAttribute(name)
	return if typeof(value) == "string" then value else fallback
end

local function boolAttr(inst: Instance, name: string): boolean
	return inst:GetAttribute(name) == true
end

local function vec3Attr(inst: Instance, name: string, fallback: Vector3): Vector3
	local value = inst:GetAttribute(name)
	return if typeof(value) == "Vector3" then value else fallback
end

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, math.min(radius, 2)) -- planks, not pills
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

local function makePanel(name: string, anchor: Vector2, pos: UDim2, size: UDim2, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = anchor
	frame.Position = pos
	frame.Size = size
	frame.BackgroundColor3 = COLOR_BG
	frame.BackgroundTransparency = 0.12
	frame.BorderSizePixel = 0
	frame.Parent = parent
	addCorner(frame, 2)
	addStroke(frame, COLOR_STROKE, 1, 0.7)
	return frame
end

local function makeLabel(
	name: string,
	pos: UDim2,
	size: UDim2,
	font: Font,
	textSize: number,
	color: Color3,
	alignX: Enum.TextXAlignment,
	parent: Instance
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = pos
	label.Size = size
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextSize = if font == FONT_DISPLAY then textSize else textSize + 2 -- Source Sans runs small next to Gotham
	label.TextColor3 = color
	label.TextXAlignment = alignX
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Text = ""
	label.Parent = parent
	return label
end

local function buildVignette()
	local specs = {
		{ name = "VigTop", pos = UDim2.fromScale(0, 0), size = UDim2.new(1, 0, 0, 96), rot = 90 },
		{ name = "VigBottom", pos = UDim2.new(0, 0, 1, -96), size = UDim2.new(1, 0, 0, 96), rot = 270 },
		{ name = "VigLeft", pos = UDim2.fromScale(0, 0), size = UDim2.new(0, 96, 1, 0), rot = 0 },
		{ name = "VigRight", pos = UDim2.new(1, -96, 0, 0), size = UDim2.new(0, 96, 1, 0), rot = 180 },
	}
	for _, spec in specs do
		local frame = Instance.new("Frame")
		frame.Name = spec.name
		frame.Position = spec.pos
		frame.Size = spec.size
		frame.BackgroundColor3 = COLOR_CRIMSON
		frame.BackgroundTransparency = 0
		frame.BorderSizePixel = 0
		frame.ZIndex = 1
		frame.Visible = false
		frame.Parent = gui

		local grad = Instance.new("UIGradient")
		grad.Rotation = spec.rot
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		grad.Parent = frame
		table.insert(vignetteEdges, { frame = frame, gradient = grad })
	end
end

local triggerScoutHint: () -> ()
local toggleChecklistCollapse: () -> ()

local function buildTopLeftPanel()
	table.clear(checklistRows)
	local panel = makePanel("WavePanel", Vector2.new(0, 0), UDim2.fromOffset(20, TOP_Y), UDim2.fromOffset(262, 72), gui)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	wavePanel = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = panel

	local topRow = Instance.new("Frame")
	topRow.Name = "TopRow"
	topRow.Size = UDim2.new(1, 0, 0, 28)
	topRow.BackgroundTransparency = 1
	topRow.LayoutOrder = 1
	topRow.Parent = panel

	waveLabel = makeLabel(
		"WaveLabel",
		UDim2.fromOffset(0, 0),
		UDim2.new(0.46, 0, 1, 0),
		FONT_DISPLAY,
		21,
		COLOR_BRASS,
		Enum.TextXAlignment.Left,
		topRow
	)

	phaseLabel = makeLabel(
		"PhaseLabel",
		UDim2.fromScale(0.46, 0),
		UDim2.new(0.54, 0, 1, 0),
		FONT_STRONG,
		11,
		COLOR_TEAL,
		Enum.TextXAlignment.Right,
		topRow
	)

	local midRow = Instance.new("Frame")
	midRow.Name = "MidRow"
	midRow.Size = UDim2.new(1, 0, 0, 18)
	midRow.BackgroundTransparency = 1
	midRow.LayoutOrder = 2
	midRow.Parent = panel

	hostilesLabel = makeLabel(
		"HostilesLabel",
		UDim2.fromOffset(0, 0),
		UDim2.new(0.46, 0, 1, 0),
		FONT_BODY,
		12,
		COLOR_TEXT,
		Enum.TextXAlignment.Left,
		midRow
	)

	local statusRow = Instance.new("Frame")
	statusRow.Name = "StatusRow"
	statusRow.Position = UDim2.fromScale(0.46, 0)
	statusRow.Size = UDim2.new(0.54, 0, 1, 0)
	statusRow.BackgroundTransparency = 1
	statusRow.Parent = midRow

	local statusLayout = Instance.new("UIListLayout")
	statusLayout.FillDirection = Enum.FillDirection.Horizontal
	statusLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	statusLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	statusLayout.Padding = UDim.new(0, 4)
	statusLayout.Parent = statusRow

	powerPill = Instance.new("TextLabel")
	powerPill.Name = "PowerPill"
	powerPill.Size = UDim2.fromOffset(68, 16)
	powerPill.BackgroundColor3 = COLOR_BG_ALT
	powerPill.BackgroundTransparency = 0.1
	powerPill.FontFace = FONT_STRONG
	powerPill.TextSize = 10
	powerPill.TextColor3 = COLOR_MUTED
	powerPill.Text = "Power off"
	powerPill.Parent = statusRow
	addCorner(powerPill, 4)

	exfilPill = Instance.new("TextLabel")
	exfilPill.Name = "ExfilPill"
	exfilPill.Size = UDim2.fromOffset(48, 16)
	exfilPill.BackgroundColor3 = COLOR_BG_ALT
	exfilPill.BackgroundTransparency = 0.1
	exfilPill.FontFace = FONT_STRONG
	exfilPill.TextSize = 10
	exfilPill.TextColor3 = COLOR_EMERALD
	exfilPill.Text = "Exfil open"
	exfilPill.Visible = false
	exfilPill.Parent = statusRow
	addCorner(exfilPill, 4)

	checklistFrame = Instance.new("Frame")
	checklistFrame.Name = "ChecklistFrame"
	checklistFrame.Size = UDim2.new(1, 0, 0, 22)
	checklistFrame.AutomaticSize = Enum.AutomaticSize.Y
	checklistFrame.BackgroundColor3 = COLOR_BG_ALT
	checklistFrame.BackgroundTransparency = 0.2
	checklistFrame.LayoutOrder = 3
	checklistFrame.Parent = panel
	addCorner(checklistFrame, 5)
	addStroke(checklistFrame, COLOR_STROKE, 1, 0.35)

	local cPad = Instance.new("UIPadding")
	cPad.PaddingTop = UDim.new(0, 5)
	cPad.PaddingBottom = UDim.new(0, 5)
	cPad.PaddingLeft = UDim.new(0, 7)
	cPad.PaddingRight = UDim.new(0, 7)
	cPad.Parent = checklistFrame

	local cLayout = Instance.new("UIListLayout")
	cLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cLayout.Padding = UDim.new(0, 3)
	cLayout.Parent = checklistFrame

	local headerRow = Instance.new("Frame")
	headerRow.Name = "HeaderRow"
	headerRow.Size = UDim2.new(1, 0, 0, 18)
	headerRow.BackgroundTransparency = 1
	headerRow.LayoutOrder = 1
	headerRow.Parent = checklistFrame

	checklistHeaderLabel = makeLabel(
		"ChecklistHeader",
		UDim2.fromOffset(0, 0),
		UDim2.new(1, -86, 1, 0),
		FONT_DISPLAY,
		13,
		COLOR_BRASS,
		Enum.TextXAlignment.Left,
		headerRow
	)
	checklistHeaderLabel.TextTruncate = Enum.TextTruncate.AtEnd
	checklistHeaderLabel.RichText = true
	checklistHeaderLabel.Text = "Ferry Pier"

	local keyControls = Instance.new("Frame")
	keyControls.Name = "KeyControls"
	keyControls.Position = UDim2.new(1, -84, 0, 0)
	keyControls.Size = UDim2.fromOffset(84, 18)
	keyControls.BackgroundTransparency = 1
	keyControls.Parent = headerRow

	local keyLayout = Instance.new("UIListLayout")
	keyLayout.FillDirection = Enum.FillDirection.Horizontal
	keyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	keyLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	keyLayout.Padding = UDim.new(0, 4)
	keyLayout.Parent = keyControls

	hintKeyPill = Instance.new("TextButton")
	hintKeyPill.Name = "HintPill"
	hintKeyPill.Size = UDim2.fromOffset(52, 16)
	hintKeyPill.BackgroundColor3 = COLOR_BG
	hintKeyPill.BackgroundTransparency = 0.1
	hintKeyPill.FontFace = FONT_STRONG
	hintKeyPill.TextSize = 9
	hintKeyPill.TextColor3 = COLOR_TEAL
	hintKeyPill.Text = "Hint  H"
	hintKeyPill.AutoButtonColor = true
	hintKeyPill.LayoutOrder = 1
	hintKeyPill.Parent = keyControls
	addCorner(hintKeyPill, 3)
	hintPillStroke = addStroke(hintKeyPill, COLOR_TEAL, 1, 0.4)
	hintKeyPill.Activated:Connect(function()
		triggerScoutHint()
	end)

	collapseKeyPill = Instance.new("TextButton")
	collapseKeyPill.Name = "CollapsePill"
	collapseKeyPill.Size = UDim2.fromOffset(24, 16)
	collapseKeyPill.BackgroundColor3 = COLOR_BG
	collapseKeyPill.BackgroundTransparency = 0.1
	collapseKeyPill.FontFace = FONT_STRONG
	collapseKeyPill.TextSize = 9
	collapseKeyPill.TextColor3 = COLOR_MUTED
	collapseKeyPill.Text = "J"
	collapseKeyPill.AutoButtonColor = true
	collapseKeyPill.LayoutOrder = 2
	collapseKeyPill.Parent = keyControls
	addCorner(collapseKeyPill, 3)
	addStroke(collapseKeyPill, COLOR_STROKE, 1, 0.4)
	collapseKeyPill.Activated:Connect(function()
		toggleChecklistCollapse()
	end)

	checklistRowsContainer = Instance.new("Frame")
	checklistRowsContainer.Name = "Rows"
	checklistRowsContainer.Size = UDim2.new(1, 0, 0, 0)
	checklistRowsContainer.AutomaticSize = Enum.AutomaticSize.Y
	checklistRowsContainer.BackgroundTransparency = 1
	checklistRowsContainer.LayoutOrder = 2
	checklistRowsContainer.Parent = checklistFrame

	local rowsLayout = Instance.new("UIListLayout")
	rowsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowsLayout.Padding = UDim.new(0, 3)
	rowsLayout.Parent = checklistRowsContainer

	for i = 1, 7 do
		local rowFrame = Instance.new("Frame")
		rowFrame.Name = "CheckRow_" .. i
		rowFrame.Size = UDim2.new(1, 0, 0, 16)
		rowFrame.AutomaticSize = Enum.AutomaticSize.Y
		rowFrame.BackgroundTransparency = 1
		rowFrame.LayoutOrder = i
		rowFrame.Visible = false
		rowFrame.Parent = checklistRowsContainer

		local box = Instance.new("Frame")
		box.Name = "Box"
		box.Position = UDim2.fromOffset(0, 2)
		box.Size = UDim2.fromOffset(12, 12)
		box.BackgroundColor3 = COLOR_BG
		box.BorderSizePixel = 0
		box.Parent = rowFrame
		addCorner(box, 3)
		local boxStroke = addStroke(box, COLOR_STROKE, 1, 0.2)

		local glyph = Instance.new("TextLabel")
		glyph.Name = "Glyph"
		glyph.Size = UDim2.fromScale(1, 1)
		glyph.BackgroundTransparency = 1
		glyph.FontFace = FONT_HEAVY
		glyph.TextSize = 9
		glyph.TextColor3 = COLOR_TEXT
		glyph.Text = ""
		glyph.Parent = box

		local label = makeLabel(
			"Text",
			UDim2.fromOffset(18, 0),
			UDim2.new(1, -18, 0, 16),
			FONT_BODY,
			11,
			COLOR_MUTED,
			Enum.TextXAlignment.Left,
			rowFrame
		)
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.TextWrapped = true

		table.insert(checklistRows, {
			frame = rowFrame,
			box = box,
			boxStroke = boxStroke,
			glyph = glyph,
			label = label,
		})
	end
end

local function buildExfilBanner()
	exfilBanner = makePanel(
		"ExfilBanner",
		Vector2.new(0.5, 0),
		UDim2.new(0.5, 0, 0, 14),
		UDim2.fromOffset(420, 96),
		gui
	)
	exfilBanner.AutomaticSize = Enum.AutomaticSize.Y
	exfilBanner.BackgroundTransparency = 0.1
	exfilBanner.Visible = false
	exfilBanner.ZIndex = 12
	exfilBannerStroke = exfilBanner:FindFirstChildOfClass("UIStroke") :: UIStroke
	exfilBannerStroke.Color = COLOR_EMERALD
	exfilBannerStroke.Thickness = 1.5

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = exfilBanner

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 5)
	layout.Parent = exfilBanner

	local topRow = Instance.new("Frame")
	topRow.Name = "Header"
	topRow.Size = UDim2.new(1, 0, 0, 26)
	topRow.BackgroundTransparency = 1
	topRow.LayoutOrder = 1
	topRow.ZIndex = 13
	topRow.Parent = exfilBanner

	local titleLbl = makeLabel(
		"Title",
		UDim2.fromOffset(0, 0),
		UDim2.new(0.65, 0, 1, 0),
		FONT_DISPLAY,
		16,
		COLOR_BRASS,
		Enum.TextXAlignment.Left,
		topRow
	)
	titleLbl.Text = "Pilot boat"
	titleLbl.ZIndex = 14

	exfilTimerLabel = makeLabel(
		"Timer",
		UDim2.fromScale(0.65, 0),
		UDim2.new(0.35, 0, 1, 0),
		FONT_DISPLAY,
		24,
		COLOR_EMERALD,
		Enum.TextXAlignment.Right,
		topRow
	)
	exfilTimerLabel.Text = "01:30"
	exfilTimerLabel.ZIndex = 14

	local bossTrack = Instance.new("Frame")
	bossTrack.Name = "BossHpTrack"
	bossTrack.Size = UDim2.new(1, 0, 0, 18)
	bossTrack.BackgroundColor3 = COLOR_BG_ALT
	bossTrack.BorderSizePixel = 0
	bossTrack.LayoutOrder = 2
	bossTrack.ZIndex = 13
	bossTrack.Parent = exfilBanner
	addCorner(bossTrack, 4)
	addStroke(bossTrack, COLOR_STROKE, 1, 0.25)

	exfilBossFill = Instance.new("Frame")
	exfilBossFill.Name = "Fill"
	exfilBossFill.Size = UDim2.fromScale(1, 1)
	exfilBossFill.BackgroundColor3 = COLOR_CRIMSON
	exfilBossFill.BorderSizePixel = 0
	exfilBossFill.ZIndex = 14
	exfilBossFill.Parent = bossTrack
	addCorner(exfilBossFill, 4)

	exfilBossText = makeLabel(
		"BossText",
		UDim2.fromOffset(0, 0),
		UDim2.fromScale(1, 1),
		FONT_STRONG,
		11,
		COLOR_TEXT,
		Enum.TextXAlignment.Center,
		bossTrack
	)
	exfilBossText.Text = "The Dockyard Titan is coming"
	exfilBossText.ZIndex = 15

	exfilZoneLabel = Instance.new("TextLabel")
	exfilZoneLabel.Name = "ZoneStatus"
	exfilZoneLabel.Size = UDim2.new(1, 0, 0, 28)
	exfilZoneLabel.BackgroundColor3 = COLOR_BG_ALT
	exfilZoneLabel.FontFace = FONT_HEAVY
	exfilZoneLabel.TextSize = 16
	exfilZoneLabel.TextColor3 = COLOR_EMERALD
	exfilZoneLabel.Text = "In the extraction zone. Hold the pier."
	exfilZoneLabel.LayoutOrder = 3
	exfilZoneLabel.ZIndex = 13
	exfilZoneLabel.Parent = exfilBanner
	addCorner(exfilZoneLabel, 4)
end

local function buildSquadPanel()
	table.clear(squadRows)
	squadPanel = makePanel("SquadPanel", Vector2.new(0, 0), UDim2.fromOffset(20, 196), UDim2.fromOffset(236, 0), gui)
	squadPanel.AutomaticSize = Enum.AutomaticSize.Y

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = squadPanel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 5)
	layout.Parent = squadPanel

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 16)
	header.BackgroundTransparency = 1
	header.LayoutOrder = 1
	header.Parent = squadPanel

	local title = makeLabel(
		"Title",
		UDim2.fromOffset(0, 0),
		UDim2.new(0.32, 0, 1, 0),
		FONT_HEAVY,
		11,
		COLOR_MUTED,
		Enum.TextXAlignment.Left,
		header
	)
	title.Text = "Crew"

	teamPoolLabel = makeLabel(
		"TeamPoolLabel",
		UDim2.fromScale(0.32, 0),
		UDim2.new(0.68, 0, 1, 0),
		FONT_STRONG,
		11,
		COLOR_BRASS,
		Enum.TextXAlignment.Right,
		header
	)
	teamPoolLabel.Text = "Purse $0"

	squadRowsContainer = Instance.new("Frame")
	squadRowsContainer.Name = "Rows"
	squadRowsContainer.Size = UDim2.new(1, 0, 0, 0)
	squadRowsContainer.AutomaticSize = Enum.AutomaticSize.Y
	squadRowsContainer.BackgroundTransparency = 1
	squadRowsContainer.LayoutOrder = 2
	squadRowsContainer.Parent = squadPanel

	local rowsLayout = Instance.new("UIListLayout")
	rowsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowsLayout.Padding = UDim.new(0, 4)
	rowsLayout.Parent = squadRowsContainer
end

local function buildToastBanner()
	toastFrame = makePanel("ToastBanner", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 62), UDim2.fromOffset(480, 42), gui)
	toastFrame.AutomaticSize = Enum.AutomaticSize.XY
	toastFrame.Visible = false
	toastStroke = toastFrame:FindFirstChildOfClass("UIStroke") :: UIStroke

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 18)
	pad.PaddingRight = UDim.new(0, 18)
	pad.Parent = toastFrame

	toastLabel = makeLabel(
		"ToastLabel",
		UDim2.fromOffset(0, 0),
		UDim2.fromOffset(420, 24),
		FONT_STRONG,
		18,
		COLOR_TEXT,
		Enum.TextXAlignment.Center,
		toastFrame
	)
	toastLabel.AutomaticSize = Enum.AutomaticSize.XY
	toastLabel.TextWrapped = true
end

local function buildBottomLeftPanel()
	local panel = makePanel("StatusPanel", Vector2.new(0, 1), UDim2.new(0, 22, 1, -22), UDim2.fromOffset(300, 0), gui)
	panel.AutomaticSize = Enum.AutomaticSize.Y

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = panel

	local creditsRow = Instance.new("Frame")
	creditsRow.Name = "CreditsRow"
	creditsRow.Size = UDim2.new(1, 0, 0, 28)
	creditsRow.BackgroundTransparency = 1
	creditsRow.LayoutOrder = 1
	creditsRow.Parent = panel

	creditsLabel = makeLabel(
		"CreditsLabel",
		UDim2.fromOffset(0, 0),
		UDim2.new(0.65, 0, 1, 0),
		FONT_DISPLAY,
		24,
		COLOR_BRASS,
		Enum.TextXAlignment.Left,
		creditsRow
	)
	creditsLabel.Text = "$0"

	deltaLabel = makeLabel(
		"DeltaLabel",
		UDim2.fromScale(0.65, 0),
		UDim2.new(0.35, 0, 1, 0),
		FONT_STRONG,
		16,
		COLOR_EMERALD,
		Enum.TextXAlignment.Right,
		creditsRow
	)
	deltaLabel.TextTransparency = 1

	local healthHeader = Instance.new("Frame")
	healthHeader.Name = "HealthHeader"
	healthHeader.Size = UDim2.new(1, 0, 0, 18)
	healthHeader.BackgroundTransparency = 1
	healthHeader.LayoutOrder = 2
	healthHeader.Parent = panel

	healthTitleLabel = makeLabel(
		"HealthTitle",
		UDim2.fromOffset(0, 0),
		UDim2.new(0.6, 0, 1, 0),
		FONT_STRONG,
		12,
		COLOR_MUTED,
		Enum.TextXAlignment.Left,
		healthHeader
	)
	healthTitleLabel.Text = "Health"

	healthValueLabel = makeLabel(
		"HealthValue",
		UDim2.fromScale(0.6, 0),
		UDim2.new(0.4, 0, 1, 0),
		FONT_DISPLAY,
		17,
		COLOR_TEXT,
		Enum.TextXAlignment.Right,
		healthHeader
	)
	healthValueLabel.Text = "100"

	local healthTrack = Instance.new("Frame")
	healthTrack.Name = "HealthTrack"
	healthTrack.Size = UDim2.new(1, 0, 0, 14)
	healthTrack.BackgroundColor3 = COLOR_BG_ALT
	healthTrack.BorderSizePixel = 0
	healthTrack.LayoutOrder = 3
	healthTrack.Parent = panel

	healthFill = Instance.new("Frame")
	healthFill.Name = "HealthFill"
	healthFill.Size = UDim2.fromScale(1, 1)
	healthFill.BackgroundColor3 = COLOR_TEXT
	healthFill.BorderSizePixel = 0
	healthFill.Parent = healthTrack

	-- quarter notches cut through the fill, so damage reads in chunks
	for q = 1, 3 do
		local notch = Instance.new("Frame")
		notch.Name = "Notch"
		notch.AnchorPoint = Vector2.new(0.5, 0)
		notch.Position = UDim2.fromScale(q / 4, 0)
		notch.Size = UDim2.new(0, 2, 1, 0)
		notch.BackgroundColor3 = COLOR_BG
		notch.BorderSizePixel = 0
		notch.ZIndex = 3
		notch.Parent = healthTrack
	end

	suppliesLabel = makeLabel(
		"Supplies",
		UDim2.fromOffset(0, 0),
		UDim2.new(1, 0, 0, 18),
		FONT_BODY,
		12,
		COLOR_TEXT,
		Enum.TextXAlignment.Left,
		panel
	)
	suppliesLabel.RichText = true
	suppliesLabel.LayoutOrder = 4

	perksRow = Instance.new("Frame")
	perksRow.Name = "PerksRow"
	perksRow.Size = UDim2.new(1, 0, 0, 22)
	perksRow.BackgroundTransparency = 1
	perksRow.LayoutOrder = 5
	perksRow.Visible = false
	perksRow.Parent = panel

	local perksLayout = Instance.new("UIListLayout")
	perksLayout.FillDirection = Enum.FillDirection.Horizontal
	perksLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	perksLayout.Padding = UDim.new(0, 5)
	perksLayout.Parent = perksRow

	local perksTable = Perks :: { [string]: any }
	for i, id in PERK_ORDER do
		local cfg = perksTable[id]
		if cfg then
			local badge = Instance.new("Frame")
			badge.Name = "Perk_" .. id
			badge.Size = UDim2.fromOffset(0, 22)
			badge.AutomaticSize = Enum.AutomaticSize.X
			badge.BackgroundColor3 = COLOR_BG_ALT
			badge.BackgroundTransparency = 0.05
			badge.LayoutOrder = i
			badge.Visible = false
			badge.Parent = perksRow
			addCorner(badge, 4)
			addStroke(badge, cfg.Color or COLOR_TEAL, 1.5, 0.15)

			local bPad = Instance.new("UIPadding")
			bPad.PaddingLeft = UDim.new(0, 6)
			bPad.PaddingRight = UDim.new(0, 6)
			bPad.Parent = badge

			local bText = makeLabel(
				"Label",
				UDim2.fromOffset(0, 0),
				UDim2.new(0, 0, 1, 0),
				FONT_STRONG,
				11,
				cfg.Color or COLOR_TEXT,
				Enum.TextXAlignment.Center,
				badge
			)
			bText.AutomaticSize = Enum.AutomaticSize.X
			bText.Text = cfg.DisplayName or id

			perkBadges[id] = badge
		end
	end
end

local function buildBottomRightPanel()
	local panel = makePanel("WeaponPanel", Vector2.new(1, 1), UDim2.new(1, -22, 1, -22), UDim2.fromOffset(300, 0), gui)
	panel.AutomaticSize = Enum.AutomaticSize.Y

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 5)
	layout.Parent = panel

	local header = Instance.new("Frame")
	header.Name = "WeaponHeader"
	header.Size = UDim2.new(1, 0, 0, 22)
	header.BackgroundTransparency = 1
	header.LayoutOrder = 1
	header.Parent = panel

	temperedBadge = Instance.new("TextLabel")
	temperedBadge.Name = "TemperedBadge"
	temperedBadge.Size = UDim2.fromOffset(78, 18)
	temperedBadge.Position = UDim2.fromOffset(0, 2)
	temperedBadge.BackgroundColor3 = COLOR_BG_ALT
	temperedBadge.FontFace = FONT_STRONG
	temperedBadge.TextSize = 10
	temperedBadge.TextColor3 = COLOR_TEAL
	temperedBadge.Text = "Tempered"
	temperedBadge.Visible = false
	temperedBadge.Parent = header
	addCorner(temperedBadge, 4)

	weaponNameLabel = makeLabel(
		"WeaponName",
		UDim2.fromOffset(0, 0),
		UDim2.new(1, 0, 1, 0),
		FONT_STRONG,
		16,
		COLOR_TEXT,
		Enum.TextXAlignment.Right,
		header
	)

	local ammoRow = Instance.new("Frame")
	ammoRow.Name = "AmmoRow"
	ammoRow.Size = UDim2.new(1, 0, 0, 34)
	ammoRow.BackgroundTransparency = 1
	ammoRow.LayoutOrder = 2
	ammoRow.Parent = panel

	-- magazine and reserve read as one figure, "8 / 80", sitting on a shared baseline at the right edge
	local ammoLayout = Instance.new("UIListLayout")
	ammoLayout.FillDirection = Enum.FillDirection.Horizontal
	ammoLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	ammoLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	ammoLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ammoLayout.Padding = UDim.new(0, 6)
	ammoLayout.Parent = ammoRow

	ammoMagLabel = makeLabel(
		"AmmoMag",
		UDim2.fromOffset(0, 0),
		UDim2.new(0, 0, 1, 0),
		FONT_DISPLAY,
		32,
		COLOR_TEXT,
		Enum.TextXAlignment.Right,
		ammoRow
	)
	ammoMagLabel.AutomaticSize = Enum.AutomaticSize.X
	ammoMagLabel.LayoutOrder = 1

	ammoReserveLabel = makeLabel(
		"AmmoReserve",
		UDim2.fromOffset(0, 0),
		UDim2.new(0, 0, 0, 24),
		FONT_STRONG,
		18,
		COLOR_MUTED,
		Enum.TextXAlignment.Left,
		ammoRow
	)
	ammoReserveLabel.AutomaticSize = Enum.AutomaticSize.X
	ammoReserveLabel.LayoutOrder = 2

	reloadBg = Instance.new("Frame")
	reloadBg.Name = "ReloadTrack"
	reloadBg.Size = UDim2.new(1, 0, 0, 6)
	reloadBg.BackgroundColor3 = COLOR_BG_ALT
	reloadBg.BorderSizePixel = 0
	reloadBg.LayoutOrder = 3
	reloadBg.Visible = false
	reloadBg.Parent = panel
	addCorner(reloadBg, 3)

	reloadFill = Instance.new("Frame")
	reloadFill.Name = "ReloadFill"
	reloadFill.Size = UDim2.fromScale(0, 1)
	reloadFill.BackgroundColor3 = COLOR_TEAL
	reloadFill.BorderSizePixel = 0
	reloadFill.Parent = reloadBg
	addCorner(reloadFill, 3)

	slotsRow = Instance.new("Frame")
	slotsRow.Name = "SlotsRow"
	slotsRow.Size = UDim2.new(1, 0, 0, 22)
	slotsRow.BackgroundTransparency = 1
	slotsRow.LayoutOrder = 4
	slotsRow.Parent = panel

	local slotsLayout = Instance.new("UIListLayout")
	slotsLayout.FillDirection = Enum.FillDirection.Horizontal
	slotsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	slotsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	slotsLayout.Padding = UDim.new(0, 6)
	slotsLayout.Parent = slotsRow
end

local function buildPowerupPills()
	powerupRow = Instance.new("Frame")
	powerupRow.Name = "PowerupRow"
	powerupRow.AnchorPoint = Vector2.new(0.5, 1)
	powerupRow.Position = UDim2.new(0.5, 0, 1, -24)
	powerupRow.Size = UDim2.fromOffset(360, 34)
	powerupRow.BackgroundTransparency = 1
	powerupRow.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.Parent = powerupRow

	local function makePill(name: string, accent: Color3): (Frame, TextLabel)
		local frame = makePanel(name, Vector2.new(0.5, 0.5), UDim2.fromOffset(0, 0), UDim2.fromOffset(150, 30), powerupRow)
		frame.Visible = false
		local stroke = frame:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = accent
		end
		local label = makeLabel(
			"Text",
			UDim2.fromOffset(0, 0),
			UDim2.fromScale(1, 1),
			FONT_HEAVY,
			13,
			accent,
			Enum.TextXAlignment.Center,
			frame
		)
		return frame, label
	end

	instaKillPill, instaKillLabel = makePill("InstaKillPill", COLOR_CRIMSON)
	doublePointsPill, doublePointsLabel = makePill("DoublePointsPill", COLOR_BRASS)
end

local function buildGameOverModal()
	gameOverOverlay = Instance.new("Frame")
	gameOverOverlay.Name = "GameOverModal"
	gameOverOverlay.Size = UDim2.fromScale(1, 1)
	gameOverOverlay.BackgroundColor3 = COLOR_BG
	gameOverOverlay.BackgroundTransparency = 0.35
	gameOverOverlay.BorderSizePixel = 0
	gameOverOverlay.Visible = false
	gameOverOverlay.ZIndex = 20
	gameOverOverlay.Parent = gui

	local card = makePanel(
		"ScoreboardCard",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(560, 0), -- AutomaticSize hugs the rows
		gameOverOverlay
	)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundTransparency = 0.08
	card.ZIndex = 21

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 20)
	pad.PaddingBottom = UDim.new(0, 20)
	pad.PaddingLeft = UDim.new(0, 24)
	pad.PaddingRight = UDim.new(0, 24)
	pad.Parent = card

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 10)
	layout.Parent = card

	gameOverTitle = makeLabel(
		"Title",
		UDim2.fromOffset(0, 0),
		UDim2.new(1, 0, 0, 34),
		FONT_DISPLAY,
		28,
		COLOR_BRASS,
		Enum.TextXAlignment.Center,
		card
	)
	gameOverTitle.LayoutOrder = 1
	gameOverTitle.ZIndex = 22

	gameOverSubtitle = makeLabel(
		"Subtitle",
		UDim2.fromOffset(0, 0),
		UDim2.new(1, 0, 0, 22),
		FONT_STRONG,
		15,
		COLOR_MUTED,
		Enum.TextXAlignment.Center,
		card
	)
	gameOverSubtitle.LayoutOrder = 2
	gameOverSubtitle.ZIndex = 22

	local headerRow = Instance.new("Frame")
	headerRow.Name = "HeaderRow"
	headerRow.Size = UDim2.new(1, 0, 0, 24)
	headerRow.BackgroundColor3 = COLOR_BG_ALT
	headerRow.BorderSizePixel = 0
	headerRow.LayoutOrder = 3
	headerRow.ZIndex = 22
	headerRow.Parent = card
	addCorner(headerRow, 4)

	local cols = {
		{ text = "Crew", x = 0.03, w = 0.37, align = Enum.TextXAlignment.Left },
		{ text = "Kills", x = 0.40, w = 0.15, align = Enum.TextXAlignment.Center },
		{ text = "Headshots", x = 0.55, w = 0.15, align = Enum.TextXAlignment.Center },
		{ text = "Revives", x = 0.70, w = 0.15, align = Enum.TextXAlignment.Center },
		{ text = "Downs", x = 0.85, w = 0.15, align = Enum.TextXAlignment.Center },
	}
	for _, col in cols do
		local lbl = makeLabel(
			col.text,
			UDim2.fromScale(col.x, 0),
			UDim2.fromScale(col.w, 1),
			FONT_STRONG,
			11,
			COLOR_MUTED,
			col.align,
			headerRow
		)
		lbl.Text = col.text
		lbl.ZIndex = 23
	end

	gameOverList = Instance.new("Frame")
	gameOverList.Name = "Rows"
	gameOverList.Size = UDim2.new(1, 0, 0, 0)
	gameOverList.AutomaticSize = Enum.AutomaticSize.Y
	gameOverList.BackgroundTransparency = 1
	gameOverList.LayoutOrder = 4
	gameOverList.ZIndex = 22
	gameOverList.Parent = card

	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 6)
	listLayout.Parent = gameOverList

	local dismiss = Instance.new("TextButton")
	dismiss.Name = "DismissButton"
	dismiss.Size = UDim2.new(0.45, 0, 0, 32)
	dismiss.AnchorPoint = Vector2.new(0.5, 0)
	dismiss.BackgroundColor3 = COLOR_BG_ALT
	dismiss.FontFace = FONT_STRONG
	dismiss.TextSize = 14
	dismiss.TextColor3 = COLOR_TEXT
	dismiss.Text = "Close"
	dismiss.LayoutOrder = 5
	dismiss.ZIndex = 22
	dismiss.Parent = card
	addCorner(dismiss, 6)
	addStroke(dismiss, COLOR_STROKE, 1, 0.2)

	dismiss.Activated:Connect(function()
		gameOverOverlay.Visible = false
	end)
end

local function formatCredits(amount: number): string
	local rounded = math.floor(math.max(0, amount))
	local s = tostring(rounded)
	while true do
		local nextStr, count = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		s = nextStr
		if count == 0 then
			break
		end
	end
	return "$" .. s
end

local function updateSquadPanelPosition()
	if not wavePanel or not squadPanel then
		return
	end
	local topY = TOP_Y + wavePanel.AbsoluteSize.Y + 8
	squadPanel.Position = UDim2.fromOffset(20, topY)
end

local function createSquadRow(player: Player): SquadRow
	local isSelf = player == localPlayer
	local frame = Instance.new("Frame")
	frame.Name = "SquadRow_" .. player.UserId
	frame.Size = UDim2.new(1, 0, 0, 32)
	frame.BackgroundColor3 = if isSelf then COLOR_BG_HI else COLOR_BG_ALT
	frame.BackgroundTransparency = 0.1
	frame.BorderSizePixel = 0
	frame.Parent = squadRowsContainer
	addCorner(frame, 4)
	local stroke = addStroke(frame, if isSelf then COLOR_BRASS else COLOR_STROKE, 1, if isSelf then 0.35 else 0.55)

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 3)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 7)
	pad.PaddingRight = UDim.new(0, 7)
	pad.Parent = frame

	local topLine = Instance.new("Frame")
	topLine.Name = "TopLine"
	topLine.Size = UDim2.new(1, 0, 0, 15)
	topLine.BackgroundTransparency = 1
	topLine.Parent = frame

	local nameLabel = makeLabel(
		"Name",
		UDim2.fromOffset(0, 0),
		UDim2.new(0.48, 0, 1, 0),
		FONT_STRONG,
		11,
		if isSelf then COLOR_BRASS else COLOR_TEXT,
		Enum.TextXAlignment.Left,
		topLine
	)
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd

	local killsLabel = makeLabel(
		"Kills",
		UDim2.fromScale(0.48, 0),
		UDim2.new(0.20, 0, 1, 0),
		FONT_BODY,
		10,
		COLOR_MUTED,
		Enum.TextXAlignment.Right,
		topLine
	)

	local rowCreditsLabel = makeLabel(
		"Credits",
		UDim2.fromScale(0.68, 0),
		UDim2.new(0.32, 0, 1, 0),
		FONT_STRONG,
		11,
		COLOR_BRASS,
		Enum.TextXAlignment.Right,
		topLine
	)

	local healthTrack = Instance.new("Frame")
	healthTrack.Name = "HealthTrack"
	healthTrack.Position = UDim2.new(0, 0, 1, -6)
	healthTrack.Size = UDim2.new(1, 0, 0, 5)
	healthTrack.BackgroundColor3 = COLOR_BG
	healthTrack.BorderSizePixel = 0
	healthTrack.Parent = frame
	addCorner(healthTrack, 3)

	local rowHealthFill = Instance.new("Frame")
	rowHealthFill.Name = "Fill"
	rowHealthFill.Size = UDim2.fromScale(1, 1)
	rowHealthFill.BackgroundColor3 = COLOR_EMERALD
	rowHealthFill.BorderSizePixel = 0
	rowHealthFill.Parent = healthTrack
	addCorner(rowHealthFill, 3)

	local downedBadge = Instance.new("TextLabel")
	downedBadge.Name = "DownedBadge"
	downedBadge.Position = UDim2.new(0, 0, 1, -11)
	downedBadge.Size = UDim2.new(0, 56, 0, 11)
	downedBadge.BackgroundColor3 = COLOR_CRIMSON
	downedBadge.FontFace = FONT_HEAVY
	downedBadge.TextSize = 8
	downedBadge.TextColor3 = COLOR_TEXT
	downedBadge.Text = "Downed"
	downedBadge.Visible = false
	downedBadge.Parent = frame
	addCorner(downedBadge, 3)

	return {
		frame = frame,
		stroke = stroke,
		nameLabel = nameLabel,
		killsLabel = killsLabel,
		creditsLabel = rowCreditsLabel,
		healthTrack = healthTrack,
		healthFill = rowHealthFill,
		downedBadge = downedBadge,
	}
end

local function readIntStat(leaderstats: Instance?, statName: string): number
	local inst = if leaderstats then leaderstats:FindFirstChild(statName) else nil
	if inst and inst:IsA("IntValue") then
		return inst.Value
	elseif inst and inst:IsA("NumberValue") then
		return inst.Value
	end
	return 0
end

local function refreshSquadPanel()
	local activePlayers = Players:GetPlayers()
	table.sort(activePlayers, function(a: Player, b: Player): boolean
		if a == localPlayer then
			return true
		elseif b == localPlayer then
			return false
		end
		return a.DisplayName < b.DisplayName
	end)

	local present: { [Player]: boolean } = {}
	local summedCredits = 0

	for i, p in activePlayers do
		present[p] = true
		local row = squadRows[p]
		if not row then
			row = createSquadRow(p)
			squadRows[p] = row
		end
		row.frame.LayoutOrder = i
		row.nameLabel.Text = p.DisplayName

		local ls = p:FindFirstChild("leaderstats")
		local cr = readIntStat(ls, "Credits")
		local kills = readIntStat(ls, "Kills")

		summedCredits += cr
		row.creditsLabel.Text = formatCredits(cr)
		row.killsLabel.Text = `{kills} kills`

		local isDowned = boolAttr(p, "Downed")
		if isDowned then
			row.healthTrack.Visible = false
			row.downedBadge.Visible = true
			row.stroke.Color = COLOR_CRIMSON
			row.stroke.Transparency = 0.15
		else
			row.downedBadge.Visible = false
			row.healthTrack.Visible = true
			local isSelf = p == localPlayer
			row.stroke.Color = if isSelf then COLOR_BRASS else COLOR_STROKE
			row.stroke.Transparency = if isSelf then 0.35 else 0.55

			local char = p.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local hp = if hum then math.max(0, hum.Health) else PlayerConfig.BaseMaxHealth
			local maxHp = if hum and hum.MaxHealth > 0 then hum.MaxHealth else PlayerConfig.BaseMaxHealth
			local frac = math.clamp(hp / maxHp, 0, 1)
			row.healthFill.Size = UDim2.fromScale(frac, 1)
			row.healthFill.BackgroundColor3 = if frac > 0.5
				then COLOR_TEXT
				elseif frac > 0.25 then COLOR_AMBER
				else COLOR_CRIMSON
		end
	end

	for p, row in squadRows do
		if not present[p] then
			row.frame:Destroy()
			squadRows[p] = nil
		end
	end

	local attrTeam = gameState:GetAttribute("TeamCredits")
	local teamTotal = if typeof(attrTeam) == "number" then attrTeam else summedCredits
	teamPoolLabel.Text = `Purse {formatCredits(teamTotal)}`
end

local function refreshExfilBanner(): (boolean, number)
	local phase = strAttr(gameState, "Phase", "Waiting")
	local show = phase == "Exfil"
	exfilBanner.Visible = show
	if toastFrame then
		toastFrame.Position = UDim2.new(0.5, 0, 0, if show then 118 else 62)
	end
	if not show then
		return false, 0
	end

	local now = workspace:GetServerTimeNow()
	local exfilEnds = numAttr(gameState, "ExfilEndsAt", now)
	local secsLeft = math.max(0, math.ceil(exfilEnds - now))
	local mins = math.floor(secsLeft / 60)
	local remSecs = secsLeft % 60
	exfilTimerLabel.Text = string.format("%02d:%02d", mins, remSecs)

	local flashUrgent = secsLeft < 20 and (math.floor(os.clock() * 4) % 2 == 0)
	exfilTimerLabel.TextColor3 = if secsLeft < 20
		then (if flashUrgent then COLOR_CRIMSON else COLOR_AMBER)
		else COLOR_EMERALD

	local bossHp = numAttr(gameState, "ExfilBossHP", 0)
	local bossMax = numAttr(gameState, "ExfilBossMaxHP", 0)
	if bossMax > 0 then
		if bossHp > 0 then
			local frac = math.clamp(bossHp / bossMax, 0, 1)
			exfilBossFill.Size = UDim2.fromScale(frac, 1)
			exfilBossFill.BackgroundColor3 = COLOR_CRIMSON
			exfilBossText.Text = string.format("Dockyard Titan   %d / %d", math.ceil(bossHp), math.ceil(bossMax))
		else
			exfilBossFill.Size = UDim2.fromScale(1, 1)
			exfilBossFill.BackgroundColor3 = COLOR_EMERALD
			exfilBossText.Text = "The Dockyard Titan is down"
		end
	else
		exfilBossFill.Size = UDim2.fromScale(1, 1)
		exfilBossFill.BackgroundColor3 = COLOR_AMBER
		exfilBossText.Text = "The Dockyard Titan is coming"
	end

	local bellPos = vec3Attr(gameState, "ExfilBellPos", Vector3.new(-36, 9, 155))
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local dist = if root and root:IsA("BasePart") then (root.Position - bellPos).Magnitude else 0
	local outsideZone = dist > Exfil.ClearRadius

	if outsideZone then
		local blink = math.floor(os.clock() * 4) % 2 == 0
		exfilZoneLabel.BackgroundColor3 = if blink then COLOR_CRIMSON else COLOR_CRIMSON:Lerp(COLOR_BG, 0.45)
		exfilZoneLabel.TextColor3 = COLOR_TEXT
		exfilZoneLabel.Text = string.format("Get back to the Fish Pier. You are %dm out.", math.max(1, math.round((dist - Exfil.ClearRadius) * 0.28)))
		exfilBannerStroke.Color = COLOR_CRIMSON
	else
		exfilZoneLabel.BackgroundColor3 = COLOR_BG_ALT
		exfilZoneLabel.TextColor3 = COLOR_EMERALD
		exfilZoneLabel.Text = "In the extraction zone. Hold the pier."
		exfilBannerStroke.Color = COLOR_EMERALD
	end

	return outsideZone, dist
end

local MUTED_HEX = COLOR_MUTED:ToHex()

local function titleCase(text: string): string
	return (string.gsub(string.lower(text), "(%a)([%w']*)", function(first: string, rest: string)
		return string.upper(first) .. rest
	end))
end

-- server sends "STAGE 1/6 · FERRY PIER" or "FINAL STAGE · HOLD FISH PIER": show the place, then the step quietly
local function formatStageHeader(raw: string): string
	local parts = string.split(raw, " · ")
	local place = titleCase(parts[#parts])
	if #parts < 2 then
		return place
	end
	local n, total = string.match(parts[1], "(%d+)/(%d+)")
	local step = if n then `{n} of {total}` else (string.gsub(string.lower(parts[1]), "^%l", string.upper))
	return `{place}  <font color="#{MUTED_HEX}" family="{FONT_BODY.Family}">{step}</font>`
end

local function refreshWavePanel()
	local round = numAttr(gameState, "Round", 0)
	local phase = strAttr(gameState, "Phase", "Waiting")
	local remaining = numAttr(gameState, "ZombiesRemaining", 0)
	local powerOn = boolAttr(gameState, "PowerOn")
	local exfilAvailable = boolAttr(gameState, "ExfilAvailable")
	local rawChecklist = strAttr(gameState, "ObjectiveChecklist", "")

	waveLabel.Text = if round > 0 then `Wave {round}` else "Saltmarrow"
	phaseLabel.Text = PHASE_LABELS[phase] or phase
	phaseLabel.TextColor3 = if phase == "Exfil"
		then COLOR_EMERALD
		elseif phase == "GameOver" then COLOR_CRIMSON
		elseif phase == "Victory" then COLOR_BRASS
		else COLOR_TEAL

	if phase == "Round" or phase == "Exfil" then
		hostilesLabel.TextColor3 = COLOR_TEXT
		hostilesLabel.Text = if remaining == 1 then "1 zombie left" else `{remaining} zombies left`
	else
		local lead = strAttr(gameState, "LobbyLeader", "")
		hostilesLabel.Text = if phase == "Lobby"
			then `Crew of {#Players:GetPlayers()}{if lead ~= "" then ", led by " .. lead else ""}`
			else "Harbour clear"
	end

	if powerOn then
		powerPill.Text = "Power on"
		powerPill.TextColor3 = COLOR_TEAL
		powerPill.BackgroundColor3 = COLOR_BG_ALT
	else
		powerPill.Text = "Power off"
		powerPill.TextColor3 = COLOR_MUTED
		powerPill.BackgroundColor3 = COLOR_BG_ALT
	end

	exfilPill.Visible = exfilAvailable

	local tokens = if rawChecklist ~= "" then string.split(rawChecklist, "|") else {}
	checklistHeaderLabel.Text = formatStageHeader(tokens[1] or "Objectives")

	if checklistCollapsed then
		checklistRowsContainer.Visible = false
		collapseKeyPill.Text = "J +"
	else
		checklistRowsContainer.Visible = true
		collapseKeyPill.Text = "J"
		for i = 1, #checklistRows do
			local row = checklistRows[i]
			local entry = tokens[i + 1]
			if entry and entry ~= "" then
				local sep = string.find(entry, ":", 1, true)
				local status = if sep then string.sub(entry, 1, sep - 1) else "0"
				local text = if sep then string.sub(entry, sep + 1) else entry
				row.frame.Visible = true
				row.label.Text = text
				-- done: filled sea-glass tick; current: open signal-yellow box; later: faint box
				if status == "1" then
					row.box.BackgroundColor3 = COLOR_EMERALD
					row.box.BackgroundTransparency = 0
					row.boxStroke.Color = COLOR_EMERALD
					row.glyph.Text = "✓"
					row.glyph.TextColor3 = COLOR_BG
					row.label.TextColor3 = COLOR_MUTED
					row.label.FontFace = FONT_BODY
				elseif status == "0" then
					row.box.BackgroundTransparency = 1
					row.boxStroke.Color = COLOR_BRASS
					row.boxStroke.Transparency = 0
					row.glyph.Text = ""
					row.label.TextColor3 = COLOR_TEXT
					row.label.FontFace = FONT_STRONG
				else
					row.box.BackgroundTransparency = 1
					row.boxStroke.Color = COLOR_STROKE
					row.boxStroke.Transparency = 0.4
					row.glyph.Text = ""
					row.label.TextColor3 = COLOR_MUTED
					row.label.FontFace = FONT_BODY
				end
			else
				row.frame.Visible = false
			end
		end
	end

	refreshExfilBanner()
	updateSquadPanelPosition()
end

local function refreshPerks()
	local anyActive = false
	for _, id in PERK_ORDER do
		local badge = perkBadges[id]
		if badge then
			local active = boolAttr(localPlayer, "Perk_" .. id)
			badge.Visible = active
			if active then
				anyActive = true
			end
		end
	end
	perksRow.Visible = anyActive
end

local function refreshWeaponPanel(snapshot: Types.WeaponStateSnapshot?)
	for _, oldSlot in slotLabels do
		oldSlot:Destroy()
	end
	table.clear(slotLabels)

	if not snapshot or #snapshot.Slots == 0 then
		weaponNameLabel.Text = "Unarmed"
		temperedBadge.Visible = false
		ammoMagLabel.Text = "--"
		ammoReserveLabel.Text = "--"
		reloadBg.Visible = false
		return
	end

	local slot = snapshot.Slots[snapshot.Current]
	if slot then
		weaponNameLabel.Text = slot.Name
		weaponNameLabel.TextColor3 = slot.Color or COLOR_TEXT
		if slot.Upgraded then
			temperedBadge.Visible = true
			temperedBadge.TextColor3 = slot.Color or COLOR_TEAL
		else
			temperedBadge.Visible = false
		end

		ammoMagLabel.Text = tostring(slot.Mag)
		ammoReserveLabel.Text = `/ {slot.Reserve}`
		local lowThreshold = math.max(1, math.floor(slot.MagSize * 0.25))
		ammoMagLabel.TextColor3 = if slot.Mag == 0
			then COLOR_CRIMSON
			elseif slot.Mag <= lowThreshold then COLOR_AMBER
			else COLOR_TEXT
	end

	local now = workspace:GetServerTimeNow()
	if snapshot.ReloadingUntil > lastReloadingUntil and snapshot.ReloadingUntil > now then
		reloadStartTime = now
	end
	lastReloadingUntil = snapshot.ReloadingUntil

	for i = 1, snapshot.MaxSlots do
		local entry = snapshot.Slots[i]
		local isCurrent = i == snapshot.Current
		local pill = Instance.new("Frame")
		pill.Name = "Slot_" .. i
		pill.Size = UDim2.fromOffset(0, 20)
		pill.AutomaticSize = Enum.AutomaticSize.X
		pill.BackgroundColor3 = if isCurrent then COLOR_BG_HI else COLOR_BG_ALT
		pill.LayoutOrder = i
		pill.Parent = slotsRow
		addCorner(pill, 4)
		local borderColor = if isCurrent then (entry and entry.Color or COLOR_TEAL) else COLOR_STROKE
		addStroke(pill, borderColor, if isCurrent then 1.5 else 1, if isCurrent then 0.1 else 0.5)

		local pPad = Instance.new("UIPadding")
		pPad.PaddingLeft = UDim.new(0, 6)
		pPad.PaddingRight = UDim.new(0, 6)
		pPad.Parent = pill

		local lbl = makeLabel(
			"Text",
			UDim2.fromOffset(0, 0),
			UDim2.new(0, 0, 1, 0),
			FONT_STRONG,
			11,
			if entry then (entry.Color or (if isCurrent then COLOR_TEXT else COLOR_MUTED)) else COLOR_MUTED,
			Enum.TextXAlignment.Center,
			pill
		)
		lbl.AutomaticSize = Enum.AutomaticSize.X
		lbl.Text = if entry then `{i}  {entry.Name}` else `{i}  Empty`
		table.insert(slotLabels, pill)
	end
end

local function showToast(text: string, kind: Types.NotifyKind?)
	toastToken += 1
	local myToken = toastToken

	toastLabel.Text = text
	if kind == "Round" then
		toastLabel.TextSize = 22
		toastLabel.TextColor3 = COLOR_BRASS
		toastStroke.Color = COLOR_BRASS
	elseif kind == "Error" then
		toastLabel.TextSize = 17
		toastLabel.TextColor3 = COLOR_CRIMSON
		toastStroke.Color = COLOR_CRIMSON
	else
		toastLabel.TextSize = 17
		toastLabel.TextColor3 = COLOR_TEXT
		toastStroke.Color = COLOR_TEAL
	end

	toastFrame.Position = UDim2.new(0.5, 0, 0, if exfilBanner and exfilBanner.Visible then 118 else 62)
	toastFrame.Visible = true
	toastFrame.BackgroundTransparency = 0.85
	toastLabel.TextTransparency = 0.85
	TweenService:Create(
		toastFrame,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 0.18 }
	):Play()
	TweenService:Create(
		toastLabel,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ TextTransparency = 0 }
	):Play()

	local holdSeconds = if kind == "Round" then 3.2 else 2.8
	task.delay(holdSeconds, function()
		if toastToken ~= myToken then
			return
		end
		local fadeOut = TweenService:Create(
			toastFrame,
			TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ BackgroundTransparency = 1 }
		)
		TweenService:Create(
			toastLabel,
			TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ TextTransparency = 1 }
		):Play()
		fadeOut:Play()
		fadeOut.Completed:Once(function()
			if toastToken == myToken then
				toastFrame.Visible = false
			end
		end)
	end)
end

local function showCreditDelta(delta: number)
	if delta == 0 then
		return
	end
	deltaToken += 1
	local myToken = deltaToken

	deltaLabel.Text = if delta > 0 then `+{delta}` else tostring(delta)
	deltaLabel.TextColor3 = if delta > 0 then COLOR_EMERALD else COLOR_CRIMSON
	deltaLabel.TextTransparency = 0
	deltaLabel.Position = UDim2.fromScale(0.65, 0)

	TweenService:Create(
		deltaLabel,
		TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.65, 0, 0, -14), TextTransparency = 1 }
	):Play()

	task.delay(1.15, function()
		if deltaToken == myToken then
			deltaLabel.Text = ""
		end
	end)
end

local function bindCredits()
	local function attach(stats: Instance)
		local credits = stats:WaitForChild("Credits", 10)
		if not credits or not credits:IsA("IntValue") then
			return
		end
		lastCredits = credits.Value
		creditsLabel.Text = formatCredits(credits.Value)
		credits.Changed:Connect(function(newVal: number)
			local prev = lastCredits
			lastCredits = newVal
			creditsLabel.Text = formatCredits(newVal)
			if prev ~= nil then
				showCreditDelta(newVal - prev)
			end
		end)
	end

	local existing = localPlayer:FindFirstChild("leaderstats")
	if existing then
		task.spawn(attach, existing)
	else
		localPlayer.ChildAdded:Connect(function(child)
			if child.Name == "leaderstats" then
				task.spawn(attach, child)
			end
		end)
	end
end

local COMPASS_DIRS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }

local function compassBearing(fromPos: Vector3, toPos: Vector3): string
	local dx = toPos.X - fromPos.X
	local dz = toPos.Z - fromPos.Z
	local deg = (math.deg(math.atan2(dx, -dz)) + 360) % 360
	local idx = math.floor((deg + 22.5) / 45) % 8 + 1
	return COMPASS_DIRS[idx]
end

local function findNearestLivingZombiePos(fromPos: Vector3): Vector3?
	local zombiesFolder = workspace:FindFirstChild("Zombies")
	if not zombiesFolder then
		return nil
	end
	local bestPos: Vector3? = nil
	local bestDist = math.huge
	for _, z in zombiesFolder:GetChildren() do
		if z:IsA("Model") then
			local hum = z:FindFirstChildOfClass("Humanoid")
			local root = z:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and root and root:IsA("BasePart") then
				local d = (root.Position - fromPos).Magnitude
				if d < bestDist then
					bestDist = d
					bestPos = root.Position
				end
			end
		end
	end
	return bestPos
end

local function ensureScoutArrow()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if scoutArrowModel and scoutArrowModel.Parent == cam then
		return
	end
	if scoutArrowModel then
		scoutArrowModel:Destroy()
		scoutArrowModel = nil
	end
	table.clear(scoutArrowParts)

	local m = Instance.new("Model")
	m.Name = "ScoutArrow"

	local function makePart(name: string, size: Vector3, offset: CFrame): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = COLOR_BRASS
		p.Transparency = 1
		p.Size = size
		p.CFrame = offset
		p.Parent = m
		table.insert(scoutArrowParts, p)
		return p
	end

	local shaft = makePart("Shaft", Vector3.new(0.14, 0.10, 0.85), CFrame.new(0, 0, 0.15))
	makePart("WingL", Vector3.new(0.12, 0.11, 0.50), CFrame.new(-0.16, 0, -0.22) * CFrame.Angles(0, math.rad(35), 0))
	makePart("WingR", Vector3.new(0.12, 0.11, 0.50), CFrame.new(0.16, 0, -0.22) * CFrame.Angles(0, math.rad(-35), 0))

	local bbg = Instance.new("BillboardGui")
	bbg.Name = "DistTag"
	bbg.Size = UDim2.fromOffset(140, 22)
	bbg.StudsOffset = Vector3.new(0, 0.65, 0)
	bbg.AlwaysOnTop = true
	bbg.Enabled = false
	bbg.Parent = shaft

	local distLbl = Instance.new("TextLabel")
	distLbl.Size = UDim2.fromScale(1, 1)
	distLbl.BackgroundTransparency = 1
	distLbl.FontFace = FONT_HEAVY
	distLbl.TextSize = 12
	distLbl.TextColor3 = COLOR_BRASS
	distLbl.TextStrokeTransparency = 0.15
	distLbl.Text = ""
	distLbl.Parent = bbg

	m.PrimaryPart = shaft
	m.Parent = cam
	scoutArrowModel = m
	scoutArrowBillboard = bbg
	scoutArrowDistLabel = distLbl
end

local function updateScoutArrowVisual(active: boolean, targetPos: Vector3?, color: Color3, labelText: string)
	if not active or not targetPos then
		if scoutArrowBillboard then
			scoutArrowBillboard.Enabled = false
		end
		for _, p in scoutArrowParts do
			p.Transparency = 1
		end
		return
	end
	ensureScoutArrow()
	local cam = workspace.CurrentCamera
	local model = scoutArrowModel
	if not cam or not model then
		return
	end
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local originPos = if root and root:IsA("BasePart") then root.Position else cam.CFrame.Position

	local arrowPos = (cam.CFrame * CFrame.new(0, 0.95, -4.5)).Position
	local dir = targetPos - originPos
	local lookDir = if dir.Magnitude > 0.25 then dir.Unit else -cam.CFrame.LookVector
	local pivotCf = CFrame.lookAt(arrowPos, arrowPos + lookDir)

	local shaft = model.PrimaryPart
	if shaft then
		shaft.CFrame = pivotCf * CFrame.new(0, 0, 0.15)
	end
	local wingL = model:FindFirstChild("WingL")
	if wingL and wingL:IsA("BasePart") then
		wingL.CFrame = pivotCf * CFrame.new(-0.16, 0, -0.22) * CFrame.Angles(0, math.rad(35), 0)
	end
	local wingR = model:FindFirstChild("WingR")
	if wingR and wingR:IsA("BasePart") then
		wingR.CFrame = pivotCf * CFrame.new(0.16, 0, -0.22) * CFrame.Angles(0, math.rad(-35), 0)
	end

	for _, p in scoutArrowParts do
		p.Color = color
		p.Transparency = 0.08
	end
	if scoutArrowBillboard and scoutArrowDistLabel then
		scoutArrowBillboard.Enabled = true
		scoutArrowDistLabel.Text = labelText
		scoutArrowDistLabel.TextColor3 = color
	end
end

toggleChecklistCollapse = function()
	checklistCollapsed = not checklistCollapsed
	refreshWavePanel()
end

triggerScoutHint = function()
	local nowClock = os.clock()
	if nowClock < hintCooldownUntil then
		local waitSecs = math.ceil(hintCooldownUntil - nowClock)
		hintPillStroke.Color = COLOR_CRIMSON
		showToast(string.format("Hint ready in %ds", waitSecs), "Error")
		return
	end

	hintCooldownUntil = nowClock + HINT_COOLDOWN
	hintActiveUntil = nowClock + HINT_DURATION

	local phase = strAttr(gameState, "Phase", "Waiting")
	local remaining = numAttr(gameState, "ZombiesRemaining", 0)
	local waveCleared = boolAttr(gameState, "CurrentZoneWaveCleared")
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local playerPos = if root and root:IsA("BasePart") then root.Position else Vector3.new(150, 8, 100)

	if phase == "Round" and not waveCleared and remaining > 0 then
		hintZombieMode = true
		showToast(string.format("Clear the wave first: %d left. The arrow points at the nearest one.", remaining), "Info")
	else
		hintZombieMode = false
		local targetPos = vec3Attr(gameState, "HintTargetPos", Vector3.new(150, 6.5, 80))
		local targetLabel = strAttr(gameState, "HintTargetLabel", "Next Objective")
		local dist = (targetPos - playerPos).Magnitude
		local bearing = compassBearing(playerPos, targetPos)
		local meters = math.max(1, math.round(dist * 0.28))
		showToast(string.format("%s, %dm %s", targetLabel, meters, bearing), "Info")
	end
end

local function bindCharacter(character: Model?)
	currentHumanoid = if character then character:WaitForChild("Humanoid", 10) :: Humanoid? else nil
end

local function renderGameOver(summary: Types.GameOverSummary)
	local phase = strAttr(gameState, "Phase", "GameOver")
	if phase == "Victory" then
		gameOverTitle.Text = "You escaped Saltmarrow"
		gameOverTitle.TextColor3 = COLOR_BRASS
	else
		gameOverTitle.Text = "Lost at sea"
		gameOverTitle.TextColor3 = COLOR_CRIMSON
	end
	local roundsSurvived = summary.RoundsSurvived or 0
	gameOverSubtitle.Text = if roundsSurvived == 1 then "Survived 1 wave" else `Survived {roundsSurvived} waves`

	for _, oldRow in gameOverRows do
		oldRow:Destroy()
	end
	table.clear(gameOverRows)

	local playersList = summary.Players or {}
	for i, stats in playersList do
		local isSelf = stats.Name == localPlayer.Name
		local row = Instance.new("Frame")
		row.Name = "PlayerRow_" .. i
		row.Size = UDim2.new(1, 0, 0, 28)
		row.BackgroundColor3 = if isSelf then COLOR_BG_HI else COLOR_BG_ALT
		row.BorderSizePixel = 0
		row.LayoutOrder = i
		row.ZIndex = 23
		row.Parent = gameOverList
		addCorner(row, 4)

		local values = {
			{ text = stats.Name, x = 0.03, w = 0.37, align = Enum.TextXAlignment.Left },
			{ text = tostring(stats.Kills), x = 0.40, w = 0.15, align = Enum.TextXAlignment.Center },
			{ text = tostring(stats.Headshots), x = 0.55, w = 0.15, align = Enum.TextXAlignment.Center },
			{ text = tostring(stats.Revives), x = 0.70, w = 0.15, align = Enum.TextXAlignment.Center },
			{ text = tostring(stats.Downs), x = 0.85, w = 0.15, align = Enum.TextXAlignment.Center },
		}
		for _, col in values do
			local lbl = makeLabel(
				"Cell",
				UDim2.fromScale(col.x, 0),
				UDim2.fromScale(col.w, 1),
				if isSelf then FONT_STRONG else FONT_BODY,
				13,
				if isSelf then COLOR_BRASS else COLOR_TEXT,
				col.align,
				row
			)
			lbl.Text = col.text
			lbl.ZIndex = 24
		end
		table.insert(gameOverRows, row)
	end

	gameOverOverlay.Visible = true
end

function HudController.init()
	gameState = ReplicatedStorage:WaitForChild("GameState")

	local old = playerGui:FindFirstChild("HudGui")
	if old then
		old:Destroy()
	end

	gui = Instance.new("ScreenGui")
	gui.Name = "HudGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.Parent = playerGui

	buildVignette()
	buildTopLeftPanel()
	buildExfilBanner()
	buildSquadPanel()
	buildToastBanner()
	buildBottomLeftPanel()
	buildBottomRightPanel()
	buildPowerupPills()
	buildGameOverModal()
end

function HudController.start()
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

	refreshWavePanel()
	refreshSquadPanel()
	refreshPerks()
	refreshWeaponPanel(WeaponController.getState())
	bindCredits()
	bindCharacter(localPlayer.Character)

	localPlayer.CharacterAdded:Connect(bindCharacter)
	wavePanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateSquadPanelPosition)
	Players.PlayerAdded:Connect(refreshSquadPanel)
	Players.PlayerRemoving:Connect(refreshSquadPanel)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.H then
			triggerScoutHint()
		elseif input.KeyCode == Enum.KeyCode.Q then
			Net.send("UseHeal", "Bandage")
		elseif input.KeyCode == Enum.KeyCode.E then
			Net.send("UseHeal", "FirstAid")
		elseif input.KeyCode == Enum.KeyCode.J then
			toggleChecklistCollapse()
		end
	end)

	for _, attrName in {
		"Round",
		"Phase",
		"ZombiesRemaining",
		"PowerOn",
		"ExfilAvailable",
		"ObjectiveChecklist",
		"CurrentZoneWaveCleared",
		"HintTargetPos",
		"HintTargetLabel",
		"ExfilBellPos",
		"ExfilBossHP",
		"ExfilBossMaxHP",
		"StageDirectorText",
		"TeamCredits",
		"MissionText",
		"MissionEndsAt",
		"ExfilEndsAt",
	} do
		gameState:GetAttributeChangedSignal(attrName):Connect(function()
			if attrName == "Phase" then
				local phase = strAttr(gameState, "Phase", "")
				if phase == "Waiting" or phase == "Intermission" or phase == "Round" then
					gameOverOverlay.Visible = false
				end
			end
			if attrName == "TeamCredits" then
				refreshSquadPanel()
			else
				refreshWavePanel()
			end
		end)
	end

	for _, id in PERK_ORDER do
		localPlayer:GetAttributeChangedSignal("Perk_" .. id):Connect(refreshPerks)
	end

	WeaponController.Changed:Connect(refreshWeaponPanel)

	Net.listen("Notify", function(text: string, kind: Types.NotifyKind?)
		if kind == "Dev" then
			return
		end
		showToast(text, kind)
	end)

	Net.listen("Effect", function(name: Types.EffectName, data: Types.EffectData)
		if name == "Damage" then
			local amount = if data and typeof(data.Amount) == "number" then data.Amount else 25
			vignetteFlashColor = COLOR_CRIMSON
			vignetteFlashAlpha = math.clamp(0.35 + amount * 0.008, 0.35, 0.78)
		elseif name == "Repair" then
			vignetteFlashColor = COLOR_EMERALD
			vignetteFlashAlpha = 0.36
		end
	end)

	Net.listen("GameOver", function(summary: Types.GameOverSummary)
		local phase = strAttr(gameState, "Phase", "")
		if phase == "Victory" or phase == "GameOver" then
			renderGameOver(summary)
		else
			task.delay(0.05, function()
				renderGameOver(summary)
			end)
		end
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		local now = workspace:GetServerTimeNow()
		local clockNow = os.clock()

		local outsideExfilZone, exfilDist = refreshExfilBanner()

		-- break between waves: count down to the next one
		if strAttr(gameState, "Phase", "") == "Intermission" then
			local secs = math.ceil(numAttr(gameState, "NextWaveAt", 0) - now)
			hostilesLabel.Text = if secs > 0 then `Next wave in {secs}s` else "Next wave incoming"
			hostilesLabel.TextColor3 = if secs <= 5 then COLOR_AMBER else COLOR_TEXT
		end

		-- Update [H] Hint cooldown indicator
		if clockNow < hintCooldownUntil then
			local secs = math.ceil(hintCooldownUntil - clockNow)
			hintKeyPill.Text = string.format("Hint %ds", secs)
			hintKeyPill.TextColor3 = COLOR_MUTED
			hintPillStroke.Color = COLOR_STROKE
		else
			hintKeyPill.Text = "Hint  H"
			hintKeyPill.TextColor3 = COLOR_TEAL
			hintPillStroke.Color = COLOR_TEAL
		end

		-- Update 3D Scout Hint / Exfil Return Arrow
		if outsideExfilZone then
			local bellPos = vec3Attr(gameState, "ExfilBellPos", Vector3.new(-36, 9, 155))
			local meters = math.max(1, math.round(exfilDist * 0.28))
			updateScoutArrowVisual(
				true,
				bellPos,
				COLOR_CRIMSON,
				string.format("Fish Pier  %dm", meters)
			)
		elseif clockNow < hintActiveUntil then
			local char = localPlayer.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			local playerPos = if root and root:IsA("BasePart") then root.Position else Vector3.new(150, 8, 100)
			local targetPos: Vector3? = nil
			local arrowColor = COLOR_BRASS
			local arrowTag = ""
			if hintZombieMode and strAttr(gameState, "Phase", "") == "Round" and not boolAttr(gameState, "CurrentZoneWaveCleared") then
				targetPos = findNearestLivingZombiePos(playerPos)
				arrowColor = COLOR_CRIMSON
				arrowTag = "Zombie  "
			end
			if not targetPos then
				targetPos = vec3Attr(gameState, "HintTargetPos", Vector3.new(150, 6.5, 80))
				arrowColor = COLOR_BRASS
				arrowTag = ""
			end
			local dist = ((targetPos :: Vector3) - playerPos).Magnitude
			local meters = math.max(1, math.round(dist * 0.28))
			updateScoutArrowVisual(true, targetPos, arrowColor, string.format("%s%dm", arrowTag, meters))
		else
			updateScoutArrowVisual(false, nil, COLOR_BRASS, "")
		end

		if clockNow - lastSquadRefresh >= 0.15 then
			lastSquadRefresh = clockNow
			refreshSquadPanel()
		end

		-- Health / downed bleed-out bar
		local downed = boolAttr(localPlayer, "Downed")
		if downed then
			local bleedEnds = numAttr(localPlayer, "BleedOutEndsAt", now)
			local remaining = math.max(0, bleedEnds - now)
			local selfRev = boolAttr(localPlayer, "SelfReviving")
			healthTitleLabel.Text = if selfRev then "Second wind" else "Bleeding out"
			healthTitleLabel.TextColor3 = if selfRev then COLOR_BRASS else COLOR_CRIMSON
			healthValueLabel.Text = `{math.ceil(remaining)}s`
			healthValueLabel.TextColor3 = if selfRev then COLOR_BRASS else COLOR_CRIMSON
			local frac = math.clamp(remaining / math.max(1, PlayerConfig.BleedOutTime), 0, 1)
			healthFill.Size = UDim2.fromScale(frac, 1)
			healthFill.BackgroundColor3 = if selfRev then COLOR_BRASS else COLOR_CRIMSON
		else
			local hum = currentHumanoid
			local hp = if hum then math.max(0, hum.Health) else PlayerConfig.BaseMaxHealth
			local maxHp = if hum and hum.MaxHealth > 0 then hum.MaxHealth else PlayerConfig.BaseMaxHealth
			local frac = math.clamp(hp / maxHp, 0, 1)
			local healEnds = numAttr(localPlayer, "HealingUntil", 0)
			if healEnds > now then
				local healing = strAttr(localPlayer, "HealingKind", "")
				healthTitleLabel.Text = string.format("%s %.1fs", if healing == "FirstAid" then "Using first aid" else "Bandaging", healEnds - now)
				healthTitleLabel.TextColor3 = COLOR_EMERALD
			else
				healthTitleLabel.Text = "Health"
				healthTitleLabel.TextColor3 = COLOR_MUTED
			end
			healthValueLabel.Text = tostring(math.ceil(hp))
			healthValueLabel.TextColor3 = COLOR_TEXT
			healthFill.Size = UDim2.fromScale(frac, 1)
			healthFill.BackgroundColor3 = if frac > 0.5
				then COLOR_TEXT
				elseif frac > 0.25 then COLOR_AMBER
				else COLOR_CRIMSON
			healthValueLabel.TextColor3 = if frac > 0.25 then COLOR_TEXT else COLOR_CRIMSON
		end

		local bandages = numAttr(localPlayer, "Bandage", 0)
		local kits = numAttr(localPlayer, "FirstAid", 0)
		suppliesLabel.Text = string.format(
			'Bandages <font family="%s">%d</font>  <font color="#%s">Q</font>      First aid <font family="%s">%d</font>  <font color="#%s">E</font>',
			FONT_DISPLAY.Family, bandages, MUTED_HEX, FONT_DISPLAY.Family, kits, MUTED_HEX
		)

		-- Reload progress bar
		local wState = WeaponController.getState()
		if wState and wState.ReloadingUntil > now then
			reloadBg.Visible = true
			local total = math.max(0.05, wState.ReloadingUntil - reloadStartTime)
			local frac = math.clamp((now - reloadStartTime) / total, 0, 1)
			reloadFill.Size = UDim2.fromScale(frac, 1)
		else
			reloadBg.Visible = false
		end

		-- Powerups countdown pills
		local instaEnds = numAttr(gameState, "InstaKillEndsAt", 0)
		if instaEnds > now then
			instaKillPill.Visible = true
			instaKillLabel.Text = `Insta-kill  {math.ceil(instaEnds - now)}s`
		else
			instaKillPill.Visible = false
		end

		local doubleEnds = numAttr(gameState, "DoublePointsEndsAt", 0)
		if doubleEnds > now then
			doublePointsPill.Visible = true
			doublePointsLabel.Text = `Double credits  {math.ceil(doubleEnds - now)}s`
		else
			doublePointsPill.Visible = false
		end

		-- Vignette flash & downed pulse
		vignetteFlashAlpha = math.max(0, vignetteFlashAlpha - dt * 1.45)
		local targetAlpha = vignetteFlashAlpha
		local targetColor = vignetteFlashColor
		if downed then
			local pulse = 0.22 + 0.16 * (0.5 + 0.5 * math.sin(os.clock() * 5.5))
			if pulse > targetAlpha then
				targetAlpha = pulse
				targetColor = COLOR_CRIMSON
			end
		end

		if targetAlpha > 0.01 then
			local edgeTrans = 1 - targetAlpha
			for _, edge in vignetteEdges do
				edge.frame.Visible = true
				edge.frame.BackgroundColor3 = targetColor
				edge.gradient.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, edgeTrans),
					NumberSequenceKeypoint.new(1, 1),
				})
			end
		else
			for _, edge in vignetteEdges do
				edge.frame.Visible = false
			end
		end
	end)
end

return HudController
