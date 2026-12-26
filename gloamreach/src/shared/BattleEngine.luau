--!strict
-- Turn-based battle rules. Pure Luau with no Roblox services, so it runs the
-- same on the server and in the offline tests under /tests.
--
-- Flow, driven by the server's BattleController:
--   local battle = BattleEngine.new(units, abilities, config, rng)
--   repeat
--     local unit, events, skipped = BattleEngine.beginTurn(battle)
--     if not skipped then BattleEngine.act(battle, unit.id, abilityId, targetId, guardResults) end
--     BattleEngine.endTurn(battle, unit)
--   until battle.winner

export type Status = { turns: number, value: number }
export type Unit = {
	id: string,
	name: string,
	side: string, -- "party" | "enemy"
	templateId: string,
	ownerId: number?,
	maxHp: number,
	hp: number,
	atk: number,
	mag: number,
	def: number,
	spd: number,
	maxMana: number,
	mana: number,
	shield: number,
	alive: boolean,
	extraTurns: number?, -- bosses can act more than once per round
	abilities: { string },
	statuses: { [string]: Status },
	passive: { regenPerTurn: number?, immune: { [string]: boolean }?, startStatus: any?, bonusStartMana: number? },
	hooks: { startShield: number, startMana: number, lifesteal: number, thorns: number, critChance: number },
}
export type Event = { [string]: any }
export type Battle = {
	units: { [string]: Unit },
	unitList: { Unit },
	order: { string },
	turnIndex: number,
	round: number,
	abilities: { [string]: any },
	config: any,
	rng: Random,
	winner: string?,
	log: { Event },
}

local BattleEngine = {}

local function emit(battle: Battle, events: { Event }, e: Event)
	table.insert(events, e)
	table.insert(battle.log, e)
end

local function hasStatus(unit: Unit, id: string): boolean
	return unit.statuses[id] ~= nil
end

local function applyStatus(battle: Battle, events: { Event }, target: Unit, spec: { id: string, turns: number, value: number? })
	if not target.alive then
		return
	end
	local immune = target.passive.immune
	if immune and immune[spec.id] then
		emit(battle, events, { kind = "immune", target = target.id, status = spec.id })
		return
	end
	local existing = target.statuses[spec.id]
	local value = spec.value or 0
	if existing then
		existing.turns = math.max(existing.turns, spec.turns)
		existing.value = math.max(existing.value, value)
	else
		target.statuses[spec.id] = { turns = spec.turns, value = value }
	end
	emit(battle, events, { kind = "status", target = target.id, status = spec.id, turns = spec.turns })
end

local function checkWinner(battle: Battle)
	local partyAlive, enemyAlive = false, false
	for _, u in battle.unitList do
		if u.alive then
			if u.side == "party" then
				partyAlive = true
			else
				enemyAlive = true
			end
		end
	end
	if not enemyAlive then
		battle.winner = "party"
	elseif not partyAlive then
		battle.winner = "enemy"
	end
end

-- Raw hp loss after shields. Returns damage actually taken by hp+shield.
local function loseHp(battle: Battle, events: { Event }, target: Unit, amount: number, source: string?): number
	amount = math.max(0, math.floor(amount + 0.5))
	local absorbed = math.min(target.shield, amount)
	target.shield -= absorbed
	local toHp = amount - absorbed
	target.hp = math.max(0, target.hp - toHp)
	emit(battle, events, { kind = "damage", target = target.id, amount = toHp, absorbed = absorbed, source = source })
	if target.hp <= 0 and target.alive then
		target.alive = false
		target.statuses = {}
		target.shield = 0
		emit(battle, events, { kind = "death", target = target.id })
	end
	return amount
end

local function heal(battle: Battle, events: { Event }, target: Unit, amount: number)
	if not target.alive then
		return
	end
	local before = target.hp
	target.hp = math.min(target.maxHp, target.hp + math.floor(amount + 0.5))
	if target.hp > before then
		emit(battle, events, { kind = "heal", target = target.id, amount = target.hp - before })
	end
end

local function rollInitiative(battle: Battle)
	battle.round += 1
	local entries: { { id: string, score: number } } = {}
	for _, u in battle.unitList do
		if u.alive then
			local score = u.spd + battle.rng:NextNumber(0, 4)
			table.insert(entries, { id = u.id, score = score })
			for i = 1, u.extraTurns or 0 do
				-- Extra turns land later in the round
				table.insert(entries, { id = u.id, score = score / (i + 1) - i })
			end
		end
	end
	table.sort(entries, function(a: { id: string, score: number }, b: { id: string, score: number }): boolean
		return a.score > b.score
	end)
	battle.order = {}
	for _, e in entries do
		table.insert(battle.order, e.id)
	end
	battle.turnIndex = 0
end

function BattleEngine.new(units: { Unit }, abilities: { [string]: any }, config: any, rng: Random): Battle
	local battle: Battle = {
		units = {},
		unitList = units,
		order = {},
		turnIndex = 0,
		round = 0,
		abilities = abilities,
		config = config,
		rng = rng,
		winner = nil,
		log = {},
	}
	local events = {}
	for _, u in units do
		battle.units[u.id] = u
		u.alive = u.hp > 0
		u.statuses = u.statuses or {}
		u.mana = math.min(u.maxMana, config.StartingMana + u.hooks.startMana + (u.passive.bonusStartMana or 0))
		u.shield = u.hooks.startShield
		if u.passive.startStatus then
			applyStatus(battle, events, u, u.passive.startStatus)
		end
	end
	rollInitiative(battle)
	return battle
end

function BattleEngine.current(battle: Battle): Unit?
	local id = battle.order[battle.turnIndex]
	return id and battle.units[id] or nil
end

-- Moves to the next living unit and runs its start-of-turn effects.
-- Returns the unit, the events, and whether its turn is skipped (stun or death by damage over time).
function BattleEngine.beginTurn(battle: Battle): (Unit, { Event }, boolean)
	local events = {}
	local unit: Unit
	while true do
		battle.turnIndex += 1
		if battle.turnIndex > #battle.order then
			rollInitiative(battle)
			emit(battle, events, { kind = "round", round = battle.round })
			battle.turnIndex = 1
		end
		local candidate = battle.units[battle.order[battle.turnIndex]]
		if candidate and candidate.alive then
			unit = candidate
			break
		end
	end

	emit(battle, events, { kind = "turn", unit = unit.id })
	unit.mana = math.min(unit.maxMana, unit.mana + battle.config.ManaPerTurn)

	local regen = (unit.passive.regenPerTurn or 0)
	local regenStatus = unit.statuses.regen
	if regenStatus then
		regen += regenStatus.value
	end
	if regen > 0 then
		heal(battle, events, unit, regen)
	end
	for _, dot in { "burn", "bleed" } do
		local s = unit.statuses[dot]
		if s and unit.alive then
			loseHp(battle, events, unit, s.value, dot)
		end
	end
	checkWinner(battle)

	if not unit.alive then
		return unit, events, true
	end
	if hasStatus(unit, "stun") then
		emit(battle, events, { kind = "stunned", target = unit.id })
		return unit, events, true
	end
	return unit, events, false
end

function BattleEngine.endTurn(battle: Battle, unit: Unit): { Event }
	local events = {}
	for id, s in unit.statuses do
		s.turns -= 1
		if s.turns <= 0 then
			unit.statuses[id] = nil
			emit(battle, events, { kind = "expire", target = unit.id, status = id })
		end
	end
	checkWinner(battle)
	return events
end

function BattleEngine.canUse(battle: Battle, unit: Unit, abilityId: string): boolean
	if not unit.alive or not table.find(unit.abilities, abilityId) then
		return false
	end
	local ability = battle.abilities[abilityId]
	return ability ~= nil and unit.mana >= ability.cost
end

local function sideList(battle: Battle, side: string): { Unit }
	local out = {}
	for _, u in battle.unitList do
		if u.alive and u.side == side then
			table.insert(out, u)
		end
	end
	return out
end
BattleEngine.living = sideList

local function opposite(side: string): string
	return if side == "party" then "enemy" else "party"
end

-- Ids a player may pick for this ability. Empty for self/all abilities (no pick needed).
function BattleEngine.targetOptions(battle: Battle, unit: Unit, abilityId: string): { string }
	local ability = battle.abilities[abilityId]
	local out = {}
	if ability.target == "enemy" then
		for _, u in sideList(battle, opposite(unit.side)) do
			table.insert(out, u.id)
		end
	elseif ability.target == "ally" then
		for _, u in sideList(battle, unit.side) do
			table.insert(out, u.id)
		end
	end
	return out
end

-- Every unit the ability will affect, given the chosen target.
function BattleEngine.resolveTargets(battle: Battle, unit: Unit, abilityId: string, targetId: string?): { Unit }
	local ability = battle.abilities[abilityId]
	local t = ability.target
	if t == "self" then
		return { unit }
	elseif t == "allEnemies" then
		return sideList(battle, opposite(unit.side))
	elseif t == "allAllies" then
		return sideList(battle, unit.side)
	end
	local options = BattleEngine.targetOptions(battle, unit, abilityId)
	if targetId and table.find(options, targetId) then
		return { battle.units[targetId] }
	end
	-- Invalid or missing pick: fall back to the first valid option
	if #options > 0 then
		return { battle.units[options[1]] }
	end
	return {}
end

local function damageMultiplier(battle: Battle, actor: Unit): (number, boolean)
	local mult = 1
	local empower = actor.statuses.empower
	if empower then
		mult *= 1 + empower.value
	end
	local weaken = actor.statuses.weaken
	if weaken then
		mult *= 1 - weaken.value
	end
	local crit = battle.rng:NextNumber() < battle.config.BaseCritChance + actor.hooks.critChance
	if crit then
		mult *= battle.config.CritMultiplier
	end
	return mult, crit
end

-- guardResults maps a target unit id to a damage reduction (0..1) from the guard minigame.
function BattleEngine.act(battle: Battle, actorId: string, abilityId: string, targetId: string?, guardResults: { [string]: number }?): { Event }
	local events = {}
	local actor = battle.units[actorId]
	if not actor or battle.winner or not BattleEngine.canUse(battle, actor, abilityId) then
		return events
	end
	local ability = battle.abilities[abilityId]
	actor.mana -= ability.cost
	emit(battle, events, { kind = "ability", actor = actor.id, ability = abilityId, name = ability.name })

	local stat = if ability.scale == "mag" then actor.mag else actor.atk
	local targets = BattleEngine.resolveTargets(battle, actor, abilityId, targetId)
	local totalDealt = 0

	for _, target in targets do
		if ability.power > 0 and target.alive then
			local mult, crit = damageMultiplier(battle, actor)
			if ability.bonusVsLow and target.hp / target.maxHp < 0.35 then
				mult *= ability.bonusVsLow
			end
			local raw = stat * ability.power * mult
			local dmg = raw * (60 / (60 + target.def * 3))
			local reduction = guardResults and guardResults[target.id] or 0
			if reduction > 0 then
				dmg *= 1 - reduction
				emit(battle, events, { kind = "guard", target = target.id, reduction = reduction })
			end
			if crit then
				emit(battle, events, { kind = "crit", target = target.id })
			end
			totalDealt += loseHp(battle, events, target, math.max(1, dmg), actor.id)

			if target.hooks.thorns > 0 and actor.alive then
				loseHp(battle, events, actor, target.hooks.thorns, "thorns")
			end
		end
		if ability.heal then
			heal(battle, events, target, stat * ability.heal)
		end
		if ability.shield then
			target.shield += ability.shield
			emit(battle, events, { kind = "shield", target = target.id, amount = ability.shield })
		end
		if ability.status then
			applyStatus(battle, events, target, ability.status)
		end
	end

	local lifesteal = (ability.lifesteal or 0) + actor.hooks.lifesteal
	if lifesteal > 0 and totalDealt > 0 then
		heal(battle, events, actor, totalDealt * lifesteal)
	end
	if ability.selfStatus then
		applyStatus(battle, events, actor, ability.selfStatus)
	end
	checkWinner(battle)
	return events
end

-- Used when a player times out or disconnects: basic attack on a random foe.
function BattleEngine.autoAction(battle: Battle, unit: Unit): (string, string?)
	local basic = unit.abilities[1]
	local options = BattleEngine.targetOptions(battle, unit, basic)
	return basic, options[battle.rng:NextInteger(1, math.max(1, #options))]
end

function BattleEngine.chooseEnemyAction(battle: Battle, unit: Unit): (string, string?)
	local usable = {}
	for _, id in unit.abilities do
		if BattleEngine.canUse(battle, unit, id) then
			table.insert(usable, id)
		end
	end

	local allies = sideList(battle, unit.side)
	local foes = sideList(battle, opposite(unit.side))

	-- Heal a badly hurt ally if possible
	for _, id in usable do
		local a = battle.abilities[id]
		if a.heal then
			local weakest, ratio = nil, 0.5
			for _, ally in allies do
				if ally.hp / ally.maxHp < ratio then
					weakest, ratio = ally, ally.hp / ally.maxHp
				end
			end
			if weakest then
				return id, weakest.id
			end
		end
	end
	-- Shield up when hurt
	if unit.hp / unit.maxHp < 0.5 then
		for _, id in usable do
			local a = battle.abilities[id]
			if a.shield and a.target == "self" and unit.shield == 0 then
				return id, nil
			end
		end
	end

	-- Otherwise attack: special moves half the time
	local attacks = {}
	for _, id in usable do
		local a = battle.abilities[id]
		if a.power > 0 and id ~= unit.abilities[1] then
			table.insert(attacks, id)
		end
	end
	local abilityId = unit.abilities[1]
	if #attacks > 0 and battle.rng:NextNumber() < 0.5 then
		abilityId = attacks[battle.rng:NextInteger(1, #attacks)]
	end

	-- Target: taunters first, sometimes the weakest, else random
	local taunters: { Unit } = {}
	for _, f in foes do
		if hasStatus(f, "taunt") then
			table.insert(taunters, f)
		end
	end
	local pool = if #taunters > 0 then taunters else foes
	if #pool == 0 then
		return abilityId, nil
	end
	local target = pool[battle.rng:NextInteger(1, #pool)]
	if #taunters == 0 and battle.rng:NextNumber() < 0.35 then
		for _, f in foes do
			if f.hp < target.hp then
				target = f
			end
		end
	end
	return abilityId, target.id
end

return BattleEngine
