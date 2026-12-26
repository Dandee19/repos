--!strict
-- Runs one battle for a run: builds units, asks players for actions, plays
-- enemy turns with the guard minigame, and streams state to the party.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Abilities = require(Shared.Data.Abilities)
local Enemies = require(Shared.Data.Enemies)
local Engine = require(Shared.BattleEngine)
local UnitFactory = require(Shared.UnitFactory)
local GameData = require(script.Parent.GameData)
local Net = require(script.Parent.Net)
local World = require(script.Parent.World)

local BattleController = {}

local function snapshot(battle: Engine.Battle): { [string]: any }
	local units = {}
	for _, u in battle.unitList do
		local statuses = {}
		for id, s in u.statuses do
			statuses[id] = s.turns
		end
		table.insert(units, {
			id = u.id,
			name = u.name,
			side = u.side,
			templateId = u.templateId,
			ownerId = u.ownerId,
			hp = u.hp,
			maxHp = u.maxHp,
			mana = u.mana,
			maxMana = u.maxMana,
			shield = u.shield,
			alive = u.alive,
			statuses = statuses,
		})
	end
	local upcoming = {}
	for i = battle.turnIndex, #battle.order do
		local id = battle.order[i]
		if battle.units[id] and battle.units[id].alive then
			table.insert(upcoming, id)
		end
	end
	return { units = units, order = upcoming, current = battle.order[battle.turnIndex], round = battle.round }
end

local function turnInfo(battle: Engine.Battle, unit: Engine.Unit): { [string]: any }
	local abilities = {}
	for _, id in unit.abilities do
		local a = Abilities[id]
		table.insert(abilities, {
			id = id,
			name = a.name,
			cost = a.cost,
			target = a.target,
			description = a.description,
			usable = Engine.canUse(battle, unit, id),
			targets = Engine.targetOptions(battle, unit, id),
		})
	end
	return { unitId = unit.id, abilities = abilities, timeout = Config.TurnTimeoutSeconds }
end

local function presentMembers(run: any): { Player }
	local out = {}
	for _, p in run.members do
		if p.Parent then
			table.insert(out, p)
		end
	end
	return out
end

local function broadcast(run: any, kind: string, payload: any)
	for _, p in presentMembers(run) do
		Net.push(p, kind, payload)
	end
end

local function ownerOf(run: any, unit: Engine.Unit): Player?
	for _, p in presentMembers(run) do
		if p.UserId == unit.ownerId then
			return p
		end
	end
	return nil
end

-- Asks each targeted player to time a guard. Returns unit id -> damage reduction.
local function collectGuards(run: any, targets: { Engine.Unit }): { [string]: number }
	local results: { [string]: number } = {}
	local pending = 0
	for _, target in targets do
		local owner = ownerOf(run, target)
		if owner and target.side == "party" then
			pending += 1
			task.spawn(function()
				local cue = run.rng:NextNumber(Config.GuardCueMin, Config.GuardCueMax)
				Net.push(owner, "guardPrompt", { cue = cue, good = Config.GuardGoodSeconds })
				local reply = Net.await(owner, "guard", cue + Config.GuardGoodSeconds + 0.6)
				local offset = reply and tonumber(reply.offset)
				if offset then
					offset = math.abs(offset)
					if offset <= Config.GuardPerfectSeconds then
						results[target.id] = Config.GuardPerfectReduction
						Net.push(owner, "guardResult", "Perfect guard!")
					elseif offset <= Config.GuardGoodSeconds then
						results[target.id] = Config.GuardGoodReduction
						Net.push(owner, "guardResult", "Guarded")
					else
						Net.push(owner, "guardResult", "Too early/late")
					end
				end
				pending -= 1
			end)
		end
	end
	local waited = 0
	while pending > 0 and waited < Config.GuardCueMax + 3 do
		waited += task.wait()
	end
	return results
end

-- loadouts: one per party member (from RunManager). node.kind is fight/elite/boss.
-- Returns "party", "enemy" or "abandoned", plus each party unit's hp after the fight.
function BattleController.run(run: any, node: any, loadouts: { UnitFactory.PlayerLoadout }): (string, { [number]: number })
	local units = {}
	for _, loadout in loadouts do
		table.insert(units, UnitFactory.forPlayer(GameData, loadout))
	end
	local enemyModels = {}
	for i, enemyId in node.group do
		local unit = UnitFactory.forEnemy(GameData, enemyId, run.gloom, i, #loadouts)
		table.insert(units, unit)
		local template = Enemies.byId[enemyId]
		local spot = run.arena.enemySpots[((i - 1) % #run.arena.enemySpots) + 1]
		enemyModels[unit.id] = World.spawnEnemyModel(run.arena, spot, unit.id, template.name, template.color, template.size)
	end

	local battle = Engine.new(units, Abilities, Config, run.rng)
	broadcast(run, "battleStart", { state = snapshot(battle), kind = node.kind })
	task.wait(1.5)

	local result = "abandoned"
	while not battle.winner do
		if #presentMembers(run) == 0 then
			break
		end
		local unit, events, skipped = Engine.beginTurn(battle)
		broadcast(run, "battleEvents", { events = events, state = snapshot(battle) })

		if not skipped and not battle.winner then
			local abilityId: string?, targetId: string? = nil, nil
			local guards = nil
			if unit.side == "party" then
				local owner = ownerOf(run, unit)
				if owner then
					Net.push(owner, "yourTurn", turnInfo(battle, unit))
					local reply = Net.await(owner, "battleAction", Config.TurnTimeoutSeconds)
					Net.push(owner, "turnOver")
					if reply and typeof(reply.abilityId) == "string" and Engine.canUse(battle, unit, reply.abilityId) then
						abilityId = reply.abilityId
						targetId = if typeof(reply.targetId) == "string" then reply.targetId else nil
					end
				else
					task.wait(0.5)
				end
				if not abilityId then
					abilityId, targetId = Engine.autoAction(battle, unit)
				end
			else
				abilityId, targetId = Engine.chooseEnemyAction(battle, unit)
				local targets = Engine.resolveTargets(battle, unit, abilityId :: string, targetId)
				local targetIds = {}
				for _, t in targets do
					table.insert(targetIds, t.id)
				end
				broadcast(run, "enemyWindup", { actor = unit.id, name = Abilities[abilityId :: string].name, targets = targetIds })
				if Abilities[abilityId :: string].power > 0 then
					guards = collectGuards(run, targets)
				else
					task.wait(0.8)
				end
			end

			local actEvents = Engine.act(battle, unit.id, abilityId :: string, targetId, guards)
			broadcast(run, "battleEvents", { events = actEvents, state = snapshot(battle) })
			for _, e in actEvents do
				if e.kind == "death" and enemyModels[e.target] then
					enemyModels[e.target]:Destroy()
					enemyModels[e.target] = nil
				end
			end
			task.wait(1)
		else
			task.wait(0.6)
		end

		local endEvents = Engine.endTurn(battle, unit)
		if #endEvents > 0 then
			broadcast(run, "battleEvents", { events = endEvents, state = snapshot(battle) })
		end
	end

	if battle.winner then
		result = battle.winner :: string
	end
	for _, model in enemyModels do
		model:Destroy()
	end
	local hpAfter: { [number]: number } = {}
	for _, u in battle.unitList do
		if u.side == "party" and u.ownerId then
			hpAfter[u.ownerId] = u.hp
		end
	end
	broadcast(run, "battleEnd", { result = result })
	return result, hpAfter
end

return BattleController
