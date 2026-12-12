--!strict
-- What can be crafted and what it costs. Order here is the order shown in the HUD.
export type Recipe = {
	name: string,
	kind: "Placeable" | "Tool",
	cost: { [string]: number },
	description: string,
}

local Recipes: { Recipe } = {
	{
		name = "Campfire",
		kind = "Placeable",
		cost = { Wood = 5, Stone = 2 },
		description = "Keeps wraiths away and restores sanity.",
	},
	{
		name = "Torch",
		kind = "Tool",
		cost = { Wood = 2 },
		description = "Light in the dark. Slows sanity loss.",
	},
	{
		name = "Spear",
		kind = "Tool",
		cost = { Wood = 3, Stone = 3 },
		description = "Fight back against wraiths.",
	},
}

local byName: { [string]: Recipe } = {}
for _, recipe in Recipes do
	byName[recipe.name] = recipe
end

return {
	list = Recipes,
	byName = byName,
}
