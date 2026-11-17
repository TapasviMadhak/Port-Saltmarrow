-- Zone 3: THE CANNERY. Wharf (Y=4) x[-230,-130], z[30,130] plus the stair yard x[-130,-118], z[6,70].
-- Saltmarrow Canning Co. works (power), the smokestack, and the Cliff Stairs up to Beacon Head.
local Z = L.zone("Zone3_Cannery")
local M, C, H = L.M, L.C, L.H
local ZONE = "3"
local Q, HEAD = L.QUAY_Y, L.HEAD_Y
local props = L.folder(Z, "Props")
local nodes = L.folder(Z, "Interactables")
local spawns = L.folder(Z, "ZombieSpawns")
local street = L.folder(Z, "Street")
local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- ===== Ground =====
L.pad(street, "WharfPad", CFrame.new(-180, 0, 80), Vector2.new(100, 100), Q, M.Concrete, Color3.fromRGB(120, 118, 112), M.Cobblestone)
for _, x in { -140, -134 } do -- wharf crane rails
	L.box(street, "WharfRail", CFrame.new(x, Q + 0.08, 86), Vector3.new(0.4, 0.16, 84), M.Metal, H.iron, { CanCollide = false })
end
L.box(street, "WharfCopingS", CFrame.new(-180, Q + 0.3, 129.3), Vector3.new(100, 0.6, 1.4), M.Slate, H.stoneDark)
L.box(street, "WharfCopingW", CFrame.new(-229.3, Q + 0.3, 80), Vector3.new(1.4, 0.6, 100), M.Slate, H.stoneDark)
L.box(street, "WharfCopingE", CFrame.new(-130.7, Q + 0.3, 100), Vector3.new(1.4, 0.6, 60), M.Slate, H.stoneDark)
L.bollardRow(props, V(-224, Q, 127), V(-136, Q, 127), 16)
L.bollardRow(props, V(-132.6, Q, 76), V(-132.6, Q, 122), 15)

-- ===== Cannery gate (from the Quay) at x=-118, z[30,70] =====
L.wall(Z, V(-118, Q, 30), V(-118, Q, 70), { height = 12, thickness = 1.4, mat = M.Brick, color = C.brickRed, trimColor = H.cream, openings = { { at = 20, w = 16, h = 12 } } }).Name = "CanneryGateWall"
for _, z in { 41.2, 58.8 } do
	L.box(Z, "GatePier", CFrame.new(-118, Q + 7.5, z), Vector3.new(2.6, 15, 2.6), M.Brick, C.brickDark)
	L.box(Z, "GatePierCap", CFrame.new(-118, Q + 15.3, z), Vector3.new(3.4, 0.6, 3.4), M.Concrete, H.cream)
	L.lantern(Z, V(-118, Q + 15.6, z), false, 2)
end
L.box(Z, "GateArch", CFrame.new(-118, Q + 13.6, 50), Vector3.new(0.6, 2.8, 15), M.Metal, H.iron)
local arch = L.board(Z, CFrame.lookAt(V(-117.5, Q + 13.6, 50), V(-80, Q + 13.6, 50)), "SALTMARROW CANNING Co.", 14, H.cream, H.oxblood)
arch.Name = "GateSign"
L.barrier(nodes, "Barrier_Quay_to_Cannery", L.frameAlong(V(-118, Q, 50), V(0, 0, 1)), 15.4, 0, "2", ZONE, { signText = "BOLT CUTTERS", requiredKey = "Key_Cannery", doorLabel = "Canning Co. Gate" })

-- ===== The works: x[-222,-146], z[58,122] =====
local works = L.building(Z, {
	name = "Cannery",
	center = V(-184, Q, 90),
	size = Vector2.new(76, 64),
	height = 24,
	thickness = 1.2,
	mat = M.Brick,
	color = C.brickRed,
	trimColor = H.cream,
	floorMat = M.Concrete,
	floorColor = Color3.fromRGB(110, 110, 108),
	N = {
		{ at = 38, w = 14, h = 12 }, -- loading door
		{ at = 12, w = 8, h = 6, sill = 5, glass = true },
		{ at = 64, w = 8, h = 6, sill = 5, glass = true },
		{ at = 12, w = 8, h = 4, sill = 16, glass = true },
		{ at = 64, w = 8, h = 4, sill = 16, glass = true },
	},
	E = {
		{ at = 32, w = 8, h = 10 },
		{ at = 12, w = 8, h = 6, sill = 5, glass = true },
		{ at = 52, w = 8, h = 6, sill = 5, glass = true },
	},
	S = {
		{ at = 22, w = 6, h = 9 },
		{ at = 44, w = 10, h = 5, sill = 12, glass = true },
		{ at = 62, w = 10, h = 5, sill = 12, glass = true },
	},
	W = {
		{ at = 16, w = 10, h = 5, sill = 12, glass = true },
		{ at = 32, w = 10, h = 5, sill = 12, glass = true },
		{ at = 48, w = 10, h = 5, sill = 12, glass = true },
	},
})
L.gable(works, "Roof", CFrame.new(-184, Q + 25, 90), Vector2.new(76, 64), 12, M.CorrodedMetal, Color3.fromRGB(96, 84, 76), 1.6)
for _, x in { -206, -184, -162 } do -- roof ventilators
	L.box(works, "Ventilator", CFrame.new(x, Q + 38, 90), Vector3.new(8, 3, 5), M.CorrodedMetal, Color3.fromRGB(80, 72, 66))
	L.box(works, "VentilatorCap", CFrame.new(x, Q + 39.8, 90), Vector3.new(9.4, 0.5, 6.4), M.CorrodedMetal, Color3.fromRGB(70, 64, 60))
end
L.board(works, CFrame.lookAt(V(-184, Q + 19.4, 57.6), V(-184, Q + 19.4, 20)), "SALTMARROW CANNING Co.  EST. 1887", 38, H.cream, H.oxblood)
L.wallLamp(works, CFrame.lookAt(V(-194, Q + 13.5, 57.8), V(-194, Q + 13.5, 20)))
L.wallLamp(works, CFrame.lookAt(V(-174, Q + 13.5, 57.8), V(-174, Q + 13.5, 20)))
L.wallLamp(works, CFrame.lookAt(V(-145.8, Q + 11.5, 84), V(-120, Q + 11.5, 84)))
-- sliding loading door, half open
L.box(works, "SlidingDoor", CFrame.new(-195, Q + 6, 57.2), Vector3.new(8, 12, 0.5), M.CorrodedMetal, Color3.fromRGB(96, 84, 76))
L.box(works, "DoorTrack", CFrame.new(-190, Q + 12.5, 57.2), Vector3.new(30, 0.4, 0.6), M.Metal, H.iron)

do -- interior, floor Y=4.4
	local fy = Q + 0.4
	-- two canning lines with conveyors and tins
	for li, lx in { -204, -172 } do
		local z0, z1 = 66, 100
		L.box(works, "ConveyorBed", CFrame.new(lx, fy + 2.6, (z0 + z1) / 2), Vector3.new(3, 0.5, z1 - z0), M.Metal, H.iron)
		L.box(works, "ConveyorBelt", CFrame.new(lx, fy + 2.9, (z0 + z1) / 2), Vector3.new(2.4, 0.12, z1 - z0 - 0.4), M.Fabric, H.tar)
		for z = z0 + 2, z1 - 2, 6 do
			for _, s in { -1.3, 1.3 } do
				L.box(works, "ConveyorLeg", CFrame.new(lx + s, fy + 1.2, z), Vector3.new(0.3, 2.4, 0.3), M.Metal, H.iron)
			end
		end
		for z = z0 + 1.5, z1 - 1.5, 2.2 do
			if (z * 7 + li) % 5 > 1 then
				L.cyl(works, "Tin", CFrame.new(lx + ((z % 3) - 1) * 0.3, fy + 3.5, z), 0.9, 1, M.Metal, H.brass, { CanCollide = false })
			end
		end
		-- filling machine straddling the line
		L.box(works, "Filler", CFrame.new(lx, fy + 6.5, 76), Vector3.new(5, 6, 5), M.Metal, H.seaGreen)
		L.box(works, "FillerHopper", CFrame.new(lx, fy + 10.6, 76), Vector3.new(4, 2.2, 4), M.Metal, H.iron)
		L.cyl(works, "FillerPipe", CFrame.new(lx, fy + 17, 76), 0.8, 11, M.Metal, H.iron)
		-- seamer at the end of the line
		L.cyl(works, "Seamer", CFrame.new(lx, fy + 5, 96), 3.4, 4.4, M.Metal, H.seaGreen)
		L.cyl(works, "SeamerWheel", CFrame.new(lx + 2, fy + 5.4, 96) * CFrame.Angles(0, 0, math.rad(90)), 2.6, 0.4, M.Metal, H.iron)
	end
	-- retort boilers along the west wall
	for _, z in { 70, 88, 106 } do
		L.cyl(works, "Retort", CFrame.new(-214, fy + 4.6, z) * CFrame.Angles(math.rad(90), 0, 0), 7, 13, M.CorrodedMetal, Color3.fromRGB(104, 88, 76))
		L.cyl(works, "RetortDoor", CFrame.new(-214, fy + 4.6, z + 6.7) * CFrame.Angles(math.rad(90), 0, 0), 6, 0.6, M.Metal, H.iron)
		for _, dz in { -4, 4 } do
			L.box(works, "RetortCradle", CFrame.new(-214, fy + 0.8, z + dz), Vector3.new(6, 1.6, 1.2), M.Concrete, C.concreteDark)
		end
		L.cyl(works, "SteamPipe", CFrame.new(-218, fy + 14, z), 0.9, 12, M.Metal, H.iron)
		L.cyl(works, "Gauge", CFrame.new(-210.4, fy + 6.5, z) * CFrame.Angles(0, 0, math.rad(90)), 1.2, 0.3, M.Metal, H.cream)
	end
	L.cyl(works, "SteamMain", CFrame.new(-218, fy + 19.6, 88) * CFrame.Angles(math.rad(90), 0, 0), 1.1, 44, M.Metal, H.iron)
	-- packing area: stacked cartons and tin pallets
	L.crates(works, CFrame.new(-190, fy, 112) * CFrame.Angles(0, 0.2, 0), 9)
	L.crates(works, CFrame.new(-204, fy, 114), 5, 2.6)
	for _, p in { { -188, 68 }, { -188, 76 }, { -156, 64 }, { -156, 72 } } do
		L.box(works, "TinPallet", CFrame.new(p[1], fy + 0.3, p[2]), Vector3.new(5, 0.6, 5), M.WoodPlanks, C.wood)
		L.box(works, "TinStack", CFrame.new(p[1], fy + 2.4, p[2]), Vector3.new(4.4, 3.6, 4.4), M.Metal, H.brass)
		L.box(works, "TinStackBand", CFrame.new(p[1], fy + 2.4, p[2]), Vector3.new(4.5, 1, 4.5), M.Fabric, H.oxblood)
	end
	-- overhead: roof trusses and lamps
	for _, x in { -210, -197, -184, -171, -158 } do
		L.box(works, "Truss", CFrame.new(x, Q + 23, 90), Vector3.new(0.8, 1.2, 61), M.Metal, H.iron)
	end
	for _, p in { { -204, 72 }, { -204, 104 }, { -172, 72 }, { -184, 90 }, { -156, 88 } } do
		L.hangLamp(works, V(p[1], Q + 22.4, p[2]), 7, nil, 34)
	end
	-- upper catwalk gallery along the west wall & boiler gauges/piping
	L.box(works, "CatwalkDeck", CFrame.new(-218, fy + 12.2, 88), Vector3.new(6.5, 0.5, 48), M.Metal, H.iron)
	L.railing(works, V(-215, fy + 12.45, 64), V(-215, fy + 12.45, 112), "iron", 3.2)
	L.synty(works, "Prop_Ladder_01", CFrame.lookAt(V(-214.2, fy, 66), V(-190, fy, 66)), { scale = 0.78 })
	for _, pz in { 78, 97 } do
		L.fitMesh(works, "Prop_Tech_Pipe_01", CFrame.new(-217, fy, pz), Vector3.new(2.6, 2.6, 6.4), "RetortPipe")
		L.fitMesh(works, "Prop_Tech_Cog_01", CFrame.lookAt(V(-210.4, fy + 4.4, pz), V(-190, fy + 4.4, pz)), Vector3.new(2.2, 2.2, 0.5), "ValveWheel")
	end
	-- generator room in the south-east corner: x[-166,-147], z[104,121]
	L.wall(works, V(-166, fy, 104), V(-147.2, fy, 104), { height = 12, thickness = 0.8, mat = M.Brick, color = C.brickDark, noCornice = true, openings = { { at = 5, w = 5, h = 8 }, { at = 13, w = 6, h = 3.5, sill = 4, glass = true } } }).Name = "GeneratorRoomN"
	L.wall(works, V(-166, fy, 104), V(-166, fy, 120.8), { height = 12, thickness = 0.8, mat = M.Brick, color = C.brickDark, noCornice = true }).Name = "GeneratorRoomW"
	L.box(works, "GeneratorRoomRoof", CFrame.new(-156.4, fy + 12.3, 112.4), Vector3.new(20, 0.6, 17.6), M.WoodPlanks, C.woodDark)
	L.crates(works, CFrame.new(-156, fy + 12.6, 112), 4, 2.6)
	L.box(works, "GeneratorBed", CFrame.new(-154, fy + 0.5, 114), Vector3.new(12, 1, 6), M.Concrete, C.concreteDark)
	L.cyl(works, "GeneratorDrum", CFrame.new(-156, fy + 3.4, 114) * CFrame.Angles(0, 0, math.rad(90)), 4.6, 6, M.Metal, H.seaGreen)
	L.box(works, "GeneratorEngine", CFrame.new(-150.6, fy + 3, 114), Vector3.new(4, 4, 4.4), M.Metal, H.iron)
	L.cyl(works, "Flywheel", CFrame.new(-159.6, fy + 3.4, 114) * CFrame.Angles(0, 0, math.rad(90)), 5.4, 0.6, M.Metal, H.iron)
	L.cyl(works, "Exhaust", CFrame.new(-150.6, fy + 8.4, 114), 0.9, 7, M.Metal, H.iron)
	L.fitMesh(works, "Prop_Tech_SwitchBoard_01", CFrame.lookAt(V(-164.2, fy, 117.5), V(-150, fy, 117.5)), Vector3.new(2.8, 7.2, 2.2), "DynamoSwitchboard")
	L.fitMesh(works, "Prop_Tech_Turbine_01", CFrame.lookAt(V(-155, fy + 1.0, 114), V(-155, fy + 1.0, 100)), Vector3.new(4.2, 5.2, 2.0), "DynamoTurbine")
	L.fitMesh(works, "Prop_Tech_Cog_02", CFrame.lookAt(V(-159.6, fy + 3.4, 114), V(-170, fy + 3.4, 114)), Vector3.new(3.8, 3.8, 0.7), "DynamoGear")
	L.hangLamp(works, V(-156, fy + 11.8, 112), 1.6, nil, 22)
	local sw = L.model(nodes, "PowerSwitch_Cannery")
	sw.PrimaryPart = L.box(sw, "Panel", CFrame.lookAt(V(-156, fy + 5, 120.2), V(-156, fy + 5, 100)), Vector3.new(4, 5, 0.6), M.Metal, H.iron)
	L.box(sw, "Lever", CFrame.new(-156, fy + 5.6, 119.6) * CFrame.Angles(math.rad(-35), 0, 0), Vector3.new(0.5, 2.6, 0.5), M.Metal, H.oxblood)
	L.box(sw, "LeverKnob", CFrame.new(-156, fy + 6.8, 118.8), Vector3.new(0.9, 0.9, 0.9), M.Metal, H.brass)
	L.box(sw, "DialOff", CFrame.new(-157.2, fy + 3.8, 119.85), Vector3.new(0.8, 0.8, 0.1), M.Neon, Color3.fromRGB(255, 80, 60), { CanCollide = false })
	L.tag(sw, "PowerSwitch", { ZoneId = ZONE })
	local swLabel = L.box(sw, "Label", CFrame.lookAt(V(-156, fy + 8.6, 120.3), V(-156, fy + 8.6, 100)), Vector3.new(6, 1.4, 0.2), M.Metal, H.cream)
	L.label(swLabel, Enum.NormalId.Front, "MAIN DYNAMO", H.tar, Enum.Font.Antique)
	-- quest pieces
	L.node(nodes, "QuestPart_CoilBattery", CFrame.new(-149, fy + 2.2, 107), Vector3.new(2.4, 3, 2.4), M.Metal, H.brass, "QuestPart", { PartId = "CoilBattery", ZoneId = ZONE })
	L.box(works, "BatteryShelf", CFrame.new(-149, fy + 0.4, 107), Vector3.new(3.4, 0.8, 3.4), M.WoodPlanks, C.woodDark)
	L.stickyNote(nodes, CFrame.lookAt(V(-160, fy + 6, 59.9), V(-160, fy + 6, 80)) * CFrame.Angles(math.rad(90), 0, 0), "CodeClue", 2, ZONE).Name = "CodeClue_ShiftBoard"
	L.box(works, "ShiftBoard", CFrame.lookAt(V(-160, fy + 6, 59.75), V(-160, fy + 6, 80)), Vector3.new(7, 4.6, 0.2), M.WoodPlanks, C.woodDark)
	L.node(nodes, "LampFuse_1", CFrame.new(-172, fy + 3.4, 99), Vector3.new(0.8, 1.6, 0.8), M.Neon, H.storm, "LampFuse", { Index = 1, ZoneId = ZONE })
	L.node(nodes, "MysteryBoxSpot_Cannery", CFrame.new(-184, fy + 1.3, 119), Vector3.new(6, 2.6, 3), M.WoodPlanks, C.woodDark, "MysteryBoxSpot", { ZoneId = ZONE })
	L.wallBuy(nodes, CFrame.lookAt(V(-166, fy + 6, 59.8), V(-166, fy + 6, 80)), "Shotgun", 1500, ZONE)
	-- foreman's office corner & worker lockers by the east door
	L.box(works, "ForemanDesk", CFrame.new(-151, fy + 1.5, 98), Vector3.new(4, 3, 7), M.WoodPlanks, C.wood)
	L.fitMesh(works, "Prop_ShopInterior_Chair_01", CFrame.lookAt(V(-154, fy, 98), V(-150, fy, 98)), Vector3.new(1.8, 3.4, 2), "ForemanChair")
	local sl = L.fitMesh(works, "Item_BookPile_01", CFrame.new(-151, fy + 3.0, 100.2), Vector3.new(1.3, 0.7, 1.2), "ShiftLedger")
	if sl then
		sl.CanCollide = false
	end
	L.objectiveKey(nodes, "ObjectiveKey_UpperLobby", CFrame.new(-151, fy + 3.0, 98.2) * CFrame.Angles(0, math.rad(-90), 0), "Key_UpperLobby", "UPPER LOBBY KEY", ZONE)
	local fi = L.fitMesh(works, "Item_Inkwell_01", CFrame.new(-151, fy + 3.0, 96.5), Vector3.new(0.6, 0.9, 0.8), "ForemanInk")
	if fi then
		fi.CanCollide = false
	end
	local fl = L.fitMesh(works, "Prop_Lantern_01", CFrame.new(-151.5, fy + 3.0, 95.3), Vector3.new(0.75, 1.5, 0.75), "ForemanLantern")
	if fl then
		fl.CanCollide = false
	end
	L.synty(works, "Prop_ShopInterior_Shelf_02", CFrame.lookAt(V(-148.2, fy, 74), V(-170, fy, 74)), { scale = 1.4 })
	L.fitMesh(works, "Prop_WeaponRack_01", CFrame.lookAt(V(-148.4, fy, 80), V(-170, fy, 80)), Vector3.new(1.6, 4.4, 5.4), "ToolRack")
	for i = 0, 2 do
		L.box(works, "WorkerLocker", CFrame.new(-148.4, fy + 3.5, 63 + i * 2.8), Vector3.new(2.2, 7, 2.4), M.Metal, H.slateBlue)
	end
	do
		local tc = L.model(works, "TimeClock")
		local tcf = CFrame.lookAt(V(-147.4, fy + 6, 97), V(-170, fy + 6, 97))
		tc.PrimaryPart = L.box(tc, "Case", tcf, Vector3.new(2, 3, 0.8), M.WoodPlanks, C.woodDark)
		L.cyl(tc, "Dial", tcf * CFrame.new(0, 0.45, -0.42) * CFrame.Angles(math.rad(90), 0, 0), 1.4, 0.1, M.Metal, H.cream, { CanCollide = false })
		L.cyl(tc, "Rim", tcf * CFrame.new(0, 0.45, -0.40) * CFrame.Angles(math.rad(90), 0, 0), 1.54, 0.08, M.Metal, H.brass, { CanCollide = false })
		L.box(tc, "CardSlot", tcf * CFrame.new(0, -0.85, -0.42), Vector3.new(0.9, 0.25, 0.12), M.Metal, H.iron, { CanCollide = false })
		L.cyl(tc, "Bell", tcf * CFrame.new(0, 1.72, 0), 0.7, 0.45, M.Metal, H.brass, { CanCollide = false })
	end
end

-- ===== Yard z[30,58]: smokestack, oil tanks, stores =====
local stack = L.cyl(Z, "Smokestack", CFrame.new(-222, Q + 27, 38), 8, 54, M.Brick, C.brickRed)
L.cyl(Z, "SmokestackBase", CFrame.new(-222, Q + 3, 38), 11, 6, M.Brick, C.brickDark)
L.cyl(Z, "SmokestackCrown", CFrame.new(-222, Q + 53, 38), 9, 3, M.Brick, C.brickDark)
local smokeSrc = L.box(Z, "SmokeSource", CFrame.new(-222, Q + 55, 38), Vector3.new(4, 0.4, 4), M.Slate, H.tar, { CanCollide = false })
L.smoke(smokeSrc, 9, true)
for _, x in { -206, -193 } do
	L.cyl(props, "OilTank", CFrame.new(x, Q + 7.6, 38), 11, 14, M.CorrodedMetal, Color3.fromRGB(110, 92, 78))
	L.cyl(props, "OilTankBase", CFrame.new(x, Q + 0.4, 38), 12, 0.8, M.Concrete, C.concreteDark)
	L.cyl(props, "OilTankLid", CFrame.new(x, Q + 14.8, 38), 9, 0.5, M.CorrodedMetal, Color3.fromRGB(90, 76, 66))
	L.box(props, "TankLadder", CFrame.new(x, Q + 7.4, 43.7), Vector3.new(1.6, 14.4, 0.2), M.DiamondPlate, H.iron, { Transparency = 0.3 })
end
local tankSign = L.box(props, "TankSign", CFrame.lookAt(V(-199.5, Q + 9, 44.2), V(-199.5, Q + 9, 80)), Vector3.new(8, 2, 0.2), M.Metal, H.cream)
L.label(tankSign, Enum.NormalId.Front, "FISH OIL", H.oxblood, Enum.Font.Antique)
L.box(props, "TankPipe", CFrame.new(-199.5, Q + 4, 38), Vector3.new(2, 0.8, 0.8), M.Metal, H.iron)
L.crates(props, CFrame.new(-168, Q, 38) * CFrame.Angles(0, 0.3, 0), 10)
L.crates(props, CFrame.new(-152, Q, 52), 4)
L.barrels(props, CFrame.new(-144.5, Q, 50), 6)
L.barrels(props, CFrame.new(-140, Q, 36), 4)
L.wreck(props, "Veh_Car_Van", CFrame.new(-150, Q, 40) * CFrame.Angles(0, math.rad(80), 0), false)
L.synty(props, "Prop_Pallet", CFrame.new(-160, Q, 46))
L.synty(props, "Prop_Pallet", CFrame.new(-136, Q, 60) * CFrame.Angles(0, 0.5, 0))
L.lantern(props, V(-170, Q, 32), true)
L.lantern(props, V(-134, Q, 70))
L.lantern(props, V(-226, Q, 62))
L.lantern(props, V(-226, Q, 124))
L.lantern(props, V(-150, Q, 126))
L.perk(nodes, CFrame.lookAt(V(-170, Q, 56.2), V(-170, Q, 30)), "RapidFire", 2000, Color3.fromRGB(220, 150, 50), ZONE)

-- wharf aprons: fish boxes, hose reels, a steam derrick on the east rails
L.crates(props, CFrame.new(-206, Q, 123) * CFrame.Angles(0, 0.1, 0), 5, 2.4)
L.pots(props, CFrame.new(-170, Q, 126), 6)
L.netPile(props, V(-226, Q, 100))
L.ropeCoil(props, V(-226, Q, 72))
L.ropeCoil(props, V(-160, Q, 126))
local derrick = L.model(Z, "SteamDerrick")
do
	local dx, dz = -137, 104
	L.box(derrick, "Carriage", CFrame.new(dx, Q + 1.4, dz), Vector3.new(8, 2.8, 9), M.Metal, H.iron)
	L.box(derrick, "House", CFrame.new(dx, Q + 5.8, dz - 1), Vector3.new(7, 6, 6), M.CorrodedMetal, Color3.fromRGB(104, 88, 76))
	L.cyl(derrick, "Boiler", CFrame.new(dx, Q + 7, dz - 3.4), 3, 8, M.Metal, H.iron)
	local jb, jt = V(dx, Q + 6, dz + 3), V(dx + 16, Q + 26, dz + 14)
	L.box(derrick, "Jib", CFrame.lookAt((jb + jt) / 2, jt), Vector3.new(1.2, 1.2, (jt - jb).Magnitude), M.Metal, H.oxblood)
	L.box(derrick, "Cable", CFrame.new(jt.X, Q + 16, jt.Z), Vector3.new(0.2, 20, 0.2), M.Metal, H.iron, { CanCollide = false })
	L.crate(derrick, CFrame.new(jt.X, Q + 3, jt.Z) * CFrame.Angles(0, 0.4, 0), 3.4)
end
L.boat(props, { name = "Trawler_Cormorant", color = H.tar, length = 50, beam = 15 }, CFrame.lookAt(V(-186, 0, 140), V(-300, 0, 140)))
L.rope(props, V(-200, Q + 1.8, 127), V(-204, 3.6, 133), 1, 0.25)
L.rope(props, V(-168, Q + 1.8, 127), V(-166, 3.6, 133), 1, 0.25)

-- ===== Stair yard x[-130,-118], z[6,30] and the Cliff Stairs up to Beacon Head =====
L.stairs(street, "CliffStairs", V(-130, Q, 25), V(-200, HEAD, 25), 10, M.Slate, H.stoneDark)
L.sealedBarrier(Z, "Sealed_Cannery_to_BeaconHead", L.frameAlong(V(-198.8, HEAD, 25), V(0, 0, 1)), 13, "CLIFF SEALED")
L.sealedBarrier(Z, "Sealed_CliffStairs_Bottom", L.frameAlong(V(-131, Q, 25), V(0, 0, 1)), 12, "CLIFF SEALED")
L.fingerPost(props, V(-127, Q, 33), V(-200, Q, 25), "CLIFF STAIRS")
L.wallLamp(props, CFrame.lookAt(V(-130.2, Q + 12, 12), V(-110, Q + 12, 12)))
L.crates(props, CFrame.new(-124, Q, 10), 4)
L.barrels(props, CFrame.new(-122, Q, 20), 2)
-- iron handrail posts with lamps up the stairs
for i = 1, 3 do
	local t = i / 4
	L.lantern(props, V(-130 - 70 * t, Q + 30 * t, 30.4), false, 9)
end

-- ===== Spawns =====
L.seaSpawn(spawns, "SeaSpawn_Wharf_S", V(-192, Q, 125.5), ZONE)
L.seaSpawn(spawns, "SeaSpawn_Wharf_W", V(-226, Q, 86), ZONE)
L.seaSpawn(spawns, "SeaSpawn_Wharf_E", V(-136, Q, 88), ZONE)
L.groundSpawn(spawns, "GroundSpawn_StairYard", V(-124, Q, 14), ZONE)
L.groundSpawn(spawns, "GroundSpawn_Yard", V(-214, Q, 52), ZONE)

print(`Zone3_Cannery built: {#Z:GetDescendants()} instances`)
