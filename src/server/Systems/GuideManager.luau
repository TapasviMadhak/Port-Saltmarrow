--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tags = require(Shared.Tags)
local Economy = require(Shared.Config.Economy)
local Exfil = require(Shared.Config.Exfil)
local GameState = require(script.Parent.GameState)
local MapService = require(script.Parent.MapService)
local EconomyManager = require(script.Parent.EconomyManager)
local WaveManager = require(script.Parent.WaveManager)
local MissionManager = require(script.Parent.MissionManager)
local ZombieAI = require(script.Parent.ZombieAI)

local REFRESH_INTERVAL = 0.25

type Step = {
	label: string,
	done: boolean,
	action: string,
	place: string,
	kind: string,
	goal: string,
	target: Instance?,
}

type Stage = { header: string, steps: { Step } }

local GuideManager = {}

local targetValue: ObjectValue? = nil

local function step(label: string, done: boolean, action: string, place: string, target: Instance?, goal: string?): Step
	return {
		label = label,
		done = done,
		action = action,
		place = place,
		kind = "Go",
		goal = goal or "",
		target = target,
	}
end

local function findTagged(tag: string, accepts: ((Instance) -> boolean)?): Instance?
	for _, inst in CollectionService:GetTagged(tag) do
		if inst:IsDescendantOf(workspace) and (not accepts or accepts(inst)) then
			return inst
		end
	end
	return nil
end

local function findByAttribute(tag: string, attribute: string, value: any): Instance?
	return findTagged(tag, function(inst)
		return inst:GetAttribute(attribute) == value
	end)
end

local function targetPosition(target: Instance): Vector3?
	if target:IsA("BasePart") then
		return target.Position
	elseif target:IsA("Model") then
		local root = target:FindFirstChild("HumanoidRootPart")
		local part = if root and root:IsA("BasePart")
			then root
			else target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)
		return if part then part.Position else nil
	end
	return nil
end

local function waveStep(zone: string): Step
	local remaining = WaveManager.getRemainingCount()
	local left = if remaining == 1 then "1 zombie left" else `{remaining} zombies left`
	local action, place = "Get ready for the wave", "Stay alive to unlock this area"
	if WaveManager.isWaveActive() then
		if WaveManager.waveCountsFor(zone) then
			action, place = "Kill the zombies", `{left}. This unlocks the area.`
		else
			action, place = "Finish this wave, then one more", left
		end
	end
	local result = step("Survive a wave here", WaveManager.isZoneWaveCleared(zone), action, place, nil)
	result.kind = "Wave"
	return result
end

local function moneyStep(result: Step, baseCost: number): Step
	local needed = Economy.teamCost(baseCost, #Players:GetPlayers())
	local held = EconomyManager.getTeamTotal()
	if held < needed then
		result.action = `Earn ${needed - held} more`
		result.place = `{result.label} costs ${needed}. Kill zombies for money.`
		result.kind = "Wave"
		result.target = nil
	else
		result.place = `{result.place} (costs ${needed})`
	end
	return result
end

local function gateStep(toZone: string, label: string, place: string): Step
	local door = findTagged(Tags.Door, function(inst)
		return inst:GetAttribute("ToZone") == toZone
	end)
	local result = step(label, MapService.isZoneUnlocked(toZone), label, place, door, toZone)
	local cost = door and door:GetAttribute("Cost")
	if not result.done and typeof(cost) == "number" and cost > 0 then
		return moneyStep(result, cost)
	end
	return result
end

local function keyStep(keyId: string, action: string, place: string): Step
	return step(action, MapService.hasKey(keyId), action, place, findByAttribute(Tags.ObjectiveKey, "KeyId", keyId), keyId)
end

local function fuseStep(index: number, place: string): Step
	local action = `Take lighthouse fuse {index}`
	return step(action, MissionManager.hasFuse(index), action, place, findByAttribute(Tags.LampFuse, "Index", index))
end

local FUSE_PLACES = {
	"Cannery, on the east conveyor line",
	"Foot of the clock tower on Lantern Row",
	"Keeper's Cottage, on the desk",
}

local function lancePartsStep(): Step
	local progress = MissionManager.getProgress()
	local total = #progress.lanceParts
	local found = progress.lancePartsFound
	local result = step(
		`Find the lance parts ({found} of {total})`,
		found >= total,
		`Find lance part {math.min(found + 1, total)} of {total}`,
		"Beacon Head",
		nil,
		"6"
	)
	for _, partId in progress.lanceParts do
		if not MissionManager.hasLancePart(partId) then
			result.place = MissionManager.getLancePartPlace(partId)
			result.target = findByAttribute(Tags.QuestPart, "PartId", partId)
			break
		end
	end
	return result
end

local function forgeStep(): Step
	local progress = MissionManager.getProgress()
	local result = step(
		"Charge the Storm Forge",
		progress.lanceBuilt,
		"Start the Storm Forge",
		"Foot of the signal mast",
		findTagged(Tags.WeaponBench),
		"6"
	)
	if progress.forgeCharging then
		result.action = "Stay close to the forge"
		result.place = `{math.floor(progress.forgeFraction * 100)}% charged`
		result.kind = "Hold"
	end
	return result
end

local function gatherFusesStep(): Step
	local progress = MissionManager.getProgress()
	for _, index in { 3, 1, 2 } do
		if not MissionManager.hasFuse(index) then
			local result = fuseStep(index, FUSE_PLACES[index])
			result.label = `Collect the fuses ({progress.fusesPickedUp} of 3)`
			result.done = progress.beaconLit
			return result
		end
	end
	return step("Collect the fuses (3 of 3)", true, "", "", nil)
end

local function beaconHeadSteps(): { Step }
	local progress = MissionManager.getProgress()
	local socket = findTagged(Tags.FuseSocket, function(inst)
		return inst:GetAttribute("Filled") ~= true
	end)
	return {
		waveStep("6"),
		lancePartsStep(),
		forgeStep(),
		step("Take your lance", progress.lanceTaken, "Take your Stormglass Lance", "At the Storm Forge", findTagged(Tags.WeaponBench), "6"),
		gatherFusesStep(),
		step("Put the fuses in", progress.fusesInserted >= 3, "Put the fuses in the board", "Lamp Engine House", socket, "6"),
		step("Light the lighthouse", progress.beaconLit, "Pull the lighthouse switch", "Lamp Engine House", findTagged(Tags.LampSwitch), "6"),
	}
end

local function campaignStage(): Stage
	if not MapService.isZoneUnlocked("2") then
		return {
			header = "STAGE 1/6 · FERRY PIER",
			steps = {
				waveStep("1"),
				gateStep("2", "Open the pier gate", "North end of the Ferry Pier"),
			},
		}
	elseif not MapService.isZoneUnlocked("5") then
		return {
			header = "STAGE 2/6 · THE QUAY",
			steps = {
				waveStep("2"),
				keyStep("Key_Boatyard", "Take the Boatyard Key", "Harbourmaster's Office, on the chart table"),
				gateStep("5", "Open the Boatyard gate", "East end of the quay"),
			},
		}
	elseif not MapService.isZoneUnlocked("3") then
		return {
			header = "STAGE 3/6 · BOATYARD",
			steps = {
				waveStep("5"),
				keyStep("Key_Cannery", "Take the bolt cutters", "Boat Shed, on the east workbench"),
				gateStep("3", "Cut open the Cannery gate", "West end of the quay"),
			},
		}
	elseif not MapService.isZoneUnlocked("4") then
		return {
			header = "STAGE 4/6 · CANNERY",
			steps = {
				waveStep("3"),
				step("Turn on the power", MapService.isPowerOn(), "Turn on the power", "Cannery generator room", findTagged(Tags.PowerSwitch), "Power"),
				keyStep("Key_UpperLobby", "Take the Upper Lobby Key", "Cannery, on the foreman's desk"),
				fuseStep(1, FUSE_PLACES[1]),
				gateStep("4", "Open the Kipper Stairs gate", "Next to the Fish Market"),
			},
		}
	elseif not MapService.isZoneUnlocked("6") then
		return {
			header = "STAGE 5/6 · LANTERN ROW",
			steps = {
				waveStep("4"),
				keyStep("Key_Lighthouse", "Take the Lighthouse Key", "Customs House, on the long counter"),
				fuseStep(2, FUSE_PLACES[2]),
				gateStep("6", "Open the Beacon Road gate", "West end of Lantern Row"),
			},
		}
	end
	return { header = "STAGE 6/6 · BEACON HEAD", steps = beaconHeadSteps() }
end

local function evacuationStage(): Stage
	local boarding = GameState.get("ExfilBoarding") == true
	local boss: Model? = nil
	for _, zombie in ZombieAI.getAlive() do
		if ZombieAI.getType(zombie) == "ExfilBoss" then
			boss = zombie
			break
		end
	end
	local bossHealth = GameState.get("ExfilBossHP") or 0
	local bossMax = GameState.get("ExfilBossMaxHP") or 0
	local healthText = if bossMax > 0
		then `Titan health {math.ceil(bossHealth / bossMax * 100)}%`
		else "The Titan is coming"
	return {
		header = "ESCAPE · FISH PIER",
		steps = {
			step("Kill the Dockyard Titan", boarding, "Kill the Dockyard Titan", healthText, boss, "Exfil"),
			step("Board the pilot boat", false, "Get on the pilot boat", "End of the Fish Pier, up the gangway", findTagged(Tags.ExfilBoard), "Exfil"),
		},
	}
end

local function currentStage(): Stage?
	local phase = GameState.get("Phase")
	if phase == "Lobby" then
		return nil
	elseif phase == "Exfil" then
		return evacuationStage()
	elseif phase == "Victory" or phase == "GameOver" then
		return { header = if phase == "Victory" then "ESCAPED" else "MATCH OVER", steps = {} }
	elseif MissionManager.isBeaconLit() then
		local ring = step(
			"Ring the pilot boat bell",
			false,
			"Ring the pilot boat bell",
			"Fish Pier",
			findTagged(Tags.ExfilPoint),
			"Exfil"
		)
		return { header = "ESCAPE · FISH PIER", steps = { moneyStep(ring, Exfil.Cost) } }
	end
	return campaignStage()
end

local function setTarget(target: Instance?)
	local value = targetValue
	if value and value.Value ~= target then
		value.Value = target
	end
end

local function publish(stage: Stage)
	local rows = { stage.header }
	local current: Step? = nil
	for _, entry in stage.steps do
		local state = if entry.done then "1" elseif not current then "0" else "-1"
		if state == "0" then
			current = entry
		end
		table.insert(rows, `{state}:{entry.label}`)
	end

	local target = if current then current.target else nil
	local position = if target then targetPosition(target) else nil
	GameState.set("ObjectiveChecklist", table.concat(rows, "|"))
	GameState.set("GuideAction", if current then current.action else "")
	GameState.set("GuidePlace", if current then current.place else "")
	GameState.set("GuideKind", if current then current.kind else "")
	GameState.set("NextZoneGoal", if current then current.goal else "")
	GameState.set("HintTargetPos", position or Vector3.zero)
	setTarget(target)
	GameState.set("GuideStage", stage.header)
	GameState.set("GuideStepId", if current then `{stage.header}|{current.label}` else "")
end

function GuideManager.refresh()
	local stage = currentStage()
	if stage then
		publish(stage)
	else
		setTarget(nil)
	end
end

function GuideManager.start()
	local folder = ReplicatedStorage:WaitForChild("GameState")
	local value = Instance.new("ObjectValue")
	value.Name = "GuideTarget"
	value.Parent = folder
	targetValue = value
	while true do
		local ok, err = pcall(GuideManager.refresh)
		if not ok then
			warn(`[GuideManager] refresh failed: {err}`)
		end
		task.wait(REFRESH_INTERVAL)
	end
end

return GuideManager
