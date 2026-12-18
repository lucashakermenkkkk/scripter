--!strict
-- Retro UI palette, fonts and animation vocabulary used by every screen.

local rgb = Color3.fromRGB

local Theme = {
	Colors = {
		Ink = rgb(24, 20, 37), -- pixel outline / shadow
		Panel = rgb(58, 46, 92),
		PanelLight = rgb(84, 68, 130),
		PanelDark = rgb(38, 30, 62),
		Paper = rgb(255, 244, 214),
		Text = rgb(255, 255, 255),
		TextDim = rgb(196, 186, 230),
		Coin = rgb(255, 205, 50),
		Gem = rgb(90, 220, 255),
		Green = rgb(80, 214, 96),
		GreenDark = rgb(40, 140, 60),
		Red = rgb(240, 70, 80),
		RedDark = rgb(150, 30, 46),
		Blue = rgb(70, 140, 255),
		BlueDark = rgb(36, 80, 170),
		Orange = rgb(255, 150, 40),
		OrangeDark = rgb(180, 90, 20),
		Purple = rgb(170, 90, 255),
		PurpleDark = rgb(100, 40, 170),
		Pink = rgb(255, 100, 190),
		Yellow = rgb(255, 230, 80),
	},
	-- Press Start 2P ships with Roblox; Arcade is the fallback enum font.
	FontFamily = "rbxasset://fonts/families/PressStart2P.json",
	FallbackFont = Enum.Font.Arcade,
	BodyFamily = "rbxasset://fonts/families/Inconsolata.json",
	Border = 3, -- "pixel" outline thickness in px
	Corner = 4, -- small corner keeps the chunky retro silhouette
}

return Theme
