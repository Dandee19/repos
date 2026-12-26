--!strict
-- Battle screen: turn order, unit cards, the action bar, targeting, the guard
-- minigame and floating combat numbers over the 3D figures.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)

local BattlePanel = {}

local me = Players.LocalPlayer
local myUnitId = "p" .. me.UserId

local root: Frame
local orderBar: Frame
local enemyRow: Frame
local partyRow: Frame
local actionBar: Frame
local infoLabel: TextLabel
local banner: TextLabel
local timerLabel: TextLabel
local guardFrame: Frame
local guardRing: Frame
local guardButton: TextButton

local state: any = nil
local unitsById: { [string]: any } = {}
local cards: { [string]: TextButton } = {}
local targeting: { abilityId: string, targets: { string } }? = nil
local turnEndsAt = 0

local guardActive: { startedAt: number, cue: number, sent: boolean }? = nil
local battleNumber = 0

local STATUS_LABEL = {
	burn = "Burn",
	bleed = "Bleed",
	stun = "Stun",
	weaken = "Weak",
	empower = "Empower",
	regen = "Regen",
	taunt = "Taunt",
}

-- Finds the 3D figure for a unit: a player's character or an enemy model.
local function findPart(unitId: string): BasePart?
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c and c:GetAttribute("UnitId") == unitId then
			return c:FindFirstChild("HumanoidRootPart") :: BasePart?
		end
	end
	local world = workspace:FindFirstChild(Config.Title)
	local arenas = world and world:FindFirstChild("Arenas")
	if arenas then
		for _, d in arenas:GetDescendants() do
			if d:IsA("Model") and d:GetAttribute("UnitId") == unitId then
				return d.PrimaryPart
			end
		end
	end
	return nil
end

local function floatText(unitId: string, text: string, color: Color3)
	local part = findPart(unitId)
	if not part then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(160, 40)
	gui.StudsOffset = Vector3.new(math.random(-10, 10) / 10, 3, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = part
	local label = UI.new("TextLabel", { Text = text, TextColor3 = color, Font = Enum.Font.GothamBlack, TextSize = 26, TextStrokeTransparency = 0.3, Size = UDim2.fromScale(1, 1), Parent = gui })
	gui.Parent = me:WaitForChild("PlayerGui")
	UI.tween(gui, 1.1, { StudsOffset = gui.StudsOffset + Vector3.new(0, 3, 0) })
	UI.tween(label, 1.1, { TextTransparency = 1, TextStrokeTransparency = 1 })
	Debris:AddItem(gui, 1.2)
end

local function setInfo(text: string)
	infoLabel.Text = text
end

local function showBanner(text: string, seconds: number)
	banner.Text = text
	banner.TextTransparency = 0
	banner.Visible = true
	task.delay(seconds, function()
		if banner.Text == text then
			UI.tween(banner, 0.4, { TextTransparency = 1 })
		end
	end)
end

local function hideActions()
	UI.clear(actionBar)
	actionBar.Visible = false
	timerLabel.Visible = false
	targeting = nil
end

local function makeCard(u: any, parent: Instance)
	local isEnemy = u.side == "enemy"
	local card = UI.new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromOffset(if isEnemy then 170 else 190, 84),
		BackgroundColor3 = if isEnemy then UI.Colors.Enemy else UI.Colors.PanelLight,
		BackgroundTransparency = if u.alive then 0.05 else 0.7,
		Parent = parent,
	})
	UI.corner(card, 8)
	local stroke = UI.stroke(card, if u.id == myUnitId then UI.Colors.Accent else Color3.fromRGB(0, 0, 0), if u.id == myUnitId then 2 else 1)
	stroke.Name = "Stroke"
	UI.padding(card, 6)
	UI.list(card, 3)

	UI.new("TextLabel", { Text = u.name .. (if u.alive then "" else " (down)"), TextSize = 14, Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = card })
	local hp = UI.bar(card, UI.Colors.Hp, 14)
	local hpText = string.format("%d / %d", u.hp, u.maxHp)
	if u.shield > 0 then
		hpText ..= string.format("  +%d", u.shield)
	end
	hp.set(u.hp / u.maxHp, hpText)
	if not isEnemy then
		local mana = UI.bar(card, UI.Colors.Mana, 10)
		mana.set(u.mana / math.max(1, u.maxMana), string.format("%d / %d", u.mana, u.maxMana))
	end
	local chips = {}
	for id, turns in u.statuses do
		table.insert(chips, string.format("%s %d", STATUS_LABEL[id] or id, turns))
	end
	table.sort(chips)
	UI.new("TextLabel", { Text = table.concat(chips, "  "), TextSize = 11, TextColor3 = UI.Colors.Muted, Size = UDim2.new(1, 0, 0, 14), TextXAlignment = Enum.TextXAlignment.Left, Parent = card })

	card.Activated:Connect(function()
		local t = targeting
		if t and table.find(t.targets, u.id) then
			Net.send("battleAction", { abilityId = t.abilityId, targetId = u.id })
			hideActions()
			setInfo("")
		end
	end)
	cards[u.id] = card
end

local function render()
	if not state then
		return
	end
	unitsById = {}
	for _, u in state.units do
		unitsById[u.id] = u
	end
	UI.clear(enemyRow)
	UI.clear(partyRow)
	cards = {}
	for _, u in state.units do
		makeCard(u, if u.side == "enemy" then enemyRow else partyRow)
	end

	UI.clear(orderBar)
	for i, id in state.order do
		local u = unitsById[id]
		if u and i <= 10 then
			local chip = UI.new("TextLabel", {
				Text = u.name,
				TextSize = 12,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Size = UDim2.fromOffset(92, 26),
				BackgroundTransparency = 0,
				BackgroundColor3 = if u.side == "enemy" then UI.Colors.Enemy else UI.Colors.PanelLight,
				LayoutOrder = i,
				Parent = orderBar,
			})
			UI.corner(chip, 6)
			if id == state.current then
				UI.stroke(chip, UI.Colors.Accent, 2)
			end
		end
	end

	-- Keep target highlights after a re-render
	local t = targeting
	if t then
		for _, id in t.targets do
			local card = cards[id]
			if card then
				(card:FindFirstChild("Stroke") :: UIStroke).Color = UI.Colors.Good;
				(card:FindFirstChild("Stroke") :: UIStroke).Thickness = 3
			end
		end
	end
end

local function startTargeting(abilityId: string, targets: { string })
	targeting = { abilityId = abilityId, targets = targets }
	setInfo("Choose a target.")
	render()
end

local function showTurn(info: any)
	UI.clear(actionBar)
	actionBar.Visible = true
	turnEndsAt = os.clock() + info.timeout
	timerLabel.Visible = true
	showBanner("Your turn", 1.2)
	for i, a in info.abilities do
		local b = UI.new("TextButton", {
			Text = string.format("%s\n%d mana", a.name, a.cost),
			TextSize = 14,
			Size = UDim2.fromOffset(130, 56),
			LayoutOrder = i,
			BackgroundColor3 = if a.usable then UI.Colors.AccentDim else UI.Colors.PanelLight,
			TextTransparency = if a.usable then 0 else 0.5,
			AutoButtonColor = a.usable,
			Parent = actionBar,
		})
		UI.corner(b, 8)
		b.MouseEnter:Connect(function()
			if not targeting then
				setInfo(a.name .. ": " .. a.description)
			end
		end)
		b.Activated:Connect(function()
			if not a.usable then
				setInfo("Not enough mana.")
				return
			end
			if (a.target == "enemy" or a.target == "ally") and #a.targets > 1 then
				startTargeting(a.id, a.targets)
			else
				Net.send("battleAction", { abilityId = a.id, targetId = a.targets[1] })
				hideActions()
				setInfo("")
			end
		end)
	end
end

local function describe(e: any): ()
	local u = unitsById[e.target or e.actor or e.unit or ""]
	local name = if u then u.name else ""
	if e.kind == "ability" then
		setInfo(name .. " uses " .. e.name .. ".")
	elseif e.kind == "damage" then
		if e.amount > 0 then
			floatText(e.target, tostring(e.amount), if e.source == "burn" then Color3.fromRGB(255, 140, 60) elseif e.source == "bleed" then Color3.fromRGB(220, 60, 60) else UI.Colors.Text)
		end
		if e.absorbed > 0 then
			floatText(e.target, "-" .. e.absorbed .. " shield", UI.Colors.Shield)
		end
	elseif e.kind == "heal" then
		floatText(e.target, "+" .. e.amount, UI.Colors.Good)
	elseif e.kind == "shield" then
		floatText(e.target, "+" .. e.amount .. " shield", UI.Colors.Shield)
	elseif e.kind == "status" then
		floatText(e.target, STATUS_LABEL[e.status] or e.status, UI.Colors.Accent)
	elseif e.kind == "immune" then
		floatText(e.target, "Immune", UI.Colors.Muted)
	elseif e.kind == "crit" then
		floatText(e.target, "Critical!", Color3.fromRGB(255, 220, 90))
	elseif e.kind == "guard" then
		floatText(e.target, if e.reduction >= Config.GuardPerfectReduction then "Perfect guard" else "Guarded", UI.Colors.Shield)
	elseif e.kind == "stunned" then
		setInfo(name .. " is stunned.")
	elseif e.kind == "death" then
		setInfo(name .. " falls.")
	elseif e.kind == "round" then
		showBanner("Round " .. e.round, 1)
	end
end

-- Guard minigame: a ring shrinks onto the target ring; press when they meet.
local function pressGuard()
	local g = guardActive
	if not g or g.sent then
		return
	end
	g.sent = true
	Net.send("guard", { offset = os.clock() - (g.startedAt + g.cue) })
	guardButton.Text = "..."
end

local function startGuard(cue: number, good: number)
	guardActive = { startedAt = os.clock(), cue = cue, sent = false }
	local mine = guardActive
	guardFrame.Visible = true
	guardButton.Text = "GUARD (Space)"
	guardRing.Size = UDim2.fromScale(2.2, 2.2)
	game:GetService("TweenService"):Create(guardRing, TweenInfo.new(cue, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) }):Play()
	task.delay(cue + good + 0.3, function()
		if guardActive == mine then
			guardActive = nil
			guardFrame.Visible = false
		end
	end)
end

function BattlePanel.init(gui: ScreenGui)
	root = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })

	orderBar = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 10), BackgroundTransparency = 1, Parent = root })
	local ol = UI.list(orderBar, 4, true)
	ol.HorizontalAlignment = Enum.HorizontalAlignment.Center

	enemyRow = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 90), Position = UDim2.fromOffset(0, 50), BackgroundTransparency = 1, Parent = root })
	local el = UI.list(enemyRow, 8, true)
	el.HorizontalAlignment = Enum.HorizontalAlignment.Center

	partyRow = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 90), Position = UDim2.new(0, 0, 1, -190), BackgroundTransparency = 1, Parent = root })
	local pl = UI.list(partyRow, 8, true)
	pl.HorizontalAlignment = Enum.HorizontalAlignment.Center

	actionBar = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 60), Position = UDim2.new(0, 0, 1, -94), BackgroundTransparency = 1, Visible = false, Parent = root })
	local al = UI.list(actionBar, 8, true)
	al.HorizontalAlignment = Enum.HorizontalAlignment.Center

	infoLabel = UI.new("TextLabel", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.new(0, 0, 1, -28), TextStrokeTransparency = 0.5, Text = "", Parent = root })
	timerLabel = UI.new("TextLabel", { Size = UDim2.fromOffset(120, 24), Position = UDim2.new(1, -130, 1, -94), TextColor3 = UI.Colors.Muted, Visible = false, Text = "", Parent = root })
	banner = UI.new("TextLabel", { Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromScale(0, 0.3), Font = UI.TitleFont, TextSize = 48, TextColor3 = UI.Colors.Accent, TextStrokeTransparency = 0.4, Text = "", Parent = root })

	guardFrame = UI.new("Frame", { Size = UDim2.fromOffset(140, 140), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), BackgroundTransparency = 1, Visible = false, Parent = root })
	local target = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = guardFrame })
	UI.corner(target, 999)
	UI.stroke(target, UI.Colors.Accent, 4)
	guardRing = UI.new("Frame", { Size = UDim2.fromScale(2.2, 2.2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Parent = guardFrame })
	UI.corner(guardRing, 999)
	UI.stroke(guardRing, UI.Colors.Text, 3)
	guardButton = UI.new("TextButton", { Size = UDim2.fromOffset(150, 40), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 50), Text = "GUARD (Space)", BackgroundColor3 = UI.Colors.AccentDim, Parent = guardFrame })
	UI.corner(guardButton, 8)
	guardButton.Activated:Connect(pressGuard)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			pressGuard()
		end
	end)

	task.spawn(function()
		while true do
			if timerLabel.Visible then
				timerLabel.Text = string.format("%ds left", math.max(0, math.ceil(turnEndsAt - os.clock())))
			end
			task.wait(0.25)
		end
	end)

	Net.on("battleStart", function(payload)
		battleNumber += 1
		state = payload.state
		root.Visible = true
		hideActions()
		render()
		showBanner(if payload.kind == "boss" then "The Stag Matron" elseif payload.kind == "elite" then "Elite Battle" else "Battle", 1.5)
	end)
	Net.on("battleEvents", function(payload)
		state = payload.state
		for _, e in payload.events do
			describe(e)
		end
		render()
	end)
	Net.on("yourTurn", showTurn)
	Net.on("turnOver", hideActions)
	Net.on("enemyWindup", function(payload)
		local actor = unitsById[payload.actor]
		setInfo((if actor then actor.name else "An enemy") .. " readies " .. payload.name .. "!")
	end)
	Net.on("guardPrompt", function(payload)
		startGuard(payload.cue, payload.good)
	end)
	Net.on("guardResult", function(text)
		guardButton.Text = text
	end)
	Net.on("battleEnd", function(payload)
		hideActions()
		showBanner(if payload.result == "party" then "Victory" else "Defeat", 2)
		local ended = battleNumber
		task.wait(2)
		if battleNumber == ended then
			root.Visible = false
		end
	end)
	Net.on("runEnd", function()
		root.Visible = false
	end)
end

return BattlePanel
