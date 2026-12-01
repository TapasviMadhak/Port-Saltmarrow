--!strict

local function face(enumFont: Enum.Font, weight: Enum.FontWeight): Font
	return Font.new(Font.fromEnum(enumFont).Family, weight)
end

local UiTheme = {
	Color = {
		Tar = Color3.fromRGB(43, 35, 28),
		TarLight = Color3.fromRGB(62, 51, 40),
		Seam = Color3.fromRGB(112, 96, 76),
		Sailcloth = Color3.fromRGB(234, 223, 200),
		Driftwood = Color3.fromRGB(158, 144, 122),
		Signal = Color3.fromRGB(227, 178, 60),
		Flag = Color3.fromRGB(194, 59, 46),
		SeaGlass = Color3.fromRGB(134, 187, 166),
		Ochre = Color3.fromRGB(214, 130, 52),
	},
	Font = {
		Display = face(Enum.Font.Merriweather, Enum.FontWeight.Bold),
		Heavy = face(Enum.Font.SourceSans, Enum.FontWeight.Bold),
		Strong = face(Enum.Font.SourceSans, Enum.FontWeight.SemiBold),
		Body = face(Enum.Font.SourceSans, Enum.FontWeight.Regular),
	},
}

return UiTheme
