--!strict
-- Hunger, sanity, leaderstats and what happens on death.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Inventory = require(script.Parent.Inventory)
local DayNight = require(script.Parent.DayNight)
local Campfires = require(script.Parent.Campfires)
local Remotes = require(script.Parent.Remotes)

local Survival = {}

local function aliveHumanoid(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid and root and humanoid.Health > 0 then
		return humanoid, root
	end
	return nil, nil
end
Survival.aliveHumanoid = aliveHumanoid

local function holdingTorch(player: Player): boolean
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool.Name == "Torch"
end

local function resetStats(player: Player)
	player:SetAttribute("Hunger", Config.MaxHunger)
	player:SetAttribute("Sanity", Config.MaxSanity)
end

local function onPlayerAdded(player: Player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local nights = Instance.new("IntValue")
	nights.Name = "Nights"
	nights.Parent = leaderstats
	local best = Instance.new("IntValue")
	best.Name = "Best"
	best.Parent = leaderstats
	leaderstats.Parent = player

	Inventory.reset(player)
	resetStats(player)

	player.CharacterAdded:Connect(function(character)
		resetStats(player)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Connect(function()
			-- The wilds keep what you carried.
			Inventory.reset(player)
			nights.Value = 0
			Remotes.Notify:FireClient(player, "The wilds claimed you. Everything you carried is lost.")
		end)
	end)
end

local function tick(dt: number)
	local night = DayNight.isNight()
	for _, player in Players:GetPlayers() do
		local humanoid, root = aliveHumanoid(player)
		if humanoid and root then
			-- Hunger
			local hunger = (player:GetAttribute("Hunger") :: number?) or Config.MaxHunger
			hunger = math.max(0, hunger - Config.HungerDrainPerSecond * dt)
			player:SetAttribute("Hunger", hunger)
			if hunger <= 0 then
				humanoid:TakeDamage(Config.StarveDamagePerSecond * dt)
			end

			-- Sanity
			local sanity = (player:GetAttribute("Sanity") :: number?) or Config.MaxSanity
			local nearFire = Campfires.nearest(root.Position) ~= nil
			local delta
			if nearFire then
				delta = Config.SanityRegenNearFire
			elseif night then
				local mult = if holdingTorch(player) then Config.TorchDrainMultiplier else 1
				delta = -Config.SanityDrainAtNight * mult
			else
				delta = Config.SanityRegenDay
			end
			sanity = math.clamp(sanity + delta * dt, 0, Config.MaxSanity)
			player:SetAttribute("Sanity", sanity)
			player:SetAttribute("NearFire", nearFire)
			if sanity <= 0 then
				humanoid:TakeDamage(Config.MadnessDamagePerSecond * dt)
			end
		end
	end
end

local function onDawn()
	for _, player in Players:GetPlayers() do
		if aliveHumanoid(player) then
			local stats = player:FindFirstChild("leaderstats")
			local nights = stats and stats:FindFirstChild("Nights") :: IntValue?
			local best = stats and stats:FindFirstChild("Best") :: IntValue?
			if nights and best then
				nights.Value += 1
				best.Value = math.max(best.Value, nights.Value)
				Remotes.Notify:FireClient(player, string.format("You survived the night. (%d in a row)", nights.Value))
			end
		end
	end
end

function Survival.init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end

	DayNight.Dawn:Connect(onDawn)
	DayNight.Dusk:Connect(function(n: number)
		Remotes.Notify:FireAllClients(string.format("Night %d falls. Stay near the fire.", n))
	end)

	Remotes.Eat.OnServerEvent:Connect(function(player: Player)
		local humanoid = aliveHumanoid(player)
		if not humanoid then
			return
		end
		if Inventory.spend(player, { Berries = 1 }) then
			local hunger = (player:GetAttribute("Hunger") :: number?) or 0
			player:SetAttribute("Hunger", math.min(Config.MaxHunger, hunger + Config.BerryHungerRestore))
		else
			Remotes.Notify:FireClient(player, "You have no berries.")
		end
	end)

	task.spawn(function()
		while true do
			local dt = task.wait(0.5)
			tick(dt)
		end
	end)
end

return Survival
