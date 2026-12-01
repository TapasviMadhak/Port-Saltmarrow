--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponVisual = {}

local TINT_FLOOR = 0.25
local TINT_CEILING = 0.78
local KEEP_MATERIALS: { [Enum.Material]: boolean } = {
	[Enum.Material.Wood] = true,
	[Enum.Material.Glass] = true,
	[Enum.Material.Fabric] = true,
	[Enum.Material.SmoothPlastic] = true,
}

local function brightness(color: Color3): number
	return color.R * 0.3 + color.G * 0.59 + color.B * 0.11
end

local function applyTint(part: BasePart, tint: Color3)
	if part.Material == Enum.Material.Neon then
		part.Color = tint:Lerp(Color3.new(1, 1, 1), 0.35)
		return
	end
	if KEEP_MATERIALS[part.Material] then
		return
	end
	local strength = math.clamp(TINT_FLOOR + brightness(part.Color) * 0.82, TINT_FLOOR, TINT_CEILING)
	part.Color = part.Color:Lerp(tint, strength)
	part.Material = Enum.Material.Metal
	if part:IsA("MeshPart") then
		part.TextureID = ""
	end
end

local function tintEffects(effect: Instance, tint: Color3)
	if effect:IsA("PointLight") then
		effect.Color = tint
	elseif effect:IsA("ParticleEmitter") then
		effect.Color = ColorSequence.new(tint:Lerp(Color3.new(1, 1, 1), 0.5), tint)
	end
end

export type Visual = {
	model: Model,
	root: BasePart,
	tip: Vector3,
	place: (grip: CFrame) -> (),
}

function WeaponVisual.build(modelName: string?, tint: Color3?): Visual?
	local folder = ReplicatedStorage:FindFirstChild("WeaponModels")
	local source = folder and (folder:FindFirstChild(modelName or "") or folder:FindFirstChild("AutoRifle"))
	if not source or not source:IsA("Model") or not source.PrimaryPart then
		return nil
	end
	local model = source:Clone()
	local root = model.PrimaryPart :: BasePart
	local handle = root:FindFirstChild("HandleAttachment") :: Attachment?
	local tipAt = root:FindFirstChild("TipAttachment") :: Attachment?
	local h = if handle then handle.Position else Vector3.zero
	local t = if tipAt then tipAt.Position else h - Vector3.zAxis

	local gripInRoot = CFrame.lookAt(h, Vector3.new(t.X, h.Y, t.Z))
	local rootInPivot = model:GetPivot():ToObjectSpace(root.CFrame)
	local offset = (rootInPivot * gripInRoot):Inverse()

	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if tint then
				applyTint(d, tint)
			end
		elseif tint then
			tintEffects(d, tint)
		end
	end
	return {
		model = model,
		root = root,
		tip = gripInRoot:PointToObjectSpace(t),
		place = function(grip: CFrame)
			model:PivotTo(grip * offset)
		end,
	}
end

return WeaponVisual
