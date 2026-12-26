--!strict
-- Small helpers for building the HUD in code.
local TweenService = game:GetService("TweenService")

local UI = {}

UI.Colors = {
	Backdrop = Color3.fromRGB(10, 10, 14),
	Panel = Color3.fromRGB(24, 22, 28),
	PanelLight = Color3.fromRGB(38, 34, 42),
	Accent = Color3.fromRGB(232, 164, 84),
	AccentDim = Color3.fromRGB(120, 85, 50),
	Text = Color3.fromRGB(236, 228, 214),
	Muted = Color3.fromRGB(150, 140, 130),
	Hp = Color3.fromRGB(170, 52, 52),
	Mana = Color3.fromRGB(70, 110, 200),
	Shield = Color3.fromRGB(170, 190, 210),
	Good = Color3.fromRGB(110, 190, 110),
	Enemy = Color3.fromRGB(60, 30, 36),
}
UI.Font = Enum.Font.GothamMedium
UI.TitleFont = Enum.Font.Garamond

function UI.new(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className) :: any
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then
		inst.Font = UI.Font
		inst.TextColor3 = UI.Colors.Text
		inst.TextSize = 16
		inst.TextWrapped = true
		inst.BackgroundTransparency = 1
	end
	if inst:IsA("TextButton") then
		inst.AutoButtonColor = true
		inst.BackgroundTransparency = 0
		inst.BackgroundColor3 = UI.Colors.PanelLight
	end
	local parent = nil
	for k, v in props or {} do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	inst.Parent = parent
	return inst
end

function UI.corner(inst: Instance, radius: number?)
	UI.new("UICorner", { CornerRadius = UDim.new(0, radius or 8), Parent = inst })
end

function UI.stroke(inst: Instance, color: Color3?, thickness: number?): UIStroke
	return UI.new("UIStroke", { Color = color or UI.Colors.AccentDim, Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = inst })
end

function UI.padding(inst: Instance, px: number)
	UI.new("UIPadding", {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
		Parent = inst,
	})
end

function UI.list(inst: Instance, gap: number?, horizontal: boolean?): UIListLayout
	return UI.new("UIListLayout", {
		Padding = UDim.new(0, gap or 6),
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = inst,
	})
end

-- A centered modal panel with a title and a close button. Returns (panel, body).
function UI.panel(parent: Instance, title: string, size: UDim2, onClose: (() -> ())?): (Frame, Frame)
	local panel = UI.new("Frame", {
		Size = size,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = UI.Colors.Panel,
		Visible = false,
		Parent = parent,
	})
	UI.corner(panel, 12)
	UI.stroke(panel, UI.Colors.AccentDim, 2)
	UI.new("TextLabel", {
		Text = title,
		Font = UI.TitleFont,
		TextSize = 30,
		TextColor3 = UI.Colors.Accent,
		Size = UDim2.new(1, -60, 0, 44),
		Position = UDim2.fromOffset(18, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = panel,
	})
	if onClose then
		local close = UI.new("TextButton", { Text = "X", Size = UDim2.fromOffset(34, 34), Position = UDim2.new(1, -44, 0, 10), Parent = panel })
		UI.corner(close, 6)
		close.Activated:Connect(onClose)
	end
	local body = UI.new("Frame", {
		Size = UDim2.new(1, -36, 1, -66),
		Position = UDim2.fromOffset(18, 54),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	return panel, body
end

-- Removes children except layout helpers.
function UI.clear(inst: Instance)
	for _, child in inst:GetChildren() do
		if not (child:IsA("UIListLayout") or child:IsA("UIGridLayout") or child:IsA("UIPadding") or child:IsA("UICorner") or child:IsA("UIStroke")) then
			child:Destroy()
		end
	end
end

export type Bar = { frame: Frame, set: (ratio: number, text: string?) -> () }

function UI.bar(parent: Instance, color: Color3, height: number?): Bar
	local back = UI.new("Frame", { Size = UDim2.new(1, 0, 0, height or 14), BackgroundColor3 = Color3.fromRGB(20, 18, 22), Parent = parent })
	UI.corner(back, 4)
	local fill = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, Parent = back })
	UI.corner(fill, 4)
	local label = UI.new("TextLabel", { Size = UDim2.fromScale(1, 1), TextSize = 12, ZIndex = 3, Text = "", Parent = back })
	return {
		frame = back,
		set = function(ratio: number, text: string?)
			TweenService:Create(fill, TweenInfo.new(0.25), { Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1) }):Play()
			label.Text = text or ""
		end,
	}
end

function UI.tween(inst: Instance, seconds: number, goal: { [string]: any })
	TweenService:Create(inst, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

return UI
