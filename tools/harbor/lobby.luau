-- Lobby: Gull Rock ferry stage, a rock in the bay south-east of the harbour (x[152,208], z[368,404]).
-- The crew waits on the quay and in the ferry shed, boards the ferry Kittiwake moored along the north
-- face (LobbyBoarding box over her deck), and the leader rings the sailing bell (LobbyBell) at the
-- gangway head. LobbyManager drives it; the match then lands everyone on the Ferry Pier.
-- Run: node tools/harbor/build.mjs lobby
local Z = L.zone("Lobby")
local M, C, H = L.M, L.C, L.H
local Q = L.QUAY_Y
local props = L.folder(Z, "Props")
local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- ===== The rock and its quay =====
L.pad(Z, "GullRockQuay", CFrame.new(180, 0, 386), Vector2.new(56, 36), Q, M.Cobblestone, H.stone, M.Rock)
L.rocks(Z, V(184, 0, 412), 6, 0.9)
L.rocks(Z, V(147, 0, 394), 4, 0.8)
L.rocks(Z, V(213, 0, 390), 4, 0.9)
L.rocks(Z, V(160, 0, 410), 3, 0.7)

-- railings round the quay, open at the gangway head
L.railing(props, V(152.6, Q, 368.6), V(152.6, Q, 403.4), "iron", 3)
L.railing(props, V(207.4, Q, 368.6), V(207.4, Q, 403.4), "iron", 3)
L.railing(props, V(152.6, Q, 403.4), V(207.4, Q, 403.4), "iron", 3)
L.railing(props, V(152.6, Q, 368.6), V(176.5, Q, 368.6), "iron", 3)
L.railing(props, V(183.5, Q, 368.6), V(207.4, Q, 368.6), "iron", 3)
for _, x in { 160, 200 } do
	L.cyl(props, "Bollard", CFrame.new(x, Q + 0.9, 369.6), 1.4, 1.8, M.Metal, H.iron)
	L.cyl(props, "BollardCap", CFrame.new(x, Q + 1.9, 369.6), 1.8, 0.3, M.Metal, H.iron)
end

-- ===== Ferry shed: x[168,192], z[388,400] =====
local shed = L.building(Z, {
	name = "FerryShed",
	center = V(180, Q, 394),
	size = Vector2.new(24, 12),
	height = 10,
	mat = M.WoodPlanks,
	color = H.whitewash,
	trimColor = H.oxblood,
	floorMat = M.WoodPlanks,
	floorColor = C.wood,
	N = { { at = 12, w = 6, h = 8 }, { at = 4, w = 4, h = 4, sill = 3, glass = true }, { at = 20, w = 4, h = 4, sill = 3, glass = true } },
	E = { { at = 6, w = 4, h = 4, sill = 3, glass = true } },
	W = { { at = 6, w = 4, h = 4, sill = 3, glass = true } },
})
L.gable(shed, "Roof", CFrame.new(180, Q + 11, 394), Vector2.new(24, 12), 4, M.Slate, H.roofSlate)
L.board(shed, CFrame.lookAt(V(180, Q + 9, 387.6), V(180, Q + 9, 360)), "GULL ROCK FERRY", 12)
do
	local fy = Q + 0.4
	for _, x in { 173, 187 } do
		L.fitMesh(shed, "Prop_Bench_01", CFrame.lookAt(V(x, fy, 398.6), V(x, fy, 390)), Vector3.new(6.2, 3.0, 2.4), "WaitingBench")
	end
	L.board(shed, CFrame.lookAt(V(191.3, fy + 5, 394), V(170, fy + 5, 394)), "SAILINGS\nSALTMARROW\nON THE TIDE", 4.4)
	L.box(shed, "TicketHatch", CFrame.new(169.2, fy + 3.6, 394), Vector3.new(0.6, 2.4, 4), M.WoodPlanks, C.woodDark)
	L.box(shed, "HatchSill", CFrame.new(169.8, fy + 2.4, 394), Vector3.new(1.2, 0.2, 4.4), M.WoodPlanks, C.wood)
	L.hangLamp(shed, V(180, Q + 10, 394), 2, nil, 20)
end
L.wallLamp(shed, CFrame.lookAt(V(176, Q + 7.4, 387.8), V(176, Q + 7.4, 370)))

-- quay dressing
L.crates(props, CFrame.new(160, Q, 378), 3, 2.6)
L.barrels(props, CFrame.new(200, Q, 380), 3)
L.lantern(props, V(156, Q, 372))
L.lantern(props, V(204, Q, 372))
L.netPile(props, V(196, Q, 400), 0.7)

-- ===== The ferry Kittiwake, moored alongside the north face, bow to the west =====
local boatCf = CFrame.lookAt(V(180, 0, 360.5), V(100, 0, 360.5))
L.boat(Z, { name = "Ferry_Kittiwake", color = H.oxblood, length = 40, beam = 13, lit = false }, boatCf)
L.box(Z, "Gangway", CFrame.new(180, Q - 0.15, 366), Vector3.new(4, 0.3, 6), M.WoodPlanks, C.wood)
local boarding = L.box(Z, "BoardingZone", boatCf * CFrame.new(0, 5.5, 0), Vector3.new(14, 8, 36), M.Plastic, H.storm, {
	Transparency = 1,
	CanCollide = false,
	CanQuery = false,
	CanTouch = false,
})
L.tag(boarding, "LobbyBoarding", {})

-- sailing bell on a post at the gangway head (reachable from the deck)
local bellPost = L.model(Z, "SailingBell")
L.box(bellPost, "Post", CFrame.new(185.5, Q + 3, 369.6), Vector3.new(0.6, 6, 0.6), M.WoodPlanks, H.tar)
L.box(bellPost, "Arm", CFrame.new(185.5, Q + 5.8, 368.9), Vector3.new(0.4, 0.4, 1.8), M.WoodPlanks, H.tar)
local bell = L.cyl(bellPost, "Bell", CFrame.new(185.5, Q + 4.9, 368.2), 1.4, 1.4, M.Metal, H.brass)
bellPost.PrimaryPart = bell
L.tag(bell, "LobbyBell", {})

-- where the crew appears: in front of the shed door
local spawn = L.box(Z, "LobbySpawn", CFrame.new(180, Q + 0.05, 380), Vector3.new(6, 0.1, 4), M.Plastic, H.storm, {
	Transparency = 1,
	CanCollide = false,
	CanQuery = false,
	CanTouch = false,
})
L.tag(spawn, "LobbySpawn", {})

print(`Lobby built: {#Z:GetDescendants()} instances`)
