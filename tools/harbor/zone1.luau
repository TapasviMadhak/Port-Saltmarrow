-- Zone 1: FERRY PIER (spawn). The ferry "Marigold" lies alongside a timber pier (deck Y=4) with the
-- Ferry Terminal waiting hall. A storm barrier at the pier head leads to the Quay (zone 2).
local Z = L.zone("Zone1_FerryPier")
local M, C, H = L.M, L.C, L.H
local ZONE = "1"
local Q = L.QUAY_Y
local props = L.folder(Z, "Props")
local nodes = L.folder(Z, "Interactables")
local spawns = L.folder(Z, "ZombieSpawns")
local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- ===== Pier: x[128,172], z[70,180] =====
L.pier(Z, "FerryPier", V(150, Q, 70), V(150, Q, 180), 44)

-- pier-head fence and gate (door to the Quay)
for _, seg in { { 128, 140.5 }, { 159.5, 172 } } do
	L.wall(Z, V(seg[1], Q, 80), V(seg[2], Q, 80), { height = 9, thickness = 0.8, mat = M.WoodPlanks, color = H.tar, trimColor = H.driftwood }).Name = "PierHeadFence"
end
L.barrier(nodes, "Barrier_FerryPier_to_Quay", CFrame.new(150, Q, 80), 19, 750, ZONE, "2", { signText = "$750 MAIN LOBBY", doorLabel = "Main Lobby Gate (The Quay)" })
for _, x in { 139.5, 160.5 } do
	L.box(Z, "GateMast", CFrame.new(x, Q + 8, 80), Vector3.new(1.2, 16, 1.2), M.WoodPlanks, H.tar)
end
L.box(Z, "GateBeam", CFrame.new(150, Q + 15.6, 80), Vector3.new(23, 1, 1), M.WoodPlanks, H.tar)
L.board(Z, CFrame.lookAt(V(150, Q + 17.6, 80.3), V(150, Q + 17.6, 120)), "PORT SALTMARROW FERRY", 20)
L.board(Z, CFrame.lookAt(V(150, Q + 17.6, 79.7), V(150, Q + 17.6, 40)), "TO THE FERRY", 14)

-- ===== Ferry Terminal: x[128,156], z[110,160] =====
local hall = L.building(Z, {
	name = "FerryTerminal",
	center = V(142, Q, 135),
	size = Vector2.new(28, 50),
	height = 14,
	mat = M.WoodPlanks,
	color = H.slateBlue,
	trimColor = H.cream,
	floorMat = M.WoodPlanks,
	floorColor = H.deck,
	E = {
		{ at = 12, w = 6, h = 9 },
		{ at = 38, w = 6, h = 9 },
		{ at = 25, w = 9, h = 5, sill = 3, glass = true },
	},
	N = { { at = 14, w = 6, h = 9 } },
	S = { { at = 14, w = 8, h = 5, sill = 3, glass = true } },
	W = { { at = 10, w = 6, h = 5, sill = 3, glass = true }, { at = 25, w = 6, h = 5, sill = 3, glass = true }, { at = 40, w = 6, h = 5, sill = 3, glass = true } },
})
L.gable(hall, "Roof", CFrame.new(142, Q + 15, 135) * CFrame.Angles(0, math.rad(90), 0), Vector2.new(50, 28), 7)
L.board(hall, CFrame.lookAt(V(156.3, Q + 11.6, 135), V(170, Q + 11.6, 135)), "FERRY TERMINAL", 18)
L.board(hall, CFrame.lookAt(V(142, Q + 11.6, 109.7), V(142, Q + 11.6, 90)), "TICKETS & WAITING ROOM", 18)
L.wallLamp(hall, CFrame.lookAt(V(156.2, Q + 9.6, 117), V(170, Q + 9.6, 117)))
L.wallLamp(hall, CFrame.lookAt(V(156.2, Q + 9.6, 153), V(170, Q + 9.6, 153)))
L.wallLamp(hall, CFrame.lookAt(V(147.5, Q + 9.6, 109.8), V(147.5, Q + 9.6, 90)))
-- interior: panelled ticket booth, waiting benches, stove with hearth, luggage shelves, curtains & posters
local fy = Q + 0.4
local booth = L.model(hall, "TicketBooth")
L.box(booth, "BoothCounter", CFrame.new(134, fy + 1.9, 152), Vector3.new(9, 3.8, 1.2), M.WoodPlanks, C.woodDark)
L.box(booth, "BoothTop", CFrame.new(134, fy + 3.9, 152), Vector3.new(9.6, 0.3, 2), M.WoodPlanks, C.wood)
L.box(booth, "BoothGlass", CFrame.new(134, fy + 6.6, 152), Vector3.new(9, 5, 0.15), M.Glass, C.glass, { Transparency = 0.55, CanCollide = false })
for _, bx in { 130.6, 132.8, 135.2, 137.4 } do
	L.cyl(booth, "BoothBar", CFrame.new(bx, fy + 6.5, 151.95), 0.12, 4.8, M.Metal, H.brass, { CanCollide = false })
end
L.box(booth, "BoothSide", CFrame.new(138.6, fy + 4.6, 155.5), Vector3.new(0.5, 9.2, 7), M.WoodPlanks, C.woodDark)
L.box(booth, "BoothShelf", CFrame.new(134, fy + 3, 158.2), Vector3.new(8, 6, 1.2), M.WoodPlanks, C.woodDark)
L.shelfClutter(booth, CFrame.new(134, fy + 6.0, 158.2), 6.5)
L.fitMesh(booth, "Prop_ShopInterior_Chair_01", CFrame.lookAt(V(133.5, fy, 154.6), V(133.5, fy, 150)), Vector3.new(2, 3.4, 2), "ClerkChair")
L.fitMesh(booth, "Item_BookPile_01", CFrame.new(135.8, fy + 4.05, 152), Vector3.new(1.3, 0.7, 1.2), "BoothLedger")
L.fitMesh(booth, "Item_Inkwell_01", CFrame.new(136.9, fy + 4.05, 151.9), Vector3.new(0.6, 0.9, 0.8), "Inkwell")
do
	local tm = L.model(booth, "TicketMachine")
	tm.PrimaryPart = L.box(tm, "Body", CFrame.new(131.5, fy + 4.55, 152.3), Vector3.new(1.5, 1.0, 1.1), M.Metal, H.brass)
	L.box(tm, "Plinth", CFrame.new(131.5, fy + 4.11, 152.3), Vector3.new(1.7, 0.12, 1.3), M.Metal, H.iron)
	L.cyl(tm, "Drum", CFrame.new(131.5, fy + 5.25, 152.3) * CFrame.Angles(0, 0, math.rad(90)), 0.7, 1.1, M.Metal, H.brass)
	L.box(tm, "Crank", CFrame.new(132.35, fy + 5.1, 152.3), Vector3.new(0.14, 0.55, 0.14), M.Metal, H.iron)
	L.box(tm, "TicketSlip", CFrame.new(131.5, fy + 4.65, 151.68), Vector3.new(0.55, 0.25, 0.12), M.Fabric, H.cream, { CanCollide = false })
end
local timetable = L.board(hall, CFrame.lookAt(V(129.3, fy + 8, 132), V(140, fy + 8, 132)), "DEPARTURES  —  ALL SAILINGS CANCELLED", 16, Color3.fromRGB(226, 208, 150))
timetable.Name = "Timetable"
for _, wz in { 120, 135, 150 } do
	L.curtains(hall, CFrame.lookAt(V(129.1, fy + 5.5, wz), V(145, fy + 5.5, wz)), 6, 5, H.slateBlue)
end
L.curtains(hall, CFrame.lookAt(V(142, fy + 5.5, 158.8), V(142, fy + 5.5, 140)), 8, 5, H.slateBlue)
L.wallPicture(hall, CFrame.lookAt(V(154.7, fy + 7.5, 135), V(140, fy + 7.5, 135)), 4.6, 3.4, H.slateBlue)
L.wallPicture(hall, CFrame.lookAt(V(129.3, fy + 7.5, 149), V(145, fy + 7.5, 149)), 3.6, 2.8, H.mustard)
L.rug(hall, CFrame.new(136.5, fy, 127), Vector2.new(12, 18), H.slateBlue)
for _, z in { 117, 124, 131, 138 } do
	L.box(hall, "WaitingBench", CFrame.new(136, fy + 1.5, z), Vector3.new(9, 0.4, 1.6), M.WoodPlanks, C.wood)
	L.box(hall, "WaitingBenchBack", CFrame.new(136, fy + 2.9, z + 0.7), Vector3.new(9, 2.4, 0.3), M.WoodPlanks, C.wood)
	for _, x in { 131.8, 140.2 } do
		L.box(hall, "BenchEnd", CFrame.new(x, fy + 1.6, z + 0.2), Vector3.new(0.4, 3.2, 2), M.Metal, H.iron)
	end
end
-- pot-belly stove with brick hearth plate, coal bucket, and flue
L.box(hall, "StoveHearth", CFrame.new(150, fy + 0.12, 144), Vector3.new(5.2, 0.24, 5.2), M.Slate, H.stoneDark)
L.cyl(hall, "Stove", CFrame.new(150, fy + 1.9, 144), 3, 3.6, M.Metal, H.iron)
L.cyl(hall, "StoveFlue", CFrame.new(150, fy + 8.4, 144), 0.8, 10, M.Metal, H.iron)
L.cyl(hall, "CoalBucket", CFrame.new(148.5, fy + 0.9, 146.4), 1.4, 1.4, M.Metal, H.tar)
local ember = L.box(hall, "StoveDoor", CFrame.new(148.45, fy + 1.7, 144), Vector3.new(0.1, 1, 1.2), M.Neon, Color3.fromRGB(255, 130, 60), { CanCollide = false })
local emberLight = Instance.new("PointLight")
emberLight.Color = Color3.fromRGB(255, 140, 70)
emberLight.Range = 14
emberLight.Brightness = 1.2
emberLight.Parent = ember
-- baggage rack & abandoned luggage
L.synty(hall, "Prop_ShopInterior_Shelf_01", CFrame.lookAt(V(153.2, fy, 117), V(135, fy, 117)), { scale = 1.3 })
L.fitMesh(hall, "Prop_PotPlant_02", CFrame.new(131.4, fy, 113), Vector3.new(2.2, 4.4, 2.2), "LobbyPlant")
for i, p in { { 146, 118, 0.3 }, { 148.5, 119.5, -0.5 }, { 147, 121.5, 1.1 }, { 151, 131, 0.2 }, { 133, 142, 0.7 }, { 152, 151, -0.3 } } do
	local scf = CFrame.new(p[1], fy, p[2]) * CFrame.Angles(0, p[3], 0)
	local col = ({ H.oxblood, H.mustard, H.seaGreen })[i % 3 + 1]
	local sc = L.model(hall, "Suitcase")
	sc.PrimaryPart = L.box(sc, "CaseBody", scf * CFrame.new(0, 0.9, 0), Vector3.new(2.6, 1.8, 0.92), M.Fabric, col)
	for _, sx in { -0.78, 0.78 } do
		L.box(sc, "LeatherStrap", scf * CFrame.new(sx, 0.9, 0), Vector3.new(0.2, 1.86, 0.98), M.Fabric, H.tar)
		L.box(sc, "BrassBuckle", scf * CFrame.new(sx, 1.0, -0.50), Vector3.new(0.24, 0.22, 0.06), M.Metal, H.brass, { CanCollide = false })
	end
	for _, cx in { -1.24, 1.24 } do
		for _, cy in { 0.10, 1.70 } do
			L.box(sc, "CornerCap", scf * CFrame.new(cx, cy, 0), Vector3.new(0.2, 0.24, 0.98), M.Metal, H.brass, { CanCollide = false })
		end
	end
	L.box(sc, "HandleMountL", scf * CFrame.new(-0.34, 1.85, 0), Vector3.new(0.14, 0.14, 0.22), M.Metal, H.brass, { CanCollide = false })
	L.box(sc, "HandleMountR", scf * CFrame.new(0.34, 1.85, 0), Vector3.new(0.14, 0.14, 0.22), M.Metal, H.brass, { CanCollide = false })
	L.box(sc, "SuitcaseHandle", scf * CFrame.new(0, 1.98, 0), Vector3.new(0.84, 0.16, 0.18), M.Fabric, H.tar, { CanCollide = false })
	L.box(sc, "LuggageTag", scf * CFrame.new(0.28, 1.56, -0.49) * CFrame.Angles(0, 0, -0.22), Vector3.new(0.36, 0.22, 0.04), M.Fabric, H.cream, { CanCollide = false })
end
L.box(hall, "LuggageTrolley", CFrame.new(151, fy + 0.8, 126), Vector3.new(3.4, 0.3, 5), M.Metal, H.iron)
for _, wx in { -1.4, 1.4 } do
	for _, wz in { -2.0, 2.0 } do
		L.cyl(hall, "TrolleyWheel", CFrame.new(151 + wx, fy + 0.32, 126 + wz) * CFrame.Angles(0, 0, math.rad(90)), 0.64, 0.25, M.Metal, H.tar)
	end
end
for _, hx in { -1.5, 1.5 } do
	L.box(hall, "TrolleyPost", CFrame.new(151 + hx, fy + 2.3, 128.4), Vector3.new(0.18, 3.0, 0.18), M.Metal, H.brass)
end
L.cyl(hall, "TrolleyPushBar", CFrame.new(151, fy + 3.8, 128.4) * CFrame.Angles(0, 0, math.rad(90)), 0.2, 3.2, M.Metal, H.brass)
L.crate(hall, CFrame.new(151, fy + 0.95, 125), 2.2)
L.crate(hall, CFrame.new(151, fy + 0.95, 127.4) * CFrame.Angles(0, 0.3, 0), 2)
L.hangLamp(hall, V(142, Q + 14, 122), 3)
L.hangLamp(hall, V(142, Q + 14, 146), 3)
-- clock above the north door
L.cyl(hall, "HallClock", CFrame.new(142, fy + 11, 111.2) * CFrame.Angles(math.rad(90), 0, 0), 3, 0.4, M.Metal, H.cream)
L.box(hall, "ClockHand", CFrame.new(142, fy + 11.5, 111.45), Vector3.new(0.15, 1.2, 0.1), M.Metal, H.tar)

L.wallBuy(nodes, CFrame.lookAt(V(129.55, fy + 5.6, 143), V(140, fy + 5.6, 143)), "Pistol", 500, ZONE)
L.perk(nodes, CFrame.lookAt(V(142, fy, 157), V(142, fy, 140)), "SecondWind", 1500, Color3.fromRGB(80, 150, 220), ZONE)

-- ===== The ferry MARIGOLD: curved hull x[176,214], z[96,186], main deck Y=7 =====
local ferry = L.model(Z, "Ferry_Marigold")
local DK = 7
local fc = CFrame.lookAt(V(195, 0, 141), V(195, 0, 0)) -- LookVector north = bow (-Z)
local hullH = 11
local draft = hullH - (DK - 0.4)
local FP = function(x: number, y: number, z: number): Vector3
	return (fc * CFrame.new(x, y, z)).Position
end

-- 11 hull stations across 90 studs (stem -45 -> stern +45), full R=19 across gangway midbody
local fStations = {}
do
	local ts = { 0, 0.04, 0.10, 0.18, 0.28, 0.45, 0.65, 0.80, 0.89, 0.96, 1.0 }
	local R = 19
	for _, t in ts do
		local w: number
		if t < 0.28 then
			local u = t / 0.28
			w = R * (0.04 + 0.96 * (math.sin(u * math.pi / 2) ^ 0.72))
		elseif t <= 0.80 then
			w = R
		else
			local v = (t - 0.80) / 0.20
			w = R * (0.58 + 0.42 * math.cos(v * math.pi / 2))
		end
		local sheer = if t < 0.30 then 1.6 * ((0.30 - t) / 0.30) ^ 1.4 elseif t > 0.82 then 0.55 * ((t - 0.82) / 0.18) else 0
		local flare = if t < 0.30 then (1 - t / 0.30) * 1.1 + 0.2 else 0.15
		table.insert(fStations, { t = t, z = -45 + t * 90, w = w, sheer = sheer, flare = flare })
	end
end

-- Solid hull + walkable deck slabs across every station
for i = 1, #fStations - 1 do
	local a, b = fStations[i], fStations[i + 1]
	L.hullSlice(ferry, "Hull", fc, DK - 0.4 - hullH / 2, hullH, a.z, a.w * 0.97, b.z, b.w * 0.97, M.Metal, H.tar)
	L.hullSlice(ferry, "HullBand", fc, DK - 1.4, 1.6, a.z, a.w * 0.99 + 0.08, b.z, b.w * 0.99 + 0.08, M.Metal, H.whitewash)
	L.hullSlice(ferry, "BootStripe", fc, 0.4, 0.8, a.z, a.w * 0.99 + 0.1, b.z, b.w * 0.99 + 0.1, M.Metal, H.oxblood)
	L.hullSlice(ferry, "Deck", fc, DK - 0.2, 0.4, a.z, a.w - 0.2, b.z, b.w - 0.2, M.WoodPlanks, H.deck)
end
-- Rounded cruiser stern counter closing aft of z=+34
local fStern = fStations[#fStations]
L.cyl(ferry, "HullStern", fc * CFrame.new(0, DK - 0.4 - hullH / 2, 34), fStern.w * 2, hullH, M.Metal, H.tar)
L.cyl(ferry, "DeckStern", fc * CFrame.new(0, DK - 0.2, 34), fStern.w * 2 - 0.4, 0.4, M.WoodPlanks, H.deck)
L.cyl(ferry, "SternBand", fc * CFrame.new(0, DK - 1.4, 34), fStern.w * 2 + 0.16, 1.6, M.Metal, H.whitewash)

-- Flared curved bow bulwark plates, continuous steel rubbing belting & raked stem post
for _, s in { -1, 1 } do
	for i = 1, #fStations - 1 do
		local a, b = fStations[i], fStations[i + 1]
		local wa = a.w + a.flare * 0.5
		local wb = b.w + b.flare * 0.5
		local za, zb = a.z, b.z
		local pA = FP(s * wa, DK - 1.1 + a.sheer * 0.4, za)
		local pB = FP(s * wb, DK - 1.1 + b.sheer * 0.4, zb)
		L.rod(ferry, "HullBelting", pA, pB, 0.55, M.Metal, H.iron)
		if a.t < 0.28 then
			local ya = DK + 0.6 + a.sheer * 0.6
			local yb = DK + 0.6 + b.sheer * 0.6
			local ba = FP(s * (wa - 0.15), ya, za)
			local bb = FP(s * (wb - 0.15), yb, zb)
			L.box(ferry, "BowBulwark", CFrame.lookAt((ba + bb) / 2, bb) * CFrame.Angles(0, 0, s * math.rad(-12)), Vector3.new(0.45, 2.2, (bb - ba).Magnitude + 0.2), M.Metal, H.tar)
		end
	end
	-- Hull portholes & anchor hawsepipes
	for _, pz in { 118, 128, 140, 152, 164, 174 } do
		local sideX = if s < 0 then 176.0 else 214.0
		L.cyl(ferry, "HullPortholeRim", CFrame.new(sideX, DK - 2.6, pz) * CFrame.Angles(0, 0, math.rad(90)), 1.5, 0.25, M.Metal, H.brass, { CanCollide = false })
		L.cyl(ferry, "HullPortholeGlass", CFrame.new(sideX + s * 0.06, DK - 2.6, pz) * CFrame.Angles(0, 0, math.rad(90)), 1.05, 0.2, M.Glass, C.glass, { Transparency = 0.35, CanCollide = false })
	end
	L.cyl(ferry, "Hawsepipe", fc * CFrame.new(s * 6.5, DK - 1.8, -37) * CFrame.Angles(0, 0, math.rad(90)), 1.4, 0.8, M.Metal, H.iron)
end
L.rod(ferry, "StemLower", FP(0, -draft + 1, -42.5), FP(0, 2.0, -44.4), 0.9, M.Metal, H.tar)
L.rod(ferry, "StemUpper", FP(0, 2.0, -44.4), FP(0, DK + 2.4, -45.6), 0.8, M.Metal, H.tar)

-- Deck rails following the curved bow & rounded stern counter (keeping gangway gap z[125.4,134.6])
L.railing(ferry, V(176.6, DK, 116), V(176.6, DK, 125.4), "iron", 3.6)
L.railing(ferry, V(176.6, DK, 134.6), V(176.6, DK, 173), "iron", 3.6)
L.railing(ferry, V(213.4, DK, 116), V(213.4, DK, 173), "iron", 3.6)
for i = 1, 4 do
	local a, b = fStations[i], fStations[i + 1]
	for _, s in { -1, 1 } do
		local p1 = FP(s * (a.w - 0.5), DK + a.sheer * 0.4, a.z)
		local p2 = FP(s * (b.w - 0.5), DK + b.sheer * 0.4, b.z)
		L.railing(ferry, p1, p2, "iron", 3.6)
	end
end
for i = 8, #fStations - 1 do
	local a, b = fStations[i], fStations[i + 1]
	for _, s in { -1, 1 } do
		local p1 = FP(s * (a.w - 0.5), DK, a.z)
		local p2 = FP(s * (b.w - 0.5), DK, b.z)
		L.railing(ferry, p1, p2, "iron", 3.6)
	end
end
L.railing(ferry, FP(-fStern.w + 0.5, DK, 44.5), FP(fStern.w - 0.5, DK, 44.5), "iron", 3.6)
-- Invisible overboard containment guards around ferry deck, curved bow, and curved stern
L.box(ferry, "FerrySideGuard", CFrame.new(176.4, DK + 4.5, 110.75), Vector3.new(0.8, 10, 29.5), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanQuery = false })
L.box(ferry, "FerrySideGuard", CFrame.new(176.4, DK + 4.5, 159.25), Vector3.new(0.8, 10, 49.5), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanQuery = false })
L.box(ferry, "FerrySideGuard", CFrame.new(213.6, DK + 4.5, 140), Vector3.new(0.8, 10, 88), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanQuery = false })
local function addRimGuard(p1: Vector3, p2: Vector3)
	local flat1 = Vector3.new(p1.X, math.min(p1.Y, p2.Y), p1.Z)
	local flat2 = Vector3.new(p2.X, flat1.Y, p2.Z)
	local len = (flat2 - flat1).Magnitude
	if len < 0.2 then
		return
	end
	local rcf = L.frameAlong(flat1, flat2 - flat1)
	L.box(ferry, "FerryRimGuard", rcf * CFrame.new(len / 2, 3.6, 0), Vector3.new(len + 0.6, 8, 0.8), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanQuery = false })
end
for i = 1, 4 do
	local a, b = fStations[i], fStations[i + 1]
	for _, s in { -1, 1 } do
		addRimGuard(FP(s * (a.w - 0.5), DK + a.sheer * 0.4, a.z), FP(s * (b.w - 0.5), DK + b.sheer * 0.4, b.z))
	end
end
addRimGuard(FP(-(fStations[1].w - 0.5), DK, fStations[1].z), FP(fStations[1].w - 0.5, DK, fStations[1].z))
for i = 8, #fStations - 1 do
	local a, b = fStations[i], fStations[i + 1]
	for _, s in { -1, 1 } do
		addRimGuard(FP(s * (a.w - 0.5), DK, a.z), FP(s * (b.w - 0.5), DK, b.z))
	end
end
addRimGuard(FP(-fStern.w + 0.5, DK, 44.5), FP(fStern.w - 0.5, DK, 44.5))
L.board(ferry, CFrame.lookAt(V(175.8, 4.4, 166), V(150, 4.4, 166)), "MARIGOLD", 12, H.whitewash, H.tar)

-- passenger saloon x[184,206], z[136,170]
local saloon = L.building(ferry, {
	name = "Saloon",
	center = V(195, DK, 153),
	size = Vector2.new(22, 34),
	height = 10,
	mat = M.Metal,
	color = H.whitewash,
	trimColor = H.slateBlue,
	floorMat = M.WoodPlanks,
	floorColor = C.wood,
	roofMat = M.Metal,
	roofColor = H.whitewash,
	pillarMat = M.Metal,
	pillarColor = H.whitewash,
	N = { { at = 11, w = 5, h = 8 } },
	S = { { at = 11, w = 5, h = 8 } },
	E = { { at = 8, w = 6, h = 3.5, sill = 3.5, glass = true }, { at = 17, w = 6, h = 3.5, sill = 3.5, glass = true }, { at = 26, w = 6, h = 3.5, sill = 3.5, glass = true } },
	W = { { at = 8, w = 6, h = 3.5, sill = 3.5, glass = true }, { at = 17, w = 6, h = 3.5, sill = 3.5, glass = true }, { at = 26, w = 6, h = 3.5, sill = 3.5, glass = true } },
})
for _, z in { 143, 151, 159 } do
	for _, x in { 189.2, 200.8 } do
		L.box(saloon, "SaloonSeat", CFrame.new(x, DK + 1.7, z), Vector3.new(6.8, 0.5, 1.8), M.Fabric, H.oxblood)
		L.box(saloon, "SaloonSeatBack", CFrame.new(x, DK + 3, z + 0.8), Vector3.new(6.8, 2.4, 0.4), M.Fabric, H.oxblood)
		L.box(saloon, "SaloonTable", CFrame.new(x, DK + 2.4, z - 2.3), Vector3.new(4.2, 0.3, 2), M.WoodPlanks, C.wood)
		L.cyl(saloon, "SaloonTablePedestal", CFrame.new(x, DK + 1.3, z - 2.3), 0.45, 2, M.Metal, H.iron)
		local lamp = L.fitMesh(saloon, "Prop_Candle_01", CFrame.new(x, DK + 2.55, z - 2.3), Vector3.new(0.5, 0.7, 0.5), "TableLamp")
		if lamp then
			lamp.CanCollide = false
		end
		L.tankard(saloon, CFrame.new(x + 1.15, DK + 2.55, z - 2.15) * CFrame.Angles(0, 0.6, 0))
		L.plate(saloon, CFrame.new(x - 1.1, DK + 2.55, z - 2.35))
	end
end
L.synty(saloon, "Prop_ShopInterior_Cafe_01", CFrame.lookAt(V(199.5, DK + 0.4, 166.5), V(184, DK + 0.4, 166.5)), { scale = 0.65 })
L.wallPicture(saloon, CFrame.lookAt(V(189.2, DK + 6.2, 137.4), V(189.2, DK + 6.2, 155)), 4, 2.6, H.slateBlue)
L.wallPicture(saloon, CFrame.lookAt(V(200.8, DK + 6.2, 137.4), V(200.8, DK + 6.2, 155)), 4, 2.6, H.mustard)
L.rug(saloon, CFrame.new(195, DK + 0.4, 153), Vector2.new(4.2, 24), H.oxblood)
L.hangLamp(saloon, V(195, DK + 10, 146), 1.2, nil, 20)
L.hangLamp(saloon, V(195, DK + 10, 160), 1.2, nil, 20)

-- boat deck (saloon roof, Y=18): detailed facetted bridge pilothouse, bridge wings, funnel, cowls, lifeboats
local RD = DK + 11
L.box(ferry, "WheelhouseCoaming", CFrame.new(195, RD + 0.7, 142), Vector3.new(13.6, 1.4, 9.2), M.Metal, H.slateBlue)
L.box(ferry, "WheelhouseBack", CFrame.new(195, RD + 3.6, 146.2), Vector3.new(13.4, 6.8, 0.6), M.Metal, H.whitewash)
for _, s in { -1, 1 } do
	L.box(ferry, "WheelhouseSide", CFrame.new(195 + s * 6.4, RD + 3.6, 142.3), Vector3.new(0.6, 6.8, 8.2), M.Metal, H.whitewash)
	L.box(ferry, "BridgeWingFloor", CFrame.new(195 + s * 9.2, RD + 0.3, 141.5), Vector3.new(4.4, 0.5, 4.6), M.WoodPlanks, H.deck)
	L.railing(ferry, V(195 + s * 7.0, RD + 0.5, 139.2), V(195 + s * 11.4, RD + 0.5, 139.2), "iron", 3.2)
	L.railing(ferry, V(195 + s * 11.4, RD + 0.5, 139.2), V(195 + s * 11.4, RD + 0.5, 143.8), "iron", 3.2)
	local navCol = if s < 0 then Color3.fromRGB(220, 60, 50) else Color3.fromRGB(60, 210, 110)
	L.box(ferry, "BridgeNavBox", CFrame.new(195 + s * 11.5, RD + 4.0, 140), Vector3.new(0.6, 0.9, 1.2), M.Metal, H.iron)
	L.box(ferry, "BridgeNavLens", CFrame.new(195 + s * 11.55, RD + 4.0, 139.4), Vector3.new(0.4, 0.5, 0.4), M.Neon, navCol, { CanCollide = false })
end
local fBridge = CFrame.new(195, RD + 3.6, 137.8) * CFrame.Angles(math.rad(10), 0, 0)
L.box(ferry, "WheelhouseFrontLow", fBridge * CFrame.new(0, -1.7, 0), Vector3.new(13.4, 3.6, 0.5), M.Metal, H.whitewash)
L.box(ferry, "WheelhouseFrontTop", fBridge * CFrame.new(0, 2.7, 0), Vector3.new(13.4, 1.6, 0.5), M.Metal, H.whitewash)
L.box(ferry, "WheelhouseGlass", fBridge * CFrame.new(0, 0.9, 0), Vector3.new(12.2, 2.0, 0.16), M.Glass, C.lampWarm, { Transparency = 0.25, CanCollide = false })
for _, mx in { -4, -1.35, 1.35, 4 } do
	L.box(ferry, "BridgeMullion", fBridge * CFrame.new(mx, 0.9, -0.02), Vector3.new(0.24, 2.2, 0.36), M.WoodPlanks, H.driftwood, { CanCollide = false })
end
L.box(ferry, "WheelhouseVisor", CFrame.new(195, RD + 6.7, 136.6) * CFrame.Angles(math.rad(12), 0, 0), Vector3.new(14.8, 0.25, 2.0), M.Metal, H.slateBlue)
L.box(ferry, "WheelhouseRoof", CFrame.new(195, RD + 7.2, 142), Vector3.new(15.2, 0.5, 10.6), M.Metal, H.slateBlue)
-- Bridge interior helm, binnacle, roof searchlight & horn
L.fitMesh(ferry, "Veh_Steering_Wheel_01", CFrame.new(195, RD + 4.2, 139.5) * CFrame.Angles(math.rad(-20), 0, 0), Vector3.new(2.2, 2.2, 2.2), "BridgeHelm")
L.cyl(ferry, "BinnacleStand", CFrame.new(195, RD + 2.2, 139.2), 1.0, 3.2, M.Metal, H.brass, { CanCollide = false })
L.cyl(ferry, "Telegraph", CFrame.new(197.4, RD + 2.4, 139.4), 0.7, 3.4, M.Metal, H.brass, { CanCollide = false })
L.cyl(ferry, "BridgeSearchlight", CFrame.new(191, RD + 8.4, 138.2) * CFrame.Angles(math.rad(90), 0, 0), 1.2, 1.6, M.Metal, H.brass)
L.cyl(ferry, "BridgeHorn", CFrame.new(199, RD + 8.0, 138.8) * CFrame.Angles(math.rad(90), 0, 0), 0.55, 2.4, M.Metal, H.brass)
local bridgeGlow = Instance.new("PointLight")
bridgeGlow.Color = C.lampWarm
bridgeGlow.Range = 26
bridgeGlow.Brightness = 1.1
bridgeGlow.Parent = ferry.WheelhouseGlass
local funnel = L.cyl(ferry, "Funnel", CFrame.new(195, RD + 7, 158) * CFrame.Angles(math.rad(6), 0, 0), 7, 14, M.Metal, H.oxblood)
L.cyl(ferry, "FunnelBand", CFrame.new(195, RD + 12.4, 158.6) * CFrame.Angles(math.rad(6), 0, 0), 7.2, 3, M.Metal, H.tar)
L.smoke(funnel, 4, false)
for _, s in { -1, 1 } do -- air cowl ventilators beside funnel
	L.cyl(ferry, "VentShaft", CFrame.new(195 + s * 6.5, RD + 2.2, 154), 1.2, 4.4, M.Metal, H.cream)
	L.cyl(ferry, "VentCowl", CFrame.new(195 + s * 6.5, RD + 4.4, 153.6) * CFrame.Angles(math.rad(90), 0, 0), 2.1, 1.4, M.Metal, H.oxblood)
end
L.cyl(ferry, "Mast", CFrame.new(195, RD + 17, 136), 0.7, 20, M.Metal, H.whitewash)
L.box(ferry, "Yard", CFrame.new(195, RD + 22, 136), Vector3.new(8, 0.3, 0.3), M.Metal, H.whitewash)
L.ball(ferry, "MastLight", V(195, RD + 27.4, 136), 1, M.Neon, C.lampWarm, { CanCollide = false })
for _, x in { 187.5, 202.5 } do
	L.dinghy(ferry, CFrame.lookAt(V(x, RD + 1.2, 165), V(x, RD + 1.2, 100)), H.whitewash)
	for _, z in { 161.5, 169.5 } do
		L.box(ferry, "Davit", CFrame.new(x, RD + 2.6, z), Vector3.new(0.4, 5.2, 0.4), M.Metal, H.iron)
		L.rod(ferry, "DavitArm", V(x, RD + 5.0, z), V(x, RD + 4.6, z + (if z < 165 then 1.4 else -1.4)), 0.32, M.Metal, H.iron)
	end
end
-- foredeck: anchor windlass, hatch, lifebuoys, luggage
L.cyl(ferry, "Windlass", CFrame.new(195, DK + 1.3, 110) * CFrame.Angles(0, 0, math.rad(90)), 2.4, 6, M.Metal, H.iron)
L.box(ferry, "WindlassBed", CFrame.new(195, DK + 0.3, 110), Vector3.new(8, 0.6, 4), M.Metal, H.iron)
L.box(ferry, "CargoHatch", CFrame.new(195, DK + 0.6, 126), Vector3.new(12, 1.2, 9), M.WoodPlanks, H.tar)
L.box(ferry, "HatchTarp", CFrame.new(195, DK + 1.3, 126), Vector3.new(12.6, 0.2, 9.6), M.Fabric, H.seaGreen)
L.crates(ferry, CFrame.new(206, DK, 120), 4, 2.6)
L.barrels(ferry, CFrame.new(183, DK, 118), 3)
L.ropeCoil(ferry, V(201, DK, 106))
for _, p in { { 184.2, 140 }, { 205.8, 150 }, { 184.2, 162 } } do
	L.cyl(ferry, "Lifebuoy", CFrame.new(p[1] + (if p[1] < 195 then -0.4 else 0.4), DK + 5, p[2]) * CFrame.Angles(0, 0, math.rad(90)), 2.6, 0.5, M.Plastic, H.buoy)
end
-- aft deck benches
for _, x in { 186, 204 } do
	L.box(ferry, "DeckBench", CFrame.new(x, DK + 1.5, 178), Vector3.new(8, 0.4, 1.8), M.WoodPlanks, C.wood)
	L.box(ferry, "DeckBenchBack", CFrame.new(x, DK + 2.7, 178.8), Vector3.new(8, 2, 0.3), M.WoodPlanks, C.wood)
end
L.cyl(ferry, "Ensign", CFrame.new(195, DK + 5, 184.6), 0.3, 10, M.Metal, H.whitewash)
L.box(ferry, "EnsignFlag", CFrame.new(195, DK + 8.6, 186.6), Vector3.new(0.1, 2.4, 3.6), M.Fabric, H.oxblood, { CanCollide = false })

-- gangway pier (Y=4) -> ferry deck (Y=7), widened to 9 studs with overboard guard curbs
local gLow, gHigh = V(170.5, Q, 130), V(178, DK, 130)
local gcf = L.frameAlong(gLow, gHigh - gLow)
local glen = (gHigh - gLow).Magnitude
L.box(Z, "Gangway", gcf * CFrame.new(glen / 2, -0.2, 0), Vector3.new(glen + 0.6, 0.4, 9), M.WoodPlanks, H.driftwood)
for _, s in { -1, 1 } do
	L.box(Z, "GangwayRail", gcf * CFrame.new(glen / 2, 3, s * 4.4), Vector3.new(glen, 0.3, 0.3), M.Metal, H.iron)
	for _, t in { 0.3, glen / 2, glen - 0.3 } do
		L.box(Z, "GangwayPost", gcf * CFrame.new(t, 1.5, s * 4.4), Vector3.new(0.3, 3, 0.3), M.Metal, H.iron)
	end
end
L.box(Z, "GangwayGuardN", gcf * CFrame.new(glen / 2, 2.6, -4.9), Vector3.new(glen + 2, 6, 0.8), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanQuery = false, CanCollide = true })
L.box(Z, "GangwayGuardS", gcf * CFrame.new(glen / 2, 2.6, 4.9), Vector3.new(glen + 2, 6, 0.8), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanQuery = false, CanCollide = true })
for i = 1, 5 do
	L.box(Z, "GangwayCleat", gcf * CFrame.new(i * glen / 6, 0.05, 0), Vector3.new(0.3, 0.12, 8.4), M.WoodPlanks, H.tar, { CanCollide = false })
end
-- fenders and mooring lines between pier and hull
for _, z in { 104, 118, 146, 160, 174 } do
	L.cyl(props, "Fender", CFrame.new(174.2, 3, z), 3, 5, M.Fabric, H.tar)
end
for _, z in { 100, 150, 178 } do
	L.bollard(props, V(169, Q, z))
	L.rope(props, V(169, Q + 1.6, z), V(177, DK + 0.4, z + (if z < 120 then 14 else -4)), 1.2, 0.3)
end

-- spawn pad on the foredeck
local spawnPad = workspace:FindFirstChildOfClass("SpawnLocation")
if spawnPad then
	spawnPad.Size = Vector3.new(12, 0.2, 10)
	spawnPad.CFrame = CFrame.new(186, DK + 0.1, 128)
	spawnPad.Transparency = 1
	spawnPad.CanCollide = false
	spawnPad.Neutral = true
	spawnPad.Duration = 0
end

-- ===== Pier dressing =====
L.railing(props, V(128.6, Q, 80), V(128.6, Q, 110))
L.railing(props, V(128.6, Q, 160), V(128.6, Q, 179.4))
L.railing(props, V(128.6, Q, 179.4), V(171.4, Q, 179.4))
L.railing(props, V(171.4, Q, 80), V(171.4, Q, 125.4))
L.railing(props, V(171.4, Q, 134.6), V(171.4, Q, 179.4))
L.box(props, "PierEastGuard", CFrame.new(171.4, Q + 3.6, 102.75), Vector3.new(0.8, 8, 45.5), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanQuery = false })
L.box(props, "PierEastGuard", CFrame.new(171.4, Q + 3.6, 156.95), Vector3.new(0.8, 8, 44.9), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanQuery = false })
L.lantern(props, V(132, Q, 86), true)
L.lantern(props, V(166, Q, 104))
L.lantern(props, V(166, Q, 140), true)
L.lantern(props, V(134, Q, 168))
L.lantern(props, V(166, Q, 174))
L.crates(props, CFrame.new(134, Q, 100) * CFrame.Angles(0, 0.3, 0), 6)
L.crates(props, CFrame.new(162, Q, 162), 4)
L.barrels(props, CFrame.new(166, Q, 88), 4)
L.pots(props, CFrame.new(140, Q, 174), 6)
L.pots(props, CFrame.new(158, Q, 176) * CFrame.Angles(0, 1.2, 0), 4)
L.netPile(props, V(150, Q, 170))
L.ropeCoil(props, V(131, Q, 164))
L.ropeCoil(props, V(160, Q, 98))
L.synty(props, "Prop_ParkBench", CFrame.new(158.5, Q, 135) * CFrame.Angles(0, math.rad(-90), 0))
L.synty(props, "Prop_Pallet", CFrame.new(136, Q, 92))
-- luggage carts abandoned on the walkway
for _, p in { { 163, 114, 0.2 }, { 160, 150, -0.4 } } do
	L.cart(props, CFrame.new(p[1], Q, p[2]) * CFrame.Angles(0, p[3], 0), "luggage")
end
-- pier-end harbour light (green): cast-iron beacon post with gallery ring, framed glass drum & glowing core
local beacon = L.model(props, "HarbourBeacon")
L.box(beacon, "BeaconBase", CFrame.new(150, Q + 0.5, 177), Vector3.new(2.4, 1, 2.4), M.Metal, H.iron)
L.cyl(beacon, "HarbourLightPost", CFrame.new(150, Q + 5.2, 177), 0.75, 9.4, M.Metal, H.iron)
for ry = 2.0, 8.5, 1.3 do
	L.box(beacon, "LadderRung", CFrame.new(150, Q + ry, 176.45), Vector3.new(0.8, 0.14, 0.14), M.Metal, H.iron)
end
L.cyl(beacon, "GalleryDeck", CFrame.new(150, Q + 9.6, 177), 3.4, 0.35, M.Metal, H.iron)
for a = 0, 315, 45 do
	local r = math.rad(a)
	L.box(beacon, "GalleryStanchion", CFrame.new(150 + math.cos(r) * 1.55, Q + 10.35, 177 + math.sin(r) * 1.55), Vector3.new(0.12, 1.3, 0.12), M.Metal, H.iron)
end
L.cyl(beacon, "LanternRingLow", CFrame.new(150, Q + 10.0, 177), 2.1, 0.25, M.Metal, H.iron)
for a = 45, 315, 90 do
	local r = math.rad(a)
	L.box(beacon, "LanternCage", CFrame.new(150 + math.cos(r) * 0.96, Q + 11.1, 177 + math.sin(r) * 0.96), Vector3.new(0.14, 2.1, 0.14), M.Metal, H.iron, { CanCollide = false })
end
L.cyl(beacon, "LanternGlass", CFrame.new(150, Q + 11.1, 177), 1.9, 2.0, M.Glass, Color3.fromRGB(110, 210, 165), { CanCollide = false, Transparency = 0.45, Reflectance = 0.15 })
local green = L.cyl(beacon, "HarbourLight", CFrame.new(150, Q + 11.05, 177), 0.9, 1.3, M.Neon, Color3.fromRGB(90, 235, 155), { CanCollide = false })
L.cyl(beacon, "LanternDome", CFrame.new(150, Q + 12.25, 177), 2.35, 0.4, M.Metal, H.seaGreen)
L.cyl(beacon, "LanternDomeTop", CFrame.new(150, Q + 12.6, 177), 1.4, 0.4, M.Metal, H.seaGreen)
L.cyl(beacon, "LanternFinial", CFrame.new(150, Q + 13.05, 177), 0.28, 0.6, M.Metal, H.brass)
local gl = Instance.new("PointLight")
gl.Color = Color3.fromRGB(90, 230, 150)
gl.Range = 30
gl.Brightness = 1.4
gl.Parent = green
L.fingerPost(props, V(146, Q, 84), V(146, Q, 60), "THE QUAY")
-- evacuation notice by the gate
local notice = L.box(props, "EvacuationNotice", CFrame.lookAt(V(134, Q + 5.5, 80.6), V(134, Q + 5.5, 100)), Vector3.new(5, 4, 0.2), M.WoodPlanks, H.cream)
L.label(notice, Enum.NormalId.Front, "BY ORDER\nHARBOUR CLOSED\nSTAY ABOARD", H.oxblood, Enum.Font.Antique)

-- ===== Spawns (they climb out of the sea) =====
L.seaSpawn(spawns, "SeaSpawn_PierHead", V(158, Q, 94), ZONE)
L.seaSpawn(spawns, "SeaSpawn_PierEnd_W", V(134, Q, 172), ZONE)
L.seaSpawn(spawns, "SeaSpawn_PierEnd_E", V(166, Q, 168), ZONE)
L.seaSpawn(spawns, "SeaSpawn_Walkway", V(160, Q, 122), ZONE)
L.seaSpawn(spawns, "SeaSpawn_FerryAft", V(195, DK, 173), ZONE)

print(`Zone1_FerryPier built: {#Z:GetDescendants()} instances`)
