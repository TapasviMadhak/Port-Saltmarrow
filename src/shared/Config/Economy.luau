--!strict

local Economy = {
	StartingCredits = 500,

	HitReward = 12,
	KillReward = 80,
	HeadshotKillReward = 130,

	PlankReward = 10,
	PlankRewardCapPerRound = 100,
	ReviveReward = 250,

	RoundSurvivalBase = 220,
	RoundSurvivalPerRound = 55,

	NukeReward = 400,
	DoublePointsMultiplier = 2,

	MysteryBoxCost = 950,
	UpgradeCost = 4000,
	AmmoCostFraction = 0.5,
	UpgradedAmmoCost = 2000,
}

function Economy.roundSurvivalBonus(round: number): number
	return Economy.RoundSurvivalBase + Economy.RoundSurvivalPerRound * round
end

function Economy.killReward(round: number, headshot: boolean): number
	local base = if headshot then Economy.HeadshotKillReward else Economy.KillReward
	local mult = 1 + math.min(1.0, math.max(0, round - 3) * 0.08)
	return math.round((base * mult) / 5) * 5
end

function Economy.teamCost(baseCost: number, playerCount: number): number
	local scale = 1 + 0.25 * math.max(0, playerCount - 1)
	return math.round((baseCost * scale) / 50) * 50
end

return Economy
