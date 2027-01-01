--!strict
--[[
	luxyX - Layout/Section.luau
	v3.0 Elevated #171717 surface group card aligned to the 4px/8px design system.
	Features integrated icon header, whisper-thin divider, smooth collapse/expand,
	live search filtering, and unified component factories.
]]

local ROOT = script.Parent.Parent
local Utility = require(ROOT.Core.Utility)
local Theme = require(ROOT.Core.Theme)
local Icons = require(ROOT.Core.Icons)
local ConfigManager = require(ROOT.Core.ConfigManager)

local StatGrid = require(ROOT.Components.StatGrid)
local Overview = require(ROOT.Components.Overview)
local InfoCard = require(ROOT.Components.InfoCard)
local Button = require(ROOT.Components.Button)
local Input = require(ROOT.Components.Input)
local Toggle = require(ROOT.Components.Toggle)
local Slider = require(ROOT.Components.Slider)
local Dropdown = require(ROOT.Components.Dropdown)
local Keybind = require(ROOT.Components.Keybind)
local ColorPicker = require(ROOT.Components.ColorPicker)
local Misc = require(ROOT.Components.Misc)

export type SectionOptions = {
	Title: string,
	Description: string?,
	Icon: (string | number)?,
	Side: ("Full" | "Left" | "Right")?,
	Collapsible: boolean?,
	Collapsed: boolean?,
}

local Section = {}
Section.__index = Section

function Section.new(parent: Instance, options: SectionOptions, ctx: any, layoutOrder: number)
	local M = Theme.Metrics
	local collapsible = if options.Collapsible == nil then true else options.Collapsible
	local startCollapsed = if collapsible and options.Collapsed then true else false
	local hasDesc = options.Description ~= nil and options.Description ~= ""

	-- Elevated #171717 card surface sitting on #0A0A0A workspace canvas
	local root = Utility.Create("Frame", {
		Name = "Section_" .. (options.Title or "Section"),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = layoutOrder,
		ThemeBind = {
			BackgroundColor3 = "Surface",
		},
		Parent = parent,
	})
	Utility.Corner(root, M.RadiusCard)
	local rootStroke = Utility.Stroke(root, "SurfaceBorder", 1)

	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 0),
		Parent = root,
	})

	-- Integrated Section Header Row
	local headerBtn = Utility.Create("TextButton", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, if hasDesc then 50 else 44),
		BackgroundTransparency = 1,
		Text = "",
		LayoutOrder = 1,
		Parent = root,
	})
	Utility.Padding(headerBtn, 0, M.SpaceMD, 0, M.SpaceMD)

	local leftGroup = Utility.Create("Frame", {
		Name = "Left",
		Size = UDim2.new(1, if collapsible then -32 else 0, 1, 0),
		BackgroundTransparency = 1,
		Parent = headerBtn,
	})

	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
		Parent = leftGroup,
	})

	local sectionIcon: Icons.IconHandle? = nil
	if options.Icon then
		local iconBadge = Utility.Create("Frame", {
			Name = "IconBadge",
			Size = UDim2.fromOffset(26, 26),
			LayoutOrder = 1,
			ThemeBind = {
				BackgroundColor3 = "InsetBackground",
			},
			Parent = leftGroup,
		})
		Utility.Corner(iconBadge, M.RadiusSmall)
		Utility.Stroke(iconBadge, "InsetBorder", 1)

		sectionIcon = Icons.Create(options.Icon, 13, Theme.Current.TextPrimary, iconBadge)
		sectionIcon.Container.AnchorPoint = Vector2.new(0.5, 0.5)
		sectionIcon.Container.Position = UDim2.fromScale(0.5, 0.5)
	end

	local titleStack = Utility.Create("Frame", {
		Name = "TitleStack",
		Size = UDim2.new(1, if options.Icon then -36 else 0, 1, 0),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = leftGroup,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
		Parent = titleStack,
	})

	local titleLabel = Utility.Create("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Text = options.Title or "Section",
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.Bold,
		LayoutOrder = 1,
		ThemeBind = {
			TextColor3 = "TextPrimary",
		},
		Parent = titleStack,
	})

	if hasDesc then
		Utility.Create("TextLabel", {
			Name = "Description",
			Size = UDim2.new(1, 0, 0, 13),
			BackgroundTransparency = 1,
			Text = options.Description :: string,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			FontFace = Theme.Fonts.Regular,
			LayoutOrder = 2,
			ThemeBind = {
				TextColor3 = "TextMuted",
			},
			Parent = titleStack,
		})
	end

	local chevronBtn: Frame? = nil
	local chevronStroke: UIStroke? = nil
	local chevronIcon: Icons.IconHandle? = nil

	if collapsible then
		chevronBtn = Utility.Create("Frame", {
			Name = "ChevronButton",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.fromOffset(24, 24),
			ThemeBind = {
				BackgroundColor3 = "ChevronBackground",
			},
			Parent = headerBtn,
		})
		Utility.Corner(chevronBtn :: Frame, M.RadiusSmall)
		chevronStroke = Utility.Stroke(chevronBtn :: Frame, "ChevronBorder", 1)

		chevronIcon = Icons.Create("chevron-down", 10, Theme.Current.TextSecondary, chevronBtn)
		chevronIcon.Container.AnchorPoint = Vector2.new(0.5, 0.5)
		chevronIcon.Container.Position = UDim2.fromScale(0.5, 0.5)
		if startCollapsed then
			chevronIcon:SetRotation(-90, false)
		end
	end

	-- Whisper-thin Hairline Divider separating Header and Body
	local headerDivider = Utility.Create("Frame", {
		Name = "HeaderDivider",
		Size = UDim2.new(1, 0, 0, 1),
		Visible = not startCollapsed,
		LayoutOrder = 2,
		ThemeBind = {
			BackgroundColor3 = "Divider",
		},
		Parent = root,
	})

	-- Body clip container for silky expand/collapse
	local bodyClip = Utility.Create("Frame", {
		Name = "BodyClip",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = if startCollapsed then Enum.AutomaticSize.None else Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ClipsDescendants = startCollapsed,
		Visible = not startCollapsed,
		LayoutOrder = 3,
		Parent = root,
	})

	local itemsContainer = Utility.Create("Frame", {
		Name = "Items",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = bodyClip,
	})
	Utility.Padding(itemsContainer, M.SpaceMD, M.SpaceMD, M.SpaceMD, M.SpaceMD)

	local itemsLayout = Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, M.SpaceSM),
		Parent = itemsContainer,
	})

	local self = setmetatable({
		Title = options.Title or "Section",
		_root = root,
		_rootStroke = rootStroke,
		_titleLabel = titleLabel,
		_sectionIcon = sectionIcon,
		_chevronBtn = chevronBtn,
		_chevronStroke = chevronStroke,
		_chevronIcon = chevronIcon,
		_headerDivider = headerDivider,
		_bodyClip = bodyClip,
		_itemsContainer = itemsContainer,
		_itemsLayout = itemsLayout,
		_collapsible = collapsible,
		_collapsed = startCollapsed,
		_itemCount = 0,
		_ctx = ctx,
		_animToken = 0,
		_searchableItems = {} :: { { keywords: string, frame: GuiObject } },
	}, Section)

	ctx.Maid:GiveTask(Theme.Changed:Connect(function(palette)
		if self._sectionIcon then
			self._sectionIcon:SetColor(palette.TextPrimary, false)
		end
		if self._chevronIcon then
			self._chevronIcon:SetColor(palette.TextSecondary, false)
		end
	end))

	if collapsible then
		ctx.Maid:GiveTask(headerBtn.MouseEnter:Connect(function()
			if chevronBtn then
				Utility.Tween(chevronBtn, { BackgroundColor3 = Theme.Current.SurfaceHover }, Utility.TweenFast)
			end
			if chevronStroke then
				Utility.Tween(chevronStroke, { Color = Theme.Current.CardBorderHover }, Utility.TweenFast)
			end
			if chevronIcon then
				chevronIcon:SetColor(Theme.Current.TextPrimary, true)
			end
		end))

		ctx.Maid:GiveTask(headerBtn.MouseLeave:Connect(function()
			if chevronBtn then
				Utility.Tween(chevronBtn, { BackgroundColor3 = Theme.Current.ChevronBackground }, Utility.TweenFast)
			end
			if chevronStroke then
				Utility.Tween(chevronStroke, { Color = Theme.Current.ChevronBorder }, Utility.TweenFast)
			end
			if chevronIcon then
				chevronIcon:SetColor(Theme.Current.TextSecondary, true)
			end
		end))

		ctx.Maid:GiveTask(headerBtn.MouseButton1Click:Connect(function()
			self:SetCollapsed(not self._collapsed)
		end))
	end

	return self
end

function Section:_nextOrder(): number
	self._itemCount += 1
	return self._itemCount
end

function Section:_registerSearchable(keywords: string, itemObj: any)
	if not itemObj then
		return
	end
	local frame: GuiObject? = itemObj._card or itemObj._wrapper or itemObj._frame or itemObj._container or itemObj.Instance
	if frame and frame:IsA("GuiObject") then
		table.insert(self._searchableItems, {
			keywords = string.lower(keywords or ""),
			frame = frame,
		})
	end
end

function Section:ApplySearch(query: string): boolean
	local q = string.lower(query or "")
	if q == "" then
		self._root.Visible = true
		for _, item in ipairs(self._searchableItems) do
			item.frame.Visible = true
		end
		return true
	end

	local titleMatches = string.find(string.lower(self.Title), q, 1, true) ~= nil
	local anyChildMatch = false
	for _, item in ipairs(self._searchableItems) do
		local matched = titleMatches or (string.find(item.keywords, q, 1, true) ~= nil)
		item.frame.Visible = matched
		if matched then
			anyChildMatch = true
		end
	end

	local visible = titleMatches or anyChildMatch
	self._root.Visible = visible
	if visible and self._collapsed then
		self:SetCollapsed(false, true)
	end
	return visible
end

function Section:SetTitle(newTitle: string)
	self.Title = newTitle
	self._titleLabel.Text = newTitle
end

function Section:SetCollapsed(collapsed: boolean, instant: boolean?)
	if not self._collapsible then
		return
	end
	if self._collapsed == collapsed and not instant then
		return
	end

	self._collapsed = collapsed
	self._animToken += 1
	local token = self._animToken

	if self._chevronIcon then
		self._chevronIcon:SetRotation(if collapsed then -90 else 0, not instant)
	end

	if instant then
		self._headerDivider.Visible = not collapsed
		if collapsed then
			self._bodyClip.AutomaticSize = Enum.AutomaticSize.None
			self._bodyClip.Size = UDim2.new(1, 0, 0, 0)
			self._bodyClip.ClipsDescendants = true
			self._bodyClip.Visible = false
		else
			self._bodyClip.Visible = true
			self._bodyClip.ClipsDescendants = false
			self._bodyClip.Size = UDim2.new(1, 0, 0, 0)
			self._bodyClip.AutomaticSize = Enum.AutomaticSize.Y
		end
		return
	end

	if collapsed then
		local currentHeight = math.max(self._itemsContainer.AbsoluteSize.Y, self._itemsLayout.AbsoluteContentSize.Y + 24)
		self._bodyClip.AutomaticSize = Enum.AutomaticSize.None
		self._bodyClip.Size = UDim2.new(1, 0, 0, currentHeight)
		self._bodyClip.ClipsDescendants = true

		local t = Utility.Tween(self._bodyClip, { Size = UDim2.new(1, 0, 0, 0) }, Utility.TweenSmooth)
		t.Completed:Connect(function()
			if self._animToken == token and self._collapsed then
				self._bodyClip.Visible = false
				self._headerDivider.Visible = false
			end
		end)
	else
		self._headerDivider.Visible = true
		self._bodyClip.Visible = true
		self._bodyClip.ClipsDescendants = true
		self._bodyClip.AutomaticSize = Enum.AutomaticSize.None

		local targetHeight = math.max(self._itemsContainer.AbsoluteSize.Y, self._itemsLayout.AbsoluteContentSize.Y + 24)
		local t = Utility.Tween(self._bodyClip, { Size = UDim2.new(1, 0, 0, targetHeight) }, Utility.TweenSmooth)
		t.Completed:Connect(function()
			if self._animToken == token and not self._collapsed then
				self._bodyClip.Size = UDim2.new(1, 0, 0, 0)
				self._bodyClip.AutomaticSize = Enum.AutomaticSize.Y
				self._bodyClip.ClipsDescendants = false
			end
		end)
	end
end

function Section:IsCollapsed(): boolean
	return self._collapsed
end

-- Component Factories

function Section:AddStatGrid(options: any)
	local obj = StatGrid.new(self._itemsContainer, options, self._ctx, self:_nextOrder())
	local kw = {}
	if options and options.Cards then
		for _, c in ipairs(options.Cards) do
			table.insert(kw, tostring(c.Title or ""))
		end
	end
	self:_registerSearchable(table.concat(kw, " "), obj)
	return obj
end

function Section:AddOverview(options: any)
	local opts = if type(options) == "table" then table.clone(options) else {}
	if opts.NestedInSection == nil then
		opts.NestedInSection = true
	end
	local obj = Overview.new(self._itemsContainer, opts, self._ctx, self:_nextOrder())
	self:_registerSearchable("overview fps ping map avatar profile player uptime session experience", obj)
	return obj
end

function Section:AddInfoCard(options: any)
	local obj = InfoCard.new(self._itemsContainer, options, self._ctx, self:_nextOrder())
	self:_registerSearchable(tostring(options and options.Title or "") .. " " .. tostring(options and options.Content or ""), obj)
	return obj
end

function Section:AddParagraph(options: any)
	return self:AddInfoCard(options)
end

function Section:AddButton(options: any)
	local obj = Button.new(self._itemsContainer, options, self._ctx, self:_nextOrder())
	self:_registerSearchable(tostring(options and options.Title or "") .. " " .. tostring(options and options.Caption or ""), obj)
	return obj
end

function Section:AddInput(options: any)
	local obj = Input.new(self._itemsContainer, options, self._ctx, self:_nextOrder())
	self:_registerSearchable(tostring(options and options.Title or "") .. " " .. tostring(options and options.Placeholder or ""), obj)
	return obj
end

function Section:AddTextbox(options: any)
	return self:AddInput(options)
end

function Section:AddToggle(options: any)
	local obj = Toggle.new(self._itemsContainer, options, self._ctx, self:_nextOrder())
	self:_registerSearchable(tostring(options and options.Title or "") .. " " .. tostring(options and options.Description or ""), obj)
	return obj
end

function Section:AddSlider(options: any)
	local obj = Slider.new(self._itemsContainer, options, self._ctx, self:_nextOrder())
	self:_registerSearchable(tostring(options and options.Title or ""), obj)
	return obj
end

function Section:AddDropdown(options: any)
	local obj = Dropdown.new(self._itemsContainer, options, self._ctx, self:_nextOrder())
	self:_registerSearchable(tostring(options and options.Title or ""), obj)
	return obj
end

function Section:AddKeybind(options: any)
	local obj = Keybind.new(self._itemsContainer, options, self._ctx, self:_nextOrder())
	self:_registerSearchable(tostring(options and options.Title or ""), obj)
	return obj
end

function Section:AddColorPicker(options: any)
	local obj = ColorPicker.new(self._itemsContainer, options, self._ctx, self:_nextOrder())
	self:_registerSearchable(tostring(options and options.Title or ""), obj)
	return obj
end

function Section:AddLabel(options: any)
	local obj = Misc.Label(self._itemsContainer, options, self._ctx, self:_nextOrder())
	local text = if type(options) == "string" then options else tostring(options and options.Text or "")
	self:_registerSearchable(text, obj)
	return obj
end

function Section:AddDivider()
	return Misc.Divider(self._itemsContainer, self._ctx, self:_nextOrder())
end

export type ConfigManagerWidgetOptions = {
	Folder: string?,
	AutoLoad: boolean?,
	Notify: boolean?,
}

function Section:AddConfigManager(options: ConfigManagerWidgetOptions?)
	local opts = options or {}
	local ctx = self._ctx
	local library = ctx.Library
	local win = ctx.Window
	local folder = opts.Folder or (if win then win.Folder else nil)
	local showNotify = opts.Notify ~= false

	local function notify(title: string, content: string, kind: ("Info" | "Success" | "Warning" | "Danger")?)
		if showNotify and win and type(win.Notify) == "function" then
			win:Notify({
				Title = title,
				Content = content,
				Type = kind or "Info",
				Duration = 3,
			})
		end
	end

	local autoLoadCard = self:AddInfoCard({
		Title = "Auto-Load Profile",
		Content = "None",
	})

	local nameInput = self:AddInput({
		Title = "Profile Name",
		Placeholder = "e.g. AFK Farm, Raid...",
	})

	local initialList = ConfigManager.List(folder)
	local profileDropdown: any = nil
	local autoLoadBtn: any = nil

	local function resolveTargetName(): string
		local typed = ConfigManager.SanitizeName(nameInput:GetValue())
		if typed ~= "" then
			return typed
		end
		local selected = if profileDropdown then profileDropdown:GetValue() else nil
		if type(selected) == "string" then
			return ConfigManager.SanitizeName(selected)
		end
		return ""
	end

	local function refreshAutoLoadCard()
		local currentAuto = ConfigManager.GetAutoLoad(folder)
		if currentAuto and currentAuto ~= "" then
			autoLoadCard:SetContent("Active: " .. currentAuto)
			autoLoadCard:SetAccentColor(Theme.Current.Success)
		else
			autoLoadCard:SetContent("None — select a profile and click Set Auto-Load.")
			autoLoadCard:SetAccentColor(nil)
		end
		if autoLoadBtn then
			local target = resolveTargetName()
			if currentAuto and currentAuto ~= "" and target == currentAuto then
				autoLoadBtn:SetText("Clear Auto-Load")
			else
				autoLoadBtn:SetText("Set As Auto-Load")
			end
		end
	end

	profileDropdown = self:AddDropdown({
		Title = "Saved Profiles",
		Values = initialList,
		Placeholder = if #initialList > 0 then "Choose profile..." else "No saved profiles",
		Searchable = true,
		Callback = function(selectedName)
			if type(selectedName) == "string" and selectedName ~= "" then
				nameInput:SetValue(selectedName, true)
			end
			refreshAutoLoadCard()
		end,
	})

	local function refreshList(selectName: string?)
		local list = ConfigManager.List(folder)
		profileDropdown:SetValues(list)
		if selectName and selectName ~= "" then
			profileDropdown:SetValue(selectName, true)
		end
		refreshAutoLoadCard()
	end

	self:AddButton({
		Title = "Save Profile",
		Icon = "save",
		Variant = "Primary",
		Callback = function()
			local target = resolveTargetName()
			local ok, res = ConfigManager.Save(library, target, folder)
			if ok and res then
				nameInput:SetValue(res, true)
				refreshList(res)
				notify("Profile Saved", string.format('Saved "%s" successfully.', res), "Success")
			else
				notify("Save Failed", tostring(res or "Invalid profile name."), "Warning")
			end
		end,
	})

	self:AddButton({
		Title = "Load Selected",
		Variant = "Secondary",
		Callback = function()
			local target = resolveTargetName()
			local ok, res = ConfigManager.Load(library, target, false, folder)
			if ok and res then
				notify("Profile Loaded", string.format('Loaded "%s".', res), "Success")
			else
				notify("Load Failed", tostring(res or "Profile not found."), "Warning")
			end
		end,
	})

	autoLoadBtn = self:AddButton({
		Title = "Set As Auto-Load",
		Variant = "Secondary",
		Callback = function()
			local currentAuto = ConfigManager.GetAutoLoad(folder)
			local target = resolveTargetName()
			if currentAuto and currentAuto ~= "" and (target == "" or target == currentAuto) then
				ConfigManager.SetAutoLoad(nil, folder)
				refreshAutoLoadCard()
				notify("Auto-Load Cleared", "Disabled startup auto-load profile.", "Info")
				return
			end
			if target == "" then
				notify("No Profile Selected", "Select or enter a saved profile first.", "Warning")
				return
			end
			ConfigManager.SetAutoLoad(target, folder)
			refreshAutoLoadCard()
			notify("Auto-Load Enabled", string.format('"%s" will load automatically on startup.', target), "Success")
		end,
	})

	self:AddButton({
		Title = "Delete Selected",
		Variant = "Danger",
		Callback = function()
			local target = resolveTargetName()
			if target == "" then
				notify("No Profile Selected", "Select a profile to delete first.", "Warning")
				return
			end
			local ok, res = ConfigManager.Delete(target, folder)
			if ok and res then
				nameInput:Clear()
				profileDropdown:SetValue(nil, true)
				refreshList(nil)
				notify("Profile Deleted", string.format('Deleted "%s".', res), "Info")
			else
				notify("Delete Failed", tostring(res or "Unable to delete profile."), "Danger")
			end
		end,
	})

	refreshAutoLoadCard()

	-- Auto-load startup profile on next frame after all script flags are registered
	if opts.AutoLoad ~= false then
		task.defer(function()
			local autoName = ConfigManager.GetAutoLoad(folder)
			if autoName and autoName ~= "" then
				local ok, loadedName = ConfigManager.Load(library, autoName, false, folder)
				if ok and loadedName then
					nameInput:SetValue(loadedName, true)
					refreshList(loadedName)
					notify("Auto-Loaded Config", string.format('Restored profile "%s".', loadedName), "Success")
				end
			end
		end)
	end

	return {
		Refresh = refreshList,
		Save = function(_self, name: string)
			local ok, res = ConfigManager.Save(library, name, folder)
			if ok and res then
				refreshList(res)
			end
			return ok, res
		end,
		Load = function(_self, name: string, silent: boolean?)
			return ConfigManager.Load(library, name, silent, folder)
		end,
		Delete = function(_self, name: string)
			local ok, res = ConfigManager.Delete(name, folder)
			if ok then
				refreshList(nil)
			end
			return ok, res
		end,
		SetAutoLoad = function(_self, name: string?)
			local ok, res = ConfigManager.SetAutoLoad(name, folder)
			refreshAutoLoadCard()
			return ok, res
		end,
		GetAutoLoad = function(_self): string?
			return ConfigManager.GetAutoLoad(folder)
		end,
	}
end

return Section
