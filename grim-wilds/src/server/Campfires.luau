--!strict
-- Placeable campfires. They burn down over time; add wood to keep them going.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Inventory = require(script.Parent.Inventory)
local Remotes = require(script.Parent.Remotes)

local Campfires = {}
local folder: Folder

function Campfires.init(world: Folder)
	folder = world:WaitForChild("Campfires") :: Folder
end

-- Returns the burning campfire closest to `position` within FireRadius, if any.
function Campfires.nearest(position: Vector3): BasePart?
	local best: BasePart? = nil
	local bestDist = Config.FireRadius
	for _, fire in folder:GetChildren() do
		if fire:IsA("BasePart") then
			local d = (fire.Position - position).Magnitude
			if d <= bestDist then
				best, bestDist = fire, d
			end
		end
	end
	return best
end

function Campfires.place(position: Vector3, owner: Player)
	local base = Instance.new("Part")
	base.Name = "Campfire"
	base.Anchored = true
	base.Size = Vector3.new(4, 1, 4)
	base.Position = Vector3.new(position.X, 0.5, position.Z)
	base.Color = Color3.fromRGB(60, 40, 25)
	base.Material = Enum.Material.Wood
	base:SetAttribute("Owner", owner.UserId)

	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 9
	fire.Parent = base

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 160, 80)
	light.Range = Config.FireRadius + 6
	light.Brightness = 2
	light.Shadows = true
	light.Parent = base

	local burnLeft = Config.CampfireBurnSeconds
	base:SetAttribute("BurnLeft", burnLeft)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Add Wood"
	prompt.ObjectText = "Campfire"
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = base
	prompt.Triggered:Connect(function(player: Player)
		if Inventory.spend(player, { Wood = 1 }) then
			burnLeft = math.min(burnLeft + Config.CampfireFuelPerWood, Config.CampfireMaxBurnSeconds)
			Remotes.Notify:FireClient(player, "The fire roars back.")
		else
			Remotes.Notify:FireClient(player, "You need Wood.")
		end
	end)

	base.Parent = folder

	task.spawn(function()
		while burnLeft > 0 and base.Parent do
			task.wait(1)
			burnLeft -= 1
			base:SetAttribute("BurnLeft", burnLeft)
			-- Fire shrinks in its last 30 seconds
			local strength = math.clamp(burnLeft / 30, 0.2, 1)
			fire.Size = 6 * strength
			light.Range = (Config.FireRadius + 6) * strength
		end
		base:Destroy()
	end)
end

return Campfires
