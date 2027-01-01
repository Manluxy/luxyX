--!strict
--[[
	luxyX - Overlays/KeySystem.luau
	v2.0 Monochrome Noir Key System verification modal.
	Supports:
	- KeyValidator(key) -> (boolean, string?) function (plus Verify / Key string or table)
	- Thumbnail = { Image = "rbxassetid://...", Title = "VIP Member", Width = 200 } side panel
	- URL / KeyUrl "Get Key" clipboard button
	- SaveKey with Window.Folder -> "[Folder]/[LocalPlayer.Name].key" (via makefolder/readfile/writefile)
	- Optional API table for external verification services
	- Draggable Noir modal, invalid-key shake animation, and live theme bindings
]]

local Players = game:GetService("Players")

local ROOT = script.Parent.Parent
local Utility = require(ROOT.Core.Utility)
local Theme = require(ROOT.Core.Theme)
local Icons = require(ROOT.Core.Icons)

export type KeyValidator = (inputKey: string) -> (boolean, string?)

export type KeyThumbnailOptions = {
	Image: string | number,
	Title: string?,
	Width: number?,
}

export type KeySystemOptions = {
	Enabled: boolean?,
	Title: string?,
	Subtitle: string?,
	Note: string?,
	Placeholder: string?,
	KeyValidator: KeyValidator?,
	Verify: KeyValidator?,
	Key: (string | { string } | KeyValidator)?,
	Keys: { string }?,
	URL: string?,
	KeyUrl: string?,
	GetKeyText: string?,
	VerifyText: string?,
	SaveKey: boolean?,
	Folder: string?,
	FileName: string?,
	Thumbnail: KeyThumbnailOptions?,
	API: { any }?,
	OnSuccess: ((key: string) -> ())?,
	OnFail: ((inputKey: string, reason: string?) -> ())?,
	OnClose: (() -> ())?,
}

local KeySystem = {}
KeySystem.__index = KeySystem

local function getEnvFunc(name: string): ((...any) -> ...any)?
	local env = (getfenv :: any)()
	if type(env) == "table" and type(env[name]) == "function" then
		return env[name]
	end
	if type(_G) == "table" and type((_G :: any)[name]) == "function" then
		return (_G :: any)[name]
	end
	return nil
end

local function resolveImageAsset(img: (string | number)?): string
	if type(img) == "number" then
		return "rbxassetid://" .. tostring(img)
	end
	if type(img) == "string" then
		if img:match("^rbxassetid://") or img:match("^rbxthumb://") or img:match("^rbxasset://") then
			return img
		end
		if img:match("^%d+$") then
			return "rbxassetid://" .. img
		end
		return img
	end
	return ""
end

local function resolveKeyFilePath(options: KeySystemOptions, windowFolder: string?): (string, string?)
	if options.FileName and options.FileName ~= "" then
		return options.FileName, nil
	end
	local folder = options.Folder or windowFolder
	local playerName = if Players.LocalPlayer then Players.LocalPlayer.Name else "Player"
	if folder and folder ~= "" then
		return string.format("%s/%s.key", folder, playerName), folder
	end
	return string.format("luxyX_%s.key", playerName), nil
end

local function tryReadSavedKey(filePath: string): string?
	local isfileFn = getEnvFunc("isfile")
	local readfileFn = getEnvFunc("readfile")
	if not isfileFn or not readfileFn then
		return nil
	end
	local okExists, exists = pcall(isfileFn, filePath)
	if not okExists or not exists then
		return nil
	end
	local okRead, content = pcall(readfileFn, filePath)
	if okRead and type(content) == "string" then
		local trimmed = content:match("^%s*(.-)%s*$")
		if trimmed and trimmed ~= "" then
			return trimmed
		end
	end
	return nil
end

local function tryWriteSavedKey(filePath: string, folder: string?, keyValue: string): boolean
	local writefileFn = getEnvFunc("writefile")
	if not writefileFn then
		return false
	end
	if folder and folder ~= "" then
		local isfolderFn = getEnvFunc("isfolder")
		local makefolderFn = getEnvFunc("makefolder")
		if makefolderFn then
			local exists = false
			if isfolderFn then
				local okCheck, res = pcall(isfolderFn, folder)
				exists = okCheck and res == true
			end
			if not exists then
				pcall(makefolderFn, folder)
			end
		end
	end
	local ok = pcall(writefileFn, filePath, keyValue)
	return ok
end

local function tryCopyClipboard(text: string): boolean
	local copyFn = getEnvFunc("setclipboard") or getEnvFunc("toclipboard") or getEnvFunc("set_clipboard")
	if not copyFn then
		return false
	end
	local ok = pcall(copyFn, text)
	return ok
end

local function runValidatorFn(fn: KeyValidator, trimmed: string): (boolean, string?)
	local ok, valid, customMsg = pcall(fn, trimmed)
	if not ok then
		return false, "Verification error: " .. tostring(valid)
	end
	if valid then
		return true, customMsg
	end
	return false, (if type(customMsg) == "string" and customMsg ~= "" then customMsg else "Invalid key. Please try again.")
end

function KeySystem.Validate(options: KeySystemOptions, inputKey: string): (boolean, string?)
	local trimmed = (inputKey or ""):match("^%s*(.-)%s*$") or ""
	if trimmed == "" then
		return false, "Please enter a key first."
	end

	-- 1. KeyValidator (primary recommended API) or Verify alias
	local validatorFn = options.KeyValidator or options.Verify
	if type(validatorFn) == "function" then
		return runValidatorFn(validatorFn, trimmed)
	end

	-- 2. External API services array (if provided with Verify / KeyValidator callbacks)
	if type(options.API) == "table" and #options.API > 0 then
		local lastErr: string? = nil
		for _, service in ipairs(options.API) do
			if type(service) == "table" then
				local svcFn = service.KeyValidator or service.Verify or service.Validate
				if type(svcFn) == "function" then
					local ok, msg = runValidatorFn(svcFn, trimmed)
					if ok then
						return true, msg
					end
					lastErr = msg
				end
			elseif type(service) == "function" then
				local ok, msg = runValidatorFn(service, trimmed)
				if ok then
					return true, msg
				end
				lastErr = msg
			end
		end
		return false, lastErr or "Invalid key. Please try again."
	end

	-- 3. Key (function, string, or table) / Keys fallback
	local keySpec = options.Key
	if type(keySpec) == "function" then
		return runValidatorFn(keySpec, trimmed)
	end

	if type(keySpec) == "string" then
		if trimmed == keySpec then
			return true, nil
		end
		return false, "Invalid key. Please try again."
	end

	local list: { string }? = if type(keySpec) == "table" then keySpec :: { string } else options.Keys
	if type(list) == "table" then
		for _, validKey in ipairs(list) do
			if trimmed == tostring(validKey) then
				return true, nil
			end
		end
		return false, "Invalid key. Please try again."
	end

	return true, nil
end

function KeySystem.TryAutoUnlock(options: KeySystemOptions, windowFolder: string?): (boolean, string?)
	if options.SaveKey ~= true then
		return false, nil
	end
	local filePath = resolveKeyFilePath(options, windowFolder)
	local saved = tryReadSavedKey(filePath)
	if not saved then
		return false, nil
	end
	local ok = KeySystem.Validate(options, saved)
	if ok then
		return true, saved
	end
	return false, nil
end

function KeySystem.Show(
	screenGui: ScreenGui,
	options: KeySystemOptions,
	maid: any,
	windowTitle: string,
	windowFolder: string?,
	onUnlocked: (key: string) -> (),
	onCancelled: (() -> ())?
)
	local opts = options or {}
	local saveKey = opts.SaveKey == true
	local filePath, folderToEnsure = resolveKeyFilePath(opts, windowFolder)
	local keyUrl = opts.URL or opts.KeyUrl
	local hasKeyUrl = type(keyUrl) == "string" and keyUrl ~= ""

	local thumbOpts = opts.Thumbnail
	local hasThumbnail = type(thumbOpts) == "table" and thumbOpts.Image ~= nil and tostring(thumbOpts.Image) ~= ""
	local thumbWidth = if hasThumbnail and thumbOpts and thumbOpts.Width
		then math.clamp(thumbOpts.Width, 160, 260)
		else 210
	local formWidth = 376
	local modalWidth = if hasThumbnail then (thumbWidth + formWidth) else 396

	-- Soft dark backdrop overlay
	local overlay = Utility.Create("Frame", {
		Name = "KeySystemOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 140,
		Parent = screenGui,
	})
	Utility.Tween(overlay, { BackgroundTransparency = 0.42 }, Utility.TweenSmooth)

	-- Sleek Carbon/Theme Key Modal Card
	local modal = Utility.Create("Frame", {
		Name = "KeySystemModal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(modalWidth, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		ZIndex = 141,
		ThemeBind = {
			BackgroundColor3 = "WindowBackground",
		},
		Parent = overlay,
	})
	Utility.Corner(modal, Theme.Metrics.RadiusWindow)
	Utility.Stroke(modal, "WindowBorder", 1)

	-- Subtle top accent shimmer hairline
	local topAccentBar = Utility.Create("Frame", {
		Name = "TopAccentBar",
		Size = UDim2.new(1, 0, 0, 2),
		Position = UDim2.fromOffset(0, 0),
		ZIndex = 150,
		ThemeBind = {
			BackgroundColor3 = "Accent",
		},
		Parent = modal,
	})
	Utility.Create("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.92),
			NumberSequenceKeypoint.new(0.25, 0.2),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.75, 0.2),
			NumberSequenceKeypoint.new(1, 0.92),
		}),
		Parent = topAccentBar,
	})

	-- Responsive scaling for narrow/short mobile screens
	local modalScale = Utility.Create("UIScale", {
		Name = "ResponsiveScale",
		Scale = 0.92,
		Parent = modal,
	})
	local targetModalScale = 1
	local function updateModalScale()
		local cam = workspace.CurrentCamera
		local vp = if cam and cam.ViewportSize.X > 0 then cam.ViewportSize else Vector2.new(1280, 720)
		local scaleX = math.min(1, (vp.X - 24) / math.max(1, modalWidth))
		local scaleY = math.min(1, (vp.Y - 24) / 400)
		targetModalScale = math.clamp(math.min(scaleX, scaleY), 0.58, 1)
		modalScale.Scale = targetModalScale
	end
	updateModalScale()
	local cam = workspace.CurrentCamera
	if cam then
		maid:GiveTask(cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateModalScale))
	end

	-- Optional Left Visual Banner Panel (clean inset card with top pill & gradient)
	if hasThumbnail and thumbOpts then
		local thumbWrap = Utility.Create("Frame", {
			Name = "ThumbnailPanel",
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.new(0, thumbWidth, 1, 0),
			BackgroundTransparency = 1,
			ZIndex = 142,
			Parent = modal,
		})
		Utility.Padding(thumbWrap, 12, 0, 12, 12)

		local thumbCard = Utility.Create("Frame", {
			Name = "ThumbnailCard",
			Size = UDim2.fromScale(1, 1),
			ClipsDescendants = true,
			ZIndex = 142,
			ThemeBind = {
				BackgroundColor3 = "InsetBackground",
			},
			Parent = thumbWrap,
		})
		Utility.Corner(thumbCard, 12)
		Utility.Stroke(thumbCard, "CardBorder", 1)

		Utility.Create("ImageLabel", {
			Name = "ThumbnailImage",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = resolveImageAsset(thumbOpts.Image),
			ScaleType = Enum.ScaleType.Crop,
			ZIndex = 142,
			Parent = thumbCard,
		})

		-- Rich bottom vignette so title text pops cleanly
		local shade = Utility.Create("Frame", {
			Name = "ThumbnailShade",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.25,
			ZIndex = 143,
			Parent = thumbCard,
		})
		Utility.Create("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.72),
				NumberSequenceKeypoint.new(0.45, 0.58),
				NumberSequenceKeypoint.new(1, 0.06),
			}),
			Parent = shade,
		})

		-- Top-left brand pill on banner
		local brandPill = Utility.Create("Frame", {
			Name = "BrandPill",
			Position = UDim2.fromOffset(10, 10),
			Size = UDim2.fromOffset(0, 20),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = Color3.fromRGB(10, 10, 12),
			BackgroundTransparency = 0.28,
			ZIndex = 144,
			Parent = thumbCard,
		})
		Utility.Pill(brandPill)
		Utility.Stroke(brandPill, Color3.fromRGB(255, 255, 255), 1, 0.82)
		Utility.Padding(brandPill, 0, 8, 0, 8)
		Utility.Create("TextLabel", {
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Text = string.upper(windowTitle or "LUXYX"),
			TextSize = 9,
			FontFace = Theme.Fonts.Bold,
			TextColor3 = Color3.fromRGB(248, 250, 252),
			ZIndex = 145,
			Parent = brandPill,
		})

		if thumbOpts.Title and thumbOpts.Title ~= "" then
			Utility.Create("TextLabel", {
				Name = "ThumbnailTitle",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 12, 1, -12),
				Size = UDim2.new(1, -24, 0, 20),
				BackgroundTransparency = 1,
				Text = thumbOpts.Title,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				FontFace = Theme.Fonts.Bold,
				TextColor3 = Color3.fromRGB(252, 252, 252),
				ZIndex = 144,
				Parent = thumbCard,
			})
		end
	end

	-- Floating Top-Right Close Pill
	local closeBtn = Utility.Create("TextButton", {
		Name = "CloseButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.fromOffset(28, 28),
		Text = "",
		ZIndex = 148,
		ThemeBind = {
			BackgroundColor3 = "Surface",
		},
		Parent = modal,
	})
	Utility.Pill(closeBtn)
	local closeStroke = Utility.Stroke(closeBtn, "CardBorder", 1)

	local closeIcon = Icons.Create("x", 11, Theme.Current.TextSecondary, closeBtn)
	closeIcon.Container.AnchorPoint = Vector2.new(0.5, 0.5)
	closeIcon.Container.Position = UDim2.fromScale(0.5, 0.5)
	closeIcon.Container.ZIndex = 149

	-- Right (or Full) Form Column
	local formPanel = Utility.Create("Frame", {
		Name = "FormPanel",
		Position = UDim2.fromOffset(if hasThumbnail then thumbWidth else 0, 0),
		Size = UDim2.new(1, if hasThumbnail then -thumbWidth else 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 142,
		Parent = modal,
	})
	Utility.Padding(formPanel, 20, 20, 18, 20)
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 14),
		Parent = formPanel,
	})

	-- Draggable Header Section (clean medallion icon + crisp title stack)
	local header = Utility.Create("Frame", {
		Name = "Header",
		Size = UDim2.new(1, -34, 0, 42),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		ZIndex = 143,
		Parent = formPanel,
	})

	local iconBadge = Utility.Create("Frame", {
		Name = "KeyIconBadge",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(38, 38),
		ZIndex = 143,
		ThemeBind = {
			BackgroundColor3 = "Surface",
		},
		Parent = header,
	})
	Utility.Corner(iconBadge, 11)
	Utility.Stroke(iconBadge, "CardBorder", 1)

	local keyIcon = Icons.Create("key", 17, Theme.Current.Accent, iconBadge)
	keyIcon.Container.AnchorPoint = Vector2.new(0.5, 0.5)
	keyIcon.Container.Position = UDim2.fromScale(0.5, 0.5)
	keyIcon.Container.ZIndex = 144

	local titleStack = Utility.Create("Frame", {
		Name = "TitleStack",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 48, 0.5, 0),
		Size = UDim2.new(1, -48, 0, 38),
		BackgroundTransparency = 1,
		ZIndex = 143,
		Parent = header,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
		Parent = titleStack,
	})

	Utility.Create("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Text = opts.Title or windowTitle or "Key Verification",
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.ExtraBold,
		LayoutOrder = 1,
		ZIndex = 143,
		ThemeBind = {
			TextColor3 = "TextPrimary",
		},
		Parent = titleStack,
	})

	Utility.Create("TextLabel", {
		Name = "Subtitle",
		Size = UDim2.new(1, 0, 0, 14),
		BackgroundTransparency = 1,
		Text = opts.Subtitle or "Verify your access key to continue",
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.Regular,
		LayoutOrder = 2,
		ZIndex = 143,
		ThemeBind = {
			TextColor3 = "TextSecondary",
		},
		Parent = titleStack,
	})

	-- Optional Note Banner (sleek left accent bar + soft surface)
	if opts.Note and opts.Note ~= "" then
		local noteCard = Utility.Create("Frame", {
			Name = "NoteCard",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 2,
			ZIndex = 143,
			ThemeBind = {
				BackgroundColor3 = "Surface",
			},
			Parent = formPanel,
		})
		Utility.Corner(noteCard, 10)
		Utility.Stroke(noteCard, "SurfaceBorder", 1)
		Utility.Padding(noteCard, 10, 12, 10, 12)

		Utility.Create("TextLabel", {
			Name = "NoteText",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Text = opts.Note,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			FontFace = Theme.Fonts.Regular,
			ZIndex = 144,
			ThemeBind = {
				TextColor3 = "TextSecondary",
			},
			Parent = noteCard,
		})
	end

	-- Key Input Field with leading key icon & quick clear button
	local inputGroup = Utility.Create("Frame", {
		Name = "InputGroup",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		ZIndex = 143,
		Parent = formPanel,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
		Parent = inputGroup,
	})

	Utility.Create("TextLabel", {
		Name = "InputLabel",
		Size = UDim2.new(1, 0, 0, 14),
		BackgroundTransparency = 1,
		Text = "LICENSE / ACCESS KEY",
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Theme.Fonts.Bold,
		LayoutOrder = 1,
		ZIndex = 143,
		ThemeBind = {
			TextColor3 = "TextMuted",
		},
		Parent = inputGroup,
	})

	local inputBoxWrap = Utility.Create("Frame", {
		Name = "InputWrap",
		Size = UDim2.new(1, 0, 0, 42),
		LayoutOrder = 2,
		ZIndex = 143,
		ThemeBind = {
			BackgroundColor3 = "InsetBackground",
		},
		Parent = inputGroup,
	})
	Utility.Corner(inputBoxWrap, Theme.Metrics.RadiusControl)
	local inputStroke = Utility.Stroke(inputBoxWrap, "InputBorder", 1)
	Utility.Padding(inputBoxWrap, 0, 10, 0, 12)

	local inputIcon = Icons.Create("key", 14, Theme.Current.TextMuted, inputBoxWrap)
	inputIcon.Container.AnchorPoint = Vector2.new(0, 0.5)
	inputIcon.Container.Position = UDim2.new(0, 0, 0.5, 0)
	inputIcon.Container.ZIndex = 144

	local textBox = Utility.Create("TextBox", {
		Name = "KeyTextBox",
		Position = UDim2.fromOffset(22, 0),
		Size = UDim2.new(1, -46, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		PlaceholderText = opts.Placeholder or "Paste your key here...",
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		FontFace = Theme.Fonts.Mono,
		ZIndex = 144,
		ThemeBind = {
			TextColor3 = "TextPrimary",
			PlaceholderColor3 = "TextMuted",
		},
		Parent = inputBoxWrap,
	})

	local clearInputBtn = Utility.Create("TextButton", {
		Name = "ClearKeyBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(20, 20),
		BackgroundTransparency = 1,
		Text = "",
		Visible = false,
		ZIndex = 145,
		Parent = inputBoxWrap,
	})
	local clearInputIcon = Icons.Create("x", 10, Theme.Current.TextMuted, clearInputBtn)
	clearInputIcon.Container.AnchorPoint = Vector2.new(0.5, 0.5)
	clearInputIcon.Container.Position = UDim2.fromScale(0.5, 0.5)
	clearInputIcon.Container.ZIndex = 146

	maid:GiveTask(textBox:GetPropertyChangedSignal("Text"):Connect(function()
		clearInputBtn.Visible = textBox.Text ~= ""
	end))
	maid:GiveTask(clearInputBtn.MouseButton1Click:Connect(function()
		textBox.Text = ""
		textBox:CaptureFocus()
	end))

	-- Live Status Banner Pill
	local statusBanner = Utility.Create("Frame", {
		Name = "StatusBanner",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		LayoutOrder = 4,
		ZIndex = 143,
		ThemeBind = {
			BackgroundColor3 = "Surface",
		},
		Parent = formPanel,
	})
	Utility.Corner(statusBanner, 9)
	local statusStroke = Utility.Stroke(statusBanner, "CardBorder", 1)
	Utility.Padding(statusBanner, 8, 12, 8, 12)

	local statusLabel = Utility.Create("TextLabel", {
		Name = "StatusMessage",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = "",
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Theme.Fonts.Medium,
		ZIndex = 144,
		TextColor3 = Theme.Current.TextSecondary,
		Parent = statusBanner,
	})

	-- Action Buttons Row (with crisp icons)
	local actionsRow = Utility.Create("Frame", {
		Name = "ActionsRow",
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundTransparency = 1,
		LayoutOrder = 5,
		ZIndex = 143,
		Parent = formPanel,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
		Parent = actionsRow,
	})

	local getKeyBtn: TextButton? = nil
	local getKeyIcon: Icons.IconHandle? = nil
	if hasKeyUrl then
		getKeyBtn = Utility.Create("TextButton", {
			Name = "GetKeyButton",
			Size = UDim2.new(0.42, -5, 1, 0),
			Text = "",
			LayoutOrder = 1,
			ZIndex = 144,
			ThemeBind = {
				BackgroundColor3 = "Surface",
			},
			Parent = actionsRow,
		})
		Utility.Corner(getKeyBtn :: TextButton, Theme.Metrics.RadiusControl)
		local getKeyStroke = Utility.Stroke(getKeyBtn :: TextButton, "CardBorder", 1)

		local gkContent = Utility.Create("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 145,
			Parent = getKeyBtn,
		})
		Utility.Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 7),
			Parent = gkContent,
		})

		getKeyIcon = Icons.Create("copy", 13, Theme.Current.TextSecondary, gkContent)
		if getKeyIcon then
			getKeyIcon.Container.LayoutOrder = 1
			getKeyIcon.Container.ZIndex = 146
		end

		Utility.Create("TextLabel", {
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Text = opts.GetKeyText or "Get Key",
			TextSize = 13,
			FontFace = Theme.Fonts.SemiBold,
			LayoutOrder = 2,
			ZIndex = 146,
			ThemeBind = {
				TextColor3 = "TextPrimary",
			},
			Parent = gkContent,
		})

		maid:GiveTask((getKeyBtn :: TextButton).MouseEnter:Connect(function()
			Utility.Tween(getKeyBtn :: TextButton, { BackgroundColor3 = Theme.Current.SurfaceHover }, Utility.TweenFast)
			Utility.Tween(getKeyStroke, { Color = Theme.Current.CardBorderHover }, Utility.TweenFast)
			if getKeyIcon then
				getKeyIcon:SetColor(Theme.Current.TextPrimary, true)
			end
		end))
		maid:GiveTask((getKeyBtn :: TextButton).MouseLeave:Connect(function()
			Utility.Tween(getKeyBtn :: TextButton, { BackgroundColor3 = Theme.Current.Surface }, Utility.TweenFast)
			Utility.Tween(getKeyStroke, { Color = Theme.Current.CardBorder }, Utility.TweenFast)
			if getKeyIcon then
				getKeyIcon:SetColor(Theme.Current.TextSecondary, true)
			end
		end))
	end

	local verifyBtn = Utility.Create("TextButton", {
		Name = "VerifyButton",
		Size = if hasKeyUrl then UDim2.new(0.58, -5, 1, 0) else UDim2.fromScale(1, 1),
		Text = "",
		LayoutOrder = 2,
		ZIndex = 144,
		ThemeBind = {
			BackgroundColor3 = "ButtonBackground",
		},
		Parent = actionsRow,
	})
	Utility.Corner(verifyBtn, Theme.Metrics.RadiusControl)

	local verifyContent = Utility.Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 145,
		Parent = verifyBtn,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 7),
		Parent = verifyContent,
	})

	local verifyIcon = Icons.Create("check", 13, Theme.Current.ButtonText, verifyContent)
	verifyIcon.Container.LayoutOrder = 1
	verifyIcon.Container.ZIndex = 146

	local verifyLabel = Utility.Create("TextLabel", {
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = opts.VerifyText or "Unlock",
		TextSize = 13,
		FontFace = Theme.Fonts.Bold,
		LayoutOrder = 2,
		ZIndex = 146,
		ThemeBind = {
			TextColor3 = "ButtonText",
		},
		Parent = verifyContent,
	})

	-- Subtle footer hint
	Utility.Create("TextLabel", {
		Name = "FooterHint",
		Size = UDim2.new(1, 0, 0, 14),
		BackgroundTransparency = 1,
		Text = if saveKey then "Key is saved automatically · Press Enter to unlock" else "Press Enter to verify your key",
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Theme.Fonts.Regular,
		LayoutOrder = 6,
		ZIndex = 143,
		ThemeBind = {
			TextColor3 = "TextMuted",
		},
		Parent = formPanel,
	})

	Utility.MakeDraggable(header, modal, maid)

	local busy = false
	local closed = false

	local function setStatus(msg: string, color: Color3)
		statusLabel.Text = msg
		statusLabel.TextColor3 = color
		statusStroke.Color = color
		statusBanner.Visible = msg ~= ""
	end

	local function shakeModal()
		local basePos = modal.Position
		task.spawn(function()
			local offsets = { -8, 8, -5, 5, -2, 0 }
			for _, dx in ipairs(offsets) do
				if closed or not modal.Parent then
					return
				end
				modal.Position = UDim2.new(basePos.X.Scale, basePos.X.Offset + dx, basePos.Y.Scale, basePos.Y.Offset)
				task.wait(0.03)
			end
			if not closed and modal.Parent then
				modal.Position = basePos
			end
		end)
	end

	local function submitKey()
		if busy or closed then
			return
		end
		busy = true
		verifyLabel.Text = "Verifying..."
		setStatus("Checking your key...", Theme.Current.TextSecondary)

		local rawInput = textBox.Text
		task.spawn(function()
			local valid, msg = KeySystem.Validate(opts, rawInput)
			if closed then
				return
			end
			if valid then
				local trimmed = rawInput:match("^%s*(.-)%s*$") or rawInput
				if saveKey then
					tryWriteSavedKey(filePath, folderToEnsure, trimmed)
				end
				verifyLabel.Text = "Unlocked"
				setStatus(msg or "Key verified! Opening interface...", Theme.Current.Success)
				Utility.Tween(inputStroke, { Color = Theme.Current.Success }, Utility.TweenFast)
				inputIcon:SetColor(Theme.Current.Success, true)
				task.wait(0.28)
				if closed then
					return
				end
				closed = true
				overlay:Destroy()
				if opts.OnSuccess then
					Utility.SafeCall(opts.OnSuccess, trimmed)
				end
				onUnlocked(trimmed)
			else
				busy = false
				verifyLabel.Text = opts.VerifyText or "Unlock"
				setStatus(msg or "Invalid key. Please try again.", Theme.Current.Danger)
				Utility.Tween(inputStroke, { Color = Theme.Current.Danger }, Utility.TweenFast)
				inputIcon:SetColor(Theme.Current.Danger, true)
				shakeModal()
				if opts.OnFail then
					Utility.SafeCall(opts.OnFail, rawInput, msg)
				end
			end
		end)
	end

	maid:GiveTask(textBox.Focused:Connect(function()
		Utility.Tween(inputStroke, { Color = Theme.Current.InputFocusBorder }, Utility.TweenFast)
		inputIcon:SetColor(Theme.Current.Accent, true)
	end))
	maid:GiveTask(textBox.FocusLost:Connect(function(enterPressed: boolean)
		Utility.Tween(inputStroke, { Color = Theme.Current.InputBorder }, Utility.TweenFast)
		inputIcon:SetColor(Theme.Current.TextMuted, true)
		if enterPressed then
			submitKey()
		end
	end))

	maid:GiveTask(verifyBtn.MouseEnter:Connect(function()
		Utility.Tween(verifyBtn, { BackgroundColor3 = Theme.Current.ButtonHover }, Utility.TweenFast)
	end))
	maid:GiveTask(verifyBtn.MouseLeave:Connect(function()
		Utility.Tween(verifyBtn, { BackgroundColor3 = Theme.Current.ButtonBackground }, Utility.TweenFast)
	end))
	maid:GiveTask(verifyBtn.MouseButton1Down:Connect(function()
		Utility.Tween(verifyBtn, { BackgroundColor3 = Theme.Current.ButtonActive }, Utility.TweenFast)
	end))
	maid:GiveTask(verifyBtn.MouseButton1Up:Connect(function()
		Utility.Tween(verifyBtn, { BackgroundColor3 = Theme.Current.ButtonHover }, Utility.TweenFast)
	end))
	maid:GiveTask(verifyBtn.MouseButton1Click:Connect(submitKey))

	if getKeyBtn and hasKeyUrl then
		maid:GiveTask(getKeyBtn.MouseButton1Click:Connect(function()
			local copied = tryCopyClipboard(keyUrl :: string)
			if copied then
				setStatus("Key link copied to clipboard!", Theme.Current.Success)
			else
				setStatus("Key link: " .. (keyUrl :: string), Theme.Current.Info)
			end
		end))
	end

	maid:GiveTask(closeBtn.MouseEnter:Connect(function()
		Utility.Tween(closeBtn, { BackgroundColor3 = Theme.Current.SurfaceHover }, Utility.TweenFast)
		Utility.Tween(closeStroke, { Color = Theme.Current.Danger }, Utility.TweenFast)
		closeIcon:SetColor(Theme.Current.Danger, true)
	end))
	maid:GiveTask(closeBtn.MouseLeave:Connect(function()
		Utility.Tween(closeBtn, { BackgroundColor3 = Theme.Current.Surface }, Utility.TweenFast)
		Utility.Tween(closeStroke, { Color = Theme.Current.CardBorder }, Utility.TweenFast)
		closeIcon:SetColor(Theme.Current.TextSecondary, true)
	end))
	maid:GiveTask(closeBtn.MouseButton1Click:Connect(function()
		if closed then
			return
		end
		closed = true
		overlay:Destroy()
		if opts.OnClose then
			Utility.SafeCall(opts.OnClose)
		end
		if onCancelled then
			onCancelled()
		end
	end))

	maid:GiveTask(Theme.Changed:Connect(function(palette)
		keyIcon:SetColor(palette.Accent, false)
		inputIcon:SetColor(palette.TextMuted, false)
		clearInputIcon:SetColor(palette.TextMuted, false)
		closeIcon:SetColor(palette.TextSecondary, false)
		verifyIcon:SetColor(palette.ButtonText, false)
		if getKeyIcon then
			getKeyIcon:SetColor(palette.TextSecondary, false)
		end
	end))

	maid:GiveTask(overlay)

	modalScale.Scale = targetModalScale * 0.92
	modal.Position = UDim2.new(0.5, 0, 0.5, 14)
	Utility.Tween(modal, { Position = UDim2.fromScale(0.5, 0.5) }, Utility.TweenSpring)
	Utility.Tween(modalScale, { Scale = targetModalScale }, Utility.TweenSpring)

	return overlay
end

return KeySystem
