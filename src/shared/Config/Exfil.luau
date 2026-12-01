--!strict

local Exfil = {
	Cost = 3500,
	HordeSize = 14,
	DockPosition = Vector3.new(-36, 4, 160),
}

function Exfil.isAvailable(beaconLit: boolean): boolean
	return beaconLit == true
end

return Exfil
