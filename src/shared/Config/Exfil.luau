--!strict
-- Endgame extraction.
local Exfil = {
	Cost = 5000, -- pooled from the whole team, activator pays first
	FirstRound = 10, -- legacy field (evacuation now requires Saltmarrow Light ignition)
	RoundInterval = 5,
	Countdown = 90,
	HordeSize = 30,
	ClearRadius = 40, -- zombies inside this radius of the landing pad must be dead at 0:00
}

-- Evacuation is available strictly once the Saltmarrow Lighthouse Beacon is lit.
function Exfil.isAvailable(beaconLit: boolean): boolean
	return beaconLit == true
end

return Exfil
