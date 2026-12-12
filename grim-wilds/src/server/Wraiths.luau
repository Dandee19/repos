--!strict
-- Night enemies. Wraiths float toward the nearest player, cannot enter a
-- campfire's light, and fade away at dawn. They are anchored parts moved by
-- CFrame, so they need no physics or pathfinding.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Config = require(ReplicatedStorage.Shared.Config)
local DayNight = require(script.Parent.DayNight)
local Campfires = require(script.Parent.Campfires)
local Survival = require(script.Parent.Survival)

local W = Config.Wraith
local Wraiths = {}
local folder: Folder
local rng = Random.new()

type WraithState = {
	model: Model,
	body: BasePart,
	target: Player,
	lastAttack: number,
}
local active: { [Model]: WraithState } = {}

local function build(position: Vector3): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "Wraith"

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Anchored = true
	body.CanCollide = false
	body.Size = Vector3.new(3, 6, 2)
	body.Color = Color3.fromRGB(15, 15, 20)
	body.Material = Enum.Material.SmoothPlastic
	body.Transparency = 0.25
	body.CFrame = CFrame.new(position)
	body.Parent = model

	for _, x in { -0.6, 0.6 } do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Anchored = false -- welded to the anchored body so it moves with it
		eye.Massless = true
		eye.CanCollide = false
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.new(0.5, 0.5, 0.5)
		eye.Color = Color3.fromRGB(170, 230, 255)
		eye.Material = Enum.Material.Neon
		eye.CFrame = body.CFrame * CFrame.new(x, 2, -1)
		eye.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = eye
		weld.Parent = eye
	end

	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(120, 180, 255)
	glow.Range = 10
	glow.Brightness = 1
	glow.Parent = body

	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(20, 20, 30)
	smoke.Opacity = 0.3
	smoke.RiseVelocity = 1
	smoke.Size = 3
	smoke.Parent = body

	model.PrimaryPart = body
	model:SetAttribute("Health", W.Health)
	return model, body
end

local function countFor(player: Player): number
	local n = 0
	for _, state in active do
		if state.target == player then
			n += 1
		end
	end
	return n
end

local function despawn(model: Model, fade: boolean)
	active[model] = nil
	if fade then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Transparency = 0.8
			end
		end
		Debris:AddItem(model, 0.4)
	else
		model:Destroy()
	end
end

local function spawnFor(player: Player)
	local _, root = Survival.aliveHumanoid(player)
	if not root then
		return
	end
	local angle = rng:NextNumber(0, math.pi * 2)
	local dist = rng:NextNumber(W.SpawnDistanceMin, W.SpawnDistanceMax)
	local pos = root.Position + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
	pos = Vector3.new(pos.X, W.HoverHeight, pos.Z)
	-- Don't spawn inside a fire's light
	if Campfires.nearest(pos) then
		return
	end
	local model, body = build(pos)
	model.Parent = folder
	active[model] = { model = model, body = body, target = player, lastAttack = 0 }
end

-- Damages every wraith within `range` in front of `origin`. Used by tools.
function Wraiths.strike(origin: CFrame, range: number, damage: number): number
	local hits = 0
	for model, state in active do
		local offset = state.body.Position - origin.Position
		local flat = Vector3.new(offset.X, 0, offset.Z)
		if flat.Magnitude <= range and (flat.Magnitude < 2 or flat.Unit:Dot(origin.LookVector) > 0.3) then
			local hp = ((model:GetAttribute("Health") :: number?) or 0) - damage
			model:SetAttribute("Health", hp)
			hits += 1
			if hp <= 0 then
				despawn(model, true)
			end
		end
	end
	return hits
end

local function step(dt: number)
	local now = os.clock()
	for model, state in active do
		local humanoid, root = Survival.aliveHumanoid(state.target)
		if not humanoid or not root or not state.target.Parent then
			despawn(model, true)
			continue
		end

		local pos = state.body.Position
		local fire = Campfires.nearest(pos)
		if fire then
			-- Burned by firelight: pushed out and damaged
			local hp = ((model:GetAttribute("Health") :: number?) or 0) - W.FireBurnDamagePerSecond * dt
			model:SetAttribute("Health", hp)
			if hp <= 0 then
				despawn(model, true)
				continue
			end
			local away = Vector3.new(pos.X - fire.Position.X, 0, pos.Z - fire.Position.Z)
			if away.Magnitude < 0.1 then
				away = Vector3.new(1, 0, 0)
			end
			local newPos = pos + away.Unit * W.Speed * dt
			state.body.CFrame = CFrame.lookAt(newPos, newPos + away)
			continue
		end

		local targetPos = Vector3.new(root.Position.X, W.HoverHeight, root.Position.Z)
		local toTarget = targetPos - pos
		local distance = toTarget.Magnitude

		if distance > W.AttackRange then
			local move = toTarget.Unit * math.min(W.Speed * dt, distance - W.AttackRange + 0.5)
			local newPos = pos + move
			-- Stop at the edge of firelight instead of entering it
			if not Campfires.nearest(newPos) then
				local bob = math.sin(now * 3 + state.body.Size.X) * 0.4
				newPos = Vector3.new(newPos.X, W.HoverHeight + bob, newPos.Z)
				state.body.CFrame = CFrame.lookAt(newPos, Vector3.new(targetPos.X, newPos.Y, targetPos.Z))
			end
		elseif now - state.lastAttack >= W.AttackCooldown then
			state.lastAttack = now
			humanoid:TakeDamage(W.Damage)
			local sanity = (state.target:GetAttribute("Sanity") :: number?) or 0
			state.target:SetAttribute("Sanity", math.max(0, sanity - 5))
		end
	end
end

function Wraiths.init(world: Folder)
	folder = world:WaitForChild("Wraiths") :: Folder

	RunService.Heartbeat:Connect(step)

	DayNight.Dawn:Connect(function()
		for model in active do
			despawn(model, true)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(W.SpawnIntervalSeconds)
			if DayNight.isNight() then
				for _, player in Players:GetPlayers() do
					if countFor(player) < W.MaxPerPlayer then
						spawnFor(player)
					end
				end
			end
		end
	end)
end

return Wraiths
