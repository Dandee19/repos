--!strict
-- Global tuning. Change the title here and everything in game picks it up.
local Config = {
	Title = "Gloamreach",
	ProfileStore = "Profile_v1",

	MaxPartySize = 4,
	LevelCap = 20,
	SubclassLevel = 5, -- class level that unlocks choosing a subclass

	-- Battle
	TurnTimeoutSeconds = 30, -- a player who doesn't act in time auto-attacks
	ManaPerTurn = 2,
	StartingMana = 2,
	GuardCueMin = 0.7, -- seconds between the wind-up warning and the strike cue
	GuardCueMax = 1.4,
	GuardPerfectSeconds = 0.15, -- pressing within this of the cue is a perfect guard
	GuardGoodSeconds = 0.4, -- within this is a good guard
	GuardPerfectReduction = 0.6,
	GuardGoodReduction = 0.3,
	CritMultiplier = 1.5,
	BaseCritChance = 0.05,

	-- Runs
	RunLayers = 8, -- choices before the boss
	RestHealPercent = 0.4,
	RelicChoices = 3,

	-- Gloom: difficulty tiers unlocked by beating the boss
	MaxGloom = 10,
	GloomHealthPerTier = 0.2,
	GloomAttackPerTier = 0.12,
	GloomEliteChancePerTier = 0.03,

	-- XP
	XpPerFight = 40,
	XpPerElite = 90,
	XpPerBoss = 250,
	XpGloomBonusPerTier = 0.1,
}

function Config.xpToNext(level: number): number
	return 100 + (level - 1) * 60
end

return Config
