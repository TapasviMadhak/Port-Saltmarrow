--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Platform = require(Shared.Platform)
local UiTheme = require(Shared.UiTheme)

local C = UiTheme.Color

local DIALOG_WIDTH = 360
local CODE_LENGTH = 5
local REFERENCE_HEIGHT = 440

local localPlayer = Players.LocalPlayer :: Player
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local PartyController = {}

local gameState: Instance
local gui: ScreenGui
local opener: TextButton
local dimmer: Frame
local panel: Frame
local panelScale: UIScale
local createButton: TextButton
local createNote: TextLabel
local joinRow: Frame
local codeBox: TextBox
local codeBig: TextLabel
local codeNote: TextLabel
local statusLabel: TextLabel
local isOpen = false

local function partyCode(): string
	local value = gameState:GetAttribute("PartyCode")
	return if typeof(value) == "string" then value else ""
end

local function inLobby(): boolean
	return gameState:GetAttribute("Phase") == "Lobby"
end

local function label(name: string, text: string, font: Font, size: number, color: Color3, order: number): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.Size = UDim2.new(1, 0, 0, 0)
	item.AutomaticSize = Enum.AutomaticSize.Y
	item.BackgroundTransparency = 1
	item.FontFace = font
	item.TextSize = size
	item.TextColor3 = color
	item.TextWrapped = true
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.Text = text
	item.LayoutOrder = order
	item.Parent = panel
	return item
end

local function button(name: string, text: string, parent: Instance): TextButton
	local item = Instance.new("TextButton")
	item.Name = name
	item.AutoButtonColor = true
	item.Modal = true
	item.BackgroundColor3 = C.TarLight
	item.BorderSizePixel = 0
	item.FontFace = UiTheme.Font.Strong
	item.TextSize = 17
	item.TextColor3 = C.Sailcloth
	item.Text = text
	item.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = item

	local stroke = Instance.new("UIStroke")
	stroke.Color = C.Seam
	stroke.Thickness = 1
	stroke.Transparency = 0.3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = item
	return item
end

local function openerText(): string
	local code = partyCode()
	local keyHint = if Platform.isTouch() then "" else "  (P)"
	if code ~= "" then
		return `Party {code}{keyHint}`
	end
	return `Party{keyHint}`
end

local function refreshOpener()
	opener.Visible = inLobby() and not isOpen
	opener.Text = openerText()
	local touch = Platform.isTouch()
	opener.Size = if touch then UDim2.fromOffset(132, 46) else UDim2.fromOffset(128, 38)
end

local function refreshPanel()
	local code = partyCode()
	local inParty = code ~= ""
	createButton.Visible = not inParty
	createNote.Visible = not inParty
	joinRow.Visible = not inParty
	codeBig.Visible = inParty
	codeNote.Visible = inParty
	codeBig.Text = code
end

local function fitPanel()
	local camera = workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else REFERENCE_HEIGHT
	panelScale.Scale = math.clamp(height / REFERENCE_HEIGHT, 0.6, 1)
end

local function setOpen(open: boolean)
	if open and not inLobby() then
		return
	end
	isOpen = open
	dimmer.Visible = open
	UserInputService.MouseIconEnabled = open
	if open then
		statusLabel.Text = ""
		refreshPanel()
		fitPanel()
	else
		codeBox:ReleaseFocus()
	end
	refreshOpener()
end

local function submitJoin()
	local text = codeBox.Text
	statusLabel.TextColor3 = C.Driftwood
	statusLabel.Text = "Checking the code..."
	Net.send("JoinParty", text)
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "PartyGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30
	gui.Parent = playerGui

	opener = button("Opener", "Party", gui)
	opener.Modal = false
	opener.AnchorPoint = Vector2.new(1, 0.5)
	opener.Position = UDim2.new(1, -16, 0.58, 0)
	opener.BackgroundTransparency = 0.15
	opener.Visible = false

	dimmer = Instance.new("Frame")
	dimmer.Name = "Dimmer"
	dimmer.Size = UDim2.fromScale(1, 1)
	dimmer.BackgroundColor3 = Color3.new(0, 0, 0)
	dimmer.BackgroundTransparency = 0.45
	dimmer.BorderSizePixel = 0
	dimmer.Active = true
	dimmer.Visible = false
	dimmer.Parent = gui

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(DIALOG_WIDTH, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = C.Tar
	panel.BackgroundTransparency = 0.03
	panel.BorderSizePixel = 0
	panel.Parent = dimmer

	panelScale = Instance.new("UIScale")
	panelScale.Parent = panel

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = panel

	local outline = Instance.new("UIStroke")
	outline.Color = C.Seam
	outline.Thickness = 1
	outline.Transparency = 0.4
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 16)
	padding.PaddingBottom = UDim.new(0, 16)
	padding.PaddingLeft = UDim.new(0, 16)
	padding.PaddingRight = UDim.new(0, 16)
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 10)
	layout.Parent = panel

	label("Title", "Play with friends", UiTheme.Font.Display, 22, C.Signal, 1)

	createButton = button("Create", "Create a party", panel)
	createButton.Size = UDim2.new(1, 0, 0, 42)
	createButton.LayoutOrder = 2

	createNote = label(
		"CreateNote",
		`You get a {CODE_LENGTH}-character code. Friends enter it here to join you, up to 4 players.`,
		UiTheme.Font.Body,
		15,
		C.Driftwood,
		3
	)

	joinRow = Instance.new("Frame")
	joinRow.Name = "JoinRow"
	joinRow.Size = UDim2.new(1, 0, 0, 42)
	joinRow.BackgroundTransparency = 1
	joinRow.LayoutOrder = 4
	joinRow.Parent = panel

	codeBox = Instance.new("TextBox")
	codeBox.Name = "Code"
	codeBox.Size = UDim2.new(1, -100, 1, 0)
	codeBox.BackgroundColor3 = C.TarLight
	codeBox.BorderSizePixel = 0
	codeBox.FontFace = UiTheme.Font.Heavy
	codeBox.TextSize = 20
	codeBox.TextColor3 = C.Sailcloth
	codeBox.PlaceholderText = "Enter a code"
	codeBox.PlaceholderColor3 = C.Driftwood
	codeBox.ClearTextOnFocus = false
	codeBox.Text = ""
	codeBox.Parent = joinRow

	local boxCorner = Instance.new("UICorner")
	boxCorner.CornerRadius = UDim.new(0, 4)
	boxCorner.Parent = codeBox

	local joinButton = button("Join", "Join", joinRow)
	joinButton.AnchorPoint = Vector2.new(1, 0)
	joinButton.Position = UDim2.fromScale(1, 0)
	joinButton.Size = UDim2.new(0, 90, 1, 0)

	codeBig = label("CodeBig", "", UiTheme.Font.Display, 46, C.Signal, 2)
	codeBig.TextXAlignment = Enum.TextXAlignment.Center
	codeNote = label(
		"CodeNote",
		"Share this code. Friends press the Party button in the lobby and type it in. Up to 4 players.",
		UiTheme.Font.Body,
		15,
		C.Sailcloth,
		3
	)

	statusLabel = label("Status", "", UiTheme.Font.Strong, 15, C.Driftwood, 5)

	local closeButton = button("Close", "Close", panel)
	closeButton.Size = UDim2.new(1, 0, 0, 40)
	closeButton.LayoutOrder = 6

	opener.Activated:Connect(function()
		setOpen(true)
	end)
	closeButton.Activated:Connect(function()
		setOpen(false)
	end)
	createButton.Activated:Connect(function()
		statusLabel.TextColor3 = C.Driftwood
		statusLabel.Text = "Making a private server..."
		Net.send("CreateParty")
	end)
	joinButton.Activated:Connect(submitJoin)
	codeBox.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			submitJoin()
		end
	end)
end

function PartyController.init()
	gameState = ReplicatedStorage:WaitForChild("GameState")
	build()

	Net.listen("PartyStatus", function(text: string, ok: boolean)
		statusLabel.TextColor3 = if ok then C.SeaGlass else C.Flag
		statusLabel.Text = text
		refreshPanel()
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or input.KeyCode ~= Enum.KeyCode.P or not inLobby() then
			return
		end
		setOpen(not isOpen)
	end)

	gameState:GetAttributeChangedSignal("Phase"):Connect(function()
		if isOpen and not inLobby() then
			setOpen(false)
		end
		refreshOpener()
	end)
	gameState:GetAttributeChangedSignal("PartyCode"):Connect(function()
		refreshPanel()
		refreshOpener()
	end)
	Platform.Changed:Connect(refreshOpener)

	refreshPanel()
	refreshOpener()
end

return PartyController
