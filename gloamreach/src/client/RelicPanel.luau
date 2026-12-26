--!strict
-- Pick one of several relics after an elite, some fights, or at a shrine.
local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)

local RelicPanel = {}
local panel: Frame
local body: Frame

function RelicPanel.init(gui: ScreenGui)
	panel, body = UI.panel(gui, "Choose a Relic", UDim2.fromOffset(640, 300))
	panel.ZIndex = 5
	local layout = UI.list(body, 12, true)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center

	Net.on("relicChoice", function(payload)
		UI.clear(body)
		for _, relic in payload.choices do
			local card = UI.new("TextButton", { Text = "", Size = UDim2.new(1 / #payload.choices, -12, 1, -10), BackgroundColor3 = UI.Colors.PanelLight, Parent = body })
			UI.corner(card, 10)
			UI.stroke(card, UI.Colors.AccentDim, 2)
			UI.new("TextLabel", { Text = relic.name, Font = UI.TitleFont, TextSize = 24, TextColor3 = UI.Colors.Accent, Size = UDim2.new(1, -16, 0, 50), Position = UDim2.fromOffset(8, 12), Parent = card })
			UI.new("TextLabel", { Text = relic.description, TextSize = 15, Size = UDim2.new(1, -16, 1, -80), Position = UDim2.fromOffset(8, 70), TextYAlignment = Enum.TextYAlignment.Top, Parent = card })
			card.Activated:Connect(function()
				Net.send("pickRelic", { relicId = relic.id })
				panel.Visible = false
			end)
		end
		panel.Visible = true
	end)
	Net.on("runEnd", function()
		panel.Visible = false
	end)
end

return RelicPanel
