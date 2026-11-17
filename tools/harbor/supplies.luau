-- Healing supply crates (tag MedSupply, Kind = "Bandage" | "FirstAid") spread across all six zones.
-- Each spot is dropped onto whatever floor/table is below it, so rebuilding a zone never leaves one floating.
-- SupplyManager hands them out and restocks them. Run: node tools/harbor/build.mjs supplies
local root = L.root()
local old = root:FindFirstChild("Supplies")
if old then
	old:Destroy()
end
local folder = L.folder(root, "Supplies")
local M, H = L.M, L.H
local GREEN = Color3.fromRGB(58, 104, 72)

-- { x, z, zone, kind, search-from height }
local SPOTS = {
	{ 146, 104, "1", "Bandage", 20 }, -- ferry pier, by the bollards
	{ 144, 138, "1", "FirstAid", 12 }, -- ferry terminal
	{ 64, 46, "2", "Bandage", 20 }, -- the quay
	{ 56, 26, "2", "FirstAid", 10 }, -- tavern taproom
	{ -36, 22, "2", "Bandage", 12 }, -- fish market
	{ 226, 44, "5", "Bandage", 20 }, -- boatyard
	{ 254, -18, "5", "FirstAid", 12 }, -- boat shed
	{ -176, 48, "3", "Bandage", 20 }, -- cannery wharf
	{ -180, 86, "3", "FirstAid", 12 }, -- cannery floor
	{ 56, -12, "4", "Bandage", 40 }, -- Lantern Row
	{ 156, -44, "4", "FirstAid", 22 }, -- Customs House
	{ -17, -48, "4", "Bandage", 22 }, -- the Mission
	{ -268, 24, "6", "FirstAid", 42 }, -- lamp engine house
	{ -226, -96, "6", "Bandage", 42 }, -- keeper's cottage
	{ -240, -30, "6", "Bandage", 60 }, -- headland
}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { folder }

local function floorAt(x: number, z: number, from: number): number?
	local hit = workspace:Raycast(Vector3.new(x, from, z), Vector3.new(0, -from - 10, 0), params)
	while hit and (hit.Instance.Transparency >= 1 or not hit.Instance.CanCollide) do
		local y = hit.Position.Y - 0.05
		hit = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, -y - 10, 0), params)
	end
	return hit and hit.Position.Y
end

local placed = 0
for i, s in SPOTS do
	local x, z, zone, kind = s[1], s[2], s[3], s[4]
	local y = floorAt(x, z, s[5])
	if not y then
		warn(`supplies: no floor under spot {i} ({x}, {z})`)
		continue
	end
	local m = L.model(folder, `MedSupply_{kind}_{i}`)
	local face = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad((i * 47) % 360), 0)
	if kind == "FirstAid" then
		-- green tin with a white cross on the lid and the front
		m.PrimaryPart = L.box(m, "Case", face * CFrame.new(0, 0.6, 0), Vector3.new(2.2, 1.2, 1.5), M.Metal, GREEN)
		L.box(m, "Handle", face * CFrame.new(0, 1.3, 0), Vector3.new(0.9, 0.18, 0.18), M.Metal, H.iron)
		L.box(m, "CrossA", face * CFrame.new(0, 1.21, 0), Vector3.new(0.9, 0.04, 0.28), M.Fabric, H.whitewash, { CanCollide = false })
		L.box(m, "CrossB", face * CFrame.new(0, 1.21, 0), Vector3.new(0.28, 0.04, 0.9), M.Fabric, H.whitewash, { CanCollide = false })
		L.box(m, "FrontA", face * CFrame.new(0, 0.6, -0.76), Vector3.new(0.7, 0.22, 0.04), M.Fabric, H.whitewash, { CanCollide = false })
		L.box(m, "FrontB", face * CFrame.new(0, 0.6, -0.76), Vector3.new(0.22, 0.7, 0.04), M.Fabric, H.whitewash, { CanCollide = false })
	else
		-- a slatted crate of bandage rolls
		m.PrimaryPart = L.box(m, "Crate", face * CFrame.new(0, 0.45, 0), Vector3.new(2, 0.9, 1.4), M.WoodPlanks, Color3.fromRGB(150, 118, 80))
		for r = 0, 2 do
			L.cyl(m, "Roll", face * CFrame.new(-0.55 + r * 0.55, 1.05, 0) * CFrame.Angles(0, 0, math.rad(90)), 0.5, 1.1, M.Fabric, H.cream, { CanCollide = false })
		end
	end
	L.tag(m, "MedSupply", { Kind = kind, ZoneId = zone })
	placed += 1
end
print(`supplies placed: {placed}/{#SPOTS}`)
