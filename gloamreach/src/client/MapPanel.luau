--!strict
-- The branching path for the current run. The leader picks the next stop.
local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)

local MapPanel = {}
local panel: Frame
local body: Frame

local KIND_TEXT = {
	fight = "Fight",
	elite = "Elite",
	rest = "Rest",
	shrine = "Shrine",
	boss = "Boss",
}
local KIND_COLOR = {
	fight = Color3.fromRGB(80, 55, 50),
	elite = Color3.fromRGB(120, 50, 40),
	rest = Color3.fromRGB(55, 80, 55),
	shrine = Color3.fromRGB(70, 60, 110),
	boss = Color3.fromRGB(110, 30, 60),
}

local function render(map: any)
	UI.clear(body)

	UI.new("TextLabel", {
		Text = string.format("Gloom %d  -  %s", map.gloom, if map.isLeader then "Choose where to go next." else map.leaderName .. " is choosing the path..."),
		Size = UDim2.new(1, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = body,
	})

	local columns = UI.new("Frame", { Size = UDim2.new(1, 0, 1, -130), Position = UDim2.fromOffset(0, 30), BackgroundTransparency = 1, Parent = body })
	local layout = UI.list(columns, 8, true)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	local width = 1 / #map.layers

	for i, layer in map.layers do
		local col = UI.new("Frame", { Size = UDim2.new(width, -8, 1, 0), BackgroundTransparency = 1, LayoutOrder = i, Parent = columns })
		local colLayout = UI.list(col, 6)
		colLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		for j, node in layer do
			local current = i == map.layerIndex
			local past = i < map.layerIndex
			local b = UI.new("TextButton", {
				Text = KIND_TEXT[node.kind] or node.kind,
				TextSize = 14,
				Size = UDim2.new(1, 0, 0, 50),
				BackgroundColor3 = KIND_COLOR[node.kind] or UI.Colors.PanelLight,
				BackgroundTransparency = if past then 0.7 elseif current then 0 else 0.35,
				TextTransparency = if past then 0.6 else 0,
				AutoButtonColor = current and map.isLeader,
				LayoutOrder = j,
				Parent = col,
			})
			UI.corner(b, 8)
			if current then
				UI.stroke(b, UI.Colors.Accent, 2)
			end
			if #node.enemies > 0 and not past then
				b.Text = b.Text .. "\n" .. table.concat(node.enemies, ", ")
				b.TextSize = 11
			end
			if current and map.isLeader then
				b.Activated:Connect(function()
					Net.send("chooseNode", { index = j })
				end)
			end
		end
	end

	-- Party status
	local party = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 90), Position = UDim2.new(0, 0, 1, -90), BackgroundTransparency = 1, Parent = body })
	UI.list(party, 8, true)
	for _, m in map.party do
		local card = UI.new("Frame", { Size = UDim2.new(0.25, -8, 1, 0), BackgroundColor3 = UI.Colors.PanelLight, Parent = party })
		UI.corner(card, 8)
		UI.padding(card, 6)
		UI.list(card, 3)
		UI.new("TextLabel", { Text = m.name .. " - " .. m.className, TextSize = 14, Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
		local bar = UI.bar(card, UI.Colors.Hp, 14)
		bar.set(m.hp / m.maxHp, string.format("%d / %d", m.hp, m.maxHp))
		UI.new("TextLabel", { Text = if #m.relics > 0 then table.concat(m.relics, ", ") else "No relics yet", TextSize = 11, TextColor3 = UI.Colors.Muted, Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = card })
	end
end

function MapPanel.init(gui: ScreenGui)
	panel, body = UI.panel(gui, "The Path Ahead", UDim2.new(0.85, 0, 0.7, 0))
	Net.on("runMap", function(map)
		render(map)
		panel.Visible = true
	end)
	Net.on("nodeChosen", function()
		panel.Visible = false
	end)
	Net.on("runEnd", function()
		panel.Visible = false
	end)
end

return MapPanel
