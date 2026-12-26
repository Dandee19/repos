--!strict
-- Party board: create or join a party, set Gloom, embark.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)
local CharacterPanel = require(script.Parent.CharacterPanel)

local PartyPanel = {}
local panel: Frame
local body: Frame
local parties: { any } = {}
local me = Players.LocalPlayer

local function myParty(): any?
	for _, p in parties do
		if table.find(p.memberIds, me.UserId) then
			return p
		end
	end
	return nil
end

local function button(parent: Instance, text: string, size: UDim2, order: number, onClick: () -> (), accent: boolean?): TextButton
	local b = UI.new("TextButton", { Text = text, Size = size, LayoutOrder = order, TextSize = 17, BackgroundColor3 = if accent then UI.Colors.AccentDim else UI.Colors.PanelLight, Parent = parent })
	UI.corner(b, 8)
	b.Activated:Connect(onClick)
	return b
end

local function render()
	UI.clear(body)
	local mine = myParty()
	local profile = CharacterPanel.getProfile()
	local unlocked = if profile then profile.gloomUnlocked else 0

	if mine then
		local isLeader = mine.leaderId == me.UserId
		UI.new("TextLabel", { Text = "Your party (" .. #mine.members .. "/" .. Config.MaxPartySize .. ")", Font = UI.TitleFont, TextSize = 22, TextColor3 = UI.Colors.Accent, Size = UDim2.new(1, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = body })
		UI.new("TextLabel", { Text = table.concat(mine.members, ", "), Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, Parent = body })

		local row = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = 3, Parent = body })
		UI.list(row, 8, true)
		UI.new("TextLabel", { Text = string.format("Gloom %d", mine.gloom), Font = UI.TitleFont, TextSize = 24, Size = UDim2.fromOffset(110, 40), LayoutOrder = 2, Parent = row })
		if isLeader then
			button(row, "-", UDim2.fromOffset(40, 40), 1, function()
				Net.send("setGloom", { gloom = mine.gloom - 1 })
			end)
			button(row, "+", UDim2.fromOffset(40, 40), 3, function()
				if mine.gloom >= unlocked then
					return
				end
				Net.send("setGloom", { gloom = mine.gloom + 1 })
			end)
		end
		UI.new("TextLabel", {
			Text = string.format("Higher Gloom means tougher enemies, more elites and more XP. You have unlocked up to Gloom %d.", unlocked),
			TextColor3 = UI.Colors.Muted,
			TextSize = 13,
			Size = UDim2.new(1, 0, 0, 34),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 4,
			Parent = body,
		})
		if isLeader then
			button(body, "Embark", UDim2.new(1, 0, 0, 48), 5, function()
				Net.send("startRun")
			end, true)
		else
			UI.new("TextLabel", { Text = "Waiting for " .. mine.leaderName .. " to embark...", TextColor3 = UI.Colors.Muted, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 5, Parent = body })
		end
		button(body, "Leave Party", UDim2.new(1, 0, 0, 38), 6, function()
			Net.send("leaveParty")
		end)
		return
	end

	button(body, "Start a New Party", UDim2.new(1, 0, 0, 48), 1, function()
		Net.send("createParty")
	end, true)
	UI.new("TextLabel", { Text = "Open parties", Font = UI.TitleFont, TextSize = 22, TextColor3 = UI.Colors.Accent, Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, Parent = body })
	local order = 3
	local any = false
	for _, p in parties do
		if not p.inRun then
			any = true
			local row = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = UI.Colors.PanelLight, LayoutOrder = order, Parent = body })
			UI.corner(row, 8)
			UI.new("TextLabel", {
				Text = string.format("%s's party  -  %d/%d  -  Gloom %d", p.leaderName, #p.members, Config.MaxPartySize, p.gloom),
				Size = UDim2.new(1, -120, 1, 0),
				Position = UDim2.fromOffset(10, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = row,
			})
			local join = UI.new("TextButton", { Text = if p.full then "Full" else "Join", Size = UDim2.fromOffset(90, 34), Position = UDim2.new(1, -100, 0, 6), BackgroundColor3 = UI.Colors.AccentDim, Parent = row })
			UI.corner(join, 6)
			join.Activated:Connect(function()
				Net.send("joinParty", { leaderId = p.leaderId })
			end)
			order += 1
		end
	end
	if not any then
		UI.new("TextLabel", { Text = "No open parties. Start one, or go alone.", TextColor3 = UI.Colors.Muted, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = order, Parent = body })
	end
end

function PartyPanel.init(gui: ScreenGui)
	local inner
	panel, inner = UI.panel(gui, "Gloam Gate", UDim2.fromOffset(520, 460), function()
		panel.Visible = false
	end)
	body = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = inner })
	UI.list(body, 8)
	Net.on("parties", function(list)
		parties = list
		render()
	end)
	Net.on("profile", function()
		render()
	end)
end

function PartyPanel.open()
	panel.Visible = true
	render()
end

function PartyPanel.close()
	panel.Visible = false
end

return PartyPanel
