-- Port Saltmarrow base pass: lays the sea, the
-- land under the town and the cliff backdrop. DELETES workspace.SaltmarrowMap (rerun every zone after).
-- Run: node tools/run-luau.mjs tools/harbor/lib.luau tools/harbor/base.luau
local Lighting = game:GetService("Lighting")
local Terrain = workspace.Terrain

local old = workspace:FindFirstChild("SaltmarrowMap")
if old then
	old:Destroy()
end

-- ===== Sea and land =====
Terrain:Clear()
Terrain.WaterColor = Color3.fromRGB(34, 62, 72)
Terrain.WaterTransparency = 0.55
Terrain.WaterWaveSize = 0.28
Terrain.WaterWaveSpeed = 14
Terrain.WaterReflectance = 0.6

local baseplate = workspace:FindFirstChild("Baseplate")
if baseplate and baseplate:IsA("BasePart") then
	baseplate.Transparency = 1
	baseplate.Position = Vector3.new(0, -48, 0)
	for _, c in baseplate:GetChildren() do
		if c:IsA("Texture") or c:IsA("Decal") then
			c.Transparency = 1
		end
	end
end

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end
-- water first (it only fills empty cells), then the seabed and land overwrite it
L.terrainBox(V(-720, -16, -480), V(720, 0, 640), L.M.Water)
L.terrainBox(V(-720, -40, -480), V(720, -16, 640), L.M.Sand)
-- ground under the town (hidden by the solid quay / terrace pads)
L.terrainBox(V(-132, -16, -84), V(304, 0, 68), L.M.Rock)
-- under Beacon Head (west of x=-204) and under Overlook (south of z=-6), leaving the BeaconRoad stairway corridor clear
L.terrainBox(V(-312, -16, -144), V(-204, 28, 20), L.M.Rock)
L.terrainBox(V(-204, -16, -6), V(-128, 28, 20), L.M.Rock)
L.terrainBox(V(-204, -16, -36), V(-120, 10, -6), L.M.Rock)
-- rock skirt at the foot of the head, west and south-west
L.terrainBox(V(-336, -16, -160), V(-312, 6, 44), L.M.Rock)
L.terrainBox(V(-312, -16, 28), V(-232, 5, 44), L.M.Rock)
-- cliff north of Beacon Road and behind the head (set back to z=-36 so voxel rounding never spills onto the stairs)
L.terrainBox(V(-200, -16, -144), V(-120, 42, -36), L.M.Rock)
L.terrainBox(V(-200, 38, -144), V(-120, 42, -36), L.M.Grass)
L.terrainBox(V(-440, -16, -480), V(-120, 40, -144), L.M.Rock)
L.terrainBox(V(-440, 36, -480), V(-120, 44, -144), L.M.Grass)
-- upper town terrace behind Lantern Row (surface Y=30), then the hills (Y=56)
L.terrainBox(V(-120, -16, -160), V(304, 26, -80), L.M.Rock)
L.terrainBox(V(-120, 26, -160), V(304, 30, -80), L.M.Ground)
L.terrainBox(V(-120, -16, -480), V(460, 52, -160), L.M.Rock)
L.terrainBox(V(-120, 52, -480), V(460, 56, -160), L.M.Grass)
-- east arm of the bay beyond the boatyard (Y=28)
L.terrainBox(V(304, -16, -160), V(460, 24, 40), L.M.Rock)
L.terrainBox(V(304, 24, -160), V(460, 28, 40), L.M.Grass)
L.terrainBox(V(304, -16, 40), V(400, 9, 96), L.M.Rock)
L.terrainBox(V(330, -16, 96), V(380, 4, 140), L.M.Rock)

local spawnLocation = workspace:FindFirstChildOfClass("SpawnLocation")
if spawnLocation then
	spawnLocation.Transparency = 1
	spawnLocation.CanCollide = false
	for _, c in spawnLocation:GetChildren() do
		if c:IsA("Decal") then
			c.Transparency = 1
		end
	end
end

L.root()
print("base pass done: lighting set, sea and cliffs laid, SaltmarrowMap reset")
