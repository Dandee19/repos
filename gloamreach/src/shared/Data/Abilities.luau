--!strict
-- Every action a unit can take. Classes and enemies list ability ids.
--
-- target: "enemy" | "ally" | "self" | "allEnemies" | "allAllies"
-- scale:  which stat the power multiplies ("atk" or "mag")
-- power:  damage multiplier (0 for no damage)
-- heal:   heal multiplier on the scale stat
-- shield: flat shield amount added to target
-- status: { id, turns, value? } applied to each target
-- selfStatus: applied to the user
-- bonusVsLow: extra multiplier vs targets under 35% hp
-- lifesteal: fraction of damage dealt returned as healing
export type StatusSpec = { id: string, turns: number, value: number? }
export type Ability = {
	id: string,
	name: string,
	cost: number,
	target: string,
	scale: string,
	power: number,
	heal: number?,
	shield: number?,
	status: StatusSpec?,
	selfStatus: StatusSpec?,
	bonusVsLow: number?,
	lifesteal: number?,
	description: string,
}

local list: { Ability } = {
	-- Shared
	{ id = "strike", name = "Strike", cost = 0, target = "enemy", scale = "atk", power = 1.0, description = "A basic attack." },

	-- Vanguard
	{ id = "shield_bash", name = "Shield Bash", cost = 3, target = "enemy", scale = "atk", power = 0.8, status = { id = "stun", turns = 1 }, description = "Hit and stun for a turn." },
	{ id = "bulwark", name = "Bulwark", cost = 2, target = "self", scale = "atk", power = 0, shield = 25, selfStatus = { id = "taunt", turns = 2 }, description = "Gain a shield and draw enemy attacks." },
	{ id = "rally_wall", name = "Rally Wall", cost = 4, target = "allAllies", scale = "atk", power = 0, shield = 18, description = "Shield the whole party." },
	{ id = "crimson_cleave", name = "Crimson Cleave", cost = 3, target = "allEnemies", scale = "atk", power = 0.7, lifesteal = 0.4, description = "Hit every enemy and drink their life." },

	-- Arcanist
	{ id = "spark", name = "Spark", cost = 0, target = "enemy", scale = "mag", power = 1.0, description = "A small bolt of magic." },
	{ id = "cinder_bolt", name = "Cinder Bolt", cost = 3, target = "enemy", scale = "mag", power = 1.3, status = { id = "burn", turns = 3, value = 5 }, description = "Heavy fire damage that keeps burning." },
	{ id = "frost_lance", name = "Frost Lance", cost = 2, target = "enemy", scale = "mag", power = 1.0, status = { id = "weaken", turns = 2, value = 0.3 }, description = "Chill a foe so it hits softer." },
	{ id = "wildfire", name = "Wildfire", cost = 5, target = "allEnemies", scale = "mag", power = 0.9, status = { id = "burn", turns = 2, value = 6 }, description = "Set every enemy ablaze." },
	{ id = "unravel", name = "Unravel", cost = 5, target = "enemy", scale = "mag", power = 2.6, description = "Tear a single foe apart." },

	-- Stalker
	{ id = "quick_stab", name = "Quick Stab", cost = 0, target = "enemy", scale = "atk", power = 0.9, description = "A fast jab." },
	{ id = "serrated_edge", name = "Serrated Edge", cost = 2, target = "enemy", scale = "atk", power = 0.9, status = { id = "bleed", turns = 3, value = 6 }, description = "Open a bleeding wound." },
	{ id = "fade", name = "Fade", cost = 2, target = "self", scale = "atk", power = 0, selfStatus = { id = "empower", turns = 2, value = 0.5 }, description = "Slip into shadow. Your next hits land harder." },
	{ id = "final_cut", name = "Final Cut", cost = 4, target = "enemy", scale = "atk", power = 1.4, bonusVsLow = 2.0, description = "Devastating against wounded foes." },
	{ id = "snare_field", name = "Snare Field", cost = 4, target = "allEnemies", scale = "atk", power = 0.5, status = { id = "bleed", turns = 3, value = 5 }, description = "Scatter barbs that make every enemy bleed." },

	-- Mender
	{ id = "smite", name = "Smite", cost = 0, target = "enemy", scale = "mag", power = 1.0, description = "Holy strike." },
	{ id = "mend", name = "Mend", cost = 2, target = "ally", scale = "mag", power = 0, heal = 1.6, description = "Heal one ally." },
	{ id = "blessing", name = "Blessing", cost = 2, target = "ally", scale = "mag", power = 0, status = { id = "regen", turns = 3, value = 8 }, description = "An ally heals each turn." },
	{ id = "dawnburst", name = "Dawnburst", cost = 5, target = "allAllies", scale = "mag", power = 0, heal = 1.1, description = "Heal the whole party." },
	{ id = "blight_curse", name = "Blight Curse", cost = 3, target = "enemy", scale = "mag", power = 0.6, status = { id = "weaken", turns = 3, value = 0.4 }, description = "Rot an enemy's strength." },

	-- Enemies
	{ id = "gnaw", name = "Gnaw", cost = 0, target = "enemy", scale = "atk", power = 1.0, description = "" },
	{ id = "rend", name = "Rend", cost = 2, target = "enemy", scale = "atk", power = 0.8, status = { id = "bleed", turns = 2, value = 4 }, description = "" },
	{ id = "hex", name = "Hex", cost = 2, target = "enemy", scale = "mag", power = 0.7, status = { id = "weaken", turns = 2, value = 0.3 }, description = "" },
	{ id = "bog_mend", name = "Bog Mend", cost = 3, target = "ally", scale = "mag", power = 0, heal = 1.2, description = "" },
	{ id = "slam", name = "Slam", cost = 3, target = "enemy", scale = "atk", power = 1.6, description = "" },
	{ id = "harden", name = "Harden", cost = 2, target = "self", scale = "atk", power = 0, shield = 30, description = "" },
	{ id = "antler_sweep", name = "Antler Sweep", cost = 3, target = "allEnemies", scale = "atk", power = 0.8, description = "" },
	{ id = "mournful_wail", name = "Mournful Wail", cost = 4, target = "allEnemies", scale = "mag", power = 0.4, status = { id = "weaken", turns = 2, value = 0.25 }, description = "" },
	{ id = "root_grasp", name = "Root Grasp", cost = 4, target = "enemy", scale = "atk", power = 0.6, status = { id = "stun", turns = 1 }, description = "" },
}

local byId: { [string]: Ability } = {}
for _, a in list do
	assert(byId[a.id] == nil, "duplicate ability " .. a.id)
	byId[a.id] = a
end

return byId
