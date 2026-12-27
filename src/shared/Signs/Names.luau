--!strict
-- Tags and attributes that the city bake, the server and the clients agree on.
return {
	circuitTag = "SignCircuit", -- the Folder of one electrical unit
	glowTag = "SignGlow", -- everything of it that gives light: Neon parts, lights, the sheet on the wall
	id = "SignId", -- on both
	-- On a circuit
	kind = "Kind",
	pattern = "Pattern",
	strokes = "Strokes",
	centre = "Centre",
	parts = "Parts", -- how many it was built with: a sign that lost some stays dark
	-- On a circuit, set by the server when it breaks. Nil means it has power.
	deadSince = "DeadSince", -- server time
	deadAt = "DeadAt", -- where it was hit
	deadBy = "DeadBy", -- UserId of the player, if there was one
	-- On a glowing piece
	stroke = "Stroke",
	pages = "Pages", -- number of pictures of a screen
	page = "Page", -- the picture this pixel belongs to
}
