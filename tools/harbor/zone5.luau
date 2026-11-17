-- Zone 5: THE BOATYARD (Y=4) x[200,300], z[-60,70]. Tregarth & Son, boatbuilders: the big shed with a
-- hull on the stocks (weapon bench), a trawler hauled out on the slip, winch house and timber stores.
local Z = L.zone("Zone5_Boatyard")
local M, C, H = L.M, L.C, L.H
local ZONE = "5"
local Q, ROW = L.QUAY_Y, L.ROW_Y
local props = L.folder(Z, "Props")
local nodes = L.folder(Z, "Interactables")
local spawns = L.folder(Z, "ZombieSpawns")
local street = L.folder(Z, "Street")
local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- ===== Ground =====
L.pad(street, "BoatyardPad", CFrame.new(250, 0, 5), Vector2.new(100, 130), Q, M.Ground, Color3.fromRGB(104, 96, 84), M.Cobblestone)
L.box(street, "HardStanding", CFrame.new(262, Q + 0.06, 36), Vector3.new(30, 0.12, 68), M.Concrete, Color3.fromRGB(116, 114, 108))
-- slipway into the water with launching rails
local slipLow, slipHigh = V(262, -3, 112), V(262, Q, 70)
L.ramp(street, "Slipway", slipLow, slipHigh, 24, M.Concrete, Color3.fromRGB(110, 110, 106))
local scf = L.frameAlong(slipHigh, slipLow - slipHigh)
local slen = (slipLow - slipHigh).Magnitude
for _, s in { -5, 5 } do
	L.box(street, "SlipRail", scf * CFrame.new(slen / 2, 0.12, s), Vector3.new(slen, 0.24, 0.5), M.Metal, H.iron, { CanCollide = false })
	L.box(street, "SlipRailYard", CFrame.new(262 + s, Q + 0.2, 36), Vector3.new(0.5, 0.24, 68), M.Metal, H.iron, { CanCollide = false })
end
for i = 1, 6 do
	L.box(street, "SlipSleeper", scf * CFrame.new(i * slen / 7, 0.06, 0), Vector3.new(1.2, 0.16, 14), M.WoodPlanks, H.tar, { CanCollide = false })
end

-- ===== Gate from the Quay at x=200, z[30,70]; wall closing z[6,30] =====
L.wall(Z, V(200, Q, 30), V(200, Q, 70), { height = 10, thickness = 1, mat = M.WoodPlanks, color = H.tar, trimColor = H.driftwood, openings = { { at = 20, w = 16, h = 10 } } }).Name = "BoatyardGateWall"
L.wall(Z, V(200, Q, 6), V(200, Q, 30), { height = 10, thickness = 1, mat = M.WoodPlanks, color = H.tar, trimColor = H.driftwood }).Name = "BoatyardWallN"
for _, z in { 41.4, 58.6 } do
	L.box(Z, "GatePost", CFrame.new(200, Q + 7, z), Vector3.new(1.8, 14, 1.8), M.WoodPlanks, H.tar)
end
L.box(Z, "GateBeam", CFrame.new(200, Q + 13.2, 50), Vector3.new(1.2, 1.2, 19), M.WoodPlanks, H.tar)
L.board(Z, CFrame.lookAt(V(199.4, Q + 15, 50), V(150, Q + 15, 50)), "TREGARTH & SON  BOATBUILDERS", 18)
L.barrier(nodes, "Barrier_Quay_to_Boatyard", L.frameAlong(V(200, Q, 50), V(0, 0, 1)), 15.4, 0, "2", ZONE, { signText = "BOATYARD KEY", requiredKey = "Key_Boatyard", doorLabel = "Boat Builders Gate" })

-- ===== Ropewalk Stairs up to Lantern Row: (222,4,-30) -> (200,14,-30) =====
L.stairs(street, "RopewalkStairs", V(222, Q, -30), V(200, ROW, -30), 10, M.Slate, H.stone)
L.sealedBarrier(Z, "Sealed_Boatyard_to_Row", L.frameAlong(V(201.4, ROW, -30), V(0, 0, 1)), 13, "STORM SEALED")
L.fingerPost(props, V(226, Q, -22), V(200, Q, -30), "LANTERN ROW")

-- ===== Boat shed: x[234,294], z[-54,-10] =====
local shed = L.building(Z, {
	name = "BoatShed",
	center = V(264, Q, -32),
	size = Vector2.new(60, 44),
	height = 20,
	mat = M.WoodPlanks,
	color = H.driftwood,
	trimColor = H.tar,
	floorMat = M.WoodPlanks,
	floorColor = Color3.fromRGB(120, 104, 84),
	S = { { at = 30, w = 24, h = 15 } },
	W = { { at = 22, w = 5, h = 8.5 }, { at = 10, w = 6, h = 4, sill = 5, glass = true }, { at = 34, w = 6, h = 4, sill = 5, glass = true } },
	E = { { at = 12, w = 6, h = 4, sill = 5, glass = true }, { at = 32, w = 6, h = 4, sill = 5, glass = true } },
})
L.gable(shed, "Roof", CFrame.new(264, Q + 21, -32) * CFrame.Angles(0, math.rad(90), 0), Vector2.new(44, 60), 11, M.CorrodedMetal, Color3.fromRGB(96, 86, 78), 1.6)
L.board(shed, CFrame.lookAt(V(264, Q + 18, -9.6), V(264, Q + 18, 30)), "TREGARTH & SON", 22)
L.wallLamp(shed, CFrame.lookAt(V(248, Q + 13, -9.8), V(248, Q + 13, 30)))
L.wallLamp(shed, CFrame.lookAt(V(280, Q + 13, -9.8), V(280, Q + 13, 30)))
L.wallLamp(shed, CFrame.lookAt(V(233.8, Q + 10.5, -28), V(210, Q + 10.5, -28)))
do -- interior, floor Y=4.4: curved hull-in-frame on the stocks, draughting desk, benches, timber racks
	local fy = Q + 0.4
	local hull = L.model(shed, "HullOnStocks")
	local hx = 264
	L.box(hull, "Keel", CFrame.new(hx, fy + 2.2, -30), Vector3.new(1, 1.2, 34), M.WoodPlanks, C.wood)
	for _, z in { -44, -36, -28, -20, -14 } do
		L.box(hull, "StockBlock", CFrame.new(hx, fy + 0.8, z), Vector3.new(5.4, 1.6, 2), M.WoodPlanks, H.tar)
	end
	L.rod(hull, "StemLow", V(hx, fy + 2.2, -13), V(hx, fy + 5.6, -11.4), 0.95, M.WoodPlanks, C.wood)
	L.rod(hull, "StemTop", V(hx, fy + 5.6, -11.4), V(hx, fy + 9.4, -10.2), 0.85, M.WoodPlanks, C.wood)
	L.box(hull, "SternPost", CFrame.new(hx, fy + 5.8, -47), Vector3.new(1, 7.6, 1.1), M.WoodPlanks, C.wood)
	L.box(hull, "Rudder", CFrame.new(hx, fy + 4.4, -48.3), Vector3.new(0.45, 4.6, 1.8), M.WoodPlanks, H.tar)
	for i = 0, 11 do
		local z = -45.5 + i * 3.1
		local half = 6.6 * math.sin(math.pi * (i + 1.1) / 13.4)
		L.box(hull, "FloorTimber", CFrame.new(hx, fy + 2.9, z), Vector3.new(half * 0.95, 0.5, 0.55), M.WoodPlanks, C.wood)
		for _, s in { -1, 1 } do
			local p0 = V(hx + s * half * 0.45, fy + 2.95, z)
			local p1 = V(hx + s * half * 0.88, fy + 5.1, z)
			local p2 = V(hx + s * (half * 1.06), fy + 8.3, z)
			L.rod(hull, "BilgeRib", p0, p1, 0.46, M.WoodPlanks, C.wood)
			L.rod(hull, "TopFuttock", p1, p2, 0.44, M.WoodPlanks, C.wood)
		end
	end
	for _, s in { -1, 1 } do -- bent garboard & sheer strakes + shores
		L.box(hull, "Stringer", CFrame.new(hx + s * 4.5, fy + 4.5, -30) * CFrame.Angles(0, 0, s * math.rad(-24)), Vector3.new(0.35, 0.6, 30), M.WoodPlanks, H.driftwood)
		L.box(hull, "Strake", CFrame.new(hx + s * 5.8, fy + 6.4, -30) * CFrame.Angles(0, 0, s * math.rad(-14)), Vector3.new(0.3, 1.4, 29), M.WoodPlanks, C.wood:Lerp(H.cream, 0.2))
		L.box(hull, "StrakeLow", CFrame.new(hx + s * 3.8, fy + 3.8, -30) * CFrame.Angles(0, 0, s * math.rad(-38)), Vector3.new(0.3, 1.2, 27), M.WoodPlanks, C.wood:Lerp(H.cream, 0.12))
		for _, z in { -40, -30, -20 } do
			L.box(hull, "Shore", CFrame.new(hx + s * 8.6, fy + 3, z) * CFrame.Angles(0, 0, s * math.rad(38)), Vector3.new(0.6, 8, 0.6), M.WoodPlanks, H.tar)
		end
	end
	-- staging plank alongside & leaning ladder
	L.box(shed, "Staging", CFrame.new(253, fy + 4.2, -30), Vector3.new(3, 0.3, 26), M.WoodPlanks, C.wood)
	for _, z in { -41, -30, -19 } do
		L.box(shed, "StagingTrestle", CFrame.new(253, fy + 2.1, z), Vector3.new(3.4, 4.2, 0.6), M.WoodPlanks, H.tar)
	end
	L.synty(shed, "Prop_Ladder_01", CFrame.lookAt(V(251.2, fy, -24), V(264, fy, -24)) * CFrame.Angles(math.rad(14), 0, 0), { scale = 0.72 })
	-- draughtsman's office corner (NW) + weapon/tool rack
	local desk = L.synty(shed, "Prop_ShopInterior_Desk_01", CFrame.lookAt(V(240, fy, -46.5), V(260, fy, -46.5)), { scale = 1.2 })
	local dFallback = fy + (if desk then desk.Size.Y * 0.615 else 2.39)
	L.fitMesh(shed, "Prop_ShopInterior_Chair_01", CFrame.lookAt(V(242.5, fy, -46.5), V(239, fy, -46.5)), Vector3.new(1.8, 3.4, 2), "ShipwrightChair")
	local hb = L.fitMesh(shed, "Item_BookPile_01", CFrame.new(240, L.surfaceY(desk, 240, -45.5, dFallback), -45.5), Vector3.new(1.3, 0.7, 1.2), "HullBooks")
	if hb then
		hb.CanCollide = false
	end
	local di = L.fitMesh(shed, "Item_Inkwell_01", CFrame.new(240.2, L.surfaceY(desk, 240.2, -47.4, dFallback), -47.4), Vector3.new(0.6, 0.9, 0.8), "DraftInk")
	if di then
		di.CanCollide = false
	end
	L.cyl(shed, "HullScroll", CFrame.new(240.3, L.surfaceY(desk, 240.3, -46.4, dFallback) + 0.12, -46.4) * CFrame.Angles(math.rad(90), 0, 0.3), 0.24, 1.6, M.Fabric, H.cream, { CanCollide = false })
	L.fitMesh(shed, "Prop_WeaponRack_01", CFrame.lookAt(V(235.6, fy, -26), V(255, fy, -26)), Vector3.new(1.6, 4.4, 5.4), "AdzeRack")
	L.wallPicture(shed, CFrame.lookAt(V(235.4, fy + 6.5, -48), V(260, fy + 6.5, -48)), 4.6, 3.2, H.slateBlue)
	-- east wall: long workbench with the weapon bench
	L.box(shed, "Workbench", CFrame.new(290.4, fy + 1.7, -32), Vector3.new(4, 3.4, 30), M.WoodPlanks, C.wood)
	L.box(shed, "ToolBoard", CFrame.lookAt(V(292.7, fy + 8, -32), V(270, fy + 8, -32)), Vector3.new(20, 5, 0.3), M.WoodPlanks, C.woodDark)
	for i = 0, 7 do
		L.box(shed, "Tool", CFrame.new(292.4, fy + 8 + (i % 2) * 0.6, -40.5 + i * 2.4), Vector3.new(0.2, 2.2 + (i % 3) * 0.5, 0.5), M.Metal, H.iron, { CanCollide = false })
	end
	L.box(shed, "Vice", CFrame.new(289.4, fy + 3.9, -20), Vector3.new(1.4, 1, 1.8), M.Metal, H.iron)
	L.objectiveKey(nodes, "ObjectiveKey_Cannery", CFrame.new(289.8, fy + 3.4, -25) * CFrame.Angles(0, math.rad(-90), 0), "Key_Cannery", "BOLT CUTTERS", ZONE)
	local bench = L.model(nodes, "WeaponBench_BoatShed")
	bench.PrimaryPart = L.box(bench, "Top", CFrame.new(290, fy + 3.55, -34), Vector3.new(3.6, 0.3, 8), M.Metal, H.iron)
	L.box(bench, "Clamp", CFrame.new(290, fy + 4.2, -31.4), Vector3.new(1.2, 1, 0.8), M.Metal, H.brass)
	L.box(bench, "Clamp2", CFrame.new(290, fy + 4.2, -36.6), Vector3.new(1.2, 1, 0.8), M.Metal, H.brass)
	L.box(bench, "Blueprint", CFrame.new(290.2, fy + 3.74, -34) * CFrame.Angles(0, 0.1, 0), Vector3.new(2.8, 0.06, 4.4), M.Fabric, H.slateBlue, { CanCollide = false })
	local benchGlow = L.box(bench, "BenchLamp", CFrame.new(291.6, fy + 6.4, -34), Vector3.new(0.6, 0.6, 2), M.Neon, H.storm, { CanCollide = false })
	local bl = Instance.new("PointLight")
	bl.Color = H.storm
	bl.Range = 16
	bl.Brightness = 1.2
	bl.Parent = benchGlow
	L.tag(bench, "WeaponBench", { ZoneId = ZONE, Builds = "StormglassLance" })
	-- north wall: timber racks with the lance shaft among the spars
	for _, x in { 244, 262, 280 } do
		for lvl = 0, 2 do
			L.box(shed, "RackArm", CFrame.new(x, fy + 3 + lvl * 3.4, -51.6), Vector3.new(0.6, 0.6, 3.6), M.WoodPlanks, H.tar)
		end
		L.box(shed, "RackPost", CFrame.new(x, fy + 6, -53), Vector3.new(0.8, 12, 0.8), M.WoodPlanks, H.tar)
	end
	for lvl = 0, 2 do
		for k = 0, 2 do
			L.box(shed, "Plank", CFrame.new(262, fy + 3.5 + lvl * 3.4, -52.6 + k * 0.9), Vector3.new(40 - k * 4, 0.4, 0.8), M.WoodPlanks, C.wood:Lerp(H.cream, 0.1 * (lvl + k)))
		end
	end
	L.node(nodes, "QuestPart_LanceShaft", CFrame.new(250, fy + 10.9, -51.4) * CFrame.Angles(0, 0, 0), Vector3.new(12, 0.5, 0.5), M.Metal, H.brass, "QuestPart", { PartId = "LanceShaft", ZoneId = ZONE })
	-- steam box, paint, sawdust, saw horses
	L.box(shed, "SteamBox", CFrame.new(240, fy + 2, -22), Vector3.new(3, 2.4, 16), M.WoodPlanks, H.tar)
	L.cyl(shed, "SteamBoiler", CFrame.new(240, fy + 2.4, -12.6), 3.4, 4.8, M.Metal, H.iron)
	for i, p in { { 276, -16 }, { 279, -15 }, { 277.5, -18 } } do
		L.cyl(shed, "PaintTin", CFrame.new(p[1], fy + 0.8, p[2]), 1.6, 1.6, M.Metal, ({ H.oxblood, H.slateBlue, H.whitewash })[i])
	end
	L.fitMesh(shed, "Prop_Crate_Wood_02", CFrame.new(283, fy, -49), Vector3.new(3.2, 3.2, 3.2), "Fasteners")
	for _, z in { -44, -38 } do
		L.box(shed, "SawHorse", CFrame.new(278, fy + 1.6, z), Vector3.new(6, 0.5, 0.8), M.WoodPlanks, C.wood)
		for _, x in { 275.6, 280.4 } do
			L.box(shed, "SawHorseLeg", CFrame.new(x, fy + 0.8, z), Vector3.new(0.4, 1.6, 2.4), M.WoodPlanks, C.wood)
		end
	end
	L.box(shed, "PlankOnHorses", CFrame.new(278, fy + 2.05, -41), Vector3.new(1.4, 0.4, 12), M.WoodPlanks, C.wood:Lerp(H.cream, 0.25))
	for _, p in { { 258, -18, 6, 4 }, { 270, -40, 5, 5 }, { 282, -26, 4, 6 } } do
		L.box(shed, "Sawdust", CFrame.new(p[1], fy + 0.03, p[2]), Vector3.new(p[3], 0.06, p[4]), M.Sand, Color3.fromRGB(190, 164, 116), { CanCollide = false })
	end
	for _, x in { 250, 264, 278 } do
		L.box(shed, "TieBeam", CFrame.new(x, Q + 19.4, -32), Vector3.new(0.8, 1, 42), M.WoodPlanks, H.tar)
	end
	L.hangLamp(shed, V(250, Q + 19, -32), 5, nil, 32)
	L.hangLamp(shed, V(278, Q + 19, -32), 5, nil, 32)
	L.hangLamp(shed, V(264, Q + 19, -16), 4, nil, 26)
	L.wallBuy(nodes, CFrame.lookAt(V(235.2, fy + 6, -44), V(260, fy + 6, -44)), "Shotgun", 1500, ZONE)
	L.node(nodes, "AmmoCache_BoatShed", CFrame.new(238, fy + 1.3, -36), Vector3.new(3, 2.6, 4), M.Metal, H.seaGreen, "AmmoCache", { ZoneId = ZONE })
end

-- ===== Trawler "Speedwell" hauled out on the cradle =====
local hauled = L.boat(Z, { name = "Trawler_Speedwell", color = Color3.fromRGB(136, 128, 116), length = 52, beam = 15 }, CFrame.lookAt(V(262, Q + 4.4, 34), V(262, Q + 4.4, 200)))
for _, z in { 16, 28, 40, 52 } do
	L.box(hauled, "CradleBeam", CFrame.new(262, Q + 1, z), Vector3.new(18, 1.6, 1.6), M.WoodPlanks, H.tar)
	for _, s in { -1, 1 } do
		L.box(hauled, "CradleProp", CFrame.new(262 + s * 9.6, Q + 3.6, z) * CFrame.Angles(0, 0, s * math.rad(24)), Vector3.new(0.8, 7.6, 0.8), M.WoodPlanks, H.tar)
		L.cyl(hauled, "CradleWheel", CFrame.new(262 + s * 5, Q + 0.6, z) * CFrame.Angles(0, 0, math.rad(90)), 1.6, 0.6, M.Metal, H.iron)
	end
end
-- scraped patches and a ladder: work in progress
L.box(hauled, "PrimerPatch", CFrame.new(270.0, Q + 4.6, 36) * CFrame.Angles(0, 0, math.rad(10)), Vector3.new(0.12, 3, 10), M.WoodPlanks, H.oxblood, { CanCollide = false })
L.box(hauled, "PrimerPatch", CFrame.new(254.0, Q + 4, 26) * CFrame.Angles(0, 0, math.rad(-10)), Vector3.new(0.12, 2.4, 7), M.WoodPlanks, H.cream, { CanCollide = false })
L.box(hauled, "Ladder", CFrame.new(272.2, Q + 4, 44) * CFrame.Angles(0, 0, math.rad(-14)), Vector3.new(0.3, 8.4, 1.8), M.WoodPlanks, C.wood)

-- ===== Winch house x[280,294], z[52,66] =====
local winch = L.building(Z, {
	name = "WinchHouse",
	center = V(287, Q, 59),
	size = Vector2.new(14, 14),
	height = 9,
	mat = M.Brick,
	color = C.brickBrown,
	trimColor = H.cream,
	W = { { at = 7, w = 6, h = 7 } },
	S = { { at = 7, w = 5, h = 3.5, sill = 3, glass = true } },
})
L.gable(winch, "Roof", CFrame.new(287, Q + 10, 59), Vector2.new(14, 14), 4, M.Slate, H.roofSlate)
L.cyl(winch, "WinchDrum", CFrame.new(288, Q + 2.6, 59) * CFrame.Angles(math.rad(90), 0, 0), 3.6, 6, M.Metal, H.iron)
L.box(winch, "WinchFrame", CFrame.new(288, Q + 1.2, 59), Vector3.new(6, 1.6, 8), M.Metal, H.oxblood)
L.fitMesh(winch, "Prop_Tech_Cog_02", CFrame.new(291.2, Q + 2.6, 59) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(3.2, 3.2, 0.7), "WinchGear")
L.fitMesh(winch, "Prop_Tech_Lever_01", CFrame.lookAt(V(283.5, Q + 0.4, 62.6), V(288, Q + 0.4, 59)), Vector3.new(2.2, 3.0, 1.4), "BrakeLever")
L.fitMesh(winch, "Prop_Crate_Metal_02", CFrame.new(283.2, Q + 0.4, 55), Vector3.new(2.4, 2.4, 2.4), "GreaseBox")
L.hangLamp(winch, V(287, Q + 9, 59), 1.2, nil, 16)
L.box(winch, "WinchCable", CFrame.lookAt(V(275.5, Q + 1.4, 56), V(264, Q + 0.6, 54)), Vector3.new(0.2, 0.2, 24), M.Metal, H.iron, { CanCollide = false })
L.perk(nodes, CFrame.lookAt(V(287, Q, 49.6), V(287, Q, 30)), "Marathon", 2000, Color3.fromRGB(220, 200, 60), ZONE)

-- ===== Paint store (boarded; zombies break out): x[203,227], z[-60,-40] =====
local paint = L.building(Z, {
	name = "PaintStore",
	center = V(215, Q, -50),
	size = Vector2.new(24, 20),
	height = 10,
	mat = M.WoodPlanks,
	color = H.oxblood,
	trimColor = H.cream,
	S = { { at = 12, w = 5, h = 8 }, { at = 4.5, w = 4, h = 3, sill = 4, glass = true } },
})
L.gable(paint, "Roof", CFrame.new(215, Q + 11, -50), Vector2.new(24, 20), 5, M.WoodPlanks, H.tar)
L.board(paint, CFrame.lookAt(V(215, Q + 9.6, -39.7), V(215, Q + 9.6, 0)), "PAINT & TAR", 10)
L.synty(paint, "Prop_ShopInterior_Shelf_01", CFrame.lookAt(V(208, Q + 0.4, -57.2), V(208, Q + 0.4, -40)), { scale = 1.3 })
local pTbl = L.synty(paint, "Prop_ShopInterior_Table_01", CFrame.new(221, Q + 0.4, -52), { scale = 1.2 })
local pTop = L.surfaceY(pTbl, 221, -52, Q + 0.4 + (if pTbl then pTbl.Size.Y else 3.413))
L.shelfClutter(paint, CFrame.new(221, pTop, -52), 3.4)
L.fitMesh(paint, "Prop_Barrel_01", CFrame.new(207, Q + 0.4, -46), Vector3.new(2.4, 3.2, 2.4), "TarBarrel")
L.fitMesh(paint, "Prop_Barrel_02", CFrame.new(222, Q + 0.4, -45), Vector3.new(2.4, 3.2, 2.4), "LinseedBarrel")
L.hangLamp(paint, V(215, Q + 10, -50), 1.5, nil, 18)
L.barricade(spawns, "Barricade_PaintStore", V(215, Q, -40.5), V(0, 0, -1), 5, ZONE)

-- ===== Yard dressing =====
-- seasoning timber stacks
for _, p in { { 214, 6, 0 }, { 214, 20, 0 }, { 228, -6, 90 } } do
	local base = CFrame.new(p[1], Q, p[2]) * CFrame.Angles(0, math.rad(p[3]), 0)
	for lvl = 0, 4 do
		for k = -1, 1 do
			L.box(props, "SeasoningPlank", base * CFrame.new(k * 2.6, 0.5 + lvl * 1.1, (lvl % 2) * 0.5), Vector3.new(2.2, 0.6, 18), M.WoodPlanks, C.wood:Lerp(H.cream, 0.08 * lvl))
		end
		L.box(props, "Sticker", base * CFrame.new(0, 1 + lvl * 1.1, -6), Vector3.new(8.4, 0.4, 0.5), M.WoodPlanks, H.tar)
		L.box(props, "Sticker", base * CFrame.new(0, 1 + lvl * 1.1, 6), Vector3.new(8.4, 0.4, 0.5), M.WoodPlanks, H.tar)
	end
end
-- spars and masts on trestles
for i = 0, 2 do
	L.cyl(props, "Spar", CFrame.new(238 + i * 1.6, Q + 3.2, 40) * CFrame.Angles(math.rad(90), 0, 0), 1 - i * 0.15, 34, M.WoodPlanks, C.wood:Lerp(H.cream, 0.2))
end
for _, z in { 28, 52 } do
	L.box(props, "SparTrestle", CFrame.new(239.6, Q + 1.3, z), Vector3.new(7, 2.6, 0.8), M.WoodPlanks, H.tar)
end
-- anchors and chain
for _, p in { { 222, 60, 0.4 }, { 228, 64, 1.9 } } do
	local a = CFrame.new(p[1], Q, p[2]) * CFrame.Angles(0, p[3], 0)
	L.box(props, "AnchorShank", a * CFrame.new(0, 0.5, 0), Vector3.new(0.8, 0.8, 9), M.Metal, H.iron)
	L.box(props, "AnchorStock", a * CFrame.new(0, 0.5, -4), Vector3.new(6, 0.6, 0.6), M.Metal, H.iron)
	L.box(props, "AnchorFluke", a * CFrame.new(-1.8, 0.5, 3.6) * CFrame.Angles(0, math.rad(40), 0), Vector3.new(0.8, 0.8, 4.4), M.Metal, H.iron)
	L.box(props, "AnchorFluke", a * CFrame.new(1.8, 0.5, 3.6) * CFrame.Angles(0, math.rad(-40), 0), Vector3.new(0.8, 0.8, 4.4), M.Metal, H.iron)
end
L.cyl(props, "ChainPile", CFrame.new(234, Q + 0.6, 58), 5, 1.2, M.Metal, H.iron)
L.cyl(props, "ChainPileTop", CFrame.new(234, Q + 1.5, 58), 3, 0.8, M.Metal, H.iron)
for i, p in { { 208, 62, 0.3 }, { 215, 64, 0.1 }, { 208, 44, 1.5 } } do
	L.dinghy(props, CFrame.new(p[1], Q, p[2]) * CFrame.Angles(0, p[3], 0), ({ H.seaGreen, H.mustard, H.slateBlue })[i], i ~= 3)
end
L.barrels(props, CFrame.new(292, Q, 8), 5)
L.barrels(props, CFrame.new(246, Q, -5), 3)
for i = 0, 3 do -- tar drums
	L.cyl(props, "TarDrum", CFrame.new(284 + i * 3.2, Q + 2, -6), 2.8, 4, M.Metal, H.tar)
end
L.crates(props, CFrame.new(290, Q, 30) * CFrame.Angles(0, 0.4, 0), 6)
L.crates(props, CFrame.new(246, Q, 4), 3)
L.ropeCoil(props, V(276, Q, 64))
L.ropeCoil(props, V(244, Q, 66))
L.netRack(props, V(282, Q, 40), V(296, Q, 40))
L.synty(props, "Prop_Pallet", CFrame.new(230, Q, 30))
L.wreck(props, "Veh_Car_Van", CFrame.new(218, Q, -18) * CFrame.Angles(0, math.rad(15), 0), false)
-- flood lamps on poles
for _, p in { { 240, 8, true }, { 284, 22, false }, { 244, 62, false }, { 228, -38, false } } do
	L.lantern(props, V(p[1], Q, p[2]), p[3], 16)
end
-- perimeter: plank fence north and east, rail along the water
L.wall(street, V(227, Q, -59.4), V(300, Q, -59.4), { height = 9, thickness = 0.8, mat = M.WoodPlanks, color = H.tar, trimColor = H.driftwood, noCornice = true }).Name = "FenceN"
L.wall(street, V(299.4, Q, -59), V(299.4, Q, 70), { height = 9, thickness = 0.8, mat = M.WoodPlanks, color = H.tar, trimColor = H.driftwood, noCornice = true }).Name = "FenceE"
L.railing(props, V(200.6, Q, 69.4), V(249.6, Q, 69.4))
L.railing(props, V(274.4, Q, 69.4), V(299, Q, 69.4))
-- retaining wall of the Row terrace along the west side (x=200, z[-60,6]) gets creeper and a lamp
L.wallLamp(props, CFrame.lookAt(V(200.2, Q + 8, -10), V(220, Q + 8, -10)))
for _, z in { -52, -14, 0 } do
	L.box(props, "Ivy", CFrame.new(200.25, Q + 5, z), Vector3.new(0.3, 8, 7), M.Grass, Color3.fromRGB(52, 78, 54), { CanCollide = false })
end

-- ===== Spawns =====
L.groundSpawn(spawns, "GroundSpawn_Boatyard_NE", V(292, Q, -20), ZONE)
L.groundSpawn(spawns, "GroundSpawn_Boatyard_E", V(292, Q, 44), ZONE)
L.groundSpawn(spawns, "GroundSpawn_Boatyard_W", V(210, Q, 34), ZONE)
L.seaSpawn(spawns, "SeaSpawn_Slipway", V(262, Q, 66), ZONE)

print(`Zone5_Boatyard built: {#Z:GetDescendants()} instances`)
