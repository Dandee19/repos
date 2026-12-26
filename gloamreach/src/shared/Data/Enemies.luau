--!strict
-- Enemy templates and the encounter groups they appear in.
export type Enemy = {
	id: string,
	name: string,
	stats: { hp: number, atk: number, mag: number, def: number, spd: number, mana: number },
	abilities: { string },
	color: { number }, -- RGB 0-255; kept as numbers so tests run outside Roblox
	size: number,
	extraTurns: number?,
}

local list: { Enemy } = {
	{ id = "rotling", name = "Rotling", stats = { hp = 40, atk = 8, mag = 2, def = 1, spd = 9, mana = 4 }, abilities = { "gnaw" }, color = { 90, 110, 60 }, size = 3 },
	{ id = "briar_hound", name = "Briar Hound", stats = { hp = 52, atk = 10, mag = 2, def = 2, spd = 13, mana = 6 }, abilities = { "gnaw", "rend" }, color = { 110, 70, 50 }, size = 3.5 },
	{ id = "fen_crone", name = "Fen Crone", stats = { hp = 48, atk = 4, mag = 10, def = 1, spd = 10, mana = 8 }, abilities = { "hex", "bog_mend" }, color = { 70, 90, 100 }, size = 4 },
	{ id = "cairn_sentinel", name = "Cairn Sentinel", stats = { hp = 160, atk = 14, mag = 4, def = 6, spd = 6, mana = 8 }, abilities = { "slam", "harden" }, color = { 100, 100, 110 }, size = 6 },
	{ id = "stag_matron", name = "The Stag Matron", stats = { hp = 420, atk = 18, mag = 15, def = 6, spd = 11, mana = 12 }, extraTurns = 1, abilities = { "gnaw", "antler_sweep", "mournful_wail", "root_grasp" }, color = { 60, 40, 70 }, size = 9 },
}

local byId: { [string]: Enemy } = {}
for _, e in list do
	byId[e.id] = e
end

local groups = {
	fight = {
		{ "rotling", "rotling" },
		{ "briar_hound", "rotling" },
		{ "fen_crone", "rotling", "rotling" },
		{ "briar_hound", "briar_hound" },
		{ "fen_crone", "briar_hound" },
	},
	elite = {
		{ "cairn_sentinel" },
		{ "cairn_sentinel", "fen_crone" },
	},
	boss = {
		{ "stag_matron", "rotling", "rotling" },
	},
}

return { list = list, byId = byId, groups = groups }
