--!strict
--[[
	luxyX - Layout/Window.luau
	v2.0 Seamless Monochrome Sidebar + Workspace Shell (#0A0A0A + #171717 + #FFFFFF).
	Features: Collapsible sidebar rail, live global search, breadcrumb header,
	minimalist monochrome window controls, floating restore dock, drag & resize.
]]

local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local Stats = game:GetService("Stats")

local ROOT = script.Parent.Parent
local Signal = require(ROOT.Core.Signal)
local Utility = require(ROOT.Core.Utility)
local Theme = require(ROOT.Core.Theme)
local Icons = require(ROOT.Core.Icons)
local ConfigManager = require(ROOT.Core.ConfigManager)
local Tooltip = require(ROOT.Overlays.Tooltip)
local Notification = require(ROOT.Overlays.Notification)
local KeySystem = require(ROOT.Overlays.KeySystem)
local Tab = require(ROOT.Layout.Tab)

export type WindowOptions = {
	Title: string?,
	Badge: string?,
	Subtitle: string?,
	FooterText: string?,
	Logo: (string | number | boolean)?,
	LogoIcon: (string | number | boolean)?,
	Size: UDim2?,
	MinSize: Vector2?,
	MaxSize: Vector2?,
	SidebarWidth: number?,
	ShowSearch: boolean?,
	Theme: (string | { [string]: Color3 })?,
	ToggleKey: Enum.KeyCode?,
	TabMaxWidth: number?,
	CloseBehavior: ("Hide" | "Destroy")?,
	DestroyExisting: boolean?,
	Watermark: boolean?,
	Resizable: boolean?,
	MobileMode: boolean?,
	Folder: string?,
	Parent: Instance?,
	OnClose: (() -> ())?,
	KeySystem: KeySystem.KeySystemOptions?,
}

local TOPBAR_HEIGHT = 48
local FOOTER_HEIGHT = 48
local SIDEBAR_COLLAPSED_WIDTH = 60
local DEFAULT_LOGO_ASSET = "rbxassetid://126529369233577"

local function formatDockTime(seconds: number): string
	local total = math.max(0, math.floor(seconds))
	local hours = math.floor(total / 3600)
	local mins = math.floor((total % 3600) / 60)
	local secs = total % 60
	if hours > 0 then
		return string.format("%02d:%02d:%02d", hours, mins, secs)
	end
	return string.format("%02d:%02d", mins, secs)
end

local function readDockPingMs(localPlayer: Player?): number
	local okStats, statsPing = pcall(function()
		local net = Stats:FindFirstChild("Network")
		if net then
			local serverStats = net:FindFirstChild("ServerStatsItem")
			if serverStats then
				local dataPing = serverStats:FindFirstChild("Data Ping")
				if dataPing and (dataPing :: any).GetValue then
					return (dataPing :: any):GetValue()
				end
			end
		end
		return nil
	end)
	if okStats and type(statsPing) == "number" and statsPing == statsPing and statsPing >= 0 then
		return math.round(statsPing)
	end
	if localPlayer then
		local okPlayer, netPing = pcall(function()
			return localPlayer:GetNetworkPing() * 1000
		end)
		if okPlayer and type(netPing) == "number" and netPing == netPing and netPing >= 0 then
			return math.round(netPing)
		end
	end
	return 0
end

local function resolveLogoAsset(logo: (string | number | boolean)?): string?
	if type(logo) == "number" then
		return "rbxassetid://" .. tostring(logo)
	end
	if type(logo) == "string" then
		if logo:match("^rbxassetid://") or logo:match("^rbxthumb://") or logo:match("^rbxasset://") then
			return logo
		end
		if logo:match("^%d+$") then
			return "rbxassetid://" .. logo
		end
	end
	return nil
end

local Window = {}
Window.__index = Window

function Window.new(options: WindowOptions, library: any)
	local opts = options or {}

	if opts.Theme then
		Theme.Set(opts.Theme)
	end
	if opts.Folder and opts.Folder ~= "" then
		ConfigManager.SetFolder(opts.Folder)
	end

	local maid = Signal.newMaid()
	local guiParent = Utility.GetSafeGuiParent(opts.Parent)
	local guiName = "luxyX_" .. (opts.Title or "Window")

	-- Automatically remove previous instance of the same window when re-executing
	if opts.DestroyExisting ~= false then
		for _, child in ipairs(guiParent:GetChildren()) do
			if child.Name == guiName and child:IsA("ScreenGui") then
				child:Destroy()
			end
		end
	end

	local screenGui = Utility.Create("ScreenGui", {
		Name = guiName,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 100,
		Parent = guiParent,
	})
	maid:GiveTask(screenGui)

	local tooltipManager = Tooltip.new(screenGui, maid)
	local notificationManager = Notification.new(screenGui, maid)

	local defaultSize = opts.Size or UDim2.fromOffset(920, 620)
	local minSize = opts.MinSize or Vector2.new(660, 440)
	local maxSize = opts.MaxSize or Vector2.new(1460, 960)
	local sidebarExpandedWidth = opts.SidebarWidth or 224
	local showSearch = if opts.ShowSearch == nil then true else opts.ShowSearch
	local resizable = opts.Resizable == true
	local forcedMobileMode: boolean? = opts.MobileMode
	local titleText = opts.Title or "luxyX"

	local function getViewportSize(): Vector2
		local cam = workspace.CurrentCamera
		if cam and cam.ViewportSize.X > 0 and cam.ViewportSize.Y > 0 then
			return cam.ViewportSize
		end
		return Vector2.new(1280, 720)
	end

	local isTouchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	local function computeResponsiveSize(targetSize: UDim2): UDim2
		local vp = getViewportSize()
		local padX = if vp.X < 640 then 16 else 28
		local padY = if vp.Y < 500 then 20 else 36
		local maxFitW = math.max(300, math.round(vp.X - padX))
		local maxFitH = math.max(260, math.round(vp.Y - padY))
		local w = math.min(targetSize.X.Offset, maxFitW)
		local h = math.min(targetSize.Y.Offset, maxFitH)
		return UDim2.fromOffset(w, h)
	end

	local function getDockTopY(): number
		local vp = getViewportSize()
		return if isTouchOnly or vp.Y < 500 then 48 else 16
	end

	local initialSize = computeResponsiveSize(defaultSize)

	-- Main Window Container (#0A0A0A pure carbon shell)
	local mainFrame = Utility.Create("Frame", {
		Name = "MainWindow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = initialSize,
		ClipsDescendants = true,
		ThemeBind = {
			BackgroundColor3 = "WindowBackground",
		},
		Parent = screenGui,
	})
	Utility.Corner(mainFrame, 16)

	local mainScale = Utility.Create("UIScale", {
		Name = "WindowScale",
		Scale = 1,
		Parent = mainFrame,
	})

	-- Crisp top-layer 360-degree rounded border overlay (prevents any child from overlapping outer stroke)
	local borderOverlay = Utility.Create("Frame", {
		Name = "BorderOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 50,
		Parent = mainFrame,
	})
	Utility.Corner(borderOverlay, 16)
	Utility.Stroke(borderOverlay, "WindowBorder", 1)

	-- Subtle festive snowfall overlay (active only when the "Christmas" theme is selected)
	local snowLayer = Utility.Create("Frame", {
		Name = "ChristmasSnowLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Visible = Theme.CurrentName == "Christmas",
		ZIndex = 45,
		Parent = mainFrame,
	})

	type SnowFlake = {
		frame: Frame,
		x: number,
		y: number,
		speedY: number,
		drift: number,
		phase: number,
	}
	local snowFlakes: { SnowFlake } = {}
	for i = 1, 24 do
		local sizePx = if i % 3 == 0 then 4 elseif i % 2 == 0 then 3 else 2
		local flake = Utility.Create("Frame", {
			Name = "Flake_" .. tostring(i),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(sizePx, sizePx),
			BackgroundColor3 = Color3.fromRGB(240, 248, 255),
			BackgroundTransparency = 0.45 + (i % 4) * 0.1,
			ZIndex = 45,
			Parent = snowLayer,
		})
		Utility.Pill(flake)
		local initX = ((i * 37) % 100) / 100
		local initY = ((i * 53) % 100) / 100
		flake.Position = UDim2.fromScale(initX, initY)
		table.insert(snowFlakes, {
			frame = flake,
			x = initX,
			y = initY,
			speedY = 0.045 + (i % 5) * 0.014,
			drift = 0.012 + (i % 3) * 0.006,
			phase = i * 0.85,
		})
	end

	-- Mobile Slide-Over Drawer Backdrop Scrim (only visible when mobile drawer is open)
	local drawerBackdrop = Utility.Create("TextButton", {
		Name = "DrawerBackdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 1,
		Text = "",
		Visible = false,
		ZIndex = 28,
		Parent = mainFrame,
	})

	-- ========================================================================
	-- LEFT SIDEBAR RAIL (#0E0E0E, rounded left corners + flush straight right edge)
	-- ========================================================================
	local sidebar = Utility.Create("Frame", {
		Name = "Sidebar",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(0, sidebarExpandedWidth, 1, 0),
		ClipsDescendants = true,
		ThemeBind = {
			BackgroundColor3 = "SidebarBackground",
		},
		Parent = mainFrame,
	})
	Utility.Corner(sidebar, 16)

	-- Squares off only the inner right edge of the rounded Sidebar so it meets Workspace flush
	Utility.Create("Frame", {
		Name = "RightEdgeMask",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 16, 1, 0),
		ZIndex = 0,
		ThemeBind = {
			BackgroundColor3 = "SidebarBackground",
		},
		Parent = sidebar,
	})

	-- Vertical Hairline Separator between Sidebar and Workspace
	Utility.Create("Frame", {
		Name = "SidebarDivider",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 1, 1, 0),
		ZIndex = 3,
		ThemeBind = {
			BackgroundColor3 = "Divider",
		},
		Parent = sidebar,
	})

	-- Sidebar Brand Header (Height = 56px, aligned seamlessly with TopBar)
	local sidebarHeader = Utility.Create("Frame", {
		Name = "SidebarHeader",
		Size = UDim2.new(1, -1, 0, TOPBAR_HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = sidebar,
	})
	local brandPadding = Utility.Padding(sidebarHeader, 0, 12, 0, 14)

	local brandLayout = Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
		Parent = sidebarHeader,
	})

	-- Brand Logo Mark (defaults to luxyX emblem image, supports custom assetId, procedural icon, or `Logo = false` letter badge)
	local logoOption: (string | number | boolean)? = if opts.Logo ~= nil then opts.Logo else opts.LogoIcon
	if logoOption == nil then
		logoOption = DEFAULT_LOGO_ASSET
	end
	local logoAsset = resolveLogoAsset(logoOption)

	local logoMark: Frame
	local logoIconHandle: Icons.IconHandle? = nil
	local logoLetter: TextLabel? = nil

	if logoAsset then
		logoMark = Utility.Create("Frame", {
			Name = "LogoMark",
			Size = UDim2.fromOffset(32, 32),
			BackgroundTransparency = 1,
			LayoutOrder = 1,
			Parent = sidebarHeader,
		})
		Utility.Create("ImageLabel", {
			Name = "LogoImage",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = logoAsset,
			ImageColor3 = Color3.fromRGB(255, 255, 255),
			ScaleType = Enum.ScaleType.Fit,
			Parent = logoMark,
		})
	else
		logoMark = Utility.Create("Frame", {
			Name = "LogoMark",
			Size = UDim2.fromOffset(28, 28),
			LayoutOrder = 1,
			ThemeBind = {
				BackgroundColor3 = "ButtonBackground",
			},
			Parent = sidebarHeader,
		})
		Utility.Corner(logoMark, 8)

		if type(logoOption) == "string" and logoOption ~= "" then
			logoIconHandle = Icons.Create(logoOption, 15, Theme.Current.ButtonText, logoMark)
			logoIconHandle.Container.AnchorPoint = Vector2.new(0.5, 0.5)
			logoIconHandle.Container.Position = UDim2.fromScale(0.5, 0.5)
		else
			local firstChar = string.upper(string.sub(titleText, 1, 1))
			logoLetter = Utility.Create("TextLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = if firstChar ~= "" then firstChar else "L",
				TextSize = 14,
				FontFace = Theme.Fonts.ExtraBold,
				ThemeBind = {
					TextColor3 = "ButtonText",
				},
				Parent = logoMark,
			})
		end
	end

	local brandTextStack = Utility.Create("Frame", {
		Name = "BrandText",
		Size = UDim2.new(1, if logoAsset then -44 else -40, 1, 0),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = sidebarHeader,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 1),
		Parent = brandTextStack,
	})

	local titleLabel = Utility.Create("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Text = titleText,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.ExtraBold,
		LayoutOrder = 1,
		ThemeBind = {
			TextColor3 = "TextPrimary",
		},
		Parent = brandTextStack,
	})

	local subtitleText = opts.Subtitle or opts.Badge or "UI Library"
	local subtitleLabel = Utility.Create("TextLabel", {
		Name = "Subtitle",
		Size = UDim2.new(1, 0, 0, 13),
		BackgroundTransparency = 1,
		Text = subtitleText,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.Medium,
		LayoutOrder = 2,
		ThemeBind = {
			TextColor3 = "TextMuted",
		},
		Parent = brandTextStack,
	})

	-- Live Search Box inside Sidebar (flows seamlessly under Brand Header)
	local searchTopOffset = TOPBAR_HEIGHT + 2
	local searchSectionHeight = if showSearch then 44 else 0
	local searchContainer: Frame? = nil
	local searchInput: TextBox? = nil

	if showSearch then
		searchContainer = Utility.Create("Frame", {
			Name = "SearchSection",
			Position = UDim2.fromOffset(0, searchTopOffset),
			Size = UDim2.new(1, -1, 0, searchSectionHeight),
			BackgroundTransparency = 1,
			ZIndex = 2,
			Parent = sidebar,
		})
		Utility.Padding(searchContainer :: Frame, 4, 12, 6, 12)

		local searchBoxFrame = Utility.Create("Frame", {
			Name = "SearchBox",
			Size = UDim2.fromScale(1, 1),
			ThemeBind = {
				BackgroundColor3 = "InputBackground",
			},
			Parent = searchContainer,
		})
		Utility.Corner(searchBoxFrame, 8)
		local searchStroke = Utility.Stroke(searchBoxFrame, "InputBorder", 1)
		Utility.Padding(searchBoxFrame, 0, 8, 0, 10)

		local searchIcon = Icons.Create("search", 12, Theme.Current.TextMuted, searchBoxFrame)
		searchIcon.Container.AnchorPoint = Vector2.new(0, 0.5)
		searchIcon.Container.Position = UDim2.new(0, 0, 0.5, 0)

		searchInput = Utility.Create("TextBox", {
			Name = "Input",
			Position = UDim2.fromOffset(19, 0),
			Size = UDim2.new(1, -36, 1, 0),
			BackgroundTransparency = 1,
			Text = "",
			PlaceholderText = "Search...",
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
			FontFace = Theme.Fonts.Regular,
			ThemeBind = {
				TextColor3 = "TextPrimary",
				PlaceholderColor3 = "TextMuted",
			},
			Parent = searchBoxFrame,
		})

		local clearBtn = Utility.Create("TextButton", {
			Name = "ClearSearch",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.fromOffset(16, 16),
			BackgroundTransparency = 1,
			Text = "",
			Visible = false,
			Parent = searchBoxFrame,
		})
		local clearIcon = Icons.Create("x", 9, Theme.Current.TextMuted, clearBtn)
		clearIcon.Container.AnchorPoint = Vector2.new(0.5, 0.5)
		clearIcon.Container.Position = UDim2.fromScale(0.5, 0.5)

		maid:GiveTask((searchInput :: TextBox).Focused:Connect(function()
			Utility.Tween(searchStroke, { Color = Theme.Current.InputFocusBorder }, Utility.TweenFast)
			searchIcon:SetColor(Theme.Current.TextPrimary, true)
		end))
		maid:GiveTask((searchInput :: TextBox).FocusLost:Connect(function()
			Utility.Tween(searchStroke, { Color = Theme.Current.InputBorder }, Utility.TweenFast)
			searchIcon:SetColor(Theme.Current.TextMuted, true)
		end))
		maid:GiveTask(clearBtn.MouseButton1Click:Connect(function()
			if searchInput then
				searchInput.Text = ""
			end
		end))
		maid:GiveTask(Theme.Changed:Connect(function(palette)
			searchIcon:SetColor(palette.TextMuted, false)
			clearIcon:SetColor(palette.TextMuted, false)
		end))
		maid:GiveTask((searchInput :: TextBox):GetPropertyChangedSignal("Text"):Connect(function()
			clearBtn.Visible = (searchInput :: TextBox).Text ~= ""
		end))
	end

	-- Sidebar Vertical Navigation Scroll
	local navTopY = searchTopOffset + searchSectionHeight
	local navScroll = Utility.Create("ScrollingFrame", {
		Name = "NavScroll",
		Position = UDim2.fromOffset(0, navTopY),
		Size = UDim2.new(1, -1, 1, -(navTopY + FOOTER_HEIGHT + 1)),
		BackgroundTransparency = 1,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 2,
		ScrollBarImageTransparency = 0.4,
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		ZIndex = 2,
		ThemeBind = {
			ScrollBarImageColor3 = "ScrollBar",
		},
		Parent = sidebar,
	})
	Utility.Padding(navScroll, 4, 10, 10, 10)

	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
		Parent = navScroll,
	})

	-- Sidebar Footer Bar
	Utility.Create("Frame", {
		Name = "FooterDivider",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -FOOTER_HEIGHT),
		Size = UDim2.new(1, -1, 0, 1),
		ZIndex = 2,
		ThemeBind = {
			BackgroundColor3 = "Divider",
		},
		Parent = sidebar,
	})

	local sidebarFooter = Utility.Create("Frame", {
		Name = "SidebarFooter",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, -1, 0, FOOTER_HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = sidebar,
	})
	Utility.Padding(sidebarFooter, 0, 10, 0, 14)

	local footerLeft = Utility.Create("Frame", {
		Name = "FooterStatus",
		Size = UDim2.new(1, -36, 1, 0),
		BackgroundTransparency = 1,
		Parent = sidebarFooter,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = footerLeft,
	})

	local localPlayer = Players.LocalPlayer

	-- Circular Roblox Avatar with corner online indicator + 2-line player identity
	local avatarWrap = Utility.Create("Frame", {
		Name = "AvatarWrap",
		Size = UDim2.fromOffset(28, 28),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = footerLeft,
	})

	local avatarFrame = Utility.Create("Frame", {
		Name = "AvatarFrame",
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		ThemeBind = {
			BackgroundColor3 = "InsetBackground",
		},
		Parent = avatarWrap,
	})
	Utility.Pill(avatarFrame)
	Utility.Stroke(avatarFrame, "CardBorder", 1)

	local avatarImage = Utility.Create("ImageLabel", {
		Name = "AvatarImage",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = if localPlayer and localPlayer.UserId > 0
			then `rbxthumb://type=AvatarHeadShot&id={localPlayer.UserId}&w=100&h=100`
			else "",
		ScaleType = Enum.ScaleType.Crop,
		Parent = avatarFrame,
	})
	Utility.Pill(avatarImage)

	if localPlayer and localPlayer.UserId > 0 then
		task.spawn(function()
			local okThumb, content = pcall(function()
				return Players:GetUserThumbnailAsync(
					localPlayer.UserId,
					Enum.ThumbnailType.HeadShot,
					Enum.ThumbnailSize.Size100x100
				)
			end)
			if okThumb and type(content) == "string" and content ~= "" and avatarImage.Parent then
				avatarImage.Image = content
			end
		end)
	end

	local statusDot = Utility.Create("Frame", {
		Name = "StatusDot",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 1, 1, 1),
		Size = UDim2.fromOffset(8, 8),
		ZIndex = 4,
		ThemeBind = {
			BackgroundColor3 = "Success",
		},
		Parent = avatarWrap,
	})
	Utility.Pill(statusDot)
	Utility.Stroke(statusDot, "SidebarBackground", 1.8)

	local footerIdentity = Utility.Create("Frame", {
		Name = "FooterIdentity",
		Size = UDim2.new(1, -38, 1, 0),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = footerLeft,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 1),
		Parent = footerIdentity,
	})

	local defaultFooter = opts.FooterText or (if localPlayer then localPlayer.DisplayName else "Online")
	local footerLabel = Utility.Create("TextLabel", {
		Name = "FooterText",
		Size = UDim2.new(1, 0, 0, 15),
		BackgroundTransparency = 1,
		Text = defaultFooter,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.Bold,
		LayoutOrder = 1,
		ThemeBind = {
			TextColor3 = "TextPrimary",
		},
		Parent = footerIdentity,
	})

	Utility.Create("TextLabel", {
		Name = "FooterSub",
		Size = UDim2.new(1, 0, 0, 12),
		BackgroundTransparency = 1,
		Text = if localPlayer then ("@" .. localPlayer.Name) else "Connected",
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Theme.Fonts.Regular,
		LayoutOrder = 2,
		ThemeBind = {
			TextColor3 = "TextMuted",
		},
		Parent = footerIdentity,
	})

	local collapseSidebarBtn = Utility.Create("TextButton", {
		Name = "ToggleSidebar",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundTransparency = 1,
		Text = "",
		ThemeBind = {
			BackgroundColor3 = "Surface",
		},
		Parent = sidebarFooter,
	})
	Utility.Corner(collapseSidebarBtn, 7)
	local collapseSidebarStroke = Utility.Stroke(collapseSidebarBtn, "SurfaceBorder", 1, 1)
	local collapseSidebarIcon = Icons.Create("panel-left", 14, Theme.Current.TextSecondary, collapseSidebarBtn)
	collapseSidebarIcon.Container.AnchorPoint = Vector2.new(0.5, 0.5)
	collapseSidebarIcon.Container.Position = UDim2.fromScale(0.5, 0.5)

	maid:GiveTask(collapseSidebarBtn.MouseEnter:Connect(function()
		Utility.Tween(collapseSidebarBtn, { BackgroundTransparency = 0 }, Utility.TweenFast)
		Utility.Tween(collapseSidebarStroke, { Transparency = 0 }, Utility.TweenFast)
		collapseSidebarIcon:SetColor(Theme.Current.TextPrimary, true)
	end))
	maid:GiveTask(collapseSidebarBtn.MouseLeave:Connect(function()
		Utility.Tween(collapseSidebarBtn, { BackgroundTransparency = 1 }, Utility.TweenFast)
		Utility.Tween(collapseSidebarStroke, { Transparency = 1 }, Utility.TweenFast)
		collapseSidebarIcon:SetColor(Theme.Current.TextSecondary, true)
	end))

	-- ========================================================================
	-- RIGHT MAIN WORKSPACE (#0A0A0A)
	-- ========================================================================
	local workspaceArea = Utility.Create("Frame", {
		Name = "Workspace",
		Position = UDim2.fromOffset(sidebarExpandedWidth, 0),
		Size = UDim2.new(1, -sidebarExpandedWidth, 1, 0),
		BackgroundTransparency = 1,
		Parent = mainFrame,
	})

	-- Top Command Header Bar (Height = 56px, Transparent so MainFrame's 14px corner is 100% flush!)
	local topBar = Utility.Create("Frame", {
		Name = "TopBar",
		Size = UDim2.new(1, 0, 0, TOPBAR_HEIGHT),
		BackgroundTransparency = 1,
		Parent = workspaceArea,
	})
	local topBarPadding = Utility.Padding(topBar, 0, 14, 0, 22)

	-- Left Breadcrumb + White Pill Badge
	local breadcrumbGroup = Utility.Create("Frame", {
		Name = "Breadcrumb",
		Size = UDim2.new(1, -110, 1, 0),
		BackgroundTransparency = 1,
		Parent = topBar,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = breadcrumbGroup,
	})

	-- Mobile Drawer Menu Button (shown automatically on mobile / narrow screens)
	local mobileMenuBtn = Utility.Create("TextButton", {
		Name = "MobileMenuBtn",
		Size = UDim2.fromOffset(30, 30),
		Text = "",
		Visible = false,
		LayoutOrder = 0,
		ThemeBind = {
			BackgroundColor3 = "Surface",
		},
		Parent = breadcrumbGroup,
	})
	Utility.Corner(mobileMenuBtn, 8)
	Utility.Stroke(mobileMenuBtn, "SurfaceBorder", 1)
	local mobileMenuIcon = Icons.Create("menu", 15, Theme.Current.TextPrimary, mobileMenuBtn)
	mobileMenuIcon.Container.AnchorPoint = Vector2.new(0.5, 0.5)
	mobileMenuIcon.Container.Position = UDim2.fromScale(0.5, 0.5)

	maid:GiveTask(mobileMenuBtn.MouseEnter:Connect(function()
		Utility.Tween(mobileMenuBtn, { BackgroundColor3 = Theme.Current.SurfaceHover }, Utility.TweenFast)
	end))
	maid:GiveTask(mobileMenuBtn.MouseLeave:Connect(function()
		Utility.Tween(mobileMenuBtn, { BackgroundColor3 = Theme.Current.Surface }, Utility.TweenFast)
	end))

	local crumbBrand = Utility.Create("TextLabel", {
		Name = "CrumbBrand",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = titleText,
		TextSize = 12,
		FontFace = Theme.Fonts.Medium,
		LayoutOrder = 1,
		ThemeBind = {
			TextColor3 = "TextMuted",
		},
		Parent = breadcrumbGroup,
	})

	Utility.Create("TextLabel", {
		Name = "CrumbSep",
		Size = UDim2.fromOffset(8, 20),
		BackgroundTransparency = 1,
		Text = "/",
		TextSize = 12,
		FontFace = Theme.Fonts.Regular,
		LayoutOrder = 2,
		ThemeBind = {
			TextColor3 = "CardBorderHover",
		},
		Parent = breadcrumbGroup,
	})

	local crumbPage = Utility.Create("TextLabel", {
		Name = "CrumbPage",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = "Overview",
		TextSize = 13,
		FontFace = Theme.Fonts.SemiBold,
		LayoutOrder = 3,
		ThemeBind = {
			TextColor3 = "TextPrimary",
		},
		Parent = breadcrumbGroup,
	})

	local badgeFrame = Utility.Create("Frame", {
		Name = "Badge",
		Size = UDim2.new(0, 0, 0, 20),
		AutomaticSize = Enum.AutomaticSize.X,
		Visible = opts.Badge ~= nil and opts.Badge ~= "",
		LayoutOrder = 4,
		ThemeBind = {
			BackgroundColor3 = "Surface",
		},
		Parent = breadcrumbGroup,
	})
	Utility.Pill(badgeFrame)
	Utility.Stroke(badgeFrame, "SurfaceBorder", 1)
	Utility.Padding(badgeFrame, 0, 9, 0, 9)

	local badgeLabel = Utility.Create("TextLabel", {
		Name = "Text",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = opts.Badge or "",
		TextSize = 10,
		FontFace = Theme.Fonts.SemiBold,
		ThemeBind = {
			TextColor3 = "TextSecondary",
		},
		Parent = badgeFrame,
	})

	-- Right macOS-style Traffic Light Controls (Red = Close, Yellow = Minimize, Green = Maximize)
	local controlsGroup = Utility.Create("Frame", {
		Name = "TrafficLights",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -2, 0.5, 0),
		Size = UDim2.fromOffset(76, 28),
		BackgroundTransparency = 1,
		Parent = topBar,
	})
	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
		Parent = controlsGroup,
	})

	local function createTrafficDot(name: string, themeKey: string, order: number): TextButton
		local hitBtn = Utility.Create("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(22, 22),
			BackgroundTransparency = 1,
			Text = "",
			LayoutOrder = order,
			Parent = controlsGroup,
		})
		local dot = Utility.Create("Frame", {
			Name = "Dot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(12, 12),
			ThemeBind = {
				BackgroundColor3 = themeKey,
			},
			Parent = hitBtn,
		})
		Utility.Pill(dot)

		maid:GiveTask(hitBtn.MouseEnter:Connect(function()
			Utility.Tween(dot, { Size = UDim2.fromOffset(14, 14) }, Utility.TweenFast)
		end))

		maid:GiveTask(hitBtn.MouseLeave:Connect(function()
			Utility.Tween(dot, { Size = UDim2.fromOffset(12, 12) }, Utility.TweenFast)
		end))

		return hitBtn
	end

	local closeBtn = createTrafficDot("Close", "TrafficRed", 1)
	local minimizeBtn = createTrafficDot("Minimize", "TrafficYellow", 2)
	local maximizeBtn = createTrafficDot("Maximize", "TrafficGreen", 3)
	maximizeBtn.Visible = resizable

	-- Hairline Divider below TopBar
	Utility.Create("Frame", {
		Name = "TopBarDivider",
		Position = UDim2.fromOffset(0, TOPBAR_HEIGHT),
		Size = UDim2.new(1, 0, 0, 1),
		ThemeBind = {
			BackgroundColor3 = "Divider",
		},
		Parent = workspaceArea,
	})

	-- Tab Content Viewport (flush below TopBar hairline, inset 2px above bottom border)
	local contentHolder = Utility.Create("Frame", {
		Name = "ContentHolder",
		Position = UDim2.fromOffset(0, TOPBAR_HEIGHT + 1),
		Size = UDim2.new(1, 0, 1, -(TOPBAR_HEIGHT + 3)),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = workspaceArea,
	})

	-- ========================================================================
	-- FLOATING HUD WATERMARK / RESTORE DOCK (sleek pill bar with live metrics)
	-- ========================================================================
	local watermarkEnabled = opts.Watermark == true
	local sessionStartTime = os.clock()

	local restoreDock = Utility.Create("Frame", {
		Name = "RestoreDock",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, getDockTopY()),
		Size = UDim2.fromOffset(0, 38),
		AutomaticSize = Enum.AutomaticSize.X,
		Visible = watermarkEnabled,
		Active = true,
		ZIndex = 120,
		ThemeBind = {
			BackgroundColor3 = "WindowBackground",
		},
		Parent = screenGui,
	})
	Utility.Corner(restoreDock, 12)
	local dockStroke = Utility.Stroke(restoreDock, "CardBorder", 1)
	Utility.Padding(restoreDock, 0, 14, 0, 14)

	Utility.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
		Parent = restoreDock,
	})

	local dockScale = Utility.Create("UIScale", {
		Name = "DockScale",
		Scale = 1,
		Parent = restoreDock,
	})

	maid:GiveTask(restoreDock.MouseEnter:Connect(function()
		Utility.Tween(dockStroke, { Color = Theme.Current.CardBorderHover }, Utility.TweenFast)
	end))
	maid:GiveTask(restoreDock.MouseLeave:Connect(function()
		Utility.Tween(dockStroke, { Color = Theme.Current.CardBorder }, Utility.TweenFast)
	end))

	-- Brand Title (e.g. "luxyX")
	local dockTitle = Utility.Create("TextLabel", {
		Name = "DockTitle",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = titleText,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Theme.Fonts.Bold,
		LayoutOrder = 1,
		ZIndex = 121,
		ThemeBind = { TextColor3 = "TextPrimary" },
		Parent = restoreDock,
	})

	-- High-contrast Pill Badge (e.g. Game/Experience name or Window Badge)
	local initialDockBadge = if opts.Badge and opts.Badge ~= "" then opts.Badge else (opts.Subtitle or "In Game")
	local dockBadgeFrame = Utility.Create("Frame", {
		Name = "DockBadge",
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		ZIndex = 121,
		ThemeBind = {
			BackgroundColor3 = "BadgeBackground",
		},
		Parent = restoreDock,
	})
	Utility.Pill(dockBadgeFrame)
	Utility.Padding(dockBadgeFrame, 0, 10, 0, 10)

	local dockBadgeLabel = Utility.Create("TextLabel", {
		Name = "DockBadgeLabel",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = initialDockBadge,
		TextSize = 11,
		FontFace = Theme.Fonts.Bold,
		ZIndex = 122,
		ThemeBind = {
			TextColor3 = "BadgeText",
		},
		Parent = dockBadgeFrame,
	})

	-- If no explicit Badge was passed, auto-resolve the current Roblox Place name
	if not opts.Badge or opts.Badge == "" then
		task.spawn(function()
			if game.PlaceId and game.PlaceId > 0 then
				local okInfo, info = pcall(function()
					return MarketplaceService:GetProductInfo(game.PlaceId)
				end)
				if okInfo and type(info) == "table" and type(info.Name) == "string" and info.Name ~= "" then
					if dockBadgeLabel.Parent then
						dockBadgeLabel.Text = info.Name
					end
				end
			end
		end)
	end

	-- Subtle hairline vertical separator
	Utility.Create("Frame", {
		Name = "DockDivider",
		Size = UDim2.fromOffset(1, 16),
		LayoutOrder = 3,
		ZIndex = 121,
		ThemeBind = { BackgroundColor3 = "Divider" },
		Parent = restoreDock,
	})

	-- Helper to build a sleek icon + bold metric + muted unit group
	local function createDockMetric(
		name: string,
		iconName: string,
		initialValue: string,
		unitText: string?,
		order: number,
		minValueWidth: number
	): (Icons.IconHandle, TextLabel)
		local group = Utility.Create("Frame", {
			Name = name,
			Size = UDim2.fromOffset(0, 22),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			LayoutOrder = order,
			ZIndex = 121,
			Parent = restoreDock,
		})
		Utility.Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 5),
			Parent = group,
		})

		local icon = Icons.Create(iconName, 13, Theme.Current.TextMuted, group)
		icon.Container.LayoutOrder = 1
		icon.Container.ZIndex = 122

		local valueLabel = Utility.Create("TextLabel", {
			Name = "Value",
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Text = initialValue,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Right,
			FontFace = Theme.Fonts.Bold,
			LayoutOrder = 2,
			ZIndex = 122,
			ThemeBind = { TextColor3 = "TextPrimary" },
			Parent = group,
		})
		Utility.Create("UISizeConstraint", {
			MinSize = Vector2.new(minValueWidth, 0),
			Parent = valueLabel,
		})

		if unitText and unitText ~= "" then
			Utility.Create("TextLabel", {
				Name = "Unit",
				Size = UDim2.new(0, 0, 1, 0),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				Text = unitText,
				TextSize = 10,
				FontFace = Theme.Fonts.Medium,
				LayoutOrder = 3,
				ZIndex = 122,
				ThemeBind = { TextColor3 = "TextMuted" },
				Parent = group,
			})
		end

		return icon, valueLabel
	end

	local dockFpsIcon, dockFpsValue = createDockMetric("DockFPS", "activity", "60", "FPS", 4, 20)
	local dockPingIcon, dockPingValue = createDockMetric("DockPing", "signal", "0", "ms", 5, 20)
	local dockClockIcon, dockTimeValue = createDockMetric("DockTime", "clock", "00:00", nil, 6, 38)

	local function refreshDockTelemetry(fpsOverride: number?)
		if fpsOverride ~= nil then
			dockFpsValue.Text = tostring(fpsOverride)
		end
		dockPingValue.Text = tostring(readDockPingMs(Players.LocalPlayer))
		dockTimeValue.Text = formatDockTime(os.clock() - sessionStartTime)
	end

	-- Bottom-Right Resize Grip (//) — hidden by default when window size is locked
	local resizeBtn = Utility.Create("TextButton", {
		Name = "ResizeHandle",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -3, 1, -3),
		Size = UDim2.fromOffset(18, 18),
		BackgroundTransparency = 1,
		Text = "",
		Visible = resizable,
		ZIndex = 20,
		Parent = mainFrame,
	})
	local gripIcon = Icons.Create("grip", 11, Theme.Current.TextMuted, resizeBtn)
	gripIcon.Container.AnchorPoint = Vector2.new(0.5, 0.5)
	gripIcon.Container.Position = UDim2.fromScale(0.5, 0.5)

	maid:GiveTask(resizeBtn.MouseEnter:Connect(function()
		gripIcon:SetColor(Theme.Current.TextPrimary, true)
	end))
	maid:GiveTask(resizeBtn.MouseLeave:Connect(function()
		gripIcon:SetColor(Theme.Current.TextMuted, true)
	end))

	maid:GiveTask(Theme.Changed:Connect(function(palette, themeName)
		gripIcon:SetColor(palette.TextMuted, false)
		collapseSidebarIcon:SetColor(palette.TextSecondary, false)
		mobileMenuIcon:SetColor(palette.TextPrimary, false)
		dockFpsIcon:SetColor(palette.TextMuted, false)
		dockPingIcon:SetColor(palette.TextMuted, false)
		dockClockIcon:SetColor(palette.TextMuted, false)
		snowLayer.Visible = (themeName == "Christmas")
		if logoIconHandle then
			logoIconHandle:SetColor(palette.ButtonText, false)
		end
	end))

	local self = setmetatable({
		ScreenGui = screenGui,
		MainFrame = mainFrame,
		Folder = opts.Folder,
		ToggleKey = if opts.ToggleKey ~= nil then opts.ToggleKey else Enum.KeyCode.RightControl,
		CloseBehavior = opts.CloseBehavior or "Hide",
		OnClose = opts.OnClose,
		TabChanged = Signal.new(),
		_titleLabel = titleLabel,
		_subtitleLabel = subtitleLabel,
		_crumbBrand = crumbBrand,
		_crumbPage = crumbPage,
		_badgeFrame = badgeFrame,
		_badgeLabel = badgeLabel,
		_dockTitle = dockTitle,
		_dockBadgeFrame = dockBadgeFrame,
		_dockBadgeLabel = dockBadgeLabel,
		_restoreDock = restoreDock,
		_dockScale = dockScale,
		_dockTargetScale = 1,
		_watermarkEnabled = watermarkEnabled,
		_refreshDockTelemetry = refreshDockTelemetry,
		_mainScale = mainScale,
		_sidebar = sidebar,
		_sidebarExpandedWidth = sidebarExpandedWidth,
		_sidebarCollapsed = false,
		_mobileMode = false,
		_forcedMobileMode = forcedMobileMode,
		_mobileDrawerOpen = false,
		_mobileMenuBtn = mobileMenuBtn,
		_drawerBackdrop = drawerBackdrop,
		_topBarPadding = topBarPadding,
		_resizable = resizable,
		_applyResponsiveViewport = nil :: (() -> ())?,
		_brandLayout = brandLayout,
		_brandPadding = brandPadding,
		_brandTextStack = brandTextStack,
		_searchContainer = searchContainer,
		_searchInput = searchInput,
		_navScroll = navScroll,
		_navTopY = navTopY,
		_searchTopOffset = searchTopOffset,
		_footerLeft = footerLeft,
		_collapseSidebarBtn = collapseSidebarBtn,
		_workspaceArea = workspaceArea,
		_contentHolder = contentHolder,
		_resizeBtn = resizeBtn,
		_tooltip = tooltipManager,
		_notifications = notificationManager,
		_maid = maid,
		_tabs = {} :: { any },
		_categoryLabels = {} :: { TextLabel },
		_lastCategory = nil :: string?,
		_navOrder = 0,
		_activeTab = nil :: any,
		_minimized = false,
		_maximized = false,
		_visible = true,
		_unlocked = true,
		_destroyed = false,
		_savedSize = initialSize,
		_desiredSize = defaultSize,
		_savedPosition = UDim2.fromScale(0.5, 0.5),
		_isTouchOnly = isTouchOnly,
		_getDockTopY = getDockTopY,
		_computeResponsiveSize = computeResponsiveSize,
		_tabMaxWidth = opts.TabMaxWidth,
		_library = library,
		_logoLetter = logoLetter,
		_footerLabel = footerLabel,
	}, Window)

	self._ctx = {
		Window = self,
		Library = library,
		ScreenGui = screenGui,
		Tooltip = tooltipManager,
		Notifications = notificationManager,
		Flags = library.Flags,
		Maid = maid,
		RegisterFlag = function(flagName: string?, controller: any)
			if flagName and flagName ~= "" then
				library.Flags[flagName] = controller
			end
		end,
	}

	-- Drag or click on RestoreDock (drag > 6px moves dock clamped to viewport; tap/click toggles window)
	do
		local dockDragging = false
		local dockMoved = false
		local dockDragStart = Vector3.zero
		local dockStartAbsPos = Vector2.zero

		maid:GiveTask(restoreDock.InputBegan:Connect(function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				dockDragging = true
				dockMoved = false
				dockDragStart = input.Position
				dockStartAbsPos = restoreDock.AbsolutePosition

				local conn: RBXScriptConnection
				conn = input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then
						dockDragging = false
						conn:Disconnect()
						if not dockMoved and not self._destroyed and self._unlocked then
							if self._minimized then
								self:SetMinimized(false)
							else
								self:SetVisible(not self._visible)
							end
						end
					end
				end)
			end
		end))

		maid:GiveTask(UserInputService.InputChanged:Connect(function(input: InputObject)
			if not dockDragging then
				return
			end
			if
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			then
				local delta = input.Position - dockDragStart
				if delta.Magnitude > 6 then
					dockMoved = true
				end
				if dockMoved then
					local vp = getViewportSize()
					local dockAbsSize = restoreDock.AbsoluteSize
					local halfW = dockAbsSize.X * 0.5
					local maxX = math.max(halfW + 8, vp.X - halfW - 8)
					local maxY = math.max(8, vp.Y - dockAbsSize.Y - 8)
					local targetCenterX = math.clamp(dockStartAbsPos.X + halfW + delta.X, halfW + 8, maxX)
					local targetTopY = math.clamp(dockStartAbsPos.Y + delta.Y, 8, maxY)
					restoreDock.Position = UDim2.fromOffset(math.round(targetCenterX), math.round(targetTopY))
				end
			end
		end))
	end

	local sampledFrames = 0
	local sampleElapsed = 0
	local snowClock = 0
	maid:GiveTask(RunService.RenderStepped:Connect(function(dt)
		-- Animate subtle snowflakes only when Christmas theme & main window are visible
		if snowLayer.Visible and mainFrame.Visible then
			snowClock += dt
			for _, f in ipairs(snowFlakes) do
				f.y += f.speedY * dt
				if f.y > 1.04 then
					f.y = -0.04
					f.x = (f.x + 0.17) % 1
				end
				local drawX = f.x + math.sin(snowClock * 1.4 + f.phase) * f.drift
				f.frame.Position = UDim2.fromScale(drawX, f.y)
			end
		end

		if not restoreDock.Visible then
			return
		end
		sampledFrames += 1
		sampleElapsed += dt
		if sampleElapsed < 0.5 then
			return
		end

		local fps = math.floor(sampledFrames / sampleElapsed + 0.5)
		refreshDockTelemetry(fps)

		sampledFrames = 0
		sampleElapsed = 0
	end))

	-- Wire live search across tabs & sections
	if searchInput then
		maid:GiveTask(searchInput:GetPropertyChangedSignal("Text"):Connect(function()
			self:_applySearch(searchInput.Text)
		end))
	end

	-- Sidebar collapse toggle (in mobile drawer mode, closes the drawer cleanly)
	maid:GiveTask(collapseSidebarBtn.MouseButton1Click:Connect(function()
		if self._mobileMode then
			self:SetMobileDrawerOpen(false)
		else
			self:SetSidebarCollapsed(not self._sidebarCollapsed)
		end
	end))

	maid:GiveTask(mobileMenuBtn.MouseButton1Click:Connect(function()
		self:SetMobileDrawerOpen(not self._mobileDrawerOpen)
	end))

	maid:GiveTask(drawerBackdrop.MouseButton1Click:Connect(function()
		self:SetMobileDrawerOpen(false)
	end))

	-- Dragging from both TopBar and Sidebar Header
	local function onDragStart()
		if self._maximized then
			self._maximized = false
		end
	end
	Utility.MakeDraggable(topBar, mainFrame, maid, onDragStart)
	Utility.MakeDraggable(sidebarHeader, mainFrame, maid, onDragStart)

	-- Resizing (only active when Resizable = true; locked by default)
	if resizable then
		local effectiveMinSize = Vector2.new(math.min(minSize.X, 340), math.min(minSize.Y, 280))
		Utility.MakeResizable(resizeBtn, mainFrame, effectiveMinSize, maxSize, maid, function(newSize)
			self._savedSize = UDim2.fromOffset(newSize.X, newSize.Y)
			self._desiredSize = self._savedSize
			self._maximized = false
		end)
	end

	-- Live responsive viewport listener (handles mobile portrait/landscape rotation & small windows)
	local function applyResponsiveViewport()
		if self._destroyed then
			return
		end
		local vp = getViewportSize()
		local compactViewport = vp.X < 700 or vp.Y < 480

		if self._maximized and self._resizable then
			mainFrame.Size = UDim2.fromOffset(
				math.round(vp.X * (if compactViewport then 0.96 else 0.92)),
				math.round(vp.Y * (if compactViewport then 0.92 else 0.9))
			)
			mainFrame.Position = UDim2.fromScale(0.5, 0.5)
		else
			local baseDesired = if self._forcedMobileMode == true
				then UDim2.fromOffset(math.min(520, self._desiredSize.X.Offset), math.min(420, self._desiredSize.Y.Offset))
				else self._desiredSize
			local fitted = computeResponsiveSize(baseDesired)
			mainFrame.Size = fitted
			self._savedSize = fitted
			if compactViewport or self._forcedMobileMode == true then
				mainFrame.Position = UDim2.fromScale(0.5, 0.5)
			end
		end

		-- Keep Restore Dock scaled cleanly on very narrow screens & safe top offset for mobile topbar
		local targetDockScale = if vp.X < 460 then math.clamp(vp.X / 480, 0.72, 1) else 1
		self._dockTargetScale = targetDockScale
		dockScale.Scale = targetDockScale
		if self._minimized then
			restoreDock.Position = UDim2.new(0.5, 0, 0, getDockTopY())
		end

		-- Keep resize grip strictly locked unless Resizable = true and not compact touch
		resizeBtn.Visible = self._resizable and not (isTouchOnly and compactViewport)

		-- Switch seamlessly between Mobile Slide-Over Drawer and Desktop Docked Sidebar
		local shouldMobile = if self._forcedMobileMode ~= nil
			then self._forcedMobileMode
			else (isTouchOnly or mainFrame.Size.X.Offset < 640)
		if shouldMobile ~= self._mobileMode then
			self._mobileMode = shouldMobile
			self._mobileMenuBtn.Visible = shouldMobile
			if shouldMobile then
				self._topBarPadding.PaddingLeft = UDim.new(0, 12)
				if self._sidebarCollapsed then
					self:SetSidebarCollapsed(false)
				end
				self._sidebar.ZIndex = 30
				local drawerW = math.min(self._sidebarExpandedWidth, math.round(mainFrame.Size.X.Offset * 0.78))
				self._sidebar.Size = UDim2.new(0, drawerW, 1, 0)
				self._sidebar.Position = UDim2.fromOffset(-drawerW - 8, 0)
				self._sidebar.Visible = false
				self._drawerBackdrop.Visible = false
				self._mobileDrawerOpen = false
				self._workspaceArea.Position = UDim2.fromOffset(0, 0)
				self._workspaceArea.Size = UDim2.fromScale(1, 1)
			else
				self._topBarPadding.PaddingLeft = UDim.new(0, 22)
				self._drawerBackdrop.Visible = false
				self._mobileDrawerOpen = false
				self._sidebar.ZIndex = 1
				self._sidebar.Visible = true
				self._sidebar.Position = UDim2.fromOffset(0, 0)
				local targetW = if self._sidebarCollapsed then SIDEBAR_COLLAPSED_WIDTH else self._sidebarExpandedWidth
				self._sidebar.Size = UDim2.new(0, targetW, 1, 0)
				self._workspaceArea.Position = UDim2.fromOffset(targetW, 0)
				self._workspaceArea.Size = UDim2.new(1, -targetW, 1, 0)
			end
		elseif shouldMobile then
			local drawerW = math.min(self._sidebarExpandedWidth, math.round(mainFrame.Size.X.Offset * 0.78))
			self._sidebar.Size = UDim2.new(0, drawerW, 1, 0)
			if not self._mobileDrawerOpen then
				self._sidebar.Position = UDim2.fromOffset(-drawerW - 8, 0)
			end
		end
	end

	local vpConn: RBXScriptConnection? = nil
	local function bindCameraViewport()
		if vpConn then
			vpConn:Disconnect()
			vpConn = nil
		end
		local cam = workspace.CurrentCamera
		if cam then
			vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(applyResponsiveViewport)
			maid:GiveTask(function()
				if vpConn then
					vpConn:Disconnect()
					vpConn = nil
				end
			end)
		end
		applyResponsiveViewport()
	end
	self._applyResponsiveViewport = applyResponsiveViewport
	maid:GiveTask(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport))
	bindCameraViewport()

	-- Window controls
	maid:GiveTask(closeBtn.MouseButton1Click:Connect(function()
		if self.OnClose then
			Utility.SafeCall(self.OnClose)
		end
		if self.CloseBehavior == "Destroy" then
			self:Destroy()
		elseif isTouchOnly or self._mobileMode then
			-- On mobile (or MobileMode preview), minimize to floating HUD pill so user can always tap to reopen
			self:SetMinimized(true)
		else
			self:SetVisible(false)
			local keyName = if self.ToggleKey then self.ToggleKey.Name else "Keybind"
			self:Notify({
				Title = titleText,
				Content = `Window hidden. Press {keyName} to reopen.`,
				Type = "Info",
				Duration = 3,
			})
		end
	end))

	maid:GiveTask(minimizeBtn.MouseButton1Click:Connect(function()
		self:SetMinimized(true)
	end))

	maid:GiveTask(maximizeBtn.MouseButton1Click:Connect(function()
		self:SetMaximized(not self._maximized)
	end))

	-- Global Toggle Keybind
	maid:GiveTask(UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or self._destroyed or not self._unlocked then
			return
		end
		if self.ToggleKey and input.KeyCode == self.ToggleKey then
			if self._minimized then
				self:SetMinimized(false)
			else
				self:SetVisible(not self._visible)
			end
		end
	end))

	local function playEntrance()
		mainScale.Scale = 0.94
		Utility.Tween(mainScale, { Scale = 1 }, Utility.TweenSpring)
	end

	-- Optional Key System Gate
	local keyOpts = opts.KeySystem
	local keyEnabled = keyOpts ~= nil and (keyOpts.Enabled ~= false)
	if keyEnabled and keyOpts then
		local autoOk, savedKey = KeySystem.TryAutoUnlock(keyOpts, opts.Folder)
		if autoOk then
			if keyOpts.OnSuccess then
				Utility.SafeCall(keyOpts.OnSuccess, savedKey or "")
			end
			playEntrance()
		else
			self._unlocked = false
			self._visible = false
			mainFrame.Visible = false
			restoreDock.Visible = false
			KeySystem.Show(
				screenGui,
				keyOpts,
				maid,
				titleText,
				opts.Folder,
				function(_verifiedKey: string)
					if self._destroyed then
						return
					end
					self._unlocked = true
					self._visible = true
					mainFrame.Visible = true
					if self._watermarkEnabled then
						refreshDockTelemetry(nil)
						restoreDock.Visible = true
					end
					playEntrance()
					self:Notify({
						Title = titleText,
						Content = "Key verified. Welcome!",
						Type = "Success",
						Duration = 3,
					})
				end,
				function()
					self:Destroy()
				end
			)
		end
	else
		if self._watermarkEnabled then
			refreshDockTelemetry(nil)
		end
		playEntrance()
	end

	return self
end

function Window:IsUnlocked(): boolean
	return self._unlocked
end

function Window:_applySearch(query: string)
	local q = query or ""
	for _, catLbl in ipairs(self._categoryLabels) do
		catLbl.Visible = (q == "") and not self._sidebarCollapsed
	end

	local firstVisible: any = nil
	for _, t in ipairs(self._tabs) do
		local visible = t:ApplySearch(q)
		if visible and not firstVisible then
			firstVisible = t
		end
	end

	if q ~= "" and self._activeTab and not self._activeTab._button.Visible and firstVisible then
		self:SelectTab(firstVisible)
	end
end

function Window:AddTab(options: Tab.TabOptions)
	-- Insert sleek category heading with crisp top spacing separating navigation groups
	if options.Category and options.Category ~= "" and options.Category ~= self._lastCategory then
		local isFirstCategory = self._lastCategory == nil
		self._lastCategory = options.Category
		self._navOrder += 1
		local catLbl = Utility.Create("TextLabel", {
			Name = "Category_" .. options.Category,
			Size = UDim2.new(1, 0, 0, if isFirstCategory then 18 else 22),
			BackgroundTransparency = 1,
			Text = string.upper(options.Category),
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			FontFace = Theme.Fonts.Bold,
			LayoutOrder = self._navOrder,
			Visible = not self._sidebarCollapsed,
			ThemeBind = {
				TextColor3 = "TextMuted",
			},
			Parent = self._navScroll,
		})
		Utility.Padding(catLbl, if isFirstCategory then 2 else 6, 8, 1, 10)
		table.insert(self._categoryLabels, catLbl)
	end

	local tabOpts = table.clone(options)
	if tabOpts.MaxWidth == nil and self._tabMaxWidth ~= nil then
		tabOpts.MaxWidth = self._tabMaxWidth
	end

	self._navOrder += 1
	local newTab = Tab.new(self._navScroll, self._contentHolder, tabOpts, self._ctx, self._navOrder, function(selected)
		self:SelectTab(selected)
	end)
	if self._sidebarCollapsed then
		newTab:_setCompact(true)
	end
	table.insert(self._tabs, newTab)

	if #self._tabs == 1 then
		self:SelectTab(newTab)
	end

	return newTab
end

function Window:AddOverviewTab(options: { [string]: any }?)
	local opts = options or {}
	local overviewTab = self:AddTab({
		Title = opts.Title or "Overview",
		Description = opts.Description or "Live FPS, ping, map info, and Roblox player profile",
		Icon = opts.Icon or "dashboard",
		Category = opts.Category,
		Badge = opts.Badge,
		MaxWidth = opts.MaxWidth,
		HideHeader = if opts.HideHeader == nil then true else opts.HideHeader,
	})

	local overview = overviewTab:AddOverview({
		BrandText = opts.BrandText,
		Greeting = opts.Greeting,
		BannerLogo = opts.BannerLogo,
		MapName = opts.MapName,
		ExperienceBadge = opts.ExperienceBadge,
		ExperienceSubtitle = opts.ExperienceSubtitle,
		BannerImage = opts.BannerImage,
		StatusText = opts.StatusText,
		UpdateInterval = opts.UpdateInterval,
		ThumbnailType = opts.ThumbnailType,
		NestedInSection = false,
	})

	return overviewTab, overview
end

function Window:SelectTab(tabOrTitle: any)
	local target = tabOrTitle
	if type(tabOrTitle) == "string" then
		for _, t in ipairs(self._tabs) do
			if t.Title == tabOrTitle then
				target = t
				break
			end
		end
	end

	if not target or target == self._activeTab then
		return
	end

	for _, t in ipairs(self._tabs) do
		t:_setActive(t == target)
	end
	self._activeTab = target
	self._crumbPage.Text = target.Title
	self.TabChanged:Fire(target)
	if self._mobileMode and self._mobileDrawerOpen then
		self:SetMobileDrawerOpen(false)
	end
end

function Window:SetMobileMode(enabled: boolean?)
	self._forcedMobileMode = enabled
	if self._applyResponsiveViewport then
		self._applyResponsiveViewport()
	end
end

function Window:SetMobileDrawerOpen(open: boolean)
	if not self._mobileMode then
		return
	end
	if self._mobileDrawerOpen == open then
		return
	end
	self._mobileDrawerOpen = open

	local drawerW = self._sidebar.Size.X.Offset
	if open then
		self._drawerBackdrop.BackgroundTransparency = 1
		self._drawerBackdrop.Visible = true
		self._sidebar.Position = UDim2.fromOffset(-drawerW - 8, 0)
		self._sidebar.Visible = true
		Utility.Tween(self._drawerBackdrop, { BackgroundTransparency = 0.52 }, Utility.TweenFast)
		Utility.Tween(self._sidebar, { Position = UDim2.fromOffset(0, 0) }, Utility.TweenSmooth)
	else
		Utility.Tween(self._drawerBackdrop, { BackgroundTransparency = 1 }, Utility.TweenFast)
		Utility.Tween(self._sidebar, { Position = UDim2.fromOffset(-drawerW - 8, 0) }, Utility.TweenFast)
		task.delay(0.16, function()
			if not self._mobileDrawerOpen and self._mobileMode and not self._destroyed then
				self._drawerBackdrop.Visible = false
				self._sidebar.Visible = false
			end
		end)
	end
end

function Window:SetSidebarCollapsed(collapsed: boolean)
	if self._sidebarCollapsed == collapsed then
		return
	end
	self._sidebarCollapsed = collapsed

	local targetW = if collapsed then SIDEBAR_COLLAPSED_WIDTH else self._sidebarExpandedWidth

	self._brandTextStack.Visible = not collapsed
	self._footerLeft.Visible = not collapsed
	if self._searchContainer then
		self._searchContainer.Visible = not collapsed
	end

	for _, catLbl in ipairs(self._categoryLabels) do
		catLbl.Visible = not collapsed
	end
	for _, t in ipairs(self._tabs) do
		t:_setCompact(collapsed)
	end

	if collapsed then
		self._brandLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		self._brandPadding.PaddingLeft = UDim.new(0, 0)
		self._brandPadding.PaddingRight = UDim.new(0, 0)
		self._collapseSidebarBtn.AnchorPoint = Vector2.new(0.5, 0.5)
		self._collapseSidebarBtn.Position = UDim2.fromScale(0.5, 0.5)
		self._navScroll.Position = UDim2.fromOffset(0, self._searchTopOffset + 4)
		self._navScroll.Size = UDim2.new(1, -1, 1, -(self._searchTopOffset + FOOTER_HEIGHT + 6))
	else
		self._brandLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		self._brandPadding.PaddingLeft = UDim.new(0, 14)
		self._brandPadding.PaddingRight = UDim.new(0, 12)
		self._collapseSidebarBtn.AnchorPoint = Vector2.new(1, 0.5)
		self._collapseSidebarBtn.Position = UDim2.new(1, 0, 0.5, 0)
		self._navScroll.Position = UDim2.fromOffset(0, self._navTopY)
		self._navScroll.Size = UDim2.new(1, -1, 1, -(self._navTopY + FOOTER_HEIGHT + 1))
	end

	Utility.Tween(self._sidebar, { Size = UDim2.new(0, targetW, 1, 0) }, Utility.TweenSmooth)
	Utility.Tween(self._workspaceArea, {
		Position = UDim2.fromOffset(targetW, 0),
		Size = UDim2.new(1, -targetW, 1, 0),
	}, Utility.TweenSmooth)
end

function Window:SetTitle(title: string)
	self._titleLabel.Text = title
	self._crumbBrand.Text = title
	self._dockTitle.Text = title
	local firstChar = string.upper(string.sub(title, 1, 1))
	local letter = if firstChar ~= "" then firstChar else "L"
	if self._logoLetter then
		self._logoLetter.Text = letter
	end
end

function Window:SetBadge(text: string?)
	if text and text ~= "" then
		self._badgeLabel.Text = text
		self._badgeFrame.Visible = true
		self._subtitleLabel.Text = text
		self._dockBadgeLabel.Text = text
		self._dockBadgeFrame.Visible = true
	else
		self._badgeFrame.Visible = false
		self._dockBadgeFrame.Visible = false
	end
end

function Window:SetWatermark(enabled: boolean)
	self._watermarkEnabled = enabled
	if enabled then
		if self._unlocked then
			self._refreshDockTelemetry(nil)
			self._restoreDock.Visible = true
		end
	elseif not self._minimized then
		self._restoreDock.Visible = false
	end
end

function Window:SetFooterText(text: string)
	self._footerLabel.Text = text
end

function Window:SetMinimized(minimized: boolean)
	if self._minimized == minimized then
		return
	end
	self._minimized = minimized

	if minimized then
		self._tooltip:Hide()
		Utility.Tween(self._mainScale, { Scale = 0.93 }, Utility.TweenExit)
		task.delay(0.14, function()
			if self._minimized and not self._destroyed then
				self.MainFrame.Visible = false
				self._mainScale.Scale = 1
			end
		end)
		if not self._watermarkEnabled then
			self._refreshDockTelemetry(nil)
			self._restoreDock.Visible = true
			local targetDockY = self._getDockTopY()
			local targetScale = self._dockTargetScale or 1
			self._restoreDock.Position = UDim2.new(0.5, 0, 0, targetDockY - 18)
			self._dockScale.Scale = targetScale * 0.92
			Utility.Tween(self._restoreDock, { Position = UDim2.new(0.5, 0, 0, targetDockY) }, Utility.TweenSpring)
			Utility.Tween(self._dockScale, { Scale = targetScale }, Utility.TweenSpring)
		end
	else
		if not self._watermarkEnabled then
			self._restoreDock.Visible = false
		end
		self.MainFrame.Visible = true
		self._visible = true
		self._mainScale.Scale = 0.94
		Utility.Tween(self._mainScale, { Scale = 1 }, Utility.TweenSpring)
	end
end

function Window:SetMaximized(maximized: boolean)
	if not self._resizable then
		return
	end
	if self._minimized then
		self:SetMinimized(false)
	end
	if self._maximized == maximized then
		return
	end
	self._maximized = maximized

	if maximized then
		self._savedSize = self.MainFrame.Size
		self._savedPosition = self.MainFrame.Position
		local camera = workspace.CurrentCamera
		local vp = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		Utility.Tween(self.MainFrame, {
			Size = UDim2.fromOffset(math.round(vp.X * 0.92), math.round(vp.Y * 0.9)),
			Position = UDim2.fromScale(0.5, 0.5),
		}, Utility.TweenSmooth)
	else
		Utility.Tween(self.MainFrame, {
			Size = self._savedSize,
			Position = self._savedPosition,
		}, Utility.TweenSmooth)
	end
end

function Window:SetVisible(visible: boolean)
	self._visible = visible
	if visible then
		self.MainFrame.Visible = true
		self._mainScale.Scale = 0.94
		Utility.Tween(self._mainScale, { Scale = 1 }, Utility.TweenSpring)
	else
		if not self._watermarkEnabled then
			self._restoreDock.Visible = false
		end
		self._minimized = false
		self._tooltip:Hide()
		Utility.Tween(self._mainScale, { Scale = 0.94 }, Utility.TweenExit)
		task.delay(0.15, function()
			if not self._visible and not self._destroyed then
				self.MainFrame.Visible = false
				self._mainScale.Scale = 1
			end
		end)
	end
end

function Window:Notify(options: Notification.NotifyOptions)
	return self._notifications:Push(options)
end

function Window:SetTheme(themeOrName: string | { [string]: Color3 })
	Theme.Set(themeOrName)
end

function Window:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	self.TabChanged:Destroy()
	self._maid:DoCleaning()
end

return Window
