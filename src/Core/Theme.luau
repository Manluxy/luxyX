--!strict
--[[
	luxyX - Core/Theme.luau
	Color palettes, typography tokens, and live theme registry.
	Default "Noir" theme uses pure carbon #0A0A0A, elevated #171717 surfaces,
	razor-thin hairline borders, and high-contrast #FFFFFF white action buttons.
]]

local ROOT = script.Parent.Parent
local Signal = require(ROOT.Core.Signal)

export type ThemePalette = {
	WindowBackground: Color3,
	WindowBorder: Color3,
	SidebarBackground: Color3,
	TopBarBackground: Color3,
	TabBarBackground: Color3,
	TabBarBorder: Color3,
	TabActiveBackground: Color3,
	TabActiveBorder: Color3,
	TabHoverBackground: Color3,
	Surface: Color3,
	SurfaceHover: Color3,
	SurfaceBorder: Color3,
	Card: Color3,
	CardHover: Color3,
	CardBorder: Color3,
	CardBorderHover: Color3,
	InsetBackground: Color3,
	InsetHover: Color3,
	InsetBorder: Color3,
	InputBackground: Color3,
	InputBorder: Color3,
	InputFocusBorder: Color3,
	ButtonBackground: Color3,
	ButtonHover: Color3,
	ButtonActive: Color3,
	ButtonText: Color3,
	ButtonBorder: Color3,
	BadgeBackground: Color3,
	BadgeText: Color3,
	TextPrimary: Color3,
	TextSecondary: Color3,
	TextMuted: Color3,
	Accent: Color3,
	AccentHover: Color3,
	AccentText: Color3,
	ToggleOff: Color3,
	ToggleKnobOn: Color3,
	ToggleKnobOff: Color3,
	ToggleKnob: Color3,
	TrafficRed: Color3,
	TrafficYellow: Color3,
	TrafficGreen: Color3,
	ChevronBackground: Color3,
	ChevronBorder: Color3,
	TooltipBackground: Color3,
	TooltipBorder: Color3,
	ScrollBar: Color3,
	Divider: Color3,
	Success: Color3,
	Warning: Color3,
	Danger: Color3,
	Info: Color3,
}

local Theme = {}

Theme.Changed = Signal.new()

Theme.Presets = {
	-- Primary v3.0 signature palette: #0A0A0A canvas + #171717 surfaces + #111111 recessed rows + #FFFFFF buttons
	Noir = {
		WindowBackground = Color3.fromRGB(10, 10, 10), -- #0A0A0A
		WindowBorder = Color3.fromRGB(36, 36, 36), -- #242424
		SidebarBackground = Color3.fromRGB(14, 14, 14), -- #0E0E0E
		TopBarBackground = Color3.fromRGB(10, 10, 10), -- #0A0A0A
		TabBarBackground = Color3.fromRGB(14, 14, 14), -- #0E0E0E
		TabBarBorder = Color3.fromRGB(30, 30, 30), -- #1E1E1E
		TabActiveBackground = Color3.fromRGB(23, 23, 23), -- #171717
		TabActiveBorder = Color3.fromRGB(44, 44, 44), -- #2C2C2C
		TabHoverBackground = Color3.fromRGB(20, 20, 20), -- #141414
		Surface = Color3.fromRGB(23, 23, 23), -- #171717
		SurfaceHover = Color3.fromRGB(30, 30, 30), -- #1E1E1E
		SurfaceBorder = Color3.fromRGB(38, 38, 38), -- #262626
		Card = Color3.fromRGB(23, 23, 23), -- #171717
		CardHover = Color3.fromRGB(30, 30, 30), -- #1E1E1E
		CardBorder = Color3.fromRGB(40, 40, 40), -- #282828
		CardBorderHover = Color3.fromRGB(66, 66, 66), -- #424242
		InsetBackground = Color3.fromRGB(17, 17, 17), -- #111111
		InsetHover = Color3.fromRGB(26, 26, 26), -- #1A1A1A
		InsetBorder = Color3.fromRGB(34, 34, 34), -- #222222
		InputBackground = Color3.fromRGB(10, 10, 10), -- #0A0A0A
		InputBorder = Color3.fromRGB(42, 42, 42), -- #2A2A2A
		InputFocusBorder = Color3.fromRGB(255, 255, 255), -- #FFFFFF crisp focus ring
		ButtonBackground = Color3.fromRGB(255, 255, 255), -- #FFFFFF white button
		ButtonHover = Color3.fromRGB(235, 235, 235), -- #EBEBEB
		ButtonActive = Color3.fromRGB(214, 214, 214), -- #D6D6D6
		ButtonText = Color3.fromRGB(10, 10, 10), -- #0A0A0A
		ButtonBorder = Color3.fromRGB(255, 255, 255), -- #FFFFFF
		BadgeBackground = Color3.fromRGB(255, 255, 255), -- #FFFFFF
		BadgeText = Color3.fromRGB(10, 10, 10), -- #0A0A0A
		TextPrimary = Color3.fromRGB(250, 250, 250), -- #FAFAFA
		TextSecondary = Color3.fromRGB(163, 163, 163), -- #A3A3A3
		TextMuted = Color3.fromRGB(115, 115, 115), -- #737373
		Accent = Color3.fromRGB(255, 255, 255), -- #FFFFFF
		AccentHover = Color3.fromRGB(232, 232, 232), -- #E8E8E8
		AccentText = Color3.fromRGB(10, 10, 10), -- #0A0A0A
		ToggleOff = Color3.fromRGB(38, 38, 38), -- #262626
		ToggleKnobOn = Color3.fromRGB(10, 10, 10), -- #0A0A0A on white track
		ToggleKnobOff = Color3.fromRGB(163, 163, 163), -- #A3A3A3 on dark track
		ToggleKnob = Color3.fromRGB(255, 255, 255),
		TrafficRed = Color3.fromRGB(239, 83, 80),
		TrafficYellow = Color3.fromRGB(245, 184, 65),
		TrafficGreen = Color3.fromRGB(52, 211, 105),
		ChevronBackground = Color3.fromRGB(17, 17, 17), -- #111111
		ChevronBorder = Color3.fromRGB(38, 38, 38), -- #262626
		TooltipBackground = Color3.fromRGB(23, 23, 23), -- #171717
		TooltipBorder = Color3.fromRGB(50, 50, 50), -- #323232
		ScrollBar = Color3.fromRGB(54, 54, 54), -- #363636
		Divider = Color3.fromRGB(32, 32, 32), -- #202020
		Success = Color3.fromRGB(34, 197, 94), -- #22C55E
		Warning = Color3.fromRGB(245, 158, 11), -- #F59E0B
		Danger = Color3.fromRGB(239, 68, 68), -- #EF4444
		Info = Color3.fromRGB(229, 229, 229), -- #E5E5E5
	},

	-- Modern Slate Dark: Deep charcoal #121316 canvas + #1A1C21 surfaces + refined indigo accent
	Dark = {
		WindowBackground = Color3.fromRGB(18, 19, 22), -- #121316
		WindowBorder = Color3.fromRGB(43, 46, 54), -- #2B2E36
		SidebarBackground = Color3.fromRGB(21, 23, 27), -- #15171B
		TopBarBackground = Color3.fromRGB(18, 19, 22), -- #121316
		TabBarBackground = Color3.fromRGB(21, 23, 27), -- #15171B
		TabBarBorder = Color3.fromRGB(38, 41, 48), -- #262930
		TabActiveBackground = Color3.fromRGB(30, 33, 40), -- #1E2128
		TabActiveBorder = Color3.fromRGB(54, 58, 70), -- #363A46
		TabHoverBackground = Color3.fromRGB(26, 28, 34), -- #1A1C22
		Surface = Color3.fromRGB(26, 28, 33), -- #1A1C21
		SurfaceHover = Color3.fromRGB(34, 37, 44), -- #22252C
		SurfaceBorder = Color3.fromRGB(44, 47, 56), -- #2C2F38
		Card = Color3.fromRGB(26, 28, 33), -- #1A1C21
		CardHover = Color3.fromRGB(34, 37, 44), -- #22252C
		CardBorder = Color3.fromRGB(48, 52, 62), -- #30343E
		CardBorderHover = Color3.fromRGB(78, 84, 102), -- #4E5466
		InsetBackground = Color3.fromRGB(20, 22, 26), -- #14161A
		InsetHover = Color3.fromRGB(29, 32, 39), -- #1D2027
		InsetBorder = Color3.fromRGB(40, 43, 52), -- #282B34
		InputBackground = Color3.fromRGB(15, 16, 19), -- #0F1013
		InputBorder = Color3.fromRGB(48, 52, 62), -- #30343E
		InputFocusBorder = Color3.fromRGB(99, 102, 241), -- #6366F1 indigo focus ring
		ButtonBackground = Color3.fromRGB(255, 255, 255), -- #FFFFFF crisp white button
		ButtonHover = Color3.fromRGB(234, 236, 242), -- #EAECEF
		ButtonActive = Color3.fromRGB(214, 217, 226), -- #D6D9E2
		ButtonText = Color3.fromRGB(18, 19, 22), -- #121316
		ButtonBorder = Color3.fromRGB(255, 255, 255),
		BadgeBackground = Color3.fromRGB(243, 244, 246), -- #F3F4F6
		BadgeText = Color3.fromRGB(18, 19, 22),
		TextPrimary = Color3.fromRGB(243, 244, 246), -- #F3F4F6
		TextSecondary = Color3.fromRGB(156, 163, 175), -- #9CA3AF
		TextMuted = Color3.fromRGB(107, 114, 128), -- #6B7280
		Accent = Color3.fromRGB(99, 102, 241), -- #6366F1 modern indigo
		AccentHover = Color3.fromRGB(129, 140, 248), -- #818CF8
		AccentText = Color3.fromRGB(255, 255, 255),
		ToggleOff = Color3.fromRGB(46, 50, 60), -- #2E323C
		ToggleKnobOn = Color3.fromRGB(255, 255, 255),
		ToggleKnobOff = Color3.fromRGB(156, 163, 175),
		ToggleKnob = Color3.fromRGB(248, 250, 252),
		TrafficRed = Color3.fromRGB(239, 83, 80),
		TrafficYellow = Color3.fromRGB(245, 184, 65),
		TrafficGreen = Color3.fromRGB(52, 211, 105),
		ChevronBackground = Color3.fromRGB(20, 22, 26),
		ChevronBorder = Color3.fromRGB(44, 47, 56),
		TooltipBackground = Color3.fromRGB(26, 28, 33),
		TooltipBorder = Color3.fromRGB(56, 60, 72),
		ScrollBar = Color3.fromRGB(64, 69, 82),
		Divider = Color3.fromRGB(38, 41, 49),
		Success = Color3.fromRGB(52, 211, 153), -- #34D399
		Warning = Color3.fromRGB(251, 191, 36), -- #FBBF24
		Danger = Color3.fromRGB(248, 113, 113), -- #F87171
		Info = Color3.fromRGB(96, 165, 250), -- #60A5FA
	},

	-- Emerald Monochrome: #0A0A0A + #171717 + crisp white buttons + emerald accent
	CarbonEmerald = {
		WindowBackground = Color3.fromRGB(10, 10, 10),
		WindowBorder = Color3.fromRGB(38, 38, 38),
		SidebarBackground = Color3.fromRGB(14, 14, 14),
		TopBarBackground = Color3.fromRGB(10, 10, 10),
		TabBarBackground = Color3.fromRGB(14, 14, 14),
		TabBarBorder = Color3.fromRGB(32, 32, 32),
		TabActiveBackground = Color3.fromRGB(23, 23, 23),
		TabActiveBorder = Color3.fromRGB(46, 46, 46),
		TabHoverBackground = Color3.fromRGB(20, 20, 20),
		Surface = Color3.fromRGB(23, 23, 23),
		SurfaceHover = Color3.fromRGB(31, 31, 31),
		SurfaceBorder = Color3.fromRGB(38, 38, 38),
		Card = Color3.fromRGB(23, 23, 23),
		CardHover = Color3.fromRGB(30, 30, 30),
		CardBorder = Color3.fromRGB(42, 42, 42),
		CardBorderHover = Color3.fromRGB(68, 68, 68),
		InsetBackground = Color3.fromRGB(14, 14, 14),
		InsetHover = Color3.fromRGB(20, 20, 20),
		InsetBorder = Color3.fromRGB(36, 36, 36),
		InputBackground = Color3.fromRGB(10, 10, 10),
		InputBorder = Color3.fromRGB(42, 42, 42),
		InputFocusBorder = Color3.fromRGB(52, 211, 105),
		ButtonBackground = Color3.fromRGB(255, 255, 255),
		ButtonHover = Color3.fromRGB(232, 232, 232),
		ButtonActive = Color3.fromRGB(212, 212, 212),
		ButtonText = Color3.fromRGB(10, 10, 10),
		ButtonBorder = Color3.fromRGB(255, 255, 255),
		BadgeBackground = Color3.fromRGB(255, 255, 255),
		BadgeText = Color3.fromRGB(10, 10, 10),
		TextPrimary = Color3.fromRGB(250, 250, 250),
		TextSecondary = Color3.fromRGB(163, 163, 163),
		TextMuted = Color3.fromRGB(115, 115, 115),
		Accent = Color3.fromRGB(52, 211, 105),
		AccentHover = Color3.fromRGB(68, 224, 120),
		AccentText = Color3.fromRGB(10, 10, 10),
		ToggleOff = Color3.fromRGB(38, 38, 38),
		ToggleKnobOn = Color3.fromRGB(255, 255, 255),
		ToggleKnobOff = Color3.fromRGB(163, 163, 163),
		ToggleKnob = Color3.fromRGB(255, 255, 255),
		TrafficRed = Color3.fromRGB(239, 68, 68),
		TrafficYellow = Color3.fromRGB(245, 158, 11),
		TrafficGreen = Color3.fromRGB(52, 211, 105),
		ChevronBackground = Color3.fromRGB(15, 15, 15),
		ChevronBorder = Color3.fromRGB(40, 40, 40),
		TooltipBackground = Color3.fromRGB(23, 23, 23),
		TooltipBorder = Color3.fromRGB(52, 52, 52),
		ScrollBar = Color3.fromRGB(56, 56, 56),
		Divider = Color3.fromRGB(34, 34, 34),
		Success = Color3.fromRGB(52, 211, 105),
		Warning = Color3.fromRGB(245, 158, 11),
		Danger = Color3.fromRGB(239, 68, 68),
		Info = Color3.fromRGB(96, 165, 250),
	},

	Midnight = {
		WindowBackground = Color3.fromRGB(11, 11, 17),
		WindowBorder = Color3.fromRGB(36, 36, 48),
		SidebarBackground = Color3.fromRGB(15, 15, 22),
		TopBarBackground = Color3.fromRGB(11, 11, 17),
		TabBarBackground = Color3.fromRGB(15, 15, 22),
		TabBarBorder = Color3.fromRGB(30, 30, 41),
		TabActiveBackground = Color3.fromRGB(26, 26, 36),
		TabActiveBorder = Color3.fromRGB(56, 56, 72),
		TabHoverBackground = Color3.fromRGB(21, 21, 30),
		Surface = Color3.fromRGB(20, 20, 29),
		SurfaceHover = Color3.fromRGB(27, 27, 38),
		SurfaceBorder = Color3.fromRGB(36, 36, 50),
		Card = Color3.fromRGB(24, 24, 34),
		CardHover = Color3.fromRGB(31, 31, 44),
		CardBorder = Color3.fromRGB(48, 48, 64),
		CardBorderHover = Color3.fromRGB(76, 76, 96),
		InsetBackground = Color3.fromRGB(14, 14, 21),
		InsetHover = Color3.fromRGB(20, 20, 29),
		InsetBorder = Color3.fromRGB(34, 34, 48),
		InputBackground = Color3.fromRGB(12, 12, 18),
		InputBorder = Color3.fromRGB(44, 44, 58),
		InputFocusBorder = Color3.fromRGB(245, 245, 250),
		ButtonBackground = Color3.fromRGB(255, 255, 255),
		ButtonHover = Color3.fromRGB(232, 232, 240),
		ButtonActive = Color3.fromRGB(212, 212, 224),
		ButtonText = Color3.fromRGB(11, 11, 17),
		ButtonBorder = Color3.fromRGB(255, 255, 255),
		BadgeBackground = Color3.fromRGB(245, 245, 250),
		BadgeText = Color3.fromRGB(11, 11, 17),
		TextPrimary = Color3.fromRGB(245, 245, 250),
		TextSecondary = Color3.fromRGB(148, 148, 166),
		TextMuted = Color3.fromRGB(108, 108, 126),
		Accent = Color3.fromRGB(52, 211, 105),
		AccentHover = Color3.fromRGB(68, 224, 120),
		AccentText = Color3.fromRGB(11, 11, 17),
		ToggleOff = Color3.fromRGB(38, 38, 52),
		ToggleKnobOn = Color3.fromRGB(255, 255, 255),
		ToggleKnobOff = Color3.fromRGB(156, 156, 174),
		ToggleKnob = Color3.fromRGB(250, 250, 252),
		TrafficRed = Color3.fromRGB(239, 83, 80),
		TrafficYellow = Color3.fromRGB(245, 184, 65),
		TrafficGreen = Color3.fromRGB(52, 211, 105),
		ChevronBackground = Color3.fromRGB(16, 16, 24),
		ChevronBorder = Color3.fromRGB(40, 40, 54),
		TooltipBackground = Color3.fromRGB(21, 21, 30),
		TooltipBorder = Color3.fromRGB(56, 56, 72),
		ScrollBar = Color3.fromRGB(56, 56, 72),
		Divider = Color3.fromRGB(34, 34, 48),
		Success = Color3.fromRGB(52, 211, 105),
		Warning = Color3.fromRGB(245, 184, 65),
		Danger = Color3.fromRGB(239, 83, 80),
		Info = Color3.fromRGB(96, 165, 250),
	},

	Ocean = {
		WindowBackground = Color3.fromRGB(9, 13, 22),
		WindowBorder = Color3.fromRGB(30, 44, 66),
		SidebarBackground = Color3.fromRGB(13, 19, 31),
		TopBarBackground = Color3.fromRGB(9, 13, 22),
		TabBarBackground = Color3.fromRGB(13, 19, 31),
		TabBarBorder = Color3.fromRGB(26, 38, 58),
		TabActiveBackground = Color3.fromRGB(22, 34, 54),
		TabActiveBorder = Color3.fromRGB(50, 76, 116),
		TabHoverBackground = Color3.fromRGB(18, 27, 43),
		Surface = Color3.fromRGB(17, 25, 40),
		SurfaceHover = Color3.fromRGB(23, 34, 54),
		SurfaceBorder = Color3.fromRGB(30, 44, 68),
		Card = Color3.fromRGB(19, 28, 45),
		CardHover = Color3.fromRGB(25, 37, 58),
		CardBorder = Color3.fromRGB(42, 62, 92),
		CardBorderHover = Color3.fromRGB(68, 98, 144),
		InsetBackground = Color3.fromRGB(12, 18, 30),
		InsetHover = Color3.fromRGB(18, 27, 44),
		InsetBorder = Color3.fromRGB(28, 42, 66),
		InputBackground = Color3.fromRGB(10, 15, 25),
		InputBorder = Color3.fromRGB(38, 56, 86),
		InputFocusBorder = Color3.fromRGB(255, 255, 255),
		ButtonBackground = Color3.fromRGB(255, 255, 255),
		ButtonHover = Color3.fromRGB(226, 238, 252),
		ButtonActive = Color3.fromRGB(203, 223, 245),
		ButtonText = Color3.fromRGB(9, 13, 22),
		ButtonBorder = Color3.fromRGB(255, 255, 255),
		BadgeBackground = Color3.fromRGB(240, 248, 255),
		BadgeText = Color3.fromRGB(9, 13, 22),
		TextPrimary = Color3.fromRGB(241, 245, 249),
		TextSecondary = Color3.fromRGB(148, 163, 184),
		TextMuted = Color3.fromRGB(100, 116, 139),
		Accent = Color3.fromRGB(56, 189, 248),
		AccentHover = Color3.fromRGB(86, 204, 252),
		AccentText = Color3.fromRGB(9, 13, 22),
		ToggleOff = Color3.fromRGB(30, 44, 66),
		ToggleKnobOn = Color3.fromRGB(255, 255, 255),
		ToggleKnobOff = Color3.fromRGB(148, 163, 184),
		ToggleKnob = Color3.fromRGB(248, 250, 252),
		TrafficRed = Color3.fromRGB(239, 83, 80),
		TrafficYellow = Color3.fromRGB(245, 184, 65),
		TrafficGreen = Color3.fromRGB(52, 211, 105),
		ChevronBackground = Color3.fromRGB(15, 22, 36),
		ChevronBorder = Color3.fromRGB(38, 55, 84),
		TooltipBackground = Color3.fromRGB(15, 23, 38),
		TooltipBorder = Color3.fromRGB(48, 70, 105),
		ScrollBar = Color3.fromRGB(51, 74, 110),
		Divider = Color3.fromRGB(28, 42, 66),
		Success = Color3.fromRGB(52, 211, 105),
		Warning = Color3.fromRGB(245, 184, 65),
		Danger = Color3.fromRGB(239, 83, 80),
		Info = Color3.fromRGB(56, 189, 248),
	},

	Crimson = {
		WindowBackground = Color3.fromRGB(12, 10, 11),
		WindowBorder = Color3.fromRGB(46, 34, 40),
		SidebarBackground = Color3.fromRGB(17, 13, 15),
		TopBarBackground = Color3.fromRGB(12, 10, 11),
		TabBarBackground = Color3.fromRGB(17, 13, 15),
		TabBarBorder = Color3.fromRGB(38, 28, 33),
		TabActiveBackground = Color3.fromRGB(30, 21, 25),
		TabActiveBorder = Color3.fromRGB(68, 44, 54),
		TabHoverBackground = Color3.fromRGB(24, 17, 20),
		Surface = Color3.fromRGB(23, 18, 20),
		SurfaceHover = Color3.fromRGB(31, 23, 27),
		SurfaceBorder = Color3.fromRGB(46, 33, 39),
		Card = Color3.fromRGB(26, 20, 23),
		CardHover = Color3.fromRGB(34, 25, 29),
		CardBorder = Color3.fromRGB(56, 40, 48),
		CardBorderHover = Color3.fromRGB(92, 62, 76),
		InsetBackground = Color3.fromRGB(15, 12, 13),
		InsetHover = Color3.fromRGB(22, 17, 19),
		InsetBorder = Color3.fromRGB(40, 29, 34),
		InputBackground = Color3.fromRGB(12, 10, 11),
		InputBorder = Color3.fromRGB(52, 37, 44),
		InputFocusBorder = Color3.fromRGB(255, 255, 255),
		ButtonBackground = Color3.fromRGB(255, 255, 255),
		ButtonHover = Color3.fromRGB(244, 232, 236),
		ButtonActive = Color3.fromRGB(230, 212, 218),
		ButtonText = Color3.fromRGB(12, 10, 11),
		ButtonBorder = Color3.fromRGB(255, 255, 255),
		BadgeBackground = Color3.fromRGB(255, 241, 242),
		BadgeText = Color3.fromRGB(18, 12, 14),
		TextPrimary = Color3.fromRGB(250, 245, 247),
		TextSecondary = Color3.fromRGB(168, 148, 156),
		TextMuted = Color3.fromRGB(120, 104, 112),
		Accent = Color3.fromRGB(244, 63, 94),
		AccentHover = Color3.fromRGB(251, 88, 114),
		AccentText = Color3.fromRGB(255, 255, 255),
		ToggleOff = Color3.fromRGB(46, 34, 40),
		ToggleKnobOn = Color3.fromRGB(255, 255, 255),
		ToggleKnobOff = Color3.fromRGB(168, 148, 156),
		ToggleKnob = Color3.fromRGB(252, 250, 251),
		TrafficRed = Color3.fromRGB(239, 83, 80),
		TrafficYellow = Color3.fromRGB(245, 184, 65),
		TrafficGreen = Color3.fromRGB(52, 211, 105),
		ChevronBackground = Color3.fromRGB(18, 14, 16),
		ChevronBorder = Color3.fromRGB(50, 36, 43),
		TooltipBackground = Color3.fromRGB(24, 18, 21),
		TooltipBorder = Color3.fromRGB(64, 46, 54),
		ScrollBar = Color3.fromRGB(70, 50, 60),
		Divider = Color3.fromRGB(42, 30, 36),
		Success = Color3.fromRGB(52, 211, 105),
		Warning = Color3.fromRGB(245, 184, 65),
		Danger = Color3.fromRGB(244, 63, 94),
		Info = Color3.fromRGB(96, 165, 250),
	},

	-- Festive Christmas: Deep winter evergreen canvas + spruce surfaces + crimson red accent + snow white highlights
	Christmas = {
		WindowBackground = Color3.fromRGB(10, 17, 13), -- #0A110D deep pine night
		WindowBorder = Color3.fromRGB(36, 60, 46), -- #243C2E frosted pine border
		SidebarBackground = Color3.fromRGB(13, 22, 17), -- #0D1611
		TopBarBackground = Color3.fromRGB(10, 17, 13), -- #0A110D
		TabBarBackground = Color3.fromRGB(13, 22, 17), -- #0D1611
		TabBarBorder = Color3.fromRGB(30, 50, 39), -- #1E3227
		TabActiveBackground = Color3.fromRGB(25, 42, 33), -- #192A21
		TabActiveBorder = Color3.fromRGB(185, 45, 58), -- festive holly red trim
		TabHoverBackground = Color3.fromRGB(19, 32, 25), -- #132019
		Surface = Color3.fromRGB(17, 29, 22), -- #111D16
		SurfaceHover = Color3.fromRGB(23, 39, 30), -- #17271E
		SurfaceBorder = Color3.fromRGB(36, 60, 46), -- #243C2E
		Card = Color3.fromRGB(20, 34, 26), -- #14221A
		CardHover = Color3.fromRGB(27, 45, 35), -- #1B2D23
		CardBorder = Color3.fromRGB(44, 72, 56), -- #2C4838
		CardBorderHover = Color3.fromRGB(220, 56, 70), -- warm crimson hover glow
		InsetBackground = Color3.fromRGB(12, 20, 15), -- #0C140F
		InsetHover = Color3.fromRGB(18, 30, 23), -- #121E17
		InsetBorder = Color3.fromRGB(32, 54, 42), -- #20362A
		InputBackground = Color3.fromRGB(9, 15, 12), -- #090F0C
		InputBorder = Color3.fromRGB(42, 68, 53), -- #2A4435
		InputFocusBorder = Color3.fromRGB(239, 68, 68), -- crisp holiday red focus
		ButtonBackground = Color3.fromRGB(220, 38, 56), -- #DC2638 festive crimson button
		ButtonHover = Color3.fromRGB(239, 68, 82), -- #EF4452
		ButtonActive = Color3.fromRGB(190, 28, 45), -- #BE1C2D
		ButtonText = Color3.fromRGB(255, 252, 252), -- snow white text
		ButtonBorder = Color3.fromRGB(248, 113, 113), -- soft candy-cane highlight
		BadgeBackground = Color3.fromRGB(254, 242, 242), -- warm snow-white pill
		BadgeText = Color3.fromRGB(153, 27, 42), -- deep holly red badge text
		TextPrimary = Color3.fromRGB(248, 252, 250), -- crisp snow white
		TextSecondary = Color3.fromRGB(167, 194, 179), -- frosted pine sage
		TextMuted = Color3.fromRGB(110, 140, 124), -- muted winter spruce
		Accent = Color3.fromRGB(239, 68, 68), -- #EF4444 holiday red
		AccentHover = Color3.fromRGB(248, 113, 113), -- #F87171
		AccentText = Color3.fromRGB(255, 255, 255),
		ToggleOff = Color3.fromRGB(36, 58, 46), -- #243A2E
		ToggleKnobOn = Color3.fromRGB(255, 255, 255), -- snow white knob on red track
		ToggleKnobOff = Color3.fromRGB(167, 194, 179),
		ToggleKnob = Color3.fromRGB(255, 252, 252),
		TrafficRed = Color3.fromRGB(239, 68, 68),
		TrafficYellow = Color3.fromRGB(251, 191, 36), -- warm star gold
		TrafficGreen = Color3.fromRGB(34, 197, 94), -- evergreen
		ChevronBackground = Color3.fromRGB(15, 26, 20),
		ChevronBorder = Color3.fromRGB(40, 66, 52),
		TooltipBackground = Color3.fromRGB(18, 30, 23),
		TooltipBorder = Color3.fromRGB(58, 92, 73),
		ScrollBar = Color3.fromRGB(54, 86, 68),
		Divider = Color3.fromRGB(32, 54, 42),
		Success = Color3.fromRGB(52, 211, 120), -- festive evergreen bright
		Warning = Color3.fromRGB(251, 191, 36), -- warm Christmas gold
		Danger = Color3.fromRGB(239, 68, 68), -- crimson red
		Info = Color3.fromRGB(186, 230, 253), -- icy frost blue
	},
}

-- Backwards compatibility alias
Theme.Presets.Obsidian = Theme.Presets.Noir

-- Resolve modern crisp geometric sans-serif with safe fallback
local function resolveFont(family: string, weight: Enum.FontWeight, fallbackEnum: Enum.Font): Font
	local ok, font = pcall(function()
		return Font.new(family, weight, Enum.FontStyle.Normal)
	end)
	if ok and font then
		return font
	end
	return Font.fromEnum(fallbackEnum)
end

Theme.Fonts = {
	Regular = resolveFont("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular, Enum.Font.Gotham),
	Medium = resolveFont("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium, Enum.Font.GothamMedium),
	SemiBold = resolveFont("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold, Enum.Font.GothamBold),
	Bold = resolveFont("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold, Enum.Font.GothamBold),
	ExtraBold = resolveFont("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.ExtraBold, Enum.Font.GothamBlack),
	Mono = resolveFont("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium, Enum.Font.Code),
}

-- Strict 4px/8px spatial rhythm & radius design system tokens
Theme.Metrics = {
	SpaceXS = 4,
	SpaceSM = 8,
	SpaceMD = 12,
	SpaceLG = 16,
	SpaceXL = 20,
	RadiusWindow = 16,
	RadiusCard = 12,
	RadiusControl = 8,
	RadiusSmall = 6,
	RowHeight = 44,
	ButtonHeight = 38,
	TopBarHeight = 48,
	FooterHeight = 52,
	SidebarWidth = 224,
	SidebarCollapsedWidth = 60,
}

-- Active theme table (Noir #0A0A0A + #171717 + #FFFFFF white buttons by default)
Theme.Current = table.clone(Theme.Presets.Noir) :: ThemePalette
Theme.CurrentName = "Noir"

local bindings: { { instance: Instance, property: string, key: string } } = {}

function Theme.Bind(instance: Instance, property: string, key: string)
	local color = (Theme.Current :: any)[key]
	if color ~= nil then
		(instance :: any)[property] = color
	end
	table.insert(bindings, {
		instance = instance,
		property = property,
		key = key,
	})
end

function Theme.Register(name: string, palette: { [string]: Color3 })
	local merged = table.clone(Theme.Presets.Noir)
	for k, v in pairs(palette) do
		(merged :: any)[k] = v
	end
	Theme.Presets[name] = merged
end

function Theme.Set(themeOrName: string | { [string]: Color3 })
	local source: { [string]: Color3 }? = nil
	if type(themeOrName) == "string" then
		source = Theme.Presets[themeOrName]
		assert(source ~= nil, `[luxyX.Theme] Unknown theme "{themeOrName}"`)
		Theme.CurrentName = themeOrName
	elseif type(themeOrName) == "table" then
		source = themeOrName
		Theme.CurrentName = "Custom"
	end

	if not source then
		return
	end

	for k, v in pairs(Theme.Presets.Noir) do
		(Theme.Current :: any)[k] = source[k] or v
	end

	for i = #bindings, 1, -1 do
		local b = bindings[i]
		if b.instance.Parent == nil then
			table.remove(bindings, i)
		else
			local newColor = (Theme.Current :: any)[b.key]
			if newColor ~= nil then
				pcall(function()
					(b.instance :: any)[b.property] = newColor
				end)
			end
		end
	end

	Theme.Changed:Fire(Theme.Current, Theme.CurrentName)
end

function Theme.GetNames(): { string }
	local seen: { [string]: boolean } = {}
	local names = {}
	for name in pairs(Theme.Presets) do
		if name ~= "Obsidian" and not seen[name] then
			seen[name] = true
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

return Theme
