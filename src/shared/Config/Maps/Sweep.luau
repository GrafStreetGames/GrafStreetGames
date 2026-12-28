--!strict
-- Play bounds of the curved city (map "sweep"), in studs. See City.luau, the map played today.
return table.freeze({
	Model = "City",
	KillHeight = -90,
	-- A round edge: the invisible walls stand at this distance from the middle.
	Radius = 650,
	HalfWidth = 650,
	HalfLength = 650,
	WallBottom = -130,
	WallTop = 700,
})
