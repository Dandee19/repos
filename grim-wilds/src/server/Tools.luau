--!strict
-- Builds craftable tools. Tool.Activated fires on the server, so combat is
-- validated here without extra remotes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Wraiths = require(script.Parent.Wraiths)

local Tools = {}

local function handle(size: Vector3, color: Color3, material: Enum.Material): Part
	local h = Instance.new("Part")
	h.Name = "Handle"
	h.Size = size
	h.Color = color
	h.Material = material
	h.CanCollide = false
	h.Massless = true
	return h
end

local function wireAttack(tool: Tool, stats: { Damage: number, Range: number, Cooldown: number })
	local last = 0
	tool.Activated:Connect(function()
		local now = os.clock()
		if now - last < stats.Cooldown then
			return
		end
		last = now
		local character = tool.Parent
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			Wraiths.strike(root.CFrame, stats.Range, stats.Damage)
		end
	end)
end

local builders: { [string]: () -> Tool } = {
	Torch = function()
		local tool = Instance.new("Tool")
		tool.Name = "Torch"
		tool.ToolTip = "Light the dark. Slows sanity loss."
		tool.GripPos = Vector3.new(0, -1, 0)
		local h = handle(Vector3.new(0.4, 3, 0.4), Color3.fromRGB(70, 45, 25), Enum.Material.Wood)
		h.Parent = tool
		local fire = Instance.new("Fire")
		fire.Size = 2
		fire.Heat = 4
		fire.Parent = h
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 170, 90)
		light.Range = 18
		light.Brightness = 1.6
		light.Parent = h
		wireAttack(tool, Config.Torch)
		return tool
	end,

	Spear = function()
		local tool = Instance.new("Tool")
		tool.Name = "Spear"
		tool.ToolTip = "Click to strike wraiths."
		tool.GripPos = Vector3.new(0, -1.5, 0)
		local h = handle(Vector3.new(0.35, 6, 0.35), Color3.fromRGB(90, 65, 40), Enum.Material.Wood)
		h.Parent = tool
		local tip = Instance.new("Part")
		tip.Name = "Tip"
		tip.Size = Vector3.new(0.5, 1, 0.5)
		tip.Color = Color3.fromRGB(110, 110, 115)
		tip.Material = Enum.Material.Slate
		tip.CanCollide = false
		tip.Massless = true
		tip.CFrame = h.CFrame * CFrame.new(0, 3.4, 0)
		tip.Parent = tool
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = h
		weld.Part1 = tip
		weld.Parent = tip
		wireAttack(tool, Config.Spear)
		return tool
	end,
}

function Tools.give(player: Player, name: string): boolean
	local builder = builders[name]
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not builder or not backpack then
		return false
	end
	builder().Parent = backpack
	return true
end

return Tools
