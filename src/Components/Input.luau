--!strict
--[[
	luxyX - Components/Input.luau
	v3.0 Unified #111111 recessed row with crisp #0A0A0A text field, #FFFFFF focus ring,
	smooth hover feedback, and responsive vertical stacking on narrow screens.
]]

local ROOT = script.Parent.Parent
local Signal = require(ROOT.Core.Signal)
local Utility = require(ROOT.Core.Utility)
local Theme = require(ROOT.Core.Theme)

export type InputOptions = {
	Title: string,
	Placeholder: string?,
	Default: string?,
	Numeric: boolean?,
	ClearTextOnFocus: boolean?,
	Tooltip: string?,
	Flag: string?,
	Callback: ((value: string, enterPressed: boolean) -> ())?,
}

local Input = {}
Input.__index = Input

function Input.new(parent: Instance, options: InputOptions, ctx: any, layoutOrder: number)
	local M = Theme.Metrics
	local opts = options or {}

	local card = Utility.Create("Frame", {
		Name = "Input_" .. (opts.Title or "Input"),
		Size = UDim2.new(1, 0, 0, M.RowHeight),
		LayoutOrder = layoutOrder,
		ThemeBind = {
			BackgroundColor3 = "InsetBackground",
		},
		Parent = parent,
	})
	Utility.Corner(card, M.RadiusControl)
	local cardStroke = Utility.Stroke(card, "InsetBorder", 1)
	Utility.Padding(card, 0, M.SpaceMD, 0, M.SpaceMD)

	-- Left label + optional (?) badge
	local leftGroup = Utility.Create("Frame", {
		Name = "Left",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(0.44, -4, 1, 0),
		BackgroundTransparency = 1,
		Parent = card,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
		Parent = leftGroup,
	})

	local titleLabel = Utility.Create("TextLabel", {
		Name = "Title",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = opts.Title or "Input",
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.Medium,
		LayoutOrder = 1,
		ThemeBind = {
			TextColor3 = "TextPrimary",
		},
		Parent = leftGroup,
	})

	local titleConstraint = Utility.Create("UISizeConstraint", {
		MaxSize = Vector2.new(160, 24),
		Parent = titleLabel,
	})

	local hasTip = opts.Tooltip ~= nil and opts.Tooltip ~= ""
	if hasTip then
		ctx.Tooltip:AttachHelpBadge(leftGroup, opts.Tooltip :: string, 2)
	end

	-- Right inner #0A0A0A TextBox with crisp white focus ring (non-overlapping 52% width)
	local boxFrame = Utility.Create("Frame", {
		Name = "InputBox",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(0.52, 0, 0, 28),
		ClipsDescendants = true,
		ThemeBind = {
			BackgroundColor3 = "InputBackground",
		},
		Parent = card,
	})
	Utility.Corner(boxFrame, M.RadiusSmall)
	local boxStroke = Utility.Stroke(boxFrame, "InputBorder", 1)
	Utility.Padding(boxFrame, 0, 10, 0, 10)

	local textBox = Utility.Create("TextBox", {
		Name = "TextBox",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = opts.Default or "",
		PlaceholderText = opts.Placeholder or "Enter text...",
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = opts.ClearTextOnFocus == true,
		FontFace = Theme.Fonts.Regular,
		ThemeBind = {
			TextColor3 = "TextPrimary",
			PlaceholderColor3 = "TextMuted",
		},
		Parent = boxFrame,
	})

	local stacked: boolean? = nil
	local function updateLayout()
		local w = card.AbsoluteSize.X
		if w <= 0 then
			return
		end
		local shouldStack = w < 290
		if stacked ~= shouldStack then
			stacked = shouldStack
			if shouldStack then
				card.Size = UDim2.new(1, 0, 0, 68)
				leftGroup.Position = UDim2.fromOffset(0, 6)
				leftGroup.Size = UDim2.new(1, 0, 0, 20)
				boxFrame.AnchorPoint = Vector2.new(0, 1)
				boxFrame.Position = UDim2.new(0, 0, 1, -8)
				boxFrame.Size = UDim2.new(1, 0, 0, 28)
			else
				card.Size = UDim2.new(1, 0, 0, M.RowHeight)
				leftGroup.Position = UDim2.fromOffset(0, 0)
				leftGroup.Size = UDim2.new(0.44, -4, 1, 0)
				boxFrame.AnchorPoint = Vector2.new(1, 0.5)
				boxFrame.Position = UDim2.new(1, 0, 0.5, 0)
				boxFrame.Size = UDim2.new(0.52, 0, 0, 28)
			end
		end
		local avail = leftGroup.AbsoluteSize.X - (if hasTip then 24 else 4)
		if avail > 32 then
			titleConstraint.MaxSize = Vector2.new(avail, 24)
		end
	end
	ctx.Maid:GiveTask(card:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateLayout))
	task.defer(updateLayout)

	local focused = false
	ctx.Maid:GiveTask(card.MouseEnter:Connect(function()
		Utility.Tween(card, { BackgroundColor3 = Theme.Current.InsetHover }, Utility.TweenFast)
		if not focused then
			Utility.Tween(cardStroke, { Color = Theme.Current.CardBorderHover }, Utility.TweenFast)
		end
	end))
	ctx.Maid:GiveTask(card.MouseLeave:Connect(function()
		Utility.Tween(card, { BackgroundColor3 = Theme.Current.InsetBackground }, Utility.TweenFast)
		if not focused then
			Utility.Tween(cardStroke, { Color = Theme.Current.InsetBorder }, Utility.TweenFast)
		end
	end))

	local self = setmetatable({
		Type = "Input",
		Value = opts.Default or "",
		Changed = Signal.new(),
		_card = card,
		_titleLabel = titleLabel,
		_textBox = textBox,
		_numeric = opts.Numeric == true,
		_callback = opts.Callback,
	}, Input)

	ctx.Maid:GiveTask(textBox.Focused:Connect(function()
		focused = true
		Utility.Tween(boxStroke, { Color = Theme.Current.InputFocusBorder }, Utility.TweenFast)
		Utility.Tween(cardStroke, { Color = Theme.Current.CardBorderHover }, Utility.TweenFast)
	end))

	ctx.Maid:GiveTask(textBox.FocusLost:Connect(function(enterPressed: boolean)
		focused = false
		Utility.Tween(boxStroke, { Color = Theme.Current.InputBorder }, Utility.TweenFast)
		Utility.Tween(cardStroke, { Color = Theme.Current.InsetBorder }, Utility.TweenFast)
		local val = textBox.Text
		if self._numeric then
			val = val:gsub("[^%d%.%-]", "")
			textBox.Text = val
		end
		self.Value = val
		self.Changed:Fire(val, enterPressed)
		Utility.SafeCall(self._callback, val, enterPressed)
	end))

	ctx.Maid:GiveTask(textBox:GetPropertyChangedSignal("Text"):Connect(function()
		self.Value = textBox.Text
	end))

	ctx.Maid:GiveTask(self.Changed)
	ctx.RegisterFlag(opts.Flag, self)

	return self
end

function Input:SetValue(value: string, silent: boolean?)
	local str = tostring(value or "")
	self.Value = str
	self._textBox.Text = str
	if not silent then
		self.Changed:Fire(str, false)
		Utility.SafeCall(self._callback, str, false)
	end
end

function Input:GetValue(): string
	return self.Value
end

function Input:Clear()
	self:SetValue("", true)
end

return Input
