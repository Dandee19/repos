--!strict
-- One expedition: the branching map, battles, rests, shrines and rewards,
-- until the party beats the boss or falls.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Relics = require(Shared.Data.Relics)
local Enemies = require(Shared.Data.Enemies)
local Classes = require(Shared.Data.Classes)
local RunGenerator = require(Shared.RunGenerator)
local UnitFactory = require(Shared.UnitFactory)
local GameData = require(script.Parent.GameData)
local Net = require(script.Parent.Net)
local Profiles = require(script.Parent.Profiles)
local World = require(script.Parent.World)
local BattleController = require(script.Parent.BattleController)

local RunManager = {}

export type Run = {
	members: { Player },
	gloom: number,
	rng: Random,
	layers: { { RunGenerator.Node } },
	layerIndex: number,
	hp: { [number]: number }, -- userId -> current hp (missing = full)
	relics: { [number]: { string } },
	arena: World.Arena,
}

local function present(run: Run): { Player }
	local out = {}
	for _, p in run.members do
		if p.Parent then
			table.insert(out, p)
		end
	end
	return out
end

local function loadoutFor(run: Run, player: Player): UnitFactory.PlayerLoadout?
	local profile = Profiles.get(player)
	local prog = Profiles.progress(player)
	if not profile or not prog then
		return nil
	end
	return {
		id = "p" .. player.UserId,
		ownerId = player.UserId,
		name = player.DisplayName,
		classId = profile.classId,
		level = prog.level,
		subclassId = prog.subclass,
		lineageId = profile.lineageId,
		relicIds = run.relics[player.UserId] or {},
		hp = run.hp[player.UserId],
	}
end

local function maxHpOf(run: Run, player: Player): number
	local loadout = loadoutFor(run, player)
	return if loadout then UnitFactory.playerStats(GameData, loadout).hp else 1
end

local function partySummary(run: Run): { any }
	local out = {}
	for _, p in present(run) do
		local profile = Profiles.get(p)
		local max = maxHpOf(run, p)
		local relicNames = {}
		for _, id in run.relics[p.UserId] or {} do
			table.insert(relicNames, Relics.byId[id].name)
		end
		table.insert(out, {
			name = p.DisplayName,
			className = profile and Classes.byId[profile.classId].name or "?",
			hp = run.hp[p.UserId] or max,
			maxHp = max,
			relics = relicNames,
		})
	end
	return out
end

local function pushMap(run: Run, leader: Player)
	local layers = {}
	for _, layer in run.layers do
		local nodes = {}
		for _, node in layer do
			local names = {}
			for _, id in node.group or {} do
				table.insert(names, Enemies.byId[id].name)
			end
			table.insert(nodes, { kind = node.kind, enemies = names })
		end
		table.insert(layers, nodes)
	end
	for _, p in present(run) do
		Net.push(p, "runMap", {
			layers = layers,
			layerIndex = run.layerIndex,
			isLeader = p == leader,
			leaderName = leader.DisplayName,
			gloom = run.gloom,
			party = partySummary(run),
		})
	end
end

local function offerRelics(run: Run)
	local pending = 0
	for _, p in present(run) do
		pending += 1
		task.spawn(function()
			local owned = run.relics[p.UserId]
			local choices = RunGenerator.relicChoices(run.rng, Relics.ids, owned, Config.RelicChoices)
			if #choices > 0 then
				local options = {}
				for _, id in choices do
					local r = Relics.byId[id]
					table.insert(options, { id = id, name = r.name, description = r.description })
				end
				Net.push(p, "relicChoice", { choices = options })
				local reply = Net.await(p, "pickRelic", 30)
				local picked = reply and reply.relicId
				if typeof(picked) ~= "string" or not table.find(choices, picked) then
					picked = choices[1]
				end
				table.insert(owned, picked :: string)
				Net.toast(p, "Gained " .. Relics.byId[picked :: string].name .. ".")
			end
			pending -= 1
		end)
	end
	local waited = 0
	while pending > 0 and waited < 35 do
		waited += task.wait(0.2)
	end
end

local function grantXp(run: Run, kind: string)
	local base = if kind == "boss" then Config.XpPerBoss elseif kind == "elite" then Config.XpPerElite else Config.XpPerFight
	local amount = math.floor(base * (1 + run.gloom * Config.XpGloomBonusPerTier))
	for _, p in present(run) do
		local levels = Profiles.addXp(p, amount)
		local prog = Profiles.progress(p)
		if levels > 0 and prog then
			Net.toast(p, string.format("+%d XP. Level up! Now level %d.", amount, prog.level))
			if prog.level >= Config.SubclassLevel and not prog.subclass then
				Net.toast(p, "A subclass is ready. Visit the Training Post at camp.")
			end
		else
			Net.toast(p, string.format("+%d XP", amount))
		end
		Profiles.push(p)
	end
end

local function afterVictory(run: Run, hpAfter: { [number]: number })
	for _, p in present(run) do
		local max = maxHpOf(run, p)
		local hp = hpAfter[p.UserId] or max
		-- Fallen members get back up at a quarter health
		if hp <= 0 then
			hp = math.floor(max * 0.25)
		end
		for _, id in run.relics[p.UserId] do
			local heal = Relics.byId[id].healAfterBattle
			if heal then
				hp += math.floor(max * heal)
			end
		end
		run.hp[p.UserId] = math.min(max, hp)
	end
end

local function finish(run: Run, victory: boolean, onDone: () -> ())
	for _, p in present(run) do
		local profile = Profiles.get(p)
		if victory and profile then
			profile.runsWon += 1
			if profile.gloomUnlocked == run.gloom and run.gloom < Config.MaxGloom then
				profile.gloomUnlocked += 1
				Net.toast(p, string.format("Gloom %d unlocked.", profile.gloomUnlocked))
			end
		end
		p:SetAttribute("InRun", nil)
		Net.push(p, "runEnd", {
			victory = victory,
			message = if victory then "The Stag Matron falls. The Gloam recedes, for now." else "Your party has fallen. You wake by the campfire.",
		})
		World.returnToCamp(p)
		Profiles.push(p)
		task.spawn(Profiles.save, p)
	end
	World.destroyArena(run.arena)
	onDone()
end

-- Runs the whole expedition. Yields; call inside task.spawn.
function RunManager.run(members: { Player }, gloom: number, onDone: () -> ())
	local rng = Random.new()
	local run: Run = {
		members = table.clone(members),
		gloom = gloom,
		rng = rng,
		layers = RunGenerator.generate(rng, gloom, Config, Enemies),
		layerIndex = 1,
		hp = {},
		relics = {},
		arena = World.createArena(),
	}
	for i, p in run.members do
		run.relics[p.UserId] = {}
		p:SetAttribute("InRun", true)
		World.placeInArena(p, run.arena.partySpots[i], "p" .. p.UserId)
	end

	while run.layerIndex <= #run.layers do
		local party = present(run)
		if #party == 0 then
			finish(run, false, onDone)
			return
		end
		local leader = party[1]
		pushMap(run, leader)
		local layer = run.layers[run.layerIndex]
		local choice = 1
		if #layer > 1 then
			local reply = Net.await(leader, "chooseNode", 60)
			local index = reply and tonumber(reply.index)
			if index and layer[index] then
				choice = index
			end
		end
		local node = layer[choice]
		for _, p in present(run) do
			Net.push(p, "nodeChosen", { kind = node.kind })
		end

		if node.kind == "fight" or node.kind == "elite" or node.kind == "boss" then
			local loadouts = {}
			for _, p in present(run) do
				local loadout = loadoutFor(run, p)
				if loadout then
					table.insert(loadouts, loadout)
				end
			end
			local result, hpAfter = BattleController.run(run, node, loadouts)
			if result ~= "party" then
				finish(run, false, onDone)
				return
			end
			afterVictory(run, hpAfter)
			grantXp(run, node.kind)
			if node.kind == "boss" then
				finish(run, true, onDone)
				return
			end
			if node.kind == "elite" or rng:NextNumber() < 0.4 then
				offerRelics(run)
			end
		elseif node.kind == "rest" then
			for _, p in present(run) do
				local max = maxHpOf(run, p)
				run.hp[p.UserId] = math.min(max, (run.hp[p.UserId] or max) + math.floor(max * Config.RestHealPercent))
				Net.toast(p, "You rest by a small fire and recover.")
			end
			task.wait(1.5)
		elseif node.kind == "shrine" then
			offerRelics(run)
		end
		run.layerIndex += 1
	end
	finish(run, true, onDone)
end

return RunManager
