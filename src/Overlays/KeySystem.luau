--!strict
--[[
	luxyX - Overlays/KeySystem.luau
	v3.0 Unified Noir/Theme Key Verification Modal.
	Features:
	- Matches luxyX v3.0 shell (#0A0A0A canvas, #171717 surfaces, #111111 input, #FFFFFF primary action)
	- Top draggable chrome bar, player avatar identity footer, tactile button scale, smooth exit transition
	- True mobile responsiveness: side-by-side Thumbnail on desktop, compact top banner on narrow screens
	- Supports KeyValidator / Verify / Key (string, table, function) / Keys / RemoteKeyURL / API array
	- URL / KeyUrl "Get Key" clipboard copy + optional Discord invite copy button
	- SaveKey persistence + ClearSavedKey helper + invalid-key shake animation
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
	RemoteKeyURL: string?,
	URL: string?,
	KeyUrl: string?,
	Discord: string?,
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

local function tryDeleteSavedKey(filePath: string): boolean
	local delfileFn = getEnvFunc("delfile")
	local isfileFn = getEnvFunc("isfile")
	if not delfileFn then
		return false
	end
	if isfileFn then
		local okCheck, exists = pcall(isfileFn, filePath)
		if not okCheck or not exists then
			return false
		end
	end
	local ok = pcall(delfileFn, filePath)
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

function KeySystem.ClearSavedKey(options: KeySystemOptions?, windowFolder: string?): boolean
	local filePath = resolveKeyFilePath(options or {}, windowFolder)
	return tryDeleteSavedKey(filePath)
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

	-- 2. Optional RemoteKeyURL (newline-separated or single plain-text key list via HttpGet)
	if type(options.RemoteKeyURL) == "string" and options.RemoteKeyURL ~= "" then
		local okHttp, body = pcall(function()
			return (game :: any):HttpGet(options.RemoteKeyURL)
		end)
		if not okHttp or type(body) ~= "string" then
			return false, "Failed to reach key server. Please try again."
		end
		for line in body:gmatch("[^\r\n]+") do
			local candidate = line:match("^%s*(.-)%s*$")
			if candidate and candidate ~= "" and trimmed == candidate then
				return true, nil
			end
		end
		return false, "Invalid key. Please try again."
	end

	-- 3. External API services array (if provided with Verify / KeyValidator callbacks)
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

	-- 4. Key (function, string, or table) / Keys fallback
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
	local M = Theme.Metrics
	local opts = options or {}
	local saveKey = opts.SaveKey == true
	local filePath, folderToEnsure = resolveKeyFilePath(opts, windowFolder)
	local keyUrl = opts.URL or opts.KeyUrl
	local hasKeyUrl = type(keyUrl) == "string" and keyUrl ~= ""
	local discordUrl = opts.Discord
	local hasDiscord = type(discordUrl) == "string" and discordUrl ~= ""
	local localPlayer = Players.LocalPlayer

	local thumbOpts = opts.Thumbnail
	local hasThumbnail = type(thumbOpts) == "table" and thumbOpts.Image ~= nil and tostring(thumbOpts.Image) ~= ""
	local thumbWidth = if hasThumbnail and thumbOpts and thumbOpts.Width
		then math.clamp(thumbOpts.Width, 170, 240)
		else 206
	local desktopFormWidth = 372
	local desktopModalWidth = if hasThumbnail then (thumbWidth + desktopFormWidth) else 400

	-- Dimmed full-screen backdrop
	local overlay = Utility.Create("Frame", {
		Name = "KeySystemOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 140,
		Parent = screenGui,
	})
	Utility.Tween(overlay, { BackgroundTransparency = 0.46 }, Utility.TweenSmooth)

	-- Main v3.0 Carbon Modal Shell (#0A0A0A)
	local modal = Utility.Create("Frame", {
		Name = "KeySystemModal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(desktopModalWidth, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		ZIndex = 141,
		ThemeBind = {
			BackgroundColor3 = "WindowBackground",
		},
		Parent = overlay,
	})
	Utility.Corner(modal, M.RadiusWindow)
	Utility.Stroke(modal, "WindowBorder", 1)

	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 0),
		Parent = modal,
	})

	-- Subtle top accent shimmer line (sits seamlessly at top of modal)
	local topAccentBar = Utility.Create("Frame", {
		Name = "TopAccentBar",
		Size = UDim2.new(1, 0, 0, 2),
		LayoutOrder = 0,
		ZIndex = 150,
		ThemeBind = {
			BackgroundColor3 = "Accent",
		},
		Parent = modal,
	})
	Utility.Create("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.94),
			NumberSequenceKeypoint.new(0.25, 0.2),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.75, 0.2),
			NumberSequenceKeypoint.new(1, 0.94),
		}),
		Parent = topAccentBar,
	})

	-- ========================================================================
	-- TOP DRAGGABLE CHROME HEADER BAR (44px, unified with luxyX Window TopBar)
	-- ========================================================================
	local topBar = Utility.Create("Frame", {
		Name = "TopBar",
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		ZIndex = 143,
		Parent = modal,
	})
	Utility.Padding(topBar, 0, 12, 0, 14)

	local topLeft = Utility.Create("Frame", {
		Name = "TopLeft",
		Size = UDim2.new(1, -36, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 144,
		Parent = topBar,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = topLeft,
	})

	local keyBadge = Utility.Create("Frame", {
		Name = "KeyIconBadge",
		Size = UDim2.fromOffset(24, 24),
		LayoutOrder = 1,
		ZIndex = 144,
		ThemeBind = {
			BackgroundColor3 = "Surface",
		},
		Parent = topLeft,
	})
	Utility.Corner(keyBadge, M.RadiusSmall)
	Utility.Stroke(keyBadge, "SurfaceBorder", 1)

	local keyIcon = Icons.Create("key", 12, Theme.Current.Accent, keyBadge)
	keyIcon.Container.AnchorPoint = Vector2.new(0.5, 0.5)
	keyIcon.Container.Position = UDim2.fromScale(0.5, 0.5)
	keyIcon.Container.ZIndex = 145

	Utility.Create("TextLabel", {
		Name = "BrandTitle",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = windowTitle or "luxyX",
		TextSize = 13,
		FontFace = Theme.Fonts.Bold,
		LayoutOrder = 2,
		ZIndex = 144,
		ThemeBind = {
			TextColor3 = "TextPrimary",
		},
		Parent = topLeft,
	})

	local authPill = Utility.Create("Frame", {
		Name = "AuthPill",
		Size = UDim2.fromOffset(0, 19),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 3,
		ZIndex = 144,
		ThemeBind = {
			BackgroundColor3 = "Surface",
		},
		Parent = topLeft,
	})
	Utility.Pill(authPill)
	Utility.Stroke(authPill, "SurfaceBorder", 1)
	Utility.Padding(authPill, 0, 7, 0, 7)
	Utility.Create("TextLabel", {
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = "KEY SYSTEM",
		TextSize = 9,
		FontFace = Theme.Fonts.Bold,
		ZIndex = 145,
		ThemeBind = {
			TextColor3 = "TextMuted",
		},
		Parent = authPill,
	})

	local closeBtn = Utility.Create("TextButton", {
		Name = "CloseButton",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(26, 26),
		Text = "",
		ZIndex = 146,
		ThemeBind = {
			BackgroundColor3 = "Surface",
		},
		Parent = topBar,
	})
	Utility.Pill(closeBtn)
	local closeStroke = Utility.Stroke(closeBtn, "SurfaceBorder", 1)

	local closeIcon = Icons.Create("x", 10, Theme.Current.TextSecondary, closeBtn)
	closeIcon.Container.AnchorPoint = Vector2.new(0.5, 0.5)
	closeIcon.Container.Position = UDim2.fromScale(0.5, 0.5)
	closeIcon.Container.ZIndex = 147

	-- Hairline Divider below TopBar
	Utility.Create("Frame", {
		Name = "TopDivider",
		Size = UDim2.new(1, 0, 0, 1),
		LayoutOrder = 2,
		ZIndex = 142,
		ThemeBind = {
			BackgroundColor3 = "Divider",
		},
		Parent = modal,
	})

	-- ========================================================================
	-- MAIN BODY CONTAINER (Desktop: Side-by-Side | Mobile: Stacked Column)
	-- ========================================================================
	local bodyShell = Utility.Create("Frame", {
		Name = "BodyShell",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		ZIndex = 142,
		Parent = modal,
	})
	local bodyLayout = Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 0),
		Parent = bodyShell,
	})

	-- Optional Visual Thumbnail Panel (synced smoothly to form height on desktop, 108px banner on mobile)
	local thumbWrap: Frame? = nil
	local thumbPadding: UIPadding? = nil
	if hasThumbnail and thumbOpts then
		thumbWrap = Utility.Create("Frame", {
			Name = "ThumbnailPanel",
			Size = UDim2.fromOffset(thumbWidth, 240),
			BackgroundTransparency = 1,
			LayoutOrder = 1,
			ZIndex = 142,
			Parent = bodyShell,
		})
		thumbPadding = Utility.Padding(thumbWrap :: Frame, 14, 0, 14, 14)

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
		Utility.Corner(thumbCard, M.RadiusCard)
		Utility.Stroke(thumbCard, "SurfaceBorder", 1)

		Utility.Create("ImageLabel", {
			Name = "ThumbnailImage",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = resolveImageAsset(thumbOpts.Image),
			ScaleType = Enum.ScaleType.Crop,
			ZIndex = 142,
			Parent = thumbCard,
		})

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
				NumberSequenceKeypoint.new(0.45, 0.56),
				NumberSequenceKeypoint.new(1, 0.05),
			}),
			Parent = shade,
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

	-- Form Column
	local formPanel = Utility.Create("Frame", {
		Name = "FormPanel",
		Size = UDim2.new(0, if hasThumbnail then desktopFormWidth else desktopModalWidth, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		ZIndex = 142,
		Parent = bodyShell,
	})
	Utility.Padding(formPanel, 16, 18, 16, 18)
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 12),
		Parent = formPanel,
	})

	-- Title & Subtitle Stack
	local headingStack = Utility.Create("Frame", {
		Name = "HeadingStack",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		ZIndex = 143,
		Parent = formPanel,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 3),
		Parent = headingStack,
	})

	Utility.Create("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Text = opts.Title or "Access Required",
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.ExtraBold,
		LayoutOrder = 1,
		ZIndex = 143,
		ThemeBind = {
			TextColor3 = "TextPrimary",
		},
		Parent = headingStack,
	})

	Utility.Create("TextLabel", {
		Name = "Subtitle",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = opts.Subtitle or "Enter your license key below to unlock the interface.",
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Theme.Fonts.Regular,
		LayoutOrder = 2,
		ZIndex = 143,
		ThemeBind = {
			TextColor3 = "TextSecondary",
		},
		Parent = headingStack,
	})

	-- Optional Note Callout Card (#171717 Surface with left accent pill)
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
		Utility.Corner(noteCard, M.RadiusControl)
		Utility.Stroke(noteCard, "SurfaceBorder", 1)

		local noteBar = Utility.Create("Frame", {
			Name = "NoteAccent",
			Position = UDim2.fromOffset(7, 9),
			Size = UDim2.new(0, 3, 1, -18),
			ZIndex = 144,
			ThemeBind = {
				BackgroundColor3 = "Accent",
			},
			Parent = noteCard,
		})
		Utility.Pill(noteBar)

		local noteInner = Utility.Create("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			ZIndex = 144,
			Parent = noteCard,
		})
		Utility.Padding(noteInner, 9, 12, 9, 17)

		Utility.Create("TextLabel", {
			Name = "NoteText",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Text = opts.Note,
			TextSize = 11,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			FontFace = Theme.Fonts.Regular,
			ZIndex = 144,
			ThemeBind = {
				TextColor3 = "TextSecondary",
			},
			Parent = noteInner,
		})
	end

	-- Access Key Input Group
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

	local inputLabelRow = Utility.Create("Frame", {
		Name = "InputLabelRow",
		Size = UDim2.new(1, 0, 0, 14),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		ZIndex = 143,
		Parent = inputGroup,
	})

	Utility.Create("TextLabel", {
		Name = "InputLabel",
		Size = UDim2.new(0.65, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "ACCESS KEY",
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Theme.Fonts.Bold,
		ZIndex = 143,
		ThemeBind = {
			TextColor3 = "TextMuted",
		},
		Parent = inputLabelRow,
	})

	if saveKey then
		Utility.Create("TextLabel", {
			Name = "AutoSaveTag",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0.35, 0, 1, 0),
			BackgroundTransparency = 1,
			Text = "AUTO-SAVE ON",
			TextSize = 9,
			TextXAlignment = Enum.TextXAlignment.Right,
			FontFace = Theme.Fonts.Bold,
			ZIndex = 143,
			ThemeBind = {
				TextColor3 = "Success",
			},
			Parent = inputLabelRow,
		})
	end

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
	Utility.Corner(inputBoxWrap, M.RadiusControl)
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

	-- Live Status Pill Banner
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
	Utility.Corner(statusBanner, M.RadiusControl)
	local statusStroke = Utility.Stroke(statusBanner, "CardBorder", 1)

	local statusStrip = Utility.Create("Frame", {
		Name = "StatusStrip",
		Position = UDim2.fromOffset(6, 7),
		Size = UDim2.new(0, 3, 1, -14),
		BackgroundColor3 = Theme.Current.Info,
		ZIndex = 144,
		Parent = statusBanner,
	})
	Utility.Pill(statusStrip)

	local statusInner = Utility.Create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 144,
		Parent = statusBanner,
	})
	Utility.Padding(statusInner, 8, 11, 8, 16)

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
		Parent = statusInner,
	})

	-- Primary & Secondary Action Buttons Row
	local actionsRow = Utility.Create("Frame", {
		Name = "ActionsRow",
		Size = UDim2.new(1, 0, 0, M.ButtonHeight),
		BackgroundTransparency = 1,
		LayoutOrder = 5,
		ZIndex = 143,
		Parent = formPanel,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = actionsRow,
	})

	local getKeyBtn: TextButton? = nil
	local getKeyIcon: Icons.IconHandle? = nil
	if hasKeyUrl then
		local gkHolder = Utility.Create("Frame", {
			Size = if hasDiscord then UDim2.new(0.32, -5, 1, 0) else UDim2.new(0.42, -4, 1, 0),
			BackgroundTransparency = 1,
			LayoutOrder = 1,
			ZIndex = 144,
			Parent = actionsRow,
		})
		getKeyBtn = Utility.Create("TextButton", {
			Name = "GetKeyButton",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Text = "",
			ZIndex = 144,
			ThemeBind = {
				BackgroundColor3 = "Surface",
			},
			Parent = gkHolder,
		})
		Utility.Corner(getKeyBtn :: TextButton, M.RadiusControl)
		local getKeyStroke = Utility.Stroke(getKeyBtn :: TextButton, "CardBorder", 1)
		local gkScale = Utility.Create("UIScale", { Scale = 1, Parent = getKeyBtn })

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
			Padding = UDim.new(0, 6),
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
			TextSize = 12,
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
			Utility.Tween(gkScale, { Scale = 1 }, Utility.TweenFast)
			Utility.Tween(getKeyBtn :: TextButton, { BackgroundColor3 = Theme.Current.Surface }, Utility.TweenFast)
			Utility.Tween(getKeyStroke, { Color = Theme.Current.CardBorder }, Utility.TweenFast)
			if getKeyIcon then
				getKeyIcon:SetColor(Theme.Current.TextSecondary, true)
			end
		end))
		maid:GiveTask((getKeyBtn :: TextButton).MouseButton1Down:Connect(function()
			Utility.Tween(gkScale, { Scale = 0.98 }, Utility.TweenFast)
		end))
		maid:GiveTask((getKeyBtn :: TextButton).MouseButton1Up:Connect(function()
			Utility.Tween(gkScale, { Scale = 1 }, Utility.TweenFast)
		end))
	end

	local discordBtn: TextButton? = nil
	if hasDiscord then
		local dcHolder = Utility.Create("Frame", {
			Size = if hasKeyUrl then UDim2.new(0.24, -5, 1, 0) else UDim2.new(0.36, -4, 1, 0),
			BackgroundTransparency = 1,
			LayoutOrder = 2,
			ZIndex = 144,
			Parent = actionsRow,
		})
		discordBtn = Utility.Create("TextButton", {
			Name = "DiscordButton",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Text = "Discord",
			TextSize = 12,
			FontFace = Theme.Fonts.SemiBold,
			ZIndex = 144,
			ThemeBind = {
				BackgroundColor3 = "Surface",
				TextColor3 = "TextPrimary",
			},
			Parent = dcHolder,
		})
		Utility.Corner(discordBtn :: TextButton, M.RadiusControl)
		local dcStroke = Utility.Stroke(discordBtn :: TextButton, "CardBorder", 1)
		local dcScale = Utility.Create("UIScale", { Scale = 1, Parent = discordBtn })

		maid:GiveTask((discordBtn :: TextButton).MouseEnter:Connect(function()
			Utility.Tween(discordBtn :: TextButton, { BackgroundColor3 = Theme.Current.SurfaceHover }, Utility.TweenFast)
			Utility.Tween(dcStroke, { Color = Theme.Current.CardBorderHover }, Utility.TweenFast)
		end))
		maid:GiveTask((discordBtn :: TextButton).MouseLeave:Connect(function()
			Utility.Tween(dcScale, { Scale = 1 }, Utility.TweenFast)
			Utility.Tween(discordBtn :: TextButton, { BackgroundColor3 = Theme.Current.Surface }, Utility.TweenFast)
			Utility.Tween(dcStroke, { Color = Theme.Current.CardBorder }, Utility.TweenFast)
		end))
		maid:GiveTask((discordBtn :: TextButton).MouseButton1Down:Connect(function()
			Utility.Tween(dcScale, { Scale = 0.98 }, Utility.TweenFast)
		end))
		maid:GiveTask((discordBtn :: TextButton).MouseButton1Up:Connect(function()
			Utility.Tween(dcScale, { Scale = 1 }, Utility.TweenFast)
		end))
	end

	local verifyWidth = if hasKeyUrl and hasDiscord
		then UDim2.new(0.44, -6, 1, 0)
		elseif hasKeyUrl then UDim2.new(0.58, -4, 1, 0)
		elseif hasDiscord then UDim2.new(0.64, -4, 1, 0)
		else UDim2.fromScale(1, 1)

	local verifyHolder = Utility.Create("Frame", {
		Size = verifyWidth,
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		ZIndex = 144,
		Parent = actionsRow,
	})

	local verifyBtn = Utility.Create("TextButton", {
		Name = "VerifyButton",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 144,
		ThemeBind = {
			BackgroundColor3 = "ButtonBackground",
		},
		Parent = verifyHolder,
	})
	Utility.Corner(verifyBtn, M.RadiusControl)
	local verifyScale = Utility.Create("UIScale", { Scale = 1, Parent = verifyBtn })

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

	-- ========================================================================
	-- PLAYER IDENTITY FOOTER BAR (unified with luxyX Sidebar Profile Footer)
	-- ========================================================================
	Utility.Create("Frame", {
		Name = "FooterDivider",
		Size = UDim2.new(1, 0, 0, 1),
		LayoutOrder = 4,
		ZIndex = 142,
		ThemeBind = {
			BackgroundColor3 = "Divider",
		},
		Parent = modal,
	})

	local footerBar = Utility.Create("Frame", {
		Name = "FooterBar",
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundTransparency = 1,
		LayoutOrder = 5,
		ZIndex = 143,
		Parent = modal,
	})
	Utility.Padding(footerBar, 0, 14, 0, 14)

	local footerLeft = Utility.Create("Frame", {
		Size = UDim2.new(1, -86, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 144,
		Parent = footerBar,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 7),
		Parent = footerLeft,
	})

	local miniAvatar = Utility.Create("ImageLabel", {
		Name = "MiniAvatar",
		Size = UDim2.fromOffset(18, 18),
		Image = if localPlayer and localPlayer.UserId > 0
			then `rbxthumb://type=AvatarHeadShot&id={localPlayer.UserId}&w=60&h=60`
			else "",
		ScaleType = Enum.ScaleType.Crop,
		LayoutOrder = 1,
		ZIndex = 144,
		ThemeBind = {
			BackgroundColor3 = "InsetBackground",
		},
		Parent = footerLeft,
	})
	Utility.Pill(miniAvatar)
	Utility.Stroke(miniAvatar, "CardBorder", 1)

	Utility.Create("TextLabel", {
		Name = "PlayerIdentity",
		Size = UDim2.new(1, -26, 1, 0),
		BackgroundTransparency = 1,
		Text = if localPlayer then ("Signed in as " .. localPlayer.DisplayName) else "Guest Session",
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.Medium,
		LayoutOrder = 2,
		ZIndex = 144,
		ThemeBind = {
			TextColor3 = "TextMuted",
		},
		Parent = footerLeft,
	})

	Utility.Create("TextLabel", {
		Name = "EnterHint",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(80, 16),
		BackgroundTransparency = 1,
		Text = "Enter to unlock",
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		FontFace = Theme.Fonts.Regular,
		ZIndex = 144,
		ThemeBind = {
			TextColor3 = "TextMuted",
		},
		Parent = footerBar,
	})

	-- Responsive Desktop vs Mobile Layout + Exact Thumbnail Height Sync
	local modalScale = Utility.Create("UIScale", {
		Name = "ResponsiveScale",
		Scale = 1,
		Parent = modal,
	})
	local targetModalScale = 1
	local stackedMobile = false

	local function syncThumbnailHeight()
		if not thumbWrap or stackedMobile then
			return
		end
		local h = formPanel.AbsoluteSize.Y
		if h > 100 then
			thumbWrap.Size = UDim2.fromOffset(thumbWidth, h)
		end
	end
	maid:GiveTask(formPanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncThumbnailHeight))

	local function updateResponsiveModal()
		local cam = workspace.CurrentCamera
		local vp = if cam and cam.ViewportSize.X > 0 then cam.ViewportSize else Vector2.new(1280, 720)
		local shouldStack = hasThumbnail and vp.X < 620
		stackedMobile = shouldStack

		local activeWidth = if shouldStack then math.min(372, math.max(300, math.round(vp.X - 24))) else desktopModalWidth
		modal.Size = UDim2.fromOffset(activeWidth, 0)

		if shouldStack then
			bodyLayout.FillDirection = Enum.FillDirection.Vertical
			if thumbWrap and thumbPadding then
				thumbWrap.Size = UDim2.new(1, 0, 0, 112)
				thumbPadding.PaddingTop = UDim.new(0, 12)
				thumbPadding.PaddingRight = UDim.new(0, 14)
				thumbPadding.PaddingBottom = UDim.new(0, 0)
				thumbPadding.PaddingLeft = UDim.new(0, 14)
			end
			formPanel.Size = UDim2.new(1, 0, 0, 0)
		else
			bodyLayout.FillDirection = Enum.FillDirection.Horizontal
			if thumbWrap and thumbPadding then
				thumbPadding.PaddingTop = UDim.new(0, 14)
				thumbPadding.PaddingRight = UDim.new(0, 0)
				thumbPadding.PaddingBottom = UDim.new(0, 14)
				thumbPadding.PaddingLeft = UDim.new(0, 14)
				syncThumbnailHeight()
			end
			formPanel.Size = UDim2.new(0, if hasThumbnail then desktopFormWidth else desktopModalWidth, 0, 0)
		end

		local scaleX = math.min(1, (vp.X - 20) / math.max(1, activeWidth))
		local scaleY = math.min(1, (vp.Y - 24) / 460)
		targetModalScale = math.clamp(math.min(scaleX, scaleY), 0.72, 1)
		modalScale.Scale = targetModalScale
	end

	updateResponsiveModal()
	task.defer(syncThumbnailHeight)
	local cam = workspace.CurrentCamera
	if cam then
		maid:GiveTask(cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveModal))
	end

	Utility.MakeDraggable(topBar, modal, maid)

	local busy = false
	local closed = false

	local function setStatus(msg: string, color: Color3)
		statusLabel.Text = msg
		statusLabel.TextColor3 = color
		statusStrip.BackgroundColor3 = color
		statusStroke.Color = color
		statusBanner.Visible = msg ~= ""
		task.defer(syncThumbnailHeight)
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

	local function dismissAndDestroy(afterFn: () -> ())
		Utility.Tween(modalScale, { Scale = targetModalScale * 0.94 }, Utility.TweenExit)
		Utility.Tween(overlay, { BackgroundTransparency = 1 }, Utility.TweenExit)
		task.delay(0.16, function()
			if overlay.Parent then
				overlay:Destroy()
			end
			afterFn()
		end)
	end

	local function submitKey()
		if busy or closed then
			return
		end
		busy = true
		verifyLabel.Text = "Verifying..."
		setStatus("Checking access key...", Theme.Current.TextSecondary)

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
				task.wait(0.24)
				if closed then
					return
				end
				closed = true
				dismissAndDestroy(function()
					if opts.OnSuccess then
						Utility.SafeCall(opts.OnSuccess, trimmed)
					end
					onUnlocked(trimmed)
				end)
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
		Utility.Tween(verifyScale, { Scale = 1 }, Utility.TweenFast)
		Utility.Tween(verifyBtn, { BackgroundColor3 = Theme.Current.ButtonBackground }, Utility.TweenFast)
	end))
	maid:GiveTask(verifyBtn.MouseButton1Down:Connect(function()
		Utility.Tween(verifyBtn, { BackgroundColor3 = Theme.Current.ButtonActive }, Utility.TweenFast)
		Utility.Tween(verifyScale, { Scale = 0.98 }, Utility.TweenFast)
	end))
	maid:GiveTask(verifyBtn.MouseButton1Up:Connect(function()
		Utility.Tween(verifyBtn, { BackgroundColor3 = Theme.Current.ButtonHover }, Utility.TweenFast)
		Utility.Tween(verifyScale, { Scale = 1 }, Utility.TweenFast)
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

	if discordBtn and hasDiscord then
		maid:GiveTask(discordBtn.MouseButton1Click:Connect(function()
			local copied = tryCopyClipboard(discordUrl :: string)
			if copied then
				setStatus("Discord invite copied to clipboard!", Theme.Current.Success)
			else
				setStatus("Discord: " .. (discordUrl :: string), Theme.Current.Info)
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
		Utility.Tween(closeStroke, { Color = Theme.Current.SurfaceBorder }, Utility.TweenFast)
		closeIcon:SetColor(Theme.Current.TextSecondary, true)
	end))
	maid:GiveTask(closeBtn.MouseButton1Click:Connect(function()
		if closed then
			return
		end
		closed = true
		dismissAndDestroy(function()
			if opts.OnClose then
				Utility.SafeCall(opts.OnClose)
			end
			if onCancelled then
				onCancelled()
			end
		end)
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
