-- Remote access wrapper. Server side creates every remote from Remotes.luau once and routes
-- client->server traffic through a per-player token-bucket rate limiter before any handler runs.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(script.Parent.Remotes)

local FOLDER_NAME = "Remotes"
local IS_SERVER = RunService:IsServer()

local Net = {}

local valid: { [string]: boolean } = {}
for _, name in Remotes.Events do
	valid[name] = true
end

local folder: Folder
if IS_SERVER then
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing then
		existing:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in Remotes.Events do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

local function remote(name: string): RemoteEvent
	assert(valid[name], `Unknown remote "{name}" - add it to Remotes.luau`)
	if IS_SERVER then
		return folder:FindFirstChild(name) :: RemoteEvent
	end
	return folder:WaitForChild(name) :: RemoteEvent
end

-- ===== Server API =====

type Bucket = { tokens: number, last: number }
local buckets: { [Player]: { [string]: Bucket } } = {}

local function allow(player: Player, name: string, rate: number, burst: number): boolean
	local perPlayer = buckets[player]
	if not perPlayer then
		perPlayer = {}
		buckets[player] = perPlayer
	end
	local now = os.clock()
	local bucket = perPlayer[name]
	if not bucket then
		bucket = { tokens = burst, last = now }
		perPlayer[name] = bucket
	end
	bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.last) * rate)
	bucket.last = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

if IS_SERVER then
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
end

export type ListenOptions = { rate: number?, burst: number? }

-- Handle a client->server event. `rate` = sustained calls/second allowed, `burst` = bucket size.
function Net.on(name: string, handler: (Player, ...any) -> (), options: ListenOptions?)
	assert(IS_SERVER, "Net.on is server-only")
	local rate = (options and options.rate) or 10
	local burst = (options and options.burst) or rate
	remote(name).OnServerEvent:Connect(function(player, ...)
		if not allow(player, name, rate, burst) then
			return
		end
		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(`[Net] {name} handler error for {player.Name}: {err}`)
		end
	end)
end

function Net.fire(player: Player, name: string, ...: any)
	assert(IS_SERVER, "Net.fire is server-only")
	remote(name):FireClient(player, ...)
end

function Net.fireAll(name: string, ...: any)
	assert(IS_SERVER, "Net.fireAll is server-only")
	remote(name):FireAllClients(...)
end

-- ===== Client API =====

function Net.send(name: string, ...: any)
	assert(not IS_SERVER, "Net.send is client-only")
	remote(name):FireServer(...)
end

function Net.listen(name: string, handler: (...any) -> ())
	assert(not IS_SERVER, "Net.listen is client-only")
	remote(name).OnClientEvent:Connect(handler)
end

return Net
