--!strict
-- Hold-to-gather prompts on trees, rocks and berry bushes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Inventory = require(script.Parent.Inventory)
local WorldGen = require(script.Parent.WorldGen)
local Remotes = require(script.Parent.Remotes)

local Gathering = {}

local function hook(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local resource = model:GetAttribute("Resource") :: string?
	local primary = model.PrimaryPart
	if not resource or not primary then
		return
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = (model:GetAttribute("ActionText") :: string?) or "Gather"
	prompt.ObjectText = model.Name
	prompt.HoldDuration = (model:GetAttribute("HoldSeconds") :: number?) or 1
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = primary

	prompt.Triggered:Connect(function(player: Player)
		local remaining = (model:GetAttribute("Remaining") :: number?) or 0
		if remaining <= 0 then
			return
		end
		local yield = (model:GetAttribute("YieldPerHit") :: number?) or 1
		Inventory.add(player, resource, yield)
		Remotes.Notify:FireClient(player, string.format("+%d %s", yield, resource))

		remaining -= 1
		model:SetAttribute("Remaining", remaining)
		if remaining <= 0 then
			model:Destroy()
			task.delay(Config.ResourceRespawnSeconds, function()
				WorldGen.spawnResource(resource)
			end)
		end
	end)
end

function Gathering.init(world: Folder)
	local folder = world:WaitForChild("Resources")
	for _, child in folder:GetChildren() do
		hook(child)
	end
	folder.ChildAdded:Connect(hook)
end

return Gathering
