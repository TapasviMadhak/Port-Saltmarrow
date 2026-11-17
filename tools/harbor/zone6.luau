-- Zone 6: BEACON HEAD (Y=34). The headland x[-310,-200], z[-140,30] with the Saltmarrow Light, the
-- lamp engine house (upgrade station), keeper's cottage and fog-signal station; the Overlook shoulder
-- x[-200,-130], z[-10,20]; and Beacon Road, the cobbled ramp down to Lantern Row.
local Z = L.zone("Zone6_BeaconHead")
local M, C, H = L.M, L.C, L.H
local ZONE = "6"
local ROW, HEAD = L.ROW_Y, L.HEAD_Y
local props = L.folder(Z, "Props")
local nodes = L.folder(Z, "Interactables")
local spawns = L.folder(Z, "ZombieSpawns")
local street = L.folder(Z, "Street")
local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end
local GRASS = Color3.fromRGB(84, 102, 76)

-- ===== Ground =====
workspace.Terrain:FillBlock(CFrame.new(-160, 27, -20), Vector3.new(88, 38, 30), Enum.Material.Air)
L.pad(street, "HeadlandPad", CFrame.new(-255, 0, -55), Vector2.new(110, 170), HEAD, M.Grass, GRASS, M.Slate)
L.pad(street, "OverlookPad", CFrame.new(-165, 0, 5), Vector2.new(70, 30), HEAD, M.Grass, GRASS, M.Slate)
L.stairs(street, "BeaconRoad", V(-120, ROW, -20), V(-200, HEAD, -20), 20, M.Cobblestone, H.stone, {})
L.stoneWall(street, V(-121, ROW, -30.6), V(-200, HEAD, -30.6), 3.4)
-- flagged paths: road head -> lighthouse, -> engine house, -> cottage, -> fog station
local function path(a: Vector3, b: Vector3, width: number?)
	local len = (b - a).Magnitude
	L.box(street, "Path", L.frameAlong(a, b - a) * CFrame.new(len / 2, 0.05, 0), Vector3.new(len, 0.1, width or 6), M.Slate, H.stoneDark, { CanCollide = false })
end
path(V(-200, HEAD, -20), V(-252, HEAD, -6), 10)
path(V(-252, HEAD, -6), V(-256, HEAD, 19), 8)
path(V(-232, HEAD, -20), V(-236, HEAD, -84))
path(V(-236, HEAD, -60), V(-286, HEAD, -64))
-- cliff-edge walls
L.stoneWall(street, V(-309, HEAD, 29), V(-309, HEAD, -139))
L.stoneWall(street, V(-309, HEAD, 29), V(-201, HEAD, 29))
L.stoneWall(street, V(-309, HEAD, -139), V(-201, HEAD, -139))
L.stoneWall(street, V(-201, HEAD, -139), V(-201, HEAD, -31))
-- the spur fills the corner between the Overlook, Beacon Road, Lantern Row and the stair yard
L.pad(street, "OverlookSpur", CFrame.new(-125, 0, -2), Vector2.new(10, 16), HEAD, M.Grass, GRASS, M.Slate)
L.stoneWall(street, V(-197, HEAD, 19.2), V(-131, HEAD, 19.2))
L.stoneWall(street, V(-131, HEAD, 19.2), V(-131, HEAD, 5.2))
L.stoneWall(street, V(-131, HEAD, 5.2), V(-121, HEAD, 5.2))
L.stoneWall(street, V(-121, HEAD, 5.2), V(-121, HEAD, -9.2))
L.stoneWall(street, V(-121, HEAD, -9.2), V(-190, HEAD, -9.2))

-- ===== The Saltmarrow Light =====
local light = L.model(Z, "SaltmarrowLight")
local lx, lz = -274, -6
do
	L.cyl(light, "Plinth", CFrame.new(lx, HEAD + 2, lz), 28, 4, M.Cobblestone, H.stoneDark)
	local y = HEAD + 4
	for i, sec in { { 23, 18, H.whitewash }, { 21, 6, H.oxblood }, { 19.5, 16, H.whitewash }, { 17.5, 6, H.oxblood }, { 16, 12, H.whitewash } } do
		L.cyl(light, "Shaft" .. i, CFrame.new(lx, y + sec[2] / 2, lz), sec[1], sec[2], M.Concrete, sec[3])
		y += sec[2]
	end
	-- y = HEAD + 62: gallery
	L.cyl(light, "GalleryCorbel", CFrame.new(lx, y + 0.5, lz), 19, 1, M.Concrete, H.stone)
	L.cyl(light, "Gallery", CFrame.new(lx, y + 1.3, lz), 23, 0.6, M.Metal, H.iron)
	for a = 0, 330, 30 do
		local r = math.rad(a)
		L.box(light, "GalleryRail", CFrame.new(lx + math.cos(r) * 11, y + 3.4, lz + math.sin(r) * 11), Vector3.new(0.3, 3.6, 0.3), M.Metal, H.iron)
	end
	for a = 0, 345, 15 do
		local r = math.rad(a)
		L.box(light, "RailSegment", CFrame.new(lx + math.cos(r) * 11, y + 5.2, lz + math.sin(r) * 11) * CFrame.Angles(0, -r, 0), Vector3.new(0.25, 0.25, 3), M.Metal, H.iron)
	end
	L.cyl(light, "LanternBase", CFrame.new(lx, y + 3, lz), 12, 3, M.Metal, H.iron)
	L.cyl(light, "LanternGlass", CFrame.new(lx, y + 9, lz), 11, 9, M.Glass, Color3.fromRGB(200, 230, 235), { Transparency = 0.6 })
	for a = 0, 315, 45 do
		local r = math.rad(a)
		L.box(light, "Astragal", CFrame.new(lx + math.cos(r) * 5.5, y + 9, lz + math.sin(r) * 5.5), Vector3.new(0.3, 9, 0.3), M.Metal, H.iron)
	end
	local lamp = L.cyl(nodes, "BeaconLamp", CFrame.new(lx, y + 9, lz), 4, 6, M.Neon, H.storm, { CanCollide = false, Transparency = 0.35 })
	L.tag(lamp, "BeaconLamp", { ZoneId = ZONE, Lit = false })
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Color = H.storm
	glow.Range = 60
	glow.Brightness = 1.2
	glow.Parent = lamp
	-- the sweeping beams: dim until the lamp is relit (Stage 3 raises Transparency/Brightness)
	for i, a in { 20, 200 } do
		local r = math.rad(a)
		local dir = Vector3.new(math.cos(r), -0.04, math.sin(r)).Unit
		local from = V(lx, y + 9, lz) + dir * 6
		L.box(lamp, "Beam" .. i, CFrame.lookAt(from + dir * 90, from + dir * 200), Vector3.new(5, 5, 180), M.Neon, H.storm, { Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
	end
	L.cyl(light, "LanternRoofLower", CFrame.new(lx, y + 14, lz), 13, 1, M.Metal, H.iron)
	L.cyl(light, "LanternRoofMid", CFrame.new(lx, y + 15.6, lz), 9.6, 2.2, M.Metal, H.oxblood)
	L.cyl(light, "LanternRoofTop", CFrame.new(lx, y + 17.6, lz), 5.6, 1.8, M.Metal, H.oxblood)
	L.ball(light, "VentBall", V(lx, y + 19.4, lz), 2.4, M.Metal, H.iron)
	L.cyl(light, "LightningRod", CFrame.new(lx, y + 22.6, lz), 0.25, 5, M.Metal, H.iron)
	-- windows up the shaft and the sealed tower door facing the path
	for i, wy in { 16, 34, 50 } do
		local r = math.rad(20 + i * 70)
		local rad = 11.6 - i * 1.1
		L.box(light, "ShaftWindow", CFrame.lookAt(V(lx + math.cos(r) * rad, HEAD + wy, lz + math.sin(r) * rad), V(lx + math.cos(r) * 40, HEAD + wy, lz + math.sin(r) * 40)), Vector3.new(2, 3.4, 0.6), M.Glass, C.lampWarm, { Transparency = 0.25 })
	end
	local door = L.box(light, "TowerDoor", CFrame.lookAt(V(lx + 11.3, HEAD + 8, lz), V(lx + 40, HEAD + 8, lz)), Vector3.new(4.4, 8, 0.8), M.WoodPlanks, H.oxblood)
	L.box(light, "TowerDoorHood", door.CFrame * CFrame.new(0, 4.6, -0.4), Vector3.new(6, 0.8, 1.6), M.Concrete, H.stone)
	L.stairs(light, "TowerEntranceStairs", V(lx + 22, HEAD, lz), V(lx + 14, HEAD + 4, lz), 8, M.Cobblestone, H.stoneDark)
	L.board(light, CFrame.lookAt(V(lx + 11.9, HEAD + 14, lz), V(lx + 40, HEAD + 14, lz)), "SALTMARROW LIGHT  1851", 9)
end

-- ===== Lamp engine house (upgrade station + lamp controls): x[-290,-262], z[10,28] =====
local engine = L.building(Z, {
	name = "LampEngineHouse",
	center = V(-276, HEAD, 19),
	size = Vector2.new(28, 18),
	height = 12,
	mat = M.Cobblestone,
	color = H.whitewash,
	trimColor = H.stone,
	floorMat = M.Concrete,
	floorColor = C.concrete,
	E = { { at = 9, w = 6, h = 9 } },
	S = { { at = 8, w = 5, h = 4, sill = 4, glass = true }, { at = 20, w = 5, h = 4, sill = 4, glass = true } },
})
L.gable(engine, "Roof", CFrame.new(-276, HEAD + 13, 19), Vector2.new(28, 18), 5, M.Slate, H.roofSlate)
L.board(engine, CFrame.lookAt(V(-261.7, HEAD + 11, 19), V(-240, HEAD + 11, 19)), "LAMP ENGINE", 8)
L.wallLamp(engine, CFrame.lookAt(V(-261.8, HEAD + 9.6, 13.4), V(-240, HEAD + 9.6, 13.4)), H.storm)
do
	local fy = HEAD + 0.4
	-- the Stormglass Engine (upgrade station)
	local up = L.model(nodes, "UpgradeStation_StormglassEngine")
	up.PrimaryPart = L.box(up, "Bed", CFrame.new(-282, fy + 1, 19), Vector3.new(10, 2, 8), M.Metal, H.iron)
	L.cyl(up, "Dynamo", CFrame.new(-284, fy + 4.6, 19) * CFrame.Angles(math.rad(90), 0, 0), 5, 6, M.Metal, H.brass)
	L.cyl(up, "Coil", CFrame.new(-279.4, fy + 5, 19), 2.6, 6, M.Metal, H.oxblood)
	L.cyl(up, "GlassColumn", CFrame.new(-279.4, fy + 9.6, 19), 2, 3.2, M.Glass, H.storm, { Transparency = 0.4 })
	local core = L.cyl(up, "Core", CFrame.new(-279.4, fy + 9.6, 19), 1, 3, M.Neon, H.storm, { CanCollide = false })
	local cl = Instance.new("PointLight")
	cl.Color = H.storm
	cl.Range = 22
	cl.Brightness = 2
	cl.Shadows = true
	cl.Parent = core
	L.box(up, "Cradle", CFrame.new(-278, fy + 2.6, 15.6), Vector3.new(5, 1.2, 1.6), M.Metal, H.brass)
	for _, z in { 16.4, 21.6 } do
		L.cyl(up, "Pipe", CFrame.new(-286.4, fy + 7, z), 0.7, 10, M.Metal, H.iron)
	end
	L.tag(up, "UpgradeStation", { ZoneId = ZONE, Cost = 5000 })
	local plate = L.box(up, "Plate", CFrame.lookAt(V(-276.9, fy + 1.2, 19), V(-260, fy + 1.2, 19)), Vector3.new(4, 1.2, 0.2), M.Metal, H.brass)
	L.label(plate, Enum.NormalId.Front, "STORMGLASS ENGINE", H.tar, Enum.Font.Antique)
	-- fuse board (3 sockets) and the lamp switch on the north wall
	local boardCf = CFrame.lookAt(V(-270, fy + 5.6, 11.3), V(-270, fy + 5.6, 30))
	L.box(engine, "FuseBoard", boardCf, Vector3.new(8, 4.6, 0.3), M.Slate, H.tar)
	for i = 1, 3 do
		L.node(nodes, "FuseSocket_" .. i, boardCf * CFrame.new((i - 2) * 2.2, 0.6, -0.3), Vector3.new(1.2, 2, 0.4), M.Metal, H.brass, "FuseSocket", { Index = i, ZoneId = ZONE })
	end
	local sw = L.node(nodes, "LampSwitch", boardCf * CFrame.new(0, -1.5, -0.4), Vector3.new(3, 0.8, 0.6), M.Metal, H.oxblood, "LampSwitch", { ZoneId = ZONE })
	L.label(sw, Enum.NormalId.Front, "LAMP", H.cream, Enum.Font.Antique)
	L.box(engine, "OilCanShelf", CFrame.new(-264.4, fy + 4, 24), Vector3.new(1.6, 0.3, 6), M.WoodPlanks, C.woodDark)
	for i = 0, 3 do
		L.cyl(engine, "OilCan", CFrame.new(-264.4, fy + 4.9, 22 + i * 1.4), 1, 1.5, M.Metal, H.brass)
	end
	L.fitMesh(engine, "Prop_Tech_SwitchBoard_01", CFrame.lookAt(V(-280, fy, 11.8), V(-280, fy, 24)), Vector3.new(2.8, 7.0, 2.2), "EngineSwitchboard")
	L.fitMesh(engine, "Prop_Tech_Pipe_02", CFrame.new(-287.4, fy, 25), Vector3.new(3.6, 2.4, 3.6), "EngineManifold")
	L.fitMesh(engine, "Prop_Tech_Cog_01", CFrame.lookAt(V(-284, fy + 4.6, 22.1), V(-284, fy + 4.6, 30)), Vector3.new(2.2, 2.2, 0.5), "EngineFlywheel")
	L.synty(engine, "Prop_ShopInterior_Desk_01", CFrame.lookAt(V(-272, fy, 25.6), V(-272, fy, 12)), { scale = 1.1 })
	L.fitMesh(engine, "Prop_WeaponRack_01", CFrame.lookAt(V(-263.4, fy, 13.5), V(-280, fy, 13.5)), Vector3.new(1.4, 4.2, 4.8), "SpannerRack")
	L.curtains(engine, CFrame.lookAt(V(-268, fy + 6, 26.8), V(-268, fy + 6, 15)), 5, 4, H.slateBlue)
	L.hangLamp(engine, V(-272, HEAD + 12, 19), 2, nil, 22)
end

-- ===== Keeper's cottage (enterable): x[-256,-216], z[-114,-86] =====
local cottage = L.building(Z, {
	name = "KeepersCottage",
	center = V(-236, HEAD, -100),
	size = Vector2.new(40, 28),
	height = 12,
	mat = M.Cobblestone,
	color = H.whitewash,
	trimColor = H.slateBlue,
	S = {
		{ at = 20, w = 5, h = 8.5 },
		{ at = 8, w = 6, h = 4.5, sill = 3, glass = true, glassColor = C.lampWarm },
		{ at = 32, w = 6, h = 4.5, sill = 3, glass = true, glassColor = C.lampWarm },
	},
	N = { { at = 28, w = 5, h = 8 } }, -- boarded back door
	W = { { at = 14, w = 5, h = 8 } }, -- boarded side door
	E = { { at = 14, w = 6, h = 4.5, sill = 3, glass = true } },
})
L.gable(cottage, "Roof", CFrame.new(-236, HEAD + 13, -100), Vector2.new(40, 28), 9, M.Slate, H.roofSlate)
L.chimney(cottage, V(-250, HEAD + 14, -100), 11, true)
L.wallLamp(cottage, CFrame.lookAt(V(-231, HEAD + 9, -85.8), V(-231, HEAD + 9, -60)))
L.box(cottage, "DoorLeaf", CFrame.new(-233.2, HEAD + 4.3, -84) * CFrame.Angles(0, math.rad(70), 0), Vector3.new(4.6, 8.2, 0.4), M.WoodPlanks, H.slateBlue)
do
	local fy = HEAD + 0.4
	-- kitchen-parlour (east) and bedroom (west) divided by a partition with a doorway (keep (-230, -100) probe open)
	L.wall(cottage, V(-240, fy, -113), V(-240, fy, -87), { height = 11.1, thickness = 0.8, mat = M.WoodPlanks, color = H.cream, noCornice = true, openings = { { at = 18, w = 5, h = 8 } } }).Name = "Partition"
	L.fitMesh(cottage, "Prop_Fireplace_01", CFrame.lookAt(V(-218.2, fy, -100), V(-235, fy, -100)), Vector3.new(2.8, 7.6, 5.2), "RangeMantel")
	L.box(cottage, "Range", CFrame.new(-218.6, fy + 2.4, -100), Vector3.new(3, 4.8, 7), M.Metal, H.iron)
	local fireMouth = L.box(cottage, "RangeFire", CFrame.new(-220.2, fy + 1.6, -100), Vector3.new(0.2, 1.4, 2.6), M.Neon, Color3.fromRGB(255, 130, 60), { CanCollide = false })
	local fl = Instance.new("PointLight")
	fl.Color = Color3.fromRGB(255, 150, 80)
	fl.Range = 20
	fl.Brightness = 1.3
	fl.Shadows = true
	fl.Parent = fireMouth
	L.box(cottage, "Kettle", CFrame.new(-218.6, fy + 5.3, -98.6), Vector3.new(1.2, 1, 1.2), M.Metal, H.brass)
	L.tableSet(cottage, CFrame.new(-229, fy, -94) * CFrame.Angles(0, math.rad(90), 0))
	-- Welsh dresser: panelled lower cupboard (counter top fy + 3.4) + upper open hutch with display plates
	do
		local dr = L.model(cottage, "Dresser")
		local dx, dz = -220.5, -112.0
		dr.PrimaryPart = L.box(dr, "DresserBase", CFrame.new(dx, fy + 1.6, dz), Vector3.new(7.2, 3.2, 2.1), M.WoodPlanks, C.woodDark)
		L.box(dr, "DresserCounter", CFrame.new(dx, fy + 3.3, dz), Vector3.new(7.4, 0.2, 2.3), M.WoodPlanks, C.wood)
		for _, kx in { -2.2, 0, 2.2 } do
			L.box(dr, "DrawerFront", CFrame.new(dx + kx, fy + 2.65, dz + 1.07), Vector3.new(2.0, 0.65, 0.08), M.WoodPlanks, C.wood, { CanCollide = false })
			L.ball(dr, "DrawerKnob", V(dx + kx, fy + 2.65, dz + 1.15), 0.16, M.Metal, H.brass, { CanCollide = false })
			L.box(dr, "CupboardDoor", CFrame.new(dx + kx, fy + 1.15, dz + 1.07), Vector3.new(2.0, 1.9, 0.08), M.WoodPlanks, C.wood, { CanCollide = false })
		end
		L.box(dr, "HutchBack", CFrame.new(dx, fy + 5.9, dz - 0.8), Vector3.new(7.0, 5.0, 0.4), M.WoodPlanks, C.woodDark)
		for _, sx in { -3.3, 3.3 } do
			L.box(dr, "HutchCheek", CFrame.new(dx + sx, fy + 5.9, dz - 0.45), Vector3.new(0.4, 5.0, 1.1), M.WoodPlanks, C.woodDark)
		end
		L.box(dr, "HutchShelfLow", CFrame.new(dx, fy + 4.55, dz - 0.4), Vector3.new(6.6, 0.25, 0.8), M.WoodPlanks, C.wood)
		L.box(dr, "HutchShelfHigh", CFrame.new(dx, fy + 5.75, dz - 0.35), Vector3.new(6.6, 0.3, 0.9), M.WoodPlanks, C.wood)
		L.box(dr, "HutchCornice", CFrame.new(dx, fy + 8.55, dz - 0.35), Vector3.new(7.4, 0.35, 1.3), M.WoodPlanks, C.woodDark)
	end
	L.shelfClutter(cottage, CFrame.new(-220.5, fy + 3.4, -111.5), 5.4)
	for i = -2, 2 do
		L.plate(cottage, CFrame.new(-220.5 + i * 1.25, fy + 5.9, -112.35), false)
	end
	L.fitMesh(cottage, "Prop_Couch_01", CFrame.lookAt(Vector3.new(-224, fy, -89.6), Vector3.new(-224, fy, -100)), Vector3.new(5, 3, 3), "Settee")
	L.fitMesh(cottage, "Prop_PotPlant_01", CFrame.new(-218.4, fy, -89), Vector3.new(1.8, 2.6, 1.8), "ParlourFern")
	-- Glazed-pendulum GrandfatherClock
	do
		local gc = L.model(cottage, "GrandfatherClock")
		local gx, gz = -238.2, -111.8
		gc.PrimaryPart = L.box(gc, "ClockPlinth", CFrame.new(gx, fy + 0.9, gz), Vector3.new(2.2, 1.8, 1.7), M.WoodPlanks, C.woodDark)
		L.box(gc, "TrunkBack", CFrame.new(gx, fy + 3.65, gz - 0.52), Vector3.new(1.8, 3.7, 0.46), M.WoodPlanks, C.woodDark)
		for _, sx in { -0.74, 0.74 } do
			L.box(gc, "TrunkSide", CFrame.new(gx + sx, fy + 3.65, gz + 0.05), Vector3.new(0.32, 3.7, 1.2), M.WoodPlanks, C.woodDark)
		end
		L.box(gc, "TrunkCavity", CFrame.new(gx, fy + 3.65, gz - 0.1), Vector3.new(1.16, 3.3, 0.4), M.WoodPlanks, H.tar)
		L.cyl(gc, "PendulumRod", CFrame.new(gx, fy + 3.8, gz + 0.24), 0.08, 2.4, M.Metal, H.brass, { CanCollide = false })
		L.cyl(gc, "PendulumBob", CFrame.new(gx, fy + 2.55, gz + 0.24) * CFrame.Angles(math.rad(90), 0, 0), 0.76, 0.14, M.Metal, H.brass, { CanCollide = false })
		for _, wx in { -0.32, 0.32 } do
			L.cyl(gc, "ClockWeight", CFrame.new(gx + wx, fy + 4.35, gz + 0.22), 0.18, 0.75, M.Metal, H.brass, { CanCollide = false })
		end
		L.box(gc, "TrunkGlass", CFrame.new(gx, fy + 3.65, gz + 0.62), Vector3.new(1.16, 3.2, 0.06), M.Glass, C.glass, { Transparency = 0.55, CanCollide = false })
		L.box(gc, "ClockHood", CFrame.new(gx, fy + 6.6, gz), Vector3.new(2.1, 2.2, 1.65), M.WoodPlanks, C.woodDark)
		L.box(gc, "ClockCornice", CFrame.new(gx, fy + 7.85, gz), Vector3.new(2.4, 0.3, 1.9), M.WoodPlanks, C.woodDark)
		L.cyl(gc, "ClockDial", CFrame.new(gx, fy + 6.6, gz + 0.86) * CFrame.Angles(math.rad(90), 0, 0), 1.3, 0.1, M.Metal, H.cream, { CanCollide = false })
		L.cyl(gc, "ClockBezel", CFrame.new(gx, fy + 6.6, gz + 0.83) * CFrame.Angles(math.rad(90), 0, 0), 1.46, 0.08, M.Metal, H.brass, { CanCollide = false })
		L.box(gc, "HourHand", CFrame.new(gx + 0.14, fy + 6.72, gz + 0.92) * CFrame.Angles(0, 0, math.rad(-45)), Vector3.new(0.08, 0.42, 0.04), M.Metal, H.tar, { CanCollide = false })
		L.box(gc, "MinuteHand", CFrame.new(gx, fy + 6.84, gz + 0.92), Vector3.new(0.06, 0.54, 0.04), M.Metal, H.tar, { CanCollide = false })
	end
	L.rug(cottage, CFrame.new(-229, fy, -95), Vector2.new(12, 8), Color3.fromRGB(112, 62, 50))
	L.curtains(cottage, CFrame.lookAt(V(-224, fy + 5.2, -87.4), V(-224, fy + 5.2, -105)), 6, 4.5, H.oxblood)
	L.curtains(cottage, CFrame.lookAt(V(-217.4, fy + 5.2, -100), V(-235, fy + 5.2, -100)), 6, 4.5, H.oxblood)
	L.wallPicture(cottage, CFrame.lookAt(V(-238.6, fy + 6.2, -102), V(-220, fy + 6.2, -102)), 3.6, 2.6, H.slateBlue)
	-- bedroom
	L.fitMesh(cottage, "Prop_Bed_02", CFrame.lookAt(Vector3.new(-249, fy, -107), Vector3.new(-249, fy, -90)), Vector3.new(7, 5, 9), "Bed")
	L.fitMesh(cottage, "Prop_Chest_02", CFrame.lookAt(V(-249, fy, -100.8), V(-249, fy, -90)), Vector3.new(4, 1.8, 2.4), "BlanketChest")
	local bt = L.fitMesh(cottage, "Prop_Table_Round_02", CFrame.new(-243.4, fy, -111), Vector3.new(2.2, 1.5, 2.2), "BedsideTable")
	local btY = L.surfaceY(bt, -243.4, -111, fy + (if bt then bt.Size.Y else 0.756))
	local blan = L.fitMesh(cottage, "Prop_Lantern_01", CFrame.new(-243.4, btY, -111), Vector3.new(0.8, 1.8, 0.8), "BedsideLantern")
	if blan then
		blan.CanCollide = false
	end
	L.rug(cottage, CFrame.new(-249, fy, -97), Vector2.new(8, 5), H.slateBlue)
	L.fitMesh(cottage, "Prop_Bookcase_01", CFrame.lookAt(Vector3.new(-254.4, fy, -94), Vector3.new(-240, fy, -94)), Vector3.new(5, 7, 2), "Bookcase")
	L.box(cottage, "WritingDesk", CFrame.new(-244, fy + 1.6, -89), Vector3.new(6, 3.2, 3), M.WoodPlanks, C.wood)
	L.fitMesh(cottage, "Prop_ShopInterior_Chair_01", CFrame.lookAt(V(-244, fy, -92.4), V(-244, fy, -88)), Vector3.new(1.8, 3.2, 1.8), "WritingChair")
	local kb = L.fitMesh(cottage, "Item_BookPile_01", CFrame.new(-241.8, fy + 3.2, -89), Vector3.new(1.2, 0.6, 1.1), "KeeperBooks")
	if kb then
		kb.CanCollide = false
	end
	local ki = L.fitMesh(cottage, "Item_Inkwell_01", CFrame.new(-242.8, fy + 3.2, -89.6), Vector3.new(0.5, 0.8, 0.7), "KeeperInk")
	if ki then
		ki.CanCollide = false
	end
	L.curtains(cottage, CFrame.lookAt(V(-248, fy + 5.2, -87.4), V(-248, fy + 5.2, -105)), 6, 4.5, H.slateBlue)
	L.wallPicture(cottage, CFrame.lookAt(V(-249, fy + 6.2, -112.6), V(-249, fy + 6.2, -95)), 4.2, 3.0, H.mustard)
	local log = L.node(nodes, "KeepersLog", CFrame.new(-244, fy + 3.35, -89) * CFrame.Angles(0, 0.2, 0), Vector3.new(2.4, 0.3, 1.8), M.Fabric, H.oxblood, "LoreNote", { NoteId = "KeepersLog", ZoneId = ZONE })
	log.CanCollide = false
	L.node(nodes, "LampFuse_3", CFrame.new(-246.4, fy + 4.0, -89), Vector3.new(0.8, 1.6, 0.8), M.Neon, H.storm, "LampFuse", { Index = 3, ZoneId = ZONE })
	L.hangLamp(cottage, V(-228, HEAD + 12, -100), 2, nil, 22)
	L.hangLamp(cottage, V(-248, HEAD + 12, -100), 2, nil, 20)
	L.wallBuy(nodes, CFrame.lookAt(V(-217.1, fy + 6, -108), V(-240, fy + 6, -108)), "SniperRifle", 2000, ZONE)
end
L.barricade(spawns, "Barricade_Cottage_N", V(-228, HEAD, -113.5), V(0, 0, -1), 5, ZONE)
L.barricade(spawns, "Barricade_Cottage_W", V(-255.5, HEAD, -100), V(-1, 0, 0), 5, ZONE)

-- cottage garden: picket fence, vegetable rows, well, washing line, wood pile
for _, seg in { { V(-258, HEAD, -84), V(-240, HEAD, -84) }, { V(-226, HEAD, -84), V(-212, HEAD, -84) }, { V(-212, HEAD, -84), V(-212, HEAD, -72) }, { V(-258, HEAD, -84), V(-258, HEAD, -72) } } do
	L.railing(props, seg[1], seg[2], "wood", 2.8)
end
for r = 0, 2 do
	L.box(props, "VegBed", CFrame.new(-250, HEAD + 0.3, -74 - r * 3.4), Vector3.new(12, 0.6, 2.2), M.Ground, Color3.fromRGB(76, 62, 50))
	for i = -4, 4 do
		L.fitMesh(props, "Env_Grass_03", CFrame.new(-250 + i * 1.3, HEAD + 0.6, -74 - r * 3.4) * CFrame.Angles(0, i, 0), Vector3.new(1.2, 1, 1.2), "Cabbage")
	end
end
do
	local well = L.model(props, "Well")
	local wx, wz = -218, -74
	well.PrimaryPart = L.box(well, "WellPlinth", CFrame.new(wx, HEAD + 0.1, wz), Vector3.new(5.4, 0.2, 5.4), M.Cobblestone, H.stoneDark)
	L.cyl(well, "WellWall", CFrame.new(wx, HEAD + 1.5, wz), 5, 3, M.Cobblestone, H.stone)
	L.cyl(well, "WellCoping", CFrame.new(wx, HEAD + 3.12, wz), 5.3, 0.28, M.Slate, H.stoneDark)
	L.cyl(well, "WellWater", CFrame.new(wx, HEAD + 2.4, wz), 3.8, 0.2, M.Glass, Color3.fromRGB(40, 60, 70), { CanCollide = false })
	for _, s in { -1, 1 } do
		L.box(well, "WellPost", CFrame.new(wx + s * 2.6, HEAD + 4.5, wz), Vector3.new(0.5, 6, 0.5), M.WoodPlanks, H.tar)
	end
	L.gable(well, "WellRoof", CFrame.new(wx, HEAD + 7.4, wz), Vector2.new(6, 5), 2, M.WoodPlanks, H.tar, 0.6)
	-- Windlass axle, rope coil, crank handle & suspended wooden bucket
	L.cyl(well, "WindlassAxle", CFrame.new(wx, HEAD + 5.3, wz) * CFrame.Angles(0, 0, math.rad(90)), 0.55, 5.6, M.WoodPlanks, C.wood)
	L.cyl(well, "WindlassRopeCoil", CFrame.new(wx, HEAD + 5.3, wz) * CFrame.Angles(0, 0, math.rad(90)), 0.85, 2.0, M.Fabric, H.rope, { CanCollide = false })
	L.box(well, "CrankArm", CFrame.new(wx + 2.9, HEAD + 5.0, wz + 0.32), Vector3.new(0.14, 0.9, 0.14), M.Metal, H.iron)
	L.cyl(well, "CrankHandle", CFrame.new(wx + 3.22, HEAD + 4.62, wz + 0.32) * CFrame.Angles(0, 0, math.rad(90)), 0.16, 0.55, M.WoodPlanks, C.wood)
	L.cyl(well, "DropRope", CFrame.new(wx, HEAD + 4.45, wz), 0.10, 1.5, M.Fabric, H.rope, { CanCollide = false })
	L.cyl(well, "WellBucket", CFrame.new(wx, HEAD + 3.45, wz), 1.05, 1.05, M.WoodPlanks, C.woodDark)
	L.cyl(well, "BucketHoop", CFrame.new(wx, HEAD + 3.75, wz), 1.12, 0.12, M.Metal, H.iron, { CanCollide = false })
	L.box(well, "BucketBail", CFrame.new(wx, HEAD + 4.05, wz), Vector3.new(1.1, 0.08, 0.08), M.Metal, H.iron, { CanCollide = false })
end
L.box(props, "WoodPile", CFrame.new(-214, HEAD + 1.5, -104), Vector3.new(2.4, 3, 9), M.WoodPlanks, C.wood)
L.box(props, "ChoppingBlock", CFrame.new(-210, HEAD + 1, -96), Vector3.new(2.4, 2, 2.4), M.WoodPlanks, C.woodDark)
for _, x in { -272, -262 } do
	L.box(props, "LinePost", CFrame.new(x, HEAD + 3.5, -92), Vector3.new(0.4, 7, 0.4), M.WoodPlanks, H.tar)
end
L.rope(props, V(-272, HEAD + 6.8, -92), V(-262, HEAD + 6.8, -92), 0.5, 0.12)
for i, x in { -270, -267, -264 } do
	L.box(props, "Washing", CFrame.new(x, HEAD + 5, -92), Vector3.new(2.2, 2.8, 0.08), M.Fabric, ({ H.cream, H.whitewash, H.slateBlue })[i], { CanCollide = false })
end

-- ===== Fog-signal station: x[-304,-288], z[-72,-58] and the signal mast =====
local fog = L.building(Z, {
	name = "FogSignalHouse",
	center = V(-296, HEAD, -65),
	size = Vector2.new(16, 14),
	height = 10,
	mat = M.Brick,
	color = C.brickDark,
	trimColor = H.cream,
	E = { { at = 7, w = 5, h = 8 } },
	N = { { at = 8, w = 4, h = 3, sill = 4, glass = true } },
})
L.box(fog, "FlatRoofKerb", CFrame.new(-296, HEAD + 11.4, -65), Vector3.new(17.6, 0.8, 15.6), M.Concrete, H.stone)
for i, d in { 5, 4, 3 } do -- trumpet of the horn, stepping down toward the house
	L.cyl(fog, "HornBell" .. i, CFrame.new(-308 + i * 2.6, HEAD + 14, -65) * CFrame.Angles(0, 0, math.rad(90)), d, 2.8, M.Metal, H.oxblood)
end
L.cyl(fog, "HornNeck", CFrame.new(-296, HEAD + 13, -65), 1.6, 3, M.Metal, H.iron)
L.cyl(fog, "AirReceiver", CFrame.new(-299, HEAD + 3.4, -65) * CFrame.Angles(math.rad(90), 0, 0), 4, 9, M.Metal, H.oxblood)
L.box(fog, "Compressor", CFrame.new(-293, HEAD + 2.4, -68), Vector3.new(4, 4, 4), M.Metal, H.iron)
L.fitMesh(fog, "Prop_Tech_SwitchBoard_01", CFrame.lookAt(V(-292, HEAD + 0.4, -60.2), V(-292, HEAD + 0.4, -70)), Vector3.new(2.2, 6.2, 1.8), "FogControlPanel")
L.fitMesh(fog, "Prop_Tech_Pipe_01", CFrame.new(-301.8, HEAD + 0.4, -61.5), Vector3.new(2.2, 2.2, 5.2), "AirPipe")
L.fitMesh(fog, "Prop_Tech_Cog_01", CFrame.new(-295.4, HEAD + 2.6, -68), Vector3.new(1.8, 1.8, 0.4), "PressureValve")
L.fitMesh(fog, "Prop_Stool_02", CFrame.new(-293, HEAD + 0.4, -63.5), Vector3.new(1.6, 2.6, 1.6), "OperatorStool")
L.hangLamp(fog, V(-296, HEAD + 10, -65), 1.5, nil, 18)
L.board(fog, CFrame.lookAt(V(-287.7, HEAD + 9, -65), V(-260, HEAD + 9, -65)), "FOG SIGNAL", 8)
L.perk(nodes, CFrame.lookAt(V(-285.4, HEAD, -55), V(-260, HEAD, -55)), "PackMule", 4000, Color3.fromRGB(150, 110, 200), ZONE)
local mast = L.model(Z, "SignalMast")
do
	local mx, mz = -292, -36
	L.cyl(mast, "Mast", CFrame.new(mx, HEAD + 17, mz), 1, 34, M.WoodPlanks, H.whitewash)
	L.box(mast, "Yard", CFrame.new(mx, HEAD + 26, mz), Vector3.new(0.5, 0.5, 16), M.WoodPlanks, H.whitewash)
	L.box(mast, "Gaff", CFrame.new(mx + 3.4, HEAD + 30, mz) * CFrame.Angles(0, 0, math.rad(40)), Vector3.new(9, 0.4, 0.4), M.WoodPlanks, H.whitewash)
	L.box(mast, "Tabernacle", CFrame.new(mx, HEAD + 1.5, mz), Vector3.new(3, 3, 3), M.Cobblestone, H.stoneDark)
	for _, s in { -1, 1 } do
		L.rope(mast, V(mx, HEAD + 26, mz + s * 8), V(mx, HEAD + 0.4, mz + s * 14), 0.2, 0.16)
		L.ball(mast, "StormBall", V(mx, HEAD + 23 - (s + 1) * 1.6, mz + s * 6), 2.2, M.Fabric, H.tar, { CanCollide = false })
	end
	L.box(mast, "Flag", CFrame.new(mx + 7.6, HEAD + 31.6, mz), Vector3.new(4.4, 2.8, 0.1), M.Fabric, H.oxblood, { CanCollide = false })
	L.ball(mast, "MastLamp", V(mx, HEAD + 34.6, mz), 1, M.Neon, Color3.fromRGB(255, 90, 70), { CanCollide = false })
end

-- ===== The Storm Forge: the Stormglass Lance is built here, charged by the storm through the signal mast =====
local forge = L.model(nodes, "WeaponBench_StormForge")
do
	local fx, fz = -282, -40
	L.box(forge, "Plinth", CFrame.new(fx, HEAD + 0.5, fz), Vector3.new(9, 1, 7), M.Cobblestone, H.stoneDark)
	L.box(forge, "AnvilFoot", CFrame.new(fx, HEAD + 1.6, fz), Vector3.new(2.4, 1.2, 2.4), M.Metal, H.iron)
	forge.PrimaryPart = L.box(forge, "Anvil", CFrame.new(fx, HEAD + 2.7, fz), Vector3.new(4.4, 1, 1.8), M.Metal, H.iron)
	L.box(forge, "Horn", CFrame.new(fx + 2.9, HEAD + 2.8, fz), Vector3.new(1.4, 0.6, 0.9), M.Metal, H.iron)
	L.box(forge, "Cradle", CFrame.new(fx, HEAD + 3.35, fz), Vector3.new(3.6, 0.3, 0.7), M.Metal, H.brass)
	-- charging column: the core brightens as the forge charges (MissionManager drives it)
	L.cyl(forge, "ColumnBase", CFrame.new(fx - 3.4, HEAD + 1.6, fz), 2.4, 1.2, M.Metal, H.brass)
	L.cyl(forge, "ColumnGlass", CFrame.new(fx - 3.4, HEAD + 4.4, fz), 2, 4.4, M.Glass, H.storm, { Transparency = 0.55 })
	local core = L.cyl(forge, "Core", CFrame.new(fx - 3.4, HEAD + 4.4, fz), 0.9, 4, M.Neon, H.storm, { CanCollide = false, Transparency = 0.75 })
	local cl = Instance.new("PointLight")
	cl.Name = "ForgeGlow"
	cl.Color = H.storm
	cl.Range = 14
	cl.Brightness = 0.4
	cl.Parent = core
	L.cyl(forge, "ColumnCap", CFrame.new(fx - 3.4, HEAD + 6.8, fz), 2.4, 0.5, M.Metal, H.brass)
	for i, z in { -2.4, 2.4 } do
		L.box(forge, "Electrode" .. i, CFrame.new(fx - 1, HEAD + 3.6, fz + z) * CFrame.Angles(math.rad(z > 0 and -20 or 20), 0, 0), Vector3.new(0.3, 2.6, 0.3), M.Metal, H.brass)
	end
	-- copper lead from the column up the signal mast to catch the storm
	L.rope(forge, V(fx - 3.4, HEAD + 7, fz), V(-292, HEAD + 25, -36), 1.5, 0.14)
	L.board(forge, CFrame.lookAt(V(fx + 1, HEAD + 3.2, fz - 3.9), V(fx + 16, HEAD + 3.2, fz + 6)), "STORM FORGE", 6)
	L.tag(forge, "WeaponBench", { ZoneId = ZONE, Builds = "StormglassLance" })
end
-- the three lance parts, scattered across the headland
L.node(nodes, "QuestPart_CoilBattery", CFrame.new(-293, HEAD + 5.3, -68), Vector3.new(1.4, 1.8, 1.4), M.Metal, H.brass, "QuestPart", { PartId = "CoilBattery", ZoneId = ZONE })
L.box(props, "LensStone", CFrame.new(-216, HEAD + 0.5, -128), Vector3.new(2.2, 1, 2.2), M.Cobblestone, H.stone)
L.node(nodes, "QuestPart_StormglassLens", CFrame.new(-216, HEAD + 1.75, -128) * CFrame.Angles(math.rad(-15), 0.4, 0), Vector3.new(1.6, 1.6, 0.4), M.Glass, H.storm, "QuestPart", { PartId = "StormglassLens", ZoneId = ZONE })
L.node(nodes, "QuestPart_LanceShaft", CFrame.new(-279, HEAD + 1.4, -107) * CFrame.Angles(0, 0.7, math.rad(20)), Vector3.new(6, 0.4, 0.4), M.Metal, H.brass, "QuestPart", { PartId = "LanceShaft", ZoneId = ZONE })

-- ===== The Overlook (shoulder above the Cannery and the Row) =====
local cannon = L.model(props, "SignalGun")
do
	local g = CFrame.new(-140, HEAD, 6) * CFrame.Angles(0, math.rad(-70), 0)
	L.box(cannon, "Carriage", g * CFrame.new(0, 1.2, 0), Vector3.new(3, 1.4, 6), M.WoodPlanks, H.tar)
	for _, s in { -1, 1 } do
		L.cyl(cannon, "Wheel", g * CFrame.new(s * 1.9, 1.3, -1) * CFrame.Angles(0, 0, math.rad(90)), 2.6, 0.5, M.WoodPlanks, C.woodDark)
	end
	L.cyl(cannon, "Barrel", g * CFrame.new(0, 2.8, -1.6) * CFrame.Angles(math.rad(-80), 0, 0), 1.5, 8, M.Metal, H.iron)
	L.box(cannon, "ShotGarland", g * CFrame.new(3.6, 0.4, 1), Vector3.new(2.4, 0.8, 2.4), M.WoodPlanks, H.tar)
	for i = 0, 3 do
		L.ball(cannon, "Shot", (g * CFrame.new(3.1 + (i % 2), 1.3, 0.5 + math.floor(i / 2))).Position, 1, M.Metal, H.iron)
	end
end
L.cyl(props, "TelescopeStand", CFrame.new(-150, HEAD + 2.4, 15), 0.5, 4.8, M.Metal, H.iron)
L.cyl(props, "Telescope", CFrame.new(-150, HEAD + 5, 15.6) * CFrame.Angles(math.rad(-78), 0, 0), 0.8, 4, M.Metal, H.brass)
L.synty(props, "Prop_ParkBench", CFrame.new(-166, HEAD, 14) * CFrame.Angles(0, math.rad(180), 0))
L.cyl(props, "Flagpole", CFrame.new(-136, HEAD + 11, -4), 0.5, 22, M.Metal, H.whitewash)
L.box(props, "OverlookFlag", CFrame.new(-136, HEAD + 20, -1.2), Vector3.new(0.1, 3, 5), M.Fabric, H.slateBlue, { CanCollide = false })
L.lantern(props, V(-176, HEAD, 4), true)
L.lantern(props, V(-196, HEAD, -6))
L.fingerPost(props, V(-203, HEAD, -8), V(-270, HEAD, -6), "THE LIGHT")
L.fingerPost(props, V(-203, HEAD, 16), V(-130, HEAD, 25), "CLIFF STAIRS")

-- ===== Headland dressing: wind-bent trees, rocks, memorial cairn, upturned boat, sheep fold =====
for _, p in { { -300, -128, 1.3 }, { -288, -132, 1.1 }, { -212, -132, 1.4 }, { -304, -100, 1.2 }, { -208, -52, 1.2 }, { -240, -38, 1 }, { -302, 20, 1.1 } } do
	L.synty(props, "Env_Tree_Twisted", CFrame.new(p[1], HEAD, p[2]) * CFrame.Angles(0, L.rng:NextNumber(0, 6.28), math.rad(6)), { scale = p[3] * 3 })
end
L.rocks(props, V(-298, HEAD, -16), 4, 0.7)
L.rocks(props, V(-268, HEAD, -132), 5, 0.8)
L.rocks(props, V(-214, HEAD, 12), 3, 0.6)
L.rocks(props, V(-250, HEAD, -52), 3, 0.5)
-- memorial cairn to those lost at sea
local cairn = L.model(props, "MemorialCairn")
for i = 0, 4 do
	L.cyl(cairn, "CairnTier", CFrame.new(-222, HEAD + 0.8 + i * 1.5, -24), 7 - i * 1.2, 1.6, M.Cobblestone, H.stone:Lerp(H.stoneDark, i / 6))
end
local plaque = L.box(cairn, "CairnPlaque", CFrame.lookAt(V(-222, HEAD + 2.6, -20.3), V(-222, HEAD + 2.6, 0)), Vector3.new(3.6, 2, 0.3), M.Metal, H.brass)
L.label(plaque, Enum.NormalId.Front, "FOR THOSE\nTHE SEA KEPT", H.tar, Enum.Font.Antique)
L.box(cairn, "AnchorShank", CFrame.new(-222, HEAD + 10.4, -24), Vector3.new(0.6, 5, 0.6), M.Metal, H.iron)
L.box(cairn, "AnchorStock", CFrame.new(-222, HEAD + 12.2, -24), Vector3.new(3.4, 0.5, 0.5), M.Metal, H.iron)
L.box(cairn, "AnchorArms", CFrame.new(-222, HEAD + 8.4, -24), Vector3.new(3.6, 0.6, 0.6), M.Metal, H.iron)
L.dinghy(props, CFrame.new(-284, HEAD, -112) * CFrame.Angles(0, 0.7, 0), H.oxblood, true)
L.pots(props, CFrame.new(-276, HEAD, -118), 4)
L.barrels(props, CFrame.new(-294, HEAD, 12), 3) -- lamp oil by the engine house west wall
L.crates(props, CFrame.new(-258, HEAD, 26), 3, 2.6)
-- sheep fold in the north-east corner
for _, seg in { { V(-226, HEAD, -138), V(-226, HEAD, -122) }, { V(-226, HEAD, -122), V(-202, HEAD, -122) } } do
	L.stoneWall(props, seg[1], seg[2], 2.6)
end
L.netPile(props, V(-214, HEAD, -130), 0.8)
L.crates(props, CFrame.new(-208, HEAD, -134), 2)
for _, p in { { -244, 2 }, { -232, -62 }, { -270, -64 }, { -214, -84 } } do
	L.lantern(props, V(p[1], HEAD, p[2]), p[1] == -244)
end
-- lamps up Beacon Road
for i = 1, 3 do
	local t = i / 4
	L.lantern(props, V(-120 - 80 * t, ROW + 20 * t, -11.4), false, 10)
end

-- ===== Spawns =====
L.groundSpawn(spawns, "GroundSpawn_Head_NW", V(-300, HEAD, -116), ZONE)
L.groundSpawn(spawns, "GroundSpawn_Head_SW", V(-298, HEAD, 6), ZONE)
L.groundSpawn(spawns, "GroundSpawn_Head_Centre", V(-262, HEAD, -44), ZONE)
L.groundSpawn(spawns, "GroundSpawn_Overlook", V(-158, HEAD, 0), ZONE)

print(`Zone6_BeaconHead built: {#Z:GetDescendants()} instances`)
