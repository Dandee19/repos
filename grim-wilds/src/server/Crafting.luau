--!strict
-- Handles craft requests from the HUD. All costs are checked on the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Recipes = require(ReplicatedStorage.Shared.Recipes)
local Inventory = require(script.Parent.Inventory)
local Remotes = require(script.Parent.Remotes)
local Tools = require(script.Parent.Tools)
local Campfires = require(script.Parent.Campfires)
local Survival = require(script.Parent.Survival)

local Crafting = {}

local function craft(player: Player, recipeName: unknown)
	if typeof(recipeName) ~= "string" then
		return
	end
	local recipe = Recipes.byName[recipeName]
	local _, root = Survival.aliveHumanoid(player)
	if not recipe or not root then
		return
	end

	local ok, missing = Inventory.spend(player, recipe.cost)
	if not ok then
		Remotes.Notify:FireClient(player, string.format("Not enough %s.", missing or "materials"))
		return
	end

	if recipe.kind == "Placeable" then
		Campfires.place(root.Position + root.CFrame.LookVector * 6, player)
	else
		Tools.give(player, recipe.name)
	end
	Remotes.Notify:FireClient(player, "Crafted " .. recipe.name .. ".")
end

function Crafting.init()
	Remotes.Craft.OnServerEvent:Connect(craft)
end

return Crafting
