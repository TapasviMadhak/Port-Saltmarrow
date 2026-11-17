-- Playable boundary: one closed outline around every walkable area (quays, piers, the ferry, the
-- slipway, Lantern Row, Beacon Head) plus inner walls that stop players dropping past a paid door.
-- All are invisible PlayerBound walls (players only once Stage 2 puts them in the PlayerBlockers
-- collision group).
local root = L.root()
local old = root:FindFirstChild("Boundary")
if old then
	old:Destroy()
end
local folder = L.folder(root, "Boundary")
local P = function(x: number, z: number): Vector3
	return Vector3.new(x, -8, z)
end
local outline = {
	-- Beacon Head, then down the north side of Beacon Road
	P(-310, -140), P(-200, -140), P(-200, -30), P(-120, -30),
	-- Lantern Row (behind the north row of buildings)
	P(-120, -76), P(200, -76), P(200, -60),
	-- boatyard and the slipway notch
	P(300, -60), P(300, 70), P(274, 70), P(274, 104), P(250, 104), P(250, 70),
	-- ferry pier and the ferry alongside
	P(172, 70), P(172, 94), P(216, 94), P(216, 188), P(172, 188), P(172, 180), P(128, 180), P(128, 70),
	-- quay edge and the fish pier
	P(-22, 70), P(-22, 160), P(-50, 160), P(-50, 70),
	-- cannery wharf, back up to the head
	P(-130, 70), P(-130, 130), P(-230, 130), P(-230, 30), P(-310, 30),
}
L.boundary(folder, outline, 110)

local function inner(a: Vector3, b: Vector3, height: number)
	local len = (b - a).Magnitude
	local wall = L.box(folder, "InnerBound", L.frameAlong(a, b - a) * CFrame.new(len / 2, height / 2, 0), Vector3.new(len, height, 1.5), L.M.SmoothPlastic, Color3.new(), { Transparency = 1, CanQuery = false })
	L.tag(wall, "PlayerBound")
end
local Q, ROW, HEAD = L.QUAY_Y, L.ROW_Y, L.HEAD_Y
-- Lantern Row east edge above the boatyard (gap for the Ropewalk Stairs at z[-36.6,-23.4])
inner(Vector3.new(200, Q, -60), Vector3.new(200, Q, -36.6), 50)
inner(Vector3.new(200, Q, -23.4), Vector3.new(200, Q, 6), 50)
-- the Overlook: no dropping onto the Cliff Stairs, the stair yard, the Row or Beacon Road
inner(Vector3.new(-197.2, HEAD, 20), Vector3.new(-130, HEAD, 20), 30)
inner(Vector3.new(-130, HEAD, 20), Vector3.new(-130, HEAD, 6), 30)
inner(Vector3.new(-130, HEAD, 6), Vector3.new(-120, HEAD, 6), 30)
inner(Vector3.new(-120, HEAD, 6), Vector3.new(-120, HEAD, -10), 30)
inner(Vector3.new(-120, HEAD, -10), Vector3.new(-190, HEAD, -10), 30)
print(`Boundary: {#outline} outline segments + 7 inner walls`)
