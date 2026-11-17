--!strict
-- Gated cheat commands for testing a live playtest (requiring modules from the command bar or
-- MCP makes a separate copy of each module, so it can't poke the running game).
-- Only active when RunService:IsStudio(); in a live server the remote is ignored entirely.
-- Sent by the client DevController console (F8 in Studio playtests).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Weapons = require(Shared.Config.Weapons)
local Perks = require(Shared.Config.Perks)
local PowerUps = require(Shared.Config.PowerUps)
local Zombies = require(Shared.Config.Zombies)
local Tags = require(Shared.Tags)
local MapService = require(script.Parent.MapService)
local EconomyManager = require(script.Parent.EconomyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local ZombieAI = require(script.Parent.ZombieAI)
local WaveManager = require(script.Parent.WaveManager)
local WeaponSystem = require(script.Parent.WeaponSystem)
local InteractionManager = require(script.Parent.InteractionManager)
local DropManager = require(script.Parent.DropManager)
local MissionManager = require(script.Parent.MissionManager)
local EscapeManager = require(script.Parent.EscapeManager)
local LobbyManager = require(script.Parent.LobbyManager)
local SupplyManager = require(script.Parent.SupplyManager)

local DevCommands = {}

local HELP =
	"credits/cash <n> | round <n> | weapon/give <id> [up] | upgrade | perk <id> | power | unlock | drop <type> | quest <keys|strongroom|forge|lance|light|all> | start (leave the lobby) | exfil | tp <zone> | killall | spawn <type> | heal | down | revive | god | bot"

local TELEPORTS: { [string]: Vector3 } = {
	["1"] = Vector3.new(150, 8, 100),
	zone1 = Vector3.new(150, 8, 100),
	ferry = Vector3.new(186, 11, 128),
	["2"] = Vector3.new(60, 8, 50),
	zone2 = Vector3.new(60, 8, 50),
	quay = Vector3.new(60, 8, 50),
	exfil = Vector3.new(-36, 8, 145),
	["3"] = Vector3.new(-184, 8.5, 90),
	zone3 = Vector3.new(-184, 8.5, 90),
	cannery = Vector3.new(-160, 8.5, 110),
	["4"] = Vector3.new(74, 18.5, -45),
	zone4 = Vector3.new(74, 18.5, -45),
	row = Vector3.new(60, 18.5, -15),
	strongroom = Vector3.new(172, 18.5, -52),
	["5"] = Vector3.new(230, 8, 40),
	zone5 = Vector3.new(230, 8, 40),
	boatyard = Vector3.new(250, 8.5, -20),
	["6"] = Vector3.new(-240, 38, -30),
	zone6 = Vector3.new(-240, 38, -30),
	lighthouse = Vector3.new(-240, 38, -30),
	engine = Vector3.new(-270, 38.5, 22),
	forge = Vector3.new(-276, 40, -36),
}

local function reply(player: Player, text: string)
	local kind: Types.NotifyKind = "Dev"
	Net.fire(player, "Notify", text, kind)
end

local function giveCredits(player: Player, args: { string }): string
	local n = tonumber(args[1]) or 10000
	EconomyManager.add(player, n, "Dev", true)
	return `+{n} credits`
end

local function giveWeapon(player: Player, args: { string }): string
	local id = args[1]
	if not id or not Weapons[id] then
		local ids = {}
		for key in Weapons do
			table.insert(ids, key)
		end
		table.sort(ids)
		return "weapons: " .. table.concat(ids, ", ")
	end
	WeaponSystem.giveWeapon(player, id, args[2] == "up")
	return `gave {id}{if args[2] == "up" then " (upgraded)" else ""}`
end

local COMMANDS: { [string]: (Player, { string }) -> string } = {
	credits = giveCredits,
	cash = giveCredits,
	round = function(_, args)
		local n = tonumber(args[1])
		if not n then
			return "usage: round <n>"
		end
		WaveManager.setNextRound(n)
		ZombieAI.killAll(nil)
		return `next round will be {math.floor(n)}`
	end,
	weapon = giveWeapon,
	give = giveWeapon,
	upgrade = function(player)
		local id = WeaponSystem.getCurrent(player)
		if not id then
			return "no weapon equipped"
		end
		if not WeaponSystem.upgradeCurrent(player) then
			return `{id} already upgraded`
		end
		return `upgraded {id} to {Weapons[id].Upgrade.DisplayName}`
	end,
	perk = function(player, args)
		local id = args[1]
		if not id or not Perks[id] then
			local ids = {}
			for key in Perks do
				table.insert(ids, key)
			end
			table.sort(ids)
			return "perks: " .. table.concat(ids, ", ")
		end
		player:SetAttribute("Perk_" .. id, true)
		PlayerStateManager.refreshStats(player)
		WeaponSystem.sendState(player)
		return `perk {id} on`
	end,
	power = function()
		MapService.setPower(true)
		return "power on"
	end,
	unlock = function()
		MapService.setPower(true)
		MapService.grantAllKeys()
		local zones: { [string]: boolean } = {
			["1"] = true,
			["2"] = true,
			["3"] = true,
			["4"] = true,
			["5"] = true,
			["6"] = true,
		}
		local map = MapService.getMap()
		if map then
			for _, d in map:GetDescendants() do
				for _, attr in { "ZoneId", "Zone", "FromZone", "ToZone" } do
					local z = d:GetAttribute(attr)
					if typeof(z) == "string" and z ~= "" then
						zones[z] = true
					end
				end
			end
		end
		for zone in zones do
			MapService.unlockZone(zone)
		end
		WaveManager.markAllZoneWavesCleared()
		InteractionManager.openAllDoors()
		return "power on + all zones, keys & barriers unlocked"
	end,
	drop = function(player, args)
		local dropType = args[1] or "MaxAmmo"
		if not PowerUps.Types[dropType] then
			local ids = {}
			for key in PowerUps.Types do
				table.insert(ids, key)
			end
			table.sort(ids)
			return "drops: " .. table.concat(ids, ", ")
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local pos = if root and root:IsA("BasePart")
			then root.Position + root.CFrame.LookVector * 6
			else Vector3.new(186, 10, 128)
		DropManager.spawnDrop(dropType, pos)
		return `spawned drop {dropType}`
	end,
	quest = function(player, args)
		WaveManager.markAllZoneWavesCleared()
		return MissionManager.completeStep(args[1] or "all", player)
	end,
	exfil = function(player)
		return EscapeManager.forceStart(player)
	end,
	tp = function(player, args)
		local key = string.lower(args[1] or "")
		local target = TELEPORTS[key]
		if not target then
			return "tp targets: 1..6, ferry, quay, exfil, cannery, row, strongroom, boatyard, lighthouse, engine, forge"
		end
		local character = player.Character
		if not character then
			return "no character"
		end
		character:PivotTo(CFrame.new(target))
		return `teleported to {key}`
	end,
	cam = function(player) -- toggles a third-person camera, for checking poses and models
		local third = player.CameraMode == Enum.CameraMode.LockFirstPerson
		player.CameraMode = if third then Enum.CameraMode.Classic else Enum.CameraMode.LockFirstPerson
		player.CameraMinZoomDistance = if third then 10 else 0.5
		return if third then "third person" else "first person"
	end,
	use = function(player, args) -- same path as the Q / E keys
		SupplyManager.use(player, args[1] or "Bandage")
		return `using {args[1] or "Bandage"}`
	end,
	start = function()
		if not LobbyManager.isLobby() then
			return "not in the lobby"
		end
		LobbyManager.forceStart()
		return "sailing"
	end,
	killall = function()
		ZombieAI.killAll(nil)
		return "killed all zombies"
	end,
	spawn = function(player, args)
		local typeName = args[1] or "Walker"
		if not Zombies.Types[typeName] then
			return "types: Walker, Hellhound, Brute, HVT, ExfilBoss"
		end
		local points = MapService.getActive(Tags.SpawnPoint)
		if #points == 0 then
			return "no active spawn point"
		end
		local point = points[math.random(1, #points)]
		if not point or not point:IsA("BasePart") then
			return "no active spawn point"
		end
		local zombie = ZombieAI.spawn(typeName, math.max(1, WaveManager.getRound()), point)
		return if zombie then `spawned {typeName} (not counted in the round)` else "spawn failed"
	end,
	god = function(player)
		local on = player:GetAttribute("DevGod") ~= true
		player:SetAttribute("DevGod", on)
		return `god mode {if on then "on" else "off"}`
	end,
	-- Client auto-aims at the nearest zombie and fires through the real FireWeapon path (DevController).
	bot = function(player)
		local on = player:GetAttribute("DevBot") ~= true
		player:SetAttribute("DevBot", on)
		return `aim bot {if on then "on" else "off"}`
	end,
	heal = function(player)
		local humanoid = PlayerStateManager.getHumanoid(player)
		if humanoid then
			humanoid.Health = humanoid.MaxHealth
		end
		return "healed"
	end,
	down = function(player)
		if PlayerStateManager.enterDowned(player) then
			return "player downed"
		end
		return "cannot down player"
	end,
	revive = function(player)
		if PlayerStateManager.revive(player, player) then
			return "player revived"
		end
		return "player is not downed"
	end,
}

-- Runs one command line as `player` and returns the reply text. Studio only.
-- Also used by StudioBridge for commands sent from the command line.
function DevCommands.execute(player: Player, line: string): string
	if not RunService:IsStudio() then
		return "dev commands are Studio-only"
	end
	local raw = string.split(line, " ") -- config ids are case-sensitive, so keep original casing
	local name = string.lower(table.remove(raw, 1) or "")
	local command = COMMANDS[name]
	if not command then
		return HELP
	end
	local ok, result = pcall(command, player, raw)
	return if ok then tostring(result) else `error: {result}`
end

function DevCommands.init()
	Net.on("DevCommand", function(player, line)
		if not RunService:IsStudio() or typeof(line) ~= "string" or #line > 200 then
			return
		end
		reply(player, DevCommands.execute(player, line))
	end, { rate = 4, burst = 4 })

	if RunService:IsStudio() then
		Players.PlayerAdded:Connect(function(player)
			reply(player, "Dev console: press F8")
		end)
	end
end

return DevCommands
