--!strict

return {
	ReferenceControlHeight = 390,
	ControlScale = { Min = 0.9, Max = 1.4 },

	ReferenceHudHeight = 720,
	HudScale = { Min = 0.75, Max = 1 },
	RadarFactor = 0.7,
	RadarMargin = 8,

	PanelWidth = 200,
	SwapWidth = 56,

	LookSensitivity = 0.0045 * math.pi,
	PitchLimit = math.rad(80),

	Stick = {
		Radius = 62,
		Deadzone = 0.15,
		SprintOn = 0.9,
		SprintOff = 0.75,
		HomeLeft = 96,
		HomeBottom = 96,
		ZoneFraction = 0.4,
		ZoneTop = 0.35,
	},

	Buttons = {
		Fire = { Size = 96, FromRight = 76, FromBottom = 80 },
		Jump = { Size = 62, FromRight = 165, FromBottom = 60 },
		Reload = { Size = 54, FromRight = 150, FromBottom = 140 },
		FireLeft = { Size = 64, FromBottom = 48, Gap = 10 },
	},

	Column = {
		Width = 64,
		Height = 46,
		Gap = 6,
		FromRadarEdge = 8,
	},

	SquadTop = 40,
	SquadGap = 8,
	SquadTransparency = 0.55,

	PowerupGap = 16,
	PanelBottom = 8,
}
