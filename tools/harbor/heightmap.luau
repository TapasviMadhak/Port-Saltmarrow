
local root = workspace.SaltmarrowMap

local ignore = {}
for _, d in root:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency >= 1 or not d.CanCollide) then
		table.insert(ignore, d)
	end
end
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = ignore
params.IgnoreWater = true
local function surface(x: number, z: number, fromY: number): number?
	local hit = workspace:Raycast(Vector3.new(x, fromY, z), Vector3.new(0, -fromY - 50, 0), params)
	return hit and hit.Position.Y
end

local outline = {}
for _, b in root.Boundary:GetChildren() do
	if b.Name == "Bound" then
		local cf = b.CFrame
		table.insert(outline, { cf * CFrame.new(-b.Size.X / 2, 0, 0), cf * CFrame.new(b.Size.X / 2, 0, 0) })
	end
end
local function inside(x: number, z: number): boolean
	local crossings = 0
	for _, seg in outline do
		local a, b = seg[1].Position, seg[2].Position
		if (a.Z > z) ~= (b.Z > z) then
			local t = (z - a.Z) / (b.Z - a.Z)
			if x < a.X + t * (b.X - a.X) then
				crossings += 1
			end
		end
	end
	return crossings % 2 == 1
end

local function glyph(y: number?): string
	if not y then
		return "?"
	elseif y < 1.5 then
		return "~"
	elseif y < 5.5 then
		return "1"
	elseif y < 9.5 then
		return "2"
	elseif y < 16 then
		return "3"
	elseif y < 30 then
		return "4"
	elseif y < 36 then
		return "5"
	end
	return "#"
end
print("legend: ~<1.5  1:quay(4)  2:5.5-9.5  3:row(14)  4:16-30  5:head(34)  #:>36 (roofs)   blank = outside boundary")
local rows = {}
for z = -144, 192, 8 do
	local row = {}
	for x = -314, 304, 6 do
		table.insert(row, if inside(x, z) then glyph(surface(x, z, 140)) else " ")
	end
	table.insert(rows, string.format("%5d ", z) .. table.concat(row))
end
print(table.concat(rows, "\n"))
