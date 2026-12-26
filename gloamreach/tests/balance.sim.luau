-- Rough balance check: auto-played battles (players just basic attack, so real
-- players should do better). Run: luau tests/balance.sim.luau
local Random = require("./shim").Random
local Config = require("../src/shared/Config")
local Abilities = require("../src/shared/Data/Abilities")
local data = {
	Config = Config,
	Classes = require("../src/shared/Data/Classes"),
	Lineages = require("../src/shared/Data/Lineages"),
	Relics = require("../src/shared/Data/Relics"),
	Enemies = require("../src/shared/Data/Enemies"),
}
local Engine = require("../src/shared/BattleEngine")
local Factory = require("../src/shared/UnitFactory")

local function smartAction(b, u)
	-- Rough stand-in for a sensible player: support moves only when useful,
	-- otherwise the strongest affordable attack.
	local allies = Engine.living(b, u.side)
	local lowest = allies[1]
	for _, x in allies do
		if x.hp / x.maxHp < lowest.hp / lowest.maxHp then lowest = x end
	end
	local best, bestScore = u.abilities[1], 0
	for _, id in u.abilities do
		if Engine.canUse(b, u, id) then
			local a = Abilities[id]
			local score = 0
			if a.power > 0 then
				score = 1 + a.cost
			elseif a.heal then
				score = if lowest.hp / lowest.maxHp < 0.55 then 10 else 0
			elseif a.status and a.status.id == "regen" then
				score = if lowest.hp / lowest.maxHp < 0.8 and not lowest.statuses.regen then 6 else 0
			elseif a.shield then
				score = if u.shield == 0 and not u.statuses.taunt and #allies > 1 then 5 else 0
			elseif a.selfStatus then
				score = if not u.statuses[a.selfStatus.id] then 3 else 0
			end
			if score > bestScore then best, bestScore = id, score end
		end
	end
	local options = Engine.targetOptions(b, u, best)
	local target = options[1]
	if Abilities[best].target == "ally" then
		target = lowest.id
	end
	return best, target
end

local function trial(classes, level, kind, gloom, seed)
	local rng = Random.new(seed)
	local units = {}
	for i, c in classes do
		table.insert(units, Factory.forPlayer(data, { id = "p" .. i, name = c, classId = c, level = level, lineageId = "human", relicIds = {} }))
	end
	local groups = data.Enemies.groups[kind]
	for i, id in groups[(seed % #groups) + 1] do
		table.insert(units, Factory.forEnemy(data, id, gloom, i, #classes))
	end
	local b = Engine.new(units, Abilities, Config, rng)
	for _ = 1, 400 do
		local u, _, skipped = Engine.beginTurn(b)
		if not skipped and not b.winner then
			local a, t
			if u.side == "enemy" then a, t = Engine.chooseEnemyAction(b, u) else a, t = smartAction(b, u) end
			-- assume players land a "good" guard half the time
			local guards = {}
			if u.side == "enemy" and rng:NextNumber() < 0.5 then
				for _, x in Engine.resolveTargets(b, u, a, t) do guards[x.id] = Config.GuardGoodReduction end
			end
			Engine.act(b, u.id, a, t, guards)
		end
		Engine.endTurn(b, u)
		if b.winner then break end
	end
	return b.winner == "party"
end

local function rate(label, classes, level, kind, gloom)
	local wins = 0
	for s = 1, 200 do if trial(classes, level, kind, gloom, s) then wins += 1 end end
	print(string.format("%-40s %3d%%", label, wins // 2))
end

for _, c in { "vanguard", "arcanist", "stalker", "mender" } do
	rate("solo " .. c .. " L1 fight g0", { c }, 1, "fight", 0)
end
rate("solo vanguard L3 elite g0", { "vanguard" }, 3, "elite", 0)
rate("duo L3 elite g0", { "vanguard", "mender" }, 3, "elite", 0)
rate("quad L4 boss g0", { "vanguard", "mender", "arcanist", "stalker" }, 4, "boss", 0)
rate("quad L6 boss g3", { "vanguard", "mender", "arcanist", "stalker" }, 6, "boss", 3)
rate("quad L4 boss g5", { "vanguard", "mender", "arcanist", "stalker" }, 4, "boss", 5)
rate("solo stalker L5 boss g0", { "stalker" }, 5, "boss", 0)
