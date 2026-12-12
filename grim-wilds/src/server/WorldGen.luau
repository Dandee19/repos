--!strict
-- Builds the cursed forest: ground, spawn, fog, trees, rocks and berry bushes.
-- Everything is made from plain parts so no uploaded assets are needed.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local WorldGen = {}
local rng = Random.new()

local resourcesFolder: Folder
local spawners: { [string]: () -> Model } = {}

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

-- Random point on the ground, outside the spawn safe zone.
function WorldGen.randomGroundPoint(): Vector3
	local half = Config.WorldSize / 2 - 10
	while true do
		local x = rng:NextNumber(-half, half)
		local z = rng:NextNumber(-half, half)
		if Vector2.new(x, z).Magnitude > Config.SafeZoneRadius then
			return Vector3.new(x, 0, z)
		end
	end
end

local function makeTree(): Model
	local pos = WorldGen.randomGroundPoint()
	local height = rng:NextNumber(14, 24)
	local model = Instance.new("Model")
	model.Name = "DeadTree"

	local trunk = part({
		Name = "Trunk",
		Size = Vector3.new(2.5, height, 2.5),
		CFrame = CFrame.new(pos + Vector3.new(0, height / 2, 0))
			* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), math.rad(rng:NextNumber(-6, 6))),
		Color = Color3.fromRGB(45, 35, 30),
		Material = Enum.Material.Wood,
		Parent = model,
	})
	-- A few bare, crooked branches
	for i = 1, rng:NextInteger(2, 4) do
		local y = height * rng:NextNumber(0.45, 0.9)
		local angle = rng:NextNumber(0, math.pi * 2)
		part({
			Name = "Branch" .. i,
			Size = Vector3.new(0.8, 0.8, rng:NextNumber(4, 7)),
			CFrame = CFrame.new(pos + Vector3.new(0, y, 0))
				* CFrame.Angles(0, angle, 0)
				* CFrame.Angles(math.rad(-25), 0, 0)
				* CFrame.new(0, 0, -2.5),
			Color = Color3.fromRGB(40, 32, 28),
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = model,
		})
	end
	model.PrimaryPart = trunk
	model:SetAttribute("Resource", "Wood")
	model:SetAttribute("Remaining", 4)
	model:SetAttribute("YieldPerHit", 2)
	model:SetAttribute("HoldSeconds", 1.2)
	model:SetAttribute("ActionText", "Chop")
	return model
end

local function makeRock(): Model
	local pos = WorldGen.randomGroundPoint()
	local model = Instance.new("Model")
	model.Name = "Rock"
	local size = rng:NextNumber(4, 7)
	local rock = part({
		Name = "Stone",
		Size = Vector3.new(size, size * 0.7, size * 0.9),
		CFrame = CFrame.new(pos + Vector3.new(0, size * 0.3, 0))
			* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3)),
		Color = Color3.fromRGB(80, 80, 85),
		Material = Enum.Material.Slate,
		Parent = model,
	})
	model.PrimaryPart = rock
	model:SetAttribute("Resource", "Stone")
	model:SetAttribute("Remaining", 3)
	model:SetAttribute("YieldPerHit", 2)
	model:SetAttribute("HoldSeconds", 1.5)
	model:SetAttribute("ActionText", "Mine")
	return model
end

local function makeBush(): Model
	local pos = WorldGen.randomGroundPoint()
	local model = Instance.new("Model")
	model.Name = "BerryBush"
	local bush = part({
		Name = "Bush",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(4, 4, 4),
		CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)),
		Color = Color3.fromRGB(35, 60, 35),
		Material = Enum.Material.Grass,
		Parent = model,
	})
	for i = 1, 5 do
		local dir = rng:NextUnitVector()
		part({
			Name = "Berry" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.6, 0.6, 0.6),
			Position = bush.Position + dir * 2,
			Color = Color3.fromRGB(140, 20, 40),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = model,
		})
	end
	model.PrimaryPart = bush
	model:SetAttribute("Resource", "Berries")
	model:SetAttribute("Remaining", 2)
	model:SetAttribute("YieldPerHit", 2)
	model:SetAttribute("HoldSeconds", 0.6)
	model:SetAttribute("ActionText", "Pick")
	return model
end

-- Creates a resource of the same type somewhere else; used when one is depleted.
function WorldGen.spawnResource(resourceType: string): Model?
	local maker = spawners[resourceType]
	if not maker then
		return nil
	end
	local model = maker()
	model.Parent = resourcesFolder
	return model
end

local function setupAtmosphere()
	Lighting.Ambient = Color3.fromRGB(40, 40, 50)
	Lighting.OutdoorAmbient = Color3.fromRGB(70, 70, 85)
	Lighting.Brightness = 1.5
	Lighting.FogColor = Color3.fromRGB(30, 32, 38)
	Lighting.FogStart = 20
	Lighting.FogEnd = 220
	Lighting.ClockTime = Config.StartClockTime
end

function WorldGen.build(): Folder
	setupAtmosphere()

	local world = Instance.new("Folder")
	world.Name = "GrimWilds"
	world.Parent = workspace

	part({
		Name = "Ground",
		Size = Vector3.new(Config.WorldSize, 4, Config.WorldSize),
		Position = Vector3.new(0, -2, 0),
		Color = Color3.fromRGB(38, 46, 34),
		Material = Enum.Material.Grass,
		Parent = world,
	})

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Position = Vector3.new(0, 0.5, 0)
	spawn.Color = Color3.fromRGB(60, 55, 50)
	spawn.Material = Enum.Material.Cobblestone
	spawn.Neutral = true
	spawn.Duration = 3
	spawn.Parent = world

	resourcesFolder = Instance.new("Folder")
	resourcesFolder.Name = "Resources"
	resourcesFolder.Parent = world

	local campfires = Instance.new("Folder")
	campfires.Name = "Campfires"
	campfires.Parent = world

	local wraiths = Instance.new("Folder")
	wraiths.Name = "Wraiths"
	wraiths.Parent = world

	spawners.Wood = makeTree
	spawners.Stone = makeRock
	spawners.Berries = makeBush

	for _ = 1, Config.TreeCount do
		WorldGen.spawnResource("Wood")
	end
	for _ = 1, Config.RockCount do
		WorldGen.spawnResource("Stone")
	end
	for _ = 1, Config.BushCount do
		WorldGen.spawnResource("Berries")
	end

	return world
end

return WorldGen
