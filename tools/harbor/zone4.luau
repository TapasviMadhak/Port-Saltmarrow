-- Zone 4: LANTERN ROW (terrace Y=14) x[-120,200], z[-76,6]. Market street above the Quay:
-- Customs House, Apothecary, Clock Square, Wren's Bakery, the Seamen's Mission and Cooper's Yard.
local Z = L.zone("Zone4_LanternRow")
local M, C, H = L.M, L.C, L.H
local ZONE = "4"
local Q, ROW = L.QUAY_Y, L.ROW_Y
local props = L.folder(Z, "Props")
local nodes = L.folder(Z, "Interactables")
local spawns = L.folder(Z, "ZombieSpawns")
local street = L.folder(Z, "Street")
local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end
local function south(x: number, y: number, z: number): CFrame
	return CFrame.lookAt(V(x, y, z), V(x, y, z + 20))
end
local function north(x: number, y: number, z: number): CFrame
	return CFrame.lookAt(V(x, y, z), V(x, y, z - 20))
end

-- ===== Ground =====
L.pad(street, "RowPad", CFrame.new(40, 0, -37), Vector2.new(320, 86), ROW, M.Cobblestone, Color3.fromRGB(124, 120, 114), M.Cobblestone)
L.box(street, "PavementN", CFrame.new(40, ROW + 0.2, -35), Vector3.new(320, 0.4, 6), M.Slate, H.stoneDark)
-- central gutter of darker setts
L.box(street, "Gutter", CFrame.new(40, ROW + 0.02, -15), Vector3.new(316, 0.04, 1.4), M.Slate, H.stoneDark, { CanCollide = false })
-- terrace edge above the Quay: railings wherever no building backs onto it
L.railing(street, V(-66, ROW, 5.4), V(-14, ROW, 5.4), "iron", 3.6) -- above the Fish Market roof
L.wall(street, V(-121, ROW, 5.4), V(-117.4, ROW, 5.4), { height = 9, mat = M.Cobblestone, color = H.stone, noCornice = true }).Name = "EdgeWallW"
L.wall(street, V(194, ROW, 5.4), V(200, ROW, 5.4), { height = 9, mat = M.Cobblestone, color = H.stone, noCornice = true }).Name = "EdgeWallE"
-- east edge above the boatyard (the Ropewalk Stairs come up at z[-36,-24])
L.stoneWall(street, V(199.4, ROW, -38), V(199.4, ROW, -36.4), 3.4)
L.stoneWall(street, V(199.4, ROW, -23.6), V(199.4, ROW, 5), 3.4)
-- west end: cliff wall north of Beacon Road
L.wall(street, V(-119.4, ROW, -76), V(-119.4, ROW, -31), { height = 12, mat = M.Cobblestone, color = H.stoneDark, trimColor = H.stone }).Name = "WestRetainingWall"

-- short walls closing the slivers between buildings so there are no hidden dead-end pockets
L.wall(street, V(136, ROW, -38.6), V(140, ROW, -38.6), { height = 12, mat = M.Cobblestone, color = H.stone, noCornice = true }).Name = "GapWall_Apothecary_Customs"
L.wall(street, V(198, ROW, -38.6), V(200, ROW, -38.6), { height = 12, mat = M.Cobblestone, color = H.stone, noCornice = true }).Name = "GapWall_Customs_Edge"
L.wall(street, V(-50.4, ROW, -75.4), V(-50.4, ROW, -71.6), { height = 12, mat = M.Cobblestone, color = H.stone, noCornice = true }).Name = "GapWall_Mission_Yard"

-- ===== Customs House: x[140,198], z[-76,-38] =====
local customs = L.building(Z, {
	name = "CustomsHouse",
	center = V(169, ROW, -57),
	size = Vector2.new(58, 38),
	height = 22,
	thickness = 1.2,
	mat = M.Concrete,
	color = H.cream,
	trimColor = H.stone,
	floorMat = M.Marble,
	floorColor = C.marble,
	floors = { 13 },
	S = {
		{ at = 29, w = 7, h = 10 },
		{ at = 11, w = 6, h = 6, sill = 3, glass = true },
		{ at = 47, w = 6, h = 6, sill = 3, glass = true },
		{ at = 11, w = 5, h = 4, sill = 15, glass = true },
		{ at = 29, w = 5, h = 4, sill = 15, glass = true },
		{ at = 47, w = 5, h = 4, sill = 15, glass = true },
	},
})
L.gable(customs, "Pediment", CFrame.new(169, ROW + 23, -57), Vector2.new(58, 38), 6, M.Slate, H.roofSlate)
for _, x in { 156, 164, 174, 182 } do
	L.cyl(customs, "PorticoColumn", CFrame.new(x, ROW + 6.5, -33.5), 2, 13, M.Concrete, H.cream)
	L.box(customs, "ColumnPlinth", CFrame.new(x, ROW + 0.5, -33.5), Vector3.new(3, 1, 3), M.Concrete, H.stone)
end
L.box(customs, "PorticoSteps", CFrame.new(169, ROW + 0.25, -34.5), Vector3.new(32, 0.5, 6.6), M.Concrete, H.stone)
L.box(customs, "Entablature", CFrame.new(169, ROW + 14, -34.6), Vector3.new(32, 2, 5.4), M.Concrete, H.cream)
L.wedge(customs, "PorticoPedimentW", CFrame.new(161, ROW + 17, -34.6) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(5.4, 4, 16), M.Concrete, H.cream)
L.wedge(customs, "PorticoPedimentE", CFrame.new(177, ROW + 17, -34.6) * CFrame.Angles(0, math.rad(-90), 0), Vector3.new(5.4, 4, 16), M.Concrete, H.cream)
L.board(customs, south(169, ROW + 14, -31.7), "CUSTOMS HOUSE", 20, H.tar, H.cream)
L.cyl(customs, "Flagpole", CFrame.new(169, ROW + 36, -40), 0.5, 16, M.Metal, H.whitewash)
L.box(customs, "Flag", CFrame.new(171.6, ROW + 41.6, -40), Vector3.new(5, 3, 0.1), M.Fabric, H.slateBlue, { CanCollide = false })
L.wallLamp(customs, south(162, ROW + 9, -37.9))
L.wallLamp(customs, south(176, ROW + 9, -37.9))
do -- interior, floor Y=14.4: the Long Room, clerks' desks, archive gallery, upper balcony, and the strongroom
	local fy = ROW + 0.4
	L.box(customs, "LongCounter", CFrame.new(160, fy + 1.9, -58), Vector3.new(30, 3.8, 2.6), M.WoodPlanks, C.woodDark)
	L.box(customs, "LongCounterTop", CFrame.new(160, fy + 3.95, -58), Vector3.new(30.6, 0.3, 3.4), M.Marble, C.marble)
	for _, x in { 150, 160, 170 } do
		L.box(customs, "Grille", CFrame.new(x, fy + 6.6, -58), Vector3.new(6, 5, 0.2), M.DiamondPlate, H.brass, { Transparency = 0.4 })
		local lx = if x == 150 then 151.8 else x + 3.5
		local lz = if x == 150 then -59.0 else -58
		L.box(customs, "Ledger", CFrame.new(lx, fy + 4.225, lz), Vector3.new(2, 0.25, 1.3), M.Fabric, H.oxblood)
		-- clerk desk & chair behind each teller grille
		local desk = L.synty(customs, "Prop_ShopInterior_Desk_01", CFrame.lookAt(V(x, fy, -63.2), V(x, fy, -45)), { scale = 1.25 })
		local dFallback = fy + (if desk then desk.Size.Y * 0.615 else 2.49)
		L.fitMesh(customs, "Prop_ShopInterior_Chair_01", CFrame.lookAt(V(x, fy, -66), V(x, fy, -55)), Vector3.new(1.8, 3.4, 2), "ClerkChair")
		local cb = L.fitMesh(customs, "Item_BookPile_01", CFrame.new(x - 1.2, L.surfaceY(desk, x - 1.2, -63, dFallback), -63), Vector3.new(1.3, 0.7, 1.2), "ClerkBooks")
		if cb then
			cb.CanCollide = false
		end
		local ci = L.fitMesh(customs, "Item_Inkwell_01", CFrame.new(x + 1.1, L.surfaceY(desk, x + 1.1, -62.8, dFallback), -62.8), Vector3.new(0.6, 0.9, 0.8), "ClerkInk")
		if ci then
			ci.CanCollide = false
		end
	end
	do
		local sc = L.model(customs, "BrassScales")
		local sBase = L.box(sc, "ScaleBase", CFrame.new(146, fy + 4.18, -58), Vector3.new(1.8, 0.16, 1.1), M.Metal, H.brass)
		sc.PrimaryPart = sBase
		L.cyl(sc, "ScalePillar", CFrame.new(146, fy + 5.15, -58), 0.18, 1.8, M.Metal, H.brass, { CanCollide = false })
		L.box(sc, "ScaleBeam", CFrame.new(146, fy + 6.02, -58), Vector3.new(2.2, 0.12, 0.12), M.Metal, H.brass, { CanCollide = false })
		for _, sx in { -0.95, 0.95 } do
			L.cyl(sc, "ScaleRod", CFrame.new(146 + sx, fy + 5.45, -58), 0.05, 1.1, M.Metal, H.iron, { CanCollide = false })
			L.cyl(sc, "ScalePan", CFrame.new(146 + sx, fy + 4.88, -58), 0.72, 0.10, M.Metal, H.brass, { CanCollide = false })
		end
	end
	-- public hall waiting benches, potted plants, runner rug, chandeliers & framed harbour proclamations
	L.rug(customs, CFrame.new(160, fy, -49), Vector2.new(24, 9), H.oxblood)
	L.fitMesh(customs, "Prop_Bench_01", CFrame.lookAt(V(168, fy, -41.2), V(168, fy, -55)), Vector3.new(6.2, 3.0, 2.4), "WaitingBench")
	L.fitMesh(customs, "Prop_PotPlant_02", CFrame.new(144, fy, -41), Vector3.new(2.4, 4.6, 2.4), "HallPlant")
	L.fitMesh(customs, "Prop_PotPlant_02", CFrame.new(193, fy, -41), Vector3.new(2.4, 4.6, 2.4), "HallPlantE")
	L.fitMesh(customs, "Prop_Candle_Chandelier_02", CFrame.new(156, fy + 16.5, -50), Vector3.new(5.2, 5.4, 5.2), "LongRoomChandelierW")
	L.fitMesh(customs, "Prop_Candle_Chandelier_02", CFrame.new(176, fy + 16.5, -50), Vector3.new(5.2, 5.4, 5.2), "LongRoomChandelierE")
	L.curtains(customs, CFrame.lookAt(V(151, fy + 6, -39.2), V(151, fy + 6, -60)), 6, 6, H.slateBlue)
	L.curtains(customs, CFrame.lookAt(V(187, fy + 6, -39.2), V(187, fy + 6, -60)), 6, 6, H.slateBlue)
	L.wallPicture(customs, CFrame.lookAt(V(141.4, fy + 7.5, -54), V(165, fy + 7.5, -54)), 5.4, 3.8, H.slateBlue)
	L.wallPicture(customs, CFrame.lookAt(V(196.4, fy + 7.5, -49), V(170, fy + 7.5, -49)), 5.4, 3.8, H.mustard)
	for i, p in { { 148, -46 }, { 153, -44 }, { 150, -42 } } do
		L.crate(customs, CFrame.new(p[1], fy, p[2]) * CFrame.Angles(0, i * 0.4, 0), 3)
		L.box(customs, "SeizedTag", CFrame.new(p[1], fy + 3.05, p[2]), Vector3.new(1.6, 0.06, 1), M.Fabric, H.oxblood, { CanCollide = false })
	end
	L.barrels(customs, CFrame.new(145, fy, -68), 3)
	for i = 0, 2 do
		L.box(customs, "RecordShelf", CFrame.new(142.4, fy + 5, -64 + i * 7), Vector3.new(1.6, 10, 6), M.WoodPlanks, C.woodDark)
		L.fitMesh(customs, "Prop_Bookcase_01", CFrame.lookAt(V(145.6 + i * 6, fy, -73.8), V(145.6 + i * 6, fy, -55)), Vector3.new(4.8, 6.4, 2.2), "ArchiveCase")
	end
	L.hangLamp(customs, V(156, ROW + 12.4, -50), 2.4)
	L.hangLamp(customs, V(176, ROW + 12.4, -50), 2.4)
	L.hangLamp(customs, V(169, ROW + 20, -46), 2.2)
	-- strongroom: x[180,196.8], z[-74.8,-60]
	L.wall(customs, V(180, fy, -60), V(196.8, fy, -60), { height = 12.1, thickness = 1.4, mat = M.Concrete, color = H.stoneDark, noCornice = true, openings = { { at = 8, w = 5, h = 8 } } }).Name = "StrongroomS"
	L.wall(customs, V(180, fy, -74.8), V(180, fy, -60), { height = 12.1, thickness = 1.4, mat = M.Concrete, color = H.stoneDark, noCornice = true }).Name = "StrongroomW"
	local vault = L.model(nodes, "StrongroomDoor")
	vault.PrimaryPart = L.box(vault, "Door", CFrame.new(188, fy + 4, -59.6), Vector3.new(5, 8, 0.8), M.Metal, H.iron)
	L.cyl(vault, "Wheel", CFrame.new(188, fy + 4.4, -59) * CFrame.Angles(math.rad(90), 0, 0), 2.4, 0.4, M.Metal, H.brass)
	for _, y in { 1.4, 6.6 } do
		L.box(vault, "Hinge", CFrame.new(190.3, fy + y, -59.4), Vector3.new(0.6, 1.2, 0.6), M.Metal, H.brass)
	end
	L.tag(vault, "StrongroomDoor", { ZoneId = ZONE })
	local keypad = L.node(nodes, "Keypad_Strongroom", south(183.4, fy + 5, -59.1), Vector3.new(1.6, 2.2, 0.4), M.Metal, H.brass, "Keypad", { ZoneId = ZONE, Digits = 3 })
	L.box(keypad, "Dial", keypad.CFrame * CFrame.new(0, 0.3, -0.25), Vector3.new(1, 1, 0.1), M.Neon, H.storm, { CanCollide = false })
	L.node(nodes, "QuestPart_StormglassLens", CFrame.new(190, fy + 3.6, -70), Vector3.new(2.4, 2.4, 0.8), M.Glass, H.storm, "QuestPart", { PartId = "StormglassLens", ZoneId = ZONE })
	L.box(customs, "LensPedestal", CFrame.new(190, fy + 1.2, -70), Vector3.new(3, 2.4, 3), M.Marble, C.marble)
	local lensGlow = Instance.new("PointLight")
	lensGlow.Color = H.storm
	lensGlow.Range = 16
	lensGlow.Brightness = 1.6
	lensGlow.Parent = nodes.QuestPart_StormglassLens
	L.node(nodes, "LootChest_Strongroom", CFrame.new(184, fy + 1, -71), Vector3.new(4, 2, 2.6), M.Metal, H.seaGreen, "LootChest", { ZoneId = ZONE })
	L.fitMesh(customs, "Prop_Chest_01", CFrame.lookAt(V(194, fy, -71), V(184, fy, -71)), Vector3.new(3.4, 2.2, 2.4), "StrongroomCoffer")
	local coin = L.fitMesh(customs, "Item_Coins_03", CFrame.new(190, fy + 2.4, -68.9), Vector3.new(0.6, 0.5, 0.6), "SeizedCoin")
	if coin then
		coin.CanCollide = false
	end
	for i = 0, 2 do
		L.box(customs, "BullionBox", CFrame.new(194.6, fy + 0.8 + i * 1.5, -66), Vector3.new(2.4, 1.4, 4), M.Metal, H.iron)
	end
	L.stickyNote(nodes, CFrame.new(165, fy + 4.125, -57.6) * CFrame.Angles(0, -0.4, 0), "CodeClue", 3, ZONE).Name = "CodeClue_DutyLedger"
	L.objectiveKey(nodes, "ObjectiveKey_Lighthouse", CFrame.new(155, fy + 4.1, -58), "Key_Lighthouse", "LIGHTHOUSE KEY", ZONE)
	L.wallBuy(nodes, CFrame.lookAt(V(141.3, fy + 6, -46), V(160, fy + 6, -46)), "AutoRifle", 1400, ZONE)
	L.node(nodes, "AmmoCache_Customs", CFrame.new(172, fy + 1.3, -72.6), Vector3.new(4, 2.6, 3), M.Metal, H.seaGreen, "AmmoCache", { ZoneId = ZONE })
end

-- ===== Apothecary (boarded; zombies break out): x[96,136], z[-62,-38] =====
local apoth = L.building(Z, {
	name = "Apothecary",
	center = V(116, ROW, -50),
	size = Vector2.new(40, 24),
	height = 18,
	mat = M.WoodPlanks,
	color = H.seaGreen,
	trimColor = H.cream,
	floors = { 10 },
	S = {
		{ at = 20, w = 5, h = 8.5 },
		{ at = 9, w = 8, h = 5.5, sill = 2.5, glass = true, glassColor = Color3.fromRGB(150, 220, 170) },
		{ at = 31, w = 8, h = 5.5, sill = 2.5, glass = true, glassColor = Color3.fromRGB(150, 220, 170) },
		{ at = 9, w = 4, h = 4, sill = 12, glass = true },
		{ at = 31, w = 4, h = 4, sill = 12, glass = true },
	},
})
L.gable(apoth, "Roof", CFrame.new(116, ROW + 19, -50), Vector2.new(40, 24), 8, M.Slate, H.roofTile)
L.board(apoth, south(116, ROW + 10.4, -37.7), "PELLOW  APOTHECARY", 18)
L.hangSign(apoth, south(100, ROW + 11, -37.9), "REMEDIES", Color3.fromRGB(170, 230, 190))
do -- shelves of coloured bottles glowing behind the windows
	local fy = ROW + 0.4
	for _, x in { 102, 130 } do
		L.box(apoth, "BottleShelf", CFrame.new(x, fy + 4, -44), Vector3.new(8, 8, 1.2), M.WoodPlanks, C.woodDark)
		for row = 0, 2 do
			L.box(apoth, "BottleLedge", CFrame.new(x, fy + 1.82 + row * 2.2, -43.2), Vector3.new(8, 0.16, 0.9), M.WoodPlanks, C.wood)
		end
		for i = -3, 3 do
			for row = 0, 2 do
				L.cyl(apoth, "Bottle", CFrame.new(x + i * 1.05, fy + 2.6 + row * 2.2, -43.2), 0.6, 1.4, M.Glass, ({ Color3.fromRGB(110, 200, 140), H.mustard, H.slateBlue, H.oxblood })[(i + row) % 4 + 1], { Transparency = 0.2, CanCollide = false })
			end
		end
	end
	L.fitMesh(apoth, "Prop_Bookcase_02", CFrame.lookAt(V(108, fy, -59.6), V(108, fy, -45)), Vector3.new(5.6, 7.2, 2.2), "HerbRackW")
	L.fitMesh(apoth, "Prop_Bookcase_01", CFrame.lookAt(V(124, fy, -59.6), V(124, fy, -45)), Vector3.new(5.6, 7.2, 2.2), "HerbRackE")
	L.box(apoth, "Counter", CFrame.new(116, fy + 1.8, -54), Vector3.new(16, 3.6, 2.4), M.WoodPlanks, C.woodDark)
	L.shelfClutter(apoth, CFrame.new(112, fy + 3.6, -54), 6)
	local apScale = L.fitMesh(apoth, "Item_Scale_01", CFrame.new(121, fy + 3.6, -54), Vector3.new(1.7, 1.6, 0.8), "ApothScale")
	if apScale then
		apScale.CanCollide = false
	end
	L.rug(apoth, CFrame.new(116, fy, -48), Vector2.new(14, 6), H.seaGreen)
	local glow = L.box(apoth, "CarboyGlow", CFrame.new(116, fy + 4.6, -54), Vector3.new(1.6, 2, 1.6), M.Neon, Color3.fromRGB(120, 230, 160), { CanCollide = false, Transparency = 0.2 })
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(120, 230, 160)
	pl.Range = 26
	pl.Brightness = 1.2
	pl.Parent = glow
end
L.barricade(spawns, "Barricade_Apothecary", V(116, ROW, -38.5), V(0, 0, -1), 5, ZONE)

-- ===== Clock Square: x[52,96], z[-76,-38] =====
L.wall(street, V(52, ROW, -75.4), V(96, ROW, -75.4), { height = 12, mat = M.Cobblestone, color = H.stone, trimColor = H.cream }).Name = "SquareBackWall"
L.wall(street, V(52.6, ROW, -75), V(52.6, ROW, -62), { height = 12, mat = M.Cobblestone, color = H.stone, trimColor = H.cream }).Name = "SquareWallW"
L.wall(street, V(95.4, ROW, -75), V(95.4, ROW, -62), { height = 12, mat = M.Cobblestone, color = H.stone, trimColor = H.cream }).Name = "SquareWallE"
L.box(street, "SquarePaving", CFrame.new(74, ROW + 0.08, -57), Vector3.new(42, 0.16, 36), M.Slate, Color3.fromRGB(104, 104, 108))
local tower = L.model(Z, "ClockTower")
do
	local tx, tz = 74, -60
	L.box(tower, "Plinth", CFrame.new(tx, ROW + 1.5, tz), Vector3.new(17, 3, 17), M.Cobblestone, H.stoneDark)
	L.box(tower, "Shaft", CFrame.new(tx, ROW + 20, tz), Vector3.new(13, 34, 13), M.Cobblestone, H.stone)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		L.box(tower, "Quoin", CFrame.new(tx + c[1] * 6.5, ROW + 20, tz + c[2] * 6.5), Vector3.new(1.6, 34, 1.6), M.Concrete, H.cream)
	end
	L.box(tower, "StringCourse", CFrame.new(tx, ROW + 27, tz), Vector3.new(14.6, 0.8, 14.6), M.Concrete, H.cream)
	L.box(tower, "ClockStage", CFrame.new(tx, ROW + 41, tz), Vector3.new(14.5, 9, 14.5), M.Cobblestone, H.stone)
	L.box(tower, "ClockCornice", CFrame.new(tx, ROW + 46, tz), Vector3.new(17, 1, 17), M.Concrete, H.cream)
	for i = 0, 3 do
		local face = CFrame.new(tx, ROW + 41, tz) * CFrame.Angles(0, i * math.pi / 2, 0)
		L.cyl(tower, "ClockFace", face * CFrame.new(0, 0, -7.4) * CFrame.Angles(math.rad(90), 0, 0), 7.4, 0.4, M.Neon, Color3.fromRGB(236, 226, 190), { CanCollide = false })
		L.cyl(tower, "ClockRim", face * CFrame.new(0, 0, -7.3) * CFrame.Angles(math.rad(90), 0, 0), 8.2, 0.4, M.Metal, H.iron)
		L.box(tower, "HourHand", face * CFrame.new(0.9, 0.9, -7.7) * CFrame.Angles(0, 0, math.rad(-45)), Vector3.new(0.4, 2.6, 0.1), M.Metal, H.tar, { CanCollide = false })
		L.box(tower, "MinuteHand", face * CFrame.new(0, 1.6, -7.7), Vector3.new(0.3, 3.4, 0.1), M.Metal, H.tar, { CanCollide = false })
	end
	-- belfry: four corner posts, louvres, pyramid cap
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		L.box(tower, "BelfryPost", CFrame.new(tx + c[1] * 5.4, ROW + 50, tz + c[2] * 5.4), Vector3.new(2, 7, 2), M.Cobblestone, H.stone)
	end
	for i = 0, 3 do
		local face = CFrame.new(tx, ROW + 50, tz) * CFrame.Angles(0, i * math.pi / 2, 0)
		for k = 0, 3 do
			L.box(tower, "Louvre", face * CFrame.new(0, -2.4 + k * 1.6, -5.4) * CFrame.Angles(math.rad(35), 0, 0), Vector3.new(8.8, 0.25, 1.6), M.WoodPlanks, H.tar)
		end
	end
	L.cyl(tower, "Bell", CFrame.new(tx, ROW + 50, tz), 4.4, 4, M.Metal, H.brass)
	L.box(tower, "BelfryCornice", CFrame.new(tx, ROW + 54, tz), Vector3.new(15, 1, 15), M.Concrete, H.cream)
	for k = 0, 4 do
		local w = 13 - k * 2.6
		L.box(tower, "SpireTier", CFrame.new(tx, ROW + 55.5 + k * 2, tz), Vector3.new(w, 2, w), M.Slate, H.roofSlate)
	end
	L.cyl(tower, "Finial", CFrame.new(tx, ROW + 68, tz), 0.5, 6, M.Metal, H.brass)
	L.ball(tower, "FinialBall", V(tx, ROW + 71.4, tz), 1.4, M.Metal, H.brass)
	local towerLight = Instance.new("PointLight")
	towerLight.Color = Color3.fromRGB(236, 226, 190)
	towerLight.Range = 40
	towerLight.Brightness = 0.8
	towerLight.Parent = tower:FindFirstChild("ClockFace")
	-- door (sealed) and the fuse niche at the base
	L.box(tower, "TowerDoor", CFrame.new(tx, ROW + 6.6, tz + 6.6), Vector3.new(4.4, 7.4, 0.4), M.WoodPlanks, C.woodDark)
	L.box(tower, "TowerDoorArch", CFrame.new(tx, ROW + 10.7, tz + 6.7), Vector3.new(5.6, 0.8, 0.6), M.Concrete, H.cream)
	L.box(tower, "TowerSteps", CFrame.new(tx, ROW + 1.5, tz + 9.6), Vector3.new(7, 3, 2.4), M.Cobblestone, H.stoneDark)
	L.box(tower, "TowerStepLow", CFrame.new(tx, ROW + 0.75, tz + 11.6), Vector3.new(7, 1.5, 1.8), M.Cobblestone, H.stoneDark)
	L.box(tower, "FuseNiche", CFrame.new(tx + 6.4, ROW + 6, tz + 2), Vector3.new(0.6, 3, 2.4), M.Slate, H.tar)
	L.node(nodes, "LampFuse_2", CFrame.new(tx + 6.9, ROW + 5.6, tz + 2), Vector3.new(0.8, 1.6, 0.8), M.Neon, H.storm, "LampFuse", { Index = 2, ZoneId = ZONE })
end
L.perk(nodes, CFrame.lookAt(V(60, ROW, -72.6), V(60, ROW, -50)), "Ironhide", 2500, Color3.fromRGB(190, 50, 50), ZONE)
L.node(nodes, "MysteryBoxSpot_ClockSquare", CFrame.new(88, ROW + 1.3, -72.4), Vector3.new(6, 2.6, 3), M.WoodPlanks, C.woodDark, "MysteryBoxSpot", { ZoneId = ZONE })
for _, p in { { 58, -46, 90 }, { 90, -46, -90 }, { 66, -44, 0 }, { 82, -44, 0 } } do
	L.synty(props, "Prop_ParkBench", CFrame.new(p[1], ROW + 0.16, p[2]) * CFrame.Angles(0, math.rad(p[3]), 0))
end
for _, p in { { 56, -66 }, { 92, -66 }, { 56, -42 }, { 92, -42 } } do
	L.box(props, "Planter", CFrame.new(p[1], ROW + 1, p[2]), Vector3.new(4, 2, 4), M.Cobblestone, H.stoneDark)
	L.fitMesh(props, "Env_Grass_02", CFrame.new(p[1], ROW + 2, p[2]) * CFrame.Angles(0, p[1] * 0.7, 0), Vector3.new(3.8, 3, 3.8), "Shrub")
end
L.lantern(props, V(62, ROW, -56), true)
L.lantern(props, V(86, ROW, -56))

-- ===== Wren's Bakery (boarded; zombies break out): x[8,52], z[-62,-38] =====
local bakery = L.building(Z, {
	name = "WrensBakery",
	center = V(30, ROW, -50),
	size = Vector2.new(44, 24),
	height = 18,
	mat = M.Brick,
	color = Color3.fromRGB(150, 118, 82),
	trimColor = H.cream,
	floors = { 10 },
	S = {
		{ at = 22, w = 5, h = 8.5 },
		{ at = 10, w = 9, h = 5.5, sill = 2.5, glass = true, glassColor = C.lampWarm },
		{ at = 34, w = 9, h = 5.5, sill = 2.5, glass = true, glassColor = C.lampWarm },
		{ at = 10, w = 4, h = 4, sill = 12, glass = true },
		{ at = 34, w = 4, h = 4, sill = 12, glass = true },
	},
})
L.gable(bakery, "Roof", CFrame.new(30, ROW + 19, -50), Vector2.new(44, 24), 8)
L.chimney(bakery, V(46, ROW + 22, -54), 9, true)
L.board(bakery, south(30, ROW + 10.4, -37.7), "WREN'S BAKERY", 18)
L.hangSign(bakery, south(12, ROW + 11, -37.9), "BREAD")
do
	local fy = ROW + 0.4
	L.box(bakery, "BakeryCounter", CFrame.new(30, fy + 1.8, -52), Vector3.new(20, 3.6, 2.4), M.WoodPlanks, C.wood)
	L.shelfClutter(bakery, CFrame.new(30, fy + 3.6, -52), 14)
	for _, tx in { 18, 42 } do
		local tbl = L.synty(bakery, "Prop_ShopInterior_Table_01", CFrame.new(tx, fy, -55), { scale = 1.25 })
		local topY = L.surfaceY(tbl, tx, -55, fy + (if tbl then tbl.Size.Y else 3.555))
		L.box(bakery, "BreadTray", CFrame.new(tx, topY + 0.06, -55), Vector3.new(3.2, 0.12, 2.6), M.WoodPlanks, H.driftwood)
		for i, lp in { { -0.8, -0.5, 0.2 }, { 0.7, -0.45, -0.25 }, { 0, 0.55, 0.1 } } do
			local loaf = L.box(bakery, "TableLoaf", CFrame.new(tx + lp[1], topY + 0.34, -55 + lp[2]) * CFrame.Angles(0, lp[3], 0), Vector3.new(0.9, 0.44, 1.35), M.Sand, Color3.fromRGB(180, 128, 72), { CanCollide = false })
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = Enum.MeshType.Sphere
			sm.Parent = loaf
		end
	end
	for _, sx in { 13, 47 } do
		L.box(bakery, "FlourSack", CFrame.new(sx, fy + 1.1, -56) * CFrame.Angles(0, 0.4, 0), Vector3.new(2.2, 2.2, 1.8), M.Fabric, H.cream)
	end
	for _, x in { 17, 41 } do
		L.box(bakery, "BreadRack", CFrame.new(x, fy + 3, -44.9), Vector3.new(8, 6, 0.6), M.WoodPlanks, C.woodDark)
		for row = 0, 1 do
			L.box(bakery, "BreadShelf", CFrame.new(x, fy + 1.92 + row * 2.4, -43.9), Vector3.new(8, 0.16, 1.8), M.WoodPlanks, C.wood)
		end
		for i = -2, 2 do
			for row = 0, 1 do
				L.box(bakery, "Loaf", CFrame.new(x + i * 1.4, fy + 2.4 + row * 2.4, -43.8), Vector3.new(1.1, 0.8, 1.6), M.Sand, Color3.fromRGB(176, 128, 74), { CanCollide = false })
			end
		end
	end
	L.box(bakery, "Oven", CFrame.new(30, fy + 4, -59), Vector3.new(10, 8, 3), M.Brick, C.brickDark)
	-- Baker's wooden peel & iron hearth rake leaning cleanly beside the brick oven
	do
		local peel = L.model(bakery, "BakersPeel")
		local pcf = CFrame.new(25.8, fy, -56.4) * CFrame.Angles(math.rad(-12), 0.1, 0)
		peel.PrimaryPart = L.box(peel, "PeelBlade", pcf * CFrame.new(0, 0.85, 0), Vector3.new(1.5, 1.7, 0.12), M.WoodPlanks, C.wood)
		L.cyl(peel, "PeelHandle", pcf * CFrame.new(0, 3.9, 0), 0.16, 4.6, M.WoodPlanks, H.driftwood)
		L.cyl(bakery, "HearthRake", CFrame.new(34.2, fy + 2.6, -56.5) * CFrame.Angles(math.rad(-12), 0, 0), 0.12, 5.2, M.Metal, H.iron)
		L.box(bakery, "RakeHead", CFrame.new(34.2, fy + 0.18, -56.0), Vector3.new(0.8, 0.3, 0.16), M.Metal, H.iron)
	end
	local mouth = L.box(bakery, "OvenMouth", CFrame.new(30, fy + 3, -57.4), Vector3.new(4, 2, 0.2), M.Neon, Color3.fromRGB(255, 130, 60), { CanCollide = false })
	local ol = Instance.new("PointLight")
	ol.Color = Color3.fromRGB(255, 150, 80)
	ol.Range = 26
	ol.Brightness = 1.3
	ol.Parent = mouth
	L.hangLamp(bakery, V(30, ROW + 12, -48), 2, nil, 22)
end
L.barricade(spawns, "Barricade_Bakery", V(30, ROW, -38.5), V(0, 0, -1), 5, ZONE)

-- ===== Seamen's Mission (enterable): x[-50,8], z[-72,-38] =====
local mission = L.building(Z, {
	name = "SeamensMission",
	center = V(-21, ROW, -55),
	size = Vector2.new(58, 34),
	height = 17,
	mat = M.WoodPlanks,
	color = H.whitewash,
	trimColor = H.slateBlue,
	S = {
		{ at = 29, w = 7, h = 9.5 },
		{ at = 10, w = 7, h = 6, sill = 3, glass = true, glassColor = C.lampWarm },
		{ at = 48, w = 7, h = 6, sill = 3, glass = true, glassColor = C.lampWarm },
	},
	W = { { at = 17, w = 5, h = 8.5 }, { at = 28, w = 5, h = 5, sill = 4, glass = true } },
})
L.gable(mission, "Roof", CFrame.new(-21, ROW + 18, -55), Vector2.new(58, 34), 10, M.Slate, H.roofSlate)
L.board(mission, south(-21, ROW + 12.4, -37.7), "SEAMEN'S MISSION  &  REFUGE", 26, H.tar, H.whitewash)
-- little bell-cote over the door
L.box(mission, "BellCote", CFrame.new(-21, ROW + 30, -40), Vector3.new(5, 6, 3), M.WoodPlanks, H.whitewash)
L.cyl(mission, "MissionBell", CFrame.new(-21, ROW + 29.4, -39.4), 1.8, 1.8, M.Metal, H.brass)
L.box(mission, "BellCoteCap", CFrame.new(-21, ROW + 33.4, -40), Vector3.new(6.4, 0.8, 4.4), M.Slate, H.roofSlate)
L.wallLamp(mission, south(-27, ROW + 9, -37.9))
L.wallLamp(mission, south(-15, ROW + 9, -37.9))
do -- interior: soup kitchen, cots with chests & partitions, reading lounge, lectern, curtains
	local fy = ROW + 0.4
	for _, p in { { -38, -48 }, { -38, -60 }, { -24, -62 } } do
		L.tableSet(mission, CFrame.new(p[1], fy, p[2]))
	end
	for _, x in { -8, -1, 4.5 } do
		L.fitMesh(mission, "Prop_Bed_01", CFrame.lookAt(Vector3.new(x, fy, -66), Vector3.new(x, fy, -40)), Vector3.new(4, 6.5, 8), "Bunk")
		L.fitMesh(mission, "Prop_Chest_Wood_02", CFrame.new(x, fy, -60.5), Vector3.new(3.2, 1.6, 2), "CotChest")
	end
	L.box(mission, "ServingHatch", CFrame.new(-4, fy + 1.9, -46), Vector3.new(16, 3.8, 2.4), M.WoodPlanks, C.woodDark)
	L.cyl(mission, "SoupUrn", CFrame.new(-6, fy + 5.1, -46), 2.4, 2.6, M.Metal, H.brass)
	L.cyl(mission, "SoupUrnLid", CFrame.new(-6, fy + 6.5, -46), 2.1, 0.25, M.Metal, H.brass, { CanCollide = false })
	local kettle = L.fitMesh(mission, "Prop_Cauldron_01", CFrame.new(-10, fy + 3.8, -46), Vector3.new(2.4, 1.8, 2.4), "SoupKettle")
	if kettle then
		kettle.CanCollide = false
	end
	for i = 0, 3 do
		L.cyl(mission, "Bowl", CFrame.new(-1 + i * 1.3, fy + 4.0, -46.4), 0.9, 0.4, M.Metal, H.cream, { CanCollide = false })
		L.cyl(mission, "BowlStew", CFrame.new(-1 + i * 1.3, fy + 4.18, -46.4), 0.72, 0.06, M.SmoothPlastic, Color3.fromRGB(122, 74, 44), { CanCollide = false, CanQuery = false })
	end
	L.synty(mission, "Prop_ShopInterior_Shelf_01", CFrame.lookAt(V(5.6, fy, -55), V(-10, fy, -55)), { scale = 1.4 })
	L.fitMesh(mission, "Prop_Couch_01", CFrame.lookAt(V(-43.5, fy, -41.5), V(-34, fy, -50)), Vector3.new(5.2, 3.2, 3.2), "ReadingSettee")
	local rt = L.fitMesh(mission, "Prop_Table_Round_01", CFrame.new(-40, fy, -43.5), Vector3.new(3.2, 2.2, 3.2), "ReadingTable")
	local rtY = L.surfaceY(rt, -40, -43.5, fy + (if rt then rt.Size.Y else 2.15))
	local bibles = L.fitMesh(mission, "Item_BookPile_01", CFrame.new(-40, rtY, -43.5), Vector3.new(1.2, 0.6, 1.1), "Bibles")
	if bibles then
		bibles.CanCollide = false
	end
	L.fitMesh(mission, "Prop_Candle_Stand_01", CFrame.new(5.6, fy, -66), Vector3.new(2.0, 5.2, 2.0), "ChapelStand")
	L.cyl(mission, "Stove", CFrame.new(-44, fy + 2, -68), 3.4, 4, M.Metal, H.iron)
	L.cyl(mission, "StoveFlue", CFrame.new(-44, fy + 10, -68), 0.9, 12, M.Metal, H.iron)
	-- Detailed upright Piano with keyboard, pedals, music stand, candle sconces & stool
	do
		local pm = L.model(mission, "Piano")
		local pc = CFrame.new(-46.6, fy, -52)
		pm.PrimaryPart = L.box(pm, "PianoBody", pc * CFrame.new(0, 2.4, 0), Vector3.new(2.4, 4.8, 8.0), M.WoodPlanks, C.woodDark)
		L.box(pm, "PianoCornice", pc * CFrame.new(0.15, 4.9, 0), Vector3.new(2.8, 0.25, 8.4), M.WoodPlanks, C.woodDark)
		L.box(pm, "KeyBed", pc * CFrame.new(1.45, 2.75, 0), Vector3.new(1.2, 0.35, 7.6), M.WoodPlanks, C.woodDark)
		for _, sz in { -3.6, 3.6 } do
			L.box(pm, "Leg", pc * CFrame.new(1.85, 1.35, sz), Vector3.new(0.35, 2.7, 0.4), M.WoodPlanks, C.woodDark)
		end
		-- White keys + raised black sharps
		for k = 0, 23 do
			local kz = -3.45 + k * 0.30
			L.box(pm, "WhiteKey", pc * CFrame.new(1.65, 2.97, kz), Vector3.new(0.85, 0.1, 0.26), M.SmoothPlastic, H.cream, { CanCollide = false })
			if k % 7 ~= 2 and k % 7 ~= 6 and k < 23 then
				L.box(pm, "BlackKey", pc * CFrame.new(1.42, 3.04, kz + 0.15), Vector3.new(0.50, 0.12, 0.14), M.SmoothPlastic, H.tar, { CanCollide = false })
			end
		end
		-- Music stand + open sheet music + twin brass candle sconces + foot pedals
		L.box(pm, "MusicStand", pc * CFrame.new(1.25, 3.65, 0) * CFrame.Angles(0, 0, math.rad(14)), Vector3.new(0.1, 1.1, 2.8), M.WoodPlanks, C.wood, { CanCollide = false })
		L.box(pm, "SheetMusic", pc * CFrame.new(1.30, 3.70, 0) * CFrame.Angles(0, 0, math.rad(14)), Vector3.new(0.06, 0.9, 1.7), M.Fabric, H.cream, { CanCollide = false })
		for _, sz in { -2.4, 2.4 } do
			L.box(pm, "SconceArm", pc * CFrame.new(1.35, 3.8, sz), Vector3.new(0.45, 0.08, 0.08), M.Metal, H.brass, { CanCollide = false })
			L.cyl(pm, "SconceCandle", pc * CFrame.new(1.52, 4.02, sz), 0.14, 0.42, M.SmoothPlastic, H.cream, { CanCollide = false })
		end
		for _, pz in { -0.45, 0.45 } do
			L.box(pm, "Pedal", pc * CFrame.new(1.32, 0.16, pz) * CFrame.Angles(0, 0, math.rad(-10)), Vector3.new(0.45, 0.12, 0.18), M.Metal, H.brass, { CanCollide = false })
		end
		-- Piano stool
		local sc = pc * CFrame.new(3.2, 0, 0)
		L.cyl(pm, "StoolTop", sc * CFrame.new(0, 1.85, 0), 1.8, 0.32, M.Fabric, H.oxblood)
		L.cyl(pm, "StoolRim", sc * CFrame.new(0, 1.66, 0), 1.7, 0.16, M.WoodPlanks, C.woodDark)
		for _, a in { 45, 135, 225, 315 } do
			local r = math.rad(a)
			L.cyl(pm, "StoolLeg", sc * CFrame.new(math.cos(r) * 0.56, 0.82, math.sin(r) * 0.56), 0.18, 1.64, M.WoodPlanks, C.woodDark)
		end
	end
	L.rug(mission, CFrame.new(-30, fy, -54), Vector2.new(22, 12), Color3.fromRGB(110, 60, 52))
	L.fitMesh(mission, "Prop_Bookcase_03", CFrame.lookAt(Vector3.new(-44, fy, -42.6), Vector3.new(-44, fy, -60)), Vector3.new(5, 6, 3), "Bookcase")
	L.curtains(mission, CFrame.lookAt(V(-40, fy + 6, -39.2), V(-40, fy + 6, -55)), 7, 6, H.slateBlue)
	L.curtains(mission, CFrame.lookAt(V(-2, fy + 6, -39.2), V(-2, fy + 6, -55)), 7, 6, H.slateBlue)
	L.wallPicture(mission, CFrame.lookAt(V(-34, fy + 7, -70.6), V(-34, fy + 7, -50)), 4.6, 3.2, H.slateBlue)
	L.wallPicture(mission, CFrame.lookAt(V(-8, fy + 7, -70.6), V(-8, fy + 7, -50)), 4.6, 3.2, H.mustard)
	local nb = L.box(mission, "Noticeboard", CFrame.lookAt(V(-21, fy + 7, -70.6), V(-21, fy + 7, -40)), Vector3.new(12, 5, 0.2), M.WoodPlanks, C.woodDark)
	L.label(nb, Enum.NormalId.Front, "MISSING AT SEA\n— 41 SOULS —\nPRAY THE LAMP IS LIT", H.cream, Enum.Font.Antique)
	L.hangLamp(mission, V(-34, ROW + 17, -55), 4)
	L.hangLamp(mission, V(-8, ROW + 17, -55), 4)
	L.node(nodes, "LootChest_Mission", CFrame.new(5, fy + 1, -42), Vector3.new(2.6, 2, 4), M.WoodPlanks, H.oxblood, "LootChest", { ZoneId = ZONE })
end

-- ===== Cooper's Yard: x[-119,-50], z[-76,-38] (open yard, workshop shed) =====
L.wall(street, V(-119, ROW, -75.4), V(-50, ROW, -75.4), { height = 12, mat = M.Cobblestone, color = H.stoneDark, trimColor = H.stone }).Name = "YardBackWall"
L.wall(street, V(-119, ROW, -38), V(-50.6, ROW, -38), { height = 7, thickness = 0.8, mat = M.WoodPlanks, color = H.tar, trimColor = H.driftwood, noCornice = true, openings = { { at = 40, w = 16, h = 7 } } }).Name = "YardFence"
L.board(street, south(-79, ROW + 10.6, -37.6), "T. HOSKEN  COOPER", 14)
for _, x in { -88, -70 } do
	L.box(street, "YardGatePost", CFrame.new(x, ROW + 5.5, -38), Vector3.new(1.4, 11, 1.4), M.WoodPlanks, H.tar)
end
L.box(street, "YardGateBeam", CFrame.new(-79, ROW + 9.4, -38), Vector3.new(19, 0.8, 1), M.WoodPlanks, H.tar)
L.box(street, "YardDirt", CFrame.new(-84.5, ROW + 0.06, -57), Vector3.new(68, 0.12, 36), M.Ground, Color3.fromRGB(98, 90, 76))
local shed = L.building(Z, {
	name = "CooperWorkshop",
	center = V(-106, ROW, -60),
	size = Vector2.new(24, 28),
	height = 11,
	mat = M.WoodPlanks,
	color = H.driftwood,
	trimColor = H.tar,
	E = { { at = 14, w = 10, h = 8.5 } },
	S = { { at = 12, w = 6, h = 4, sill = 3, glass = true } },
})
L.gable(shed, "Roof", CFrame.new(-106, ROW + 12, -60) * CFrame.Angles(0, math.rad(90), 0), Vector2.new(28, 24), 6, M.WoodPlanks, H.tar)
do
	local fy = ROW + 0.4
	L.box(shed, "Workbench", CFrame.new(-114.6, fy + 1.6, -60), Vector3.new(3.4, 3.2, 18), M.WoodPlanks, C.wood)
	L.shelfClutter(shed, CFrame.new(-114.6, fy + 3.2, -56) * CFrame.Angles(0, math.rad(90), 0), 8)
	L.cyl(shed, "HalfBarrel", CFrame.new(-104, fy + 1.4, -66), 3.4, 2.8, M.WoodPlanks, C.wood)
	L.fitMesh(shed, "Prop_Forge_FirePit_01", CFrame.new(-100, fy, -66), Vector3.new(4.2, 2.0, 4.2), "CharringBrazier")
	L.fitMesh(shed, "Prop_Barrel_Large_01", CFrame.new(-108.5, fy, -69.5), Vector3.new(3.6, 4.0, 3.6), "CooperTun")
	L.fitMesh(shed, "Prop_WeaponRack_01", CFrame.lookAt(V(-116.4, fy, -55), V(-100, fy, -55)), Vector3.new(1.4, 4.2, 5.2), "HoopIronRack")
	for i = 0, 5 do
		L.box(shed, "Stave", CFrame.new(-112 + i * 0.5, fy + 3, -72.4) * CFrame.Angles(math.rad(-8), 0, 0), Vector3.new(0.4, 6, 0.3), M.WoodPlanks, C.wood)
	end
	L.cyl(shed, "Grindstone", CFrame.new(-101, fy + 2.2, -52) * CFrame.Angles(0, 0, math.rad(90)), 3, 0.7, M.Slate, H.stone)
	L.hangLamp(shed, V(-106, ROW + 11, -60), 2, nil, 22)
end
L.barrels(props, CFrame.new(-64, ROW + 0.12, -66), 9)
L.barrels(props, CFrame.new(-86, ROW + 0.12, -70), 6)
L.barrels(props, CFrame.new(-58, ROW + 0.12, -46), 3)
for i = 0, 4 do -- cask racks: barrels on their sides
	L.cyl(props, "RackedCask", CFrame.new(-76 + i * 3, ROW + 1.6, -48) * CFrame.Angles(math.rad(90), 0, 0), 2.8, 3.8, M.WoodPlanks, C.woodDark)
end
L.box(props, "CaskRack", CFrame.new(-70, ROW + 0.2, -48), Vector3.new(16, 0.4, 4.4), M.WoodPlanks, C.wood)
for i = 0, 3 do -- stacked timber
	L.box(props, "TimberStack", CFrame.new(-90, ROW + 0.5 + i * 0.9, -48 + (i % 2) * 0.4), Vector3.new(3, 0.8, 12), M.WoodPlanks, C.wood:Lerp(H.driftwood, i / 4))
end
L.lantern(props, V(-90, ROW, -42))
L.lantern(props, V(-56, ROW, -72), true)

-- ===== Beacon Road gate (to Beacon Head) at the west end =====
L.barrier(nodes, "Barrier_Row_to_BeaconHead", L.frameAlong(V(-126, ROW + 1.2, -20), V(0, 0, 1)), 20, 0, ZONE, "6", { signText = "LIGHTHOUSE KEY", requiredKey = "Key_Lighthouse", doorLabel = "Beacon Road Gate (To Lighthouse)" })
L.fingerPost(props, V(-112, ROW, -8), V(-200, ROW, -20), "BEACON HEAD")
L.fingerPost(props, V(-112, ROW, -33), V(100, ROW, -30), "LANTERN ROW")

-- ===== Street dressing =====
for _, x in { -100, -60, -20, 20, 60, 100, 140, 180 } do
	L.lantern(props, V(x, ROW + 0.4, -34.4), x == -20 or x == 100)
end
for _, x in { -106, -74, 30, 110, 170 } do
	L.lantern(props, V(x, ROW, 3))
end
-- festival bunting strung across the street between facing lamps and facades
local buntingColors = { H.oxblood, H.mustard, H.slateBlue, H.seaGreen, H.cream }
local function bunting(a: Vector3, b: Vector3)
	L.rope(props, a, b, 1.6, 0.14)
	local n = math.floor((b - a).Magnitude / 2.4)
	for i = 1, n - 1 do
		local t = i / n
		local sagY = 1.6 * math.min(1, 3 * math.min(t, 1 - t))
		local p = a:Lerp(b, t) - Vector3.new(0, sagY + 0.7, 0)
		L.box(props, "Pennant", CFrame.lookAt(p, p + (b - a).Unit) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(0.9, 0.9, 0.06), M.Fabric, buntingColors[i % #buntingColors + 1], { CanCollide = false })
	end
end
for _, x in { 0, 40, 104, 150 } do
	bunting(V(x, ROW + 10.5, -37.4), V(x + 6, ROW + 8.6, 5.6))
end
bunting(V(60, ROW + 12.4, -56), V(86, ROW + 12.4, -56))
-- market stalls down the middle of the Row
local stallColors = { H.oxblood, H.slateBlue, H.mustard, H.seaGreen }
for i, p in { { -30, -10, 0 }, { -6, -22, 180 }, { 24, -10, 0 }, { 50, -22, 180 }, { 104, -10, 0 }, { 128, -22, 180 }, { 160, -10, 0 } } do
	L.stall(props, CFrame.new(p[1], ROW, p[2]) * CFrame.Angles(0, math.rad(p[3]), 0), stallColors[i % 4 + 1], ({ Color3.fromRGB(176, 128, 74), Color3.fromRGB(150, 168, 176), Color3.fromRGB(150, 60, 50), Color3.fromRGB(100, 140, 80) })[i % 4 + 1])
end
L.crates(props, CFrame.new(10, ROW, 0) * CFrame.Angles(0, 0.2, 0), 5)
L.crates(props, CFrame.new(118, ROW, 2), 4)
L.crates(props, CFrame.new(-52, ROW, -30) * CFrame.Angles(0, 0.5, 0), 3)
L.crates(props, CFrame.new(188, ROW, -8), 6)
L.barrels(props, CFrame.new(64, ROW, 0), 4)
L.barrels(props, CFrame.new(-96, ROW, -4), 3)
L.barrels(props, CFrame.new(142, ROW, -27.5), 2)
L.wreck(props, "Veh_Car_Small", CFrame.new(76, ROW, -18) * CFrame.Angles(0, math.rad(100), 0), true)
L.wreck(props, "Veh_Car_Taxi", CFrame.new(-70, ROW, -14) * CFrame.Angles(0, math.rad(-20), 0), false)
L.synty(props, "Prop_ParkBench", CFrame.new(20, ROW, 3.4) * CFrame.Angles(0, math.rad(180), 0))
L.synty(props, "Prop_ParkBench", CFrame.new(150, ROW, 3.4) * CFrame.Angles(0, math.rad(180), 0))
-- back doors, bins and washing lines along the south side (rear of the Quay buildings)
for _, x in { -100, -84, 4, 30, 56, 104, 124, 160, 184 } do
	L.box(props, "BackDoor", CFrame.new(x, ROW + 4, 5.9), Vector3.new(4, 8, 0.3), M.WoodPlanks, C.woodDark)
	L.box(props, "BackDoorStep", CFrame.new(x, ROW + 0.25, 4.8), Vector3.new(5, 0.5, 2), M.Concrete, C.concreteDark)
end
for _, x in { -92, 12, 44, 114, 172 } do
	L.synty(props, "Prop_Trashbin_01", CFrame.new(x, ROW, 3.6) * CFrame.Angles(0, math.rad(180), 0))
	L.synty(props, "Prop_TrashBag_01", CFrame.new(x + 2.6, ROW, 3.8))
end
for _, x in { -96, 110, 166 } do
	L.wallLamp(props, north(x, ROW + 8.4, 5.8))
end
for _, seg in { { 100, 132 }, { 156, 190 } } do -- washing lines
	L.rope(props, V(seg[1], ROW + 8.6, 5), V(seg[2], ROW + 8.6, 5), 0.8, 0.12)
	for i = 1, 4 do
		local x = seg[1] + (seg[2] - seg[1]) * i / 5
		L.box(props, "Washing", CFrame.new(x, ROW + 6.6, 5), Vector3.new(2.6, 2.8, 0.08), M.Fabric, ({ H.cream, H.slateBlue, H.whitewash, H.oxblood })[i], { CanCollide = false })
	end
end
-- horse trough and pump by the Mission
L.box(props, "Trough", CFrame.new(-56, ROW + 1.1, -33), Vector3.new(3, 2.2, 8), M.Cobblestone, H.stoneDark)
L.box(props, "TroughWater", CFrame.new(-56, ROW + 2, -33), Vector3.new(2.2, 0.3, 7.2), M.Glass, Color3.fromRGB(50, 70, 80), { Transparency = 0.3, CanCollide = false })
L.cyl(props, "Pump", CFrame.new(-56, ROW + 3, -38.4), 0.8, 6, M.Metal, H.iron)
L.box(props, "PumpHandle", CFrame.new(-56, ROW + 5, -37.2) * CFrame.Angles(math.rad(30), 0, 0), Vector3.new(0.3, 0.3, 3), M.Metal, H.iron)

-- ===== Spawns =====
L.groundSpawn(spawns, "GroundSpawn_CoopersYard_W", V(-94, ROW + 0.1, -68), ZONE)
L.groundSpawn(spawns, "GroundSpawn_CoopersYard_E", V(-58, ROW + 0.1, -58), ZONE)
L.groundSpawn(spawns, "GroundSpawn_ClockSquare", V(74, ROW + 0.1, -71), ZONE)
L.groundSpawn(spawns, "GroundSpawn_Row_E", V(192, ROW, -18), ZONE)

print(`Zone4_LanternRow built: {#Z:GetDescendants()} instances`)
