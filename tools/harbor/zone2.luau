-- Zone 2: THE QUAY (Y=4). Cobbled harbour front x[-118,200], z[6,70]: a row of harbour buildings
-- backing onto the Lantern Row terrace, the Fish Pier, and stairs up to the Row.
local Z = L.zone("Zone2_Quay")
local M, C, H = L.M, L.C, L.H
local ZONE = "2"
local Q, ROW = L.QUAY_Y, L.ROW_Y
local props = L.folder(Z, "Props")
local nodes = L.folder(Z, "Interactables")
local spawns = L.folder(Z, "ZombieSpawns")
local street = L.folder(Z, "Street")
local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end
local function south(x: number, y: number, z: number): CFrame -- on a south-facing facade, looking out
	return CFrame.lookAt(V(x, y, z), V(x, y, z + 20))
end

-- ===== Ground =====
L.pad(street, "QuayPad", CFrame.new(35, 0, 38), Vector2.new(330, 64), Q, M.Cobblestone, H.stone, M.Cobblestone)
L.box(street, "Pavement", CFrame.new(41, Q + 0.2, 33), Vector3.new(318, 0.4, 6), M.Slate, H.stoneDark)
L.box(street, "PavementKerb", CFrame.new(41, Q + 0.25, 36.2), Vector3.new(318, 0.5, 0.5), M.Concrete, C.concreteDark)
-- crane rails along the apron
for _, z in { 57, 63 } do
	L.box(street, "CraneRail", CFrame.new(0, Q + 0.08, z), Vector3.new(232, 0.16, 0.4), M.Metal, H.iron, { CanCollide = false })
end
-- quay coping with gaps at the two pier mouths
for _, seg in { { -118, -50 }, { -22, 128 }, { 172, 200 } } do
	L.box(street, "QuayCoping", CFrame.new((seg[1] + seg[2]) / 2, Q + 0.3, 69.3), Vector3.new(seg[2] - seg[1], 0.6, 1.4), M.Slate, H.stoneDark)
end
L.bollardRow(props, V(-112, Q, 67), V(-56, Q, 67))
L.bollardRow(props, V(-16, Q, 67), V(122, Q, 67))
L.bollardRow(props, V(178, Q, 67), V(196, Q, 67))
-- iron ladders and fenders down the quay wall
for _, x in { -84, 8, 70, 110 } do
	L.box(props, "QuayLadder", CFrame.new(x, 1.6, 70.3), Vector3.new(1.8, 6, 0.2), M.DiamondPlate, H.iron, { Transparency = 0.3 })
	L.cyl(props, "QuayFender", CFrame.new(x + 6, 2, 70.8), 2.2, 3.4, M.Fabric, H.tar)
end

-- ===== Harbourmaster's Office: x[150,194], z[6,30] =====
local hm = L.building(Z, {
	name = "HarbourmastersOffice",
	center = V(172, Q, 18),
	size = Vector2.new(44, 24),
	height = 20,
	mat = M.Brick,
	color = C.brickRed,
	trimColor = H.cream,
	floors = { 11 },
	S = {
		{ at = 22, w = 5, h = 9 },
		{ at = 9, w = 7, h = 5, sill = 3, glass = true },
		{ at = 35, w = 7, h = 5, sill = 3, glass = true },
		{ at = 9, w = 4, h = 4, sill = 13, glass = true },
		{ at = 22, w = 4, h = 4, sill = 13, glass = true },
		{ at = 35, w = 4, h = 4, sill = 13, glass = true },
	},
})
L.gable(hm, "Roof", CFrame.new(172, Q + 21, 18), Vector2.new(44, 24), 8)
L.chimney(hm, V(188, Q + 24, 14), 9)
L.board(hm, south(172, Q + 11.2, 30.3), "HARBOURMASTER", 16)
L.wallLamp(hm, south(167, Q + 8.5, 30.1))
L.wallLamp(hm, south(177, Q + 8.5, 30.1))
-- signal mast with storm cone on the roof ridge
L.cyl(hm, "SignalMast", CFrame.new(158, Q + 36, 18), 0.6, 16, M.WoodPlanks, H.whitewash)
L.box(hm, "SignalYard", CFrame.new(158, Q + 40, 18), Vector3.new(0.3, 0.3, 8), M.WoodPlanks, H.whitewash)
L.ball(hm, "StormCone", V(158, Q + 38, 21), 2.2, M.Fabric, H.tar)
do -- interior (floor Y=4.4 & upper floor Y=15.5): chart table, fireplace, desks, radio, key rack, filing, upper office
	local fy = Q + 0.4
	L.box(hm, "ChartTable", CFrame.new(162, fy + 1.6, 16), Vector3.new(9, 3.2, 5), M.WoodPlanks, C.woodDark)
	L.box(hm, "Chart", CFrame.new(162, fy + 3.23, 16), Vector3.new(8, 0.06, 4.2), M.Fabric, H.cream)
	L.box(hm, "ChartSea", CFrame.new(163.2, fy + 3.27, 16.2), Vector3.new(3.4, 0.02, 2.2), M.Fabric, H.slateBlue)
	local cc = L.fitMesh(hm, "Prop_Candle_01", CFrame.new(165.4, fy + 3.26, 14.5), Vector3.new(0.6, 0.8, 0.6), "ChartCandle")
	if cc then
		cc.CanCollide = false
	end
	L.box(hm, "Desk", CFrame.new(184, fy + 1.5, 12), Vector3.new(8, 3, 3.6), M.WoodPlanks, C.wood)
	L.fitMesh(hm, "Prop_ShopInterior_Chair_01", CFrame.lookAt(Vector3.new(184, fy, 9.2), Vector3.new(184, fy, 20)), Vector3.new(1.8, 3.4, 2), "DeskChair")
	local lp = L.fitMesh(hm, "Item_BookPile_01", CFrame.new(181, fy + 3.0, 12.2), Vector3.new(1.4, 0.7, 1.3), "LedgerPile")
	if lp then
		lp.CanCollide = false
	end
	local ink = L.fitMesh(hm, "Item_Inkwell_01", CFrame.new(182.8, fy + 3.0, 11.4), Vector3.new(0.6, 0.9, 0.8), "Inkwell")
	if ink then
		ink.CanCollide = false
	end
	local bs = L.fitMesh(hm, "Item_Scale_01", CFrame.new(165.4, fy + 3.26, 17.5), Vector3.new(1.6, 1.5, 0.8), "BrassScale")
	if bs then
		bs.CanCollide = false
	end
	L.rug(hm, CFrame.new(170, fy, 20), Vector2.new(16, 9), H.slateBlue)
	L.fitMesh(hm, "Prop_Bookcase_01", CFrame.lookAt(Vector3.new(176, fy, 8.3), Vector3.new(176, fy, 20)), Vector3.new(5, 7, 2), "Bookcase")
	L.fitMesh(hm, "Prop_Bookcase_02", CFrame.lookAt(Vector3.new(167, fy, 8.3), Vector3.new(167, fy, 20)), Vector3.new(5, 7, 2), "BookcaseW")
	L.fitMesh(hm, "Prop_Fireplace_01", CFrame.lookAt(V(152.5, fy, 24), V(170, fy, 24)), Vector3.new(3, 8, 5.4), "OfficeHearth")
	L.fitMesh(hm, "Veh_Steering_Wheel_01", CFrame.lookAt(V(160, fy + 6.4, 7.6), V(160, fy + 6.4, 20)), Vector3.new(3.2, 3.2, 1.2), "WallHelm")
	L.wallPicture(hm, CFrame.lookAt(V(186, fy + 6.5, 7.6), V(186, fy + 6.5, 25)), 4.6, 3.4, H.slateBlue)
	L.curtains(hm, CFrame.lookAt(V(159, fy + 5.5, 28.6), V(159, fy + 5.5, 10)), 7, 5, H.oxblood)
	L.curtains(hm, CFrame.lookAt(V(185, fy + 5.5, 28.6), V(185, fy + 5.5, 10)), 7, 5, H.oxblood)
	-- Detailed shortwave maritime RadioSet resting flush on Desk (fy + 3.0)
	do
		local rc = CFrame.new(186.6, fy + 3.0, 12.0)
		local rm = L.model(hm, "RadioSet")
		rm.PrimaryPart = L.box(rm, "RadioChassis", rc * CFrame.new(0, 0.86, 0), Vector3.new(2.7, 1.6, 1.5), M.Metal, H.iron)
		for _, fx in { -1.1, 1.1 } do
			for _, fz in { -0.58, 0.58 } do
				L.box(rm, "Foot", rc * CFrame.new(fx, 0.04, fz), Vector3.new(0.24, 0.08, 0.24), M.Fabric, H.tar)
			end
		end
		L.box(rm, "RadioTopCap", rc * CFrame.new(0, 1.70, 0), Vector3.new(2.8, 0.12, 1.6), M.WoodPlanks, C.woodDark)
		L.box(rm, "SpeakerCloth", rc * CFrame.new(-0.62, 0.92, 0.74), Vector3.new(1.1, 1.0, 0.06), M.Fabric, H.tar, { CanCollide = false })
		for si = -1, 2 do
			L.box(rm, "SpeakerSlats", rc * CFrame.new(-0.62, 0.72 + si * 0.24, 0.77), Vector3.new(1.14, 0.07, 0.05), M.Metal, H.brass, { CanCollide = false })
		end
		L.box(rm, "DialBezel", rc * CFrame.new(0.60, 1.14, 0.75), Vector3.new(1.15, 0.66, 0.08), M.Metal, H.brass, { CanCollide = false })
		L.box(rm, "RadioDial", rc * CFrame.new(0.60, 1.14, 0.77), Vector3.new(1.0, 0.50, 0.05), M.Neon, Color3.fromRGB(255, 196, 98), { CanCollide = false })
		L.box(rm, "DialNeedle", rc * CFrame.new(0.50, 1.14, 0.80), Vector3.new(0.05, 0.44, 0.03), M.Metal, H.oxblood, { CanCollide = false })
		for _, kx in { 0.25, 0.60, 0.95 } do
			L.cyl(rm, "Knob", rc * CFrame.new(kx, 0.52, 0.79) * CFrame.Angles(math.rad(90), 0, 0), 0.22, 0.16, M.Metal, H.brass, { CanCollide = false })
		end
		L.cyl(rm, "AntennaBase", rc * CFrame.new(-1.05, 1.82, -0.45), 0.22, 0.22, M.Metal, H.brass, { CanCollide = false })
		L.cyl(rm, "AntennaWhip", rc * CFrame.new(-1.05, 3.15, -0.45), 0.06, 2.5, M.Metal, Color3.fromRGB(186, 190, 194), { CanCollide = false })
		L.ball(rm, "AntennaTip", (rc * CFrame.new(-1.05, 4.42, -0.45)).Position, 0.14, M.Metal, H.brass, { CanCollide = false })
		L.box(rm, "Handset", rc * CFrame.new(1.42, 0.92, 0.15) * CFrame.Angles(math.rad(14), 0, 0), Vector3.new(0.22, 1.1, 0.28), M.Fabric, H.tar, { CanCollide = false })
	end
	-- Brass banker's DeskLamp sitting flush at fy + 3.0
	do
		local lc = CFrame.new(181.4, fy + 3.0, 11.4)
		local lm = L.model(hm, "DeskLamp")
		lm.PrimaryPart = L.box(lm, "LampPad", lc * CFrame.new(0, 0.02, 0), Vector3.new(0.32, 0.04, 0.32), M.Metal, H.brass, { CanCollide = false })
		L.cyl(lm, "LampBase", lc * CFrame.new(0, 0.08, 0), 0.76, 0.16, M.Metal, H.brass, { CanCollide = false })
		L.cyl(lm, "LampStem", lc * CFrame.new(0, 0.65, -0.08), 0.12, 1.1, M.Metal, H.brass, { CanCollide = false })
		L.box(lm, "LampArm", lc * CFrame.new(0, 1.22, 0.08) * CFrame.Angles(math.rad(-22), 0, 0), Vector3.new(0.1, 0.1, 0.45), M.Metal, H.brass, { CanCollide = false })
		L.box(lm, "LampShade", lc * CFrame.new(0, 1.25, 0.25) * CFrame.Angles(math.rad(18), 0, 0), Vector3.new(0.85, 0.34, 0.52), M.Glass, H.seaGreen, { CanCollide = false })
		L.box(lm, "LampBulb", lc * CFrame.new(0, 1.15, 0.25), Vector3.new(0.32, 0.14, 0.22), M.Neon, C.lampWarm, { CanCollide = false })
	end
	for i = 0, 3 do
		L.box(hm, "FilingCabinet", CFrame.new(152.4, fy + 3, 9 + i * 3.2), Vector3.new(2.4, 6, 3), M.Metal, H.seaGreen)
	end
	L.box(hm, "KeyRack", CFrame.lookAt(V(192.8, fy + 6, 20), V(180, fy + 6, 20)), Vector3.new(5, 3, 0.2), M.WoodPlanks, C.woodDark)
	L.box(hm, "TideBoard", CFrame.lookAt(V(172, fy + 6.5, 7.3), V(172, fy + 6.5, 20)), Vector3.new(10, 5, 0.2), M.Slate, H.tar)
	L.label(hm.TideBoard, Enum.NormalId.Front, "TIDES\nHW 04:10  LW 10:22\nNO SAILINGS", H.cream, Enum.Font.Antique)
	L.hangLamp(hm, V(172, Q + 10.5, 18), 1.5)
	-- upper floor office (visible through upstairs windows)
	local uy = Q + 11.5
	local uDesk = L.synty(hm, "Prop_ShopInterior_Desk_02", CFrame.lookAt(V(172, uy, 14), V(172, uy, 28)), { scale = 1.2 })
	local uFallback = uy + (if uDesk then uDesk.Size.Y * 0.67 else 2.99)
	local uLedge = L.fitMesh(hm, "Item_BookPile_01", CFrame.new(172.0, L.surfaceY(uDesk, 172.0, 15.25, uFallback), 15.25), Vector3.new(1.3, 0.7, 1.2), "UpperLedger")
	if uLedge then
		uLedge.CanCollide = false
	end
	local uInk = L.fitMesh(hm, "Item_Inkwell_01", CFrame.new(170.8, L.surfaceY(uDesk, 170.8, 15.25, uFallback), 15.25), Vector3.new(0.6, 0.85, 0.75), "UpperInkwell")
	if uInk then
		uInk.CanCollide = false
	end
	local uCan = L.fitMesh(hm, "Prop_Candle_01", CFrame.new(173.2, L.surfaceY(uDesk, 173.2, 15.25, uFallback), 15.25), Vector3.new(0.6, 0.9, 0.6), "UpperCandle")
	if uCan then
		uCan.CanCollide = false
	end
	L.fitMesh(hm, "Prop_ShopInterior_Chair_01", CFrame.lookAt(V(172, uy, 11.2), V(172, uy, 25)), Vector3.new(1.8, 3.4, 2), "UpperChair")
	L.fitMesh(hm, "Prop_Bookcase_01", CFrame.lookAt(V(155, uy, 12), V(175, uy, 12)), Vector3.new(5, 6.5, 2), "UpperShelf")
	L.rug(hm, CFrame.new(172, uy, 19), Vector2.new(14, 8), H.oxblood)
	L.hangLamp(hm, V(172, Q + 20, 18), 2, nil, 24)
	-- quest: first strongroom digit circled on the tide table
	L.stickyNote(nodes, CFrame.new(160, fy + 3.285, 15) * CFrame.Angles(0, 0.3, 0), "CodeClue", 1, ZONE).Name = "CodeClue_TideTable"
	L.objectiveKey(nodes, "ObjectiveKey_Boatyard", CFrame.new(163.5, fy + 3.28, 16.2), "Key_Boatyard", "BOATYARD KEY", ZONE)
	L.node(nodes, "AmmoCache_Harbourmaster", CFrame.new(190, fy + 1.3, 26), Vector3.new(4, 2.6, 3), M.Metal, H.seaGreen, "AmmoCache", { ZoneId = ZONE })
end

-- ===== Gull Steps: x[136,148], Quay -> Lantern Row =====
L.stairs(street, "GullSteps", V(142, Q, 30), V(142, ROW, 6), 12, M.Slate, H.stone)
L.sealedBarrier(Z, "Sealed_Quay_to_Row_GullSteps", CFrame.new(142, ROW, 7.6), 15, "STORM SEALED")
L.fingerPost(props, V(133.4, Q, 33), V(142, Q, 0), "GULL STEPS")
L.wallLamp(props, CFrame.lookAt(V(149.9, Q + 9, 22), V(140, Q + 9, 22)))

-- ===== Brine & Tackle chandlery (closed, lit): x[92,134] =====
local chandlery = L.shopfront(Z, {
	name = "BrineAndTackle",
	center = V(113, Q, 18),
	size = Vector2.new(42, 24),
	height = 20,
	front = "S",
	sign = "BRINE & TACKLE",
	mat = M.WoodPlanks,
	color = H.mustard,
	signColor = H.cream,
})
L.shopInterior(chandlery, V(113, Q + 0.4, 18), Vector2.new(42, 24), "S")
L.gable(chandlery, "Roof", CFrame.new(113, Q + 21, 18), Vector2.new(42, 24), 9, M.Slate, H.roofTile)
L.hangSign(chandlery, south(96, Q + 12, 30.1), "CHANDLER")
-- goods stacked outside the shop
L.ropeCoil(props, V(100, Q + 0.4, 33))
L.pots(props, CFrame.new(126, Q + 0.4, 33), 4)
L.barrels(props, CFrame.new(105, Q + 0.4, 33.5), 2)

-- ===== The Drowned Lantern (tavern, two floors): x[42,92] =====
local tav = L.building(Z, {
	name = "TheDrownedLantern",
	center = V(67, Q, 18),
	size = Vector2.new(50, 24),
	height = 20,
	mat = M.Cobblestone,
	color = H.stone,
	trimColor = H.cream,
	floorColor = C.woodDark,
	S = {
		{ at = 25, w = 6, h = 9 },
		{ at = 10, w = 7, h = 5, sill = 3, glass = true, glassColor = C.lampWarm },
		{ at = 40, w = 7, h = 5, sill = 3, glass = true, glassColor = C.lampWarm },
		{ at = 10, w = 5, h = 4.5, sill = 12, glass = true },
		{ at = 25, w = 5, h = 4.5, sill = 12, glass = true },
		{ at = 40, w = 5, h = 4.5, sill = 12, glass = true },
	},
	N = { { at = 38, w = 6, h = 8.5, sill = 10 } }, -- upstairs door onto Lantern Row (Y=14)
})
L.gable(tav, "Roof", CFrame.new(67, Q + 21, 18), Vector2.new(50, 24), 9)
L.chimney(tav, V(46, Q + 24, 20), 10, true)
L.board(tav, south(67, Q + 11.2, 30.3), "THE DROWNED LANTERN", 22, Color3.fromRGB(150, 226, 190))
L.board(tav, CFrame.lookAt(V(80, ROW + 10.4, 5.7), V(80, ROW + 10.4, -10)), "THE DROWNED LANTERN", 16, Color3.fromRGB(150, 226, 190))
-- the wrought-iron green lantern that names the tavern
local greenModel = L.model(tav, "GreenLantern")
local gx, gy, gz = 73.6, Q + 9.4, 32.5
L.box(greenModel, "WallPlate", CFrame.new(gx, gy + 1.1, 30.18), Vector3.new(0.85, 2.2, 0.2), M.Metal, H.iron)
L.box(greenModel, "Bracket", CFrame.new(gx, gy + 1.85, 31.3), Vector3.new(0.24, 0.24, 2.5), M.Metal, H.iron)
L.rod(greenModel, "Brace", V(gx, gy + 0.3, 30.22), V(gx, gy + 1.8, 32.0), 0.16, M.Metal, H.iron)
L.cyl(greenModel, "Chain", CFrame.new(gx, gy + 1.4, gz), 0.14, 0.75, M.Metal, H.iron)
L.box(greenModel, "Hood", CFrame.new(gx, gy + 0.9, gz), Vector3.new(1.85, 0.25, 1.85), M.Metal, H.seaGreen)
L.box(greenModel, "HoodTop", CFrame.new(gx, gy + 1.14, gz), Vector3.new(1.15, 0.28, 1.15), M.Metal, H.seaGreen)
L.cyl(greenModel, "HoodVent", CFrame.new(gx, gy + 1.4, gz), 0.45, 0.3, M.Metal, H.brass)
L.box(greenModel, "Cup", CFrame.new(gx, gy - 0.88, gz), Vector3.new(1.35, 0.22, 1.35), M.Metal, H.iron)
L.cyl(greenModel, "BottomFinial", CFrame.new(gx, gy - 1.18, gz), 0.24, 0.45, M.Metal, H.brass)
for _, dx in { -0.62, 0.62 } do
	for _, dz in { -0.62, 0.62 } do
		L.box(greenModel, "Cage", CFrame.new(gx + dx, gy, gz + dz), Vector3.new(0.12, 1.85, 0.12), M.Metal, H.iron, { CanCollide = false })
	end
end
L.box(greenModel, "GreenGlass", CFrame.new(gx, gy, gz), Vector3.new(1.18, 1.65, 1.18), M.Glass, Color3.fromRGB(72, 168, 120), { CanCollide = false, Transparency = 0.45, Reflectance = 0.15 })
local signLamp = L.cyl(greenModel, "GreenLanternCore", CFrame.new(gx, gy - 0.1, gz), 0.42, 0.85, M.Neon, Color3.fromRGB(110, 245, 175), { CanCollide = false })
local gl = Instance.new("PointLight")
gl.Color = Color3.fromRGB(110, 230, 170)
gl.Range = 24
gl.Brightness = 1.6
gl.Parent = signLamp
do
	local fy = Q + 0.4
	-- staircase along the north wall up to the first floor (Y=14)
	L.stairs(tav, "TavernStairs", V(48, fy, 11.5), V(74, ROW, 11.5), 7, M.WoodPlanks, C.wood)
	L.box(tav, "UpperFloorSouth", CFrame.new(67, ROW - 0.5, 22.5), Vector3.new(48, 1, 13), M.WoodPlanks, C.wood)
	L.box(tav, "UpperFloorLanding", CFrame.new(82.5, ROW - 0.5, 11.5), Vector3.new(17, 1, 9), M.WoodPlanks, C.wood)
	L.railing(tav, V(43.5, ROW, 16.4), V(46, ROW, 16.4), "wood", 3.2)
	-- taproom: panelled bar along east side, brass foot-rail, beer pulls, chandeliers, tables, stone hearth
	L.box(tav, "Bar", CFrame.new(84.5, fy + 1.9, 23), Vector3.new(2.4, 3.8, 11), M.WoodPlanks, C.woodDark)
	L.box(tav, "BarTop", CFrame.new(84.3, fy + 3.95, 23), Vector3.new(3.4, 0.3, 11.6), M.WoodPlanks, C.wood)
	L.rod(tav, "BarFootRail", V(82.9, fy + 0.45, 17.8), V(82.9, fy + 0.45, 28.2), 0.22, M.Metal, H.brass)
	for _, pz in { 20.5, 22.2, 23.9 } do
		L.cyl(tav, "BeerPull", CFrame.new(84.3, fy + 4.7, pz), 0.18, 1.3, M.Metal, H.brass, { CanCollide = false })
		L.ball(tav, "BeerPullKnob", V(84.3, fy + 5.4, pz), 0.34, M.WoodPlanks, H.oxblood, { CanCollide = false })
	end
	L.box(tav, "BackBar", CFrame.new(90, fy + 4.4, 23), Vector3.new(1.4, 8.8, 11), M.WoodPlanks, C.woodDark)
	-- Tapped ale tun on timber stillage cradle with brass spigot and drip bucket
	for _, dz in { -0.9, 0.9 } do
		L.box(tav, "TunCradle", CFrame.new(88.2, fy + 0.4, 15.6 + dz), Vector3.new(2.6, 0.8, 0.5), M.WoodPlanks, C.woodDark)
	end
	L.fitMesh(tav, "Prop_Barrel_Large_01", CFrame.lookAt(V(88.2, fy + 0.75, 15.6), V(70, fy + 0.75, 15.6)), Vector3.new(3.6, 4.2, 3.6), "AleTun")
	L.cyl(tav, "TunSpigot", CFrame.new(86.2, fy + 2.0, 15.6) * CFrame.Angles(0, 0, math.rad(90)), 0.2, 0.7, M.Metal, H.brass, { CanCollide = false })
	L.cyl(tav, "TunTapNozzle", CFrame.new(85.9, fy + 1.82, 15.6), 0.14, 0.36, M.Metal, H.brass, { CanCollide = false })
	L.cyl(tav, "DripBucket", CFrame.new(85.9, fy + 0.45, 15.6), 1.0, 0.9, M.Metal, H.brass)
	-- BarTop tankards & bottles resting flush at fy + 4.1
	for _, tp in { { 83.7, 18.4, 0.4 }, { 84.4, 19.3, -0.6 }, { 83.6, 25.3, 0.8 }, { 84.5, 26.8, -0.3 } } do
		L.tankard(tav, CFrame.new(tp[1], fy + 4.1, tp[2]) * CFrame.Angles(0, tp[3], 0))
	end
	for i, bz in { 18.9, 27.6 } do
		L.cyl(tav, "BarBottle", CFrame.new(84.7, fy + 4.75, bz), 0.46, 1.3, M.Glass, if i == 1 then H.seaGreen else H.oxblood, { Transparency = 0.25, CanCollide = false })
	end
	-- Shelf ledges along northern BackBar (z=18..24) so bottles rest cleanly; southern bay holds tapped casks
	for row = 0, 1 do
		L.box(tav, "BackBarShelf", CFrame.new(88.95, fy + 3.77 + row * 2.4, 21.0), Vector3.new(1.1, 0.16, 6.4), M.WoodPlanks, C.wood)
	end
	for i = 0, 3 do
		for row = 0, 1 do
			L.cyl(tav, "Bottle", CFrame.new(88.95, fy + 4.6 + row * 2.4, 18.5 + i * 1.7), 0.5, 1.5, M.Glass, ({ H.seaGreen, H.mustard, H.oxblood })[(i + row) % 3 + 1], { Transparency = 0.25, CanCollide = false })
		end
	end
	for i = 0, 3 do
		L.fitMesh(tav, "Prop_Stool_02", CFrame.new(81.6, fy, 19 + i * 2.7) * CFrame.Angles(0, i, 0), Vector3.new(1.6, 2.8, 1.6), "Stool")
	end
	-- Cantilevered timber gantry on southern BackBar supporting two tapped tavern casks with brass spigots
	L.box(tav, "CaskRackTop", CFrame.new(88.6, fy + 5.1, 26.5), Vector3.new(2.2, 0.3, 4.4), M.WoodPlanks, C.woodDark)
	for _, bz in { 24.8, 28.2 } do
		L.box(tav, "CaskBracket", CFrame.new(88.6, fy + 4.65, bz), Vector3.new(2.0, 0.6, 0.28), M.Metal, H.iron)
	end
	for _, cxz in { { 88.6, 25.4 }, { 88.6, 27.6 } } do
		L.box(tav, "CaskSaddle", CFrame.new(cxz[1], fy + 5.4, cxz[2]), Vector3.new(1.8, 0.3, 1.6), M.WoodPlanks, C.wood)
		L.cyl(tav, "Cask", CFrame.new(cxz[1], fy + 6.55, cxz[2]) * CFrame.Angles(0, 0, math.rad(90)), 2.2, 2.8, M.WoodPlanks, C.woodDark)
		for _, hx in { -0.8, 0.8 } do
			L.cyl(tav, "CaskHoop", CFrame.new(cxz[1] + hx, fy + 6.55, cxz[2]) * CFrame.Angles(0, 0, math.rad(90)), 2.3, 0.16, M.Metal, H.iron, { CanCollide = false })
		end
		L.cyl(tav, "CaskSpigot", CFrame.new(cxz[1] - 1.55, fy + 6.2, cxz[2]) * CFrame.Angles(0, 0, math.rad(90)), 0.16, 0.45, M.Metal, H.brass, { CanCollide = false })
	end
	L.tableSet(tav, CFrame.new(54, fy, 23))
	L.tableSet(tav, CFrame.new(74, fy, 21.5) * CFrame.Angles(0, math.rad(90), 0))
	local rt = L.fitMesh(tav, "Prop_Table_Round_01", CFrame.new(66.5, fy, 25.5), Vector3.new(4.2, 3.0, 4.2), "RoundTable")
	local rtFallback = fy + (if rt then rt.Size.Y else 2.82)
	local rtc = L.fitMesh(tav, "Prop_Candle_01", CFrame.new(66.5, L.surfaceY(rt, 66.5, 25.5, rtFallback), 25.5), Vector3.new(0.6, 0.8, 0.6), "RoundTableCandle")
	if rtc then
		rtc.CanCollide = false
	end
	L.tankard(tav, CFrame.new(67.45, L.surfaceY(rt, 67.45, 25.05, rtFallback), 25.05) * CFrame.Angles(0, 0.5, 0))
	L.plate(tav, CFrame.new(65.65, L.surfaceY(rt, 65.65, 26.05, rtFallback), 26.05))
	L.fitMesh(tav, "Prop_Stool_01", CFrame.new(69.2, fy, 25.5), Vector3.new(1.8, 2.0, 1.8), "RoundStool")
	L.box(tav, "Hearth", CFrame.new(44.4, fy + 2.6, 22), Vector3.new(2.6, 5.2, 7), M.Cobblestone, H.stoneDark)
	L.box(tav, "HearthFlue", CFrame.new(43.8, fy + 7.6, 22), Vector3.new(1.4, 4.0, 5.0), M.Cobblestone, H.stoneDark)
	local grate = L.box(tav, "HearthMouth", CFrame.new(45.4, fy + 1.4, 22), Vector3.new(1, 2.6, 4), M.Slate, H.tar)
	L.fire(grate, 4)
	L.fitMesh(tav, "Prop_Cauldron_01", CFrame.new(45.6, fy + 0.6, 22), Vector3.new(1.8, 1.6, 1.8), "StewPot")
	L.box(tav, "Mantel", CFrame.new(45.2, fy + 5.4, 22), Vector3.new(2.2, 0.4, 8), M.WoodPlanks, C.woodDark)
	local mc1 = L.fitMesh(tav, "Prop_Candles_01", CFrame.new(45.4, fy + 5.6, 19.6), Vector3.new(0.8, 1.0, 0.8), "MantelCandles")
	if mc1 then
		mc1.CanCollide = false
	end
	local mc2 = L.fitMesh(tav, "Prop_Candles_02", CFrame.new(45.4, fy + 5.6, 24.4), Vector3.new(0.8, 1.0, 0.8), "MantelCandles2")
	if mc2 then
		mc2.CanCollide = false
	end
	L.fitMesh(tav, "Prop_Candle_Chandelier_01", CFrame.new(64, ROW - 5.2, 23), Vector3.new(3.6, 4.4, 3.6), "TapChandelier")
	L.hangLamp(tav, V(64, ROW - 1, 23), 1.6, nil, 24)
	L.box(tav, "DartBoard", CFrame.lookAt(V(62, fy + 6, 28.6), V(62, fy + 6, 10)), Vector3.new(2.4, 2.4, 0.2), M.WoodPlanks, H.tar)
	L.wallPicture(tav, CFrame.lookAt(V(52, fy + 6.5, 28.6), V(52, fy + 6.5, 10)), 4.2, 3.0, H.slateBlue)
	L.curtains(tav, CFrame.lookAt(V(52, fy + 5.5, 28.6), V(52, fy + 5.5, 10)), 7, 5, H.oxblood)
	L.curtains(tav, CFrame.lookAt(V(82, fy + 5.5, 28.6), V(82, fy + 5.5, 10)), 7, 5, H.oxblood)
	L.node(nodes, "MysteryBoxSpot_Tavern", CFrame.new(83, fy + 1.3, 10.5), Vector3.new(6, 2.6, 3), M.WoodPlanks, C.woodDark, "MysteryBoxSpot", { ZoneId = ZONE })
	-- first floor: lodging loft (keep (60, 23) probe open)
	for _, x in { 48, 56, 70 } do
		L.fitMesh(tav, "Prop_Bed_01", CFrame.lookAt(Vector3.new(x, ROW, 26), Vector3.new(x, ROW, 10)), Vector3.new(4, 6, 7.5), "Bunk")
	end
	for _, x in { 52, 65 } do
		local bs = L.fitMesh(tav, "Prop_Table_Round_02", CFrame.new(x, ROW, 27.6), Vector3.new(2.0, 1.5, 2.0), "Bedside")
		local bsTop = L.surfaceY(bs, x, 27.6, ROW + (if bs then bs.Size.Y else 0.69))
		local bc = L.fitMesh(tav, "Prop_Candles_02", CFrame.new(x, bsTop, 27.6), Vector3.new(0.7, 0.9, 0.7), "BedCandle")
		if bc then
			bc.CanCollide = false
		end
	end
	local wr = L.fitMesh(tav, "Prop_Bookcase_02", CFrame.lookAt(V(44.2, ROW, 22), V(60, ROW, 22)), Vector3.new(3.6, 5.4, 2.2), "LoftWardrobe")
	local wpY = L.surfaceY(wr, 43.7, 22, ROW + (if wr then wr.Size.Y else 3.61))
	local wp = L.fitMesh(tav, "Prop_Vase_02", CFrame.new(43.7, wpY, 22), Vector3.new(1.0, 1.3, 1.0), "WashPitcher")
	if wp then
		wp.CanCollide = false
	end
	L.fitMesh(tav, "Prop_Chest_Wood_02", CFrame.lookAt(Vector3.new(88, ROW, 26), Vector3.new(70, ROW, 26)), Vector3.new(4.6, 2.4, 3), "SeaChest")
	L.wallPicture(tav, CFrame.lookAt(V(88.6, ROW + 5.2, 22), V(70, ROW + 5.2, 22)), 3.6, 2.6, H.mustard)
	L.rug(tav, CFrame.new(64, ROW, 23), Vector2.new(20, 7), H.oxblood)
	L.rug(tav, CFrame.new(62, Q + 0.4, 22), Vector2.new(16, 9), Color3.fromRGB(96, 70, 50))
	L.node(nodes, "LootChest_TavernLoft", CFrame.new(80, ROW + 1, 27), Vector3.new(4, 2, 2.6), M.WoodPlanks, H.oxblood, "LootChest", { ZoneId = ZONE })
	L.hangLamp(tav, V(66, Q + 19.5, 22), 1.4, nil, 22)
end
L.sealedBarrier(Z, "Sealed_Tavern_to_Row", CFrame.new(80, ROW, 6.5), 6.4, "STORM SEALED")
L.wallBuy(nodes, south(59.5, Q + 6, 30.55), "SubmachineGun", 1000, ZONE)
-- outside the tavern: benches, casks, a chalkboard
L.synty(props, "Prop_ParkBench", CFrame.new(52, Q + 0.4, 33))
L.barrels(props, CFrame.new(86, Q + 0.4, 33.4), 3)
local chalk = L.box(props, "TavernChalkboard", CFrame.new(72, Q + 2.4, 34) * CFrame.Angles(math.rad(-12), 0, 0), Vector3.new(3, 4, 0.3), M.Slate, H.tar)
L.label(chalk, Enum.NormalId.Back, "HOT STEW\n&\nSTRONG ALE", H.cream, Enum.Font.Antique)

-- ===== Net Loft (boarded; zombies break out through the door): x[-4,42] =====
local loft = L.building(Z, {
	name = "NetLoft",
	center = V(19, Q, 18),
	size = Vector2.new(46, 24),
	height = 19,
	mat = M.WoodPlanks,
	color = H.tar,
	trimColor = H.driftwood,
	floors = { 11 },
	S = {
		{ at = 23, w = 5, h = 9 },
		{ at = 9, w = 6, h = 4, sill = 3.5, glass = true },
		{ at = 37, w = 6, h = 4, sill = 3.5, glass = true },
		{ at = 23, w = 6, h = 5, sill = 12 }, -- loft loading hatch
	},
})
L.gable(loft, "Roof", CFrame.new(19, Q + 20, 18), Vector2.new(46, 24), 10, M.WoodPlanks, H.tar)
L.board(loft, south(19, Q + 10.6, 30.3), "NET LOFT No. 3", 14)
-- hoist beam over the loading hatch with a hanging bale
L.box(loft, "HoistBeam", CFrame.new(19, Q + 18.2, 32), Vector3.new(0.8, 0.8, 5), M.WoodPlanks, H.tar)
L.box(loft, "HoistRope", CFrame.new(19, Q + 15.6, 34), Vector3.new(0.2, 5, 0.2), M.Fabric, H.rope, { CanCollide = false })
L.crate(loft, CFrame.new(19, Q + 11, 34) * CFrame.Angles(0, 0.3, 0), 2.8)
L.netPile(loft, V(10, Q + 0.4, 16), 1.2)
L.netPile(loft, V(30, Q + 0.4, 14), 1.1)
L.crates(loft, CFrame.new(34, Q + 0.4, 22), 3)
L.box(loft, "RepairBench", CFrame.new(4, Q + 2.0, 22), Vector3.new(3.6, 3.2, 12), M.WoodPlanks, C.wood)
L.synty(loft, "Prop_ShopInterior_Shelf_01", CFrame.lookAt(V(10, Q + 0.4, 8.2), V(10, Q + 0.4, 20)), { scale = 1.4 })
L.synty(loft, "Prop_Ladder_01", CFrame.new(37, Q + 0.4, 10) * CFrame.Angles(math.rad(-14), 0, 0), { scale = 0.85 })
L.ropeCoil(loft, V(6, Q + 3.6, 20))
L.hangLamp(loft, V(8, Q + 10.5, 22), 1.8, nil, 22)
L.hangLamp(loft, V(30, Q + 10.5, 22), 1.8, nil, 22)
L.barricade(spawns, "Barricade_NetLoft", V(19, Q, 29.5), V(0, 0, -1), 5, ZONE)
L.netRack(props, V(2, Q + 0.4, 34), V(14, Q + 0.4, 34))
L.netRack(props, V(26, Q + 0.4, 34), V(38, Q + 0.4, 34))

-- ===== Kipper Stairs: x[-14,-4], Quay -> Lantern Row =====
L.stairs(street, "KipperStairs", V(-9, Q, 30), V(-9, ROW, 6), 8, M.Slate, H.stone)
L.barrier(nodes, "Barrier_Quay_to_Row_KipperStairs", CFrame.new(-9, ROW, 7.6), 11, 0, ZONE, "4", { signText = "POWER & KEY", requiredKey = "Key_UpperLobby", requiresPower = true, doorLabel = "Upper Lobby Gate (Kipper Stairs)" })
L.fingerPost(props, V(-15.4, Q, 33), V(-9, Q, 0), "KIPPER STAIRS")

-- ===== Fish Market Hall (open-fronted): x[-66,-14] =====
local market = L.model(Z, "FishMarketHall")
L.wall(market, V(-66, Q, 6.5), V(-14, Q, 6.5), { height = 14, mat = M.Brick, color = C.brickBrown, trimColor = H.cream }).Name = "WallN"
L.wall(market, V(-65.5, Q, 7), V(-65.5, Q, 30), { height = 14, mat = M.Brick, color = C.brickBrown, trimColor = H.cream, openings = { { at = 12, w = 8, h = 10 } } }).Name = "WallW"
L.wall(market, V(-14.5, Q, 7), V(-14.5, Q, 30), { height = 14, mat = M.Brick, color = C.brickBrown, trimColor = H.cream, openings = { { at = 12, w = 8, h = 10 } } }).Name = "WallE"
L.box(market, "TileFloor", CFrame.new(-40, Q + 0.15, 18.5), Vector3.new(50, 0.3, 23), M.Slate, Color3.fromRGB(150, 156, 156))
L.box(market, "Drain", CFrame.new(-40, Q + 0.32, 20), Vector3.new(48, 0.04, 0.8), M.Metal, H.iron, { CanCollide = false })
for _, x in { -66, -53, -40, -27, -14 } do
	L.cyl(market, "Column", CFrame.new(x, Q + 7, 29.4), 1.4, 14, M.Metal, H.seaGreen)
	L.box(market, "ColumnBase", CFrame.new(x, Q + 0.6, 29.4), Vector3.new(2.2, 1.2, 2.2), M.Metal, H.seaGreen)
	L.box(market, "ColumnCapital", CFrame.new(x, Q + 13.6, 29.4), Vector3.new(2.4, 0.8, 2.4), M.Metal, H.seaGreen)
	L.box(market, "RoofBeam", CFrame.new(x, Q + 14.4, 18), Vector3.new(0.8, 0.8, 24), M.WoodPlanks, H.tar)
end
L.box(market, "FrontBeam", CFrame.new(-40, Q + 14.4, 29.4), Vector3.new(53, 1, 1.2), M.Metal, H.seaGreen)
L.gable(market, "Roof", CFrame.new(-40, Q + 14.9, 18), Vector2.new(52, 24), 6, M.Slate, H.roofSlate)
L.board(market, south(-40, Q + 16.6, 30.2), "SALTMARROW FISH MARKET", 26)
for i, x in { -58, -46, -34, -22 } do
	L.stall(market, CFrame.lookAt(V(x, Q + 0.3, 11.5), V(x, Q + 0.3, 30)), ({ H.slateBlue, H.oxblood, H.seaGreen, H.mustard })[i])
end
-- Saltmarrow Fish Market interior: slate-kerbed ice counters, sculpted catch, overhead hook bar, filleting bench, tubs & puddles
do
	local mf = Q + 0.3
	local MACKEREL = Color3.fromRGB(118, 148, 168)
	local COD = Color3.fromRGB(136, 134, 114)
	local SALMON = Color3.fromRGB(172, 114, 108)
	local KIPPER = Color3.fromRGB(154, 102, 52)
	local WHITING = Color3.fromRGB(160, 174, 182)
	local species = { MACKEREL, COD, SALMON, KIPPER, WHITING }

	-- Two slate-kerbed ice counters at x = -52 and x = -28, z = 22.5 (keeping (-40, 18) probe clear!)
	for ci, x in { -52, -28 } do
		L.box(market, "IceCounterBase", CFrame.new(x, mf + 1.25, 22.5), Vector3.new(9.2, 2.5, 3.6), M.Brick, C.brickDark)
		L.box(market, "IceTrayBed", CFrame.new(x, mf + 2.56, 22.5), Vector3.new(9.0, 0.16, 3.4), M.Slate, H.stoneDark)
		-- Slate kerbs framing the ice bed
		for _, dz in { -1.75, 1.75 } do
			L.box(market, "IceKerb", CFrame.new(x, mf + 2.75, 22.5 + dz), Vector3.new(9.6, 0.5, 0.32), M.Slate, H.stoneDark)
		end
		for _, dx in { -4.65, 4.65 } do
			L.box(market, "IceKerb", CFrame.new(x + dx, mf + 2.75, 22.5), Vector3.new(0.32, 0.5, 3.82), M.Slate, H.stoneDark)
		end
		-- Crushed ice bed + irregular ice chunks
		L.box(market, "CrushedIce", CFrame.new(x, mf + 2.76, 22.5), Vector3.new(8.8, 0.28, 3.1), M.Ice, Color3.fromRGB(210, 230, 238))
		for k = 1, 16 do
			local ix = -3.9 + (k - 0.5) * (7.8 / 16)
			local iz = ((k * 37) % 10 - 4.5) * 0.25
			L.box(market, "IceChunk", CFrame.new(x + ix, mf + 2.94 + (k % 3) * 0.04, 22.5 + iz) * CFrame.Angles(0.2 * (k % 3 - 1), k * 0.7, 0.18 * (k % 2 - 0.5)), Vector3.new(0.55 + (k % 3) * 0.15, 0.26, 0.55 + ((k + 1) % 3) * 0.14), M.Ice, Color3.fromRGB(224, 240, 246), { Transparency = 0.15, CanCollide = false })
		end
		-- 10 sculpted fish per counter (20 total) of varied lengths (1.5..2.6) & species
		for fi = 1, 10 do
			local fx = x - 3.8 + (fi - 1) * 0.84
			local fz = 22.5 + (if fi % 2 == 0 then -0.58 else 0.54)
			local flen = 1.5 + ((fi * 7 + ci * 3) % 12) * 0.1 -- 1.5 to 2.6 studs
			local yaw = math.rad(if fi % 2 == 0 then 28 + (fi % 3) * 14 else -24 - (fi % 3) * 12)
			local fcol = species[(fi + ci * 2) % #species + 1]
			L.fish(market, CFrame.new(fx, mf + 3.04, fz) * CFrame.Angles(math.rad(-4 + (fi % 3) * 3), yaw, math.rad(90)), flen, fcol)
		end
		-- Crabs among the ice
		L.crab(market, CFrame.new(x - 2.6, mf + 2.92, 23.25) * CFrame.Angles(0, 0.5, 0), 0.95)
		L.crab(market, CFrame.new(x + 2.2, mf + 2.92, 21.75) * CFrame.Angles(0, -0.8, 0), 0.90)
		if ci == 1 then
			L.crab(market, CFrame.new(x + 0.1, mf + 2.94, 22.45) * CFrame.Angles(0, 2.2, 0), 0.88)
		end
	end

	-- Overhead iron hook bar (x = -46 to -34, z = 20.2) hanging prize fish above a brine tub (keeps (-40, 18) open!)
	for _, hx in { -46, -34 } do
		L.cyl(market, "HookHanger", CFrame.new(hx, Q + 11.4, 20.2), 0.18, 5.8, M.Metal, H.iron)
	end
	L.cyl(market, "HookBar", CFrame.new(-40, Q + 8.6, 20.2) * CFrame.Angles(0, 0, math.rad(90)), 0.24, 12.6, M.Metal, H.iron)
	for i, hx in { -44.2, -42.1, -40.0, -37.9, -35.8 } do
		local hookY = Q + 8.35
		L.box(market, "IronHook", CFrame.new(hx, hookY, 20.2), Vector3.new(0.1, 0.5, 0.1), M.Metal, H.iron, { CanCollide = false })
		L.cyl(market, "HookCord", CFrame.new(hx, hookY - 0.5, 20.2), 0.05, 0.7, M.Fabric, H.rope, { CanCollide = false })
		local prizeLen = 2.3 + (i % 3) * 0.25
		-- Hang vertically head-down (-Z down, +Z tail up)
		L.fish(market, CFrame.new(hx, hookY - 0.8 - prizeLen * 0.42, 20.2) * CFrame.Angles(math.rad(-90), i * 0.45, 0), prizeLen, species[(i % #species) + 1])
	end
	-- Brine tub directly under the hook bar
	L.cyl(market, "BrineTub", CFrame.new(-40, mf + 0.95, 20.2), 3.3, 1.9, M.WoodPlanks, C.woodDark)
	for _, hy in { 0.4, 1.5 } do
		L.cyl(market, "BrineTubHoop", CFrame.new(-40, mf + hy, 20.2), 3.42, 0.16, M.Metal, H.iron, { CanCollide = false })
	end
	L.cyl(market, "BrineWater", CFrame.new(-40, mf + 1.78, 20.2), 2.95, 0.14, M.Glass, Color3.fromRGB(54, 78, 82), { Transparency = 0.25, CanCollide = false })

	-- Filleting block table with cutting board, cleaver, fillet knife, salmon fillets & gutting tubs
	local fb = L.model(market, "FilletingBlock")
	local fx, fz = -40, 26.8
	fb.PrimaryPart = L.box(fb, "ChoppingSlab", CFrame.new(fx, mf + 2.65, fz), Vector3.new(5.0, 0.5, 2.6), M.WoodPlanks, L.H.driftwood)
	for _, lx in { -2.1, 2.1 } do
		for _, lz in { -1.0, 1.0 } do
			L.box(fb, "BlockLeg", CFrame.new(fx + lx, mf + 1.2, fz + lz), Vector3.new(0.45, 2.4, 0.45), M.WoodPlanks, C.woodDark)
		end
	end
	L.box(fb, "CuttingBoard", CFrame.new(fx - 0.3, mf + 2.95, fz), Vector3.new(2.6, 0.1, 1.7), M.WoodPlanks, C.wood)
	L.fish(fb, CFrame.new(fx - 0.5, mf + 3.12, fz - 0.15) * CFrame.Angles(0, 0.35, math.rad(90)), 1.7, COD)
	L.box(fb, "Fillet", CFrame.new(fx + 0.55, mf + 3.04, fz + 0.25) * CFrame.Angles(0, -0.3, 0), Vector3.new(0.42, 0.08, 0.95), M.SmoothPlastic, SALMON, { CanCollide = false })
	-- Cleaver
	L.box(fb, "CleaverBlade", CFrame.new(fx + 1.35, mf + 2.93, fz - 0.35) * CFrame.Angles(0, 0.4, 0), Vector3.new(0.38, 0.05, 0.65), M.Metal, Color3.fromRGB(168, 174, 178), { CanCollide = false })
	L.box(fb, "CleaverHandle", CFrame.new(fx + 1.56, mf + 2.94, fz + 0.18) * CFrame.Angles(0, 0.4, 0), Vector3.new(0.12, 0.08, 0.48), M.WoodPlanks, C.woodDark, { CanCollide = false })
	-- Fillet knife
	L.box(fb, "KnifeBlade", CFrame.new(fx - 1.55, mf + 2.93, fz + 0.35) * CFrame.Angles(0, -0.5, 0), Vector3.new(0.12, 0.03, 0.72), M.Metal, Color3.fromRGB(184, 190, 194), { CanCollide = false })
	L.box(fb, "KnifeHandle", CFrame.new(fx - 1.30, mf + 2.94, fz + 0.78) * CFrame.Angles(0, -0.5, 0), Vector3.new(0.12, 0.07, 0.40), M.WoodPlanks, C.woodDark, { CanCollide = false })

	-- Gutting tubs
	for _, tp in { { -43.4, 26.8 }, { -22.2, 22.8 } } do
		L.cyl(market, "GuttingTub", CFrame.new(tp[1], mf + 0.85, tp[2]), 2.1, 1.7, M.WoodPlanks, C.woodDark)
		L.cyl(market, "TubHoop", CFrame.new(tp[1], mf + 1.4, tp[2]), 2.2, 0.14, M.Metal, H.iron, { CanCollide = false })
		L.cyl(market, "TubWater", CFrame.new(tp[1], mf + 1.56, tp[2]), 1.85, 0.1, M.Glass, Color3.fromRGB(64, 52, 48), { Transparency = 0.25, CanCollide = false })
	end

	-- Weigh scales on a sturdy timber plinth between the ice counters
	L.box(market, "ScalesPlinth", CFrame.new(-35.4, mf + 0.9, 23.0), Vector3.new(2.2, 1.8, 2.2), M.WoodPlanks, C.woodDark)
	L.box(market, "Scales", CFrame.new(-35.4, mf + 2.7, 23.0), Vector3.new(1.8, 1.8, 1.8), M.Metal, H.brass)
	L.cyl(market, "ScalesDial", CFrame.new(-35.4, mf + 4.5, 23.0) * CFrame.Angles(math.rad(90), 0, 0), 2.0, 0.36, M.Metal, H.cream)

	-- Wet floor puddles around ice counters, drain, and brine tub
	for _, pp in { { -52, 25.0, 4.4, 2.4, 0.2 }, { -40, 21.8, 5.2, 2.6, -0.1 }, { -28, 24.9, 4.2, 2.2, 0.3 }, { -46, 19.8, 3.8, 1.8, 0.0 }, { -34, 19.8, 3.6, 1.7, 0.1 }, { -40, 24.8, 3.4, 2.0, -0.2 } } do
		L.box(market, "WetPuddle", CFrame.new(pp[1], mf + 0.02, pp[2]) * CFrame.Angles(0, pp[5], 0), Vector3.new(pp[3], 0.03, pp[4]), M.Glass, Color3.fromRGB(48, 66, 74), { Transparency = 0.42, Reflectance = 0.32, CanCollide = false, CastShadow = false })
	end

	-- Slate price boards mounted cleanly on stands/hook bar
	local function priceBoard(cf: CFrame, text: string, postH: number?)
		local b = L.box(market, "SlatePriceBoard", cf, Vector3.new(3.8, 1.5, 0.16), M.Slate, H.tar)
		L.label(b, Enum.NormalId.Front, text, H.cream, Enum.Font.Antique)
		L.box(market, "PriceBoardFrame", cf * CFrame.new(0, 0, 0.05), Vector3.new(4.1, 1.75, 0.1), M.WoodPlanks, C.woodDark, { CanCollide = false })
		if postH then
			for _, sx in { -1.4, 1.4 } do
				L.box(market, "PriceBoardPost", cf * CFrame.new(sx, -postH / 2 - 0.5, 0.05), Vector3.new(0.16, postH, 0.16), M.WoodPlanks, C.woodDark)
			end
		end
		return b
	end
	priceBoard(CFrame.lookAt(V(-52, mf + 3.9, 20.75), V(-52, mf + 3.9, 40)), "FRESH COD  4d/lb", 0.9)
	priceBoard(CFrame.lookAt(V(-40, Q + 9.45, 20.2), V(-40, Q + 9.45, 40)), "SMOKED KIPPERS", 0.3)
	priceBoard(CFrame.lookAt(V(-28, mf + 3.9, 20.75), V(-28, mf + 3.9, 40)), "CRAB & LOBSTER", 0.9)
end
L.hangLamp(market, V(-53, Q + 14.4, 18), 3.5)
L.hangLamp(market, V(-27, Q + 14.4, 18), 3.5)
L.crates(market, CFrame.new(-62, Q + 0.3, 25) * CFrame.Angles(0, 0.4, 0), 5, 2.4)
L.crates(market, CFrame.new(-18.5, Q + 0.3, 25), 3, 2.4)
L.perk(nodes, CFrame.lookAt(V(-40, Q + 0.3, 8.8), V(-40, Q + 0.3, 30)), "QuickHands", 3000, Color3.fromRGB(60, 170, 80), ZONE)

-- ===== Saltmarrow Ice Co. (boarded): x[-118,-66] =====
local ice = L.building(Z, {
	name = "IceHouse",
	center = V(-92, Q, 18),
	size = Vector2.new(52, 24),
	height = 20,
	mat = M.Brick,
	color = C.brickDark,
	trimColor = C.trim,
	floorMat = M.Concrete,
	floorColor = C.concrete,
	S = {
		{ at = 26, w = 5, h = 9 },
		{ at = 10, w = 8, h = 3, sill = 13, glass = true, glassColor = Color3.fromRGB(150, 200, 220) },
		{ at = 42, w = 8, h = 3, sill = 13, glass = true, glassColor = Color3.fromRGB(150, 200, 220) },
	},
})
L.gable(ice, "Roof", CFrame.new(-92, Q + 21, 18), Vector2.new(52, 24), 7)
L.board(ice, south(-92, Q + 11.4, 30.3), "SALTMARROW ICE Co.", 22)
for _, p in { { -104, 14 }, { -100, 14 }, { -104, 18 }, { -82, 12 }, { -78, 12 }, { -80, 16 } } do
	L.box(ice, "IceBlock", CFrame.new(p[1], Q + 2.2, p[2]), Vector3.new(3.6, 3.6, 3.6), M.Ice, Color3.fromRGB(196, 224, 236), { Transparency = 0.15 })
end
L.synty(ice, "Prop_ShopInterior_Desk_01", CFrame.lookAt(V(-72, Q + 0.4, 22), V(-90, Q + 0.4, 22)), { scale = 1.2 })
L.fitMesh(ice, "Prop_ShopInterior_Chair_01", CFrame.lookAt(V(-74.5, Q + 0.4, 22), V(-70, Q + 0.4, 22)), Vector3.new(1.8, 3.2, 1.8), "IceClerkChair")
L.box(ice, "IceSawTrestle", CFrame.new(-92, Q + 1.8, 12), Vector3.new(7, 0.4, 2.4), M.WoodPlanks, C.wood)
L.box(ice, "SawBlade", CFrame.new(-92, Q + 2.3, 12), Vector3.new(4.8, 0.5, 0.08), M.Metal, H.iron, { CanCollide = false })
L.hangLamp(ice, V(-92, Q + 10.6, 18), 2, Color3.fromRGB(170, 220, 255), 26)
local cold = L.box(ice, "ColdLamp", CFrame.new(-92, Q + 12, 16), Vector3.new(0.8, 0.5, 0.8), M.Neon, Color3.fromRGB(170, 220, 255), { CanCollide = false })
local coldLight = Instance.new("PointLight")
coldLight.Color = Color3.fromRGB(170, 220, 255)
coldLight.Range = 30
coldLight.Brightness = 1
coldLight.Parent = cold
L.barricade(spawns, "Barricade_IceHouse", V(-92, Q, 29.5), V(0, 0, -1), 5, ZONE)
-- ice chute and cart outside
L.box(props, "IceChute", CFrame.new(-106, Q + 3, 33) * CFrame.Angles(math.rad(28), 0, 0), Vector3.new(3, 0.3, 9), M.Metal, H.iron)
L.box(props, "IceBlockLoose", CFrame.new(-106, Q + 1.5, 38) * CFrame.Angles(0, 0.4, 0), Vector3.new(3, 3, 3), M.Ice, Color3.fromRGB(196, 224, 236), { Transparency = 0.15 })

-- ===== Fish Pier: x[-50,-22], z[70,160] =====
L.pier(Z, "FishPier", V(-36, Q, 70), V(-36, Q, 160), 28)
local weigh = L.building(Z, {
	name = "WeighHouse",
	center = V(-29.5, Q, 126),
	size = Vector2.new(13, 14),
	height = 9,
	mat = M.WoodPlanks,
	color = H.oxblood,
	trimColor = H.cream,
	W = { { at = 7, w = 4, h = 7.4 } },
	N = { { at = 6.5, w = 5, h = 3.5, sill = 3, glass = true, glassColor = C.lampWarm } },
	S = { { at = 6.5, w = 5, h = 3.5, sill = 3, glass = true, glassColor = C.lampWarm } },
})
L.gable(weigh, "Roof", CFrame.new(-29.5, Q + 10, 126) * CFrame.Angles(0, math.rad(90), 0), Vector2.new(14, 13), 4, M.WoodPlanks, H.tar)
L.board(weigh, CFrame.lookAt(V(-36.3, Q + 8.4, 126), V(-50, Q + 8.4, 126)), "WEIGH HOUSE", 9)
L.box(weigh, "WeighDesk", CFrame.new(-26, Q + 1.9, 126), Vector3.new(3, 3, 8), M.WoodPlanks, C.woodDark)
L.box(weigh, "Ledger", CFrame.new(-26, Q + 3.5, 125), Vector3.new(1.6, 0.2, 2.2), M.Fabric, H.oxblood)
L.fitMesh(weigh, "Prop_ShopInterior_Chair_01", CFrame.lookAt(V(-28.4, Q + 0.4, 126), V(-25, Q + 0.4, 126)), Vector3.new(1.7, 3.0, 1.7), "WeighChair")
L.fitMesh(weigh, "Item_Scale_01", CFrame.new(-26, Q + 3.4, 128), Vector3.new(1.6, 1.5, 0.8), "WeighScales")
L.fitMesh(weigh, "Item_Inkwell_01", CFrame.new(-26, Q + 3.4, 123.5), Vector3.new(0.5, 0.8, 0.7), "WeighInkwell")
L.synty(weigh, "Prop_ShopInterior_Shelf_03", CFrame.lookAt(V(-25.6, Q + 4.4, 126), V(-34, Q + 4.4, 126)), { scale = 1.1 })
L.curtains(weigh, CFrame.lookAt(V(-29.5, Q + 5.1, 120.2), V(-29.5, Q + 5.1, 130)), 5, 3.5, H.slateBlue)
L.curtains(weigh, CFrame.lookAt(V(-29.5, Q + 5.1, 131.8), V(-29.5, Q + 5.1, 120)), 5, 3.5, H.slateBlue)
L.rug(weigh, CFrame.new(-31, Q + 0.4, 126), Vector2.new(4, 6), H.oxblood)
L.hangLamp(weigh, V(-29.5, Q + 9, 126), 1, nil, 18)
L.railing(props, V(-49.4, Q, 72), V(-49.4, Q, 92))
L.railing(props, V(-49.4, Q, 132), V(-49.4, Q, 159.4))
L.railing(props, V(-49.4, Q, 159.4), V(-22.6, Q, 159.4))
L.railing(props, V(-22.6, Q, 72), V(-22.6, Q, 104))
L.railing(props, V(-22.6, Q, 150), V(-22.6, Q, 159.4))
L.crates(props, CFrame.new(-44, Q, 84) * CFrame.Angles(0, 0.2, 0), 6)
L.crates(props, CFrame.new(-27, Q, 96), 3)
L.pots(props, CFrame.new(-43, Q, 140), 8)
L.pots(props, CFrame.new(-27, Q, 152) * CFrame.Angles(0, 1.4, 0), 4)
L.netPile(props, V(-28, Q, 110))
L.barrels(props, CFrame.new(-45, Q, 112), 3)
L.ropeCoil(props, V(-25, Q, 142))
L.lantern(props, V(-47, Q, 100))
L.lantern(props, V(-25, Q, 138), true)
for _, z in { 96, 120, 146 } do
	L.bollard(props, V(-48, Q, z))
end
for _, z in { 110, 130, 146 } do
	L.bollard(props, V(-24, Q, z))
end
-- exfil point at the pier end: the rescue-boat signal post (bell + lamp)
local exfil = L.model(nodes, "ExfilPoint_FishPier")
exfil.PrimaryPart = L.cyl(exfil, "Post", CFrame.new(-36, Q + 5, 155), 0.8, 10, M.WoodPlanks, H.tar)
L.box(exfil, "BellArm", CFrame.new(-36, Q + 9.4, 153.8), Vector3.new(0.4, 0.4, 3), M.Metal, H.iron)
L.cyl(exfil, "Bell", CFrame.new(-36, Q + 8.2, 152.6), 1.8, 1.8, M.Metal, H.brass)
L.ball(exfil, "SignalLamp", V(-36, Q + 10.8, 155), 1.6, M.Neon, H.storm, { CanCollide = false, Transparency = 0.5 })
L.box(exfil, "Plaque", CFrame.lookAt(V(-36, Q + 5, 154.5), V(-36, Q + 5, 100)), Vector3.new(4, 2, 0.2), M.WoodPlanks, H.cream)
L.label(exfil.Plaque, Enum.NormalId.Front, "RING FOR\nTHE PILOT BOAT", H.tar, Enum.Font.Antique)
L.tag(exfil, "ExfilPoint", { ZoneId = ZONE, Cost = 5000 })

-- moored boats
L.boat(props, { name = "Trawler_Petrel", color = H.slateBlue, lit = true }, CFrame.lookAt(V(-61, 0, 112), V(-61, 0, 0)))
L.boat(props, { name = "Trawler_Kittiwake", color = H.oxblood, length = 40 }, CFrame.lookAt(V(-11, 0, 128), V(-11, 0, 300)))
L.boat(props, { name = "Trawler_Wren", color = H.seaGreen, length = 48, lit = true }, CFrame.lookAt(V(62, 0, 79.5), V(200, 0, 79.5)))
L.dinghy(props, CFrame.lookAt(V(14, -0.4, 76), V(60, -0.4, 80)), H.mustard)
L.dinghy(props, CFrame.lookAt(V(108, -0.4, 77), V(60, -0.4, 74)), H.whitewash)
L.rope(props, V(-48, Q + 1.8, 96), V(-54.5, 3.6, 100), 1, 0.25)
L.rope(props, V(-48, Q + 1.8, 120), V(-54.5, 3.6, 124), 1, 0.25)
L.rope(props, V(-24, Q + 1.8, 130), V(-17.6, 3.6, 126), 1, 0.25)
L.rope(props, V(42, Q + 1.8, 67), V(46, 3.6, 73), 1, 0.25)
L.rope(props, V(84, Q + 1.8, 67), V(80, 3.6, 73), 1, 0.25)

-- ===== Travelling quay crane (landmark) on the apron rails near the Ice House =====
local crane = L.model(Z, "QuayCrane")
do
	local cx = -84
	for _, dx in { -5, 5 } do
		for _, z in { 57, 63 } do
			L.box(crane, "Leg", CFrame.new(cx + dx, Q + 8, z), Vector3.new(1, 16, 1), M.Metal, H.oxblood)
			L.box(crane, "Bogie", CFrame.new(cx + dx, Q + 0.7, z), Vector3.new(3, 1.4, 1.6), M.Metal, H.iron)
		end
		L.box(crane, "LegBrace", CFrame.new(cx + dx, Q + 8, 60) * CFrame.Angles(math.rad(42), 0, 0), Vector3.new(0.5, 0.5, 12), M.Metal, H.oxblood)
	end
	L.box(crane, "Portal", CFrame.new(cx, Q + 16.4, 60), Vector3.new(12, 1.2, 8), M.Metal, H.oxblood)
	L.box(crane, "Cab", CFrame.new(cx, Q + 20, 60), Vector3.new(7, 6, 7), M.Metal, H.cream)
	L.box(crane, "CabGlass", CFrame.new(cx, Q + 21, 63.6), Vector3.new(6, 2.4, 0.2), M.Glass, C.glass, { Transparency = 0.4 })
	L.box(crane, "CabRoof", CFrame.new(cx, Q + 23.3, 60), Vector3.new(8, 0.5, 8), M.Metal, H.iron)
	local jibBase, jibTip = V(cx, Q + 22, 63), V(cx, Q + 38, 92)
	L.box(crane, "Jib", CFrame.lookAt((jibBase + jibTip) / 2, jibTip), Vector3.new(1.4, 1.4, (jibTip - jibBase).Magnitude), M.Metal, H.oxblood)
	L.box(crane, "JibStay", CFrame.lookAt((V(cx, Q + 27, 58) + jibTip) / 2, jibTip), Vector3.new(0.25, 0.25, (jibTip - V(cx, Q + 27, 58)).Magnitude), M.Metal, H.iron)
	L.box(crane, "KingPost", CFrame.new(cx, Q + 25, 58), Vector3.new(0.8, 4, 0.8), M.Metal, H.oxblood)
	L.box(crane, "HoistCable", CFrame.new(cx, Q + 25, 92), Vector3.new(0.2, 26, 0.2), M.Metal, H.iron, { CanCollide = false })
	L.box(crane, "Hook", CFrame.new(cx, Q + 11.4, 92), Vector3.new(1, 1.6, 1), M.Metal, H.iron)
	L.crate(crane, CFrame.new(cx, Q + 6.6, 92), 4)
	L.crate(crane, CFrame.new(cx, Q + 6.6 - 3.6, 92) * CFrame.Angles(0, 0.5, 0), 3.4)
	L.ball(crane, "JibLamp", jibTip + Vector3.new(0, 1, 0), 0.9, M.Neon, Color3.fromRGB(255, 90, 70), { CanCollide = false })
end

-- ===== Quay dressing =====
for _, x in { -108, -68, -28, 12, 52, 92, 132, 186 } do
	L.lantern(props, V(x, Q + 0.4, 34.6), x == 12 or x == 132)
end
for _, x in { -100, -4, 100, 184 } do
	L.lantern(props, V(x, Q, 65))
end
L.crates(props, CFrame.new(-70, Q, 52) * CFrame.Angles(0, 0.5, 0), 8)
L.crates(props, CFrame.new(-104, Q, 46), 4)
L.crates(props, CFrame.new(30, Q, 60), 6)
L.crates(props, CFrame.new(120, Q, 58) * CFrame.Angles(0, -0.3, 0), 5)
L.crates(props, CFrame.new(190, Q, 40), 3)
L.barrels(props, CFrame.new(-36, Q, 48), 5)
L.barrels(props, CFrame.new(80, Q, 62), 4)
L.barrels(props, CFrame.new(160, Q, 62), 3)
L.pots(props, CFrame.new(0, Q, 62), 8)
L.pots(props, CFrame.new(140, Q, 60) * CFrame.Angles(0, 0.5, 0), 6)
L.netRack(props, V(44, Q, 61), V(60, Q, 61))
L.netRack(props, V(96, Q, 62), V(110, Q, 62))
L.netPile(props, V(-20, Q, 60), 1.2)
L.netPile(props, V(152, Q, 46))
L.ropeCoil(props, V(20, Q, 46))
L.ropeCoil(props, V(-50, Q, 60))
L.ropeCoil(props, V(108, Q, 44))
L.dinghy(props, CFrame.new(64, Q, 50) * CFrame.Angles(0, 0.5, 0), H.slateBlue, true)
L.dinghy(props, CFrame.new(-12, Q, 44) * CFrame.Angles(0, -1.1, 0), H.oxblood, true)
L.wreck(props, "Veh_Car_Van", CFrame.new(112, Q, 48) * CFrame.Angles(0, math.rad(34), 0), true)
L.wreck(props, "Veh_Car_Sedan", CFrame.new(-56, Q, 42) * CFrame.Angles(0, math.rad(-70), 0), false)
L.synty(props, "Prop_Pallet", CFrame.new(38, Q, 52))
L.synty(props, "Prop_Pallet", CFrame.new(-92, Q, 50) * CFrame.Angles(0, 0.6, 0))
-- fish handcarts
for _, p in { { 8, 50, 0.4 }, { 96, 54, -0.9 }, { -30, 62, 1.3 }, { 170, 50, 0.1 } } do
	L.cart(props, CFrame.new(p[1], Q, p[2]) * CFrame.Angles(0, p[3], 0), "fish")
end
-- end walls of the quay: the boatyard and cannery gate walls are built by zones 5 and 3
L.fingerPost(props, V(124, Q, 66), V(150, Q, 120), "FERRY")
L.fingerPost(props, V(-20, Q + 0.4, 34), V(-36, Q, 100), "FISH PIER")
-- back-alley pocket between the Harbourmaster's Office and the boatyard wall
L.crates(props, CFrame.new(197, Q, 14), 3, 2.6)
L.synty(props, "Prop_Trashbin_01", CFrame.new(197, Q, 24))

-- ===== Spawns =====
L.seaSpawn(spawns, "SeaSpawn_Quay_E", V(66, Q, 64), ZONE)
L.seaSpawn(spawns, "SeaSpawn_Quay_W", V(-96, Q, 64), ZONE)
L.seaSpawn(spawns, "SeaSpawn_FishPier_Mid", V(-44, Q, 102), ZONE)
L.seaSpawn(spawns, "SeaSpawn_FishPier_End", V(-30, Q, 148), ZONE)
L.seaSpawn(spawns, "SeaSpawn_Quay_Far_E", V(182, Q, 62), ZONE)

print(`Zone2_Quay built: {#Z:GetDescendants()} instances`)
