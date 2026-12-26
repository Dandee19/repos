--!strict
-- Builds the camp hub and battle arenas from plain parts (no uploaded assets),
-- and moves characters between them.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(script.Parent.Net)

local World = {}
local root: Folder
local arenaFolder: Folder
local campSpawn: SpawnLocation
local arenaSlots: { [number]: boolean } = {}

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

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function buildCamp()
	local camp = Instance.new("Folder")
	camp.Name = "Camp"
	camp.Parent = root

	part({ Name = "Ground", Size = Vector3.new(220, 4, 220), Position = Vector3.new(0, -2, 0), Color = Color3.fromRGB(45, 52, 40), Material = Enum.Material.Grass, Parent = camp })

	campSpawn = Instance.new("SpawnLocation")
	campSpawn.Anchored = true
	campSpawn.Size = Vector3.new(10, 1, 10)
	campSpawn.Position = Vector3.new(0, 0.5, 30)
	campSpawn.Transparency = 1
	campSpawn.CanCollide = false
	campSpawn.Neutral = true
	campSpawn.Duration = 0
	campSpawn.Parent = camp

	-- Central fire
	local pit = part({ Name = "Firepit", Size = Vector3.new(6, 1, 6), Position = Vector3.new(0, 0.5, 0), Color = Color3.fromRGB(70, 60, 55), Material = Enum.Material.Cobblestone, Parent = camp })
	local fire = Instance.new("Fire")
	fire.Size = 8
	fire.Heat = 10
	fire.Parent = pit
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 160, 80)
	light.Range = 40
	light.Brightness = 2.5
	light.Shadows = true
	light.Parent = pit

	-- Log benches around the fire
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		part({
			Name = "Log",
			Size = Vector3.new(7, 1.4, 1.6),
			CFrame = CFrame.new(math.cos(a) * 11, 0.7, math.sin(a) * 11) * CFrame.Angles(0, -a + math.pi / 2, 0),
			Color = Color3.fromRGB(80, 55, 35),
			Material = Enum.Material.Wood,
			Parent = camp,
		})
	end

	-- Tents
	for i, x in { -30, 30 } do
		part({
			Name = "Tent" .. i,
			Shape = Enum.PartType.Wedge,
			Size = Vector3.new(10, 8, 12),
			CFrame = CFrame.new(x, 4, -20) * CFrame.Angles(0, if x > 0 then math.pi else 0, 0),
			Color = Color3.fromRGB(110, 90, 70),
			Material = Enum.Material.Fabric,
			Parent = camp,
		})
	end

	-- Expedition gate: opens the party board
	part({ Name = "GateL", Size = Vector3.new(2, 14, 2), Position = Vector3.new(-6, 7, -50), Color = Color3.fromRGB(50, 40, 35), Material = Enum.Material.Wood, Parent = camp })
	part({ Name = "GateR", Size = Vector3.new(2, 14, 2), Position = Vector3.new(6, 7, -50), Color = Color3.fromRGB(50, 40, 35), Material = Enum.Material.Wood, Parent = camp })
	part({ Name = "GateTop", Size = Vector3.new(16, 2, 2), Position = Vector3.new(0, 14, -50), Color = Color3.fromRGB(50, 40, 35), Material = Enum.Material.Wood, Parent = camp })
	local mist = part({ Name = "GateMist", Size = Vector3.new(10, 12, 0.5), Position = Vector3.new(0, 6, -50), Color = Color3.fromRGB(120, 110, 160), Material = Enum.Material.Neon, Transparency = 0.6, CanCollide = false, Parent = camp })

	local gatePrompt = Instance.new("ProximityPrompt")
	gatePrompt.ActionText = "Plan Expedition"
	gatePrompt.ObjectText = "Gloam Gate"
	gatePrompt.RequiresLineOfSight = false
	gatePrompt.MaxActivationDistance = 14
	gatePrompt.Parent = mist
	gatePrompt.Triggered:Connect(function(player)
		Net.push(player, "openPanel", "party")
	end)

	-- Training post: opens class and lineage selection
	local post = part({ Name = "TrainingPost", Size = Vector3.new(2, 7, 2), Position = Vector3.new(20, 3.5, 10), Color = Color3.fromRGB(90, 70, 50), Material = Enum.Material.Wood, Parent = camp })
	local postPrompt = Instance.new("ProximityPrompt")
	postPrompt.ActionText = "Change Class"
	postPrompt.ObjectText = "Training Post"
	postPrompt.RequiresLineOfSight = false
	postPrompt.Parent = post
	postPrompt.Triggered:Connect(function(player)
		Net.push(player, "openPanel", "character")
	end)

	-- Dead trees around the edge
	local rng = Random.new(7)
	for _ = 1, 50 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(70, 105)
		local h = rng:NextNumber(14, 26)
		part({
			Name = "Tree",
			Size = Vector3.new(2.5, h, 2.5),
			Position = Vector3.new(math.cos(a) * r, h / 2, math.sin(a) * r),
			Color = Color3.fromRGB(40, 32, 28),
			Material = Enum.Material.Wood,
			Parent = camp,
		})
	end
end

function World.build()
	Lighting.ClockTime = 20.5
	Lighting.Ambient = Color3.fromRGB(50, 45, 60)
	Lighting.OutdoorAmbient = Color3.fromRGB(70, 65, 90)
	Lighting.FogColor = Color3.fromRGB(25, 25, 35)
	Lighting.FogStart = 40
	Lighting.FogEnd = 260

	root = Instance.new("Folder")
	root.Name = Config.Title
	root.Parent = workspace
	arenaFolder = Instance.new("Folder")
	arenaFolder.Name = "Arenas"
	arenaFolder.Parent = root
	buildCamp()
end

export type Arena = { model: Model, slot: number, origin: CFrame, partySpots: { CFrame }, enemySpots: { CFrame } }

-- Claims a free arena location far from camp so several parties can battle at once.
function World.createArena(): Arena
	local slot = 1
	while arenaSlots[slot] do
		slot += 1
	end
	arenaSlots[slot] = true
	local origin = CFrame.new(1000 + slot * 300, 0, 0)

	local model = Instance.new("Model")
	model.Name = "Arena" .. slot
	part({ Name = "Floor", Size = Vector3.new(90, 4, 70), CFrame = origin * CFrame.new(0, -2, 0), Color = Color3.fromRGB(40, 45, 38), Material = Enum.Material.Ground, Parent = model })
	local brazier = part({ Name = "Light", Size = Vector3.new(1, 1, 1), CFrame = origin * CFrame.new(0, 20, 0), Transparency = 1, CanCollide = false, Parent = model })
	local light = Instance.new("PointLight")
	light.Range = 60
	light.Brightness = 1.5
	light.Color = Color3.fromRGB(200, 190, 230)
	light.Parent = brazier
	model.Parent = arenaFolder

	local partySpots, enemySpots = {}, {}
	for i = 1, 4 do
		local x = (i - 2.5) * 8
		table.insert(partySpots, origin * CFrame.new(x, 3, 14) * CFrame.Angles(0, 0, 0))
		table.insert(enemySpots, origin * CFrame.new(x, 0, -14) * CFrame.Angles(0, math.pi, 0))
	end
	return { model = model, slot = slot, origin = origin, partySpots = partySpots, enemySpots = enemySpots }
end

function World.destroyArena(arena: Arena)
	arena.model:Destroy()
	arenaSlots[arena.slot] = nil
end

-- Builds a simple enemy figure and tags it with its battle unit id.
function World.spawnEnemyModel(arena: Arena, spot: CFrame, unitId: string, name: string, color: { number }, size: number): Model
	local model = Instance.new("Model")
	model.Name = name
	local body = part({
		Name = "Body",
		Size = Vector3.new(size * 0.7, size, size * 0.5),
		CFrame = spot * CFrame.new(0, size / 2, 0),
		Color = rgb(color),
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	for _, x in { -0.18, 0.18 } do
		part({
			Name = "Eye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.4, 0.4, 0.4) * math.max(1, size / 4),
			CFrame = body.CFrame * CFrame.new(x * size, size * 0.3, -size * 0.25),
			Color = Color3.fromRGB(230, 200, 120),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = model,
		})
	end
	model.PrimaryPart = body
	model:SetAttribute("UnitId", unitId)
	model.Parent = arena.model
	return model
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function setFrozen(player: Player, frozen: boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = if frozen then 0 else 16
		humanoid.UseJumpPower = true
		humanoid.JumpPower = if frozen then 0 else 50
	end
end

function World.placeInArena(player: Player, spot: CFrame, unitId: string)
	local hrp = rootOf(player)
	if hrp then
		hrp.CFrame = spot
		setFrozen(player, true)
	end
	if player.Character then
		player.Character:SetAttribute("UnitId", unitId)
	end
end

function World.returnToCamp(player: Player)
	local hrp = rootOf(player)
	if hrp then
		hrp.CFrame = campSpawn.CFrame + Vector3.new(math.random(-6, 6), 3, math.random(-4, 4))
	end
	setFrozen(player, false)
	if player.Character then
		player.Character:SetAttribute("UnitId", nil)
	end
end

return World
