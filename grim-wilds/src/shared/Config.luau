--!strict
-- Tuning values for Grim Wilds. Change numbers here to rebalance the game.
local Config = {
	-- Day/night: one full in-game day lasts this many real seconds.
	DayLengthSeconds = 300,
	NightStartsAt = 18, -- ClockTime hour
	NightEndsAt = 6,
	StartClockTime = 8,

	-- Survival stats
	MaxHunger = 100,
	HungerDrainPerSecond = 0.45,
	StarveDamagePerSecond = 2,

	MaxSanity = 100,
	SanityDrainAtNight = 1.2, -- per second, away from fire
	SanityRegenDay = 0.5,
	SanityRegenNearFire = 4,
	TorchDrainMultiplier = 0.4, -- holding a torch at night slows sanity loss
	MadnessDamagePerSecond = 3,

	BerryHungerRestore = 20,

	-- World
	WorldSize = 700,
	TreeCount = 200,
	RockCount = 80,
	BushCount = 60,
	ResourceRespawnSeconds = 90,
	SafeZoneRadius = 30, -- nothing spawns right on the spawn point

	-- Campfire
	CampfireBurnSeconds = 120,
	CampfireFuelPerWood = 40,
	CampfireMaxBurnSeconds = 300,
	FireRadius = 22, -- wraiths will not enter, sanity regenerates inside

	-- Wraiths (night enemies)
	Wraith = {
		Health = 60,
		Speed = 13,
		Damage = 15,
		AttackRange = 5,
		AttackCooldown = 1.2,
		MaxPerPlayer = 3,
		SpawnIntervalSeconds = 10,
		SpawnDistanceMin = 60,
		SpawnDistanceMax = 100,
		FireBurnDamagePerSecond = 30,
		HoverHeight = 3,
	},

	-- Combat
	Spear = { Damage = 25, Range = 9, Cooldown = 0.6 },
	Torch = { Damage = 10, Range = 7, Cooldown = 0.8 },

	Items = { "Wood", "Stone", "Berries" },
}

return Config
