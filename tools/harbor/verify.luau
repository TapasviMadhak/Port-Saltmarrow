-- Map verification for workspace.SaltmarrowMap: tag/attribute completeness, per-zone spawns, the zone
-- graph, tier heights, every spawn standing on something, and instance counts per zone.
-- Run: node tools/run-luau.mjs tools/harbor/verify.luau
local CollectionService = game:GetService("CollectionService")
local root = workspace:FindFirstChild("SaltmarrowMap")
assert(root, "SaltmarrowMap missing")

local problems = {}
local function problem(msg: string)
	table.insert(problems, msg)
end
local function tagged(tag: string): { Instance }
	local out = {}
	for _, inst in CollectionService:GetTagged(tag) do
		if inst:IsDescendantOf(root) then
			table.insert(out, inst)
		end
	end
	return out
end

local REQUIRED = {
	ZombieSpawn = { "ZoneId" },
	BuyableDoor = { "Cost", "FromZone", "ToZone" },
	WallBuy = { "WeaponName", "Cost" },
	PerkMachine = { "PerkType", "Cost" },
	UpgradeStation = { "Cost" },
	Barricade = { "ZoneId", "MaxPlanks" },
	CodeClue = { "DigitIndex" },
	QuestPart = { "PartId" },
	LampFuse = { "Index" },
	FuseSocket = { "Index" },
	ExfilPoint = { "Cost" },
	ObjectiveKey = { "KeyId", "ZoneId" },
	MedSupply = { "Kind", "ZoneId" },
}
local ALL_TAGS = {
	"ZombieSpawn", "Barricade", "BuyableDoor", "WallBuy", "PerkMachine", "MysteryBoxSpot", "UpgradeStation",
	"PowerSwitch", "AmmoCache", "LootChest", "CodeClue", "Keypad", "StrongroomDoor", "QuestPart", "WeaponBench",
	"LampFuse", "FuseSocket", "LampSwitch", "BeaconLamp", "ExfilPoint", "LoreNote", "PlayerBound", "ObjectiveKey", "MedSupply", "LobbySpawn", "LobbyBoarding", "LobbyBell",
}
local line = {}
for _, tag in ALL_TAGS do
	local list = tagged(tag)
	table.insert(line, `{tag}={#list}`)
	if #list == 0 then
		problem("no instances tagged " .. tag)
	end
	for _, inst in list do
		for _, attr in REQUIRED[tag] or {} do
			if inst:GetAttribute(attr) == nil then
				problem(`{inst:GetFullName()} ({tag}) missing attribute {attr}`)
			end
		end
	end
end
print("TAGS " .. table.concat(line, " "))
assert(#tagged("BuyableDoor") == 5, `expected 5 BuyableDoor, got {#tagged("BuyableDoor")}`)
assert(#tagged("ObjectiveKey") == 4, `expected 4 ObjectiveKey, got {#tagged("ObjectiveKey")}`)

local ZONES = { "1", "2", "3", "4", "5", "6" }
local perZone: { [string]: number } = {}
for _, s in tagged("ZombieSpawn") do
	local z = tostring(s:GetAttribute("ZoneId"))
	perZone[z] = (perZone[z] or 0) + 1
end
local zl = {}
for _, z in ZONES do
	table.insert(zl, `{z}:{perZone[z] or 0}`)
	if (perZone[z] or 0) < 4 then
		problem(`zone {z} has only {perZone[z] or 0} ZombieSpawns`)
	end
end
print("SPAWNS per zone " .. table.concat(zl, " "))

local edges: { [string]: { string } } = {}
for _, d in tagged("BuyableDoor") do
	local from, to = d:GetAttribute("FromZone"), d:GetAttribute("ToZone")
	edges[from] = edges[from] or {}
	edges[to] = edges[to] or {}
	table.insert(edges[from], to)
	table.insert(edges[to], from)
	print(`DOOR {d.Name}: {from} <-> {to} cost {d:GetAttribute("Cost")}`)
	if not (d :: Model).PrimaryPart then
		problem(d.Name .. " has no PrimaryPart blocker")
	end
end
local seen, queue = { ["1"] = true }, { "1" }
while #queue > 0 do
	local z = table.remove(queue, 1)
	for _, n in edges[z] or {} do
		if not seen[n] then
			seen[n] = true
			table.insert(queue, n)
		end
	end
end
for _, z in ZONES do
	if not seen[z] then
		problem("zone " .. z .. " unreachable from spawn")
	end
end
for _, w in tagged("WallBuy") do
	if not w:FindFirstChild("Weapon") then
		problem(w:GetFullName() .. " has no weapon mesh")
	end
end
local perks = {}
for _, p in tagged("PerkMachine") do
	table.insert(perks, `{p:GetAttribute("PerkType")}@{p:GetAttribute("ZoneId")}`)
end
print("PERKS " .. table.concat(perks, " "))

-- walkable surface height (ignores invisible bounds/blockers)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local ignore = {}
for _, d in root:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency >= 1 or not d.CanCollide) then
		table.insert(ignore, d)
	end
end
params.FilterDescendantsInstances = ignore
params.IgnoreWater = true
local function surfaceAt(x: number, z: number, fromY: number?): number?
	local y0 = fromY or 300
	local hit = workspace:Raycast(Vector3.new(x, y0, z), Vector3.new(0, -y0 - 60, 0), params)
	return hit and math.floor(hit.Position.Y * 10) / 10
end
local probes = {
	{ "Ferry foredeck / spawn (7)", 186, 128, 12 },
	{ "Ferry saloon floor (7.4)", 195, 153, 12 },
	{ "Gangway mid (~5.5)", 174.5, 130, 12 },
	{ "Ferry pier (4)", 150, 100, 12 },
	{ "Terminal floor (4.4)", 142, 135, 10 },
	{ "Quay (4)", 60, 50 },
	{ "Fish pier (4)", -40, 120 },
	{ "Fish market floor (4.3)", -40, 18, 12 },
	{ "Tavern taproom (4.4)", 60, 23, 9 },
	{ "Tavern loft (14)", 60, 23, 20 },
	{ "Tavern stairs mid (~9)", 61, 11.5, 20 },
	{ "Gull Steps mid (~9)", 142, 18, 30 },
	{ "Kipper Stairs mid (~9)", -9, 18, 30 },
	{ "Cannery wharf (4)", -180, 45 },
	{ "Cannery floor (4.4)", -184, 90, 12 },
	{ "Stair yard (4)", -124, 16, 12 },
	{ "Cliff Stairs mid (~19)", -165, 25, 60 },
	{ "Lantern Row (14)", 60, -15 },
	{ "Clock Square (14.2)", 74, -45 },
	{ "Customs House floor (14.4)", 160, -48, 22 },
	{ "Mission floor (14.4)", -21, -52, 22 },
	{ "Cooper's Yard (14.1)", -80, -58 },
	{ "Boatyard (4)", 230, 40 },
	{ "Boat shed floor (4.4)", 250, -20, 12 },
	{ "Ropewalk Stairs mid (~9)", 211, -30, 30 },
	{ "Slipway mid (~0.5)", 262, 91, 12 },
	{ "Beacon Road mid (~24)", -160, -20 },
	{ "Beacon Head (34)", -240, -30 },
	{ "Overlook (34)", -165, 5 },
	{ "Engine house floor (34.4)", -270, 22, 42 },
	{ "Cottage floor (34.4)", -230, -100, 42 },
}
for _, p in probes do
	print(`HEIGHT {p[1]}: {surfaceAt(p[2], p[3], p[4])}`)
end

-- every zombie spawn must stand on a surface (not hang over water or inside a solid)
for _, s in tagged("ZombieSpawn") do
	local pos = (s :: BasePart).Position
	local hit = workspace:Raycast(pos, Vector3.new(0, -8, 0), params)
	if not hit then
		problem(`{s.Name} has no floor within 8 studs below it`)
	end
	local up = workspace:Raycast(pos + Vector3.new(0, 0.6, 0), Vector3.new(0, 4.5, 0), params)
	if up then
		problem(`{s.Name} has only {math.floor((up.Position.Y - pos.Y) * 10) / 10} studs of headroom ({up.Instance.Name})`)
	end
end

local counts = {}
local total = 0
for _, zone in root:GetChildren() do
	local n = #zone:GetDescendants()
	total += n
	table.insert(counts, `{zone.Name}={n}`)
end
print(`INSTANCES {table.concat(counts, " ")} total={total}`)
print(if #problems == 0 then "VERIFY OK" else "PROBLEMS:\n  " .. table.concat(problems, "\n  "))
