-- Backdrop (out of bounds): the upper town on the hill behind Lantern Row, boats and buoys in the
-- bay, a wreck on the reef, sea stacks, and the east-arm ruin. Nothing here is reachable.
local Z = L.zone("Backdrop")
local M, C, H = L.M, L.C, L.H
local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end
local r = L.rng

-- ===== Upper town: terraced houses on the Y=30 shelf behind the Row, lit windows =====
local paints = { H.cream, H.slateBlue, H.oxblood, H.mustard, H.whitewash, H.seaGreen }
local function house(x: number, y: number, z: number, w: number, d: number, h: number, color: Color3, ridgeAlongX: boolean)
	local m = L.model(Z, "House")
	L.box(m, "Walls", CFrame.new(x, y + h / 2, z), Vector3.new(w, h, d), M.WoodPlanks, color)
	L.box(m, "Plinth", CFrame.new(x, y + 0.8, z), Vector3.new(w + 0.6, 1.6, d + 0.6), M.Cobblestone, H.stoneDark)
	local cf = CFrame.new(x, y + h, z) * (if ridgeAlongX then CFrame.new() else CFrame.Angles(0, math.rad(90), 0))
	L.gable(m, "Roof", cf, if ridgeAlongX then Vector2.new(w, d) else Vector2.new(d, w), h * 0.45, M.Slate, H.roofSlate:Lerp(H.roofTile, r:NextNumber(0, 0.6)))
	L.chimney(m, V(x + w * 0.3, y + h, z), h * 0.5, r:NextNumber() < 0.4)
	-- lit / dark windows on the south (town-facing) side
	local cols = math.max(2, math.floor(w / 7))
	for floor = 0, (if h > 16 then 1 else 0) do
		for i = 1, cols do
			local wx = x - w / 2 + (i - 0.5) * w / cols
			local lit = r:NextNumber() < 0.55
			L.box(m, "Window", CFrame.new(wx, y + 5.5 + floor * 8, z + d / 2 + 0.05), Vector3.new(2.6, 3.6, 0.2), if lit then M.Neon else M.Glass, if lit then C.lampWarm:Lerp(Color3.new(0.6, 0.4, 0.2), 0.35) else Color3.fromRGB(40, 48, 58), { CanCollide = false })
		end
	end
	L.box(m, "Door", CFrame.new(x - w * 0.2, y + 3.4, z + d / 2 + 0.05), Vector3.new(3, 6, 0.2), M.WoodPlanks, C.woodDark, { CanCollide = false })
end
local hx = -104
local idx = 0
while hx < 286 do
	idx += 1
	local w = r:NextInteger(22, 32)
	local h = r:NextInteger(14, 22)
	house(hx + w / 2, 30, -104 - r:NextNumber(0, 6), w, 24, h, paints[idx % #paints + 1], idx % 3 ~= 0)
	hx += w + r:NextInteger(2, 8)
end
-- a second, higher row on the Y=56 hilltop and a chapel-less skyline: water tower + mill
hx = -60
while hx < 300 do
	idx += 1
	local w = r:NextInteger(20, 30)
	house(hx + w / 2, 56, -190 - r:NextNumber(0, 16), w, 22, r:NextInteger(12, 18), paints[idx % #paints + 1], idx % 2 == 0)
	hx += w + r:NextInteger(10, 26)
end
L.cyl(Z, "WaterTowerTank", CFrame.new(150, 86, -230), 22, 14, M.CorrodedMetal, Color3.fromRGB(104, 90, 80))
for _, p in { { -7, -7 }, { 7, -7 }, { -7, 7 }, { 7, 7 } } do
	L.box(Z, "WaterTowerLeg", CFrame.new(150 + p[1], 67.5, -230 + p[2]), Vector3.new(1.4, 23, 1.4), M.Metal, H.iron)
end
L.cyl(Z, "WaterTowerCap", CFrame.new(150, 94, -230), 23, 2, M.CorrodedMetal, Color3.fromRGB(84, 74, 68))
-- garden walls and street lamps along the lip of the shelf so the Row reads as part of a town
L.stoneWall(Z, V(-118, 30, -84), V(300, 30, -84), 3)
for x = -100, 290, 48 do
	L.lantern(Z, V(x, 30, -88), false, 11)
end
for _, p in { { -80, -92 }, { 12, -90 }, { 96, -94 }, { 210, -90 }, { 270, -92 } } do
	L.synty(Z, "PolygonCity_Env_SM_Env_Tree", CFrame.new(p[1], 30, p[2]) * CFrame.Angles(0, r:NextNumber(0, 6.28), 0), { scale = 1.3 })
end
-- trees on the cliff tops
for _, p in { { -160, 42, -80 }, { -140, 42, -120 }, { -250, 44, -190 }, { -330, 44, -180 }, { 340, 28, -40 }, { 370, 28, 10 }, { 330, 28, -110 }, { -40, 58, -260 }, { 60, 58, -280 }, { 240, 58, -250 } } do
	L.synty(Z, "PolygonCity_Env_SM_Env_Tree", CFrame.new(p[1], p[2], p[3]) * CFrame.Angles(0, r:NextNumber(0, 6.28), 0), { scale = 1.6 })
end

-- ===== The bay =====
L.boat(Z, { name = "Anchored_Curlew", color = H.mustard, length = 46, lit = true }, CFrame.lookAt(V(40, 0, 250), V(-200, 0, 300)))
L.boat(Z, { name = "Anchored_Tern", color = H.slateBlue, length = 40 }, CFrame.lookAt(V(-110, 0, 220), V(200, 0, 260)))
L.boat(Z, { name = "Anchored_Gannet", color = H.whitewash, length = 52, beam = 15, lit = true }, CFrame.lookAt(V(250, 0, 240), V(0, 0, 200)))
L.dinghy(Z, CFrame.lookAt(V(96, -0.4, 150), V(40, -0.4, 200)), H.oxblood)
L.dinghy(Z, CFrame.lookAt(V(-150, -0.4, 180), V(-100, -0.4, 100)), H.seaGreen)
-- channel buoys with lights
for i, p in { { 90, 210, true }, { -70, 250, false }, { 180, 300, false }, { 20, 340, true } } do
	local b = L.model(Z, "Buoy")
	local col = if p[3] then Color3.fromRGB(190, 60, 50) else Color3.fromRGB(60, 150, 90)
	L.cyl(b, "Float", CFrame.new(p[1], 0.6, p[2]), 6, 3, M.Metal, col)
	L.cyl(b, "Tower", CFrame.new(p[1], 5, p[2]) * CFrame.Angles(math.rad(4 * i), 0, math.rad(3)), 1.6, 7, M.Metal, col)
	local lamp = L.ball(b, "Lamp", V(p[1], 9.2, p[2]), 1.6, M.Neon, if p[3] then Color3.fromRGB(255, 80, 60) else Color3.fromRGB(90, 240, 150), { CanCollide = false })
	local pl = Instance.new("PointLight")
	pl.Color = lamp.Color
	pl.Range = 40
	pl.Brightness = 1.6
	pl.Parent = lamp
end
-- the wreck of the collier on Hag's Teeth reef
local wreck = L.model(Z, "Wreck_OnTheReef")
do
	local wc = CFrame.new(-30, 2, 420) * CFrame.Angles(math.rad(8), math.rad(35), math.rad(17))
	L.box(wreck, "Hull", wc, Vector3.new(34, 18, 120), M.CorrodedMetal, Color3.fromRGB(78, 60, 52))
	L.box(wreck, "Deckhouse", wc * CFrame.new(0, 15, 30), Vector3.new(24, 12, 26), M.CorrodedMetal, Color3.fromRGB(104, 96, 90))
	L.cyl(wreck, "Funnel", wc * CFrame.new(0, 26, 26), 9, 18, M.CorrodedMetal, Color3.fromRGB(60, 46, 42))
	L.cyl(wreck, "Foremast", wc * CFrame.new(0, 28, -30), 1.6, 40, M.CorrodedMetal, Color3.fromRGB(60, 46, 42))
	L.box(wreck, "Derrick", wc * CFrame.new(0, 26, -16) * CFrame.Angles(math.rad(50), 0, 0), Vector3.new(1.2, 1.2, 34), M.CorrodedMetal, Color3.fromRGB(60, 46, 42))
	L.wedge(wreck, "BowP", wc * CFrame.new(-8.5, 0, -74) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(18, 17, 28), M.CorrodedMetal, Color3.fromRGB(78, 60, 52))
	L.wedge(wreck, "BowS", wc * CFrame.new(8.5, 0, -74) * CFrame.Angles(0, 0, -math.pi / 2), Vector3.new(18, 17, 28), M.CorrodedMetal, Color3.fromRGB(78, 60, 52))
end
L.rocks(Z, V(-60, 0, 400), 9, 2.6)
L.rocks(Z, V(10, 0, 440), 8, 2.4)
L.rocks(Z, V(-100, 0, 450), 6, 2)
-- sea stacks and skerries
L.rocks(Z, V(-380, 0, 120), 8, 3.4)
L.rocks(Z, V(-420, 0, 40), 6, 2.8)
L.rocks(Z, V(-350, 2, 60), 5, 2)
L.rocks(Z, V(360, 0, 200), 8, 3)
L.rocks(Z, V(300, 0, 150), 5, 1.8)
L.rocks(Z, V(-322, 4, -60), 7, 1.6)
L.rocks(Z, V(-322, 4, 10), 6, 1.6)
L.rocks(Z, V(-270, 3, 38), 6, 1.4)
L.rocks(Z, V(320, 8, 70), 7, 1.8)
-- east arm: a ruined watch tower above the boatyard
local ruin = L.model(Z, "WatchTowerRuin")
for i = 0, 3 do
	local a = i * math.pi / 2
	local h = ({ 26, 18, 30, 12 })[i + 1]
	L.box(ruin, "RuinWall", CFrame.new(350, 28 + h / 2, -20) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -8), Vector3.new(18, h, 2.4), M.Cobblestone, H.stoneDark)
end
L.rocks(Z, V(350, 28, -4), 5, 1)

print(`Backdrop built: {#Z:GetDescendants()} instances`)
