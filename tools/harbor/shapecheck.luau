-- Shape sanity checks that the height map cannot show: roof pitch direction, boat bows, synty props.
local root = workspace.SaltmarrowMap
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { root }
params.IgnoreWater = true
local function top(x: number, z: number): string
	local hit = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -260, 0), params)
	return if hit then `{math.floor(hit.Position.Y * 10) / 10} ({hit.Instance.Name})` else "none"
end
print("HM roof (ridge along X at z=18, eave 25, ridge 33): ridge", top(172, 18), "| near N eave", top(172, 8), "| near S eave", top(172, 28))
print("Terminal roof (ridge along Z at x=142, eave 19, ridge 26): ridge", top(142, 135), "| W", top(131, 135), "| E", top(153, 135))
print("Boat shed roof (ridge along Z at x=264): ridge", top(264, -32), "| W", top(238, -32), "| E", top(290, -32))
print("Petrel bow (points north; centre line x=-61): z=92", top(-61, 92), "| off-centre z=92", top(-66, 92), "| mid-bow z=98 off-centre", top(-66, 98))
print("Ferry bow: tip", top(195, 98), "| corner (should be none/sea)", top(179, 99), "| mid", top(186, 108))
local counts = {}
for _, d in root:GetDescendants() do
	if d:IsA("MeshPart") then
		counts[d.Name] = (counts[d.Name] or 0) + 1
	end
end
local list = {}
for k, v in counts do
	table.insert(list, `{k}={v}`)
end
table.sort(list)
print("MESHES " .. table.concat(list, " "))
local names = {}
for _, pack in game:GetService("ServerStorage").SyntyMapPacks:GetChildren() do
	for _, piece in pack:GetChildren() do
		local n = piece.Name
		if string.find(n, "Veh_") or string.find(n, "Boat") or string.find(n, "Bench") or string.find(n, "Tree") or string.find(n, "Lamp") or string.find(n, "Bin") or string.find(n, "Fish") or string.find(n, "Barrel") or string.find(n, "Crate") then
			table.insert(names, n)
		end
	end
end
table.sort(names)
print("SYNTY candidates: " .. table.concat(names, ", "))
