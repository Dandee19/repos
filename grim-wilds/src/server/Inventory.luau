--!strict
-- Inventory is stored as player attributes ("Inv_Wood", ...) so the client HUD
-- can read it without extra remotes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Inventory = {}

local function key(item: string): string
	return "Inv_" .. item
end

function Inventory.reset(player: Player)
	for _, item in Config.Items do
		player:SetAttribute(key(item), 0)
	end
end

function Inventory.count(player: Player, item: string): number
	return (player:GetAttribute(key(item)) :: number?) or 0
end

function Inventory.add(player: Player, item: string, amount: number)
	player:SetAttribute(key(item), Inventory.count(player, item) + amount)
end

function Inventory.has(player: Player, cost: { [string]: number }): (boolean, string?)
	for item, amount in cost do
		if Inventory.count(player, item) < amount then
			return false, item
		end
	end
	return true, nil
end

-- Returns false (and spends nothing) if the player cannot afford it.
function Inventory.spend(player: Player, cost: { [string]: number }): (boolean, string?)
	local ok, missing = Inventory.has(player, cost)
	if not ok then
		return false, missing
	end
	for item, amount in cost do
		Inventory.add(player, item, -amount)
	end
	return true, nil
end

return Inventory
