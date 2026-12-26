--!strict
-- Relics are picked during a run and last until it ends.
-- stats: flat stat bonuses. Other fields are hooks the battle engine reads.
export type Relic = {
	id: string,
	name: string,
	description: string,
	stats: { [string]: number }?,
	startShield: number?,
	startMana: number?,
	lifesteal: number?,
	thorns: number?,
	critChance: number?,
	healAfterBattle: number?,
}

local list: { Relic } = {
	{ id = "iron_locket", name = "Iron Locket", description = "+3 Defense.", stats = { def = 3 } },
	{ id = "wolf_fang", name = "Wolf Fang", description = "+3 Attack.", stats = { atk = 3 } },
	{ id = "witchglass", name = "Witchglass", description = "+4 Magic.", stats = { mag = 4 } },
	{ id = "hearthstone_shard", name = "Hearthstone Shard", description = "+30 max HP.", stats = { hp = 30 } },
	{ id = "quickroot", name = "Quickroot", description = "+3 Speed.", stats = { spd = 3 } },
	{ id = "bark_ward", name = "Bark Ward", description = "Start each battle with a 20 shield.", startShield = 20 },
	{ id = "moon_vial", name = "Moon Vial", description = "Start each battle with +2 mana.", startMana = 2 },
	{ id = "leech_tooth", name = "Leech Tooth", description = "Heal for 15% of damage you deal.", lifesteal = 0.15 },
	{ id = "bramble_mail", name = "Bramble Mail", description = "Attackers take 6 damage.", thorns = 6 },
	{ id = "crow_feather", name = "Crow Feather", description = "+15% critical hit chance.", critChance = 0.15 },
	{ id = "travelers_flask", name = "Traveler's Flask", description = "Heal 20% max HP after each battle.", healAfterBattle = 0.2 },
}

local byId: { [string]: Relic } = {}
local ids: { string } = {}
for _, r in list do
	byId[r.id] = r
	table.insert(ids, r.id)
end

return { list = list, byId = byId, ids = ids }
