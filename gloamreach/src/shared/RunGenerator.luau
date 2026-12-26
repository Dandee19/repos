--!strict
-- Builds the branching path for one run: layers of 2-3 choices, then the boss.
-- Pure Luau: game data is passed in.
export type Node = { kind: string, group: { string }? }
-- kind: "fight" | "elite" | "rest" | "shrine" | "boss"

local RunGenerator = {}

local function pickGroup(rng: Random, groups: { { string } }): { string }
	return table.clone(groups[rng:NextInteger(1, #groups)])
end

local function makeNode(rng: Random, kind: string, enemies: any): Node
	if kind == "fight" or kind == "elite" or kind == "boss" then
		return { kind = kind, group = pickGroup(rng, enemies.groups[kind]) }
	end
	return { kind = kind }
end

function RunGenerator.generate(rng: Random, gloom: number, config: any, enemies: any): { { Node } }
	local layers: { { Node } } = {}
	local eliteChance = 0.12 + gloom * config.GloomEliteChancePerTier
	for i = 1, config.RunLayers do
		local layer: { Node } = {}
		local count = rng:NextInteger(2, 3)
		for _ = 1, count do
			local kind
			if i == 1 then
				kind = "fight"
			elseif i == config.RunLayers then
				kind = if rng:NextNumber() < 0.5 then "rest" else "shrine"
			else
				local roll = rng:NextNumber()
				if roll < eliteChance then
					kind = "elite"
				elseif roll < eliteChance + 0.18 then
					kind = "rest"
				elseif roll < eliteChance + 0.38 then
					kind = "shrine"
				else
					kind = "fight"
				end
			end
			table.insert(layer, makeNode(rng, kind, enemies))
		end
		table.insert(layers, layer)
	end
	table.insert(layers, { makeNode(rng, "boss", enemies) })
	return layers
end

-- Picks `count` distinct relic ids the party member doesn't already have.
function RunGenerator.relicChoices(rng: Random, allIds: { string }, owned: { string }, count: number): { string }
	local pool = {}
	for _, id in allIds do
		if not table.find(owned, id) then
			table.insert(pool, id)
		end
	end
	local out = {}
	while #out < count and #pool > 0 do
		table.insert(out, table.remove(pool, rng:NextInteger(1, #pool)) :: string)
	end
	return out
end

return RunGenerator
