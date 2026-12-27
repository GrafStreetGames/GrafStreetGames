--!strict
-- Which pieces make up the city. A piece is one file in units/<Unit>/<Piece>.luau that returns function(kit).
-- While that file does not exist, or returns false when called, units/<Unit>/<Piece>_greybox.luau stands in.
export type Unit = { name: string, pieces: { string } }

return {
	{ name = "Play", pieces = { "Stairs", "Gates", "WallRuns", "Bases", "Objectives" } },
	{ name = "Towers", pieces = { "ORVANE", "TESSUM", "KALLUM", "BRISK" } },
<<<<<<< HEAD
	{ name = "Centre", pieces = { "Ring", "Roof", "Column" } },
	{ name = "Upper", pieces = { "Ground", "Terraces", "Loggia", "Blocks", "Green", "Far" } },
=======
	{ name = "Centre", pieces = { "Ring", "Roof", "Column", "Hologram" } },
	{
		name = "Upper",
		pieces = { "Ground", "Terraces", "Loggia", "Blocks", "Green", "RoofGear", "Tone", "Far" },
	},
>>>>>>> origin/main
	{
		name = "Under",
		pieces = {
			"Ground",
			"Ceiling",
			"Rings",
			"Cores",
			"Blocks",
			"Columns",
			"Lights",
			"Pipes",
			"Signs",
		},
	},
	-- Last: it also hangs what the others built into the wind.
	{ name = "Motion", pieces = { "Shuttles", "Lanes", "Water", "Wind" } },
} :: { Unit }
