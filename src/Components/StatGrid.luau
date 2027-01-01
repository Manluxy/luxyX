--!strict
--[[
	luxyX - Components/StatGrid.luau
	v3.0 Responsive #111111 recessed KPI metric grid inside #171717 sections.
	Automatically reflows columns on tablet/mobile widths so tiles never squish.
]]

local ROOT = script.Parent.Parent
local Utility = require(ROOT.Core.Utility)
local Theme = require(ROOT.Core.Theme)

export type StatCardSpec = {
	Id: string?,
	Title: string,
	Value: string?,
	ValueColor: Color3?,
	Tooltip: string?,
}

export type StatGridOptions = {
	Columns: number?,
	CardHeight: number?,
	Gap: number?,
	Cards: { StatCardSpec }?,
}

local StatGrid = {}
StatGrid.__index = StatGrid

function StatGrid.new(parent: Instance, options: StatGridOptions, ctx: any, layoutOrder: number)
	local opts = options or {}
	local cardsSpec = opts.Cards or {}
	local baseColumns = opts.Columns or math.clamp(#cardsSpec, 1, 4)
	local cardHeight = opts.CardHeight or 76
	local gap = opts.Gap or 8

	local container = Utility.Create("Frame", {
		Name = "StatGrid",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = layoutOrder,
		Parent = parent,
	})

	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
		Parent = container,
	})

	local self = setmetatable({
		_container = container,
		_baseColumns = baseColumns,
		_columns = baseColumns,
		_cardHeight = cardHeight,
		_gap = gap,
		_ctx = ctx,
		_cards = {} :: {
			[string]: {
				frame: Frame,
				titleLabel: TextLabel,
				valueLabel: TextLabel,
				dot: Frame,
				customColor: Color3?,
			},
		},
		_cardOrder = {} :: { string },
		_rows = {} :: { Frame },
	}, StatGrid)

	for _, spec in ipairs(cardsSpec) do
		self:AddCard(spec)
	end

	-- Responsive column reflow (e.g. 4-col desktop -> 2x2 on narrow mobile screens)
	local function updateResponsiveGrid()
		local w = container.AbsoluteSize.X
		if w <= 0 then
			return
		end
		local targetCols = self._baseColumns
		if w < 260 then
			targetCols = 1
		elseif w < 480 and targetCols > 2 then
			targetCols = 2
		end
		if targetCols ~= self._columns then
			self._columns = targetCols
			self:_reflowCards()
		end
	end
	ctx.Maid:GiveTask(container:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateResponsiveGrid))
	task.defer(updateResponsiveGrid)

	return self
end

function StatGrid:_ensureRow(rowIndex: number): Frame
	local existing = self._rows[rowIndex]
	if existing then
		return existing
	end

	local row = Utility.Create("Frame", {
		Name = "Row_" .. tostring(rowIndex),
		Size = UDim2.new(1, 0, 0, self._cardHeight),
		BackgroundTransparency = 1,
		LayoutOrder = rowIndex,
		Parent = self._container,
	})

	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, self._gap),
		Parent = row,
	})

	self._rows[rowIndex] = row
	return row
end

function StatGrid:_reflowCards()
	local cols = math.max(1, self._columns)
	local scaleW = 1 / cols
	local offsetW = -math.ceil((self._gap * (cols - 1)) / cols)
	local neededRows = math.max(1, math.ceil(#self._cardOrder / cols))

	for idx, id in ipairs(self._cardOrder) do
		local entry = self._cards[id]
		if entry then
			local rowIndex = math.ceil(idx / cols)
			local row = self:_ensureRow(rowIndex)
			entry.frame.Size = UDim2.new(scaleW, offsetW, 1, 0)
			entry.frame.LayoutOrder = ((idx - 1) % cols) + 1
			entry.frame.Parent = row
		end
	end

	for rIdx, row in pairs(self._rows) do
		row.Visible = rIdx <= neededRows
	end
end

function StatGrid:AddCard(spec: StatCardSpec)
	local M = Theme.Metrics
	local index = #self._cardOrder + 1
	local id = spec.Id or spec.Title or ("Card_" .. tostring(index))
	local rowIndex = math.ceil(index / self._columns)
	local row = self:_ensureRow(rowIndex)

	local scaleW = 1 / self._columns
	local offsetW = -math.ceil((self._gap * (self._columns - 1)) / self._columns)

	local card = Utility.Create("Frame", {
		Name = "StatCard_" .. id,
		Size = UDim2.new(scaleW, offsetW, 1, 0),
		LayoutOrder = ((index - 1) % self._columns) + 1,
		ThemeBind = {
			BackgroundColor3 = "InsetBackground",
		},
		Parent = row,
	})
	Utility.Corner(card, M.RadiusControl)
	local stroke = Utility.Stroke(card, "InsetBorder", 1)
	Utility.Padding(card, 11, 12, 11, 12)

	pcall(function()
		local flex = Instance.new("UIFlexItem")
		flex.FlexMode = Enum.UIFlexMode.Fill
		flex.Parent = card
	end)

	local titleLabel = Utility.Create("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, -14, 0, 14),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		Text = string.upper(spec.Title or id),
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.Bold,
		ThemeBind = {
			TextColor3 = "TextMuted",
		},
		Parent = card,
	})

	-- Subtle status indicator dot in top-right when colored
	local dot = Utility.Create("Frame", {
		Name = "Dot",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 3),
		Size = UDim2.fromOffset(6, 6),
		BackgroundColor3 = spec.ValueColor or Theme.Current.CardBorder,
		Visible = spec.ValueColor ~= nil,
		Parent = card,
	})
	Utility.Pill(dot)

	local valueLabel = Utility.Create("TextLabel", {
		Name = "Value",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 1,
		Text = if spec.Value ~= nil then tostring(spec.Value) else "-",
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.ExtraBold,
		TextColor3 = spec.ValueColor or Theme.Current.TextPrimary,
		Parent = card,
	})

	local entry = {
		frame = card,
		titleLabel = titleLabel,
		valueLabel = valueLabel,
		dot = dot,
		customColor = spec.ValueColor,
	}

	self._ctx.Maid:GiveTask(card.MouseEnter:Connect(function()
		Utility.Tween(card, { BackgroundColor3 = Theme.Current.InsetHover }, Utility.TweenFast)
		Utility.Tween(stroke, { Color = Theme.Current.CardBorderHover }, Utility.TweenFast)
	end))

	self._ctx.Maid:GiveTask(card.MouseLeave:Connect(function()
		Utility.Tween(card, { BackgroundColor3 = Theme.Current.InsetBackground }, Utility.TweenFast)
		Utility.Tween(stroke, { Color = Theme.Current.InsetBorder }, Utility.TweenFast)
	end))

	self._ctx.Maid:GiveTask(Theme.Changed:Connect(function(palette)
		if entry.customColor == nil then
			valueLabel.TextColor3 = palette.TextPrimary
		end
	end))

	if spec.Tooltip and spec.Tooltip ~= "" then
		self._ctx.Tooltip:Attach(card, spec.Tooltip)
	end

	self._cards[id] = entry
	table.insert(self._cardOrder, id)

	return entry
end

function StatGrid:SetValue(id: string, value: any)
	local card = self._cards[id]
	if card then
		card.valueLabel.Text = tostring(value)
	end
end

function StatGrid:GetValue(id: string): string?
	local card = self._cards[id]
	return if card then card.valueLabel.Text else nil
end

function StatGrid:SetTitle(id: string, title: string)
	local card = self._cards[id]
	if card then
		card.titleLabel.Text = string.upper(title)
	end
end

function StatGrid:SetColor(id: string, color: Color3?)
	local card = self._cards[id]
	if card then
		card.customColor = color
		card.valueLabel.TextColor3 = color or Theme.Current.TextPrimary
		card.dot.Visible = color ~= nil
		if color then
			card.dot.BackgroundColor3 = color
		end
	end
end

return StatGrid
