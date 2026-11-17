-- Builds the two weapon models the kits don't have, into ReplicatedStorage.WeaponModels (safe to rerun):
--   LMG             the AR-7 rifle reworked into a belt-fed gun: olive receiver, drum, shroud, bipod, carry handle
--   StormglassLance brass-and-walnut storm gun with a glass coil chamber and a glowing core
-- Both follow the kit convention WeaponVisual expects: PrimaryPart with HandleAttachment (grip) and
-- TipAttachment (muzzle), barrel along the part's +Z. Parts carry FixedFinish so weapon-colors leaves them.
-- Run: node tools/run-luau.mjs tools/weapon-models.luau   (then tools/weapon-colors.luau)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local folder = ReplicatedStorage:WaitForChild("WeaponModels")

local ALONG_Z = CFrame.Angles(0, math.rad(90), 0) -- cylinder axis (local X) turned to run along the barrel

local function part(model: Model, root: BasePart?, name: string, rel: CFrame, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.CFrame = if root then root.CFrame * rel else rel
	p:SetAttribute("FixedFinish", true)
	p.Parent = model
	return p
end

local function attach(root: BasePart, name: string, pos: Vector3)
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = root
end

local function replace(name: string): Model
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = name
	return m
end

-- ===== LMG =====
do
	local m = replace("LMG")
	local src = folder:FindFirstChild("AutoRifle") :: Model
	for _, c in src:GetChildren() do
		c:Clone().Parent = m
	end
	local root = m:FindFirstChild("Rifle") :: MeshPart
	m.PrimaryPart = root
	local mag = m:FindFirstChild("Magazine")
	if mag then
		mag:Destroy() -- the drum replaces the stick magazine
	end
	local OLIVE = Color3.fromRGB(74, 78, 54)
	local DARK = Color3.fromRGB(50, 52, 46)
	for _, d in m:GetDescendants() do
		if d:IsA("MeshPart") then
			d.TextureID = ""
			d.Color = if d == root then OLIVE else DARK
			d.Material = Enum.Material.Metal
			d:SetAttribute("FixedFinish", true)
		end
	end
	-- drum magazine under the receiver, with a feed throat
	part(m, root, "Drum", CFrame.new(0, -0.5, 0.15), Vector3.new(0.42, 0.9, 0.9), DARK, Enum.Material.Metal, Enum.PartType.Cylinder)
	part(m, root, "DrumCap", CFrame.new(0.23, -0.5, 0.15), Vector3.new(0.06, 0.5, 0.5), OLIVE, Enum.Material.Metal, Enum.PartType.Cylinder)
	part(m, root, "FeedThroat", CFrame.new(0, -0.14, 0.15), Vector3.new(0.22, 0.3, 0.42), DARK, Enum.Material.Metal)
	-- perforated barrel shroud
	part(m, root, "Shroud", CFrame.new(0, 0.26, 1.45) * ALONG_Z, Vector3.new(1.3, 0.34, 0.34), DARK, Enum.Material.Metal, Enum.PartType.Cylinder)
	for i = 0, 3 do
		part(m, root, "ShroudBand", CFrame.new(0, 0.26, 0.95 + i * 0.33) * ALONG_Z, Vector3.new(0.06, 0.38, 0.38), OLIVE, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	part(m, root, "MuzzleBrake", CFrame.new(0, 0.26, 2.3), Vector3.new(0.22, 0.22, 0.3), DARK, Enum.Material.Metal)
	-- folded bipod
	for _, s in { -1, 1 } do
		part(m, root, "BipodLeg", CFrame.new(s * 0.1, 0.05, 1.55) * CFrame.Angles(math.rad(8), 0, 0), Vector3.new(0.06, 0.06, 1.1), DARK, Enum.Material.Metal)
	end
	part(m, root, "BipodClamp", CFrame.new(0, 0.12, 2.0), Vector3.new(0.3, 0.1, 0.14), DARK, Enum.Material.Metal)
	-- carry handle
	for _, z in { -0.05, 0.75 } do
		part(m, root, "HandlePost", CFrame.new(0, 0.6, z), Vector3.new(0.07, 0.16, 0.07), DARK, Enum.Material.Metal)
	end
	part(m, root, "CarryHandle", CFrame.new(0, 0.7, 0.35), Vector3.new(0.09, 0.09, 0.9), DARK, Enum.Material.Metal)
	m:ScaleTo(1.12)
	m.Parent = folder
end

-- ===== Stormglass Lance =====
do
	local m = replace("StormglassLance")
	local BRONZE = Color3.fromRGB(96, 70, 40)
	local BRASS = Color3.fromRGB(176, 136, 66)
	local COPPER = Color3.fromRGB(176, 104, 56)
	local WALNUT = Color3.fromRGB(78, 50, 32)
	local STORM = Color3.fromRGB(120, 215, 255)
	local root = part(m, nil, "Receiver", CFrame.new(0, 0, 0), Vector3.new(0.42, 0.56, 2.0), BRONZE, Enum.Material.Metal)
	m.PrimaryPart = root
	attach(root, "HandleAttachment", Vector3.new(0, -0.16, -0.55))
	attach(root, "TipAttachment", Vector3.new(0, 0.05, 3.5))
	-- walnut stock and grip
	part(m, root, "Stock", CFrame.new(0, -0.12, -1.6) * CFrame.Angles(math.rad(-6), 0, 0), Vector3.new(0.34, 0.66, 1.4), WALNUT, Enum.Material.Wood)
	part(m, root, "ButtPlate", CFrame.new(0, -0.2, -2.32), Vector3.new(0.38, 0.74, 0.08), BRASS, Enum.Material.Metal)
	part(m, root, "Grip", CFrame.new(0, -0.62, -0.5) * CFrame.Angles(math.rad(-16), 0, 0), Vector3.new(0.3, 0.8, 0.36), WALNUT, Enum.Material.Wood)
	part(m, root, "TriggerGuard", CFrame.new(0, -0.38, -0.12), Vector3.new(0.08, 0.06, 0.5), BRASS, Enum.Material.Metal)
	-- pressure gauge on top
	part(m, root, "GaugeBody", CFrame.new(0, 0.4, -0.35), Vector3.new(0.12, 0.34, 0.34), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder)
	part(m, root, "GaugeFace", CFrame.new(0.07, 0.4, -0.35), Vector3.new(0.02, 0.26, 0.26), Color3.fromRGB(232, 222, 196), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	-- glass coil chamber with the stormglass core
	part(m, root, "Chamber", CFrame.new(0, 0.05, 1.5) * ALONG_Z, Vector3.new(1.4, 0.64, 0.64), Color3.fromRGB(200, 232, 240), Enum.Material.Glass, Enum.PartType.Cylinder).Transparency = 0.5
	local core = part(m, root, "Core", CFrame.new(0, 0.05, 1.5) * ALONG_Z, Vector3.new(1.3, 0.24, 0.24), STORM, Enum.Material.Neon, Enum.PartType.Cylinder)
	local glow = Instance.new("PointLight")
	glow.Color = STORM
	glow.Range = 5
	glow.Brightness = 0.8
	glow.Parent = core
	for i, z in { 0.85, 1.5, 2.15 } do
		part(m, root, "CoilRing" .. i, CFrame.new(0, 0.05, z) * ALONG_Z, Vector3.new(0.1, 0.74, 0.74), COPPER, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	for _, s in { -1, 1 } do
		part(m, root, "Tierod", CFrame.new(s * 0.3, 0.05, 1.5), Vector3.new(0.05, 0.05, 1.4), BRASS, Enum.Material.Metal)
	end
	-- emitter barrel and the forked prongs the arc jumps between
	part(m, root, "Emitter", CFrame.new(0, 0.05, 2.75) * ALONG_Z, Vector3.new(0.9, 0.3, 0.3), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder)
	for _, s in { -1, 1 } do
		part(m, root, "Prong", CFrame.new(s * 0.16, 0.05, 3.32) * CFrame.Angles(0, math.rad(-s * 6), 0), Vector3.new(0.07, 0.07, 0.42), COPPER, Enum.Material.Metal)
	end
	part(m, root, "Spark", CFrame.new(0, 0.05, 3.48), Vector3.new(0.12, 0.12, 0.12), STORM, Enum.Material.Neon, Enum.PartType.Ball)
	m:ScaleTo(0.74) -- sit in the hand at the kit rifles' size
	m.Parent = folder
end

print("weapon models built: LMG, StormglassLance")
