-- Port Saltmarrow construction library (original map). Prefixed to every zone script:
--   node tools/run-luau.mjs tools/harbor/lib.luau tools/harbor/zone1.luau
-- Construction rules ("anti-slop", enforced by L.wall / L.building):
--   every procedural wall = Concrete foundation trim (1.5 high, +0.4 each side) + primary wall
--   (Brick/Concrete/Cobblestone/WoodPlanks, muted 1990s colours) + Slate/CorrodedMetal cornice,
--   every building gets corner pillars, every opening is a real hole framed by 4 parts.
-- Coordinates: +Y up, north = -Z. Spawn is (0,0,0).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local L = {}
local M = Enum.Material

-- Muted early-90s palette.
L.C = {
	brickRed = Color3.fromRGB(122, 72, 60),
	brickBrown = Color3.fromRGB(104, 78, 64),
	brickDark = Color3.fromRGB(82, 62, 56),
	cream = Color3.fromRGB(190, 178, 154),
	concrete = Color3.fromRGB(146, 142, 134),
	concreteDark = Color3.fromRGB(96, 94, 90),
	slate = Color3.fromRGB(60, 62, 66),
	trim = Color3.fromRGB(168, 160, 146),
	wood = Color3.fromRGB(112, 84, 60),
	woodDark = Color3.fromRGB(74, 56, 42),
	asphalt = Color3.fromRGB(44, 44, 47),
	sidewalk = Color3.fromRGB(138, 136, 130),
	metal = Color3.fromRGB(92, 94, 98),
	rust = Color3.fromRGB(112, 72, 52),
	green = Color3.fromRGB(70, 86, 64),
	teal = Color3.fromRGB(70, 96, 96),
	glass = Color3.fromRGB(140, 160, 170),
	marble = Color3.fromRGB(206, 200, 190),
	aether = Color3.fromRGB(170, 50, 255),
	chalk = Color3.fromRGB(205, 225, 255),
	lampWarm = Color3.fromRGB(255, 212, 166),
}

L.rng = Random.new(1991)

-- ===== Basics =====

function L.part(props: { [string]: any }): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local parent = props.Parent
	for k, v in props do
		if k ~= "Parent" and k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

function L.box(parent: Instance, name: string, cf: CFrame, size: Vector3, mat: Enum.Material, color: Color3, extra: { [string]: any }?): BasePart
	local props: { [string]: any } = { Name = name, CFrame = cf, Size = size, Material = mat, Color = color, Parent = parent }
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	return L.part(props)
end

function L.model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function L.folder(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f :: Folder
end

function L.tag(inst: Instance, tag: string, attrs: { [string]: any }?): Instance
	CollectionService:AddTag(inst, tag)
	if attrs then
		for k, v in attrs do
			inst:SetAttribute(k, v)
		end
	end
	return inst
end

function L.root(): Folder
	return L.folder(workspace, "SaltmarrowMap")
end

-- Fresh zone folder (rebuilding a zone replaces it).
function L.zone(name: string): Folder
	local old = L.root():FindFirstChild(name)
	if old then
		old:Destroy()
	end
	return L.folder(L.root(), name)
end

function L.label(p: BasePart, face: Enum.NormalId, text: string, color: Color3, font: Enum.Font?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.6
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.FontFace = L.SIGN_FACES[font or Enum.Font.GothamBlack] or Font.fromEnum(font :: Enum.Font)
	t.LineHeight = 0.92
	t.TextColor3 = color
	t.Text = text
	t.Parent = gui
	-- a painter leaves a margin: lettering never touches the board edge
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.07, 0)
	pad.PaddingRight = UDim.new(0.07, 0)
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.Parent = t
end
-- painted boards (Antique callers) -> letterpress serif; machine/gate plates (Gotham callers) -> condensed stencil sans
L.SIGN_FACES = {
	[Enum.Font.Antique] = Font.new(Font.fromEnum(Enum.Font.Merriweather).Family, Enum.FontWeight.Bold),
	[Enum.Font.GothamBlack] = Font.new(Font.fromEnum(Enum.Font.Oswald).Family, Enum.FontWeight.SemiBold),
}

-- CFrame at `pos` whose X axis runs along `dir` (any slope) and Y stays as close to world-up as possible.
function L.frameAlong(pos: Vector3, dir: Vector3): CFrame
	local right = dir.Unit
	local up = (Vector3.yAxis - right * right:Dot(Vector3.yAxis)).Unit
	return CFrame.fromMatrix(pos, right, up)
end

-- ===== Walls & buildings =====

export type Opening = {
	at: number, -- distance of the opening's centre from the wall's start
	w: number,
	h: number,
	sill: number?, -- height of the bottom of the opening (0 = doorway)
	glass: boolean?,
	glassColor: Color3?,
}

export type WallOpts = {
	height: number,
	thickness: number?,
	mat: Enum.Material?,
	color: Color3?,
	trimMat: Enum.Material?,
	trimColor: Color3?,
	corniceMat: Enum.Material?,
	openings: { Opening }?,
	noCornice: boolean?,
}

-- Wall from a to b (base points). Real holes for openings, each framed by 4 parts.
function L.wall(parent: Instance, a: Vector3, b: Vector3, opts: WallOpts): Model
	local model = L.model(parent, "Wall")
	local length = (b - a).Magnitude
	local base = L.frameAlong(a, b - a)
	local H, T = opts.height, opts.thickness or 1
	local mat, color = opts.mat or M.Brick, opts.color or L.C.brickRed
	local trimMat, trimColor = opts.trimMat or M.Concrete, opts.trimColor or L.C.trim

	local function piece(name: string, x0: number, x1: number, y0: number, y1: number, depth: number, m: Enum.Material, c: Color3, extra: { [string]: any }?)
		if x1 - x0 < 0.05 or y1 - y0 < 0.05 then
			return nil
		end
		return L.box(model, name, base * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, 0), Vector3.new(x1 - x0, y1 - y0, depth), m, c, extra)
	end

	local openings = table.clone(opts.openings or {})
	table.sort(openings, function(p, q)
		return p.at < q.at
	end)

	local cursor = 0
	local doorGaps = {}
	for _, o in openings do
		local x0, x1 = o.at - o.w / 2, o.at + o.w / 2
		local sill = o.sill or 0
		-- an opening as tall as the wall is an open-topped gap (gateways in low walls): no lintel
		local openTop = sill + o.h >= H
		local top = if openTop then H else math.min(sill + o.h, H - 0.6)
		-- 4-part frame protruding past both faces
		local fw, fd = 0.5, T + 0.5
		piece("FrameLeft", x0 - fw, x0 + 0.06, sill, top, fd, trimMat, trimColor)
		piece("FrameRight", x1 - 0.06, x1 + fw, sill, top, fd, trimMat, trimColor)
		if not openTop then
			piece("FrameHead", x0 - fw, x1 + fw, top - 0.06, top + fw, fd + 0.2, trimMat, trimColor)
		end
		if sill > 0 then
			piece("FrameSill", x0 - fw, x1 + fw, sill - fw, sill + 0.06, fd + 0.4, trimMat, trimColor)
		else
			piece("Threshold", x0, x1, 0, 0.15, fd, M.Concrete, L.C.concreteDark)
			table.insert(doorGaps, { x0 - fw, x1 + fw })
		end
		if o.glass then
			piece("Glass", x0 + 0.03, x1 - 0.03, sill + 0.03, top - 0.03, 0.3, M.SmoothPlastic, o.glassColor or Color3.fromRGB(86, 108, 122), { Transparency = 0.3, Reflectance = 0.25 }) -- Glass material vanished at range and shimmered up close
			local mCols = if o.w >= 6 then { o.at - o.w * 0.25, o.at, o.at + o.w * 0.25 } else { o.at }
			for _, mx in mCols do
				piece("MullionV", mx - 0.08, mx + 0.08, sill + 0.04, top - 0.04, 0.44, trimMat, trimColor, { CanCollide = false })
			end
			local midY = sill + (top - sill) * 0.54
			piece("MullionH", x0 + 0.04, x1 - 0.04, midY - 0.08, midY + 0.08, 0.44, trimMat, trimColor, { CanCollide = false })
		end
		cursor = x1
	end
	-- Wall body: split the length at every opening edge, then fill each column around the openings
	-- that cover it. Openings may be stacked (a window above a door) but must not partly overlap.
	local xs = { 0, length }
	for _, o in openings do
		table.insert(xs, math.clamp(o.at - o.w / 2, 0, length))
		table.insert(xs, math.clamp(o.at + o.w / 2, 0, length))
	end
	table.sort(xs)
	for i = 1, #xs - 1 do
		local xa, xb = xs[i], xs[i + 1]
		if xb - xa > 0.05 then
			local mid = (xa + xb) / 2
			local spans = {}
			for _, o in openings do
				if mid > o.at - o.w / 2 and mid < o.at + o.w / 2 then
					local sill = o.sill or 0
					table.insert(spans, { sill, if sill + o.h >= H then H else math.min(sill + o.h, H - 0.6) })
				end
			end
			table.sort(spans, function(p, q)
				return p[1] < q[1]
			end)
			local y = 0
			for _, sp in spans do
				piece("Wall", xa, xb, y, sp[1], T, mat, color)
				y = math.max(y, sp[2])
			end
			piece("Wall", xa, xb, y, H, T, mat, color)
		end
	end

	-- Foundation trim, interrupted by doorways
	local start = 0
	for _, gap in doorGaps do
		piece("Foundation", start, gap[1], 0, 1.5, T + 0.8, M.Concrete, L.C.concreteDark)
		start = gap[2]
	end
	piece("Foundation", start, length, 0, 1.5, T + 0.8, M.Concrete, L.C.concreteDark)

	if not opts.noCornice then
		piece("Cornice", -0.6, length + 0.6, H - 0.3, H + 0.7, T + 1.8, opts.corniceMat or M.Slate, L.C.slate)
	end
	return model
end

export type BuildingOpts = {
	name: string,
	center: Vector3, -- footprint centre at ground level
	size: Vector2, -- X width, Z depth
	height: number,
	thickness: number?,
	mat: Enum.Material?,
	color: Color3?,
	trimColor: Color3?,
	floorMat: Enum.Material?,
	floorColor: Color3?,
	roofMat: Enum.Material?,
	roofColor: Color3?,
	pillarMat: Enum.Material?,
	pillarColor: Color3?,
	floors: { number }?, -- heights of upper floor slabs
	noRoof: boolean?,
	-- openings per side; `at` measured from the side's min-X (N/S) or min-Z (E/W) corner
	N: { Opening }?,
	S: { Opening }?,
	E: { Opening }?,
	W: { Opening }?,
}

function L.building(parent: Instance, o: BuildingOpts): Model
	local m = L.model(parent, o.name)
	local c, w, d, H = o.center, o.size.X, o.size.Y, o.height
	local T = o.thickness or 1
	local x0, x1, z0, z1, y = c.X - w / 2, c.X + w / 2, c.Z - d / 2, c.Z + d / 2, c.Y
	local wallOpts = function(openings: { Opening }?): WallOpts
		return {
			height = H,
			thickness = T,
			mat = o.mat,
			color = o.color,
			trimColor = o.trimColor,
			openings = openings,
		}
	end
	local shifted = function(list: { Opening }?): { Opening }?
		if not list then
			return nil
		end
		local out = {}
		for _, op in list do
			local copy = table.clone(op)
			copy.at -= T
			table.insert(out, copy)
		end
		return out
	end
	L.wall(m, Vector3.new(x0, y, z1 - T / 2), Vector3.new(x1, y, z1 - T / 2), wallOpts(o.S)).Name = "WallS"
	L.wall(m, Vector3.new(x0, y, z0 + T / 2), Vector3.new(x1, y, z0 + T / 2), wallOpts(o.N)).Name = "WallN"
	L.wall(m, Vector3.new(x0 + T / 2, y, z0 + T), Vector3.new(x0 + T / 2, y, z1 - T), wallOpts(shifted(o.W))).Name = "WallW"
	L.wall(m, Vector3.new(x1 - T / 2, y, z0 + T), Vector3.new(x1 - T / 2, y, z1 - T), wallOpts(shifted(o.E))).Name = "WallE"

	for _, corner in { { x0, z0 }, { x1, z0 }, { x0, z1 }, { x1, z1 } } do
		L.box(m, "CornerPillar", CFrame.new(corner[1], y + (H + 1) / 2, corner[2]), Vector3.new(2.4, H + 1, 2.4), o.pillarMat or M.Concrete, o.pillarColor or L.C.trim)
	end
	L.box(m, "Floor", CFrame.new(c.X, y + 0.2, c.Z), Vector3.new(w - 2 * T, 0.4, d - 2 * T), o.floorMat or M.WoodPlanks, o.floorColor or L.C.wood)
	for i, fy in o.floors or {} do
		L.box(m, "Floor" .. (i + 1), CFrame.new(c.X, y + fy, c.Z), Vector3.new(w - 2 * T, 1, d - 2 * T), o.floorMat or M.WoodPlanks, o.floorColor or L.C.wood)
	end
	if not o.noRoof then
		L.box(m, "Roof", CFrame.new(c.X, y + H + 0.5, c.Z), Vector3.new(w + 0.8, 1, d + 0.8), o.roofMat or M.Slate, o.roofColor or L.C.slate)
	end
	return m
end

-- Street-facing shop (closed interior) with a framed glass shopfront, a closed door panel,
-- upstairs windows and a fascia sign. `front` = side facing the street ("N"|"S"|"E"|"W").
export type ShopOpts = {
	name: string,
	center: Vector3,
	size: Vector2,
	height: number,
	front: string,
	sign: string?,
	mat: Enum.Material?,
	color: Color3?,
	signColor: Color3?,
}

function L.shopfront(parent: Instance, o: ShopOpts): Model
	local alongX = o.front == "N" or o.front == "S"
	local frontLen = if alongX then o.size.X else o.size.Y
	local mid = frontLen / 2
	local openings: { Opening } = {
		{ at = mid, w = 4.5, h = 8 },
		{ at = mid - 7.5, w = 7, h = 6, sill = 2, glass = true },
		{ at = mid + 7.5, w = 7, h = 6, sill = 2, glass = true },
	}
	if o.height >= 16 then -- upstairs windows
		for _, dx in { -9, -3, 3, 9 } do
			if math.abs(dx) + 2 < mid then
				table.insert(openings, { at = mid + dx, w = 3, h = 4, sill = 11, glass = true })
			end
		end
	end
	local spec: BuildingOpts = {
		name = o.name,
		center = o.center,
		size = o.size,
		height = o.height,
		mat = o.mat or M.Brick,
		color = o.color or L.C.brickRed,
		floorMat = M.WoodPlanks,
	}
	;(spec :: any)[o.front] = openings
	local m = L.building(parent, spec)
	-- closed door panel in the doorway + fascia sign above the shopfront
	local c = o.center
	local half = if alongX then o.size.Y / 2 else o.size.X / 2
	local outward = ({ N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1), E = Vector3.new(1, 0, 0), W = Vector3.new(-1, 0, 0) })[o.front]
	local faceCenter = Vector3.new(c.X, c.Y, c.Z) + outward * (half - 0.5)
	local look = CFrame.lookAt(faceCenter, faceCenter + outward)
	L.box(m, "DoorPanel", look * CFrame.new(0, 4.05, 0), Vector3.new(4.4, 7.9, 0.3), M.WoodPlanks, L.C.woodDark)
	L.box(m, "Awning", look * CFrame.new(0, 9, -1.6) * CFrame.Angles(math.rad(-12), 0, 0), Vector3.new(math.min(frontLen - 4, 24), 0.3, 3.4), M.Fabric, (o.color or L.C.brickRed):Lerp(Color3.fromRGB(60, 80, 70), 0.6))
	if o.sign then
		L.neonSign(m, look * CFrame.new(0, 10.6, -0.9), o.sign, Vector2.new(math.min(frontLen - 6, 16), 1.8), o.signColor or Color3.fromRGB(220, 200, 150))
	end
	return m
end

-- ===== Streets =====

export type RoadOpts = { width: number?, sidewalk: number?, lines: boolean?, sidewalkLeft: boolean?, sidewalkRight: boolean? }

-- Road from a to b along its centreline (may slope). Raised concrete sidewalks + curbs on both sides.
function L.road(parent: Instance, a: Vector3, b: Vector3, o: RoadOpts?): Model
	local opts = o or {}
	local m = L.model(parent, "Road")
	local W, S = opts.width or 36, opts.sidewalk or 8
	local len = (b - a).Magnitude
	local base = L.frameAlong(a, b - a)
	L.box(m, "Asphalt", base * CFrame.new(len / 2, 0.1, 0), Vector3.new(len, 0.2, W), M.Asphalt, L.C.asphalt)
	if opts.lines ~= false then
		local x = 3
		while x + 5 < len do
			L.box(m, "LaneLine", base * CFrame.new(x + 2.5, 0.21, 0), Vector3.new(5, 0.04, 0.5), M.Concrete, Color3.fromRGB(176, 152, 84))
			x += 11
		end
	end
	for _, side in { -1, 1 } do
		local wanted = if side < 0 then opts.sidewalkLeft ~= false else opts.sidewalkRight ~= false
		if wanted then
			L.box(m, "Sidewalk", base * CFrame.new(len / 2, 0.3, side * (W / 2 + S / 2)), Vector3.new(len, 0.6, S), M.Concrete, L.C.sidewalk)
			L.box(m, "Curb", base * CFrame.new(len / 2, 0.35, side * (W / 2 + 0.25)), Vector3.new(len, 0.7, 0.5), M.Concrete, L.C.concreteDark)
		end
	end
	return m
end

-- Streetlight with a shadow-casting SpotLight; `facing` is the horizontal direction the arm reaches.
function L.streetlight(parent: Instance, pos: Vector3, facing: Vector3): Model
	local m = L.model(parent, "Streetlight")
	local dir = Vector3.new(facing.X, 0, facing.Z).Unit
	L.box(m, "Base", CFrame.new(pos + Vector3.new(0, 0.5, 0)), Vector3.new(1.6, 1, 1.6), M.Concrete, L.C.concreteDark)
	L.part({
		Name = "Pole",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(18, 0.7, 0.7),
		CFrame = CFrame.new(pos + Vector3.new(0, 9.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Material = M.Metal,
		Color = L.C.slate,
		Parent = m,
	})
	local armEnd = pos + Vector3.new(0, 18.2, 0) + dir * 5
	L.box(m, "Arm", CFrame.lookAt(pos + Vector3.new(0, 18.2, 0) + dir * 2.5, armEnd), Vector3.new(0.35, 0.35, 5), M.Metal, L.C.slate)
	local head = L.box(m, "Lamp", CFrame.lookAt(armEnd - Vector3.new(0, 0.3, 0), armEnd - Vector3.new(0, 0.3, 0) + dir), Vector3.new(1.4, 0.5, 2.4), M.Metal, L.C.slate)
	L.box(m, "Bulb", head.CFrame * CFrame.new(0, -0.3, 0), Vector3.new(1, 0.1, 1.8), M.Neon, L.C.lampWarm, { CanCollide = false })
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 110
	light.Range = 42
	light.Brightness = 2.2
	light.Color = L.C.lampWarm
	light.Shadows = true
	light.Parent = head
	return m
end

-- ===== Synty assets =====

local syntyIndex: { MeshPart }? = nil
local function buildIndex(): { MeshPart }
	if syntyIndex then
		return syntyIndex
	end
	local list = {}
	local packs = ServerStorage:FindFirstChild("SyntyMapPacks")
	if packs then
		for _, pack in packs:GetChildren() do
			for _, piece in pack:GetChildren() do
				if piece:IsA("MeshPart") then
					table.insert(list, piece)
				end
			end
		end
	end
	syntyIndex = list
	return list
end

function L.findSynty(pattern: string): MeshPart?
	for _, piece in buildIndex() do
		if string.find(piece.Name, pattern) then
			return piece
		end
	end
	return nil
end

export type SyntyOpts = { scale: number?, color: Color3?, name: string?, collide: boolean? }

-- Clones a Synty mesh whose name matches `pattern`, standing on `cf` (bottom of the mesh at cf.Y).
function L.synty(parent: Instance, pattern: string, cf: CFrame, o: SyntyOpts?): MeshPart?
	local source = L.findSynty(pattern)
	if not source then
		warn("synty piece not found: " .. pattern)
		return nil
	end
	local opts = o or {}
	local clone = source:Clone()
	if opts.scale then
		clone.Size *= opts.scale
	end
	clone.Anchored = true
	clone.CanCollide = opts.collide ~= false
	clone.CFrame = cf * CFrame.new(0, clone.Size.Y / 2, 0)
	if opts.color then
		clone.Color = opts.color
	end
	clone.Name = opts.name or (string.match(clone.Name, "SM_(.+)$") or clone.Name)
	clone.Parent = parent
	return clone
end

-- ===== Effects =====

function L.smoke(parent: BasePart, size: number?, dark: boolean?)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	local tone = if dark == false then 0.55 else 0.12
	e.Color = ColorSequence.new(Color3.new(tone, tone, tone), Color3.new(tone + 0.1, tone + 0.1, tone + 0.12))
	local s = size or 6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, s * 0.6), NumberSequenceKeypoint.new(1, s * 2.2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(6, 10)
	e.Rate = 7
	e.Speed = NumberRange.new(4, 7)
	e.SpreadAngle = Vector2.new(12, 12)
	e.Acceleration = Vector3.new(1.5, 2, 0)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Rotation = NumberRange.new(0, 360)
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = parent
end

function L.fire(parent: BasePart, size: number?)
	local f = Instance.new("Fire")
	f.Size = size or 7
	f.Heat = 12
	f.Color = Color3.fromRGB(255, 120, 40)
	f.SecondaryColor = Color3.fromRGB(255, 200, 80)
	f.Parent = parent
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 70)
	light.Range = 22
	light.Brightness = 2
	light.Shadows = true
	light.Parent = parent
end

-- Burnt-out car (Synty vehicle), optionally burning.
function L.wreck(parent: Instance, pattern: string, cf: CFrame, burning: boolean?): Model
	local m = L.model(parent, "Wreck")
	local car = L.synty(m, pattern, cf, { color = Color3.fromRGB(92, 84, 78) })
	if car and burning then
		local emitter = L.box(m, "SmokeSource", car.CFrame * CFrame.new(0, car.Size.Y / 2, 0), Vector3.new(2, 0.2, 2), M.SmoothPlastic, Color3.new(0, 0, 0), { Transparency = 1, CanCollide = false, CanQuery = false })
		L.smoke(emitter, 6)
		L.fire(emitter, 6)
	end
	return m
end

-- ===== Gameplay-node props (tagged for Stage 2) =====

-- Debris barrier across a gap. cf: centre on the ground, X axis runs across the gap.
function L.debris(parent: Instance, name: string, cf: CFrame, width: number, cost: number, fromZone: string, toZone: string): Model
	local m = L.model(parent, name)
	local blocker = L.box(m, "Blocker", cf * CFrame.new(0, 8, 0), Vector3.new(width, 16, 4), M.SmoothPlastic, Color3.new(0, 0, 0), { Transparency = 1 })
	m.PrimaryPart = blocker
	local r = L.rng
	local x = -width / 2 + 2
	local i = 0
	while x < width / 2 - 1 do
		i += 1
		local pick = i % 4
		local at = cf * CFrame.new(x, 0, r:NextNumber(-1.2, 1.2)) * CFrame.Angles(0, r:NextNumber(-0.6, 0.6), 0)
		if pick == 0 then
			L.synty(m, "Prop_Crate_Wood", at, { scale = 1.4 })
		elseif pick == 1 then
			L.synty(m, "Prop_Barrel_0", at, { scale = 1.3 })
		elseif pick == 2 then
			L.synty(m, "Prop_Barrier", at)
		else
			L.box(m, "Rubble", at * CFrame.new(0, 1.2, 0) * CFrame.Angles(r:NextNumber(-0.4, 0.4), 0, r:NextNumber(-0.4, 0.4)), Vector3.new(4, 2.4, 3), M.Concrete, L.C.concreteDark)
		end
		-- planks leaning over the pile
		L.box(m, "Plank", at * CFrame.new(0, 3.5, 0) * CFrame.Angles(0, 0, r:NextNumber(-0.9, 0.9)), Vector3.new(7, 0.5, 1), M.WoodPlanks, L.C.woodDark)
		x += r:NextNumber(3.5, 5)
	end
	local sign = L.box(m, "CostSign", cf * CFrame.new(0, 7.5, 0), Vector3.new(6, 2, 0.3), M.WoodPlanks, L.C.wood)
	L.label(sign, Enum.NormalId.Front, tostring(cost), Color3.fromRGB(240, 230, 210))
	L.label(sign, Enum.NormalId.Back, tostring(cost), Color3.fromRGB(240, 230, 210))
	L.tag(m, "BuyableDoor", { Cost = cost, FromZone = fromZone, ToZone = toZone })
	return m
end

-- Boarded opening zombies break through, compatible with BarricadeManager
-- (Planks/PlayerBlocker/OutsidePoint/InsidePoint). Adds the ZombieSpawn outside it.
-- center: base of the opening on the wall line; outward: horizontal unit vector pointing outside.
function L.barricade(parent: Instance, name: string, center: Vector3, outward: Vector3, width: number, zoneId: string): Model
	local m = L.model(parent, name)
	m:SetAttribute("ZoneId", zoneId)
	m:SetAttribute("Zone", zoneId)
	m:SetAttribute("MaxPlanks", 5)
	local facing = CFrame.lookAt(Vector3.zero, -outward).Rotation
	local planks = L.folder(m, "Planks")
	for p = 1, 5 do
		local tilt = math.rad(((p % 2) * 2 - 1) * (4 + p))
		L.box(planks, "Plank" .. p, CFrame.new(center + outward * 1.2 + Vector3.new(0, 0.8 + p * 1.6, 0)) * facing * CFrame.Angles(0, 0, tilt), Vector3.new(width + 1.5, 1.1, 0.5), M.WoodPlanks, L.C.wood)
			:SetAttribute("PlankIndex", p)
	end
	local blocker = L.box(m, "PlayerBlocker", CFrame.new(center + Vector3.new(0, 5, 0)) * facing, Vector3.new(width, 10, 1), M.SmoothPlastic, Color3.new(0, 0, 0), { Transparency = 1, CanQuery = false })
	local modifier = Instance.new("PathfindingModifier")
	modifier.PassThrough = true
	modifier.Parent = blocker
	L.box(m, "OutsidePoint", CFrame.new(center + outward * 6 + Vector3.new(0, 3, 0)) * facing, Vector3.one, M.SmoothPlastic, Color3.new(), { Transparency = 1, CanCollide = false, CanQuery = false })
	L.box(m, "InsidePoint", CFrame.new(center - outward * 5 + Vector3.new(0, 3, 0)) * facing, Vector3.one, M.SmoothPlastic, Color3.new(), { Transparency = 1, CanCollide = false, CanQuery = false })
	m.PrimaryPart = blocker
	L.tag(m, "Barricade", { ZoneId = zoneId })
	local spawn = L.box(parent, name .. "_Spawn", CFrame.new(center + outward * 14 + Vector3.new(0, 3, 0)) * facing, Vector3.new(4, 1, 4), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanCollide = false, CanQuery = false })
	L.tag(spawn, "ZombieSpawn", { ZoneId = zoneId, Zone = zoneId, Barricade = name, Kind = "Window" })
	return m
end

-- Outdoor ground spawn: cracked asphalt and rubble.
function L.groundSpawn(parent: Instance, name: string, pos: Vector3, zoneId: string): BasePart
	local r = L.rng
	for i = 1, 5 do
		L.box(parent, "Crack", CFrame.new(pos + Vector3.new(r:NextNumber(-2.5, 2.5), 0.15, r:NextNumber(-2.5, 2.5))) * CFrame.Angles(r:NextNumber(-0.25, 0.25), r:NextNumber(0, 6.28), r:NextNumber(-0.25, 0.25)), Vector3.new(r:NextNumber(1, 3), 0.5, r:NextNumber(0.6, 1.4)), M.Basalt, Color3.fromRGB(38, 36, 36))
	end
	local spawn = L.box(parent, name, CFrame.new(pos + Vector3.new(0, 3, 0)), Vector3.new(4, 1, 4), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanCollide = false, CanQuery = false })
	L.tag(spawn, "ZombieSpawn", { ZoneId = zoneId, Zone = zoneId, Kind = "Ground" })
	return spawn
end

-- Chalk wall-buy: glowing chalk outline + the real weapon mesh from ReplicatedStorage.WeaponModels.
-- cf sits on the wall surface with LookVector pointing out of the wall.
function L.wallBuy(parent: Instance, cf: CFrame, weaponName: string, cost: number, zoneId: string): Model
	local m = L.model(parent, "WallBuy_" .. weaponName)
	local W, Hh = 6, 2.8
	local chalk = { Material = M.Neon, Transparency = 0.25, CanCollide = false, CanQuery = false }
	local face = cf * CFrame.new(0, 0, -0.08)
	L.box(m, "ChalkTop", face * CFrame.new(0, Hh / 2, 0), Vector3.new(W, 0.12, 0.05), M.Neon, L.C.chalk, chalk)
	L.box(m, "ChalkBottom", face * CFrame.new(0, -Hh / 2, 0), Vector3.new(W, 0.12, 0.05), M.Neon, L.C.chalk, chalk)
	L.box(m, "ChalkLeft", face * CFrame.new(-W / 2, 0, 0), Vector3.new(0.12, Hh, 0.05), M.Neon, L.C.chalk, chalk)
	L.box(m, "ChalkRight", face * CFrame.new(W / 2, 0, 0), Vector3.new(0.12, Hh, 0.05), M.Neon, L.C.chalk, chalk)
	local anchor = L.box(m, "PromptAnchor", cf * CFrame.new(0, 0, -0.4), Vector3.new(W, Hh, 0.2), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanCollide = false })
	m.PrimaryPart = anchor
	local source = ReplicatedStorage:FindFirstChild("WeaponModels") and ReplicatedStorage.WeaponModels:FindFirstChild(weaponName)
	if source and source:IsA("Model") then
		local gun = source:Clone()
		for _, d in gun:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
			end
		end
		gun:ScaleTo(1.6)
		gun:PivotTo(cf * CFrame.new(0, 0, -0.7) * CFrame.Angles(0, math.rad(90), 0))
		gun.Name = "Weapon"
		gun.Parent = m
	else
		warn("weapon model missing: " .. weaponName)
	end
	local glow = Instance.new("PointLight")
	glow.Color = L.C.chalk
	glow.Range = 8
	glow.Brightness = 0.8
	glow.Parent = anchor
	L.tag(m, "WallBuy", { WeaponName = weaponName, Cost = cost, ZoneId = zoneId })
	return m
end

-- Perk machine. cf: ground point, LookVector = the direction the front faces.
function L.perk(parent: Instance, cf: CFrame, perkType: string, cost: number, color: Color3, zoneId: string): Model
	local m = L.model(parent, "Perk_" .. perkType)
	local body = L.box(m, "Body", cf * CFrame.new(0, 3.9, 0), Vector3.new(4, 7.4, 3), M.Metal, color:Lerp(Color3.new(0, 0, 0), 0.25))
	L.box(m, "Plinth", cf * CFrame.new(0, 0.25, 0), Vector3.new(4.4, 0.5, 3.4), M.Metal, L.C.slate)
	L.box(m, "Crown", cf * CFrame.new(0, 8, 0), Vector3.new(4.4, 0.9, 3.4), M.Metal, L.C.slate)
	L.box(m, "Panel", cf * CFrame.new(0, 5.2, -1.52), Vector3.new(3.2, 2.4, 0.06), M.Neon, color, { CanCollide = false })
	L.box(m, "Slot", cf * CFrame.new(0, 2, -1.52), Vector3.new(1.6, 0.8, 0.08), M.Metal, Color3.fromRGB(20, 20, 22))
	local sign = L.box(m, "Sign", cf * CFrame.new(0, 9.4, -0.6), Vector3.new(4.6, 1.6, 0.25), M.Metal, Color3.fromRGB(30, 30, 34))
	L.label(sign, Enum.NormalId.Front, perkType, color:Lerp(Color3.new(1, 1, 1), 0.35))
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14
	light.Brightness = 1.4
	light.Parent = body
	m.PrimaryPart = body
	L.tag(m, "PerkMachine", { PerkType = perkType, Cost = cost, ZoneId = zoneId })
	return m
end

-- Small tagged interactable (sticky notes, panels, benches...).
function L.node(parent: Instance, name: string, cf: CFrame, size: Vector3, mat: Enum.Material, color: Color3, tag: string, attrs: { [string]: any }?): BasePart
	local p = L.box(parent, name, cf, size, mat, color)
	L.tag(p, tag, attrs)
	return p
end

function L.stickyNote(parent: Instance, cf: CFrame, tag: string, digitIndex: number, zoneId: string): BasePart
	local note = L.node(parent, tag, cf, Vector3.new(0.8, 0.05, 0.8), M.Fabric, Color3.fromRGB(232, 214, 92), tag, { DigitIndex = digitIndex, ZoneId = zoneId })
	note.CanCollide = false
	return note
end

-- Neon sign board (shop name) mounted on a facade. cf: centre, LookVector out of the facade.
function L.neonSign(parent: Instance, cf: CFrame, text: string, size: Vector2, color: Color3): BasePart
	local board = L.box(parent, "Sign_" .. text, cf, Vector3.new(size.X, size.Y, 0.4), M.Metal, Color3.fromRGB(34, 32, 36))
	L.label(board, Enum.NormalId.Front, text, color)
	L.box(parent, "SignTube", cf * CFrame.new(0, -size.Y / 2 - 0.15, -0.1), Vector3.new(size.X, 0.18, 0.18), M.Neon, color, { CanCollide = false })
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Front
	light.Color = color
	light.Range = 12
	light.Brightness = 1.2
	light.Parent = board
	return board
end

-- Invisible boundary wall (keeps players inside the playable area).
function L.bound(parent: Instance, a: Vector3, b: Vector3, height: number?)
	local len = (b - a).Magnitude
	L.box(parent, "Bound", L.frameAlong(a, b - a) * CFrame.new(len / 2, (height or 40) / 2, 0), Vector3.new(len, height or 40, 2), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanQuery = false })
end

-- ===== Layout helpers =====

-- Rotates everything in `model` about the vertical axis through `pivot` (degrees; + = counter-clockwise
-- seen from above, i.e. local +X turns toward -Z). Build axis-aligned around `pivot`, then call this.
function L.rotate(model: Model, pivot: Vector3, yawDeg: number)
	model.WorldPivot = CFrame.new(pivot)
	model:PivotTo(CFrame.new(pivot) * CFrame.Angles(0, math.rad(yawDeg), 0))
end

-- Solid raised ground: retaining-wall body from Y=0 up to `top`, with a walking skin on top.
-- cf: ground-level centre (may include yaw).
function L.pad(parent: Instance, name: string, cf: CFrame, size: Vector2, top: number, skinMat: Enum.Material?, skinColor: Color3?, bodyMat: Enum.Material?): Model
	local m = L.model(parent, name)
	local body = math.max(top - 0.3, 0.1)
	L.box(m, "Retaining", cf * CFrame.new(0, body / 2, 0), Vector3.new(size.X, body, size.Y), bodyMat or M.Concrete, L.C.concreteDark)
	L.box(m, "Skin", cf * CFrame.new(0, top - 0.15, 0), Vector3.new(size.X, 0.3, size.Y), skinMat or M.Concrete, skinColor or L.C.sidewalk)
	L.box(m, "Coping", cf * CFrame.new(0, top - 0.45, 0), Vector3.new(size.X + 0.6, 0.5, size.Y + 0.6), M.Concrete, L.C.concrete)
	return m
end

-- Walkable incline from `low` to `high` (centre points of each end; Y = surface height).
-- Solid down to Y=0 (wedge on top of a foundation block when low.Y > 0).
function L.ramp(parent: Instance, name: string, low: Vector3, high: Vector3, width: number, mat: Enum.Material?, color: Color3?): Model
	local m = L.model(parent, name)
	local flatLow, flatHigh = Vector3.new(low.X, 0, low.Z), Vector3.new(high.X, 0, high.Z)
	local run = (flatHigh - flatLow).Magnitude
	local rise = high.Y - low.Y
	local mid = (flatLow + flatHigh) / 2
	local facing = CFrame.lookAt(mid, mid + (flatLow - flatHigh)) -- local +Z points at the high end
	local wedge = Instance.new("WedgePart")
	wedge.Name = "Incline"
	wedge.Anchored = true
	wedge.Size = Vector3.new(width, math.max(rise, 0.1), run)
	wedge.CFrame = facing * CFrame.new(0, low.Y + rise / 2, 0)
	wedge.Material = mat or M.Asphalt
	wedge.Color = color or L.C.asphalt
	wedge.Parent = m
	if low.Y > 0.05 then
		L.box(m, "Foundation", facing * CFrame.new(0, low.Y / 2, 0), Vector3.new(width, low.Y, run), M.Concrete, L.C.concreteDark)
	end
	return m
end

-- Stone staircase from `low` to `high` (end centres; Y = surface). Every step is solid to Y=0, with
-- stepped cheek walls on both sides. Risers are ~1 stud so players walk up without jumping.
-- cheekSides: which sides get cheek walls ({-1,1} default; -1 = left / +1 = right looking uphill).
function L.stairs(parent: Instance, name: string, low: Vector3, high: Vector3, width: number, mat: Enum.Material?, color: Color3?, cheekSides: { number }?): Model
	local m = L.model(parent, name)
	local flatLow, flatHigh = Vector3.new(low.X, 0, low.Z), Vector3.new(high.X, 0, high.Z)
	local run = (flatHigh - flatLow).Magnitude
	local rise = high.Y - low.Y
	local n = math.max(1, math.ceil(math.abs(rise) / 1))
	local stepRun = run / n
	local facing = CFrame.lookAt(flatLow, flatHigh) -- -Z points uphill
	for i = 1, n do
		local y = low.Y + rise * i / n
		local center = facing * CFrame.new(0, 0, -(i - 0.5) * stepRun)
		L.box(m, "Step", center * CFrame.new(0, y / 2, 0), Vector3.new(width, y, stepRun + 0.02), mat or M.Slate, color or Color3.fromRGB(104, 100, 96))
		for _, side in cheekSides or { -1, 1 } do
			L.box(m, "Cheek", center * CFrame.new(side * (width / 2 + 0.6), (y + 3) / 2, 0), Vector3.new(1.2, y + 3, stepRun + 0.02), M.Cobblestone, Color3.fromRGB(94, 92, 90))
		end
	end
	return m
end

-- Chain-link fence along a line (visual edge of the playable area).
function L.fence(parent: Instance, a: Vector3, b: Vector3)
	local len = (b - a).Magnitude
	if len < 1 then
		return
	end
	local base = L.frameAlong(a, b - a)
	L.box(parent, "FenceMesh", base * CFrame.new(len / 2, 4, 0), Vector3.new(len, 7, 0.15), M.DiamondPlate, Color3.fromRGB(120, 124, 126), { Transparency = 0.55 })
	L.box(parent, "FenceRail", base * CFrame.new(len / 2, 7.6, 0), Vector3.new(len, 0.25, 0.25), M.Metal, L.C.metal)
	L.box(parent, "FenceFooting", base * CFrame.new(len / 2, 0.4, 0), Vector3.new(len, 0.8, 0.8), M.Concrete, L.C.concreteDark)
	local x = 0
	while x <= len do
		L.box(parent, "FencePost", base * CFrame.new(x, 3.9, 0), Vector3.new(0.35, 7.8, 0.35), M.Metal, L.C.metal)
		x += 8
	end
end

-- Closed polygon of PlayerBound walls (points: {Vector3} with Y = base height of each vertex).
function L.boundary(parent: Instance, points: { Vector3 }, height: number?)
	for i = 1, #points do
		local a, b = points[i], points[i % #points + 1]
		local base = math.min(a.Y, b.Y)
		local len = (Vector3.new(b.X, 0, b.Z) - Vector3.new(a.X, 0, a.Z)).Magnitude
		local cf = L.frameAlong(Vector3.new(a.X, base, a.Z), Vector3.new(b.X - a.X, 0, b.Z - a.Z))
		local h = height or 60
		local wall = L.box(parent, "Bound", cf * CFrame.new(len / 2, h / 2 - 2, 0), Vector3.new(len, h, 2), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanQuery = false })
		L.tag(wall, "PlayerBound", { BlocksZombies = true })
	end
end

-- Exterior sign naming a building (matches the tactical map labels).
function L.nameSign(parent: Instance, cf: CFrame, text: string, width: number, color: Color3?): BasePart
	return L.neonSign(parent, cf, text, Vector2.new(width, math.clamp(width / 7, 1.6, 3.4)), color or Color3.fromRGB(236, 220, 180))
end

-- Terrain helpers. Smooth terrain renders its surface ~2 studs above a 4-aligned fill boundary
-- (measured: a fill topping out at Y=0 gives a walkable surface at Y=2), so every fill is shifted
-- down by TERRAIN_OFFSET: pass the *surface* height you want and the terrain lands there.
L.TERRAIN_OFFSET = 2
function L.terrainBox(minV: Vector3, maxV: Vector3, material: Enum.Material)
	local shift = Vector3.new(0, L.TERRAIN_OFFSET, 0)
	workspace.Terrain:FillBlock(CFrame.new((minV + maxV) / 2 - shift), maxV - minV, material)
end
function L.terrainWedge(cf: CFrame, size: Vector3, material: Enum.Material)
	workspace.Terrain:FillWedge(cf - Vector3.new(0, L.TERRAIN_OFFSET, 0), size, material)
end

L.M = M

-- =====================================================================================
-- Port Saltmarrow additions
-- =====================================================================================

L.QUAY_Y = 4 -- harbour front
L.ROW_Y = 14 -- Lantern Row terrace
L.HEAD_Y = 34 -- Beacon Head
L.ZONES = { "1", "2", "3", "4", "5", "6" }

-- Harbour-town palette: weathered paint, tarred timber, salt-stained stone.
L.H = {
	oxblood = Color3.fromRGB(118, 58, 52),
	mustard = Color3.fromRGB(176, 146, 78),
	slateBlue = Color3.fromRGB(84, 104, 122),
	seaGreen = Color3.fromRGB(88, 122, 108),
	cream = Color3.fromRGB(204, 196, 176),
	whitewash = Color3.fromRGB(214, 212, 204),
	tar = Color3.fromRGB(42, 38, 36),
	driftwood = Color3.fromRGB(128, 116, 100),
	deck = Color3.fromRGB(112, 96, 78),
	stone = Color3.fromRGB(118, 116, 112),
	stoneDark = Color3.fromRGB(84, 84, 86),
	iron = Color3.fromRGB(46, 48, 52),
	rope = Color3.fromRGB(170, 150, 110),
	buoy = Color3.fromRGB(204, 96, 50),
	net = Color3.fromRGB(66, 96, 92),
	brass = Color3.fromRGB(176, 142, 74),
	roofSlate = Color3.fromRGB(58, 62, 70),
	roofTile = Color3.fromRGB(112, 66, 54),
	storm = Color3.fromRGB(120, 220, 235), -- stormglass glow (quest colour)
}

-- Cylinder whose axis runs along cf's Y axis.
function L.cyl(parent: Instance, name: string, cf: CFrame, diameter: number, length: number, mat: Enum.Material, color: Color3, extra: { [string]: any }?): BasePart
	local props: { [string]: any } = {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(length, diameter, diameter),
		CFrame = cf * CFrame.Angles(0, 0, math.rad(90)),
		Material = mat,
		Color = color,
		Parent = parent,
	}
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	return L.part(props)
end

function L.ball(parent: Instance, name: string, pos: Vector3, diameter: number, mat: Enum.Material, color: Color3, extra: { [string]: any }?): BasePart
	local props: { [string]: any } = { Name = name, Shape = Enum.PartType.Ball, Size = Vector3.one * diameter, CFrame = CFrame.new(pos), Material = mat, Color = color, Parent = parent }
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	return L.part(props)
end

function L.wedge(parent: Instance, name: string, cf: CFrame, size: Vector3, mat: Enum.Material, color: Color3): BasePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Material = mat
	w.Color = color
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = parent
	return w
end

-- Pitched (gable) roof. cf: centre of the footprint at eave height, ridge runs along cf's X axis.
-- size: X = length along the ridge, Y = span across it.
function L.gable(parent: Instance, name: string, cf: CFrame, size: Vector2, pitch: number, mat: Enum.Material?, color: Color3?, overhang: number?): Model
	local m = L.model(parent, name)
	local ov = overhang or 1.2
	local len, span = size.X + ov * 2, size.Y + ov * 2
	local material, col = mat or M.Slate, color or L.H.roofSlate
	-- a WedgePart is tall at its local +Z end
	L.wedge(m, "SlopeN", cf * CFrame.new(0, pitch / 2, -span / 4), Vector3.new(len, pitch, span / 2), material, col)
	L.wedge(m, "SlopeS", cf * CFrame.new(0, pitch / 2, span / 4) * CFrame.Angles(0, math.pi, 0), Vector3.new(len, pitch, span / 2), material, col)
	L.box(m, "Ridge", cf * CFrame.new(0, pitch + 0.1, 0), Vector3.new(len + 0.4, 0.5, 0.9), M.Metal, L.H.iron)
	for _, s in { -1, 1 } do
		L.box(m, "Fascia", cf * CFrame.new(0, 0.1, s * (span / 2 - 0.15)), Vector3.new(len, 0.7, 0.4), M.WoodPlanks, L.H.tar)
	end
	return m
end

function L.chimney(parent: Instance, pos: Vector3, height: number, smoking: boolean?)
	L.box(parent, "Chimney", CFrame.new(pos + Vector3.new(0, height / 2, 0)), Vector3.new(3, height, 3), M.Brick, L.C.brickDark)
	L.box(parent, "ChimneyCap", CFrame.new(pos + Vector3.new(0, height + 0.3, 0)), Vector3.new(3.8, 0.6, 3.8), M.Concrete, L.C.concreteDark)
	local pot = L.cyl(parent, "ChimneyPot", CFrame.new(pos + Vector3.new(0, height + 1.4, 0)), 1.4, 1.8, M.Brick, L.H.roofTile)
	if smoking then
		L.smoke(pot, 3, false)
	end
end

-- Post-and-rail railing from a to b (base points). style "wood" (default) or "iron".
function L.railing(parent: Instance, a: Vector3, b: Vector3, style: string?, height: number?)
	local len = (b - a).Magnitude
	if len < 0.5 then
		return
	end
	local base = L.frameAlong(a, b - a)
	local h = height or 3.4
	local iron = style == "iron"
	local mat, col = if iron then M.Metal else M.WoodPlanks, if iron then L.H.iron else L.H.driftwood
	local n = math.max(1, math.round(len / 6))
	for i = 0, n do
		L.box(parent, "RailPost", base * CFrame.new(len * i / n, h / 2, 0), Vector3.new(if iron then 0.3 else 0.6, h, if iron then 0.3 else 0.6), mat, col)
	end
	L.box(parent, "RailTop", base * CFrame.new(len / 2, h, 0), Vector3.new(len, if iron then 0.25 else 0.45, if iron then 0.4 else 0.8), mat, col)
	L.box(parent, "RailMid", base * CFrame.new(len / 2, h * 0.5, 0), Vector3.new(len, 0.25, 0.25), mat, col)
	if iron then
		local x = 1
		while x < len do
			L.box(parent, "RailBar", base * CFrame.new(x, h / 2, 0), Vector3.new(0.14, h, 0.14), mat, col)
			x += 1.5
		end
	end
end

-- Cast-iron mooring bollard.
function L.bollard(parent: Instance, pos: Vector3)
	L.cyl(parent, "Bollard", CFrame.new(pos + Vector3.new(0, 1, 0)), 1.5, 2, M.Metal, L.H.iron)
	L.cyl(parent, "BollardCap", CFrame.new(pos + Vector3.new(0, 2.15, 0)), 2.2, 0.5, M.Metal, L.H.iron)
end

-- Sagging rope between two points (3 straight segments).
function L.rope(parent: Instance, a: Vector3, b: Vector3, sag: number?, thickness: number?)
	local s = sag or 1
	local p1 = a:Lerp(b, 1 / 3) - Vector3.new(0, s, 0)
	local p2 = a:Lerp(b, 2 / 3) - Vector3.new(0, s, 0)
	local t = thickness or 0.22
	for _, seg in { { a, p1 }, { p1, p2 }, { p2, b } } do
		local d = seg[2] - seg[1]
		L.box(parent, "Rope", CFrame.lookAt((seg[1] + seg[2]) / 2, seg[2]), Vector3.new(t, t, d.Magnitude + 0.1), M.Fabric, L.H.rope, { CanCollide = false })
	end
end

-- Row of bollards with rope strung between them along a quay edge.
function L.bollardRow(parent: Instance, a: Vector3, b: Vector3, spacing: number?)
	local len = (b - a).Magnitude
	local n = math.max(1, math.round(len / (spacing or 14)))
	local prev: Vector3? = nil
	for i = 0, n do
		local p = a:Lerp(b, i / n)
		L.bollard(parent, p)
		if prev then
			L.rope(parent, prev + Vector3.new(0, 1.9, 0), p + Vector3.new(0, 1.9, 0), 0.9)
		end
		prev = p
	end
end

-- Harbour lamp post: iron column with a glazed lantern. shadows: only on hero lamps (cost).
function L.lantern(parent: Instance, pos: Vector3, shadows: boolean?, height: number?): Model
	local m = L.model(parent, "Lantern")
	local h = height or 12
	L.box(m, "Base", CFrame.new(pos + Vector3.new(0, 0.6, 0)), Vector3.new(1.6, 1.2, 1.6), M.Metal, L.H.iron)
	L.cyl(m, "Column", CFrame.new(pos + Vector3.new(0, h / 2, 0)), 0.5, h, M.Metal, L.H.iron)
	L.box(m, "Yoke", CFrame.new(pos + Vector3.new(0, h * 0.82, 0)), Vector3.new(2.6, 0.2, 0.2), M.Metal, L.H.iron)
	local glass = L.box(m, "Glass", CFrame.new(pos + Vector3.new(0, h + 0.9, 0)), Vector3.new(1.3, 1.8, 1.3), M.Neon, L.C.lampWarm, { CanCollide = false, Transparency = 0.15 })
	L.box(m, "Cap", CFrame.new(pos + Vector3.new(0, h + 2, 0)), Vector3.new(1.9, 0.4, 1.9), M.Metal, L.H.iron)
	L.box(m, "Finial", CFrame.new(pos + Vector3.new(0, h + 2.5, 0)), Vector3.new(0.4, 0.6, 0.4), M.Metal, L.H.iron)
	local light = Instance.new("PointLight")
	light.Color = L.C.lampWarm
	light.Range = 34
	light.Brightness = 1.5
	light.Shadows = shadows == true
	light.Parent = glass
	return m
end

-- Bracket lantern on a facade. cf: wall surface point, LookVector out of the wall.
function L.wallLamp(parent: Instance, cf: CFrame, color: Color3?)
	L.box(parent, "LampBracket", cf * CFrame.new(0, 0.6, -0.8), Vector3.new(0.2, 0.2, 1.6), M.Metal, L.H.iron)
	local glass = L.box(parent, "LampGlass", cf * CFrame.new(0, 0, -1.4), Vector3.new(0.8, 1.1, 0.8), M.Neon, color or L.C.lampWarm, { CanCollide = false })
	L.box(parent, "LampHood", cf * CFrame.new(0, 0.7, -1.4), Vector3.new(1.2, 0.25, 1.2), M.Metal, L.H.iron)
	local light = Instance.new("PointLight")
	light.Color = color or L.C.lampWarm
	light.Range = 20
	light.Brightness = 1.1
	light.Parent = glass
end

-- One wooden fish crate (banded box). cf = centre of its base.
function L.crate(parent: Instance, cf: CFrame, size: number?, color: Color3?)
	local s = size or 3
	L.box(parent, "Crate", cf * CFrame.new(0, s / 2, 0), Vector3.new(s, s, s), M.WoodPlanks, color or L.C.wood)
	for _, y in { 0.2, s - 0.2 } do
		L.box(parent, "CrateBand", cf * CFrame.new(0, y, 0), Vector3.new(s + 0.2, 0.3, s + 0.2), M.WoodPlanks, L.C.woodDark)
	end
end

-- Loose stack of crates around cf (n crates, pyramid-ish, seeded).
function L.crates(parent: Instance, cf: CFrame, n: number, size: number?): Model
	local m = L.model(parent, "CrateStack")
	local s = size or 3
	local r = L.rng
	local perRow = math.max(1, math.ceil(math.sqrt(n)))
	local placed, layer = 0, 0
	while placed < n do
		local count = math.max(1, perRow - layer)
		for i = 1, count do
			if placed >= n then
				break
			end
			local x = (i - (count + 1) / 2) * (s + 0.25)
			L.crate(m, cf * CFrame.new(x + r:NextNumber(-0.2, 0.2), layer * s, r:NextNumber(-0.3, 0.3)) * CFrame.Angles(0, r:NextNumber(-0.25, 0.25), 0), s, L.C.wood:Lerp(L.H.driftwood, r:NextNumber()))
			placed += 1
		end
		layer += 1
	end
	return m
end

-- Cask with iron hoops. cf = centre of its base.
function L.barrel(parent: Instance, cf: CFrame, color: Color3?)
	L.cyl(parent, "Barrel", cf * CFrame.new(0, 1.75, 0), 2.6, 3.5, M.WoodPlanks, color or L.C.woodDark)
	for _, y in { 0.7, 2.8 } do
		L.cyl(parent, "Hoop", cf * CFrame.new(0, y, 0), 2.75, 0.25, M.Metal, L.H.iron)
	end
end

function L.barrels(parent: Instance, cf: CFrame, n: number): Model
	local m = L.model(parent, "Barrels")
	local r = L.rng
	for i = 1, n do
		local ang = i * 2.4
		local rad = if i == 1 then 0 else 1.6 + 0.9 * math.sqrt(i)
		L.barrel(m, cf * CFrame.new(math.cos(ang) * rad, 0, math.sin(ang) * rad), if r:NextNumber() < 0.3 then L.H.oxblood:Lerp(L.C.woodDark, 0.5) else nil)
	end
	return m
end

-- Lobster pot: slatted frame with netting. cf = centre of its base.
function L.pot(parent: Instance, cf: CFrame)
	L.box(parent, "PotBase", cf * CFrame.new(0, 0.15, 0), Vector3.new(3, 0.3, 2), M.WoodPlanks, L.H.driftwood)
	L.box(parent, "PotNet", cf * CFrame.new(0, 0.95, 0), Vector3.new(2.8, 1.3, 1.8), M.DiamondPlate, L.H.net, { Transparency = 0.35 })
	for _, x in { -1.4, 0, 1.4 } do
		L.box(parent, "PotHoop", cf * CFrame.new(x, 0.95, 0), Vector3.new(0.18, 1.5, 2), M.WoodPlanks, L.H.driftwood)
	end
end

function L.pots(parent: Instance, cf: CFrame, n: number): Model
	local m = L.model(parent, "LobsterPots")
	local r = L.rng
	local cols = math.max(1, math.ceil(n / 2))
	for i = 0, n - 1 do
		local col, lvl = i % cols, i // cols
		L.pot(m, cf * CFrame.new(col * 3.2 - (cols - 1) * 1.6, lvl * 1.7, r:NextNumber(-0.2, 0.2)) * CFrame.Angles(0, r:NextNumber(-0.12, 0.12), 0))
	end
	return m
end

function L.ropeCoil(parent: Instance, pos: Vector3)
	L.cyl(parent, "RopeCoil", CFrame.new(pos + Vector3.new(0, 0.3, 0)), 3, 0.6, M.Fabric, L.H.rope)
	L.cyl(parent, "RopeCoilTop", CFrame.new(pos + Vector3.new(0, 0.8, 0)), 2.1, 0.5, M.Fabric, L.H.rope:Lerp(Color3.new(0, 0, 0), 0.15))
end

-- Heap of fishing net with floats.
function L.netPile(parent: Instance, pos: Vector3, scale: number?): Model
	local m = L.model(parent, "NetPile")
	local s = scale or 1
	local r = L.rng
	for _ = 1, 5 do
		local d = r:NextNumber(2.4, 4) * s
		L.ball(m, "Net", pos + Vector3.new(r:NextNumber(-2, 2) * s, d * 0.3, r:NextNumber(-2, 2) * s), d, M.Fabric, L.H.net:Lerp(Color3.new(0, 0, 0), r:NextNumber(0, 0.25)))
	end
	for _ = 1, 4 do
		L.ball(m, "Float", pos + Vector3.new(r:NextNumber(-3, 3) * s, 1.2 * s + r:NextNumber(0, 0.8), r:NextNumber(-3, 3) * s), 0.9, M.Plastic, L.H.buoy, { CanCollide = false })
	end
	return m
end

-- Nets hung to dry on a timber rack. a -> b = rack line (base points).
function L.netRack(parent: Instance, a: Vector3, b: Vector3)
	local len = (b - a).Magnitude
	local base = L.frameAlong(a, b - a)
	for _, x in { 0, len } do
		L.box(parent, "RackPost", base * CFrame.new(x, 4, 0), Vector3.new(0.6, 8, 0.6), M.WoodPlanks, L.H.tar)
	end
	L.box(parent, "RackBeam", base * CFrame.new(len / 2, 7.8, 0), Vector3.new(len + 1, 0.5, 0.5), M.WoodPlanks, L.H.tar)
	L.box(parent, "HungNet", base * CFrame.new(len / 2, 4.6, 0), Vector3.new(len - 1, 6, 0.2), M.DiamondPlate, L.H.net, { Transparency = 0.4, CanCollide = false })
	local x = 1.5
	while x < len - 1 do
		L.ball(parent, "Float", (base * CFrame.new(x, 7.3, 0)).Position, 0.8, M.Plastic, L.H.buoy, { CanCollide = false })
		x += 3
	end
end

-- Timber pier / jetty deck from a to b (centre line, Y = deck surface) on tarred pilings.
function L.pier(parent: Instance, name: string, a: Vector3, b: Vector3, width: number): Model
	local m = L.model(parent, name)
	local len = (b - a).Magnitude
	local base = L.frameAlong(a, b - a)
	local y = a.Y
	L.box(m, "Deck", base * CFrame.new(len / 2, -0.4, 0), Vector3.new(len, 0.8, width), M.WoodPlanks, L.H.deck)
	L.box(m, "Substructure", base * CFrame.new(len / 2, -1.6, 0), Vector3.new(len - 2, 1.6, width - 4), M.WoodPlanks, L.H.tar)
	local x = 4
	while x < len do
		L.box(m, "Seam", base * CFrame.new(x, 0.01, 0), Vector3.new(0.15, 0.04, width - 0.6), M.WoodPlanks, L.H.tar, { CanCollide = false })
		x += 4
	end
	for _, side in { -1, 1 } do
		L.box(m, "EdgeBeam", base * CFrame.new(len / 2, 0.35, side * (width / 2 - 0.5)), Vector3.new(len, 0.7, 1), M.WoodPlanks, L.H.tar)
	end
	local n = math.max(1, math.round(len / 14))
	for i = 0, n do
		for _, side in { -1, 1 } do
			L.cyl(m, "Piling", base * CFrame.new(len * i / n, (2.4 - y - 14) / 2, side * (width / 2 + 0.2)), 1.8, y + 14 + 2.4, M.WoodPlanks, L.H.tar)
			L.cyl(m, "PilingCap", base * CFrame.new(len * i / n, 2.5, side * (width / 2 + 0.2)), 2.1, 0.3, M.Metal, L.H.iron)
		end
		if width > 20 then
			L.cyl(m, "Piling", base * CFrame.new(len * i / n, (-y - 14 - 0.8) / 2, 0), 1.8, y + 14 - 0.8, M.WoodPlanks, L.H.tar)
		end
	end
	return m
end

-- Fishing boat. cf: waterline centre, LookVector toward the bow.
export type BoatOpts = { length: number?, beam: number?, color: Color3?, cabin: boolean?, mast: boolean?, lit: boolean?, name: string? }
function L.boat(parent: Instance, o: BoatOpts, cf: CFrame): Model
	local m = L.model(parent, o.name or "Boat")
	local len, beam = o.length or 44, o.beam or 14
	local bow = len * 0.28
	local free, draft = 3.2, 2.5
	local hullH = free + draft
	local col = o.color or L.H.slateBlue
	local hullZ = bow / 2
	local hullLen = len - bow
	L.box(m, "Hull", cf * CFrame.new(0, free - hullH / 2, hullZ), Vector3.new(beam, hullH, hullLen), M.WoodPlanks, col)
	L.box(m, "BootStripe", cf * CFrame.new(0, 0.3, hullZ), Vector3.new(beam + 0.1, 0.6, hullLen + 0.05), M.WoodPlanks, L.H.oxblood)
	L.box(m, "Deck", cf * CFrame.new(0, free + 0.05, hullZ), Vector3.new(beam - 0.8, 0.3, hullLen - 0.6), M.WoodPlanks, L.H.deck)
	-- pointed bow: two plan-view triangles
	local bz = -len / 2 + bow / 2
	L.wedge(m, "BowPort", cf * CFrame.new(-beam / 4, free - hullH / 2, bz) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(hullH, beam / 2, bow), M.WoodPlanks, col)
	L.wedge(m, "BowStarboard", cf * CFrame.new(beam / 4, free - hullH / 2, bz) * CFrame.Angles(0, 0, -math.pi / 2), Vector3.new(hullH, beam / 2, bow), M.WoodPlanks, col)
	for _, s in { -1, 1 } do
		L.box(m, "Bulwark", cf * CFrame.new(s * (beam / 2 - 0.2), free + 0.8, hullZ), Vector3.new(0.4, 1.6, hullLen), M.WoodPlanks, col:Lerp(Color3.new(1, 1, 1), 0.12))
		L.box(m, "RubRail", cf * CFrame.new(s * (beam / 2 + 0.1), free - 0.2, hullZ), Vector3.new(0.3, 0.4, hullLen), M.WoodPlanks, L.H.tar)
	end
	L.box(m, "Transom", cf * CFrame.new(0, free + 0.8, len / 2 - 0.2), Vector3.new(beam, 1.6, 0.4), M.WoodPlanks, col:Lerp(Color3.new(1, 1, 1), 0.12))
	if o.cabin ~= false then
		local cz = len * 0.12
		local cw, cl = beam * 0.62, len * 0.24
		L.box(m, "Wheelhouse", cf * CFrame.new(0, free + 3.2, cz), Vector3.new(cw, 6, cl), M.WoodPlanks, L.H.whitewash)
		L.box(m, "WheelhouseGlass", cf * CFrame.new(0, free + 4.6, cz), Vector3.new(cw + 0.1, 1.6, cl + 0.1), M.Glass, if o.lit then L.C.lampWarm else L.C.glass, { Transparency = if o.lit then 0.2 else 0.45, CanCollide = false })
		L.box(m, "WheelhouseRoof", cf * CFrame.new(0, free + 6.4, cz), Vector3.new(cw + 1.2, 0.4, cl + 1.6), M.WoodPlanks, L.H.tar)
		if o.lit then
			local lamp = L.box(m, "CabinLight", cf * CFrame.new(0, free + 5, cz), Vector3.new(0.5, 0.5, 0.5), M.Neon, L.C.lampWarm, { CanCollide = false, Transparency = 1 })
			local pl = Instance.new("PointLight")
			pl.Color = L.C.lampWarm
			pl.Range = 22
			pl.Brightness = 1.2
			pl.Parent = lamp
		end
	end
	if o.mast ~= false then
		local mz = -len * 0.12
		L.cyl(m, "Mast", cf * CFrame.new(0, free + 10, mz), 0.8, 20, M.WoodPlanks, L.H.driftwood)
		L.box(m, "Boom", cf * CFrame.new(0, free + 9, mz + 5) * CFrame.Angles(math.rad(-28), 0, 0), Vector3.new(0.5, 0.5, 14), M.WoodPlanks, L.H.driftwood)
		L.box(m, "CrossTree", cf * CFrame.new(0, free + 16, mz), Vector3.new(6, 0.3, 0.3), M.WoodPlanks, L.H.driftwood)
		L.ball(m, "MastLamp", (cf * CFrame.new(0, free + 20.4, mz)).Position, 0.8, M.Neon, Color3.fromRGB(255, 90, 70), { CanCollide = false })
	end
	L.cyl(m, "NetDrum", cf * CFrame.new(0, free + 1.6, len / 2 - 4) * CFrame.Angles(0, 0, math.rad(90)), 2.6, beam * 0.5, M.Fabric, L.H.net)
	L.crate(m, cf * CFrame.new(beam * 0.22, free + 0.2, len * 0.3), 2.2)
	L.crate(m, cf * CFrame.new(-beam * 0.2, free + 0.2, len * 0.27) * CFrame.Angles(0, 0.4, 0), 2.2)
	return m
end

-- Small rowing dinghy (decor). cf: centre at ground/waterline, LookVector to the bow.
function L.dinghy(parent: Instance, cf: CFrame, color: Color3?, upturned: boolean?)
	local m = L.model(parent, "Dinghy")
	local col = color or L.H.seaGreen
	local base = if upturned then cf * CFrame.new(0, 2.2, 0) * CFrame.Angles(0, 0, math.pi) else cf
	L.box(m, "Hull", base * CFrame.new(0, 0.9, 1.5), Vector3.new(5, 1.8, 9), M.WoodPlanks, col)
	L.wedge(m, "BowP", base * CFrame.new(-1.25, 0.9, -4.5) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(1.8, 2.5, 3), M.WoodPlanks, col)
	L.wedge(m, "BowS", base * CFrame.new(1.25, 0.9, -4.5) * CFrame.Angles(0, 0, -math.pi / 2), Vector3.new(1.8, 2.5, 3), M.WoodPlanks, col)
	if not upturned then
		L.box(m, "Well", base * CFrame.new(0, 1.7, 1.5), Vector3.new(4.2, 0.3, 8.2), M.WoodPlanks, L.H.tar)
		for _, z in { -0.5, 3.5 } do
			L.box(m, "Thwart", base * CFrame.new(0, 1.95, z), Vector3.new(4.6, 0.25, 1), M.WoodPlanks, L.H.driftwood)
		end
	end
end

-- Market stall with a striped canvas canopy. cf: ground centre, LookVector = customer side.
function L.stall(parent: Instance, cf: CFrame, color: Color3, goods: Color3?): Model
	local m = L.model(parent, "Stall")
	for _, p in { { -4, -2.5 }, { 4, -2.5 }, { -4, 2.5 }, { 4, 2.5 } } do
		L.box(m, "Post", cf * CFrame.new(p[1], 4, p[2]), Vector3.new(0.5, 8, 0.5), M.WoodPlanks, L.H.tar)
	end
	L.box(m, "Counter", cf * CFrame.new(0, 2.8, -1.6), Vector3.new(8.4, 0.5, 3.4), M.WoodPlanks, L.C.wood)
	L.box(m, "CounterFront", cf * CFrame.new(0, 1.4, -3.1), Vector3.new(8.4, 2.6, 0.3), M.WoodPlanks, L.C.woodDark)
	for i = -3, 3 do
		L.box(m, "Canopy", cf * CFrame.new(i * 1.3, 8.2, -0.4) * CFrame.Angles(math.rad(14), 0, 0), Vector3.new(1.3, 0.2, 7.4), M.Fabric, if i % 2 == 0 then color else L.H.cream)
	end
	local g = goods or Color3.fromRGB(150, 168, 176)
	for i = -1, 1 do
		L.box(m, "Tray", cf * CFrame.new(i * 2.6, 3.25, -1.6), Vector3.new(2.2, 0.4, 2.6), M.WoodPlanks, L.H.driftwood)
		L.box(m, "Goods", cf * CFrame.new(i * 2.6, 3.5, -1.6), Vector3.new(1.9, 0.3, 2.3), M.Ice, g:Lerp(Color3.new(1, 1, 1), 0.1 * (i + 1)))
	end
	L.crate(m, cf * CFrame.new(-2.5, 0, 1.6), 2.2)
	L.crate(m, cf * CFrame.new(1.8, 0, 1.4) * CFrame.Angles(0, 0.3, 0), 2.2)
	return m
end

-- Dressing behind a closed shop's glass so it never reads as an empty shell: counter, shelves and a
-- warm interior light. Same `center`/`size`/`front` as the L.shopfront call.
function L.shopInterior(m: Instance, center: Vector3, size: Vector2, front: string, lit: boolean?)
	local alongX = front == "N" or front == "S"
	local outward = ({ N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1), E = Vector3.new(1, 0, 0), W = Vector3.new(-1, 0, 0) })[front]
	local frontLen = if alongX then size.X else size.Y
	local depth = if alongX then size.Y else size.X
	local look = CFrame.lookAt(center, center + outward) -- -Z = toward the street
	L.box(m, "ShopCounter", look * CFrame.new(-frontLen * 0.18, 1.9, -depth * 0.1), Vector3.new(frontLen * 0.4, 3, 2.4), M.WoodPlanks, L.C.woodDark)
	L.box(m, "ShopCounterTop", look * CFrame.new(-frontLen * 0.18, 3.5, -depth * 0.1), Vector3.new(frontLen * 0.4 + 0.6, 0.3, 3), M.WoodPlanks, L.C.wood)
	L.box(m, "Till", look * CFrame.new(-frontLen * 0.3, 4.2, -depth * 0.1), Vector3.new(1.6, 1.2, 1.4), M.Metal, L.H.brass)
	for i, x in { -frontLen * 0.32, 0, frontLen * 0.32 } do
		L.box(m, "Shelf", look * CFrame.new(x, 4.4, depth / 2 - 2.2), Vector3.new(frontLen * 0.26, 8, 1.4), M.WoodPlanks, L.C.woodDark)
		for row = 1, 3 do
			L.box(m, "ShelfGoods", look * CFrame.new(x, 1.6 + row * 2, depth / 2 - 2.9), Vector3.new(frontLen * 0.22, 1.1, 0.5), M.Fabric, ({ L.H.mustard, L.H.slateBlue, L.H.oxblood })[(i + row) % 3 + 1])
		end
	end
	L.box(m, "DisplayTable", look * CFrame.new(frontLen * 0.2, 1.4, -depth / 2 + 3.4), Vector3.new(6, 2.4, 2.6), M.WoodPlanks, L.C.wood)
	if lit ~= false then
		local bulb = L.box(m, "ShopBulb", look * CFrame.new(0, 8.4, 0), Vector3.new(0.6, 0.6, 0.6), M.Neon, L.C.lampWarm, { CanCollide = false })
		local pl = Instance.new("PointLight")
		pl.Color = L.C.lampWarm
		pl.Range = math.max(frontLen, depth) * 0.8
		pl.Brightness = 0.9
		pl.Parent = bulb
	end
end

-- Hanging trade sign on an iron bracket. cf: wall surface point, LookVector out of the wall.
function L.hangSign(parent: Instance, cf: CFrame, text: string, color: Color3?)
	L.box(parent, "SignBracket", cf * CFrame.new(0, 1.6, -2.2), Vector3.new(0.25, 0.25, 4.4), M.Metal, L.H.iron)
	local board = L.box(parent, "HangSign_" .. text, cf * CFrame.new(0, 0, -2.6), Vector3.new(0.3, 2.6, 3.6), M.WoodPlanks, L.H.tar)
	L.label(board, Enum.NormalId.Left, text, color or L.H.cream, Enum.Font.Antique)
	L.label(board, Enum.NormalId.Right, text, color or L.H.cream, Enum.Font.Antique)
end

-- Painted timber name board on a facade (unlit, period lettering). cf: centre, LookVector out.
function L.board(parent: Instance, cf: CFrame, text: string, width: number, color: Color3?, back: Color3?): BasePart
	local h = math.clamp(width / 7, 1.6, 3.2)
	local b = L.box(parent, "Board_" .. text, cf, Vector3.new(width, h, 0.35), M.WoodPlanks, back or L.H.tar)
	L.box(parent, "BoardFrame", cf * CFrame.new(0, 0, 0.1), Vector3.new(width + 0.5, h + 0.5, 0.25), M.WoodPlanks, L.H.driftwood)
	L.label(b, Enum.NormalId.Front, text, color or L.H.cream, Enum.Font.Antique)
	return b
end

-- Street name finger-post.
function L.fingerPost(parent: Instance, pos: Vector3, toward: Vector3, text: string)
	L.cyl(parent, "PostPole", CFrame.new(pos + Vector3.new(0, 5, 0)), 0.45, 10, M.Metal, L.H.iron)
	local flat = Vector3.new(toward.X, pos.Y + 9, toward.Z)
	local cf = CFrame.lookAt(pos + Vector3.new(0, 9, 0), flat)
	local arm = L.box(parent, "Finger_" .. text, cf * CFrame.new(0, 0, -3), Vector3.new(0.25, 1.3, 6), M.WoodPlanks, L.H.whitewash)
	L.label(arm, Enum.NormalId.Left, text, L.H.tar, Enum.Font.Antique)
	L.label(arm, Enum.NormalId.Right, text, L.H.tar, Enum.Font.Antique)
end

-- Coastal rocks (irregular slate blocks).
function L.rocks(parent: Instance, pos: Vector3, n: number, scale: number?)
	local r = L.rng
	local s = scale or 1
	for _ = 1, n do
		local size = Vector3.new(r:NextNumber(4, 9), r:NextNumber(3, 7), r:NextNumber(4, 9)) * s
		L.box(parent, "Rock", CFrame.new(pos + Vector3.new(r:NextNumber(-6, 6) * s, size.Y * 0.25, r:NextNumber(-6, 6) * s)) * CFrame.Angles(r:NextNumber(-0.4, 0.4), r:NextNumber(0, 6.28), r:NextNumber(-0.4, 0.4)), size, M.Slate, L.H.stoneDark:Lerp(L.H.stone, r:NextNumber()))
	end
end

export type BarrierOpts = {
	signText: string?,
	requiredKey: string?,
	requiresPower: boolean?,
	doorLabel: string?,
}

local function buildBarrier(parent: Instance, name: string, cf: CFrame, width: number, signText: string, withHazardLamps: boolean): Model
	local m = L.model(parent, name)
	local blocker = L.box(m, "Blocker", cf * CFrame.new(0, 8, 0), Vector3.new(width, 16, 3), M.SmoothPlastic, Color3.new(0, 0, 0), { Transparency = 1, CanCollide = true })
	m.PrimaryPart = blocker
	local r = L.rng
	for _, s in { -1, 1 } do
		L.box(m, "GatePost", cf * CFrame.new(s * (width / 2 - 0.7), 5.5, 0), Vector3.new(1.4, 11, 1.4), M.WoodPlanks, L.H.tar)
		L.box(m, "PostCap", cf * CFrame.new(s * (width / 2 - 0.7), 11.2, 0), Vector3.new(1.9, 0.5, 1.9), M.Metal, L.H.iron)
		if withHazardLamps then
			local lamp = L.box(m, "HazardLamp", cf * CFrame.new(s * (width / 2 - 0.7), 12, 0), Vector3.new(0.9, 1.1, 0.9), M.Neon, Color3.fromRGB(255, 96, 60), { CanCollide = false })
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 96, 60)
			pl.Range = 14
			pl.Brightness = 1
			pl.Parent = lamp
		end
	end
	for i, y in { 1.2, 3.2, 5.2, 7.2 } do
		L.box(m, "Boom", cf * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(((i % 2) * 2 - 1) * 1.5)), Vector3.new(width - 1.6, 1.3, 0.9), M.WoodPlanks, if i % 2 == 0 then L.H.tar else L.C.woodDark)
	end
	local diag = math.sqrt((width - 3) ^ 2 + 36)
	L.box(m, "Brace1", cf * CFrame.new(0, 4.2, -0.5) * CFrame.Angles(0, 0, math.atan2(6, width - 3)), Vector3.new(diag, 0.7, 0.4), M.WoodPlanks, L.C.woodDark)
	L.box(m, "Brace2", cf * CFrame.new(0, 4.2, 0.5) * CFrame.Angles(0, 0, -math.atan2(6, width - 3)), Vector3.new(diag, 0.7, 0.4), M.WoodPlanks, L.C.woodDark)
	L.box(m, "Chain", cf * CFrame.new(0, 4.4, -0.75) * CFrame.Angles(0, 0, math.rad(8)), Vector3.new(math.min(width - 3, 9), 0.3, 0.3), M.Metal, L.H.iron)
	L.box(m, "Padlock", cf * CFrame.new(0, 3.8, -0.85), Vector3.new(0.9, 1.1, 0.4), M.Metal, L.H.brass)
	L.box(m, "DrapedNet", cf * CFrame.new(width * 0.18, 6.2, 0.6) * CFrame.Angles(math.rad(6), 0, math.rad(-4)), Vector3.new(width * 0.5, 4.5, 0.15), M.DiamondPlate, L.H.net, { Transparency = 0.4, CanCollide = false })
	L.crate(m, cf * CFrame.new(-width * 0.28, 0, 1.9) * CFrame.Angles(0, r:NextNumber(-0.4, 0.4), 0), 2.6)
	L.barrel(m, cf * CFrame.new(width * 0.3, 0, -2))
	local narrow = width < 8
	local signSize = if narrow then Vector3.new(math.max(3.4, width - 2.8), 1.6, 1.5) else Vector3.new(7, 2.2, 0.35)
	local signY = if narrow then 7.0 else 9.6
	local sign = L.box(m, "CostSign", cf * CFrame.new(0, signY, 0), signSize, M.WoodPlanks, L.H.tar)
	L.label(sign, Enum.NormalId.Front, signText, L.H.cream, Enum.Font.Antique)
	L.label(sign, Enum.NormalId.Back, signText, L.H.cream, Enum.Font.Antique)
	return m
end

-- Storm barrier across a gap: tarred timber booms chained between two posts, draped net, hazard lamps
-- and a price/requirement board. cf: centre on the ground, X axis runs across the gap. Tagged BuyableDoor.
function L.barrier(parent: Instance, name: string, cf: CFrame, width: number, cost: number, fromZone: string, toZone: string, opts: BarrierOpts?): Model
	local signText = if opts and opts.signText then opts.signText else tostring(cost)
	local m = buildBarrier(parent, name, cf, width, signText, true)
	L.tag(m, "BuyableDoor", {
		Cost = cost,
		FromZone = fromZone,
		ToZone = toZone,
		RequiredKey = opts and opts.requiredKey,
		RequiresPower = opts and opts.requiresPower,
		DoorLabel = opts and opts.doorLabel,
	})
	return m
end

-- Permanently sealed storm barricade sharing the barrier construction without BuyableDoor tagging.
function L.sealedBarrier(parent: Instance, name: string, cf: CFrame, width: number, signText: string?): Model
	return buildBarrier(parent, name, cf, width, signText or "STORM SEALED", false)
end

local KEY_FOB_COLORS: { [string]: Color3 } = {
	Key_Boatyard = L.H.seaGreen,
	Key_UpperLobby = L.H.oxblood,
	Key_Lighthouse = L.H.storm,
}

-- Sculpted ObjectiveKey pickup (ornate harbour key or heavy bolt cutters on a glowing brass-rimmed tray).
function L.objectiveKey(parent: Instance, name: string, cf: CFrame, keyId: string, labelText: string, zoneId: string): Model
	local m = L.model(parent, name)
	local host = L.box(m, "PromptHost", cf * CFrame.new(0, 0.7, 0), Vector3.new(2.2, 1.4, 2.2), M.SmoothPlastic, Color3.new(0, 0, 0), { Transparency = 1, CanCollide = false })
	m.PrimaryPart = host

	-- Brass-rimmed dark wood display tray
	L.box(m, "Tray", cf * CFrame.new(0, 0.06, 0), Vector3.new(2.0, 0.12, 1.4), M.WoodPlanks, L.C.woodDark, { CanCollide = false })
	L.box(m, "TrayInlay", cf * CFrame.new(0, 0.125, 0), Vector3.new(1.76, 0.02, 1.16), M.Fabric, L.H.tar, { CanCollide = false })
	for _, s in { -1, 1 } do
		L.box(m, "TrayTrim", cf * CFrame.new(0, 0.08, s * 0.72), Vector3.new(2.12, 0.14, 0.06), M.Metal, L.H.brass, { CanCollide = false })
		L.box(m, "TrayTrim", cf * CFrame.new(s * 1.02, 0.08, 0), Vector3.new(0.06, 0.14, 1.38), M.Metal, L.H.brass, { CanCollide = false })
	end

	-- Glowing neon rim + PointLight (kept active by INDOOR_LIGHTS)
	local glow = L.box(m, "GlowRing", cf * CFrame.new(0, 0.02, 0), Vector3.new(2.20, 0.03, 1.60), M.Neon, Color3.fromRGB(255, 212, 84), { CanCollide = false, Transparency = 0.15 })
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 212, 84)
	pl.Brightness = 1.8
	pl.Range = 14
	pl.Parent = glow

	-- Upright brass label plate (both Front and Back labeled so text is visible from either approach)
	local plate = L.box(m, "Plate", cf * CFrame.new(0, 0.55, -0.65), Vector3.new(2.0, 0.6, 0.12), M.Metal, L.H.brass, { CanCollide = false })
	L.label(plate, Enum.NormalId.Front, labelText, L.H.tar, Enum.Font.GothamBlack)
	L.label(plate, Enum.NormalId.Back, labelText, L.H.tar, Enum.Font.GothamBlack)
	for _, sx in { -0.65, 0.65 } do
		L.box(m, "PlatePost", cf * CFrame.new(sx, 0.20, -0.65), Vector3.new(0.10, 0.16, 0.10), M.Metal, L.H.brass, { CanCollide = false })
	end

	local cz = 0.10
	if keyId == "Key_Cannery" then
		-- Heavy Bolt Cutters
		L.box(m, "HandleL", cf * CFrame.new(-0.34, 0.20, cz - 0.14) * CFrame.Angles(0, math.rad(-14), 0), Vector3.new(0.86, 0.11, 0.12), M.SmoothPlastic, L.H.oxblood, { CanCollide = false })
		L.box(m, "HandleR", cf * CFrame.new(-0.34, 0.20, cz + 0.14) * CFrame.Angles(0, math.rad(14), 0), Vector3.new(0.86, 0.11, 0.12), M.SmoothPlastic, L.H.oxblood, { CanCollide = false })
		L.box(m, "ShankL", cf * CFrame.new(0.14, 0.20, cz - 0.04) * CFrame.Angles(0, math.rad(-10), 0), Vector3.new(0.24, 0.09, 0.09), M.Metal, L.H.iron, { CanCollide = false })
		L.box(m, "ShankR", cf * CFrame.new(0.14, 0.20, cz + 0.04) * CFrame.Angles(0, math.rad(10), 0), Vector3.new(0.24, 0.09, 0.09), M.Metal, L.H.iron, { CanCollide = false })
		L.cyl(m, "Pivot", cf * CFrame.new(0.26, 0.21, cz), 0.24, 0.16, M.Metal, L.H.brass, { CanCollide = false })
		L.box(m, "JawL", cf * CFrame.new(0.50, 0.20, cz - 0.07) * CFrame.Angles(0, math.rad(-14), 0), Vector3.new(0.46, 0.11, 0.11), M.Metal, L.H.iron, { CanCollide = false })
		L.box(m, "JawR", cf * CFrame.new(0.50, 0.20, cz + 0.07) * CFrame.Angles(0, math.rad(14), 0), Vector3.new(0.46, 0.11, 0.11), M.Metal, L.H.iron, { CanCollide = false })
	else
		-- Ornate Harbour Key
		L.cyl(m, "KeyBow", cf * CFrame.new(-0.44, 0.19, cz), 0.56, 0.11, M.Metal, L.H.brass, { CanCollide = false })
		L.cyl(m, "KeyBowCore", cf * CFrame.new(-0.44, 0.19, cz), 0.26, 0.12, M.Fabric, L.H.tar, { CanCollide = false })
		L.cyl(m, "KeyCollar", cf * CFrame.new(-0.14, 0.20, cz) * CFrame.Angles(0, 0, math.rad(90)), 0.18, 0.08, M.Metal, L.H.brass, { CanCollide = false })
		L.cyl(m, "KeyStem", cf * CFrame.new(0.24, 0.20, cz) * CFrame.Angles(0, 0, math.rad(90)), 0.12, 0.84, M.Metal, L.H.brass, { CanCollide = false })
		L.ball(m, "KeyTip", (cf * CFrame.new(0.67, 0.20, cz)).Position, 0.15, M.Metal, L.H.brass, { CanCollide = false })
		L.box(m, "KeyBit1", cf * CFrame.new(0.41, 0.19, cz + 0.14), Vector3.new(0.11, 0.10, 0.24), M.Metal, L.H.brass, { CanCollide = false })
		L.box(m, "KeyBit2", cf * CFrame.new(0.57, 0.19, cz + 0.17), Vector3.new(0.12, 0.10, 0.30), M.Metal, L.H.brass, { CanCollide = false })
		L.box(m, "KeyWard", cf * CFrame.new(0.49, 0.19, cz + 0.20), Vector3.new(0.14, 0.09, 0.08), M.Metal, L.H.brass, { CanCollide = false })
		L.cyl(m, "FobRing", cf * CFrame.new(-0.71, 0.19, cz + 0.12), 0.14, 0.06, M.Metal, L.H.brass, { CanCollide = false })
		L.box(m, "KeyFob", cf * CFrame.new(-0.70, 0.19, cz + 0.28) * CFrame.Angles(0, math.rad(16), 0), Vector3.new(0.28, 0.08, 0.44), M.Fabric, KEY_FOB_COLORS[keyId] or L.H.seaGreen, { CanCollide = false })
	end

	L.tag(m, "ObjectiveKey", { KeyId = keyId, Label = labelText, ZoneId = zoneId })
	return m
end

-- Zombie spawn for decks and quays: splintered planks, kelp and a wet patch ("they climb from the sea").
function L.seaSpawn(parent: Instance, name: string, pos: Vector3, zoneId: string): BasePart
	local r = L.rng
	L.box(parent, "WetPatch", CFrame.new(pos + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, r:NextNumber(0, 6.28), 0), Vector3.new(7, 0.05, 6), M.Slate, Color3.fromRGB(28, 34, 36), { CanCollide = false, Transparency = 0.25 })
	for _ = 1, 5 do
		L.box(parent, "BrokenPlank", CFrame.new(pos + Vector3.new(r:NextNumber(-2.5, 2.5), 0.3, r:NextNumber(-2.5, 2.5))) * CFrame.Angles(r:NextNumber(-0.3, 0.3), r:NextNumber(0, 6.28), r:NextNumber(0.1, 0.5)), Vector3.new(r:NextNumber(2, 4), 0.3, 0.8), M.WoodPlanks, L.H.tar, { CanCollide = false })
	end
	for _ = 1, 3 do
		L.box(parent, "Kelp", CFrame.new(pos + Vector3.new(r:NextNumber(-2.5, 2.5), 0.12, r:NextNumber(-2.5, 2.5))) * CFrame.Angles(0, r:NextNumber(0, 6.28), 0), Vector3.new(3.4, 0.2, 0.7), M.Grass, Color3.fromRGB(48, 70, 46), { CanCollide = false })
	end
	local spawn = L.box(parent, name, CFrame.new(pos + Vector3.new(0, 3, 0)), Vector3.new(4, 1, 4), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanCollide = false, CanQuery = false })
	L.tag(spawn, "ZombieSpawn", { ZoneId = zoneId, Zone = zoneId, Kind = "Ground" })
	return spawn
end

-- Table with two benches for interiors.
function L.tableSet(parent: Instance, cf: CFrame)
	L.box(parent, "TableTop", cf * CFrame.new(0, 2.9, 0), Vector3.new(6, 0.4, 3.4), M.WoodPlanks, L.C.wood)
	for _, p in { { -2.5, -1.2 }, { 2.5, -1.2 }, { -2.5, 1.2 }, { 2.5, 1.2 } } do
		L.box(parent, "TableLeg", cf * CFrame.new(p[1], 1.35, p[2]), Vector3.new(0.4, 2.7, 0.4), M.WoodPlanks, L.C.woodDark)
	end
	for _, z in { -2.8, 2.8 } do
		L.box(parent, "Bench", cf * CFrame.new(0, 1.6, z), Vector3.new(5.6, 0.35, 1.3), M.WoodPlanks, L.C.woodDark)
		for _, x in { -2.3, 2.3 } do
			L.box(parent, "BenchLeg", cf * CFrame.new(x, 0.8, z), Vector3.new(0.35, 1.5, 1.1), M.WoodPlanks, L.C.woodDark)
		end
	end
end

-- Hanging lamp for interiors. pos = ceiling point.
function L.hangLamp(parent: Instance, pos: Vector3, drop: number?, color: Color3?, range: number?)
	local d = drop or 3
	L.box(parent, "LampCord", CFrame.new(pos - Vector3.new(0, d / 2, 0)), Vector3.new(0.12, d, 0.12), M.Metal, L.H.iron, { CanCollide = false })
	local shade = L.box(parent, "LampShade", CFrame.new(pos - Vector3.new(0, d + 0.3, 0)), Vector3.new(1.6, 0.6, 1.6), M.Metal, L.H.iron, { CanCollide = false })
	L.box(parent, "LampBulb", CFrame.new(pos - Vector3.new(0, d + 0.7, 0)), Vector3.new(0.7, 0.4, 0.7), M.Neon, color or L.C.lampWarm, { CanCollide = false })
	local pl = Instance.new("PointLight")
	pl.Color = color or L.C.lampWarm
	pl.Range = range or 28
	pl.Brightness = 1.2
	pl.Shadows = true
	pl.Parent = shade
end

-- Dry-stone wall (low, capped). a -> b base points.
function L.stoneWall(parent: Instance, a: Vector3, b: Vector3, height: number?)
	local len = (b - a).Magnitude
	if len < 0.5 then
		return
	end
	local h = height or 3
	local base = L.frameAlong(a, b - a)
	L.box(parent, "StoneWall", base * CFrame.new(len / 2, h / 2, 0), Vector3.new(len, h, 1.6), M.Cobblestone, L.H.stone)
	L.box(parent, "StoneCap", base * CFrame.new(len / 2, h + 0.2, 0), Vector3.new(len + 0.3, 0.4, 2), M.Slate, L.H.stoneDark)
end

-- Generic tagged quest/interaction prop helpers reuse L.node.

-- =====================================================================================
-- Prop polish (2026-11-16): mesh props replace part-built placeholders. Later definitions win.
-- Synty meshes face -Z (checked in a test gallery), the same way CFrame.lookAt faces.
-- =====================================================================================

-- Synty mesh scaled so its bounding box fits inside `fit` (keeps proportions). cf = base centre.
function L.fitMesh(parent: Instance, pattern: string, cf: CFrame, fit: Vector3, name: string?): MeshPart?
	local src = L.findSynty(pattern)
	if not src then
		return nil
	end
	local k = math.min(fit.X / src.Size.X, fit.Y / src.Size.Y, fit.Z / src.Size.Z)
	return L.synty(parent, pattern, cf, { scale = k, name = name })
end

-- Spawn markers lie flat: scorch/crack streaks you walk over, not blocks you trip on.
function L.groundSpawn(parent: Instance, name: string, pos: Vector3, zoneId: string): BasePart
	local r = L.rng
	for _ = 1, 6 do
		L.box(parent, "Crack", CFrame.new(pos + Vector3.new(r:NextNumber(-2, 2), 0.04, r:NextNumber(-2, 2))) * CFrame.Angles(0, r:NextNumber(0, 6.28), 0), Vector3.new(r:NextNumber(2.5, 5), 0.06, r:NextNumber(0.25, 0.5)), M.Slate, Color3.fromRGB(30, 28, 28), { CanCollide = false, CastShadow = false })
	end
	local spawn = L.box(parent, name, CFrame.new(pos + Vector3.new(0, 3, 0)), Vector3.new(4, 1, 4), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanCollide = false, CanQuery = false })
	L.tag(spawn, "ZombieSpawn", { ZoneId = zoneId, Zone = zoneId, Kind = "Ground" })
	return spawn
end

function L.seaSpawn(parent: Instance, name: string, pos: Vector3, zoneId: string): BasePart
	local r = L.rng
	L.cyl(parent, "WetPatch", CFrame.new(pos + Vector3.new(0, 0.03, 0)), 7, 0.05, M.Slate, Color3.fromRGB(34, 40, 42), { CanCollide = false, Transparency = 0.3, CastShadow = false })
	for _ = 1, 4 do
		L.box(parent, "Kelp", CFrame.new(pos + Vector3.new(r:NextNumber(-2.5, 2.5), 0.08, r:NextNumber(-2.5, 2.5))) * CFrame.Angles(0, r:NextNumber(0, 6.28), 0), Vector3.new(3.4, 0.1, 0.5), M.Grass, Color3.fromRGB(48, 70, 46), { CanCollide = false, CastShadow = false })
	end
	local spawn = L.box(parent, name, CFrame.new(pos + Vector3.new(0, 3, 0)), Vector3.new(4, 1, 4), M.SmoothPlastic, Color3.new(), { Transparency = 1, CanCollide = false, CanQuery = false })
	L.tag(spawn, "ZombieSpawn", { ZoneId = zoneId, Zone = zoneId, Kind = "Ground" })
	return spawn
end

-- Wooden hand cart (mesh) with a load that sits inside it. kind: "fish" | "luggage".
function L.cart(parent: Instance, cf: CFrame, kind: string): Model
	local m = L.model(parent, "Cart")
	local tub = L.synty(m, "Prop_Minecart_02", cf, { scale = 1.1 })
	local top = if tub then tub.Size.Y * 0.62 else 2
	if kind == "luggage" then
		L.box(m, "Trunk", cf * CFrame.new(0, top + 0.7, 0.4), Vector3.new(2.6, 1.4, 3.4), M.Fabric, L.H.seaGreen)
		L.box(m, "TrunkStrap", cf * CFrame.new(0, top + 0.7, 0.4), Vector3.new(2.7, 1.45, 0.3), M.Fabric, L.H.tar)
		L.box(m, "Case", cf * CFrame.new(0.2, top + 1.8, -0.4) * CFrame.Angles(0, 0.3, 0), Vector3.new(2.2, 0.8, 1.5), M.Fabric, L.H.mustard)
		L.box(m, "CaseHandle", cf * CFrame.new(0.2, top + 2.3, -0.4) * CFrame.Angles(0, 0.3, 0), Vector3.new(0.7, 0.2, 0.15), M.Metal, L.H.brass)
	else
		L.fitMesh(m, "Prop_Crate_Wood_01", cf * CFrame.new(0, top, 0.9), Vector3.new(2.4, 2.4, 2.4), "FishBox")
		L.fitMesh(m, "Prop_Crate_Wood_03", cf * CFrame.new(0.1, top, -1.5) * CFrame.Angles(0, 0.3, 0), Vector3.new(2.2, 2.2, 2.2), "FishBox")
	end
	return m
end

-- Closed-shop dressing with real shop fittings: shelving along the back wall, a counter with a
-- till, a side shelf and a display table by the window, plus a warm ceiling light.
function L.shopInterior(m: Instance, center: Vector3, size: Vector2, front: string, lit: boolean?)
	local alongX = front == "N" or front == "S"
	local outward = ({ N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1), E = Vector3.new(1, 0, 0), W = Vector3.new(-1, 0, 0) })[front]
	local frontLen = if alongX then size.X else size.Y
	local depth = if alongX then size.Y else size.X
	local look = CFrame.lookAt(center, center + outward) -- -Z = toward the street
	local n = math.max(2, math.floor((frontLen - 8) / 9))
	for i = 1, n do
		local x = (i - (n + 1) / 2) * 9
		L.synty(m, "Prop_ShopInterior_Shelf_01", look * CFrame.new(x, 0, depth / 2 - 3.2), { scale = 1.5 })
	end
	L.synty(m, "Prop_ShopInterior_Desk_02", look * CFrame.new(-frontLen * 0.2, 0, 0), { scale = 1.4 })
	L.synty(m, "Prop_ShopInterior_Shelf_02", look * CFrame.new(frontLen / 2 - 3, 0, 0) * CFrame.Angles(0, math.rad(-90), 0), { scale = 1.6 })
	L.synty(m, "Prop_ShopInterior_Table_01", look * CFrame.new(frontLen * 0.22, 0, -depth / 2 + 5), { scale = 1.2 })
	L.synty(m, "Prop_PotPlant_02", look * CFrame.new(-frontLen / 2 + 3, 0, -depth / 2 + 3.5))
	if lit ~= false then
		L.hangLamp(m, (look * CFrame.new(0, 10.4, -depth / 4)).Position, 1.6, nil, math.max(frontLen, depth) * 0.8)
	end
end

-- Coastal rocks: cave-pack rock meshes instead of tilted boxes.
local ROCKS = { "Env_RockPile_Square_02", "Env_RockPile_Rounded_01", "Env_RockPile_Square_04", "Env_Rock_Flat_03", "Env_RockPile_Pillar_01" }
function L.rocks(parent: Instance, pos: Vector3, n: number, scale: number?)
	local r = L.rng
	local s = scale or 1
	for i = 1, n do
		local at = CFrame.new(pos + Vector3.new(r:NextNumber(-6, 6) * s, -0.6 * s, r:NextNumber(-6, 6) * s)) * CFrame.Angles(0, r:NextNumber(0, 6.28), 0)
		local rock = L.synty(parent, ROCKS[(i - 1) % #ROCKS + 1], at, { scale = s * r:NextNumber(0.9, 1.5), name = "Rock" })
		if rock then
			rock.TextureID = ""
			rock.Material = M.Slate
			rock.Color = L.H.stoneDark:Lerp(L.H.stone, r:NextNumber())
		end
	end
end

-- Abandoned car in its own paint (a charred shell read as "black cars"); some are on fire.
function L.wreck(parent: Instance, pattern: string, cf: CFrame, burning: boolean?): Model
	local m = L.model(parent, "Wreck")
	local car = L.synty(m, pattern, cf)
	if car then
		if burning then
			local emitter = L.box(m, "SmokeSource", car.CFrame * CFrame.new(0, car.Size.Y / 2, 0), Vector3.new(2, 0.2, 2), M.SmoothPlastic, Color3.new(0, 0, 0), { Transparency = 1, CanCollide = false, CanQuery = false })
			L.smoke(emitter, 6)
			L.fire(emitter, 6)
		end
	end
	return m
end

-- Lobster pot: a slatted wooden creel (the netted version read as a glass block).
function L.pot(parent: Instance, cf: CFrame)
	L.box(parent, "PotBase", cf * CFrame.new(0, 0.15, 0), Vector3.new(3, 0.3, 2), M.WoodPlanks, L.H.driftwood)
	L.box(parent, "PotCore", cf * CFrame.new(0, 0.9, 0), Vector3.new(2.6, 1.2, 1.6), M.Fabric, L.H.net:Lerp(Color3.new(0, 0, 0), 0.45))
	for _, x in { -1.4, -0.7, 0, 0.7, 1.4 } do
		L.box(parent, "PotHoop", cf * CFrame.new(x, 0.95, 0), Vector3.new(0.16, 1.5, 2), M.WoodPlanks, L.H.driftwood)
	end
	for _, z in { -0.95, 0.95 } do
		L.box(parent, "PotSlat", cf * CFrame.new(0, 1.2, z), Vector3.new(3, 0.16, 0.16), M.WoodPlanks, L.H.driftwood)
	end
	L.box(parent, "PotSlat", cf * CFrame.new(0, 1.66, 0), Vector3.new(3, 0.16, 0.16), M.WoodPlanks, L.H.driftwood)
end

-- Lamp glass: a warm amber pane rather than a blown-out white cube.
local AMBER = Color3.fromRGB(255, 176, 96)
local baseLantern, baseWallLamp = L.lantern, L.wallLamp
function L.lantern(parent: Instance, pos: Vector3, shadows: boolean?, height: number?): Model
	local m = baseLantern(parent, pos, shadows, height)
	local glass = m:FindFirstChild("Glass") :: BasePart
	glass.Size = Vector3.new(1, 1.5, 1)
	glass.Color = AMBER
	glass.Transparency = 0
	for _, dx in { -0.6, 0.6 } do
		for _, dz in { -0.6, 0.6 } do
			L.box(m, "Cage", glass.CFrame * CFrame.new(dx, 0, dz), Vector3.new(0.14, 1.9, 0.14), M.Metal, L.H.iron, { CanCollide = false })
		end
	end
	return m
end
function L.wallLamp(parent: Instance, cf: CFrame, color: Color3?)
	baseWallLamp(parent, cf, color or AMBER)
end

-- Loot / mystery box / ammo nodes: the tagged part stays (invisible, same footprint) and a real
-- chest or crate mesh is shown instead of a plain block.
local NODE_MESH = { LootChest = "Prop_Chest_03", MysteryBoxSpot = "Prop_Crate_Wood_05", AmmoCache = "Prop_Crate_Metal_01" }
local baseNode = L.node
function L.node(parent: Instance, name: string, cf: CFrame, size: Vector3, mat: Enum.Material, color: Color3, tag: string, attrs: { [string]: any }?): BasePart
	local p = baseNode(parent, name, cf, size, mat, color, tag, attrs)
	local pattern = NODE_MESH[tag]
	if pattern then
		-- turn the mesh so its long side follows the node's long side
		local turn = if size.Z > size.X then CFrame.Angles(0, math.rad(90), 0) else CFrame.new()
		local long, short = math.max(size.X, size.Z), math.min(size.X, size.Z)
		local mesh = L.fitMesh(p, pattern, cf * CFrame.new(0, -size.Y / 2, 0) * turn, Vector3.new(long, size.Y * 1.5, short), "Look")
		if mesh then
			p.Transparency = 1
			if tag == "LootChest" then
				L.fitMesh(p, "Prop_Chest_03_lid", mesh.CFrame * CFrame.new(0, mesh.Size.Y / 2, 0), Vector3.new(long, size.Y, short), "Lid")
			elseif tag == "AmmoCache" then
				local plate = L.box(p, "Stencil", cf * CFrame.new(0, size.Y / 2 + 0.3, 0) * CFrame.Angles(math.rad(-90), 0, 0), Vector3.new(short * 0.8, short * 0.4, 0.05), M.Metal, L.H.cream, { CanCollide = false })
				L.label(plate, Enum.NormalId.Front, "AMMO", L.H.tar)
			end
		end
	end
	return p
end

-- Perk vending machine (2026-11-16 redesign): enamelled cabinet with a lit bottle window, coin
-- panel, delivery hatch and an illuminated marquee. cf: ground point, LookVector = front.
function L.perk(parent: Instance, cf: CFrame, perkType: string, cost: number, color: Color3, zoneId: string): Model
	local m = L.model(parent, "Perk_" .. perkType)
	local dark = color:Lerp(Color3.new(0, 0, 0), 0.45)
	local chrome = Color3.fromRGB(176, 178, 182)
	L.box(m, "Plinth", cf * CFrame.new(0, 0.2, 0), Vector3.new(4.6, 0.4, 3.4), M.Metal, L.H.iron)
	local body = L.box(m, "Body", cf * CFrame.new(0, 4.2, 0), Vector3.new(4.2, 7.6, 3), M.Metal, dark)
	L.box(m, "Band", cf * CFrame.new(0, 2.2, 0), Vector3.new(4.26, 0.5, 3.06), M.Metal, L.H.cream)
	for _, s in { -1, 1 } do
		L.box(m, "CornerTrim", cf * CFrame.new(s * 2.05, 4.2, -1.45), Vector3.new(0.18, 7.6, 0.18), M.Metal, chrome)
	end
	-- bottle window (left two thirds of the front)
	L.box(m, "WindowBack", cf * CFrame.new(-0.55, 5.4, -1.42), Vector3.new(2.5, 3.6, 0.1), M.Metal, Color3.fromRGB(24, 24, 28))
	for row = 0, 1 do
		L.box(m, "Shelf", cf * CFrame.new(-0.55, 4 + row * 1.7, -1.6), Vector3.new(2.4, 0.1, 0.5), M.Metal, chrome)
		for i = -1, 1 do
			L.cyl(m, "Bottle", cf * CFrame.new(-0.55 + i * 0.75, 4.55 + row * 1.7, -1.62), 0.42, 1, M.Neon, color:Lerp(Color3.new(1, 1, 1), 0.15 * (i + 1)), { CanCollide = false })
			L.cyl(m, "BottleCap", cf * CFrame.new(-0.55 + i * 0.75, 5.15 + row * 1.7, -1.62), 0.22, 0.25, M.Metal, chrome, { CanCollide = false })
		end
	end
	L.box(m, "WindowGlass", cf * CFrame.new(-0.55, 5.4, -1.9), Vector3.new(2.4, 3.5, 0.06), M.SmoothPlastic, Color3.fromRGB(200, 220, 230), { Transparency = 0.75, Reflectance = 0.2, CanCollide = false })
	for _, f in { { -1.85, 5.4, 0.12, 3.84 }, { 0.75, 5.4, 0.12, 3.84 }, { -0.55, 7.26, 2.72, 0.12 }, { -0.55, 3.54, 2.72, 0.12 } } do
		L.box(m, "WindowFrame", cf * CFrame.new(f[1], f[2], -1.75), Vector3.new(f[3], f[4], 0.4), M.Metal, chrome)
	end
	-- coin panel (right third)
	L.box(m, "CoinPanel", cf * CFrame.new(1.4, 5.4, -1.53), Vector3.new(1, 3.6, 0.08), M.Metal, L.H.brass)
	L.box(m, "CoinSlot", cf * CFrame.new(1.4, 6.3, -1.58), Vector3.new(0.12, 0.6, 0.04), M.Metal, Color3.fromRGB(16, 16, 18))
	L.box(m, "Button", cf * CFrame.new(1.4, 5.2, -1.6), Vector3.new(0.5, 0.5, 0.1), M.Neon, color, { CanCollide = false })
	local price = L.box(m, "PriceTag", cf * CFrame.new(1.4, 4.2, -1.58), Vector3.new(0.9, 0.5, 0.04), M.Metal, L.H.cream)
	L.label(price, Enum.NormalId.Front, tostring(cost), L.H.tar)
	-- delivery hatch
	L.box(m, "Hatch", cf * CFrame.new(0, 1.3, -1.52), Vector3.new(2.6, 1, 0.08), M.Metal, Color3.fromRGB(16, 16, 18))
	L.box(m, "HatchLip", cf * CFrame.new(0, 0.74, -1.62), Vector3.new(2.9, 0.14, 0.3), M.Metal, chrome)
	-- marquee
	L.box(m, "Crown", cf * CFrame.new(0, 8.15, 0), Vector3.new(4.5, 0.3, 3.3), M.Metal, chrome)
	local sign = L.box(m, "Marquee", cf * CFrame.new(0, 9.05, -0.9) * CFrame.Angles(math.rad(8), 0, 0), Vector3.new(4.3, 1.5, 0.3), M.Metal, Color3.fromRGB(26, 24, 28))
	L.label(sign, Enum.NormalId.Front, (string.gsub(perkType, "(%l)(%u)", "%1 %2")), color:Lerp(Color3.new(1, 1, 1), 0.45), Enum.Font.GothamBlack)
	L.box(m, "MarqueeTube", cf * CFrame.new(0, 8.36, -1.4), Vector3.new(4.1, 0.14, 0.14), M.Neon, color, { CanCollide = false })
	L.box(m, "MarqueeBack", cf * CFrame.new(0, 9, 0.2), Vector3.new(4.3, 1.4, 2), M.Metal, dark)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14
	light.Brightness = 1.2
	light.Parent = sign
	m.PrimaryPart = body
	L.tag(m, "PerkMachine", { PerkType = perkType, Cost = cost, ZoneId = zoneId })
	return m
end

-- =====================================================================================
-- Boats v2, daytime lamps, net heaps (2026-11-16). Later definitions win.
-- =====================================================================================

L.DAYTIME = true -- street lamps unlit while the sun is up (lighting.luau sets the time)

-- Thin board between two points at the same height (gunwales, bow planking).
local function board(parent: Instance, name: string, a: Vector3, b: Vector3, h: number, t: number, mat: Enum.Material, color: Color3): BasePart
	return L.box(parent, name, CFrame.lookAt((a + b) / 2, b), Vector3.new(t, h, (b - a).Magnitude + t), mat, color)
end

local lanternAmber = Color3.fromRGB(255, 178, 88)
local lanternGlassTint = Color3.fromRGB(214, 168, 108)

function L.lantern(parent: Instance, pos: Vector3, shadows: boolean?, height: number?): Model
	local m = L.model(parent, "Lantern")
	local h = height or 12
	if h >= 6 then
		L.box(m, "Base", CFrame.new(pos + Vector3.new(0, 0.45, 0)), Vector3.new(1.9, 0.9, 1.9), M.Metal, L.H.iron)
		L.box(m, "BasePlinth", CFrame.new(pos + Vector3.new(0, 1.3, 0)), Vector3.new(1.3, 0.8, 1.3), M.Metal, L.H.iron)
		L.cyl(m, "ColumnLower", CFrame.new(pos + Vector3.new(0, 1.7 + h * 0.14, 0)), 0.82, h * 0.28, M.Metal, L.H.iron)
		L.cyl(m, "ColumnCollar", CFrame.new(pos + Vector3.new(0, 1.7 + h * 0.28, 0)), 1.08, 0.35, M.Metal, L.H.iron)
		L.cyl(m, "Column", CFrame.new(pos + Vector3.new(0, h * 0.54, 0)), 0.48, h * 0.92, M.Metal, L.H.iron)
		L.cyl(m, "TopCollar", CFrame.new(pos + Vector3.new(0, h - 0.1, 0)), 0.9, 0.3, M.Metal, L.H.iron)
		L.box(m, "Yoke", CFrame.new(pos + Vector3.new(0, h * 0.84, 0)), Vector3.new(2.5, 0.18, 0.18), M.Metal, L.H.iron)
		for _, dx in { -1.25, 1.25 } do
			L.ball(m, "YokeTip", pos + Vector3.new(dx, h * 0.84, 0), 0.32, M.Metal, L.H.brass, { CanCollide = false })
		end
	else
		L.box(m, "Base", CFrame.new(pos + Vector3.new(0, 0.25, 0)), Vector3.new(1.35, 0.5, 1.35), M.Metal, L.H.iron)
		L.cyl(m, "Column", CFrame.new(pos + Vector3.new(0, h * 0.5, 0)), 0.45, h, M.Metal, L.H.iron)
	end

	local cupY = pos.Y + h + 0.35
	local midY = cupY + 1.05
	for _, dx in { -1, 1 } do
		local a = Vector3.new(pos.X + dx * 0.22, pos.Y + h - 0.05, pos.Z)
		local b = Vector3.new(pos.X + dx * 0.65, cupY, pos.Z)
		local segLen = (b - a).Magnitude
		L.cyl(m, "CradleArm", CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(math.rad(90), 0, 0), 0.14, segLen, M.Metal, L.H.iron)
	end
	L.cyl(m, "LanternDrop", CFrame.new(pos.X, cupY - 0.35, pos.Z), 0.24, 0.45, M.Metal, L.H.brass)
	L.box(m, "LanternCup", CFrame.new(pos.X, cupY + 0.08, pos.Z), Vector3.new(1.18, 0.24, 1.18), M.Metal, L.H.iron)
	L.box(m, "LanternRingLow", CFrame.new(pos.X, cupY + 0.24, pos.Z), Vector3.new(1.42, 0.14, 1.42), M.Metal, L.H.iron)

	local glass = L.box(m, "Glass", CFrame.new(pos.X, midY, pos.Z), Vector3.new(1.16, 1.65, 1.16), M.Glass, lanternGlassTint, { CanCollide = false, Transparency = 0.48, Reflectance = 0.15 })
	L.cyl(m, "Burner", CFrame.new(pos.X, midY - 0.58, pos.Z), 0.46, 0.36, M.Metal, L.H.brass, { CanCollide = false })
	L.cyl(m, "Mantle", CFrame.new(pos.X, midY - 0.08, pos.Z), 0.36, 0.62, M.Neon, lanternAmber, { CanCollide = false })
	L.ball(m, "FlameTip", Vector3.new(pos.X, midY + 0.3, pos.Z), 0.28, M.Neon, Color3.fromRGB(255, 224, 150), { CanCollide = false })

	for _, dx in { -0.62, 0.62 } do
		for _, dz in { -0.62, 0.62 } do
			L.box(m, "Cage", CFrame.new(pos.X + dx, midY, pos.Z + dz), Vector3.new(0.12, 1.85, 0.12), M.Metal, L.H.iron, { CanCollide = false })
		end
	end
	L.box(m, "LanternRingTop", CFrame.new(pos.X, midY + 0.92, pos.Z), Vector3.new(1.5, 0.16, 1.5), M.Metal, L.H.iron)
	L.box(m, "Cap", CFrame.new(pos.X, midY + 1.14, pos.Z), Vector3.new(1.96, 0.26, 1.96), M.Metal, L.H.iron)
	L.box(m, "CapTier", CFrame.new(pos.X, midY + 1.4, pos.Z), Vector3.new(1.3, 0.32, 1.3), M.Metal, L.H.iron)
	L.cyl(m, "CapVent", CFrame.new(pos.X, midY + 1.7, pos.Z), 0.52, 0.32, M.Metal, L.H.brass)
	L.cyl(m, "Finial", CFrame.new(pos.X, midY + 2.1, pos.Z), 0.2, 0.55, M.Metal, L.H.iron)

	local light = Instance.new("PointLight")
	light.Color = lanternAmber
	light.Range = 34
	light.Brightness = 1.5
	light.Shadows = shadows == true
	light.Parent = glass
	return m
end

function L.wallLamp(parent: Instance, cf: CFrame, color: Color3?)
	local m = L.model(parent, "WallLamp")
	local tint = color or lanternAmber
	L.box(m, "WallPlate", cf * CFrame.new(0, 0.2, -0.08), Vector3.new(0.75, 1.9, 0.16), M.Metal, L.H.iron)
	L.box(m, "LampBracket", cf * CFrame.new(0, 0.88, -0.9), Vector3.new(0.18, 0.18, 1.75), M.Metal, L.H.iron)
	local a = (cf * CFrame.new(0, -0.35, -0.12)).Position
	local b = (cf * CFrame.new(0, 0.86, -1.35)).Position
	L.cyl(m, "LampBrace", CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(math.rad(90), 0, 0), 0.13, (b - a).Magnitude, M.Metal, L.H.iron)
	L.cyl(m, "LampDropLink", cf * CFrame.new(0, 0.62, -1.56), 0.12, 0.45, M.Metal, L.H.iron)

	local hc = cf * CFrame.new(0, -0.25, -1.56)
	L.box(m, "LampHood", hc * CFrame.new(0, 0.6, 0), Vector3.new(1.36, 0.18, 1.36), M.Metal, L.H.iron)
	L.box(m, "LampHoodTop", hc * CFrame.new(0, 0.78, 0), Vector3.new(0.9, 0.22, 0.9), M.Metal, L.H.iron)
	L.cyl(m, "LampVent", hc * CFrame.new(0, 0.98, 0), 0.38, 0.22, M.Metal, L.H.brass)
	L.box(m, "LampBase", hc * CFrame.new(0, -0.58, 0), Vector3.new(1.02, 0.18, 1.02), M.Metal, L.H.iron)
	L.cyl(m, "LampFinial", hc * CFrame.new(0, -0.82, 0), 0.2, 0.36, M.Metal, L.H.brass)

	for _, dx in { -0.46, 0.46 } do
		for _, dz in { -0.46, 0.46 } do
			L.box(m, "LampCage", hc * CFrame.new(dx, 0, dz), Vector3.new(0.1, 1.1, 0.1), M.Metal, L.H.iron, { CanCollide = false })
		end
	end
	local glass = L.box(m, "LampGlass", hc, Vector3.new(0.88, 1.02, 0.88), M.Glass, tint:Lerp(Color3.new(1, 1, 1), 0.2), { CanCollide = false, Transparency = 0.48, Reflectance = 0.15 })
	local burner = L.fitMesh(m, "Prop_Lantern_01", hc * CFrame.new(0, -0.48, 0), Vector3.new(0.55, 0.45, 0.55), "LanternBurner")
	if burner then
		burner.CanCollide = false
	end
	L.cyl(m, "LampCore", hc * CFrame.new(0, 0.02, 0), 0.26, 0.46, M.Neon, tint, { CanCollide = false })
	L.ball(m, "LampFlame", (hc * CFrame.new(0, 0.28, 0)).Position, 0.22, M.Neon, Color3.fromRGB(255, 228, 156), { CanCollide = false })

	local light = Instance.new("PointLight")
	light.Color = tint
	light.Range = 20
	light.Brightness = 1.1
	light.Parent = glass
end

-- Heap of folded net (no balls): flattened folds and a rope end.
function L.netPile(parent: Instance, pos: Vector3, scale: number?): Model
	local m = L.model(parent, "NetPile")
	local s = scale or 1
	local r = L.rng
	local y = 0
	for i, size in { Vector3.new(6, 0.9, 4.6), Vector3.new(4.8, 0.8, 3.8), Vector3.new(3.6, 0.7, 2.8) } do
		y += size.Y / 2
		L.box(m, "NetFold", CFrame.new(pos + Vector3.new(r:NextNumber(-0.4, 0.4), y, r:NextNumber(-0.4, 0.4)) * s) * CFrame.Angles(0, r:NextNumber(0, 6.28), math.rad(r:NextNumber(-3, 3))), size * s, M.Fabric, L.H.net:Lerp(Color3.new(0, 0, 0), 0.25 + i * 0.08))
		y += size.Y / 2 - 0.1
	end
	L.ropeCoil(m, pos + Vector3.new(2.8, 0, 1.6) * s)
	return m
end

-- Nets drying on a rack.
function L.netRack(parent: Instance, a: Vector3, b: Vector3)
	local len = (b - a).Magnitude
	local base = L.frameAlong(a, b - a)
	for _, x in { 0, len } do
		L.box(parent, "RackPost", base * CFrame.new(x, 4, 0), Vector3.new(0.6, 8, 0.6), M.WoodPlanks, L.H.tar)
	end
	L.box(parent, "RackBeam", base * CFrame.new(len / 2, 7.8, 0), Vector3.new(len + 1, 0.5, 0.5), M.WoodPlanks, L.H.tar)
	L.box(parent, "HungNet", base * CFrame.new(len / 2, 4.8, 0), Vector3.new(len - 1, 5.6, 0.15), M.Fabric, L.H.net:Lerp(Color3.new(0, 0, 0), 0.3), { Transparency = 0.25, CanCollide = false })
end

-- Fishing boat. cf: waterline centre, LookVector toward the bow.
function L.boat(parent: Instance, o: BoatOpts, cf: CFrame): Model
	local m = L.model(parent, o.name or "Boat")
	local len, beam = o.length or 44, o.beam or 14
	local col = o.color or L.H.slateBlue
	local band = L.H.whitewash
	local free, draft = 3.4, 2.6
	local bow = len * 0.3
	local hullLen = len - bow
	local hz = bow / 2 -- hull box centre (local Z, + = aft)
	local P = function(x: number, y: number, z: number): Vector3
		return (cf * CFrame.new(x, y, z)).Position
	end
	-- hull: box aft of the bow + two plan-view wedges forming the bow
	L.box(m, "Hull", cf * CFrame.new(0, (free - draft) / 2, hz), Vector3.new(beam, free + draft, hullLen), M.WoodPlanks, col)
	local bz = -len / 2 + bow / 2
	for _, s in { -1, 1 } do
		L.wedge(m, "Bow", cf * CFrame.new(s * beam / 4, (free - draft) / 2, bz) * CFrame.Angles(0, 0, s * -math.pi / 2), Vector3.new(free + draft, beam / 2, bow), M.WoodPlanks, col)
	end
	-- deck (also over the bow)
	L.box(m, "Deck", cf * CFrame.new(0, free + 0.1, hz), Vector3.new(beam - 0.6, 0.2, hullLen - 0.4), M.WoodPlanks, L.H.deck)
	for _, s in { -1, 1 } do
		L.wedge(m, "BowDeck", cf * CFrame.new(s * (beam / 4 - 0.15), free + 0.1, bz + 0.2) * CFrame.Angles(0, 0, s * -math.pi / 2), Vector3.new(0.2, beam / 2 - 0.3, bow - 0.4), M.WoodPlanks, L.H.deck)
	end
	-- bulwarks, sheer strake (white band) and rubbing strake, following the bow
	local shoulder, stem, stern = -len / 2 + bow, -len / 2, len / 2
	for _, s in { -1, 1 } do
		local sx = s * (beam / 2 - 0.2)
		board(m, "Bulwark", P(sx, free + 0.9, stern - 0.2), P(sx, free + 0.9, shoulder), 1.8, 0.4, M.WoodPlanks, col)
		board(m, "BowBulwark", P(sx, free + 1.1, shoulder), P(0, free + 1.1, stem + 0.3), 2.2, 0.4, M.WoodPlanks, col)
		board(m, "Capping", P(sx, free + 1.9, stern - 0.2), P(sx, free + 1.9, shoulder), 0.25, 0.7, M.WoodPlanks, L.H.driftwood)
		board(m, "BowCapping", P(sx, free + 2.3, shoulder), P(0, free + 2.3, stem + 0.3), 0.25, 0.7, M.WoodPlanks, L.H.driftwood)
		board(m, "SheerBand", P(s * (beam / 2 + 0.05), free - 0.4, stern), P(s * (beam / 2 + 0.05), free - 0.4, shoulder), 0.9, 0.12, M.WoodPlanks, band)
		board(m, "BowBand", P(s * (beam / 2 + 0.05), free - 0.4, shoulder), P(s * 0.1, free - 0.4, stem), 0.9, 0.12, M.WoodPlanks, band)
		board(m, "RubRail", P(s * (beam / 2 + 0.15), free - 1.1, stern), P(s * (beam / 2 + 0.15), free - 1.1, shoulder), 0.35, 0.3, M.WoodPlanks, L.H.tar)
		-- tyre fenders hung over the side
		for _, fz in { -len * 0.05, len * 0.15, len * 0.35 } do
			L.cyl(m, "TyreFender", cf * CFrame.new(s * (beam / 2 + 0.45), free - 1.6, fz) * CFrame.Angles(0, 0, math.rad(90)), 2, 0.7, M.Fabric, Color3.fromRGB(26, 26, 28))
			L.rope(m, P(s * (beam / 2), free + 1.9, fz), P(s * (beam / 2 + 0.45), free - 0.7, fz), 0.05, 0.14)
		end
	end
	L.box(m, "Transom", cf * CFrame.new(0, free + 0.9, stern - 0.2), Vector3.new(beam, 1.8, 0.4), M.WoodPlanks, col)
	L.box(m, "BootTop", cf * CFrame.new(0, 0.15, hz), Vector3.new(beam + 0.12, 0.5, hullLen + 0.04), M.WoodPlanks, L.H.oxblood)
	local plate = L.box(m, "NamePlate", cf * CFrame.new(0, free - 0.6, stern + 0.05), Vector3.new(beam * 0.6, 1.1, 0.1), M.WoodPlanks, band)
	L.label(plate, Enum.NormalId.Back, string.upper(string.gsub(o.name or "", "^[^_]*_", "")), L.H.tar, Enum.Font.Antique)
	-- wheelhouse with framed windows, door, overhanging roof
	if o.cabin ~= false then
		local cz = len * 0.1
		local cw, cl, ch = beam * 0.56, len * 0.2, 5.2
		local y0 = free + 0.2
		L.box(m, "Wheelhouse", cf * CFrame.new(0, y0 + ch / 2, cz), Vector3.new(cw, ch, cl), M.WoodPlanks, band)
		L.box(m, "WheelhouseSkirt", cf * CFrame.new(0, y0 + 0.6, cz), Vector3.new(cw + 0.12, 1.2, cl + 0.12), M.WoodPlanks, col)
		local glass = if o.lit then Color3.fromRGB(240, 196, 120) else Color3.fromRGB(52, 64, 74)
		for i = -1, 1 do -- front windows
			L.box(m, "WindowFront", cf * CFrame.new(i * cw / 3.3, y0 + 3.6, cz - cl / 2 - 0.1), Vector3.new(cw / 3.8, 1.5, 0.1), M.SmoothPlastic, glass, { CanCollide = false })
		end
		for _, s in { -1, 1 } do -- side windows + door
			L.box(m, "WindowSide", cf * CFrame.new(s * (cw / 2 + 0.1), y0 + 3.6, cz - cl * 0.22), Vector3.new(0.1, 1.5, cl * 0.32), M.SmoothPlastic, glass, { CanCollide = false })
			L.box(m, "CabinDoor", cf * CFrame.new(s * (cw / 2 + 0.1), y0 + 2.2, cz + cl * 0.24), Vector3.new(0.1, 4, cl * 0.26), M.WoodPlanks, col)
		end
		L.box(m, "Roof", cf * CFrame.new(0, y0 + ch + 0.2, cz - 0.4), Vector3.new(cw + 1, 0.4, cl + 1.6), M.WoodPlanks, col)
		L.cyl(m, "Lifebuoy", cf * CFrame.new(0, y0 + 3, cz + cl / 2 + 0.25) * CFrame.Angles(math.rad(90), 0, 0), 2.2, 0.4, M.Plastic, L.H.buoy)
		L.cyl(m, "Exhaust", cf * CFrame.new(cw / 2 - 0.6, y0 + ch + 1.6, cz + cl / 2 - 0.6), 0.6, 3, M.Metal, L.H.iron)
		if o.lit then
			local lamp = L.box(m, "CabinLight", cf * CFrame.new(0, y0 + 4, cz), Vector3.new(0.5, 0.5, 0.5), M.SmoothPlastic, L.C.lampWarm, { CanCollide = false, Transparency = 1 })
			local pl = Instance.new("PointLight")
			pl.Color = L.C.lampWarm
			pl.Range = 18
			pl.Brightness = 1
			pl.Parent = lamp
		end
	end
	-- mast forward with stays, gantry over the stern
	if o.mast ~= false then
		local mz = -len * 0.14
		local top = free + 18
		L.cyl(m, "Mast", cf * CFrame.new(0, (free + top) / 2, mz), 0.7, top - free, M.WoodPlanks, L.H.driftwood)
		L.box(m, "CrossTree", cf * CFrame.new(0, top - 3, mz), Vector3.new(5, 0.3, 0.3), M.WoodPlanks, L.H.driftwood)
		L.box(m, "MastLamp", cf * CFrame.new(0, top + 0.3, mz), Vector3.new(0.5, 0.6, 0.5), M.Metal, L.H.cream)
		L.rope(m, P(0, top - 0.5, mz), P(0, free + 2.3, stem + 1.2), 0.2, 0.12)
		for _, s in { -1, 1 } do
			L.rope(m, P(s * 2.5, top - 3, mz), P(s * (beam / 2 - 0.2), free + 1.9, mz + 2), 0.1, 0.12)
		end
		local gz = stern - 2.2
		for _, s in { -1, 1 } do
			L.box(m, "GantryLeg", cf * CFrame.new(s * (beam / 2 - 1), free + 4.6, gz), Vector3.new(0.5, 9, 0.5), M.Metal, L.H.oxblood)
		end
		L.box(m, "GantryBeam", cf * CFrame.new(0, free + 9, gz), Vector3.new(beam - 1.5, 0.6, 0.6), M.Metal, L.H.oxblood)
		L.box(m, "GantryBlock", cf * CFrame.new(0, free + 8.2, gz), Vector3.new(0.7, 1, 0.5), M.Metal, L.H.iron)
		L.rope(m, P(0, top - 0.5, mz), P(0, free + 9, gz), 0.4, 0.12)
	end
	-- working deck: net drum on its stand, fish hatch, crates, bollards
	local dz = len * 0.32
	for _, s in { -1, 1 } do
		L.box(m, "DrumStand", cf * CFrame.new(s * beam * 0.24, free + 1.2, dz), Vector3.new(0.4, 2.2, 1.2), M.Metal, L.H.iron)
	end
	L.cyl(m, "NetDrum", cf * CFrame.new(0, free + 1.6, dz) * CFrame.Angles(0, 0, math.rad(90)), 1.9, beam * 0.44, M.Fabric, L.H.net:Lerp(Color3.new(0, 0, 0), 0.35))
	for _, s in { -1, 1 } do
		L.cyl(m, "DrumFlange", cf * CFrame.new(s * beam * 0.22, free + 1.6, dz) * CFrame.Angles(0, 0, math.rad(90)), 2.6, 0.2, M.Metal, L.H.iron)
	end
	L.box(m, "FishHatch", cf * CFrame.new(0, free + 0.5, -len * 0.02), Vector3.new(beam * 0.35, 0.8, 3), M.WoodPlanks, L.H.tar)
	L.crate(m, cf * CFrame.new(beam * 0.3, free + 0.2, len * 0.22), 1.8)
	L.crate(m, cf * CFrame.new(-beam * 0.3, free + 0.2, len * 0.24) * CFrame.Angles(0, 0.4, 0), 1.8)
	for _, s in { -1, 1 } do
		L.bollard(m, P(s * (beam / 2 - 1.2), free + 0.2, stern - 1.2))
	end
	return m
end

-- Helper: solid trapezoid hull slice between station z0 (half-width w0) and z1 (half-width w1).
function L.hullSlice(parent: Instance, name: string, cf: CFrame, yCenter: number, h: number, z0: number, w0: number, z1: number, w1: number, mat: Enum.Material, col: Color3, extra: { [string]: any }?)
	local dz = math.abs(z1 - z0)
	if dz < 0.05 or h < 0.02 then
		return
	end
	local zm = (z0 + z1) / 2
	local wMin = math.min(w0, w1)
	local wMax = math.max(w0, w1)
	local dw = wMax - wMin
	if wMin > 0.05 then
		L.box(parent, name, cf * CFrame.new(0, yCenter, zm), Vector3.new(2 * wMin, h, dz + 0.02), mat, col, extra)
	end
	if dw > 0.05 then
		local baseCf = if w1 >= w0 then cf * CFrame.new(0, 0, zm) else cf * CFrame.new(0, 0, zm) * CFrame.Angles(0, math.pi, 0)
		for _, s in { -1, 1 } do
			local wPart = L.wedge(parent, name .. "Wedge", baseCf * CFrame.new(s * (wMin + dw / 2), yCenter, 0) * CFrame.Angles(0, 0, s * -math.pi / 2), Vector3.new(h, dw, dz + 0.02), mat, col)
			if extra then
				for k, v in extra do
					(wPart :: any)[k] = v
				end
			end
		end
	end
end

-- Helper: angled hull plank running from a to b with outward normal roll (for flared boat hulls).
local function hullPlank(parent: Instance, name: string, a: Vector3, b: Vector3, h: number, t: number, flareAngle: number, mat: Enum.Material, col: Color3)
	local d = b - a
	local len = d.Magnitude
	if len < 0.08 then
		return
	end
	L.box(parent, name, CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, 0, flareAngle), Vector3.new(t, h, len + 0.14), mat, col)
end

-- Clinker-style curved rowing dinghy (7 hull stations, flared strakes, ribs, knees, oars).
-- cf: centre at ground/waterline, LookVector to the bow (-Z).
function L.dinghy(parent: Instance, cf: CFrame, color: Color3?, upturned: boolean?)
	local m = L.model(parent, "Dinghy")
	local col = color or L.H.seaGreen
	local darkCol = col:Lerp(Color3.new(0, 0, 0), 0.22)
	local P = function(x: number, y: number, z: number): Vector3
		return (cf * CFrame.new(x, y, z)).Position
	end

	local stations = {
		{ z = -4.7, w = 0.14, y = 2.05 },
		{ z = -3.7, w = 0.92, y = 1.82 },
		{ z = -2.4, w = 1.72, y = 1.66 },
		{ z = -0.8, w = 2.24, y = 1.56 },
		{ z = 1.0, w = 2.40, y = 1.56 },
		{ z = 2.8, w = 2.22, y = 1.64 },
		{ z = 4.5, w = 1.72, y = 1.78 },
	}

	-- Solid curved bottom, inner floor & grating slats
	for i = 1, #stations - 1 do
		local a, b = stations[i], stations[i + 1]
		L.hullSlice(m, "Bottom", cf, 0.28, 0.42, a.z, a.w * 0.56, b.z, b.w * 0.56, M.WoodPlanks, darkCol)
		L.hullSlice(m, "Floor", cf, 0.55, 0.14, a.z, a.w * 0.52, b.z, b.w * 0.52, M.WoodPlanks, L.H.deck)
	end
	for z = -1.6, 3.6, 0.85 do
		L.box(m, "FloorSlat", cf * CFrame.new(0, 0.65, z), Vector3.new(2.1, 0.08, 0.45), M.WoodPlanks, L.H.driftwood, { CanCollide = false })
	end

	-- Overlapping clinker strakes & curved gunwales along port and starboard
	for _, s in { -1, 1 } do
		for i = 1, #stations - 1 do
			local a, b = stations[i], stations[i + 1]
			local waBot, wbBot = a.w * 0.52, b.w * 0.52
			local waMid, wbMid = a.w * 0.78, b.w * 0.78
			local waTop, wbTop = a.w, b.w

			hullPlank(m, "LowerStrake", P(s * (waBot + waMid) / 2, 0.56, a.z), P(s * (wbBot + wbMid) / 2, 0.56, b.z), 0.75, 0.2, s * math.rad(-28), M.WoodPlanks, darkCol)
			hullPlank(m, "MidStrake", P(s * (waMid + waTop) / 2, 1.02, a.z), P(s * (wbMid + wbTop) / 2, 1.02, b.z), 0.7, 0.2, s * math.rad(-18), M.WoodPlanks, col)
			hullPlank(m, "UpperStrake", P(s * waTop, (a.y + 1.1) / 2, a.z), P(s * wbTop, (b.y + 1.1) / 2, b.z), (a.y + b.y) / 2 - 0.9, 0.22, s * math.rad(-8), M.WoodPlanks, col)
			hullPlank(m, "SheerTrim", P(s * (waTop + 0.08), a.y - 0.2, a.z), P(s * (wbTop + 0.08), b.y - 0.2, b.z), 0.16, 0.1, s * math.rad(-6), M.WoodPlanks, L.H.cream)
			L.rod(m, "Gunwale", P(s * waTop, a.y, a.z), P(s * wbTop, b.y, b.z), 0.34, M.WoodPlanks, L.H.driftwood)
		end
	end

	-- Internal curved ribs
	for _, st in { stations[3], stations[4], stations[5], stations[6] } do
		L.box(m, "FloorRib", cf * CFrame.new(0, 0.68, st.z), Vector3.new(st.w * 1.15, 0.16, 0.22), M.WoodPlanks, L.H.driftwood, { CanCollide = false })
		for _, s in { -1, 1 } do
			hullPlank(m, "SideRib", P(s * st.w * 0.56, 0.7, st.z), P(s * (st.w - 0.14), st.y - 0.12, st.z), 0.18, 0.16, 0, M.WoodPlanks, L.H.driftwood)
		end
	end

	-- Raked curved stem, keel batten, and sloped transom
	L.rod(m, "Keel", P(0, 0.12, -4.4), P(0, 0.12, 4.5), 0.3, M.WoodPlanks, L.H.tar)
	L.rod(m, "StemLower", P(0, 0.15, -4.45), P(0, 1.15, -4.72), 0.34, M.WoodPlanks, L.H.driftwood)
	L.rod(m, "StemUpper", P(0, 1.15, -4.72), P(0, 2.22, -4.88), 0.34, M.WoodPlanks, L.H.driftwood)
	L.box(m, "Transom", cf * CFrame.new(0, 1.02, 4.48) * CFrame.Angles(math.rad(-10), 0, 0), Vector3.new(3.46, 1.55, 0.28), M.WoodPlanks, col)
	L.box(m, "TransomCap", cf * CFrame.new(0, 1.82, 4.62), Vector3.new(3.6, 0.2, 0.38), M.WoodPlanks, L.H.driftwood)

	-- Thwarts, breasthook & brass rowlocks
	L.hullSlice(m, "Breasthook", cf, 1.45, 0.18, -4.3, 0.25, -3.2, 1.0, M.WoodPlanks, L.H.driftwood)
	for _, tz in { { -1.3, 3.6 }, { 1.1, 4.2 }, { 3.5, 3.5 } } do
		L.box(m, "Thwart", cf * CFrame.new(0, 1.28, tz[1]), Vector3.new(tz[2], 0.18, 0.85), M.WoodPlanks, L.H.driftwood)
	end
	for _, s in { -1, 1 } do
		L.cyl(m, "Rowlock", cf * CFrame.new(s * 2.38, 1.72, 0.8), 0.24, 0.36, M.Metal, L.H.brass, { CanCollide = false })
	end

	if not upturned then
		for _, s in { -1, 1 } do
			L.rod(m, "OarLoom", P(s * 0.75, 1.42, -2.1), P(s * 1.05, 1.42, 3.5), 0.2, M.WoodPlanks, L.H.driftwood)
			L.box(m, "OarBlade", cf * CFrame.new(s * 0.72, 1.42, -2.75) * CFrame.Angles(0, s * 0.05, 0), Vector3.new(0.65, 0.08, 1.6), M.WoodPlanks, L.H.driftwood, { CanCollide = false })
		end
	else
		m.WorldPivot = cf
		m:PivotTo(cf * CFrame.new(0, 2.25, 0) * CFrame.Angles(0, 0, math.pi))
	end
end

-- =====================================================================================
-- Daylight lights pass, interior finishing, curved boats (2026-11-16). Later definitions win.
-- =====================================================================================

-- Cylinder between two points (rails, cappings, rubbing strakes): rounds off boxy edges.
function L.rod(parent: Instance, name: string, a: Vector3, b: Vector3, d: number, mat: Enum.Material, color: Color3): BasePart
	local len = (b - a).Magnitude
	return L.cyl(parent, name, CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(math.rad(90), 0, 0), d, len + d * 0.4, mat, color)
end

-- Daytime: only lights that are built for indoors or beacon cores stay on; outdoor lights are
-- switched off so sun shadows stay crisp while caged lantern panes & inner wicks stay visible.
local INDOOR_LIGHTS = {
	LampShade = true,
	RangeFire = true,
	StoveDoor = true,
	OvenMouth = true,
	HearthMouth = true,
	Core = true,
	CabinLight = true,
	BenchLamp = true,
	GreenLanternCore = true,
	HarbourLight = true,
	GlowRing = true,
}
function L.daylight(root: Instance)
	if not L.DAYTIME then
		return 0, 0
	end
	local off, kept = 0, 0
	for _, light in root:GetDescendants() do
		if light:IsA("Light") and light.Enabled then
			if INDOOR_LIGHTS[light.Parent.Name] then
				kept += 1
			else
				light.Enabled = false
				off += 1
			end
		end
	end
	return off, kept
end

-- Interior finishing for every building: panelled wainscot (with vertical stiles and cap rail)
-- on ground & upper floors, plus beamed ceiling with corbel knees under the roof.
local buildingV1 = L.building
function L.building(parent: Instance, o: BuildingOpts): Model
	local m = buildingV1(parent, o)
	local c, w, d, H = o.center, o.size.X, o.size.Y, o.height
	local T = o.thickness or 1
	local x0, x1, z0, z1, y = c.X - w / 2, c.X + w / 2, c.Z - d / 2, c.Z + d / 2, c.Y
	local panel, rail = Color3.fromRGB(78, 58, 42), Color3.fromRGB(110, 84, 60)
	local inset = T + 0.16

	local function addWainscotLayer(baseY: number, isUpper: boolean)
		local sides = {
			{ Vector3.new(x0, baseY, z1 - inset), Vector3.xAxis, w, o.S },
			{ Vector3.new(x0, baseY, z0 + inset), Vector3.xAxis, w, o.N },
			{ Vector3.new(x0 + inset, baseY, z0), Vector3.zAxis, d, o.W },
			{ Vector3.new(x1 - inset, baseY, z0), Vector3.zAxis, d, o.E },
		}
		for _, side in sides do
			local start, dir, len, ops = side[1], side[2], side[3], side[4] or {}
			local cuts = {}
			local relY = baseY - y
			for _, op in ops do
				local sill = op.sill or 0
				local topOp = sill + op.h
				if sill < relY + 2.4 and topOp > relY then
					table.insert(cuts, { op.at - op.w / 2 - 0.6, op.at + op.w / 2 + 0.6 })
				end
			end
			table.sort(cuts, function(p, q)
				return p[1] < q[1]
			end)
			local from = inset + 0.2
			local function run(a: number, b: number)
				if b - a < 0.8 then
					return
				end
				local mid = start + dir * ((a + b) / 2)
				local cf = CFrame.lookAt(mid, mid + dir)
				L.box(m, if isUpper then "UpperWainscot" else "Wainscot", cf * CFrame.new(0, 1.2, 0), Vector3.new(0.22, 2.4, b - a), M.WoodPlanks, panel)
				L.box(m, if isUpper then "UpperWainscotRail" else "WainscotRail", cf * CFrame.new(0, 2.5, 0), Vector3.new(0.4, 0.22, b - a), M.WoodPlanks, rail)
				L.box(m, if isUpper then "UpperSkirting" else "Skirting", cf * CFrame.new(0, 0.55, 0), Vector3.new(0.34, 0.3, b - a), M.WoodPlanks, rail)
				local sx = a + 2.4
				while sx <= b - 1.2 do
					local sp = start + dir * sx
					local scf = CFrame.lookAt(sp, sp + dir)
					L.box(m, "WainscotStile", scf * CFrame.new(0, 1.5, 0), Vector3.new(0.32, 1.9, 0.35), M.WoodPlanks, rail, { CanCollide = false })
					sx += 4.5
				end
			end
			for _, cut in cuts do
				run(from, math.min(cut[1], len - inset - 0.2))
				from = math.max(from, cut[2])
			end
			run(from, len - inset - 0.2)
		end
	end

	addWainscotLayer(y, false)
	for _, fy in o.floors or {} do
		addWainscotLayer(y + fy + 0.3, true)
	end

	-- ceiling beams with timber corbel knees across the short span
	if not o.noRoof and H <= 22 then
		local alongX = w <= d
		local span, long = if alongX then w else d, if alongX then d else w
		local clearSpan = span - 2 * T
		local n = math.max(1, math.floor(long / 7))
		local beamColor = Color3.fromRGB(70, 52, 38)
		for i = 1, n do
			local t = -long / 2 + i * long / (n + 1)
			local pos = c + Vector3.new(if alongX then 0 else t, H - 0.45, if alongX then t else 0)
			L.box(m, "CeilingBeam", CFrame.new(pos), if alongX then Vector3.new(clearSpan, 0.9, 0.7) else Vector3.new(0.7, 0.9, clearSpan), M.WoodPlanks, beamColor)
			for _, s in { -1, 1 } do
				local cPos = if alongX
					then pos + Vector3.new(s * (clearSpan / 2 - 0.8), -1.05, 0)
					else pos + Vector3.new(0, -1.05, s * (clearSpan / 2 - 0.8))
				local cRot = if alongX
					then CFrame.Angles(0, 0, s * math.rad(42))
					else CFrame.Angles(s * math.rad(-42), 0, 0)
				L.box(m, "BeamCorbel", CFrame.new(cPos) * cRot, Vector3.new(0.5, 1.8, 0.5), M.WoodPlanks, beamColor, { CanCollide = false })
			end
		end
	end
	return m
end

-- Rug with a border. cf: floor point (top of the floor).
function L.rug(parent: Instance, cf: CFrame, size: Vector2, color: Color3)
	L.box(parent, "RugBorder", cf * CFrame.new(0, 0.04, 0), Vector3.new(size.X, 0.06, size.Y), M.Fabric, color:Lerp(Color3.new(0, 0, 0), 0.35), { CanCollide = false })
	L.box(parent, "Rug", cf * CFrame.new(0, 0.07, 0), Vector3.new(size.X - 1, 0.06, size.Y - 1), M.Fabric, color, { CanCollide = false })
end

-- Framed nautical picture on an interior wall (cf LookVector points into room).
function L.wallPicture(parent: Instance, cf: CFrame, w: number, h: number, artColor: Color3?)
	L.box(parent, "PictureFrame", cf * CFrame.new(0, 0, -0.08), Vector3.new(w, h, 0.16), M.WoodPlanks, L.C.woodDark, { CanCollide = false })
	L.box(parent, "PictureCanvas", cf * CFrame.new(0, 0, -0.14), Vector3.new(w - 0.5, h - 0.5, 0.08), M.Fabric, artColor or L.H.slateBlue, { CanCollide = false })
	L.box(parent, "PictureHorizon", cf * CFrame.new(0, -h * 0.1, -0.17), Vector3.new(w - 0.7, h * 0.35, 0.04), M.Fabric, L.H.cream, { CanCollide = false })
	L.box(parent, "PicturePlaque", cf * CFrame.new(0, -h / 2 + 0.15, -0.18), Vector3.new(math.min(1.4, w * 0.4), 0.18, 0.05), M.Metal, L.H.brass, { CanCollide = false })
end

-- Timber rod + gathered pleated side curtains inside a window.
function L.curtains(parent: Instance, cf: CFrame, w: number, h: number, color: Color3?)
	local col = color or L.H.oxblood
	local rodY = h / 2 + 0.45
	L.rod(parent, "CurtainRod", (cf * CFrame.new(-w / 2 - 0.6, rodY, -0.25)).Position, (cf * CFrame.new(w / 2 + 0.6, rodY, -0.25)).Position, 0.16, M.WoodPlanks, L.C.woodDark)
	for _, s in { -1, 1 } do
		L.box(parent, "Curtain", cf * CFrame.new(s * (w / 2 - 0.1), 0, -0.22), Vector3.new(1.15, h + 0.5, 0.3), M.Fabric, col, { CanCollide = false })
		L.box(parent, "CurtainPleat", cf * CFrame.new(s * (w / 2 - 0.35), 0, -0.34), Vector3.new(0.45, h + 0.4, 0.2), M.Fabric, col:Lerp(Color3.new(0, 0, 0), 0.2), { CanCollide = false })
	end
end

-- Actual top surface Y on `target` at world (x, z), falling back to `fallbackY` if missed.
function L.surfaceY(target: BasePart?, x: number, z: number, fallbackY: number): number
	if not target then
		return fallbackY
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { target }
	local top = target.Position.Y + target.Size.Y / 2 + 0.5
	local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(target.Size.Y + 1.5), 0), params)
	return if hit then hit.Position.Y else fallbackY
end

-- Pewter-rimmed oak tankard with brass hoops, handle, and foam head. cf: base centre.
function L.tankard(parent: Instance, cf: CFrame): Model
	local m = L.model(parent, "Tankard")
	m.PrimaryPart = L.box(m, "TankardFoot", cf * CFrame.new(0, 0.02, 0), Vector3.new(0.24, 0.04, 0.24), M.Metal, L.H.brass, { CanCollide = false })
	L.cyl(m, "TankardBase", cf * CFrame.new(0, 0.04, 0), 0.52, 0.08, M.Metal, L.H.brass, { CanCollide = false })
	L.cyl(m, "TankardBody", cf * CFrame.new(0, 0.36, 0), 0.46, 0.72, M.WoodPlanks, L.C.woodDark, { CanCollide = false })
	L.cyl(m, "BrassBandLow", cf * CFrame.new(0, 0.16, 0), 0.49, 0.07, M.Metal, L.H.brass, { CanCollide = false })
	L.cyl(m, "BrassBandHigh", cf * CFrame.new(0, 0.56, 0), 0.49, 0.07, M.Metal, L.H.brass, { CanCollide = false })
	L.cyl(m, "TankardRim", cf * CFrame.new(0, 0.70, 0), 0.50, 0.08, M.Metal, Color3.fromRGB(168, 172, 176), { CanCollide = false })
	L.cyl(m, "AleFoam", cf * CFrame.new(0, 0.67, 0), 0.40, 0.06, M.SmoothPlastic, L.H.cream, { CanCollide = false })
	L.box(m, "HandleTop", cf * CFrame.new(0.28, 0.56, 0), Vector3.new(0.22, 0.07, 0.07), M.Metal, L.H.brass, { CanCollide = false })
	L.box(m, "HandleBot", cf * CFrame.new(0.28, 0.18, 0), Vector3.new(0.22, 0.07, 0.07), M.Metal, L.H.brass, { CanCollide = false })
	L.box(m, "HandleGrip", cf * CFrame.new(0.38, 0.37, 0), Vector3.new(0.07, 0.42, 0.08), M.Metal, L.H.brass, { CanCollide = false })
	return m
end

-- Ceramic plate with rim band and light supper fare. cf: base centre.
function L.plate(parent: Instance, cf: CFrame, withFood: boolean?): Model
	local m = L.model(parent, "Plate")
	m.PrimaryPart = L.box(m, "PlateCenter", cf * CFrame.new(0, 0.03, 0), Vector3.new(0.4, 0.06, 0.4), M.SmoothPlastic, L.H.cream, { CanCollide = false })
	L.cyl(m, "PlateBase", cf * CFrame.new(0, 0.03, 0), 0.92, 0.06, M.SmoothPlastic, L.H.cream, { CanCollide = false })
	L.cyl(m, "PlateRim", cf * CFrame.new(0, 0.06, 0), 1.18, 0.07, M.SmoothPlastic, L.H.whitewash, { CanCollide = false })
	L.cyl(m, "PlateBand", cf * CFrame.new(0, 0.095, 0), 1.12, 0.02, M.SmoothPlastic, L.H.slateBlue, { CanCollide = false })
	if withFood ~= false then
		L.box(m, "Roll", cf * CFrame.new(-0.14, 0.15, 0.06) * CFrame.Angles(0, 0.4, 0), Vector3.new(0.36, 0.16, 0.28), M.Sand, Color3.fromRGB(182, 134, 78), { CanCollide = false })
		L.box(m, "Cheese", cf * CFrame.new(0.18, 0.14, -0.1) * CFrame.Angles(0, -0.3, 0), Vector3.new(0.26, 0.14, 0.24), M.SmoothPlastic, L.H.mustard, { CanCollide = false })
	end
	return m
end

-- Populate a shelf or counter surface with small Synty props (books, jars, bottles, candles).
local CLUTTER = { "Item_BookPile_01", "Item_Jar_01", "Item_Potion_02", "Item_Book_01", "Item_Jar_02", "Prop_Candle_01", "Item_Potion_06" }
function L.shelfClutter(parent: Instance, cf: CFrame, len: number)
	local n = math.max(2, math.floor(len / 1.8))
	for i = 1, n do
		local x = -len / 2 + (i - 0.5) * len / n
		local mesh = L.fitMesh(parent, CLUTTER[i % #CLUTTER + 1], cf * CFrame.new(x, 0, 0) * CFrame.Angles(0, (i * 0.9) % 3, 0), Vector3.new(1.2, 1.3, 1.1), "Clutter")
		if mesh then
			mesh.CanCollide = false
		end
	end
end

-- Table with benches: wood meshes, candle, tankards, and plate seated flush on actual plank top.
function L.tableSet(parent: Instance, cf: CFrame)
	local tbl = L.fitMesh(parent, "Prop_Table_01", cf, Vector3.new(6.4, 3, 3.6), "Table")
	local topH = if tbl then tbl.Size.Y else 2.05
	local fallback = cf.Position.Y + topH
	local rot = cf - cf.Position
	local function onTop(lx: number, lz: number): CFrame
		local p = cf * CFrame.new(lx, 0, lz)
		local y = L.surfaceY(tbl, p.Position.X, p.Position.Z, fallback)
		return CFrame.new(p.Position.X, y, p.Position.Z) * rot
	end
	for _, z in { -2.8, 2.8 } do
		L.fitMesh(parent, "Prop_Bench_01", CFrame.lookAt(cf.Position + cf.LookVector * -z, cf.Position), Vector3.new(5.6, 2.2, 1.8), "Bench")
	end
	-- offset slightly off z=0 center plank seam so raycasts always hit the tabletop
	local candle = L.fitMesh(parent, "Prop_Candle_01", onTop(0.15, 0.28), Vector3.new(0.6, 0.9, 0.6), "Candle")
	if candle then
		candle.CanCollide = false
	end
	for _, x in { -1.8, 1.6 } do
		L.tankard(parent, onTop(x, 0.4 * x / 2) * CFrame.Angles(0, x * 0.5, 0))
	end
	L.plate(parent, onTop(-0.85, 0.45))
end

-- Fishing boat v4: 10-station curved flared hull, raked stem, rounded stern counter,
-- raked-windscreen wheelhouse with interior helm/binnacle/radar, A-frame trawl gallows.
-- cf: waterline centre, LookVector toward the bow (-Z).
function L.boat(parent: Instance, o: BoatOpts, cf: CFrame): Model
	local m = L.model(parent, o.name or "Boat")
	local len, beam = o.length or 44, o.beam or 14
	local col = o.color or L.H.slateBlue
	local darkCol = col:Lerp(L.H.tar, 0.28)
	local band = L.H.whitewash
	local free, draft = 3.4, 2.6
	local R = beam / 2
	local stem, stern = -len / 2, len / 2
	local P = function(x: number, y: number, z: number): Vector3
		return (cf * CFrame.new(x, y, z)).Position
	end

	local ts = { 0, 0.07, 0.16, 0.27, 0.42, 0.58, 0.74, 0.85, 0.94, 1.0 }
	local stations = {}
	for _, t in ts do
		local w: number
		if t <= 0.42 then
			w = math.max(0.28, R * (math.sin((t / 0.42) * math.pi / 2) ^ 0.6))
		elseif t <= 0.74 then
			w = R * (0.98 + 0.02 * math.sin(((t - 0.42) / 0.32) * math.pi))
		else
			local v = (t - 0.74) / 0.26
			w = R * (0.64 + 0.36 * math.cos(v * math.pi / 2))
		end
		local sheer: number
		if t < 0.55 then
			sheer = 1.45 * ((0.55 - t) / 0.55) ^ 1.5
		else
			sheer = 0.48 * ((t - 0.55) / 0.45) ^ 1.4
		end
		local flare = (1 - t) * 0.65 + 0.25
		table.insert(stations, {
			t = t,
			z = stem + t * len,
			w = w,
			sheer = sheer,
			flare = flare,
		})
	end

	-- Solid core hull & deck slabs across stations
	for i = 1, #stations - 1 do
		local a, b = stations[i], stations[i + 1]
		local avgSheer = (a.sheer + b.sheer) / 2
		local hullTop = free - 0.15 + avgSheer * 0.4
		local hullH = hullTop + draft
		local hullY = (hullTop - draft) / 2
		L.hullSlice(m, "Hull", cf, hullY, hullH, a.z, a.w * 0.94, b.z, b.w * 0.94, M.WoodPlanks, col)
		L.hullSlice(m, "BootTop", cf, 0.15, 0.55, a.z, a.w * 0.96 + 0.08, b.z, b.w * 0.96 + 0.08, M.WoodPlanks, L.H.oxblood)
		if a.t < 0.28 then
			-- Raised whaleback foredeck following bow sheer
			local fy = free + 0.55 + avgSheer * 0.65
			L.hullSlice(m, "ForeDeck", cf, fy, 0.35, a.z, a.w + a.flare * 0.5 - 0.2, b.z, b.w + b.flare * 0.5 - 0.2, M.WoodPlanks, L.H.deck)
		else
			L.hullSlice(m, "Deck", cf, free + 0.05, 0.3, a.z, a.w - 0.25, b.z, b.w - 0.25, M.WoodPlanks, L.H.deck)
		end
	end

	-- Flared curved topside planks, lower bilge strakes, bulwarks, sheer band, capping & stanchions
	for _, s in { -1, 1 } do
		for i = 1, #stations - 1 do
			local a, b = stations[i], stations[i + 1]
			local waBot, wbBot = a.w * 0.56, b.w * 0.56
			local waMid, wbMid = a.w * 0.94, b.w * 0.94
			local waTop, wbTop = a.w + a.flare, b.w + b.flare
			local yaTop, ybTop = free + a.sheer, free + b.sheer

			hullPlank(m, "Bilge", P(s * (waBot + waMid) / 2, -0.8, a.z), P(s * (wbBot + wbMid) / 2, -0.8, b.z), 2.5, 0.38, s * math.rad(-26), M.WoodPlanks, darkCol)
			hullPlank(m, "Topside", P(s * (waMid + waTop) / 2, (yaTop - 0.3) / 2, a.z), P(s * (wbMid + wbTop) / 2, (ybTop - 0.3) / 2, b.z), (yaTop + ybTop) / 2 + 0.6, 0.36, s * math.rad(-10), M.WoodPlanks, col)
			hullPlank(m, "Bulwark", P(s * (waTop - 0.1), yaTop + 0.9, a.z), P(s * (wbTop - 0.1), ybTop + 0.9, b.z), 1.85, 0.32, s * math.rad(-5), M.WoodPlanks, col)
			hullPlank(m, "SheerBand", P(s * (waTop + 0.05), yaTop - 0.35, a.z), P(s * (wbTop + 0.05), ybTop - 0.35, b.z), 0.72, 0.12, s * math.rad(-10), M.WoodPlanks, band)
			L.rod(m, "Capping", P(s * (waTop - 0.08), yaTop + 1.82, a.z), P(s * (wbTop - 0.08), ybTop + 1.82, b.z), 0.48, M.WoodPlanks, L.H.driftwood)
			L.rod(m, "RubRail", P(s * (waTop + 0.12), yaTop - 0.85, a.z), P(s * (wbTop + 0.12), ybTop - 0.85, b.z), 0.4, M.WoodPlanks, L.H.tar)

			if i >= 3 and i <= 9 then
				L.box(m, "BulwarkStanchion", cf * CFrame.new(s * (waTop - 0.34), yaTop + 0.85, a.z), Vector3.new(0.24, 1.6, 0.28), M.WoodPlanks, L.H.driftwood, { CanCollide = false })
			end
		end
	end

	-- Rounded stern transom counter + capping + nameplate
	local stn = stations[#stations]
	L.cyl(m, "HullStern", cf * CFrame.new(0, (free - draft) / 2, stn.z - stn.w * 0.25), stn.w * 2, free + draft, M.WoodPlanks, col)
	L.cyl(m, "DeckStern", cf * CFrame.new(0, free + 0.05, stn.z - stn.w * 0.25), stn.w * 2 - 0.5, 0.3, M.WoodPlanks, L.H.deck)
	L.box(m, "SternBulwark", cf * CFrame.new(0, free + stn.sheer + 0.9, stn.z + stn.w * 0.72), Vector3.new(stn.w * 1.4, 1.85, 0.38), M.WoodPlanks, col)
	L.rod(m, "SternCapping", P(-stn.w * 0.7, free + stn.sheer + 1.82, stn.z + stn.w * 0.72), P(stn.w * 0.7, free + stn.sheer + 1.82, stn.z + stn.w * 0.72), 0.48, M.WoodPlanks, L.H.driftwood)

	-- Raked 3-segment curved stem post + keel + bow forefoot
	L.rod(m, "Keel", P(0, -draft - 0.1, stem + 1.4), P(0, -draft - 0.1, stern - 1), 0.65, M.WoodPlanks, L.H.tar)
	L.rod(m, "StemA", P(0, -draft, stem + 1.3), P(0, 0.2, stem + 0.35), 0.68, M.WoodPlanks, L.H.tar)
	L.rod(m, "StemB", P(0, 0.2, stem + 0.35), P(0, free + 1.3, stem - 0.35), 0.64, M.WoodPlanks, L.H.tar)
	L.rod(m, "StemC", P(0, free + 1.3, stem - 0.35), P(0, free + 3.25, stem - 0.75), 0.56, M.WoodPlanks, L.H.driftwood)

	for _, s in { -1, 1 } do
		for _, fz in { -len * 0.04, len * 0.16 } do
			L.cyl(m, "TyreFender", cf * CFrame.new(s * (R + 0.75), free - 1.5, fz) * CFrame.Angles(0, 0, math.rad(90)), 2, 0.7, M.Fabric, Color3.fromRGB(26, 26, 28))
			L.rope(m, P(s * (R + 0.3), free + 1.8, fz), P(s * (R + 0.75), free - 0.6, fz), 0.05, 0.14)
		end
		local np = P(s * (R + 0.45), free + 0.9, -len * 0.08)
		local plate = L.box(m, "NamePlate", CFrame.lookAt(np, np + (P(s, 0, 0) - P(0, 0, 0))), Vector3.new(4.4, 0.9, 0.1), M.WoodPlanks, band)
		L.label(plate, Enum.NormalId.Front, string.upper((string.gsub(o.name or "", "^[^_]*_", ""))), L.H.tar, Enum.Font.Antique)
	end

	-- Detailed Wheelhouse: raked windscreen + mullions + visor + nav lights + helm + radar
	if o.cabin ~= false then
		local cz = len * 0.06
		local cw, cl, ch = beam * 0.54, len * 0.21, 5.4
		local y0 = free + 0.2
		L.box(m, "WheelhouseCoaming", cf * CFrame.new(0, y0 + 0.65, cz), Vector3.new(cw + 0.2, 1.3, cl + 0.2), M.WoodPlanks, col)
		L.box(m, "WheelhouseBack", cf * CFrame.new(0, y0 + ch / 2, cz + cl / 2 - 0.25), Vector3.new(cw, ch, 0.5), M.WoodPlanks, band)
		for _, s in { -1, 1 } do
			L.box(m, "WheelhouseSide", cf * CFrame.new(s * (cw / 2 - 0.25), y0 + ch / 2, cz + cl * 0.05), Vector3.new(0.5, ch, cl * 0.9), M.WoodPlanks, band)
			L.box(m, "CabinDoor", cf * CFrame.new(s * (cw / 2 + 0.06), y0 + 2.3, cz + cl * 0.18), Vector3.new(0.14, 4.2, cl * 0.26), M.WoodPlanks, col)
			L.cyl(m, "DoorPorthole", cf * CFrame.new(s * (cw / 2 + 0.15), y0 + 3.4, cz + cl * 0.18) * CFrame.Angles(0, 0, math.rad(90)), 0.75, 0.14, M.Metal, L.H.brass, { CanCollide = false })
			-- Port red / Starboard green nav light boxes
			local navCol = if s < 0 then Color3.fromRGB(220, 60, 50) else Color3.fromRGB(60, 210, 110)
			L.box(m, "NavLightBox", cf * CFrame.new(s * (cw / 2 + 0.32), y0 + ch - 0.4, cz - cl * 0.12), Vector3.new(0.45, 0.65, 0.9), M.Metal, L.H.iron)
			L.box(m, "NavLightLens", cf * CFrame.new(s * (cw / 2 + 0.35), y0 + ch - 0.4, cz - cl * 0.45), Vector3.new(0.28, 0.4, 0.35), M.Neon, navCol, { CanCollide = false })
		end
		-- Raked forward bridge front with 3 framed windows
		local frontAngle = CFrame.Angles(math.rad(-10), 0, 0)
		local fcf = cf * CFrame.new(0, y0 + ch / 2, cz - cl / 2) * frontAngle
		L.box(m, "WheelhouseFrontLow", fcf * CFrame.new(0, -ch * 0.22, 0), Vector3.new(cw, ch * 0.56, 0.45), M.WoodPlanks, band)
		L.box(m, "WheelhouseFrontTop", fcf * CFrame.new(0, ch * 0.38, 0), Vector3.new(cw, ch * 0.24, 0.45), M.WoodPlanks, band)
		local glassCol = if o.lit then Color3.fromRGB(240, 196, 120) else Color3.fromRGB(48, 62, 74)
		L.box(m, "Windscreen", fcf * CFrame.new(0, ch * 0.16, 0), Vector3.new(cw - 1.1, 1.6, 0.14), M.Glass, glassCol, { Transparency = if o.lit then 0.22 else 0.48, CanCollide = false })
		for _, mx in { -cw * 0.26, 0, cw * 0.26 } do
			L.box(m, "WindscreenMullion", fcf * CFrame.new(mx, ch * 0.16, -0.02), Vector3.new(0.2, 1.7, 0.3), M.WoodPlanks, L.H.driftwood, { CanCollide = false })
		end
		-- Sun-visor brow + overhanging roof + radar + searchlight + exhaust stack
		L.box(m, "BridgeVisor", cf * CFrame.new(0, y0 + ch - 0.1, cz - cl / 2 - 0.8) * CFrame.Angles(math.rad(-14), 0, 0), Vector3.new(cw + 0.8, 0.2, 1.3), M.WoodPlanks, col)
		L.box(m, "Roof", cf * CFrame.new(0, y0 + ch + 0.2, cz), Vector3.new(cw + 1.1, 0.35, cl + 1.2), M.WoodPlanks, col)
		L.box(m, "RoofUpper", cf * CFrame.new(0, y0 + ch + 0.45, cz), Vector3.new(cw + 0.3, 0.25, cl + 0.4), M.WoodPlanks, L.H.tar)
		L.cyl(m, "RadarPost", cf * CFrame.new(-cw * 0.2, y0 + ch + 1.2, cz - 0.5), 0.35, 1.4, M.Metal, L.H.iron)
		L.box(m, "RadarScanner", cf * CFrame.new(-cw * 0.2, y0 + ch + 2.0, cz - 0.5) * CFrame.Angles(0, 0.6, 0), Vector3.new(2.8, 0.35, 0.45), M.Metal, L.H.whitewash)
		L.cyl(m, "Searchlight", cf * CFrame.new(cw * 0.22, y0 + ch + 1.0, cz - cl * 0.35) * CFrame.Angles(math.rad(90), 0, 0), 0.75, 1.1, M.Metal, L.H.brass)
		L.cyl(m, "Exhaust", cf * CFrame.new(cw / 2 - 0.9, y0 + ch + 1.8, cz + cl / 2 - 0.8), 0.65, 3.2, M.Metal, L.H.iron)
		L.cyl(m, "ExhaustRing", cf * CFrame.new(cw / 2 - 0.9, y0 + ch + 3.4, cz + cl / 2 - 0.8), 0.85, 0.28, M.Metal, L.H.brass)
		L.cyl(m, "Lifebuoy", cf * CFrame.new(0, y0 + 2.8, cz + cl / 2 + 0.22) * CFrame.Angles(math.rad(90), 0, 0), 2.2, 0.4, M.Plastic, L.H.buoy)
		-- Interior helm wheel & binnacle compass
		L.fitMesh(m, "Veh_Steering_Wheel_01", cf * CFrame.new(0, y0 + 3.2, cz - cl * 0.28) * CFrame.Angles(math.rad(-25), 0, 0), Vector3.new(1.8, 1.8, 1.8), "Helm")
		L.cyl(m, "Binnacle", cf * CFrame.new(0.8, y0 + 2.0, cz - cl * 0.32), 0.55, 2.2, M.Metal, L.H.brass, { CanCollide = false })
		if o.lit then
			local lamp = L.box(m, "CabinLight", cf * CFrame.new(0, y0 + 4.2, cz), Vector3.new(0.5, 0.5, 0.5), M.Neon, L.C.lampWarm, { CanCollide = false, Transparency = 0.2 })
			local pl = Instance.new("PointLight")
			pl.Color = L.C.lampWarm
			pl.Range = 18
			pl.Brightness = 0.95
			pl.Parent = lamp
		end
	end

	-- Forward mast, boom derrick, stays, and stern A-frame trawl gallows
	if o.mast ~= false then
		local mz = -len * 0.16
		local top = free + 18.5
		L.cyl(m, "Mast", cf * CFrame.new(0, (free + top) / 2, mz), 0.7, top - free, M.WoodPlanks, L.H.driftwood)
		L.rod(m, "CrossTree", P(-2.6, top - 3.2, mz), P(2.6, top - 3.2, mz), 0.3, M.WoodPlanks, L.H.driftwood)
		L.rod(m, "DerrickBoom", P(0, free + 6.5, mz + 0.5), P(0, free + 11.5, mz + len * 0.24), 0.42, M.WoodPlanks, L.H.driftwood)
		L.cyl(m, "MastLamp", cf * CFrame.new(0, top + 0.35, mz), 0.65, 0.75, M.Metal, L.H.iron)
		L.ball(m, "MastBulb", P(0, top + 0.85, mz), 0.45, M.Neon, Color3.fromRGB(255, 220, 140), { CanCollide = false })
		L.rope(m, P(0, top - 0.5, mz), P(0, free + 3.0, stem - 0.4), 0.2, 0.12)
		for _, s in { -1, 1 } do
			L.rope(m, P(s * 2.5, top - 3.2, mz), P(s * (R - 0.1), free + 1.8, mz + 2), 0.1, 0.12)
		end

		local gz = stern - 3.0
		local gw = stn.w * 0.78
		for _, s in { -1, 1 } do
			L.rod(m, "GantryLeg", P(s * gw, free + 0.2, gz), P(s * (gw - 0.9), free + 8.8, gz + 1.6), 0.5, M.Metal, L.H.oxblood)
			L.rod(m, "GantryStay", P(s * gw, free + 0.2, gz - 3.6), P(s * (gw - 0.9), free + 8.8, gz + 1.6), 0.35, M.Metal, L.H.iron)
			L.box(m, "OtterBoard", cf * CFrame.new(s * (gw - 0.2), free + 2.4, gz - 0.5) * CFrame.Angles(0, 0, s * math.rad(-10)), Vector3.new(0.35, 3.2, 2.2), M.WoodPlanks, L.H.tar)
		end
		L.rod(m, "GantryBeam", P(-(gw - 0.9), free + 8.8, gz + 1.6), P(gw - 0.9, free + 8.8, gz + 1.6), 0.55, M.Metal, L.H.oxblood)
		L.box(m, "GantryBlock", cf * CFrame.new(0, free + 8.0, gz + 1.6), Vector3.new(0.7, 1, 0.5), M.Metal, L.H.iron)
		L.rope(m, P(0, top - 0.5, mz), P(0, free + 8.8, gz + 1.6), 0.4, 0.12)
	end

	-- Foredeck windlass, trawl winch & net drum, fish hatch, fish crates
	L.cyl(m, "BowWindlass", cf * CFrame.new(0, free + 1.9, -len * 0.34) * CFrame.Angles(0, 0, math.rad(90)), 1.5, 3.2, M.Metal, L.H.iron)
	local dz = stern - R * 0.65
	for _, s in { -1, 1 } do
		L.box(m, "DrumStand", cf * CFrame.new(s * beam * 0.22, free + 1.2, dz), Vector3.new(0.4, 2.2, 1.2), M.Metal, L.H.iron)
		L.cyl(m, "DrumFlange", cf * CFrame.new(s * beam * 0.2, free + 1.6, dz) * CFrame.Angles(0, 0, math.rad(90)), 2.6, 0.2, M.Metal, L.H.iron)
	end
	L.cyl(m, "NetDrum", cf * CFrame.new(0, free + 1.6, dz) * CFrame.Angles(0, 0, math.rad(90)), 1.9, beam * 0.4, M.Fabric, L.H.net:Lerp(Color3.new(0, 0, 0), 0.35))
	L.box(m, "FishHatch", cf * CFrame.new(0, free + 0.5, -len * 0.06), Vector3.new(beam * 0.34, 0.75, 3.2), M.WoodPlanks, L.H.tar)
	L.box(m, "HatchCoaming", cf * CFrame.new(0, free + 0.92, -len * 0.06), Vector3.new(beam * 0.36, 0.16, 3.4), M.WoodPlanks, L.H.driftwood)
	L.crate(m, cf * CFrame.new(beam * 0.26, free + 0.2, len * 0.18), 1.8)
	L.crate(m, cf * CFrame.new(-beam * 0.26, free + 0.2, len * 0.2) * CFrame.Angles(0, 0.4, 0), 1.8)
	return m
end

-- =====================================================================================
-- Sculpted Fish, Crabs, Market Stalls, & Synty Crates/Barrels (2026-11-16). Later definitions win.
-- =====================================================================================

local function ellipsoid(parent: Instance, name: string, cf: CFrame, size: Vector3, mat: Enum.Material, color: Color3, extra: { [string]: any }?): BasePart
	local p = L.box(parent, name, cf, size, mat, color, extra)
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Parent = p
	return p
end

-- Sculpted multi-part fish: head faces -Z, tail +Z, dorsal +Y. CanCollide = false.
function L.fish(parent: Instance, cf: CFrame, len: number?, speciesColor: Color3?): Model
	local l = len or 2.0
	local col = speciesColor or Color3.fromRGB(132, 152, 168)
	local bellyCol = col:Lerp(Color3.fromRGB(228, 232, 226), 0.65)
	local backCol = col:Lerp(Color3.fromRGB(32, 42, 52), 0.48)
	local finCol = col:Lerp(Color3.fromRGB(64, 72, 78), 0.42)
	local m = L.model(parent, "Fish")

	local body = ellipsoid(m, "Body", cf * CFrame.new(0, 0, -0.04 * l), Vector3.new(0.22 * l, 0.28 * l, 0.62 * l), M.SmoothPlastic, col, { Reflectance = 0.08, CanCollide = false })
	m.PrimaryPart = body
	ellipsoid(m, "Belly", cf * CFrame.new(0, -0.045 * l, -0.04 * l), Vector3.new(0.18 * l, 0.19 * l, 0.54 * l), M.SmoothPlastic, bellyCol, { CanCollide = false })
	ellipsoid(m, "BackRidge", cf * CFrame.new(0, 0.075 * l, -0.02 * l), Vector3.new(0.13 * l, 0.13 * l, 0.52 * l), M.SmoothPlastic, backCol, { CanCollide = false })

	-- Snout upper/lower wedges tapering cleanly to the nose at -Z
	local snoutUp = L.wedge(m, "SnoutUpper", cf * CFrame.new(0, 0.035 * l, -0.35 * l), Vector3.new(0.14 * l, 0.11 * l, 0.20 * l), M.SmoothPlastic, backCol:Lerp(col, 0.5))
	snoutUp.CanCollide = false
	local snoutLow = L.wedge(m, "SnoutLower", cf * CFrame.new(0, -0.035 * l, -0.35 * l) * CFrame.Angles(0, 0, math.rad(180)), Vector3.new(0.13 * l, 0.09 * l, 0.19 * l), M.SmoothPlastic, bellyCol)
	snoutLow.CanCollide = false

	-- Tail peduncle + forked V-tail fins
	L.box(m, "TailPeduncle", cf * CFrame.new(0, 0, 0.29 * l), Vector3.new(0.08 * l, 0.11 * l, 0.18 * l), M.SmoothPlastic, col, { CanCollide = false })
	for _, s in { -1, 1 } do
		local tf = L.wedge(m, "TailFin", cf * CFrame.new(0, s * 0.07 * l, 0.42 * l) * CFrame.Angles(s * math.rad(-26), 0, if s < 0 then math.rad(180) else 0), Vector3.new(0.025 * l, 0.075 * l, 0.20 * l), M.SmoothPlastic, finCol)
		tf.CanCollide = false
	end

	-- Dorsal fin, side pectoral fins, gill slits, and eyes
	local dorsal = L.wedge(m, "DorsalFin", cf * CFrame.new(0, 0.155 * l, 0.03 * l), Vector3.new(0.025 * l, 0.105 * l, 0.22 * l), M.SmoothPlastic, finCol)
	dorsal.CanCollide = false
	for _, s in { -1, 1 } do
		L.box(m, "PectoralFin", cf * CFrame.new(s * 0.11 * l, -0.035 * l, -0.14 * l) * CFrame.Angles(math.rad(-14), s * math.rad(26), s * math.rad(20)), Vector3.new(0.022 * l, 0.07 * l, 0.15 * l), M.SmoothPlastic, finCol, { CanCollide = false })
		L.box(m, "GillLine", cf * CFrame.new(s * 0.102 * l, 0, -0.19 * l) * CFrame.Angles(math.rad(10), 0, 0), Vector3.new(0.018 * l, 0.14 * l, 0.025 * l), M.SmoothPlastic, Color3.fromRGB(48, 34, 36), { CanCollide = false })
		ellipsoid(m, "Eye", cf * CFrame.new(s * 0.075 * l, 0.032 * l, -0.29 * l), Vector3.new(0.03 * l, 0.055 * l, 0.055 * l), M.SmoothPlastic, Color3.fromRGB(220, 214, 190), { CanCollide = false })
		ellipsoid(m, "Pupil", cf * CFrame.new(s * 0.086 * l, 0.032 * l, -0.29 * l), Vector3.new(0.018 * l, 0.032 * l, 0.032 * l), M.SmoothPlastic, Color3.fromRGB(16, 16, 20), { CanCollide = false })
	end
	return m
end

-- Sculpted crab with carapace, eye stalks, twin pincer claws, and 6 jointed legs. cf: base centre.
function L.crab(parent: Instance, cf: CFrame, scale: number?): Model
	local s = scale or 1.0
	local shellCol = Color3.fromRGB(166, 66, 44)
	local darkCol = Color3.fromRGB(118, 42, 30)
	local clawCol = Color3.fromRGB(192, 86, 54)
	local m = L.model(parent, "Crab")
	local body = ellipsoid(m, "Carapace", cf * CFrame.new(0, 0.19 * s, 0), Vector3.new(1.02 * s, 0.32 * s, 0.82 * s), M.SmoothPlastic, shellCol, { CanCollide = false })
	m.PrimaryPart = body
	ellipsoid(m, "ShellRidge", cf * CFrame.new(0, 0.27 * s, 0.04 * s), Vector3.new(0.68 * s, 0.18 * s, 0.50 * s), M.SmoothPlastic, darkCol, { CanCollide = false })
	for _, side in { -1, 1 } do
		L.box(m, "EyeStalk", cf * CFrame.new(side * 0.16 * s, 0.26 * s, -0.40 * s), Vector3.new(0.05 * s, 0.12 * s, 0.05 * s), M.SmoothPlastic, darkCol, { CanCollide = false })
		ellipsoid(m, "Eye", cf * CFrame.new(side * 0.16 * s, 0.33 * s, -0.42 * s), Vector3.one * (0.08 * s), M.SmoothPlastic, Color3.fromRGB(20, 20, 22), { CanCollide = false })
		-- Front pincers
		L.box(m, "ClawArm", cf * CFrame.new(side * 0.44 * s, 0.16 * s, -0.34 * s) * CFrame.Angles(0, -side * 0.45, 0), Vector3.new(0.14 * s, 0.12 * s, 0.36 * s), M.SmoothPlastic, clawCol, { CanCollide = false })
		ellipsoid(m, "Pincer", cf * CFrame.new(side * 0.38 * s, 0.18 * s, -0.58 * s) * CFrame.Angles(0, side * 0.4, 0), Vector3.new(0.22 * s, 0.16 * s, 0.32 * s), M.SmoothPlastic, clawCol, { CanCollide = false })
		-- 3 jointed walking legs per side touching ground
		for i, zOff in { -0.06, 0.12, 0.30 } do
			local legAngle = (i - 2) * 0.24
			L.box(m, "LegUpper", cf * CFrame.new(side * 0.56 * s, 0.14 * s, zOff * s) * CFrame.Angles(0, -side * legAngle, -side * 0.35), Vector3.new(0.38 * s, 0.07 * s, 0.08 * s), M.SmoothPlastic, darkCol, { CanCollide = false })
			L.box(m, "LegTip", cf * CFrame.new(side * 0.76 * s, 0.09 * s, (zOff + 0.04) * s) * CFrame.Angles(0, -side * legAngle, -side * 1.15), Vector3.new(0.22 * s, 0.06 * s, 0.07 * s), M.SmoothPlastic, darkCol, { CanCollide = false })
		end
	end
	return m
end

local FISH_SPECIES = {
	cod = { Color3.fromRGB(136, 134, 114), Color3.fromRGB(148, 146, 126) },
	mackerel = { Color3.fromRGB(116, 148, 170), Color3.fromRGB(146, 166, 180) },
	salmon = { Color3.fromRGB(172, 114, 108), Color3.fromRGB(154, 122, 124) },
	kippers = { Color3.fromRGB(156, 104, 52), Color3.fromRGB(138, 88, 42) },
}

-- Slatted wooden fishmonger tray packed with irregular crushed ice and 4-5 angled sculpted fish/crabs. cf: base centre.
function L.fishTray(parent: Instance, cf: CFrame, variety: string?): Model
	local m = L.model(parent, "FishTray")
	local r = L.rng
	-- Slatted bottom planks (rest at cf.Y)
	for i = -1, 1 do
		local slat = L.box(m, "TraySlat", cf * CFrame.new(i * 0.72, 0.04, 0), Vector3.new(0.62, 0.08, 2.56), M.WoodPlanks, L.H.driftwood)
		if i == 0 then
			m.PrimaryPart = slat
		end
	end
	-- Tray rim rails
	for _, s in { -1, 1 } do
		L.box(m, "TraySide", cf * CFrame.new(s * 1.12, 0.22, 0), Vector3.new(0.12, 0.38, 2.72), M.WoodPlanks, L.C.woodDark)
		L.box(m, "TrayEnd", cf * CFrame.new(0, 0.22, s * 1.30), Vector3.new(2.36, 0.38, 0.12), M.WoodPlanks, L.C.woodDark)
	end
	-- Mounded irregular crushed ice chunks
	L.box(m, "IceBed", cf * CFrame.new(0, 0.20, 0), Vector3.new(2.08, 0.22, 2.42), M.Ice, Color3.fromRGB(210, 230, 238), { CanCollide = false })
	for i = 1, 8 do
		local ix = r:NextNumber(-0.75, 0.75)
		local iz = r:NextNumber(-0.92, 0.92)
		L.box(m, "IceChunk", cf * CFrame.new(ix, 0.31 + r:NextNumber(0, 0.06), iz) * CFrame.Angles(r:NextNumber(-0.3, 0.3), r:NextNumber(0, 3.14), r:NextNumber(-0.3, 0.3)), Vector3.new(r:NextNumber(0.32, 0.56), r:NextNumber(0.18, 0.28), r:NextNumber(0.32, 0.58)), M.Ice, Color3.fromRGB(224, 240, 246), { Transparency = 0.15, CanCollide = false })
	end
	local kind = variety or "mackerel"
	if kind == "crab" then
		L.crab(m, cf * CFrame.new(-0.38, 0.34, -0.55) * CFrame.Angles(0, 0.4, 0), 0.92)
		L.crab(m, cf * CFrame.new(0.42, 0.34, 0.38) * CFrame.Angles(0, -0.7, 0), 0.86)
		L.fish(m, cf * CFrame.new(-0.35, 0.39, 0.65) * CFrame.Angles(0, 1.35, math.rad(90)), 1.55, FISH_SPECIES.mackerel[1])
		L.fish(m, cf * CFrame.new(0.36, 0.39, -0.45) * CFrame.Angles(0, 1.15, math.rad(90)), 1.45, FISH_SPECIES.cod[1])
	else
		local pal = FISH_SPECIES[kind] or FISH_SPECIES.mackerel
		local spots = { { -0.42, -0.52, 0.35, 1.7 }, { 0.36, -0.46, 0.18, 1.65 }, { -0.10, 0.05, 0.55, 1.85 }, { 0.45, 0.48, 0.25, 1.55 }, { -0.38, 0.58, 0.45, 1.6 } }
		for i, sp in spots do
			local fcf = cf * CFrame.new(sp[1], 0.38 + (i % 2) * 0.04, sp[2]) * CFrame.Angles(math.rad(-4 + i * 2), sp[3], math.rad(90))
			L.fish(m, fcf, sp[4], pal[(i % #pal) + 1])
		end
	end
	return m
end

-- Synty bevelled wooden crates (Prop_Crate_Wood_01..04) with fallback. cf: centre of base.
local CRATE_MESHES = { "Prop_Crate_Wood_01", "Prop_Crate_Wood_02", "Prop_Crate_Wood_03", "Prop_Crate_Wood_04" }
function L.crate(parent: Instance, cf: CFrame, size: number?, color: Color3?)
	local s = size or 3
	local pat = CRATE_MESHES[L.rng:NextInteger(1, #CRATE_MESHES)]
	local mesh = L.fitMesh(parent, pat, cf, Vector3.new(s, s, s), "Crate")
	if mesh then
		if color then
			mesh.Color = Color3.new(1, 1, 1):Lerp(color, 0.22)
		end
		return
	end
	L.box(parent, "Crate", cf * CFrame.new(0, s / 2, 0), Vector3.new(s, s, s), M.WoodPlanks, color or L.C.wood)
	for _, y in { 0.2, s - 0.2 } do
		L.box(parent, "CrateBand", cf * CFrame.new(0, y, 0), Vector3.new(s + 0.2, 0.3, s + 0.2), M.WoodPlanks, L.C.woodDark)
	end
end

-- Synty hooped oak barrels (Prop_Barrel_01/02) with fallback. cf: centre of base.
function L.barrel(parent: Instance, cf: CFrame, color: Color3?)
	local useTilt = L.rng:NextNumber() < 0.22
	local pat = if useTilt then "Prop_Barrel_02" else "Prop_Barrel_01"
	local fit = if useTilt then Vector3.new(2.6, 3.6, 3.2) else Vector3.new(2.7, 3.6, 2.7)
	local mesh = L.fitMesh(parent, pat, cf * CFrame.Angles(0, L.rng:NextNumber(0, 6.28), 0), fit, "Barrel")
	if mesh then
		if color then
			mesh.Color = Color3.new(1, 1, 1):Lerp(color, 0.25)
		end
		return
	end
	L.cyl(parent, "Barrel", cf * CFrame.new(0, 1.75, 0), 2.6, 3.5, M.WoodPlanks, color or L.C.woodDark)
	for _, y in { 0.7, 2.8 } do
		L.cyl(parent, "Hoop", cf * CFrame.new(0, y, 0), 2.75, 0.25, M.Metal, L.H.iron)
	end
end

-- Market stall with striped canvas canopy, fish trays, brass scales, preserve jars, bread loaves & crates.
function L.stall(parent: Instance, cf: CFrame, color: Color3, goods: Color3?): Model
	local m = L.model(parent, "Stall")
	for _, p in { { -4, -2.5 }, { 4, -2.5 }, { -4, 2.5 }, { 4, 2.5 } } do
		L.box(m, "Post", cf * CFrame.new(p[1], 4, p[2]), Vector3.new(0.5, 8, 0.5), M.WoodPlanks, L.H.tar)
	end
	L.box(m, "Counter", cf * CFrame.new(0, 2.8, -1.6), Vector3.new(8.4, 0.5, 3.4), M.WoodPlanks, L.C.wood)
	L.box(m, "CounterFront", cf * CFrame.new(0, 1.4, -3.1), Vector3.new(8.4, 2.6, 0.3), M.WoodPlanks, L.C.woodDark)
	for i = -3, 3 do
		L.box(m, "Canopy", cf * CFrame.new(i * 1.3, 8.2, -0.4) * CFrame.Angles(math.rad(14), 0, 0), Vector3.new(1.3, 0.2, 7.4), M.Fabric, if i % 2 == 0 then color else L.H.cream)
	end
	local topY = 3.05
	local varieties = { "cod", "mackerel", "salmon", "crab" }
	local v1 = varieties[L.rng:NextInteger(1, #varieties)]
	L.fishTray(m, cf * CFrame.new(-2.45, topY, -1.6) * CFrame.Angles(0, 0.04, 0), v1)
	if not goods then
		local v2 = varieties[L.rng:NextInteger(1, #varieties)]
		L.fishTray(m, cf * CFrame.new(0.25, topY, -1.6) * CFrame.Angles(0, -0.05, 0), v2)
	else
		-- Wooden baker's tray with golden crusted loaves
		L.box(m, "LoafTray", cf * CFrame.new(0.25, topY + 0.05, -1.6), Vector3.new(2.2, 0.1, 2.5), M.WoodPlanks, L.H.driftwood)
		for _, lx in { -0.48, 0.48 } do
			for _, lz in { -0.58, 0.45 } do
				ellipsoid(m, "Loaf", cf * CFrame.new(0.25 + lx, topY + 0.30, -1.6 + lz) * CFrame.Angles(0, lx * 0.4, 0), Vector3.new(0.82, 0.44, 1.15), M.Sand, Color3.fromRGB(178, 128, 72), { CanCollide = false })
			end
		end
	end
	local scale = L.fitMesh(m, "Item_Scale_01", cf * CFrame.new(2.85, topY, -1.45) * CFrame.Angles(0, 0.15, 0), Vector3.new(1.6, 1.5, 0.8), "StallScale")
	if scale then
		scale.CanCollide = false
	end
	for _, jp in { { "Item_Jar_01", 2.05, -2.35 }, { "Item_Jar_02", 2.25, -0.75 }, { "Item_Jar_01", 3.35, -2.30 } } do
		local jar = L.fitMesh(m, jp[1], cf * CFrame.new(jp[2], topY, jp[3]), Vector3.new(0.65, 0.75, 0.65), "StallJar")
		if jar then
			jar.CanCollide = false
		end
	end
	L.crate(m, cf * CFrame.new(-2.5, 0, 1.6), 2.2)
	L.crate(m, cf * CFrame.new(1.8, 0, 1.4) * CFrame.Angles(0, 0.3, 0), 2.2)
	return m
end
