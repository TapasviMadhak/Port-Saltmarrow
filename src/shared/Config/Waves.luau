--!strict

local Waves = {
	FirstIntermission = 5,
	IntermissionTime = 6,
	ObjectiveBreak = 18,
	StragglerEnrageDelay = 7,
	StragglerEnrageSpeed = 15,
	MidWaveCreditFraction = 0.5,
	ExtraPlayerMultiplier = 0.55,
	SpecialRoundInterval = 5,
	DifficultyCapRound = 8,
}

local SOLO_COUNT = { 6, 7, 9, 11, 13, 15, 17, 18 }
local HEALTH = { 90, 100, 110, 120, 130, 140, 150, 160 }
local DAMAGE_SCALE = { 0.7, 0.7, 0.85, 0.85, 1, 1, 1, 1 }
local SPAWN_INTERVAL = { 1.7, 1.6, 1.5, 1.4, 1.3, 1.2, 1.1, 1 }
local SPEED_RANGE = {
	{ 7, 8.5 },
	{ 7.5, 9 },
	{ 8, 9.5 },
	{ 8.5, 10.5 },
	{ 9, 11 },
	{ 9, 11.5 },
	{ 9.5, 12 },
	{ 10, 12.5 },
}

local function difficultyIndex(round: number): number
	return math.clamp(math.floor(round), 1, Waves.DifficultyCapRound)
end

local function extraPlayers(playerCount: number?): number
	return math.max(0, (playerCount or 1) - 1)
end

function Waves.zombieCount(round: number, playerCount: number?): number
	local scale = 1 + Waves.ExtraPlayerMultiplier * extraPlayers(playerCount)
	return math.floor(SOLO_COUNT[difficultyIndex(round)] * scale)
end

function Waves.health(round: number, playerCount: number?): number
	local teamScale = 1 + 0.12 * extraPlayers(playerCount)
	return math.floor(HEALTH[difficultyIndex(round)] * teamScale)
end

function Waves.speedRange(round: number): (number, number)
	local range = SPEED_RANGE[difficultyIndex(round)]
	return range[1], range[2]
end

function Waves.damage(round: number, baseDamage: number): number
	return math.floor(baseDamage * DAMAGE_SCALE[difficultyIndex(round)])
end

function Waves.spawnInterval(round: number, playerCount: number?): number
	local teamScale = 1 + 0.12 * extraPlayers(playerCount)
	return math.max(0.7, SPAWN_INTERVAL[difficultyIndex(round)] / teamScale)
end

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
