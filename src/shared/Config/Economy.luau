--!strict
-- Credit economy tunables. Client-readable: authoritative checks live in EconomyManager.
local Economy = {
	StartingCredits = 500,

	HitReward = 10, -- per bullet that damages a zombie without killing it
	KillReward = 60,
	HeadshotKillReward = 100,

	PlankReward = 10,
	PlankRewardCapPerRound = 100, -- per player, reset each round
	ReviveReward = 250,

	-- Paid to every living player when a round is cleared: base + perRound * round
	RoundSurvivalBase = 150,
	RoundSurvivalPerRound = 35,

	NukeReward = 400,
	DoublePointsMultiplier = 2,

	MysteryBoxCost = 950,
	UpgradeCost = 5000,
	AmmoCostFraction = 0.5, -- wall-buy ammo costs this fraction of the gun price
	UpgradedAmmoCost = 2000, -- buying ammo for an upgraded gun off its wall-buy
}

function Economy.roundSurvivalBonus(round: number): number
	return Economy.RoundSurvivalBase + Economy.RoundSurvivalPerRound * round
end

-- Scales kill payouts smoothly in later rounds, rounded to nearest 5.
function Economy.killReward(round: number, headshot: boolean): number
	local base = if headshot then Economy.HeadshotKillReward else Economy.KillReward
	local mult = 1 + math.min(1.0, math.max(0, round - 3) * 0.08)
	return math.round((base * mult) / 5) * 5
end

-- Scales pooled team door/exfil costs by +25% per extra player, rounded to nearest 50.
function Economy.teamCost(baseCost: number, playerCount: number): number
	local scale = 1 + 0.25 * math.max(0, playerCount - 1)
	return math.round((baseCost * scale) / 50) * 50
end

return Economy
