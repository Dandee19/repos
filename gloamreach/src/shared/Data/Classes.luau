--!strict
-- Playable classes. Each evolves into one of two subclasses at Config.SubclassLevel.
export type Stats = { hp: number, atk: number, mag: number, def: number, spd: number, mana: number }
export type Subclass = { id: string, name: string, description: string, abilities: { string }, bonus: { [string]: number } }
export type Class = {
	id: string,
	name: string,
	role: string,
	description: string,
	base: Stats,
	growth: Stats, -- added per level after 1
	abilities: { string },
	subclasses: { Subclass },
}

local list: { Class } = {
	{
		id = "vanguard",
		name = "Vanguard",
		role = "Tank",
		description = "Front-line protector who soaks hits for the party.",
		base = { hp = 150, atk = 15, mag = 4, def = 8, spd = 8, mana = 8 },
		growth = { hp = 14, atk = 2, mag = 0, def = 1, spd = 0.3, mana = 0.3 },
		abilities = { "strike", "shield_bash", "bulwark" },
		subclasses = {
			{ id = "ironwarden", name = "Ironwarden", description = "Shields the whole party.", abilities = { "rally_wall" }, bonus = { def = 4, hp = 30 } },
			{ id = "bloodreaver", name = "Bloodreaver", description = "Cleaves and heals off the damage.", abilities = { "crimson_cleave" }, bonus = { atk = 4 } },
		},
	},
	{
		id = "arcanist",
		name = "Arcanist",
		role = "Caster",
		description = "Fragile spellcaster with heavy damage.",
		base = { hp = 90, atk = 5, mag = 18, def = 3, spd = 10, mana = 12 },
		growth = { hp = 8, atk = 0, mag = 2.5, def = 0.5, spd = 0.4, mana = 0.5 },
		abilities = { "spark", "cinder_bolt", "frost_lance" },
		subclasses = {
			{ id = "pyreweaver", name = "Pyreweaver", description = "Burns every enemy at once.", abilities = { "wildfire" }, bonus = { mag = 3 } },
			{ id = "voidscribe", name = "Voidscribe", description = "Unmakes single targets.", abilities = { "unravel" }, bonus = { mag = 5 } },
		},
	},
	{
		id = "stalker",
		name = "Stalker",
		role = "Striker",
		description = "Fast attacker who bleeds foes and finishes them.",
		base = { hp = 105, atk = 16, mag = 4, def = 4, spd = 14, mana = 9 },
		growth = { hp = 10, atk = 2.3, mag = 0, def = 0.5, spd = 0.6, mana = 0.3 },
		abilities = { "quick_stab", "serrated_edge", "fade" },
		subclasses = {
			{ id = "duskblade", name = "Duskblade", description = "Executes wounded enemies.", abilities = { "final_cut" }, bonus = { atk = 3, spd = 2 } },
			{ id = "snarewright", name = "Snarewright", description = "Bleeds the whole battlefield.", abilities = { "snare_field" }, bonus = { atk = 2, def = 2 } },
		},
	},
	{
		id = "mender",
		name = "Mender",
		role = "Support",
		description = "Keeps the party alive with heals and wards.",
		base = { hp = 100, atk = 6, mag = 14, def = 5, spd = 9, mana = 12 },
		growth = { hp = 10, atk = 0.3, mag = 2, def = 0.7, spd = 0.3, mana = 0.5 },
		abilities = { "smite", "mend", "blessing" },
		subclasses = {
			{ id = "dawnkeeper", name = "Dawnkeeper", description = "Heals the whole party.", abilities = { "dawnburst" }, bonus = { mag = 3, mana = 2 } },
			{ id = "rotspeaker", name = "Rotspeaker", description = "Curses enemies instead.", abilities = { "blight_curse" }, bonus = { mag = 4 } },
		},
	},
}

local byId: { [string]: Class } = {}
for _, c in list do
	byId[c.id] = c
end

return { list = list, byId = byId }
