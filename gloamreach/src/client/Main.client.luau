--!strict
-- Client entry point: builds the HUD and wires the panels together.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)
local CharacterPanel = require(script.Parent.CharacterPanel)
local PartyPanel = require(script.Parent.PartyPanel)
local MapPanel = require(script.Parent.MapPanel)
local RelicPanel = require(script.Parent.RelicPanel)
local BattlePanel = require(script.Parent.BattlePanel)
local Classes = require(ReplicatedStorage.Shared.Data:WaitForChild("Classes"))

local player = Players.LocalPlayer
local gui = UI.new("ScreenGui", { Name = "GloamreachHUD", ResetOnSpawn = false, IgnoreGuiInset = true, Parent = player:WaitForChild("PlayerGui") })

CharacterPanel.init(gui)
PartyPanel.init(gui)
MapPanel.init(gui)
RelicPanel.init(gui)
BattlePanel.init(gui)

-- Camp HUD (top left)
local campHud = UI.new("Frame", { Size = UDim2.fromOffset(260, 110), Position = UDim2.fromOffset(16, 50), BackgroundColor3 = UI.Colors.Panel, BackgroundTransparency = 0.2, Parent = gui })
UI.corner(campHud, 10)
UI.padding(campHud, 8)
UI.list(campHud, 6)
UI.new("TextLabel", { Text = Config.Title, Font = UI.TitleFont, TextSize = 28, TextColor3 = UI.Colors.Accent, Size = UDim2.new(1, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, Parent = campHud })
local whoLabel = UI.new("TextLabel", { Text = "", TextSize = 14, Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, Parent = campHud })
local row = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Parent = campHud })
UI.list(row, 6, true)
local charButton = UI.new("TextButton", { Text = "Character", Size = UDim2.new(0.5, -3, 1, 0), Parent = row })
UI.corner(charButton, 6)
local partyButton = UI.new("TextButton", { Text = "Party", Size = UDim2.new(0.5, -3, 1, 0), BackgroundColor3 = UI.Colors.AccentDim, Parent = row })
UI.corner(partyButton, 6)
charButton.Activated:Connect(function()
	PartyPanel.close()
	CharacterPanel.open()
end)
partyButton.Activated:Connect(function()
	CharacterPanel.close()
	PartyPanel.open()
end)

Net.on("profile", function(p)
	local class = Classes.byId[p.classId]
	local prog = p.classes[p.classId]
	whoLabel.Text = string.format("%s  Lv %d  -  Gloom %d unlocked", class.name, prog.level, p.gloomUnlocked)
end)

Net.on("openPanel", function(name)
	if player:GetAttribute("InRun") then
		return
	end
	if name == "party" then
		CharacterPanel.close()
		PartyPanel.open()
	elseif name == "character" then
		PartyPanel.close()
		CharacterPanel.open()
	end
end)
Net.on("closePanels", function()
	CharacterPanel.close()
	PartyPanel.close()
end)

player:GetAttributeChangedSignal("InRun"):Connect(function()
	campHud.Visible = not player:GetAttribute("InRun")
end)

-- Toasts
local toastStack = UI.new("Frame", { Size = UDim2.fromOffset(420, 200), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), BackgroundTransparency = 1, Parent = gui })
local tl = UI.list(toastStack, 4)
tl.HorizontalAlignment = Enum.HorizontalAlignment.Center
local function toast(text: string)
	local t = UI.new("TextLabel", { Text = text, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 0.25, BackgroundColor3 = UI.Colors.Panel, Parent = toastStack })
	UI.corner(t, 6)
	task.delay(3, function()
		UI.tween(t, 0.4, { TextTransparency = 1, BackgroundTransparency = 1 })
		task.wait(0.4)
		t:Destroy()
	end)
end
Net.on("toast", toast)

-- End-of-run banner
Net.on("runEnd", function(payload)
	local shade = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.Colors.Backdrop, BackgroundTransparency = 0.3, ZIndex = 10, Parent = gui })
	UI.new("TextLabel", { Text = if payload.victory then "Expedition Complete" else "Expedition Failed", Font = UI.TitleFont, TextSize = 54, TextColor3 = UI.Colors.Accent, Size = UDim2.new(1, 0, 0, 70), Position = UDim2.fromScale(0, 0.38), ZIndex = 11, Parent = shade })
	UI.new("TextLabel", { Text = payload.message, TextSize = 20, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.new(0, 0, 0.38, 80), ZIndex = 11, Parent = shade })
	task.wait(4)
	UI.tween(shade, 0.6, { BackgroundTransparency = 1 })
	for _, c in shade:GetChildren() do
		if c:IsA("TextLabel") then
			UI.tween(c, 0.6, { TextTransparency = 1 })
		end
	end
	task.wait(0.6)
	shade:Destroy()
end)

Net.send("hello")
toast("Welcome to " .. Config.Title .. ". Visit the Gloam Gate to plan an expedition.")
