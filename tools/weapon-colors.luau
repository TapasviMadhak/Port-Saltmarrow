
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GUNMETAL = { Color3.fromRGB(46, 48, 52), Enum.Material.Metal }
local WALNUT = { Color3.fromRGB(86, 56, 36), Enum.Material.Wood }

local FINISH: { [string]: { any } } = {
	["2759059561"] = WALNUT,
	["2492890820"] = GUNMETAL,
	["2492936134"] = GUNMETAL,
	["2492922600"] = GUNMETAL,
}
local DEFAULT = { Color3.fromRGB(34, 35, 38), Enum.Material.Metal }

local ALWAYS_PAINT: { [string]: boolean } = { ["2492923497"] = true }

local parts: { MeshPart } = {}
local function collect(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") and not d:GetAttribute("FixedFinish") then
			table.insert(parts, d)
		end
	end
end
collect(ReplicatedStorage:WaitForChild("WeaponModels"))
for _, w in CollectionService:GetTagged("WallBuy") do
	local weapon = w:FindFirstChild("Weapon")
	if weapon then
		collect(weapon)
	end
end

local status: { [string]: Enum.AssetFetchStatus } = {}
local ids: { string } = {}
for _, p in parts do
	local id = (p:GetAttribute("KitTextureID") :: string?) or p.TextureID
	if id ~= "" and not table.find(ids, id) then
		table.insert(ids, id)
	end
end
ContentProvider:PreloadAsync(ids, function(id, s)
	status[id] = s
end)

local cleared, restored = 0, 0
for _, p in parts do
	local id = (p:GetAttribute("KitTextureID") :: string?) or p.TextureID
	local f = FINISH[p.MeshId:match("%d+") or ""] or DEFAULT
	p.Color = f[1]
	p.Material = f[2]
	if id ~= "" then
		p:SetAttribute("KitTextureID", id)
		if status[id] == Enum.AssetFetchStatus.Success and not ALWAYS_PAINT[p.MeshId:match("%d+") or ""] then
			if p.TextureID ~= id then
				restored += 1
			end
			p.TextureID = id
		else
			if p.TextureID ~= "" then
				cleared += 1
			end
			p.TextureID = ""
		end
	end
end
local failing = {}
for id, s in status do
	if s ~= Enum.AssetFetchStatus.Success then
		table.insert(failing, id:match("%d+"))
	end
end
print(`weapon colors: {#parts} parts, {cleared} textures cleared, {restored} restored; failing ids: {table.concat(failing, ",")}`)
