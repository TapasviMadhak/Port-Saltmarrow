
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local weaponModels = ReplicatedStorage:FindFirstChild("WeaponModels")
local packs = ServerStorage:FindFirstChild("SyntyMapPacks")
assert(weaponModels and packs, "WeaponModels / SyntyMapPacks missing")

local keptWeapons: { [string]: Instance } = {}
for _, child in weaponModels:GetChildren() do
	local name = child.Name
	if keptWeapons[name] then
		child:Destroy()
		continue
	end
	if child:IsA("Tool") then
		local inner = child:FindFirstChildOfClass("Model")
		if not inner then
			warn("no mesh model in " .. name)
			child:Destroy()
			continue
		end
		local mainPartName = inner.Name
		inner.Parent = nil
		child:Destroy()
		for _, d in inner:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("Configuration") or d:IsA("ValueBase") then
				d:Destroy()
			end
		end
		local main = inner:FindFirstChild(mainPartName)
		if main and main:IsA("BasePart") then
			inner.PrimaryPart = main
		end
		inner:SetAttribute("MainPart", mainPartName)
		inner.Name = name
		inner.Parent = weaponModels
		keptWeapons[name] = inner
	else
		keptWeapons[name] = child
	end
end

local keptPacks: { [string]: boolean } = {}
for _, child in packs:GetChildren() do
	if keptPacks[child.Name] then
		child:Destroy()
	else
		keptPacks[child.Name] = true
	end
end

for _, old in { ReplicatedStorage:FindFirstChild("Assets"), ServerStorage:FindFirstChild("Assets") } do
	if old then
		old:Destroy()
	end
end

for _, model in weaponModels:GetChildren() do
	local scripts, sounds, meshes = 0, {}, 0
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			scripts += 1
		elseif d:IsA("Sound") then
			table.insert(sounds, d.Name)
		elseif d:IsA("MeshPart") then
			meshes += 1
		end
	end
	local primary = model:IsA("Model") and model.PrimaryPart
	local tip = primary and primary:FindFirstChild("TipAttachment")
	local handle = primary and primary:FindFirstChild("HandleAttachment")
	print(
		`WEAPON {model.Name} {model.ClassName} meshes={meshes} scripts={scripts} sounds=[{table.concat(sounds, ",")}] primary={primary and primary.Name} handleAtt={handle ~= nil} tipAtt={tip ~= nil}`
	)
end
for _, pack in packs:GetChildren() do
	print(`PACK {pack.Name} pieces={#pack:GetChildren()}`)
end
print(
	`old Assets folders left: RS={ReplicatedStorage:FindFirstChild("Assets") ~= nil} SS={ServerStorage:FindFirstChild(
		"Assets"
	) ~= nil}`
)
