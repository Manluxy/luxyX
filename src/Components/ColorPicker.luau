--!strict
--[[
	luxyX - Components/ColorPicker.luau
	v3.0 Unified #111111 recessed expandable HSV Color Picker with Sat/Val pad,
	Hue bar, focus-ring Hex input, quick preset swatches, and crisp hover states.
]]

local UserInputService = game:GetService("UserInputService")

local ROOT = script.Parent.Parent
local Signal = require(ROOT.Core.Signal)
local Utility = require(ROOT.Core.Utility)
local Theme = require(ROOT.Core.Theme)

export type ColorPickerOptions = {
	Title: string,
	Default: Color3?,
	Tooltip: string?,
	Flag: string?,
	Callback: ((color: Color3) -> ())?,
}

local PRESETS = {
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(163, 163, 163),
	Color3.fromRGB(34, 197, 94),
	Color3.fromRGB(56, 189, 248),
	Color3.fromRGB(245, 158, 11),
	Color3.fromRGB(239, 68, 68),
}

local ColorPicker = {}
ColorPicker.__index = ColorPicker

function ColorPicker.new(parent: Instance, options: ColorPickerOptions, ctx: any, layoutOrder: number)
	local M = Theme.Metrics
	local opts = options or {}
	local initColor = opts.Default or Theme.Current.Accent
	local initH, initS, initV = initColor:ToHSV()

	local card = Utility.Create("Frame", {
		Name = "ColorPicker_" .. (opts.Title or "Color"),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		LayoutOrder = layoutOrder,
		ThemeBind = {
			BackgroundColor3 = "InsetBackground",
		},
		Parent = parent,
	})
	Utility.Corner(card, M.RadiusControl)
	local cardStroke = Utility.Stroke(card, "InsetBorder", 1)

	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 0),
		Parent = card,
	})

	-- Header Row (unified 44px row height, 12px padding)
	local header = Utility.Create("TextButton", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, M.RowHeight),
		BackgroundTransparency = 1,
		Text = "",
		LayoutOrder = 1,
		Parent = card,
	})
	Utility.Padding(header, 0, M.SpaceMD, 0, M.SpaceMD)

	local leftGroup = Utility.Create("Frame", {
		Name = "Left",
		Size = UDim2.new(1, -112, 1, 0),
		BackgroundTransparency = 1,
		Parent = header,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
		Parent = leftGroup,
	})

	Utility.Create("TextLabel", {
		Name = "Title",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = opts.Title or "Color",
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

	if opts.Tooltip and opts.Tooltip ~= "" then
		ctx.Tooltip:AttachHelpBadge(leftGroup, opts.Tooltip, 2)
	end

	-- Right hex + rounded swatch preview
	local rightGroup = Utility.Create("Frame", {
		Name = "Right",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(102, 24),
		BackgroundTransparency = 1,
		Parent = header,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = rightGroup,
	})

	local hexPreview = Utility.Create("TextLabel", {
		Name = "HexText",
		Size = UDim2.fromOffset(58, 20),
		BackgroundTransparency = 1,
		Text = Utility.ColorToHex(initColor),
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Right,
		FontFace = Theme.Fonts.Mono,
		LayoutOrder = 1,
		ThemeBind = {
			TextColor3 = "TextSecondary",
		},
		Parent = rightGroup,
	})

	local swatch = Utility.Create("Frame", {
		Name = "Swatch",
		Size = UDim2.fromOffset(30, 18),
		BackgroundColor3 = initColor,
		LayoutOrder = 2,
		Parent = rightGroup,
	})
	Utility.Corner(swatch, M.RadiusSmall)
	Utility.Stroke(swatch, "CardBorder", 1)

	-- Expandable Picker Body
	local drawer = Utility.Create("Frame", {
		Name = "Drawer",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = false,
		LayoutOrder = 2,
		Parent = card,
	})
	Utility.Padding(drawer, 0, M.SpaceMD, M.SpaceMD, M.SpaceMD)

	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = drawer,
	})

	Utility.Create("Frame", {
		Name = "Divider",
		Size = UDim2.new(1, 0, 0, 1),
		LayoutOrder = 1,
		ThemeBind = { BackgroundColor3 = "Divider" },
		Parent = drawer,
	})

	-- 2D Saturation/Value Pad (pure UIGradient — zero external image IDs)
	local svPad = Utility.Create("TextButton", {
		Name = "SVPad",
		Size = UDim2.new(1, 0, 0, 116),
		BackgroundColor3 = Color3.fromHSV(initH, 1, 1),
		Text = "",
		ClipsDescendants = true,
		LayoutOrder = 2,
		Parent = drawer,
	})
	Utility.Corner(svPad, M.RadiusSmall)
	Utility.Stroke(svPad, "InputBorder", 1)

	local whiteLayer = Utility.Create("Frame", {
		Name = "WhiteGrad",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = svPad,
	})
	Utility.Create("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = whiteLayer,
	})

	local blackLayer = Utility.Create("Frame", {
		Name = "BlackGrad",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		ZIndex = 2,
		Parent = svPad,
	})
	Utility.Create("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Parent = blackLayer,
	})

	local svCursor = Utility.Create("Frame", {
		Name = "Cursor",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(initS, 1 - initV),
		Size = UDim2.fromOffset(12, 12),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = svPad,
	})
	Utility.Pill(svCursor)
	Utility.Stroke(svCursor, Color3.new(1, 1, 1), 2)

	-- Hue Bar
	local hueBar = Utility.Create("TextButton", {
		Name = "HueBar",
		Size = UDim2.new(1, 0, 0, 14),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Text = "",
		LayoutOrder = 3,
		Parent = drawer,
	})
	Utility.Pill(hueBar)
	Utility.Create("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
			ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
			ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
			ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
			ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
		}),
		Parent = hueBar,
	})

	local hueCursor = Utility.Create("Frame", {
		Name = "HueCursor",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(initH, 0.5),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = hueBar,
	})
	Utility.Pill(hueCursor)
	Utility.Stroke(hueCursor, Color3.fromRGB(20, 20, 28), 1.5)

	-- Bottom Row: Hex Input + Quick Preset Swatches
	local bottomRow = Utility.Create("Frame", {
		Name = "BottomRow",
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Parent = drawer,
	})

	local hexInput = Utility.Create("TextBox", {
		Name = "HexInput",
		Size = UDim2.fromOffset(82, 28),
		Text = Utility.ColorToHex(initColor),
		TextSize = 11,
		FontFace = Theme.Fonts.Mono,
		ClearTextOnFocus = false,
		ThemeBind = {
			BackgroundColor3 = "InputBackground",
			TextColor3 = "TextPrimary",
		},
		Parent = bottomRow,
	})
	Utility.Corner(hexInput, M.RadiusSmall)
	local hexStroke = Utility.Stroke(hexInput, "InputBorder", 1)

	local presetsRow = Utility.Create("Frame", {
		Name = "Presets",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(1, -92, 1, 0),
		BackgroundTransparency = 1,
		Parent = bottomRow,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
		Parent = presetsRow,
	})

	local self = setmetatable({
		Type = "ColorPicker",
		Value = initColor,
		Changed = Signal.new(),
		_card = card,
		_h = initH,
		_s = initS,
		_v = initV,
		_open = false,
		_drawer = drawer,
		_swatch = swatch,
		_hexPreview = hexPreview,
		_hexInput = hexInput,
		_svPad = svPad,
		_svCursor = svCursor,
		_hueCursor = hueCursor,
		_callback = opts.Callback,
	}, ColorPicker)

	for _, presetColor in ipairs(PRESETS) do
		local pBtn = Utility.Create("TextButton", {
			Size = UDim2.fromOffset(18, 18),
			BackgroundColor3 = presetColor,
			Text = "",
			Parent = presetsRow,
		})
		Utility.Pill(pBtn)
		Utility.Stroke(pBtn, "CardBorder", 1)
		ctx.Maid:GiveTask(pBtn.MouseEnter:Connect(function()
			Utility.Tween(pBtn, { Size = UDim2.fromOffset(20, 20) }, Utility.TweenFast)
		end))
		ctx.Maid:GiveTask(pBtn.MouseLeave:Connect(function()
			Utility.Tween(pBtn, { Size = UDim2.fromOffset(18, 18) }, Utility.TweenFast)
		end))
		ctx.Maid:GiveTask(pBtn.MouseButton1Click:Connect(function()
			self:SetValue(presetColor)
		end))
	end

	local draggingSV = false
	local draggingHue = false

	local function updateSV(pos: Vector3)
		local relX = math.clamp((pos.X - svPad.AbsolutePosition.X) / math.max(1, svPad.AbsoluteSize.X), 0, 1)
		local relY = math.clamp((pos.Y - svPad.AbsolutePosition.Y) / math.max(1, svPad.AbsoluteSize.Y), 0, 1)
		self._s = relX
		self._v = 1 - relY
		self:_applyHSV(false)
	end

	local function updateHue(pos: Vector3)
		local relX = math.clamp((pos.X - hueBar.AbsolutePosition.X) / math.max(1, hueBar.AbsoluteSize.X), 0, 1)
		self._h = relX
		self:_applyHSV(false)
	end

	ctx.Maid:GiveTask(header.MouseEnter:Connect(function()
		Utility.Tween(card, { BackgroundColor3 = Theme.Current.InsetHover }, Utility.TweenFast)
		Utility.Tween(cardStroke, { Color = Theme.Current.CardBorderHover }, Utility.TweenFast)
	end))
	ctx.Maid:GiveTask(header.MouseLeave:Connect(function()
		Utility.Tween(card, { BackgroundColor3 = Theme.Current.InsetBackground }, Utility.TweenFast)
		if not self._open then
			Utility.Tween(cardStroke, { Color = Theme.Current.InsetBorder }, Utility.TweenFast)
		end
	end))

	ctx.Maid:GiveTask(header.MouseButton1Click:Connect(function()
		self._open = not self._open
		drawer.Visible = self._open
		Utility.Tween(cardStroke, {
			Color = if self._open then Theme.Current.CardBorderHover else Theme.Current.InsetBorder,
		}, Utility.TweenFast)
	end))

	ctx.Maid:GiveTask(svPad.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingSV = true
			updateSV(input.Position)
		end
	end))

	ctx.Maid:GiveTask(hueBar.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingHue = true
			updateHue(input.Position)
		end
	end))

	ctx.Maid:GiveTask(UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			if draggingSV then
				updateSV(input.Position)
			elseif draggingHue then
				updateHue(input.Position)
			end
		end
	end))

	ctx.Maid:GiveTask(UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingSV = false
			draggingHue = false
		end
	end))

	ctx.Maid:GiveTask(hexInput.Focused:Connect(function()
		Utility.Tween(hexStroke, { Color = Theme.Current.InputFocusBorder }, Utility.TweenFast)
	end))
	ctx.Maid:GiveTask(hexInput.FocusLost:Connect(function()
		Utility.Tween(hexStroke, { Color = Theme.Current.InputBorder }, Utility.TweenFast)
		local parsed = Utility.HexToColor(hexInput.Text)
		if parsed then
			self:SetValue(parsed)
		else
			hexInput.Text = Utility.ColorToHex(self.Value)
		end
	end))

	ctx.Maid:GiveTask(self.Changed)
	ctx.RegisterFlag(opts.Flag, self)

	return self
end

function ColorPicker:_applyHSV(silent: boolean)
	local color = Color3.fromHSV(self._h, self._s, self._v)
	self.Value = color
	local hex = Utility.ColorToHex(color)

	self._swatch.BackgroundColor3 = color
	self._svPad.BackgroundColor3 = Color3.fromHSV(self._h, 1, 1)
	self._svCursor.Position = UDim2.fromScale(self._s, 1 - self._v)
	self._hueCursor.Position = UDim2.fromScale(self._h, 0.5)
	self._hexPreview.Text = hex
	self._hexInput.Text = hex

	if not silent then
		self.Changed:Fire(color)
		Utility.SafeCall(self._callback, color)
	end
end

function ColorPicker:SetValue(colorOrHex: Color3 | string, silent: boolean?)
	local resolved: Color3? = nil
	if typeof(colorOrHex) == "Color3" then
		resolved = colorOrHex :: Color3
	elseif type(colorOrHex) == "string" then
		resolved = Utility.HexToColor(colorOrHex)
	end
	if not resolved then
		return
	end
	self._h, self._s, self._v = resolved:ToHSV()
	self:_applyHSV(silent == true)
end

function ColorPicker:GetValue(): Color3
	return self.Value
end

return ColorPicker
