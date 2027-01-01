--!strict
--[[
	luxyX - Layout/Tab.luau
	v3.0 Sidebar navigation item + structured responsive Bento workspace canvas.
	Aligned strictly to the 4px/8px grid system with crisp active indicator rail,
	compact page header, responsive 2-column to 1-column grid reflow, and search.
]]

local ROOT = script.Parent.Parent
local Utility = require(ROOT.Core.Utility)
local Theme = require(ROOT.Core.Theme)
local Icons = require(ROOT.Core.Icons)
local Section = require(ROOT.Layout.Section)
local Overview = require(ROOT.Components.Overview)

export type TabOptions = {
	Title: string,
	Description: string?,
	Icon: (string | number)?,
	Category: string?,
	Badge: string?,
	MaxWidth: number?,
	HideHeader: boolean?,
}

local Tab = {}
Tab.__index = Tab

function Tab.new(
	navListParent: Instance,
	contentParent: Instance,
	options: TabOptions,
	ctx: any,
	order: number,
	onSelect: (tabObj: any) -> ()
)
	local M = Theme.Metrics
	local title = options.Title or ("Tab " .. tostring(order))

	-- Sidebar Navigation Item (34px touch-friendly height, 8px radius)
	local button = Utility.Create("TextButton", {
		Name = "Tab_" .. title,
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 1,
		Text = "",
		ClipsDescendants = true,
		LayoutOrder = order,
		ThemeBind = {
			BackgroundColor3 = "TabActiveBackground",
		},
		Parent = navListParent,
	})
	Utility.Corner(button, M.RadiusControl)
	local buttonStroke = Utility.Stroke(button, "TabActiveBorder", 1, 1)

	-- Crisp vertical accent rail indicator on the left edge when active
	local activePill = Utility.Create("Frame", {
		Name = "ActiveIndicator",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 4, 0.5, 0),
		Size = UDim2.fromOffset(3, 0),
		BackgroundTransparency = 1,
		ThemeBind = {
			BackgroundColor3 = "Accent",
		},
		Parent = button,
	})
	Utility.Pill(activePill)

	local btnContent = Utility.Create("Frame", {
		Name = "Content",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = button,
	})
	local contentPadding = Utility.Padding(btnContent, 0, 10, 0, 12)

	local contentLayout = Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
		Parent = btnContent,
	})

	local tabIcon: Icons.IconHandle? = nil
	if options.Icon then
		tabIcon = Icons.Create(options.Icon, 15, Theme.Current.TextSecondary, btnContent)
		tabIcon.Container.LayoutOrder = 1
	end

	local hasBadge = options.Badge ~= nil and options.Badge ~= ""
	local labelRightReserve = (if options.Icon then 26 else 0) + (if hasBadge then 36 else 0)

	local buttonLabel = Utility.Create("TextLabel", {
		Name = "Label",
		Size = UDim2.new(1, -labelRightReserve, 1, 0),
		BackgroundTransparency = 1,
		Text = title,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.Medium,
		LayoutOrder = 2,
		TextColor3 = Theme.Current.TextSecondary,
		Parent = btnContent,
	})

	-- Optional right micro-badge on sidebar tab
	local badgePill: Frame? = nil
	local badgeLabel: TextLabel? = nil
	if hasBadge then
		badgePill = Utility.Create("Frame", {
			Name = "TabBadge",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.new(0, 0, 0, 18),
			AutomaticSize = Enum.AutomaticSize.X,
			ThemeBind = {
				BackgroundColor3 = "InsetBackground",
			},
			Parent = button,
		})
		Utility.Pill(badgePill :: Frame)
		Utility.Stroke(badgePill :: Frame, "InsetBorder", 1)
		Utility.Padding(badgePill :: Frame, 0, 6, 0, 6)

		badgeLabel = Utility.Create("TextLabel", {
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Text = options.Badge :: string,
			TextSize = 10,
			FontFace = Theme.Fonts.SemiBold,
			ThemeBind = {
				TextColor3 = "TextSecondary",
			},
			Parent = badgePill,
		})
	end

	-- Main Workspace Page ScrollingFrame
	local page = Utility.Create("ScrollingFrame", {
		Name = "Page_" .. title,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollBarImageTransparency = 0.3,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		Visible = false,
		ThemeBind = {
			ScrollBarImageColor3 = "ScrollBar",
		},
		Parent = contentParent,
	})
	local pagePadding = Utility.Padding(page, M.SpaceLG, M.SpaceXL, M.SpaceXL, M.SpaceXL)

	-- Optional inner measure container (supports MaxWidth centering while staying full-width by default)
	local pageInner = Utility.Create("Frame", {
		Name = "PageInner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = page,
	})
	if options.MaxWidth and options.MaxWidth > 0 then
		Utility.Create("UISizeConstraint", {
			MaxSize = Vector2.new(options.MaxWidth, 99999),
			Parent = pageInner,
		})
	end

	local pageLayout = Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 14),
		Parent = pageInner,
	})

	-- Sleek Compact Page Context Header (tighter hierarchy, avoids vertical bloat)
	local pageHeader = Utility.Create("Frame", {
		Name = "PageHeader",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = not options.HideHeader,
		LayoutOrder = 1,
		Parent = pageInner,
	})

	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 3),
		Parent = pageHeader,
	})

	local pageTitle = Utility.Create("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Text = title,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Theme.Fonts.Bold,
		LayoutOrder = 1,
		ThemeBind = {
			TextColor3 = "TextPrimary",
		},
		Parent = pageHeader,
	})

	local pageDesc = Utility.Create("TextLabel", {
		Name = "Description",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = options.Description or "",
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Theme.Fonts.Regular,
		Visible = options.Description ~= nil and options.Description ~= "",
		LayoutOrder = 2,
		ThemeBind = {
			TextColor3 = "TextSecondary",
		},
		Parent = pageHeader,
	})

	-- Subtle hairline accent separating header context from the Bento grid below
	Utility.Create("Frame", {
		Name = "HeaderRule",
		Size = UDim2.new(1, 0, 0, 1),
		LayoutOrder = 3,
		ThemeBind = {
			BackgroundColor3 = "Divider",
		},
		Parent = pageHeader,
	})
	Utility.Padding(pageHeader, 0, 0, 2, 0)

	local self = setmetatable({
		Title = title,
		Description = options.Description or "",
		Category = options.Category,
		Icon = options.Icon,
		_button = button,
		_buttonStroke = buttonStroke,
		_activePill = activePill,
		_buttonLabel = buttonLabel,
		_badgePill = badgePill,
		_badgeLabel = badgeLabel,
		_contentPadding = contentPadding,
		_contentLayout = contentLayout,
		_tabIcon = tabIcon,
		_page = page,
		_pageInner = pageInner,
		_pageLayout = pageLayout,
		_pagePadding = pagePadding,
		_stackedMobile = false,
		_pageTitle = pageTitle,
		_pageDesc = pageDesc,
		_selected = false,
		_hovered = false,
		_compact = false,
		_orderCounter = 1,
		_sections = {} :: { any },
		_splitRows = {} :: { { row: Frame, layout: UIListLayout, left: Frame, right: Frame, leftLayout: UIListLayout, rightLayout: UIListLayout, sections: { any } } },
		_activeSplitRow = nil :: any,
		_ctx = ctx,
		_onSelect = onSelect,
	}, Tab)

	-- Hover & Click Interactions
	ctx.Maid:GiveTask(button.MouseEnter:Connect(function()
		self._hovered = true
		if self._compact then
			ctx.Tooltip:Show(button, self.Title)
		end
		if not self._selected then
			Utility.Tween(button, {
				BackgroundColor3 = Theme.Current.TabHoverBackground,
				BackgroundTransparency = 0,
			}, Utility.TweenFast)
			Utility.Tween(buttonLabel, { TextColor3 = Theme.Current.TextPrimary }, Utility.TweenFast)
			if tabIcon then
				tabIcon:SetColor(Theme.Current.TextPrimary, true)
			end
		end
	end))

	ctx.Maid:GiveTask(button.MouseLeave:Connect(function()
		self._hovered = false
		if self._compact then
			ctx.Tooltip:Hide(button)
		end
		if not self._selected then
			Utility.Tween(button, { BackgroundTransparency = 1 }, Utility.TweenFast)
			Utility.Tween(buttonLabel, { TextColor3 = Theme.Current.TextSecondary }, Utility.TweenFast)
			if tabIcon then
				tabIcon:SetColor(Theme.Current.TextSecondary, true)
			end
		end
	end))

	ctx.Maid:GiveTask(button.MouseButton1Click:Connect(function()
		self:Select()
	end))

	ctx.Maid:GiveTask(Theme.Changed:Connect(function(palette)
		if self._selected then
			button.BackgroundColor3 = palette.TabActiveBackground
			buttonStroke.Color = palette.TabActiveBorder
			buttonLabel.TextColor3 = palette.TextPrimary
			activePill.BackgroundColor3 = palette.Accent
			if tabIcon then
				tabIcon:SetColor(palette.TextPrimary, false)
			end
		else
			buttonLabel.TextColor3 = palette.TextSecondary
			if tabIcon then
				tabIcon:SetColor(palette.TextSecondary, false)
			end
		end
	end))

	local function updateResponsiveColumns()
		local pageW = page.AbsoluteSize.X
		if pageW <= 0 then
			return
		end
		local shouldStack = pageW < 540
		if shouldStack ~= self._stackedMobile then
			self._stackedMobile = shouldStack
			local gutter = if shouldStack then 12 else 14
			self._pageLayout.Padding = UDim.new(0, gutter)
			if shouldStack then
				self._pagePadding.PaddingTop = UDim.new(0, 12)
				self._pagePadding.PaddingRight = UDim.new(0, 12)
				self._pagePadding.PaddingBottom = UDim.new(0, 18)
				self._pagePadding.PaddingLeft = UDim.new(0, 12)
			else
				self._pagePadding.PaddingTop = UDim.new(0, M.SpaceLG)
				self._pagePadding.PaddingRight = UDim.new(0, M.SpaceXL)
				self._pagePadding.PaddingBottom = UDim.new(0, M.SpaceXL)
				self._pagePadding.PaddingLeft = UDim.new(0, M.SpaceXL)
			end
			for _, split in ipairs(self._splitRows) do
				split.layout.Padding = UDim.new(0, gutter)
				split.leftLayout.Padding = UDim.new(0, gutter)
				split.rightLayout.Padding = UDim.new(0, gutter)
				if shouldStack then
					split.layout.FillDirection = Enum.FillDirection.Vertical
					split.left.Size = UDim2.new(1, 0, 0, 0)
					split.right.Size = UDim2.new(1, 0, 0, 0)
				else
					split.layout.FillDirection = Enum.FillDirection.Horizontal
					split.left.Size = UDim2.new(0.5, -7, 0, 0)
					split.right.Size = UDim2.new(0.5, -7, 0, 0)
				end
			end
		end
	end
	ctx.Maid:GiveTask(page:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateResponsiveColumns))
	task.defer(updateResponsiveColumns)

	return self
end

function Tab:Select()
	self._onSelect(self)
end

function Tab:SetBadge(text: string?)
	if self._badgePill and self._badgeLabel then
		if text and text ~= "" then
			self._badgeLabel.Text = text
			self._badgePill.Visible = not self._compact
		else
			self._badgePill.Visible = false
		end
	end
end

function Tab:_setCompact(compact: boolean)
	self._compact = compact
	self._buttonLabel.Visible = not compact
	if self._badgePill then
		self._badgePill.Visible = not compact
	end
	if compact then
		self._contentLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		self._contentPadding.PaddingLeft = UDim.new(0, 0)
		self._contentPadding.PaddingRight = UDim.new(0, 0)
		self._activePill.Position = UDim2.new(0, 2, 0.5, 0)
	else
		self._contentLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		self._contentPadding.PaddingLeft = UDim.new(0, 12)
		self._contentPadding.PaddingRight = UDim.new(0, 10)
		self._activePill.Position = UDim2.new(0, 4, 0.5, 0)
	end
end

function Tab:_setActive(active: boolean)
	self._selected = active
	self._page.Visible = active

	if active then
		-- Subtle seamless upward entrance transition on tab switch
		self._page.Position = UDim2.fromOffset(0, 6)
		Utility.Tween(self._page, { Position = UDim2.fromOffset(0, 0) }, Utility.TweenSmooth)

		self._buttonLabel.FontFace = Theme.Fonts.SemiBold
		Utility.Tween(self._button, {
			BackgroundColor3 = Theme.Current.TabActiveBackground,
			BackgroundTransparency = 0,
		}, Utility.TweenFast)
		Utility.Tween(self._buttonStroke, {
			Color = Theme.Current.TabActiveBorder,
			Transparency = 0,
		}, Utility.TweenFast)
		Utility.Tween(self._activePill, {
			Size = UDim2.fromOffset(3, 16),
			BackgroundTransparency = 0,
		}, Utility.TweenSpring)
		Utility.Tween(self._buttonLabel, { TextColor3 = Theme.Current.TextPrimary }, Utility.TweenFast)
		if self._tabIcon then
			self._tabIcon:SetColor(Theme.Current.TextPrimary, true)
		end
	else
		self._buttonLabel.FontFace = Theme.Fonts.Medium
		Utility.Tween(self._button, { BackgroundTransparency = 1 }, Utility.TweenFast)
		Utility.Tween(self._buttonStroke, { Transparency = 1 }, Utility.TweenFast)
		Utility.Tween(self._activePill, {
			Size = UDim2.fromOffset(3, 0),
			BackgroundTransparency = 1,
		}, Utility.TweenFast)
		Utility.Tween(self._buttonLabel, { TextColor3 = Theme.Current.TextSecondary }, Utility.TweenFast)
		if self._tabIcon then
			self._tabIcon:SetColor(Theme.Current.TextSecondary, true)
		end
	end
end

function Tab:ApplySearch(query: string): boolean
	local q = string.lower(query or "")
	if q == "" then
		self._button.Visible = true
		for _, sec in ipairs(self._sections) do
			sec:ApplySearch("")
		end
		for _, sr in ipairs(self._splitRows) do
			sr.row.Visible = true
		end
		return true
	end

	local tabMatches = string.find(string.lower(self.Title), q, 1, true) ~= nil
		or string.find(string.lower(self.Description), q, 1, true) ~= nil

	local anySectionMatches = false
	for _, sec in ipairs(self._sections) do
		local m = sec:ApplySearch(if tabMatches then "" else q)
		if m then
			anySectionMatches = true
		end
	end

	for _, sr in ipairs(self._splitRows) do
		local anyVisible = false
		for _, sec in ipairs(sr.sections) do
			if sec._root.Visible then
				anyVisible = true
				break
			end
		end
		sr.row.Visible = anyVisible
	end

	local showTab = tabMatches or anySectionMatches
	self._button.Visible = showTab
	return showTab
end

function Tab:SetDescription(text: string)
	self.Description = text
	self._pageDesc.Text = text
	self._pageDesc.Visible = text ~= ""
end

function Tab:SetTitle(text: string)
	self.Title = text
	self._buttonLabel.Text = text
	self._pageTitle.Text = text
end

function Tab:NewSplitRow()
	self._orderCounter += 1
	local gutter = if self._stackedMobile then 12 else 14
	local row = Utility.Create("Frame", {
		Name = "SplitRow_" .. tostring(self._orderCounter),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = self._orderCounter,
		Parent = self._pageInner,
	})

	local rowLayout = Utility.Create("UIListLayout", {
		FillDirection = if self._stackedMobile then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gutter),
		Parent = row,
	})

	local colSize = if self._stackedMobile then UDim2.new(1, 0, 0, 0) else UDim2.new(0.5, -7, 0, 0)

	local leftCol = Utility.Create("Frame", {
		Name = "LeftColumn",
		Size = colSize,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = row,
	})
	local leftLayout = Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gutter),
		Parent = leftCol,
	})

	local rightCol = Utility.Create("Frame", {
		Name = "RightColumn",
		Size = colSize,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = row,
	})
	local rightLayout = Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gutter),
		Parent = rightCol,
	})

	local splitObj = {
		row = row,
		layout = rowLayout,
		left = leftCol,
		right = rightCol,
		leftLayout = leftLayout,
		rightLayout = rightLayout,
		leftCount = 0,
		rightCount = 0,
		sections = {},
	}
	self._activeSplitRow = splitObj
	table.insert(self._splitRows, splitObj)

	return splitObj
end

function Tab:AddSection(options: Section.SectionOptions)
	local side = options.Side or "Full"
	if side == "Full" then
		self._activeSplitRow = nil
		self._orderCounter += 1
		local sec = Section.new(self._pageInner, options, self._ctx, self._orderCounter)
		table.insert(self._sections, sec)
		return sec
	end

	local split = self._activeSplitRow
	if not split then
		split = self:NewSplitRow()
	end

	assert(split ~= nil, "[luxyX.Tab] Failed to create split row")

	local sec: any
	if side == "Left" then
		split.leftCount += 1
		sec = Section.new(split.left, options, self._ctx, split.leftCount)
	else
		split.rightCount += 1
		sec = Section.new(split.right, options, self._ctx, split.rightCount)
	end
	table.insert(self._sections, sec)
	table.insert(split.sections, sec)
	return sec
end

function Tab:AddOverview(options: Overview.OverviewOptions?)
	self._activeSplitRow = nil
	self._orderCounter += 1
	return Overview.new(self._pageInner, options, self._ctx, self._orderCounter)
end

return Tab
