--!strict
-- Playable lineages (races). Each gives stat changes and a passive the battle engine reads.
export type Lineage = {
	id: string,
	name: string,
	description: string,
	stats: { [string]: number },
	passive: {
		regenPerTurn: number?,
		immune: { string }?,
		startStatus: { id: string, turns: number, value: number? }?,
		bonusStartMana: number?,
	},
}

local list: { Lineage } = {
	{ id = "human", name = "Human", description = "+2 starting mana each battle.", stats = {}, passive = { bonusStartMana = 2 } },
	{ id = "mossborn", name = "Mossborn", description = "+15 HP and regenerate 3 HP every turn.", stats = { hp = 15 }, passive = { regenPerTurn = 3 } },
	{ id = "cinderkin", name = "Cinderkin", description = "+2 Attack and immune to burning.", stats = { atk = 2 }, passive = { immune = { "burn" } } },
	{ id = "veilfolk", name = "Veilfolk", description = "+3 Speed and start each battle empowered.", stats = { spd = 3 }, passive = { startStatus = { id = "empower", turns = 1, value = 0.3 } } },
}

local byId: { [string]: Lineage } = {}
for _, l in list do
	byId[l.id] = l
end

return { list = list, byId = byId }
