--!strict
-- Grim Wilds HUD: health/hunger/sanity bars, inventory, crafting and night counter.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Recipes = require(ReplicatedStorage.Shared:WaitForChild("Recipes"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "GrimWildsHUD"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local FONT = Enum.Font.GothamMedium
local PANEL = Color3.fromRGB(20, 20, 24)

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	return f
end

local function label(props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = Color3.fromRGB(230, 225, 215)
	l.TextScaled = true
	for k, v in props do
		(l :: any)[k] = v
	end
	return l
end

-- Stat bars (bottom left)
local barsPanel = frame({
	Size = UDim2.fromOffset(240, 96),
	Position = UDim2.new(0, 16, 1, -112),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.3,
	Parent = gui,
})

local function makeBar(name: string, color: Color3, order: number): Frame
	local back = frame({
		Size = UDim2.new(1, -16, 0, 22),
		Position = UDim2.fromOffset(8, 8 + (order - 1) * 28),
		BackgroundColor3 = Color3.fromRGB(45, 45, 50),
		Parent = barsPanel,
	})
	local fill = frame({ Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, Parent = back })
	label({ Text = name, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = back })
	return fill
end

local healthFill = makeBar("Health", Color3.fromRGB(150, 40, 40), 1)
local hungerFill = makeBar("Hunger", Color3.fromRGB(170, 120, 40), 2)
local sanityFill = makeBar("Sanity", Color3.fromRGB(80, 90, 170), 3)

-- Night counter (top center)
local phaseLabel = label({
	Size = UDim2.fromOffset(300, 34),
	Position = UDim2.new(0.5, -150, 0, 8),
	Text = "Day",
	Parent = gui,
})

-- Toast messages
local toast = label({
	Size = UDim2.fromOffset(500, 28),
	Position = UDim2.new(0.5, -250, 0, 48),
	Text = "",
	TextTransparency = 1,
	Parent = gui,
})
local toastId = 0
Remotes:WaitForChild("Notify").OnClientEvent:Connect(function(message: string)
	toastId += 1
	local id = toastId
	toast.Text = message
	toast.TextTransparency = 0
	task.delay(2.5, function()
		if id == toastId then
			toast.TextTransparency = 1
		end
	end)
end)

-- Inventory and crafting (bottom right)
local side = frame({
	Size = UDim2.fromOffset(220, 60 + #Recipes.list * 46),
	Position = UDim2.new(1, -236, 1, -(76 + #Recipes.list * 46)),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.3,
	Parent = gui,
})
local invLabel = label({
	Size = UDim2.new(1, -16, 0, 20),
	Position = UDim2.fromOffset(8, 6),
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = side,
})

local function button(text: string, y: number, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -16, 0, 38)
	b.Position = UDim2.fromOffset(8, y)
	b.BackgroundColor3 = Color3.fromRGB(55, 45, 40)
	b.BorderSizePixel = 0
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = Color3.fromRGB(240, 230, 210)
	b.Text = text
	b.Parent = side
	b.Activated:Connect(onClick)
	return b
end

local function costText(cost: { [string]: number }): string
	local parts = {}
	for item, n in cost do
		table.insert(parts, string.format("%d %s", n, item))
	end
	table.sort(parts)
	return table.concat(parts, ", ")
end

local craftRemote = Remotes:WaitForChild("Craft") :: RemoteEvent
for i, recipe in Recipes.list do
	button(string.format("%s (%s)", recipe.name, costText(recipe.cost)), 30 + (i - 1) * 46, function()
		craftRemote:FireServer(recipe.name)
	end)
end
local eatRemote = Remotes:WaitForChild("Eat") :: RemoteEvent
button("Eat Berry (E)", 30 + #Recipes.list * 46, function()
	eatRemote:FireServer()
end)

game:GetService("ContextActionService"):BindAction("GrimEat", function(_, state)
	if state == Enum.UserInputState.Begin then
		eatRemote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.E)

-- Refresh loop
local function ratio(value: number?, max: number): number
	return math.clamp((value or 0) / max, 0, 1)
end

while true do
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	healthFill.Size = UDim2.fromScale(if humanoid then ratio(humanoid.Health, humanoid.MaxHealth) else 0, 1)
	hungerFill.Size = UDim2.fromScale(ratio(player:GetAttribute("Hunger") :: number?, Config.MaxHunger), 1)
	sanityFill.Size = UDim2.fromScale(ratio(player:GetAttribute("Sanity") :: number?, Config.MaxSanity), 1)

	local items = {}
	for _, item in Config.Items do
		table.insert(items, string.format("%s %d", item, (player:GetAttribute("Inv_" .. item) :: number?) or 0))
	end
	invLabel.Text = table.concat(items, "  ")

	local night = ReplicatedStorage:GetAttribute("IsNight") == true
	local n = (ReplicatedStorage:GetAttribute("NightNumber") :: number?) or 0
	if night then
		phaseLabel.Text = string.format("Night %d", n)
		phaseLabel.TextColor3 = Color3.fromRGB(150, 170, 255)
	else
		phaseLabel.Text = string.format("Day %d", n + 1)
		phaseLabel.TextColor3 = Color3.fromRGB(240, 220, 170)
	end
	task.wait(0.2)
end
