-- Studio-only link between a running playtest and the local relay (tools/bridge.mjs), so the CLI
-- can read the game's output and drive it without the MCP plugin (whose play-session copies don't
-- connect in this Studio). Does nothing outside Studio or when HttpService.HttpEnabled is off.
--   game -> relay : POST /log    batched LogService lines (server + forwarded client warnings/errors)
--   relay -> game : GET  /cmd    next queued command line, run through DevCommands.execute
--   game -> relay : POST /result reply for that command
-- Extra bridge-only commands: "stop" ends the playtest, "status" prints a state summary.
local HttpService = game:GetService("HttpService")
local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local DevCommands = require(script.Parent.DevCommands)
local GameState = require(script.Parent.GameState)
local ZombieAI = require(script.Parent.ZombieAI)

local RELAY = "http://localhost:58790"
local POLL_INTERVAL = 0.5
local MAX_BATCH = 200

local StudioBridge = {}

local buffer: { { t: number, kind: string, msg: string } } = {}
local enabled = false

local KIND = {
	[Enum.MessageType.MessageOutput] = "out",
	[Enum.MessageType.MessageInfo] = "info",
	[Enum.MessageType.MessageWarning] = "warn",
	[Enum.MessageType.MessageError] = "error",
}

local function push(kind: string, msg: string)
	if #buffer < MAX_BATCH * 5 then
		table.insert(buffer, { t = os.clock(), kind = kind, msg = msg })
	end
end

local function request(method: string, path: string, body: any?): (boolean, any)
	return pcall(function()
		local response = HttpService:RequestAsync({
			Url = RELAY .. path,
			Method = method,
			Headers = { ["Content-Type"] = "application/json" },
			Body = if body ~= nil then HttpService:JSONEncode(body) else nil,
		})
		return response
	end)
end

local function statusText(): string
	local parts = {
		`round={GameState.get("Round")}`,
		`phase={GameState.get("Phase")}`,
		`zombies={ZombieAI.getAliveCount()}`,
		`remaining={GameState.get("ZombiesRemaining")}`,
		`zones={GameState.get("UnlockedZones")}`,
	}
	for _, p in Players:GetPlayers() do
		local ls = p:FindFirstChild("leaderstats")
		local humanoid = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		table.insert(
			parts,
			`{p.Name}: credits={ls and ls:FindFirstChild("Credits") and (ls :: any).Credits.Value} kills={ls and ls:FindFirstChild(
				"Kills"
			) and (ls :: any).Kills.Value} hp={humanoid and math.floor(humanoid.Health)}`
		)
	end
	return table.concat(parts, " | ")
end

local function runCommand(line: string): string
	local lower = string.lower(line)
	if lower == "stop" then
		task.delay(0.5, function()
			pcall(function()
				game:GetService("StudioTestService"):EndTest("stopped_by_bridge")
			end)
		end)
		return "stopping playtest"
	elseif lower == "status" then
		return statusText()
	end
	local player = Players:GetPlayers()[1]
	if not player then
		return "no player in the session yet"
	end
	return DevCommands.execute(player, line)
end

function StudioBridge.init()
	enabled = RunService:IsStudio() and RunService:IsRunning() and HttpService.HttpEnabled
	if not enabled then
		return
	end
	LogService.MessageOut:Connect(function(message, messageType)
		push(KIND[messageType] or "out", message)
	end)
	-- Client warnings/errors arrive through the ClientLog remote (sent by DevController in Studio).
	Net.on("ClientLog", function(player, kind, message)
		if typeof(kind) == "string" and typeof(message) == "string" then
			push(kind, `[client:{player.Name}] {string.sub(message, 1, 500)}`)
		end
	end, { rate = 20, burst = 40 })
end

function StudioBridge.start()
	if not enabled then
		return
	end
	local reportedFailure = false
	while true do
		task.wait(POLL_INTERVAL)
		if #buffer > 0 then
			local batch = table.move(buffer, 1, math.min(#buffer, MAX_BATCH), 1, {})
			local ok, response = request("POST", "/log", batch)
			if ok and response.Success then
				for _ = 1, #batch do
					table.remove(buffer, 1)
				end
				reportedFailure = false
			elseif not reportedFailure then
				reportedFailure = true
				-- print, not warn, and only once: this line itself goes into the buffer
				print(`[StudioBridge] relay unreachable ({if ok then response.StatusCode else response}); is tools/bridge.mjs running?`)
			end
		end
		local ok, response = request("GET", "/cmd")
		if ok and response.Success and response.StatusCode == 200 and response.Body ~= "" then
			local decoded = HttpService:JSONDecode(response.Body)
			local reply = runCommand(tostring(decoded.line))
			request("POST", "/result", { id = decoded.id, text = reply })
		end
	end
end

return StudioBridge
