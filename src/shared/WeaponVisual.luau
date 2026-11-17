--!strict
-- Builds the visible gun (held model on the server, first-person viewmodel on the client) from
-- ReplicatedStorage.WeaponModels. Every model's PrimaryPart has a HandleAttachment (grip) and a
-- TipAttachment (muzzle); the gun is posed by its grip with -Z running along the barrel.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponVisual = {}

export type Visual = {
	model: Model,
	root: BasePart,
	tip: Vector3, -- muzzle position in grip space
	place: (grip: CFrame) -> (), -- put the grip at `grip` (LookVector = barrel direction)
}

-- modelName may be nil or unknown (weapons without their own mesh yet): falls back to the rifle.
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
	-- grip frame in root space: at the handle, looking level toward the muzzle
	local gripInRoot = CFrame.lookAt(h, Vector3.new(t.X, h.Y, t.Z))
	local rootInPivot = model:GetPivot():ToObjectSpace(root.CFrame)
	local offset = (rootInPivot * gripInRoot):Inverse() -- pivot = grip * offset

	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if tint then -- upgraded guns: bare metal in the upgrade colour
				d.Color = tint
				d.Material = Enum.Material.Metal
				if d:IsA("MeshPart") then
					d.TextureID = ""
				end
			end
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
