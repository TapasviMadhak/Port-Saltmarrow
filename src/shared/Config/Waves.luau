--!strict
-- Round scaling formulas.
local Waves = {
	FirstIntermission = 8,
	IntermissionTime = 12, -- breather between waves; they keep rolling until the team opens the next zone
	ObjectiveBreak = 30, -- longer window the first time a zone is cleared, to reach its objectives
	BaseCount = 6,
	CountPerRound = 2,
	ExtraPlayerMultiplier = 0.55, -- each extra player adds 55% of the solo count
	MaxAlive = 24,
	BaseHealth = 90,
	HealthGrowth = 1.11,
	SpecialRoundInterval = 5,
	SprintRound = 12, -- walk speed reaches its sprint value by this round
	ShambleSpeed = 5.5,
	SprintSpeed = 18.5,
}

function Waves.zombieCount(round: number, playerCount: number?): number
	local solo = if round == 1
		then 6
		elseif round == 2 then 8
		elseif round == 3 then 10
		elseif round == 4 then 13
		else math.floor(4 + round * 2.2 + (round - 4) * 1.3)
	local scale = 1 + 0.55 * math.max(0, (playerCount or 1) - 1)
	return math.floor(solo * scale)
end

-- Gentle early HP curve with mild co-op team scaling (+12% per extra player).
function Waves.health(round: number, playerCount: number?): number
	local base = if round <= 1
		then 90
		elseif round == 2 then 115
		elseif round == 3 then 140
		else math.floor(140 * (1.11 ^ (round - 3)))
	local teamScale = 1 + 0.12 * math.max(0, (playerCount or 1) - 1)
	return math.floor(base * teamScale)
end

-- Returns (min, max) walk speed for normal zombies; each zombie picks a random value in range.
function Waves.speedRange(round: number): (number, number)
	if round <= 1 then
		return 5.5, 7.0
	elseif round == 2 then
		return 6.0, 8.0
	elseif round == 3 then
		return 6.5, 9.5
	elseif round == 4 then
		return 7.5, 11.0
	end
	local t = math.clamp((round - 4) / math.max(1, Waves.SprintRound - 4), 0, 1)
	local low = 7.5 + (14.0 - 7.5) * t
	local high = 11.0 + (Waves.SprintSpeed - 11.0) * t
	return low, high
end

-- Round-scaled walker damage so early hits feel forgiving while late rounds hit hard.
function Waves.damage(round: number, baseDamage: number): number
	if round <= 2 then
		return math.floor(baseDamage * 0.6)
	elseif round <= 4 then
		return math.floor(baseDamage * 0.75)
	elseif round <= 7 then
		return math.floor(baseDamage * 0.88)
	else
		return math.floor(baseDamage * math.min(1.35, 1 + (round - 8) * 0.04))
	end
end

function Waves.spawnInterval(round: number, playerCount: number?): number
	local base = math.max(0.45, 2.4 - round * 0.12)
	local tf = 1 + 0.12 * math.max(0, (playerCount or 1) - 1)
	return math.max(0.4, base / tf)
end

-- Every 5th round alternates: x5 = hellhound round, x0 = normal round plus a Brute boss.
function Waves.specialType(round: number): string?
	if round <= 0 or round % Waves.SpecialRoundInterval ~= 0 then
		return nil
	end
	if round % (Waves.SpecialRoundInterval * 2) == Waves.SpecialRoundInterval then
		return "Hellhound"
	end
	return "Brute"
end

return Waves
