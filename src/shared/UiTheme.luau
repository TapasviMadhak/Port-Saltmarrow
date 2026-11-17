--!strict
-- Saltmarrow interface look: tarred plank panels, sailcloth text, signal-flag accents.
-- Merriweather (letterpress serif) for the few big numbers and titles, Source Sans for everything else.
local function face(enumFont: Enum.Font, weight: Enum.FontWeight): Font
	return Font.new(Font.fromEnum(enumFont).Family, weight)
end

local UiTheme = {
	Color = {
		Tar = Color3.fromRGB(43, 35, 28), -- panel
		TarLight = Color3.fromRGB(62, 51, 40), -- inset track / row
		Seam = Color3.fromRGB(112, 96, 76), -- hairlines
		Sailcloth = Color3.fromRGB(234, 223, 200), -- text
		Driftwood = Color3.fromRGB(158, 144, 122), -- secondary text
		Signal = Color3.fromRGB(227, 178, 60), -- your numbers, current objective
		Flag = Color3.fromRGB(194, 59, 46), -- danger
		SeaGlass = Color3.fromRGB(134, 187, 166), -- done / safe
		Ochre = Color3.fromRGB(214, 130, 52), -- warning
	},
	Font = {
		Display = face(Enum.Font.Merriweather, Enum.FontWeight.Bold),
		Heavy = face(Enum.Font.SourceSans, Enum.FontWeight.Bold),
		Strong = face(Enum.Font.SourceSans, Enum.FontWeight.SemiBold),
		Body = face(Enum.Font.SourceSans, Enum.FontWeight.Regular),
	},
}

return UiTheme
