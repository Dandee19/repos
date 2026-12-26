--!strict
-- Builds battle units from saved player choices or enemy templates.
-- Pure Luau: game data is passed in so tests can use it without Roblox.
export type GameData = {
	Config: any,
	Classes: any,
	Lineages: any,
	Relics: any,
	Enemies: any,
}
export type PlayerLoadout = {
	id: string,
	ownerId: number?,
	name: string,
	classId: string,
	level: number,
	subclassId: string?,
	lineageId: string,
	relicIds: { string },
	hp: number?, -- current hp carried through a run; nil means full
}

local UnitFactory = {}

local STATS = { "hp", "atk", "mag", "def", "spd", "mana" }

function UnitFactory.playerStats(data: GameData, loadout: PlayerLoadout): { [string]: number }
	local class = data.Classes.byId[loadout.classId]
	assert(class, "unknown class " .. tostring(loadout.classId))
	local stats: { [string]: number } = {}
	for _, s in STATS do
		stats[s] = class.base[s] + class.growth[s] * (loadout.level - 1)
	end
	local function add(bonus: { [string]: number }?)
		if bonus then
			for k, v in bonus do
				stats[k] = (stats[k] or 0) + v
			end
		end
	end
	if loadout.subclassId then
		for _, sub in class.subclasses do
			if sub.id == loadout.subclassId then
				add(sub.bonus)
			end
		end
	end
	local lineage = data.Lineages.byId[loadout.lineageId]
	if lineage then
		add(lineage.stats)
	end
	for _, relicId in loadout.relicIds do
		local relic = data.Relics.byId[relicId]
		if relic then
			add(relic.stats)
		end
	end
	for k, v in stats do
		stats[k] = math.floor(v + 0.5)
	end
	return stats
end

function UnitFactory.forPlayer(data: GameData, loadout: PlayerLoadout): any
	local class = data.Classes.byId[loadout.classId]
	local stats = UnitFactory.playerStats(data, loadout)

	local abilities = table.clone(class.abilities)
	if loadout.subclassId then
		for _, sub in class.subclasses do
			if sub.id == loadout.subclassId then
				for _, a in sub.abilities do
					table.insert(abilities, a)
				end
			end
		end
	end

	local hooks = { startShield = 0, startMana = 0, lifesteal = 0, thorns = 0, critChance = 0 }
	for _, relicId in loadout.relicIds do
		local relic = data.Relics.byId[relicId]
		if relic then
			hooks.startShield += relic.startShield or 0
			hooks.startMana += relic.startMana or 0
			hooks.lifesteal += relic.lifesteal or 0
			hooks.thorns += relic.thorns or 0
			hooks.critChance += relic.critChance or 0
		end
	end

	local lineage = data.Lineages.byId[loadout.lineageId]
	local passive: any = {}
	if lineage then
		passive.regenPerTurn = lineage.passive.regenPerTurn
		passive.bonusStartMana = lineage.passive.bonusStartMana
		passive.startStatus = lineage.passive.startStatus
		if lineage.passive.immune then
			passive.immune = {}
			for _, s in lineage.passive.immune do
				passive.immune[s] = true
			end
		end
	end

	return {
		id = loadout.id,
		name = loadout.name,
		side = "party",
		templateId = loadout.classId,
		ownerId = loadout.ownerId,
		maxHp = stats.hp,
		hp = math.clamp(loadout.hp or stats.hp, 0, stats.hp),
		atk = stats.atk,
		mag = stats.mag,
		def = stats.def,
		spd = stats.spd,
		maxMana = stats.mana,
		mana = 0,
		shield = 0,
		alive = true,
		abilities = abilities,
		statuses = {},
		passive = passive,
		hooks = hooks,
	}
end

function UnitFactory.forEnemy(data: GameData, enemyId: string, gloom: number, index: number, partySize: number): any
	local template = data.Enemies.byId[enemyId]
	assert(template, "unknown enemy " .. enemyId)
	local cfg = data.Config
	-- Bigger parties face tougher enemies
	local partyScale = 1 + (math.max(1, partySize) - 1) * 0.75
	local hpScale = (1 + gloom * cfg.GloomHealthPerTier) * partyScale
	local atkScale = 1 + gloom * cfg.GloomAttackPerTier
	local s = template.stats
	local hp = math.floor(s.hp * hpScale + 0.5)
	return {
		id = "e" .. index,
		name = template.name,
		side = "enemy",
		templateId = enemyId,
		ownerId = nil,
		maxHp = hp,
		hp = hp,
		atk = math.floor(s.atk * atkScale + 0.5),
		mag = math.floor(s.mag * atkScale + 0.5),
		def = s.def,
		spd = s.spd,
		maxMana = s.mana,
		mana = 0,
		shield = 0,
		alive = true,
		extraTurns = template.extraTurns,
		abilities = table.clone(template.abilities),
		statuses = {},
		passive = {},
		hooks = { startShield = 0, startMana = 0, lifesteal = 0, thorns = 0, critChance = 0 },
	}
end

return UnitFactory
