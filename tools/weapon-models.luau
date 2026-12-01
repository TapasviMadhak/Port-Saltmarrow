
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local folder = ReplicatedStorage:WaitForChild("WeaponModels")

if not ServerStorage:FindFirstChild("OriginalWeaponKit") then
	local backup = folder:Clone()
	backup.Name = "OriginalWeaponKit"
	backup.Parent = ServerStorage
end

local ALONG_Z = CFrame.Angles(0, math.rad(90), 0)
local ALONG_Y = CFrame.Angles(0, 0, math.rad(90))

local METAL = Enum.Material.Metal
local WOOD = Enum.Material.Wood
local CLOTH = Enum.Material.Fabric
local GLASS = Enum.Material.Glass
local NEON = Enum.Material.Neon
local ROUND = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball

local GUNMETAL = Color3.fromRGB(74, 78, 86)
local BLACKSTEEL = Color3.fromRGB(38, 40, 45)
local STEEL = Color3.fromRGB(138, 142, 148)
local WALNUT = Color3.fromRGB(116, 74, 44)
local WALNUT_DARK = Color3.fromRGB(70, 44, 26)
local BRASS = Color3.fromRGB(224, 158, 60)
local COPPER = Color3.fromRGB(184, 108, 62)
local BRONZE = Color3.fromRGB(104, 76, 44)
local LEATHER = Color3.fromRGB(92, 54, 34)
local OLIVE = Color3.fromRGB(96, 104, 68)
local OLIVE_DARK = Color3.fromRGB(66, 72, 46)
local STENCIL = Color3.fromRGB(204, 188, 136)
local VIPER_GREEN = Color3.fromRGB(70, 126, 92)
local SHELL_RED = Color3.fromRGB(172, 48, 36)
local IVORY = Color3.fromRGB(232, 222, 196)
local LENS = Color3.fromRGB(96, 170, 255)
local STORM = Color3.fromRGB(96, 206, 255)
local STORM_HOT = Color3.fromRGB(206, 244, 255)

local gun: Model
local base: BasePart

local function make(name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.CFrame = cf
	p:SetAttribute("FixedFinish", true)
	p.Parent = gun
	return p
end

local function begin(name: string, rootName: string, size: Vector3, color: Color3)
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	gun = Instance.new("Model")
	gun.Name = name
	base = make(rootName, CFrame.new(), size, color, METAL)
	gun.PrimaryPart = base
end

local function finish(scale: number, handle: Vector3, tip: Vector3)
	for name, position in { HandleAttachment = handle, TipAttachment = tip } do
		local a = Instance.new("Attachment")
		a.Name = name
		a.Position = position
		a.Parent = base
	end
	gun:ScaleTo(scale)
	gun.Parent = folder
end

local function at(x: number, y: number, z: number, pitch: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(pitch or 0), 0, 0)
end

local function box(name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?): BasePart
	return make(name, cf, size, color, material or METAL)
end

local function tube(name: string, y: number, z: number, diameter: number, length: number, color: Color3, material: Enum.Material?, x: number?): BasePart
	return make(name, CFrame.new(x or 0, y, z) * ALONG_Z, Vector3.new(length, diameter, diameter), color, material or METAL, ROUND)
end

local function pin(name: string, y: number, z: number, diameter: number, width: number, color: Color3, x: number?, material: Enum.Material?): BasePart
	return make(name, CFrame.new(x or 0, y, z), Vector3.new(width, diameter, diameter), color, material or METAL, ROUND)
end

local function post(name: string, cf: CFrame, diameter: number, height: number, color: Color3, material: Enum.Material?): BasePart
	return make(name, cf * ALONG_Y, Vector3.new(height, diameter, diameter), color, material or METAL, ROUND)
end

local function orb(name: string, position: Vector3, diameter: number, color: Color3, material: Enum.Material): BasePart
	return make(name, CFrame.new(position), Vector3.new(diameter, diameter, diameter), color, material, BALL)
end

local function rod(name: string, a: Vector3, b: Vector3, diameter: number, color: Color3, material: Enum.Material?): BasePart
	local cf = CFrame.lookAt((a + b) / 2, b) * ALONG_Z
	return make(name, cf, Vector3.new((b - a).Magnitude, diameter, diameter), color, material or METAL, ROUND)
end

local function grip(cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, cap: Color3)
	box("Grip", cf, size, color, material)
	box("GripCap", cf * CFrame.new(0, -size.Y / 2 - 0.025, 0), Vector3.new(size.X + 0.025, 0.06, size.Z + 0.025), cap)
end

local function triggerGroup(y: number, z: number, length: number, guard: Color3, trigger: Color3)
	box("TriggerGuard", at(0, y, z), Vector3.new(0.065, 0.045, length), guard)
	box("TriggerGuardPost", at(0, y + 0.09, z + length / 2 - 0.02), Vector3.new(0.065, 0.2, 0.045), guard)
	box("Trigger", at(0, y + 0.11, z - 0.03, 14), Vector3.new(0.05, 0.16, 0.05), trigger)
end

local function woodStock(plate: Color3, dz: number)
	box("StockNeck", at(0, -0.03, -0.86 + dz), Vector3.new(0.22, 0.28, 0.4), WALNUT, WOOD)
	box("StockComb", at(0, -0.04, -1.47 + dz, -4), Vector3.new(0.255, 0.32, 0.98), WALNUT, WOOD)
	box("StockBelly", at(0, -0.31, -1.58 + dz, -17), Vector3.new(0.235, 0.22, 0.8), WALNUT, WOOD)
	box("StockHeel", at(0, -0.22, -1.78 + dz), Vector3.new(0.225, 0.38, 0.38), WALNUT, WOOD)
	box("ButtPlate", at(0, -0.2, -2.0 + dz), Vector3.new(0.29, 0.69, 0.08), plate)
	box("StockWrist", at(0, -0.03, -1.03 + dz), Vector3.new(0.285, 0.34, 0.06), STEEL)
end

local function curvedMagazine(top: CFrame, segments: number, width: number, depth: number, step: number, bend: number)
	local cf = top
	for i = 1, segments do
		cf *= CFrame.new(0, -step / 2, 0) * CFrame.Angles(math.rad(-bend), 0, 0) * CFrame.new(0, -step / 2, 0)
		box("Magazine", cf * CFrame.new(0, step / 2, 0), Vector3.new(width, step + 0.04, depth), BLACKSTEEL)
		box("MagazineRib", cf * CFrame.new(0, step / 2, 0), Vector3.new(width + 0.025, 0.04, depth - 0.08), GUNMETAL)
		if i < segments then
			box("MagazineRound", cf * CFrame.new(0, step / 2 + 0.06, depth * 0.28), Vector3.new(width + 0.02, 0.045, 0.07), BRASS)
		end
	end
	box("MagazineBase", cf * CFrame.new(0, -0.025, 0), Vector3.new(width + 0.04, 0.06, depth + 0.04), STEEL)
end

do
	begin("Pistol", "Slide", Vector3.new(0.26, 0.28, 1.35), GUNMETAL)
	box("SlideRib", at(0, 0.155, 0), Vector3.new(0.13, 0.045, 1.24), BLACKSTEEL)
	for i = 0, 4 do
		box("Serration", at(0, 0, -0.6 + i * 0.07), Vector3.new(0.29, 0.21, 0.03), BLACKSTEEL)
	end
	box("EjectionPort", at(0, 0.075, 0.04), Vector3.new(0.282, 0.1, 0.3), BLACKSTEEL)
	tube("ChamberedRound", 0.075, 0.04, 0.05, 0.22, BRASS, METAL, 0.128)
	tube("Muzzle", 0.015, 0.73, 0.16, 0.14, STEEL)
	tube("Bore", 0.015, 0.805, 0.085, 0.02, BLACKSTEEL)
	box("Frame", at(0, -0.205, 0.06), Vector3.new(0.235, 0.15, 1.14), BLACKSTEEL)
	box("DustCover", at(0, -0.305, 0.37), Vector3.new(0.2, 0.06, 0.48), GUNMETAL)
	box("BrassInlay", at(0, -0.2, 0.37), Vector3.new(0.25, 0.04, 0.4), BRASS)
	local gripFrame = at(0, -0.6, -0.415, 14)
	grip(gripFrame, Vector3.new(0.235, 0.72, 0.37), BLACKSTEEL, METAL, STEEL)
	for _, s in { -1, 1 } do
		box("GripPanel", gripFrame * CFrame.new(s * 0.13, -0.01, 0), Vector3.new(0.04, 0.58, 0.29), WALNUT, WOOD)
		box("RearSightEar", at(s * 0.065, 0.2, -0.56), Vector3.new(0.045, 0.09, 0.09), BLACKSTEEL)
	end
	make("Medallion", gripFrame * CFrame.new(0, 0.1, 0), Vector3.new(0.325, 0.12, 0.12), BRASS, METAL, ROUND)
	make("GripScrew", gripFrame * CFrame.new(0, -0.2, 0), Vector3.new(0.315, 0.05, 0.05), BRASS, METAL, ROUND)
	triggerGroup(-0.51, 0.02, 0.36, BLACKSTEEL, BRASS)
	box("Hammer", at(0, 0.09, -0.71, -24), Vector3.new(0.06, 0.11, 0.05), BLACKSTEEL)
	box("FrontSight", at(0, 0.2, 0.58), Vector3.new(0.04, 0.1, 0.09), BLACKSTEEL)
	orb("SightBead", Vector3.new(0, 0.235, 0.535), 0.05, BRASS, METAL)
	box("SlideStop", at(0.14, -0.15, -0.1), Vector3.new(0.03, 0.06, 0.24), STEEL)
	pin("SlidePin", -0.2, 0.3, 0.06, 0.26, STEEL)
	finish(1.05, Vector3.new(0, -0.46, -0.36), Vector3.new(0, 0.015, 0.86))
end

do
	begin("SubmachineGun", "Receiver", Vector3.new(0.3, 0.36, 1.25), GUNMETAL)
	box("TopCover", at(0, 0.215, 0), Vector3.new(0.22, 0.08, 1.12), BLACKSTEEL)
	for i = 0, 6 do
		box("RailTooth", at(0, 0.275, -0.42 + i * 0.145), Vector3.new(0.2, 0.05, 0.075), BLACKSTEEL)
	end
	box("ViperStripe", at(0, -0.055, -0.03), Vector3.new(0.325, 0.065, 1.08), VIPER_GREEN)
	box("EjectionPort", at(0, 0.085, 0.26), Vector3.new(0.322, 0.1, 0.3), BLACKSTEEL)
	pin("ChargingKnob", 0.1, -0.02, 0.09, 0.16, STEEL, 0.22)
	for _, z in { -0.5, 0.52 } do
		pin("Rivet", -0.14, z, 0.065, 0.34, STEEL)
	end
	tube("BarrelJacket", 0.04, 0.99, 0.26, 0.74, BLACKSTEEL)
	for i = 0, 4 do
		tube("JacketRing", 0.04, 0.72 + i * 0.135, 0.29, 0.04, STEEL)
	end
	tube("Barrel", 0.04, 1.47, 0.12, 0.26, STEEL)
	tube("MuzzleCap", 0.04, 1.62, 0.2, 0.15, BLACKSTEEL)
	tube("MuzzleRing", 0.04, 1.66, 0.23, 0.04, BRASS)
	grip(at(0, -0.4, 0.9, 8), Vector3.new(0.19, 0.46, 0.22), WALNUT, WOOD, STEEL)
	box("ForegripMount", at(0, -0.15, 0.89), Vector3.new(0.22, 0.12, 0.3), GUNMETAL)
	box("MagazineWell", at(0, -0.21, 0.31), Vector3.new(0.245, 0.14, 0.38), GUNMETAL)
	curvedMagazine(at(0, -0.26, 0.31), 4, 0.17, 0.28, 0.23, 5)
	grip(at(0, -0.47, -0.43, 18), Vector3.new(0.225, 0.62, 0.28), WALNUT, WOOD, BRASS)
	triggerGroup(-0.39, -0.08, 0.34, BLACKSTEEL, STEEL)
	rod("StockRodUpper", Vector3.new(0, 0.09, -0.6), Vector3.new(0, 0.09, -1.5), 0.065, STEEL)
	rod("StockRodLower", Vector3.new(0, -0.15, -0.6), Vector3.new(0, -0.3, -1.5), 0.065, STEEL)
	box("StockHinge", at(0, -0.02, -0.66), Vector3.new(0.24, 0.34, 0.09), BLACKSTEEL)
	box("ButtPlate", at(0, -0.1, -1.52), Vector3.new(0.23, 0.52, 0.08), BLACKSTEEL)
	box("ButtPad", at(0, -0.1, -1.58), Vector3.new(0.2, 0.47, 0.05), LEATHER, CLOTH)
	box("RearSight", at(0, 0.35, -0.5), Vector3.new(0.15, 0.12, 0.07), BLACKSTEEL)
	box("FrontSight", at(0, 0.26, 1.28), Vector3.new(0.045, 0.2, 0.05), BLACKSTEEL)
	for _, s in { -1, 1 } do
		box("SightGuard", at(s * 0.075, 0.27, 1.28), Vector3.new(0.03, 0.16, 0.08), GUNMETAL)
	end
	finish(0.84, Vector3.new(0, -0.3, -0.36), Vector3.new(0, 0.04, 1.75))
end

do
	begin("AutoRifle", "Receiver", Vector3.new(0.28, 0.38, 1.4), GUNMETAL)
	tube("DustCover", 0.19, -0.12, 0.25, 1.02, BLACKSTEEL)
	for _, z in { -0.52, 0.02, 0.56 } do
		pin("Rivet", -0.04, z, 0.065, 0.32, STEEL)
	end
	box("EjectionPort", at(0, 0.11, 0.18), Vector3.new(0.3, 0.09, 0.36), BLACKSTEEL)
	tube("ChamberedRound", 0.11, 0.18, 0.05, 0.24, BRASS, METAL, 0.135)
	pin("ChargingHandle", 0.17, 0.4, 0.075, 0.17, STEEL, 0.22)
	box("SelectorLever", at(0.155, -0.04, -0.32, 12), Vector3.new(0.03, 0.05, 0.44), STEEL)
	box("MagazineWell", at(0, -0.21, 0.34), Vector3.new(0.24, 0.1, 0.42), BLACKSTEEL)
	curvedMagazine(at(0, -0.22, 0.32), 5, 0.19, 0.34, 0.19, 9)
	grip(at(0, -0.46, -0.481, 20), Vector3.new(0.215, 0.6, 0.27), WALNUT, WOOD, STEEL)
	triggerGroup(-0.39, -0.12, 0.36, BLACKSTEEL, STEEL)
	woodStock(BRASS, 0)
	box("Handguard", at(0, -0.05, 1.15), Vector3.new(0.3, 0.26, 0.86), WALNUT, WOOD)
	for _, y in { -0.02, -0.11 } do
		box("HandguardGroove", at(0, y, 1.15), Vector3.new(0.322, 0.03, 0.64), WALNUT_DARK, WOOD)
	end
	tube("UpperHandguard", 0.17, 1.12, 0.2, 0.76, WALNUT, WOOD)
	for _, z in { 0.74, 1.6 } do
		box("HandguardBand", at(0, 0.03, z), Vector3.new(0.325, 0.38, 0.065), STEEL)
	end
	tube("Barrel", 0.05, 2.28, 0.12, 1.34, STEEL)
	tube("GasTube", 0.18, 1.82, 0.09, 0.46, BLACKSTEEL)
	box("GasBlock", at(0, 0.12, 2.06), Vector3.new(0.18, 0.28, 0.14), GUNMETAL)
	rod("CleaningRod", Vector3.new(0, -0.07, 1.6), Vector3.new(0, -0.03, 2.72), 0.04, BLACKSTEEL)
	box("FrontSightBase", at(0, 0.15, 2.66), Vector3.new(0.15, 0.22, 0.12), GUNMETAL)
	box("FrontSight", at(0, 0.34, 2.66), Vector3.new(0.035, 0.17, 0.045), BLACKSTEEL)
	for _, s in { -1, 1 } do
		box("SightEar", at(s * 0.065, 0.31, 2.66), Vector3.new(0.03, 0.15, 0.08), GUNMETAL)
	end
	box("RearSight", at(0, 0.35, 0.5, -7), Vector3.new(0.13, 0.08, 0.3), BLACKSTEEL)
	tube("MuzzleBrake", 0.05, 3.02, 0.18, 0.24, BLACKSTEEL)
	tube("MuzzleRing", 0.05, 3.08, 0.21, 0.04, STEEL)
	finish(0.76, Vector3.new(0, -0.28, -0.43), Vector3.new(0, 0.05, 3.18))
end

do
	begin("Shotgun", "Receiver", Vector3.new(0.3, 0.42, 1.1), GUNMETAL)
	for _, s in { -1, 1 } do
		box("BrassPlate", at(s * 0.158, -0.03, -0.06), Vector3.new(0.026, 0.25, 0.74), BRASS)
		box("PlateLine", at(s * 0.172, -0.03, -0.06), Vector3.new(0.012, 0.035, 0.58), BRONZE)
		box("ActionBar", at(s * 0.125, -0.09, 0.82), Vector3.new(0.035, 0.055, 0.62), STEEL)
	end
	for _, z in { -0.34, 0.22 } do
		pin("PlateScrew", -0.03, z, 0.06, 0.37, STEEL)
	end
	box("EjectionPort", at(0, 0.135, 0.12), Vector3.new(0.32, 0.09, 0.36), BLACKSTEEL)
	box("LoadingGate", at(0, -0.225, 0.1), Vector3.new(0.2, 0.04, 0.5), STEEL)
	tube("Barrel", 0.12, 1.84, 0.19, 2.6, GUNMETAL)
	box("VentRib", at(0, 0.265, 1.84), Vector3.new(0.07, 0.025, 2.54), BLACKSTEEL)
	for i = 0, 7 do
		box("RibPost", at(0, 0.235, 0.68 + i * 0.33), Vector3.new(0.045, 0.05, 0.07), BLACKSTEEL)
	end
	tube("MagazineTube", -0.09, 1.62, 0.17, 2.14, BLACKSTEEL)
	tube("TubeCap", -0.09, 2.73, 0.205, 0.1, BRASS)
	box("BarrelClamp", at(0, 0.015, 2.52), Vector3.new(0.25, 0.42, 0.09), BRASS)
	tube("Pump", -0.09, 1.48, 0.35, 0.86, WALNUT, WOOD)
	for i = 0, 5 do
		tube("PumpGroove", -0.09, 1.2 + i * 0.112, 0.372, 0.04, WALNUT_DARK, WOOD)
	end
	for _, z in { 1.04, 1.92 } do
		tube("PumpRing", -0.09, z, 0.36, 0.05, STEEL)
	end
	tube("MuzzleRing", 0.12, 3.14, 0.235, 0.09, BRASS)
	tube("Bore", 0.12, 3.19, 0.13, 0.02, BLACKSTEEL)
	orb("Bead", Vector3.new(0, 0.31, 3.08), 0.08, BRASS, METAL)
	grip(at(0, -0.33, -0.614, 30), Vector3.new(0.22, 0.46, 0.28), WALNUT, WOOD, BLACKSTEEL)
	triggerGroup(-0.37, -0.28, 0.34, BLACKSTEEL, BRASS)
	woodStock(BLACKSTEEL, 0)
	box("ShellCarrier", at(0.142, -0.12, -1.48), Vector3.new(0.035, 0.2, 0.68), LEATHER, CLOTH)
	for i = 0, 3 do
		local z = -1.72 + i * 0.16
		post("Shell", at(0.205, -0.06, z), 0.11, 0.3, SHELL_RED, CLOTH)
		post("ShellBase", at(0.205, -0.235, z), 0.118, 0.07, BRASS)
	end
	finish(0.76, Vector3.new(0, -0.22, -0.62), Vector3.new(0, 0.12, 3.25))
end

do
	begin("SniperRifle", "Receiver", Vector3.new(0.26, 0.32, 1.3), BLACKSTEEL)
	box("Forend", at(0, -0.17, 0.98), Vector3.new(0.3, 0.22, 1.5), WALNUT, WOOD)
	box("ForendTip", at(0, -0.15, 1.78), Vector3.new(0.27, 0.19, 0.12), WALNUT_DARK, WOOD)
	box("ForendGroove", at(0, -0.17, 1.0), Vector3.new(0.322, 0.035, 1.12), WALNUT_DARK, WOOD)
	box("StockBed", at(0, -0.19, -0.1), Vector3.new(0.29, 0.14, 1.2), WALNUT, WOOD)
	woodStock(BRASS, -0.05)
	box("CheekPad", at(0, 0.145, -1.47, -4), Vector3.new(0.275, 0.09, 0.62), LEATHER, CLOTH)
	tube("Barrel", 0.06, 2.12, 0.15, 2.62, STEEL)
	tube("BarrelBase", 0.06, 1.0, 0.2, 0.7, GUNMETAL)
	box("BarrelBand", at(0, -0.06, 1.56), Vector3.new(0.32, 0.43, 0.07), BRASS)
	box("MuzzleBrake", at(0, 0.06, 3.5), Vector3.new(0.21, 0.19, 0.34), BLACKSTEEL)
	for _, z in { 3.42, 3.54 } do
		box("BrakeSlot", at(0, 0.06, z), Vector3.new(0.23, 0.07, 0.045), STEEL)
	end
	pin("BoltPin", 0.08, -0.38, 0.075, 0.2, STEEL, 0.21)
	rod("BoltArm", Vector3.new(0.29, 0.08, -0.38), Vector3.new(0.42, -0.1, -0.44), 0.06, STEEL)
	orb("BoltKnob", Vector3.new(0.43, -0.12, -0.445), 0.13, BRASS, METAL)
	tube("ScopeTube", 0.43, 0.08, 0.19, 1.32, BLACKSTEEL)
	tube("ScopeObjective", 0.43, 0.84, 0.31, 0.38, BLACKSTEEL)
	tube("ScopeEyepiece", 0.43, -0.66, 0.26, 0.3, BLACKSTEEL)
	tube("ObjectiveTrim", 0.43, 1.02, 0.33, 0.05, BRASS)
	tube("EyeTrim", 0.43, -0.8, 0.28, 0.05, BRASS)
	tube("ObjectiveLens", 0.43, 1.052, 0.25, 0.02, LENS, GLASS)
	tube("EyeLens", 0.43, -0.832, 0.2, 0.02, LENS, GLASS)
	for _, z in { -0.28, 0.42 } do
		box("ScopeMount", at(0, 0.25, z), Vector3.new(0.1, 0.2, 0.11), GUNMETAL)
		tube("ScopeRing", 0.43, z, 0.235, 0.085, BRASS)
	end
	post("ElevationTurret", at(0, 0.58, 0.08), 0.12, 0.13, BRASS)
	pin("WindageTurret", 0.43, 0.08, 0.12, 0.13, BRASS, 0.14)
	box("Magazine", at(0, -0.37, 0.28), Vector3.new(0.18, 0.28, 0.36), GUNMETAL)
	box("MagazineBase", at(0, -0.52, 0.28), Vector3.new(0.21, 0.05, 0.39), STEEL)
	grip(at(0, -0.48, -0.534, 16), Vector3.new(0.22, 0.5, 0.27), WALNUT, WOOD, BRASS)
	triggerGroup(-0.42, -0.17, 0.34, BLACKSTEEL, STEEL)
	for _, s in { -1, 1 } do
		rod("BipodLeg", Vector3.new(s * 0.1, -0.31, 2.5), Vector3.new(s * 0.1, -0.35, 1.52), 0.05, BLACKSTEEL)
		box("BipodFoot", at(s * 0.1, -0.35, 1.49), Vector3.new(0.085, 0.07, 0.11), STEEL)
	end
	box("BipodClamp", at(0, -0.14, 2.46), Vector3.new(0.3, 0.34, 0.11), GUNMETAL)
	finish(0.78, Vector3.new(0, -0.3, -0.48), Vector3.new(0, 0.06, 3.7))
end

do
	begin("LMG", "Receiver", Vector3.new(0.38, 0.48, 1.7), GUNMETAL)
	box("TopCover", at(0, 0.29, 0.12), Vector3.new(0.34, 0.12, 1.2), BLACKSTEEL)
	box("CoverRib", at(0, 0.37, 0.12), Vector3.new(0.14, 0.05, 1.05), STEEL)
	pin("CoverHinge", 0.3, 0.74, 0.1, 0.42, STEEL)
	box("RearSightBase", at(0, 0.38, -0.55), Vector3.new(0.18, 0.07, 0.2), BLACKSTEEL)
	for _, s in { -1, 1 } do
		box("RearSightEar", at(s * 0.06, 0.47, -0.55), Vector3.new(0.04, 0.12, 0.08), BLACKSTEEL)
		box("SidePlate", at(s * 0.2, -0.06, -0.38), Vector3.new(0.03, 0.24, 0.8), BLACKSTEEL)
	end
	for _, z in { -0.68, -0.08, 0.62 } do
		pin("Rivet", 0.1, z, 0.07, 0.44, STEEL)
	end
	box("ChargingSlot", at(0.2, 0.15, 0.28), Vector3.new(0.025, 0.05, 0.62), BLACKSTEEL)
	pin("ChargingHandle", 0.15, 0.45, 0.08, 0.16, STEEL, 0.28)

	grip(at(0, -0.56, -0.635, 16), Vector3.new(0.27, 0.72, 0.31), WALNUT, WOOD, BLACKSTEEL)
	box("TriggerGuard", at(0, -0.43, -0.2), Vector3.new(0.07, 0.05, 0.42), BLACKSTEEL)
	box("TriggerGuardPost", at(0, -0.34, 0.01), Vector3.new(0.07, 0.2, 0.05), BLACKSTEEL)
	box("Trigger", at(0, -0.31, -0.22, 14), Vector3.new(0.05, 0.16, 0.05), STEEL)

	box("StockNeck", at(0, -0.03, -1.02), Vector3.new(0.25, 0.3, 0.42), WALNUT, WOOD)
	box("StockComb", at(0, -0.03, -1.66, -4), Vector3.new(0.29, 0.34, 1.02), WALNUT, WOOD)
	box("StockBelly", at(0, -0.31, -1.76, -17), Vector3.new(0.27, 0.24, 0.82), WALNUT, WOOD)
	box("StockHeel", at(0, -0.22, -1.98), Vector3.new(0.26, 0.4, 0.42), WALNUT, WOOD)
	box("ButtPlate", at(0, -0.2, -2.22), Vector3.new(0.33, 0.72, 0.09), BLACKSTEEL)
	box("StockBand", at(0, -0.03, -1.2), Vector3.new(0.31, 0.37, 0.07), STEEL)

	box("Handguard", at(0, -0.09, 1.28), Vector3.new(0.36, 0.28, 0.82), WALNUT, WOOD)
	for _, y in { -0.05, -0.15 } do
		box("HandguardGroove", at(0, y, 1.28), Vector3.new(0.38, 0.03, 0.66), WALNUT_DARK, WOOD)
	end
	box("HandguardBand", at(0, -0.07, 1.72), Vector3.new(0.4, 0.34, 0.08), STEEL)

	tube("Barrel", 0.14, 2.0, 0.15, 2.3, STEEL)
	tube("HeatShield", 0.14, 1.42, 0.28, 1.1, BLACKSTEEL)
	for i = 0, 5 do
		tube("CoolingFin", 0.14, 0.99 + i * 0.17, 0.33, 0.045, GUNMETAL)
	end
	tube("GasTube", -0.01, 2.2, 0.09, 1.0, BLACKSTEEL)
	box("GasBlock", at(0, 0.1, 2.72), Vector3.new(0.24, 0.3, 0.14), GUNMETAL)
	box("FrontSight", at(0, 0.36, 2.72), Vector3.new(0.05, 0.24, 0.06), BLACKSTEEL)
	tube("MuzzleBrake", 0.14, 3.27, 0.24, 0.36, BLACKSTEEL)
	for _, z in { 3.2, 3.34 } do
		tube("MuzzleRing", 0.14, z, 0.27, 0.045, STEEL)
	end
	for _, s in { -1, 1 } do
		box("BipodLeg", at(s * 0.12, -0.12, 2.16, -7), Vector3.new(0.05, 0.05, 1.12), BLACKSTEEL)
		box("BipodFoot", at(s * 0.12, -0.19, 1.59), Vector3.new(0.09, 0.07, 0.13), STEEL)
	end
	box("BipodClamp", at(0, -0.05, 2.7), Vector3.new(0.34, 0.1, 0.12), GUNMETAL)

	box("AmmoBox", at(0, -0.64, 0.26), Vector3.new(0.5, 0.6, 0.72), OLIVE)
	box("AmmoLid", at(0, -0.33, 0.26), Vector3.new(0.54, 0.08, 0.76), OLIVE_DARK)
	box("AmmoBase", at(0, -0.93, 0.26), Vector3.new(0.53, 0.06, 0.75), OLIVE_DARK)
	box("AmmoStencil", at(0, -0.72, 0.26), Vector3.new(0.52, 0.07, 0.6), STENCIL, Enum.Material.SmoothPlastic)
	box("AmmoLatch", at(0, -0.46, 0.55), Vector3.new(0.54, 0.18, 0.07), BRASS)
	box("FeedTray", at(0.2, 0.18, 0.16), Vector3.new(0.14, 0.06, 0.36), BLACKSTEEL)
	for i = 0, 6 do
		local t = i / 6
		local x = 0.3 - 0.03 * t + 0.06 * math.sin(t * math.pi)
		local y = -0.3 + t * 0.53
		tube("Cartridge", y, 0.14, 0.08, 0.28, BRASS, METAL, x)
		tube("CartridgeTip", y, 0.31, 0.055, 0.08, COPPER, METAL, x)
		box("BeltLink", at(x - 0.02, y, 0.1), Vector3.new(0.07, 0.06, 0.05), BLACKSTEEL)
	end
	finish(0.68, Vector3.new(0, -0.16, -0.58), Vector3.new(0, 0.12, 3.5))
end

do
	begin("StormglassLance", "Receiver", Vector3.new(0.4, 0.5, 1.5), BRONZE)
	tube("Spine", 0.29, -0.02, 0.15, 1.36, BRASS)
	for i = 0, 3 do
		box("ChargeLight", at(0, 0.365, -0.5 + i * 0.3), Vector3.new(0.075, 0.035, 0.17), STORM, NEON)
		tube("ChargeBand", 0.29, -0.35 + i * 0.3, 0.18, 0.045, COPPER)
	end
	for _, s in { -1, 1 } do
		box("FiligreePlate", at(s * 0.212, -0.02, -0.02), Vector3.new(0.03, 0.3, 1.12), BRASS)
		box("FiligreeGroove", at(s * 0.228, -0.02, -0.02), Vector3.new(0.012, 0.045, 0.92), BRONZE)
		for _, z in { -0.46, 0.0, 0.46 } do
			orb("Stud", Vector3.new(s * 0.236, 0.08, z), 0.065, COPPER, METAL)
		end
		box("StockInlay", at(s * 0.133, -0.03, -1.47, -4), Vector3.new(0.014, 0.05, 0.74), BRASS)
	end
	woodStock(BRASS, 0)
	grip(at(0, -0.54, -0.593, 17), Vector3.new(0.25, 0.68, 0.31), WALNUT, WOOD, BRASS)
	triggerGroup(-0.42, -0.18, 0.4, BRASS, COPPER)

	pin("GaugeBody", 0.14, -0.42, 0.36, 0.13, BRASS, 0.27)
	pin("GaugeFace", 0.14, -0.42, 0.28, 0.02, IVORY, 0.344, Enum.Material.SmoothPlastic)
	box("GaugeNeedle", at(0.36, 0.17, -0.39, -40), Vector3.new(0.012, 0.024, 0.15), SHELL_RED)
	pin("GaugeHub", 0.14, -0.42, 0.055, 0.03, BLACKSTEEL, 0.36)

	for _, s in { -1, 1 } do
		local x = s * 0.31
		tube("Capacitor", -0.27, 0.52, 0.21, 0.58, STORM_HOT, GLASS, x).Transparency = 0.6
		tube("CapacitorCharge", -0.27, 0.52, 0.095, 0.5, STORM, NEON, x)
		for _, z in { 0.2, 0.84 } do
			tube("CapacitorCap", -0.27, z, 0.235, 0.075, BRASS, METAL, x)
		end
		rod("CopperPipe", Vector3.new(x, -0.27, 0.88), Vector3.new(s * 0.2, -0.16, 0.98), 0.07, COPPER)
		box("CapacitorBracket", at(s * 0.23, -0.26, 0.52), Vector3.new(0.09, 0.06, 0.2), BRONZE)
	end

	local chamberY, chamberStart, chamberEnd = 0.23, 0.9, 2.14
	local middle = (chamberStart + chamberEnd) / 2
	local glass = tube("Chamber", chamberY, middle, 0.64, chamberEnd - chamberStart, STORM_HOT, GLASS)
	glass.Transparency = 0.78
	local core = tube("Core", chamberY, middle, 0.13, chamberEnd - chamberStart, STORM_HOT, NEON)
	local coreLight = Instance.new("PointLight")
	coreLight.Color = STORM
	coreLight.Range = 3
	coreLight.Brightness = 0.35
	coreLight.Parent = core
	for _, strand in { 0, math.pi } do
		local previous: Vector3? = nil
		for i = 0, 9 do
			local turn = strand + i * 1.15
			local reach = if i % 2 == 0 then 0.23 else 0.13
			local along = chamberStart + 0.06 + (chamberEnd - chamberStart - 0.12) * i / 9
			local point = Vector3.new(math.cos(turn) * reach, chamberY + math.sin(turn) * reach, along)
			if previous then
				rod("Arc", previous, point, 0.028, STORM, NEON)
			end
			previous = point
		end
	end
	for _, z in { chamberStart - 0.07, chamberEnd + 0.07 } do
		tube("ChamberCap", chamberY, z, 0.66, 0.14, BRASS)
		tube("CapTrim", chamberY, z, 0.69, 0.04, COPPER)
	end
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			local from = Vector3.new(sx * 0.25, chamberY + sy * 0.25, chamberStart - 0.05)
			local to = Vector3.new(sx * 0.25, chamberY + sy * 0.25, chamberEnd + 0.05)
			rod("TieRod", from, to, 0.055, BRASS)
		end
	end
	post("LightningRod", at(0, 0.69, chamberStart - 0.07), 0.04, 0.24, BRASS)
	orb("RodSpark", Vector3.new(0, 0.84, chamberStart - 0.07), 0.095, STORM, NEON)

	tube("Barrel", chamberY, 2.64, 0.23, 0.74, BLACKSTEEL)
	for i = 0, 6 do
		tube("CopperCoil", chamberY, 2.36 + i * 0.092, 0.42 - i * 0.014, 0.055, COPPER)
	end
	tube("Emitter", chamberY, 3.07, 0.36, 0.2, BRASS)
	tube("EmitterGlow", chamberY, 3.18, 0.26, 0.04, STORM, NEON)
	for _, degrees in { 90, 210, 330 } do
		local angle = math.rad(degrees)
		local function around(radius: number, z: number): Vector3
			return Vector3.new(math.cos(angle) * radius, chamberY + math.sin(angle) * radius, z)
		end
		rod("TineRoot", around(0.15, 3.14), around(0.27, 3.42), 0.085, BRASS)
		rod("TineClaw", around(0.27, 3.42), around(0.1, 3.74), 0.065, COPPER)
		orb("TineJoint", around(0.27, 3.42), 0.095, BRASS, METAL)
		orb("TineSpark", around(0.1, 3.74), 0.065, STORM_HOT, NEON)
	end
	local heart = orb("StormOrb", Vector3.new(0, chamberY, 3.5), 0.15, STORM_HOT, NEON)
	local halo = orb("StormHalo", Vector3.new(0, chamberY, 3.5), 0.27, STORM, GLASS)
	halo.Transparency = 0.7
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Color = ColorSequence.new(STORM_HOT, STORM)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.07, 0)
	sparks.Transparency = NumberSequence.new(0.1, 1)
	sparks.Lifetime = NumberRange.new(0.12, 0.28)
	sparks.Speed = NumberRange.new(0.6, 1.6)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Rate = 16
	sparks.LockedToPart = true
	sparks.Parent = heart
	finish(0.72, Vector3.new(0, -0.2, -0.52), Vector3.new(0, 0.1, 3.8))
end

local report = {}
for _, model in folder:GetChildren() do
	local _, size = (model :: Model):GetBoundingBox()
	table.insert(report, string.format("%s %d parts %.1f long %.1f tall", model.Name, #model:GetChildren(), size.Z, size.Y))
end
table.sort(report)
print("weapon models built: " .. table.concat(report, "; "))
