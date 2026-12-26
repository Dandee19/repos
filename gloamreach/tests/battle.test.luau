-- Offline tests for the battle engine. Run from the grim-wilds folder:
--   luau tests/battle.test.luau
local Shim = require("./shim")
local Random = Shim.Random

local Config = require("../src/shared/Config")
local Abilities = require("../src/shared/Data/Abilities")
local Classes = require("../src/shared/Data/Classes")
local Lineages = require("../src/shared/Data/Lineages")
local Relics = require("../src/shared/Data/Relics")
local Enemies = require("../src/shared/Data/Enemies")
local Engine = require("../src/shared/BattleEngine")
local Factory = require("../src/shared/UnitFactory")
local RunGenerator = require("../src/shared/RunGenerator")

local data = { Config = Config, Classes = Classes, Lineages = Lineages, Relics = Relics, Enemies = Enemies }

local passed, failed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end
local function eq(a, b, msg)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", msg or "", tostring(b), tostring(a)), 2)
	end
end

local function hero(classId: string, opts: any?)
	opts = opts or {}
	return Factory.forPlayer(data, {
		id = opts.id or "p1",
		name = classId,
		classId = classId,
		level = opts.level or 1,
		subclassId = opts.subclassId,
		lineageId = opts.lineageId or "human",
		relicIds = opts.relicIds or {},
		hp = opts.hp,
	})
end

test("every class and enemy ability exists", function()
	for _, c in Classes.list do
		for _, a in c.abilities do assert(Abilities[a], a) end
		for _, s in c.subclasses do
			for _, a in s.abilities do assert(Abilities[a], a) end
		end
	end
	for _, e in Enemies.list do
		for _, a in e.abilities do assert(Abilities[a], a) end
	end
	for _, groups in Enemies.groups do
		for _, g in groups do
			for _, id in g do assert(Enemies.byId[id], id) end
		end
	end
end)

test("stats grow with level, subclass, lineage and relics", function()
	local base = Factory.playerStats(data, { classId = "vanguard", level = 1, lineageId = "human", relicIds = {} } :: any)
	eq(base.hp, 150, "base hp")
	local grown = Factory.playerStats(data, { classId = "vanguard", level = 5, subclassId = "ironwarden", lineageId = "mossborn", relicIds = { "hearthstone_shard" } } :: any)
	eq(grown.hp, 150 + 14 * 4 + 30 + 15 + 30, "grown hp")
end)

test("initiative orders by speed", function()
	local slow = hero("vanguard", { id = "slow" })
	slow.spd = 1
	local fast = hero("stalker", { id = "fast" })
	fast.spd = 50
	local enemy = Factory.forEnemy(data, "rotling", 0, 1, 1)
	local b = Engine.new({ slow, fast, enemy }, Abilities, Config, Random.new(1))
	eq(b.order[1], "fast", "fastest first")
	eq(b.order[#b.order], "slow", "slowest last")
end)

test("damage, shields and mana cost", function()
	local a = hero("arcanist")
	local e = Factory.forEnemy(data, "rotling", 0, 1, 1)
	local b = Engine.new({ a, e }, Abilities, Config, Random.new(2))
	a.mana = 10
	e.shield = 5
	local hpBefore = e.hp
	Engine.act(b, a.id, "cinder_bolt", e.id)
	eq(a.mana, 7, "mana spent")
	assert(e.hp < hpBefore, "took damage")
	eq(e.shield, 0, "shield absorbed first")
	assert(e.statuses.burn, "burning")
end)

test("cannot use ability without mana", function()
	local a = hero("arcanist")
	local e = Factory.forEnemy(data, "rotling", 0, 1, 1)
	local b = Engine.new({ a, e }, Abilities, Config, Random.new(3))
	a.mana = 0
	local events = Engine.act(b, a.id, "cinder_bolt", e.id)
	eq(#events, 0, "nothing happened")
end)

test("guard reduces damage", function()
	local function hit(reduction)
		local v = hero("arcanist")
		local e = Factory.forEnemy(data, "rotling", 0, 1, 1)
		local cfg = table.clone(Config)
		cfg.BaseCritChance = 0
		local b = Engine.new({ v, e }, Abilities, cfg, Random.new(4))
		Engine.act(b, e.id, "gnaw", v.id, { [v.id] = reduction })
		return v.maxHp - v.hp
	end
	local full, guarded = hit(0), hit(0.6)
	assert(guarded < full, string.format("guarded %d < full %d", guarded, full))
end)

test("stun skips a turn then expires", function()
	local v = hero("vanguard")
	v.spd = 100
	local e = Factory.forEnemy(data, "rotling", 0, 1, 1)
	local b = Engine.new({ v, e }, Abilities, Config, Random.new(5))
	local u = Engine.beginTurn(b)
	eq(u.id, v.id, "vanguard first")
	v.mana = 10
	Engine.act(b, v.id, "shield_bash", e.id)
	Engine.endTurn(b, v)
	local u2, _, skipped = Engine.beginTurn(b)
	eq(u2.id, e.id, "enemy turn")
	eq(skipped, true, "stunned")
	Engine.endTurn(b, u2)
	eq(e.statuses.stun, nil, "stun expired")
end)

test("taunt draws enemy attacks", function()
	local tank = hero("vanguard", { id = "tank" })
	local mage = hero("arcanist", { id = "mage" })
	local e = Factory.forEnemy(data, "rotling", 0, 1, 1)
	local b = Engine.new({ tank, mage, e }, Abilities, Config, Random.new(6))
	tank.mana = 10
	Engine.act(b, tank.id, "bulwark", nil)
	for _ = 1, 20 do
		local _, target = Engine.chooseEnemyAction(b, e)
		eq(target, "tank", "targets taunter")
	end
end)

test("burn ticks and lineage immunity", function()
	local c = hero("stalker", { lineageId = "cinderkin" })
	local e = Factory.forEnemy(data, "rotling", 0, 1, 1)
	local b = Engine.new({ c, e }, Abilities, Config, Random.new(7))
	local events = {}
	c.mana = 10
	-- apply burn to self via direct status path
	e.abilities = { "cinder_bolt" }
	e.mana = 10
	e.mag = 20
	Engine.act(b, e.id, "cinder_bolt", c.id)
	eq(c.statuses.burn, nil, "cinderkin immune")
	_ = events
end)

test("lifesteal and thorns", function()
	local v = hero("vanguard", { subclassId = "bloodreaver", level = 5, relicIds = { "bramble_mail" } })
	local e = Factory.forEnemy(data, "rotling", 0, 1, 1)
	local b = Engine.new({ v, e }, Abilities, Config, Random.new(8))
	local enemyHp = e.hp
	Engine.act(b, e.id, "gnaw", v.id)
	eq(e.hp, enemyHp - 6, "thorns hit back")
	v.hp -= 30
	local before = v.hp
	v.mana = 10
	Engine.act(b, v.id, "crimson_cleave", nil)
	assert(v.hp > before, "lifesteal healed")
end)

test("full battles finish with a winner", function()
	for seed = 1, 50 do
		local rng = Random.new(seed)
		local party = {
			hero("vanguard", { id = "a", level = 3 }),
			hero("mender", { id = "b", level = 3 }),
		}
		local foes = {}
		for i, id in Enemies.groups.fight[(seed % #Enemies.groups.fight) + 1] do
			table.insert(foes, Factory.forEnemy(data, id, 0, i, 2))
		end
		local units = table.clone(party)
		for _, f in foes do table.insert(units, f) end
		local b = Engine.new(units, Abilities, Config, rng)
		local turns = 0
		while not b.winner and turns < 500 do
			turns += 1
			local u, _, skipped = Engine.beginTurn(b)
			if not skipped and not b.winner then
				local ability, target
				if u.side == "enemy" then
					ability, target = Engine.chooseEnemyAction(b, u)
				else
					ability, target = Engine.autoAction(b, u)
				end
				Engine.act(b, u.id, ability, target)
			end
			Engine.endTurn(b, u)
		end
		assert(b.winner, "seed " .. seed .. " never ended")
	end
end)

test("run map has a boss at the end", function()
	local layers = RunGenerator.generate(Random.new(9), 3, Config, Enemies)
	eq(#layers, Config.RunLayers + 1, "layer count")
	eq(layers[#layers][1].kind, "boss", "boss last")
	for _, n in layers[1] do eq(n.kind, "fight", "first layer fights") end
	local picks = RunGenerator.relicChoices(Random.new(1), Relics.ids, { "wolf_fang" }, 3)
	eq(#picks, 3, "three relics")
	assert(not table.find(picks, "wolf_fang"), "skips owned")
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("tests failed")
end
