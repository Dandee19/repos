--!strict
-- Class, lineage and subclass selection, with a stat preview.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Abilities = require(Shared.Data:WaitForChild("Abilities"))
local Classes = require(Shared.Data:WaitForChild("Classes"))
local Lineages = require(Shared.Data:WaitForChild("Lineages"))
local Relics = require(Shared.Data:WaitForChild("Relics"))
local Enemies = require(Shared.Data:WaitForChild("Enemies"))
local UnitFactory = require(Shared:WaitForChild("UnitFactory"))
local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)

local data = { Config = Config, Classes = Classes, Lineages = Lineages, Relics = Relics, Enemies = Enemies }

local CharacterPanel = {}
local panel: Frame
local left: ScrollingFrame
local right: ScrollingFrame
local profile: any = nil

local function section(parent: Instance, text: string, order: number)
	UI.new("TextLabel", { Text = text, Font = UI.TitleFont, TextSize = 22, TextColor3 = UI.Colors.Accent, Size = UDim2.new(1, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, Parent = parent })
end

local function choice(parent: Instance, title: string, subtitle: string, selected: boolean, order: number, onClick: () -> ())
	local b = UI.new("TextButton", { Text = "", Size = UDim2.new(1, -8, 0, 58), LayoutOrder = order, BackgroundColor3 = if selected then UI.Colors.AccentDim else UI.Colors.PanelLight, Parent = parent })
	UI.corner(b, 8)
	if selected then
		UI.stroke(b, UI.Colors.Accent, 2)
	end
	UI.new("TextLabel", { Text = title, TextSize = 18, Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(8, 5), TextXAlignment = Enum.TextXAlignment.Left, Parent = b })
	UI.new("TextLabel", { Text = subtitle, TextSize = 13, TextColor3 = UI.Colors.Muted, Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 27), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = b })
	b.Activated:Connect(onClick)
end

local function render()
	if not profile then
		return
	end
	UI.clear(left)
	UI.clear(right)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	section(left, "Class", nextOrder())
	for _, c in Classes.list do
		local prog = profile.classes[c.id]
		choice(left, string.format("%s  (Lv %d)", c.name, prog.level), c.role .. " - " .. c.description, profile.classId == c.id, nextOrder(), function()
			Net.send("selectClass", { classId = c.id })
		end)
	end
	section(left, "Lineage", nextOrder())
	for _, l in Lineages.list do
		choice(left, l.name, l.description, profile.lineageId == l.id, nextOrder(), function()
			Net.send("selectLineage", { lineageId = l.id })
		end)
	end

	-- Details of the selected class
	local class = Classes.byId[profile.classId]
	local prog = profile.classes[profile.classId]
	order = 0
	section(right, string.format("%s, level %d", class.name, prog.level), nextOrder())
	local xpBar = UI.bar(right, UI.Colors.Accent, 16)
	xpBar.frame.LayoutOrder = nextOrder()
	if prog.level >= Config.LevelCap then
		xpBar.set(1, "Max level")
	else
		local need = Config.xpToNext(prog.level)
		xpBar.set(prog.xp / need, string.format("XP %d / %d", prog.xp, need))
	end

	local stats = UnitFactory.playerStats(data, {
		id = "preview",
		name = "",
		classId = profile.classId,
		level = prog.level,
		subclassId = prog.subclass,
		lineageId = profile.lineageId,
		relicIds = {},
	})
	UI.new("TextLabel", {
		Text = string.format("HP %d   Attack %d   Magic %d   Defense %d   Speed %d   Mana %d", stats.hp, stats.atk, stats.mag, stats.def, stats.spd, stats.mana),
		TextSize = 14,
		Size = UDim2.new(1, 0, 0, 36),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = nextOrder(),
		Parent = right,
	})

	section(right, "Abilities", nextOrder())
	local abilityIds = table.clone(class.abilities)
	for _, sub in class.subclasses do
		if sub.id == prog.subclass then
			for _, a in sub.abilities do
				table.insert(abilityIds, a)
			end
		end
	end
	for _, id in abilityIds do
		local a = Abilities[id]
		UI.new("TextLabel", {
			Text = string.format("<b>%s</b>  <font color=\"#6e9be0\">%d mana</font>  %s", a.name, a.cost, a.description),
			RichText = true,
			TextSize = 14,
			Size = UDim2.new(1, 0, 0, 34),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = nextOrder(),
			Parent = right,
		})
	end

	section(right, "Subclass", nextOrder())
	if prog.level < Config.SubclassLevel then
		UI.new("TextLabel", { Text = string.format("Reach level %d with this class to choose a subclass.", Config.SubclassLevel), TextColor3 = UI.Colors.Muted, TextSize = 14, Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrder(), Parent = right })
	end
	for _, sub in class.subclasses do
		local newAbility = Abilities[sub.abilities[1]]
		choice(right, sub.name, sub.description .. " Learns " .. newAbility.name .. ".", prog.subclass == sub.id, nextOrder(), function()
			Net.send("selectSubclass", { subclassId = sub.id })
		end)
	end
end

function CharacterPanel.init(gui: ScreenGui)
	local body
	panel, body = UI.panel(gui, "Your Character", UDim2.new(0.8, 0, 0.8, 0), function()
		panel.Visible = false
	end)
	local function scroller(x: number, w: number): ScrollingFrame
		local s = UI.new("ScrollingFrame", {
			Size = UDim2.new(w, -8, 1, 0),
			Position = UDim2.fromScale(x, 0),
			BackgroundTransparency = 1,
			ScrollBarThickness = 6,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Parent = body,
		})
		UI.list(s, 6)
		return s
	end
	left = scroller(0, 0.45)
	right = scroller(0.47, 0.53)

	Net.on("profile", function(p)
		profile = p
		render()
	end)
end

function CharacterPanel.open()
	panel.Visible = true
	render()
end

function CharacterPanel.close()
	panel.Visible = false
end

function CharacterPanel.getProfile(): any
	return profile
end

return CharacterPanel
